-- Actual flight collision -> control/Ward owner -> current witness window ->
-- stock Crimes. Reuse the established asynchronous victim and testimony fixture.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function replace(source,old,new)
    local first,last=assert(source:find(old,1,true));return source:sub(1,first-1)..new..source:sub(last+1)
end
local integratedSource=assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))
integratedSource=replace(integratedSource,
    "package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Touch launched projectile')end,\n        collision=function()end,expired=function()end,update=function()end,reset=function()end}",
    "f.projectiles=dofile('scripts/Requiem/projectile_delivery.lua')\n    package.loaded['scripts.Requiem.projectile_delivery']=f.projectiles")
local integrated=assert(loadstring(integratedSource..'\nreturn integrated'))()
local crimeSource=assert(read('tools/test_illusion_fear_crime.lua'):match('^(.-)\n%-%- Victim%-only'))
crimeSource=crimeSource:gsub('local factory=[^\n]+','local factory=INTEGRATED_FACTORY',1)
crimeSource=replace(crimeSource,"local spell='requiem_illusion_fear_touch'","local spell='requiem_illusion_fear_target'")
crimeSource=replace(crimeSource,'local f=factory({spellId=spell})','options.spellId=spell\n    local f=factory(options)')
local make=assert(loadstring(crimeSource..'\nreturn fixture'))
setfenv(make,setmetatable({INTEGRATED_FACTORY=integrated},{__index=_G}))
local established=make()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_fear_target'
local def=assert(balance.illusion.controls[id])
assert(def.kind=='fear' and def.delivery=='projectile' and not def.breakOnDamage)
local function fixture(options)
    local f=established(options);f.launches={}
    f.playerInterfaces.MagExp={launchSpell=function(data)
        f.launches[#f.launches+1]=data;return {id='fear-bolt-'..#f.launches}
    end}
    local aim=package.loaded['scripts.Requiem.elemental_projectile_aim']
    aim.resolveBolt=function()return f.player.position,{x=0,y=1,z=0}end
    f.victim.position.y=850 -- actual hit750 units away, beyond Touch320
    f.launch=function(token,empowered)
        local beforeRays=#f.rays
        f.client.interface.release(id,empowered==true,token or 'fear-flight')
        f.drain();assert(#f.rays==beforeRays,'ranged Fear must not acquire a Touch-ray recipient')
        return 'fear-bolt-'..#f.launches
    end
    f.impact=function(bolt,target)
        f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=bolt,
            hitObject=target==nil and f.victim or target,hitPos=f.victim.position})
        f.drain()
    end
    return f
end
local function advance(f,duration)
    local frames=math.floor(duration/.01+1e-7)
    for _=1,frames do f.tick(.01) end
    local tail=duration-frames*.01;if tail>1e-7 then f.tick(tail) end
