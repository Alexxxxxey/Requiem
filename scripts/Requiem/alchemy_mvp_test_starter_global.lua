---@omw-context global
-- Dedicated v0.96z80zq startup fixture for the minimal Alchemy loop.
-- Player-local setup is deliberately delayed: onPlayerAdded can precede PLAYER script registration.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local cfg = ((balance.alchemyMvp or {}).testBootstrap or {})
local Actor = types.Actor
local TAG = '[Requiem:AlchemyMVPTest] '
local FIRST_DISPATCH_DELAY = 0.45

local pending = nil

local function ensure(inv, id, target)
    local have = tonumber(inv:countOf(id)) or 0
    if have >= target then return 0 end
    local add = target - have
    local ok, object = pcall(world.createObject, id, add)
    if not ok or not object then
        if requiemDebugEnabled() then print(string.format('%sSKIP MISSING RECORD | id=%s | error=%s', TAG, tostring(id), tostring(object))) end
        return 0
    end
    local moved = pcall(object.moveInto, object, inv)
    if not moved then
        pcall(object.remove, object)
        return 0
    end
    return add
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end
    local added = 0
    local mortars = cfg.mortars or { cfg.mortarId or 'apparatus_a_mortar_01' }
    for _, id in ipairs(mortars) do added = added + ensure(inv, tostring(id), 1) end
    for _, id in ipairs(cfg.laboratoryApparatus or {}) do added = added + ensure(inv, tostring(id), 1) end
    for _, id in ipairs(cfg.ingredients or {}) do
        added = added + ensure(inv, tostring(id), math.max(1, math.floor(tonumber(cfg.ingredientCount) or 6)))
    end
    local potionCount = math.max(1, math.floor(tonumber(cfg.catalogPotionCount) or 1))
    for _, id in ipairs(cfg.catalogPotions or {}) do
        added = added + ensure(inv, tostring(id), potionCount)
    end
    pending = {
        player = player,
        elapsed = 0.0,
        skill = tonumber(cfg.setAlchemySkill) or 100,
    }
    if requiemDebugEnabled() then print(string.format('%sQUEUED | v0.96z80zv | added=%d | mortar=%s | ingredients=%d | player setup delayed %.2fs',
        TAG, added, tostring(cfg.mortarId), #(cfg.ingredients or {}), FIRST_DISPATCH_DELAY)) end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + (tonumber(dt) or 0.0)
    if pending.elapsed < FIRST_DISPATCH_DELAY then return end

    pending.player:sendEvent('RequiemAlchemyMvpTestSetup', { skill = pending.skill })
    pending.player:sendEvent('RequiemEnsurePerkPoints', { target = math.max(0, math.floor(tonumber(cfg.ensurePerkPoints) or 4)), source = 'Alchemy v0.96z80zv test' })
    if requiemDebugEnabled() then print(string.format('%sREADY | v0.96z80zv | Alchemy=%d | mortars=%d | perkPoints>=%d | t=%.2f', TAG, pending.skill, #(cfg.mortars or {}), math.max(0, math.floor(tonumber(cfg.ensurePerkPoints) or 4)), pending.elapsed)) end
    pending = nil
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded, onUpdate = onUpdate } }
