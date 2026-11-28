-- Actual ranged Sleep carrier, victim-local combat gate, native KO owner,
-- effect-time XP and witness-only Crimes; mocks only engine contexts/queues.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function replace(source,old,new)
    local first,last=source:find(old,1,true);assert(first,old)
    return source:sub(1,first-1)..new..source:sub(last+1)
end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
source=replace(source,"assert(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile')",
    "assert(def.kind=='sleep' and not def.breakOnDamage and def.delivery=='projectile')")
source=replace(source,"'requiem_illusion_calm_target'","'requiem_illusion_sleep_target'")
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,state=state,count=count}'))()
local state,count=helpers.state,helpers.count
local balance=require('scripts.Requiem.balance_config')
local id,touch,courage='requiem_illusion_sleep_target','requiem_illusion_sleep_touch','requiem_illusion_courage_touch'
local def=assert(balance.illusion.controls[id])
local function clearCombat(f)
    for n=#f.packages,1,-1 do if f.packages[n].type=='Combat' then table.remove(f.packages,n)end end
end
local function configure(f)
    clearCombat(f);f.hasMind=false;f.hasEmotion=false
    f.playerInterfaces.RequiemActorPerks.isActive=function(perk)
        return perk=='requiem.illusion.mind_manipulation' and f.hasMind
            or perk=='requiem.illusion.emotional_manipulation' and f.hasEmotion
    end
    return f
end
local function ranged(options)return configure(helpers.ranged(options))end
local function actor(options)
    options=options or {};options.spellId=options.spellId or id
    local f=helpers.fixture(options);clearCombat(f);return f
end
local function reload(f)
    local save=f.owner.engineHandlers.onSave();local beforeAdds,beforeXp=f.adds,#f.xp
    local priorSelf,priorI,priorNearby,priorUtil=package.loaded['openmw.self'],package.loaded['openmw.interfaces'],
        package.loaded['openmw.nearby'],package.loaded['openmw.util']
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=f.victim,f.interfaces
    package.loaded['openmw.nearby'],package.loaded['openmw.util']=f.nearby,f.actorUtil
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface;f.owner.engineHandlers.onLoad(save)
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=priorSelf,priorI
    package.loaded['openmw.nearby'],package.loaded['openmw.util']=priorNearby,priorUtil
    assert(f.adds==beforeAdds and #f.xp==beforeXp,'ranged Sleep current load replayed marker/XP')
end
local function wardCount(f)
    local n=0;for _,row in ipairs(f.globals)do if row.event=='RequiemIllusionControlWardCheck' then n=n+1 end end;return n
end

local f=ranged();local rules=require('scripts.Requiem.illusion_control_rules')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local profile=assert(profiles.get(id))
assert(profile.delivery=='projectile' and profile.projectileAim=='reticle' and profile.projectileCommitOnLaunch
    and profile.deferTargetCost and profile.effectTimeXp)
local meta=require('scripts.Requiem.spell_catalog').get(id)
assert(meta.school=='illusion' and meta.rank=='adept')
near(profiles.prepareTime(profile,false),.5)
for _,base in ipairs({0,25,50,100,200})do
    f.player.illusionBase=base;f.hasMind=false;f.hasEmotion=true
    local p=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    near(p.power,30);near(p.durationSeconds,30);near(p.wardPower,50);assert(not p.empoweredAvailable)
    f.hasMind=true;f.hasEmotion=false
    near(rules.preview(f.player,id,false,f.playerInterfaces.RequiemActorPerks.isActive).power,30*(1+math.min(base,100)/100))
    p=rules.preview(f.player,id,true,f.playerInterfaces.RequiemActorPerks.isActive)
    near(p.power,60*(1+math.min(base,100)/100));near(p.wardPower,75)
end
assert(rules.ownerSlot(def)=='control');f.close()
report('PASS: Adept ranged Sleep profile and Mind-only base30/60–120 scaling, fixed30s, Ward50/75 and0.5s preparation')

for _,kind in ipairs({'npc','creature'})do
    f=ranged({kind=kind});f.hasMind=true;f.victim.level.current=55
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50
    local bolt=f.launch(true,'frozen-sleep')
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and f.castXp==0 and not f.lastHit
        and #f.commits==1 and f.commits[1]=='frozen-sleep' and #f.refunds==0)
    assert(f.launches[1].spellId==id..'_projectile' and f.launches[1].isFree and f.launches[1].unreflectable)
    f.hasMind=false;f.hasEmotion=true;f.player.illusionBase=0;f.victim.position.x=90
    f.impact(bolt)
    assert(f.result().result=='APPLIED' and f.adds==1 and f.rolls==1 and wardCount(f)==1)
    near(f.lastHit.power,120);near(f.lastHit.wardPower,75);near(state(f).power,60)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId)
        and f.lastAdd.caster==f.victim and state(f).nativeCaster==f.victim and state(f).attacker==f.player)
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and wardCount(f)==1 and #f.commits==1 and #f.refunds==0)
    f.step(.2)
    assert(f.owner.interface.isSleeping() and f.knockout.has('sleep:'..state(f).sourceId)
        and f.knockout.virtualCurrent()==100 and f.victim.fatigue.current<0 and f.victim.paralyze==0
        and f.calmed and f.cancelled and f.aiStarts==0 and #f.aiRemoves==0 and #f.packages==3)
    assert(f.owner.interface.getActiveStatuses()[1].iconId==id..'_selector')
    f.step(.3);near(f.rawXp,.05)
    local ownerSave,xpSave,globalSave=f.owner.engineHandlers.onSave(),f.xpReceiver.engineHandlers.onSave(),f.global.engineHandlers.onSave()
    reload(f);f.xpReceiver.engineHandlers.onLoad(xpSave);f.global.engineHandlers.onLoad(globalSave)
    assert(f.adds==1 and state(f).sourceId==ownerSave.state.sourceId);near(f.rawXp,.05)
    f.paused=true;f.step(50);near(f.rawXp,.05);f.paused=false;f.step(.25);near(f.rawXp,.075)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
        sourceId=ownerSave.state.sourceId,totalSeconds=.75});near(f.rawXp,.075)
    f.close()
