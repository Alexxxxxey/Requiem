local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/attribute_effects.lua')
local balance=require('scripts.Requiem.balance_config')
local effects={resistmagicka=23,requiem_spell_cost_reduction=15,requiem_spell_absorption=20}
local owned,perks={},{}
local env=setmetatable({self={type='player'},Player='player',EFFECT={ResistMagicka='resistmagicka'},balance=balance,
 I={RequiemPerks={isActive=function(id)return perks[id]==true end}},
 modifyEffectTo=function(k,id,v)effects[id]=(effects[id] or 0)-(owned[k]or 0)+v;owned[k]=v end},{__index=_G})
local fn=assert(loadstring(assert(src:match('(local function applyMysticismSources%b().-)\nlocal function effectMagnitude'))..'\nreturn applyMysticismSources'))
setfenv(fn,env);local apply=fn();apply();assert(effects.resistmagicka==23)
for n=1,3 do perks['requiem.mysticism.magic_resistance_'..n]=true;apply();assert(effects.resistmagicka==23+10*n)end
perks['requiem.mysticism.metamagical_thesis']=true;perks['requiem.mysticism.magical_absorption']=true
apply();apply();assert(effects.requiem_spell_cost_reduction==25 and effects.requiem_spell_absorption==50)
perks={};apply();assert(effects.resistmagicka==23 and effects.requiem_spell_cost_reduction==15 and effects.requiem_spell_absorption==20)
-- Real cap resolver and explicit cost reader, with existing equipment/potion source.
local cost=read('scripts/Requiem/magic_cost_rules.lua')
local cenv=setmetatable({pure={effectMagnitude=function(_,key)return effects[balance.pureBonuses.effects[key].id]end},self={},balance=balance,
 number=function(v,d)return tonumber(v)or d end},{__index=_G})
fn=assert(loadstring(assert(cost:match('(local function spellCostReductionEffectPercent%b().-)\nlocal function intoxicationSpellCostMultiplier'))..'\nreturn spellCostReductionEffectPercent'))
setfenv(fn,cenv);local reduction=fn();assert(reduction()==15)
perks['requiem.mysticism.metamagical_thesis']=true;apply();assert(reduction()==25)
effects.requiem_spell_cost_reduction=95;assert(reduction()==80)
fn=assert(loadstring(assert(src:match('(local function spellAbsorptionSnapshot%b().-)\nlocal function applyPooledSpellAbsorption'))..'\nreturn spellAbsorptionSnapshot'))
cenv.capCfg=balance.characterSheet.caps;setfenv(fn,cenv);local absorption=fn()
assert(absorption().effective==20);perks['requiem.mysticism.magical_absorption']=true;apply();assert(absorption().effective==50)
effects.requiem_spell_absorption=110;assert(absorption().effective==80)
print('PASS: additive MR10/20/30 over baseline, cost/absorption sources preserve equipment+potion, idempotence/removal, canonical80 caps')
