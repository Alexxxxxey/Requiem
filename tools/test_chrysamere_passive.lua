-- Complete actor-local defense owner, native-shaped equipped item/effect APIs,
-- and actual LOAD content. No native gameplay or frame-time claim.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixture..'\n'..[=[
local profile=assert(balance.staffTest.chrysamere)
assert(profile.passiveFireResistance==25 and profile.healingPerSecond==5 and profile.durationSeconds==nil)
assert(profile.kind=='channel' and profile.channelProvider=='chrysamere'
 and profile.channelInterface=='RequiemReflectChannel' and profile.targetSelf==true and profile.prefetchPayment==true)
assert(profile.chargeCost==3 and profile.chargePerSecond==30 and profile.tickSeconds==.1
 and profile.maxCharge==1500 and profile.ward.maxPower==100)
local types=require('openmw.types')
Actor.EQUIPMENT_SLOT.CarriedLeft=2
Actor.getEquipment=function(a,slot)
 if slot~=nil then return a.equipment[slot]end
 return a.equipment
end
local records={}
types.Weapon={objectIsInstance=function(item)return item.weapon==true end,
 record=function(item)return records[item.recordId]end}
local function item(id,enchant)
 records[id]={id=id,enchant=enchant or profile.enchantmentId}
 return {id='item:'..id,recordId=id,weapon=true,isValid=function()return true end}
end
local original=item(profile.recordId)
local ordinary=item('ordinary_steel_claymore','ordinary_fire_en')
local foreign=item('foreign_chrysamere')
local museum=item(profile.recordId..'_x')
local wrong=item('wrong_ench_chrysamere','chrysamere_en')
-- Cold ordinary actor/weapon paths must not load poison/temper provenance.
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
package.preload['scripts.Requiem.smithing_upgrade_cache']=function()error('ordinary weapon imported artifact origins')end
local cold,coldOwner=fixture({kind='creature',id='nix-hound',creatureType='creature'})
cold.equipment[1]=ordinary;tick(coldOwner);near(cold.values.ResistFire,30)
assert(package.loaded['scripts.Requiem.smithing_upgrade_cache']==nil)
package.preload['scripts.Requiem.smithing_upgrade_cache']=nil

local copies=0
local origins={['generated:chrys_poison']='Generated:chrys_temper'}
local variants={['Generated:chrys_temper']={originalRecordId=profile.recordId,multiplier=1.2}}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
 RequiemSmithingUpgradeCache={entries={},variants=variants}}
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name],name)
 return {getCopy=function(_,key)copies=copies+1;return snapshot(section[key])end}
end}
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
local poisoned=item('Generated:chrys_poison')
local tempered=item('Generated:chrys_temper')

for _,kind in ipairs({Player,NPC,Creature})do
 local a,runtime=fixture({kind='creature',id='nix-hound',creatureType='creature'},kind)
 tick(runtime);local baseline=a.values.ResistFire
 a.equipment[1]=original;tick(runtime);near(a.values.ResistFire,baseline+25)
 local saved=snapshot(runtime.engineHandlers.onSave())
 near(saved.applied.chrysamereFireResistance,25)
 local count=changed(a,'ResistFire')
 for _=1,8 do tick(runtime)end
 assert(changed(a,'ResistFire')==count,'steady equip stacked another25 resistance')
 runtime=install(a,saved);tick(runtime)
 near(a.values.ResistFire,baseline+25)
 assert(changed(a,'ResistFire')==count,'current-save load added the passive twice')
 records[profile.recordId].enchant='chrysamere_en';tick(runtime)
 near(a.values.ResistFire,baseline)
 records[profile.recordId].enchant=profile.enchantmentId;tick(runtime)
 near(a.values.ResistFire,baseline+25)
 -- Shield/stowed/inventory-only copies never confer the held-weapon passive.
 a.equipment[1]=nil;a.equipment[2]=original;tick(runtime);near(a.values.ResistFire,baseline)
 a.equipment[2]=nil;tick(runtime);near(a.values.ResistFire,baseline)
 for _,weapon in ipairs({foreign,museum,wrong,ordinary})do
  a.equipment[1]=weapon;tick(runtime);near(a.values.ResistFire,baseline)
 end
 -- Registered temper and poison chains retain identity and the exact ENCH.
 for _,weapon in ipairs({tempered,poisoned})do
  a.equipment[1]=weapon;tick(runtime);near(a.values.ResistFire,baseline+25)
  local before=copies
  for _=1,8 do tick(runtime)end
  assert(copies==before,'unchanged generated equipment copied whole origin maps every defense tick')
 end
 -- Foreign resistance and weakness stay native sources. The common cap owns
 -- overcap correction, including expiry/removal with a saved offset present.
 a.values.ResistFire=a.values.ResistFire+70;tick(runtime);near(a.values.ResistFire,90)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(a.values.ResistFire,90)
 a.values.WeaknessToFire=20;tick(runtime);near(a.values.ResistFire-20,90)
 a.values.WeaknessToFire=0;a.equipment[1]=nil;tick(runtime)
 near(a.values.ResistFire,math.min(90,baseline+70))
 a.values.ResistFire=a.values.ResistFire-70;tick(runtime);near(a.values.ResistFire,baseline)
 near(runtime.engineHandlers.onSave().applied.chrysamereFireResistance,0)
 assert(a.values.Reflect==0,'artifact granted native Reflect')
