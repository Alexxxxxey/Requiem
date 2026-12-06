local catalog = require('scripts.Requiem.alchemy_mvp_effects')
local data = require('scripts.Requiem.alchemy_mvp_data')
local allowed = {damageHealth=true, lingeringDamageHealth=true, paralysis=true}
local counts={damageHealth=0,lingeringDamageHealth=0,paralysis=0}
local n=0
for key, def in pairs(catalog.effects) do
    if def.profile=='poison' then assert(allowed[key]); n=n+1 end
end
assert(n==3)
assert(catalog.get('damageHealth').magicEffectId=='poison')
assert(catalog.get('lingeringDamageHealth').magicEffectId=='poison')
for _, row in pairs(data.ingredients) do
    assert(#row.effects==4)
    local seen={}
    for i,e in ipairs(row.effects) do
        assert(catalog.get(e.key),e.key)
        assert(not seen[e.key],e.key); seen[e.key]=true
        assert(e.slot==i)
        -- Natural carriers reflect the approved restoration replacements;
        -- manufactured powders have their independent four-property matrix.
        if row.source~='Requiem' and allowed[e.key] then counts[e.key]=counts[e.key]+1 end
    end
end
assert(counts.damageHealth==32 and counts.lingeringDamageHealth==30 and counts.paralysis==29,
    'two lingering and two paralysis carriers were replaced by restoration')
-- Real actor adapter, engine-shaped current receipts and foreign Paralysis.
local values={resistpoison=0,weaknesstopoison=0,paralyze=4}
local effects={}
function effects:getEffect(id) return {magnitude=values[id] or 0} end
function effects:modify() error('poison receiver must not write native Paralyze') end
local leases={}
local owner={has=function(key)return leases[key]==true end,
    begin=function(key)leases[key]=true;return true end,
    releaseOthers=function(prefix,keep)
        for key in pairs(leases)do if key:sub(1,#prefix)==prefix and key~=keep then leases[key]=nil end end
        return true
    end}
package.loaded['openmw.interfaces']={Combat={requiemNativeKnockout=owner}}
local function active()
    assert(values.paralyze==4,'foreign native Paralysis changed')
    for key in pairs(leases)do if key:sub(1,17)=='poison-paralysis:'then return true end end
    return false
end
local health={current=100}
local function source(id,duration)
    return {activeSpellId=id,effects={
        {id='requiem_poison_paralysis',magnitudeThisFrame=0,duration=duration,durationLeft=duration},
        {id='poison',magnitudeThisFrame=0,duration=duration,durationLeft=duration}}}
end
local spells={source('poison:1',5)}
package.preload['openmw.self']=function() return {} end
package.preload['openmw.core']=function() return {isWorldPaused=function()return false end} end
package.preload['openmw.types']=function() return {Actor={
    activeEffects=function() return effects end,
    activeSpells=function() return spells end,
    stats={dynamic={health=function() return health end}},
}} end
local loadHandler=dofile('scripts/Requiem/alchemy_poison_actor.lua')
local handlers=loadHandler.engineHandlers
handlers.onUpdate(); assert(active())
values.resistpoison=49.99; handlers.onUpdate();assert(active())
values.resistpoison=50; handlers.onUpdate();assert(not active())
values.resistpoison=100; handlers.onUpdate();assert(not active())
values.weaknesstopoison=60; handlers.onUpdate();assert(active())
local saved=handlers.onSave()
handlers=dofile('scripts/Requiem/alchemy_poison_actor.lua').engineHandlers
handlers.onLoad(saved);handlers.onUpdate();assert(active())
-- Native Cure Poison removes just Poison, leaving inert marker in its source.
table.remove(spells[1].effects,2);handlers.onUpdate();assert(not active())
assert(handlers.onSave().protectionRemaining==10)
handlers.onUpdate(10);handlers.onUpdate();assert(not active())
spells={source('poison:2',2)}
handlers.onUpdate();assert(active())
spells[1].effects[1].durationLeft=0;spells[1].effects[2].durationLeft=0
handlers.onUpdate();assert(not active())
handlers.onUpdate(10)
spells={source('poison:3',2)}
handlers.onUpdate();assert(active())
health.current=0;handlers.onUpdate();assert(not active())
health.current=100
handlers.onUpdate(10)
spells={source('tasted',1)}
spells[1].id='requiem_taste_paralysis'
handlers.onUpdate();assert(active())
spells[1].effects[1].durationLeft=0.51;handlers.onUpdate();assert(active())
spells[1].effects[1].durationLeft=0.50;handlers.onUpdate();assert(not active())
print('PASS: three poison effects, four distinct slots, resistance/weakness threshold, native Cure witness,10s protection,expiry,death,current save/load,foreign magical Paralysis preserved')
