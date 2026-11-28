---@omw-context global
-- Morrowind Requiem v0.96z63 HIDDEN TRAPS virtualization authority.
--
-- Native OpenMW tooltips reveal traps whenever a real trap spell is attached to
-- a door/container. Blanking sTrapped only hides the word and leaves the row.
-- z46 virtualizes *undetected* traps instead:
--   * on activation of a trapped lockable, remember its trap spell and clear it;
--   * while hidden, native tooltip has no trap row at all;
--   * probe detection restores the real native trap spell so detected traps are visible;
--   * a sufficient Probe reveals the trap; a Lockpick then disarms it through
--     Requiem's normal lockpicking minigame;
--   * while an object is locked, normal activation may safely pick only the lock;
--     the trap remains armed and does not fire until the object is actually opened;
--   * normal activation of an unlocked trapped object restores/preserves the native
--     spell, so the real trap fires whether or not it was previously detected.
-- Probe inspection/disarm requests are issued by the player script; global
-- authority writes probe condition, owns hidden/revealed state, and restores
-- an undetected native trap before normal activation.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Item = types.Item
local LOCKABLE = types.Lockable
local Probe = types.Probe
local Player = types.Player
local rules = require('scripts.Requiem.security_rules')

local cfg = (((balance or {}).security or {}).hiddenTraps or {})
local TAG = '[Requiem:HiddenTraps] '
local STATE_VERSION = 5

-- object.id -> trap spell id
local hidden = {}
local revealed = {}
-- Sparse persistent set: references the player has already opened or whose trap
-- was successfully disarmed.  Contextual inspection should never be offered
-- again for these references.
local knownSafe = {}
-- Test-arena-only per-reference tier override. Real world traps never need this;
-- it exists solely so the debug arena can cover Tier V even though the loaded
-- vanilla trap_* catalog currently has no natural >60-cost spell.
local testTierOverrides = {}

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function trapSpellCost(id)
    id = tostring(id or '')
    if id == '' or not core.magic or not core.magic.spells or not core.magic.spells.records then return nil end
    local ok, spell = pcall(function() return core.magic.spells.records[id] end)
    if not ok or not spell then return nil end
    return tonumber(spell.cost)
end

local function objectId(object)
    if not object then return '' end
    return tostring(object.id or '')
end

local function trapId(trap)
    if not trap then return '' end
    return lower(trap.id or trap.recordId or '')
end

local function isLockable(object)
    if not object or not object:isValid() then return false end
    local ok, result = pcall(LOCKABLE.objectIsInstance, object)
    return ok and result == true
end

local function getTrap(object)
    if not isLockable(object) then return nil end
    local ok, trap = pcall(LOCKABLE.getTrapSpell, object)
    if not ok then return nil end
    return trap
end

local function setTrap(object, id)
    if not isLockable(object) then return false end
    id = lower(id)
    if id == '' then return false end
    local ok, err = pcall(LOCKABLE.setTrapSpell, object, id)
    if not ok and cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSET TRAP FAILED | object=%s | objectId=%s | trap=%s | %s',
            TAG,
            tostring(object.recordId or '?'),
            objectId(object),
            id,
            tostring(err))) end
    end
    if not ok then return false end
    return trapId(getTrap(object)) == id
end