end

-- Magebane extends this same equipped resistance owner; its contact pool is
-- independent, including a fully depleted weapon. No ability or second timer.
local magebane=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.magebane)
assert(magebane.passive.effectId=='resistmagicka' and magebane.passive.magnitude==15)
local mage=item(magebane.recordId,magebane.enchantmentId)
mage.data={enchantmentCharge=0}
local mageForeign=item('foreign-magebane',magebane.enchantmentId)
local mageMuseum=item(magebane.recordId..'_x',magebane.enchantmentId)
local mageWrong=item('wrong-magebane','magickguard_en')
origins['generated:magebane_poison']='Generated:magebane_temper'
variants['Generated:magebane_temper']={originalRecordId=magebane.recordId,multiplier=1.2}
local mageTempered=item('Generated:magebane_temper',magebane.enchantmentId)
local magePoisoned=item('Generated:magebane_poison',magebane.enchantmentId)
for _,kind in ipairs({Player,NPC,Creature})do
 local a,runtime=fixture({kind='creature',id='nix-hound',creatureType='creature'},kind)
 tick(runtime);local baseline=a.values.ResistMagicka or 0
 a.equipment[1]=mage;tick(runtime);near(a.values.ResistMagicka,baseline+15)
 local saved=snapshot(runtime.engineHandlers.onSave())
 near(saved.applied.equippedWeaponMagicResistance,15)
 local count=changed(a,'ResistMagicka')
 for _=1,8 do tick(runtime)end
 assert(changed(a,'ResistMagicka')==count,'Magebane stacked its passive on later ticks')
 runtime=install(a,saved);tick(runtime);near(a.values.ResistMagicka,baseline+15)
 assert(changed(a,'ResistMagicka')==count,'Magebane current load added resistance twice')
 records[magebane.recordId].enchant='magickguard_en';tick(runtime)
 near(a.values.ResistMagicka,baseline)
 records[magebane.recordId].enchant=magebane.enchantmentId;tick(runtime)
 near(a.values.ResistMagicka,baseline+15)
 a.equipment[1]=nil;a.equipment[2]=mage;tick(runtime);near(a.values.ResistMagicka,baseline)
 for _,weapon in ipairs({mageForeign,mageMuseum,mageWrong,ordinary})do
  a.equipment[1]=weapon;tick(runtime);near(a.values.ResistMagicka,baseline)
 end
 for _,weapon in ipairs({mageTempered,magePoisoned})do
  a.equipment[1]=weapon;tick(runtime);near(a.values.ResistMagicka,baseline+15)
  local before=copies
  for _=1,8 do tick(runtime)end
  assert(copies==before,'steady Magebane copied provenance every tick')
  records[weapon.recordId].enchant='magickguard_en';tick(runtime)
  near(a.values.ResistMagicka,baseline)
  records[weapon.recordId].enchant=magebane.enchantmentId;tick(runtime)
 end
 a.values.ResistMagicka=a.values.ResistMagicka+95;tick(runtime)
 near(a.values.ResistMagicka,90)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(a.values.ResistMagicka,90)
 a.equipment[1]=nil;tick(runtime);near(a.values.ResistMagicka,90)
 a.values.ResistMagicka=a.values.ResistMagicka-95;tick(runtime)
 near(a.values.ResistMagicka,baseline)
 near(runtime.engineHandlers.onSave().applied.equippedWeaponMagicResistance,0)
 assert(mage.data.enchantmentCharge==0 and a.values.Reflect==0,
  'equipped resistance charged the weapon or granted native Reflect')
