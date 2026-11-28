-- Reuse engine mocks; run actual area transport, independent Sleep owners,
-- Ward, native Fatigue leases, source-bound XP and witnessed crime bridges.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_fear_mass.lua'):match('^(.-)\nlocal f=fixture%(%)'))
local replacements;source,replacements=source:gsub('requiem_illusion_fear_mass','requiem_illusion_sleep_mass');assert(replacements==2)
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,state=state,count=count,apply=apply}'))()
local state,count,apply=helpers.state,helpers.count,helpers.apply
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_sleep_mass'
local function fixture(options)
    local f=helpers.fixture(options);f.mind=false;f.emotion=false
    f.I.RequiemActorPerks.isActive=function(perk)
        return perk=='requiem.illusion.mind_manipulation' and f.mind
            or perk=='requiem.illusion.emotional_manipulation' and f.emotion
    end
    f.reload=function()
        local xpSave,globalSave=f.xpReceiver.engineHandlers.onSave(),f.global.engineHandlers.onSave()
        for _,owner in ipairs(f.owners)do
            local saved,adds=owner.owner.engineHandlers.onSave(),owner.adds
            package.loaded['openmw.self'],package.loaded['openmw.interfaces']=owner.victim,owner.interfaces
            package.loaded['openmw.core'],package.loaded['openmw.types']=owner.core,owner.types
            package.loaded['openmw.nearby'],package.loaded['openmw.util']=owner.nearby,owner.actorUtil
            for _,module in ipairs({'illusion_crime_actor','illusion_sleep_pose','native_knockout'})do
                package.loaded['scripts.Requiem.'..module]=nil
            end
            owner.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
            owner.interfaces.RequiemIllusionControl=owner.owner.interface;owner.owner.engineHandlers.onLoad(saved)
            assert(owner.adds==adds,'current Sleep load injected another native marker')
        end
        f.xpReceiver.engineHandlers.onLoad(xpSave);f.global.engineHandlers.onLoad(globalSave)
    end
    return f
end
local function asleep(owner)
    local s=assert(state(owner));assert(owner.owner.interface.isSleeping() and s.sourceConfirmed
        and owner.knockout.has('sleep:'..s.sourceId) and owner.victim.fatigue.current<0
        and owner.knockout.virtualCurrent()==100 and owner.victim.paralyze==0)
    assert(owner.aiStarts==0 and #owner.aiRemoves==0,'Sleep must not synthesize combat')
    return s
end

local f=fixture();local rules=require('scripts.Requiem.illusion_control_rules')
local def=assert(balance.illusion.controls[id]);local meta=require('scripts.Requiem.spell_catalog').get(id)
assert(meta.rank=='expert' and def.onlyOutOfCombat and def.impactArea and def.nativeKnockout)
for _,base in ipairs({0,25,50,100,200})do
    f.caster.illusionBase=base;f.mind=false;f.emotion=true
    near(rules.preview(f.caster,id,true,f.I.RequiemActorPerks.isActive).power,30)
    f.mind=true
    local normal=rules.preview(f.caster,id,false,f.I.RequiemActorPerks.isActive)
    local empowered=rules.preview(f.caster,id,true,f.I.RequiemActorPerks.isActive)
    near(normal.power,30*(1+math.min(base,100)/100));near(empowered.power,normal.power*2)
    near(normal.durationSeconds,30);near(empowered.wardPower,150)
end
f.caster.illusionBase=100;f.mind=true
local a,b=f.owners[1],f.owners[2]
a.victim.effects.resistmagicka=50;a.victim.effects.spellabsorption=50
b.victim.effects.resistmagicka=25;b.victim.effects.spellabsorption=25
local bolt=f.launch(true,'frozen-sleep');f.mind=false;f.caster.illusionBase=0;f.impact(bolt)
assert(f.finalCount()==1 and #f.commits==1 and #f.refunds==0 and f.rawXp==0 and f.castXp==0)
for _,owner in ipairs({a,b})do
    assert(owner.adds==1 and owner.rolls==1 and f.wardCounts[owner.victim.id]==1
        and owner.lastHit.token==nil and owner.lastHit.wardChecked)
    near(owner.lastHit.power,120);near(owner.lastHit.wardPower,150)
    assert(owner.lastAdd.caster==owner.victim and owner.lastAdd.ignoreResistances
        and owner.lastAdd.ignoreSpellAbsorption and owner.lastAdd.ignoreReflect)
end
near(state(a).power,60);near(state(b).power,90);assert(state(a).sourceId~=state(b).sourceId)
f.step(.25);local firstA,firstB=asleep(a).sourceId,asleep(b).sourceId;near(f.rawXp,.05)
local latest=f.xpReceiver.engineHandlers.onSave().latest
assert(latest[a.victim.id..':control'].sequence~=latest[b.victim.id..':control'].sequence)
f.reload();asleep(a);asleep(b);near(f.rawXp,.05);assert(a.adds==1 and b.adds==1)
for _,owner in ipairs({a,b})do owner.paused=true end;f.step(50);near(f.rawXp,.05)
for _,owner in ipairs({a,b})do owner.paused=false end;f.step(.25);near(f.rawXp,.1)
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=a.victim,sourceId=firstA,totalSeconds=.5})
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=b.victim,sourceId=firstB,totalSeconds=.5})
near(f.rawXp,.1);f.impact(bolt);assert(f.finalCount()==1 and a.adds==1 and b.adds==1);f.close()
report('PASS: Expert Mass Sleep Mind30/60/120, independent typed Ward/one MR+absorption, nil victim tokens/one paid final result, inert victim-caster markers/native KO and per-target effect-time XP/current load/pause without replay')

