-- Run from repository root with LuaJIT. Mocked tests, not an in-game test.
local files={'ranked_duration','mage_armor_duration','conjuration_duration','content','casting_controller_player','perk_framework_integration','magic_window_extender_integration','balance_config'}
for _,name in ipairs(files) do assert(loadfile('scripts/Requiem/'..name..'.lua')) end
local balance=require('scripts.Requiem.balance_config')
local armor=require('scripts.Requiem.mage_armor_duration')
local yes=function(id) return id ~= 'requiem.alteration.stability' end
local no=function() return false end
for i,expected in ipairs({120,240,60}) do
 local id='requiem_alt_mage_armor_'..i
 assert(armor.preview(id,100,yes).normalDuration==expected)
 assert(armor.preview(id,100,no).normalDuration==({60,60,10})[i])
 assert(armor.preview(id,500,yes).normalDuration==expected)
 assert(armor.preview(id,-1,yes).normalDuration==({60,60,10})[i])
 assert(armor.isArmorSpell(id) and armor.isArmorSpell(armor.markerId(id,100)))
end
assert(not armor.isArmorSpell('requiem_alt_mage_armor_3_wrong'))
assert(armor.preview('requiem_alt_mage_armor_1',100,function(id) return id=='requiem.alteration.master' end).normalDuration==60)
assert(armor.preview('requiem_alt_mage_armor_2',50,yes).normalDuration==150)
assert(armor.preview('requiem_alt_mage_armor_1',25.9,yes).normalDuration==75)
-- Execute the actual LOAD registration function with mocked content records.
local f=assert(io.open('scripts/Requiem/content.lua'));local src=f:read('*a');f:close()
local chunk=src:match('(local function alterationSpellBalance.-)\nlocal function registerConjurationStatusSpells')
local content={RANGE={Self=0},magicEffects={records={}},spells={TYPE={Spell=0},records={}}}
for _,def in pairs(balance.pureBonuses.effects) do content.magicEffects.records[def.id]={} end
local env=setmetatable({balance=balance,content=content,pureEffects=balance.pureBonuses.effects,mageArmorDuration=armor,LPreferred=function(x)return x end},{__index=_G})
local loader=assert(loadstring(chunk..'\nreturn registerCuratedAlterationSpell'));setfenv(loader,env);local register=loader()
for _,meta in ipairs(require('scripts.Requiem.spell_catalog').forSchool('alteration',true)) do
 if meta.tags and meta.tags.mageArmor then
 assert(register(meta))
 for skill=0,100 do
  local rec=assert(content.spells.records[armor.markerId(meta.id,skill)])
  local stable=armor.preview(meta.id,skill,function()return true end)
  for _,mode in ipairs({'normal','empowered'})do
   local stableRec=assert(content.spells.records[mode=='normal' and stable.recordId or stable.empoweredRecordId])
   for j,e in ipairs(stableRec.effects)do
    assert(e.duration==(mode=='normal' and stable.normalDuration or stable.empoweredDuration))
    assert(e.magnitudeMin==rec.effects[j].magnitudeMin)
   end
  end
  local preview=armor.preview(meta.id,skill,yes)
  assert(rec.effects[1].duration==preview.normalDuration)
  local boosted=assert(content.spells.records[preview.empoweredRecordId])
  assert(boosted.effects[1].duration==preview.empoweredDuration)
  assert(preview.empoweredDuration==preview.normalDuration*2)
  assert(armor.isArmorSpell(preview.empoweredRecordId))
  for i,effect in ipairs(boosted.effects) do
   assert(effect.duration==preview.empoweredDuration)
   assert(effect.magnitudeMin==rec.effects[i].magnitudeMin)
  end
  if meta.id=='requiem_alt_mage_armor_3' then assert(rec.effects[2].duration==rec.effects[1].duration and rec.effects[2].magnitudeMin==50) end
 end
end
end
print('PASS: syntax, perk gates, rank isolation, clamping/rounding, LOAD records and matching III effect durations')

local onlyEmpowered=function(id) return id=='requiem.alteration.empowered_casting' end
local noMastery=armor.preview('requiem_alt_mage_armor_3',100,onlyEmpowered)
assert(noMastery.normalDuration==10 and noMastery.empoweredDuration==20 and noMastery.empoweredAvailable)
assert(content.spells.records[noMastery.empoweredRecordId].effects[1].duration==20)
assert(not armor.preview('requiem_alt_mage_armor_3',100,no).empoweredAvailable)
print('PASS: 1212 normal/empowered/Stability records, empowerment gate, no-mastery empowerment, unchanged magnitudes, same AR/DR lifetime')
local cf=assert(io.open('scripts/Requiem/casting_controller_player.lua')); local controller=cf:read('*a');cf:close()
local releaseSource=controller:match('(local function executeProfiledRelease.-)\n    if executor == \'bound%-weapon%-direct\' then')
assert(releaseSource)
local removed,applied,charged,commits
local active=setmetatable({{id='requiem_alt_mage_armor_1',activeSpellId='legacy'},{id=armor.markerId('requiem_alt_mage_armor_3',100,true),activeSpellId='boosted'},{id='other_spell',activeSpellId='other'}},{__index={remove=function(_,id)removed[id]=true end,add=function(_,options)applied=options end}})
local releaseEnv=setmetatable({profiles={releaseExecutor=function()return 'self-buff-direct'end},number=function(x,default)return tonumber(x) or default end,
 Actor={activeSpells=function()return active end},self={},I={},mageArmorDuration=armor,
 mageArmorDurationPreview=function(id)return armor.preview(id,100,yes)end,
 commitDirectMagicCost=function(id,mult)charged={id,mult};return true end,
 commitReservedMagicCost=function()commits=commits+1;return true end,
 playPreparedReleaseSound=function()end,setCastMode=function()end,cfg={},requiemDebugEnabled=function()return false end
},{__index=_G})
-- The extracted current release path also consults the shared spell-status
-- owner. This fixture models an unsilenced ordinary caster.
package.loaded['openmw.types']={Actor={activeEffects=function()return {
 getEffect=function()return {magnitude=0}end}end}}
package.loaded['openmw.interfaces']={}
local rel=assert(loadstring(releaseSource..'\nreturn false\nend\nreturn executeProfiledRelease'));setfenv(rel,releaseEnv);rel=rel()
for i=1,3 do
 local id='requiem_alt_mage_armor_'..i
 local profile=balance.magicCasting.spells[id]
 for _,empowered in ipairs({false,true}) do
  removed={};charged=nil;commits=0
  assert(rel(id,profile,'test',empowered,profile.empowered))
  local preview=armor.preview(id,100,yes)
  assert(applied.id==(empowered and preview.empoweredRecordId or preview.recordId))
  assert(charged[1]==id and charged[2]==(empowered and 1.5 or 1))
  assert(removed.legacy and removed.boosted and not removed.other)
  assert(#applied.effects==(i==3 and 2 or 1))
  charged=nil
  assert(rel(id,profile,'test',empowered,profile.empowered,'reserved'))
  assert(charged==nil and commits==1)
 end
end
print('PASS: actual release selects normal/empowered record, replaces legacy/boosted armor only, charges original spell x1/x1.5, no double charge on reservation')
