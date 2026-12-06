---@omw-context player
-- Morrowind Requiem v0.96z81hp6a
-- Canonical cumulative spell grants plus current Alteration/Mysticism test stats.
-- Retain previously developed spells when switching test focus; no old NPC fixtures.

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')

local Actor = types.Actor
local NPC = types.NPC
local cfg = (((balance.magic or {}).alteration or {}).testBootstrap or {})
local applied = false
local refillDelay = nil
local chargeSkillsPending = false
local allSkillsPending = false
-- Explicit developer activation is saved only for continuing owned test effects
-- (notably carry headroom). Loading never issues items or repeats stat setup.
local testsActive = false
local fittingCarryActive = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

local function applyTestResourcePool(testId, previousTestId)
    testId = tostring(testId or '')
    if testId == '' then return false end

    local active = Actor.activeSpells(self)
    if not active then return false end

    -- Reuse the existing test-pool path for both resources. Keep the caller's
    -- previously owned source cleanup when one is supplied.
    local removeIds = {}
    for _, activeSpell in pairs(active) do
        local id = tostring(activeSpell.id or '')
        if (id == testId or id == previousTestId) and activeSpell.activeSpellId then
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
    return ok == true
end

local function setup()
    if cfg.enabled ~= true or not testsActive or applied then return end
    applied = true
    allSkillsPending = cfg.setAllSkills ~= nil
    chargeSkillsPending = cfg.chargeTest and cfg.chargeTest.enabled == true

    local skill = NPC.stats.skills.alteration(self)
    if skill then skill.base = math.max(0, math.floor(tonumber(cfg.setAlterationSkill) or 100)) end
    if cfg.setMysticismSkill ~= nil then
        local mysticism = NPC.stats.skills.mysticism(self)
        if mysticism then mysticism.base = math.max(0, math.floor(cfg.setMysticismSkill)) end
    end

    if cfg.grantAllImplementedSpells == true then
        local spellbook = Actor.spells(self)
        for _, meta in ipairs(catalog.implemented()) do
            local record = core.magic.spells.records[meta.id]
            if record and not spellbook[meta.id] then spellbook:add(record) end
        end
        for _, id in ipairs(cfg.additionalSpellIds or {}) do
            local record = core.magic.spells.records[id]
            if record and not spellbook[id] then spellbook:add(record) end
        end
        local poisonTest = (balance.restorationPoisonCure or {}).testFixture or {}
        if poisonTest.enabled == true then
            local record = core.magic.spells.records[poisonTest.spellId]
            if record and not spellbook[poisonTest.spellId] then spellbook:add(record) end
        end
    end

    if cfg.grantMaxHealthTestEffect == true then
        -- The existing pure maxHealth owner adds to current and maximum HP.
        applyTestResourcePool(cfg.maxHealthTestSpellId)
    end
    if cfg.grantMaxMagickaTestEffect == true
        and applyTestResourcePool(cfg.maxMagickaTestSpellId or 'requiem_test_max_magicka',
            'requiem_test_conjuration_magicka') then
        refillDelay = 0.20
    end
end

local function onUpdate(dt)
    if allSkillsPending and I.RequiemLeveling and I.RequiemLeveling.debugSetSkillBase then
        local done = true
        for _, id in ipairs(require('scripts.Requiem.skill_model').activeIds()) do
            if I.RequiemLeveling.debugSetSkillBase(id, cfg.setAllSkills) ~= true then done = false end
        end
        allSkillsPending = not done
    end
    if chargeSkillsPending and I.RequiemLeveling and I.RequiemLeveling.debugSetSkillBase then
        local done = true
        for id, value in pairs(cfg.chargeTest.skills or {}) do
            if I.RequiemLeveling.debugSetSkillBase(id, value) ~= true then done = false end
        end
        chargeSkillsPending = not done
    end
    if refillDelay == nil then return end
    refillDelay = refillDelay - math.max(0.0, number(dt, 0.0))
    if refillDelay > 0 then return end
    refillDelay = nil
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return end
    local maximum = math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
    stat.current = maximum
end

local function onConsoleCommand(_, command)
    local value=tostring(command or ''):lower():gsub('^%s+',''):gsub('%s+$',''):gsub('^lua%s+','')
    local clothes = value == 'requiemclothes' or value == 'rqclothes'
    if not clothes and value~='requiemtest' and value~='rqtest' then return end
    local ui=require('openmw.ui')
    local L=core.l10n('Requiem')
    if not types.Player.isCharGenFinished(self) then
        pcall(ui.printToConsole,L('DeveloperTestGrantFinishChargen'),ui.CONSOLE_COLOR.Info)
        return
    end
    if clothes then
        fittingCarryActive = true
        core.sendGlobalEvent('RequiemClothingTestGrant', {actor=self.object})
        return
    end
    testsActive=true;applied=false
    core.sendGlobalEvent('RequiemDeveloperTestGrant',{actor=self.object})
    pcall(ui.printToConsole,L('DeveloperTestGrantRequested'),ui.CONSOLE_COLOR.Info)
end

return {
    interfaceName='RequiemDeveloperTests',
    interface={
        isActive=function()return testsActive end,
        isCarryBonusActive=function()return testsActive or fittingCarryActive end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onConsoleCommand=onConsoleCommand,
        onSave=function()return {testsActive=testsActive, fittingCarryActive=fittingCarryActive}end,
        onLoad=function(data)
            testsActive=type(data)=='table' and data.testsActive==true
            fittingCarryActive=type(data)=='table' and data.fittingCarryActive==true
            applied=false;refillDelay=nil;chargeSkillsPending=false;allSkillsPending=false
        end,
    },
    eventHandlers = {
        RequiemClothingTestResult = function(data)
            local ui = require('openmw.ui')
            local L = core.l10n('Requiem')
            local message = data.missing and L('ClothingTestMissing', {id=data.missing})
                or L('ClothingTestGranted', {count=data.count})
            ui.printToConsole(message, ui.CONSOLE_COLOR.Info)
            ui.showMessage(message)
        end,
        RequiemAlterationMageArmorTestSetup = setup,
        RequiemWeaponPoisonTestMessage = function(data)
            require('openmw.ui').showMessage(core.l10n('Requiem')(data.key))
        end,
    },
}