-- Other recipients must survive one target becoming ineligible at each of the
-- asynchronous boundaries, including native source queue confirmation.
for _,race in ipairs({'initial','after-launch','during-ward','queued-combat','queued-ai-missing','queued-ai-throw','queued-ai-nil'})do
    f=fixture();a,b=f.owners[1],f.owners[2];f.addWitness('race-witness')
    if race=='initial' then a.packages={{type='Combat',target=f.caster}}end
    if race=='during-ward' then
        local send=a.victim.sendEvent
        a.victim.sendEvent=function(target,event,data)
            send(target,event,data)
            if event=='RequiemIllusionControlHit' and not data.wardChecked then
                a.packages={{type='Combat',target=f.caster}}
            end
        end
    end
    bolt=f.launch(false,race)
    if race=='after-launch' then a.packages={{type='Combat',target=f.caster}}end
    f.impact(bolt)
    local queued=race:match('^queued')
    local rejected=state(a)
    if queued then
        assert(rejected and rejected.nativeQueued and not rejected.sourceConfirmed)
        if race=='queued-combat' then a.packages={{type='Combat',target=f.caster}}
        elseif race=='queued-ai-missing' then a.interfaces.AI.getTargets=nil
        else
            local original=a.interfaces.AI.getTargets
            a.interfaces.AI.getTargets=function(kind)
                if kind=='Combat' then if race=='queued-ai-throw' then error('lost AI')end;return nil end
                return original(kind)
            end
        end
    end
    f.step(.1)
    assert(not state(a) and count(a)==0 and not a.owner.interface.isSleeping()
        and a.knockout.virtualCurrent()==100 and a.victim.fatigue.current==100 and f.crimeCount(a)==0,race)
    if rejected then assert(not a.knockout.has('sleep:'..rejected.sourceId))end
    asleep(b);near(f.rawXp,.01)
    assert(f.finalCount()==1 and #f.commits==1 and #f.refunds==0 and f.castXp==0
        and f.crimeCount(b)==(b.victim.kind=='npc' and 1 or 0))
    f.impact(bolt);f.step(.1);assert(f.finalCount()==1 and a.adds==(queued and 1 or 0),race)
    f.close()
