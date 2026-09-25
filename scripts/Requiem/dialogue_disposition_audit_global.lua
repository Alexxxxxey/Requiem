-- Morrowind Requiem v0.90h DIALOGUE / DISPOSITION AUDIT
-- Developer-only exporter for official Bethesda dialogue INFO entries that use
-- a positive actor disposition filter.
--
-- The exporter first reads Morrowind.esm, Tribunal.esm and Bloodmoon.esm via
-- openmw.vfs and builds an exact whitelist of (dialogue type, DIAL id, INFO id)
-- pairs. It then reads the FINAL resolved OpenMW dialogue database, so official
-- INFOs overridden by Requiem/patches are represented by their current values,
-- while new Tamriel Data / OAAB / unrelated mod INFOs are excluded.
--
-- No dialogue data is changed. Output is streamed as JSON chunks to openmw.log.
-- tools/extract_dialogue_disposition_audit.py reconstructs the audit files.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local vfs = require('openmw.vfs')
local config = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:DialogueAudit]'
local EVENT_START = 'RequiemDialogueDispositionAuditStart'
local SCHEMA_VERSION = 1
local ARRAY_MT = {}

local DIAL_KIND_BY_TYPE = {
    [0] = 'topic',
    [1] = 'voice',
    [2] = 'greeting',
    [3] = 'persuasion',
    [4] = 'journal',
}

local DIALOGUE_STORES = {
    topic = function() return core.dialogue.topic.records end,
    greeting = function() return core.dialogue.greeting.records end,
    persuasion = function() return core.dialogue.persuasion.records end,
    voice = function() return core.dialogue.voice.records end,
}

local state = {
    running = false,
    pendingStart = false,
    phase = 'idle',
    officialInfos = {},
    officialInfoSources = {},
    ambiguousOfficialInfos = {},
    officialInfoCollisions = 0,
    masterScan = nil,
    checks = nil,
    index = 1,
    total = 0,
    exported = 0,
    failed = 0,
    byKind = {},
}

local function debugConfig()
    return (config and config.debug) or {}
end

local function enabled()
    return debugConfig().enableDialogueDispositionAudit == true
end

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function asArray(value)
    return setmetatable(value or {}, ARRAY_MT)
end

local function safeField(object, key, fallback)
    local ok, value = pcall(function() return object[key] end)
    if not ok or value == nil then return fallback end
    return value
end

local function safeCall(fn, fallback)
    local ok, value = pcall(fn)
    if not ok or value == nil then return fallback end
    return value
end

local function numeric(value, fallback)
    local n = tonumber(value)
    if n == nil then return fallback or 0 end
    return n
end

local function jsonEscape(value)
    value = tostring(value or '')
    value = value:gsub('\\', '\\\\')
    value = value:gsub('"', '\\"')
    value = value:gsub('\b', '\\b')
    value = value:gsub('\f', '\\f')
    value = value:gsub('\n', '\\n')
    value = value:gsub('\r', '\\r')
    value = value:gsub('\t', '\\t')
    value = value:gsub('[%z\1-\31]', function(ch)
        return string.format('\\u%04x', string.byte(ch))
    end)
    return value
end

local function sortedKeys(tbl)
    local keys = {}
    for key, _ in pairs(tbl or {}) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end

