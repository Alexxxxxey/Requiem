-- Real victim ownership/rules/lifecycle with an asynchronous native spell queue.
local rawPrint=print
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_calm_touch'
local def=balance.illusion.controls[id]
assert(def and def.kind=='calm')
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b))end
local vmeta={}
local function vector(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vmeta)end
vmeta.__add=function(a,b)return vector(a.x+b.x,a.y+b.y,a.z+b.z)end
vmeta.__sub=function(a,b)return vector(a.x-b.x,a.y-b.y,a.z-b.z)end
vmeta.__mul=function(a,b)if type(a)=='number'then a,b=b,a end;return vector(a.x*b,a.y*b,a.z*b)end
vmeta.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    length2=function(a)return a.x*a.x+a.y*a.y+a.z*a.z end,
    dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end}
local function fixture(options)
    options=options or {};balance.illusion.enabled=true
    local id=options.spellId or id
    local def=assert(balance.illusion.controls[id])
    local payloadDefs,records={},{}
    for _,control in pairs(balance.illusion.controls) do
        for _,payload in ipairs({control.humanoidPayloadId,control.creaturePayloadId,control.playerPayloadId}) do
            payloadDefs[payload]=control;records[payload]={}
        end
    end
    local f={sources={},queue={},events={},globals={},xp={},adds=0,nativeSerial=0,removes={},aiRemoves={},aiStarts=0,
        paused=false,rolls=0,calmed=false,aiEnabled=true}
    local kinds={player={},npc={},creature={}}
    local cell={isExterior=false,isInSameSpace=function()return true end}
    local function actor(kind,recordId)
        local a={id=recordId,recordId=recordId,type=kinds[kind],kind=kind,cell=cell,
            position=vector(0,0),rotation={getYaw=function()return 0 end},
            controls={movement=0,sideMovement=0,yawChange=0,jump=false,use=0,run=false,sneak=false,pitchChange=0},
            level={current=5},health={current=100},magicka={base=100,current=80},fatigue={base=100,modifier=0,current=100},
            fight={base=90,modifier=0},flee={base=0,modifier=0},paralyze=0,disposition=25,crimeId=17,dead=false,effects={}}
        a.object=a;a.isValid=function()return true end
        a.enableAI=function(_,value)f.aiEnabled=value end
        a.sendEvent=function(_,event,data)
            f.events[#f.events+1]={event=event,data=data}
            if event=='RequiemIllusionEffectTimeXp'then f.xp[#f.xp+1]=data.totalSeconds end
        end
        for _,stat in ipairs({a.fight,a.flee}) do
            setmetatable(stat,{__index=function(s,key)if key=='modified'then return s.base+s.modifier end end})
        end
        return a
    end
    f.player=actor('player','player');f.player.position=vector(0,100)
    f.victim=actor(options.kind or 'npc',options.recordId or 'ordinary_npc')
    -- stats.cpp caches a Lua write, then commits it with both dynamic-stat
    -- bounds disabled. Native CharacterController reads the committed value.
    f.rawFatigue=100;f.statWrites={}
    local fatigue=f.victim.fatigue
    fatigue.current=nil
    setmetatable(fatigue,{__index=function(s,key)
        if key=='current' then return f.cachedFatigue~=nil and f.cachedFatigue or f.rawFatigue end
        if key=='modified' then return s.base+s.modifier end
    end,__newindex=function(s,key,value)
        if key=='current' then
            if f.fatigueReadOnly then error('native Fatigue setter unavailable') end
            if f.cachedFatigue==nil and f.delayedActions then
                -- First cached stat schedules one StatUpdateAction. A later
                -- Actor._onHit action follows it in the native action queue.
                f.delayedActions[#f.delayedActions+1]=function()f.commitFatigue()end
            end
            f.cachedFatigue=value;f.statWrites[#f.statWrites+1]=value
        else rawset(s,key,value)end
    end})
    f.commitFatigue=function()
        if f.cachedFatigue~=nil then f.rawFatigue=f.cachedFatigue;f.cachedFatigue=nil end
    end
    f.nativeSetFatigue=function(value)f.commitFatigue();f.rawFatigue=value end
    f.nativeFatigueDelta=function(delta)f.commitFatigue();f.rawFatigue=f.rawFatigue+delta end
    f.victim.nativeType=options.nativeType or 'ordinary';f.victim.model=options.model or ''
    f.victim.effects.vampirism=options.vampirism
    f.packages={{type='Follow',target=f.player},{type='Travel'},{type='Pursue'},{type='Combat',target=f.player}}
    local active=f.sources
    active.add=function(_,params)
        f.adds=f.adds+1;f.lastAdd=params;f.queue[#f.queue+1]={add=params}
        if f.addFault then error('queued add failure')end
    end
    active.remove=function(_,sourceId)
        f.removes[#f.removes+1]=sourceId;f.queue[#f.queue+1]={remove=sourceId}
    end
    active.isSpellActive=function(_,spellId)
        for _,source in pairs(active)do if type(source)=='table'and source.id==spellId then return true end end
        return false
    end
    f.flush=function()
        local queued=f.queue;f.queue={}
        for _,action in ipairs(queued)do
            if action.remove then
                local old=active[action.remove]
                if old then
                    f.victim.fight.modifier=f.victim.fight.modifier+(old.calm or 0)-(old.frenzy or 0)
                    f.victim.flee.modifier=f.victim.flee.modifier-(old.fear or 0)
                    f.victim.paralyze=f.victim.paralyze-(old.paralyze or 0)
                    active[action.remove]=nil
                end
            else
                local params=action.add;f.nativeSerial=f.nativeSerial+1
                local sourceId='native-'..tostring(f.nativeSerial)..'-'..tostring(#f.removes)
                assert(not active[sourceId],'native source IDs must be unique')
                local native=assert(payloadDefs[params.id])
                local calm=native.kind=='calm' and native.nativeMagnitude or 0
                local fear=native.kind=='fear' and native.nativeMagnitude or 0
                local frenzy=native.kind=='frenzy' and native.nativeMagnitude or 0
                -- Sleep now queues an inert ownership marker. Native Fatigue
                -- underflow owns immobilization, independently of this source.
                local paralyze=0
                if native.kind=='courage' then fear=-native.nativeMagnitude end -- Rally owns a negative Flee delta.
                active[sourceId]={id=params.id,activeSpellId=sourceId,caster=params.caster,
                    effects={{durationLeft=native.nativeDurationSeconds or native.maxDurationSeconds or native.durationSeconds}},calm=calm,fear=fear,frenzy=frenzy,paralyze=paralyze}
                f.victim.fight.modifier=f.victim.fight.modifier-calm+frenzy
                f.victim.flee.modifier=f.victim.flee.modifier+fear
                f.victim.paralyze=f.victim.paralyze+paralyze
            end
        end
    end
    package.loaded['openmw.self']=f.victim
    package.loaded['openmw.core']={isWorldPaused=function()return f.paused end,
        getSimulationTime=function()return 0 end,getGameTime=function()return 43200 end,magic={spells={records=records}},
        sendGlobalEvent=function(event,data)f.globals[#f.globals+1]={event=event,data=data}end}
    local types={Player=kinds.player,NPC=kinds.npc,Creature=kinds.creature,Actor={}}
    types.Player.objectIsInstance=function(a)return a.kind=='player'end
    types.NPC.objectIsInstance=function(a)return a.kind=='npc'or a.kind=='player'end
    types.Creature.objectIsInstance=function(a)return a.kind=='creature'end
    types.Actor.objectIsInstance=function(a)return a.kind~=nil end
    types.Creature.TYPE={Undead='undead',Daedra='daedra',Humanoid='humanoid'}
    types.NPC.record=function(a)return {id=a.recordId,name=a.recordId,class='commoner'}end
    types.Creature.record=function(a)return {id=a.recordId,name=a.recordId,type=a.nativeType,model=a.model}end
    types.Actor.isDead=function(a)return a.dead end
    types.Actor.canMove=function(a)return not a.dead and not a.incapacitated and (a.paralyze or 0)<=0 end
    types.NPC.isWerewolf=function(a)return a.werewolf==true end
    types.Actor.isInActorsProcessingRange=function(a)return a.inProcessing~=false end
    types.Actor.activeSpells=function(a)assert(a==f.victim);return active end
    types.Actor.activeEffects=function(a)return {getEffect=function(_,effect)
        return {magnitude=(a.effects[effect]or 0)+(effect=='paralyze' and (a.paralyze or 0) or 0)}end}end
    types.Actor.spells=function()return {}end
    types.Actor.getCurrentSpeed=function()return 0 end
    types.Actor.STANCE={Nothing=0,Weapon=1};types.Actor.setStance=function()end
    types.Actor.stats={level=function(a)return a.level end,ai={fight=function(a)return a.fight end,flee=function(a)return a.flee end},dynamic={
        health=function(a)return a.health end,magicka=function(a)return a.magicka end,fatigue=function(a)return a.fatigue end}}
    types.NPC.stats={skills={illusion=function()return {base=0}end}}
    package.loaded['openmw.types']=types
    local interfaces={Combat={ATTACK_SOURCE_TYPES={Magic='magic'}},
        RequiemStealthObserver={setControlSuppressed=function(value)f.calmed=value end},
        RequiemNpcCasting={cancelCast=function()f.cancelled=true end},AI={
        getTargets=function(kind)local result={};for _,p in ipairs(f.packages)do
            if p.type==kind and p.target then result[#result+1]=p.target end end;return result end,
        removePackages=function(kind)
            assert(kind=='Combat','Calm must preserve routine/arrest AI')
            f.aiRemoves[#f.aiRemoves+1]=kind
            for i=#f.packages,1,-1 do if f.packages[i].type==kind then table.remove(f.packages,i)end end
        end,
        startPackage=function(p)f.aiStarts=f.aiStarts+1;f.packages[#f.packages+1]=p end}}
    package.loaded['openmw.interfaces']=interfaces
    -- Public AnimationController hooks run before skip/native play. The native
    -- backend ignores startPoint when the same group already has an instance;
    -- Paralyze also freezes its clock. Pose tests opt in to available text keys.
    local animation={PRIORITY={Default=0,Knockdown=9,Death=10},
        BLEND_MASK={All=15,UpperBody=14},BONE_GROUP={LowerBody=0,Torso=1,LeftArm=2,RightArm=3},
        groups={},active={},plays={},cancels={},speeds={},ignoredStartPoints=0,textKeys={},keyEvents={}}
    if options.pose then
        for _,group in ipairs({'knockout','knockout2','knockdown','knockdown2','death1'}) do
            animation.groups[group]={start=10,['loop start']=10.6,['loop stop']=11.4,stop=12}
        end
    end
    local playHandlers,endHandlers={},{}
    f.resetAnimationHandlers=function()
        for n=#playHandlers,1,-1 do playHandlers[n]=nil end
        for n=#endHandlers,1,-1 do endHandlers[n]=nil end
    end
    local function fireEnded(group,old)
        for _,handler in ipairs(endHandlers)do
            handler(group,{startKey=old.options.startKey,stopKey=old.options.stopKey,
                time=old.time,completion=old.completion or 0})
        end
    end
    animation.hasGroup=function(a,group)assert(a==f.victim);return animation.groups[group]~=nil end
    animation.getTextKeyTime=function(a,key)
        assert(a==f.victim);local group,text=key:match('^(.-): (.*)$')
        return animation.groups[group] and animation.groups[group][text] or nil
    end
    animation.isPlaying=function(a,group)assert(a==f.victim);return animation.active[group] and animation.active[group].playing==true or false end
    animation.getCurrentTime=function(a,group)assert(a==f.victim);return animation.active[group] and animation.active[group].time or nil end
    animation.getActiveGroup=function(a,bone)
        assert(a==f.victim);local chosen,priority
        for _,entry in pairs(animation.active)do
            local mask=entry.options.blendMask or animation.BLEND_MASK.All
            local value=type(entry.options.priority)=='table' and entry.options.priority[bone] or entry.options.priority
            value=value or animation.PRIORITY.Default
            if math.floor(mask/2^bone)%2==1 and (not priority or value>priority
                or value==priority and entry.serial>chosen.serial) then chosen,priority=entry,value end
        end
        return chosen and chosen.group or nil
    end
    animation.getSpeed=function(a,group)assert(a==f.victim);return animation.active[group] and animation.active[group].speed end
    animation.setSpeed=function(a,group,speed)
        assert(a==f.victim);local active=assert(animation.active[group]);active.speed=speed
        animation.speeds[#animation.speeds+1]={group=group,speed=speed}
    end
    animation.cancel=function(a,group)
        assert(a==f.victim);animation.cancels[#animation.cancels+1]={group=group,instance=animation.active[group]}
        local old=animation.active[group];animation.active[group]=nil;if old then fireEnded(group,old)end
    end
    animation.clearAnimationQueue=function()error('Illusion must preserve foreign queued animations')end
    animation.playQueued=function()error('Sleep pose must use the public blended interface')end
    interfaces.AnimationController={
        addPlayBlendedAnimationHandler=function(handler)playHandlers[#playHandlers+1]=handler end,
        addAnimationEndedHandler=function(handler)endHandlers[#endHandlers+1]=handler end,
        playBlendedAnimation=function(group,opts)
            for _,handler in ipairs(playHandlers)do if handler(group,opts)==false then break end end
            if f.animationSkip then opts.skip=true end
            if opts.skip then return end
            if f.animationFault then error('native blended animation failure')end
            local keys=assert(animation.groups[group],'unavailable animation group')
            local first,last=assert(keys[opts.startKey or 'start']),assert(keys[opts.stopKey or 'stop'])
            local old=animation.active[group]
            if old then
                if opts.startPoint then animation.ignoredStartPoints=animation.ignoredStartPoints+1 end
                old.options.priority=opts.priority or animation.PRIORITY.Default
                animation.plays[#animation.plays+1]=old;return
            end
            local current=first+(last-first)*(opts.startPoint or 0)
            local instance={options=opts,time=current,speed=opts.speed or 1,group=group,
                playing=current<last,serial=#animation.plays+1}
            animation.active[group]=instance
            animation.plays[#animation.plays+1]=instance
            -- Native play initializes at lower_bound(time): exact-time keys
            -- only. Speed0 runAnimation uses upper_bound(time), so cannot
            -- re-emit an initialized key under either dt0 or normal dt.
            if instance.playing then for _,key in ipairs(animation.textKeys[group] or {})do
                if math.abs(key.time-current)<1e-8 then
                    animation.keyEvents[#animation.keyEvents+1]={group=group,key=key.key,time=current}
                end
            end end
        end}
    f.foreignAnimation=function(group,opts)
        interfaces.AnimationController.playBlendedAnimation(group,opts or {startKey='start',stopKey='stop',speed=1})
        return animation.active[group]
    end
    f.advanceAnimations=function(dt)
        if f.paused or f.victim.paralyze>0 then return end
        for group,entry in pairs(animation.active)do
            local previous=entry.time;entry.time=entry.time+entry.speed*dt
            if entry.playing and entry.speed>0 then for _,key in ipairs(animation.textKeys[group] or {})do
                if key.time>previous and key.time<=entry.time then
                    animation.keyEvents[#animation.keyEvents+1]={group=group,key=key.key,time=key.time}
                end
            end end
        end
    end
    f.animation=animation;package.loaded['openmw.animation']=animation
    -- Narrow engine-state model: raw<0 selects native KO, engine speed1 and
    -- loop keys own fall/hold/getup. Root movement comes from a fixture curve,
    -- not a Sleep callback. This cannot prove a real model's native animation.
    f.nativeKO={phase='standing',time=10,knockedDown=false,starts=0,rootDistance=0}
    f.advanceNativeKnockout=function(dt)
        if f.paused or f.victim.dead then return end
        local ko=f.nativeKO;local keys={start=10,loopStart=10.6,loopStop=11.4,stop=12}
        local negative=f.rawFatigue<0 or f.victim.fatigue.base==0
        if ko.phase=='standing' and negative then
            ko.phase='fall';ko.time=keys.start;ko.knockedDown=true;ko.starts=ko.starts+1
        end
        if ko.phase=='standing' or f.victim.paralyze>0 then return end
        local previous=ko.time
        ko.time=ko.time+dt
        if ko.phase=='fall' and ko.time>=keys.loopStart then ko.phase='loop'end
        if ko.phase=='loop' and ko.time>=keys.loopStop then
            if negative then
                ko.time=keys.loopStart+(ko.time-keys.loopStart)%(keys.loopStop-keys.loopStart)
            else ko.phase='getup'end
        end
        local rootScale=options.nativeRootDistance or 0
        local increment=math.max(0,math.min(ko.time,keys.loopStart)-math.min(previous,keys.loopStart))
        if increment>0 then
            local distance=rootScale*increment/(keys.loopStart-keys.start)
            ko.rootDistance=ko.rootDistance+distance
            f.victim.position=f.victim.position+vector(distance,0,0)
        end
        if ko.phase=='getup' and ko.time>=keys.stop then
            ko.phase='standing';ko.time=keys.stop;ko.knockedDown=false
        end
    end
    package.loaded['openmw.util']={vector3=vector}
    f.actorUtil=package.loaded['openmw.util']
    package.loaded['openmw.nearby']={players={f.player},actors={f.player},castRay=function()return {hit=false}end,
        COLLISION_TYPE={World=1,Door=2,HeightMap=4}}
    f.nearby=package.loaded['openmw.nearby']
    f.addNearbyActor=function(name,kind,position)
        local a=actor(kind or 'npc',name);a.position=position or f.victim.position
        f.nearby.actors[#f.nearby.actors+1]=a;return a
    end
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)return rate end}
    package.loaded['scripts.Requiem.armor_weight']={getEquippedRawWeight=function()return 0 end,
        getEquippedTotals=function()return {rawWeight=0}end}
    for _,module in ipairs({'scripts.Requiem.illusion_control_rules','scripts.Requiem.illusion_rules',
        'scripts.Requiem.detection_actor','scripts.Requiem.illusion_crime_actor',
        'scripts.Requiem.illusion_sleep_pose','scripts.Requiem.native_knockout'})do package.loaded[module]=nil end
    local previousRandom=math.random
    math.random=function()f.rolls=f.rolls+1;return f.roll or .75 end
    f.close=function()math.random=previousRandom end
    -- Combat is the real actor-local owner. Separately loaded consumer module
    -- caches delegate through its exported API, as OpenMW script sandboxes do.
    f.knockout=require('scripts.Requiem.native_knockout').new()
    interfaces.Combat.requiemNativeKnockout=f.knockout
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');interfaces.RequiemIllusionControl=f.owner.interface
    f.owner.engineHandlers.onInit()
    f.knockoutSave=function()return f.knockout.onSave()end
    f.cast=function(power,sourceId,wardChecked,spellId,durationSeconds)
        f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=spellId or id,sourceId=sourceId or 'requiem:illusion:1',
            power=power or 10,durationSeconds=durationSeconds or 30,wardPower=20,token=7,wardChecked=wardChecked~=false})
    end
    f.result=function()for i=#f.events,1,-1 do if f.events[i].event=='RequiemTargetedSpellResult'then return f.events[i].data end end end
    f.step=function(dt)
        f.flush()
        f.commitFatigue()
        if not f.paused and not f.victim.dead and f.nativeRegenRate then f.rawFatigue=f.rawFatigue+f.nativeRegenRate*dt end
        f.advanceNativeKnockout(dt)
        f.advanceAnimations(dt)
        if not f.paused then
            for key,source in pairs(active)do if type(source)=='table'and source.effects then
                source.effects[1].durationLeft=source.effects[1].durationLeft-dt
                if source.effects[1].durationLeft<=1e-8 then
                    f.victim.fight.modifier=f.victim.fight.modifier+(source.calm or 0)-(source.frenzy or 0)
                    f.victim.flee.modifier=f.victim.flee.modifier-(source.fear or 0);active[key]=nil
                    f.victim.paralyze=f.victim.paralyze-(source.paralyze or 0)
                end
            end end
        end
        f.owner.engineHandlers.onUpdate(dt);f.flush();f.commitFatigue()
    end
    f.interfaces=interfaces;return f
end

local f=fixture();f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
f.cast();assert(f.result().result=='APPLIED'and f.rolls==1 and f.adds==1 and #f.xp==0)
assert(f.lastAdd.id==def.humanoidPayloadId and f.lastAdd.ignoreReflect and f.lastAdd.ignoreResistances
    and f.lastAdd.ignoreSpellAbsorption and not f.lastAdd.stackable)
assert(f.calmed and f.cancelled and #f.packages==3 and f.packages[3].type=='Pursue')
f.step(.2);near(f.xp[#f.xp],.2)
f.victim.fight.base=95;f.victim.disposition=20;f.victim.crimeId=18
assert(not f.owner.interface.onResolvedDamage({successful=false,damage={health=100}}))
assert(not f.owner.interface.onResolvedDamage({successful=true,damage={health=0}}))
f.owner.interface.onResolvedDamage({successful=true,damage={fatigue=1}});f.flush()
assert(not f.owner.interface.isCalmed() and not f.calmed);near(f.xp[#f.xp],.2)
assert(f.victim.fight.base==95 and f.victim.fight.modifier==0 and f.victim.disposition==20 and f.victim.crimeId==18)
f.close()

for _,case in ipairs({{resistance=75,reason='resisted'},{level=11,reason='resisted'},
    {absorption=100,reason='absorbed'}})do
    f=fixture();f.victim.effects.resistmagicka=case.resistance;f.victim.effects.spellabsorption=case.absorption
    if case.level then f.victim.level.current=case.level end
    f.cast();assert(f.result().result=='SPENT'and f.result().reason==case.reason and f.adds==0 and #f.xp==0)
    assert(f.rolls==(case.absorption and 1 or 0));f.close()
end
for _,case in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
    {kind='creature',recordId='centurion_sphere'},{recordId='vampire_berne',vampirism=100}})do
    f=fixture(case);f.victim.effects.spellabsorption=100;f.cast()
    assert(f.result().result=='SPENT'and f.adds==0 and f.rolls==0,'category must reject before defenses');f.close()
end
f=fixture({kind='creature',nativeType='humanoid'});f.cast()
assert(f.lastAdd.id==def.creaturePayloadId,'humanoid Creature still uses native CalmCreature');f.close()
f=fixture();f.victim.level.current=12;f.victim.effects.weaknesstomagicka=50;f.cast()
assert(f.result().result=='APPLIED','native Magic Weakness contributes once');f.close()

f=fixture();f.cast(10,'requiem:illusion:1',false)
assert(f.adds==0 and f.rolls==0 and f.globals[1].event=='RequiemIllusionControlWardCheck')
f.cast(10,'requiem:illusion:1',false);assert(#f.globals==1)
f.cast();f.cast();assert(f.adds==1 and f.result().result=='APPLIED','duplicate source never rerolls/reapplies')
f.step(1);local firstSource=f.owner.engineHandlers.onSave().state.activeSpellId
f.cast(8,'requiem:illusion:2');assert(f.result().reason=='stronger-active'and f.adds==1)
f.cast(10,'requiem:illusion:3');assert(f.adds==2);f.step(.2)
assert(f.removes[1]==firstSource and f.owner.engineHandlers.onSave().state.sourceId=='requiem:illusion:3')
near(f.xp[#f.xp],.2);f.close()

f=fixture();f.cast(10,'requiem:illusion:1');f.cast(20,'requiem:illusion:2');f.cast(25,'requiem:illusion:3')
assert(f.result().result=='APPLIED'and f.adds==1 and #f.xp==0)
f.step(.1);assert(f.adds==2 and #f.xp==0)
f.step(.1);assert(f.owner.interface.isCalmed()and f.victim.fight.modifier==-100)
local queuedRefresh=f.owner.engineHandlers.onSave().state
assert(queuedRefresh.sourceId=='requiem:illusion:3'and queuedRefresh.power==25)
near(f.xp[#f.xp],.1);f.owner.interface.onResolvedDamage({successful=true,damage={health=1}});f.flush()
assert(f.victim.fight.modifier==0,'queued refresh owns exactly its latest native source');f.close()

f=fixture();f.cast(10,'requiem:illusion:1');f.cast(20,'requiem:illusion:2')
local unsubmitted=f.owner.engineHandlers.onSave()
assert(unsubmitted.state.deferredAdd and not unsubmitted.state.nativeQueued and #unsubmitted.cleanup==1)
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(unsubmitted)
assert(not f.owner.interface.isCalmed()and #f.xp==0 and f.adds==1)
f.step(.1);f.step(.1)
assert(f.adds==1 and #f.xp==0 and f.victim.fight.modifier==0,
    'load cancels unsubmitted refresh without replay and cleans its queued predecessor');f.close()

f=fixture();f.cast();f.step(3);local saved=f.owner.engineHandlers.onSave();local addCount=f.adds;local xpCount=#f.xp
f.victim.health.current=80 -- load restores health without inventing a new hit
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(saved)
assert(f.adds==addCount and #f.xp==xpCount and f.owner.interface.isCalmed())
f.paused=true;f.step(10);assert(#f.xp==xpCount and f.owner.interface.isCalmed())
f.paused=false;f.step(1);near(f.xp[#f.xp],4)
f.victim.health.current=79;f.step(.2);assert(not f.owner.interface.isCalmed());near(f.xp[#f.xp],4)
f.close()

for _,dt in ipairs({1/30,1/60,1/144,.17,.5,2.3})do
    f=fixture();f.cast();local ticks=0
    while f.owner.interface.isCalmed()and ticks<10000 do f.step(dt);ticks=ticks+1 end
    assert(ticks<10000);near(f.xp[#f.xp],30);assert(not f.calmed);f.close()
end
f=fixture();f.cast();f.step(.2);f.owner.engineHandlers.onInactive();f.flush()
assert(not f.owner.interface.isCalmed()and not f.calmed);near(f.xp[#f.xp],.2);f.close()
f=fixture();f.cast();f.step(.2);balance.illusion.enabled=false;f.step(.2)
assert(not f.owner.interface.isCalmed());near(f.xp[#f.xp],.2);f.close();balance.illusion.enabled=true
f=fixture();f.addFault=true;f.cast();assert(f.result().result=='ERROR'and not f.owner.interface.isCalmed())
f.step(.1);assert(#f.xp==0 and f.victim.fight.modifier==0,'late queued failed add must be cleaned');f.close()
f=fixture();f.sources.foreign={id='external_calm',activeSpellId='foreign',caster=f.player,
    effects={{durationLeft=60}},calm=20};f.victim.fight.modifier=-20
f.cast();f.step(.2);local own=f.owner.engineHandlers.onSave().state.activeSpellId
f.owner.interface.onResolvedDamage({successful=true,damage={magicka=.001}});f.flush()
assert(not f.sources[own]and f.sources.foreign and f.victim.fight.modifier==-20,'cleanup preserves external Calm');f.close()
f=fixture();f.cast();f.step(.2);local savedExpiry=f.owner.engineHandlers.onSave()
f.sources[savedExpiry.state.activeSpellId]=nil
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(savedExpiry);assert(not f.owner.interface.isCalmed())
f.owner.engineHandlers.onUpdate(1);assert(f.adds==1);near(f.xp[#f.xp],.2);f.close()
f=fixture();f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=id,
    sourceId='requiem:illusion:1:ward-return',power=10,durationSeconds=30,wardPower=20,reflected=true,wardChecked=true})
f.step(1);assert(f.owner.interface.isCalmed()and #f.xp==0,'reflected control never grants original-caster XP');f.close()

-- Execute the real final-damage bridge; a resolved magic payload is not physical
-- armor/difficulty damage and may deliberately have no attacker.
f=fixture();f.cast();f.step(.1)
local file=assert(io.open('scripts/Requiem/combat.lua'));local source=file:read('*a');file:close()
local bridge=assert(source:match('(interface%.adjustDamageForDifficulty = function%(attack, defendant%).-\nend)'))
local construct=assert(loadstring('return function(interface,baseCombat,I,self)\n'..bridge..'\nend'))()
local interface={};construct(interface,{adjustDamageForDifficulty=function(attack)attack.damage.health=attack.damage.health/2 end},f.interfaces,f.victim)
interface.adjustDamageForDifficulty({successful=true,damage={health=0}});assert(f.owner.interface.isCalmed())
interface.adjustDamageForDifficulty({successful=true,requiemResolvedElemental=true,sourceType='magic',damage={health=1}})
assert(not f.owner.interface.isCalmed(),'final resolved damage breaks Calm without requiring attacker');f.close()

-- Actual observer preserves provocation through Calm/save and keeps perceiving
-- without rewriting routine/arrest AI or starting Combat.
f=fixture();f.interfaces.Combat={addOnHitHandler=function(handler)f.hitHandler=handler end}
local observer=dofile('scripts/Requiem/stealth_observer.lua');f.interfaces.RequiemStealthObserver=observer.interface
observer.engineHandlers.onInit();f.hitHandler({attacker=f.player,successful=true,damage={health=1}})
f.cast();f.step(.1)
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,visualDetectionMultiplier=1,
    visibilityMultiplier=1,mode='walk',noiseMultiplier=1,lighting={visibilityMultiplier=1}})
for i=1,4 do observer.engineHandlers.onUpdate(.2)end
assert(f.aiStarts==0 and #f.packages==3 and observer.interface.getAwarenessSnapshot().awarenessScore>0)
assert(observer.interface.getAwarenessSnapshot().provokedByPlayer and not observer.interface.getControlOwnershipSnapshot().ownsControls)
local observerSave=observer.engineHandlers.onSave();observer.engineHandlers.onInactive();observer.engineHandlers.onLoad(observerSave)
assert(observer.interface.getAwarenessSnapshot().provokedByPlayer)
f.owner.interface.onResolvedDamage({successful=true,damage={health=1}});f.flush();observer.engineHandlers.onUpdate(.2)
assert(f.aiStarts==1,'ordinary provoked policy resumes after Calm');f.close()

-- Actual NPC controller refunds an interrupted preparation and refuses fresh
-- casts while calmed. Animation/record presentation is outside this fixture.
f=fixture();package.loaded['openmw.animation']={}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules'].getCostBreakdown=function()return {finalCost=25}end
package.loaded['scripts.Requiem.cast_animation']=nil
local npc=dofile('scripts/Requiem/casting_controller_npc.lua');f.interfaces.RequiemNpcCasting=npc.interface
npc.engineHandlers.onInit()
assert(npc.interface.requestCast('requiem_conj_summon_flame_atronach',f.player,{mode='quick'}))
assert(npc.interface.isCasting()and f.victim.magicka.current==55)
f.cast();assert(not npc.interface.isCasting()and f.victim.magicka.current==80)
local allowed,reason=npc.interface.requestCast('requiem_conj_summon_flame_atronach',f.player,{mode='quick'})
assert(not allowed and reason=='illusion-control'and f.victim.magicka.current==80)
npc.engineHandlers.onUpdate(10);assert(not npc.interface.isCasting());f.close()
rawPrint('PASS: real Calm ownership/defenses/AI/damage/refresh/current-save/expiry FPS/effect-time XP')

f=fixture();f.victim.effects.spellabsorption=100;f.victim.magicka.current=10
local absorbed={attacker=f.player,spellId=id,sourceId='absorption-return',
    power=10,durationSeconds=30,wardPower=20,wardChecked=true,absorptionMagicka=20}
f.owner.eventHandlers.RequiemIllusionControlHit(absorbed)
near(f.victim.magicka.current,30);assert(f.adds==0)
f.owner.eventHandlers.RequiemIllusionControlHit(absorbed);near(f.victim.magicka.current,30)
f.owner.engineHandlers.onLoad(f.owner.engineHandlers.onSave())
f.owner.eventHandlers.RequiemIllusionControlHit(absorbed);near(f.victim.magicka.current,30)
absorbed.sourceId='ward-then-credit';absorbed.wardChecked=false
f.owner.eventHandlers.RequiemIllusionControlHit(absorbed)
near(f.victim.magicka.current,30)
assert(f.globals[#f.globals].data.absorptionMagicka==20)
absorbed.wardChecked=true;f.owner.eventHandlers.RequiemIllusionControlHit(absorbed)
near(f.victim.magicka.current,50);f.close()
rawPrint('PASS Illusion absorption return: own Magicka, one initial credit, Ward deferral, current-save dedup')

-- Check player eligibility for every registered mental control from either
-- caster class. Nightmare requires an earlier confirmed Sleep and Ward pass.
for _,casterKind in ipairs({'npc','creature'}) do
    for spellId,control in pairs(balance.illusion.controls) do
        local f=fixture({kind='player'})
        f.player=f.addNearbyActor('attacker',casterKind)
        f.interfaces.AI=nil
        f.interfaces.RequiemThreat={isInCombat=function()return false end,isEngineCombat=function()return false end}
        f.interfaces.Combat.onHit=function()end
        if control.kind=='nightmare' then
            f.cast(100,'sleep',true,'requiem_illusion_sleep_target')
            f.step(.05)
        end
        local hit={attacker=f.player,spellId=spellId,sourceId='incoming',power=control.basePower,
            durationSeconds=control.durationSeconds,wardPower=control.wardPower,token=10}
        f.owner.eventHandlers.RequiemIllusionControlHit(hit)
        if control.kind=='calm' or control.kind=='fear' or control.kind=='frenzy' then
            assert(f.result().result=='SPENT' and f.result().reason=='ineligible-category',spellId)
            assert(f.adds==0 and #f.globals==0 and #f.owner.interface.getActiveStatuses()==0,spellId)
        else
            if control.kind~='courage' then
                assert(f.globals[#f.globals].event=='RequiemIllusionControlWardCheck',spellId)
                hit.wardChecked=true
                f.owner.eventHandlers.RequiemIllusionControlHit(hit)
            end
            assert(f.result().result=='APPLIED',casterKind..' '..spellId..' '..tostring(f.result().reason))
        end
        f.step(.05)
        assert(#f.xp==0 and f.aiStarts==0,spellId)
        f.close()
    end
end
rawPrint('PASS: NPC and creature mental hits on the player across the control catalog')

-- Loading an active player control retires only its own native instance.
f=fixture({kind='player'})
local payload=id..'_player'
for _,key in ipairs({'saved','other'}) do
    f.sources[key]={id=payload,activeSpellId=key,effects={{durationLeft=10}}}
end
f.owner.engineHandlers.onLoad({state={kind='calm',spellId=id,payloadId=payload,activeSpellId='saved',
    sourceId='saved-calm',nativeQueued=true,power=10,remaining=10,elapsed=1}})
assert(not f.owner.interface.isControlled())
f.step(.05);f.flush()
assert(not f.sources.saved and f.sources.other)
f.close()
