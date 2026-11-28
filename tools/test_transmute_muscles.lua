-- Mocked OpenMW boundaries plus actual resource/carry/H2H functions.
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' != '..tostring(b))end
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={magic={spells={records={}},effects={records={}}}}
local balance=require('scripts.Requiem.balance_config')
local buffs=require('scripts.Requiem.timed_self_buff')
local id='requiem_alt_transmute_muscles'
local cfg=buffs.config(id)
local effects=buffs.effects(id,0)
assert(#effects==12)
for _,stable in ipairs({false,true})do for _,emp in ipairs({false,true})do
 local p=buffs.preview(id,emp,function()return stable end)
 assert(p.duration==(stable and 90 or 60))
 for i,key in ipairs(cfg.effectKeys)do
  local e=effects[p.offset+i]
  assert(e.id==buffs.effectId(id,key) and e.duration==p.duration)
  assert(e.magnitudeMin==cfg[emp and 'empowered' or 'normal'][key])
 end
end end
local actor={}
local active={}
local methods={}
local applications=0
function methods:add(options)
 assert(options.stackable==false)
 -- Model OpenMW's merging disjoint indices: old sources must be removed first.
 assert(next(self)==nil,'old source still active: alternate indices would merge')
 applications=applications+1
 local row={id=id,activeSpellId='active',effects={}}
 for _,index in ipairs(options.effects)do
  local e=effects[index+1]
  row.effects[#row.effects+1]={id=e.id,magnitudeThisFrame=e.magnitudeMin,maxMagnitude=e.magnitudeMin,durationLeft=e.duration}
 end
 self[1]=row
end
function methods:remove(key)assert(key=='active');self[1]=nil end
setmetatable(active,{__index=methods})
local types={Actor={activeSpells=function()return active end,objectIsInstance=function()return true end,
 activeEffects=function()return {getEffect=function(_,key)
  local value=0
  for _,row in pairs(active)do for _,e in ipairs(row.effects)do if e.id==key then value=value+e.magnitudeThisFrame end end end
  return {magnitude=value}
 end}end}}
types.Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}}
package.loaded['openmw.types']=types
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local pure=require('scripts.Requiem.pure_bonuses')
local stat={base=100,modifier=0,current=80}
local env=setmetatable({Actor={stats={dynamic={health=function()return stat end}}},self=actor,
 ownedResourceModifier={},EPSILON=.000001,number=function(v,f)return tonumber(v)or f end},{__index=_G})
local source=read('scripts/Requiem/attribute_effects.lua')
local chunk=assert(source:match('(local function applyMaximumResourceBonus%b().-)\nlocal function applyPureMaximumResources'))
local fn=assert(loadstring(chunk..'\nreturn applyMaximumResourceBonus'));setfenv(fn,env);local health=fn()
local function sync()local b=pure.get(actor);health('health',b.maxHealth);return b end
local function cast(emp,stable)local ok,result=buffs.apply(actor,id,emp,function()return stable end);assert(ok);return sync(),result end
local b=cast(false,false);assert(stat.current==105 and stat.modifier==25 and b.carryWeight==30 and b.handToHandDamage==10)
cast(false,false);assert(stat.current==105)
b=cast(true,true);assert(stat.current==120 and stat.modifier==40 and b.carryWeight==50 and b.handToHandDamage==15)
local n=applications;local result;b,result=cast(false,false);assert(result=='ignored' and applications==n and stat.current==120)
cast(true,true);assert(stat.current==120)
active[1]=nil;sync();assert(stat.current==80 and stat.modifier==0)
for _,start in ipairs({100,80})do
 stat.current=start;cast(false,false);stat.current=stat.current-10
 active[1]=nil;sync();assert(stat.current==start-10)
 stat.current=start;cast(true,false);stat.current=math.min(140,stat.current+10)
 active[1]=nil;sync();assert(stat.current==math.min(100,start+10))
end
stat.current=80;cast(false,false);stat.current=3;active[1]=nil;sync();assert(stat.current==1)
stat.current=0;cast(false,false);assert(stat.current==0);active[1]=nil;sync();assert(stat.current==0)
-- Same actual carry/H2H resolver at low/high STR; only additive source changes.
local derived=require('scripts.Requiem.derived_attributes')
local strength=30
local carryChunk=assert(source:match('(local function applyCarryReplacement%b().-)\nlocal function '))
local carryEnv=setmetatable({self={type='player'},Player='player',derived=derived,
 number=env.number,core={getGMST=function()return 5 end},
 armorWeightModel={getInventoryTotals=function()return {totalCorrection=0}end},
 modifyEffectTo=function()end,EFFECT={Feather=1,Burden=2}},{__index=_G})