-- OpenMW 0.51 documents the empty string as the way to remove a trap, but the
-- stable f4bec414 build used by the test setup throws "Spell 'Empty{}' not found"
-- for that call. Try nil first (the engine represents empty RefIds as nil in Lua)
-- and verify by reading the trap back. Empty-string is retained only as a
-- compatibility fallback. A clear is NEVER reported as successful unless
-- getTrapSpell confirms that the native trap is actually gone.
local function clearTrap(object)
    if not isLockable(object) then return false, 'not-lockable' end
    local oid = objectId(object)
    local recordId = tostring(object.recordId or '?')

    local methods = {
        {
            name = 'nil',
            call = function() return LOCKABLE.setTrapSpell(object, nil) end,
        },
        {
            name = 'empty-string',
            call = function() return LOCKABLE.setTrapSpell(object, '') end,
        },
    }

    local errors = {}
    for _, method in ipairs(methods) do
        local ok, err = pcall(method.call)
        local after = trapId(getTrap(object))
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sCLEAR TRY | object=%s | objectId=%s | method=%s | call=%s | trapAfter=%s%s',
                TAG,
                recordId,
                oid,
                method.name,
                tostring(ok),
                after == '' and '<none>' or after,
                ok and '' or (' | err=' .. tostring(err)))) end
        end
        if ok and after == '' then
            return true, method.name
        end
        errors[#errors + 1] = method.name .. ':' .. tostring(err or ('trapAfter=' .. after))
    end
    return false, table.concat(errors, '; ')
end

local function sendState(player, id, trap, state)
    if not player or not player:isValid() then return end
    local oid = tostring(id or '')
    player:sendEvent('RequiemHiddenTrapStateSync', {
        objectId = oid,
        trapId = lower(trap),
        state = tostring(state or ''), -- hidden / revealed / clear
        testTierOverride = tonumber(testTierOverrides[oid]),
    })
end

local function broadcastState(id, trap, state)
    for _, player in ipairs(world.players or {}) do
        sendState(player, id, trap, state)
    end
end

local function markKnownSafe(object, reason)
    if not isLockable(object) then return end
    local oid = objectId(object)
    if oid == '' or knownSafe[oid] == true then return end
    knownSafe[oid] = true
    broadcastState(oid, '', 'safe')
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sKNOWN SAFE | object=%s | objectId=%s | reason=%s',
            TAG, tostring(object.recordId or '?'), oid, tostring(reason or '?'))) end
    end
end

local function setTestTierOverride(object, value)
    local test = cfg.testBootstrap or {}
    if test.enabled ~= true or not isLockable(object) then return end
    local oid = objectId(object)
    if oid == '' then return end
    local tier = math.floor(tonumber(value) or 0)
    if tier >= 1 and tier <= 5 then
        testTierOverrides[oid] = tier
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sTEST TIER OVERRIDE | object=%s | objectId=%s | tier=%d',
                TAG, tostring(object.recordId or '?'), oid, tier)) end
        end
    end
end

local function trapTierForObject(object, id, cost)
    local oid = objectId(object)
    local forced = tonumber(testTierOverrides[oid])
    if forced and forced >= 1 and forced <= 5 then return math.floor(forced) end
    return rules.trapTierForSpellCost(cost or trapSpellCost(id) or 0.0, id)
end

local function hideNativeTrap(object, id)
    if cfg.enabled ~= true or cfg.virtualizeNativeTrap == false then return false end
    if not isLockable(object) then return false end

    local oid = objectId(object)
    if oid == '' then return false end

    local current = getTrap(object)
    local currentId = trapId(current)
    id = lower(id)
    if id == '' then id = currentId end
    if id == '' then return false end

    -- A revealed trap is intentionally native again and must remain visible.
    if revealed[oid] == id then return false end

    -- If the native spell is already absent (e.g. a restored hidden state), the
    -- virtual state can be re-published immediately. Otherwise clear it and only
    -- commit hidden state after verification.
    local cleared, method = true, 'already-clear'
    if currentId ~= '' then
        cleared, method = clearTrap(object)
    end

    if not cleared then
        hidden[oid] = nil
        revealed[oid] = nil
        testTierOverrides[oid] = nil
        broadcastState(oid, id, 'unsupported')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sVIRTUALIZE FAILED | object=%s | objectId=%s | trap=%s | nativeTrap=%s | reason=%s',
                TAG,
                tostring(object.recordId or '?'),
                oid,
                id,
                trapId(getTrap(object)) ~= '' and trapId(getTrap(object)) or '<none>',
                tostring(method))) end
        end
        return false
    end

    hidden[oid] = id
    revealed[oid] = nil
    broadcastState(oid, id, 'hidden')

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sVIRTUALIZE VERIFIED | object=%s | objectId=%s | trap=%s | trapSpellCost=%s | clearMethod=%s | nativeTrap=%s',
            TAG,
            tostring(object.recordId or '?'),
            oid,
            id,
            tostring(trapSpellCost(id) or '?'),
            tostring(method),
            trapId(getTrap(object)) == '' and '<none>' or trapId(getTrap(object)))) end
    end
    return true
