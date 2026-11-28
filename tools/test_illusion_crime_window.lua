-- Actual local testimony/coordinator with the full Fear/defense/native fixture.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local prefix=assert(read('tools/test_illusion_fear_crime.lua'):match('^(.-)\n%-%- Victim%-only'))
local fixture,cast=assert(loadstring(prefix..'\nreturn fixture,cast'))()
local balance=require('scripts.Requiem.balance_config')
local window=balance.illusion.controlCrimeWitnessTimeoutSeconds
local cadence=balance.stealthPrototype.pollSeconds
assert(window==1 and cadence==.2,'the live delayed guard regression uses the agreed one-second window')
local function advance(f,duration)
    local frames=math.floor(duration/.01+1e-7)
    for _=1,frames do f.tick(.01) end
    local tail=duration-frames*.01;if tail>1e-7 then f.tick(tail) end
end
local function pending(f)
    local source=f.owner.engineHandlers.onSave().state
    return source and f.saved().illusionCrime[source.sourceId],source and source.sourceId
end
local function witnessEvents(f,actor)
    local count,positive=0,0
    for _,row in ipairs(f.globals) do
        if row.event=='RequiemIllusionCrimeWitness' and row.data.actor==actor then
            count=count+1;if row.data.candidate then positive=positive+1 end
        end
    end
    return count,positive
end
-- A temporarily occluded caster becomes visible0.74s after release. All
-- initial negative replies must not prematurely close the observation window.
local f=fixture();local guard=f.addActor('turning-guard');guard.visible=false
assert(guard.controlOwner.engineHandlers.onSave().state==nil,
    'a healthy uncontrolled witness uses the production control onUpdate entry point')
cast(f);local p,source=pending(f)
assert(p and p.confirmed and p.received==p.expected and #f.crimes==0,
    'confirmed Fear/all-negative initial replies must keep observing')
