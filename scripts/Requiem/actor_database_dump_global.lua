-- Morrowind Requiem v0.90e ACTOR DATABASE DUMP
-- Developer-only canonical actor snapshot exporter (NPCs + creatures).
--
-- Design goals:
--   * Export only actors that originate in the three official Bethesda masters.
--   * Still export their FINAL resolved records/stats from the current load order,
--     so Requiem or compatibility patches that override vanilla actors are visible.
--   * Keep NPCs and creatures in one database, with Requiem-owned perk/AI fields
--     in the same character sheet.
--   * Stream JSON chunks to openmw.log; tools/extract_actor_dump.py reconstructs
--     actors.generated.lua and requiem_actor_database.json.
--
-- Exact official filtering is done by reading only NAME subrecords from NPC_ and
-- CREA records in Morrowind.esm, Tribunal.esm and Bloodmoon.esm via openmw.vfs.
-- This avoids unreliable prefix heuristics for Tamriel_Data/OAAB/other mods.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local types = require('openmw.types')
local vfs = require('openmw.vfs')
local world = require('openmw.world')
local config = require('scripts.Requiem.balance_config')
local actorTagRules = require('scripts.Requiem.actor_tag_rules')

local Actor = types.Actor
local NPC = types.NPC
local Creature = types.Creature

local TAG = '[Requiem:ActorDB]'
local EVENT_START = 'RequiemActorDatabaseDumpStart'
local SCHEMA_VERSION = 2
local ARRAY_MT = {}

local state = {
    running = false,
    pendingStart = false,
    phase = 'idle',
    player = nil,

    officialNpcIds = {},
    officialCreatureIds = {},
    masterScan = nil,

    records = nil,
    index = 1,
    total = 0,
    exported = 0,
    exportedNpcs = 0,
    exportedCreatures = 0,
    failed = 0,
    missingOfficialRecords = 0,
}

local ATTRIBUTE_IDS = {
    'strength', 'intelligence', 'willpower', 'agility',
    'speed', 'endurance', 'personality', 'luck',
}

local SKILL_IDS = {
    'block', 'armorer', 'mediumarmor', 'heavyarmor', 'bluntweapon',
    'longblade', 'axe', 'spear', 'athletics', 'enchant', 'destruction',
    'alteration', 'illusion', 'conjuration', 'mysticism', 'restoration',
    'alchemy', 'unarmored', 'security', 'sneak', 'acrobatics', 'lightarmor',
    'shortblade', 'marksman', 'mercantile', 'speechcraft', 'handtohand',
}

local EQUIPMENT_SLOTS = {
    { 'CarriedRight', Actor.EQUIPMENT_SLOT.CarriedRight },
    { 'CarriedLeft', Actor.EQUIPMENT_SLOT.CarriedLeft },
    { 'Ammunition', Actor.EQUIPMENT_SLOT.Ammunition },
    { 'Helmet', Actor.EQUIPMENT_SLOT.Helmet },
    { 'Cuirass', Actor.EQUIPMENT_SLOT.Cuirass },
    { 'Greaves', Actor.EQUIPMENT_SLOT.Greaves },
    { 'Boots', Actor.EQUIPMENT_SLOT.Boots },
    { 'LeftPauldron', Actor.EQUIPMENT_SLOT.LeftPauldron },
    { 'RightPauldron', Actor.EQUIPMENT_SLOT.RightPauldron },
    { 'LeftGauntlet', Actor.EQUIPMENT_SLOT.LeftGauntlet },
    { 'RightGauntlet', Actor.EQUIPMENT_SLOT.RightGauntlet },
    { 'Shirt', Actor.EQUIPMENT_SLOT.Shirt },
    { 'Pants', Actor.EQUIPMENT_SLOT.Pants },
    { 'Robe', Actor.EQUIPMENT_SLOT.Robe },
    { 'Skirt', Actor.EQUIPMENT_SLOT.Skirt },
    { 'Amulet', Actor.EQUIPMENT_SLOT.Amulet },
    { 'Belt', Actor.EQUIPMENT_SLOT.Belt },
    { 'LeftRing', Actor.EQUIPMENT_SLOT.LeftRing },
    { 'RightRing', Actor.EQUIPMENT_SLOT.RightRing },
}

local function debugConfig()
    return (config and config.debug) or {}
end

local function enabled()
    return debugConfig().enableActorDatabaseDump == true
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

