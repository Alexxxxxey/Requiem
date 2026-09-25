---@omw-context global
-- Morrowind Requiem v0.96z81dq WEAPON ECONOMY TEST STARTER
-- Development-only startup validation for ordinary weapon logical mass/value.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local weaponEconomy = require('scripts.Requiem.equipment_weapon_economy_balance')

local TAG = '[Requiem:WeaponEconomyTest]'
local done = false

local function sortedPairs(t)
    local keys = {}
    for k in pairs(t or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    local i = 0
    return function()
        i = i + 1
        local k = keys[i]
        if k then return k, t[k] end
    end
end

local function row(id)
    return (weaponEconomy.items or {})[string.lower(id)]
end

local function printSample(id)
    local r = row(id)
    if not r then
        if requiemDebugEnabled() then print(string.format('%s SAMPLE_MISSING | id=%s', TAG, id)) end
        return
    end
    if requiemDebugEnabled() then print(string.format('%s SAMPLE | id=%s | profile=%s | material=%s | weight=%.2f | value=%d',
        TAG, id, tostring(r.weaponEconomyProfile), tostring(r.weaponEconomyMaterial),
        tonumber(r.weight) or 0.0, tonumber(r.requiemValue) or 0)) end
end

local function runOnce()
    if done then return end
    done = true

    local c = weaponEconomy.counts or {}
    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81dq | ordinaryRecords=%d | missingRecord=%d | missingProfile=%d | missingConfig=%d | durabilityAffectsValue=false | testCell=Character Stuff Wonderland',
        TAG, tonumber(c.records) or 0, tonumber(c.missingRecord) or 0,
        tonumber(c.missingProfile) or 0, tonumber(c.missingConfig) or 0)) end

    for material, count in sortedPairs(c.byMaterial) do
        if requiemDebugEnabled() then print(string.format('%s MATERIAL | key=%s | records=%d', TAG, material, tonumber(count) or 0)) end
    end

    printSample('iron dagger')
    printSample('steel longsword')
    printSample('dwarven warhammer')
    printSample('glass longsword')
    printSample('ebony longsword')
    printSample('daedric longsword')
    printSample('long bow')
    printSample('short bow')
    printSample('bm huntsman longsword')
    printSample('goblin_club')
    printSample('steel arrow')
    printSample('daedric arrow')
end

return {
    engineHandlers = {
        onInit = runOnce,
        onLoad = runOnce,
    },
}
