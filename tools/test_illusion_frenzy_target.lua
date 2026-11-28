-- Real ranged Frenzy extends the shared carrier, strongest owner and XP receiver.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
local old="assert(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile')"
local first,last=assert(source:find(old,1,true))
source=source:sub(1,first-1).."assert(def.kind=='frenzy' and not def.breakOnDamage and def.delivery=='projectile')"..source:sub(last+1)
local replaced
source,replaced=source:gsub("'requiem_illusion_calm_target'","'requiem_illusion_frenzy_target'",1)
assert(replaced==1)
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,reload=reload,state=state,count=count}'))()
local fixture,state,count=helpers.fixture,helpers.state,helpers.count
local function reload(f)
    local previousNearby=package.loaded['openmw.nearby']
    local previousUtil=package.loaded['openmw.util']
    package.loaded['openmw.nearby']=f.nearby
    package.loaded['openmw.util']=f.actorUtil
    helpers.reload(f)
    package.loaded['openmw.nearby']=previousNearby
    package.loaded['openmw.util']=previousUtil
end
local balance=require('scripts.Requiem.balance_config')
local id,calm,calmTarget,fear,fearTarget,courage='requiem_illusion_frenzy_target','requiem_illusion_calm_touch',
    'requiem_illusion_calm_target','requiem_illusion_fear_touch','requiem_illusion_fear_target','requiem_illusion_courage_touch'
local def=assert(balance.illusion.controls[id])
local function ranged(options)
    local f=helpers.ranged(options);f.hasMind=false;f.hasEmotion=false
    f.playerInterfaces.RequiemActorPerks.isActive=function(perk)
        if perk=='requiem.illusion.mind_manipulation' then return f.hasMind end
        return perk=='requiem.illusion.emotional_manipulation' and f.hasEmotion
    end
    return f
end
local f=ranged()
local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.player.illusionBase=base;f.hasEmotion=true;f.hasMind=false
    local emotionOnly=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    near(emotionOnly.power,20);near(emotionOnly.durationSeconds,30);near(emotionOnly.wardPower,35)
    assert(not emotionOnly.empoweredAvailable)
    f.hasMind=true;f.hasEmotion=false
    local normal=20*(1+math.min(base,100)/100)
    near(rules.preview(f.player,id,false,f.playerInterfaces.RequiemActorPerks.isActive).power,normal)
    local empowered=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    assert(empowered.empoweredAvailable);near(empowered.power,normal*2)
    near(empowered.durationSeconds,30);near(empowered.wardPower,52.5)
end
assert(rules.ownerSlot(def)=='control');f.close()
report('PASS: actual Frenzy Mind-only base-skill power20–40/empowered40–80 and fixed30s, Emotion cannot scale or unlock')

for _,kind in ipairs({'npc','creature'})do
    f=ranged({kind=kind});f.hasMind=true;f.victim.level.current=35
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    local bolt=f.launch(true,'frozen-frenzy')
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and f.castXp==0 and not f.lastHit
        and #f.commits==1 and f.commits[1]=='frozen-frenzy' and #f.refunds==0)
    assert(f.launches[1].spellId==id..'_projectile' and f.launches[1].isFree and f.launches[1].unreflectable)
    f.hasMind=false;f.hasEmotion=true;f.player.illusionBase=0;f.victim.position.x=90
    f.impact(bolt)
    assert(f.adds==1 and f.rolls==1 and f.lastHit.wardChecked and f.result().result=='APPLIED')
    near(f.lastHit.power,80);near(f.lastHit.wardPower,52.5);near(f.lastHit.durationSeconds,30);near(state(f).power,40)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(not state(f).sourceConfirmed and f.rawXp==0)
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and #f.commits==1)
    f.step(.2);assert(f.owner.interface.getKind()=='frenzy' and f.owner.interface.isControlled()
        and f.victim.fight.modifier==1000 and f.victim.flee.modifier==0)
    assert(f.calmed and f.cancelled and #f.aiRemoves==0 and #f.packages==4 and f.aiStarts==0)
    for _,resource in ipairs({'health','fatigue','magicka'})do
        assert(not f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
    end
    f.victim.health.current=50;f.step(.3);assert(f.owner.interface.isControlled());near(f.rawXp,.05)
    local ownerSave,xpSave=f.owner.engineHandlers.onSave(),f.xpReceiver.engineHandlers.onSave()
    local globalSave=f.global.engineHandlers.onSave()
    reload(f);f.xpReceiver.engineHandlers.onLoad(xpSave);f.global.engineHandlers.onLoad(globalSave)
    assert(f.adds==1 and state(f).sourceId==ownerSave.state.sourceId);near(f.rawXp,.05)
    f.paused=true;f.step(50);near(f.rawXp,.05);f.paused=false;f.step(.25);near(f.rawXp,.075)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
        sourceId=ownerSave.state.sourceId,totalSeconds=.75});near(f.rawXp,.075)
    assert(#f.commits==1 and #f.refunds==0 and f.castXp==0);f.close()
end
-- Emotion alone retains normal power even when empowerment is requested.
f=ranged();f.hasEmotion=true;f.impact(f.launch(true,'emotion-only'))
near(f.lastHit.power,20);near(f.lastHit.wardPower,35);f.step(.1);near(f.rawXp,.01);f.close()
for _,ending in ipairs({'wall','expiry','current-load'})do
    f=ranged();local bolt=f.launch(false,'spent-miss')
    if ending=='wall' then f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=bolt,
        hitObject={isValid=function()return true end},hitPos=f.victim.position})
    elseif ending=='expiry' then f.global.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt})
    else local saved=f.global.engineHandlers.onSave();f.client.engineHandlers.onLoad()
        f.global.engineHandlers.onLoad(saved);f.impact(bolt)end
    f.drain();f.step(.1)
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and f.castXp==0 and #f.commits==1 and #f.refunds==0);f.close()
end
report('PASS: actual Frenzy750 carrier/global/Ward/victim/XP, frozen Mind power/payment, one typed defense, damage persistence and no launch/miss/load/cast XP')

