-- Shared LOAD/runtime formula against independent arithmetic and the native
-- Use-capacity regression. This pure model does not confirm gameplay timing.
local rules=require('scripts.Requiem.native_enchantment_values')
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local gmst={fEffectCostMult=2,iMagicItemChargeStrike=10,iMagicItemChargeUse=5}
local reads={}
local function setting(id)reads[id]=(reads[id]or 0)+1;return assert(gmst[id],id)end
local effects={
 damage={baseCost=7,hasMagnitude=true,hasDuration=true,isAppliedOnce=false},
 utility={baseCost=4,hasMagnitude=false,hasDuration=false,isAppliedOnce=false},
 instant={baseCost=20,hasMagnitude=true,hasDuration=true,isAppliedOnce=true},
 negative={baseCost=-10,hasMagnitude=true,hasDuration=true,isAppliedOnce=false},
}
local source={isAutocalc=true,cost=7,charge=70,effects={
 {id='damage',magnitudeMin=1,magnitudeMax=2,duration=0,area=0,range=2},
 {id='utility',magnitudeMin=999,magnitudeMax=999,duration=999,area=2,range=0},
 {id='instant',magnitudeMin=100,magnitudeMax=100,duration=0,area=0,range=1},
 {id='negative',magnitudeMin=100,magnitudeMax=100,duration=10,area=0,range=1},
}}
local cost,pool=rules.values(source,effects,2,setting)
-- ((1.5*1*.1)*7*2*1.5) + ((1*1*.1+2*.05)*4*2) = 4.75.
near(cost,4.75);assert(pool==50)
assert(pool~=math.floor(cost+.5)*gmst.iMagicItemChargeUse,'native Use pool regression')
assert(not reads.iMagicItemChargeUse,'Strike calibration consulted Use factor')
assert(source.cost==7 and source.charge==70 and source.isAutocalc,'source provenance mutated')
local fixed={isAutocalc=false,cost=4,charge=50}
local fixedCost,fixedPool=rules.values(fixed,nil,nil,function()error('explicit ENCH read a GMST')end)
assert(fixedCost==4 and fixedPool==50)
local ok=pcall(rules.values,source,{},2,setting)
assert(not ok,'missing native effect silently accepted')
print('PASS shared native enchantment values: fractional original cost, magnitude/duration flags, once/minimum duration, negative clamp, area/Target factors, rounded Strike capacity versus Use, explicit quote/no GMST, immutable source and missing-effect rejection')
