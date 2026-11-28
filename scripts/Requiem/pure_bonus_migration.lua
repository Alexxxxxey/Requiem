---@omw-context load
-- Morrowind Requiem v0.95a
-- Converts vanilla Morrowind pure-bonus records into Requiem custom effects.
--
-- Migrated:
--   Fortify Health  -> Requiem Fortify Health (max + current)
--   Fortify Magicka -> Requiem Fortify Magicka (max + current)
--   Fortify Fatigue -> Requiem Fortify Fatigue (max + current)
--   Feather          -> Requiem Fortify Carry Weight
--   Spell Absorption -> Requiem pooled Spell Absorption source
--
-- Fortify Maximum Magicka is intentionally untouched: it is the racial/
-- birthsign multiplier effect and is a different mechanic.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.pureBonuses or {}
local defs = cfg.effects or {}
-- LOAD-context in OpenMW 0.51 exposes magic-effect IDs on content records
-- as canonical strings. Do not depend on core.magic here: on the user's 0.51
-- build that namespace is not initialized for this LOAD handler.
local replacements = {
    fortifyhealth = defs.maxHealth and defs.maxHealth.id,
    fortifymagicka = defs.maxMagicka and defs.maxMagicka.id,
    fortifyfatigue = defs.maxFatigue and defs.maxFatigue.id,
    feather = defs.carryWeight and defs.carryWeight.id,
    spellabsorption = defs.spellAbsorption and defs.spellAbsorption.id,
}

-- v0.95a: Mercantile is retired and Speechcraft magic must not mutate the
-- underlying Requiem skill. Convert native Fortify Skill sources into two
-- explicit gameplay effects instead.
local skillReplacements = {
    mercantile = defs.barter and defs.barter.id,
    speechcraft = defs.speechChecks and defs.speechChecks.id,
    ['24'] = defs.barter and defs.barter.id,       -- ESM3 skill index fallback
    ['25'] = defs.speechChecks and defs.speechChecks.id,
}

local nativeEffectsToHide = {
    'fortifyhealth',
    'fortifymagicka',
    'fortifyfatigue',
    'feather',
    'spellabsorption',
}

local function replacementId(id)
    if id == nil then return nil end
    return replacements[string.lower(tostring(id))]
end

local function replacementForEffect(e)
    if not e then return nil, false end
    local id = string.lower(tostring(e.id or ''))
    if id == 'fortifyskill' then
        local key = string.lower(tostring(e.affectedSkill or ''))
        local newId = skillReplacements[key]
        if newId then return newId, true end
    end
    return replacementId(e.id), false
end

local function cloneMagicEffect(e, newId, clearSkill)
    local affectedSkill = e.affectedSkill
    if clearSkill == true then affectedSkill = nil end
    return {
        id = newId or e.id,
        affectedSkill = affectedSkill,
        affectedAttribute = e.affectedAttribute,
        range = e.range,
        area = e.area,
        magnitudeMin = e.magnitudeMin,
        magnitudeMax = e.magnitudeMax,
        duration = e.duration,
    }
end

local function cloneIngredientEffect(e, newId, clearSkill)
    local affectedSkill = e.affectedSkill
    if clearSkill == true then affectedSkill = nil end
    return {
        id = newId or e.id,
        affectedSkill = affectedSkill,
        affectedAttribute = e.affectedAttribute,
    }
end

