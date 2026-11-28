-- Actual Combat AP/material/display functions and canonical metadata/config.
-- Native object/stat APIs are mocked; no masters, temporary exports or game needed.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function slice(source,first,last)
 local a=assert(source:find(first,1,true),first)
 local b=assert(source:find(last,a+#first,true),last)
 return source:sub(a,b-1)
end
local source=read('scripts/Requiem/combat.lua')
local sections={RequiemSmithingUpgradeCache={entries={},variants={}},
 RequiemWeaponPoisonCache={origins={},items={},coats={}},RequiemEnchantingOrigins={origins={}},
 RequiemBoundWeaponRecords={},RequiemDaedraEquipmentOrigins={origins={}}}
package.loaded['openmw.storage']={globalSection=function(name)
 local data=assert(sections[name],name)
 return {get=function(_,key)return data[key]end,getCopy=function(_,key)return data[key]end}
end}
local Weapon,Armor,Actor,Player,Creature={TYPE={}},{TYPE={}},{EQUIPMENT_SLOT={CarriedRight=1,Ammunition=3}},{},{}
for i,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
 'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
 'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do Weapon.TYPE[name]=i-1 end
for i,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
 'LGauntlet','RGauntlet','Shield','LBracer','RBracer'})do Armor.TYPE[name]=i-1 end
local W=Weapon.TYPE
local records={}
local function record(id,kind)
 local r={id=id,name=id,type=kind,weight=2,value=100,health=200,speed=1,reach=1,
  chopMinDamage=1,chopMaxDamage=10,slashMinDamage=0,slashMaxDamage=1,
  thrustMinDamage=0,thrustMaxDamage=1,enchant='',model='meshes/test.nif'}
 records[id:lower()]=r;return r
end
local strictRecordShape=false
Weapon.record=function(value)
 if strictRecordShape and type(value)=='table'and value.type~=Weapon then
  error('Weapon.record accepts a record ID or GameObject, not a WeaponRecord view')
 end
 local id=type(value)=='string'and value or value and(value.recordId or value.id)
 return id and records[id:lower()]
end
Weapon.records=records
Weapon.objectIsInstance=function(o)return type(o)=='table'and o.type==Weapon end
Armor.record=function()return nil end
Armor.objectIsInstance=function()return false end
local function item(r)return {id=r.id..':instance',recordId=r.id,type=Weapon,count=3,isValid=function()return true end}end
local steel=record('steel throwing knife',W.MarksmanThrown)
local dwemer=record('centurion_projectile_dart',W.MarksmanThrown)
local shock=record('centurion_projectile_dart_shock',W.MarksmanThrown)
local daedric=record('daedric dart',W.MarksmanThrown)
local unknown=record('unlisted_future_throwing_knife',W.MarksmanThrown)
local specialDarts={}
for _,id in ipairs({'spring dart','fine spring dart','black dart','fine black dart'})do
 specialDarts[#specialDarts+1]=record(id,W.MarksmanThrown)
end
local namedCopy=record('unlisted_black_dart_copy',W.MarksmanThrown)
namedCopy.name=specialDarts[3].name;namedCopy.model=specialDarts[3].model
local bow=record('steel longbow',W.MarksmanBow)
local crossbow=record('steel crossbow',W.MarksmanCrossbow)
local arrow=record('steel arrow',W.Arrow)
local bolt=record('steel bolt',W.Bolt)
local main=item(record('daedric battle axe',W.AxeTwoHand))
local player={id='player',type=Player,skill=20,agility=30,equipment={[1]=main}}
local npc={id='npc',skill=100,agility=999,equipment={}}
Actor.objectIsInstance=function(o)return o==player or o==npc end
Actor.getEquipment=function(o,slot)return o.equipment[slot]end
Creature.objectIsInstance=function()return false end
local I={Combat={ATTACK_SOURCE_TYPES={Ranged='ranged',Melee='melee',Magic='magic'},
 ATTACK_TYPES={Chop=0,Slash=1,Thrust=2}}}
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor,Actor=Actor,Player=Player,Creature=Creature}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
 magic={enchantments={records={}}}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local balance=require('scripts.Requiem.balance_config')