-- Native Fight alone does not select bystanders in Lua's ordinary observer.
-- Execute the agreed one-attempt acquisition with actual actor-local owner.
for _,kind in ipairs({'npc','creature'})do
    f=fixture({spellId=id,kind=kind});table.remove(f.packages,4)
    local closest=f.addNearbyActor('nearest-npc','npc',f.victim.position+(f.player.position-f.victim.position)*.25)
    f.addNearbyActor('farther-creature','creature',f.player.position*3)
    local rays=0
    f.nearby.castRay=function(origin,target,options)
        rays=rays+1;near(origin.z,kind=='npc' and 120 or 70);near(target.z,75)
        assert(options.ignore==f.victim and options.collisionType==7)
        return {hit=false}
    end
    f.cast(20);assert(f.aiStarts==0);f.step(.1)
    assert(f.owner.interface.isFrenzied() and f.aiStarts==1 and f.packages[4].target==closest
        and f.packages[4].cancelOther==false and #f.aiRemoves==0 and rays>0)
    assert(f.packages[1].type=='Follow' and f.packages[2].type=='Travel' and f.packages[3].type=='Pursue')
    reload(f);f.step(.2);assert(f.aiStarts==1)
    f.owner.engineHandlers.onInactive();f.flush()
    assert(f.aiStarts==1 and #f.packages==4 and f.packages[4].target==closest
        and #f.aiRemoves==0 and f.victim.fight.modifier==0 and not f.calmed);f.close()
end
for _,kind in ipairs({'npc','creature','player','follower','undead','daedra','construct'})do
    f=fixture({spellId=id});table.remove(f.packages,4);f.nearby.actors={}
    local category=kind=='undead' or kind=='daedra' or kind=='construct'
    local target=kind=='player' and f.player or f.addNearbyActor('candidate',kind=='follower' and 'npc' or category and 'creature' or kind,
        f.player.position*.5)
    if kind=='player' then f.nearby.actors={target}end
    if kind=='follower' then target.packages={{type='Follow',target=f.player}}end
    if category then target.nativeType=kind;target.recordId=kind=='construct' and 'centurion_sphere' or kind end
    f.cast(20);f.step(.1);assert(f.aiStarts==1 and f.packages[4].target==target,kind);f.close()
end
for _,mode in ipairs({'invalid','disabled','dead','immobile','out-of-processing','not-actor','no-cell','foreign-space','out-of-radius','invisible','chameleon','invalid-invisibility','invalid-chameleon','wall','ray-error'})do
    f=fixture({spellId=id});table.remove(f.packages,4)
    local bad=f.addNearbyActor('excluded','npc',f.player.position*.25)
    if mode=='invalid' then bad.isValid=function()return false end
    elseif mode=='disabled' then bad.enabled=false
    elseif mode=='dead' then bad.dead=true
    elseif mode=='immobile' then bad.incapacitated=true
    elseif mode=='out-of-processing' then bad.inProcessing=false
    elseif mode=='not-actor' then bad.kind=nil
    elseif mode=='no-cell' then bad.cell=nil
    elseif mode=='foreign-space' then f.victim.cell={isInSameSpace=function(_,actor)return actor~=bad end}
    elseif mode=='out-of-radius' then bad.position=f.player.position*10.01
    elseif mode=='invisible' then bad.effects.invisibility=1
    elseif mode=='chameleon' then bad.effects.chameleon=100
    elseif mode=='invalid-invisibility' then bad.effects.invisibility=0/0
    elseif mode=='invalid-chameleon' then bad.effects.chameleon=math.huge
    elseif mode=='wall' or mode=='ray-error' then
        f.nearby.castRay=function(_,target)
            if target.y==bad.position.y then
                if mode=='ray-error' then error('engine ray unavailable')end
                return {hit=true}
            end
            return {hit=false}
        end
    end
    f.cast(20);f.step(.1)
    assert(f.aiStarts==1 and f.packages[4].target==f.player,mode..' must not be acquired');f.close()
end
f=fixture({spellId=id});table.remove(f.packages,4);f.nearby.actors={}
f.cast(20);f.step(.1);assert(f.owner.interface.isFrenzied() and f.aiStarts==0)
local later=f.addNearbyActor('after-attempt','npc',f.player.position*.5)
f.step(.2);assert(f.aiStarts==0,'one source cannot search again after a failed acquisition')
f.cast(20,'requiem:illusion:2');f.step(.1)
assert(f.aiStarts==1 and f.packages[4].target==later,'new source permits a new single attempt');f.close()
f=fixture({spellId=id});table.remove(f.packages,4);f.cast(20)
assert(not state(f).sourceConfirmed);reload(f);f.step(.1);f.step(.1)
assert(f.owner.interface.isFrenzied() and f.aiStarts==1 and f.adds==1,
    'queued-source current load must finish one unattempted Combat acquisition without replaying native add')
local saved=f.owner.engineHandlers.onSave()
assert(saved.state.frenzyCombatInitialized)
table.remove(f.packages,4);reload(f);f.step(.1)
assert(f.aiStarts==1 and #f.packages==3,'load cannot repeat an attempted acquisition when Combat disappeared');f.close()
for _,dependency in ipairs({'actors','castRay','collision-type','ai-start'})do
    f=ranged()
    if dependency=='actors' then f.nearby.actors=nil
    elseif dependency=='castRay' then f.nearby.castRay=nil
    elseif dependency=='collision-type' then f.nearby.COLLISION_TYPE=nil
    else f.victimInterfaces.AI.startPackage=nil end
    f.impact(f.launch(false));assert(f.result().result=='ERROR' and f.result().reason=='behavior-unavailable'
        and f.adds==0 and f.rawXp==0 and #f.commits==1 and #f.refunds==0,dependency);f.close()
end
f=ranged();table.remove(f.packages,4)
f.victimInterfaces.AI.startPackage=function()error('native AI fault')end
f.impact(f.launch(false));f.step(.1)
assert(not state(f) and count(f)==0 and f.victim.fight.modifier==0 and f.rawXp==0);f.close()
report('PASS: Frenzy one-attempt nearest visible living/movable1000 acquisition, typed eye/LoS filters, Player/Creature/follower eligibility, no retry or save/load Combat replay')

for _,case in ipairs({{resistance=100,reason='resisted'},{absorption=100,reason='absorbed'},
        {level=21,reason='resisted'}})do
    f=ranged();f.victim.effects.resistmagicka=case.resistance;f.victim.effects.spellabsorption=case.absorption
    if case.level then f.victim.level.current=case.level end
    local bolt=f.launch(false,case.reason);f.impact(bolt)
    assert(f.result().result=='SPENT' and f.result().reason==case.reason and f.adds==0
        and f.rolls==(case.absorption and 1 or 0) and f.rawXp==0 and f.castXp==0)
    f.impact(bolt);assert(f.rolls==(case.absorption and 1 or 0) and #f.commits==1 and #f.refunds==0);f.close()
end
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
        {kind='creature',recordId='centurion_sphere'},{vampirism=100}})do
    f=ranged(options);f.victim.effects.spellabsorption=100;f.impact(f.launch(false))
    assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0 and f.rawXp==0);f.close()
end
-- Courage only protects against Fear; it coexists independently with Frenzy.
f=ranged();f.cast(1,'requiem:illusion:9',true,courage,30);f.step(.01)
local encouraged=f.owner.engineHandlers.onSave().courage.activeSpellId
f.impact(f.launch(false));f.step(.1)
assert(state(f).spellId==id and f.owner.interface.isEncouraged() and count(f)==2
    and f.sources[encouraged] and f.victim.fight.modifier==1000 and f.victim.flee.modifier==-2000)
reload(f);assert(state(f).spellId==id and f.owner.interface.isEncouraged() and count(f)==2);f.close()

local controls={calm,calmTarget,fear,fearTarget,id}
for _,firstId in ipairs(controls)do for _,second in ipairs(controls)do
    if firstId==id or second==id then
        f=fixture({spellId=firstId});f.cast(40,'requiem:illusion:1',true,firstId);f.step(.2)
        local owned=state(f).activeSpellId
        f.cast(20,'requiem:illusion:2',true,second)
        assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[owned])
        f.cast(40,'requiem:illusion:3',true,second);f.step(.1)
        assert(state(f).spellId==second and not f.sources[owned] and count(f)==1)
        local kind=balance.illusion.controls[second].kind
        near(f.victim.fight.modifier,kind=='frenzy' and 1000 or kind=='calm' and -100 or 0)
        near(f.victim.flee.modifier,kind=='fear' and 1000 or 0)
        reload(f);f.step(.1);assert(count(f)==1);f.close()
    end
end end
for _,previous in ipairs({calm,calmTarget,fear,fearTarget})do
    f=fixture({spellId=previous});f.cast(20,'requiem:illusion:1',true,previous)
    f.cast(40,'requiem:illusion:2',true,id);f.cast(60,'requiem:illusion:3',true,previous)
    f.step(.01);f.step(.01)
    assert(state(f).spellId==previous and state(f).power==60 and count(f)==1)
    reload(f);f.step(.01);assert(count(f)==1);f.close()
end
f=fixture({spellId=calm});f.cast(20,'requiem:illusion:1',true,calm);f.cast(40,'requiem:illusion:2',true,id)
assert(state(f).deferredAdd);reload(f);f.step(.01)
assert(not state(f) and count(f)==0,'load replayed unsubmitted Frenzy replacement');f.close()
report('PASS: Frenzy ordinary defenses/eligibility, Courage coexistence and all Touch/ranged Calm/Fear/Frenzy strongest/queued current-save replacement without native stacking')

f=fixture({spellId=id});f.cast(20);f.step(.2);local owned=state(f).activeSpellId
f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster=f.player,
    effects={{durationLeft=60}},frenzy=50};f.victim.fight.modifier=f.victim.fight.modifier+50
