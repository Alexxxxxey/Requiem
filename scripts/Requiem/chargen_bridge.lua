-- Morrowind Requiem v0.38 STANDARD CLASS MENU
-- GLOBAL bridge for the current chargen flow only.
--
-- CharGenClassNPC shows a short localized explanation, then pauses at state 11.
-- PLAYER opens OpenMW's native class-name editor. Requiem's layout hides the
-- native mechanical choices while preserving their valid engine defaults.
-- PLAYER confirms both native identity and the Requiem class draft before
-- releasing 11 -> 12. The original birthsign speech then leads to state 13;
-- our picker applies the sign and selected class-starting spells before
-- releasing 13 -> 15 at the native menu step.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local core = require('openmw.core')
local startingSpellRules = require('scripts.Requiem.starting_spell_rules')

local SCRIPT_ID = 'chargenclassnpc'
local HOLD_STATE = 11
local RESUME_STATE = 12
local BIRTH_HOLD_STATE = 13
local BIRTH_RESUME_STATE = 15

local racePreviewRequested = false
local racePreviewHeld = false
local racePreviewLastReply = nil
local racePreviewRequestId = nil
local racePreviewRotation
local racePreviewRotationNeedsApply=false
-- The dock script reaches40 without opening a native window. Hold it before
-- offering native race entry or the optional editor. A saved claim receipt
-- prevents a second offer after either route has accepted it.
local racePreviewOfferPending = false
local racePreviewOfferConsumed = false
local RACE_SCRIPT_ID = 'chargenracenpc'
local RACE_RESUME_STATE = 40
local RACE_HOLD_STATE = 41 -- unused by native script; only this lease may release it

local nativeClassRequested = false
local nativeBirthsignRequested = false
local unexpectedHoldReported = false
-- Persist the completed native transaction until PLAYER consumes its queued
-- acknowledgement, including saves between the13→15 release and that event.
local nativeBirthsignReceipt = nil
local pendingSpellCheck

local function copy(value)
    if type(value)~='table' then return value end
    local result={}
    for key,item in pairs(value)do result[key]=copy(item)end
    return result
end

