-- Actual shared cost quote and authoritative mode classifier, mocked engine.
local report=print
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function extract(p,a,b)return assert(read(p):match('(local function '..a..'%b().-)\nlocal function '..b))end
local function compile(s,name,env)local fn=assert(loadstring(s..'\nreturn '..name));setfenv(fn,setmetatable(env,{__index=_G}));return fn()end
local function number(v,d)return tonumber(v)or d end
local stat={current=10}
local profile={weapon=true,weight=8,skill=40,skillId='onehanded'}
local racial,alcohol,armor,perk,weight=1,1,1,1,1
local env={number=number,attackProfile=profile,makeAttackProfile=function()return profile end,
 getFatigue=function()return stat end,nativeKnockout={isActive=function()return false end},
 cfg={powerBaseCost=6,powerWeaponWeightCost=.25},
 perkWeaponWeightFatigueMultiplier=function()return weight end,powerSkillMultiplier=function()return 1 end,
 perkAttackStaminaMultiplier=function()return perk end,armorPowerAttackPenaltyMultiplier=function()return armor end,
 racialStaminaCostMultiplier=function()return racial end,intoxicationStaminaCostMultiplier=function()return alcohol end}
local source=extract('scripts/Requiem/combat_stamina.lua','calculateDiscreteMeleeCost','finishAttack')
local quote=compile(source,'canAffordPowerAttack',env)
local ok,cost=quote();assert(ok and cost==8 and stat.current==10)
stat.current=8;assert(quote())
stat.current=7.999;assert(not quote())
stat.current=0;assert(not quote())
-- Every payment multiplier, including weight-only perk and armor training.
weight=.5;perk=.5;armor=2;racial=.75;alcohol=1.5
stat.current=7.875;ok,cost=quote();assert(ok and cost==7.875)
stat.current=7.874;assert(not quote())
profile.ranged=true;assert(not quote());profile.ranged=false
env.nativeKnockout.isActive=function()return true end;assert(not quote())
env.nativeKnockout.isActive=function()return false end
-- No tracked profile yet: same-frame quote uses equipped profile.
env.attackProfile=nil;stat.current=100;assert(quote())
local modeEnv={number=number,thresholdSeconds=function()return .35 end,Actor={isSwimming=function()return false end},
 attackSerial=1,forcedReleaseModeSerial=-1,I={RequiemAttackStamina={canAffordPowerAttack=quote}}}
local classify=compile(extract('scripts/Requiem/attack_tempo.lua','classifyElapsed','movementLockEnabled'),'classifyElapsed',modeEnv)
assert(classify(.1)=='NORMAL' and modeEnv.powerStaminaAdmitted==nil)
stat.current=0;assert(classify(.35)=='NORMAL')
stat.current=100;assert(classify(.4)=='NORMAL') -- cannot regain admission mid-attack
modeEnv.powerStaminaAdmitted=nil;assert(classify(.35)=='POWER')
stat.current=0;assert(classify(.4)=='POWER') -- paid cost cannot downgrade admitted attack
modeEnv.forcedReleaseModeSerial=1;modeEnv.forcedReleaseMode='NORMAL'
assert(classify(.5)=='NORMAL') -- Sprint permission gate still authoritative
modeEnv.forcedReleaseModeSerial=-1;modeEnv.powerStaminaAdmitted=nil;modeEnv.I={}
assert(classify(.5)=='NORMAL') -- missing cost provider fails closed
report('Power full-stamina quote, exact boundary, modifiers and latched mode: OK')
