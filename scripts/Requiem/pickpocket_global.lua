---@omw-context global
-- Morrowind Requiem v0.96z80c deterministic Pickpocket authority with victim detection.
-- TES-style entry: Sneak+Activate intercepts the NPC and opens Requiem Pickpocket.
-- Normal activation is untouched and opens the ordinary dialogue only.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local rules = require('scripts.Requiem.pickpocket_rules')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local pure = require('scripts.Requiem.pure_bonuses')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local cfg = ((balance.perks or {}).pickpocket or {})
local TAG = '[Requiem:Pickpocket] '

local playerStealth = nil
local activationInstalled = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function pickpocketExpertise(actor)
    if not pure or type(pure.effectMagnitude) ~= 'function' then return 0 end
    return math.max(0, math.floor(number(pure.effectMagnitude(actor, 'pickpocketExpertise'), 0)))
end

local function valid(o)
    return o and o.isValid and o:isValid()
end

local function reply(player, eventName, data)
    if valid(player) then pcall(player.sendEvent, player, eventName, data or {}) end
end

local function targetLevel(target)
    local ok, stat = pcall(Actor.stats.level, target)
    if not ok or not stat then return 1 end
    return math.max(1, math.floor(number(stat.current, 1)))
end

local function equippedSet(target)
    local out = {}
    local ok, equipment = pcall(Actor.getEquipment, target)
    if not ok or type(equipment) ~= 'table' then return out end
    for _, item in pairs(equipment) do
        if valid(item) then out[tostring(item.id)] = true end
    end
    return out
end

local function recordInfo(item)
    if not valid(item) or not item.type or type(item.type.record) ~= 'function' then return nil end
    local ok, rec = pcall(item.type.record, item)
    return ok and rec or nil
end

local function activationHandler(object, actor)
    if cfg.enabled == false then return end
    if not valid(actor) or actor.type ~= Player or not valid(object) or object.type ~= NPC or Actor.isDead(object) then return end

    if playerStealth and playerStealth.sneaking == true then
        reply(actor, 'RequiemPickpocketActivation', { target = object, source = 'sneak' })
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. 'ACTIVATION_INTERCEPT|target=' .. tostring(object.recordId)) end end
        return false
    end

    -- Normal activation is untouched: let the engine open ordinary Dialogue.
end

local function installActivationHook()
    if activationInstalled then return end
    if not I.Activation or type(I.Activation.addHandlerForType) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. 'ACTIVATION_HOOK_FAIL|reason=I.Activation unavailable') end
        return
    end
    local ok, err = pcall(I.Activation.addHandlerForType, NPC, activationHandler)
    activationInstalled = ok
    if requiemDebugEnabled() then print(TAG .. 'ACTIVATION_HOOK|npc=' .. tostring(ok) .. (ok and '' or ('|error=' .. tostring(err)))) end
end

local function findStealableStack(target, recordId, requestedTier)
    local inventory = Actor.inventory(target)
    if not inventory then return nil, nil end
    local equipment = equippedSet(target)
    local ok, stacks = pcall(function() return inventory:findAll(recordId) end)
    if not ok or stacks == nil then return nil, nil end
    -- Prefer unequipped copies. Tier III jewelry may fall back to the equipped copy.
    local equippedFallback, equippedClass = nil, nil
    for _, item in ipairs(stacks) do
        if valid(item) then
            local isEquipped = equipment[tostring(item.id)] == true
            local class = rules.classify(item, isEquipped)
            if class and class.tier == requestedTier then
                if not isEquipped then return item, class end
                if class.category == 'ring' or class.category == 'amulet' then
                    equippedFallback, equippedClass = item, class
                end
            end
        end
    end
    return equippedFallback, equippedClass
end

local function markStolenForInventoryExtender(player, target, recordId, count)
    if not valid(player) or not valid(target) then return end
    local victimId = string.lower(tostring(target.recordId or ''))
    if victimId == '' or string.lower(tostring(recordId or '')) == 'gold_001' then return end
    pcall(player.sendEvent, player, 'IE_StoleItem', {
        recordId = tostring(recordId or ''),
        count = math.max(1, math.floor(number(count, 1))),
        victim = { recordId = victimId },
    })
end

local function exactRequestedItem(target, item, requestedTier)
    if not valid(item) or not valid(item.parentContainer)
        or tostring(item.parentContainer.id) ~= tostring(target.id) then return nil, nil end
    local equipped = equippedSet(target)
    local class = rules.classify(item, equipped[tostring(item.id)] == true)
    if class and class.tier == requestedTier then return item, class end
    return nil, nil
