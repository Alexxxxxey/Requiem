-- Complete existing actor resource/movement owners with real pure readers.
-- Native CE equip aggregates and engine natural regeneration are mocked.
-- This checks explicit bonuses without rebalancing unbuffed NPC/nonbipeds.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixture..'\n'..[=[
local types=require('openmw.types')
Creature.record=function(a)return {isBiped=a.biped==true}end
Actor.activeSpells=function()return {}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local defs=balance.pureBonuses.effects
local function delta(a,key,value)
 local id=assert(defs[key]).id;a.values[id]=(a.values[id] or 0)+value
end
local function resources(a)
 for _,id in ipairs({'health','magicka','fatigue'})do
  local s=a.resources[id];s.base=100;s.modifier=10;s.current=id=='fatigue' and 110 or 70
 end
end
for _,kind in ipairs({Player,NPC,Creature})do
 local a,owner=fixture({id='generated:ordinary-apparel-wearer',kind='creature',creatureType='daedra'},kind)
 a.biped=kind==Creature
 resources(a);tick(owner)
 local baselineFeather=a.values.Feather or 0
 delta(a,'maxHealth',20);delta(a,'maxMagicka',30);delta(a,'maxFatigue',40)
 if kind~=Player then delta(a,'carryWeight',12)end
 tick(owner)
 near(a.resources.health.modifier,30);near(a.resources.health.current,90)
 near(a.resources.magicka.modifier,40);near(a.resources.magicka.current,100)
 near(a.resources.fatigue.modifier,50);near(a.resources.fatigue.current,150)
 if kind~=Player then near(a.values.Feather,baselineFeather+12)end
 for _=1,6 do tick(owner)end
 near(a.resources.health.current,90);near(a.resources.magicka.current,100)
 -- Spent health/magicka remain spent across current save/load; the owner ledger
 -- and engine native CE state restore together and never duplicate a bonus.
 a.resources.health.current=83;a.resources.magicka.current=91
 local saved=snapshot(owner.engineHandlers.onSave());owner=install(a,saved);tick(owner)
 near(a.resources.health.modifier,30);near(a.resources.health.current,83)
 near(a.resources.magicka.modifier,40);near(a.resources.magicka.current,91)
 if kind~=Player then
  near(a.values.Feather,baselineFeather+12)
  a.values.Feather=a.values.Feather+7;tick(owner)
  near(a.values.Feather,baselineFeather+19)
 end
 -- An unrelated native modifier survives the pure maximum modifier removal.
 a.resources.magicka.modifier=a.resources.magicka.modifier+9
 delta(a,'maxHealth',-20);delta(a,'maxMagicka',-30);delta(a,'maxFatigue',-40)
 if kind~=Player then delta(a,'carryWeight',-12)end
 tick(owner)
 near(a.resources.health.modifier,10);near(a.resources.health.current,63)
 near(a.resources.magicka.modifier,19);near(a.resources.magicka.current,61)
 near(a.resources.fatigue.modifier,10);near(a.resources.fatigue.current,110)
 if kind~=Player then near(a.values.Feather,baselineFeather+7)end
 saved=snapshot(owner.engineHandlers.onSave());owner=install(a,saved);tick(owner)
 near(a.resources.magicka.modifier,19);near(a.resources.magicka.current,61)
end
-- Biped Fatigue gets only the explicit bonus to native natural regeneration.
-- No NPC percentage baseline or derived Endurance bonus is assigned to it.
do
 local a,owner=fixture({id='biped-fatigue',kind='creature',creatureType='daedra'},Creature)
 a.biped=true;local s=a.resources.fatigue;s.base=100;s.modifier=0;s.current=50
 local interval=1
 local natural=2.5+.02*50
 local function engineTick()
  s.current=s.current+natural*interval
  owner.engineHandlers.onUpdate(interval)
 end
 engineTick();near(s.current,53.5)
 delta(a,'fatigueRegeneration',50);engineTick();near(s.current,58.75)
 local saved=snapshot(owner.engineHandlers.onSave());owner=install(a,saved)
 engineTick();near(s.current,64)
 delta(a,'fatigueRegeneration',-50);engineTick();near(s.current,67.5)
 delta(a,'fatigueRegenerationPenalty',50);engineTick();near(s.current,69.25)
 delta(a,'fatigueRegenerationPenalty',-50);engineTick();near(s.current,72.75)
end
-- The same native aggregate on a nonbiped remains outside these humanoid-only
-- resource/carry owners. Existing Creature defense caps remain separate.
do
 local a,owner=fixture({id='ordinary-beast',kind='creature',creatureType='creature'},Creature)
 resources(a)
 for key,value in pairs({maxHealth=20,maxMagicka=30,maxFatigue=40,carryWeight=12,fatigueRegeneration=50})do delta(a,key,value)end
 tick(owner)
 for _,id in ipairs({'health','magicka','fatigue'})do near(a.resources[id].modifier,10)end
 near(a.resources.health.current,70);near(a.resources.magicka.current,70)
 near(a.resources.fatigue.current,110);near(a.values.Feather or 0,0)
 local saved=snapshot(owner.engineHandlers.onSave());owner=install(a,saved);tick(owner)
 near(a.resources.magicka.modifier,10)
end
report('PASS: complete resource owner with real pure CE reads; Player/NPC/biped max pools and current-load/foreign-source/removal, NPC/biped additive native carry, biped native-only Fatigue bonus/penalty, unchanged unbuffed/nonbiped resources')
]=]))
assert(xpcall(run,debug.traceback))
-- Reuse the complete Mobility Load/native-stat fixture, then install the real
-- pure reader in each fresh movement owner to exercise positive equip changes.
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local movementRun=assert(loadstring(read('tools/test_mobility_magic.lua')..'\n'..[=[
Creature.record=function(a)return {isBiped=a.biped==true}end
Actor.activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=(a.effects or {})[id] or 0}end}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
local actualPure=require('scripts.Requiem.pure_bonuses')
local movementId=b.pureBonuses.effects.movementSpeed.id
local swimId=b.pureBonuses.effects.swimSpeed.id
for _,kind in ipairs({'npc',Creature})do
 target.type=kind;target.biped=kind==Creature;target.effects={}
 target.controls.movement=1;target.controls.sideMovement=0;target.controls.run=true
 speed.base=100;speed.damage=0;speed.modifier=0;swimming=false
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 local baseline=speed.modified
 if kind==Creature then near(baseline,100)end
 target.effects[movementId]=20
 owner.engineHandlers.onUpdate(.25);near(speed.modified,baseline*1.2)
 for _=1,5 do owner.engineHandlers.onUpdate(.25)end
 near(speed.modified,baseline*1.2)
 local saved=owner.engineHandlers.onSave();owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad(saved);owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(.25)
 near(speed.modified,baseline*1.2)
 target.effects[movementId]=nil;owner.engineHandlers.onUpdate(.25)
 near(speed.modified,baseline)
 owner.engineHandlers.onInactive();near(speed.damage,0);near(speed.modifier,0)
end
-- A nonbiped keeps its prior native speed even if handed the same pure record.
target.type=Creature;target.biped=false;target.effects={[movementId]=20}
speed.base=100;speed.damage=0;speed.modifier=0
local nonbiped=dofile('scripts/Requiem/movement.lua')
nonbiped.engineHandlers.onActive();nonbiped.engineHandlers.onUpdate(1)
near(speed.modified,100);target.effects={};nonbiped.engineHandlers.onUpdate(.25);near(speed.modified,100)
nonbiped.engineHandlers.onInactive();near(speed.damage,0);near(speed.modifier,0)
report('PASS: complete NPC/biped movement owners react within existing quarter-second tick to crafted positive CE equip/removal, current save/load and no drift; nonbiped native baseline and controls unchanged')
]=]))
assert(xpcall(movementRun,debug.traceback))
