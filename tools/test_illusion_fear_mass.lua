-- Reuse engine services from Mass Calm; execute the actual impact relay,
-- victim-local Fear ownership, testimony, Crimes and player XP receivers.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function replace(source,old,new)
    local first,last=source:find(old,1,true);assert(first,old)
    return source:sub(1,first-1)..new..source:sub(last+1)
end
local source=assert(read('tools/test_illusion_calm_mass.lua'):match('^(.-)\nlocal f=fixture%(%)'))
source=replace(source,"local id='requiem_illusion_calm_mass'","local id='requiem_illusion_fear_mass'")
source=replace(source,"        assert(not next(f.global.engineHandlers.onSave().illusionCrime),'Calm created an Assault evidence source')",'')
source=replace(source,"            owner.owner=dofile('scripts/Requiem/illusion_control_actor.lua')",
    "            package.loaded['scripts.Requiem.illusion_crime_actor']=nil\n            owner.owner=dofile('scripts/Requiem/illusion_control_actor.lua')")
source=replace(source,'    return f\nend',[[    f.core,f.types,f.I,f.world=core,types,I,package.loaded['openmw.world']
    return f
end]])
local established=assert(loadstring(source..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_fear_mass'
local function state(owner)return owner.owner.engineHandlers.onSave().state end
local function count(owner)
    local n=0;for _,entry in pairs(owner.sources)do if type(entry)=='table' and entry.activeSpellId then n=n+1 end end;return n
end
local function fixture(options)
    local f=established(options);f.crimes={};f.witnesses={}
    f.types.Player.OFFENSE_TYPE={Assault=3}
    f.world.activeActors={f.caster}
    local function sight(actor)
        actor.sightQueries=(actor.sightQueries or 0)+1
        return {playerProfileReady=true,fresh=true,distance=(actor.position-f.caster.position):length(),
            lineOfSight=actor.los~=false,inFront=true,visualRate=actor.visible~=false and 1 or 0,
            openActionVisualRate=actor.visible~=false and 1 or 0,awarenessVisualContact=actor.visible~=false,
            invisibilityActive=false,awarenessScore=100,sampleAgeSeconds=0,awarenessSampleAgeSeconds=0,
            cachedAwarenessVisualContact=true,sneaking=false}
    end
    for _,owner in ipairs(f.owners)do
        owner.packages={};owner.victim.visible=true
        owner.core.getGMST=function(name)assert(name=='fAlarmRadius');return 2000 end
        owner.interfaces.RequiemStealthObserver.getWitnessVisualEvidence=function()return sight(owner.victim)end
        f.world.activeActors[#f.world.activeActors+1]=owner.victim
    end
    f.core.getGMST=function(name)assert(name=='fAlarmRadius');return 2000 end
    f.I.Crimes={commitCrime=function(player,data)
        assert(player==f.caster and data.type==3 and data.victimAware==nil)
        local sourceId
        for _,owner in ipairs(f.owners)do if owner.victim==data.victim then
            sourceId=assert(state(owner)).sourceId
        end end
        assert(sourceId,'Assault must belong to an affected NPC')
        f.crimes[#f.crimes+1]={victim=data.victim,sourceId=sourceId}
        return {wasCrimeSeen=true}
    end}
    f.addWitness=function(name,kind)
        -- Independent actor resources, with a real read-only crime bridge.
        local actor=f.owners[1].addNearbyActor(name,kind or 'npc',f.vec(0,160,0))
        actor.packages={};actor.fight.base=0;actor.visible=true
        local interfaces={AI={getTargets=function(typ)
            local targets={};for _,p in ipairs(actor.packages)do
                if p.type==typ and p.target then targets[#targets+1]=p.target end
            end;return targets
        end},RequiemStealthObserver={getWitnessVisualEvidence=function()return sight(actor)end}}
        package.loaded['openmw.self'],package.loaded['openmw.interfaces']=actor,interfaces
        package.loaded['openmw.core'],package.loaded['openmw.types']=f.core,f.types
        local bridge=dofile('scripts/Requiem/illusion_crime_actor.lua')
        actor.sendEvent=function(_,event,data)
            assert(event=='RequiemIllusionCrimeWitnessCheck');bridge.witness(data)
        end
        f.world.activeActors[#f.world.activeActors+1]=actor
        f.witnesses[#f.witnesses+1]=bridge
        return actor
    end
    local step=f.step
    f.step=function(dt)
        step(dt);for _,bridge in ipairs(f.witnesses)do bridge.update(dt)end
        f.drain();f.global.engineHandlers.onUpdate(0);f.drain()
    end
    f.crimeCount=function(owner)
        local n=0;for _,crime in ipairs(f.crimes)do if crime.victim==owner.victim then n=n+1 end end;return n
    end
    return f
end
local function apply(f,token,empowered)
    local before=f.finalCount();local bolt=f.launch(empowered,token);f.impact(bolt)
    assert(f.finalCount()==before+1 and #f.crimes==0,'native sources remain unconfirmed at impact')
    return bolt
end

local f=fixture();local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.caster.illusionBase=base;f.emotion=false
    near(rules.preview(f.caster,id,true,false).power,30)
    f.emotion=true
    near(rules.preview(f.caster,id,false,true).power,30*(1+math.min(base,100)/100))
    local preview=rules.preview(f.caster,id,true,true)
    near(preview.power,60*(1+math.min(base,100)/100));near(preview.durationSeconds,30);near(preview.wardPower,112.5)
end
f.caster.illusionBase=100;f.emotion=true
local a,b=f.owners[1],f.owners[2]
a.victim.effects.resistmagicka=50;a.victim.effects.spellabsorption=50
b.victim.effects.resistmagicka=25;b.victim.effects.spellabsorption=25
local bolt=f.launch(true,'frozen-fear');assert(#f.commits==1 and f.finalCount()==0 and #f.hits==0)
f.emotion=false;f.caster.illusionBase=0;f.impact(bolt)
for _,owner in ipairs({a,b})do
    assert(owner.adds==1 and owner.rolls==1 and f.wardCounts[owner.victim.id]==1)
    assert(owner.lastHit.token==nil and owner.lastHit.wardChecked)
    near(owner.lastHit.power,120);near(owner.lastHit.wardPower,112.5)
    assert(owner.lastAdd.ignoreResistances and owner.lastAdd.ignoreSpellAbsorption and owner.lastAdd.ignoreReflect)
end
near(state(a).power,60);near(state(b).power,90)
assert(state(a).sourceId~=state(b).sourceId and a.lastAdd.id==balance.illusion.controls[id].humanoidPayloadId
    and b.lastAdd.id==balance.illusion.controls[id].creaturePayloadId)
assert(f.finalCount()==1 and #f.refunds==0 and f.rawXp==0 and f.castXp==0)
f.step(.25);near(f.rawXp,.05)
assert(a.owner.interface.isFeared() and b.owner.interface.isFeared() and a.aiStarts==1 and b.aiStarts==1
    and a.victim.flee.modifier==1000 and b.victim.flee.modifier==1000 and #f.crimes==0)
for _,owner in ipairs({a,b})do for _,resource in ipairs({'health','fatigue','magicka'})do
    assert(not owner.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
end end
a.victim.health.current=60;f.step(.25);near(f.rawXp,.1);assert(a.owner.interface.isFeared())
local xpSave=f.xpReceiver.engineHandlers.onSave()
assert(xpSave.latest[a.victim.id..':control'].sequence~=xpSave.latest[b.victim.id..':control'].sequence)
local firstA,firstB=state(a).sourceId,state(b).sourceId
f.reload();near(f.rawXp,.1);assert(a.adds==1 and b.adds==1 and a.aiStarts==1 and b.aiStarts==1)
f.step(.25);near(f.rawXp,.15)
for i,owner in ipairs({a,b})do f.caster:sendEvent('RequiemIllusionEffectTimeXp',
    {spellId=id,target=owner.victim,sourceId=i==1 and firstA or firstB,totalSeconds=.75})end
near(f.rawXp,.15);f.impact(bolt)
assert(f.finalCount()==1 and a.adds==1 and b.adds==1 and #f.crimes==0);f.close()
report('PASS: real Mass Fear frozen Emotion120, independent typed Ward/one MR+absorption, unique NPC/Creature native Demoralize1000, nil victim tokens/one result, effect-time XP per victim, damage persistence/current save without reinjection or replay')

-- An affected NPC remains eligible to witness another victim. Both sources
-- independently confirm once, even without a third, unaffected bystander.
f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2]
bolt=apply(f,'mutual-witness');f.step(.01)
assert(f.crimeCount(a)==1 and f.crimeCount(b)==1 and #f.crimes==2)
assert(state(a).crimeEligible and state(b).crimeEligible and state(a).crimeSubmitted and state(b).crimeSubmitted)
local saved=f.global.engineHandlers.onSave();local queries=(a.victim.sightQueries or 0)+(b.victim.sightQueries or 0)
f.reload();f.global.engineHandlers.onLoad(saved)
for _,owner in ipairs({a,b})do
    f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=state(owner).sourceId,
        player=f.caster,victim=owner.victim,spellId=id,eligible=true})
    f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=state(owner).sourceId,
        player=f.caster,victim=owner.victim,actor=owner==a and b.victim or a.victim,candidate=true,follow={}})
end
f.impact(bolt);f.step(.25)
assert(#f.crimes==2 and a.aiStarts==1 and b.aiStarts==1 and f.finalCount()==1)
assert((a.victim.sightQueries or 0)+(b.victim.sightQueries or 0)==queries);f.close()
-- Multiple witnesses still yield one crime per victim/source, not per cast
-- or witness. Captured evidence survives current load before confirmation.
f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2]
local first=f.addWitness('bystander-1');f.addWitness('bystander-2')
apply(f,'saved-evidence');assert(next(f.global.engineHandlers.onSave().illusionCrime))
first.visible=false;a.victim.visible=false;b.victim.visible=false
local observed=first.sightQueries;f.reload();f.step(.01)
assert(#f.crimes==2 and f.crimeCount(a)==1 and f.crimeCount(b)==1 and first.sightQueries==observed)
f.step(1.1);assert(#f.crimes==2);f.close()
report('PASS: actual two peaceful recipients witness one another, independent one Assault per confirmed victim/source, multiple witnesses and saved gathered evidence, consumed/current-load/late confirmation and duplicate impact cannot replay crime')

-- Victim alone never counts as its own witness; creature graph nodes cannot
-- testify. Peaceful targets, combat/arrest exemptions and witness exclusions
-- remain independent within the same area cast.
for _,mode in ipairs({'alone','creature','occluded','follower','enemy-of-victim'})do
    f=fixture({kinds={'npc'}});a=f.owners[1]
    if mode~='alone' then
        local witness=f.addWitness('excluded-'..mode,mode=='creature' and 'creature' or 'npc')
        if mode=='occluded' then witness.los=false
        elseif mode=='follower' then witness.packages={{type='Follow',target=f.caster}}
        elseif mode=='enemy-of-victim' then witness.packages={{type='Combat',target=a.victim}}end
    end
    apply(f,mode);f.step(.01);f.step(1.1)
    assert(#f.crimes==0 and a.owner.interface.isFeared() and #f.commits==1 and #f.refunds==0,mode);f.close()
end
for _,mode in ipairs({'Combat','Pursue','hostile','creature'})do
    f=fixture({kinds={mode=='creature' and 'creature' or 'npc','npc'}});a,b=f.owners[1],f.owners[2]
    f.addWitness('independent-legal-witness')
    if mode=='hostile' then a.victim.fight.base=balance.stealthPrototype.minimumHostileFight
    elseif mode~='creature' then a.packages={{type=mode,target=f.caster}}end
    apply(f,'mixed-legal-'..mode);f.step(.01)
    assert(a.owner.interface.isFeared() and b.owner.interface.isFeared()
        and f.crimeCount(a)==0 and f.crimeCount(b)==1 and #f.crimes==1,mode);f.close()
end
-- Fear's own Combat seed does not excuse a later active Fear refresh.
f=fixture({kinds={'npc'}});a=f.owners[1];apply(f,'unseen');f.step(.01)
assert(#f.crimes==0 and a.aiStarts==1);f.addWitness('refresh-witness')
local final=f.finalCount();f.impact(f.launch(false,'seen-refresh'));f.step(.01)
assert(#f.crimes==1 and state(a).crimeEligible and a.aiStarts==1 and f.finalCount()==final+1)
f.step(1.1);assert(#f.crimes==1);f.close()
report('PASS: victim-only/creature/occluded/follower/victim-enemy witness exclusions, independent Combat/Pursue/idle hostility/creature legality and neutral survivor crime, active Fear refresh retains origin eligibility without new Combat seed')

for _,mode in ipairs({'mr','absorption','level','courage','source-failure'})do
    f=fixture();a,b=f.owners[1],f.owners[2];f.addWitness('defense-witness')
    local beforeAdds=0
    if mode=='mr' then a.victim.effects.resistmagicka=100
    elseif mode=='absorption' then a.victim.effects.spellabsorption=100;a.roll=0
    elseif mode=='level' then a.victim.level.current=31
    elseif mode=='courage' then
        a.cast(1,'requiem:illusion:900',true,'requiem_illusion_courage_touch',30);a.step(.01);f.drain();beforeAdds=1
    else a.addFault=true end
    local final=f.finalCount();f.impact(f.launch(false,'mixed-'..mode));f.step(.01);f.step(3)
    assert(not state(a) and b.owner.interface.isFeared() and f.crimeCount(a)==0
        and #f.crimes==0 and f.finalCount()==final+1 and #f.commits==1 and #f.refunds==0,mode)
    assert(a.adds==beforeAdds+(mode=='source-failure' and 1 or 0),mode)
    if mode=='courage' then assert(a.owner.interface.isEncouraged() and a.rolls==0)end
    local paid=f.xpReceiver.engineHandlers.onSave().latest
    assert(not paid[a.victim.id..':control'] and paid[b.victim.id..':control'],mode..' gave XP to rejected Fear')
    assert(f.castXp==0);f.close()
end
f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2];f.addWitness('successful-defense-witness')
a.victim.effects.resistmagicka=100;f.impact(f.launch(false));f.step(.01)
assert(f.crimeCount(a)==0 and f.crimeCount(b)==1 and b.owner.interface.isFeared());f.close()
report('PASS: independent MR/absorption/level/Courage/native-add failure denies Fear source/XP/crime while other victim receives; successful NPC survivor alone owns Assault and one cast remains paid')

-- One shared mental-control slot protects stronger effects and cleans equal
-- refreshes exactly, including sources from ranged/Touch Fear and Calm.
f=fixture();a,b=f.owners[1],f.owners[2]
a.cast(90,'requiem:illusion:900',true,'requiem_illusion_fear_target');a.step(.1);f.drain()
local stronger=state(a).activeSpellId;local final=f.finalCount()
f.impact(f.launch(false,'stronger'));f.step(.1)
assert(state(a).spellId=='requiem_illusion_fear_target' and a.adds==1 and a.sources[stronger]
    and state(b).spellId==id and b.adds==1 and f.finalCount()==final+1);f.close()
f=fixture();a,b=f.owners[1],f.owners[2];apply(f,'first');f.step(.25)
local oldA,oldB=state(a).activeSpellId,state(b).activeSpellId
f.impact(f.launch(false,'equal-refresh'));f.step(.1)
assert(a.adds==2 and b.adds==2 and count(a)==1 and count(b)==1 and not a.sources[oldA] and not b.sources[oldB]
    and a.aiStarts==1 and b.aiStarts==1)
local current=state(a).sourceId;local xp=f.rawXp
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=a.victim,sourceId='requiem:illusion:1',totalSeconds=30})
near(f.rawXp,xp);f.reload();assert(count(a)==1 and count(b)==1 and state(a).sourceId==current);f.close()
for _,ending in ipairs({'dispel','death','inactive','expiry'})do
    f=fixture();a,b=f.owners[1],f.owners[2];apply(f,ending);f.step(.25)
    if ending=='dispel' then a.sources[state(a).activeSpellId]=nil;a.owner.engineHandlers.onUpdate(.1)
    elseif ending=='death' then a.victim.dead=true;a.step(.1)
    elseif ending=='inactive' then a.owner.engineHandlers.onInactive();a.flush()
    else f.step(29.75)end
    assert(not state(a) and count(a)==0 and #f.commits==1 and f.finalCount()==1 and #f.refunds==0,ending)
    if ending~='expiry' then assert(b.owner.interface.isFeared() and count(b)==1)
    else assert(not state(b) and count(b)==0);near(f.rawXp,6)end
    f.close()
end
f=fixture();apply(f,'pause');f.step(.25)
for _,owner in ipairs(f.owners)do owner.paused=true end
f.step(100);near(f.rawXp,.05)
for _,owner in ipairs(f.owners)do owner.paused=false end
f.step(.25);near(f.rawXp,.1);f.close()
report('PASS: stronger single Fear, equal area refresh exact-source cleanup, late XP/current save, independent Dispel/death/inactive/30s expiry and paused summed XP with no second payment/result')
