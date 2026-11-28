local file=assert(io.open('scripts/Requiem/combat.lua'))
local source=file:read('*a');file:close()
local chunk=assert(source:match('(interface%.resolvePhysicalSpellComponent = function.-\nend)\n\n%-%- v0%.67'))
local actor={ar=0,special=0}
local interface={}
local env=setmetatable({interface=interface,DAMAGE_REDUCTION_PER_AR=.005,
    MAX_DAMAGE_REDUCTION=.8,
    getArmorRating=function(a)assert(a==actor);return a.ar end,
    mageArmorRuntime={specialPhysicalReduction=function(a)assert(a==actor);return a.special end},
    clamp=function(v,low,high)return math.max(low,math.min(high,v))end}, {__index=_G})
local fn=assert(loadstring(chunk));setfenv(fn,env);fn()
local resolve=assert(interface.resolvePhysicalSpellComponent)
assert(resolve(actor,15)==15)
actor.ar=100;assert(resolve(actor,15)==7.5)
actor.special=.5;assert(resolve(actor,15)==3.75)
actor.ar=1000;assert(math.abs(resolve(actor,15)-1.5)<1e-9)
assert(resolve(actor,0)==0)
print('PASS Icy Shard physical fragment uses actual Requiem AR curve, cap and special DR layers')