end

local function itemCrimeValue(class, takeCount)
    local rec = class and class.record or nil
    local value = rec and number(rec.value, 0) or 0
    if rec then
        local okRq, rqValue = pcall(equipmentStats.getRequiemValue, rec)
        if okRq and rqValue ~= nil and number(rqValue, 0) > 0 then value = number(rqValue, value) end
    end
    if class and class.category == 'gold' then value = 1 end
    return math.max(1, math.floor(value * math.max(1, number(takeCount, 1))))
end

local function targetName(target)
    local ok, rec = pcall(NPC.record, target)
    return ok and rec and tostring(rec.name or target.recordId or '?') or tostring(target.recordId or '?')
end

local function commitCaughtPickpocket(player, target, value)
    if not I.Crimes or type(I.Crimes.commitCrime) ~= 'function' then
        return false, false, 'crime-interface-unavailable'
    end
    local offense = Player.OFFENSE_TYPE and Player.OFFENSE_TYPE.Theft
    if offense == nil then return false, false, 'theft-offense-unavailable' end
    local ok, result = pcall(I.Crimes.commitCrime, player, {
        type = offense,
        arg = math.max(1, math.floor(number(value, 1))),
        victim = target,
        victimAware = true,
    })
    return ok, ok and result and result.wasCrimeSeen == true or false, ok and '' or tostring(result)
end

local function onStealRequest(data)
    if type(data) ~= 'table' then return end
    local player, target = data.player, data.target
    if not valid(player) or player.type ~= Player or not valid(target) or target.type ~= NPC or Actor.isDead(target) then return end
    local recordId = string.lower(tostring(data.recordId or ''))
    local requestedTier = math.max(1, math.min(3, math.floor(number(data.tier, 1))))
    local skill = math.max(0, math.min(100, number(data.skill, 0)))
    local perkTier = math.max(0, math.min(3, math.floor(number(data.perkTier, 0))))
    local level = targetLevel(target)
    local required = rules.requiredSkill(requestedTier, level, pickpocketExpertise(player))

    if perkTier < requestedTier then
        reply(player, 'RequiemPickpocketStealResult', { ok=false, reason='perk', target=target })
        return
    end
    if skill < required then
        reply(player, 'RequiemPickpocketStealResult', { ok=false, reason='skill', requiredSkill=required, target=target })
        return
    end

    local item, class = exactRequestedItem(target, data.item, requestedTier)
    if not item then item, class = findStealableStack(target, recordId, requestedTier) end
    if not item or not class then
        reply(player, 'RequiemPickpocketStealResult', { ok=false, reason='missing', target=target })
        return
    end

    local rec = class.record or recordInfo(item)
    if rec and not class.record then class.record = rec end
    local stackCount = math.max(1, math.floor(number(item.count, 1)))
    local takeCount = class.takeWholeStack == true and stackCount or 1

    if data.detectedByTarget == true then
        local value = itemCrimeValue(class, takeCount)
        local crimeOk, crimeSeen, crimeErr = commitCaughtPickpocket(player, target, value)
        reply(player, 'RequiemPickpocketStealResult', {
            ok = false,
            reason = 'caught',
            target = target,
            targetName = targetName(target),
            recordId = recordId,
            tier = requestedTier,
            crimeValue = value,
            crimeSeen = crimeSeen,
        })
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%sCAUGHT|target=%s|record=%s|tier=%d|skill=%.0f|required=%d|awareness=%.1f|visual=%s|crimeValue=%d|crimeCommitted=%s|crimeSeen=%s|error=%s',
                TAG, tostring(target.recordId or ''), recordId, requestedTier, skill, required,
                number(data.detectionScore, 0.0), tostring(data.detectionVisualContact == true), value,
                tostring(crimeOk), tostring(crimeSeen), tostring(crimeErr or ''))) end
        end
        return
    end

    local moved = item
    local okSplit = true
    if takeCount < stackCount then
        okSplit, moved = pcall(item.split, item, takeCount)
    end
    if not okSplit or not valid(moved) then
        reply(player, 'RequiemPickpocketStealResult', { ok=false, reason='split', target=target })
        return
    end

    local victimId = string.lower(tostring(target.recordId or ''))
    local okMove, moveErr = pcall(moved.moveInto, moved, Actor.inventory(player))
    if not okMove then
        reply(player, 'RequiemPickpocketStealResult', { ok=false, reason='move', detail=tostring(moveErr), target=target })
        return
    end

    -- OpenMW clears ownership on inventory transfer. Restore the victim as owner.
    -- Requiem's barter bridge uses this marker to stop selling the stolen item
    -- straight back to the same merchant. OpenMW's internal stolen-item map is
    -- not exposed to Lua, so owner is our explicit provenance fallback.
    if victimId ~= '' and valid(moved) then pcall(function() moved.owner.recordId = victimId end) end

    -- Deterministic Pickpocket means an accepted Requiem gate is a successful
    -- unnoticed theft. Do not call OpenMW's probabilistic crime witness check
    -- after the deterministic gate; entry itself is restricted to Sneak+Activate.
    -- The item still remains stolen: owner provenance is restored above and
    -- Inventory Extender's stolen-item ledger is updated explicitly.
    markStolenForInventoryExtender(player, target, recordId, takeCount)
    local seen = false
    local xp = rules.successXp(requestedTier, level)
    reply(player, 'RequiemPickpocketStealResult', {
        ok = true,
        target = target,
        recordId = recordId,
        name = tostring((rec and rec.name) or recordId),
        count = takeCount,
        tier = requestedTier,
        xp = xp,
        seen = seen,
        source = tostring(data.source or 'unknown'),
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%sSTEAL_OK|target=%s|record=%s|count=%d|tier=%d|skill=%.0f|required=%d|seen=false|crime=none|stolenLedger=IE|equipped=%s|xp=%.2f',
            TAG, victimId, recordId, takeCount, requestedTier, skill, required, tostring(class.equipped == true), xp)) end
    end