local stats=require('scripts.Requiem.equipment_stats')
local env=setmetatable({Weapon=Weapon,Actor=Actor,Player=Player,Creature=Creature,I=I,self=player,
 balance=balance,equipmentStats=stats,equipmentRuntime={},marksmanActorSnapshots={},
 ARMOR_PENETRATION_ENABLED=true,MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,
 NORMAL_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.normalMeleeMultiplier,
 POWER_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.powerMeleeMultiplier,
 UNKNOWN_WEAPON_PENETRATION=0,UNARMED_PENETRATION=0,CREATURE_UNARMED_PENETRATION=.1,
 rescuedAttacks={},glancingAttacks={},damageInfoByAttack={},
 getWeaponSkillValue=function(o)return o.skill end,getAgility=function(o)return o.agility end,
 getSourceTypeName=function(v)return v end,getAttackTypeName=function(v)return v end,
 clamp=function(v,a,b)return math.max(a,math.min(b,v))end,
 getMeleeTooltipDamageRange=function()return nil end,
 getMeleeExplicitArmorPenetrationPercent=function()return 0,0,0 end,
 getGenericMeleeArmorPenetrationPercent=function()return 0 end,
 getExpertise=function(o)return 1,o.skill,o.agility end,
 getRangedAttributeDamageData=function()return 1,0,'Agility',30 end,
 require=function(name)
  if name=='scripts.Requiem.explicit_skill_effects'then return {attackDamageMultiplier=function()return 1 end}end
  return require(name)
 end}, {__index=_G})
local function compile(code,result)
 local f=assert(loadstring(code..'\nreturn '..result));setfenv(f,env);return f()
end
local ammo=compile(slice(source,'local ammoBalance = {','-- v0.67 explicit-source melee AP profiles.'),
 '{balance=ammoBalance,factors=RANGED_LAUNCHER_PEN_FACTOR}')
env.ammoBalance=ammo.balance;env.RANGED_LAUNCHER_PEN_FACTOR=ammo.factors
env.WEAPON_PROFILES=compile(slice(source,'local WEAPON_PROFILES = {}',
 '-- v0.56: all tunable melee damage numbers'),'WEAPON_PROFILES')
env.RANGED_DAMAGE_PROFILES=compile(assert(source:match('(local RANGED_DAMAGE_PROFILES = %b{})')),'RANGED_DAMAGE_PROFILES')
compile(slice(source,'equipmentRuntime.detectWeaponMaterial = function','local function getAmmoRecord'),
 'equipmentRuntime')
env.getAmmoRecord=compile(slice(source,'local function getAmmoRecord','local function interpolateChopDamage'),'getAmmoRecord')
env.resolveRangedWeaponRecord=compile(slice(source,'local function tryGetWeaponRecordById','local function logThrownProbe'),
 'resolveRangedWeaponRecord')
env.getMarksmanActorSnapshot=compile(slice(source,'local function marksmanActorKey','-- OpenMW 0.51 armor-rating slot weights.'),
 'getMarksmanActorSnapshot')
env.getRangedExpertise=compile(slice(source,'local function getRangedExpertise','local getWeaponConditionMultiplier'),
 'getRangedExpertise')
env.getRangedPenetrationData=compile(slice(source,'local function getRangedPenetrationData','local function getNominalPenetration'),
 'getRangedPenetrationData')
env.getBoundDisruptionPercent=compile(slice(source,'getBoundDisruptionPercent = function','local function getMeleeArmorPenetrationMode'),
 'getBoundDisruptionPercent')
env.buildPenetrationInfo=compile(slice(source,'local function getChargeFactor','local function logFailedMeleeAttack_UNUSED'),
 'buildPenetrationInfo')
local tooltips=compile(slice(source,'local function getAmmoTooltipAP','local function getRequiemWeaponDisplayStats'),
 '{ammo=getAmmoTooltipAP,ranged=getRangedTooltipAP}')
env.getAmmoTooltipAP=tooltips.ammo;env.getRangedTooltipAP=tooltips.ranged
env.resolveWeaponRecordForDisplay=compile(slice(source,'local function resolveWeaponRecordForDisplay',
 'local function normalizeBaseArmor'),'resolveWeaponRecordForDisplay')
