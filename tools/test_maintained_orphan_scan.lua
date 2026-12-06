-- Exercise the actual owner with the existing native-boundary fixture. Keep
-- idle work bounded independently of the configured spell/weapon catalog size.
local function read(path)
    local f = assert(io.open(path)); local s = f:read('*a'); f:close(); return s
end
local fixture = assert(read('tools/test_maintained_self_buff.lua'):match('^(.-)\nfor _, fps in ipairs'))
local run = assert(loadstring(fixture .. '\n' .. [=[
local conceal = 'requiem_illusion_invisibility'
cfg.spells[conceal] = {effectId='chameleon',normalMagnitude=74,concealment=true,capNativeMagnitude=true}
for i=1,200 do
    cfg.spells['unused_'..i] = {effectId='unused_effect_'..i,normalMagnitude=1}
end
package.loaded['scripts.Requiem.channel_scroll_rules'] = {
    declaredDefinitions=function() return {{illusionKind='invisibility',spellId=conceal,
        lifetimeSpellId='scroll_lifetime'}} end,
}
package.loaded['scripts.Requiem.balance_config'].staffTest = {}
package.loaded['scripts.Requiem.staff_profiles'] = {all=function()
    return {{spellId='weapon_conceal',maintainedBuff={templateSpellId=conceal}}}
end}
local calls, removed, errors, failRemove = 0, {}, {}, nil
Actor.activeSpells = function() calls=calls+1; return active end
local function row(record, instance, caster, item)
    return {id=record,activeSpellId=instance,caster=caster,item=item}
end
local function seed(provider)
    local mt = getmetatable(active)
    mt.__index.remove = function(_, instance)
        if instance == failRemove then error('temporary native remove failure') end
        removed[#removed+1]=instance; active[instance]=nil
    end
    active[11]=row(id,11) -- ordinary namespace keeps its existing removal rule
    active[12]=row(conceal,12,actor.object)
    active[13]=row(conceal,13,{}) -- foreign same-name concealment must survive
    active[14]=row(conceal,14,actor.object,{}) -- item-owned foreign contribution
    active[15]=row('scroll_lifetime',15,actor.object)
    active[16]=row('scroll_lifetime',16,{})
    active[17]=row('weapon_conceal',17,actor.object)
    active[18]=row('weapon_conceal',18,actor.object,{})
    active[19]=row('unrelated_spell',19,actor.object)
    calls,removed=0,{}
end
package.loaded['scripts.Requiem.debug_log'].print = function(s) errors[#errors+1]=s end
local provider = fresh()
seed(provider)
provider.engineHandlers.onUpdate(.1)
assert(calls==1, 'idle orphan cleanup repeats the native enumeration: '..calls)
for _,n in ipairs({11,12,15,17})do assert(not active[n], 'orphan retained: '..n)end
for _,n in ipairs({13,14,16,18,19,0,-1,-2})do assert(active[n], 'foreign source removed: '..n)end
assert(#removed==4)
calls=0;provider.engineHandlers.onUpdate(.1)
assert(calls==1 and #removed==4, 'idle cleanup must neither repeat removals nor rescan per definition')
-- A marker arriving after a queued add failure is visible on the next update,
-- without a throttle or a permanent cache of an earlier empty source list.
active[20]=row('scroll_lifetime',20,actor.object)
calls=0;provider.engineHandlers.onUpdate(.1)
assert(not active[20] and calls==1)
-- One removal failure must not stop unrelated cleanup or lose retry authority.
seed(provider);failRemove=12
provider.engineHandlers.onUpdate(.1)
assert(active[12] and not active[11] and not active[15] and not active[17])
assert(calls==1 and #errors>0)
failRemove=nil;calls=0;provider.engineHandlers.onUpdate(.1)
assert(not active[12] and calls==1)
-- Disabled/current-load and dead cleanup still run; pause remains a true no-op.
active[21]=row(conceal,21,actor.object)
paused=true;calls=0;provider.engineHandlers.onUpdate(.1)
assert(active[21] and calls==0)
paused=false;cfg.enabled=false;provider.engineHandlers.onLoad(nil)
provider.engineHandlers.onUpdate(.1)
assert(not active[21] and active[13] and active[18] and xp==0)
active[22]=row('weapon_conceal',22,actor.object)
cfg.enabled=true;dead=true;calls=0;provider.engineHandlers.onUpdate(.1)
assert(not active[22] and calls==1 and xp==0)
local owners={}
for i=1,8 do owners[i]=fresh() end
local effectReads=0
Actor.activeEffects=function() effectReads=effectReads+1;return effects end
effects.getEffect=function() return {magnitude=0} end
calls=0
for _=1,60 do
    for _,owner in ipairs(owners) do owner.engineHandlers.onUpdate(1/60) end
end
assert(calls==480 and effectReads==0, 'idle NPC ownership must scan orphans only')
report('PASS: one live orphan enumeration across 200 unused definitions, exact ordinary/scroll/weapon ownership, queued arrival, independent retries, pause/disabled/load/death')
]=]))
run()
