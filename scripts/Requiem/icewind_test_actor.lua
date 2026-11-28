---@omw-context local
-- Attached only to actors created by the current Icewind starter fixture.
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').destructionStreams.ownedDelivery.testHarness
local pendingScenario
local currentScenario
local cases = {'resist50','resist90','weak50','absorb80'}
local function neutralize()
    types.Actor.stats.ai.fight(self).base = cfg.fight
    types.Actor.stats.ai.flee(self).base = cfg.flee
end

local function configure(data)
    local scenario = type(data) == 'table' and data.scenario or 'normal'
    if scenario ~= 'normal' and scenario ~= 'fragile' and cfg.defenses[scenario] == nil then return end
    local spells = types.Actor.spells(self)
    for _, key in ipairs(cases) do
        local id = 'requiem_icewind_test_'..key
        if spells[id] then spells:remove(id) end
    end
    if cfg.defenses[scenario] ~= nil then spells:add('requiem_icewind_test_'..scenario) end
    for key, value in pairs({health=scenario == 'fragile' and cfg.killHealth or cfg.health,
        fatigue=cfg.fatigue,magicka=cfg.magicka}) do
        local stat = types.Actor.stats.dynamic[key](self)
        stat.base = value
        stat.current = value
    end
    neutralize()
    currentScenario = scenario
    pendingScenario = {name=scenario,elapsed=0}
end

local effectIds={resist50='resistfrost',resist90='resistfrost',weak50='weaknesstofrost',
    absorb80='spellabsorption'}
local function onUpdate(dt)
    if not pendingScenario then return end
    pendingScenario.elapsed = pendingScenario.elapsed + math.max(0,tonumber(dt) or 0)
    if pendingScenario.elapsed < cfg.readinessLogDelay then return end
    local scenario = pendingScenario.name
    local effects = types.Actor.activeEffects(self)
    local function mag(id)
        local ok, effect = pcall(effects.getEffect,effects,id)
        return ok and effect and (tonumber(effect.magnitude) or 0) or 0
    end
    local expectedEffect = effectIds[scenario]
    local confirmed = not expectedEffect or mag(expectedEffect) >= cfg.defenses[scenario]
    if not confirmed and pendingScenario.elapsed < cfg.readinessTimeout then return end
    pendingScenario = nil
    print(string.format('[Requiem:IcewindTest] READY | actor=%s | scenario=%s | confirmed=%s | resist=%.1f | weakness=%.1f | absorbSource=%.1f | absorb=%.1f',
        tostring(self.object.id),scenario,tostring(confirmed),mag('resistfrost'),mag('weaknesstofrost'),
        mag('requiem_spell_absorption'),mag('spellabsorption')))
end

return {eventHandlers={RequiemIcewindTestConfigure=configure},
    engineHandlers={onInit=neutralize,onUpdate=onUpdate,
        onSave=function()return {scenario=currentScenario}end,
        onLoad=function(data)
            neutralize()
            currentScenario=data and data.scenario
            pendingScenario=currentScenario and {name=currentScenario,elapsed=0} or nil
        end}}
