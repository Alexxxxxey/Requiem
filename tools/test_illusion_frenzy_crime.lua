-- Real ranged Frenzy hit/owner confirmation and the existing witness-only Assault.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=assert(read('tools/test_illusion_fear_target_crime.lua'):match('^(.-)\n%-%- A release'))
local n
source,n=source:gsub('requiem_illusion_fear_target','requiem_illusion_frenzy_target');assert(n>=2)
source,n=source:gsub("def.kind=='fear'","def.kind=='frenzy'");assert(n==1)
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,advance=advance,saved=saved,pending=pending,state=state,hit=hit,queryCount=queryCount}'))()
local fixture,advance,saved,pending,state,hit,queryCount=helpers.fixture,helpers.advance,helpers.saved,
    helpers.pending,helpers.state,helpers.hit,helpers.queryCount
local id='requiem_illusion_frenzy_target'
local balance=require('scripts.Requiem.balance_config')
local f=fixture();local bolt=f.launch('impact-legality')
assert(not pending(f) and f.adds==0 and #f.crimes==0 and saved(f).illusionSourceSequence==0)
advance(f,2.5);local guard=f.addActor('arrived-during-flight')
f.impact(bolt)
assert(pending(f) and state(f).crimeEligible and not state(f).crimeSubmitted
    and not state(f).sourceConfirmed and guard.sightQueries==1 and #f.crimes==0)
-- Native Frenzy changes Fight before owner update; eligibility was frozen first.
f.flush();assert(f.victim.fight.modified>=balance.stealthPrototype.minimumHostileFight
    and state(f).crimeEligible and #f.crimes==0)
f.tick(.01);assert(#f.crimes==1 and state(f).crimeSubmitted and state(f).crimeEligible)
assert(f.crimes[1].victim==f.victim and f.crimes[1].type==3 and f.crimes[1].victimAware==nil
    and #f.commits==1 and #f.refunds==0 and f.castXp==0)
local sourceId=state(f).sourceId
f.impact(bolt);f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=sourceId,
    player=f.player,victim=f.victim,spellId=id,eligible=true})
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=sourceId,
    player=f.player,victim=f.victim,actor=guard,candidate=true,follow={}})
advance(f,.1);assert(#f.crimes==1);f.close()

for _,mode in ipairs({'wall','expiry','current-load'})do
    f=fixture();guard=f.addActor('unqueried');bolt=f.launch(mode)
    if mode=='expiry' then f.global.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt})
    elseif mode=='current-load' then f.global.engineHandlers.onLoad(saved(f));f.client.engineHandlers.onLoad();f.impact(bolt)
    else f.impact(bolt,{isValid=function()return true end})end
    f.drain();advance(f,2.1)
    assert(not pending(f) and saved(f).illusionSourceSequence==0 and queryCount(f)==0
        and f.adds==0 and #f.crimes==0 and f.rawXp==0 and f.castXp==0
        and #f.commits==1 and #f.refunds==0,mode);f.close()
end
for _,mode in ipairs({'combat-before-flight','combat-during-flight','other-combat','pursue','hostile','werewolf'})do
    f=fixture();guard=f.addActor('witness')
    if mode=='combat-before-flight' then f.packages={{type='Combat',target=f.player}}end
    bolt=f.launch(mode)
    if mode=='combat-during-flight' then f.packages={{type='Combat',target=f.player}}
    elseif mode=='other-combat' then f.packages={{type='Combat',target=guard}}
    elseif mode=='pursue' then f.packages={{type='Pursue',target=f.player}}
    elseif mode=='hostile' then f.victim.fight.base=balance.stealthPrototype.minimumHostileFight
    elseif mode=='werewolf' then f.victim.werewolf=true end
    f.impact(bolt);f.tick(.01);advance(f,1.1)
    assert(#f.crimes==0 and state(f) and not state(f).crimeEligible,mode);f.close()
end
f=fixture();guard=f.addActor('witness');f.packages={{type='Combat',target=f.player}}
bolt=f.launch('combat-ended');f.packages={};f.impact(bolt);f.tick(.01)
assert(#f.crimes==1 and state(f).crimeEligible,'peaceful at impact must be checked before Frenzy Fight');f.close()
report('PASS: real Frenzy impact-only Assault eligibility before native Fight/Combat, one confirmation/crime/payment, no launch/miss/load crime and existing legal exemptions')

for _,mode in ipairs({'victim-only','direct-follower','recursive-follower','fighting-victim','creature-witness','los','invisible','rear-open','rear-sneak'})do
    f=fixture()
    if mode~='victim-only' then guard=f.addActor('observer',mode=='creature-witness' and 'creature' or 'npc')end
    if mode=='direct-follower' then guard.packages={{type='Follow',target=f.player}}
    elseif mode=='recursive-follower' then local leader=f.addActor('summon-leader','creature')
        leader.packages={{type='Follow',target=f.player}};guard.packages={{type='Follow',target=leader}}
    elseif mode=='fighting-victim' then guard.packages={{type='Combat',target=f.victim}}
    elseif mode=='los' then guard.los=false
    elseif mode=='invisible' then guard.invisible=true
    elseif mode=='rear-open' then guard.front=false;guard.score=0
    elseif mode=='rear-sneak' then guard.front=false;guard.sneaking=true end
    hit(f,mode);advance(f,1.1)
    assert(#f.crimes==(mode=='rear-open' and 1 or 0) and state(f),mode);f.close()
end
f=fixture();guard=f.addActor('late-sight');guard.visible=false;bolt=f.launch('delayed-window')
advance(f,2.5);assert(not pending(f) and guard.sightQueries==nil)
f.impact(bolt);f.tick(.01);advance(f,.72);guard.visible=true;advance(f,.08)
assert(#f.crimes==1,'positive sight0.74s after impact qualifies on the0.8s poll');f.close()
f=fixture();guard=f.addActor('paused');guard.visible=false;hit(f,'paused-window')
local queries=guard.sightQueries;f.paused=true;advance(f,3);guard.visible=true
assert(guard.sightQueries==queries and #f.crimes==0 and pending(f))
f.paused=false;advance(f,.21);assert(#f.crimes==1);f.close()
f=fixture();hit(f,'captured-set');f.addActor('new-after-impact');advance(f,1.1)
assert(#f.crimes==0,'late newcomer cannot join the frozen actor set');f.close()
report('PASS: Frenzy uses independent visual witnesses/follower exclusions and the shared captured1s window after flight, delayed0.74s sight and pause')

for _,mode in ipairs({'mr','absorb','level','source-failure','behavior-failure','dependency-failure','expired-native','reflected'})do
    f=fixture();f.addActor('failure-witness');bolt=f.launch(mode)
    if mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='absorb' then f.victim.effects.spellabsorption=100;f.roll=0
    elseif mode=='level' then f.victim.level.current=21
    elseif mode=='source-failure' then f.addFault=true
    elseif mode=='behavior-failure' then f.victimInterfaces.AI.startPackage=function()error('native AI fault')end
    elseif mode=='dependency-failure' then f.nearby.castRay=nil
    elseif mode=='reflected' then
        f.victim.sendEvent=function(_,event,payload)
            if event=='RequiemIllusionControlHit' then payload.reflected=true end
            f.owner.eventHandlers[event](payload)
        end
    end
    f.impact(bolt)
    if mode=='expired-native' then f.flush()
        for _,native in pairs(f.sources)do
            if type(native)=='table' and native.effects then native.effects[1].durationLeft=0 end
        end
    end
    advance(f,2.1);assert(#f.crimes==0 and not pending(f) and #f.refunds==0,mode)
    assert(f.rawXp==0,mode..' cannot grant failed/reflected XP')
    if mode~='reflected' then assert(not state(f),mode)end
    f.close()
end
for _,options in ipairs({{kind='creature'},{kind='creature',nativeType='undead'},
        {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'},
        {recordId='vampire_berne',vampirism=100}})do
    f=fixture(options);f.addActor('witness');hit(f,'category');advance(f,2.1)
    assert(#f.crimes==0 and not pending(f))
    if options.kind=='creature' and not options.nativeType and not options.recordId then
        assert(state(f) and state(f).kind=='frenzy')
    else assert(not state(f) and f.adds==0)end
    f.close()
end
-- Gathered testimony and initial innocence survive current load before confirm.
f=fixture();guard=f.addActor('saved');bolt=f.launch('saved-before-confirm');f.impact(bolt)
local globalSave,ownerSave=saved(f),f.owner.engineHandlers.onSave()
guard.visible=false;queries=guard.sightQueries
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave);f.resetWitnessQueries()
f.tick(.01);assert(#f.crimes==1 and guard.sightQueries==queries and state(f).crimeEligible)
globalSave=saved(f);ownerSave=f.owner.engineHandlers.onSave()
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave);f.client.engineHandlers.onLoad()
f.impact(bolt);advance(f,.2);assert(#f.crimes==1);f.close()
for _,mode in ipairs({'false','exception'})do
    f=fixture();f.addActor('witness');f.wasCrimeSeen=mode~='false';f.crimeFault=mode=='exception'
    hit(f,mode);advance(f,2.1);f.global.engineHandlers.onLoad(saved(f));advance(f,.1)
    assert(#f.crimes==1,'native false/exception cannot repeat consumed Frenzy crime');f.close()
end
f=fixture();f.addActor('courage-witness')
f.cast(1,'requiem:illusion:900',true,'requiem_illusion_courage_touch',30);f.tick(.01)
hit(f,'courage-coexist')
assert(#f.crimes==1 and state(f).kind=='frenzy' and f.owner.interface.isEncouraged(),
    'Courage cannot block or excuse witnessed Frenzy');f.close()
f=fixture();f.victim.position.y=250
f.client.interface.release('requiem_illusion_fear_touch',false,'fear-origin')
f.rays[#f.rays]({hitObject=f.victim,hitPos=f.victim.position});f.drain();f.tick(.01)
assert(state(f).crimeEligible and #f.crimes==0)
f.victim.position.y=850;f.addActor('cross-kind-witness');hit(f,'frenzy-refresh')
assert(#f.crimes==1 and state(f).kind=='frenzy' and state(f).crimeEligible,
    'Fear to Frenzy retains original innocence despite owned Combat');f.close()
f=fixture();hit(f,'innocent-origin');assert(state(f).crimeEligible and #f.crimes==0)
f.addActor('refresh-witness');hit(f,'seen-refresh')
assert(#f.crimes==1 and state(f).crimeEligible,'refresh must retain active Frenzy original innocence')
advance(f,30.1);assert(not state(f))
hit(f,'post-expiry-combat');advance(f,1.1)
assert(#f.crimes==1 and not state(f).crimeEligible,'retained Combat remains exempt after Frenzy expiry');f.close()
report('PASS: Frenzy defense/source/reflection/Creature gates, saved evidence/initial innocence without replay, native failure consumed once and active refresh/post-expiry Combat policy')
