-- Actual controller/PLAYER/GLOBAL plus Self/Touch Restoration executors and
-- target-owned Aura state. Only OpenMW input, native effects and transport are
-- modeled: this does not validate native Cure semantics or gameplay timing.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local prefix=assert(read('tools/test_release_scroll_controller.lua'):match('^(.-)local releaseDefinitions={}'))
local exports=[[
return {env=env,Actor=Actor,core=core,I=I,self=self,player=player,handlers=handlers,
 select=select,begin=begin,prepared=prepared,release=release,complete=payAndComplete,
 drain=drain,frame=frame,global=global,playerDelivery=playerDelivery,reset=reset,
 duplicateGlobal=function(event)globalScript.eventHandlers[event.name](event.data)end,
 counts=function()return removals,refunds,costCalls,statReads,empowerCalls,native end,
 queues=function()return globalEvents,playerEvents end,
 wire=function(targetGlobal,targetPlayer)
  globalScript.eventHandlers.RequiemTargetedSpellCast=targetGlobal.eventHandlers.RequiemTargetedSpellCast
  localScript.eventHandlers.RequiemTargetedSpellResult=targetPlayer.eventHandlers.RequiemTargetedSpellResult
 end,
 context=function()return localScript.engineHandlers.onSave().context end,
 stopHeld=function(quick)if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end end,
 tryBegin=function(quick)if quick then physicalQuick=true else physicalUse=true end;frame(0)end,
 changeSelection=function(def)selectedItem=item(def,2);stance=1 end,
 animationFailure=function(value)animationFails=value end,
 resumeFailure=function(value)resumeFails=value end,
 takePlayerEvents=function()local events=playerEvents;playerEvents={};return events end,
 deliverPlayer=function(event)localScript.eventHandlers[event.name](event.data)end,
 currentLoad=function(extra)
  local savedLocal=localScript.engineHandlers.onSave()
  local savedGlobal=globalScript.engineHandlers.onSave()
  local savedController=env.onSave()
  local savedGlobalEvents,savedPlayerEvents=globalEvents,playerEvents
  extra('before');globalEvents={};playerEvents={};env.resetInput('load')
  -- OpenMW saves its native Lua event queues. Discard only this fixture's
  -- synthetic reset events, then deliver saved queues to restored authorities.
  globalEvents=savedGlobalEvents;playerEvents=savedPlayerEvents
  physicalQuick=false;physicalUse=false
  runtime();globalScript.engineHandlers.onLoad(savedGlobal);localScript.engineHandlers.onLoad(savedLocal)
  extra('after');env.onLoad(savedController);drain()
  assert(not env.readyProfile and not env.pressKind and not env.pendingScrollRelease)
  assert(not localScript.engineHandlers.onSave().context and not env.rawReadyCast and not env.rawQuickCast)
 end}
]]
local fixture=assert(loadstring(prefix..exports))()
local env,Actor,core,I,self,player=fixture.env,fixture.Actor,fixture.core,fixture.I,fixture.self,fixture.player
env.balance=balance;env.mageArmorDurationPreview=function()return nil end
local definitions={}
for _,def in ipairs(rules.definitions())do
    if def.school=='restoration' and def.restorationKind~='panacea' then
        assert(def.castType=='release');definitions[#definitions+1]=def
    end
end
assert(#definitions==9,'expected six cures, Heal Self II and two Aura I scrolls')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function ref(actor)return actor.object or actor end
local skill,skillReads,xp,noise=0,0,0,0
local improved,respite=false,false
local perks=require('scripts.Requiem.restoration_perks')
I.RequiemActorPerks={isActive=function(id)
    return id==perks.ids.improvedHealing and improved or id==perks.ids.respite and respite
end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}
I.RequiemSpellNoise={emitCast=function(_,empowered)assert(empowered==false);noise=noise+1 end}
local types=require('openmw.types')
Actor.objectIsInstance=function(actor)return actor and (ref(actor)==player or ref(actor).actor==true)end
local oldDead=Actor.isDead
Actor.isDead=function(actor)return ref(actor)==player and oldDead(actor) or ref(actor).dead==true end
Actor.stats.dynamic.health=function(actor)return ref(actor).health end
Actor.stats.dynamic.fatigue=function(actor)return ref(actor).stamina end
Actor.activeSpells=function(actor)return ref(actor).active end
Actor.activeEffects=function(actor)return {getEffect=function(_,id)
    return {magnitude=id=='vampirism' and ref(actor).category=='vampire' and 1 or 0}
end}end
-- Classification may inspect its two vampire ability IDs; no curated spell is
-- learned, and any attempt to test one as an access prerequisite fails.
Actor.spells=function()return setmetatable({},{__index=function(_,id)
    assert(id=='vampire attributes' or id=='vampire sun damage','scroll checked learned spell '..tostring(id))
end})end
types.Player.objectIsInstance=function(actor)return actor and ref(actor)==player end
types.NPC={objectIsInstance=function(actor)return actor and (ref(actor)==player or ref(actor).kind=='npc')end,
    record=function(actor)return {class=ref(actor).category=='vampire' and 'vampire' or 'warrior'}end,
    stats={skills={restoration=function()skillReads=skillReads+1;return {base=skill,modified=skill}end}}}
local constructModels=require('scripts.Requiem.actor_construct_models')
local constructModel=assert(next(constructModels))
types.Creature={TYPE={Undead=1,Daedra=2,Humanoid=3},
    objectIsInstance=function(actor)return actor and ref(actor).kind=='creature'end,
    record=function(actor)
        local category=ref(actor).category
        return {type=category=='undead' and 1 or category=='daedra' and 2 or 0,
            model=category=='construct' and constructModel or 'rat.nif'}
    end}
types.Static={record=function()return {model='restore.nif'}end}
core.magic.SPELL_TYPE={Spell=1};core.magic.RANGE={Self=0,Touch=1}
core.magic.effects={records={restorehealth={hitStatic='VFX_Restore',particle='restore.dds'},
    curecommondisease={hitStatic='VFX_Cure'},cureblightdisease={hitStatic='VFX_Cure'},
    curepoison={hitStatic='VFX_Cure'}}}
local content={magicEffects=core.magic.effects,spells={records={},TYPE=core.magic.SPELL_TYPE},RANGE=core.magic.RANGE}
local registerBody=assert(read('scripts/Requiem/content.lua'):match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local registerChunk=assert(loadstring(registerBody..'\nreturn registerCuratedRestorationSpell'))
setfenv(registerChunk,setmetatable({content=content,balance=balance,LPreferred=function(key)return key end},{__index=_G}))
local register=registerChunk()
for _,def in ipairs(definitions)do assert(register(assert(catalog.get(def.spellId))))end
for _,aura in ipairs({balance.restorationHealing.healingAura1,balance.restorationHealing.healingAura2})do
    assert(register(catalog.get(aura.spellId)));assert(register(catalog.get(aura.touchSpellId)))
end
core.magic.spells={records=content.spells.records}
local panacea=balance.channelScrolls.panaceaTouch
content.spells.records[panacea.spellId]={effects={{id=panacea.markerEffectId,duration=0}}}
definitions[#definitions+1]=panacea
local vector={}
vector.__index={length=function(v)return math.abs(v.x)end,normalize=function(v)return v end}
vector.__add=function(a,b)return setmetatable({x=a.x+b.x},vector)end
vector.__sub=function(a,b)return setmetatable({x=a.x-b.x},vector)end
vector.__mul=function(a,n)return setmetatable({x=a.x*n},vector)end
local function point(x)return setmetatable({x=x,z=0},vector)end
player.position=point(0);self.position=player.position
player.cell={isInSameSpace=function()return true end};self.cell=player.cell
package.loaded['openmw.camera']={getPosition=function()return point(0)end,
    viewportToWorldVector=function()return point(1)end}
package.loaded['openmw.util']={vector2=function()return {}end}
package.loaded['openmw.async']={callback=function(_,callback)return callback end}
local rayTarget,rayFailure,deferRay=nil,false,false
local rays={}
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(callback,from,to,options)
    assert(options.ignore==player and (to-from):length()>0)
    if rayFailure then error('native ray scheduling refused')end
    if deferRay then rays[#rays+1]=callback
    else callback(rayTarget and {hitObject=rayTarget,hitPos=rayTarget.position} or nil)end
end}
package.loaded['openmw.animation']={addVfx=function()end,removeVfx=function()end}
require('openmw.world').vfx={spawn=function()end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Restoration used projectile')end,
    collision=function()end,expired=function()end,update=function()end,reset=function()end}
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end}
package.loaded['scripts.Requiem.elemental_projectile_aim']={}
local applications,sourceSerial=0,0
local failNative=false
local function nativeSources(actor)
    return setmetatable({},{__index={add=function(active,payload)
        if failNative then error('native active-spell dispatch failed')end
        assert(payload.effects[1]==0 and #payload.effects==1)
        assert(payload.ignoreResistances and payload.ignoreSpellAbsorption and payload.ignoreReflect)
        local record=assert(core.magic.spells.records[payload.id]);local effect=record.effects[1]
        applications=applications+1
        if effect.id=='curecommondisease' then actor.diseases.common=nil
        elseif effect.id=='cureblightdisease' then actor.diseases.blight=nil
        elseif effect.id=='curepoison' then actor.diseases.poison=nil end
        if effect.duration>0 then
            sourceSerial=sourceSerial+1
            active[#active+1]={id=payload.id,activeSpellId=sourceSerial}
        end
    end,remove=function(active,id)
        for index=#active,1,-1 do if active[index].activeSpellId==id then table.remove(active,index);return end end
        error('removed an absent native source')
    end}})
end
local function stats(actor)
    actor.health={base=1000,current=10,modifier=0};actor.stamina={base=1000,current=0,modifier=0}
    actor.diseases={common=true,blight=true,poison=true,corprus=true};actor.active=nativeSources(actor)
end
player.category='living';player.kind='npc';stats(player)
local healingPlayer,targetPlayer,targetGlobal
local function providers()
    package.loaded['openmw.self']=self
    healingPlayer=dofile('scripts/Requiem/restoration_healing_player.lua')
    targetPlayer=dofile('scripts/Requiem/targeted_spells_player.lua')
    targetGlobal=dofile('scripts/Requiem/targeted_spells_global.lua')
    I.RequiemRestorationHealing=healingPlayer.interface;I.RequiemTargetedSpells=targetPlayer.interface
    fixture.wire(targetGlobal,targetPlayer)
end
providers()
local function target(category,distance)
    local actor={actor=true,
        category=category,position=point(distance or 100),recordId='target_'..category}
    -- Explicitly choose a normal NPC for living, including a separate creature
    -- below; categories themselves are resolved by actual detection_actor.
    actor.kind=(category=='living' or category=='vampire')and'npc'or'creature'
    function actor:isValid()return not self.invalid end
    stats(actor)
    package.loaded['openmw.self']=actor
    actor.script=dofile('scripts/Requiem/restoration_healing_actor.lua')
    actor.script.engineHandlers.onInit();package.loaded['openmw.self']=self
    function actor:sendEvent(name,data)assert(self.script.eventHandlers[name],name)(data)end
    return actor
end
local function delivery(def)return profiles.releaseExecutor(profiles.get(def.spellId))=='targeted-direct' and 'touch' or 'self'end
local function cure(def)
    local id=content.spells.records[def.spellId].effects[1].id
    return id=='curecommondisease' and 'common' or id=='cureblightdisease' and 'blight' or id=='curepoison' and 'poison' or nil
end
local function aura(def)return profiles.get(def.spellId).exclusiveGroup=='restorationHealingAura'end
local function start(def,quick,count,expires)
    local stack=fixture.select(def,count or 2,expires)
    I.RequiemRestorationHealing=healingPlayer.interface;I.RequiemTargetedSpells=targetPlayer.interface
    player.category='living';stats(player);healingPlayer.engineHandlers.onInit()
    rayTarget=target('living',100);rayFailure=false;deferRay=false;rays={};failNative=false
    fixture.begin(quick);return stack
end
local function apply(def,quick,count,expires)
    local stack=start(def,quick,count,expires)
    fixture.prepared(quick);fixture.release(quick);fixture.complete();return stack
end
local function unchanged(actor)
    assert(actor.diseases.common and actor.diseases.blight and actor.diseases.poison and actor.diseases.corprus)
    near(actor.health.current,10);near(actor.stamina.current,0);assert(#actor.active==0)
end
local function applicationCount(def)return def.restorationKind=='panacea' and 3 or 1 end
local function applied(def)
    local actor=delivery(def)=='touch' and rayTarget or player
    local kind=cure(def)
    if def.restorationKind=='panacea' then
        assert(not actor.diseases.common and not actor.diseases.blight and not actor.diseases.poison and actor.diseases.corprus)
        near(actor.health.current,10);near(actor.stamina.current,0)
    elseif kind then
        assert(actor.diseases[kind]==nil and actor.diseases.corprus)
        for _,other in ipairs({'common','blight','poison'})do if other~=kind then assert(actor.diseases[other])end end
        near(actor.health.current,10);near(actor.stamina.current,0)
    elseif aura(def) then
        local saved=(actor==player and healingPlayer or actor.script).engineHandlers.onSave().state
        local rate=improved and .2125 or .2
        near(saved.healthPerSecond,rate);assert(saved.respiteEnabled==respite and saved.remaining==1200)
        local before=actor.health.current;local fatigue=actor.stamina.current
        local runtime=actor==player and healingPlayer or actor.script
        runtime.engineHandlers.onUpdate(1)
        near(actor.health.current-before,rate)
        near(actor.stamina.current-fatigue,respite and rate*balance.restorationPerks.respite.staminaToHealingRatio or 0)
    else
        local amount=improved and 42.5 or 40
        near(actor.health.current,10+amount)
        near(actor.stamina.current,respite and amount*balance.restorationPerks.respite.staminaToHealingRatio or 0)
    end
    unchanged(actor==player and rayTarget or player)
end
local function cleanReceipt()
    assert(fixture.context()==nil and not env.pendingScrollRelease,
        debug.traceback('Restoration receipt/controller owner retained'))
    local _,_,cost,magicka,empower,native=fixture.counts()
    assert(cost==0 and magicka==0 and empower==0 and native==0 and skillReads==0 and xp==0)
end
local function currentLoad()
    local savedHealing,savedTarget
    fixture.currentLoad(function(when)
        if when=='before' then
            savedHealing=healingPlayer.engineHandlers.onSave()
            savedTarget=rayTarget.script.engineHandlers.onSave()
            targetPlayer.engineHandlers.onLoad();targetGlobal.engineHandlers.onLoad()
        else
            package.loaded['openmw.self']=self
            healingPlayer=dofile('scripts/Requiem/restoration_healing_player.lua')
            healingPlayer.engineHandlers.onLoad(savedHealing)
            rayTarget.script.engineHandlers.onLoad(savedTarget)
            I.RequiemRestorationHealing=healingPlayer.interface;I.RequiemTargetedSpells=targetPlayer.interface
            fixture.wire(targetGlobal,targetPlayer)
        end
    end)
end

assert(balance.magicCasting.touchRange==320)
for _,def in ipairs(definitions)do
    assert(profiles.quickCastEnabled(profiles.get(def.spellId)))
    local isTouch=delivery(def)=='touch'
    for _,quick in ipairs({false,true})do
        for _,actual in ipairs({0,25,100,175})do
            for _,hasImproved in ipairs({false,true})do
                for _,hasRespite in ipairs({false,true})do
                    skill=actual;improved=hasImproved;respite=hasRespite
                    local removed,refunded=fixture.counts();local casts=applications;local emitted=noise
                    local stack=apply(def,quick,3);assert(stack.count==2)
                    assert(select(1,fixture.counts())==removed+1 and select(2,fixture.counts())==refunded)
                    assert(applications==casts+applicationCount(def) and noise==emitted+1)
                    applied(def);fixture.frame(1);cleanReceipt()
                end
            end
        end
        improved,respite=false,false
        local removed,refunded=fixture.counts();local casts=applications
        local stack=start(def,quick,2);fixture.frame(.01);fixture.stopHeld(quick);fixture.frame(0);fixture.drain()
        assert(stack.count==2 and applications==casts and select(1,fixture.counts())==removed)
        stack=start(def,quick,2);fixture.prepared(quick);fixture.frame(2)
        assert(stack.count==2 and applications==casts,'READY applied without release')
        fixture.release(quick);local source=env.pendingScrollRelease.source
        local paid=fixture.global();fixture.duplicateGlobal(paid)
        -- GLOBAL duplicate Pay is idempotent; its extra acknowledgment is inert
        -- once the real PLAYER owner transitions out of pending.
        local globalQueue,playerQueue=fixture.queues()
        while #playerQueue>0 do fixture.playerDelivery()end
        while #globalQueue>0 do
            local event=fixture.global()
            if event.name=='RequiemTargetedSpellCast'then fixture.duplicateGlobal(event)end
        end
        while #playerQueue>0 do
            local event=fixture.playerDelivery()
            if event.name=='RequiemTargetedSpellResult'then fixture.deliverPlayer(event)end
        end
        fixture.drain();fixture.frame(0);assert(stack.count==1 and applications==casts+applicationCount(def))
        assert(not env.executeProfiledRelease(def.spellId,profiles.get(def.spellId),
            'spent-replay',false,nil,nil,source))
        assert(applications==casts+applicationCount(def),'spent receipt dispatched twice')
        cleanReceipt()

        for _,expires in ipairs({false,true})do
            casts=applications;stack=start(def,quick,1,expires)
            fixture.prepared(quick);fixture.release(quick);fixture.global()
            assert(stack.count==0 and stack:isValid()==not expires)
            assert(fixture.handlers.Use(nil,true)==false);fixture.handlers.Use(nil,false)
            fixture.frame(.1);fixture.complete();assert(applications==casts+applicationCount(def));cleanReceipt()
        end

        stack=fixture.select(def,2);I.RequiemTargetedSpells=targetPlayer.interface
        I.RequiemRestorationHealing=healingPlayer.interface
        casts=applications;removed=select(1,fixture.counts())
        fixture.animationFailure(true);fixture.tryBegin(quick);fixture.reset()
        assert(stack.count==2 and applications==casts and select(1,fixture.counts())==removed)
        if not quick then
            stack=start(def,false,2);fixture.prepared(false);removed=select(1,fixture.counts())
            fixture.resumeFailure(true);fixture.stopHeld(false);fixture.frame(0);fixture.drain()
            fixture.resumeFailure(false)
            assert(stack.count==2 and select(1,fixture.counts())==removed);cleanReceipt()
        end

        for _,failure in ipairs({'missing-api','missing-canRelease','missing-applied','canRelease-false',
            'canRelease-error','native-api','native-record','missing-records','wrong-effect',
            'wrong-range','wrong-time','wrong-magnitude','wrong-area','extra-effect','ray-api'})do
            if (isTouch and (failure=='missing-api' or failure=='ray-api'))
                or (not isTouch and failure~='ray-api')then
                stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
                refunded=select(2,fixture.counts());casts=applications
                local oldAdd=player.active.add;local oldRecords=core.magic.spells.records
                local oldRecord=oldRecords[def.spellId]
                if failure=='missing-api' then
                    if isTouch then I.RequiemTargetedSpells=nil else I.RequiemRestorationHealing=nil end
                elseif failure=='missing-canRelease' or failure=='missing-applied'
                    or failure=='canRelease-false' or failure=='canRelease-error'then
                    local original=healingPlayer.interface
                    local api={canRelease=original.canRelease,applied=original.applied}
                    if failure=='missing-canRelease'then api.canRelease=nil
                    elseif failure=='missing-applied'then api.applied=nil
                    elseif failure=='canRelease-false'then api.canRelease=function()return false end
                    else api.canRelease=function()error('healing preflight failed')end end
                    I.RequiemRestorationHealing=api
                elseif failure=='native-api' then player.active.add=false
                elseif failure=='native-record' then core.magic.spells.records[def.spellId]=nil
                elseif failure=='missing-records'then core.magic.spells.records=nil
                elseif failure=='ray-api'then rayFailure=true
                else
                    local payload={};for key,value in pairs(oldRecord)do payload[key]=value end
                    local effect={};for key,value in pairs(oldRecord.effects[1])do effect[key]=value end
                    payload.effects={effect}
                    if failure=='wrong-effect'then effect.id='restorehealth'
                    elseif failure=='wrong-range'then effect.range=core.magic.RANGE.Touch
                    elseif failure=='wrong-time'then effect.duration=effect.duration+1
                    elseif failure=='wrong-magnitude'then effect.magnitudeMin=5;effect.magnitudeMax=5
                    elseif failure=='wrong-area'then effect.area=1
                    else payload.effects[2]=effect end
                    core.magic.spells.records[def.spellId]=payload
                end
                fixture.complete()
                player.active.add=oldAdd;core.magic.spells.records=oldRecords
                oldRecords[def.spellId]=oldRecord;rayFailure=false
                assert(applications==casts and select(2,fixture.counts())==refunded+1)
                cleanReceipt()
            end
        end

        -- Failure after accepted native/ray dispatch is spent, including misses
        -- and target constraints; ordinary Magicka-reservation refunds differ.
        stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
        refunded=select(2,fixture.counts());casts=applications;failNative=true
        fixture.complete();failNative=false
        assert(stack.count==1 and select(2,fixture.counts())==refunded and applications==casts)
        cleanReceipt()
        if isTouch then
            for _,category in ipairs({'miss','undead','vampire','daedra','construct','dead','range'})do
                stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
                refunded=select(2,fixture.counts());casts=applications
                if category=='miss' then rayTarget=nil
                elseif category=='dead' then rayTarget.dead=true
                elseif category=='range' then rayTarget.position=point(balance.magicCasting.touchRange+1)
                else rayTarget=target(category,100)end
                fixture.complete()
                assert(stack.count==1 and select(2,fixture.counts())==refunded and applications==casts)
                cleanReceipt()
            end
            stack=start(def,quick,2);rayTarget.position=point(balance.magicCasting.touchRange)
            fixture.prepared(quick);fixture.release(quick);fixture.complete();applied(def);cleanReceipt()
            stack=start(def,quick,2);rayTarget.kind='creature'
            fixture.prepared(quick);fixture.release(quick);fixture.complete();applied(def);cleanReceipt()
            -- The accepted asynchronous schedule consumes now; loading while
            -- its callback is pending cancels transport without refund/replay.
            stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
            deferRay=true;casts=applications;refunded=select(2,fixture.counts())
            fixture.complete();assert(stack.count==1 and #rays==1 and applications==casts)
            local callback=rays[1];currentLoad();callback({hitObject=rayTarget,hitPos=rayTarget.position})
            fixture.drain();assert(applications==casts and select(2,fixture.counts())==refunded)
            cleanReceipt()
        else
            stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
            player.category='vampire';refunded=select(2,fixture.counts());casts=applications
            fixture.complete();player.category='living'
            assert(select(2,fixture.counts())==refunded+1 and applications==casts);cleanReceipt()
        end

        if aura(def)then
            stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
            local actor=isTouch and rayTarget or player
            actor.active[#actor.active+1]={id=balance.restorationHealing.healingAura2.spellId,activeSpellId='stronger'}
            refunded=select(2,fixture.counts());casts=applications
            fixture.complete()
            assert(applications==casts and #actor.active==1 and actor.active[1].activeSpellId=='stronger')
            assert(select(2,fixture.counts())==refunded+(isTouch and 0 or 1));cleanReceipt()
        end

        -- Cancel ordering and a stale payment acknowledgment cannot mutate a
        -- newer owner. No targeted or Self executor runs before authorization.
        stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
        removed,refunded=fixture.counts();casts=applications
        env.resetInput('before-pay');fixture.global(2);fixture.drain();fixture.frame(0)
        assert(select(1,fixture.counts())==removed and select(2,fixture.counts())==refunded and applications==casts)
        stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick);fixture.global()
        local stale=fixture.takePlayerEvents();env.resetInput('before-paid');fixture.drain();fixture.frame(0)
        local other=definitions[def==definitions[1] and 2 or 1]
        fixture.changeSelection(other);fixture.begin(quick)
        for _,event in ipairs(stale)do fixture.deliverPlayer(event)end
        assert(applications==casts and fixture.context().recordId==other.recordId)
        fixture.reset();cleanReceipt()

        for _,when in ipairs({'preparing','pending','paid','dispatched'})do
            improved,respite=when=='dispatched'and aura(def),when=='dispatched'and aura(def)
            stack=start(def,quick,2);refunded=select(2,fixture.counts());casts=applications
            if when~='preparing'then fixture.prepared(quick);fixture.release(quick)end
            if when=='paid'or when=='dispatched'then fixture.global()end
            if when=='dispatched'then fixture.drain()end
            skill=175;improved,respite=false,false;currentLoad();fixture.frame(1)
            assert(applications==casts+(when=='dispatched'and applicationCount(def) or 0))
            assert(select(2,fixture.counts())==refunded+((when=='pending'or when=='paid')and 1 or 0));cleanReceipt()
            if when=='dispatched'and aura(def)then
                local actor=isTouch and rayTarget or player
                local runtime=isTouch and actor.script or healingPlayer
                local saved=runtime.engineHandlers.onSave().state;assert(saved and saved.remaining==1200)
                local before=actor.health.current;local fatigue=actor.stamina.current
                runtime.engineHandlers.onUpdate(1)
                near(saved.healthPerSecond,.2125);assert(saved.respiteEnabled)
                -- Current load retains the concrete caster snapshot despite
                -- new real skill/perk flags and a finished receipt.
                near(actor.health.current-before,.2125)
                near(actor.stamina.current-fatigue,.2125*balance.restorationPerks.respite.staminaToHealingRatio)
                assert(runtime.engineHandlers.onSave().state.remaining==1199)
            end
        end
    end
end
cleanReceipt()
-- Missing or unrelated late cure data must not partially cleanse the target.
for _,index in ipairs({1,2,3})do
 for _,failure in ipairs({'missing','wrong-effect'})do
  local id=balance.restorationPanacea.cureSpellIds[index]
  local record=content.spells.records[id]
  local stack=start(panacea,false,2);fixture.prepared(false);fixture.release(false)
  content.spells.records[id]=failure=='wrong-effect' and {effects={{id='restoreattribute'}}} or nil
  local before=applications
  fixture.complete();assert(stack.count==1 and applications==before)
  unchanged(rayTarget);cleanReceipt();content.spells.records[id]=record
 end
end
report('PASS: ten Restoration scrolls including Panacea through actual controller/receipts/Self+Touch executors; virtual25/perks, three cures/one copy/no Corprus, all-cure preflight, early refunds/spent failures, living/range/Aura family and current-load cleanup/snapshots; native gameplay untested')