local function startingSpellRequest(payload)
    if payload==nil then payload={} end
    if type(payload)~='table' then return nil,nil,'payload' end
    for key in pairs(payload)do
        if key~='major' and key~='minor' and key~='choices' then return nil,nil,'payload' end
    end
    local result={major={},minor={},choices={}}
    for _,key in ipairs({'major','minor'})do
        local list=payload[key] or {}
        if type(list)~='table' then return nil,nil,key end
        for index,id in pairs(list)do
            if type(index)~='number' or index<1 or index%1~=0 or type(id)~='string' or id:find('%c') then return nil,nil,key end
            result[key][#result[key]+1]=id:lower()
        end
        table.sort(result[key])
    end
    if payload.choices~=nil and type(payload.choices)~='table' then return nil,nil,'choices' end
    for school,id in pairs(payload.choices or {})do
        if type(school)~='string' or type(id)~='string' then return nil,nil,'choices' end
        result.choices[school]=id:lower()
    end
    local magic=core.magic or {}
    local ok,reason=startingSpellRules.validate(result.major,result.minor,result.choices,
        magic.spells and magic.spells.records,magic.SPELL_TYPE and magic.SPELL_TYPE.Spell)
    if not ok then return nil,nil,reason end
    local parts={'major',table.concat(result.major,'\0'),'minor',table.concat(result.minor,'\0')}
    for _,school in ipairs(startingSpellRules.schools(result.major,result.minor))do
        parts[#parts+1]=school;parts[#parts+1]=result.choices[school]
    end
    return result,table.concat(parts,'\1')
end

local function getPlayer()
    return world.players and world.players[1] or nil
end

local function findCharGenScript(player, scriptId)
    if not player or not world.mwscript or not world.mwscript.getLocalScript then
        return nil
    end
    for _, actor in ipairs(world.activeActors or {}) do
        local ok, script = pcall(world.mwscript.getLocalScript, actor, player)
        if ok and script and tostring(script.recordId):lower() == scriptId then
            return script
        end
    end
    return nil
end

local function findCharGenClassScript(player)
    return findCharGenScript(player, SCRIPT_ID)
end

local function offerRacePreview()
    if racePreviewOfferConsumed or racePreviewRequested then return end
    local player=getPlayer()
    if not player then return end
    local script=findCharGenScript(player,RACE_SCRIPT_ID)
    local state=script and script.variables and tonumber(script.variables.state)
    if state~=RACE_RESUME_STATE and state~=RACE_HOLD_STATE then return end
    if types.Player.isCharGenFinished(player) then return end
    if state==RACE_RESUME_STATE then
        script.variables.state=RACE_HOLD_STATE
        script.variables.timer=0
        racePreviewHeld=true
        racePreviewOfferPending=true
    end
    if racePreviewOfferPending and (state==RACE_RESUME_STATE or state==RACE_HOLD_STATE) then
        -- Retry until PLAYER claims the offer. This also recovers a current
        -- save made after the dock hold but before delivery of the first event.
        player:sendEvent('Requiem_RacePreviewOpen',{})
    end
end

local function updateRacePreviewHold()
    if not racePreviewRequested and not racePreviewHeld and not racePreviewRotation then return end
    local player = getPlayer()
    local script = findCharGenScript(player, RACE_SCRIPT_ID)
    local state = script and script.variables and tonumber(script.variables.state)
    if racePreviewRequested and state == RACE_RESUME_STATE then
        script.variables.state = RACE_HOLD_STATE
        script.variables.timer = 0
        racePreviewHeld = true
    elseif not racePreviewRequested and not racePreviewOfferPending and racePreviewHeld and state == RACE_HOLD_STATE then
        script.variables.state = RACE_RESUME_STATE
        script.variables.timer = 0
        racePreviewHeld = false
    elseif state ~= RACE_HOLD_STATE then
        racePreviewHeld = false
    end
    if racePreviewRequested and racePreviewHeld and (not racePreviewRotation or racePreviewRotationNeedsApply) then
        if not racePreviewRotation then
            local z,y,x=player.rotation:getAnglesZYX()
            racePreviewRotation={z=z,y=y,x=x}
        end
        local r=racePreviewRotation
        local t=require('openmw.util').transform
        player:teleport(player.cell,player.position,{rotation=t.rotateZ(r.z+math.pi)*t.rotateY(r.y)*t.rotateX(r.x)})
        racePreviewRotationNeedsApply=false
    elseif (not racePreviewRequested or not racePreviewHeld) and racePreviewRotation and player then
        local r=racePreviewRotation
        local t=require('openmw.util').transform
        player:teleport(player.cell,player.position,{rotation=t.rotateZ(r.z)*t.rotateY(r.y)*t.rotateX(r.x)})
        racePreviewRotation=nil
    end
    -- A native opening can be observed while the dock script is still moving
    -- from30 to40. Keep the request pending and acknowledge once40 is held.
    local pending=racePreviewRequested and not racePreviewHeld and (state==nil or state==30)
    local key=tostring(racePreviewRequestId)..':'..tostring(racePreviewHeld)..':'..tostring(pending)
    if player and racePreviewRequestId and key~=racePreviewLastReply then
        racePreviewLastReply=key
        player:sendEvent('Requiem_RacePreviewHoldState',{held=racePreviewHeld,pending=pending,requestId=racePreviewRequestId})
    end
end

local function releaseStage(holdState, resumeState, reason)
    local player = getPlayer()
    local script = findCharGenClassScript(player)
    if not script or not script.variables then
        if requiemDebugEnabled() then print('[Requiem:ChargenBridgeError] CharGenClassNPC not found while releasing stage') end
        return false
    end

    local before = tonumber(script.variables.state)
    if before == holdState then
        local ok, err = pcall(function()
            script.variables.state = resumeState
            if script.variables.timer ~= nil then script.variables.timer = 0 end
            if holdState == HOLD_STATE and script.variables.rwdone ~= nil then script.variables.rwdone = 2 end
        end)
        if not ok then
            if requiemDebugEnabled() then print(string.format('[Requiem:ChargenBridgeError] Failed state %d -> %d: %s', holdState, resumeState, tostring(err))) end
            return false
        end
        if holdState == HOLD_STATE then nativeClassRequested = false end
        if holdState == BIRTH_HOLD_STATE then nativeBirthsignRequested = false end
        if requiemDebugEnabled() then print(string.format('[Requiem:ChargenBridge] Released %d -> %d | %s', holdState, resumeState, tostring(reason))) end
        return true
    end
    return before == resumeState
end

local function release(reason)
    return releaseStage(HOLD_STATE, RESUME_STATE, reason)
end

local function resetRequests()
    nativeClassRequested = false
    nativeBirthsignRequested = false
    unexpectedHoldReported = false
end

local function onLoad(data)
    pendingSpellCheck=nil
    resetRequests()
    racePreviewRequested = type(data) == 'table' and data.racePreviewRequested == true
    racePreviewHeld = type(data) == 'table' and data.racePreviewHeld == true
    racePreviewLastReply = nil
    racePreviewRequestId = type(data)=='table' and data.racePreviewRequestId or nil
    racePreviewRotation=type(data)=='table' and copy(data.racePreviewRotation) or nil
    racePreviewRotationNeedsApply=racePreviewRotation~=nil
    racePreviewOfferPending = type(data)=='table' and data.racePreviewOfferPending==true
    racePreviewOfferConsumed = type(data)=='table' and data.racePreviewOfferConsumed==true
    nativeBirthsignReceipt = nil
    local receipt = type(data) == 'table' and data.nativeBirthsignReceipt or nil
    if type(receipt) == 'table' and type(receipt.id) == 'string' and receipt.id ~= ''
        and type(receipt.oldId) == 'string' and type(receipt.signature)=='string'
        and type(receipt.startingSpells)=='table' and types.Player.birthSigns.records[receipt.id] then
        nativeBirthsignReceipt = copy(receipt)
        nativeBirthsignReceipt.signSet=receipt.signSet==true
        nativeBirthsignReceipt.complete=receipt.complete==true
    end
end

local function onSave()
    return {nativeBirthsignReceipt=copy(nativeBirthsignReceipt),
        racePreviewRequested=racePreviewRequested,racePreviewHeld=racePreviewHeld,racePreviewRequestId=racePreviewRequestId,
        racePreviewOfferPending=racePreviewOfferPending,racePreviewOfferConsumed=racePreviewOfferConsumed,
        racePreviewRotation=copy(racePreviewRotation)}
end

local function onUpdate()
    offerRacePreview()
    updateRacePreviewHold()
    local player = getPlayer()
    local script = findCharGenClassScript(player)
    if not script or not script.variables then
        resetRequests()
        return
    end

    local state = tonumber(script.variables.state)
    local done = tonumber(script.variables.rwdone)

    if state == BIRTH_HOLD_STATE then
        nativeClassRequested = false
        unexpectedHoldReported = false
        if not nativeBirthsignRequested then
            nativeBirthsignRequested = true
            player:sendEvent('Requiem_OpenBirthsignMenu', {})
        end
        return
    end
    nativeBirthsignRequested = false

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
    if requiemDebugEnabled() then print('[Requiem:ChargenBridge] Requesting native class-name editor at Socucius') end
    player:sendEvent('Requiem_OpenNativeChargenClassMenu', {})
end

local function applyBirthSign(data)
    local player = getPlayer()
    if not player then
        if requiemDebugEnabled() then print('[Requiem:BirthsignError] No player while applying birthsign') end
        return
    end

    local nativeStage = data and data.nativeStage == true
    local requestedId = data and tostring(data.id or '') or ''
    local requestedStarting,requestedSignature
    local function reply(ok, id, reason, oldId)
        player:sendEvent('Requiem_BirthSignApplied', {
            ok = ok, id = id, reason = reason, oldId = oldId,
            nativeStage = nativeStage,
            startingSpellSignature = requestedSignature,
        })
    end
    if nativeStage then
        local reason
        requestedStarting,requestedSignature,reason=startingSpellRequest(data.startingSpells)
        if not requestedStarting then
            reply(false,requestedId,'starting-spells-'..tostring(reason))
            return
        end
        local receipt=nativeBirthsignReceipt
        if receipt and (receipt.id~=requestedId or receipt.signature~=requestedSignature) then
            reply(false,requestedId,'native-birthsign-request-changed',receipt.oldId)
            return
        end
        if pendingSpellCheck then return end
        if receipt and receipt.complete then
            local ok,current=pcall(types.Player.getBirthSign,player)
            if ok and tostring(current or '')==receipt.id then
                -- Current transaction receipt only: never repeat sign/spell
                -- mutations or release a later native stage on replay.
                reply(true,requestedId,nil,receipt.oldId)
            else reply(false,requestedId,'native-birthsign-current-sign-changed',receipt.oldId) end
            return
        end
        local script = findCharGenClassScript(player)
        if not script or not script.variables or tonumber(script.variables.state) ~= BIRTH_HOLD_STATE then
            reply(false, requestedId, 'native-birthsign-stage-unavailable')
            return
        end
    end

    local newRecord = types.Player.birthSigns.records[requestedId]
    if not newRecord then
        if requiemDebugEnabled() then print('[Requiem:BirthsignError] Unknown birthsign: ' .. requestedId) end
        reply(false, requestedId, 'unknown-birthsign')
        return
    end

    local oldId = ''
    local okOld, oldValue = pcall(types.Player.getBirthSign, player)
    if okOld and oldValue then oldId = tostring(oldValue) end
    if nativeStage then
        if not okOld then
            reply(false,requestedId,'native-birthsign-current-sign-unavailable')
            return
        end
        if not nativeBirthsignReceipt then
            nativeBirthsignReceipt={id=requestedId,oldId=oldId,startingSpells=requestedStarting,
                signature=requestedSignature,signSet=false,complete=false}
        end
        oldId=nativeBirthsignReceipt.oldId
        if nativeBirthsignReceipt.signSet and (not okOld or tostring(oldValue or '')~=requestedId) then
            reply(false,requestedId,'native-birthsign-current-sign-changed',oldId)
            return
        end
    end
    local oldRecord = oldId ~= '' and types.Player.birthSigns.records[oldId] or nil

    local newSpellSet = {}
    for _, spellId in ipairs(newRecord.spells or {}) do
        newSpellSet[tostring(spellId)] = true
    end

    local okBook,spells = pcall(types.Actor.spells,player)
    if not okBook or not spells then
        reply(false,requestedId,'spellbook-unavailable',oldId)
        return
    end
    -- OpenMW may queue spellbook writes until the synchronized engine update.
    local function ensureSpell(id, wanted, failure)
        if (spells[id] ~= nil) == wanted then return true end
        local ok, err = pcall(function()
            if wanted then spells:add(id) else spells:remove(id) end
        end)
        if nativeStage then
            if (spells[id] ~= nil) == wanted then return true end
            if ok then
                pendingSpellCheck = {spell=id, wanted=wanted, failure=failure}
                core.sendGlobalEvent('Requiem_VerifyBirthsignSpell', {id=requestedId, spell=id})
                return false
            end
        elseif ok then return true end
        reply(false, requestedId, failure..': '..id..' ('..tostring(err)..')', oldId)
        return false
    end
    if oldRecord and oldId ~= requestedId then
        for _, spellId in ipairs(oldRecord.spells or {}) do
            spellId = tostring(spellId)
            if not newSpellSet[spellId] and not ensureSpell(spellId, false, 'old-sign-spell-remove-failed') then return end
        end
    end

    if not nativeStage or not nativeBirthsignReceipt.signSet then
        -- A native error may occur after applying the sign. Verify the actual
        -- value so retrying this immutable transaction does not set it twice.
        local okSet,errSet=pcall(types.Player.setBirthSign,player,requestedId)
        local checked,current=pcall(types.Player.getBirthSign,player)
        if (nativeStage and (not checked or tostring(current or '')~=requestedId)) or (not nativeStage and not okSet) then
            if requiemDebugEnabled() then print('[Requiem:BirthsignError] setBirthSign failed: '..tostring(errSet)) end
            reply(false,requestedId,tostring(errSet or 'native sign not applied'),oldId)
            return
        end
        if nativeStage then nativeBirthsignReceipt.signSet=true end
    end

    for _, spellId in ipairs(newRecord.spells or {}) do
        spellId = tostring(spellId)
        if not ensureSpell(spellId, true, 'new-sign-spell-add-failed') then return end
    end

    if nativeStage then
        for _,school in ipairs(startingSpellRules.schools(requestedStarting.major,requestedStarting.minor))do
            if not ensureSpell(requestedStarting.choices[school], true, 'starting-spell-add-failed') then return end
        end
    end

    if requiemDebugEnabled() then print(string.format('[Requiem:Birthsign] Applied | Old: %s | New: %s | Name: %s | Spells: %d',
        oldId ~= '' and oldId or '<none>', requestedId, tostring(newRecord.name), #(newRecord.spells or {}))) end
    if nativeStage and not releaseStage(BIRTH_HOLD_STATE, BIRTH_RESUME_STATE, 'requiem-birthsign-applied') then
        reply(false, requestedId, 'native-birthsign-release-failed', oldId)
        return
    end
    if nativeStage then nativeBirthsignReceipt.complete=true end
    reply(true, requestedId, nil, oldId)
end

return {
    engineHandlers = { onUpdate = onUpdate, onLoad = onLoad, onSave = onSave,
        onNewGame = function() onLoad(nil) end },
    eventHandlers = {
        Requiem_RacePreviewReady = offerRacePreview,
        Requiem_RacePreviewNative = function()
            -- Ordinary OpenMW has opened its real RaceDialog. Consume only
            -- the initial offer; never release an enhanced editor's lease.
            if not racePreviewOfferPending or racePreviewRequested then return end
            racePreviewOfferPending=false
            racePreviewOfferConsumed=true
            updateRacePreviewHold()
        end,
        Requiem_RacePreviewHold = function(data)
            if type(data)~='table' or type(data.requestId)~='string' or data.requestId=='' then return end
            if data.active~=true and data.requestId~=racePreviewRequestId then return end
            local player=getPlayer()
            local active=data.active==true and player~=nil and not types.Player.isCharGenFinished(player)
            if active then
                racePreviewRequestId=data.requestId
                racePreviewOfferPending=false
                racePreviewOfferConsumed=true
            end
            racePreviewRequested = active
            racePreviewLastReply=nil
            updateRacePreviewHold()
        end,
        Requiem_VerifyBirthsignSpell = function(data)
            local check, receipt = pendingSpellCheck, nativeBirthsignReceipt
            if not check or not receipt or data.id ~= receipt.id or data.spell ~= check.spell then return end
            pendingSpellCheck = nil
            local player = getPlayer()
            if not player then return end
            if (types.Actor.spells(player)[check.spell] ~= nil) ~= check.wanted then
                player:sendEvent('Requiem_BirthSignApplied', {ok=false, nativeStage=true, id=receipt.id,
                    oldId=receipt.oldId, startingSpellSignature=receipt.signature, reason=check.failure..': '..check.spell})
                return
            end
            applyBirthSign({id=receipt.id, nativeStage=true, startingSpells=receipt.startingSpells})
        end,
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
        Requiem_NativeBirthsignRetry = function()
            nativeBirthsignRequested = false
        end,
    },
}
