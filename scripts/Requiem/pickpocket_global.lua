---@omw-context global
-- Requiem deterministic Pickpocket authority with shared rear/reach validation.
-- Sneak+Activate is blocked; contextual entry is owned by the PLAYER interface.
-- Normal activation is untouched and opens the ordinary dialogue only.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local rules = require('scripts.Requiem.pickpocket_rules')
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
        reply(actor, 'RequiemPickpocketUseContext', {})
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

local function markStolen(player, target, recordId, count)
    I.RequiemTheft.record(player, recordId, target.recordId, count)
end

local function exactRequestedItem(target, item, requestedTier)
    if not valid(item) or not valid(item.parentContainer)
        or tostring(item.parentContainer.id) ~= tostring(target.id) then return nil, nil end
    local equipped = equippedSet(target)
    local class = rules.classify(item, equipped[tostring(item.id)] == true)
    if class and class.tier == requestedTier then return item, class end
    return nil, nil
end

local function onStealRequest(data)
    if type(data) ~= 'table' then return end
    local player, target = data.player, data.target
    if not valid(player) or player.type ~= Player or not valid(target) or target.type ~= NPC or Actor.isDead(target) then return end
    local function respond(payload)
        payload.target = target
        payload.session = data.session
        reply(player, 'RequiemPickpocketStealResult', payload)
    end
    local access = rules.accessReason(player, target, false, data.reach)
    if access then respond({ok=false, reason='access', accessReason=access}); return end
    local recordId = string.lower(tostring(data.recordId or ''))
    local requestedTier = math.max(1, math.min(3, math.floor(number(data.tier, 1))))
    local skill = math.max(0, math.min(100, number(data.skill, 0)))
    local perkTier = math.max(0, math.min(3, math.floor(number(data.perkTier, 0))))
    perkTier = rules.effectivePerkTier(perkTier,
        require('scripts.Requiem.pure_bonuses').effectMagnitude(player, 'pickpocketPerkBonus'))
    local level = targetLevel(target)
    local required = rules.requiredSkill(requestedTier, level, pickpocketExpertise(player))

    if perkTier < requestedTier then
        respond({ ok=false, reason='perk', target=target })
        return
    end
    if skill < required then
        respond({ ok=false, reason='skill', requiredSkill=required, target=target })
        return
    end

    local item, class = exactRequestedItem(target, data.item, requestedTier)
    -- A delayed click on a particular stack may not take its remaining twin.
    if not item and data.item == nil and data.session == nil then
        item, class = findStealableStack(target, recordId, requestedTier)
    end
    if not item or not class or item.count < 1 or string.lower(item.recordId) ~= recordId then
        respond({ ok=false, reason='missing', target=target })
        return
    end

    local rec = class.record or recordInfo(item)
    if rec and not class.record then class.record = rec end
    local expected, takeCount = data.expected, data.count
    -- Record-only callers have no displayed stack. Keep their existing
    -- category default; table requests always carry the selected quantity.
    if not data.item and not data.session and takeCount == nil then
        expected = item.count
        takeCount = class.takeWholeStack and item.count or 1
    end
    if expected ~= item.count or type(takeCount) ~= 'number' or takeCount % 1 ~= 0
        or takeCount < 1 or takeCount > item.count then
        respond({ok=false, reason='missing'})
        return
    end

    local moved = item
    local okSplit = true
    if takeCount < item.count then
        okSplit, moved = pcall(item.split, item, takeCount)
    end
    if not okSplit or not valid(moved) then
        respond({ ok=false, reason='split', target=target })
        return
    end

    local victimId = string.lower(tostring(target.recordId or ''))
    local okMove, moveErr = pcall(moved.moveInto, moved, Actor.inventory(player))
    if not okMove then
        if moved ~= item and valid(moved) then moved:moveInto(Actor.inventory(target)) end
        respond({ ok=false, reason='move', detail=tostring(moveErr), target=target })
        return
    end

    -- OpenMW clears ownership on inventory transfer. Restore the victim as owner.
    -- Requiem's barter bridge uses this marker to stop selling the stolen item
    -- straight back to the same merchant. OpenMW's internal stolen-item map is
    -- not exposed to Lua, so owner is our explicit provenance fallback.
    if victimId ~= '' and valid(moved) then pcall(function() moved.owner.recordId = victimId end) end

    -- Deterministic Pickpocket means an accepted Requiem gate is a successful
    -- unnoticed theft. Do not call OpenMW's probabilistic crime witness check
    -- after the deterministic gate. Shared orientation/reach is rechecked above.
    -- The item still remains stolen: owner provenance is restored above and
    -- the Requiem ownership ledger records the completed transfer.
    markStolen(player, target, recordId, takeCount)
    local seen = false
    local xp = rules.successXp(requestedTier, level)
    respond({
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
        if requiemDebugEnabled() then print(string.format('%sSTEAL_OK|target=%s|record=%s|count=%d|tier=%d|skill=%.0f|required=%d|seen=false|crime=none|stolenLedger=Requiem|equipped=%s|xp=%.2f',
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
    engineHandlers = { onLoad=function() playerStealth=nil end },
    eventHandlers = {
        RequiemPlayerStealthProfileUpdate = function(data)
            if type(data) == 'table' then playerStealth = data end
        end,
        RequiemPickpocketSteal = onStealRequest,
        RequiemPickpocketTestPopulate = onTestPopulate,
        RequiemPickpocketTestRequest = onTestRequest,
    },
}
