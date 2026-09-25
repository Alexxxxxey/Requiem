---@omw-context player npc creature
-- Morrowind Requiem v0.96z81gx ACTOR TAG CONSOLE TEST
-- Local canonical tag authority for Player/NPC/Creature instances.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local rules = require('scripts.Requiem.actor_tag_rules')

local Player, NPC, Creature = types.Player, types.NPC, types.Creature
local baseSet, runtimeAdd, runtimeRemove = {}, {}, {}
local initialized = false

local function lower(v) return string.lower(tostring(v or '')) end
local function recordDescriptor()
    if self.type == Player or NPC.objectIsInstance(self) then
        local ok, rec = pcall(NPC.record, self)
        return {
            kind = self.type == Player and 'player' or 'npc',
            id = lower(self.recordId),
            name = ok and rec and tostring(rec.name or '') or '',
            race = ok and rec and tostring(rec.race or '') or '',
            class = ok and rec and tostring(rec.class or '') or '',
        }
    end
    if Creature.objectIsInstance(self) then
        local ok, rec = pcall(Creature.record, self)
        local creatureType = ''
        if ok and rec then
            local t = Creature.TYPE or {}
            if rec.type == t.Creatures then creatureType = 'creature'
            elseif rec.type == t.Daedra then creatureType = 'daedra'
            elseif rec.type == t.Humanoid then creatureType = 'humanoid'
            elseif rec.type == t.Undead then creatureType = 'undead'
            else creatureType = tostring(rec.type or '') end
        end
        return {
            kind = 'creature', id = lower(self.recordId),
            name = ok and rec and tostring(rec.name or '') or '',
            model = ok and rec and tostring(rec.model or '') or '',
            creatureType = creatureType,
        }
    end
    return { kind = '' }
end

local function rebuild()
    baseSet = rules.classify(recordDescriptor())
    initialized = true
end
local function ensure() if not initialized then rebuild() end end
local function activeSet()
    ensure()
    local out = {}
    for tag, active in pairs(baseSet) do if active then out[tag] = true end end
    for tag, active in pairs(runtimeAdd) do if active then out[tag] = true end end
    for tag, active in pairs(runtimeRemove) do if active then out[tag] = nil end end
    return out
end
local function normalizeList(value)
    local out = {}
    if type(value) ~= 'table' then return out end
    for k, v in pairs(value) do
        local tag = type(k) == 'number' and v or (v == true and k or nil)
        tag = lower(tag)
        if tag ~= '' then out[tag] = true end
    end
    return out
end

local function has(tag) return rules.has(activeSet(), tag) end
local function hasAny(tags) return rules.hasAny(activeSet(), tags) end
local function hasAll(tags) return rules.hasAll(activeSet(), tags) end
local function getTags() return rules.toList(activeSet()) end
local function getTagSet() return activeSet() end

local function mutate(data)
    if type(data) ~= 'table' then return end
    if data.clearRuntime == true then runtimeAdd, runtimeRemove = {}, {} end
    if data.replace ~= nil then
        runtimeAdd = normalizeList(data.replace)
        runtimeRemove = {}
        for tag in pairs(baseSet) do if not runtimeAdd[tag] then runtimeRemove[tag] = true end end
    else
        for tag in pairs(normalizeList(data.add)) do runtimeAdd[tag] = true; runtimeRemove[tag] = nil end
        for tag in pairs(normalizeList(data.remove)) do runtimeRemove[tag] = true; runtimeAdd[tag] = nil end
    end
    if requiemDebugEnabled() then print(string.format('[Requiem:ActorTags] MUTATE | actor=%s | record=%s | tags=%s',
        tostring(self.id), tostring(self.recordId), table.concat(getTags(), ','))) end
end

local function consoleRequest(data)
    if type(data) ~= 'table' or data.requester == nil then return end
    local desc = recordDescriptor()
    data.requester:sendEvent('RequiemActorTagsConsoleResponse', {
        recordId = tostring(self.recordId or ''),
        name = tostring(desc.name or ''),
        kind = tostring(desc.kind or ''),
        tags = getTags(),
    })
end

local function reset()
    initialized = false; baseSet = {}; runtimeAdd = {}; runtimeRemove = {}; rebuild()
end
local function onLoad(data)
    reset()
    local saved = type(data) == 'table' and data.requiemActorTags or nil
    if type(saved) == 'table' then
        runtimeAdd = normalizeList(saved.add)
        runtimeRemove = normalizeList(saved.remove)
    end
end
local function onSave()
    return { requiemActorTags = { add=rules.toList(runtimeAdd), remove=rules.toList(runtimeRemove) } }
end

return {
    interfaceName = 'RequiemActorTags',
    interface = {
        version = 2,
        has = has, hasAny = hasAny, hasAll = hasAll,
        getTags = getTags, getTagSet = getTagSet,
    },
    engineHandlers = { onInit=reset, onLoad=onLoad, onSave=onSave },
    eventHandlers = { RequiemActorTagsSet=mutate, RequiemActorTagsConsoleRequest=consoleRequest },
}
