-- Actual shared local Ward owner: NPC/biped Creature, real common cost/profile
-- helpers and public engine-service mocks. Native gameplay remains UNTESTED.
local function copy(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=copy(x)end;return t end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:normalize()return self end
local original=require('scripts.Requiem.balance_config')
local function fixture(kind)
    local f={kind=kind,fingerPoses={},states={},poses={},cancels={},messages=0,mp={current=1000,base=1000,modifier=0},
        health={current=50,base=100,modifier=0},perks={},effects={},skill=100,baseSkill=75,magicSkill=75,
        ready=false,menu=nil,paid=0,staffHeld=true,staffStops=0,controls=0,imports={},equipment={}}
    local balance=copy(original);f.balance=balance
    balance.reflectChannel.visuals={enabled=false,sustainAura=false,firstPersonHandSustain=false,thirdPersonHandSustain=false}
    balance.reflectChannel.debugLogging=false;balance.reflectChannel.showLifecycleMessages=true
    balance.reflectChannel.testBootstrap.enabled=false
    local types={Actor={},Player={},NPC={},Creature={},Armor={},Clothing={},Static={}}
    for _,name in ipairs({'Player','NPC','Creature'})do
        local t=types[name];t.objectIsInstance=function(a)return a and a.type==t end
    end
    local actor={id='ward-'..kind,recordId='test-'..kind,type=types[kind=='Animal'and'Creature'or kind],enabled=true,
        position=vec(10,20,30),rotation=setmetatable({},{__mul=function(_,v)return vec(v.y,-v.x,v.z)end}),
        controls={use=42},ATTACK_TYPE={NoAttack=0},isValid=function(a)return a.valid~=false end}
    actor.object=actor;f.actor=actor
    local Actor=types.Actor
    Actor.objectIsInstance=function(a)return a and a.type~=nil end
    Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,LeftRing=3,RightRing=4,Helmet=5,Cuirass=6,Greaves=7,
        Boots=8,LeftPauldron=9,RightPauldron=10,LeftGauntlet=11,RightGauntlet=12}
    Actor.STANCE={Weapon=1,Spell=2}
    Actor.getEquipment=function(_,slot)return slot and f.equipment[slot]or f.equipment end
    Actor.getStance=function()return Actor.STANCE.Weapon end
    Actor.isDead=function()return f.dead==true end
    Actor.canMove=function()return not f.immobile end
    Actor.spells=function()return{remove=function(_,id)assert(id==balance.reflectChannel.guardSpellId)end}end
    Actor.stats={dynamic={magicka=function()return f.mp end,health=function()return f.health end},
        attributes={intelligence=function()return{modified=30}end}}
    Actor.activeEffects=function()return{getEffect=function(_,id)
        local value=f.effects[id];return value and{magnitude=value}or nil
    end}end
    types.NPC.stats={skills={mysticism=function()
        assert(actor.type~=types.Creature,'Creature must use its own magicSkill');return{modified=f.skill,base=f.baseSkill}
    end}}
    types.Creature.record=function(a)return{isBiped=kind~='Animal',magicSkill=f.magicSkill}end
    types.Player.CONTROL_SWITCH={Fighting=1}
    types.Player.getControlSwitch=function()assert(kind=='Player');return true end
    types.Player.setControlSwitch=function()assert(kind=='Player');f.controls=f.controls+1 end
    types.Armor.TYPE={Shield=1};types.Armor.objectIsInstance=function(a)return a and a.armor==true end
    types.Armor.record=function(a)return a.record end
    types.Clothing.TYPE={Ring=8};types.Clothing.objectIsInstance=function(a)return a and a.clothing==true end
    types.Clothing.record=function(a)return a.record end
    types.Static.record=function()return nil end
    local records={}
    for _,id in ipairs({'requiem_arcane_ward_1','requiem_arcane_ward_2','requiem_shalidors_mirror'})do records[id]={id=id,cost=1}end
    local core={magic={effects={records={}},spells={records=records},enchantments={records={}},ENCHANTMENT_TYPE={ConstantEffect=3}},
        isWorldPaused=function()return f.paused==true end,l10n=function()return function(k)return k end end,
        sound={playSound3d=function()end,playSoundFile3d=function()end}}
    -- Keep GameObject identities intact across the engine-message boundary.
    core.sendGlobalEvent=function(name,data)
        assert(name=='RequiemReflectChannelState');assert(data.actor==actor and data.player==actor)
        f.states[#f.states+1]=data
    end
    f.core=core
    local I={RequiemActorPerks={isActive=function(id)return f.perks[id]==true end,
        hasMagicMastery=function(school,rank)return f.perks['requiem.'..school..'.'..rank]==true end},
        RequiemPerks={isActive=function()error('ActorPerks must have priority')end},
        RequiemGuard={isWardReady=function()return f.ready end,getState=function()return f.ready and'READY'or'IDLE'end,
            lowerGuard=function()f.ready=false;f.lowered=(f.lowered or 0)+1 end},
        AnimationController={playBlendedAnimation=function(group,options)
            if group:match('^requiemcast_hold_')then
                if f.skipAnimation then options.skip=true;return end
                assert(options.blendMask==4 or options.blendMask==8 or options.blendMask==12)
                assert(options.priority[1]==1 and not options.priority[2])
                f.fingerGroup=group;f.fingerLoops=options.loops
                f.fingerPoses[#f.fingerPoses+1]=group;return
            end
            f.poses[#f.poses+1]={group=group,options=options}
            if f.skipAnimation then options.skip=true;return end
            if group:find('requiemcastward',1,true)~=nil then f.poseAlive=true end
        end}}
    if kind=='Player'then I.UI={getMode=function()return f.menu end}
    else I.UI={getMode=function()error('NPC must not read player menus')end}end
    local animation={BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},PRIORITY={Block=8,Hit=6,WeaponLowerBody=1},BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14,All=2},
        hasAnimation=function()return not f.offscreen end,
        removeVfx=function()f.vfxRemovals=(f.vfxRemovals or 0)+1 end,
        hasGroup=function(_,group)return not f.noAnimation and(group:find('requiemcastward',1,true)~=nil or group:match('^requiemcast_hold_') or group=='hit1')end,
        cancel=function(_,group)if group==f.fingerGroup then f.fingerGroup=nil;return end;f.cancels[#f.cancels+1]=group;if group:find('requiemcastward',1,true)~=nil then f.poseAlive=false end end,
        getCurrentTime=function(_,group)if group==f.fingerGroup then return 401 end;return group:find('requiemcastward',1,true)~=nil and f.poseAlive and not f.animationLost and .8 or-1 end,
        getSpeed=function(_,group)return group==f.fingerGroup and 1 or 0 end,
        getLoopCount=function(_,group)return group==f.fingerGroup and f.fingerLoops or 0 end,
        getActiveGroup=function()return f.fingerGroup end,
        getTextKeyTime=function(_,key)return key:match(': (.*)')=='stop' and 402.4 or 400 end,
        setSpeed=function(_,group,speed)assert(group:find('requiemcastward',1,true)~=nil and speed==0);if f.speedFailure then error('lost speed binding')end end}
    if kind=='Player'then I.RequiemChannelAnimation={start=function()f.playerPose=true;return true end,
        stop=function()f.playerPose=false;return true end}end
    local modules={['scripts.Requiem.balance_config']=balance,['openmw.types']=types,['openmw.self']=actor,
        ['openmw.interfaces']=I,['openmw.core']=core,['openmw.animation']=animation,
        ['openmw.util']={vector3=vec,vector2=function()return{}end},['openmw.vfs']={fileExists=function()return false end},
        ['scripts.Requiem.armor_weight']={},['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}}
    if kind=='Player'then
        modules['openmw.ui']={showMessage=function()f.messages=f.messages+1 end}
        modules['openmw.async']={callback=function(_,fn)return fn end}
        modules['openmw.input']={bindAction=function(_,fn)f.use=fn end}
        modules['openmw.camera']={MODE={ThirdPerson=2},getMode=function()return 1 end,
            viewportToWorldVector=function()return vec(0,1,0)end,getPosition=function()return vec(1,2,3)end}
    end
    local env=setmetatable({},{__index=_G})
    local function loadModule(name)
        if modules[name]~=nil then return modules[name]end
        if name:find('openmw.',1,true)==1 then error('Forbidden actor import: '..name)end
        local path=name:gsub('%.','/')..'.lua';local fn=assert(loadfile(path));setfenv(fn,env)
        local value=fn();modules[name]=value;return value
    end
    env.require=function(name)
        f.imports[name]=true
        return loadModule(name)
    end
    local fn=assert(loadfile('scripts/Requiem/reflect_channel_player.lua'));setfenv(fn,env)
    f.owner=fn();f.api=f.owner.interface;f.I=I;f.load=loadModule;f.types=types
    if f.owner.engineHandlers.onInit then f.owner.engineHandlers.onInit()end
    function f.tick(dt)if f.owner.engineHandlers.onUpdate then f.owner.engineHandlers.onUpdate(dt)end end
    function f.start(provider,empowered)return f.api.setExternalActive(true,'actor-explicit',provider,{empowered=empowered})end
    function f.stop(provider)return f.api.setExternalActive(false,'actor-stop',provider)end
    function f.ring()
        local p=balance.blockingWards.profiles.warlockBlock
        local item={id='ring-'..#f.states,recordId=p.recordId,count=1,clothing=true,parentContainer=actor,
            record={type=8,enchant=p.enchantmentId},isValid=function(a)return a.valid~=false end}
        core.magic.enchantments.records[p.enchantmentId]={type=3};f.equipment[3]=item;return item
    end
    return f
end

for _,kind in ipairs({'NPC','Creature'})do
    local f=fixture(kind);local api=f.api
    local removals=f.vfxRemovals
    f.offscreen=true;f.owner.engineHandlers.onLoad();assert(f.vfxRemovals==removals)
    f.offscreen=false
    assert(f.owner.engineHandlers.onFrame==nil,kind..' cannot register a player frame handler')
    assert(not api.isActive()and#f.poses==0,'No AI activation')
    f.mp.current=0;assert(not f.start('ward'));f.mp.current=1000
    local improved='requiem.mysticism.improved_wards'
    for _,provider in ipairs({'ward','ward2','reflect'})do
        f.perks[improved]=true;f.perks['requiem.mysticism.novice']=true;f.perks['requiem.mysticism.adept']=true;f.perks['requiem.mysticism.master']=true
        for _,empowered in ipairs({false,true})do
            assert(f.start(provider,empowered));f.tick(0);assert(api.isActive()and f.fingerGroup)
            local p=f.states[#f.states].snapshot;local skill=kind=='Creature'and 75 or 100
            local t=(skill-50)/50;local base=provider=='ward'and 20 or provider=='ward2'and 60 or 200
            near(p.skill,skill);near(p.maxPower,base*(1.15+.20*t)*(empowered and 1.5 or 1))
            near(p.refundFraction,.10+.15*t);near(api.getPhysicalDamageReductionPercent(),empowered and(provider=='ward'and 65 or 80)or(provider=='ward'and 50 or provider=='ward2'and 65 or 75))
            local baseRate=provider=='ward'and 12 or provider=='ward2'and 20 or 8
            local rate=baseRate*(1-(.05+.10*t))*(empowered and 1.5 or 1)*.45
            near(p.upkeep,rate)
            local before=f.mp.current;f.tick(.25);near(f.mp.current,before-rate*.25)
            assert(f.stop(provider)and not api.isActive()and not f.fingerGroup)
        end
    end
    assert(f.controls==0 and f.messages==0)
    for _,name in ipairs({'openmw.camera','openmw.ui','openmw.async','openmw.input'})do assert(not f.imports[name],name)end
    assert(f.states[#f.states].direction.x==1 and f.states[#f.states].origin.z==30+f.balance.reflectChannel.actorOriginHeight)
    assert(f.poses[1].group:find('requiemcastward',1,true)~=nil and f.poses[1].options.speed==0 and f.poses[1].options.startKey=='ready')
    assert(#f.cancels>0 and f.actor.controls.use==0)
    -- Source-independent upkeep is live; potency/perk scaling is a start snapshot.
    f.perks={};f.mp.current=1000;assert(f.start('ward'));f.tick(0)
    near(f.states[#f.states].snapshot.maxPower,20)
    f.perks[improved]=true;f.skill=50;f.magicSkill=100;f.tick(.1);near(f.states[#f.states].snapshot.maxPower,20)
    f.owner.eventHandlers.RequiemWardMagickaRefund({amount=25});near(f.mp.current,1000)
    f.mp.current=1;f.tick(1);assert(not api.isActive()and f.mp.current==0)
    for _,fps in ipairs({30,60,144})do
        f.mp.current=1000;f.perks={};assert(f.start('ward2'));f.tick(0)
        for _=1,fps do f.tick(1/fps)end
        near(f.mp.current,980);f.stop('ward2')
    end
    -- Break lockout stops the pose and requires an explicit later request.
    f.mp.current=100;assert(f.start('reflect'));f.tick(0)
    f.owner.eventHandlers.RequiemReflectWardBreak({provider='ward',lockoutSeconds=1})
    assert(api.isActive(),'Late different-provider break must be ignored')
    f.owner.eventHandlers.RequiemReflectWardBreak({provider='reflect',lockoutSeconds=1})
    assert(not api.isActive()and not f.start('reflect'));f.tick(1.1);assert(not api.isActive())
    assert(f.start('reflect'));f.tick(0);assert(api.isActive())
    f.owner.engineHandlers.onLoad();assert(not api.isActive()and not api.isRequested());f.tick(.1);assert(not api.isActive())
    -- Each live invalidation ends ordinary protection; no actor-auto restart.
    for _,field in ipairs({'dead','immobile','paused'})do
        f.mp.current=100;assert(f.start('ward'));f.tick(0);f[field]=true;f.tick(.1)
        assert(not api.isActive());f[field]=false;f.tick(.1);assert(not api.isActive())
    end
    assert(f.start('ward'));f.tick(0);f.actor.enabled=false;f.tick(.1);assert(not api.isActive());f.actor.enabled=true
    assert(f.start('ward'));f.tick(0);f.effects.silence=1;f.tick(.1);assert(not api.isActive()and not f.start('ward'));f.effects.silence=nil
    assert(f.start('ward'));f.tick(0);f.balance.reflectChannel.enabled=false;f.tick(.1);assert(not api.isActive());f.balance.reflectChannel.enabled=true
    assert(f.start('ward'));f.tick(0);f.owner.engineHandlers.onInactive();assert(not api.isActive())
    for _,field in ipairs({'animationLost','speedFailure'})do
        assert(f.start('ward'));f.tick(0);local before=f.mp.current;f[field]=true;f.tick(.1)
        assert(not api.isActive()and not api.isRequested());near(f.mp.current,before);f[field]=false
    end
    -- Actual equipped reflection still requires Guard, not merely the ring.
    local ring=f.ring();f.mp.current=0;f.effects.silence=1;f.tick(.1);assert(not api.isActive())
    f.ready=true;f.tick(.1);assert(api.isActive()and api.getProvider()=='warlockBlock')
    near(api.getPhysicalDamageReductionPercent(),0);near(f.mp.current,0)
    assert(not f.start('warlockBlock'),'Caller cannot forge an equipment activation')
    assert(not f.stop('reflect'),'Late ordinary stop cannot cancel ring')
    f.ready=false;f.tick(.1);assert(not api.isActive())
    f.ready=true;f.tick(.1);assert(api.isActive());f.equipment[3]=nil;f.tick(.1);assert(not api.isActive())
    f.ring();f.tick(.1);assert(api.isActive());f.effects.silence=nil;f.mp.current=100
    assert(f.start('ward'));f.tick(.1);assert(api.getProvider()=='ward'and not f.ready and f.lowered>0)
    f.owner.engineHandlers.onLoad();f.ready=false;f.tick(.1);assert(not api.isActive())
    -- Fixed artifacts stay behind actual paid staff-source authority.
    local s={kind='staff',token='paid-current',recordId=f.balance.staffTest.hasedoki.recordId}
    local function staffStart(source)return api.setExternalActive(true,'staff-paid','hasedoki',{castSource=source or s})end
    assert(not staffStart(),'No actor staff owner means no free fallback')
    f.I.RequiemStaffCasting={isActiveSource=function(source)return f.staffHeld and source.token==s.token and source.recordId==s.recordId end,
        consumePaidTime=function()local credit=f.paid;f.paid=0;return credit end,
        onChannelStopped=function(source)assert(source.token==s.token);f.staffStops=f.staffStops+1 end}
    assert(not staffStart());assert(not staffStart({kind='staff',token='old',recordId=s.recordId}))
    f.paid=.1;f.effects.silence=1;f.mp.current=0;assert(staffStart());f.tick(.05);assert(api.isActive());near(f.mp.current,0)
    assert(not api.setExternalActive(false,'late','hasedoki',{castSource={kind='staff',token='old',recordId=s.recordId}}))
    f.staffHeld=false;f.tick(.01);assert(not api.isActive()and f.staffStops==1)
end

local animal=fixture('Animal');assert(not animal.start('ward'));animal.ring();animal.ready=true;animal.tick(.1);assert(not animal.api.isActive())
assert(next(animal.owner.engineHandlers)==nil and next(animal.owner.eventHandlers)==nil)
for _,name in ipairs({'scripts.Requiem.magic_cost_rules','scripts.Requiem.staff_profiles','scripts.Requiem.blocking_ward_sources',
    'scripts.Requiem.balance_config','openmw.animation','openmw.core','openmw.interfaces','openmw.util','openmw.vfs'})do
    assert(not animal.imports[name],'Animal loaded '..name)
end
local missing=fixture('NPC');missing.noAnimation=true;assert(missing.start('ward'));missing.tick(.1)
assert(not missing.api.isActive()and not missing.api.isRequested());near(missing.mp.current,1000)
local skipped=fixture('NPC');skipped.skipAnimation=true;assert(skipped.start('ward'));skipped.tick(.1)
assert(not skipped.api.isActive()and not skipped.api.isRequested());near(skipped.mp.current,1000)
local player=fixture('Player');assert(player.start('ward'));player.owner.engineHandlers.onFrame();assert(player.api.isActive()and player.playerPose)
assert(player.imports['openmw.camera']and player.imports['openmw.input']and player.imports['openmw.ui'])
assert(player.states[#player.states].origin.x==1 and player.states[#player.states].direction.y==1)
assert(player.controls>0 and player.use(nil,true)==false);player.stop('ward');assert(player.use(nil,true)==true)
print('PASS: actual shared NPC/biped Creature Ward I/II/Mirror owner, real cost/mastery/perk/skill snapshot, upkeep/DR/refund/exhaustion/break/explicit lifecycle, no Player-only imports, body origin/native pose, Guard/ring/paid-staff provenance and no AI activation; animal exclusion and Player camera/input parity')
