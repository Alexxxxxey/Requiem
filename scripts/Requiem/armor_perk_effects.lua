---@omw-context player
-- Morrowind Requiem v0.72
-- Classic Requiem physical Armor training penalties + Fortitude/Power/Juggernaut effects.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local cfg = ((balance.perks or {}).armor or {})
local conditioningCfg = cfg.conditioning or {}
local relentlessCfg = cfg.relentlessOnslaught or {}
local powerCfg = cfg.powerOfTheCombatant or {}
local TAG = '[Requiem:ArmorPerks]'
local DEBUG = (balance.perks or {}).debugLogging ~= false

local powerWasActive = false
local debugElapsed = 0.0
local lastDebugSignature = nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function dynamicMaximum(stat)
    return math.max(0.0, number(stat and stat.base, 0.0) + number(stat and stat.modifier, 0.0))
end

local function hasPerk(id)
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, id)
    return ok and value == true
end

local function mediumHeavyPieceCount()
    local ok, totals = pcall(armorWeightModel.getEquippedClassTotals, self)
    if not ok or type(totals) ~= 'table' then return 0 end
    return math.max(0, math.floor(number((totals.mediumarmor or {}).count, 0)))
        + math.max(0, math.floor(number((totals.heavyarmor or {}).count, 0)))
end

local function isSprinting()
    local movement = I.RequiemMovement
    if not movement or type(movement.isSprinting) ~= 'function' then return false end
    local ok, value = pcall(movement.isSprinting)
    return ok and value == true
end

local function spendFatigue(amount)
    amount = math.max(0.0, number(amount, 0.0))
    if amount <= 0.0 then return 0.0 end
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then return 0.0 end
    local before = math.max(0.0, number(fatigue.current, 0.0))
    fatigue.current = math.max(0.0, before - amount)
    return before - number(fatigue.current, before)
end

local function restoreFatigue(amount)
    amount = math.max(0.0, number(amount, 0.0))
    if amount <= 0.0 then return 0.0 end
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then return 0.0 end
    local maximum = dynamicMaximum(fatigue)
    local before = math.max(0.0, number(fatigue.current, 0.0))
    fatigue.current = math.min(maximum, before + amount)
    return number(fatigue.current, before) - before
end

local function powerMarkerActive()
    local id = tostring(powerCfg.markerEffectId or '')
    if id == '' then return false end
    local effects = Actor.activeEffects(self)
    if not effects then return false end
    local ok, effect = pcall(function() return effects:getEffect(id) end)
    return ok and effect ~= nil and number(effect.magnitude, 0.0) > 0.0
end

local function syncPowerSpell()
    local id = tostring(powerCfg.spellId or '')
    if id == '' then return end
    local spellbook = Actor.spells(self)
    if not spellbook then return end
    local owned = hasPerk('requiem.armor.power_of_the_combatant')
    local hasSpell = spellbook[id] ~= nil
    if owned and not hasSpell then
        local record = core.magic.spells.records[id]
        if record then
            spellbook:add(record)
            if DEBUG then if requiemDebugEnabled() then print(TAG .. ' POWER GRANTED | ' .. id) end end
        end
    elseif not owned and hasSpell then
        pcall(function() spellbook:remove(id) end)
        if DEBUG then if requiemDebugEnabled() then print(TAG .. ' POWER REMOVED | ' .. id) end end
    end
end

local function applyArmorTrainingDrain(dt)
    local pieces = mediumHeavyPieceCount()
    if pieces <= 0 then return 0.0, 0.0, pieces end

    local passiveRate = 0.0
    if not hasPerk('requiem.armor.conditioning') then
        passiveRate = math.min(
            math.max(0.0, number(conditioningCfg.untrainedFatigueDrainMaxPerSecond, 5.0)),
            pieces * math.max(0.0, number(conditioningCfg.untrainedFatigueDrainPerPiecePerSecond, 1.0))
        )
    end

    local sprintRate = 0.0
    if isSprinting() and not hasPerk('requiem.armor.relentless_onslaught') then
        sprintRate = math.min(
            math.max(0.0, number(relentlessCfg.untrainedSprintFatigueDrainMaxPerSecond, 20.0)),
            pieces * math.max(0.0, number(relentlessCfg.untrainedSprintFatigueDrainPerPiecePerSecond, 5.0))
        )
    end

    spendFatigue((passiveRate + sprintRate) * dt)
    return passiveRate, sprintRate, pieces
end

