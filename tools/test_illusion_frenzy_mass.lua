-- Established area/engine/crime fixture; all delivery, strongest ownership,
-- one-attempt acquisition, testimony and XP execute actual production modules.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_fear_mass.lua'):match('^(.-)\nlocal f=fixture%(%)'))
local n;source,n=source:gsub('requiem_illusion_fear_mass','requiem_illusion_frenzy_mass');assert(n==2)
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,state=state,count=count,apply=apply}'))()
local state,count,apply=helpers.state,helpers.count,helpers.apply
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_frenzy_mass'
local mind,emotion='requiem.illusion.mind_manipulation','requiem.illusion.emotional_manipulation'
local function fixture(options)
    local f=helpers.fixture(options);f.perks={}
    f.I.RequiemActorPerks.isActive=function(perk)return f.perks[perk]==true end
    f.setPerks=function(hasMind,hasEmotion)f.perks={[mind]=hasMind==true,[emotion]=hasEmotion==true}end
    -- Each victim has a local pool. Both affected actors can be acquisition
    -- candidates; the caster is farther away and never an area recipient.
    f.caster.position=f.vec(0,500,0)
    for _,owner in ipairs(f.owners)do
        owner.nearby.actors={f.caster}
        for _,other in ipairs(f.owners)do owner.nearby.actors[#owner.nearby.actors+1]=other.victim end
    end
    return f
end
local function combatTarget(owner)
    for _,p in ipairs(owner.packages)do if p.type=='Combat' then return p.target end end
end
local function sightCount(f)
    local n=0;for _,actor in ipairs(f.world.activeActors)do n=n+(actor.sightQueries or 0)end;return n
end

local f=fixture();local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do for _,hasEmotion in ipairs({false,true})do
    f.caster.illusionBase=base;f.setPerks(false,hasEmotion)
    local unsupported=rules.preview(f.caster,id,true,f.I.RequiemActorPerks.isActive)
    near(unsupported.power,30);near(unsupported.wardPower,75);assert(not unsupported.empoweredAvailable)
    f.setPerks(true,hasEmotion)
    near(rules.preview(f.caster,id,false,f.I.RequiemActorPerks.isActive).power,30*(1+math.min(base,100)/100))
    local empowered=rules.preview(f.caster,id,true,f.I.RequiemActorPerks.isActive)
    near(empowered.power,60*(1+math.min(base,100)/100));near(empowered.durationSeconds,30)
    near(empowered.wardPower,112.5);assert(empowered.empoweredAvailable)
end end
f.caster.illusionBase=100;f.setPerks(true,true)
local a,b=f.owners[1],f.owners[2]
a.victim.effects.resistmagicka=50;a.victim.effects.spellabsorption=50
b.victim.effects.resistmagicka=25;b.victim.effects.spellabsorption=25
local bolt=f.launch(true,'frozen-mind')
assert(#f.commits==1 and f.finalCount()==0 and #f.hits==0 and f.rawXp==0)
f.setPerks(false,true);f.caster.illusionBase=0;f.impact(bolt)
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
assert(a.owner.interface.isFrenzied() and b.owner.interface.isFrenzied()
    and a.victim.fight.modifier==1000 and b.victim.fight.modifier==1000
    and a.victim.flee.modifier==0 and b.victim.flee.modifier==0)
assert(a.aiStarts==1 and b.aiStarts==1 and combatTarget(a)==b.victim and combatTarget(b)==a.victim
    and state(a).frenzyCombatInitialized and state(b).frenzyCombatInitialized and #f.crimes==0)
for _,owner in ipairs({a,b})do for _,resource in ipairs({'health','fatigue','magicka'})do
    assert(not owner.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
end end
a.victim.health.current=60;f.step(.25);near(f.rawXp,.1);assert(a.owner.interface.isFrenzied())
local xpSave=f.xpReceiver.engineHandlers.onSave()
assert(xpSave.latest[a.victim.id..':control'].sequence~=xpSave.latest[b.victim.id..':control'].sequence)
local firstA,firstB=state(a).sourceId,state(b).sourceId
f.reload();near(f.rawXp,.1);assert(a.adds==1 and b.adds==1 and a.aiStarts==1 and b.aiStarts==1)
f.step(.25);near(f.rawXp,.15)
for i,owner in ipairs({a,b})do f.caster:sendEvent('RequiemIllusionEffectTimeXp',
    {spellId=id,target=owner.victim,sourceId=i==1 and firstA or firstB,totalSeconds=.75})end
near(f.rawXp,.15);f.impact(bolt)
assert(f.finalCount()==1 and a.adds==1 and b.adds==1 and #f.crimes==0);f.close()
report('PASS: real Mass Frenzy Mind-only frozen120, Emotion prerequisite never stacks, independent Ward/one MR+absorption, NPC/Creature native Fight1000, mutual nearest acquisition, nil tokens/one payment/result, per-victim timed XP and damage/current-save/no-replay')

-- Area hits capture each victim's legal state/testimony before ANY native
-- Fight delta or one-shot Combat seed. Other affected NPCs can testify here.
f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2]
bolt=apply(f,'mutual-testimony')
assert(state(a).crimeEligible and state(b).crimeEligible and not state(a).sourceConfirmed and not state(b).sourceConfirmed
    and a.victim.fight.modified==0 and b.victim.fight.modified==0 and a.aiStarts==0 and b.aiStarts==0)
local observed=sightCount(f)
a.flush();b.flush()
assert(a.victim.fight.modified==1000 and b.victim.fight.modified==1000
    and a.aiStarts==0 and b.aiStarts==0 and #f.crimes==0)
f.reload();assert(sightCount(f)==observed and a.adds==1 and b.adds==1 and a.aiStarts==0 and b.aiStarts==0)
f.step(.01)
assert(f.crimeCount(a)==1 and f.crimeCount(b)==1 and #f.crimes==2
    and state(a).crimeSubmitted and state(b).crimeSubmitted
    and combatTarget(a)==b.victim and combatTarget(b)==a.victim)
local sources={state(a).sourceId,state(b).sourceId};f.reload()
for i,owner in ipairs({a,b})do
    f.global.eventHandlers.RequiemIllusionCrimeConfirmed({sourceId=sources[i],player=f.caster,
        victim=owner.victim,spellId=id,eligible=true})
    f.global.eventHandlers.RequiemIllusionCrimeWitness({sourceId=sources[i],player=f.caster,
        victim=owner.victim,actor=owner==a and b.victim or a.victim,candidate=true,follow={}})
end
f.impact(bolt);f.step(.25)
assert(#f.crimes==2 and a.aiStarts==1 and b.aiStarts==1 and sightCount(f)==observed and f.finalCount()==1);f.close()
f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2]
f.addWitness('external-1');f.addWitness('external-2');apply(f,'several-witnesses');f.step(.01)
assert(#f.crimes==2 and f.crimeCount(a)==1 and f.crimeCount(b)==1);f.step(1.1);assert(#f.crimes==2);f.close()
report('PASS: two initial legal states/testimonies freeze before queued Fight and either Combat seed, affected NPC witnesses, current save before confirmation, independent one Assault per source, multiple witnesses and consumed/late-event/load dedup')

-- The acquisition radius is 1000 engine units, distinct from20ft impact area.
-- It is indiscriminate: visible caster, follower or another recipient may win.
assert(balance.illusion.frenzyBehavior.targetRadius==1000)
for _,candidate in ipairs({'caster','follower','distant','hidden-nearest','existing-combat','empty'})do
    f=fixture();a,b=f.owners[1],f.owners[2]
    a.nearby.actors={a.victim};b.nearby.actors={}
    local expected
    if candidate=='caster' then expected=f.caster;a.nearby.actors={f.caster}
    elseif candidate=='follower' then
        expected=a.addNearbyActor('loyal-follower','npc',f.vec(0,140,0))
        expected.packages={{type='Follow',target=f.caster}}
    elseif candidate=='distant' then expected=a.addNearbyActor('outside-impact-inside-acquisition','npc',f.vec(0,900,0))
    elseif candidate=='hidden-nearest' then
        local hidden=a.addNearbyActor('hidden-nearest','npc',f.vec(0,45,0));hidden.effects.invisibility=1
        expected=a.addNearbyActor('visible-farther','creature',f.vec(0,240,0))
    elseif candidate=='existing-combat' then
        expected=f.caster;a.packages={{type='Travel'},{type='Combat',target=expected}}
        a.nearby.castRay=function()error('existing Combat must not rescan')end
    end
    apply(f,candidate);f.step(.01)
    assert(a.owner.interface.isFrenzied() and state(a).frenzyCombatInitialized)
    assert(a.aiStarts==((candidate=='empty' or candidate=='existing-combat') and 0 or 1),candidate)
    assert(combatTarget(a)==expected and #a.aiRemoves==0,candidate)
    -- Even an empty attempt is final for this source; new actors/load cannot
    -- trigger a later scan, nor can expiration delete unowned AI packages.
    a.packages={};a.addNearbyActor('late-candidate','npc',f.vec(0,90,0))
    local starts=a.aiStarts;f.reload();f.step(.2)
    assert(a.aiStarts==starts and not combatTarget(a) and state(a).frenzyCombatInitialized)
    a.owner.engineHandlers.onInactive();a.flush();assert(a.aiStarts==starts and #a.aiRemoves==0);f.close()
end
report('PASS: one nearest visible living acquisition at1000 distinct from20ft, caster/follower/distant/hidden filters, existing Combat unchanged, empty attempt/load/no rescan and no foreign AI cleanup')

-- Legal exceptions/witness exclusions are per victim, independent of the
-- other victims' outcomes and the single committed area-cast payment.
for _,mode in ipairs({'alone','creature','occluded','follower','enemy-of-victim'})do
    f=fixture({kinds={'npc'}});a=f.owners[1]
    if mode~='alone' then
        local witness=f.addWitness('excluded-'..mode,mode=='creature' and 'creature' or 'npc')
        if mode=='occluded' then witness.los=false
        elseif mode=='follower' then witness.packages={{type='Follow',target=f.caster}}
        elseif mode=='enemy-of-victim' then witness.packages={{type='Combat',target=a.victim}}end
    end
    apply(f,mode);f.step(.01);f.step(1.1)
    assert(#f.crimes==0 and a.owner.interface.isFrenzied() and #f.commits==1 and #f.refunds==0,mode);f.close()
end
for _,mode in ipairs({'Combat','Pursue','hostile','creature'})do
    f=fixture({kinds={mode=='creature' and 'creature' or 'npc','npc'}});a,b=f.owners[1],f.owners[2]
    f.addWitness('legal-witness')
    if mode=='hostile' then a.victim.fight.base=balance.stealthPrototype.minimumHostileFight
    elseif mode~='creature' then a.packages={{type=mode,target=f.caster}}end
    apply(f,'mixed-legal-'..mode);f.step(.01)
    assert(a.owner.interface.isFrenzied() and b.owner.interface.isFrenzied()
        and f.crimeCount(a)==0 and f.crimeCount(b)==1 and #f.crimes==1,mode);f.close()
end
for _,mode in ipairs({'mr','absorption','level','source-failure','behavior-failure','reflected'})do
    f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2];f.addWitness('defense-witness')
    if mode=='mr' then a.victim.effects.resistmagicka=100
    elseif mode=='absorption' then a.victim.effects.spellabsorption=100;a.roll=0
    elseif mode=='level' then a.victim.level.current=31
    elseif mode=='source-failure' then a.addFault=true
    elseif mode=='behavior-failure' then a.interfaces.AI.startPackage=function()error('native AI fault')end
    else
        local send=a.victim.sendEvent
        a.victim.sendEvent=function(actor,event,data)
            if event=='RequiemIllusionControlHit' then data.reflected=true end
            send(actor,event,data)
        end
    end
    apply(f,'mixed-'..mode);f.step(.01);f.step(3)
    assert(b.owner.interface.isFrenzied() and f.crimeCount(a)==0 and f.crimeCount(b)==1
        and #f.commits==1 and #f.refunds==0 and f.finalCount()==1,mode)
    local xp=f.xpReceiver.engineHandlers.onSave().latest
    assert(not xp[a.victim.id..':control'] and xp[b.victim.id..':control'],mode..' incorrectly granted victim XP')
    if mode=='reflected' then assert(a.owner.interface.isFrenzied())else assert(not state(a))end
    assert(f.castXp==0);f.close()
end
for _,ending in ipairs({'empty-impact','flight-expiry','flight-load'})do
    f=fixture();f.addWitness('unqueried');bolt=f.launch(false,ending)
    if ending=='empty-impact' then f.nearby.actors={};f.impact(bolt)
    elseif ending=='flight-expiry' then f.global.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt});f.drain()
    else local saved=f.global.engineHandlers.onSave();f.client.engineHandlers.onLoad()
        f.global.engineHandlers.onLoad(saved);f.drain();f.impact(bolt)end
    f.step(3)
    assert(f.owners[1].adds==0 and f.owners[2].adds==0 and #f.crimes==0 and f.rawXp==0
        and not next(f.global.engineHandlers.onSave().illusionCrime)
        and #f.commits==1 and #f.refunds==0 and f.finalCount()==(ending=='flight-load' and 0 or 1),ending);f.close()
end
report('PASS: per-victim legal Combat/Pursue/Creature/idle hostility and witness gates, independent MR/absorption/level/native/behavior failure or reflected no-crime/no-XP copies, empty/expired/current-loaded flight has no witness source or refund')

-- Courage keeps a separate slot and never blocks/cures Frenzy. Native Rally
-- and Fight sources remain independently owned before and after current load.
f=fixture();a,b=f.owners[1],f.owners[2]
a.cast(1,'requiem:illusion:900',true,'requiem_illusion_courage_touch',30);a.step(.01);f.drain()
local courage=a.owner.engineHandlers.onSave().courage.activeSpellId
local final=f.finalCount();f.impact(f.launch(false,'courage-independent'));f.step(.25)
assert(a.owner.interface.isEncouraged() and a.owner.interface.isFrenzied() and count(a)==2
    and a.sources[courage] and a.victim.fight.modifier==1000 and a.victim.flee.modifier==-2000)
f.reload();assert(count(a)==2 and a.sources[courage] and state(a).spellId==id)
a.cast(1,'requiem:illusion:901',true,'requiem_illusion_courage_touch',30);a.step(.01);f.drain()
assert(a.owner.interface.isFrenzied() and a.owner.interface.isEncouraged() and count(a)==2)
assert(f.finalCount()==final+2 and #f.commits==1 and #f.refunds==0);f.close()
f=fixture({kinds={'npc'}});a=f.owners[1]
apply(f,'unseen-origin');f.step(.01);assert(#f.crimes==0 and a.aiStarts==1)
f.addWitness('refresh-witness');f.impact(f.launch(false,'seen-refresh'));f.step(.01)
assert(#f.crimes==1 and state(a).crimeEligible and a.aiStarts==1)
f.step(30);assert(not state(a));f.impact(f.launch(false,'post-expiry-combat'));f.step(.01)
assert(#f.crimes==1 and not state(a).crimeEligible);f.close()
report('PASS: Courage coexists independently before/after Frenzy and refresh/load, source slots remain separate; active refresh preserves initial innocence, post-expiry retained Combat remains exempt')

-- Shared strongest control selection, exact native cleanup and independent
-- clocks/XP survive mass/single cross-kind replacements and saved ownership.
f=fixture();a,b=f.owners[1],f.owners[2]
a.cast(90,'requiem:illusion:900',true,'requiem_illusion_calm_target');a.step(.1);f.drain()
local stronger=state(a).activeSpellId;final=f.finalCount()
f.impact(f.launch(false,'stronger'));f.step(.1)
assert(state(a).spellId=='requiem_illusion_calm_target' and a.adds==1 and a.sources[stronger]
    and state(b).spellId==id and b.adds==1 and f.finalCount()==final+1);f.close()
f=fixture();a,b=f.owners[1],f.owners[2];apply(f,'first');f.step(.25)
local oldA,oldB=state(a).activeSpellId,state(b).activeSpellId
f.impact(f.launch(false,'equal-refresh'));f.step(.1)
assert(a.adds==2 and b.adds==2 and count(a)==1 and count(b)==1 and not a.sources[oldA] and not b.sources[oldB]
    and a.aiStarts==1 and b.aiStarts==1)
local current=state(a).sourceId;local xp=f.rawXp
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=a.victim,sourceId='requiem:illusion:1',totalSeconds=30})
near(f.rawXp,xp);f.reload();assert(count(a)==1 and count(b)==1 and state(a).sourceId==current)
local owned=state(a).activeSpellId
-- A foreign source with the same payload must survive all owned cleanup.
a.sources.foreign={id=balance.illusion.controls[id].humanoidPayloadId,activeSpellId='foreign',caster=f.caster,
    effects={{durationLeft=60}},frenzy=50};a.victim.fight.modifier=a.victim.fight.modifier+50
local beforeFinal=f.finalCount();a.cast(30,'requiem:illusion:901',true,'requiem_illusion_fear_target');a.step(.1);f.drain()
assert(state(a).spellId=='requiem_illusion_fear_target' and not a.sources[owned] and a.sources.foreign
    and count(a)==2 and a.victim.fight.modifier==50 and state(b).spellId==id)
assert(f.finalCount()==beforeFinal+1);a.owner.engineHandlers.onInactive();a.flush()
assert(a.sources.foreign and count(a)==1 and a.victim.fight.modifier==50 and b.owner.interface.isFrenzied());f.close()
for _,ending in ipairs({'dispel','death','inactive','expiry'})do
    f=fixture();a,b=f.owners[1],f.owners[2];apply(f,ending);f.step(.25)
    if ending=='dispel' then a.sources[state(a).activeSpellId]=nil;a.owner.engineHandlers.onUpdate(.1)
    elseif ending=='death' then a.victim.dead=true;a.step(.1)
    elseif ending=='inactive' then a.owner.engineHandlers.onInactive();a.flush()
    else f.step(29.75)end
    assert(not state(a) and count(a)==0 and #f.commits==1 and f.finalCount()==1 and #f.refunds==0,ending)
    if ending~='expiry' then assert(b.owner.interface.isFrenzied() and count(b)==1)
    else assert(not state(b) and count(b)==0);near(f.rawXp,6)end
    f.close()
end
f=fixture();apply(f,'pause');f.step(.25)
for _,owner in ipairs(f.owners)do owner.paused=true end
f.step(100);near(f.rawXp,.05)
for _,owner in ipairs(f.owners)do owner.paused=false end
f.step(.25);near(f.rawXp,.1);f.close()
report('PASS: stronger Calm and equal Mass Frenzy refresh share one strongest control slot, cross-Fear exact own-source cleanup/foreign preservation, per-target expiry/Dispel/death/inactive clocks, late XP/current load and paused concurrent timed XP')
