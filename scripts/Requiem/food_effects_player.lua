---@omw-context player
-- Morrowind Requiem v0.96z81bn — food category exclusivity + Atronach food-magicka rule + raw-meat Food Poisoning.
-- Different nutrient categories may coexist. Within one category, consuming a
-- new food removes every previous Requiem food spell for that category before
-- applying the new source. Binding to activeSpellId is intentionally deferred:
-- OpenMW may not expose a freshly-added active spell until the next update.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')
local food = require('scripts.Requiem.food_effects_data')
local racial = require('scripts.Requiem.racial_traits')

local Actor = types.Actor
local NPC = types.NPC
local cfg = balance.cooking or {}
local poisonCfg = cfg.foodPoisoning or {}
local L = core.l10n('Requiem')
local EFFECT = core.magic.EFFECT_TYPE
local TAG = '[Requiem:FoodEffects] '

local CATEGORY_KEYS = { 'meat', 'insect', 'flour', 'vegan' }
local VALID_CATEGORY = {}
for _, key in ipairs(CATEGORY_KEYS) do VALID_CATEGORY[key] = true end

-- category -> { activeSpellId, spellId, sourceId, durationKey, pendingFrames }
local managed = {}

local function lower(v) return string.lower(tostring(v or '')) end

local function durationKey(row)
    local key = lower(row and row.duration or 'raw')
    if key ~= 'raw' and key ~= 'cooked' and key ~= 'complex' then return 'raw' end
    return key
end

local function canonicalSpellId(category, dkey)
    return string.format('rq_food_%s_%s', tostring(category), tostring(dkey))
end


local function dynamicMaximum(stat)
    if not stat then return 0.0 end
    return math.max(0.0, (tonumber(stat.base) or 0.0) + (tonumber(stat.modifier) or 0.0))
end


local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, tonumber(value) or 0.0))
end

local function actorRace()
    if not NPC.objectIsInstance(self) then return '' end
    local ok, record = pcall(NPC.record, self)
    if not ok or not record then return '' end
    return racial.normalizeRace(record.race)
end

local function foodPoisoningImmune(race)
    local list = poisonCfg.immuneRaces or {}
    return list[race] == true
end

local function activeEffectMagnitude(effectId)
    local effects = Actor.activeEffects(self)
    if not effects then return 0.0 end
    local ok, effect = pcall(effects.getEffect, effects, effectId)
    if not ok or not effect then return 0.0 end
    return tonumber(effect.magnitude) or 0.0
end

local function foodMagickaBlocked()
    if cfg.stuntedMagickaBlocksFoodMagicka == false then return false end
    return activeEffectMagnitude(EFFECT.StuntedMagicka) > 0.0
end

local function commonDiseaseResistancePercent()
    local resist = activeEffectMagnitude(EFFECT.ResistCommonDisease)
    local weakness = activeEffectMagnitude(EFFECT.WeaknessToCommonDisease)
    return clamp(resist - weakness, 0.0, 100.0)
end

local function hasFoodPoisoning()
    local spells = Actor.spells(self)
    return spells and spells['rq_food_poisoning'] ~= nil
end

local function applyFoodPoisoning(sourceId)
    local spells = Actor.spells(self)
    if not spells then return false end
    if spells['rq_food_poisoning'] ~= nil then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sFOOD POISONING | source=%s | alreadyActive=true', TAG, tostring(sourceId))) end
        end
        return true
    end
    local ok, err = pcall(spells.add, spells, 'rq_food_poisoning')
    if not ok then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sFOOD POISONING FAILED | source=%s | %s', TAG, tostring(sourceId), tostring(err))) end
        end
        return false
    end
    if poisonCfg.showMessage ~= false then pcall(ui.showMessage, L('FoodPoisoningContractedMessage')) end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sFOOD POISONING CONTRACTED | source=%s', TAG, tostring(sourceId))) end
    end
    return true
end

local function maybeApplyRawMeatPoisoning(row, sourceId)
    if poisonCfg.rawMeatEnabled == false then return end
    if not row or durationKey(row) ~= 'raw' then return end
    local isMeat = false
    for _, category in ipairs(row.categories or {}) do
        if lower(category) == 'meat' then isMeat = true; break end
    end
    if not isMeat then return end

    local race = actorRace()
    if foodPoisoningImmune(race) then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sRAW MEAT SAFE | source=%s | race=%s | reason=race-immunity', TAG, tostring(sourceId), race)) end
        end
        return
    end
    if hasFoodPoisoning() then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sRAW MEAT | source=%s | race=%s | alreadyPoisoned=true', TAG, tostring(sourceId), race)) end
        end
        return
    end

    local baseChance = clamp(poisonCfg.baseChancePercent or 25.0, 0.0, 100.0)
    local resistance = poisonCfg.diseaseResistanceReducesChance == false and 0.0 or commonDiseaseResistancePercent()
    local effectiveChance = baseChance * (1.0 - resistance / 100.0)
    local roll = math.random() * 100.0
    local contracted = roll < effectiveChance
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sRAW MEAT ROLL | source=%s | race=%s | base=%.1f%% | diseaseResist=%.1f%% | chance=%.2f%% | roll=%.2f | contracted=%s',
            TAG, tostring(sourceId), race, baseChance, resistance, effectiveChance, roll, tostring(contracted))) end
    end
    if contracted then applyFoodPoisoning(sourceId) end
