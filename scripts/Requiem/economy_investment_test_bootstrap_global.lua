-- Morrowind Requiem v0.94e dedicated Merchant-investment test bootstrap.
-- Automatically funds the character and ensures the Speechcraft/perk-point setup
-- needed to test Merchant investment and the 24h barter-gold reset.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:InvestmentTest] '
local pending = nil

local function number(v, fallback)
    local n = tonumber(v)
    if n == nil then return fallback or 0 end
    return n
end

local function ensureGold(player, target)
    if not player then return 0 end
    local inv = Actor.inventory(player)
    if not inv then return 0 end
    target = math.max(0, math.floor(number(target, 20000)))
    local current = math.max(0, math.floor(number(inv:countOf('gold_001'), 0)))
    if current >= target then return 0 end
    local missing = target - current
    local ok = pcall(function() world.createObject('gold_001', missing):moveInto(inv) end)
    return ok and missing or 0
end

local function onPlayerAdded(player)
    local investment = (((((balance.perks or {}).speechcraft or {}).merchant or {}).investment) or {})
    if investment.enabled ~= true or investment.testBootstrap ~= true or not player then return end
    local added = ensureGold(player, 20000)
    pending = { player = player, elapsed = 0, dispatched = false }
    if requiemDebugEnabled() then print(TAG .. 'READY|v0.94e|goldTarget=20000|addedGold=' .. tostring(added)
        .. '|investmentCost=' .. tostring(math.floor(number(investment.cost, 500)))
        .. '|investmentBonus=' .. tostring(math.floor(number(investment.goldBonus, 500)))
        .. '|TEST=buy Merchant perk -> talk to Uulernil -> use native Инвестиция topic -> confirm 500 -> open Trade and verify +500 immediately; compare with a Publican/Healer where the topic must be absent -> wait 24h -> verify reset') end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + number(dt, 0)
    if pending.dispatched or pending.elapsed < 0.55 then return end
    pending.dispatched = true
    local econ = balance.economy or {}
    local testCfg = econ.testBootstrap or {}
    pending.player:sendEvent('RequiemEconomyTradeTestSetup', { speechcraft = number(testCfg.speechcraft, 100) })
    pending.player:sendEvent('RequiemEnsurePerkPoints', {
        target = math.max(4, math.floor(number(testCfg.perkPoints, 4))),
        source = 'v0.94e Merchant investment dialogue test bootstrap',
    })
    if requiemDebugEnabled() then print(TAG .. 'SETUP_DISPATCH|Speechcraft=' .. tostring(number(testCfg.speechcraft, 100)) .. '|perkPoints>=4') end
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
