-- Actual common self-buff and summon release owner with engine services mocked.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local staffs=require('scripts.Requiem.staff_profiles')
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'));local source=f:read('*a');f:close()
local body=assert(source:match('(local function executeProfiledRelease%b().-)\nlocal function requestScrollRelease'))
local entries,adds,applied,summons={},{},{},{}
local active=setmetatable(entries,{__index={add=function(_,data)adds[#adds+1]=data end,
 remove=function(_,id)for k,entry in pairs(entries)do if entry.activeSpellId==id then entries[k]=nil end end end}})
local actor={}
local I={RequiemRestorationHealing={canRelease=function()return true end,applied=function(id,emp,src)
 assert(not emp and src==nil);applied[#applied+1]=id;return true end},
 RequiemConjuration={canDirectCast=function()return true end,castDirect=function(id,context)
 assert(not context.empowered and context.castSource==nil and context.source=='staff')
 summons[#summons+1]={id=id,context=context};return true end},
 RequiemSpellNoise={emitCast=function()end},SkillProgression={skillUsed=function()error('staff school XP')end}}
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()error('staff should bypass spell silence')end}
local env=setmetatable({I=I,Actor={activeSpells=function()return active end},self=actor,balance=balance,
 profiles=profiles,number=function(v,d)return tonumber(v) or d end,hasPerk=function()return false end,
 mageArmorDurationPreview=function()end,cfg={},requiemDebugEnabled=function()return false end,
 commitDirectMagicCost=function()error('staff Magicka payment')end,
 commitReservedMagicCost=function()error('staff Magicka reservation')end,
 playPreparedReleaseSound=function()end,setCastMode=function()end,
 resolveSummonPlacement=function()return {spawnX=1,spawnY=2,spawnZ=3,spawnRange=100}end,
},{__index=_G})
local chunk=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(chunk,env);local release=chunk()
-- The item-bound route has its own actual input/payment/lifecycle fixture.
for _,staff in ipairs(staffs.all()) do if staff.kind=='spell' and not staff.boundMarkerSpellId then
 assert(release(staff.spellId,profiles.get(staff.spellId),'staff',false,nil,nil,nil,staff),staff.key)
 if profiles.get(staff.spellId).releaseExecutor=='conjuration-direct' then
  local summoned=summons[#summons]
  assert(summoned.id==staff.spellId and summoned.context.spawnX==1)
  assert(summoned.context.durationMultiplier==(staff.durationMultiplier or 1))
 end
end end
-- Includes the Staff of the Flesh Channeler's Bonewalker.
assert(#summons==6 and #adds==2 and #applied==1)
assert(applied[1]=='requiem_rest_healing_aura_2')
local light=profiles.get('requiem_alt_light')
assert(adds[2].id==light.directSpellVariants.normal)
assert(adds[1].id=='requiem_rest_healing_aura_2' and adds[1].ignoreReflect)
print('PASS: Llotis native aura marker plus healing owner, Light variant, six summon sources/aim/duration including Scourge; no staff Magicka/XP')