end

local function revealNativeTrap(object, expectedId)
    if not isLockable(object) then return false end
    local oid = objectId(object)
    if oid == '' then return false end

    local id = lower(hidden[oid] or expectedId)
    if id == '' then
        id = trapId(getTrap(object))
    end
    if id == '' then return false end

    if not setTrap(object, id) then return false end
    hidden[oid] = nil
    revealed[oid] = id
    broadcastState(oid, id, 'revealed')

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sREVEAL | object=%s | objectId=%s | trap=%s | nativeTrap=restored',
            TAG, tostring(object.recordId or '?'), oid, id)) end
    end
    return true
end

local function clearStateForObject(object, reason)
    local oid = objectId(object)
    if oid == '' then return end
    local previous = hidden[oid] or revealed[oid] or ''
    hidden[oid] = nil
    revealed[oid] = nil
    testTierOverrides[oid] = nil
    broadcastState(oid, previous, 'clear')
    if cfg.debugLogging ~= false and previous ~= '' then
        if requiemDebugEnabled() then print(string.format('%sSTATE CLEAR | object=%s | objectId=%s | trap=%s | reason=%s',
            TAG, tostring(object and object.recordId or '?'), oid, previous, tostring(reason or '?'))) end
    end
end

local function onObjectActive(object)
    if cfg.enabled ~= true or cfg.virtualizeNativeTrap == false then return end
    if not isLockable(object) then return end

    local oid = objectId(object)
    if oid == '' then return end
    local current = getTrap(object)
    local currentId = trapId(current)

    -- State restored from a save: hidden trap may already be physically cleared.
    if hidden[oid] and hidden[oid] ~= '' then
        if currentId ~= '' then
            local ok = clearTrap(object)
            if not ok then
                local id = hidden[oid]
                hidden[oid] = nil
                broadcastState(oid, id, 'unsupported')
                return
            end
        end
        broadcastState(oid, hidden[oid], 'hidden')
        return
    end

    -- Detected trap stays native and visible. If it was disarmed while inactive,
    -- prune the stale revealed state.
    if revealed[oid] and revealed[oid] ~= '' then
        if currentId == revealed[oid] then
            broadcastState(oid, revealed[oid], 'revealed')
        elseif currentId == '' then
            clearStateForObject(object, 'revealed trap no longer exists')
        else
            -- Trap was replaced with another spell; treat it as a new unknown trap.
            revealed[oid] = nil
            hideNativeTrap(object, currentId)
        end
        return
    end

    if currentId ~= '' then
        hideNativeTrap(object, currentId)
    end
end

local function syncAllToPlayer(player)
    if not player or not player:isValid() then return end
    for oid, id in pairs(hidden) do sendState(player, oid, id, 'hidden') end
    for oid, id in pairs(revealed) do sendState(player, oid, id, 'revealed') end
    for oid in pairs(knownSafe) do sendState(player, oid, '', 'safe') end
end

local function requestSync(data)
    local player = type(data) == 'table' and data.player or nil
    if not player or not player:isValid() then
        player = world.players and world.players[1] or nil
    end
    syncAllToPlayer(player)
end

local function requestHide(data)
    if cfg.enabled ~= true or cfg.virtualizeNativeTrap == false then return end
    if type(data) ~= 'table' then return end
    local object = data.object
    if not isLockable(object) then return end
    if data.testTierOverride ~= nil then setTestTierOverride(object, data.testTierOverride) end
    local native = getTrap(object)
    local id = trapId(native)
    if id ~= '' then hideNativeTrap(object, id) end
end

local function requestReveal(data)
    if cfg.enabled ~= true then return end
    if type(data) ~= 'table' then return end
    local object = data.object
    if not isLockable(object) then return end
    revealNativeTrap(object, data.trapId)