end
local function saved(f)return f.global.engineHandlers.onSave()end
local function pending(f)return next(saved(f).illusionCrime)end
local function state(f)return f.owner.engineHandlers.onSave().state end
local function hit(f,token)
    local before=#f.crimes
    local bolt=f.launch(token);f.impact(bolt)
    assert(#f.crimes==before,'unconfirmed native source cannot register Assault')
    f.tick(.01);return bolt
end
local function queryCount(f)
    local n=0;for _,actor in ipairs(package.loaded['openmw.world'].activeActors)do
        n=n+(actor.sightQueries or 0)
    end;return n
end

-- A release does not allocate a crime source, pick a recipient or capture
-- witnesses. A new bystander can arrive during flight and testify at impact.
local f=fixture();local bolt=f.launch('late-impact')
local data=f.globals[#f.globals].data
assert(data.target==nil and f.adds==0 and #f.crimes==0 and not pending(f)
    and saved(f).illusionSourceSequence==0 and #f.commits==1 and #f.refunds==0)
f.client.engineHandlers.onUpdate(3);advance(f,3)
local guard=f.addActor('arrived-during-flight')
assert(guard.sightQueries==nil)
f.impact(bolt);assert(pending(f) and #f.crimes==0 and guard.sightQueries==1)
local source=state(f)
assert(source.spellId==id and source.power==20 and source.crimeEligible and not source.crimeSubmitted)
f.tick(.01);assert(#f.crimes==1 and state(f).crimeSubmitted and f.aiStarts==1)
assert(f.crimes[1].victim==f.victim and f.crimes[1].type==3 and f.crimes[1].victimAware==nil)
assert(#f.commits==1 and #f.refunds==0 and f.castXp==0)
f.impact(bolt);f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=source.sourceId,
    player=f.player,victim=f.victim,spellId=id,eligible=true})
f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=source.sourceId,
    player=f.player,victim=f.victim,actor=guard,candidate=true,follow={}})
advance(f,.1);assert(#f.crimes==1 and f.aiStarts==1);f.close()

-- SFP's actual hit object owns the source/evidence, even if another NPC was
-- nearby when released. Spy only at this recipient boundary; the full owner
-- is exercised by all ordinary victim scenarios below.
f=fixture();bolt=f.launch('different-hit-actor')
local different=f.addActor('actual-collision-npc');local received
local witnessSend=different.sendEvent
different.sendEvent=function(actor,event,payload)
    if event=='RequiemIllusionControlHit' then received=payload
    else witnessSend(actor,event,payload)end
end
f.impact(bolt,different)
assert(received and saved(f).illusionCrime[received.sourceId].victim==different
    and received.spellId==id and not state(f) and #f.crimes==0)
advance(f,2.1);assert(not pending(f) and #f.crimes==0,'unconfirmed actor boundary never reports crime');f.close()

-- Wall/empty/dead/invalid/non-actor/foreign collisions and expiry never even
-- begin a witness query. Launch cost remains spent, without effect/cast XP.
for _,mode in ipairs({'wall','empty','dead','invalid','foreign-space','expired','load'})do
    f=fixture();guard=f.addActor('must-not-query');bolt=f.launch('miss-'..mode)
    if mode=='expired' then f.global.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt})
    elseif mode=='load' then
        local save=saved(f);f.client.engineHandlers.onLoad();f.global.engineHandlers.onLoad(save)
        f.impact(bolt)
    else
        local target={isValid=function()return true end}
        if mode=='empty' then target=false
        elseif mode=='dead' then target=f.victim;target.dead=true
        elseif mode=='invalid' then target=f.victim;target.isValid=function()return false end
        elseif mode=='foreign-space' then
            target=f.victim;f.player.cell={isInSameSpace=function()return false end}
        end
        f.impact(bolt,target)
    end
    f.drain();advance(f,2.1)
    assert(not pending(f) and saved(f).illusionSourceSequence==0 and queryCount(f)==0
        and f.adds==0 and #f.crimes==0 and f.castXp==0 and #f.refunds==0,mode)
    f.close()
end

-- Legal status is sampled after flight, before Fear's own Combat seed. Any
-- existing Combat, including against somebody else, stays exempt.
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
bolt=f.launch('combat-ended-in-flight');f.packages={};f.impact(bolt);f.tick(.01)
assert(#f.crimes==1 and state(f).crimeEligible,'peaceful at impact is the authoritative legality snapshot');f.close()

-- Preserve witness-only follower exclusion, including a summon in the graph.
for _,mode in ipairs({'victim-only','direct-ally','recursive-npc','recursive-creature','ally-at-impact','fighting-victim'})do
    f=fixture()
    if mode~='victim-only' then guard=f.addActor('ally-witness')end
    if mode=='direct-ally' then guard.packages={{type='Follow',target=f.player}}
    elseif mode=='recursive-npc' or mode=='recursive-creature' then
        local leader=f.addActor('leader',mode=='recursive-npc' and 'npc' or 'creature')
        leader.packages={{type='Follow',target=f.player}};guard.packages={{type='Follow',target=leader}}
    elseif mode=='fighting-victim' then guard.packages={{type='Combat',target=f.victim}}end
    bolt=f.launch(mode)
    if mode=='ally-at-impact' then guard.packages={{type='Follow',target=f.player}}end
    f.impact(bolt);f.tick(.01);advance(f,1.1)
    assert(#f.crimes==0 and f.owner.interface.isFeared(),mode);f.close()
end
f=fixture();guard=f.addActor('former-ally');guard.packages={{type='Follow',target=f.player}}
bolt=f.launch('independent-at-impact');guard.packages={};f.impact(bolt);f.tick(.01)
assert(#f.crimes==1,'Follow status is captured at impact, not release');f.close()
f=fixture();guard=f.addActor('witness');f.packages={{type='Follow',target=f.player}}
hit(f,'peaceful-follow-target')
assert(#f.crimes==1,'the existing rule does not invent a follower-target exemption');f.close()

-- Ordinary open/rear visual contact and concealed exclusions stay unchanged.
for _,mode in ipairs({'rear-open','rear-sneak','los','invisible','dark','creature-witness'})do
    f=fixture();guard=f.addActor('vision',mode=='creature-witness' and 'creature' or 'npc')
    if mode=='rear-open' then guard.front=false;guard.score=0
    elseif mode=='rear-sneak' then guard.front=false;guard.sneaking=true
    elseif mode=='los' then guard.los=false
    elseif mode=='invisible' then guard.invisible=true
    elseif mode=='dark' then guard.visible=false end
    hit(f,mode);advance(f,1.1)
    assert(#f.crimes==(mode=='rear-open' and 1 or 0),mode);f.close()
end

-- The one-second window begins at impact; a long flight cannot expire it.
-- Current pause freezes native confirmation and the existing local polling.
f=fixture();guard=f.addActor('late-sight');guard.visible=false;bolt=f.launch('window-after-flight')
advance(f,2.5);assert(guard.sightQueries==nil and not pending(f))
f.impact(bolt);f.tick(.01);assert(pending(f) and state(f).crimeSubmitted and #f.crimes==0)
advance(f,.72);guard.visible=true;advance(f,.08)
assert(#f.crimes==1,'positive sight0.74s after impact qualifies on the0.8s poll');f.close()
f=fixture();guard=f.addActor('pause-witness');guard.visible=false;hit(f,'paused-window')
local queries=guard.sightQueries;f.paused=true;advance(f,3);guard.visible=true
assert(guard.sightQueries==queries and #f.crimes==0 and pending(f))
f.paused=false;advance(f,.21);assert(#f.crimes==1);f.close()
f=fixture();guard=f.addActor('too-late');guard.visible=false;hit(f,'closed-window')
advance(f,1.1);queries=guard.sightQueries;guard.visible=true;advance(f,.5)
assert(#f.crimes==0 and guard.sightQueries==queries and not pending(f));f.close()
f=fixture();hit(f,'late-after-impact');f.addActor('newcomer-after-impact');advance(f,1.1)
assert(#f.crimes==0,'only actors captured at impact may testify');f.close()

-- Failed defenses/native confirmation never charge crime. Changes during
-- flight must reach the actual victim rather than release-time target state.
for _,mode in ipairs({'mr','absorb','level','courage','source-failure','behavior-failure','expired-native','reflected'})do
    f=fixture();guard=f.addActor('defense-witness');bolt=f.launch(mode)
    if mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='absorb' then f.victim.effects.spellabsorption=100;f.roll=0
    elseif mode=='level' then f.victim.level.current=21
    elseif mode=='courage' then
        f.cast(1,'requiem:illusion:900',true,'requiem_illusion_courage_touch',30);f.tick(.01)
        assert(f.owner.interface.isEncouraged())
    elseif mode=='source-failure' then f.addFault=true
    elseif mode=='behavior-failure' then f.victimInterfaces.AI.startPackage=function()error('native AI unavailable')end
    elseif mode=='reflected' then
        f.victim.sendEvent=function(_,event,payload)
            if event=='RequiemIllusionControlHit' then payload.reflected=true end
            f.owner.eventHandlers[event](payload)
        end
    end
    f.impact(bolt)
    if mode=='expired-native' then
        f.flush();for _,native in pairs(f.sources)do
            if type(native)=='table' and native.effects then native.effects[1].durationLeft=0 end
        end
    end
    advance(f,2.1)
    assert(#f.crimes==0 and not pending(f) and #f.refunds==0,mode)
    if mode~='reflected' then assert(not f.owner.interface.isFeared(),mode)end
    f.close()
end
for _,options in ipairs({{kind='creature'},{kind='creature',nativeType='undead'},
    {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'},
    {recordId='vampire_berne',vampirism=100}})do
    f=fixture(options);f.addActor('witness');hit(f,'category');advance(f,2.1)
    assert(#f.crimes==0 and not pending(f),'Creature/ineligible targets never produce NPC Assault')
    if options.kind=='creature' and not options.nativeType and not options.recordId then
        assert(f.owner.interface.isFeared(),'living Creature can receive Fear without NPC crime')
    else assert(not f.owner.interface.isFeared() and f.adds==0)end
    f.close()
end

-- Current load preserves collected evidence before native confirmation and
-- never acquires new evidence or repeats an already consumed native crime.
f=fixture();guard=f.addActor('saved-witness');bolt=f.launch('saved-before-confirm');f.impact(bolt)
local globalSave,ownerSave=saved(f),f.owner.engineHandlers.onSave()
guard.visible=false;queries=guard.sightQueries
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave);f.resetWitnessQueries()
f.tick(.01);assert(#f.crimes==1 and guard.sightQueries==queries)
globalSave=saved(f);ownerSave=f.owner.engineHandlers.onSave()
f.global.engineHandlers.onLoad(globalSave);f.owner.engineHandlers.onLoad(ownerSave)
f.client.engineHandlers.onLoad();f.impact(bolt)
f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=state(f).sourceId,
    player=f.player,victim=f.victim,spellId=id,eligible=true})
advance(f,.2);assert(#f.crimes==1 and f.aiStarts==1 and #f.refunds==0);f.close()
for _,mode in ipairs({'false','exception'})do
    f=fixture();f.addActor('witness');f.wasCrimeSeen=mode~='false';f.crimeFault=mode=='exception'
    hit(f,mode);advance(f,2.1);f.global.engineHandlers.onLoad(saved(f));advance(f,.1)
    assert(#f.crimes==1,'native false/exception never retries a consumed ranged source');f.close()
end

-- Refresh preserves an active Fear's original innocence across the two public
-- Fear IDs. After expiry its retained Combat is exempt, as already agreed.
f=fixture();f.victim.position.y=250
f.client.interface.release('requiem_illusion_fear_touch',false,'touch-origin')
f.rays[#f.rays]({hitObject=f.victim,hitPos=f.victim.position});f.drain();f.tick(.01)
assert(state(f).crimeEligible and f.aiStarts==1 and #f.crimes==0)
f.victim.position.y=850
f.addActor('new-ranged-witness');bolt=f.launch('ranged-refresh');f.impact(bolt);advance(f,.1)
assert(#f.crimes==1 and state(f).spellId==id and state(f).crimeEligible and f.aiStarts==1)
advance(f,30.1);assert(not f.owner.interface.isFeared())
hit(f,'expired-combat-exemption');advance(f,1.1)
assert(#f.crimes==1 and not state(f).crimeEligible and f.aiStarts==1);f.close()
report('PASS: actual ranged Fear collision/typed Ward/victim/Crimes; impact-only legality and witnesses, Combat transitions, no miss crime, follower/visual/Creature gates, delayed window/pause, Courage/defenses/native failures, exact once/current load and cross-Fear refresh')
