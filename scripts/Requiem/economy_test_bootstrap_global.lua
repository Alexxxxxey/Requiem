-- Morrowind Requiem v0.94e economy test bootstrap.
-- Dedicated startup harness for Speechcraft commerce: Merchant sold-goods visibility/buyback + Fencing stolen-goods bridge.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:EconomyTest]'
local pending = nil

local function ensureCount(inventory, recordId, target)
    target = math.max(0, math.floor(tonumber(target) or 0))
    local current = inventory:countOf(recordId)
    if current >= target then return true, 0 end
    local missing = target - current
    local ok, err = pcall(function() world.createObject(recordId, missing):moveInto(inventory) end)
    if not ok then return false, tostring(err) end
    return true, missing
end

local function onPlayerAdded(player)
    local cfg = ((balance.economy or {}).testBootstrap or {})
    if cfg.enabled ~= true then
        if requiemDebugEnabled() then print(TAG .. ' disabled in balance_config') end
        return
    end
    if not player then return end
    local inventory = Actor.inventory(player)
    local added, failed = 0, 0
    if inventory then
        local okGold, resultGold = ensureCount(inventory, 'gold_001', tonumber(cfg.gold) or 10000)
        if okGold then added = added + (tonumber(resultGold) or 0) else failed = failed + 1 end
        for _, entry in ipairs(cfg.items or {}) do
            local ok, result = ensureCount(inventory, tostring(entry.recordId or ''), tonumber(entry.count) or 1)
            if ok then added = added + (tonumber(result) or 0) else
                failed = failed + 1
                if requiemDebugEnabled() then print(TAG .. ' ITEM_FAILED|id=' .. tostring(entry.recordId) .. '|error=' .. tostring(result)) end
            end
        end
    end
    pending = { player = player, elapsed = 0.0, sent = false, retry = false, stolenMarked = false }
    if requiemDebugEnabled() then print(string.format(
        '%s QUEUED | v0.94e | Speechcraft target=%d | perks NOT auto-granted | perk points target=%d | inventory added=%d failed=%d | TEST: Merchant off-category bread visible during sale + buyback, then Fencing stolen Steel Longsword',
        TAG, math.floor(tonumber(cfg.speechcraft) or 50), math.floor(tonumber(cfg.perkPoints) or 3), added, failed
    )) end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + (tonumber(dt) or 0.0)
    local cfg = ((balance.economy or {}).testBootstrap or {})
    if not pending.sent and pending.elapsed >= 0.40 then
        pending.sent = true
        pending.player:sendEvent('RequiemEconomyTradeTestSetup', { speechcraft = tonumber(cfg.speechcraft) or 50 })
        pending.player:sendEvent('RequiemEnsurePerkPoints', {
            target = math.max(0, math.floor(tonumber(cfg.perkPoints) or 3)),
            source = 'v0.94e economy test bootstrap',
        })
        if requiemDebugEnabled() then print(TAG .. ' DISPATCH | Speechcraft setup + perk points ensure') end
    end
    if pending.sent and not pending.stolenMarked and pending.elapsed >= 0.65 then
        pending.stolenMarked = true
        local stolenCfg = cfg.stolenTest or {}
        if stolenCfg.enabled == true then
            local recordId = tostring(stolenCfg.recordId or '')
            local victimRecordId = tostring(stolenCfg.victimRecordId or '')
            if recordId ~= '' and victimRecordId ~= '' then
                pending.player:sendEvent('IE_StoleItem', {
                    recordId = recordId,
                    count = math.max(1, math.floor(tonumber(stolenCfg.count) or 1)),
                    victim = { recordId = victimRecordId },
                })
                if requiemDebugEnabled() then print(TAG .. ' STOLEN_TEST_MARK | record=' .. recordId .. '|victim=' .. victimRecordId) end
            end
        end
    end
    if pending.sent and not pending.retry and pending.elapsed >= 1.00 then
        pending.retry = true
        pending.player:sendEvent('RequiemEnsurePerkPoints', {
            target = math.max(0, math.floor(tonumber(cfg.perkPoints) or 3)),
            source = 'v0.94e economy test bootstrap retry',
        })
        if requiemDebugEnabled() then print(TAG .. ' READY | Speechcraft 100 / 4 points: test Merchant bread sale/visibility/buyback, then Fencing with the stolen Steel Longsword') end
        pending = nil
    end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded, onUpdate = onUpdate } }
