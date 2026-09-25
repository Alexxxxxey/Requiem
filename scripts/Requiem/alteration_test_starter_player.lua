---@omw-context player
-- Morrowind Requiem v0.96z81hp6a
-- Player-side setup for the current Alteration Mage Armor test slice only.
-- Keeps the old +1000 test Magicka pool without restoring Conjuration startup fixtures.

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')

local Actor = types.Actor
local NPC = types.NPC
local cfg = (((balance.magic or {}).alteration or {}).testBootstrap or {})
local applied = false
local refillDelay = nil

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

local function applyTestMagickaPool()
    if cfg.grantMaxMagickaTestEffect ~= true then return false end
    local testId = tostring(cfg.maxMagickaTestSpellId or 'requiem_test_max_magicka')
    if testId == '' then return false end

    local active = Actor.activeSpells(self)
    if not active then return false end

    -- Never stack the developer pool across reloads/setups. Also clear the old
    -- Conjuration-specific test effect if it survived from an earlier build.
    local removeIds = {}
    for _, activeSpell in pairs(active) do
        local id = tostring(activeSpell.id or '')
        if (id == testId or id == 'requiem_test_conjuration_magicka') and activeSpell.activeSpellId then
            removeIds[#removeIds + 1] = activeSpell.activeSpellId
        end
    end
    for _, activeId in ipairs(removeIds) do
        pcall(function() active:remove(activeId) end)
    end

    local record = core.magic.spells.records[testId]
    if not record then return false end
    local ok = pcall(function()
        active:add({
            id = testId,
            effects = { 0 },
            caster = self,
            stackable = false,
            ignoreResistances = true,
            ignoreSpellAbsorption = true,
            ignoreReflect = true,
        })
    end)
    if ok then refillDelay = 0.20 end
    return ok == true
end

local function setup()
    if cfg.enabled ~= true or applied then return end
    applied = true

    local skill = NPC.stats.skills.alteration(self)
    if skill then skill.base = math.max(0, math.floor(tonumber(cfg.setAlterationSkill) or 100)) end

    if cfg.grantAllImplementedSpells == true then
        local spellbook = Actor.spells(self)
        for _, meta in ipairs(catalog.forSchool('alteration', true)) do
            local record = core.magic.spells.records[meta.id]
            if record then spellbook:add(record) end
        end
    end

    applyTestMagickaPool()
end

local function onUpdate(dt)
    if refillDelay == nil then return end
    refillDelay = refillDelay - math.max(0.0, number(dt, 0.0))
    if refillDelay > 0 then return end
    refillDelay = nil
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return end
    local maximum = math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
    stat.current = maximum
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
    eventHandlers = {
        RequiemAlterationMageArmorTestSetup = setup,
    },
}