local function transformTimedRecords(records)
    local pending = {}
    for _, record in pairs(records) do
        local changed = false
        local effects = {}
        for _, e in ipairs(record.effects or {}) do
            local newId, clearSkill = replacementForEffect(e)
            if newId then changed = true end
            effects[#effects + 1] = cloneMagicEffect(e, newId, clearSkill)
        end
        if changed then
            pending[#pending + 1] = { id = record.id, source = record, effects = effects }
        end
    end
    for _, item in ipairs(pending) do
        records[item.id] = { template = item.source, effects = item.effects }
    end
    return #pending
end

local function transformIngredients(records)
    local pending = {}
    for _, record in pairs(records) do
        local changed = false
        local effects = {}
        for _, e in ipairs(record.effects or {}) do
            local newId, clearSkill = replacementForEffect(e)
            if newId then changed = true end
            effects[#effects + 1] = cloneIngredientEffect(e, newId, clearSkill)
        end
        if changed then
            pending[#pending + 1] = { id = record.id, source = record, effects = effects }
        end
    end
    for _, item in ipairs(pending) do
        records[item.id] = { template = item.source, effects = item.effects }
    end
    return #pending
end


local function reworkMoonAndStar()
    local socialCfg = balance.speechcraft or {}
    local moonCfg = socialCfg.moonAndStar or {}
    local id = tostring(moonCfg.enchantmentId or 'moon_and_star_en')
    local bonus = math.max(0, tonumber(moonCfg.dialogueCheckBonus) or 30)
    local dispositionBonus = math.max(0, tonumber(moonCfg.dispositionBonus) or 0)
    local record = content.enchantments.records[id]
    local effectId = defs.speechChecks and defs.speechChecks.id
    local dispositionId = defs.disposition and defs.disposition.id
    if not record or not effectId or not dispositionId then return false, 'missing-record-or-effect' end

    local wanted = {[effectId]=bonus,[dispositionId]=dispositionBonus}
    local effects, seen = {}, {}
    for _, e in ipairs(record.effects or {}) do
        local id = tostring(e.id or '')
        -- This exact artifact keeps its Speech checks, replacing raw attribute
        -- boosts with real NPC disposition through the existing shared owner.
        if id ~= 'fortifyattribute' and (wanted[id] == nil or not seen[id]) then
            local copy = cloneMagicEffect(e)
            if wanted[id] ~= nil then
                copy.magnitudeMin, copy.magnitudeMax = wanted[id], wanted[id]
                seen[id] = true
            end
            effects[#effects + 1] = copy
        end
    end
    for _, id in ipairs({effectId,dispositionId}) do
        if not seen[id] then
            effects[#effects + 1] = {id=id,range=content.RANGE and content.RANGE.Self or 0,
                area=0,duration=0,magnitudeMin=wanted[id],magnitudeMax=wanted[id]}
        end
    end
    content.enchantments.records[id] = { template = record, effects = effects }
    return true, 'speech-and-disposition'
end

local function hideNativeCreationEffects()
    local hidden = 0
    for _, id in ipairs(nativeEffectsToHide) do
        local record = content.magicEffects.records[id]
        if record then
            content.magicEffects.records[id] = {
                template = record,
                allowsSpellmaking = false,
                allowsEnchanting = false,
            }
            hidden = hidden + 1
        end
    end
    return hidden
end

local function onContentFilesLoaded()
    if cfg.migrateNativePureBonuses ~= true then
        if requiemDebugEnabled() then print('[Requiem:PureBonusMigration] disabled') end
        return
    end

    local spells = transformTimedRecords(content.spells.records)
    local potions = transformTimedRecords(content.potions.records)
    local enchantments = transformTimedRecords(content.enchantments.records)
    local ingredients = transformIngredients(content.ingredients.records)
    local moonOk, moonDetail = reworkMoonAndStar()
    local hidden = hideNativeCreationEffects()

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:PureBonusMigration] v0.95a READY | spells=%d | potions=%d | enchantments=%d | ingredients=%d | nativeCreationEffectsHidden=%d | FortifySkill[Mercantile->Barter,Speechcraft->SpeechChecks] | MoonAndStar=%s:%s | FortifyMaximumMagicka untouched',
        spells, potions, enchantments, ingredients, hidden, tostring(moonOk), tostring(moonDetail)
    )) end
end

return {
    engineHandlers = {
        onContentFilesLoaded = onContentFilesLoaded,
    },
}