end

local function populateTestTarget(target)
    if not valid(target) or target.type ~= NPC then return false end
    local inventory = Actor.inventory(target)
    if not inventory then return false end
    local testItems = {
        { id='gold_001', count=50 },
        { id='pick_apprentice_01', count=2 },
        { id='p_restore_health_s', count=1 },
        { id='ingred_diamond_01', count=1 },
        { id='common_ring_01', count=1 },
        { id='steel longsword', count=1 },
    }
    local added, failed = 0, 0
    for _, row in ipairs(testItems) do
        local ok, obj = pcall(world.createObject, row.id, row.count)
        if ok and obj then
            local moved = pcall(obj.moveInto, obj, inventory)
            if moved then
                added = added + 1
                pcall(function() obj.owner.recordId = string.lower(tostring(target.recordId or '')) end)
            else
                failed = failed + 1
            end
        else
            failed = failed + 1
        end
    end
    if requiemDebugEnabled() then print(string.format('%sTEST_POPULATE|target=%s|added=%d|failed=%d|items=gold,picks,potion,diamond,ring,blocked-weapon',
        TAG, tostring(target.recordId), added, failed)) end
    return true
end

local function onTestPopulate(data)
    if type(data) ~= 'table' then return end
    populateTestTarget(data.target)
end

local function onTestRequest(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    if not valid(player) or player.type ~= Player then return end

    local chosen = nil
    for _, actor in ipairs(world.activeActors or {}) do
        if valid(actor) and actor.type == NPC and not Actor.isDead(actor)
            and string.lower(tostring(actor.recordId or '')) == 'mebestian ence' then
            chosen = actor
            break
        end
    end
    if not chosen then
        for _, actor in ipairs(world.activeActors or {}) do
            if valid(actor) and actor.type == NPC and not Actor.isDead(actor) then
                chosen = actor
                break
            end
        end
    end

    if chosen and populateTestTarget(chosen) then
        reply(player, 'RequiemPickpocketTestTargetReady', { target=chosen, targetName=tostring((NPC.record(chosen) and NPC.record(chosen).name) or chosen.recordId or '?') })
    else
        if requiemDebugEnabled() then print(TAG .. 'TEST_POPULATE_FAIL|reason=no-active-npc') end
    end
end

installActivationHook()

return {
    eventHandlers = {
        RequiemPlayerStealthProfileUpdate = function(data)
            if type(data) == 'table' then playerStealth = data end
        end,
        RequiemPickpocketSteal = onStealRequest,
        RequiemPickpocketTestPopulate = onTestPopulate,
        RequiemPickpocketTestRequest = onTestRequest,
    },
}
