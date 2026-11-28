local balance=require('scripts.Requiem.balance_config')
local cfg=balance.combat.meleeDamage
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local Weapon={TYPE={}}
for i,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','AxeOneHand','AxeTwoHand','BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','MarksmanBow','MarksmanCrossbow'}) do Weapon.TYPE[name]=i end
local stats={material='daedric'}
local equipmentStats={getWeaponStats=function()return stats end}
local runtime={detectWeaponMaterial=function()return stats.material,cfg.materialMultipliers[stats.damageMaterial or stats.material] or .9,stats.material end}
runtime.getRangedClass=function()return stats.rangedClass or 'heavy'end
local source=read('scripts/Requiem/combat.lua')
local map=assert(source:match('(local MELEE_DAMAGE_PROFILES = %b{})'))
local body=assert(source:match('(equipmentRuntime.getTargetWeaponMax = function.-)\nequipmentRuntime.getTargetWeaponMinRatio'))
local env=setmetatable({Weapon=Weapon,balance=balance,equipmentRuntime=runtime,equipmentStats=equipmentStats},{__index=_G})
local fn=assert(loadstring(map..'\n'..body..'\nreturn MELEE_DAMAGE_PROFILES'));setfenv(fn,env);local profiles=fn()
local expected={24,42,96,48,102,54,114}
local kinds={'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','AxeOneHand','AxeTwoHand','BluntOneHand','BluntTwoClose'}
local function resolve(kind)return runtime.getTargetWeaponMax({type=Weapon.TYPE[kind]},profiles[Weapon.TYPE[kind]])end
stats={material='iron',bladeProfile='dagger1H'};assert(resolve(kinds[1])==24)
stats={material='iron'};assert(resolve(kinds[1])==42,'unclassified short blade follows sword')
for i=2,#kinds do assert(resolve(kinds[i])==expected[i],kinds[i]..' iron') end
local top={72,90,144,96,150,102,162}
for i,kind in ipairs(kinds)do stats={material='daedric',bladeProfile=i==1 and 'dagger1H' or nil};assert(resolve(kind)==top[i],kind..' daedric')end
for _,mat in ipairs({'iron','steel','dwemer','orcish','glass','ebony','daedric','silver','stalhrim'}) do
 for _,p in ipairs({'shortsword1H','wakizashi1H','shortBlade1H'})do stats={material=mat,bladeProfile=p};assert(resolve(kinds[1])==cfg.maxByProfileMaterial.straightSword1H[mat])end
end
stats={material='iron',damageMaterial='daedric',bladeProfile='dagger1H'};assert(resolve(kinds[1])==72)
stats.damage=123;assert(resolve(kinds[1])==123,'record override wins')
stats={material='chitin',bladeProfile='dagger1H'};assert(resolve(kinds[1])==24,'unmatched material fallback')
stats={material='steel',bladeProfile='tanto1H'};assert(resolve(kinds[1])==28)
stats={material='daedric',bladeProfile='bogus'};assert(resolve('BluntTwoClose')==162,'invalid profile uses type fallback')
local unique=read('scripts/Requiem/equipment_weapon_unique_balance.lua')
local uf=assert(loadstring(assert(unique:match('(local function basePhysicalDamage.-)\nlocal candidates'))..'\nreturn basePhysicalDamage'))
setfenv(uf,setmetatable({Weapon=Weapon,meleeCfg=cfg,damageMult=cfg.materialMultipliers,rangedCfg={},rangedClassFor=function()return 'heavy'end},{__index=_G}))
local base=uf()
for profile,tiers in pairs(cfg.maxByProfileMaterial)do for material,damage in pairs(tiers)do assert(base({type=Weapon.TYPE.LongBladeOneHand},profile,material,{})==damage)end end
assert(base({type=Weapon.TYPE.LongBladeOneHand},'dagger1H','chitin',{})==24)
assert(base({type=Weapon.TYPE.LongBladeOneHand},'arrow','steel',{})==nil)
stats={material='steel',rangedClass='heavy'}
local bow={type=Weapon.TYPE.MarksmanBow};assert(runtime.getTargetWeaponMax(bow,{maxBase=1})==balance.combat.rangedDamage.launcherMaxByClass.bow.heavy.steel,'ranged path retained')
print('PASS melee tiers: runtime type/explicit/fallback/override/UI resolver; short swords; unique bases; ranged exclusion')
