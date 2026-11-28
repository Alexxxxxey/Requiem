-- Actual targeted executor, owned projectile transport, exact-copy authority
-- and victim-local damage resolver; native rendering/combat are modeled.
local report=print
print=function()end -- Keep native presentation diagnostics out of model output.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local perkRules=require('scripts.Requiem.destruction_perk_rules')
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,n)return vec(a.x*n,a.y*n,a.z*n)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
    normalize=function(a)local n=a:length();return a*(1/n)end,
    cross=function(a,b)return vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)end}
local scene={}
local now=0
local events={}
local hitOrder={}
local player={id='player',recordId='player',kind='actor',position=vec(0,0,0),
    isValid=function()return true end,
    cell={isInSameSpace=function()return true end},
    getBoundingBox=function(o)return {center=o.position,halfSize=vec(18,18,60)}end,
    sendEvent=function(_,name,data)events[#events+1]={name=name,data=data}end}
player.object=player
local function actor(id,x,y,z)
    local a={id=id,recordId=id,kind='actor',position=vec(x,y,z or 0),hits={}}
    a.isValid=function()return true end
    a.getBoundingBox=function(o)return {center=o.position,halfSize=vec(16,16,40)}end
    a.sendEvent=function(o,name,data)assert(name=='RequiemElementalStreamHit');
        o.hits[#o.hits+1]=data;hitOrder[#hitOrder+1]=o.id end
    return a
end
local function ray(from,to,options)
    options=options or {}
    local solid=options.collisionType~=nil
    local closest,object
    for _,entry in ipairs(scene) do
        if (entry.kind=='wall' or not solid) and entry~=player then
            local ignored=false
            local ignoredObjects=options.ignore==player and {player} or options.ignore or {}
            for _,skip in ipairs(ignoredObjects) do if skip==entry then ignored=true end end
            if not ignored then
                local delta=to-from
                local t=math.abs(delta.y)>1e-6 and (entry.position.y-from.y)/delta.y or -1
                if t>=0 and t<=1 then
                    local point=from+delta*t
                    local width=entry.kind=='wall' and 999 or 18
                    if math.abs(point.x-entry.position.x)<=width
                        and math.abs(point.z-entry.position.z)<=45
                        and (not closest or t<closest) then closest,object=t,entry end
                end
            end
        end
    end
    return closest and {hit=true,hitObject=object,hitPos=from+(to-from)*closest}
        or {hit=false}
end
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    getSimulationTime=function()return now end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.nearby']={actors=scene,castRay=ray,
    COLLISION_TYPE={World=1,Door=2,HeightMap=4}}
package.loaded['openmw.self']=player
package.loaded['openmw.types']={Actor={objectIsInstance=function(o)return o.kind=='actor'end,
    isDead=function(o)return o.dead==true end},
    Player={objectIsInstance=function(o)return o==player or o.playerTarget==true end},
    NPC={objectIsInstance=function(o)return o.kind=='actor' and o~=player end},
    Creature={objectIsInstance=function()return false end}}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.camera']={}
package.loaded['openmw.interfaces']={RequiemThreat={getObserverState=function(o)
    return {state=o.hostile==false and 'IDLE' or 'COMBAT'}
end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
package.loaded['scripts.Requiem.detection_actor']={classify=function(o)return o.category or 'living' end}
local core=package.loaded['openmw.core']
local types=package.loaded['openmw.types']
types.Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8},
    objectIsInstance=function()return false end}
local I=package.loaded['openmw.interfaces']
local selectedItem,selectedSpell
local globalQueue,playerQueue={},{}
local skill,skillReads,xp,noise=100,0,0,0
local spent,refunds=0,0
local activePerks={}
local currentVictim
local failAim,failRay=false,false
package.loaded['openmw.nearby'].castRay=function(...)
    if failRay then error('late native ray failure')end
    return ray(...)
end
local paused=false
core.isWorldPaused=function()return paused end
core.l10n=function()return function(k)return k end end
core.magic={effects={records={}},spells={records={}},
    enchantments={records={}},ENCHANTMENT_TYPE={CastOnce=1}}
core.sound={stopSound3d=function()end,isSoundPlaying=function()return false end}
local rawSend=core.sendGlobalEvent
local wardHandler
core.sendGlobalEvent=function(name,data)
    rawSend(name,data)
    if name:match('^RequiemChannelScroll') then globalQueue[#globalQueue+1]={name=name,data=data} end
    if name=='RequiemElementalStreamWardCheck' then
        if wardHandler then wardHandler(data)
        else
            -- The first transport cases have no protected actors. The actual
            -- GLOBAL Ward is installed for the block/reflection cases below.
            data.wardChecked=true;currentVictim=data.target
            data.target.api.eventHandlers.RequiemElementalStreamHit(data)
        end
    end
end
player.rotation=setmetatable({}, {__mul=function()return vec(0,1,0)end})
player.cell={isInSameSpace=function()return true end}
player.controls={}
local camera=package.loaded['openmw.camera']
camera.MODE={FirstPerson=1}
camera.getMode=function()return 0 end
local util=package.loaded['openmw.util'];util.vector2=function()return {}end
local Actor=types.Actor
Actor.getSelectedSpell=function()return selectedSpell end
Actor.getSelectedEnchantedItem=function()return selectedItem end
Actor.inventory=function()return player end
Actor.activeEffects=function(o)return {getEffect=function(_,id)return {magnitude=o.effects and o.effects[id] or 0}end}end
Actor.stats={dynamic={}}
for _,resource in ipairs({'health','fatigue','magicka'})do
    Actor.stats.dynamic[resource]=function(o)
        assert(o~=player,'scroll caster accessed '..resource)
        return o[resource]
    end
end
Actor.spells=function()return {}end
local baseNPC=types.NPC
baseNPC.stats={skills={destruction=function()skillReads=skillReads+1;return {base=skill,modified=skill}end}}
types.Book={objectIsInstance=function(o)return o.book==true end,record=function(o)
    local def=scrollRules.byRecord(o.recordId);return def and {isScroll=true,enchant=def.enchantmentId}
end}
types.Item={itemData=function(o)return o.data end}
types.Static={record=function()return {}end}
I.RequiemActorPerks={isActive=function(id)return activePerks[id]==true end}
I.RequiemSpellNoise={emitCast=function(_,empowered)noise=noise+1;assert(not empowered)end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function(s)
    assert(s=='destruction');xp=xp+1
end}
I.MagExp={launchSpell=function()error('owned scroll must not use SFP')end}
I.RequiemMagicCostTransaction={commitDirectReservation=function()error('scroll Magicka commit')end,
    refundDirectReservation=function()error('scroll Magicka refund')end}
I.Combat={ATTACK_SOURCE_TYPES={Magic='Magic'},
    resolvePhysicalSpellComponent=function(_,raw)return raw*.5 end,
    onHit=function(attack)
        local o=assert(currentVictim)
        for _,resource in ipairs({'health','fatigue','magicka'})do
            o[resource].current=o[resource].current-(attack.damage[resource] or 0)
        end
    end}
package.loaded['openmw.animation']={hasGroup=function()return false end,
    addVfx=function()end,removeVfx=function()end,clearAnimationQueue=function()end}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['scripts.Requiem.debug_log'].enabled=function()return false end
local items={}
local function book(recordId,count)
    local o={recordId=recordId,count=count or 1,book=true,parentContainer=player,owner={},data={}}
    function o:isValid()return self.count>0 end
    function o:remove(n)
        assert(n==1 and self==selectedItem);self.count=self.count-1;spent=spent+1
        if self.count==0 then selectedItem=nil end
    end
    function o:moveInto(owner)assert(owner==player);refunds=refunds+1 end
    items[#items+1]=o
    return o
end
package.loaded['openmw.world']={createObject=function(id,count)return book(id,count)end}
for _,def in ipairs(scrollRules.definitions())do core.magic.enchantments.records[def.enchantmentId]={type=1}end
local selector=dofile('scripts/Requiem/channel_scroll_player.lua')
local payments=dofile('scripts/Requiem/channel_scroll_global.lua')
I.RequiemChannelScrolls=selector.interface
local transport=require('scripts.Requiem.elemental_stream_player')
local aim=require('scripts.Requiem.elemental_projectile_aim')
local ordinaryAim=aim.resolveBolt
-- Actual hand emission/actor aim is retained; inject only native availability failures.
aim.resolveBolt=function()
    if failAim then return nil end
    return ordinaryAim()
end
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local reflectedHits={}
player.sendEvent=function(_,name,data)
    events[#events+1]={name=name,data=data}
    if name:match('^RequiemChannelScroll') then playerQueue[#playerQueue+1]={name=name,data=data}
    elseif name=='RequiemTargetedSpellResult' then client.eventHandlers[name](data)
    elseif name=='RequiemElementalStreamHit' then
        assert(data.reflected==true);reflectedHits[#reflectedHits+1]=data
    end
end
local function drain()
    while #globalQueue>0 or #playerQueue>0 do
        while #globalQueue>0 do
            local e=table.remove(globalQueue,1)
            if payments.eventHandlers[e.name] then payments.eventHandlers[e.name](e.data)end
        end
        while #playerQueue>0 do
            local e=table.remove(playerQueue,1)
            if selector.eventHandlers[e.name]then selector.eventHandlers[e.name](e.data)end
        end
    end
end
local function victim(id,x,y,effects)
    local o=actor(id,x,y,105)
    o.object=o;o.effects=effects or {}
    o.health={base=1000,current=1000};o.fatigue={base=1000,current=1000};o.magicka={base=1000,current=1000}
    package.loaded['openmw.self']=o
    o.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
    package.loaded['openmw.self']=player
    o.sendEvent=function(a,name,data)
        assert(name=='RequiemElementalStreamHit')
        a.hits[#a.hits+1]=data;hitOrder[#hitOrder+1]=a.id
        currentVictim=a;o.api.eventHandlers[name](data)
    end
    return o
end
local function setup(...)
    client.engineHandlers.onLoad();now=now+1;events={};hitOrder={}
    for i=#scene,1,-1 do scene[i]=nil end
    for _,entry in ipairs({...})do scene[#scene+1]=entry end
end
local function step(dt)
    now=now+dt;client.engineHandlers.onUpdate(dt)
end
local function acquire(def,count)
    selectedItem=book(def.recordId,count);selectedSpell=nil
    local source=assert(selector.interface.begin(selectedItem,function()return true end,function()return true end))
    assert(selector.interface.latchRelease(source))
    assert(selector.interface.requestActivation(source,function(ok)assert(ok)end));drain()
    return source
end
local function finish(source)selector.interface.finish(source,'done');drain()end
local function cast(id,opts)
    opts=opts or {}
    local def=assert(scrollRules.bySpell(id));local source=acquire(def,opts.count or 1)
    local beforeRefunds=refunds
    assert(client.interface.release(id,true,nil,source)==true)
    assert(not transport.emitBolt(id,vec(0,0,105),vec(0,1,0),'replay',false,source),'consumed source replay')
    finish(source);assert(refunds==beforeRefunds)
    return source
end
local attacks={'requiem_firebolt','requiem_icy_shard','requiem_lightning_bolt','requiem_lightning_jolt',
    'requiem_fireball','requiem_icesphere','requiem_chain_lightning'}
local function allPerks(owned)
    activePerks={}
    if owned then for _,key in ipairs({'pyromancy','cremation','fire_mastery','cryomancy','deep_freeze',
        'frost_mastery','electromancy','electrostatic_discharge','lightning_mastery'})do
        activePerks['requiem.destruction.'..key]=true
    end end
end
-- Every source follows the actual owned transport and victim resolver. Its
-- fixed skill applies to elemental power, linked resources, Burning and Jolt;
-- Icy Shard's physical component remains separately mitigated by armor.
for _,id in ipairs(attacks)do
    local def=balance.destructionProjectiles.spells[id] or balance.destructionAdept.spells[id]
    for _,perks in ipairs({false,true})do
        allPerks(perks)
        for _,real in ipairs({0,25,100,175})do
            skill=real;skillReads=0
            local v=victim(id..real,0,100,{[def.resistance]=50})
            setup(v);cast(id)
            for _=1,15 do step(.02)end
            assert(#v.hits>=1,id..' missed')
            local hit=v.hits[1]
            local multiplier=perks and 1.1125 or 1
            local base=def.healthElemental or def.healthDps and def.healthDps*def.tickInterval or 0
            local resource=def.fatigueDamage or def.magickaDamage or def.fatigueDps and def.fatigueDps*def.tickInterval or 0
            near(hit.damage,base*multiplier);near(hit.resourceDamage,resource*multiplier)
            assert(hit.spellId==id..'_bolt' and hit.elementalProfile.baseSkill==25)
            near(hit.physicalDamage,def.healthPhysical or 0)
            local expectedHealth=#v.hits*base*multiplier*.5+(def.healthPhysical or 0)*.5
            near(1000-v.health.current,expectedHealth)
            if def.fatigueDamage or def.fatigueDps then near(1000-v.fatigue.current,#v.hits*resource*multiplier*.5) end
            if def.magickaDamage then near(1000-v.magicka.current,resource*multiplier*.5) end
            local state=v.api.engineHandlers.onSave()
            if def.element=='fire' then
                assert((state.burning~=nil)==perks)
                if perks then
                    near(state.burning.dps,def.burnDps*multiplier*.5)
                    local status=v.api.interface.getActiveStatuses()[1]
                    assert(status.kind=='burning' and status.spellId==id and status.duration==def.burnDuration)
                    near(status.healthDps,state.burning.dps)
                end
            end
            if def.dotDuration then
                local jolt=assert(state.jolts.player)
                near(jolt.healthDps,def.dotHealthDps*multiplier*.5)
                near(jolt.magickaDps,def.dotMagickaDps*multiplier*.5)
                currentVictim=v;v.api.engineHandlers.onUpdate(1)
                near(1000-v.health.current,def.dotHealthDps*multiplier*.5)
                near(1000-v.magicka.current,def.dotMagickaDps*multiplier*.5)
                local status=v.api.interface.getActiveStatuses()[1]
                assert(status.kind=='jolt' and status.remaining==def.dotDuration-1 and status.duration==def.dotDuration)
                near(status.healthDps,jolt.healthDps);near(status.magickaDps,jolt.magickaDps)
            end
            assert(skillReads==0 and xp==0,'scroll read actor skill or granted XP')
        end
    end
end
-- Feed the actual paid payload through the existing GLOBAL Ward/Mirror owner
-- and then back through the same victim-local defense owner. Only native
-- Ward capacity/state is modeled; its combined-power helper is real.
local f=assert(io.open('scripts/Requiem/reflect_channel_global.lua'))
local wardSrc=f:read('*a');f:close()
local wardChunk=assert(wardSrc:match('(local function handleOwnedElementalWardCheck%b().-)'..'\nlocal function handleMagicHit'))
local wardPower=require('scripts.Requiem.ward_power')
local wardMode,wardCapacity,wardPowers
local wardEnv=setmetatable({balance=balance,types=types,state={},cfg={},
    handledOwnedElemental={},handledOwnedElementalOrder={},
    sameObject=function(a,b)return a==b end,
    consumeWardPowerForSpell=function(id,data)
        local power,details=wardPower.sourcePower(id,data,{incomingPowerScale=1})
        assert(details.sourceType=='requiem-owned')
        wardPowers[#wardPowers+1]=power
        if power<=wardCapacity then wardCapacity=wardCapacity-power;return true end
        return false
    end,
    providerName=function()return wardMode end},{__index=_G})
local wardFn=assert(loadstring(wardChunk..'\nreturn handleOwnedElementalWardCheck'))
setfenv(wardFn,wardEnv);wardHandler=wardFn()
allPerks(true);skillReads=0
for _,id in ipairs(attacks)do
    local def=balance.destructionProjectiles.spells[id] or balance.destructionAdept.spells[id]
    for _,mode in ipairs({'ward','reflect','break','inactive'})do
        local guarded=victim('guarded-'..id..mode,0,100,{})
        guarded.playerTarget=true
        setup(guarded);reflectedHits={};wardPowers={}
        wardEnv.state={active=mode~='inactive',player=guarded}
        wardEnv.handledOwnedElemental={};wardEnv.handledOwnedElementalOrder={}
        wardMode=mode;wardCapacity=mode=='break' and 0 or 1000
        cast(id);for _=1,15 do step(.02)end
        local first=assert(guarded.hits[1])
        if mode~='inactive' then
            local dot=((def.dotHealthDps or 0)+(def.dotMagickaDps or 0))*1.1125
            local burn=def.element=='fire' and (def.burnDps or balance.destructionStreams.burnDps)*1.1125 or 0
            near(wardPowers[1],first.damage+first.resourceDamage+first.physicalDamage+burn+dot)
        else assert(#wardPowers==0)end
        if mode=='ward' or mode=='reflect' then
            near(guarded.health.current,1000);near(guarded.fatigue.current,1000);near(guarded.magicka.current,1000)
            local state=guarded.api.engineHandlers.onSave();assert(not state.burning and next(state.jolts)==nil)
            assert(#guarded.api.interface.getActiveStatuses()==0)
            assert((#reflectedHits>0)==(mode=='reflect'))
            if mode=='reflect' then
                local returned=reflectedHits[1]
                near(returned.damage,first.damage);near(returned.resourceDamage,first.resourceDamage)
                near(returned.physicalDamage,first.physicalDamage)
                assert(returned.spellId==first.spellId and returned.elementalProfile.baseSkill==25)
            end
        else
            assert(#reflectedHits==0 and #guarded.hits>=2)
            assert(guarded.hits[2].wardChecked and guarded.hits[2].wardBroke==(mode=='break'))
            if def.dotDuration then assert(guarded.api.engineHandlers.onSave().jolts.player)
            else assert(guarded.health.current<1000)end
        end
    end
end
wardHandler=nil -- Remaining geometry/absorption cases have no protected actor.
assert(skillReads==0 and xp==0)
-- Source identity survives authority finish and keeps fixed skill while flat
-- perks remain live through the existing collision rules.
allPerks(false);skillReads=0
local v=victim('late-perks',0,100,{})
setup(v);cast('requiem_firebolt');allPerks(true);skill=175;step(.05)
near(v.hits[1].damage,25*1.1125);assert(skillReads==0)
-- Existing area visibility, allegiance and chain ordering are reused.
allPerks(true)
local a,b,behind=victim('a',0,140),victim('neutral',100,160),victim('behind',0,340)
b.hostile=false
local wall={id='wall',kind='wall',position=vec(0,260,105),isValid=function()return true end}
setup(a,b,behind,wall,player);cast('requiem_fireball');step(.05)
assert(#a.hits==1 and #b.hits==1 and #behind.hits==0)
near(a.hits[1].damage,40*1.1125)
local c1,c2,c3,c4=victim('c1',0,140),victim('c2',100,180),victim('c3',200,220),victim('c4',300,260)
setup(c4,c2,c1,c3);cast('requiem_chain_lightning')
for _=1,20 do step(.02)end
assert(table.concat(hitOrder,',')=='c1,c2,c3,c4')
for _,o in ipairs({c1,c2,c3,c4})do assert(#o.hits==1);near(o.hits[1].resourceDamage,20*1.1125)end
-- One absorption outcome cancels physical, elemental, linked resource and
-- future Jolt/Burning together, through the unchanged victim-local resolver.
for _,id in ipairs(attacks)do
    local absorbed=victim('absorbed-'..id,0,100,{spellabsorption=100})
    absorbed.magicka.current=10
    setup(absorbed);cast(id);for _=1,15 do step(.02)end
    near(absorbed.health.current,1000);near(absorbed.fatigue.current,1000)
    local expected=10
    for _,hit in ipairs(absorbed.hits)do expected=expected+hit.absorptionMagicka end
    near(absorbed.magicka.current,expected);assert(expected>10)
    local state=absorbed.api.engineHandlers.onSave();assert(not state.burning and next(state.jolts)==nil)
end
-- Refund all pre-dispatch aim/API/config/identity failures. A paid source is
-- still exact-copy authority; neither numeric skill metadata nor record spoof
-- can authorize an attack.
local fire=assert(scrollRules.bySpell('requiem_firebolt'))
local function rejection(edit,def)
    def=def or fire
    setup(victim('rejected',0,100));local source=acquire(def,3);local beforeRefunds=refunds
    local candidate={kind='scroll',recordId=source.recordId,token=source.token}
    local args={id=def.spellId,source=candidate}
    local restore=edit(candidate,args)
    local ok,value=pcall(client.interface.release,args.id,false,args.costToken,args.source)
    assert(not ok or value==false)
    if restore then restore()end
    finish(source);assert(refunds==beforeRefunds+1)
    step(.1);assert(#hitOrder==0,'preflight queued a rejected scroll')
end
rejection(function(s)s.kind='spell'end)
rejection(function(s)s.token='forged'end)
rejection(function(s)s.recordId='unknown'end)
rejection(function(s,a)a.id='requiem_icy_shard'end)
rejection(function(s,a)a.costToken='reservation'end)
rejection(function(s)s.recordId=balance.channelScrolls.fireCloak.recordId end)
rejection(function()failAim=true;return function()failAim=false end end)
rejection(function()local old=I.RequiemChannelScrolls;I.RequiemChannelScrolls=nil;return function()I.RequiemChannelScrolls=old end end)
rejection(function()local old=transport.emitBolt;transport.emitBolt=nil;return function()transport.emitBolt=old end end)
rejection(function()local old=balance.destructionStreams.ownedDelivery.enabled;balance.destructionStreams.ownedDelivery.enabled=false;return function()balance.destructionStreams.ownedDelivery.enabled=old end end)
rejection(function()local old=selector.interface.consumeRelease;selector.interface.consumeRelease=function()return false end;return function()selector.interface.consumeRelease=old end end)
for _,value in ipairs({-1,math.huge,'25'})do
    rejection(function()
        local old=balance.channelScrolls.effectiveSkill;balance.channelScrolls.effectiveSkill=value
        return function()balance.channelScrolls.effectiveSkill=old end
    end,assert(scrollRules.bySpell('requiem_lightning_bolt')))
end
-- The copy remains spent on wall/miss, later native ray errors, timeout, or
-- current load; transient projectiles never resume/replay from a saved cast.
setup(wall);local beforeRefunds=refunds;cast('requiem_firebolt');step(.2);assert(refunds==beforeRefunds)
setup();cast('requiem_firebolt');failRay=true
assert(not pcall(step,.2));failRay=false;assert(refunds==beforeRefunds)
setup();cast('requiem_firebolt');client.engineHandlers.onUpdate(20);assert(refunds==beforeRefunds)
local reloadVictim=victim('reload',0,100,{})
setup(reloadVictim);cast('requiem_firebolt');client.engineHandlers.onLoad();step(.2)
assert(#reloadVictim.hits==0 and refunds==beforeRefunds)
assert(xp==0)
-- Ordinary helper and attacks retain actual school scaling and empowerment.
allPerks(true);skill=100;skillReads=0
local ordinary=victim('ordinary',0,100,{})
setup(ordinary)
I.RequiemSpellNoise.emitCast=function()noise=noise+1 end
client.interface.release('requiem_firebolt',true);step(.05)
near(ordinary.hits[1].damage,25*2*1.30)
assert(ordinary.hits[1].spellId=='requiem_firebolt_empowered_bolt' and skillReads>0)
report('PASS: seven actual paid Destruction projectiles; fixed25 payload/perks/Burning/Jolt/physical/resources; authority/refunds/replay; existing Ward/Mirror/AoE/chain/absorption/load; public-ID preflight and ordinary scaling')
