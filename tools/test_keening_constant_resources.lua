-- Real pure-effect reader plus the complete existing actor resource owner.
-- Native CE equip/unequip aggregate changes are the only simulated boundary.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixture..'\n'..[=[
local profile=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.keening)
assert(profile.recordId=='keening' and profile.sourceEnchantmentId=='keening_en'
 and profile.enchantmentId=='requiem_unique_keening_en' and profile.trigger=='constant')
assert(profile.charge==0 and profile.cost==0 and profile.passive==nil)
local maxId=balance.pureBonuses.effects.maxMagicka.id
local speedId=balance.pureBonuses.effects.attackSpeed.id
local magicka,speed
for _,effect in ipairs(profile.effects)do
 assert(effect.duration==0 and effect.id~='reflect')
 if effect.id==maxId then magicka=effect.magnitude
 elseif effect.id==speedId then speed=effect.magnitude
 else error('unexpected Keening native CE effect: '..effect.id)end
end
assert(#profile.effects==2 and magicka==50 and speed==20)
-- Replace the reusable fixture's neutral pure stub before installing any
-- actor owner. Resource values below therefore use real live aggregate reads.
package.loaded['scripts.Requiem.pure_bonuses']=nil
Actor.activeSpells=function()return {}end
Actor.getEquipment=function(a,slot)
 if slot~=nil then return a.equipment[slot]end
 return a.equipment
end
local pure=require('scripts.Requiem.pure_bonuses')
local types=require('openmw.types')
local record={id=profile.recordId,enchant=profile.enchantmentId}
types.Weapon={objectIsInstance=function(item)return item.weapon==true end,
 record=function(item)return item.recordId==profile.recordId and record or nil end}
types.Armor={objectIsInstance=function()return false end}
local weapon={id='keening-instance',recordId=profile.recordId,weapon=true,
 data={enchantmentCharge=0,condition=37},isValid=function()return true end}
local function nativeDelta(a,key,delta)a.values[key]=(a.values[key] or 0)+delta end
for _,kind in ipairs({Player,NPC})do
 local a,runtime=fixture({kind='creature',id='ordinary-resource-actor',creatureType='creature'},kind)
 local stat=a.resources.magicka
 stat.base=100;stat.modifier=20;stat.current=80
 local events={};a.sendEvent=function(_,name)events[#events+1]=name end
 tick(runtime)
 near(stat.base,100);near(stat.modifier,20);near(stat.current,80)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,0)
 local equipped=false
 local function nativeEquip(value)
  if equipped then nativeDelta(a,maxId,-magicka);nativeDelta(a,speedId,-speed)end
  equipped=value;a.equipment[1]=value and weapon or nil
  if equipped then nativeDelta(a,maxId,magicka);nativeDelta(a,speedId,speed)end
 end
 nativeEquip(true);tick(runtime)
 near(pure.get(a,'maxMagicka').maxMagicka,50)
 near(pure.get(a,'attackSpeedPercent').attackSpeedPercent,20)
 near(stat.base,100);near(stat.modifier,70);near(stat.current,130)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,50)
 for _=1,8 do tick(runtime)end
 near(stat.modifier,70);near(stat.current,130)
 -- The engine owns resource fields and native CE. The current save restores
 -- only Requiem's existing +50 ledger, so a spent pool is never refilled.
 stat.current=stat.current-17
 local saved=snapshot(runtime.engineHandlers.onSave())
 runtime=install(a,saved)
 near(stat.current,113);tick(runtime)
 near(stat.base,100);near(stat.modifier,70);near(stat.current,113)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,50)
 -- A native modifier and a separate pure maximum source remain independent
 -- of the weapon source and retain both their current and maximum deltas.
 stat.modifier=stat.modifier+13;stat.current=stat.current+13;tick(runtime)
 near(stat.modifier,83);near(stat.current,126)
 nativeDelta(a,maxId,25);nativeDelta(a,speedId,7);tick(runtime)
 near(pure.get(a,'maxMagicka').maxMagicka,75)
 near(pure.get(a,'attackSpeedPercent').attackSpeedPercent,27)
 near(stat.modifier,108);near(stat.current,151)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(stat.modifier,108);near(stat.current,151)
 nativeEquip(false);tick(runtime)
 near(pure.get(a,'maxMagicka').maxMagicka,25)
 near(pure.get(a,'attackSpeedPercent').attackSpeedPercent,7)
 near(stat.base,100);near(stat.modifier,58);near(stat.current,101)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,25)
 stat.modifier=stat.modifier-13;stat.current=stat.current-13;tick(runtime)
 near(stat.modifier,45);near(stat.current,88)
 nativeDelta(a,maxId,-25);nativeDelta(a,speedId,-7);tick(runtime)
 near(stat.modifier,20);near(stat.current,63)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,0)
 -- External base changes survive; current is clipped to the actual maximum,
 -- and losing the weapon bonus cannot drive a depleted pool below zero.
 nativeEquip(true);tick(runtime);near(stat.current,113)
 stat.base=140;tick(runtime)
 near(stat.base,140);near(stat.modifier,70);near(stat.current,113)
 stat.current=999;tick(runtime);near(stat.current,210)
 nativeEquip(false);tick(runtime)
 near(stat.base,140);near(stat.modifier,20);near(stat.current,160)
 nativeEquip(true);tick(runtime);near(stat.current,210)
 stat.current=3;nativeEquip(false);tick(runtime)
 near(stat.modifier,20);near(stat.current,0)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(stat.base,140);near(stat.modifier,20);near(stat.current,0)
 near(pure.get(a,'maxMagicka').maxMagicka,0)
 near(pure.get(a,'attackSpeedPercent').attackSpeedPercent,0)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,0)
 assert(weapon.data.enchantmentCharge==0 and weapon.data.condition==37)
 assert(a.values.Reflect==0 and #events==0,'native CE acquired charge use, Reflect or spell XP')
end
-- Creature's existing owner is defense-cap-only. The pure reader still sees
-- native CE, but this test must not silently add humanoid resource ownership.
do
 local a,runtime=fixture({kind='creature',id='ordinary-resource-creature',creatureType='creature'},Creature)
 local stat=a.resources.magicka
 stat.base=100;stat.modifier=7;stat.current=80
 a.equipment[1]=weapon;nativeDelta(a,maxId,magicka);nativeDelta(a,speedId,speed);tick(runtime)
 near(pure.get(a,'maxMagicka').maxMagicka,50)
 near(pure.get(a,'attackSpeedPercent').attackSpeedPercent,20)
 near(stat.base,100);near(stat.modifier,7);near(stat.current,80)
 local saved=snapshot(runtime.engineHandlers.onSave())
 near(saved.ownedResourceModifier.magicka,0)
 runtime=install(a,saved);tick(runtime)
 near(stat.modifier,7);near(stat.current,80)
 a.equipment[1]=nil;nativeDelta(a,maxId,-magicka);nativeDelta(a,speedId,-speed);tick(runtime)
 near(stat.modifier,7);near(stat.current,80)
 near(runtime.engineHandlers.onSave().ownedResourceModifier.magicka,0)
 assert(a.values.Reflect==0 and weapon.data.enchantmentCharge==0)
end
report('PASS Keening: actual native constant profile/source ENCH, real pure Attack Speed20/maximum Magicka50; complete Player/NPC resource owner once/equip/save/load/unequip, spent pool/base/foreign sources/current cap, no second owner or charge/Reflect/XP')
]=]))
assert(xpcall(run,debug.traceback))