end

-- Symmachus carries real native ConstantEffect MR. Native equipment lifetime
-- changes the aggregate; the shared owner must cap/bridge that source without
-- also registering a second Lua equipped-weapon passive.
local symmachus=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.symmachus)
assert(symmachus.trigger=='constant' and symmachus.cost==0 and symmachus.charge==0
 and symmachus.passive==nil,'native MR must not also enter the Magebane passive ledger')
local mr,hasSpeed
for _,effect in ipairs(symmachus.effects)do
 assert(effect.duration==0 and effect.id~='reflect')
 if effect.id=='resistmagicka' then mr=effect.magnitude
 elseif effect.id=='requiem_fortify_attack_speed' then hasSpeed=effect.magnitude
 else error('unexpected Symmachus constant effect: '..effect.id)end
end
assert(#symmachus.effects==2 and mr==10 and hasSpeed==15)
local sym=item(symmachus.recordId,symmachus.enchantmentId)
local symTempered=item('Generated:symmachus_temper',symmachus.enchantmentId)
local symPoisoned=item('Generated:symmachus_poison',symmachus.enchantmentId)
origins['generated:symmachus_poison']='Generated:symmachus_temper'
variants['Generated:symmachus_temper']={originalRecordId=symmachus.recordId,multiplier=1.2}
for _,weapon in ipairs({sym,symTempered,symPoisoned})do weapon.data={enchantmentCharge=0,condition=37}end
for _,kind in ipairs({Player,NPC,Creature})do
 local a,runtime=fixture({kind='creature',id='nix-hound',creatureType='creature'},kind)
 local events={};a.sendEvent=function(_,name)events[#events+1]=name end
 tick(runtime)
 local baseline=a.values.ResistMagicka or 0
 local elements={ResistFire=a.values.ResistFire or 0,ResistFrost=a.values.ResistFrost or 0,
  ResistShock=a.values.ResistShock or 0}
 local function bridge(extra)
  for effect,value in pairs(elements)do
   local expected=math.min(90,value+extra)
   near(a.values[effect] or 0,expected)
  end
 end
 local nativeEquipped=false
 local function nativeEquip(weapon)
  -- Native CE aggregate/equipment are restored by the engine on load. The
  -- fixture applies only real equip/unequip deltas, outside Requiem's ledger.
  if nativeEquipped then a.values.ResistMagicka=(a.values.ResistMagicka or 0)-mr end
  a.equipment[1]=weapon;nativeEquipped=weapon~=nil
  if nativeEquipped then a.values.ResistMagicka=(a.values.ResistMagicka or 0)+mr end
 end
 nativeEquip(sym);tick(runtime)
 near(a.values.ResistMagicka,baseline+mr);bridge(mr)
 local saved=snapshot(runtime.engineHandlers.onSave())
 near(saved.applied.equippedWeaponMagicResistance,0)
 local count=changed(a,'ResistMagicka')
 for _=1,8 do tick(runtime)end
 assert(changed(a,'ResistMagicka')==count,'native Symmachus MR accumulated another equipped bonus')
 runtime=install(a,saved);tick(runtime)
 near(a.values.ResistMagicka,baseline+mr);bridge(mr)
 assert(changed(a,'ResistMagicka')==count,'current load duplicated native CE MR')
 -- Engine copies keep the same CE. Existing provenance requires no additional
 -- resistance ownership or per-tick origin-map reads for a native source.
 local before=copies
 for _,weapon in ipairs({symTempered,symPoisoned})do
  nativeEquip(weapon);tick(runtime)
  near(a.values.ResistMagicka,baseline+mr);bridge(mr)
  near(runtime.engineHandlers.onSave().applied.equippedWeaponMagicResistance,0)
 end
 assert(copies==before,'native CE started a parallel provenance/passive lookup')
 nativeEquip(nil);tick(runtime);near(a.values.ResistMagicka,baseline);bridge(0)
 nativeEquip(sym);tick(runtime)
 -- Foreign native MR, Weakness and the saved cap offset retain independent
 -- lifetimes even while the native equipment source disappears.
 a.values.ResistMagicka=a.values.ResistMagicka+95;tick(runtime)
 near(a.values.ResistMagicka,90);bridge(mr+95)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(a.values.ResistMagicka,90);bridge(mr+95)
 near(runtime.engineHandlers.onSave().applied.equippedWeaponMagicResistance,0)
 a.values.WeaknessToMagicka=20;tick(runtime)
 near(a.values.ResistMagicka-20,math.min(90,baseline+mr+95-20));bridge(mr+95)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime)
 near(a.values.ResistMagicka-20,math.min(90,baseline+mr+95-20))
 nativeEquip(nil);tick(runtime)
 near(a.values.ResistMagicka-20,math.min(90,baseline+95-20));bridge(95)
 a.values.ResistMagicka=a.values.ResistMagicka-95;tick(runtime)
 near(a.values.ResistMagicka-20,baseline-20);bridge(0)
 a.values.WeaknessToMagicka=0;tick(runtime)
 near(a.values.ResistMagicka,baseline);bridge(0)
 near(runtime.engineHandlers.onSave().applied.equippedWeaponMagicResistance,0)
 for _,weapon in ipairs({sym,symTempered,symPoisoned})do
  assert(weapon.data.enchantmentCharge==0 and weapon.data.condition==37)
 end
 assert(a.values.Reflect==0 and #events==0,'native CE defense acquired Reflect, charge use or XP events')
end

-- The actual LOAD owner creates only the inert channel selector. There is no
-- timed source spell, native regeneration tail or native Reflect payload.
local core=require('openmw.core')
core.l10n=function()return function(key)return key end end
local entries,writes={},0
local nativeRestore={id='restorehealth',native=true}
local effects=setmetatable({restorehealth=nativeRestore},{__index=function(t,id)
 local value={id=id};rawset(t,id,value);return value
end})
local content={magicEffects={records=effects},enchantments={TYPE={CastOnUse=1},
 records=setmetatable({},{__index=entries,__newindex=function(_,id,value)
  if id==profile.enchantmentId then writes=writes+1 end;entries[id]=value
 end})},spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
package.loaded['openmw.content']=content
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
local enchant=assert(entries[profile.enchantmentId]);local selector=effects[profile.markerEffectId]
assert(writes==1 and enchant.type==1 and enchant.cost==3 and enchant.charge==1500 and not enchant.isAutocalc)
assert(#enchant.effects==1 and enchant.effects[1].id==profile.markerEffectId
 and enchant.effects[1].range==0 and enchant.effects[1].duration==0)
assert(selector.onSelf and not selector.onTarget and not selector.harmful
 and not selector.hasDuration and not selector.hasMagnitude)
assert(content.spells.records[profile.spellId]==nil,'held channel acquired a timed native source spell')
assert(rawget(effects,'requiem_chrysamere_ward_power')==nil,'retired timed native marker was still registered')
assert(enchant.effects[1].id~='reflect' and enchant.effects[1].id~='restorehealth')
assert(effects.restorehealth==nativeRestore and nativeRestore.native and not nativeRestore.template)
report('PASS Chrysamere: full PLAYER/NPC/CREATURE defense owner, exact held private ENCH/origin, passive25 once/save/unequip/cap+foreign source expiry, poison/temper retained without repeated provenance copies; actual inert Self channel LOAD1500/3per.1s, no timed spell/native Reflect/heal; native gameplay UNTESTED')
report('PASS Symmachus: native CE MR10 enters common aggregate once, cap90/current saves/foreign+Weakness expiry/unequip for Player/NPC/Creature; shared elemental bridge retained, no duplicate Lua passive/provenance ledger, charge use or XP')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));assert(xpcall(run,debug.traceback))
