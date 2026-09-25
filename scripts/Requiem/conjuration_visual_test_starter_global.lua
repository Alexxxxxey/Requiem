---@omw-context global
-- Morrowind Requiem v0.96z81fr
-- TD/OAAB Conjuration visual review lineup.
--
-- Dedicated startup fixture: finds candidate Creature records by their stable
-- TD/OAAB-style ids (T_* / AB_*) and spawns one representative of each in a
-- passive formation in front of the player.  Nothing here is balance logic.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')

local Creature = types.Creature

local START_DELAY = 1.75
local PASSIVE_EVENT = 'RequiemConjurationVisualTestPassive'

local elapsed = 0.0
local spawned = false
local passiveRefreshElapsed = 0.0
local passiveRefreshRemaining = 3.0
local spawnedActors = {}
local usedRecordIds = {}

local function valid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function isTdOrOaabId(id)
    id = lower(id)
    return id:sub(1, 2) == 't_' or id:sub(1, 3) == 'ab_'
end

local function groupMatches(haystack, group)
    for _, token in ipairs(group or {}) do
        if haystack:find(lower(token), 1, true) then return true end
    end
    return false
end

local function matches(record, entry)
    local id = lower(record and record.id)
    if id == '' or not isTdOrOaabId(id) then return false end
    if usedRecordIds[id] then return false end

    local name = lower(record and record.name)
    local haystack = id .. ' ' .. name

    for _, group in ipairs(entry.groups or {}) do
        if not groupMatches(haystack, group) then return false end
    end
    for _, token in ipairs(entry.exclude or {}) do
        if haystack:find(lower(token), 1, true) then return false end
    end
    return true
end

local function matchScore(record, entry)
    local id = lower(record and record.id)
    local name = lower(record and record.name)
    local score = #id + (#name * 0.15)

    -- Prefer ordinary creature records over obviously special/quest/test forms.
    for _, token in ipairs({ 'unique', 'quest', 'test', 'boss', 'named' }) do
        if id:find(token, 1, true) then score = score + 120 end
    end
    -- Summon-specific copies are perfectly acceptable for this visual review,
    -- but prefer a generic base record when one exists.
    if id:find('summon', 1, true) then score = score + 15 end

    if entry.prefer then
        for _, token in ipairs(entry.prefer) do
            if id:find(lower(token), 1, true) or name:find(lower(token), 1, true) then
                score = score - 20
            end
        end
    end
    return score
end

local function findRecord(entry)
    local best, bestScore = nil, nil
    for _, record in ipairs(Creature.records) do
        if matches(record, entry) then
            local score = matchScore(record, entry)
            if best == nil or score < bestScore then
                best = record
                bestScore = score
            end
        end
    end
    return best
end

local entries = {
    -- Daedra / Oblivion summons.
    { label='Dark Seducer', groups={{'seducer'}, {'dark'}} },
    { label='Seducer', groups={{'seducer'}}, exclude={'dark'} },
    { label='Rock Biter Clannfear', groups={{'clannfear','clfr'}, {'rock','biter','lesser'}} },
    { label='Ogrim', groups={{'ogrim'}} },
    { label='Spider Daedra', groups={{'spider'}, {'daedra','dae'}} },
    { label='Herne', groups={{'herne'}} },
    { label='Vermai', groups={{'vermai'}} },
    { label='Morphoid Daedra', groups={{'morphoid','morph'}} },
    { label='Auroran', groups={{'auroran'}} },
    { label='Verminoth', groups={{'verminoth'}} },

    -- OAAB Atronach Monarch candidates.  Fallback token groups are broad on
    -- purpose; usedRecordIds prevents the same record from filling two slots.
    { label='Flame Atronach Monarch', groups={{'monarch'}, {'flame','fire'}} },
    { label='Frost Atronach Monarch', groups={{'monarch'}, {'frost','ice'}} },
    { label='Storm Atronach Monarch', groups={{'monarch'}, {'storm','shock'}} },

    -- Undead / spirits.
    { label='Skeleton Champion', groups={{'skeleton','skel'}, {'champion','champ'}} },
    { label='Draugr', groups={{'draugr'}} },
    { label='Bonelord Warder', groups={{'bonelord','bone_lord'}, {'warder','ward'}} },
    { label='Barrowguard', groups={{'barrowguard','barrow_guard','barrow'}, {'guard'}} , exclude={'minotaur'} },
    { label='Minotaur Barrowguard', groups={{'minotaur','mino'}, {'barrowguard','barrow_guard','barrow'}} },
    { label='Ghost', groups={{'ghost'}} },
    { label='Wraith', groups={{'wraith'}} },
    { label='Dwarven Spectre', groups={{'spectre','specter'}, {'dwarven','dwemer','dwe'}} },
    { label='Welkynd Spirit', groups={{'welkynd'}, {'spirit','ghost','spectre'}} },

    -- Other potentially useful summon families for later discussion.
    { label='Centurion Spider', groups={{'centurion'}, {'spider'}} },
    { label='Steam Centurion', groups={{'steam'}, {'centurion'}} },
    { label='Spriggan', groups={{'spriggan'}} },
    { label='Ice Wraith', groups={{'ice','frost'}, {'wraith'}} },
}