local function jsonEncode(value)
    local valueType = type(value)
    if value == nil then return 'null' end
    if valueType == 'boolean' then return value and 'true' or 'false' end
    if valueType == 'number' then
        if value ~= value or value == math.huge or value == -math.huge then return 'null' end
        return string.format('%.17g', value)
    end
    if valueType == 'string' then return '"' .. jsonEscape(value) .. '"' end
    if valueType ~= 'table' then return '"' .. jsonEscape(tostring(value)) .. '"' end

    if getmetatable(value) == ARRAY_MT then
        local parts = {}
        for i = 1, #value do parts[#parts + 1] = jsonEncode(value[i]) end
        return '[' .. table.concat(parts, ',') .. ']'
    end

    local parts = {}
    for _, key in ipairs(sortedKeys(value)) do
        parts[#parts + 1] = '"' .. jsonEscape(key) .. '":' .. jsonEncode(value[key])
    end
    return '{' .. table.concat(parts, ',') .. '}'
end

local function leU32(data, offset)
    local b1, b2, b3, b4 = string.byte(data, offset, offset + 3)
    if not b4 then return nil end
    return b1 + (b2 * 256) + (b3 * 65536) + (b4 * 16777216)
end

local function trimZero(value)
    local zero = string.find(value, '\0', 1, true)
    if zero then value = string.sub(value, 1, zero - 1) end
    return value
end

local function findSubrecord(data, wanted)
    local pos = 1
    local total = #data
    while pos + 7 <= total do
        local subType = string.sub(data, pos, pos + 3)
        local subSize = leU32(data, pos + 4)
        if subSize == nil then return nil end
        local first = pos + 8
        local last = first + subSize - 1
        if last > total then return nil end
        if subType == wanted then return string.sub(data, first, last) end
        pos = last + 1
    end
    return nil
end

local function configuredOfficialMasters()
    local dbg = debugConfig()
    local configured = dbg.dialogueDispositionAuditOfficialMasters
    if type(configured) == 'table' and #configured > 0 then return configured end
    return { 'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm' }
end

local function findLoadedContentFile(wanted)
    local wantedLower = lower(wanted)
    local list = (core.contentFiles and core.contentFiles.list) or {}
    for _, fileName in ipairs(list) do
        if lower(fileName) == wantedLower then return tostring(fileName) end
    end
    return tostring(wanted)
end

local function openMaster(masterName)
    local candidates = { findLoadedContentFile(masterName), tostring(masterName), lower(masterName) }
    local seen = {}
    for _, candidate in ipairs(candidates) do
        if candidate ~= '' and not seen[candidate] then
            seen[candidate] = true
            local ok, handle = pcall(vfs.open, candidate)
            if ok and handle then return handle, candidate end
        end
    end
    return nil, nil
end

local function makeOfficialInfoKey(kind, infoId)
    return lower(kind) .. '\31' .. lower(infoId)
end

local function closeMasterScanHandle(scan)
    if not scan or not scan.handle then return end
    pcall(function() scan.handle:close() end)
    scan.handle = nil
end

local function beginOfficialMasterScan()
    state.officialInfos = {}
    state.officialInfoSources = {}
    state.ambiguousOfficialInfos = {}
    state.officialInfoCollisions = 0
    state.masterScan = {
        masters = configuredOfficialMasters(),
        index = 1,
        handle = nil,
        name = nil,
        recordsRead = 0,
        infosFound = 0,
        currentDialogueId = nil,
        currentKind = nil,
        failed = false,
        failureReason = nil,
    }
    state.phase = 'scan-masters'
    if requiemDebugEnabled() then print(TAG .. ' SOURCE_SCAN_BEGIN | exact DIAL/INFO whitelist from official ESM3 masters') end
end

local function openNextMasterForScan(scan)
    closeMasterScanHandle(scan)
    while scan.index <= #scan.masters do
        local wanted = tostring(scan.masters[scan.index])
        scan.index = scan.index + 1
        local handle, openedName = openMaster(wanted)
        if handle then
            scan.handle = handle
            scan.name = openedName
            scan.recordsRead = 0
            scan.currentDialogueId = nil
            scan.currentKind = nil
            if requiemDebugEnabled() then print(string.format('%s SOURCE_MASTER_BEGIN|%s', TAG, openedName)) end
            return true
        end
        scan.failed = true
        scan.failureReason = 'cannot open official master through VFS: ' .. wanted
        if requiemDebugEnabled() then print(string.format('%s SOURCE_ERROR|master=%s|cannot-open-vfs', TAG, wanted)) end
        return false
    end
    return false
end

local function finishCurrentMaster(scan)
    if requiemDebugEnabled() then print(string.format('%s SOURCE_MASTER_END|%s|records=%d|officialInfos=%d',
        TAG, tostring(scan.name or ''), scan.recordsRead, scan.infosFound)) end
    closeMasterScanHandle(scan)
    scan.name = nil
    scan.currentDialogueId = nil
    scan.currentKind = nil
end

local function scanOneEsmRecord(scan)
    if not scan.handle then
        if not openNextMasterForScan(scan) then return false, 'no-open-master' end
    end

    local header = safeCall(function() return scan.handle:read(16) end, nil)
    if not header or #header == 0 then
        finishCurrentMaster(scan)
        return true, 'master-finished'
    end
    if #header < 16 then
        scan.failed = true
        scan.failureReason = 'truncated ESM record header in ' .. tostring(scan.name)
        return false, 'truncated-header'
    end

    scan.recordsRead = scan.recordsRead + 1
    local recordType = string.sub(header, 1, 4)
    local recordSize = leU32(header, 5)
    if recordSize == nil then
        scan.failed = true
        scan.failureReason = 'invalid ESM record size in ' .. tostring(scan.name)
        return false, 'bad-record-size'
    end

    if recordType == 'DIAL' or recordType == 'INFO' then
        local data = safeCall(function() return scan.handle:read(recordSize) end, nil)
        if not data or #data < recordSize then
            scan.failed = true
            scan.failureReason = 'truncated ' .. recordType .. ' data in ' .. tostring(scan.name)
            return false, 'truncated-record'
        end

        if recordType == 'DIAL' then
            local nameData = findSubrecord(data, 'NAME')
            local typeData = findSubrecord(data, 'DATA')
            local dialogueId = nameData and lower(trimZero(nameData)) or nil
            local typeByte = typeData and string.byte(typeData, 1) or nil
            scan.currentDialogueId = dialogueId
            scan.currentKind = typeByte and DIAL_KIND_BY_TYPE[typeByte] or nil
        elseif scan.currentDialogueId and scan.currentKind then
            local infoData = findSubrecord(data, 'INAM')
            if infoData then
                local infoId = lower(trimZero(infoData))
                if infoId ~= '' then
                    -- INFO ids are stable across localization, while DIAL ids/names are not.
                    -- Use kind+INFO id as the runtime identity. Track the source DIAL only
                    -- to detect the (unexpected) case where one INFO id is reused by two
                    -- different dialogues in the official masters.
                    local key = makeOfficialInfoKey(scan.currentKind, infoId)
                    local previousSource = state.officialInfoSources[key]
                    if previousSource == nil then
                        state.officialInfoSources[key] = scan.currentDialogueId
                        state.officialInfos[key] = true
                        scan.infosFound = scan.infosFound + 1
                    elseif previousSource ~= scan.currentDialogueId then
                        if not state.ambiguousOfficialInfos[key] then
                            state.ambiguousOfficialInfos[key] = true
                            state.officialInfos[key] = nil
                            state.officialInfoCollisions = state.officialInfoCollisions + 1
                            scan.infosFound = math.max(0, scan.infosFound - 1)
                            if requiemDebugEnabled() then print(string.format('%s SOURCE_INFO_COLLISION|kind=%s|info=%s|dialA=%s|dialB=%s',
                                TAG, tostring(scan.currentKind), tostring(infoId), tostring(previousSource), tostring(scan.currentDialogueId))) end
                        end
                    end
                end
            end
        end
    else
        local ok = safeCall(function()
            scan.handle:seek(recordSize, 'cur')
            return true
        end, false)
        if not ok then
            scan.failed = true
            scan.failureReason = 'failed to seek record data in ' .. tostring(scan.name)
            return false, 'seek-failed'
        end
    end

    return true, 'record'
end

local TYPE_NAMES = {}
local OPERATOR_NAMES = {}

local function buildEnumNames()
    for name, value in pairs(core.dialogue.CONDITION_TYPE or {}) do
        if type(value) == 'number' then TYPE_NAMES[value] = tostring(name) end
    end
    for name, value in pairs(core.dialogue.CONDITION_OPERATOR or {}) do
        if type(value) == 'number' then OPERATOR_NAMES[value] = tostring(name) end
    end
end

buildEnumNames()

local function copyConditions(info)
    local out = asArray({})
    local conditions = safeField(info, 'conditions', nil)
    if not conditions then return out end
    for _, condition in ipairs(conditions) do
        local typeValue = safeField(condition, 'type', nil)
        local operatorValue = safeField(condition, 'operator', nil)
        out[#out + 1] = {
            type = typeValue,
            typeName = typeValue ~= nil and (TYPE_NAMES[typeValue] or tostring(typeValue)) or nil,
            operator = operatorValue,
            operatorName = operatorValue ~= nil and (OPERATOR_NAMES[operatorValue] or tostring(operatorValue)) or nil,
            value = safeField(condition, 'value', nil),
            recordId = safeField(condition, 'recordId', nil),
            variableName = safeField(condition, 'variableName', nil),
            cellName = safeField(condition, 'cellName', nil),
        }
    end
    return out
end

local function infoOfficial(kind, dialogueId, dialogueName, infoId)
    -- INFO IDs are the localization-stable identity. Russian Topic DIAL ids are
    -- transformed by OpenMW/localization and cannot be compared byte-for-byte
    -- with the ESM3 DIAL NAME. v0.90h therefore deliberately ignores DIAL id/name
    -- for official-origin matching. Ambiguous reused INFO ids are excluded.
    local key = makeOfficialInfoKey(kind, infoId)
    if state.ambiguousOfficialInfos[key] then return false end
    return state.officialInfos[key] == true
end

local function snapshotInfo(kind, dialogueId, dialogueName, info, listIndex, includeScript)
    return {
        index = listIndex,
        id = tostring(safeField(info, 'id', '')),
        official = infoOfficial(kind, dialogueId, dialogueName, safeField(info, 'id', '')),
        text = safeField(info, 'text', ''),
        sound = safeField(info, 'sound', nil),
        resultScript = includeScript and safeField(info, 'resultScript', nil) or nil,
        disposition = numeric(safeField(info, 'filterActorDisposition', 0), 0),
        filters = {
            actorId = safeField(info, 'filterActorId', nil),
            actorRace = safeField(info, 'filterActorRace', nil),
            actorClass = safeField(info, 'filterActorClass', nil),
            actorFaction = safeField(info, 'filterActorFaction', nil),
            actorFactionRank = safeField(info, 'filterActorFactionRank', nil),
            actorGender = safeField(info, 'filterActorGender', nil),
            playerCell = safeField(info, 'filterPlayerCell', nil),
            playerFaction = safeField(info, 'filterPlayerFaction', nil),
            playerFactionRank = safeField(info, 'filterPlayerFactionRank', nil),
        },
        conditions = copyConditions(info),
    }
end

local function nativeInfos(record)
    local out = {}
    local infos = safeField(record, 'infos', nil)
    if not infos then return out end
    for _, info in ipairs(infos) do out[#out + 1] = info end
    return out
end

local function collectChecks()
    local checks = {}
    local byKind = { topic = 0, greeting = 0, persuasion = 0, voice = 0 }
    local missingOfficialResolved = 0
    local officialResolved = 0

    local storeOrder = { 'topic', 'greeting', 'persuasion', 'voice' }
    for _, kind in ipairs(storeOrder) do
        local store = DIALOGUE_STORES[kind] and DIALOGUE_STORES[kind]() or nil
        if store then
            for _, dialogue in pairs(store) do
                local dialogueId = tostring(safeField(dialogue, 'id', ''))
                local dialogueName = tostring(safeField(dialogue, 'name', dialogueId))
                local infos = nativeInfos(dialogue)
                for index, info in ipairs(infos) do
                    local infoId = tostring(safeField(info, 'id', ''))
                    if infoOfficial(kind, dialogueId, dialogueName, infoId) then
                        officialResolved = officialResolved + 1
                        local disposition = numeric(safeField(info, 'filterActorDisposition', 0), 0)
                        if disposition > 0 then
                            checks[#checks + 1] = {
                                kind = kind,
                                dialogueId = dialogueId,
                                dialogueName = dialogueName,
                                infoId = infoId,
                                infoIndex = index,
                                disposition = disposition,
                                dialogue = dialogue,
                                infos = infos,
                            }
                            byKind[kind] = (byKind[kind] or 0) + 1
                        end
                    end
                end
            end
        end
    end

    -- We intentionally do not treat absent final entries as fatal. Official INFO
    -- records can be deleted by patches; those are not active disposition checks.
    for _key, _ in pairs(state.officialInfos) do missingOfficialResolved = missingOfficialResolved + 1 end
    missingOfficialResolved = math.max(0, missingOfficialResolved - officialResolved)

    table.sort(checks, function(a, b)
        if a.kind ~= b.kind then return a.kind < b.kind end
        if a.dialogueId ~= b.dialogueId then return a.dialogueId < b.dialogueId end
        if a.infoIndex ~= b.infoIndex then return a.infoIndex < b.infoIndex end
        return a.infoId < b.infoId
    end)

    state.checks = checks
    state.total = #checks
    state.index = 1
    state.exported = 0
    state.failed = 0
    state.byKind = byKind

    if requiemDebugEnabled() then print(string.format(
        '%s BEGIN|schema=%d|requiem=0.90h|openmwApi=%s|checks=%d|topic=%d|greeting=%d|persuasion=%d|voice=%d|officialResolved=%d|officialNotResolved=%d|infoCollisions=%d|format=json-chunks',
        TAG, SCHEMA_VERSION, tostring(core.API_REVISION), #checks,
        byKind.topic or 0, byKind.greeting or 0, byKind.persuasion or 0, byKind.voice or 0,
        officialResolved, missingOfficialResolved, state.officialInfoCollisions or 0
    )) end

    state.phase = 'export'
end

local function exportCheck(entry, ordinal)
    local radius = math.max(0, math.floor(tonumber(debugConfig().dialogueDispositionAuditNeighbourRadius) or 2))
    local neighbours = asArray({})
    local first = math.max(1, entry.infoIndex - radius)
    local last = math.min(#entry.infos, entry.infoIndex + radius)
    for i = first, last do
        neighbours[#neighbours + 1] = snapshotInfo(entry.kind, entry.dialogueId, entry.dialogueName, entry.infos[i], i, true)
    end

    local target = snapshotInfo(entry.kind, entry.dialogueId, entry.dialogueName, entry.infos[entry.infoIndex], entry.infoIndex, true)
    local payload = {
        ordinal = ordinal,
        kind = entry.kind,
        dialogueId = entry.dialogueId,
        dialogueName = entry.dialogueName,
        target = target,
        neighbours = neighbours,
    }

    local json = jsonEncode(payload)
    local chunkSize = math.max(512, math.floor(tonumber(debugConfig().dialogueDispositionAuditChunkSize) or 2500))

    -- Keep each log message below OpenMW's continuation threshold and never
    -- split a UTF-8 codepoint between two print calls.
    local chunks = {}
    local firstByte = 1
    while firstByte <= #json do
        local lastByte = math.min(#json, firstByte + chunkSize - 1)
        if lastByte < #json then
            while lastByte >= firstByte do
                local nextByte = string.byte(json, lastByte + 1)
                if not nextByte or nextByte < 128 or nextByte >= 192 then break end
                lastByte = lastByte - 1
            end
            if lastByte < firstByte then lastByte = math.min(#json, firstByte + chunkSize - 1) end
        end
        chunks[#chunks + 1] = string.sub(json, firstByte, lastByte)
        firstByte = lastByte + 1
    end
    local chunkCount = #chunks

    if requiemDebugEnabled() then print(string.format('%s CHECK_BEGIN|%d|%s|%s|%s|%d|%d', TAG, ordinal,
        entry.kind, entry.dialogueId, entry.infoId, chunkCount, #json)) end
    for chunkIndex = 1, chunkCount do
        if requiemDebugEnabled() then print(string.format('%s CHECK_CHUNK|%d|%d|%s', TAG, ordinal, chunkIndex, chunks[chunkIndex])) end
    end
    if requiemDebugEnabled() then print(string.format('%s CHECK_END|%d', TAG, ordinal)) end
    return true
end

local function finishAudit()
    if requiemDebugEnabled() then print(string.format('%s END|schema=%d|checks=%d|exported=%d|failed=%d|topic=%d|greeting=%d|persuasion=%d|voice=%d',
        TAG, SCHEMA_VERSION, state.total, state.exported, state.failed,
        state.byKind.topic or 0, state.byKind.greeting or 0,
        state.byKind.persuasion or 0, state.byKind.voice or 0)) end
    if requiemDebugEnabled() then print(TAG .. ' READY | upload this openmw.log or run tools/extract_dialogue_disposition_audit.py on it') end
    state.running = false
    state.pendingStart = false
    state.phase = 'done'
end

local function abortAudit(reason)
    if requiemDebugEnabled() then print(TAG .. ' ERROR | ' .. tostring(reason)) end
    state.running = false
    state.pendingStart = false
    state.phase = 'error'
end

local function startAudit()
    if not enabled() then return end
    if state.running then
        state.pendingStart = true
        return
    end
    state.running = true
    state.pendingStart = false
    state.phase = 'starting'
    beginOfficialMasterScan()
end

local function updateMasterScan()
    local scan = state.masterScan
    if not scan then return abortAudit('missing master scan state') end
    if scan.failed then return abortAudit(scan.failureReason) end

    local limit = math.max(1, math.floor(tonumber(debugConfig().dialogueDispositionAuditMasterScanRecordsPerFrame) or 2500))
    local processed = 0
    while processed < limit do
        if not scan.handle and scan.index > #scan.masters then
            if requiemDebugEnabled() then print(string.format('%s SOURCE_SCAN_END|officialInfos=%d|infoCollisions=%d', TAG, scan.infosFound, state.officialInfoCollisions or 0)) end
            return collectChecks()
        end

        local ok, status = scanOneEsmRecord(scan)
        if not ok then
            if scan.failed then return abortAudit(scan.failureReason) end
            if status == 'no-open-master' and scan.index > #scan.masters then
                if requiemDebugEnabled() then print(string.format('%s SOURCE_SCAN_END|officialInfos=%d|infoCollisions=%d', TAG, scan.infosFound, state.officialInfoCollisions or 0)) end
                return collectChecks()
            end
            return abortAudit('official dialogue master scan failed: ' .. tostring(status))
        end
        processed = processed + 1
    end
end

local function updateExport()
    local batchSize = math.max(1, math.floor(tonumber(debugConfig().dialogueDispositionAuditBatchSize) or 20))
    local progressEvery = math.max(1, math.floor(tonumber(debugConfig().dialogueDispositionAuditProgressEvery) or 100))
    local processed = 0

    while processed < batchSize and state.index <= state.total do
        local ordinal = state.index
        local entry = state.checks[state.index]
        state.index = state.index + 1
        processed = processed + 1

        local ok, err = pcall(exportCheck, entry, ordinal)
        if ok then
            state.exported = state.exported + 1
        else
            state.failed = state.failed + 1
            if requiemDebugEnabled() then print(string.format('%s ERROR|check=%d|kind=%s|dialogue=%s|info=%s|%s', TAG, ordinal,
                tostring(entry and entry.kind or ''), tostring(entry and entry.dialogueId or ''),
                tostring(entry and entry.infoId or ''), tostring(err))) end
        end

        if ordinal % progressEvery == 0 or ordinal == state.total then
            if requiemDebugEnabled() then print(string.format('%s PROGRESS|%d|%d|exported=%d|failed=%d',
                TAG, ordinal, state.total, state.exported, state.failed)) end
        end
    end

    if state.index > state.total then finishAudit() end
end

local function onUpdate(_dt)
    if state.pendingStart and not state.running and enabled() then startAudit() end
    if not state.running then return end
    if state.phase == 'scan-masters' then
        updateMasterScan()
    elseif state.phase == 'export' then
        updateExport()
    end
end

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = { [EVENT_START] = startAudit },
}
