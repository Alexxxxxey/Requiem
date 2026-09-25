-- Morrowind Requiem v0.96z24
-- Dedicated stealth/threat test bootstrap.
-- Compact group-awareness fixture. Three copies of the same hostile NPC are
-- enough to test one-hop SUSPICIOUS/SEARCHING propagation without an arena.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local util = require('openmw.util')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.stealthPrototype or {}).testBootstrap or {})

local EVENT_DEBUG_HOSTILE = 'Requiem_ThreatDebugHostile'
local EVENT_TEST_MESSAGE = 'Requiem_ThreatTestMessage'

local elapsed = 0.0
local spawned = false
local pendingActors = {}
local pendingElapsed = 0.0
local configured = false
local ownedTestItem = nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function valid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function playerObject()
    return world.players and world.players[1] or nil
end

local function spawnOwnedTestItem(player, ownerRecordId)
    if not valid(player) or not player.cell then return nil end

    local candidates = { 'misc_com_bottle_01', 'misc_com_cup_01', 'gold_001' }
    local item = nil
    local usedId = nil
    for _, recordId in ipairs(candidates) do
        local ok, created = pcall(world.createObject, recordId, 1)
        if ok and created then
            item = created
            usedId = recordId
            break
        end
    end
    if not item then return nil end

    pcall(item.setSaveState, item, false)
    pcall(function()
        item.owner.recordId = tostring(ownerRecordId or 'kunthar')
        item.owner.factionId = nil
        item.owner.factionRank = nil
    end)

    local forward = player.rotation * util.vector3(0, 135.0, 0)
    local side = player.rotation * util.vector3(75.0, 0, 0)
    item:teleport(player.cell, player.position + forward + side + util.vector3(0, 0, 8.0))
    if requiemDebugEnabled() then print(string.format('[Requiem:ThreatTest] owned eye target spawned | id=%s owner=%s', tostring(usedId), tostring(ownerRecordId or 'kunthar'))) end
    return item
end

local function grantItem(player, recordId, count)
    if not valid(player) then return false end
    local inv = types.Actor.inventory(player)
    if not inv then return false end
    local have = 0
    pcall(function() have = tonumber(inv:countOf(recordId)) or 0 end)
    if have >= (count or 1) then return true end
    local add = math.max(1, (count or 1) - have)
    return pcall(function() world.createObject(recordId, add):moveInto(inv) end)
end

local function grantArenaGear(player)
    local testCfg = ((balance.stealthPrototype or {}).stealthSkillTestBootstrap or {})
    local result = {
        boots = testCfg.grantTenPaceBoots ~= true or grantItem(player, 'tenpaceboots', 1),
        dagger = grantItem(player, 'steel dagger', 1),
        sword = grantItem(player, 'steel longsword', 1),
        bow = grantItem(player, 'steel longbow', 1),
        arrows = grantItem(player, 'steel arrow', 50),
        crossbow = grantItem(player, 'steel crossbow', 1),
        bolts = grantItem(player, 'iron bolt', 50),
        heavyCuirass = grantItem(player, tostring(testCfg.movementBranchHeavyArmorId or 'iron_cuirass'), 1),
    }
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ThreatTest] test gear | boots=%s dagger=%s sword=%s bow=%s arrows=%s crossbow=%s bolts=%s heavyCuirass=%s',
        tostring(result.boots), tostring(result.dagger), tostring(result.sword), tostring(result.bow),
        tostring(result.arrows), tostring(result.crossbow), tostring(result.bolts), tostring(result.heavyCuirass)
    )) end
end

local function createFirstAvailable(ids)
    for _, recordId in ipairs(ids or {}) do
        local ok, actor = pcall(world.createObject, tostring(recordId), 1)
        if ok and actor then return actor, tostring(recordId) end
    end
    return nil, nil
end

local function actorRotation(player)
    local yaw = player.rotation:getYaw()
    if cfg.facePlayer ~= false then yaw = yaw + math.pi end
    return util.transform.rotateZ(yaw)
end

local function spawnArenaActor(player, slot, entry)
    local actor, usedId = createFirstAvailable(entry.actorIds or {})
    if not actor then
        if requiemDebugEnabled() then print(string.format('[Requiem:SneakArena] SLOT %02d FAILED | label=%s | candidates=%s',
            slot, tostring(entry.label or '?'), table.concat(entry.actorIds or {}, ','))) end
        return nil
    end

    pcall(actor.setSaveState, actor, false)
    local forwardDistance = number(entry.forwardDistance, number(cfg.sneakAttackArenaForwardDistance, 1800.0))
    local sideOffset = number(entry.sideOffset, 0.0)
    local offset = player.rotation * util.vector3(sideOffset, forwardDistance, 0)
    actor:teleport(player.cell, player.position + offset, actorRotation(player))

    local item = {
        actor = actor,
        slot = slot,
        recordId = usedId,
        label = tostring(entry.label or ('slot-' .. tostring(slot))),
        testHealth = number(entry.testHealth, number(cfg.sneakAttackArenaTargetHealth, 12.0)),
    }
    if requiemDebugEnabled() then print(string.format('[Requiem:SneakArena] SLOT %02d SPAWN | %s | id=%s | side=%.0f forward=%.0f health=%.0f',
        slot, item.label, usedId, sideOffset, forwardDistance, item.testHealth)) end
    return item
end