local function sendPassive(actor, label, recordId)
    if not valid(actor) then return end
    pcall(function()
        actor:sendEvent(PASSIVE_EVENT, {
            label = label,
            recordId = recordId,
        })
    end)
end

local function spawnOne(player, entry, slot)
    local record = findRecord(entry)
    if not record then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] NOT FOUND | slot=%02d | %s', slot, entry.label)) end
        return nil
    end

    local id = tostring(record.id)
    usedRecordIds[lower(id)] = true

    local okCreate, actor = pcall(world.createObject, id, 1)
    if not okCreate or not actor then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] CREATE FAILED | slot=%02d | %s | id=%s | err=%s',
            slot, entry.label, id, tostring(actor))) end
        return nil
    end

    pcall(actor.setSaveState, actor, false)

    local columns = 5
    local column = (slot - 1) % columns
    local row = math.floor((slot - 1) / columns)
    local sideOffset = (column - ((columns - 1) / 2)) * 650.0
    local forwardDistance = 900.0 + row * 600.0
    local offset = player.rotation * require('openmw.util').vector3(sideOffset, forwardDistance, 0.0)

    local okTeleport, teleportErr = pcall(function()
        actor:teleport(player.cell, player.position + offset, { onGround = true })
    end)
    if not okTeleport then
        pcall(function() actor:remove() end)
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] TELEPORT FAILED | slot=%02d | %s | id=%s | err=%s',
            slot, entry.label, id, tostring(teleportErr))) end
        return nil
    end

    sendPassive(actor, entry.label, id)
    if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] SPAWN | slot=%02d | label=%s | id=%s | name=%s | row=%d col=%d',
        slot, entry.label, id, tostring(record.name or ''), row + 1, column + 1)) end
    return actor
end

local function spawnLineup()
    local player = world.players and world.players[1] or nil
    if not valid(player) or not player.cell then return false end

    local found = 0
    for slot, entry in ipairs(entries) do
        local actor = spawnOne(player, entry, slot)
        if actor then
            found = found + 1
            table.insert(spawnedActors, {
                actor = actor,
                label = entry.label,
                recordId = tostring(actor.recordId or ''),
            })
        end
    end

    if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] READY | spawned=%d/%d | TD/OAAB visual candidates | passive=true',
        found, #entries)) end
    return true
end

return {
    engineHandlers = {
        onUpdate = function(dt)
            if not spawned then
                elapsed = elapsed + (tonumber(dt) or 0.0)
                if elapsed >= START_DELAY then
                    spawned = spawnLineup()
                end
                return
            end

            -- Re-send the passive marker briefly after creation so actors whose
            -- local scripts activate a frame later still become harmless.
            if passiveRefreshRemaining > 0.0 then
                passiveRefreshElapsed = passiveRefreshElapsed + (tonumber(dt) or 0.0)
                passiveRefreshRemaining = passiveRefreshRemaining - (tonumber(dt) or 0.0)
                if passiveRefreshElapsed >= 0.25 then
                    passiveRefreshElapsed = 0.0
                    for _, item in ipairs(spawnedActors) do
                        sendPassive(item.actor, item.label, item.recordId)
                    end
                end
            end
        end,
    },
}
