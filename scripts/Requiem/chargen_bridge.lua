-- Morrowind Requiem v0.38 STANDARD CLASS MENU
-- GLOBAL bridge for the current chargen flow only.
--
-- CharGenClassNPC shows a short localized explanation, then pauses at state 11.
-- PLAYER opens OpenMW's standard ChargenClass hub. It can pick a ready class,
-- create a custom runtime class, or use the vanilla questionnaire. The selected
-- native ClassRecord remains the engine/%PCClass compatibility identity. Once
-- committed, this bridge releases state 11 -> 12. Native Birthsign is skipped;
-- the post-chargen Requiem editor applies the real class mechanics and sign.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')

local SCRIPT_ID = 'chargenclassnpc'
local HOLD_STATE = 11
local RESUME_STATE = 12

local nativeClassRequested = false
local unexpectedHoldReported = false

local function getPlayer()
    return world.players and world.players[1] or nil
end

local function findCharGenClassScript(player)
    if not player or not world.mwscript or not world.mwscript.getLocalScript then
        return nil
    end
    for _, actor in ipairs(world.activeActors or {}) do
        local ok, script = pcall(world.mwscript.getLocalScript, actor, player)
        if ok and script and tostring(script.recordId):lower() == SCRIPT_ID then
            return script
        end
    end
    return nil
end

local function release(reason)
    local player = getPlayer()
    local script = findCharGenClassScript(player)
    if not script or not script.variables then
        if requiemDebugEnabled() then print('[Requiem:ChargenBridgeError] CharGenClassNPC not found while releasing class step') end
        return false
    end

    local before = tonumber(script.variables.state)
    if before == HOLD_STATE then
        local ok, err = pcall(function()
            script.variables.state = RESUME_STATE
            if script.variables.timer ~= nil then script.variables.timer = 0 end
            if script.variables.rwdone ~= nil then script.variables.rwdone = 2 end
        end)
        if not ok then
            if requiemDebugEnabled() then print(string.format('[Requiem:ChargenBridgeError] Failed state %d -> %d: %s', HOLD_STATE, RESUME_STATE, tostring(err))) end
            return false
        end
        nativeClassRequested = false
        if requiemDebugEnabled() then print(string.format('[Requiem:ChargenBridge] Released %d -> %d | %s', HOLD_STATE, RESUME_STATE, tostring(reason))) end
        return true
    end
    return before == RESUME_STATE
end

local function onUpdate()
    local player = getPlayer()
    local script = findCharGenClassScript(player)
    if not script or not script.variables then
        nativeClassRequested = false
        unexpectedHoldReported = false
        return
    end

    local state = tonumber(script.variables.state)
    local done = tonumber(script.variables.rwdone)

    if state ~= HOLD_STATE then
        nativeClassRequested = false
        unexpectedHoldReported = false
        return
    end

    -- State 10 stages rwdone=1 before entering state 11. Anything else means
    -- the bridge arrived too early or another mod changed the local state.
    if done ~= 1 then
        if not unexpectedHoldReported then
            unexpectedHoldReported = true
            if requiemDebugEnabled() then print('[Requiem:ChargenBridgeError] State 11 has unexpected rwdone=' .. tostring(done) .. '; holding safely') end
        end
        return
    end

    unexpectedHoldReported = false
    if nativeClassRequested then return end

    nativeClassRequested = true
    if requiemDebugEnabled() then print('[Requiem:ChargenBridge] Requesting standard native ChargenClass menu at Socucius') end
    player:sendEvent('Requiem_OpenNativeChargenClassMenu', {})
end

local function applyBirthSign(data)
    local player = getPlayer()
    if not player then
        if requiemDebugEnabled() then print('[Requiem:BirthsignError] No player while applying birthsign') end
        return
    end

    local requestedId = data and tostring(data.id or '') or ''
    local newRecord = types.Player.birthSigns.records[requestedId]
    if not newRecord then
        if requiemDebugEnabled() then print('[Requiem:BirthsignError] Unknown birthsign: ' .. requestedId) end
        player:sendEvent('Requiem_BirthSignApplied', { ok = false, id = requestedId, reason = 'unknown-birthsign' })
        return
    end

    local oldId = ''
    local okOld, oldValue = pcall(types.Player.getBirthSign, player)
    if okOld and oldValue then oldId = tostring(oldValue) end
    local oldRecord = oldId ~= '' and types.Player.birthSigns.records[oldId] or nil

    local newSpellSet = {}
    for _, spellId in ipairs(newRecord.spells or {}) do
        newSpellSet[tostring(spellId)] = true
    end

    local spells = types.Actor.spells(player)
    if oldRecord and oldId ~= requestedId then
        for _, spellId in ipairs(oldRecord.spells or {}) do
            spellId = tostring(spellId)
            if not newSpellSet[spellId] and spells[spellId] then
                local okRemove, errRemove = pcall(function() spells:remove(spellId) end)
                if not okRemove then
                    if requiemDebugEnabled() then print('[Requiem:BirthsignError] Failed removing old sign spell ' .. spellId .. ': ' .. tostring(errRemove)) end
                end
            end
        end
    end

    local okSet, errSet = pcall(types.Player.setBirthSign, player, requestedId)
    if not okSet then
        if requiemDebugEnabled() then print('[Requiem:BirthsignError] setBirthSign failed: ' .. tostring(errSet)) end
        player:sendEvent('Requiem_BirthSignApplied', { ok = false, id = requestedId, reason = tostring(errSet) })
        return
    end

    for _, spellId in ipairs(newRecord.spells or {}) do
        spellId = tostring(spellId)
        if not spells[spellId] then
            local okAdd, errAdd = pcall(function() spells:add(spellId) end)
            if not okAdd then
                if requiemDebugEnabled() then print('[Requiem:BirthsignError] Failed adding sign spell ' .. spellId .. ': ' .. tostring(errAdd)) end
            end
        end
    end

    if requiemDebugEnabled() then print(string.format('[Requiem:Birthsign] Applied | Old: %s | New: %s | Name: %s | Spells: %d',
        oldId ~= '' and oldId or '<none>', requestedId, tostring(newRecord.name), #(newRecord.spells or {}))) end
    player:sendEvent('Requiem_BirthSignApplied', { ok = true, id = requestedId, oldId = oldId })
end

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = {
        Requiem_ApplyBirthSign = applyBirthSign,
        Requiem_NativeChargenClassCreated = function(data)
            local name = data and tostring(data.name or '') or ''
            local id = data and tostring(data.id or '') or ''
            if name == '' or id == '' then
                if requiemDebugEnabled() then print('[Requiem:ChargenBridgeError] PLAYER reported native class without id/name; keeping state 11') end
                nativeClassRequested = false
                return
            end
            if requiemDebugEnabled() then print(string.format('[Requiem:ChargenBridge] Native class committed: %s (%s)', name, id)) end
            release('native-class-created')
        end,
        Requiem_NativeChargenClassRetry = function()
            nativeClassRequested = false
            if requiemDebugEnabled() then print('[Requiem:ChargenBridge] Native class selection cancelled/not committed; state 11 remains held') end
        end,
    },
}