local function lower(value)
    return string.lower(tostring(value or ''))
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
    for key, _ in pairs(tbl) do keys[#keys + 1] = key end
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

-- ---------------------------------------------------------------------------
-- Exact official-master ID scan (ESM3 binary)
-- ---------------------------------------------------------------------------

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

local function findNameSubrecord(data)
    local pos = 1
    local total = #data
    while pos + 7 <= total do
        local subType = string.sub(data, pos, pos + 3)
        local subSize = leU32(data, pos + 4)
        if subSize == nil or subSize < 0 then return nil end
        local first = pos + 8
        local last = first + subSize - 1
        if last > total then return nil end
        if subType == 'NAME' then
            return lower(trimZero(string.sub(data, first, last)))
        end
        pos = last + 1
    end
    return nil
end

local function configuredOfficialMasters()
    local dbg = debugConfig()
    local configured = dbg.actorDatabaseDumpOfficialMasters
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
    local candidates = {
        findLoadedContentFile(masterName),
        tostring(masterName),
        lower(masterName),
    }
    local seen = {}
    for _, candidate in ipairs(candidates) do
        if candidate ~= '' and not seen[candidate] then
            seen[candidate] = true
            local ok, handle, err = pcall(vfs.open, candidate)
            if ok and handle then return handle, candidate end
            if not ok then err = handle end
        end
    end
    return nil, nil
end

local function closeMasterScanHandle(scan)
    if not scan or not scan.handle then return end
    pcall(function() scan.handle:close() end)
    scan.handle = nil
end

local function beginOfficialMasterScan()
    state.officialNpcIds = {}
    state.officialCreatureIds = {}
    state.masterScan = {
        masters = configuredOfficialMasters(),
        index = 1,
        handle = nil,
        name = nil,
        recordsRead = 0,
        npcsFound = 0,
        creaturesFound = 0,
        failed = false,
        failureReason = nil,
    }
    state.phase = 'scan-masters'
    if requiemDebugEnabled() then print(TAG .. ' SOURCE_SCAN_BEGIN | exact NPC_/CREA whitelist from official ESM3 masters') end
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
    if requiemDebugEnabled() then print(string.format(
        '%s SOURCE_MASTER_END|%s|records=%d|npcIds=%d|creatureIds=%d',
        TAG,
        tostring(scan.name or ''),
        scan.recordsRead,
        scan.npcsFound,
        scan.creaturesFound
    )) end
    closeMasterScanHandle(scan)
    scan.name = nil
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

    if recordType == 'NPC_' or recordType == 'CREA' then
        local data = safeCall(function() return scan.handle:read(recordSize) end, nil)
        if not data or #data < recordSize then
            scan.failed = true
            scan.failureReason = 'truncated ' .. recordType .. ' record in ' .. tostring(scan.name)
            return false, 'truncated-record'
        end
        local id = findNameSubrecord(data)
        if id and id ~= '' then
            if recordType == 'NPC_' then
                if not state.officialNpcIds[id] then scan.npcsFound = scan.npcsFound + 1 end
                state.officialNpcIds[id] = true
            else
                if not state.officialCreatureIds[id] then scan.creaturesFound = scan.creaturesFound + 1 end
                state.officialCreatureIds[id] = true
            end
        end
    else
        local ok = pcall(function() scan.handle:seek('cur', recordSize) end)
        if not ok then
            scan.failed = true
            scan.failureReason = 'seek failed in ' .. tostring(scan.name)
            return false, 'seek-failed'
        end
    end

    return true, 'record'
end

-- ---------------------------------------------------------------------------
-- Runtime actor collection helpers
-- ---------------------------------------------------------------------------

local function readBaseStat(getter, actor)
    if type(getter) ~= 'function' then return nil end
    return safeCall(function()
        local stat = getter(actor)
        if not stat then return nil end
        return numeric(stat.base, numeric(stat.current, numeric(stat.modified, 0)))
    end, nil)
end

local function readCurrentStat(getter, actor)
    if type(getter) ~= 'function' then return nil end
    return safeCall(function()
        local stat = getter(actor)
        if not stat then return nil end
        return numeric(stat.current, numeric(stat.modified, numeric(stat.base, 0)))
    end, nil)
end

local function collectAttributes(actor)
    local out = {}
    local stats = Actor.stats and Actor.stats.attributes
    for _, id in ipairs(ATTRIBUTE_IDS) do
        local value = readBaseStat(stats and stats[id], actor)
        if value ~= nil then out[id] = value end
    end
    return out
end

local function collectNpcSkills(actor)
    local out = {}
    local skills = NPC.stats and NPC.stats.skills
    for _, id in ipairs(SKILL_IDS) do
        local value = readBaseStat(skills and skills[id], actor)
        if value ~= nil then out[id] = value end
    end
    return out
end

local function collectResources(actor)
    local dynamic = Actor.stats and Actor.stats.dynamic
    return {
        health = readBaseStat(dynamic and dynamic.health, actor),
        magicka = readBaseStat(dynamic and dynamic.magicka, actor),
        fatigue = readBaseStat(dynamic and dynamic.fatigue, actor),
    }
end

local function collectAi(actor)
    local ai = Actor.stats and Actor.stats.ai
    return {
        hello = readBaseStat(ai and ai.hello, actor),
        fight = readBaseStat(ai and ai.fight, actor),
        flee = readBaseStat(ai and ai.flee, actor),
        alarm = readBaseStat(ai and ai.alarm, actor),
    }
end

local function collectLevel(actor)
    return safeCall(function()
        local stat = Actor.stats.level(actor)
        return numeric(stat.current, numeric(stat.base, 0))
    end, 0)
end

local function collectNpcReputation(actor)
    local getter = NPC.stats and NPC.stats.reputation
    return readCurrentStat(getter, actor)
end

local function collectNpcFactions(actor)
    local out = asArray()
    local ids = safeCall(function() return NPC.getFactions(actor) end, {}) or {}
    local sorted = {}
    for _, id in pairs(ids) do sorted[#sorted + 1] = tostring(id) end
    table.sort(sorted)
    for _, factionId in ipairs(sorted) do
        out[#out + 1] = {
            id = factionId,
            rank = safeCall(function() return NPC.getFactionRank(actor, factionId) end, 0),
            reputation = safeCall(function() return NPC.getFactionReputation(actor, factionId) end, 0),
            expelled = safeCall(function() return NPC.isExpelled(actor, factionId) end, false),
        }
    end
    return out
end

local function collectServices(record)
    local out = {}
    local services = safeField(record, 'servicesOffered', nil)
    if services then
        pcall(function()
            for key, value in pairs(services) do out[tostring(key)] = value == true end
        end)
    end
    return out
end

local function vectorToTable(value)
    if value == nil then return nil end
    local x = safeField(value, 'x', nil)
    local y = safeField(value, 'y', nil)
    local z = safeField(value, 'z', nil)
    if x == nil and y == nil and z == nil then return nil end
    return { x = numeric(x, 0), y = numeric(y, 0), z = numeric(z, 0) }
end

local function collectTravel(record)
    local out = asArray()
    local destinations = safeField(record, 'travelDestinations', nil)
    if not destinations then return out end
    pcall(function()
        for _, destination in ipairs(destinations) do
            out[#out + 1] = {
                cellId = safeField(destination, 'cellId', ''),
                position = vectorToTable(safeField(destination, 'position', nil)),
                rotation = vectorToTable(safeField(destination, 'rotation', nil)),
            }
        end
    end)
    return out
end

local function collectInventory(actor)
    local result = {
        status = 'unavailable',
        resolvedBefore = nil,
        resolvedAfter = nil,
        entries = asArray(),
    }

    local inventory = safeCall(function() return Actor.inventory(actor) end, nil)
    if not inventory then return result end
    result.resolvedBefore = safeCall(function() return inventory:isResolved() end, nil)

    local ok, objects = pcall(function() return inventory:getAll() end)
    if not ok or not objects then
        result.status = 'read-failed'
        result.resolvedAfter = safeCall(function() return inventory:isResolved() end, nil)
        return result
    end

    local counts = {}
    local readOk = pcall(function()
        for _, item in pairs(objects) do
            local id = tostring(item.recordId or '')
            if id ~= '' then
                counts[id] = (counts[id] or 0) + math.max(1, math.floor(numeric(item.count, 1)))
            end
        end
    end)

    result.resolvedAfter = safeCall(function() return inventory:isResolved() end, nil)
    if not readOk then
        result.status = 'enumeration-failed'
        return result
    end

    for _, id in ipairs(sortedKeys(counts)) do
        result.entries[#result.entries + 1] = { id = id, count = counts[id] }
    end

    if result.resolvedBefore == false and result.resolvedAfter == true then
        result.status = 'resolved-snapshot'
    elseif result.resolvedAfter == true then
        result.status = 'resolved'
    elseif result.resolvedAfter == false then
        result.status = 'unresolved-view'
    else
        result.status = 'read'
    end
    return result
end

local function collectEquipment(actor)
    local out = {}
    for _, slot in ipairs(EQUIPMENT_SLOTS) do
        if slot[2] ~= nil then
            local item = safeCall(function() return Actor.getEquipment(actor, slot[2]) end, nil)
            if item then out[slot[1]] = tostring(item.recordId or '') end
        end
    end
    return out
end

local function spellBucket(spell)
    local t = safeField(spell, 'type', nil)
    local spellTypes = core.magic and core.magic.SPELL_TYPE or {}
    if t == spellTypes.Ability then return 'abilities' end
    if t == spellTypes.Power then return 'powers' end
    if t == spellTypes.Disease then return 'diseases' end
    if t == spellTypes.Blight then return 'blights' end
    if t == spellTypes.Curse then return 'curses' end
    return 'spells'
end

local function collectMagic(actor)
    local out = {
        spells = asArray(), powers = asArray(), abilities = asArray(),
        diseases = asArray(), blights = asArray(), curses = asArray(),
    }

    local actorSpells = safeCall(function() return Actor.spells(actor) end, nil)
    if not actorSpells then return out end

    local all = {}
    pcall(function()
        for i = 1, #actorSpells do
            local spell = actorSpells[i]
            if spell then
                all[#all + 1] = {
                    id = tostring(safeField(spell, 'id', '')),
                    name = tostring(safeField(spell, 'name', '')),
                    type = safeField(spell, 'type', nil),
                    cost = numeric(safeField(spell, 'cost', 0), 0),
                    bucket = spellBucket(spell),
                }
            end
        end
    end)

    table.sort(all, function(a, b)
        if a.bucket ~= b.bucket then return a.bucket < b.bucket end
        return a.id < b.id
    end)
    for _, spell in ipairs(all) do
        local bucket = spell.bucket
        spell.bucket = nil
        out[bucket][#out[bucket] + 1] = spell
    end
    return out
end

local function creatureTypeName(value)
    local t = Creature.TYPE or {}
    if value == t.Creatures then return 'creature' end
    if value == t.Daedra then return 'daedra' end
    if value == t.Humanoid then return 'humanoid' end
    if value == t.Undead then return 'undead' end
    return tostring(value or '')
end

local function collectCreatureAttacks(record)
    local out = asArray()
    local raw = safeField(record, 'attack', nil)
    if not raw then return out end
    for i = 1, 3 do
        local minDamage = safeCall(function() return raw[(i - 1) * 2 + 1] end, nil)
        local maxDamage = safeCall(function() return raw[(i - 1) * 2 + 2] end, nil)
        if minDamage ~= nil or maxDamage ~= nil then
            out[#out + 1] = {
                index = i,
                minDamage = numeric(minDamage, 0),
                maxDamage = numeric(maxDamage, 0),
            }
        end
    end
    return out
end

local function collectNpc(record, actor)
    return {
        kind = 'npc',
        id = tostring(safeField(record, 'id', actor.recordId or '')),
        name = tostring(safeField(record, 'name', '')),
        race = tostring(safeField(record, 'race', '')),
        class = tostring(safeField(record, 'class', '')),
        level = collectLevel(actor),

        flags = {
            autocalc = safeField(record, 'isAutocalc', false) == true,
            essential = safeField(record, 'isEssential', false) == true,
            persistent = safeField(record, 'isPersistent', false) == true,
            respawning = safeField(record, 'isRespawning', false) == true,
            male = safeField(record, 'isMale', false) == true,
        },
        appearance = {
            model = tostring(safeField(record, 'model', '')),
            head = tostring(safeField(record, 'head', '')),
            hair = tostring(safeField(record, 'hair', '')),
            bloodType = numeric(safeField(record, 'bloodType', 0), 0),
        },

        attributes = collectAttributes(actor),
        skills = collectNpcSkills(actor),
        resources = collectResources(actor),
        ai = collectAi(actor),

        faction = {
            memberships = collectNpcFactions(actor),
            reputation = collectNpcReputation(actor),
        },
        social = {
            baseDisposition = numeric(safeField(record, 'baseDisposition', 0), 0),
            custom = {},
        },
        economy = {
            baseGold = numeric(safeField(record, 'baseGold', 0), 0),
            services = collectServices(record),
        },

        travel = collectTravel(record),
        inventory = collectInventory(actor),
        equipment = collectEquipment(actor),
        magic = collectMagic(actor),
        mwscript = tostring(safeField(record, 'mwscript', '')),

        -- Requiem-owned canonical design fields.
        perks = asArray(),
        tags = asArray(actorTagRules.toList(actorTagRules.classify({
            kind='npc', id=tostring(safeField(record, 'id', actor.recordId or '')),
            name=tostring(safeField(record, 'name', '')), race=tostring(safeField(record, 'race', '')),
            class=tostring(safeField(record, 'class', '')),
        }))),
        combat = {},
        custom = {},
    }
end

local function collectCreature(record, actor)
    local primaryFaction = safeField(record, 'primaryFaction', nil)
    return {
        kind = 'creature',
        id = tostring(safeField(record, 'id', actor.recordId or '')),
        name = tostring(safeField(record, 'name', '')),
        level = collectLevel(actor),
        creatureType = creatureTypeName(safeField(record, 'type', nil)),
        baseCreature = tostring(safeField(record, 'baseCreature', '') or ''),

        flags = {
            autocalc = safeField(record, 'isAutocalc', false) == true,
            essential = safeField(record, 'isEssential', false) == true,
            persistent = safeField(record, 'isPersistent', false) == true,
            respawning = safeField(record, 'isRespawning', false) == true,
            biped = safeField(record, 'isBiped', false) == true,
            canWalk = safeField(record, 'canWalk', false) == true,
            canSwim = safeField(record, 'canSwim', false) == true,
            canFly = safeField(record, 'canFly', false) == true,
            canUseWeapons = safeField(record, 'canUseWeapons', false) == true,
        },
        appearance = {
            model = tostring(safeField(record, 'model', '')),
            bloodType = numeric(safeField(record, 'bloodType', 0), 0),
        },

        attributes = collectAttributes(actor),
        skills = {
            combat = numeric(safeField(record, 'combatSkill', 0), 0),
            magic = numeric(safeField(record, 'magicSkill', 0), 0),
            stealth = numeric(safeField(record, 'stealthSkill', 0), 0),
        },
        resources = collectResources(actor),
        ai = collectAi(actor),

        faction = {
            primary = primaryFaction and tostring(primaryFaction) or '',
            rank = numeric(safeField(record, 'primaryFactionRank', 0), 0),
        },
        economy = {
            baseGold = numeric(safeField(record, 'baseGold', 0), 0),
            services = collectServices(record),
        },
        creature = {
            soulValue = numeric(safeField(record, 'soulValue', 0), 0),
            attacks = collectCreatureAttacks(record),
        },

        travel = collectTravel(record),
        inventory = collectInventory(actor),
        equipment = collectEquipment(actor),
        magic = collectMagic(actor),
        mwscript = tostring(safeField(record, 'mwscript', '')),

        -- Requiem-owned canonical design fields. Creature combat personalities,
        -- charge attacks, immunities, boss logic, etc. will live here.
        perks = asArray(),
        tags = asArray(actorTagRules.toList(actorTagRules.classify({
            kind='creature', id=tostring(safeField(record, 'id', actor.recordId or '')),
            name=tostring(safeField(record, 'name', '')), model=tostring(safeField(record, 'model', '')),
            creatureType=creatureTypeName(safeField(record, 'type', nil)),
        }))),
        combat = {},
        custom = {},
    }
end

local function emitJsonRecord(kind, recordId, ordinal, json)
    local dbg = debugConfig()
    local chunkSize = math.max(512, math.floor(tonumber(dbg.actorDatabaseDumpChunkSize) or 6000))
    local totalChunks = math.max(1, math.ceil(#json / chunkSize))

    if requiemDebugEnabled() then print(string.format(
        '%s ACTOR_BEGIN|%s|%s|%d|%d|%d',
        TAG, tostring(kind), tostring(recordId), ordinal, totalChunks, #json
    )) end
    for chunkIndex = 1, totalChunks do
        local first = ((chunkIndex - 1) * chunkSize) + 1
        local last = math.min(#json, chunkIndex * chunkSize)
        if requiemDebugEnabled() then print(string.format(
            '%s ACTOR_CHUNK|%s|%s|%d|%s',
            TAG, tostring(kind), tostring(recordId), chunkIndex, string.sub(json, first, last)
        )) end
    end
    if requiemDebugEnabled() then print(string.format('%s ACTOR_END|%s|%s|%d', TAG, tostring(kind), tostring(recordId), ordinal)) end
end

local function removeTemporaryActor(actor)
    if not actor then return end
    pcall(function()
        if actor:isValid() then actor:remove() end
    end)
end

local function exportOne(entry, ordinal)
    local actor
    local okCreate, createResult = pcall(function() return world.createObject(entry.record.id, 1) end)
    if okCreate then actor = createResult end
    if not actor then return false, 'createObject failed: ' .. tostring(createResult) end

    local okCollect, result = pcall(function()
        if entry.kind == 'npc' then return collectNpc(entry.record, actor) end
        return collectCreature(entry.record, actor)
    end)
    if not okCollect then
        removeTemporaryActor(actor)
        return false, 'collect failed: ' .. tostring(result)
    end

    local okEncode, json = pcall(jsonEncode, result)
    if not okEncode then
        removeTemporaryActor(actor)
        return false, 'json encode failed: ' .. tostring(json)
    end

    emitJsonRecord(entry.kind, entry.record.id, ordinal, json)
    removeTemporaryActor(actor)
    return true
end

local function appendAllRecords(out, kind, records, includePlayer)
    for _, record in ipairs(records) do
        local id = lower(record.id)
        if id ~= '' and (kind ~= 'npc' or includePlayer or id ~= 'player') then
            out[#out + 1] = { kind = kind, record = record }
        end
    end
end

local function appendOfficialRecords(out, kind, ids, records, includePlayer)
    for id, _ in pairs(ids) do
        if kind ~= 'npc' or includePlayer or id ~= 'player' then
            local record = records[id]
            if record then
                out[#out + 1] = { kind = kind, record = record }
            else
                state.missingOfficialRecords = state.missingOfficialRecords + 1
                if requiemDebugEnabled() then print(string.format('%s SOURCE_MISSING|kind=%s|id=%s', TAG, kind, id)) end
            end
        end
    end
end

local function makeRecordList()
    local dbg = debugConfig()
    local includePlayer = dbg.actorDatabaseDumpIncludePlayerRecord == true
    local officialOnly = dbg.actorDatabaseDumpOfficialOnly ~= false
    local out = {}

    if officialOnly then
        appendOfficialRecords(out, 'npc', state.officialNpcIds, NPC.records, includePlayer)
        appendOfficialRecords(out, 'creature', state.officialCreatureIds, Creature.records, includePlayer)
    else
        appendAllRecords(out, 'npc', NPC.records, includePlayer)
        appendAllRecords(out, 'creature', Creature.records, includePlayer)
    end

    local kindOrder = { npc = 1, creature = 2 }
    table.sort(out, function(a, b)
        if a.kind ~= b.kind then
            return (kindOrder[a.kind] or 99) < (kindOrder[b.kind] or 99)
        end
        return lower(a.record.id) < lower(b.record.id)
    end)
    return out
end

local function beginExport()
    state.records = makeRecordList()
    state.index = 1
    state.total = #state.records
    state.exported = 0
    state.exportedNpcs = 0
    state.exportedCreatures = 0
    state.failed = 0
    state.phase = 'export'

    if requiemDebugEnabled() then print(string.format(
        '%s BEGIN|schema=%d|requiem=0.90e|openmwApi=%s|records=%d|officialNpcIds=%d|officialCreatureIds=%d|missing=%d|inventoryPolicy=read-and-report-resolution|format=json-chunks',
        TAG,
        SCHEMA_VERSION,
        tostring(core.API_REVISION or 'unknown'),
        state.total,
        #sortedKeys(state.officialNpcIds),
        #sortedKeys(state.officialCreatureIds),
        state.missingOfficialRecords
    )) end
end

local function finishDump()
    if requiemDebugEnabled() then print(string.format(
        '%s END|schema=%d|records=%d|exported=%d|npcs=%d|creatures=%d|failed=%d|missingOfficial=%d',
        TAG,
        SCHEMA_VERSION,
        state.total,
        state.exported,
        state.exportedNpcs,
        state.exportedCreatures,
        state.failed,
        state.missingOfficialRecords
    )) end
    if requiemDebugEnabled() then print(TAG .. ' READY | upload this openmw.log or run tools/extract_actor_dump.py on it') end

    closeMasterScanHandle(state.masterScan)
    state.running = false
    state.phase = 'idle'
    state.records = nil
    state.masterScan = nil
    state.player = nil
end

local function abortDump(reason)
    if requiemDebugEnabled() then print(TAG .. ' ABORT | ' .. tostring(reason or 'unknown')) end
    closeMasterScanHandle(state.masterScan)
    state.running = false
    state.phase = 'idle'
    state.records = nil
    state.masterScan = nil
    state.player = nil
end

local function startDump()
    if not enabled() then return end
    if state.running then
        if requiemDebugEnabled() then print(TAG .. ' START IGNORED | dump already running') end
        return
    end

    local player = world.players and world.players[1] or nil
    if not player then
        state.pendingStart = true
        return
    end

    state.pendingStart = false
    state.player = player
    state.running = true
    state.missingOfficialRecords = 0

    if debugConfig().actorDatabaseDumpOfficialOnly ~= false then
        beginOfficialMasterScan()
    else
        state.officialNpcIds = {}
        state.officialCreatureIds = {}
        beginExport()
    end
end

local function updateMasterScan()
    local scan = state.masterScan
    if not scan then return abortDump('missing master scan state') end
    if scan.failed then return abortDump(scan.failureReason) end

    local limit = math.max(1, math.floor(tonumber(debugConfig().actorDatabaseDumpMasterScanRecordsPerFrame) or 1500))
    local processed = 0
    while processed < limit do
        if not scan.handle and scan.index > #scan.masters then
            if requiemDebugEnabled() then print(string.format(
                '%s SOURCE_SCAN_END|npcIds=%d|creatureIds=%d',
                TAG,
                #sortedKeys(state.officialNpcIds),
                #sortedKeys(state.officialCreatureIds)
            )) end
            return beginExport()
        end

        local ok, status = scanOneEsmRecord(scan)
        if not ok then
            if scan.failed then return abortDump(scan.failureReason) end
            if status == 'no-open-master' and scan.index > #scan.masters then
                if requiemDebugEnabled() then print(string.format(
                    '%s SOURCE_SCAN_END|npcIds=%d|creatureIds=%d',
                    TAG,
                    #sortedKeys(state.officialNpcIds),
                    #sortedKeys(state.officialCreatureIds)
                )) end
                return beginExport()
            end
            return abortDump('official master scan failed: ' .. tostring(status))
        end
        processed = processed + 1
    end
end

local function updateExport()
    local dbg = debugConfig()
    local batchSize = math.max(1, math.floor(tonumber(dbg.actorDatabaseDumpBatchSize) or 4))
    local progressEvery = math.max(1, math.floor(tonumber(dbg.actorDatabaseDumpProgressEvery) or 250))

    local processed = 0
    while processed < batchSize and state.index <= state.total do
        local ordinal = state.index
        local entry = state.records[state.index]
        state.index = state.index + 1
        processed = processed + 1

        local ok, err = exportOne(entry, ordinal)
        if ok then
            state.exported = state.exported + 1
            if entry.kind == 'npc' then
                state.exportedNpcs = state.exportedNpcs + 1
            else
                state.exportedCreatures = state.exportedCreatures + 1
            end
        else
            state.failed = state.failed + 1
            if requiemDebugEnabled() then print(string.format(
                '%s ERROR|kind=%s|id=%s|index=%d|%s',
                TAG,
                tostring(entry and entry.kind or ''),
                tostring(entry and entry.record and entry.record.id or ''),
                ordinal,
                tostring(err)
            )) end
        end

        if ordinal % progressEvery == 0 or ordinal == state.total then
            if requiemDebugEnabled() then print(string.format(
                '%s PROGRESS|%d|%d|exported=%d|npcs=%d|creatures=%d|failed=%d',
                TAG, ordinal, state.total, state.exported,
                state.exportedNpcs, state.exportedCreatures, state.failed
            )) end
        end
    end

    if state.index > state.total then finishDump() end
end

local function onUpdate(_dt)
    if state.pendingStart and not state.running and enabled() then startDump() end
    if not state.running then return end

    if state.phase == 'scan-masters' then
        updateMasterScan()
    elseif state.phase == 'export' then
        updateExport()
    end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
    eventHandlers = {
        [EVENT_START] = startDump,
    },
}
