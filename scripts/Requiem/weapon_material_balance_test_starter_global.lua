---@omw-context global
-- Morrowind Requiem v0.96z81dp WEAPON MATERIAL BALANCE TEST STARTER
-- Development-only validation for the physical-material damage ladder.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:WeaponMaterialTest]'
local done = false

local function runOnce()
    if done then return end
    done = true

    local melee = (((balance.combat or {}).meleeDamage or {}).materialMultipliers or {})
    local ammo = (((balance.combat or {}).rangedAmmo or {}).materials or {})
    local ranged = (((balance.combat or {}).rangedDamage or {}).launcherMaxByClass or {})

    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81dp | steel=%.2f | daedric=%.2f | wood=%.2f | flesh=%.2f | bone=%.2f | dreugh=%.2f | testCell=Character Stuff Wonderland',
        TAG,
        tonumber(melee.steel) or 0.0,
        tonumber(melee.daedric) or 0.0,
        tonumber(melee.wood) or 0.0,
        tonumber(melee.flesh) or 0.0,
        tonumber(melee.bone) or 0.0,
        tonumber(melee.dreugh) or 0.0)) end

    local order = { 'flesh','corkbulb','wood','netch','chitin','bone','bonemold','iron','dreugh','silver','steel','nordic','dwemer','orcish','glass','adamantium','ebony','stalhrim','daedric','basic' }
    for _, key in ipairs(order) do
        local value = melee[key]
        if value ~= nil then
            if requiemDebugEnabled() then print(string.format('%s MELEE | material=%s | multiplier=%.2f', TAG, key, tonumber(value) or 0.0)) end
        end
    end

    local cork = ammo.corkbulb or {}
    if requiemDebugEnabled() then print(string.format('%s AMMO | material=corkbulb | arrowDamage=%.1f | arrowAP=%.2f | boltDamage=%.1f | boltAP=%.2f',
        TAG,
        tonumber(cork.arrowMaxDamage) or 0.0,
        tonumber(cork.arrowArmorPenetration) or 0.0,
        tonumber(cork.boltMaxDamage) or 0.0,
        tonumber(cork.boltArmorPenetration) or 0.0)) end

    local bow = ranged.bow or {}
    local crossbow = ranged.crossbow or {}
    if requiemDebugEnabled() then print(string.format('%s WOOD_LAUNCHER | bowLight=%.1f | bowHeavy=%.1f | crossbowLight=%.1f | crossbowHeavy=%.1f | classPolicy=UNCHANGED',
        TAG,
        tonumber((bow.light or {}).wood) or 0.0,
        tonumber((bow.heavy or {}).wood) or 0.0,
        tonumber((crossbow.light or {}).wood) or 0.0,
        tonumber((crossbow.heavy or {}).wood) or 0.0)) end
end

return {
    engineHandlers = {
        onInit = runOnce,
        onLoad = runOnce,
    },
}
