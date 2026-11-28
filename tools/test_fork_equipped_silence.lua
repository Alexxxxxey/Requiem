-- The Fork retains exact quest identity but imposes no native/owned Silence.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixture..'\n'..[=[
local fork=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.fork)
assert(fork.recordId=='fork_horripilation_unique' and fork.trigger=='constant'
 and fork.cost==0 and fork.charge==0 and #fork.effects==0 and fork.passive==nil)
local types=require('openmw.types')
Actor.EQUIPMENT_SLOT.CarriedLeft=2
Actor.getEquipment=function(a,slot)if slot~=nil then return a.equipment[slot]end;return a.equipment end
types.Weapon={objectIsInstance=function(item)return item.weapon==true end,
 record=function(item)return {id=item.recordId,enchant=fork.enchantmentId}end}
local weapon={recordId=fork.recordId,weapon=true,data={enchantmentCharge=0,condition=37},
 isValid=function()return true end}
for _,kind in ipairs({Player,NPC,Creature})do for _,mr in ipairs({0,100})do
 local a,runtime=fixture({kind='creature',id='fork-test',creatureType='creature'},kind)
 local casting=dofile('scripts/Requiem/casting_status_rules.lua')
 local get=a.effects.getEffect
 a.effects.getEffect=function(self,id)return get(self,id=='silence' and 'Silence' or id)end
 a.values.ResistMagicka=mr
 for _,foreign in ipairs({0,3,0})do
  a.values.Silence=foreign
  for _,slot in ipairs({1,2})do
   a.equipment={};a.equipment[slot]=weapon
   tick(runtime)
   near(a.values.Silence,foreign)
   near(runtime.engineHandlers.onSave().applied.equippedWeaponSilence,0)
   assert(casting.blocksSpell(a)==(foreign>0),'Fork changed an independent Silence gate')
   local saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved)
   for _=1,8 do tick(runtime)end
   near(a.values.Silence,foreign)
   a.equipment={};tick(runtime);near(a.values.Silence,foreign)
  end
 end
 near(a.resources.magicka.current,100)
 assert(weapon.data.enchantmentCharge==0 and weapon.data.condition==37)
end end
report('PASS Fork: Player/NPC/Creature equip, current save/load and removal add no Silence; independent Silence remains authoritative')
]=]))
assert(xpcall(run,debug.traceback))