end

local function consumeProbeUseFallback(data)
    if cfg.enabled ~= true or cfg.consumeProbeUseOnInspection == false then return end
    if type(data) ~= 'table' then return end
    local player = data.player
    if not player or not player:isValid() then return end

    local probe = data.probe
    if not types.Player.objectIsInstance(player)
        or not require('scripts.Requiem.security_tools').carried(player, probe, 'probe') then return end
    if data.recordId and lower(probe.recordId) ~= lower(data.recordId) then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sCONSUME GLOBAL FAILED | probe changed | expected=%s actual=%s',
                TAG, tostring(data.recordId), tostring(probe.recordId))) end
        end
        return
    end

    local okRecord, record = pcall(Probe.record, probe)
    local maxUses = okRecord and record and math.max(0.0, tonumber(record.maxCondition) or 0.0) or 0.0
    local okData, itemData = pcall(Item.itemData, probe)
    if not okData or not itemData then
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'CONSUME GLOBAL FAILED | missing itemData') end end
        return
    end

    local before = tonumber(itemData.condition)
    if before == nil or before < 0 then before = maxUses end
    before = math.max(0.0, before or 0.0)
    if before <= 0.0001 then return end
    local amount = math.max(0.0, tonumber(data.amount) or 1.0)
    if amount <= 0 or before + 0.0001 < amount then return end
    local target = math.max(0.0, before - amount)

    if target <= 0.0001 then
        local okRemove, err = pcall(function() probe:remove(1) end)
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sCONSUME GLOBAL DIRECT | probe=%s | %.3f -> destroyed | amount=%.3f | verified=%s%s',
                TAG, tostring(probe.recordId or '?'), before, amount, tostring(okRemove), okRemove and '' or (' | ' .. tostring(err)))) end
        end
        return
    end

    -- Native hand equip used to split stacks. Independent selection must wear
    -- only one copy as well; return the untouched remainder to the inventory.
    local okWrite, err = pcall(function()
        local remainder = probe.count > 1 and probe:split(probe.count - 1) or nil
        itemData = Item.itemData(probe)
        itemData.condition = target
        if remainder then remainder:moveInto(Actor.inventory(player)) end
    end)
    local after = nil
    if okWrite then
        local okVerify, verifyData = pcall(Item.itemData, probe)
        if okVerify and verifyData then after = tonumber(verifyData.condition) end
    end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCONSUME GLOBAL DIRECT | probe=%s | %.3f -> %s | amount=%.3f | target=%.3f | verified=%s%s',
            TAG,
            tostring(probe.recordId or '?'),
            before,
            tostring(after),
            amount,
            target,
            tostring(okWrite and after ~= nil and math.abs(after - target) < 0.001),
            okWrite and '' or (' | ' .. tostring(err)))) end
    end
end


local function offerLockpickDisarm(player, object, expectedId, source)
    if not player or not player:isValid() or not isLockable(object) then return false end
    local oid = objectId(object)
    local id = lower(revealed[oid] or trapId(getTrap(object)) or expectedId)
    if id == '' then return false end

    local cost = trapSpellCost(id)
    local tier = trapTierForObject(object, id, cost)
    player:sendEvent('RequiemSecurityTrapDisarmOffer', {
        object = object,
        trapId = id,
        trapCost = cost or 0.0,
        tier = tier,
    })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sLOCKPICK DISARM OFFER | source=%s | object=%s | objectId=%s | trap=%s | spellCost=%s | tier=%d',
            TAG, tostring(source or '?'), tostring(object.recordId or '?'), oid, id, tostring(cost or '?'), tier)) end
    end
    return true
end

local function requestLockpickDisarm(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local player = data.player
    local object = data.object
    if not player or not player:isValid() or not isLockable(object) then return end

    local oid = objectId(object)
    local expectedId = lower(data.trapId)
    local actualId = lower(revealed[oid] or trapId(getTrap(object)) or hidden[oid])

    -- Only a real matching armed trap may enter disarming. This event is emitted
    -- only from the Probe-use path; normal activation never comes through here.
    if actualId == '' or (expectedId ~= '' and actualId ~= expectedId) then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sLOCKPICK DISARM REQUEST BLOCKED | object=%s | expected=%s | actual=%s | reason=no-matching-armed-trap',
                TAG, tostring(object.recordId or '?'), expectedId, actualId)) end
        end
        return
    end

    offerLockpickDisarm(player, object, actualId, 'probe-use')
