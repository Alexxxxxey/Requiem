-- Fear extends the actual shared owner/transport rather than a second lifecycle.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=read('tools/test_illusion_control_actor.lua')
local prefix=assert(source:match('^(.-)\nlocal f=fixture%(%)'))
local fixture=assert(loadstring(prefix..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local fear,calm='requiem_illusion_fear_touch','requiem_illusion_calm_touch'
local def=assert(balance.illusion.controls[fear])
assert(def.kind=='fear' and not def.breakOnDamage and def.nativeMagnitude==1000)
for _,kind in ipairs({'npc','creature'})do
    local f=fixture({spellId=fear,kind=kind});f.cast()
    assert(f.result().result=='APPLIED' and #f.xp==0 and f.aiStarts==0)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    f.step(.1)
    assert(f.owner.interface.isFeared() and not f.owner.interface.isCalmed() and f.owner.interface.isControlled())
    assert(f.owner.interface.getKind()=='fear' and f.victim.flee.modifier==1000 and f.victim.fight.modifier==0)
    assert(#f.aiRemoves==0 and #f.packages==4 and f.aiStarts==0 and f.calmed and f.cancelled)
    for _,resource in ipairs({'health','fatigue','magicka'})do
        assert(not f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
    end
    f.victim.health.current=50;f.step(.2);assert(f.owner.interface.isFeared());near(f.xp[#f.xp],.3);f.close()
end
-- Seed once only after native confirmation; preserve routine and existing enemy.
local f=fixture({spellId=fear});table.remove(f.packages,4)
f.cast();assert(f.aiStarts==0 and #f.packages==3)
f.step(.1);assert(f.aiStarts==1 and #f.packages==4 and f.packages[4].target==f.player)
assert(f.packages[4].type=='Combat' and f.packages[4].cancelOther==false)
local saved=f.owner.engineHandlers.onSave();local adds,reports=f.adds,#f.xp
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(saved)
assert(f.owner.interface.isFeared() and f.adds==adds and #f.xp==reports and f.aiStarts==1)
f.paused=true;f.step(5);assert(#f.xp==reports and f.aiStarts==1);f.paused=false
f.step(.1);assert(f.aiStarts==1);near(f.xp[#f.xp],.2)
local native=f.owner.engineHandlers.onSave().state.activeSpellId
f.sources[native]=nil;f.victim.flee.modifier=0 -- exact native Dispel
f.step(.1);assert(not f.owner.interface.isControlled() and f.aiStarts==1 and #f.aiRemoves==0)
assert(#f.packages==4 and f.packages[1].type=='Follow' and f.victim.fight.base==90)
assert(f.victim.crimeId==17 and f.victim.disposition==25);near(f.xp[#f.xp],.2);f.close()
f=fixture({spellId=fear});local enemy={};f.packages[4].target=enemy
f.cast();f.step(.1);assert(f.packages[4].target==enemy and f.aiStarts==0 and #f.aiRemoves==0);f.close()
-- Shared slot: weaker rejected, equal replaces safely in every direction.
for _,first in ipairs({calm,fear})do for _,nextId in ipairs({calm,fear})do
    f=fixture({spellId=first});f.cast(20,'requiem:illusion:1');f.step(.1)
    local old=f.owner.engineHandlers.onSave().state.activeSpellId
    f.cast(10,'requiem:illusion:2',true,nextId)
    assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[old])
    f.cast(20,'requiem:illusion:3',true,nextId);f.step(.1);f.step(.1)
    assert(not f.sources[old] and f.owner.interface.getKind()==balance.illusion.controls[nextId].kind)
    assert(f.victim.fight.modifier==(nextId==calm and -100 or 0))
    assert(f.victim.flee.modifier==(nextId==fear and 1000 or 0));f.close()
end end
for _,first in ipairs({calm,fear})do
    local second=first==calm and fear or calm
    f=fixture({spellId=first});f.cast(10,'requiem:illusion:1')
    f.cast(20,'requiem:illusion:2',true,second);f.cast(25,'requiem:illusion:3',true,first)
    f.step(.1);f.step(.1)
    assert(f.owner.interface.getKind()==balance.illusion.controls[first].kind and f.adds==2)
    assert(f.victim.fight.modifier==(first==calm and -100 or 0))
    assert(f.victim.flee.modifier==(first==fear and 1000 or 0));f.close()
end
-- Save before confirmation resumes without replay; unsubmitted replacements cancel.
f=fixture({spellId=fear});table.remove(f.packages,4);f.cast();saved=f.owner.engineHandlers.onSave()
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(saved);assert(f.adds==1 and f.aiStarts==0 and #f.xp==0)
f.step(.1);assert(f.adds==1 and f.aiStarts==1);f.close()
f=fixture({spellId=calm});f.cast(10,'requiem:illusion:1');f.cast(20,'requiem:illusion:2',true,fear)
saved=f.owner.engineHandlers.onSave();assert(saved.state.deferredAdd and not saved.state.nativeQueued)
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua');f.interfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onLoad(saved);f.step(.1);f.step(.1)
assert(not f.owner.interface.isControlled() and f.adds==1 and f.aiStarts==0 and #f.xp==0)
assert(f.victim.fight.modifier==0 and f.victim.flee.modifier==0);f.close()
for _,reason in ipairs({'inactive','dead','disabled','add-failure'})do
    f=fixture({spellId=fear});f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster={},
        effects={{durationLeft=60}},fear=50};f.victim.flee.modifier=50
    if reason=='add-failure' then f.addFault=true end
    f.cast();f.step(.1)
    if reason=='inactive' then f.owner.engineHandlers.onInactive()
    elseif reason=='dead' then f.victim.dead=true;f.step(.1)
    elseif reason=='disabled' then balance.illusion.enabled=false;f.step(.1) end
    f.flush();assert(not f.owner.interface.isControlled() and f.sources.foreign and f.victim.flee.modifier==50)
    f.close();balance.illusion.enabled=true
end
f=fixture({spellId=fear});f.interfaces.AI.startPackage=nil;f.cast()
assert(f.result().result=='ERROR' and f.adds==0 and #f.xp==0);f.close()
f=fixture({spellId=fear});table.remove(f.packages,4)
f.interfaces.AI.startPackage=function()error('native AI fault')end
f.cast();f.step(.1);assert(not f.owner.interface.isControlled() and f.victim.flee.modifier==0 and #f.xp==0);f.close()
for _,dt in ipairs({1/30,1/60,1/144,.47})do
    f=fixture({spellId=fear});f.cast();local frames=0
    while f.owner.interface.isControlled() and frames<10000 do f.step(dt);frames=frames+1 end
    assert(frames<10000 and not f.owner.interface.isFeared() and f.victim.flee.modifier==0)
    near(f.xp[#f.xp],30);f.close()
end
-- Real observer must not remove Combat or reacquire manual motion during Fear.
f=fixture({spellId=fear});f.interfaces.Combat={addOnHitHandler=function(handler)f.hitHandler=handler end}
local observer=dofile('scripts/Requiem/stealth_observer.lua');f.interfaces.RequiemStealthObserver=observer.interface
observer.engineHandlers.onInit();f.cast();f.step(.1)
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,visualDetectionMultiplier=1,
    visibilityMultiplier=1,mode='walk',noiseMultiplier=1,lighting={visibilityMultiplier=1}})
for _=1,4 do observer.engineHandlers.onUpdate(.2)end
assert(f.aiStarts==0 and #f.aiRemoves==0 and #f.packages==4 and f.owner.interface.isFeared())
assert(observer.interface.getAwarenessSnapshot().awarenessScore>0 and not observer.interface.getControlOwnershipSnapshot().ownsControls)
assert(observer.interface.getAwarenessSnapshot().controlled and not observer.interface.getAwarenessSnapshot().calmed)
f.close()
-- Actual NPC prepared-cast refund and fresh-cast gate also apply to Fear.
f=fixture({spellId=fear});package.loaded['openmw.animation']={}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules'].getCostBreakdown=function()return {finalCost=25}end
package.loaded['scripts.Requiem.cast_animation']=nil
local npc=dofile('scripts/Requiem/casting_controller_npc.lua');f.interfaces.RequiemNpcCasting=npc.interface
npc.engineHandlers.onInit();assert(npc.interface.requestCast('requiem_conj_summon_flame_atronach',f.player,{mode='quick'}))
f.cast();assert(not npc.interface.isCasting() and f.victim.magicka.current==80)
local allowed,reason=npc.interface.requestCast('requiem_conj_summon_flame_atronach',f.player,{mode='quick'})
assert(not allowed and reason=='illusion-control');npc.engineHandlers.onUpdate(5);assert(not npc.interface.isCasting());f.close()
report('PASS: shared Fear owner, typed Flee delta, Combat/routines, damage persistence, cross-kind replacement, queued/load/foreign cleanup, XP FPS and observer/NPC gates')
-- End-to-end player Touch -> global -> Ward -> victim -> cumulative XP.
source=read('tools/test_illusion_control_integration.lua')
prefix=assert(source:match('^(.-)\nlocal f=integrated%(%)'))
local integrated=assert(loadstring(prefix..'\nreturn integrated'))()
for _,kind in ipairs({'npc','creature'})do
    f=integrated({spellId=fear,kind=kind});f.hasEmotion=true
    f.victim.level.current=15;f.victim.effects.resistmagicka=50
    f.release(true,'fear');assert(f.commits[1]=='fear' and #f.refunds==0 and f.adds==1 and f.castXp==0)
    f.step(.2);assert(f.owner.interface.isFeared());near(f.rawXp,.02)
    local ownerSave=f.owner.engineHandlers.onSave();local xpSave=f.xpReceiver.engineHandlers.onSave();local before=f.rawXp
    f.owner.engineHandlers.onLoad(ownerSave);f.xpReceiver.engineHandlers.onLoad(xpSave)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=fear,target=f.victim,
        sourceId=ownerSave.state.sourceId,totalSeconds=ownerSave.state.elapsed})
    near(f.rawXp,before);f.step(.2);near(f.rawXp,.04);assert(f.adds==1 and f.castXp==0);f.close()
end
f=integrated({spellId=fear});f.victim.effects.spellabsorption=100
f.release(false,'absorbed');assert(f.commits[1]=='absorbed' and f.adds==0 and f.rawXp==0 and f.castXp==0);f.close()
report('PASS: actual Fear Touch/Ward/defense/payment/effect-XP pipeline and current-save dedup, no cast XP or duplicate native/SFP payload')
