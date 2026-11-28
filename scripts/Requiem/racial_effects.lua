---@omw-context local
-- Morrowind Requiem v0.96z81al
-- Racial traits runtime. Reconciles the actor's spellbook with the current race,
-- removes only known vanilla racial spells, and grants the new Requiem package.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local racial = require('scripts.Requiem.racial_traits')
local traitRuntime = require('scripts.Requiem.actor_traits').new({
    self=self,Actor=types.Actor,core=core,interfaces=I,
    kind=function()
        if self.type==types.Player then return 'player' end
        if types.NPC.objectIsInstance(self) then return 'npc' end
        return 'creature'
    end,
})

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local cfg = racial.config()
local TAG = '[Requiem:Races]'

local elapsed = 0.0
local lastRace = nil
local priorTraitRevision = nil

local function actorRace()
    if not NPC.objectIsInstance(self) then return '' end
    local ok, record = pcall(NPC.record, self)
    if not ok or not record then return '' end
    return racial.normalizeRace(record.race)
end

local function removeId(spellbook, id)
    if not spellbook or tostring(id or '') == '' then return false end
    if spellbook[id] == nil then return false end
    local ok = pcall(function() spellbook:remove(id) end)
    return ok
end

local function addId(spellbook, id)
    if not spellbook or tostring(id or '') == '' then return false end
    if spellbook[id] ~= nil then return false end
    local record = core.magic.spells.records[id]
    if not record then return false end
    local ok = pcall(function() spellbook:add(record) end)
    return ok
end

local function reconcile()
    if cfg.enabled == false or not NPC.objectIsInstance(self) then return end
    local race = actorRace()
    if race == '' then return end
    local spellbook = Actor.spells(self)
    if not spellbook then return end

    local removedLegacy, removedForeign, added = 0, 0, 0
    for _, id in ipairs(racial.legacySpellIds()) do
        if removeId(spellbook, id) then removedLegacy = removedLegacy + 1 end
    end

    local profile = racial.profile(race)
    local wanted = {}
    if profile then
        for _, def in ipairs(profile.spells or {}) do wanted[def.id] = true end
    end
    for _, id in ipairs(racial.allTraitSpellIds()) do
        if not wanted[id] and removeId(spellbook, id) then removedForeign = removedForeign + 1 end
    end
    if profile then
        for _, def in ipairs(profile.spells or {}) do
            if addId(spellbook, def.id) then added = added + 1 end
        end
    end

    if self.type == Player then
        for _, def in ipairs(require('scripts.Requiem.ability_catalog').all()) do
            if def.requiredRace then
                local allowed = string.lower(tostring(def.requiredRace)) == race
                if allowed then
                    if addId(spellbook, def.spellId) then added = added + 1 end
                else
                    removeId(spellbook, def.spellId)
                    if def.mode == 'toggleEffect' and I.RequiemAbilities and type(I.RequiemAbilities.deactivateById) == 'function' then
                        pcall(I.RequiemAbilities.deactivateById, def.id, true)
                    end
                end
            end
        end
    end

    if race ~= lastRace and cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s APPLY | actor=%s | race=%s | passive=%d | added=%d | legacyRemoved=%d | foreignRemoved=%d',
            TAG, tostring(self), race, profile and #(profile.spells or {}) or 0, added, removedLegacy, removedForeign)) end
    end
    lastRace = race
end

local function reset()
    elapsed = 999.0
    lastRace = nil
    priorTraitRevision = nil
    traitRuntime.onInit()
end

local function onUpdate(dt)
    traitRuntime.update()
    if not NPC.objectIsInstance(self) then return end
    local traitRevision = traitRuntime.getRevision()
    if traitRevision ~= priorTraitRevision then
        -- A departing general category can restore a native racial spell that
        -- its removal package owned. Clear replaced race spells in this same
        -- update, before returning to the otherwise stable NPC race package.
        lastRace = nil
        elapsed = 999.0
        priorTraitRevision = traitRevision
    end
    -- NPC races need reconciliation only after init/load or a trait-profile
    -- change. Player chargen retains the periodic race check.
    if self.type ~= Player and lastRace ~= nil then return end
    elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
    local interval = math.max(0.1, tonumber(cfg.reconcileIntervalSeconds) or 0.5)
    if elapsed < interval then return end
    elapsed = 0.0
    reconcile()
end

return {
    interfaceName='RequiemActorTraits',
    interface={version=1,getProfile=traitRuntime.getProfile,getRevision=traitRuntime.getRevision},
    engineHandlers = {
        onInit=reset,onUpdate=onUpdate,
        onLoad=function(data)
            elapsed=999.0;lastRace=nil;priorTraitRevision=nil
            traitRuntime.onLoad(type(data)=='table' and data.actorTraits or nil)
        end,
        onSave=function() return {actorTraits=traitRuntime.onSave()} end,
    },
    eventHandlers={RequiemActorTagsSet=traitRuntime.invalidate},
}
