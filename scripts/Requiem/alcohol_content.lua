---@omw-context load
-- Morrowind Requiem v0.96z81bu
-- Replaces native alcohol attribute Fortify/Drain effects with focused Requiem
-- bonuses. Intoxication itself is runtime state handled by alcohol_player.lua.
-- Each drink also carries one inert custom MagicEffect that exposes its
-- intoxication gain in native OpenMW/Inventory Extender effect lists.
-- Current intoxication is represented by a temporary active spell so OpenMW's
-- normal active-effect UI can show a real remaining-duration countdown.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.alcohol_rules')

local cfg = balance.alcohol or {}
local pureEffects = ((balance.pureBonuses or {}).effects or {})
local L = core.l10n('Requiem')
local TAG = '[Requiem:AlcoholContent] '

local INTOXICATION_EFFECT_PREFIX = 'rq_intox_'
local INTOXICATION_MAX_EFFECT = 'rq_intox_max'
local registeredIntoxicationEffects = {}

-- Old v0.96z81bt stage abilities are kept as records only so saves made with
-- that prototype still resolve cleanly. alcohol_player.lua removes them from
-- the player and never adds them again.
local LEGACY_STAGE_ABILITIES = {
    light = { effectId = 'rq_intox_active_light', spellId = 'rq_intox_state_light', nameKey = 'AlcoholActiveLight' },
    drunk = { effectId = 'rq_intox_active_drunk', spellId = 'rq_intox_state_drunk', nameKey = 'AlcoholActiveDrunk' },
    strong = { effectId = 'rq_intox_active_strong', spellId = 'rq_intox_state_strong', nameKey = 'AlcoholActiveStrong' },
    severe = { effectId = 'rq_intox_active_severe', spellId = 'rq_intox_state_severe', nameKey = 'AlcoholActiveSevere' },
}

local TIMER_STAGE_EFFECTS = {
    light = { effectId = 'rq_intox_timer_light', nameKey = 'AlcoholActiveLight' },
    drunk = { effectId = 'rq_intox_timer_drunk', nameKey = 'AlcoholActiveDrunk' },
    strong = { effectId = 'rq_intox_timer_strong', nameKey = 'AlcoholActiveStrong' },
    severe = { effectId = 'rq_intox_timer_severe', nameKey = 'AlcoholActiveSevere' },
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function ensureLegacyStageAbility(row)
    if not row or not row.effectId or not row.spellId then return false end

    if not content.magicEffects.records[row.effectId] then
        local template = content.magicEffects.records.drainfatigue
            or content.magicEffects.records.burden
            or content.magicEffects.records.restorefatigue
        if not template then return false end
        content.magicEffects.records[row.effectId] = {
            template = template,
            name = L(row.nameKey),
            description = L('AlcoholActiveDescription'),
            baseCost = 0.0,
            school = 'restoration',
            harmful = true,
            hasAttribute = false,
            hasSkill = false,
            hasDuration = false,
            hasMagnitude = false,
            isAppliedOnce = false,
            nonRecastable = true,
            casterLinked = false,
            unreflectable = true,
            onSelf = true,
            onTouch = false,
            onTarget = false,
            allowsSpellmaking = false,
            allowsEnchanting = false,
        }
    end

    content.spells.records[row.spellId] = {
        name = L(row.nameKey),
        type = content.spells.TYPE.Ability,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            { id = row.effectId, range = content.RANGE.Self, duration = 0 },
        },
    }
    return true
end

local function registerLegacyStageAbilities()
    local count = 0
    for _, row in pairs(LEGACY_STAGE_ABILITIES) do
        if ensureLegacyStageAbility(row) then count = count + 1 end
    end
    return count
end

