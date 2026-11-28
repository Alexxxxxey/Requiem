-- Independent Morrowind-only source/type facts; shared actual consumers live in
-- the existing Demon Bow harness rather than a second copy of its controller.
local cfg=require('scripts.Requiem.balance_config').staffTest
local registry=require('scripts.Requiem.staff_profiles')
local cases={}
local function source(key,id,kind,group,nativeType,itemKind)
 local capacity,cost=300,20
 if itemKind=='tanto' then capacity,cost=150,10 end
 cases[#cases+1]={key,id,capacity,cost,'requiem_'..key..'_binding',
  'requiem_conj_bound_'..kind,group,nativeType,'requiem_bound_'..(itemKind or kind)}
end
source('demon_tanto','demon tanto','dagger','weapononehand',0,'tanto')
source('devil_tanto','devil tanto','dagger','weapononehand',0,'tanto')
source('devil_tanto_anareren','devil_tanto_tgamg','dagger','weapononehand',0,'tanto')
source('fiend_tanto','fiend tanto','dagger','weapononehand',0,'tanto')
source('demon_katana','demon katana','longsword','weapononehand',1,'katana')
source('devil_katana','devil katana','longsword','weapononehand',1,'katana')
source('fiend_katana','fiend katana','longsword','weapononehand',1,'katana')
source('demon_mace','demon mace','mace','weapononehand',3)
source('devil_spear','devil spear','spear','weapontwowide',6)
source('fiend_spear','fiend spear','spear','weapontwowide',6)
source('fiend_spear_cursed','fiend spear_dae_cursed','spear','weapontwowide',6)
source('fiend_battleaxe','fiend battle axe','battleaxe','weapontwohand',8)
assert(#cfg.boundWeaponItems==12)
local markers,enchantments={},{}
for _,case in ipairs(cases)do
 local profile=assert(registry.byRecord(case[2]),case[2])
 assert(profile.enchantmentId=='requiem_'..case[1]..'_en')
 if case[9]=='requiem_bound_tanto' or case[9]=='requiem_bound_katana' then
  assert(profile.boundItemId==case[9],'item shape override missing: '..case[2])
 end
 assert(profile.boundMarkerSpellId==case[5] and not markers[case[5]])
 assert(not enchantments[profile.enchantmentId])
 markers[case[5]]=true;enchantments[profile.enchantmentId]=true
end
for _,id in ipairs({'t_com_steel_mace_devil','t_com_steel_mace_fiend','t_com_steel_spear_demon',
 't_com_steel_battleaxe_demon','t_com_steel_battleaxe_devil','t_bre_uni_azramace',
 't_imp_ex_amulet_withheldblade','foreign_demon_tanto'})do
 assert(not registry.byRecord(id),'external/amulet/foreign source enrolled: '..id)
end
assert(loadfile('tools/test_demon_bow_casting.lua'))(cases)