end

local function lockpickDisarmStateCleared(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local object = data.object
    if not isLockable(object) then return end
    local oid = objectId(object)
    local id = lower(revealed[oid] or hidden[oid] or data.trapId)
    hidden[oid] = nil
    revealed[oid] = nil
    testTierOverrides[oid] = nil
    broadcastState(oid, id, 'clear')
    markKnownSafe(object, 'trap-disarmed')
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sLOCKPICK DISARM STATE CLEAR | object=%s | objectId=%s | trap=%s',
            TAG, tostring(object.recordId or '?'), oid, id)) end
    end
end

local function activationRestore(object, actor)
    if cfg.enabled ~= true or cfg.virtualizeNativeTrap == false then return end
    if not isLockable(object) then return end
    local oid = objectId(object)

    local isPlayer = actor and actor:isValid() and actor.type == Player
    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    locked = okLocked and locked == true

    -- z74z interaction order:
    --   1) A lock can be picked safely while the trap remains armed.
    --   2) Unlocking does NOT activate/open the container.
    --   3) Only a later activation of the already-unlocked object may spring the trap.
    -- Probe use is the only path that starts Requiem's disarm minigame.
    -- Therefore never restore/consume/block a player's trap activation while the
    -- object is still locked; the lockpicking handler registered after this one
    -- gets the activation and removes only the lock.
    if isPlayer and locked then
        if cfg.debugLogging ~= false then
            local known = lower(revealed[oid])
            local hiddenId = lower(hidden[oid])
            local id = known ~= '' and known or hiddenId
            if id ~= '' then
                if requiemDebugEnabled() then print(string.format('%sACTIVATE LOCK-FIRST | object=%s | objectId=%s | trap=%s | detected=%s | locked=true | trap remains armed',
                    TAG, tostring(object.recordId or '?'), oid, id, tostring(known ~= ''))) end
            end
        end
        return
    end

    -- Reaching native activation while unlocked means the player is actually
    -- opening/using this reference.  Remember that sparse fact in the save so
    -- the convenience HUD never asks to inspect the same door/container again.
    if isPlayer then markKnownSafe(object, 'opened') end

    -- A detected trap is already physically restored for tooltip visibility.
    -- Normal activation of an unlocked object must be allowed through unchanged:
    -- the container/door opens and the native trap fires. Detection is knowledge,
    -- not protection. Disarming is requested only by attacking with a Probe.
    local revealedId = lower(revealed[oid])
    if revealedId ~= '' then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sACTIVATE PASS-THROUGH | object=%s | objectId=%s | trap=%s | actor=%s | detected=true | locked=false | native trap may fire',
                TAG,
                tostring(object.recordId or '?'),
                oid,
                revealedId,
                tostring(actor and actor.recordId or '?'))) end
        end
        return
    end

    local id = lower(hidden[oid])
    if id == '' then return end

    -- Undetected + unlocked: restore the original native spell immediately and
    -- allow normal activation so the real trap fires when the object is opened.
    if setTrap(object, id) then
        hidden[oid] = nil
        revealed[oid] = nil
        testTierOverrides[oid] = nil
        broadcastState(oid, id, 'clear')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sACTIVATE RESTORE | object=%s | objectId=%s | trap=%s | actor=%s | detected=false | locked=false | native activation continues',
                TAG,
                tostring(object.recordId or '?'),
                oid,
                id,
                tostring(actor and actor.recordId or '?'))) end
        end
    end

    -- nil => never block built-in activation.
end

