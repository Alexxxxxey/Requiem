-- Real Courage rules, common victim owner and Touch/global/XP lifecycle.
-- Native queues model typed Rally's reversible Flee delta, without forcing AI.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=read('tools/test_illusion_control_actor.lua')
local base=assert(loadstring(assert(source:match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
source=read('tools/test_illusion_control_integration.lua')
local integrated=assert(loadstring(assert(source:match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local courage,calm,fear='requiem_illusion_courage_touch','requiem_illusion_calm_touch','requiem_illusion_fear_touch'
local def=assert(balance.illusion.controls[courage])
assert(def.kind=='courage' and def.slot=='courage' and def.durationScaling
    and def.nativeMagnitude==2000 and def.maxDurationSeconds==120 and not def.breakOnDamage)
local function snapshot(f)return f.owner.engineHandlers.onSave().courage end
local function activeCount(f,id)
    local count=0;for _,entry in pairs(f.sources)do
        if type(entry)=='table' and entry.activeSpellId and (not id or entry.id==id)then count=count+1 end
    end;return count
end
local function globalCount(f,name)
    local count=0;for _,event in ipairs(f.globals)do if event.event==name then count=count+1 end end;return count
end
local function reload(f)
    local owned=f.owner.engineHandlers.onSave();local count,reports=f.adds,#f.xp
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface;f.owner.engineHandlers.onLoad(owned)
    assert(f.adds==count and #f.xp==reports,'load does not add native sources or time reports')
end
local function release(f,id,empowered,token)
    f.client.interface.release(id,empowered==true,token)
    f.rays[#f.rays]({hitObject=f.victim,hitPos=f.victim.position});f.drain()
end
-- The family scales duration only. Modified skill, other families, armor and
-- target level/resistance cannot change fixed Courage protection.
local f=integrated({spellId=courage})
local rules=require('scripts.Requiem.illusion_control_rules')
assert(rules.ownerSlot(def)=='courage' and rules.ownerSlot(balance.illusion.controls[calm])=='control')
assert(not rules.eligible(f.player,f.player,def) and rules.eligible(f.player,f.victim,def),
    'Courage accepts a player recipient and still excludes the caster')
for _,skill in ipairs({0,25,50,100,200})do
    f.player.illusionBase=skill
    near(rules.preview(f.player,courage,false,false).durationSeconds,30)
    near(rules.preview(f.player,courage,true,false).durationSeconds,30)
    local normal=30*(1+math.min(100,skill)/100)
    for _,empowered in ipairs({false,true})do
        local p=rules.preview(f.player,courage,empowered,true)
        near(p.power,1);near(p.durationSeconds,normal*(empowered and 2 or 1));near(p.wardPower,0)
    end
end
assert(rules.maxDuration(def)==120);f.close()
-- NPC and Creature typed Rally are beneficial even on high-level resistant
-- enemies: no defense roll/Ward/Reflect, no crime, cast XP or AI changes.
for _,kind in ipairs({'npc','creature'})do
    f=integrated({spellId=courage,kind=kind});f.victim.level.current=1000
    f.victim.effects.resistmagicka=100;f.victim.effects.spellabsorption=100;f.roll=0
    f.victim.flee.base=80;local packages=f.packages
    release(f,courage,false,'beneficial-'..kind)
    assert(f.result().result=='APPLIED' and f.adds==1 and f.rolls==0 and f.rawXp==0 and f.castXp==0)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(globalCount(f,'RequiemIllusionControlWardCheck')==0 and globalCount(f,'RequiemIllusionCrimeConfirmed')==0)
    assert(next(f.global.engineHandlers.onSave().illusionCrime)==nil,'Courage never begins crime evidence')
    assert(not f.owner.interface.isEncouraged(),'a queued source is not confirmed protection')
    assert(not f.owner.interface.isControlled() and not f.calmed and not f.cancelled)
    local hit=f.lastHit;f.owner.eventHandlers.RequiemIllusionControlHit(hit)
    assert(f.adds==1 and f.rolls==0 and #f.commits==1,'same source cannot reapply/pay/roll')
    f.step(.1)
    assert(f.owner.interface.isEncouraged() and not f.owner.interface.isControlled())
    assert(f.owner.interface.getActiveStatuses()[1].iconId==def.markerEffectId)
    assert(f.owner.interface.getKind()==nil and f.victim.flee.modifier==-2000 and f.victim.flee.base==80)
    assert(f.packages==packages and #f.packages==4 and #f.aiRemoves==0 and f.aiStarts==0)
    assert(f.victim.crimeId==17 and f.victim.disposition==25 and not f.cancelled and not f.calmed)
    near(f.rawXp,.01)
    for _,resource in ipairs({'health','fatigue','magicka'})do
        assert(not f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
    end
    f.victim.health.current=50;f.step(.2);assert(f.owner.interface.isEncouraged());near(f.rawXp,.03)
    f.close()
end
-- No self/Player/dead/undead/daedra/construct/vampire eligibility expansion.
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
    {kind='creature',recordId='centurion_sphere'},{recordId='vampire_berne',vampirism=100}})do
    options.spellId=courage;f=base(options);f.cast(1,nil,false)
    assert(f.result().result=='SPENT' and f.adds==0 and f.rolls==0);f.close()
end
f=base({spellId=courage});f.victim.dead=true;f.cast(1)
assert(f.result().result=='SPENT' and f.adds==0);f.close()
-- Courage alone succeeds without an AI package API; it creates no Combat.
f=base({spellId=courage});f.packages={};f.interfaces.AI=nil;f.cast(1)
assert(f.result().result=='APPLIED');f.step(.1)
assert(f.owner.interface.isEncouraged() and f.aiStarts==0 and #f.aiRemoves==0);f.close()
-- Successful native confirmation, not the queued/application reply, cures Fear.
f=base({spellId=fear});f.cast(10,'requiem:illusion:1');f.step(.1)
local feared=f.owner.engineHandlers.onSave().state.activeSpellId
local packages=f.packages;f.cancelled=false
f.cast(1,'requiem:illusion:2',true,courage)
assert(f.owner.interface.isFeared() and f.sources[feared] and not f.owner.interface.isEncouraged())
f.owner.engineHandlers.onUpdate(.1)
assert(f.owner.interface.isFeared() and f.sources[feared],'unconfirmed Rally cannot cure Fear')
f.step(.1)
assert(f.owner.interface.isEncouraged() and not f.owner.interface.isFeared() and not f.sources[feared])
assert(f.packages==packages and #f.packages==4 and #f.aiRemoves==0 and f.aiStarts==0 and not f.cancelled)
local adds,rolls=f.adds,f.rolls
f.cast(100000,'requiem:illusion:3',false,fear)
assert(f.result().result=='SPENT' and f.result().reason=='courage-protected'
    and f.adds==adds and f.rolls==rolls,'confirmed Courage blocks Fear before defenses at any power')
local native=snapshot(f).activeSpellId
f.sources:remove(native);f.flush();f.step(.1)
assert(not f.owner.interface.isEncouraged() and not f.owner.interface.isFeared(),
    'expiry/Dispel does not resurrect already cured Fear')
f.cast(10,'requiem:illusion:4',true,fear);f.step(.1)
assert(f.owner.interface.isFeared(),'new Fear can apply after Courage ends');f.close()
-- Queue both before native confirmation; two independent native IDs do not collide.
f=base({spellId=fear});f.cast(10,'requiem:illusion:1')
f.cast(1,'requiem:illusion:2',true,courage)
assert(f.owner.engineHandlers.onSave().state and snapshot(f) and #f.removes==0)
f.step(.1)
assert(f.owner.interface.isEncouraged() and not f.owner.interface.isFeared()
    and activeCount(f)==1 and f.victim.flee.modifier==-2000);f.close()
-- Failed or missing Rally never cures confirmed Fear; orphan queued adds clean
-- exactly without removing the foreign/source-owned Fear.
for _,mode in ipairs({'add-failure','missing-native'})do
    f=base({spellId=fear});f.cast(10,'requiem:illusion:1');f.step(.1)
    feared=f.owner.engineHandlers.onSave().state.activeSpellId
    if mode=='add-failure' then f.addFault=true end
    f.cast(1,'requiem:illusion:2',true,courage);f.addFault=false
    if mode=='missing-native' then f.queue={};f.owner.engineHandlers.onUpdate(.6)
    else f.step(.1) end
    assert(not f.owner.interface.isEncouraged() and f.owner.interface.isFeared() and f.sources[feared],mode)
    assert(f.victim.flee.modifier==1000 and activeCount(f)==1,mode..' exact cleanup');f.close()
end
-- Calm has a different slot: both active clocks contribute XP and survive a
-- current save, despite Courage's lower global source sequence.
f=integrated({spellId=courage});release(f,courage,false,'courage');f.step(1)
release(f,calm,false,'calm');f.step(.5)
assert(f.owner.interface.isEncouraged() and f.owner.interface.isCalmed() and activeCount(f)==2)
near(f.rawXp,.2)
local ownerSave=f.owner.engineHandlers.onSave();local xpSave=f.xpReceiver.engineHandlers.onSave()
local globalSave=f.global.engineHandlers.onSave();adds=f.adds
assert(xpSave.latest[f.victim.id..':courage'] and xpSave.latest[f.victim.id..':control'])
f.global.engineHandlers.onLoad(globalSave);f.client.engineHandlers.onLoad()
f.owner.engineHandlers.onLoad(ownerSave);f.xpReceiver.engineHandlers.onLoad(xpSave)
assert(f.adds==adds and f.owner.interface.isEncouraged() and f.owner.interface.isCalmed());near(f.rawXp,.2)
f.paused=true;f.step(10);near(f.rawXp,.2);f.paused=false
f.step(.5);near(f.rawXp,.3)
f.xpReceiver.eventHandlers.RequiemIllusionEffectTimeXp({sourceId='requiem:illusion:1',
    spellId=courage,target=f.victim,totalSeconds=2});near(f.rawXp,.3)
release(f,fear,false,'protected');assert(f.result().reason=='courage-protected')
assert(f.owner.interface.isCalmed() and f.owner.interface.isEncouraged())
f.owner.interface.onResolvedDamage({successful=true,damage={health=1}});f.flush()
assert(not f.owner.interface.isCalmed() and f.owner.interface.isEncouraged(),
    'damage breaks only Calm, preserving the beneficial slot')
f.step(.5);near(f.rawXp,.35);assert(f.castXp==0);f.close()
-- Duration is frozen at release. Equal/longer refresh owns one new source;
-- a shorter duration cannot weaken a stronger current Courage.
f=base({spellId=courage});f.cast(1,'requiem:illusion:1',true,courage,60);f.step(.1)
native=snapshot(f).activeSpellId
f.cast(1,'requiem:illusion:2',true,courage,30)
assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[native])
f.cast(1,'requiem:illusion:3',true,courage,60);f.step(.1);f.step(.1)
assert(not f.sources[native] and f.adds==2 and activeCount(f)==1 and snapshot(f).durationSeconds==60)
assert(f.victim.flee.modifier==-2000);f.close()
-- Refresh queued twice before add completion: cleanup and load cancel only
-- unsubmitted Courage, while an independently active Calm remains untouched.
f=base({spellId=calm});f.cast(10,'requiem:illusion:1');f.step(.1)
f.cast(1,'requiem:illusion:2',true,courage,30)
f.cast(1,'requiem:illusion:3',true,courage,60)
f.cast(1,'requiem:illusion:4',true,courage,120)
assert(snapshot(f).deferredAdd and not snapshot(f).nativeQueued)
reload(f);f.step(.1);f.step(.1)
assert(not f.owner.interface.isEncouraged() and f.owner.interface.isCalmed()
    and activeCount(f)==1 and f.victim.flee.modifier==0);f.close()
f=base({spellId=courage});f.cast(1,'requiem:illusion:1',true,courage,30)
f.cast(1,'requiem:illusion:2',true,courage,60);f.cast(1,'requiem:illusion:3',true,courage,120)
f.step(.1);f.step(.1)
assert(f.adds==2 and activeCount(f)==1 and snapshot(f).durationSeconds==120
    and f.victim.flee.modifier==-2000);f.close()
-- Pending and active current loads never re-add/extend native duration or XP.
for _,confirmed in ipairs({false,true})do
    f=base({spellId=courage});f.cast(1,'requiem:illusion:1',true,courage,60)
    if confirmed then f.step(3) end
    local before=snapshot(f).remaining;reload(f)
    near(snapshot(f).remaining,before);f.step(.1)
    assert(f.owner.interface.isEncouraged() and f.adds==1 and activeCount(f)==1);f.close()
end
-- A present entry at native expiry owes only the final active remainder.
f=base({spellId=courage});f.cast(1,'requiem:illusion:1',true,courage,30);f.step(29.5)
native=snapshot(f).activeSpellId;f.sources[native].effects[1].durationLeft=0
f.owner.engineHandlers.onUpdate(.5);f.flush()
assert(not f.owner.interface.isEncouraged() and activeCount(f)==0)
near(f.xp[#f.xp],30);f.close()
-- Disabling while loading cannot lose ownership and leave an orphan Rally.
f=base({spellId=courage});f.cast(1,'requiem:illusion:1');f.step(.1)
balance.illusion.enabled=false;reload(f);f.step(.1)
assert(not f.owner.interface.isEncouraged() and activeCount(f)==0 and f.victim.flee.modifier==0,
    'disabled current-load still retires its exact persisted native source')
balance.illusion.enabled=true;f.close()
-- Fear may enter the Ward queue before Courage is confirmed. Its later callback
-- is spent/protected without applying a source, and a duplicate never replays.
f=base({spellId=fear});f.cast(10,'requiem:illusion:1',false)
assert(globalCount(f,'RequiemIllusionControlWardCheck')==1 and f.adds==0)
f.cast(1,'requiem:illusion:2',true,courage);f.step(.1);adds=f.adds
f.cast(10,'requiem:illusion:1',true,fear)
assert(f.result().reason=='courage-protected' and f.adds==adds and not f.owner.interface.isFeared())
f.cast(10,'requiem:illusion:1',true,fear);assert(f.adds==adds)
f.sources:remove(snapshot(f).activeSpellId);f.flush();f.step(.1)
f.cast(10,'requiem:illusion:3',false,fear)
assert(globalCount(f,'RequiemIllusionControlWardCheck')==2,
    'future Fear uses its ordinary independent Ward request')
f.cast(10,'requiem:illusion:3',true,fear);f.step(.1)
assert(f.owner.interface.isFeared());f.close()
-- Exact native ownership/lifecycle preserves foreign Rally and Demoralize.
for _,mode in ipairs({'inactive','dead','disabled','dispel','native-failure'})do
    f=base({spellId=courage})
    f.sources.foreignRally={id=def.humanoidPayloadId,activeSpellId='foreignRally',caster={},
        effects={{durationLeft=200}},fear=-50}
    f.sources.foreignFear={id='foreign_demoralize',activeSpellId='foreignFear',caster={},
        effects={{durationLeft=200}},fear=1000}
    f.victim.flee.modifier=950
    if mode=='native-failure' then f.addFault=true end
    f.cast(1,'requiem:illusion:1');f.addFault=false;f.step(.1)
    if mode=='inactive' then f.owner.engineHandlers.onInactive()
    elseif mode=='dead' then f.victim.dead=true;f.step(.1)
    elseif mode=='disabled' then balance.illusion.enabled=false;f.step(.1)
    elseif mode=='dispel' then f.sources:remove(snapshot(f).activeSpellId);f.flush();f.step(.1)end
    f.flush()
    assert(not f.owner.interface.isEncouraged() and f.sources.foreignRally and f.sources.foreignFear
        and f.victim.flee.modifier==950,mode..' must preserve external sources')
    balance.illusion.enabled=true;f.close()
end
-- Source records last120s, but Normal ends at30s; fractional frame rates pay
-- exactly the frozen active time and remove only their native source.
for _,case in ipairs({{duration=30,dt=1/30},{duration=60,dt=1/60},{duration=120,dt=1/144},{duration=37.5,dt=.17}})do
    f=base({spellId=courage});f.cast(1,'requiem:illusion:1',true,courage,case.duration)
    f.step(0);local ticks=0
    while f.owner.interface.isEncouraged() and ticks<20000 do f.step(case.dt);ticks=ticks+1 end
    assert(ticks<20000 and not f.owner.interface.isEncouraged() and activeCount(f)==0)
    near(f.xp[#f.xp],case.duration);assert(f.victim.flee.modifier==0);f.close()
end
-- Full Touch release uses the central range and friendly target refund policy.
for _,distance in ipairs({320,321})do
    f=integrated({spellId=courage});f.victim.position=f.player.position+(f.victim.position-f.player.position)*(distance/100)
    release(f,courage,false,'reach-'..distance)
    if distance==320 then assert(f.result().result=='APPLIED' and f.adds==1 and #f.commits==1)
    else assert(f.adds==0 and #f.commits==0 and #f.refunds==1)end
    f.close()
end
report('PASS: Courage duration-only Emotion scaling, beneficial typed Rally/Touch, no defenses/crime/AI/damage break, confirmed Fear immunity and independent Calm slot')
report('PASS: Courage concurrent effect-time XP/current saves, queued/exact/foreign native cleanup/failure, frozen30–120s expiry/FPS and range320/321')
