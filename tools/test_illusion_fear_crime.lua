-- Production Touch/Ward/native source -> read-only testimony -> stock Crimes.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local factory=assert(loadstring(assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local spell='requiem_illusion_fear_touch'
local function fixture(options)
    options=options or {}
    local f=factory({spellId=spell})
    local types=package.loaded['openmw.types'];local core=package.loaded['openmw.core']
    local world=package.loaded['openmw.world']
    f.crimes={};f.packages={};f.witnessOwners={};f.victim.fight.base=0
    f.playerInterfaces.Crimes={commitCrime=function(player,data)
        assert(player==f.player and data.victim==f.victim and data.type==3)
        assert(data.victimAware==nil,'false cannot suppress the native victim')
        f.crimes[#f.crimes+1]=data
        if f.crimeFault then error('native call may already have committed')end
        return {wasCrimeSeen=f.wasCrimeSeen~=false}
    end}
    types.Player.OFFENSE_TYPE={Assault=3}
    core.getGMST=function(name)assert(name=='fAlarmRadius');return 2000 end
    world.activeActors={f.player,f.victim}
    local function copy(source)
        local result={};for key,value in pairs(source) do result[key]=value end;return result
    end
    local function sight(actor)
        actor.sightQueries=(actor.sightQueries or 0)+1
        return {playerProfileReady=actor.profileReady~=false,fresh=actor.fresh~=false,
            distance=(actor.position-f.player.position):length(),lineOfSight=actor.los~=false,
            inFront=actor.front~=false,visualRate=actor.visible~=false and actor.front~=false and 1 or 0,
            openActionVisualRate=actor.visible~=false and 1 or 0,
            awarenessVisualContact=actor.visible~=false and actor.front~=false,
            invisibilityActive=actor.invisible==true,awarenessScore=actor.score or 100,
            sampleAgeSeconds=actor.age or 0,awarenessSampleAgeSeconds=actor.cachedAge or 0,
            cachedAwarenessVisualContact=actor.cachedVisible~=false,sneaking=actor.sneaking==true,
            visualAutoConfirmReason=actor.autoConfirm}
    end
    f.victimInterfaces.RequiemStealthObserver.getWitnessVisualEvidence=function()return sight(f.victim)end
    f.addActor=function(id,kind)
        local actor=copy(f.victim);actor.id=id;actor.recordId=id;actor.kind=kind or 'npc';actor.object=actor
        actor.position=f.victim.position;actor.packages={};actor.fight={base=0,modified=0};actor.visible=true
        actor.isValid=function(a)return a.valid~=false end
        local interfaces={AI={getTargets=function(typ)
            local result={};for _,p in ipairs(actor.packages) do
                if p.type==typ and p.target then result[#result+1]=p.target end
            end;return result
        end},RequiemStealthObserver={getWitnessVisualEvidence=function()return sight(actor)end}}
        package.loaded['openmw.self']=actor;package.loaded['openmw.interfaces']=interfaces
        local bridge=dofile('scripts/Requiem/illusion_crime_actor.lua')
        package.loaded['scripts.Requiem.illusion_crime_actor']=bridge
        local owner=dofile('scripts/Requiem/illusion_control_actor.lua')
        owner.engineHandlers.onInit()
        actor.crimeBridge=bridge;actor.controlOwner=owner;f.witnessOwners[#f.witnessOwners+1]=owner
        actor.sendEvent=function(_,event,data)
            assert(event=='RequiemIllusionCrimeWitnessCheck')
            if not actor.dropReply then owner.eventHandlers[event](data) end
        end
        world.activeActors[#world.activeActors+1]=actor
        return actor
    end
    f.tick=function(dt)
        f.step(dt)
        for _,owner in ipairs(f.witnessOwners) do owner.engineHandlers.onUpdate(dt) end
        f.drain();f.global.engineHandlers.onUpdate(dt);f.drain()
    end
    f.resetWitnessQueries=function()
        for _,owner in ipairs(f.witnessOwners) do owner.engineHandlers.onLoad(owner.engineHandlers.onSave()) end
    end
    f.saved=function()return f.global.engineHandlers.onSave()end
    return f
end
local function cast(f,token)
    f.release(false,token or 'crime');assert(#f.crimes==0,'queued effect is not confirmed')
    f.tick(.01)
end
-- Victim-only is NEVER delegated to native Assault, even a guard/Alarm100 target.
local f=fixture();cast(f);assert(#f.crimes==0 and f.aiStarts==1)
for _=1,10 do f.tick(.1)end
assert(#f.crimes==0);f.close()
-- One or several independent witnesses produce exactly one native crime.
for count=1,3 do
    f=fixture();for i=1,count do f.addActor('witness-'..i)end
    cast(f);assert(#f.crimes==1 and f.aiStarts==1)
    local source=f.owner.engineHandlers.onSave().state
    assert(source.crimeSubmitted and source.crimeEligible)
    f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=source.sourceId,
        player=f.player,victim=f.victim,spellId=spell,eligible=true})
    local saved=f.saved();f.global.engineHandlers.onLoad(saved)
    f.owner.engineHandlers.onLoad(f.owner.engineHandlers.onSave())
    for _=1,5 do f.tick(.1)end
    assert(#f.crimes==1 and f.aiStarts==1,'no update/load/reply replay')
    f.close()
end
-- Current actor-qualified vision; Sneak also retains shared confidence policy.
for _,field in ipairs({'visible','profileReady','fresh','los','invisible','score','age','cachedAge','cachedVisible','incapacitated','dead','valid','enabled','differentSpace','outOfRange','enemyOfVictim'}) do
    f=fixture();local a=f.addActor('excluded')
    if field=='score' then a.sneaking=true;a.score=balance.stealthPrototype.warningThreshold-.01
    elseif field=='age' then a.age=balance.stealthPrototype.pulseTtlSeconds+.01
    elseif field=='cachedAge' then a.sneaking=true;a.cachedAge=balance.stealthPrototype.pulseTtlSeconds+.01
    elseif field=='cachedVisible' then a.sneaking=true;a.cachedVisible=false
    elseif field=='outOfRange' then a.position=f.player.position*100
    elseif field=='differentSpace' then f.player.cell={isInSameSpace=function(_,other)return other~=a end}
    elseif field=='enemyOfVictim' then a.packages={{type='Combat',target=f.victim}}
    elseif field=='invisible' or field=='incapacitated' or field=='dead' then a[field]=true
    else a[field]=false end
    cast(f);f.tick(1);assert(#f.crimes==0,field..' must not testify');f.close()
end
f=fixture();a=f.addActor('exposed-low-confidence');a.score=35.79
cast(f);assert(#f.crimes==1,'exposed vision does not await Sneak confidence accumulation');f.close()
f=fixture();a=f.addActor('exposed-behind');a.front=false;a.score=0
cast(f);assert(#f.crimes==1,'open Assault is detectable behind a nearby witness');f.close()
f=fixture();a=f.addActor('Sneak-behind');a.front=false;a.sneaking=true
cast(f);f.tick(1.1);assert(#f.crimes==0,'Sneak keeps its facing requirement');f.close()
f=fixture();a=f.addActor('Sneak-auto-confirmed');a.sneaking=true;a.score=0;a.cachedVisible=false
a.autoConfirm='point-blank';cast(f);assert(#f.crimes==1,'shared current auto-confirmation recognizes Sneak');f.close()
-- Creatures are graph nodes but never witnesses; dead targets cannot receive crime.
f=fixture();f.addActor('animal','creature');cast(f);assert(#f.crimes==0);f.close()
f=fixture();f.addActor('witness');f.victim.dead=true;f.release(false,'dead');f.tick(1);assert(#f.crimes==0);f.close()
-- Direct and recursive followers through an NPC or creature are excluded.
for _,kind in ipairs({'npc','creature'}) do
    f=fixture();local follower=f.addActor('follower');local leader=f.addActor('leader',kind)
    follower.packages={{type='Follow',target=leader}};leader.packages={{type='Follow',target=f.player}}
    cast(f);assert(#f.crimes==0);f.close()
end
f=fixture();local a=f.addActor('direct');a.packages={{type='Follow',target=f.player}};cast(f);assert(#f.crimes==0);f.close()
-- Cyclic, unresolved and missing leader responses are not independent evidence.
for _,mode in ipairs({'cycle','missing','unresolved'}) do
    f=fixture();a=f.addActor('follower');local b=f.addActor('leader')
    a.packages={{type='Follow',target=b}};b.visible=false
    if mode=='cycle' then b.packages={{type='Follow',target=a}}
    elseif mode=='missing' then b.dropReply=true
    else b.packages={{type='Follow',target={id='unknown',isValid=function()return true end}}}end
    cast(f);f.tick(1);assert(#f.crimes==0,mode);f.close()
end
-- Witness must belong to the captured cast; late newcomers cannot testify.
f=fixture();cast(f);f.addActor('late');f.tick(1);assert(#f.crimes==0);f.close()
-- Existing self-defense, arrest and idle Requiem hostility do not become crimes.
for _,mode in ipairs({'combat','otherCombat','pursue','werewolf','hostile'}) do
    f=fixture();a=f.addActor('witness')
    if mode=='combat' then f.packages={{type='Combat',target=f.player}}
    elseif mode=='otherCombat' then f.packages={{type='Combat',target=a}}
    elseif mode=='pursue' then f.packages={{type='Pursue',target=f.player}}
    elseif mode=='werewolf' then f.victim.werewolf=true
    else f.victim.fight.base=balance.stealthPrototype.minimumHostileFight end
    cast(f);assert(#f.crimes==0,mode);f.close()
end
-- MR, absorption, insufficient power, failed native source and reflected copies
-- do not confirm a successful normal-cast application.
for _,mode in ipairs({'mr','absorb','power','sourceFailure','reflected'}) do
    f=fixture();f.addActor('witness')
    if mode=='mr' then f.victim.effects.resistmagicka=100
    elseif mode=='absorb' then f.victim.effects.spellabsorption=100;f.roll=0
    elseif mode=='power' then f.victim.level.current=100
    elseif mode=='sourceFailure' then f.addFault=true
    else f.victim.sendEvent=function(_,event,data)
        if event=='RequiemIllusionControlHit' then data.reflected=true end
        f.owner.eventHandlers[event](data)
    end end
    f.release(false,mode);f.tick(.01);f.tick(3);assert(#f.crimes==0,mode);f.close()
end
-- Expired native entries or a failed native Combat initialization roll back
-- without registering an application that never became active.
for _,mode in ipairs({'expired','behaviorFailure'}) do
    f=fixture();f.addActor('witness');f.release(false,mode);f.flush()
    if mode=='expired' then
        for _,source in pairs(f.sources)do
            if type(source)=='table' and source.effects then source.effects[1].durationLeft=0 end
        end
    else f.victimInterfaces.AI.startPackage=function()error('native AI unavailable')end end
    f.owner.engineHandlers.onUpdate(0);f.drain();f.global.engineHandlers.onUpdate(3)
    assert(#f.crimes==0 and not f.owner.interface.isFeared(),mode);f.close()
end
-- A neutral Fear's own Combat seed does not excuse refreshing the active effect.
f=fixture();cast(f,'unseen');assert(#f.crimes==0 and f.aiStarts==1)
f.addActor('new-witness');cast(f,'seen-refresh');assert(#f.crimes==1 and f.aiStarts==1);f.close()
-- Preserve already gathered testimony through current load; no re-query.
f=fixture();a=f.addActor('witness');f.release(false,'save-before-confirm')
local saved=f.saved();local owned=f.owner.engineHandlers.onSave();a.visible=false
f.global.engineHandlers.onLoad(saved);f.owner.engineHandlers.onLoad(owned)
f.tick(.01);assert(#f.crimes==1,'saved evidence survives before confirmation');f.close()
-- Ward/native queues may confirm after the witness window has closed; retain
-- its frozen evidence within the existing full targeted-result deadline.
f=fixture();f.addActor('witness');f.release(false,'delayed-native')
f.global.engineHandlers.onUpdate(1.1);assert(#f.crimes==0 and next(f.saved().illusionCrime))
f.tick(.01);assert(#f.crimes==1);f.close()
-- Partial evidence and confirmation wait on missing graph replies. Pauses do not
-- expire it; native false/exception can never trigger an unsafe retry.
f=fixture();f.addActor('witness');a=f.addActor('silent');a.dropReply=true
f.release(false,'waiting');f.tick(.01);assert(#f.crimes==0)
saved=f.saved();f.global.engineHandlers.onLoad(saved);f.paused=true;f.tick(10);assert(#f.crimes==0)
f.paused=false;f.tick(1.1);assert(#f.crimes==1);f.close()
for _,mode in ipairs({'false','exception'}) do
    f=fixture();f.addActor('witness');f.wasCrimeSeen=mode~='false';f.crimeFault=mode=='exception'
    cast(f);f.tick(3);f.global.engineHandlers.onLoad(f.saved());f.tick(.1)
    assert(#f.crimes==1,'no retry after '..mode);f.close()
end
print('PASS: actual Fear crime pipeline, victim-only exemption, third-party visual witnesses, followers/legality/defenses, exact once/current save/pause/failure')