local received=p.received
advance(f,.73);assert(#f.crimes==0 and pending(f),'no witness before the caster becomes visible')
guard.visible=true;advance(f,.07)
assert(#f.crimes==1 and not pending(f),'clear sight at0.74s is noticed on the0.8s poll')
assert(p.received==received,'a false-to-true reply upgrades evidence without counting twice')
local total,positive=witnessEvents(f,guard)
assert(total==2 and positive==1,'one initial reply and one positive upgrade, no frame/retry spam')
local queries=guard.sightQueries
advance(f,2);assert(#f.crimes==1 and guard.sightQueries==queries,'positive query is consumed once')
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=source,actor=guard,player=f.player,
    victim=f.victim,candidate=true,follow={}})
assert(#f.crimes==1,'duplicate upgrade cannot replay a consumed source');f.close()
-- A long frame reads current sight once, without inventing past observations.
f=fixture();guard=f.addActor('long-frame-witness');guard.visible=false;cast(f)
queries=guard.sightQueries;guard.visible=true;f.tick(.8)
total,positive=witnessEvents(f,guard)
assert(#f.crimes==1 and guard.sightQueries==queries+1 and total==2 and positive==1,
    'single0.8s NPC onUpdate performs one current observation and one crime');f.close()
-- Unseen casts wait only the bounded window; sight after expiry cannot qualify.
f=fixture();guard=f.addActor('late-turn');guard.visible=false
cast(f);p=pending(f);assert(p)
advance(f,.98);assert(pending(f) and #f.crimes==0,'negative evidence remains pending before1s')
advance(f,.03);assert(not pending(f) and #f.crimes==0,'negative window expires at1s')
queries=guard.sightQueries;guard.visible=true;advance(f,1)
assert(#f.crimes==0 and guard.sightQueries==queries,'no witness acquisition after the deadline')
assert(queries<=1+math.ceil(window/cadence),'sampling is bounded by the shared cadence');f.close()
-- The captured actor set and initial native alarm-radius membership are fixed.
f=fixture();cast(f);guard=f.addActor('newcomer');advance(f,.8)
assert(#f.crimes==0 and guard.sightQueries==nil,'a later nearby actor was never queried')
advance(f,.3);assert(not pending(f));f.close()
f=fixture();guard=f.addActor('outside-at-cast');guard.position=f.player.position*25
cast(f);queries=guard.sightQueries or 0;guard.position=f.victim.position;advance(f,1.1)
assert(#f.crimes==0 and (guard.sightQueries or 0)==queries,'outside-radius graph nodes cannot join later');f.close()
-- Current alarm range applies to each observation as well as the final crime.
-- Sight acquired outside it must not later become evidence when a hidden actor returns.
f=fixture();guard=f.addActor('leaves-alarm-radius');guard.visible=false;cast(f)
p,source=pending(f);guard.position=f.player.position*30;guard.visible=true;advance(f,.21)
assert(not p.actors[guard.id].reply.candidate and #f.crimes==0,
    'out-of-radius sight cannot upgrade captured negative testimony')
guard.position=f.victim.position;guard.visible=false;advance(f,.01)
assert(#f.crimes==0,'returning hidden cannot revive sight acquired outside alarm range')
guard.visible=true;advance(f,.2)
assert(#f.crimes==1,'returning with valid sight within the window can still qualify');f.close()
-- GLOBAL also revalidates delayed positive events after movement before delivery.
f=fixture();guard=f.addActor('late-outside-reply');guard.visible=false;cast(f)
p,source=pending(f);guard.position=f.player.position*30
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=source,actor=guard,player=f.player,
    victim=f.victim,candidate=true,follow={}})
assert(not p.actors[guard.id].reply.candidate,'queued positive outside current range is rejected')
guard.position=f.victim.position;advance(f,1.1);assert(#f.crimes==0);f.close()
f=fixture();guard=f.addActor('first-outside-reply');guard.dropReply=true;cast(f)
p,source=pending(f);guard.position=f.player.position*30
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=source,actor=guard,player=f.player,
    victim=f.victim,candidate=true,follow={f.player}})
assert(p.actors[guard.id].reply and not p.actors[guard.id].reply.candidate
    and p.actors[guard.id].reply.follow[1]==f.player,
    'out-of-range first reply retains Follow graph without accepting testimony')
guard.position=f.victim.position;advance(f,1.1);assert(#f.crimes==0);f.close()
-- Repeated negative replies cannot alter the initial graph or reply count.
f=fixture();guard=f.addActor('negative-duplicate');guard.visible=false
guard.packages={{type='Follow',target=f.player}};cast(f)
p,source=pending(f);received=p.received
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=source,actor=guard,player=f.player,
    victim=f.victim,candidate=false,follow={}})
assert(p.received==received and p.actors[guard.id].reply.follow[1]==f.player,
    'negative duplicates preserve the original Follow graph and received count')
advance(f,1.1);assert(#f.crimes==0);f.close()
-- Creature/victim nodes support Follow graph resolution without becoming visual witnesses.
f=fixture();guard=f.addActor('animal','creature');guard.visible=false
cast(f);guard.visible=true;advance(f,1.1)
assert(#f.crimes==0 and (guard.sightQueries or 0)==0,'a creature never supplies sight testimony');f.close()
f=fixture();cast(f);advance(f,1.1);assert(#f.crimes==0,'victim-only casts remain exempt');f.close()
-- Follow membership is the original per-cast graph, not a mutable later snapshot.
f=fixture();guard=f.addActor('former-follower');guard.visible=false
guard.packages={{type='Follow',target=f.player}};cast(f)
guard.packages={};guard.visible=true;advance(f,1.1)
assert(#f.crimes==0,'leaving Follow during the same cast does not erase the frozen exemption');f.close()
f=fixture();guard=f.addActor('originally-independent');guard.visible=false
cast(f);p=pending(f);assert(p.actors[guard.id].reply.follow[1]==nil)
guard.packages={{type='Follow',target=f.player}};guard.visible=true;advance(f,.25)
assert(#f.crimes==1 and p.actors[guard.id].reply.follow[1]==nil,
    'positive vision upgrades retain the original resolved Follow graph');f.close()
-- A recursive follower remains excluded even when its creature leader is graph-only.
f=fixture();guard=f.addActor('recursive-follower');local leader=f.addActor('creature-leader','creature')
guard.visible=false;guard.packages={{type='Follow',target=leader}}
leader.packages={{type='Follow',target=f.player}};cast(f)
guard.visible=true;advance(f,1.1);assert(#f.crimes==0);f.close()
-- Pause freezes local samples and global deadlines, then resumed time can detect.
f=fixture();guard=f.addActor('paused-turn');guard.visible=false;cast(f)
advance(f,.3);p=pending(f);local remaining=p.remaining;queries=guard.sightQueries
f.paused=true;guard.visible=true;f.tick(10)
assert(#f.crimes==0 and p.remaining==remaining and guard.sightQueries==queries,
    'paused world does not advance observation, confirmation or deadlines')
f.paused=false;advance(f,.2);assert(#f.crimes==1);f.close()
-- Current load retains collected evidence/deadlines, but clears local acquisition.
f=fixture();guard=f.addActor('not-seen-before-load');guard.visible=false;cast(f);advance(f,.3)
local saved=f.saved();local owned=f.owner.engineHandlers.onSave();remaining=pending(f).remaining
f.resetWitnessQueries();f.global.engineHandlers.onLoad(saved);f.owner.engineHandlers.onLoad(owned)
guard.visible=true;queries=guard.sightQueries;advance(f,.2)
assert(#f.crimes==0 and guard.sightQueries==queries and pending(f).remaining<remaining,
    'loading never creates fresh sight testimony')
advance(f,.6);assert(#f.crimes==0 and not pending(f));f.close()
f=fixture();guard=f.addActor('seen-before-load');f.release(false,'collected-before-confirm')
saved=f.saved();owned=f.owner.engineHandlers.onSave();guard.visible=false
f.resetWitnessQueries();f.global.engineHandlers.onLoad(saved);f.owner.engineHandlers.onLoad(owned)
f.tick(.01);assert(#f.crimes==1,'saved positive sight remains valid for delayed native confirmation')
advance(f,2);assert(#f.crimes==1,'load does not replay the native crime');f.close()
-- Inactivation/reset stops only local acquisition; already gathered negatives expire.
f=fixture();guard=f.addActor('inactive-observer');guard.visible=false;cast(f)
guard.controlOwner.engineHandlers.onInactive();guard.visible=true;queries=guard.sightQueries;advance(f,1.1)
assert(#f.crimes==0 and guard.sightQueries==queries,'inactive observer cannot upgrade its reply');f.close()
-- Fresh witnesses alone never confirm rejected/native-failed applications.
for _,mode in ipairs({'mr','absorb','level','sourceFailure','behaviorFailure'}) do
    f=fixture();guard=f.addActor('failed-'..mode);guard.visible=false
    if mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='absorb' then f.victim.effects.spellabsorption=100;f.roll=0
    elseif mode=='level' then f.victim.level.current=100
    elseif mode=='sourceFailure' then f.addFault=true
    else f.victimInterfaces.AI.startPackage=function()error('native behavior unavailable')end end
    f.release(false,mode);f.tick(.01);guard.visible=true;advance(f,2.1)
    assert(#f.crimes==0,mode..' must never be a confirmed assault');f.close()
end
print('PASS: actual Fear delayed0.74s witness/window expiry/captured set/frozen Follow/pause/current-load/failed confirmation, bounded polls and exact once')
