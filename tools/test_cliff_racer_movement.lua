-- Execute the real movement owner. The native flight curve is modelled after
-- OpenMW0.51 Creature::getMaxSpeed; in-game flight feel remains separate.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local suite=assert(loadstring(read('tools/test_mobility_magic.lua')..'\n'..[=[
local racers=b.creatures.cliffRacers
local originalMultiplier=racers.flightSpeedMultiplier
local multiplier=racers.flightSpeedMultiplier
local gmst={fMinWalkSpeed=100,fMaxWalkSpeed=200,fMinWalkSpeedCreature=5,
 fMaxWalkSpeedCreature=300,fMinFlySpeed=100,fMaxFlySpeed=500,fBaseRunMultiplier=1.6}
package.loaded['openmw.core'].getGMST=function(id)return gmst[id]end
local slow,bonus=1,0
package.loaded['scripts.Requiem.pure_bonuses'].get=function()
 return {movementSpeedPercent=bonus,swimSpeedPercent=0,movementSlowMultiplier=slow}
end
Actor.getWalkSpeed=function()return 5+speed.modified*2.95 end
Actor.getRunSpeed=Actor.getWalkSpeed
local function nativeFlight()return gmst.fMinFlySpeed+speed.modified*4 end
local function sourceFlight(sourceSpeed)return gmst.fMinFlySpeed+sourceSpeed*4 end
target.type=Creature;target.controls={movement=.8,sideMovement=0,run=true}
target.effects={};spells[target]={};swimming=false
for recordId in pairs(racers.profilesByRecordId)do
 target.recordId=recordId;speed.base=255;speed.damage=0;speed.modifier=0
 slow=1;bonus=0
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 near(nativeFlight(),sourceFlight(255)*multiplier)
 near(speed.base,255)
 assert(target.controls.movement==.8 and target.controls.sideMovement==0 and target.controls.run,
  'flight speed adapter wrote movement controls')
 -- Repeated refreshes and current-version save/load undo only the owned delta.
 for _=1,20 do owner.engineHandlers.onUpdate(.25);near(nativeFlight(),sourceFlight(255)*multiplier)end
 local saved=owner.engineHandlers.onSave()
 assert(saved.npcPositiveSpeedModifier>0 and saved.npcSpeedDamage==0)
 owner=dofile('scripts/Requiem/movement.lua');owner.engineHandlers.onLoad(saved)
 owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 near(nativeFlight(),sourceFlight(255)*multiplier)
 -- Physical slow is applied once in Fly units, including the nonzero GMST
 -- floor, rather than accidentally multiplying the unrelated Walk curve.
 slow=.8;owner.engineHandlers.onUpdate(.25);near(nativeFlight(),sourceFlight(255)*multiplier*.8)
 slow=.5;owner.engineHandlers.onUpdate(.25);near(nativeFlight(),sourceFlight(255)*multiplier*.5)
 assert(speed.damage>0 and speed.modifier==0)
 slow=1;owner.engineHandlers.onUpdate(.25);near(nativeFlight(),sourceFlight(255)*multiplier)
 -- External source Speed is retained and does not get confused with our part.
 speed.damage=speed.damage+10;owner.engineHandlers.onUpdate(1)
 near(nativeFlight(),sourceFlight(245)*multiplier)
 speed.modifier=speed.modifier+5;owner.engineHandlers.onUpdate(1)
 near(nativeFlight(),sourceFlight(250)*multiplier)
 owner.engineHandlers.onInactive();near(speed.damage,10);near(speed.modifier,5);near(speed.base,255)
end
-- Exact reviewed source scope; same label on an NPC cannot grant flight stats.
for _,recordId in ipairs({'rat_rerlas','rat_pack_rerlas','nix-hound','scrib',
 't_mod_cliff racer','cliff racer_quest','generated:0x1'})do
 target.recordId=recordId;speed.base=40;speed.damage=0;speed.modifier=0
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 near(speed.modified,40);owner.engineHandlers.onInactive()
end
target.type='npc';target.recordId='cliff racer';speed.base=255;speed.damage=0;speed.modifier=0
local owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,b.derivedAttributes.speed.neutralSpeed);owner.engineHandlers.onInactive()
target.type=Creature
target.recordId='cliff racer';speed.base=255;speed.damage=0;speed.modifier=0
racers.enabled=false
owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,255);owner.engineHandlers.onInactive();racers.enabled=true
-- Swimming preserves its original baseline even on an exact flyer source.
swimming=true
owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,255);swimming=false;owner.engineHandlers.onUpdate(1)
near(nativeFlight(),sourceFlight(255)*multiplier);owner.engineHandlers.onInactive()
-- Existing Mobility Load still composes in flight units through the same owner.
cast('burden',true,target)
owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(nativeFlight(),sourceFlight(255)*multiplier*.82)
spells[target]={};owner.engineHandlers.onUpdate(1)
near(nativeFlight(),sourceFlight(255)*multiplier);owner.engineHandlers.onInactive()
racers.flightSpeedMultiplier=originalMultiplier
report('PASS actual Cliff Racer movement owner: exact sources, native Fly GMST inversion,configured base flight speed, single slow/load composition, external Speed preservation, no control/base mutation, repeated/current-save/inactive cleanup, unrelated and swimming unchanged; native flight feel UNTESTED')
]=]))
suite()