local damageDisplay=compile(slice(source,'local function getAmmoTooltipDamageRange','local function getCurrentRequiemMeleeAttackDamageValues'),
 '{ammo=getAmmoTooltipDamageRange,equipped=getEquippedAmmoRecordForTooltip,current=getCurrentRequiemWeaponDamageRange}')
env.getAmmoTooltipDamageRange=damageDisplay.ammo;env.getEquippedAmmoRecordForTooltip=damageDisplay.equipped
env.getCurrentRequiemWeaponDamageRange=damageDisplay.current
env.getRequiemWeaponDisplayStats=compile(slice(source,'local function getRequiemWeaponDisplayStats','local function tooltipPrefix'),
 'getRequiemWeaponDisplayStats')
env.interface={}
local summary=compile(slice(source,'interface.getRequiemArmorPenetrationSummary = function',
 'interface.getRequiemDefenseDisplayStats ='),'interface.getRequiemArmorPenetrationSummary')

-- Actor progression is resolved by the existing real flag owner, not copied here.
local actorSource=read('scripts/Requiem/marksman_perk_effects.lua')
env.number=function(v,f)return tonumber(v)or f or 0 end
local resolveFlags=compile(slice(actorSource,'local function thrownStaggerMultiplier','local function status()'),'resolveFromFlags')
local currentStatus
I.RequiemMarksmanActor={getStatus=function()return currentStatus end}
local function progression(flags)
 currentStatus=resolveFlags(flags,player.skill,'fixture-player')
 env.marksmanActorSnapshots[npc.id]=resolveFlags(flags,npc.skill,'fixture-npc')
end
local function attack(r,charge,actor,native)
 return {attacker=actor or player,sourceType=I.Combat.ATTACK_SOURCE_TYPES.Ranged,
  type=I.Combat.ATTACK_TYPES.Chop,ammo=r.id,weapon=native and item(r)or nil,strength=charge or 0,
  successful=true,damage={health=40}}
end
local function range(value,expected)assert(value);near(value.min,expected);near(value.max,expected)end
local matrix={
 {flags={},mult=0,steel=0,dwemer=0,daedric=0},
 {flags={rangedCombatTraining=true},mult=1,steel=.16,dwemer=.22,daedric=.40},
 {flags={rangedCombatTraining=true,piercingShot=true},mult=1.5,steel=.24,dwemer=.33,daedric=.60},
 {flags={rangedCombatTraining=true,piercingShot=true,penetratingShot=true},mult=2,steel=.32,dwemer=.44,daedric=.80},
}
for _,row in ipairs(matrix)do
 progression(row.flags)
 for _,actor in ipairs({player,npc})do
  near(env.getRangedExpertise(actor,W.MarksmanThrown),row.mult)
  for _,case in ipairs({{steel,row.steel},{dwemer,row.dwemer},{shock,row.dwemer},{daedric,row.daedric}})do
   local r,expected=case[1],case[2]
   for _,native in ipairs({false,true})do for _,charge in ipairs({0,.5,1})do
    local info=env.buildPenetrationInfo(attack(r,charge,actor,native))
    near(info.finalPen,expected);near(info.chargeFactor,1);near(info.expertise,row.mult)
    assert(info.ammoId==r.id and info.weaponId==r.id,'thrown AP used current right weapon')
   end end
   local native=attack(r,.5,actor,true);native.ammo=nil
   local nativeInfo=env.buildPenetrationInfo(native)
   near(nativeInfo.finalPen,expected)
   assert(nativeInfo.ammoId==r.id and nativeInfo.weaponId==r.id,'live native thrown source was lost without ammo ID')
   local ap,mode=env.getRangedTooltipAP(r,arrow,item(r));assert(mode=='Thrown');range(ap,expected)
   for _,value in ipairs({r,r.id,item(r)})do
    local display=assert(env.getRequiemWeaponDisplayStats(value,player))
    assert(display.mode=='thrown');range(display.armorPenetration,expected)
   end
  end
 end