end

local function applySweets(sourceId)
    local magicka = Actor.stats.dynamic.magicka(self)
    local fatigue = Actor.stats.dynamic.fatigue(self)
    local magickaAmount = math.max(0.0, tonumber(cfg.sweetsMagickaRestore) or 50.0)
    local staminaAmount = math.max(0.0, tonumber(cfg.sweetsStaminaRestore) or 50.0)
    local blockedMagicka = foodMagickaBlocked()
    local restoredMagicka, restoredStamina = 0.0, 0.0

    if not blockedMagicka and magicka and magickaAmount > 0 then
        local before = math.max(0.0, tonumber(magicka.current) or 0.0)
        local maximum = dynamicMaximum(magicka)
        magicka.current = math.min(maximum, before + magickaAmount)
        restoredMagicka = math.max(0.0, (tonumber(magicka.current) or before) - before)
    end
    if fatigue and staminaAmount > 0 then
        local before = math.max(0.0, tonumber(fatigue.current) or 0.0)
        local maximum = dynamicMaximum(fatigue)
        fatigue.current = math.min(maximum, before + staminaAmount)
        restoredStamina = math.max(0.0, (tonumber(fatigue.current) or before) - before)
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSWEETS | source=%s | magicka=+%.1f | stamina=+%.1f | foodMagickaBlocked=%s',
            TAG, tostring(sourceId), restoredMagicka, restoredStamina, tostring(blockedMagicka))) end
    end
end

local function categoryFromSpellId(spellId)
    local id = lower(spellId)
    for _, category in ipairs(CATEGORY_KEYS) do
        if id == canonicalSpellId(category, 'raw')
            or id == canonicalSpellId(category, 'cooked')
            or id == canonicalSpellId(category, 'complex') then
            return category
        end
    end
    return nil
end

local function snapshotCategorySpells(activeSpells, category)
    local rows = {}
    for _, spell in pairs(activeSpells or {}) do
        if categoryFromSpellId(spell and spell.id) == category then
            rows[#rows + 1] = spell
        end
    end
    return rows
end

local function removeByActiveId(activeSpells, activeId)
    activeId = tostring(activeId or '')
    if activeId == '' then return false end
    local ok, result = pcall(activeSpells.remove, activeSpells, activeId)
    return ok and result ~= false
end

-- Remove ALL active Requiem-food instances for a category, not merely the one
-- we previously remembered. This is deliberate: it repairs legacy stacks from
-- v0.96z81bc/bd and makes the exclusivity rule independent of immediate
-- activeSpellId discovery after activeSpells.add().
local function removeCategoryInstances(activeSpells, category)
    local rows = snapshotCategorySpells(activeSpells, category)
    local removed = 0
    for _, spell in ipairs(rows) do
        if removeByActiveId(activeSpells, spell and spell.activeSpellId) then
            removed = removed + 1
        end
    end
    return removed
end

local function bindManaged(activeSpells, category, state)
    local matches = {}
    for _, spell in ipairs(snapshotCategorySpells(activeSpells, category)) do
        if lower(spell and spell.id) == lower(state.spellId) then
            matches[#matches + 1] = spell
        else
            -- A stale source of the same category survived. Remove it even if
            -- the previous frame's removal was delayed by the engine.
            removeByActiveId(activeSpells, spell and spell.activeSpellId)
        end
    end

    if #matches == 0 then
        state.pendingFrames = math.max(0, tonumber(state.pendingFrames) or 0) - 1
        if state.pendingFrames <= 0 then
            managed[category] = nil
        end
        return
    end

    -- Keep one copy of the desired spell and clean any duplicate copies. Which
    -- one survives does not matter because all duplicates have the same effect;
    -- normally there is only one. This also heals old stacked saves.
    local keep = matches[1]
    state.activeSpellId = tostring(keep and keep.activeSpellId or '')
    state.pendingFrames = 0
    for i = 2, #matches do
        removeByActiveId(activeSpells, matches[i] and matches[i].activeSpellId)
    end
end

local function reconcile()
    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    -- Stunted Magicka (normally the Atronach birthsign) must never be bypassed
    -- by food. Heal older saves too: if an Insect-food regeneration spell is
    -- already active, remove it as soon as the restriction is detected.
    if foodMagickaBlocked() then
        local removed = removeCategoryInstances(activeSpells, 'insect')
        managed.insect = nil
        if removed > 0 and cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sATRONACH CLEANUP | removedInsectFoodSpells=%d', TAG, removed)) end
        end
    end

    -- First bind/clean categories currently owned by the food system.
    for category, state in pairs(managed) do
        bindManaged(activeSpells, category, state)
    end

    -- Any Requiem food category effect without matching state is residue from
    -- the buggy stacking builds. Remove it rather than allowing an orphaned
    -- nutrient bonus to persist forever.
    for _, category in ipairs(CATEGORY_KEYS) do
        if not managed[category] then
            local rows = snapshotCategorySpells(activeSpells, category)
            for _, spell in ipairs(rows) do
                removeByActiveId(activeSpells, spell and spell.activeSpellId)
            end
        end
    end
end

local function applyCategory(activeSpells, category, dkey, sourceId)
    if not VALID_CATEGORY[category] then return false end
    local spellId = canonicalSpellId(category, dkey)

    local removed = removeCategoryInstances(activeSpells, category)
    managed[category] = nil

    local ok, err = pcall(activeSpells.add, activeSpells, {
        id = spellId,
        effects = { 0 },
        stackable = true,
        ignoreResistances = true,
        ignoreSpellAbsorption = true,
        ignoreReflect = true,
    })
    if not ok then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sAPPLY FAILED | category=%s | spell=%s | source=%s | %s',
                TAG, category, spellId, sourceId, tostring(err))) end
        end
        return false
    end

    -- Do not try to discover activeSpellId in this same callback. In OpenMW the
    -- freshly-added spell can become visible only on a subsequent update.
    managed[category] = {
        activeSpellId = '',
        spellId = spellId,
        sourceId = sourceId,
        durationKey = dkey,
        pendingFrames = 4,
    }

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sAPPLY QUEUED | category=%s | duration=%s | source=%s | removedPrevious=%d',
            TAG, category, dkey, sourceId, removed)) end
    end
    return true