f.cast(40,'requiem:illusion:2',true,calm);f.step(.1)
assert(not f.sources[owned] and f.sources.foreign and count(f)==2 and f.victim.fight.modifier==-50)
f.owner.engineHandlers.onInactive();f.flush()
assert(f.sources.foreign and count(f)==1 and f.victim.fight.modifier==50);f.close()
f=ranged();f.impact(f.launch(false));f.step(1);near(f.rawXp,.1);local earlier=f.lastHit.sourceId
f.cast(40,'requiem:illusion:2',true,fear);f.step(.5);near(f.rawXp,.15)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
    sourceId=earlier,totalSeconds=10});near(f.rawXp,.15)
local xpSave=f.xpReceiver.engineHandlers.onSave()
assert(xpSave.latest[f.victim.id..':control'].sequence==2)
f.xpReceiver.engineHandlers.onLoad(xpSave)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=fear,target=f.victim,
    sourceId='requiem:illusion:2',totalSeconds=.5});near(f.rawXp,.15);f.close()
for _,fps in ipairs({30,60,144})do
    f=ranged();f.impact(f.launch(false))
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);assert(not state(f) and count(f)==0 and f.castXp==0 and f.victim.fight.modifier==0);f.close()
end
for _,ending in ipairs({'source-loss','death','inactive','disabled-load','queued-fail'})do
    f=ranged();if ending=='queued-fail' then f.addFault=true end;f.impact(f.launch(false))
    if ending=='source-loss' then f.step(.2);local owned=state(f).activeSpellId
        f.sources[owned]=nil;f.victim.fight.modifier=0;f.owner.engineHandlers.onUpdate(.1);near(f.rawXp,.02)
    elseif ending=='death' then f.victim.dead=true;f.step(.1)
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive();f.flush();f.step(.1)
    elseif ending=='disabled-load' then reload(f);balance.illusion.enabled=false;f.step(.1);balance.illusion.enabled=true
    else f.step(.1)end
    assert(not state(f) and count(f)==0 and f.castXp==0 and f.victim.fight.modifier==0,
        'Frenzy cleanup failed: '..ending)
    if ending~='source-loss' then near(f.rawXp,0)end
    f.close()
end
report('PASS: Frenzy foreign-source preservation, shared control XP ordering/save dedup, exact30s at30/60/144FPS and queued/source/death/inactive/disabled cleanup')