end
progression({rangedCombatTraining=true})
for _,case in ipairs({{steel,'steel',.16,24},{dwemer,'dwemer',.22,26.4},
 {shock,'dwemer',.22,26.4},{daedric,'daedric',.40,38.4},{unknown,'basic',.10,21.6}})do
 local r,material,expected,damage=unpack(case)
 local resolved=assert(stats.getWeaponStats(r));assert(resolved.material==material)
 local _,_,base=env.equipmentRuntime.detectAmmoMaterial(r);near(base,expected)
 local data=env.getRangedPenetrationData(attack(r,0),r);near(data.ammoPen,expected)
 local display=assert(env.getRequiemWeaponDisplayStats(r.id));range(display.armorPenetration,expected)
 near(display.minDamage,damage);near(display.maxDamage,damage)
end
assert(select(2,stats.materialKey(unknown))==false,'unknown source gained a made-up material')
currentStatus=nil;env.marksmanActorSnapshots={}
near(env.buildPenetrationInfo(attack(daedric,1)).finalPen,0)
near(env.buildPenetrationInfo(attack(daedric,1,npc)).finalPen,0)
progression({rangedCombatTraining=true,penetratingShot=true})
local capped=attack(daedric,1)
env.damageInfoByAttack[capped]={sneakAttack={eligible=true,armorPenetrationPercent=5}}
local cappedInfo=env.buildPenetrationInfo(capped);near(cappedInfo.finalPen,.80);assert(cappedInfo.penetrationCapped)

-- Reconstructed contacts retain their existing quality factor, without changing
-- material, actor perks or thrown's charge-independent base.
local rescuedFactor=tonumber(assert(source:match('local RANGED_RESCUED_PENETRATION_FACTOR = ([%d.]+)')))
local glancedFactor=tonumber(assert(source:match('local RANGED_GLANCING_PENETRATION_FACTOR = ([%d.]+)')))
local rescued,glanced=attack(steel,0),attack(steel,.5)
env.rescuedAttacks[rescued]={penetrationQualityFactor=rescuedFactor}
env.glancingAttacks[glanced]={penetrationQualityFactor=glancedFactor}
local ri,gi=env.buildPenetrationInfo(rescued),env.buildPenetrationInfo(glanced)
near(ri.finalPen,.24);near(gi.finalPen,.16);assert(ri.rescued and gi.glancing)

-- The four exact Tribunal IDs supply nominal material-like AP, then use the
-- ordinary ownership/quality/cap path. Native WeaponRecord views cannot be
-- passed straight back into Weapon.record: exercise that real API shape too.
local selectedOverride
I.RequiemOffhandThrowTest={getSelected=function()return selectedOverride end}
for _,strict in ipairs({false,true})do
 strictRecordShape=strict
 for _,r in ipairs(specialDarts)do
  near(ammo.balance.thrownPenetrationOverride(r),1)
  for _,value in ipairs({r,r.id,item(r)})do
   near(select(3,env.equipmentRuntime.detectAmmoMaterial(value)),1)
  end
  for _,row in ipairs(matrix)do
   progression(row.flags)
   local expected=math.min(row.mult,.8)
   for _,a in ipairs({player,npc})do
    for _,native in ipairs({false,true})do for _,charge in ipairs({0,.5,1})do
     local hit=attack(r,charge,a,native)
     local info=env.buildPenetrationInfo(hit)
     near(info.nominalPen,1);near(info.finalPen,expected);near(info.expertise,row.mult)
     near(info.chargeFactor,1);assert(info.intrinsicPenetration==nil)
     assert(info.ammoId==r.id and info.weaponId==r.id)
     if native then
      hit.ammo=nil
      near(env.buildPenetrationInfo(hit).finalPen,expected)
     end
    end end
   end
   local missing=attack(r,1);missing.ammo=nil
   near(env.buildPenetrationInfo(missing).finalPen,0)
   range(env.getRangedTooltipAP(r,arrow,item(r)),expected)
   for _,value in ipairs({r,r.id,item(r)})do
    local display=assert(env.getRequiemWeaponDisplayStats(value))
    assert(display.mode=='thrown');range(display.armorPenetration,expected)
   end
   selectedOverride=item(r);player.equipment[1]=main
   range(summary().ranged.thrown,expected)
   selectedOverride=nil;player.equipment[1]=item(r)
   range(summary().ranged.thrown,expected)
   npc.equipment[1]=item(r);range(summary(npc).ranged.thrown,expected)
   for _,quality in ipairs({rescuedFactor,glancedFactor})do
    local hit=attack(r,0)
    env.rescuedAttacks[hit]={penetrationQualityFactor=quality}
    local info=env.buildPenetrationInfo(hit)
    near(info.finalPen,math.min(row.mult*quality,.8))
   end
  end
  -- Exact ID and real native type are mandatory; names/models confer no AP.
  for _,kind in ipairs({W.MarksmanBow,W.MarksmanCrossbow,W.Arrow,W.Bolt,W.AxeTwoHand})do
   assert(ammo.balance.thrownPenetrationOverride({id=r.id,type=kind})==nil)
  end
 end
 progression({rangedCombatTraining=true})
 assert(ammo.balance.thrownPenetrationOverride(namedCopy)==nil)
 near(select(3,env.equipmentRuntime.detectAmmoMaterial(namedCopy)),.10)
 near(env.buildPenetrationInfo(attack(namedCopy,1)).finalPen,.10)
