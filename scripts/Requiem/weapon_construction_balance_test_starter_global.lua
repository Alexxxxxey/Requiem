---@omw-context global
-- Morrowind Requiem v0.96z81do WEAPON CONSTRUCTION TEST STARTER
-- Development-only validation for 2H sword and 1H blunt construction profiles.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local profiles = require('scripts.Requiem.equipment_weapon_profile_balance')

local TAG = '[Requiem:WeaponConstructionTest]'
local done = false

local function runOnce()
    if done then return end
    done = true

    local counts = {}
    local total = 0
    for _, row in pairs(profiles.items or {}) do
        local key = tostring(row.combatProfile or '?')
        counts[key] = (counts[key] or 0) + 1
        total = total + 1
    end

    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81do | explicitRecords=%d | apPolicy=Club+Mace:CHOP_ONLY,Claymore+DaiKatana:THRUST_ONLY | testCell=Character Stuff Wonderland', TAG, total)) end

    local cfg = ((balance.combat or {}).meleeDamage or {})
    local damage = cfg.profiles or {}
    local directional = (cfg.directional or {}).profiles or {}
    local order = { 'club1H', 'mace1H', 'claymore2H', 'daiKatana2H' }
    for _, key in ipairs(order) do
        local p = damage[key] or {}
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