local function stageDescription(stage)
    local row = (cfg.stages or {})[stage] or {}
    local lines = {L('AlcoholActiveDescription')}
    local function compact(value) return string.format('%g',value) end
    local function penalty(field, key, percentage)
        local value = math.max(0, number(row[field], 0))
        if percentage then value = math.min(100, value) end
        if value > 0 then lines[#lines+1] = L(key, {value=compact(value)}) end
    end
    penalty('spellCostIncreasePercent', 'AlcoholPenaltySpellCost')
    penalty('attackBlockStaminaCostIncreasePercent', 'AlcoholPenaltyAttackBlock')
    penalty('noiseIncreasePercent', 'AlcoholPenaltyNoise')
    penalty('movementPenaltyPercent', 'AlcoholPenaltyMovement', true)
    penalty('sprintSpeedPenaltyPercent', 'AlcoholPenaltySprint', true)
    penalty('aimSwayDegrees', 'AlcoholPenaltyAim')
    if stage == tostring(cfg.fallStageKey or 'severe') then
        local interval = math.max(0.05, number(cfg.fallCheckIntervalSeconds, 0.25))
        local fallsEnabled = number(row.fallKnockdownDurationSeconds, 0) > 0
        if fallsEnabled then
            lines[#lines+1] = L('AlcoholPenaltyFallTriggers', {interval=compact(interval)})
            local duration = math.max(0.05, number(row.fallKnockdownDurationSeconds, 1.30))
            lines[#lines+1] = L('AlcoholPenaltyRecovery', {duration=compact(duration)})
        end
    end
    if #lines == 1 then lines[#lines+1] = L('AlcoholNoPenalties') end
    return table.concat(lines,'\n')
end

local function ensureTimerStageEffect(stage, row)
    if not row or not row.effectId then return false end
    if content.magicEffects.records[row.effectId] then
        content.magicEffects.records[row.effectId] = {
            template=content.magicEffects.records[row.effectId],description=stageDescription(stage)}
        return true
    end

    -- Use the same vanilla Drain Fatigue visual family as the bottle's
    -- "Intoxication +X" display effect. Do not substitute the purple Burden icon.
    local template = content.magicEffects.records.drainfatigue
        or content.magicEffects.records.restorefatigue
        or content.magicEffects.records.burden
    if not template then return false end

    content.magicEffects.records[row.effectId] = {
        template = template,
        name = L(row.nameKey),
        description = stageDescription(stage),
        baseCost = 0.0,
        school = 'restoration',
        harmful = true,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = true,
        hasMagnitude = false,
        isAppliedOnce = false,
        nonRecastable = true,
        casterLinked = false,
        unreflectable = true,
        onSelf = true,
        onTouch = false,
        onTarget = false,
        allowsSpellmaking = false,
        allowsEnchanting = false,
    }
    return true
end

local function registerTimerSpells()
    local step = cfg.activeEffectTimerStepSeconds
    local maxSeconds = rules.maxTimerSeconds
    local effectCount, spellCount = 0, 0

    for stage, row in pairs(TIMER_STAGE_EFFECTS) do
        if ensureTimerStageEffect(stage, row) then
            effectCount = effectCount + 1
            for seconds = step, maxSeconds, step do
                content.spells.records[rules.timerId(stage, seconds)] = {
                    name = L('AlcoholActiveGroupName'),
                    type = content.spells.TYPE.Spell,
                    cost = 0,
                    starterSpellFlag = false,
                    isAutocalc = false,
                    alwaysSucceedFlag = true,
                    effects = {
                        { id = row.effectId, range = content.RANGE.Self, duration = seconds },
                    },
                }
                spellCount = spellCount + 1
            end
        end
    end

    return effectCount, spellCount, step, maxSeconds
end

local function formatMagnitude(v)
    v = tonumber(v) or 0.0
    if math.abs(v - math.floor(v + 0.5)) < 0.0001 then return tostring(math.floor(v + 0.5)) end
    return string.format('%.2f', v):gsub('0+$', ''):gsub('%.$', '')
end

local function ensureInertIntoxicationEffect(effectId, name)
    if content.magicEffects.records[effectId] then return true end
    local template = content.magicEffects.records.drainfatigue
        or content.magicEffects.records.burden
        or content.magicEffects.records.restorefatigue
        or content.magicEffects.records.fortifymagicka
    if not template then return false end
    content.magicEffects.records[effectId] = {
        template = template,
        name = tostring(name or ''),
        description = L('AlcoholIntoxicationEffectDescription'),
        baseCost = 0.0,
        school = 'restoration',
        harmful = true,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = false,
        hasMagnitude = false,
        isAppliedOnce = true,
        nonRecastable = true,
        casterLinked = false,
        unreflectable = true,
        onSelf = true,
        onTouch = false,
        onTarget = false,
        allowsSpellmaking = false,
        allowsEnchanting = false,
    }
    return true
end

local function intoxicationEffectId(drink)
    if drink.forceMaxIntoxication == true then
        if not ensureInertIntoxicationEffect(INTOXICATION_MAX_EFFECT, L('AlcoholIntoxicationEffectMaximum')) then
            return nil
        end
        return INTOXICATION_MAX_EFFECT
    end

    local amount = math.max(0.0, tonumber(drink.alcoholLevel) or 0.0)
    local key = formatMagnitude(amount)
    local existing = registeredIntoxicationEffects[key]
    if existing then return existing end

    local idSuffix = key:gsub('%.', '_'):gsub('[^%w_]', '')
    local effectId = INTOXICATION_EFFECT_PREFIX .. idSuffix
    if not ensureInertIntoxicationEffect(effectId, L('AlcoholIntoxicationEffectGain', { amount = key })) then
        return nil
    end
    registeredIntoxicationEffects[key] = effectId
    return effectId
end

local function makeEffects(drink)
    local result = {}
    local duration = math.max(0, math.floor(tonumber(drink.durationSeconds) or 0))
    for _, e in ipairs(drink.effects or {}) do
        local def = pureEffects[e.key]
        if def and def.id then
            local magnitude = math.max(0.0, tonumber(e.magnitude) or 0.0)
            result[#result + 1] = {
                id = def.id,
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = magnitude,
                magnitudeMax = magnitude,
            }
        else
            if requiemDebugEnabled() then print(string.format('%sMISSING EFFECT | drink=%s | key=%s', TAG, tostring(drink.key), tostring(e.key))) end
        end
    end

    -- Display-only effect on the bottle. Runtime Alcohol Level is still changed
    -- exclusively by alcohol_player.lua; this line only communicates the gain.
    local intoxEffect = intoxicationEffectId(drink)
    if intoxEffect then
        result[#result + 1] = {
            id = intoxEffect,
            range = content.RANGE.Self,
        }
    else
        if requiemDebugEnabled() then print(string.format('%sMISSING INTOXICATION DISPLAY EFFECT | drink=%s', TAG, tostring(drink.key))) end
    end
    return result
end

local function onContentFilesLoaded()
    if cfg.enabled ~= true then
        if requiemDebugEnabled() then print(TAG .. 'disabled') end
        return
    end

    local legacyCount = registerLegacyStageAbilities()
    local timerEffects, timerSpells, timerStep, timerMax = registerTimerSpells()
    local changed, missing, failed = 0, 0, 0
    for id, drink in pairs(cfg.drinks or {}) do
        local old = content.potions.records[id]
        if not old then
            missing = missing + 1
            if requiemDebugEnabled() then print(string.format('%sMISSING POTION | id=%s', TAG, tostring(id))) end
        else
            local ok, err = pcall(function()
                content.potions.records[id] = {
                    template = old,
                    isAutocalc = false,
                    effects = makeEffects(drink),
                }
            end)
            if ok then
                changed = changed + 1
            else
                failed = failed + 1
                if requiemDebugEnabled() then print(string.format('%sREGISTER FAILED | id=%s | %s', TAG, tostring(id), tostring(err))) end
            end
        end
    end

    if requiemDebugEnabled() then print(string.format('%sv0.96z81bu READY | rewritten=%d | missing=%d | failed=%d | intoxicationDisplayEffects=true | timerEffects=%d | timerSpells=%d | timerStep=%ds | timerMax=%ds | legacyAbilities=%d | nativeAttributeEffectsRemoved=true | AncientDagothBrandy=max-intoxication-only',
        TAG, changed, missing, failed, timerEffects, timerSpells, timerStep, timerMax, legacyCount)) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