local loadCarry=assert(loadstring(carryChunk..'\nreturn applyCarryReplacement'));setfenv(loadCarry,carryEnv);local carry=loadCarry()
local combat=read('scripts/Requiem/combat.lua')
local hchunk=assert(combat:match('(local function getHandToHandFlatBonus%b().-)\nlocal function resolveArmorRecord'))
local hload=assert(loadstring(hchunk..'\nreturn getHandToHandFlatBonus'));setfenv(hload,setmetatable({getStrength=function()return strength end,derived=derived,pure=pure},{__index=_G}));local h2h=hload()
for _,str in ipairs({30,100})do
 strength=str;active[1]=nil;stat.current=80;sync()
 local baseCarry=carry(str,pure.get(actor));local baseH=h2h(actor)
 local weapon=derived.strengthMeleeMultiplier(str)
 for _,emp in ipairs({false,true})do
  local b=cast(emp,false)
  near(carry(str,b)-baseCarry,emp and 50 or 30)
  near(h2h(actor)-baseH,emp and 15 or 10)
  assert(b.meleeDamagePercent==0 and b.shortBladeDamagePercent==0)
  near(derived.strengthMeleeMultiplier(str),weapon)
  local inventory=baseCarry+20
  assert(inventory<carry(str,b))
 end
 active[1]=nil;sync();assert(baseCarry+20>carry(str,pure.get(actor)))
end
io.write('PASS: 12 payloads; 60/90 both modes; actual pure/resource/carry/H2H resolvers; STR30/100; recast matrix; full/injured/damage/heal/expiry/death safety; overencumbrance threshold; weapon bonuses unchanged\n')
-- Actual self-buff direct release: payment, noise and XP once; ignored weaker has no XP.
package.loaded['openmw.interfaces']={}
local controller=read('scripts/Requiem/casting_controller_player.lua')
local releaseSource=assert(controller:match('(local function executeProfiledRelease.-)\n    if executor == \'bound%-weapon%-direct\' then'))
local paid,noise,xp=0,0,0
local I={RequiemPerks={isActive=function()return true end},
 RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function(skill)assert(skill=='alteration');xp=xp+1 end}}
local profiles=require('scripts.Requiem.spell_cast_profiles')
local rEnv=setmetatable({profiles=profiles,number=env.number,Actor=types.Actor,self=actor,I=I,
 mageArmorDurationPreview=function()end,cfg={},
 commitDirectMagicCost=function(_,mult)paid=paid+mult;return true end,
 playPreparedReleaseSound=function()end,setCastMode=function()end},{__index=_G})
local release=assert(loadstring(releaseSource..'\nreturn false\nend\nreturn executeProfiledRelease'));setfenv(release,rEnv);release=release()
local profile=profiles.get(id)
active[1]=nil
assert(release(id,profile,'quick',false,profile.empowered));assert(paid==1 and noise==1 and xp==1)
assert(release(id,profile,'prepared',true,profile.empowered));assert(paid==2.5 and noise==2 and xp==2)
assert(release(id,profile,'quick',false,profile.empowered));assert(paid==3.5 and noise==3 and xp==2)
assert(profiles.quickCastEnabled(profile) and profile.animationProfile=='default' and profile.empowered.durationMultiplier==nil)
-- Explicit release-owned noise prevents the input-time duplicate.
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']=I
package.loaded['openmw.input']={ACTION={Use=1}}
package.loaded['openmw.core']={magic={spells={records={[id]={id=id,effects={}}}}}}
types.Actor.STANCE={Spell=1}
types.Actor.getStance=function()return 1 end
types.Actor.getSelectedSpell=function()return {id=id,effects={}}end
local noiseScript=dofile('scripts/Requiem/spell_noise_player.lua')
noiseScript.engineHandlers.onInputAction(1);assert(noiseScript.interface.getState().remaining==0)
io.write('PASS: actual direct release one payment/noise/XP, weaker recast no XP; release-owned noise; explicit buff animation and empowered magnitude policy\n')
local uiSrc=read('scripts/Requiem/magic_window_extender_integration.lua')
local uiChunk=assert(uiSrc:match('(local function makeTooltipModifier.-)\nlocal function customPercentEffectIds'))
for _,stable in ipairs({false,true})do
 local captured={}
 local uenv=setmetatable({breakdown=function()return {rank='apprentice',baseCost=40,finalCost=40}end,
 findNamedLayout=function(l)return l end,rankLabel=function(v)return v end,rounded=tostring,
 number=env.number,l10n=function(k,params)captured[k]=params or {};return k end,
 textLine=function(_,name,text)return {name=name,text=text}end,channelPreview=function()end,
 alterationPerks=require('scripts.Requiem.alteration_perks'),hasAlterationPerk=function()return stable end,
 spellCatalog=require('scripts.Requiem.spell_catalog'),summonDurationPreview=function()end,boundDurationPreview=function()end,mageArmorDurationPreview=function()end,
 knock={definition=function()end},intervalV=function()return {}end,
 insertBeforeEffects=function()end,removeNativeEffectsBlock=function(l)l.nativeRemoved=true end,
 ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(v)return v end},balance=balance},{__index=_G})
 local loadUI=assert(loadstring(uiChunk..'\nreturn makeTooltipModifier'));setfenv(loadUI,uenv)
 local layout={}
 loadUI()({Constants={Colors={}}})(id,layout)
 assert(layout.nativeRemoved)
 local v=assert(captured.TransmuteMusclesMechanics)
 assert(v.health==25 and v.carry==30 and v.h2h==10 and v.healthEmp==40 and v.carryEmp==50 and v.h2hEmp==15)
 assert(v.duration==(stable and 90 or 60))
end
io.write('PASS: actual MWE normal/empowered values, Stability60/90, native twelve-effect block hidden\n')
