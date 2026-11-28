local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/perk_framework_integration.lua')
local req=assert(src:match('(local function ownedPerkRequirement%b().-)\nlocal function minimumBaseSkillRequirement'))
local block=assert(src:match('    %-%- Mysticism base tree:.-\n(    do.-)    %-%- End Mysticism base tree%.'))
local balance=require('scripts.Requiem.balance_config')
local registered,trees={},{}
local env=setmetatable({balance=balance,cfg=balance.perks,skillsSection='Skills',treeName=function(k)return k end,
 framework={registerConstellation=function(v)trees[#trees+1]=v end},
 minimumBaseSkillRequirement=function(s,v)assert(s=='mysticism');return {skill=v}end,
 pointRequirement=function(id)return{id=id}end,
 registerTreePerk=function(_,p,t)registered[p.id]={perk=p,tree=t}end,
 normalizeState=function()end,stateData={funding={}},smithingCommon={byPerkId={}},
 setMysticismActive=function(k,v,id)envActive[k]=v end,
 number=function(v,f)return tonumber(v)or f end,l10n=function(k)return k end,descriptionWithPoints=function(s)return s end,
},{__index=_G})
envActive={}
local fn=assert(loadstring(req..'\n'..block));setfenv(fn,env);fn()
local keys={'novice','apprentice','adept','expert','master','empowered_casting'}
for i,key in ipairs(keys)do
 local id='requiem.mysticism.'..key;local v=assert(registered[id]);local p=v.perk
 assert(p.requirements[1].skill==({0,25,50,75,100,25})[i])
 if i>1 then
  local parent='requiem.mysticism.'..(i==6 and 'apprentice' or keys[i-1])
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
local multiplier=f();assert(multiplier({school='mysticism',rank='adept'})==1)
owned=true;assert(multiplier({school='mysticism',rank='adept'})==.45)
assert(multiplier({school='mysticism',rank='novice'})==1)
local dodge=assert(registered['requiem.mysticism.mystic_dodge'])
assert(dodge.perk.requirements[1].skill==50 and #dodge.perk.requirements==3)
assert(dodge.tree.parent=='requiem.mysticism.adept' and trees[1].positions['requiem.mysticism.mystic_dodge'])
assert(dodge.perk.requirements[2].graph.perkIds[1]=='requiem.mysticism.adept')
dodge.perk.onAdd();assert(envActive.mystic_dodge);dodge.perk.onRemove();assert(not envActive.mystic_dodge)
print('PASS: Mystic Dodge skill50 + Adept parent and graph edge, no Evasion requirement, position and ownership callbacks')
print('PASS: six Mysticism nodes, thresholds, all five graph edges, callbacks, constellation and matching-rank cost')

local teleport=assert(registered['requiem.mysticism.empowered_teleportation'])
assert(teleport.perk.requirements[1].skill==75)
assert(teleport.tree.parent=='requiem.mysticism.expert')
assert(teleport.perk.requirements[2].graph.perkIds[1]=='requiem.mysticism.expert')
env.stateData.funding={['requiem.mysticism.empowered_casting']=true}
assert(not teleport.perk.requirements[2].check())
env.stateData.funding['requiem.mysticism.expert']=true
assert(teleport.perk.requirements[2].check())
teleport.perk.onAdd();assert(envActive.empowered_teleportation)
teleport.perk.onRemove();assert(not envActive.empowered_teleportation)
local count=0
for id,profile in pairs(balance.magicCasting.spells) do
 if profile.empowered and profile.empowered.requiredPerk=='requiem.mysticism.empowered_teleportation' then count=count+1 end
end
assert(count==6)
print('PASS: teleport empowerment skill75 + Expert graph, independent ownership, exactly six teleport profiles')

local mastery=assert(registered['requiem.mysticism.spatial_mastery'])
assert(mastery.perk.requirements[1].skill==90)
assert(mastery.tree.parent=='requiem.mysticism.empowered_teleportation')
assert(mastery.perk.requirements[2].graph.perkIds[1]==mastery.tree.parent)
mastery.perk.onAdd();assert(envActive.spatial_mastery);mastery.perk.onRemove();assert(not envActive.spatial_mastery)
mastery.perk.localizedDescription()
print('PASS: Spatial Mastery90, teleport empowerment parent/graph, ownership and description')
local ward=assert(registered['requiem.mysticism.improved_wards'])
assert(ward.perk.requirements[1].skill==50 and #ward.perk.requirements==3)
assert(ward.tree.parent=='requiem.mysticism.novice' and trees[1].positions['requiem.mysticism.improved_wards'])
ward.perk.onAdd();assert(envActive.improved_wards);ward.perk.onRemove();assert(not envActive.improved_wards)
print('PASS: Improved Wards skill50, Novice parent and graph edge, funding and ownership callbacks')

assert(ward.perk.requirements[2].graph.perkIds[1]=='requiem.mysticism.novice')
env.stateData.funding={};assert(not ward.perk.requirements[2].check())
env.stateData.funding['requiem.mysticism.novice']=true;assert(ward.perk.requirements[2].check())
for _,v in ipairs({{'magic_resistance_1',25,'apprentice'},{'magic_resistance_2',50,'magic_resistance_1'},
 {'magic_resistance_3',75,'magic_resistance_2'},{'metamagical_thesis',75,'expert'},{'magical_absorption',100,'metamagical_thesis'}})do
 local p=assert(registered['requiem.mysticism.'..v[1]])
 assert(p.perk.requirements[1].skill==v[2])
 if v[3]then
  local parent='requiem.mysticism.'..v[3]
  assert(p.tree.parent==parent and p.perk.requirements[2].graph.perkIds[1]==parent)
  env.stateData.funding={};assert(not p.perk.requirements[2].check())
  env.stateData.funding[parent]=true;assert(p.perk.requirements[2].check())
 else assert(p.tree.parent==nil and #p.perk.requirements==2)end
 p.perk.onAdd();assert(envActive[v[1]]);p.perk.onRemove();assert(not envActive[v[1]])
 assert(trees[1].positions['requiem.mysticism.'..v[1]])
end
print('PASS: five defense/metamagic nodes, thresholds, independent roots and dependency graph')