end
for _,defense in ipairs({'absorbed','resisted','level','undead'})do
    f=fixture();a,b=f.owners[1],f.owners[2]
    if defense=='absorbed' then a.victim.effects.spellabsorption=100;a.roll=0
    elseif defense=='resisted' then a.victim.effects.resistmagicka=100
    elseif defense=='level' then a.victim.level.current=31 else b.victim.nativeType='undead' end
    f.impact(f.launch(false,defense));f.step(.1)
    local rejected=defense=='undead' and b or a;local accepted=defense=='undead' and a or b
    assert(not state(rejected) and rejected.adds==0);asleep(accepted);near(f.rawXp,.01)
    assert(#f.commits==1 and #f.refunds==0 and f.finalCount()==1);f.close()
end
report('PASS: actual per-victim Combat before/after launch/Ward and queued-native/unavailable-AI races, no failed marker/KO/XP/crime; independently resisted/absorbed/level/category recipients leave successful targets and one spent cast intact')

for _,ending in ipairs({'hostile-zero','hostile-damage','dispel','death','inactive','expiry'})do
    f=fixture();a,b=f.owners[1],f.owners[2];f.impact(f.launch(false,ending));f.step(.25)
    local own=asleep(a)
    if ending:match('^hostile') then
        assert(a.owner.interface.onResolvedDamage({attacker=f.caster,successful=true,damage={health=ending=='hostile-zero' and 0 or 1}}));a.flush()
    elseif ending=='dispel' then a.sources[own.activeSpellId]=nil;a.owner.engineHandlers.onUpdate(.1)
    elseif ending=='death' then a.victim.dead=true;a.step(.1)
    elseif ending=='inactive' then a.owner.engineHandlers.onInactive();a.flush()
    else f.step(29.75)end
    assert(not state(a) and count(a)==0 and not a.knockout.has('sleep:'..own.sourceId)
        and a.knockout.virtualCurrent()==100 and f.finalCount()==1 and #f.refunds==0,ending)
    if ending~='expiry' then asleep(b);near(f.rawXp,.05)
    else assert(not state(b) and count(b)==0);near(f.rawXp,6)end
    f.close()
end
f=fixture();a,b=f.owners[1],f.owners[2];f.impact(f.launch(false));f.step(.25)
local oldA,oldB=asleep(a).activeSpellId,asleep(b).activeSpellId
f.impact(f.launch(false,'equal-refresh'));f.step(.1)
assert(a.adds==2 and b.adds==2 and count(a)==1 and count(b)==1 and not a.sources[oldA] and not b.sources[oldB])
asleep(a);asleep(b);f.reload();asleep(a);asleep(b);f.close()
f=fixture();a,b=f.owners[1],f.owners[2]
a.cast(90,'requiem:illusion:400',true,'requiem_illusion_sleep_target');a.step(.1)
local stronger=asleep(a).activeSpellId
f.impact(f.launch(false,'stronger'));f.step(.1)
assert(a.sources[stronger] and a.adds==1 and state(a).spellId=='requiem_illusion_sleep_target');asleep(b)
a.cast(1,'requiem:illusion:401',true,'requiem_illusion_courage_touch');a.step(.1)
assert(a.owner.interface.isEncouraged() and a.owner.interface.isSleeping());f.close()
report('PASS: per-victim hostile-contact wake, own Dispel/death/inactive/30s expiry, equal source/KO transfer, stronger single Sleep and independent Courage; one victim ending leaves the other asleep')

f=fixture({kinds={'npc','npc'}});a,b=f.owners[1],f.owners[2];f.addWitness('public-sleep-witness')
apply(f,'public-sleep');f.step(.01)
assert(f.crimeCount(a)==1 and f.crimeCount(b)==1 and #f.crimes==2)
f.reload();f.impact('mass-bolt-1');f.step(.25)
assert(#f.crimes==2 and f.finalCount()==1 and #f.commits==1);f.close()
f=fixture({kinds={'npc'}});a=f.owners[1];apply(f,'victim-alone');f.step(1.1)
asleep(a);assert(#f.crimes==0);f.close()
report('PASS: actual independent witnessed Assault per confirmed peaceful NPC/source, victim alone supplies no witness; current save/duplicate impact cannot replay crime or payment')
