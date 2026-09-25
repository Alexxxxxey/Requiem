-- Morrowind Requiem v0.89 EQUIPMENT SET CRAFTING AUDIT
-- CURRENT/ONLY ad-hoc startup test bootstrap.
--
-- Global onPlayerAdded can run before every PLAYER script has completed its
-- initialization. v0.88a made that race visible after the larger Block tree was
-- registered. Test setup is therefore dispatched shortly after player creation,
-- and perk-point delivery is an idempotent "ensure minimum" signal repeated once.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:MeleeTestBootstrap]'

local pending = nil
local FIRST_DISPATCH_DELAY = 0.35
local ENSURE_RETRY_DELAY = 1.00

local function lower(value) return string.lower(tostring(value or '')) end

local function addMissing(inventory, recordId, target)
    recordId = lower(recordId)
    target = math.max(1, math.floor(tonumber(target) or 1))
    if recordId == '' then return false, 'empty-id', 0 end
    local existing = inventory:countOf(recordId)
    if existing >= target then return true, 'present', 0 end
    local missing = target - existing
    local ok, err = pcall(function() world.createObject(recordId, missing):moveInto(inventory) end)
    if not ok then return false, tostring(err), 0 end
    return true, 'added', missing
end

local function ensurePoints(player, points, source)
    if points <= 0 then return end
    player:sendEvent('RequiemEnsurePerkPoints', {
        target = points,
        source = source,
    })
end

local function onPlayerAdded(player)
    local cfg = ((balance.perks or {}).weaponFocusTestBootstrap or {})
    if cfg.enabled ~= true then
        if requiemDebugEnabled() then print(TAG .. ' disabled in balance_config') end
        return
    end
    if not player then
        if requiemDebugEnabled() then print(TAG .. ' FAILED | no player') end
        return
    end

    local inventory = Actor.inventory(player)
    local added, present, failed = 0, 0, 0
    if inventory then
        for _, recordId in ipairs(cfg.testItems or {}) do
            local ok, result, count = addMissing(inventory, recordId, 1)
            if ok then
                if result == 'added' then added = added + (tonumber(count) or 0) else present = present + 1 end
            else
                failed = failed + 1
                if requiemDebugEnabled() then print(string.format('%s ITEM FAILED | id=%s | %s', TAG, tostring(recordId), tostring(result))) end
            end
        end
    end

    local points = math.max(0, math.floor(tonumber(cfg.grantPerkPoints) or 0))
    pending = {
        player = player,
        elapsed = 0.0,
        firstSent = false,
        retrySent = false,
        points = points,
    }

    if requiemDebugEnabled() then print(string.format(
        '%s QUEUED | v0.89 EQUIPMENT SET CRAFTING AUDIT | One-Handed=%d Two-Handed=%d | perkPoints minimum=%d | test items added=%d present=%d failed=%d | player-local setup delayed %.2fs to avoid startup race',
        TAG,
        math.max(0, math.floor(tonumber(cfg.setOneHandedSkill) or 100)),
        math.max(0, math.floor(tonumber(cfg.setTwoHandedSkill) or 100)),
        points, added, present, failed, FIRST_DISPATCH_DELAY
    )) end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + (tonumber(dt) or 0.0)

    if not pending.firstSent and pending.elapsed >= FIRST_DISPATCH_DELAY then
        pending.firstSent = true
        pending.player:sendEvent('RequiemMeleeTestSetup', {})
        ensurePoints(pending.player, pending.points, 'v0.89 delayed test bootstrap')
        if requiemDebugEnabled() then print(string.format('%s DISPATCH | setup + ensure perkPoints=%d | t=%.2f', TAG, pending.points, pending.elapsed)) end
    end

    if pending.firstSent and not pending.retrySent and pending.elapsed >= ENSURE_RETRY_DELAY then
        pending.retrySent = true
        ensurePoints(pending.player, pending.points, 'v0.89 startup ensure retry')
        if requiemDebugEnabled() then print(string.format('%s VERIFY | repeated idempotent ensure perkPoints=%d | t=%.2f', TAG, pending.points, pending.elapsed)) end
        pending = nil
    end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded, onUpdate = onUpdate } }