end

local function applyFoodByRecordId(recordId)
    if cfg.enabled == false then return end
    local id = lower(recordId)
    local row = food.get(id)
    if not row then return end

    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    -- Reconcile first so an existing stack from an older build is cleaned before
    -- the freshly-consumed source is applied.
    reconcile()
    local dkey = durationKey(row)
    local blockedMagicka = foodMagickaBlocked()
    for _, category in ipairs(row.categories or {}) do
        category = lower(category)
        if category == 'sweets' then
            applySweets(id)
        elseif category == 'insect' and blockedMagicka then
            local removed = removeCategoryInstances(activeSpells, 'insect')
            managed.insect = nil
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sATRONACH BLOCK | category=insect | source=%s | removedPrevious=%d',
                    TAG, id, removed)) end
            end
        else
            applyCategory(activeSpells, category, dkey, id)
        end
    end

    -- Food Poisoning is a real Common Disease spell. Only ordinary raw Meat
    -- rolls for it; insect products and every cooked/prepared food are safe.
    maybeApplyRawMeatPoisoning(row, id)
end

local function onFoodConsumed(data)
    applyFoodByRecordId(data and data.recordId)
end

-- Native onConsume is authoritative for Food. LOAD-time inert marker effects
-- keep Food usable without leaking vanilla alchemy effects, so other mods can
-- observe this exact same consumption event.
local function onConsume(item)
    applyFoodByRecordId(item and item.recordId)
end

local function onUpdate()
    if cfg.enabled == false then return end
    reconcile()
end

local function onSave()
    local out = {}
    for category, state in pairs(managed) do
        out[category] = {
            activeSpellId = tostring(state.activeSpellId or ''),
            spellId = tostring(state.spellId or ''),
            sourceId = tostring(state.sourceId or ''),
            durationKey = tostring(state.durationKey or ''),
            pendingFrames = tonumber(state.pendingFrames) or 0,
        }
    end
    return { managed = out }
end

local function onLoad(saved)
    managed = {}
    saved = type(saved) == 'table' and saved or {}
    for category, state in pairs(type(saved.managed) == 'table' and saved.managed or {}) do
        category = lower(category)
        if VALID_CATEGORY[category] and type(state) == 'table' and tostring(state.spellId or '') ~= '' then
            managed[category] = {
                activeSpellId = tostring(state.activeSpellId or ''),
                spellId = tostring(state.spellId or ''),
                sourceId = tostring(state.sourceId or ''),
                durationKey = tostring(state.durationKey or ''),
                pendingFrames = math.max(2, tonumber(state.pendingFrames) or 0),
            }
        end
    end
    reconcile()
end

local function onInit()
    managed = {}
end

local function stateSnapshot()
    reconcile()
    local out = {}
    for category, state in pairs(managed) do
        out[category] = {
            spellId = state.spellId,
            sourceId = state.sourceId,
            durationKey = state.durationKey,
        }
    end
    return out
end

if requiemDebugEnabled() then print(TAG .. 'v0.96z81bn PLAYER armed | native onConsume + category exclusivity + Stunted Magicka food block + raw Meat Food Poisoning + race immunity') end

return {
    interfaceName = 'RequiemFoodEffects',
    interface = { version = 3, getState = stateSnapshot,
        getSourceId = function(spellId, activeId)
            local state = managed[categoryFromSpellId(spellId)]
            if state and state.activeSpellId == activeId then return state.sourceId end
        end },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onConsume = onConsume,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        RequiemFoodConsumed = onFoodConsumed,
    },
}
