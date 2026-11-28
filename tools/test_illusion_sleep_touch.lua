-- Actual shared Touch/typed Ward/control/XP; mock only engine contexts and queues.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local fixture=assert(loadstring(assert(read('tools/test_illusion_control_actor.lua'):match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
local integrated=assert(loadstring(assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_sleep_touch'
local def=assert(balance.illusion.controls[id])
local function clearCombat(f)
    for n=#f.packages,1,-1 do if f.packages[n].type=='Combat' then table.remove(f.packages,n)end end
end
local function actor(options)
    options=options or {};options.spellId=options.spellId or id
    local f=fixture(options);clearCombat(f);return f
end
local function touch(options)
    options=options or {};options.spellId=id
    local f=integrated(options);clearCombat(f);f.hasMind=false;f.hasEmotion=false
    f.playerInterfaces.RequiemActorPerks.isActive=function(perk)
        return perk=='requiem.illusion.mind_manipulation' and f.hasMind
            or perk=='requiem.illusion.emotional_manipulation' and f.hasEmotion
    end
    return f
end
local function state(f)return f.owner.engineHandlers.onSave().state end
local function count(f)
    local n=0;for _,v in pairs(f.sources)do if type(v)=='table' and v.activeSpellId then n=n+1 end end;return n
end
local function wardCount(f)
    local n=0;for _,e in ipairs(f.globals)do if e.event=='RequiemIllusionControlWardCheck' then n=n+1 end end;return n
end
local function reload(f)
    local saved=f.owner.engineHandlers.onSave();local adds,reports=f.adds,#f.xp
    local oldSelf,oldI,oldNearby,oldUtil=package.loaded['openmw.self'],package.loaded['openmw.interfaces'],
        package.loaded['openmw.nearby'],package.loaded['openmw.util']
    package.loaded['openmw.self']=f.victim;package.loaded['openmw.interfaces']=f.interfaces
    package.loaded['openmw.nearby']=f.nearby;package.loaded['openmw.util']=f.actorUtil
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface;f.owner.engineHandlers.onLoad(saved)
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=oldSelf,oldI
    package.loaded['openmw.nearby'],package.loaded['openmw.util']=oldNearby,oldUtil
    assert(f.adds==adds and #f.xp==reports,'Sleep load replayed a source or XP')
end

local f=touch();local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.player.illusionBase=base;f.hasEmotion=true;f.hasMind=false
    local p=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    near(p.power,20);near(p.wardPower,35);assert(not p.empoweredAvailable)
    f.hasMind=true;f.hasEmotion=false
    near(rules.preview(f.player,id,false,f.playerInterfaces.RequiemActorPerks.isActive).power,
        20*(1+math.min(base,100)/100))
    p=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    near(p.power,40*(1+math.min(base,100)/100));near(p.durationSeconds,30);near(p.wardPower,52.5)
end
assert(rules.ownerSlot(def)=='control')
package.loaded['openmw.animation']={}
local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
local animation=require('scripts.Requiem.cast_animation')
assert(animation.resolve(profile,'preparedNormal').group=='requiemcastaimedleft' and animation.resolve(profile,'quick').group=='requiemcastaimedleft')
assert(animation.resolve(profile,'preparedEmpowered').group=='requiemcastaimedboth');f.close()

for _,kind in ipairs({'npc','creature'})do
    f=touch({kind=kind});f.hasMind=true;f.victim.level.current=35
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    f.client.interface.release(id,true,'frozen-sleep')
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and #f.rays==1)
    f.hasMind=false;f.hasEmotion=true;f.player.illusionBase=0
    f.rays[1]({hitObject=f.victim,hitPos=f.victim.position});f.drain()
    assert(f.result().result=='APPLIED' and f.adds==1 and f.rolls==1 and wardCount(f)==1)
    near(f.lastHit.power,80);near(f.lastHit.wardPower,52.5);near(state(f).power,40)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId)
        and f.lastAdd.caster==f.victim and state(f).nativeCaster==f.victim and state(f).attacker==f.player)
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(f.rawXp==0 and f.castXp==0 and #f.commits==1 and #f.refunds==0)
    f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit);assert(f.adds==1 and f.rolls==1)
    f.step(.2)
    assert(f.owner.interface.isSleeping() and f.victim.paralyze==0 and f.knockout.has('sleep:'..state(f).sourceId) and f.calmed and f.cancelled
        and #f.aiRemoves==0 and f.aiStarts==0 and #f.packages==3)
    assert(f.victim.fight.base==90 and f.victim.fight.modifier==0 and f.victim.flee.modifier==0
        and f.knockout.virtualCurrent()==100 and f.victim.fatigue.current<0 and f.victim.magicka.current==80)
    assert(not f.owner.interface.onHostileHit({attacker=f.victim,successful=true,damage={health=0}}),
        'private native self-cast cannot wake itself')
    f.victim.health.current=80;f.knockout.setVirtualCurrent(0);f.step(.3)
    assert(f.owner.interface.isSleeping());near(f.rawXp,.05)
    local ownerSave,xpSave=f.owner.engineHandlers.onSave(),f.xpReceiver.engineHandlers.onSave()
    assert(f.sources[ownerSave.state.activeSpellId].caster==f.victim)
    reload(f);f.xpReceiver.engineHandlers.onLoad(xpSave)
    assert(f.owner.interface.isSleeping() and state(f).nativeCaster==f.victim and f.adds==1)
    f.paused=true;f.step(50);near(f.rawXp,.05);f.paused=false;f.step(.25);near(f.rawXp,.075)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
        sourceId=ownerSave.state.sourceId,totalSeconds=.75});near(f.rawXp,.075)
    f.close()
end
report('PASS: real Sleep Touch/typed Ward/Mind snapshot, one defense/inert self-caster marker, shared resource lease without AI changes, current save/pause/effect-time XP without replay')

-- Initial cast receipt and the returned Ward receipt each query local victim AI.
for _,race in ipairs({'already-combat','after-release','during-ward'})do
    f=touch()
    if race=='already-combat' then f.packages[#f.packages+1]={type='Combat',target=f.player}end
    if race=='during-ward' then
        local send=f.victim.sendEvent;local inserted=false
        f.victim.sendEvent=function(target,event,data)
            send(target,event,data)
            if event=='RequiemIllusionControlHit' and data.wardChecked~=true and not inserted then
                inserted=true;f.packages[#f.packages+1]={type='Combat',target=f.player}
            end
        end
    end
    f.client.interface.release(id,false,race)
    if race=='after-release' then f.packages[#f.packages+1]={type='Combat',target=f.player}end
    f.rays[1]({hitObject=f.victim,hitPos=f.victim.position});f.drain()
    assert(f.result().result=='SPENT' and f.result().reason=='target-in-combat'
        and f.adds==0 and f.rolls==0 and f.rawXp==0 and f.castXp==0
        and wardCount(f)==(race=='during-ward' and 1 or 0),race)
    assert(#f.commits==1 and #f.refunds==0);f.close()
end
for _,unavailable in ipairs({'missing','throws','nil'})do
    f=touch();local original=f.victimInterfaces.AI.getTargets
    if unavailable=='missing' then f.victimInterfaces.AI.getTargets=nil else
    f.victimInterfaces.AI.getTargets=function(kind)
        if kind~='Combat' then return original(kind)end
        if unavailable=='throws' then error('local AI unavailable')end
    end
    end
    f.release(false,'ai-'..unavailable)
    assert(f.result().result=='ERROR' and f.result().reason=='behavior-unavailable'
        and f.adds==0 and f.rolls==0 and wardCount(f)==0);f.close()
end
-- An ERROR on the returned Ward receipt closes the source permanently; an old
-- receipt must not apply a refunded/finished cast after a transient AI recovery.
f=touch();local originalTargets=f.victimInterfaces.AI.getTargets;local originalSend=f.victim.sendEvent
f.victim.sendEvent=function(target,event,data)
    originalSend(target,event,data)
    if event=='RequiemIllusionControlHit' and data.wardChecked~=true then
        f.victimInterfaces.AI.getTargets=function(kind)
            if kind=='Combat' then error('AI unavailable on Ward return')end
            return originalTargets(kind)
        end
    end
end
f.release(false,'ward-ai-error')
assert(f.result().result=='ERROR' and f.adds==0 and wardCount(f)==1
    and #f.refunds==1 and #f.commits==0 and f.rawXp==0)
f.victimInterfaces.AI.getTargets=originalTargets
f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and #f.refunds==1 and #f.commits==0,
    'terminal Ward/AI ERROR source must not apply after a duplicated recovered receipt');f.close()
-- Sleep never needs an AI Combat writer; routine packages remain native.
f=touch();f.victimInterfaces.AI.startPackage=nil;f.release(false,'readonly-ai');f.step(.1)
assert(f.owner.interface.isSleeping() and f.aiStarts==0 and #f.aiRemoves==0);f.close()
for _,case in ipairs({{mr=100,reason='resisted'},{absorb=100,reason='absorbed'},{level=21,reason='resisted'}})do
    f=touch();f.victim.effects.resistmagicka=case.mr;f.victim.effects.spellabsorption=case.absorb
    if case.level then f.victim.level.current=case.level end
    f.release(false,'spent');assert(f.result().reason==case.reason and f.adds==0 and f.rawXp==0
        and f.rolls==(case.absorb and 1 or 0) and #f.commits==1 and #f.refunds==0);f.close()
end
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
        {kind='creature',recordId='centurion_sphere'},{vampirism=100}})do
    f=touch(options);f.victim.effects.spellabsorption=100;f.release(false,'category')
    assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0 and f.rawXp==0);f.close()
end
report('PASS: Sleep local no-Combat cast/hit and Ward race gates before defenses; unavailable AI fails closed, no AI writer required, one ordinary resistance/absorption/eligibility result')

for _,race in ipairs({'combat','ai-failure'})do
    f=actor({spellId='requiem_illusion_calm_touch'})
    f.cast(20,'requiem:illusion:1',true,'requiem_illusion_calm_touch')
    f.cast(40,'requiem:illusion:2',true,id);assert(state(f).deferredAdd and f.adds==1)
    if race=='combat' then f.packages[#f.packages+1]={type='Combat',target=f.player}
    else f.interfaces.AI.getTargets=function()error('AI changed during cleanup')end end
    f.step(.01);f.step(.01)
    assert(not state(f) and f.adds==1 and count(f)==0 and f.victim.paralyze==0 and #f.xp==0,
        'deferred Sleep must recheck immediately before native add: '..race);f.close()
end

for _,miss in ipairs({{successful=false,attacker=true},{successful=true,attacker=false},
        {successful=true,self=true},{successful=true,invalid=true},{successful=true,notActor=true}})do
    f=actor();f.cast(20);f.step(.2)
    local attacker=miss.self and f.victim or miss.attacker and f.player
    if miss.invalid then attacker={isValid=function()return false end,kind='npc'}
    elseif miss.notActor then attacker={isValid=function()return true end}end
    assert(not f.owner.interface.onHostileHit({attacker=attacker,successful=miss.successful,damage={health=100}}))
    assert(f.owner.interface.isSleeping());f.close()
end
for _,route in ipairs({'onHostileHit','onResolvedDamage'})do
    for _,damage in ipairs({0,1})do
        f=actor();f.cast(20);f.step(.25)
        assert(f.owner.interface[route]({attacker=f.player,successful=true,damage={health=damage},
            spellId='requiem_nightmare',nightmare=true,requiemNightmare=true,requiemSleepExempt=true}))
        f.flush();assert(not state(f) and f.victim.paralyze==0 and #f.aiRemoves==0 and f.aiStarts==0)
        near(f.xp[#f.xp],.25);f.close()
    end
end
-- Exact inert Sleep marker cleanup cannot remove a foreign Paralyze source.
f=actor();f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster=f.victim,
    effects={{durationLeft=60}},paralyze=1};f.victim.paralyze=1
f.cast(20);f.step(.2);local owned=state(f).activeSpellId
assert(owned~='foreign' and f.victim.paralyze==1)
reload(f);assert(state(f).activeSpellId==owned)
f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}});f.flush()
assert(not state(f) and not f.sources[owned] and f.sources.foreign and f.victim.paralyze==1
    and f.victim.fight.modifier==0 and f.victim.flee.modifier==0);f.close()
report('PASS: Sleep hostile accepted zero/positive contact wakes; miss/no Actor/self/environment cannot wake; arbitrary Nightmare tags give no exemption and foreign Paralyze is preserved')

-- Execute the real final Combat tail and existing attributed elemental delivery.
local combatSource=read('scripts/Requiem/combat.lua')
local bridge=assert(combatSource:match('(interface%.adjustDamageForDifficulty = function%(attack, defendant%).-\nend)'))
local construct=assert(loadstring('return function(interface,baseCombat,I,self)\n'..bridge..'\nend'))()
local function combatTail(f)
    local combat=f.interfaces.Combat
    combat.ATTACK_SOURCE_TYPES={Magic='magic',Melee='melee',Ranged='ranged',Unspecified='unspecified'}
    local interface={};construct(interface,{adjustDamageForDifficulty=function()end},f.interfaces,f.victim)
    return interface.adjustDamageForDifficulty
end
for _,kind in ipairs({'melee','ranged'})do
    f=actor();f.cast(20);f.step(.25);local tail=combatTail(f)
    tail({attacker=f.player,sourceType=kind,successful=true,damage={health=0,fatigue=0,magicka=0}},f.victim)
    f.flush();assert(not state(f) and f.victim.paralyze==0);near(f.xp[#f.xp],.25);f.close()
end
f=actor();f.cast(20);f.step(.25);local tail=combatTail(f)
f.victim.effects.requiem_blur=40;f.roll=0
package.loaded['scripts.Requiem.physical_avoidance']=nil
local avoidance=require('scripts.Requiem.physical_avoidance')
local avoided={attacker=f.player,sourceType='melee',successful=true,damage={health=10,fatigue=1}}
avoidance.apply(f.victim,avoided);assert(not avoided.successful and avoided.damage.health==0)
tail(avoided,f.victim);assert(f.owner.interface.isSleeping())
tail({attacker=f.player,sourceType='ranged',successful=false,damage={health=0}},f.victim)
assert(f.owner.interface.isSleeping());f.close()
f=actor();f.cast(20);f.step(.25);tail=combatTail(f);local contacts={}
f.interfaces.Combat.onHit=function(attack)contacts[#contacts+1]=attack;tail(attack,f.victim)end
require('scripts.Requiem.elemental_hit_delivery').apply(f.interfaces.Combat,f.player,0,1,0,f.victim)
f.flush();assert(not state(f) and #contacts==2 and contacts[1].attacker==f.player
    and contacts[1].damage.health==0 and contacts[2].attacker==nil);near(f.xp[#f.xp],.25);f.close()
-- Fully resisted accepted impact wakes without another damage/aggression packet.
-- Absorption returns earlier and leaves the sleeping owner untouched.
for _,outcome in ipairs({'resisted','absorbed'})do
    f=actor();f.cast(20);f.step(.25);tail=combatTail(f);contacts={}
    f.interfaces.Combat.onHit=function(attack)contacts[#contacts+1]=attack;tail(attack,f.victim)end
    local core,types=package.loaded['openmw.core'],package.loaded['openmw.types']
    core.magic.effects={records={}};types.Static={record=function()return nil end}
    package.loaded['openmw.animation']={}
    if outcome=='resisted' then f.victim.effects.resistfire=100
    else f.victim.effects.spellabsorption=100;f.roll=0 end
    local elemental=dofile('scripts/Requiem/elemental_stream_actor.lua')
    local hit={attacker=f.player,hitId='sleep-contact',wardChecked=true,spellId='requiem_firesparks_segment',
        damage=10,resourceDamage=0}
    elemental.eventHandlers.RequiemElementalStreamHit(hit);f.flush()
    assert(#contacts==0 and f.victim.health.current==100,'zero outcome must not add a Combat packet')
    if outcome=='resisted' then assert(not state(f) and f.victim.paralyze==0)
    else assert(f.owner.interface.isSleeping() and f.victim.paralyze==0 and f.victim.fatigue.current<0)end
    local rolls=f.rolls;elemental.eventHandlers.RequiemElementalStreamHit(hit)
    assert(f.rolls==rolls,'duplicate elemental impact cannot roll/wake twice');f.close()
end
report('PASS: actual Combat tail zero melee/ranged wake, actual Avoidance/failed contact stays asleep, attributed elemental resource hit wakes, fully resisted real impact wakes without packet and absorption does not')

local courage='requiem_illusion_courage_touch'
f=actor();f.cast(20);f.cast(1,'requiem:illusion:9',true,courage,30);f.step(.1)
assert(f.owner.interface.isSleeping() and f.owner.interface.isEncouraged() and count(f)==2)
reload(f);f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}});f.flush()
assert(not state(f) and f.owner.interface.isEncouraged() and count(f)==1);f.close()
local controls={'requiem_illusion_calm_touch','requiem_illusion_calm_target','requiem_illusion_fear_touch',
    'requiem_illusion_fear_target','requiem_illusion_frenzy_target',id}
for _,firstId in ipairs(controls)do for _,second in ipairs(controls)do
    if firstId==id or second==id then
        f=actor({spellId=firstId});f.cast(40,'requiem:illusion:1',true,firstId);f.step(.2)
        clearCombat(f) -- a concluded prior battle is required before Sleep.
        local owned=state(f).activeSpellId
        f.cast(20,'requiem:illusion:2',true,second)
        assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[owned])
        f.cast(40,'requiem:illusion:3',true,second);f.step(.1)
        assert(state(f).spellId==second and count(f)==1 and not f.sources[owned])
        near(f.victim.paralyze,0)
        reload(f);assert(count(f)==1);f.close()
    end
end end
f=actor({spellId='requiem_illusion_calm_touch'});f.cast(20,'requiem:illusion:1',true,'requiem_illusion_calm_touch')
f.cast(40,'requiem:illusion:2',true,id);assert(state(f).deferredAdd);reload(f);f.step(.01)
assert(not state(f) and count(f)==0 and f.victim.paralyze==0,'load replayed unsubmitted Sleep replacement');f.close()
for _,fps in ipairs({30,60,144})do
    f=touch();f.release(false,'fps')
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);assert(not state(f) and f.victim.paralyze==0 and f.castXp==0);f.close()
end
for _,ending in ipairs({'source-loss','death','inactive','disabled-load','queued-fail'})do
    f=touch();if ending=='queued-fail' then f.addFault=true end;f.release(false,ending)
    if ending=='source-loss' then f.step(.2);f.sources[state(f).activeSpellId]=nil;f.victim.paralyze=0
        f.owner.engineHandlers.onUpdate(.1);near(f.rawXp,.02)
    elseif ending=='death' then f.victim.dead=true;f.step(.1)
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive();f.flush();f.step(.1)
    elseif ending=='disabled-load' then reload(f);balance.illusion.enabled=false;f.step(.1);balance.illusion.enabled=true
    else f.step(.1)end
    assert(not state(f) and count(f)==0 and f.victim.paralyze==0 and f.castXp==0 and #f.aiRemoves==0)
    if ending~='source-loss' then near(f.rawXp,0)end;f.close()
end
report('PASS: Sleep/Courage independent ownership, common strongest slot/current-load/queued cleanup,30/60/144FPS effect XP and source/death/inactive/disabled/native-failure cleanup')
-- The public hostile Sleep retains the original caster for witnessed Assault.
-- Its private harmless self-caster marker never substitutes that crime route.
local crimeSource=assert(read('tools/test_illusion_fear_crime.lua'):match('^(.-)\n%-%- Victim%-only'))
local changed
crimeSource,changed=crimeSource:gsub("local spell='requiem_illusion_fear_touch'","local spell='requiem_illusion_sleep_touch'",1)
assert(changed==1)
local crimeFixture=assert(loadstring(crimeSource..'\nreturn fixture'))()
f=crimeFixture();f.release(false,'victim-alone');f.tick(.01);f.tick(1.1)
assert(f.owner.interface.isSleeping() and #f.crimes==0 and f.aiStarts==0);f.close()
f=crimeFixture();local witness=f.addActor('independent-witness');f.release(false,'seen-sleep')
assert(#f.crimes==0 and not state(f).sourceConfirmed and f.lastAdd.caster==f.victim)
f.tick(.01)
assert(#f.crimes==1 and state(f).crimeEligible and state(f).crimeSubmitted
    and state(f).attacker==f.player and state(f).nativeCaster==f.victim and f.aiStarts==0)
local owned=state(f).sourceId
f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=owned,
    player=f.player,victim=f.victim,spellId=id,eligible=true})
f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
f.tick(.1);assert(#f.crimes==1 and f.adds==1 and #f.commits==1);f.close()
for _,mode in ipairs({'follower','blocked-vision','combat','mr','absorb','level','native-failure','reflected'})do
    f=crimeFixture();witness=f.addActor('observer')
    if mode=='follower' then witness.packages={{type='Follow',target=f.player}}
    elseif mode=='blocked-vision' then witness.los=false
    elseif mode=='combat' then f.packages={{type='Combat',target=f.player}}
    elseif mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='absorb' then f.victim.effects.spellabsorption=100;f.roll=0
    elseif mode=='level' then f.victim.level.current=21
    elseif mode=='native-failure' then f.addFault=true
    elseif mode=='reflected' then
        f.victim.sendEvent=function(_,event,data)
            if event=='RequiemIllusionControlHit' then data.reflected=true end
            f.owner.eventHandlers[event](data)
        end
    end
    f.release(false,mode);f.tick(.01);f.tick(2.1)
    assert(#f.crimes==0,mode..' cannot report Sleep Assault')
    if mode~='follower' and mode~='blocked-vision' then near(f.rawXp,0)end
    f.close()
end
f=crimeFixture();witness=f.addActor('saved-witness');f.release(false,'save-before-confirm')
local globalSave,ownerSave=f.saved(),f.owner.engineHandlers.onSave()
witness.visible=false;local queries=witness.sightQueries
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave);f.resetWitnessQueries()
f.tick(.01)
assert(#f.crimes==1 and witness.sightQueries==queries and f.adds==1)
globalSave=f.saved();ownerSave=f.owner.engineHandlers.onSave()
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave)
f.tick(.1);assert(#f.crimes==1 and f.adds==1);f.close()
report('PASS: real Sleep witness-only Assault preserves original caster, private harmless self-caster marker does not self-wake/seed, failed/Combat/reflected/follower/occluded outcomes give no crime and current gathered evidence is exact once')