local function spawnSneakAttackArena(player)
    local entries = cfg.sneakAttackArenaTargets or {}
    pendingActors = {}
    for i, entry in ipairs(entries) do
        local item = spawnArenaActor(player, i, entry)
        if item then table.insert(pendingActors, item) end
    end
    grantArenaGear(player)
    spawned = #pendingActors > 0
    if requiemDebugEnabled() then print(string.format('[Requiem:SneakArena] SPAWNED | %d/%d targets', #pendingActors, #entries)) end
    return spawned
end

local function spawnGroupActors(player)
    local recordId = tostring(cfg.actorId or cfg.creatureId or 'kunthar')
    pendingActors = {}
    for i, sideOffset in ipairs(cfg.groupAlertTestSideOffsets or { -700.0, 0.0, 700.0 }) do
        local actor, usedId = createFirstAvailable({ recordId })
        if actor then
            pcall(actor.setSaveState, actor, false)
            local offset = player.rotation * util.vector3(number(sideOffset, 0.0), number(cfg.spawnDistance, 1500.0), 0)
            actor:teleport(player.cell, player.position + offset, actorRotation(player))
            table.insert(pendingActors, {
                actor = actor, slot = i, recordId = usedId,
                label = 'group-alert-' .. tostring(i), testHealth = nil,
            })
        end
    end
    spawned = #pendingActors > 0
    if requiemDebugEnabled() then print(string.format('[Requiem:ThreatGroupTest] SPAWNED | %d actors at %.0f units', #pendingActors, number(cfg.spawnDistance, 1500.0))) end
    return spawned
end

local function spawnLegacyActor(player)
    local recordId = tostring(cfg.actorId or cfg.creatureId or 'kunthar')
    local actor, usedId = createFirstAvailable({ recordId })
    if not actor then return false end

    pcall(actor.setSaveState, actor, false)
    local offset = player.rotation * util.vector3(number(cfg.spawnSideOffset, 0.0), number(cfg.spawnDistance, 1800.0), 0)
    actor:teleport(player.cell, player.position + offset, actorRotation(player))
    pendingActors = {{
        actor = actor,
        slot = 1,
        recordId = usedId,
        label = 'legacy-threat-fixture',
        testHealth = nil,
    }}
    ownedTestItem = spawnOwnedTestItem(player, recordId)
    local skillTest = ((balance.stealthPrototype or {}).stealthSkillTestBootstrap or {})
    if cfg.sneakAttackArenaEnabled == true or skillTest.movementBranchAutoTest == true then grantArenaGear(player) end
    spawned = true
    if requiemDebugEnabled() then print(string.format('[Requiem:ThreatTest] spawned %s at %.0f units | response=%s',
        recordId, number(cfg.spawnDistance, 1800.0), tostring(cfg.responseProfile or 'attack_on_confirm'))) end
    return true
end

local function spawnTestActors()
    local player = playerObject()
    if not valid(player) or not player.cell then return false end
    if cfg.sneakAttackArenaEnabled == true then
        return spawnSneakAttackArena(player)
    end
    if cfg.groupAlertTestEnabled == true then
        return spawnGroupActors(player)
    end
    return spawnLegacyActor(player)
end

local function configurePendingActors(dt)
    if configured or #pendingActors == 0 then return end
    pendingElapsed = pendingElapsed + number(dt, 0.0)
    if pendingElapsed < number(cfg.configureDelaySeconds, 0.05) then return end

    local configuredCount = 0
    for _, item in ipairs(pendingActors) do
        if valid(item.actor) then
            item.actor:sendEvent(EVENT_DEBUG_HOSTILE, {
                enabled = true,
                responseProfile = tostring(cfg.responseProfile or 'attack_on_confirm'),
                testHealth = item.testHealth,
                fixtureLabel = item.label,
            })
            configuredCount = configuredCount + 1
        end
    end

    local player = playerObject()
    if valid(player) then
        local text
        if cfg.sneakAttackArenaEnabled == true then
            text = 'v0.96z24 Sneak Attack Arena enabled.'
        elseif cfg.groupAlertTestEnabled == true then
            text = 'v0.96z24: approach the middle NPC and make him hear/see you.\nSide NPCs should join SEARCHING from the shared clue, not auto-COMBAT.'
        else
            text = 'v0.96z24 stealth test fixture ready.'
        end
        player:sendEvent(EVENT_TEST_MESSAGE, { text = text })
    end

    configured = true
    if requiemDebugEnabled() then print(string.format('[Requiem:ThreatGroupTest] READY | configured=%d | group=%s arena=%s', configuredCount, tostring(cfg.groupAlertTestEnabled == true), tostring(cfg.sneakAttackArenaEnabled == true))) end
end

local function onUpdate(dt)
    if cfg.enabled ~= true then return end

    if not spawned then
        elapsed = elapsed + number(dt, 0.0)
        if elapsed >= number(cfg.spawnDelaySeconds, 1.25) then
            if not spawnTestActors() then
                elapsed = number(cfg.spawnDelaySeconds, 1.25) - 0.25
            end
        end
    else
        configurePendingActors(dt)
    end
end

local function reset()
    elapsed = 0.0
    spawned = false
    pendingActors = {}
    ownedTestItem = nil
    pendingElapsed = 0.0
    configured = false
end

local function onMovementTestDrop(data)
    local player = playerObject()
    if not valid(player) or not player.cell then return end
    local height = math.max(0.0, number(type(data) == 'table' and data.height or nil, 600.0))
    if height <= 0.0 then return end
    local ok, err = pcall(function()
        player:teleport(player.cell, player.position + util.vector3(0, 0, height), player.rotation)
    end)
    if requiemDebugEnabled() then print(string.format('[Requiem:SneakMovementTest] DROP | height=%.1f | ok=%s%s',
        height, tostring(ok), ok and '' or (' | err=' .. tostring(err)))) end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onPlayerAdded = reset,
    },
    eventHandlers = {
        RequiemSneakMovementTestDrop = onMovementTestDrop,
    },
}
