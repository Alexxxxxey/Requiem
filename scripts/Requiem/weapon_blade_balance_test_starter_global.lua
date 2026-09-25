---@omw-context global
-- Morrowind Requiem v0.96z81dn BLADE PROFILE TEST STARTER
-- Development-only startup validation for explicit 1H blade construction profiles.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local bladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance')

local TAG = '[Requiem:BladeBalanceTest]'
local done = false

local function countByProfile()
    local counts = {}
    local total = 0
    for _, row in pairs(bladeBalance.items or {}) do
        local key = tostring(row.bladeProfile or '?')
        counts[key] = (counts[key] or 0) + 1
        total = total + 1
    end
    return counts, total
end

local function runOnce()
    if done then return end
    done = true

    local counts, total = countByProfile()
    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81dn | explicitRecords=%d | apPolicy=ShortBlade+Sword1H:THRUST_ONLY | testCell=Character Stuff Wonderland', TAG, total)) end

    local cfg = ((balance.combat or {}).meleeDamage or {})
    local profiles = cfg.profiles or {}
    local directional = (cfg.directional or {}).profiles or {}
    local order = {
        'dagger1H', 'tanto1H', 'shortsword1H', 'wakizashi1H',
        'straightSword1H', 'broadsword1H', 'sabre1H', 'katana1H',
    }
    for _, key in ipairs(order) do
        local p = profiles[key] or {}
        local d = directional[key] or {}
        if requiemDebugEnabled() then print(string.format('%s PROFILE | key=%s | records=%d | steelMax=%.1f | chop=%.2f | slash=%.2f | thrust=%.2f',
            TAG, key, counts[key] or 0, tonumber(p.maxBase) or 0.0,
            tonumber(d.chop) or 1.0, tonumber(d.slash) or 1.0, tonumber(d.thrust) or 1.0)) end
    end
end

return {
    engineHandlers = {
        onInit = runOnce,
        onLoad = runOnce,
    },
}
