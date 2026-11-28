local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/perk_framework_integration.lua')
local req=assert(src:match('(local function ownedPerkRequirement%b().-)\nlocal function minimumBaseSkillRequirement'))
local block=assert(src:match('    %-%- Destruction base tree:.-\n(    do.-)    %-%- End Destruction base tree%.'))
local balance=require('scripts.Requiem.balance_config')
local registered,trees={},{}
local env=setmetatable({balance=balance,cfg=balance.perks,skillsSection='Skills',treeName=function(k)return k end,
 framework={registerConstellation=function(v)trees[#trees+1]=v end},
 minimumBaseSkillRequirement=function(s,v)assert(s=='destruction');return {skill=v}end,
 pointRequirement=function(id)return{id=id}end,
 registerTreePerk=function(_,p,t)registered[p.id]={perk=p,tree=t}end,
 normalizeState=function()end,stateData={funding={}},smithingCommon={byPerkId={}},
 setDestructionActive=function(k,v,id)envActive[k]=v end,
 number=function(v,f)return tonumber(v)or f end,l10n=function(k)return k end,descriptionWithPoints=function(s)return s end,
},{__index=_G})
envActive={}
local fn=assert(loadstring(req..'\n'..block));setfenv(fn,env);fn()
local keys={'novice','apprentice','adept','expert','master','empowered_casting'}
for i,key in ipairs(keys)do
 local id='requiem.destruction.'..key;local v=assert(registered[id]);local p=v.perk
 assert(p.requirements[1].skill==({0,25,50,75,100,25})[i])
 if i>1 then
  local parent='requiem.destruction.'..(i==6 and 'apprentice' or keys[i-1])
  assert(v.tree.parent==parent and p.requirements[2].graph.perkIds[1]==parent)
  env.stateData.funding={};assert(not p.requirements[2].check())
  env.stateData.funding[parent]=true;assert(p.requirements[2].check())
 end
 p.onAdd();assert(envActive[i==6 and 'empoweredCasting' or key]);p.onRemove();assert(not envActive[i==6 and 'empoweredCasting' or key])
 assert(trees[1].positions[id]);p.localizedName();p.localizedDescription()
end
-- Exercise actual shared mastery multiplier independently of engine fixtures.
local cost=read('scripts/Requiem/magic_cost_rules.lua')
local chunk=assert(cost:match('(local function masteryMultiplier%b().-)\nlocal function perkActive'))
local owned=false
local f=assert(loadstring(chunk..'\nreturn masteryMultiplier'))
setfenv(f,setmetatable({balance=balance,number=env.number,hasMastery=function(m)return owned and m.rank=='adept'end},{__index=_G}))
local multiplier=f();assert(multiplier({school='destruction',rank='adept'})==1)
owned=true;assert(multiplier({school='destruction',rank='adept'})==.45)
assert(multiplier({school='destruction',rank='novice'})==1)
local otherChunk=assert(cost:match([[(local function otherExplicitMultiplier%b().-)
local function roundFinal]]))
local activeMastery={['requiem.destruction.fire_mastery']=true}
local costEnv=setmetatable({balance=balance,
 spellCostReductionEffectPercent=function()return 0 end,
 intoxicationSpellCostMultiplier=function()return 1 end,
 summonBindingCostMultiplier=function()return 1 end,
 perkActive=function(id)return activeMastery[id]==true end}, {__index=_G})
local otherFn=assert(loadstring(otherChunk..'\nreturn otherExplicitMultiplier'))
setfenv(otherFn,costEnv);local other=otherFn()
assert(other({tags={element='fire'}})==.9)
assert(other({tags={element='frost'}})==1)
activeMastery['requiem.destruction.fire_mastery']=nil
assert(other({tags={element='fire'}})==1)
local attributes=read('scripts/Requiem/attribute_effects.lua')
local resistChunk=assert(attributes:match([[(local function applyDestructionResistanceSources%b().-)
local function effectMagnitude]]))
local sources={}
local resistEnv=setmetatable({balance=balance,I={RequiemActorPerks={isActive=function(id)
 return id=='requiem.destruction.fire_mastery' or id=='requiem.destruction.lightning_mastery'
end}},EFFECT={ResistFire='fire',ResistFrost='frost',ResistShock='shock'},
 modifyEffectTo=function(key,effect,value)sources[effect]=value end},{__index=_G})
local resistFn=assert(loadstring(resistChunk..'\nreturn applyDestructionResistanceSources'))
setfenv(resistFn,resistEnv);resistFn()()
assert(sources.fire==25 and sources.frost==0 and sources.shock==25)
local branches={
 {keys={'pyromancy','cremation','fire_mastery'}},
 {keys={'cryomancy','deep_freeze','frost_mastery'}},
 {keys={'electromancy','electrostatic_discharge','lightning_mastery'}},
}
for _,branch in ipairs(branches) do
 for tier,key in ipairs(branch.keys) do
  local id='requiem.destruction.'..key
  local p=assert(registered[id]).perk
  local parent='requiem.destruction.'..(tier==1 and 'apprentice' or branch.keys[tier-1])
  assert(p.requirements[1].skill==({25,50,100})[tier])
  assert(p.requirements[2].graph.perkIds[1]==parent)
  assert(registered[id].tree.parent==parent)
  -- Exactly one perk prerequisite: Apprentice, then the preceding element
  -- perk. Adept/Master Destruction must not be hidden extra requirements.
  assert(#p.requirements==3, tostring(#p.requirements))
  assert(p.requirements[3].id==id, tostring(p.requirements[3].id))
  env.stateData.funding={};assert(not p.requirements[2].check())
  env.stateData.funding[parent]=true;assert(p.requirements[2].check())
  assert(trees[1].positions[id])
  p.onAdd();assert(envActive[key]);p.onRemove();assert(not envActive[key])
  p.localizedName();p.localizedDescription()
 end
end
assert(trees[1].shapeSize[1]>=900)
local rules=require('scripts.Requiem.destruction_perk_rules')
local catalog=require('scripts.Requiem.spell_catalog')
for _,pair in ipairs({{'requiem_firesparks','fire'}, {'requiem_icewind','frost'},
 {'requiem_lightning_sparks','shock'}, {'requiem_fire_storm','fire'},
 {'requiem_frost_storm','frost'}, {'requiem_lightning_storm','shock'}}) do
 assert(catalog.get(pair[1]).tags.element==pair[2])
end
local p=rules.profile('frost',100,function(id)
 return id=='requiem.destruction.cryomancy' or id=='requiem.destruction.deep_freeze'
  or id=='requiem.destruction.frost_mastery'
end)
assert(rules.powerMultiplier(p)==1.30 and rules.costMultiplier(p)==.90)
assert(rules.controlEligible(p,'master',99.9))
assert(not rules.controlEligible(p,'master',100))
assert(not rules.controlEligible(p,'novice',25))
assert(rules.controlEligible(p,'novice',24.9))
assert(rules.powerMultiplier(rules.profile('frost',100,function()return false end))==1)
for _,element in ipairs({'frost','shock'}) do
 local owned=rules.profile(element,100,function()return true end)
 for rank,threshold in pairs({novice=25,apprentice=25,adept=50,expert=75,master=100}) do
  assert(rules.controlEligible(owned,rank,threshold-.1))
  assert(not rules.controlEligible(owned,rank,threshold))
 end
end
local fireLow=rules.profile('fire',100,function(id)
 return id=='requiem.destruction.pyromancy'
end)
assert(rules.controlUnlocked(fireLow,'novice'))
assert(not rules.controlUnlocked(fireLow,'adept'))
local fireHigh=rules.profile('fire',100,function(id)
 return id=='requiem.destruction.pyromancy' or id=='requiem.destruction.cremation'
end)
assert(rules.controlUnlocked(fireHigh,'master'))
print('PASS: fifteen Destruction perks, graph edges, elemental power/cost and pre-cap control thresholds')
local ctl=read('scripts/Requiem/casting_controller_player.lua')
local prep=assert(ctl:match('(local function beginChannelPreparation%b().-)\nlocal function updateChannelPreparation'))
local ready=assert(ctl:match('(local function empoweredForReady%b().-)\nlocal function channelSpellProvider'))
local owned=false;local mode
local cenv=setmetatable({profiles=require('scripts.Requiem.spell_cast_profiles'),hasPerk=function()return owned end,
 castingStatus={magicAttempt=function()return true end,blocksSpell=function()return false end,castTimeMultiplier=function()return 1 end},self={},
 channelInterface=function()return {}end,requiemDebugEnabled=function()return false end,
 startCastingVfx=function()end,startPreparationAnimation=function(_,_,m)mode=m;return true end,
 startPreparedWindupSound=function()end,setCastMode=function()end},{__index=_G})
fn=assert(loadstring(ready..'\n'..prep..'\nreturn beginChannelPreparation'));setfenv(fn,cenv);local prepare=fn()
for _,id in ipairs({'requiem_firesparks','requiem_icewind','requiem_lightning_sparks'})do
 for _,perk in ipairs({false,true})do
  owned=perk
  assert(prepare(id,cenv.profiles.get(id),id,'ready-channel'))
  assert(cenv.channelPreparation.options.empowered==perk)
  assert(mode==(perk and 'preparedEmpowered' or nil))
  assert(prepare(id,cenv.profiles.get(id),id,'quick-channel'))
  assert(not cenv.channelPreparation.options.empowered and mode==nil)
 end
end
print('PASS: actual controller chooses two-hand empowered Ready with perk, normal Quick, all3 streams')
