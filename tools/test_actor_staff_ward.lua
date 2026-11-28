-- Couple the actual actor staff timeline/payment owner, native GLOBAL journal
-- and shared local Ward provider. Reuse only the native-service fixture.
local file=assert(io.open('tools/test_actor_ward_local.lua'))
local prefix=assert(file:read('*a'):match('^(.-)\nfor _,kind in ipairs'));file:close()
prefix=prefix:gsub('f.owner=fn%(%);f.api=', 'f.modules=modules;f.env=env;f.owner=fn();f.api=')
assert(loadstring(prefix..'\n'..[=[
local function paidFixture(kind)
    local f=fixture(kind)
    local modules,actor,types,core=f.modules,f.actor,f.types,f.core
    actor.cell={id='artifact-cell'}
    f.I.RequiemGuard.getState=function()return 'IDLE'end
    f.I.RequiemReflectChannel=f.api
    local queue,clock,context={},0,'local'
    local timelineLog={}
    local group,animTime,speed=nil,0,0
    local writes,finalized,cancelled=0,0,0
    local payments={}
    local charges={}
    local animation=modules['openmw.animation']
    local keys={start=0,ready=.65,release=.67,stop=1.5}
    animation.getTextKeyTime=function(_,key)return keys[key:match(': (.*)')] or -1 end
    animation.getCurrentTime=function(_,name)return name==group and animTime or -1 end
    animation.setSpeed=function(_,name,value)assert(name==group);speed=value end
    animation.isPlaying=function(_,name)return name==group end
    animation.cancel=function(_,name)if name==group then group=nil end end
    f.I.AnimationController.playBlendedAnimation=function(name,options)
        assert(name:find('requiemcastaimed',1,true)==1,'Actor artifact used a player-only animation')
        f.poses[#f.poses+1]={group=name,options=options}
        group=name;animTime=assert(keys[options.startKey]);speed=options.speed
    end
    types.Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
        BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
        MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
        objectIsInstance=function(o)return o and o.weapon==true end,record=function(o)return o.record end}
    types.NPC.record=function()return{race='imperial'}end
    types.Creature.TYPE={Undead=0,Daedra=1,Humanoid=2,Creature=3}
    local creatureRecord=types.Creature.record
    types.Creature.record=function(o)
        local record=creatureRecord(o);record.type=types.Creature.TYPE.Daedra;record.model='daedra.nif';return record
    end
    types.Item={itemData=function(object)
        local data=assert(charges[object])
        return setmetatable({},{__index=function(_,key)assert(key=='enchantmentCharge');return data.charge end,
            __newindex=function(_,key,value)
                assert(context=='global','Local actor wrote carried ItemData')
                assert(key=='enchantmentCharge');writes=writes+1;data.charge=value
            end})
    end}
    core.magic.ENCHANTMENT_TYPE.CastOnUse=2
    core.magic.RANGE={Self=0,Touch=1,Target=2}
    modules['openmw.world']={}
    -- The shared native charge reader may inspect GLOBAL origin metadata;
    -- NPCs must never read PLAYER bindings or sections.
    modules['openmw.storage']={globalSection=function()return{get=function()return{}end,getCopy=function()return{}end}end,
        playerSection=function()error('Non-player artifact read PLAYER storage')end}
    modules['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(o)return o.recordId end}
    core.getSimulationTime=function()return clock end
    core.sendGlobalEvent=function(name,data)
        if name=='RequiemReflectChannelState' then f.states[#f.states+1]=data
        else queue[#queue+1]={name=name,data=data,global=true}end
    end
    function actor:sendEvent(name,data)payments[#payments+1]={name=name,data=data};queue[#queue+1]={name=name,data=data}end
    local cast=f.load('scripts.Requiem.cast_animation');local originalNew=cast.new
    cast.new=function(log)return originalNew(function(message)timelineLog[#timelineLog+1]=message;log(message)end)end
    local staff=f.load('scripts.Requiem.staff_test_player')
    f.I.RequiemStaffCasting=staff.interface
    local global=f.load('scripts.Requiem.staff_test_global')
    assert(staff.engineHandlers.onFrame==nil,'NPC registered player input processing')
    function f.item(key,charge)
        local p=f.balance.staffTest[key]
        local item={id=key..'-'..tostring(#f.states),recordId=p.recordId,weapon=true,count=1,parentContainer=actor,
            record={enchant=p.enchantmentId,type=types.Weapon.TYPE.LongBladeTwoHand},
            isValid=function(o)return o.valid~=false end}
        core.magic.enchantments.records[p.enchantmentId]={type=2,cost=p.chargeCost,charge=p.maxCharge,
            effects={{id=p.markerEffectId,range=0,magnitudeMin=0,magnitudeMax=0,duration=0}}}
        if p.hybridActivation then
            core.magic.enchantments.records[p.enchantmentId..'_payload']={type=2,cost=p.chargeCost,
                charge=p.maxCharge,effects={{id='shockdamage',range=1,magnitudeMin=30,magnitudeMax=30,duration=0}}}
        end
        charges[item]={charge=charge}
        return item,p
    end
    function f.flush()
        local passes=0
        while #queue>0 do
            passes=passes+1;assert(passes<100,'Reentrant payment loop')
            local event=table.remove(queue,1)
            context=event.global and 'global' or 'local'
            if event.global then
                if event.name=='RequiemStaffTestFinalize' then finalized=finalized+1 end
                if event.name=='RequiemStaffTestCancel' then cancelled=cancelled+1 end
                assert(global.eventHandlers[event.name],event.name)(event.data)
            else assert(staff.eventHandlers[event.name],event.name)(event.data)end
            context='local'
        end
    end
    function f.tick(dt,noFlush)
        if not noFlush then f.flush()end
        clock=clock+dt
        if group then animTime=math.min(keys.stop,animTime+speed*dt)end
        staff.engineHandlers.onUpdate(dt)
        f.owner.engineHandlers.onUpdate(dt)
    end
    function f.advance(seconds)
        for _=1,math.floor(seconds/.01+.5)do f.tick(.01)end
        f.flush()
    end
    function f.charge(item)return charges[item].charge end
    function f.counts()return writes,finalized,cancelled end
    function f.pending()return queue end
    f.staff=staff;f.global=global;f.timelineLog=timelineLog;f.payments=payments
    return f
end
for _,kind in ipairs({'NPC','Creature'})do
    local f=paidFixture(kind)
    local actor,staff=f.actor,f.staff.interface
    assert(not staff.isBusy()and not f.api.isActive(),'Actor artifact activated without a request')
    for _,key in ipairs({'hasedoki','chrysamere','bitterMercy'})do
        local item,p=f.item(key,nil);f.equipment[1]=item
        assert(staff.startWard(item)and staff.isBusy()and not f.api.isActive(),kind..'/'..key..' refused start')
        assert(not staff.startWard(item)and f.charge(item)==nil,'Windup duplicated or paid early')
        local _,beforeFinal=f.counts()
        f.advance(1)
        assert(f.api.isActive()and f.api.getProvider()==key,kind..'/'..key..' inactive; busy='..tostring(staff.isBusy())
            ..' charge='..tostring(f.charge(item))..' states='..#f.states..' poses='..#f.poses
            ..' timeline='..table.concat(f.timelineLog,';')..' payment='..tostring(f.payments[#f.payments]
                and f.payments[#f.payments].data.reason))
        assert(f.charge(item)<p.maxCharge and f.mp.current==1000,'Artifact spent Magicka or no native charge')
        -- Channel token stays the initial packet while later receipt tokens
        -- advance, so stale/made-up stops must never affect it.
        assert(not staff.stopWard({kind='staff',token='invalid',recordId=item.recordId}))
        assert(f.api.isActive())
        assert(staff.stopWard()and not staff.isBusy()and not f.api.isActive())
        f.flush()
        local _,afterFinal=f.counts()
        near(p.maxCharge-f.charge(item),(afterFinal-beforeFinal)*p.chargeCost)
        assert(not staff.stopWard())
        f.advance(f.balance.staffTest.cooldownSeconds+.02)
    end
    -- Empty sources cannot create a pose, receipt or free protection.
    local empty=f.item('hasedoki',0);f.equipment[1]=empty
    assert(not staff.startWard(empty)and not f.api.isActive()and not staff.isBusy())
    -- GLOBAL has reserved a packet, but PLAYER has not received it: cancellation
    -- refunds the unused packet and a delayed reply cannot restart protection.
    local pending,p=f.item('hasedoki',100);f.equipment[1]=pending
    assert(staff.startWard(pending))
    for _=1,100 do
        f.tick(.01,true)
        if #f.pending()>0 then break end
    end
    local request=table.remove(f.pending(),1)
    assert(request and request.name=='RequiemStaffTestPay')
    -- Only this direct engine dispatch executes with GLOBAL write permissions.
    table.insert(f.pending(),1,request)
    local oldSend=actor.sendEvent
    local deferred={}
    actor.sendEvent=function(_,name,data)deferred[#deferred+1]={name=name,data=data}end
    f.flush();assert(f.charge(pending)==100-p.chargeCost and not f.api.isActive())
    actor.sendEvent=oldSend
    assert(staff.stopWard());f.flush();near(f.charge(pending),100)
    for _,event in ipairs(deferred)do f.staff.eventHandlers[event.name](event.data)end
    assert(not staff.isBusy()and not f.api.isActive())
    -- Source/lifetime gates cancel the exact paid channel without touching the
    -- new equipped instance or replaying a consumed payment.
    for _,gate in ipairs({'equipment','cell','dead','immobile','paused'})do
        f.advance(f.balance.staffTest.cooldownSeconds+.02)
        local item=f.item('chrysamere',100);f.equipment[1]=item
        assert(staff.startWard(item),kind..'/'..gate..' refused start');f.advance(.8)
        assert(f.api.isActive(),kind..'/'..gate..' inactive')
        local oldCell=actor.cell
        if gate=='equipment' then f.equipment[1]=f.item('chrysamere',100)
        elseif gate=='cell' then actor.cell={id='changed-cell'}
        elseif gate=='dead' then f.dead=true
        elseif gate=='immobile' then f.immobile=true
        else f.paused=true end
        f.tick(.01);f.flush()
        assert(not staff.isBusy()and not f.api.isActive(),gate)
        actor.cell=oldCell;f.dead=false;f.immobile=false;f.paused=false
    end
    f.advance(f.balance.staffTest.cooldownSeconds+.02)
    local item=f.item('bitterMercy',100);f.equipment[1]=item
    assert(staff.startWard(item));f.advance(.8);assert(f.api.isActive())
    f.owner.eventHandlers.RequiemReflectWardBreak({provider='bitterMercy',lockoutSeconds=1.25})
    assert(not staff.isBusy()and not f.api.isActive());f.flush();f.advance(1.3)
    -- Current load preserves journal disposition but never resumes the cast.
    assert(staff.startWard(item));f.advance(.8);assert(f.api.isActive())
    local globalSave=f.global.engineHandlers.onSave()
    local localSave=f.staff.engineHandlers.onSave()
    local charged=f.charge(item)
    f.global.engineHandlers.onLoad(globalSave);f.staff.engineHandlers.onLoad(localSave)
    f.owner.engineHandlers.onLoad();f.flush()
    assert(not staff.isBusy()and not f.api.isActive()and f.charge(item)>=charged)
    -- Unapproved effects and animals never obtain the explicit mechanics API.
    local ordinary=f.item('magnus',100);f.equipment[1]=ordinary
    assert(not staff.startWard(ordinary))
    for _,name in ipairs({'openmw.input','openmw.camera','openmw.ui','openmw.async'})do
        assert(not f.imports[name],'Non-player artifact imported '..name)
    end
end
local animal=paidFixture('Animal');local item=animal.item('hasedoki',100);animal.equipment[1]=item
assert(not animal.staff.interface.startWard(item)and not animal.api.isActive())
assert(next(animal.staff.engineHandlers)==nil)
-- Re-load just the public owner against a forbidding import boundary: the
-- animal branch must return before any profiles, charge, animation or input.
local allowedImports={['openmw.core']=animal.core,['openmw.self']=animal.actor,['openmw.types']=animal.types,
    ['scripts.Requiem.ward_actor_rules']=animal.load('scripts.Requiem.ward_actor_rules')}
local early=assert(loadfile('scripts/Requiem/staff_test_player.lua'))
setfenv(early,setmetatable({require=function(name)return assert(allowedImports[name],name)end},{__index=_G}))
local inert=early()
assert(next(inert.engineHandlers)==nil and not inert.interface.startWard()
    and not inert.interface.isBusy()and inert.interface.consumePaidTime({})==0)
print('NPC/native-biped artifact Wards: actual native charge/journal, timeline, provider credit/refund/break/load and source gates passed')
]=]))()