local activationInstalled = false
local function installActivationHooks()
    if activationInstalled then return end
    if not I.Activation or type(I.Activation.addHandlerForType) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. 'ACTIVATION HOOK FAILED | I.Activation unavailable') end
        return
    end

    local okContainer, errContainer = pcall(I.Activation.addHandlerForType, types.Container, activationRestore)
    local okDoor, errDoor = pcall(I.Activation.addHandlerForType, types.Door, activationRestore)
    activationInstalled = okContainer or okDoor

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sACTIVATION HOOK | container=%s%s | door=%s%s',
            TAG,
            tostring(okContainer), okContainer and '' or (':' .. tostring(errContainer)),
            tostring(okDoor), okDoor and '' or (':' .. tostring(errDoor)))) end
    end
end

local function onSave()
    local hiddenRows, revealedRows, safeRows, overrideRows = {}, {}, {}, {}
    for oid, id in pairs(hidden) do
        if tostring(oid) ~= '' and lower(id) ~= '' then
            hiddenRows[#hiddenRows + 1] = { objectId = tostring(oid), trapId = lower(id) }
        end
    end
    for oid, id in pairs(revealed) do
        if tostring(oid) ~= '' and lower(id) ~= '' then
            revealedRows[#revealedRows + 1] = { objectId = tostring(oid), trapId = lower(id) }
        end
    end
    for oid, yes in pairs(knownSafe) do
        if yes == true and tostring(oid) ~= '' then
            safeRows[#safeRows + 1] = { objectId = tostring(oid) }
        end
    end
    for oid, tier in pairs(testTierOverrides) do
        tier = math.floor(tonumber(tier) or 0)
        if tostring(oid) ~= '' and tier >= 1 and tier <= 5 then
            overrideRows[#overrideRows + 1] = { objectId = tostring(oid), tier = tier }
        end
    end
    return { version = STATE_VERSION, hidden = hiddenRows, revealed = revealedRows, knownSafe = safeRows, testTierOverrides = overrideRows }
end

local function onLoad(data)
    installActivationHooks()
    hidden, revealed, knownSafe, testTierOverrides = {}, {}, {}, {}
    if type(data) ~= 'table' then return end
    for _, row in ipairs(type(data.hidden) == 'table' and data.hidden or {}) do
        local oid = tostring(row and row.objectId or '')
        local id = lower(row and row.trapId)
        if oid ~= '' and id ~= '' then hidden[oid] = id end
    end
    for _, row in ipairs(type(data.revealed) == 'table' and data.revealed or {}) do
        local oid = tostring(row and row.objectId or '')
        local id = lower(row and row.trapId)
        if oid ~= '' and id ~= '' then revealed[oid] = id end
    end
    for _, row in ipairs(type(data.knownSafe) == 'table' and data.knownSafe or {}) do
        local oid = tostring(row and row.objectId or '')
        if oid ~= '' then knownSafe[oid] = true end
    end
    for _, row in ipairs(type(data.testTierOverrides) == 'table' and data.testTierOverrides or {}) do
        local oid = tostring(row and row.objectId or '')
        local tier = math.floor(tonumber(row and row.tier) or 0)
        if oid ~= '' and tier >= 1 and tier <= 5 then testTierOverrides[oid] = tier end
    end
end

local function onInit()
    installActivationHooks()
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'GLOBAL READY | v0.96z80w | nativeTrapVirtualization=VERIFIED_CLEAR | probe=DETECT_AND_IMMEDIATE_LOCKPICK_DISARM | lockedActivation=LOCK_FIRST_SAFE | unlockedActivation=NATIVE_TRAP') end end
end

return {
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onObjectActive = onObjectActive,
        onPlayerAdded = syncAllToPlayer,
    },
    eventHandlers = {
        RequiemHiddenTrapRequestSync = requestSync,
        RequiemHiddenTrapHideNative = requestHide,
        RequiemHiddenTrapRevealNative = requestReveal,
        RequiemHiddenTrapConsumeProbeUseFallback = consumeProbeUseFallback,
        RequiemHiddenTrapRequestLockpickDisarm = requestLockpickDisarm,
        RequiemHiddenTrapLockpickDisarmed = lockpickDisarmStateCleared,
    },
}