end
report('PASS: actual moving distant recipient/frozen Mind snapshot, one typed Ward/absorption/MR outcome, NPC+Creature inert self-caster marker/native KO, current save/pause/no reinjection or XP replay')

-- Combat is victim-local and authoritative at impact and at returned Ward.
for _,race in ipairs({'already-combat','after-launch','during-ward'})do
    f=ranged()
    if race=='already-combat' then f.packages[#f.packages+1]={type='Combat',target=f.player}end
    if race=='during-ward' then
        local send=f.victim.sendEvent;local inserted=false
        f.victim.sendEvent=function(target,event,data)
            send(target,event,data)
            if event=='RequiemIllusionControlHit' and not data.wardChecked and not inserted then
                inserted=true;f.packages[#f.packages+1]={type='Combat',target=f.player}
            end
        end
    end
    local bolt=f.launch(false,race)
    if race=='after-launch' then f.packages[#f.packages+1]={type='Combat',target=f.player}end
    f.impact(bolt)
    assert(f.result().result=='SPENT' and f.result().reason=='target-in-combat' and f.adds==0
        and f.rolls==0 and f.rawXp==0 and f.castXp==0 and #f.commits==1 and #f.refunds==0
        and wardCount(f)==(race=='during-ward' and 1 or 0),race)
    f.close()
end
f=ranged();f.packages[#f.packages+1]={type='Combat',target=f.player}
local bolt=f.launch(false,'combat-ended-in-flight');clearCombat(f);f.impact(bolt);f.step(.1)
assert(f.owner.interface.isSleeping(),'a battle ended during flight must permit Sleep at impact');f.close()
-- An engine marker queued after Ward is not yet an accepted Sleep. Its first
-- native confirmation must query victim AI before adding any Fatigue lease.
local touchFactory=assert(loadstring(assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
for _,spell in ipairs({touch,id})do
    for _,race in ipairs({'combat','ai-missing','ai-throw','ai-nil'})do
        if spell==id then f=ranged();f.impact(f.launch(false,'queued-'..race))
        else f=configure(touchFactory({spellId=touch}));f.release(false,'queued-'..race)end
        local before=assert(state(f));local sourceId=before.sourceId
        assert(before.nativeQueued and not before.sourceConfirmed and not before.sleepKnockoutAttempted
            and f.adds==1 and #f.commits==1 and #f.refunds==0 and f.rawXp==0)
        if race=='combat' then f.packages[#f.packages+1]={type='Combat',target=f.player}
        elseif race=='ai-missing' then f.victimInterfaces.AI.getTargets=nil else
            local original=f.victimInterfaces.AI.getTargets
            f.victimInterfaces.AI.getTargets=function(kind)
                if kind=='Combat' then if race=='ai-throw' then error('AI failed before native confirmation')end;return nil end
                return original(kind)
            end
        end
        f.step(.1)
        assert(not state(f) and count(f)==0 and not f.knockout.has('sleep:'..sourceId)
            and f.knockout.virtualCurrent()==100 and f.victim.fatigue.current==100 and f.rawXp==0
            and f.castXp==0 and f.aiStarts==0 and #f.aiRemoves==0 and not f.calmed and #f.refunds==0,
            spell..' queued native source accepted '..race)
        local replies=0
        for _,row in ipairs(f.events)do if row.event=='RequiemTargetedSpellResult'
            and row.data.result~='PROJECTILE_LAUNCHED' then replies=replies+1 end end
        assert(replies==1 and f.result().result=='APPLIED','queued confirmation emitted another final result')
        f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit);f.step(.1)
        assert(f.adds==1 and count(f)==0 and #f.commits==1 and #f.refunds==0 and f.rawXp==0)
        f.close()
    end
end
f=ranged();f.impact(f.launch(false));f.step(.1)
f.packages[#f.packages+1]={type='Combat',target=f.player};f.step(.1)
assert(f.owner.interface.isSleeping(),'already accepted Sleep was retroactively rejected for later Combat')
reload(f);f.step(.1);assert(f.owner.interface.isSleeping(),'current restored Sleep was rechecked as a fresh attempt');f.close()
report('PASS: real Touch+ranged queued-native Combat/unavailable-AI races clean own marker before native KO/XP/crime, one final result/no refund/replay; active/current restored accepted Sleep survives later Combat')
for _,unavailable in ipairs({'missing','throw','nil'})do
    f=ranged();bolt=f.launch(false,'ai-'..unavailable)
    if unavailable=='missing' then f.victimInterfaces.AI.getTargets=nil else
        f.victimInterfaces.AI.getTargets=function(kind)
            if kind=='Combat' then if unavailable=='throw' then error('AI unavailable')end;return nil end
            return {}
        end
    end
    f.impact(bolt);assert(f.result().result=='ERROR' and f.result().reason=='behavior-unavailable'
        and f.adds==0 and f.rolls==0 and wardCount(f)==0 and #f.commits==1 and #f.refunds==0)
    f.close()
end
for _,case in ipairs({{mr=100,reason='resisted'},{absorb=100,reason='absorbed'},{level=31,reason='resisted'}})do
    f=ranged();bolt=f.launch(false,case.reason)
    f.victim.effects.resistmagicka=case.mr;f.victim.effects.spellabsorption=case.absorb
    if case.level then f.victim.level.current=case.level end
    f.impact(bolt);assert(f.result().reason==case.reason and f.adds==0 and f.rawXp==0
        and f.rolls==(case.absorb and 1 or 0) and wardCount(f)==1 and #f.refunds==0);f.close()
end
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
        {kind='creature',recordId='centurion_sphere'},{vampirism=100}})do
    f=ranged(options);f.victim.effects.spellabsorption=100;f.impact(f.launch(false))
    assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0 and f.rawXp==0);f.close()
end
report('PASS: actual victim out-of-Combat recheck before/after Ward and after launch, combat-ended acceptance, fail-closed AI, impact-time defenses/eligibility and launched failure stays spent')

for _,ending in ipairs({'hostile-zero','hostile-damage','dispel','death','inactive','disabled-load','native-failure'})do
    f=ranged();if ending=='native-failure' then f.addFault=true end
    f.impact(f.launch(false,ending))
    if ending=='native-failure' then f.step(.1) else
        f.step(.2);assert(f.owner.interface.isSleeping())
        if ending=='hostile-zero' or ending=='hostile-damage' then
            assert(f.owner.interface.onHostileHit({attacker=f.player,successful=true,
                damage={health=ending=='hostile-zero' and 0 or 1}}));f.flush()
        elseif ending=='dispel' then f.sources[state(f).activeSpellId]=nil;f.owner.engineHandlers.onUpdate(.1)
        elseif ending=='death' then f.victim.dead=true;f.step(.1)
        elseif ending=='inactive' then f.owner.engineHandlers.onInactive();f.flush()
        else reload(f);balance.illusion.enabled=false;f.step(.1);balance.illusion.enabled=true end
    end
    assert(not state(f) and count(f)==0 and f.victim.paralyze==0 and f.knockout.virtualCurrent()==100
        and f.aiStarts==0 and #f.aiRemoves==0 and f.castXp==0,ending)
    near(f.rawXp,ending=='native-failure' and 0 or .02);f.close()
end
f=ranged();f.impact(f.launch(false));f.step(.2);f.victim.health.current=99;f.step(.1)
assert(f.owner.interface.isSleeping(),'unattributed Health changes are not an accepted hostile Actor contact');f.close()
for _,fps in ipairs({30,60,144})do
    f=ranged();f.impact(f.launch(false,'expiry'))
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);assert(not state(f) and count(f)==0 and f.knockout.virtualCurrent()==100 and f.castXp==0);f.close()
end
for _,first in ipairs({touch,id,'requiem_illusion_calm_touch'})do
    for _,second in ipairs({touch,id})do
        f=actor({spellId=first});f.cast(60,'requiem:illusion:1',true,first);f.step(.2)
        local owned=state(f).activeSpellId
        f.cast(30,'requiem:illusion:2',true,second)
        assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[owned])
        f.cast(60,'requiem:illusion:3',true,second);f.step(.1)
        assert(state(f).spellId==second and count(f)==1 and not f.sources[owned] and f.owner.interface.isSleeping())
        reload(f);assert(count(f)==1 and f.owner.interface.isSleeping());f.close()
    end
end
f=ranged();f.impact(f.launch(false));f.step(.2)
f.cast(1,'requiem:illusion:9',true,courage,30);f.step(.1)
assert(f.owner.interface.isSleeping() and f.owner.interface.isEncouraged() and count(f)==2)
f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}});f.flush()
assert(not state(f) and f.owner.interface.isEncouraged() and count(f)==1);f.close()
report('PASS: ranged Sleep native lease wake/Dispel/death/inactive/disable/failure cleanup, exact30s effect-time XP at30/60/144FPS, cross-Sleep stronger/equal refresh/current load and independent Courage')

-- Reuse real asynchronous Crimes testimony; retain actual projectile delivery.
local integratedSource=assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))
integratedSource=replace(integratedSource,
    "package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Touch launched projectile')end,\n        collision=function()end,expired=function()end,update=function()end,reset=function()end}",
    "f.projectiles=dofile('scripts/Requiem/projectile_delivery.lua')\n    package.loaded['scripts.Requiem.projectile_delivery']=f.projectiles")
local integrated=assert(loadstring(integratedSource..'\nreturn integrated'))()
local crimeSource=assert(read('tools/test_illusion_fear_crime.lua'):match('^(.-)\n%-%- Victim%-only'))
crimeSource=crimeSource:gsub('local factory=[^\n]+','local factory=INTEGRATED_FACTORY',1)
crimeSource=replace(crimeSource,"local spell='requiem_illusion_fear_touch'","local spell='requiem_illusion_sleep_target'")
crimeSource=replace(crimeSource,'local f=factory({spellId=spell})','options.spellId=spell\n    local f=factory(options)')
local make=assert(loadstring(crimeSource..'\nreturn fixture'))
setfenv(make,setmetatable({INTEGRATED_FACTORY=integrated},{__index=_G}))
local established=make()
local function crimeFixture()
    local f=configure(established());f.launches={}
    f.playerInterfaces.MagExp={launchSpell=function(data)f.launches[#f.launches+1]=data;return {id='sleep-bolt-'..#f.launches}end}
    package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveBolt=function()return f.player.position,{x=0,y=1,z=0}end
    f.victim.position.y=850
    f.launch=function(token)
        f.client.interface.release(id,false,token or 'crime');f.drain()
        assert(#f.rays==0);return 'sleep-bolt-'..#f.launches
    end
    f.impact=function(projectile)
        f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=projectile,hitObject=f.victim,hitPos=f.victim.position});f.drain()
    end
    return f
end
for _,mode in ipairs({'victim-only','seen','follower','blocked-vision','combat','mr','native-failure'})do
    f=crimeFixture();bolt=f.launch(mode)
    assert(not next(f.saved().illusionCrime) and f.adds==0 and #f.crimes==0,'release captured evidence before impact')
    local witness=mode~='victim-only' and f.addActor('arrived-during-flight') or nil
    if mode=='follower' then witness.packages={{type='Follow',target=f.player}}
    elseif mode=='blocked-vision' then witness.los=false
    elseif mode=='combat' then f.packages={{type='Combat',target=f.player}}
    elseif mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='native-failure' then f.addFault=true end
    f.impact(bolt);assert(#f.crimes==0);f.tick(.01)
    if mode~='seen' then f.tick(1.1)end
    assert(#f.crimes==(mode=='seen' and 1 or 0) and f.aiStarts==0,mode)
    if mode=='seen' then
        local savedGlobal,savedOwner=f.saved(),f.owner.engineHandlers.onSave()
        assert(state(f).nativeCaster==f.victim and state(f).attacker==f.player and state(f).crimeSubmitted)
        local adds,experience=f.adds,f.rawXp
        f.global.engineHandlers.onLoad(savedGlobal);f.owner.engineHandlers.onLoad(savedOwner)
        f.xpReceiver.engineHandlers.onLoad(f.xpReceiver.engineHandlers.onSave())
        f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=state(f).sourceId,player=f.player,
            victim=f.victim,spellId=id,eligible=true});f.impact(bolt)
        assert(f.adds==adds and #f.crimes==1);near(f.rawXp,experience)
    end
    f.close()
end
for _,race in ipairs({'combat','ai-unavailable'})do
    f=crimeFixture();f.addActor('queued-marker-witness');f.impact(f.launch('crime-race-'..race))
    assert(state(f) and not state(f).sourceConfirmed and state(f).crimeEligible and #f.crimes==0)
    if race=='combat' then f.packages={{type='Combat',target=f.player}}
    else f.victimInterfaces.AI.getTargets=function()error('AI failed before native confirmation')end end
    f.tick(.01);f.tick(2.1)
    assert(not state(f) and count(f)==0 and #f.crimes==0 and not next(f.saved().illusionCrime)
        and f.rawXp==0 and f.victim.fatigue.current==100 and f.knockout.virtualCurrent()==100
        and #f.commits==1 and #f.refunds==0,race..' queued marker produced crime/KO/XP')
    f.close()
end
report('PASS: actual ranged Sleep impact-only witness-only Assault, late-flight witness, victim-alone/follower/occlusion/combat/failed-source exclusions, original caster and exact-once current-save crime/XP/marker')
