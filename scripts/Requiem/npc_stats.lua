---@omw-context local
-- Installed once on a matching NPC reference. Each instance receives only its row.
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local knockout = require('scripts.Requiem.native_knockout')
local Actor = types.Actor
local attributes = {'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck'}
local resources = {'health', 'magicka', 'fatigue'}
local pending, attributesApplied
local baselines, appliedMagickaBonus
local npcMagickaMultiplier
local EPSILON = 0.0001

local function maximumMagickaBonus(intelligence)
    local effect = Actor.activeEffects(self):getEffect('fortifymaximummagicka')
    -- The native effect is expressed in tenths of the Intelligence multiplier.
    return intelligence * (effect and effect.magnitude or 0) * 0.1
end

local function applyResource(id, base)
    local stat = Actor.stats.dynamic[id](self)
    if stat.base == base then return end
    local oldMaximum = math.max(0, stat.base + stat.modifier)
    local newMaximum = math.max(0, base + stat.modifier)
    local fraction = oldMaximum > 0 and stat.current / oldMaximum or 0
    local current = math.min(newMaximum, newMaximum * fraction)
    if id == 'health' then
        if stat.current <= 0 or Actor.isDead(self) then
            current = 0
        else
            current = math.min(newMaximum, math.max(1, current))
        end
    end
    stat.base = base
    stat.current = current
end

local function update(dt)
    if not pending or dt <= 0 or not Actor.isInActorsProcessingRange(self) or knockout.isActive() then return end
    if not attributesApplied then
        for _, id in ipairs(attributes) do
            local stat = Actor.stats.attributes[id](self)
            if stat.base ~= pending[id] then stat.base = pending[id] end
        end
        -- OpenMW flushes attribute writes at the frame boundary and recomputes
        -- native Fatigue/Magicka there. Set fractional bases on the following tick.
        attributesApplied = true
        return
    end
    appliedMagickaBonus = maximumMagickaBonus(Actor.stats.attributes.intelligence(self).modified)
    baselines = {magicka = pending.magicka, fatigue = pending.fatigue}
    for _, id in ipairs(resources) do
        applyResource(id, pending[id] + (id == 'magicka' and appliedMagickaBonus or 0))
    end
    pending = nil
end

local function reconcile(id, nativeBase, oldBonus, bonus)
    local stat = Actor.stats.dynamic[id](self)
    local base = stat.base
    local target = math.max(0, baselines[id] + bonus)
    if math.abs(base - target) < EPSILON then return end
    local previousTarget = math.max(0, baselines[id] + oldBonus)
    if math.abs(base - nativeBase) >= EPSILON and math.abs(base - previousTarget) >= EPSILON then
        -- An independent scripted base edit becomes the new baseline.
        baselines[id] = base - bonus
        return
    end
    -- OpenMW's attribute recalculation scales current/base, including borrowed
    -- negative Fatigue. Reverse that scaling using the live (possibly spent) value.
    local current = base > 0 and stat.current * target / base or 0
    local maximum = math.max(0, target + stat.modifier)
    stat.base = target
    if id == 'fatigue' and knockout.isActive() then
        knockout.setVirtualCurrent(math.min(maximum, current + knockout.snapshot().offset))
    else
        stat.current = math.min(maximum, current)
    end
end

local function reconcileResources(values)
    if not baselines then return end
    local bonus = maximumMagickaBonus(values.intelligence)
    npcMagickaMultiplier = npcMagickaMultiplier or core.getGMST('fNPCbaseMagickaMult')
    local nativeMagicka = values.intelligence * npcMagickaMultiplier + bonus
    reconcile('magicka', nativeMagicka, appliedMagickaBonus, bonus)
    appliedMagickaBonus = bonus
    reconcile('fatigue', math.max(0, values.strength + values.endurance + values.agility + values.willpower), 0, 0)
end

return {
    interfaceName = 'RequiemNpcStats',
    interface = {version = 1, reconcileResources = reconcileResources},
    engineHandlers = {
        onInit = function(bases) pending = bases end,
        onUpdate = update,
        onSave = function()
            if pending then return {pending = pending, attributesApplied = attributesApplied} end
            return {baselines = baselines, magickaBonus = appliedMagickaBonus}
        end,
        onLoad = function(saved)
            pending = saved and saved.pending
            attributesApplied = saved and saved.attributesApplied
            baselines = saved and saved.baselines
            appliedMagickaBonus = saved and saved.magickaBonus
        end,
    },
}
