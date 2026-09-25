-- Morrowind Requiem v0.96z81am
-- Shared racial-trait catalog. Numbers live in balance_config.lua; this file
-- only maps each race to the Ability records that carry its agreed effects.

local balance = require('scripts.Requiem.balance_config')

local M = {}
local cfg = balance.racialTraits or {}
local pure = ((balance.pureBonuses or {}).effects or {})

local function n(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function pureId(key)
    local def = pure[key]
    return def and def.id or nil
end

local function effect(id, magnitude)
    return { id = id, magnitude = n(magnitude, 0) }
end

local function nativeEffectFromSpell(spellId, effectTypeKey, magnitude)
    return {
        nativeSpellId = spellId,
        effectTypeKey = effectTypeKey,
        magnitude = n(magnitude, 0),
    }
end

local races = {
    ['high elf'] = {
        key = 'highElf',
        spells = {
            { id='req_race_altmer_arcane', nameKey='RacialAltmerArcaneMasteryName', descriptionKey='RacialAltmerArcaneMasteryDescription',
              effects={ effect(pureId('spellCostReduction'), (cfg.highElf or {}).spellCostReductionPercent) } },
            { id='req_race_altmer_weakmagic', nameKey='RacialAltmerArcaneVulnerabilityName', descriptionKey='RacialAltmerArcaneVulnerabilityDescription',
              effects={ nativeEffectFromSpell('weakness magicka_50', 'WeaknessToMagicka', (cfg.highElf or {}).weaknessToMagickaPercent) } },
        },
    },
    ['breton'] = {
        key = 'breton',
        spells = {
            { id='req_race_breton_resist', nameKey='RacialBretonMagicResistanceName', descriptionKey='RacialBretonMagicResistanceDescription',
              effects={ effect('resistmagicka', (cfg.breton or {}).magicResistancePercent) } },
            { id='req_race_breton_absorb', nameKey='RacialBretonSpellAbsorptionName', descriptionKey='RacialBretonSpellAbsorptionDescription',
              effects={ effect(pureId('spellAbsorption'), (cfg.breton or {}).spellAbsorptionPercent) } },
            { id='req_race_breton_battlemage', nameKey='RacialBretonBattlemageName', descriptionKey='RacialBretonBattlemageDescription',
              effects={ effect(pureId('armorSpellPenaltyReduction'), (cfg.breton or {}).armorSpellPenaltyReductionPercent) } },
        },
    },
    ['dark elf'] = {
        key = 'darkElf',
        spells = {
            { id='req_race_dunmer_fire', nameKey='RacialDunmerAshbornName', descriptionKey='RacialDunmerAshbornDescription',
              effects={ effect('resistfire', (cfg.darkElf or {}).fireResistancePercent) } },
            { id='req_race_dunmer_speed', nameKey='RacialDunmerAgilityName', descriptionKey='RacialDunmerAgilityDescription',
              effects={ effect(pureId('movementSpeed'), (cfg.darkElf or {}).movementSpeedPercent) } },
        },
    },
    ['imperial'] = {
        key = 'imperial',
        spells = {
            { id='req_race_imperial_discipline', nameKey='RacialImperialDisciplineName', descriptionKey='RacialImperialDisciplineDescription',
              effects={ effect(pureId('fatigueRegeneration'), (cfg.imperial or {}).fatigueRegenerationPercent) } },
            { id='req_race_imperial_trade', nameKey='RacialImperialTradeName', descriptionKey='RacialImperialTradeDescription',
              effects={ effect(pureId('barter'), (cfg.imperial or {}).barterPercent) } },
        },
    },
    ['nord'] = {
        key = 'nord',
        spells = {
            { id='req_race_nord_frost', nameKey='RacialNordFrostResistanceName', descriptionKey='RacialNordFrostResistanceDescription',
              effects={ effect('resistfrost', (cfg.nord or {}).frostResistancePercent) } },
        },
    },
    ['orc'] = {
        key = 'orc',
        spells = {
            { id='req_race_orc_blood', nameKey='RacialOrcishBloodName', descriptionKey='RacialOrcishBloodDescription',
              effects={ effect('resistmagicka', (cfg.orc or {}).magicResistancePercent) } },
            { id='req_race_orc_unbreakable', nameKey='RacialOrcUnbreakableName', descriptionKey='RacialOrcUnbreakableDescription',
              effects={ effect(pureId('impactResistance'), (cfg.orc or {}).impactResistancePercent) } },
        },
    },
    ['redguard'] = {
        key = 'redguard',
        spells = {
            { id='req_race_redguard_poison', nameKey='RacialRedguardPoisonResistanceName', descriptionKey='RacialRedguardPoisonResistanceDescription',
              effects={ effect('resistpoison', (cfg.redguard or {}).poisonResistancePercent) } },
            { id='req_race_redguard_endurance', nameKey='RacialRedguardMartialEnduranceName', descriptionKey='RacialRedguardMartialEnduranceDescription',
              effects={ effect(pureId('staminaCostReduction'), (cfg.redguard or {}).weaponAndBlockStaminaCostReductionPercent) } },
        },
    },
    ['wood elf'] = {
        key = 'woodElf',
        spells = {
            { id='req_race_bosmer_step', nameKey='RacialBosmerQuickStepName', descriptionKey='RacialBosmerQuickStepDescription',
              effects={ effect(pureId('movementSpeed'), (cfg.woodElf or {}).movementSpeedPercent) } },
            { id='req_race_bosmer_speed', nameKey='RacialBosmerWeaponSpeedName', descriptionKey='RacialBosmerWeaponSpeedDescription',
              effects={ effect(pureId('attackSpeed'), (cfg.woodElf or {}).weaponAttackSpeedPercent) } },
        },
    },
    ['argonian'] = {
        key = 'argonian',
        spells = {
            { id='req_race_argonian_blood', nameKey='RacialArgonianBloodName', descriptionKey='RacialArgonianBloodDescription',
              effects={
                  effect('resistpoison', (cfg.argonian or {}).poisonResistancePercent),
                  effect('resistcommondisease', (cfg.argonian or {}).diseaseResistancePercent),
                  effect('resistblightdisease', (cfg.argonian or {}).diseaseResistancePercent),
              } },
            { id='req_race_argonian_amphibious', nameKey='RacialArgonianAmphibiousName', descriptionKey='RacialArgonianAmphibiousDescription',
              effects={
                  effect('waterbreathing', (cfg.argonian or {}).waterBreathing == true and 1 or 0),
                  effect(pureId('swimSpeed'), (cfg.argonian or {}).swimSpeedPercent),
                  effect(pureId('swimStaminaCostReduction'), (cfg.argonian or {}).swimStaminaCostReductionPercent),
              } },
        },
    },
    ['khajiit'] = {
        key = 'khajiit',
        spells = {
            { id='req_race_khajiit_grace', nameKey='RacialKhajiitFelineGraceName', descriptionKey='RacialKhajiitFelineGraceDescription',
              effects={
                  effect(pureId('fallDamageReduction'), (cfg.khajiit or {}).fallDamageReductionPercent),
                  effect(pureId('muffle'), (cfg.khajiit or {}).mufflePercent),
              } },
            { id='req_race_khajiit_claws', nameKey='RacialKhajiitClawsName', descriptionKey='RacialKhajiitClawsDescription',
              effects={ effect(pureId('handToHandDamage'), (cfg.khajiit or {}).handToHandDamageFlat) } },
        },
        activeAbilities = { 'khajiit_night_eye' },
    },
}

local aliases = {
    altmer = 'high elf', bosmer = 'wood elf', dunmer = 'dark elf', orcish = 'orc',
}

-- Vanilla Morrowind racial Ability/Power spell IDs. The current addon still
-- contains them for compatibility; runtime removes only these known race spells
-- and replaces them with the Requiem package.
local legacy = {
    'resist disease_75', 'immune to poison', 'argonian breathing',
    'magicka mult bonus_5', 'resist magicka_50', 'dragon skin',
    'ancestor guardian', 'resist fire_75',
    'magicka mult bonus_15', 'weakness magicka_50', 'weakness fire_50', 'weakness frost_25', 'weakness shock_25',
    'star of the west', 'voice of the emperor',
    'eye of night', 'eye of fear',
    'immune to frost', 'resist shock_50', 'woad', 'thunder fist',
    'resist magicka_25', 'orc_beserk',
    'resist poison_75', 'adrenaline rush',
    'beast tongue',
}

local allTraitIds = {}
for _, profile in pairs(races) do
    for _, spell in ipairs(profile.spells or {}) do allTraitIds[#allTraitIds + 1] = spell.id end
end

function M.normalizeRace(id)
    id = string.lower(tostring(id or ''))
    return aliases[id] or id
end
function M.profile(id) return races[M.normalizeRace(id)] end
function M.races() return races end
function M.allTraitSpellIds() return allTraitIds end
function M.legacySpellIds() return legacy end
function M.config() return cfg end

return M