end
strictRecordShape=false;selectedOverride=nil;player.equipment[1]=main;npc.equipment[1]=nil

-- Arrow partial-draw AP and crossbow bolt AP remain separate unchanged paths.
progression({rangedCombatTraining=true})
for _,charge in ipairs({0,.5,1})do
 local bowAttack={attacker=player,sourceType='ranged',weapon=item(bow),ammo=arrow.id,strength=charge}
 local crossbowAttack={attacker=player,sourceType='ranged',weapon=item(crossbow),ammo=bolt.id,strength=charge}
 near(env.buildPenetrationInfo(bowAttack).finalPen,({[0]=.08,[.5]=.12,[1]=.16})[charge])
 near(env.buildPenetrationInfo(crossbowAttack).finalPen,.22)
end
range(env.getRangedTooltipAP(bow,arrow,item(bow)),.16)
range(env.getRangedTooltipAP(crossbow,bolt,item(crossbow)),.22)

-- The character sheet uses the same virtual source, never the melee right hand
-- or an unrelated native Arrow. NPC summaries never borrow the player's choice.
local selected,selectionReads=nil,0
I.RequiemOffhandThrowTest={getSelected=function()selectionReads=selectionReads+1;return selected end}
player.equipment[3]=item(arrow)
local sheet=summary();range(sheet.ranged.thrown,.10);assert(sheet.ranged.thrown.reference=='neutral')
selected=item(dwemer)
sheet=summary();range(sheet.ranged.thrown,.22);assert(sheet.ranged.thrown.reference=='equipped')
near(sheet.ranged.bow.max,.16)
selected=item(daedric);range(summary().ranged.thrown,.40)
selected=nil;player.equipment[1]=item(steel)
sheet=summary();range(sheet.ranged.thrown,.16);assert(sheet.ranged.thrown.reference=='equipped')
local before=selectionReads;npc.equipment[1]=item(dwemer)
range(summary(npc).ranged.thrown,.22);assert(selectionReads==before)
player.equipment[1]=main
I.RequiemOffhandThrowTest.getSelected=function()error('unavailable selection')end
range(summary().ranged.thrown,.10)
env.ARMOR_PENETRATION_ENABLED=false
near(env.buildPenetrationInfo(attack(daedric,1)).finalPen,0)
for _,r in ipairs(specialDarts)do
 near(env.buildPenetrationInfo(attack(r,1)).finalPen,0)
 assert(env.getRangedTooltipAP(r)==nil and env.getRequiemWeaponDisplayStats(r.id).armorPenetration==nil)
end
assert(env.getRangedTooltipAP(daedric)==nil)
assert(env.getRequiemWeaponDisplayStats(steel.id).armorPenetration==nil)
sheet=summary();assert(sheet.enabled==false and next(sheet.ranged)==nil)
report('PASS thrown material AP: actual metadata/actor/Combat/display/summary; four exact nominal100 darts use perk0/80/80/80 and quality under common cap; strict native record shape, G/native/no-ammo/charge, ID/type guards, ordinary material/bow/bolt and disabled isolation')