local function applyPowerOfTheCombatant(dt)
    local active = hasPerk('requiem.armor.power_of_the_combatant') and powerMarkerActive()
    if active and not powerWasActive then
        local restored = restoreFatigue(number(powerCfg.instantFatigueRestore, 100.0))
        if DEBUG then
            if requiemDebugEnabled() then print(string.format('%s POWER START | instant %.1f restored %.1f | regen %.1f/s for %.1fs',
                TAG, number(powerCfg.instantFatigueRestore, 100.0), restored,
                number(powerCfg.fatigueRestorePerSecond, 25.0), number(powerCfg.durationSeconds, 30.0))) end
        end
    end
    if active then
        restoreFatigue(number(powerCfg.fatigueRestorePerSecond, 25.0) * dt)
    elseif powerWasActive and DEBUG then
        if requiemDebugEnabled() then print(TAG .. ' POWER END') end
    end
    powerWasActive = active
end

local function juggernautSetStatus()
    local perks = I.RequiemPerks
    if not perks or type(perks.getJuggernautSetStatus) ~= 'function' then
        return { pieces = 0, required = 7, total = 8, qualified = false, owned = false }
    end
    local ok, status = pcall(perks.getJuggernautSetStatus)
    if not ok or type(status) ~= 'table' then
        return { pieces = 0, required = 7, total = 8, qualified = false, owned = false }
    end
    return status
end

local function currentArmorRating()
    local combat = I.Combat
    if not combat or type(combat.getArmorRating) ~= 'function' then return 0.0 end
    local ok, value = pcall(combat.getArmorRating, self)
    if not ok then return 0.0 end
    return math.max(0.0, number(value, 0.0))
end

local function onUpdate(dt)
    if core.isWorldPaused() then return end
    dt = math.max(0.0, number(dt, 0.0))
    syncPowerSpell()
    local passiveRate, sprintRate, pieces = applyArmorTrainingDrain(dt)
    applyPowerOfTheCombatant(dt)

    if DEBUG then
        debugElapsed = debugElapsed + dt
        if debugElapsed >= 1.0 then
            debugElapsed = 0.0
            local j = juggernautSetStatus()
            local signature = string.format('%d/%.1f/%.1f/%s/%s/%s/%s/%s/%s/%d/%s', pieces, passiveRate, sprintRate,
                tostring(hasPerk('requiem.armor.conditioning')),
                tostring(hasPerk('requiem.armor.relentless_onslaught')),
                tostring(hasPerk('requiem.armor.combat_training')),
                tostring(hasPerk('requiem.armor.fortitude')),
                tostring(hasPerk('requiem.armor.power_of_the_combatant')),
                tostring(hasPerk('requiem.armor.juggernaut')),
                math.floor(number(j.pieces, 0)), tostring(j.qualified == true))
            if signature ~= lastDebugSignature then
                lastDebugSignature = signature
                if requiemDebugEnabled() then print(string.format('%s STATE | Medium/Heavy pieces=%d | untrained drain %.1f/s | sprint extra %.1f/s | C=%s RO=%s CT=%s F=%s P=%s J=%s | Juggernaut set %d/%d required %d qualified=%s | AR=%.1f',
                    TAG, pieces, passiveRate, sprintRate,
                    tostring(hasPerk('requiem.armor.conditioning')),
                    tostring(hasPerk('requiem.armor.relentless_onslaught')),
                    tostring(hasPerk('requiem.armor.combat_training')),
                    tostring(hasPerk('requiem.armor.fortitude')),
                    tostring(hasPerk('requiem.armor.power_of_the_combatant')),
                    tostring(hasPerk('requiem.armor.juggernaut')),
                    math.floor(number(j.pieces, 0)), math.floor(number(j.total, 8)), math.floor(number(j.required, 7)),
                    tostring(j.qualified == true), currentArmorRating())) end
            end
        end
    end
end

local function setupTest(data)
    local target = math.max(0, math.floor(number(type(data) == 'table' and data.armorSkill or nil, 100)))
    local leveling = I.RequiemLeveling
    local okSet, result = false, nil
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        okSet, result = pcall(leveling.debugSetSkillBase, 'armor', target)
    end
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if fatigue then fatigue.current = dynamicMaximum(fatigue) end
    if requiemDebugEnabled() then print(string.format('%s TEST READY | Armor target=%d actual=%s ok=%s | test Conditioning -> Combat Training -> Fortitude -> Power of the Combatant -> Juggernaut; Relentless Onslaught remains separate',
        TAG, target, tostring(result), tostring(okSet))) end
end

local function onLoad(_data)
    -- Do not grant the instant +100 a second time when loading a save made while
    -- the 30-second power marker is already active.
    powerWasActive = powerMarkerActive()
    debugElapsed = 0.0
    lastDebugSignature = nil
end

if requiemDebugEnabled() then print(TAG .. ' v0.72 armed | v0.71 Armor spine + Juggernaut capstone') end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onLoad = onLoad,
    },
    eventHandlers = {
        RequiemArmorPerkTestSetup = setupTest,
    },
}
