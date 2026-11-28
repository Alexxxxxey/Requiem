-- Execute the existing attribute owner and actual GLOBAL publisher together.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local prefix=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
assert(loadstring(prefix..'\n'..[=[
local derived=require('scripts.Requiem.derived_attributes')
local cfg=balance.derivedAttributes.personality
near(cfg.dispositionThresholdAttribute,30);near(cfg.dispositionPointsAtAnchor,50)
for _,case in ipairs({{0,0},{25,0},{30,0},{31,7.0710678118655},{35,15.811388300842},
    {40,22.360679774998},{50,31.622776601684},{60,38.729833462074},
    {80,50},{100,59.160797830996}})do
    near(derived.personalityDispositionBonus(case[1]),case[2])
    near(derived.personalityDispositionPoints(case[1]),math.floor(case[2]+.5))
end
assert(derived.personalityDispositionBonus(31)-derived.personalityDispositionBonus(30)
    >derived.personalityDispositionBonus(41)-derived.personalityDispositionBonus(40))
local core=require('openmw.core')
core.magic.effects={records={}}
-- Retain the fixture's unrelated derived inputs, using the actual selective
-- reader for direct magic disposition introduced by Moon-and-Star.
local pure=require('scripts.Requiem.pure_bonuses')
local fixtureGet=pure.get
local actualPure=dofile('scripts/Requiem/pure_bonuses.lua')
pure.get=function(a,field,...)
 if field=='dispositionBonus' then return actualPure.get(a,field,...) end
 return fixtureGet(a,field,...)
end
local nativeSetting=0
local oldGMST=core.getGMST
core.getGMST=function(id)if id=='fDispPersonalityMult'then return nativeSetting end;return oldGMST(id)end
Actor.stats.attributes.personality=function(a)return a.attributes.personality end
NPC.objectIsInstance=function(a)return a.type==NPC or a.type==Player end
NPC.record=function(a)return {isMale=a.isMale}end
Player.objectIsInstance=function(a)return a.type==Player end
local function actor(kind)
    local a=fixture({kind='npc',id='personality-fixture'},kind)
    a.attributes.personality={base=30,modifier=0,modified=30}
    a.isMale=true
    a.baseDisposition=50
    a.runtime=install(a)
    a.sendEvent=function(_,name,data)
        assert(name=='RequiemPlayerDispositionSnapshot')
        a.runtime.eventHandlers[name](data)
    end
    local modify=a.effects.modify
    a.effects.modify=function(e,delta,id)
        if id=='Charm'then assert(delta==math.floor(delta),'Native effects take integer writes')end
        modify(e,delta,id)
    end
    return a
end
local player,npc,creature=actor(Player),actor(NPC),actor(Creature)
local world={players={player},activeActors={player,npc,creature}}
package.loaded['openmw.world']=world
local bridge=dofile('scripts/Requiem/attribute_disposition_global.lua')
local function refresh(p)
    player.attributes.personality.modified=p
    -- No dt, so changes must work during a paused dialogue too.
    bridge.engineHandlers.onUpdate(0)
end
local function owned(a)return a.runtime.engineHandlers.onSave().applied.personalityDisposition end
local function disposition(a)return math.max(0,math.min(100,a.baseDisposition+(a.values.Charm or 0)))end
npc.values.Charm=11 -- A foreign Charm contribution.
bridge.engineHandlers.onPlayerAdded(player)
near(owned(npc),0);near(disposition(npc),61)
for _,p in ipairs({25,30,31,35,40,50,80,100,30,25,80})do
    refresh(p)
    local bonus=derived.personalityDispositionPoints(p)
    near(owned(npc),bonus);near(npc.values.Charm,11+bonus)
    near(npc.runtime.interface.getPresentationOffsets().Charm,bonus)
    near(player.attributes.personality.modified,p);near(player.attributes.personality.modifier,0)
    near(npc.baseDisposition,50);near(owned(player),0);near(owned(creature),0)
    local writes=changed(npc,'Charm')
    for _=1,10 do refresh(p)end
    near(changed(npc,'Charm'),writes)
    local b=player.runtime.interface.getBreakdown()
    near(b.personality.value,p);near(b.personality.dispositionBonus,bonus)
end
-- Permanent quest/insult changes and real temporary Charm remain independent.
npc.baseDisposition=40
npc.values.Charm=npc.values.Charm+20
refresh(50);near(npc.values.Charm,63);near(disposition(npc),100);near(npc.baseDisposition,40)
npc.values.Charm=npc.values.Charm-20
refresh(30);near(disposition(npc),51)
-- Re-activate after an offscreen change, without waiting for a simulation tick.
world.activeActors={player,creature};refresh(80)
near(owned(npc),0)
bridge.engineHandlers.onActorActive(npc)
near(owned(npc),50)
world.activeActors={player,npc,creature}
-- Current native effects and local ownership persist together across save/load.
local saved=snapshot(npc.runtime.engineHandlers.onSave())
npc.runtime=install(npc,saved)
bridge.engineHandlers.onLoad()
local writes=changed(npc,'Charm')
bridge.engineHandlers.onPlayerAdded(player)
near(owned(npc),50);near(npc.values.Charm,61);near(changed(npc,'Charm'),writes)
local fresh=actor(NPC);fresh.values.Charm=7
bridge.engineHandlers.onActorActive(fresh)
near(fresh.values.Charm,57);near(owned(fresh),50)
-- Receiving an NPC snapshot on Player/Creature must never add self-Charm.
for _,a in ipairs({player,creature})do
    a.runtime.eventHandlers.RequiemPlayerDispositionSnapshot({version=2,bonus=50,bugMuskBonus=30})
    near(owned(a),0)
end
for _,data in ipairs({{version=1,bonus=50},{version=2,bonus=-1,bugMuskBonus=0},
    {version=2,bonus=1.5,bugMuskBonus=0},{version=2,bonus=math.huge,bugMuskBonus=0},
    {version=2,bonus=0/0,bugMuskBonus=0},{version=2,bonus=50},
    {version=2,bonus=50,bugMuskBonus=-1},{version=2,bonus=50,bugMuskBonus=.5},
    {version=2,bonus=50,bugMuskBonus=math.huge}})do
    npc.runtime.eventHandlers.RequiemPlayerDispositionSnapshot(data);near(owned(npc),50)
end
-- A later conflicting GMST must not silently stack linear and root bonuses.
nativeSetting=.5;refresh(80);near(owned(npc),0);near(npc.values.Charm,11)
assert(player.runtime.interface.getBreakdown().personality.dispositionBonus==nil)
nativeSetting=0;refresh(80);near(owned(npc),50)
world.players={};bridge.engineHandlers.onLoad();bridge.engineHandlers.onUpdate(0)
world.players={player};bridge.engineHandlers.onPlayerAdded(player);near(owned(npc),50)
-- Bug Musk is a separate fixed opposite-sex term, never Personality or real Charm.
local musk=balance.alchemyMvp.telvanniBugMusk
near(musk.dispositionBonus,30);near(musk.durationSeconds,600)
core.magic.effects.records[musk.effectId]={}
local female,unknown=actor(NPC),actor(NPC)
female.isMale=false;unknown.isMale=nil
world.activeActors={player,npc,female,unknown,creature}
local function muskOwned(a)return a.runtime.engineHandlers.onSave().applied.bugMuskDisposition end
female.values.Charm=7 -- Independent magical Charm.
player.values[musk.effectId]=30;refresh(80)
near(muskOwned(npc),0);near(muskOwned(female),30);near(muskOwned(unknown),0)
near(female.values.Charm,87);near(owned(female),50)
near(female.runtime.interface.getPresentationOffsets().Charm,80)
near(player.attributes.personality.modified,80);near(player.attributes.personality.modifier,0)
for _,aggregate in ipairs({60,90,120,30})do
    player.values[musk.effectId]=aggregate;refresh(80)
    near(muskOwned(female),30);near(female.values.Charm,87)
end
local newFemale=actor(NPC);newFemale.isMale=false
bridge.engineHandlers.onActorActive(newFemale)
near(muskOwned(newFemale),30);near(newFemale.values.Charm,80)
-- Player sex changes update eligibility even if Personality/marker are unchanged.
player.isMale=false;refresh(80)
near(muskOwned(female),0);near(muskOwned(npc),30)
player.isMale=true;refresh(50)
near(muskOwned(female),30);near(owned(female),32);near(female.values.Charm,69)
local savedMusk=snapshot(female.runtime.engineHandlers.onSave())
female.runtime=install(female,savedMusk)
bridge.engineHandlers.onLoad();bridge.engineHandlers.onPlayerAdded(player)
near(muskOwned(female),30);near(female.values.Charm,69)
player.values[musk.effectId]=0;refresh(50)
near(muskOwned(female),0);near(female.values.Charm,39);near(female.baseDisposition,50)
near(owned(player),0);near(muskOwned(player),0);near(muskOwned(creature),0)
report('PASS Bug Musk: fixed30 opposite-sex bonus, unknown/same sex excluded, no stacked marker gain, paused source/sex changes, activation, independent root/Charm/base, current save and expiry')
-- Direct worn bonuses join the existing owned player-disposition correction.
-- Both native sexes and unknown sex qualify; genuine Charm, perfume and base
-- disposition stay independent. Unequipping also refreshes paused dialogues.
local dispositionId=balance.pureBonuses.effects.disposition.id
local function direct(value)
 player.values[dispositionId]=value;refresh(30)
end
player.values[musk.effectId]=0;refresh(30)
local npcs={npc,female,unknown}
local foreign={}
for _,a in ipairs(npcs)do foreign[a]=a.values.Charm or 0 end
local oldAttribute=player.attributes.personality.modified
for _,value in ipairs({30,0,30,30,0})do
 direct(value)
 for _,a in ipairs(npcs)do
  near(owned(a),value);near(a.values.Charm,foreign[a]+value)
  near(a.runtime.interface.getPresentationOffsets().Charm,value)
 end
 near(player.attributes.personality.modified,oldAttribute)
end
direct(30)
local pausedWrites=changed(npc,'Charm');for _=1,5 do direct(30)end
near(changed(npc,'Charm'),pausedWrites)
local savedDirect=snapshot(npc.runtime.engineHandlers.onSave())
npc.runtime=install(npc,savedDirect);bridge.engineHandlers.onLoad();refresh(30)
near(owned(npc),30);near(npc.values.Charm,foreign[npc]+30)
local activated=actor(NPC);activated.values.Charm=9
bridge.engineHandlers.onActorActive(activated);near(activated.values.Charm,39)
-- Native linear Personality conflict suppresses only the curve, not the item.
nativeSetting=.5;refresh(80);near(owned(npc),30)
nativeSetting=0;refresh(80);near(owned(npc),80)
player.values[musk.effectId]=1;refresh(80)
near(owned(female),80);near(muskOwned(female),30)
player.values[musk.effectId]=0;direct(0)
for _,a in ipairs(npcs)do near(a.values.Charm,foreign[a])end
near(owned(player),0);near(owned(creature),0)
report('PASS Moon-and-Star disposition: actual pure reader/publisher/NPC owner, both sexes/unknown, paused on/off, idempotence/current save/activation, curve conflict and independent native Charm/base/perfume')
report('PASS Personality root/whole points, real attribute owner and paused publisher, all actor types, activation, source expiry, foreign Charm/base relations, current save/load and GMST conflict')
]=]))()
