-- Morrowind Requiem v0.96z80zw
-- Shared active-ability metadata. Tunable numbers come only from balance_config.

local balance = require('scripts.Requiem.balance_config')

local M = {}
local cfg = balance.abilities or {}
local test = cfg.testBootstrap or {}
local detectCfg = balance.detectLife or {}
local detectTest = detectCfg.testBootstrap or {}
local detectObjectsCfg = balance.detectObjects or {}
local detectObjectsTest = detectObjectsCfg.testBootstrap or {}

local definitions = {}

local function add(def)
    definitions[#definitions + 1] = def
end

if test.enabled == true then
    add({
        id = 'test_cooldown',
        spellId = 'requiem_ability_test_cooldown',
        nameKey = 'AbilityTestCooldownName',
        descriptionKey = 'AbilityTestCooldownDescription',
        cooldownSeconds = math.max(0.0, tonumber(test.cooldownTestSeconds) or 5.0),
        mode = 'event',
        activationEvent = 'RequiemAbilityTestCooldownActivated',
    })
    add({
        id = 'test_night_eye',
        spellId = 'requiem_ability_test_night_eye',
        nameKey = 'AbilityTestNightEyeName',
        descriptionKey = 'AbilityTestNightEyeDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = 'nighteye',
        magnitude = math.max(0.0, tonumber(test.nightEyeMagnitude) or 50.0),
    })
end

if detectCfg.enabled ~= false and detectTest.enabled == true then
    add({
        id = 'test_detect_life',
        spellId = 'requiem_ability_test_detect_life',
        nameKey = 'AbilityTestDetectLifeName',
        descriptionKey = 'AbilityTestDetectLifeDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = tostring(detectCfg.effectId or 'requiem_detect_life'),
        magnitude = math.max(0.0, tonumber(detectTest.magnitudeFeet) or 150.0),
    })
end


if detectObjectsCfg.enabled ~= false and detectObjectsTest.enabled == true then
    local magnitude = math.max(0.0, tonumber(detectObjectsTest.magnitudeFeet) or 150.0)
    local keyCfg = detectObjectsCfg.key or {}
    local enchantCfg = detectObjectsCfg.enchantment or {}
    add({
        id = 'test_detect_key',
        spellId = 'requiem_ability_test_detect_key',
        nameKey = 'AbilityTestDetectKeyName',
        descriptionKey = 'AbilityTestDetectKeyDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = tostring(keyCfg.effectId or 'requiem_detect_key'),
        magnitude = magnitude,
    })
    add({
        id = 'test_detect_enchantment',
        spellId = 'requiem_ability_test_detect_enchantment',
        nameKey = 'AbilityTestDetectEnchantmentName',
        descriptionKey = 'AbilityTestDetectEnchantmentDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = tostring(enchantCfg.effectId or 'requiem_detect_enchantment'),
        magnitude = magnitude,
    })
end



-- v0.96z81fq: production toggle variants of the four detection effects. They are
-- intentionally not granted by default; later gameplay sources can award the
-- selector abilities without changing the detector implementation.
if detectCfg.enabled ~= false then
    add({
        id = tostring(detectCfg.abilityId or 'detect_life'),
        spellId = tostring(detectCfg.abilitySpellId or 'requiem_ability_detect_life'),
        nameKey = 'AbilityDetectLifeName', descriptionKey = 'AbilityDetectLifeDescription',
        cooldownSeconds = 0.0, mode = 'toggleEffect',
        effectId = tostring(detectCfg.effectId or 'requiem_detect_life'),
        magnitude = math.max(1.0, tonumber(detectCfg.rangeFeet) or 150.0),
        selectorType = 'power', selectorSchool = 'mysticism', testGrant = false,
    })
end

if detectObjectsCfg.enabled ~= false then
    local defs = {
        { cfg = detectObjectsCfg.key or {}, suffix = 'key', name = 'AbilityDetectKeyName', desc = 'AbilityDetectKeyDescription' },
        { cfg = detectObjectsCfg.enchantment or {}, suffix = 'enchantment', name = 'AbilityDetectEnchantmentName', desc = 'AbilityDetectEnchantmentDescription' },
        { cfg = detectObjectsCfg.container or {}, suffix = 'container', name = 'AbilityDetectContainerName', desc = 'AbilityDetectContainerDescription' },
    }
    for _, d in ipairs(defs) do
        add({
            id = tostring(d.cfg.abilityId or ('detect_' .. d.suffix)),
            spellId = tostring(d.cfg.abilitySpellId or ('requiem_ability_detect_' .. d.suffix)),
            nameKey = d.name, descriptionKey = d.desc,
            cooldownSeconds = 0.0, mode = 'toggleEffect',
            effectId = tostring(d.cfg.effectId or ('requiem_detect_' .. d.suffix)),
            magnitude = math.max(1.0, tonumber(d.cfg.rangeFeet) or 150.0),
            selectorType = 'power', selectorSchool = 'mysticism', testGrant = false,
        })
    end
end

local racialCfg = balance.racialTraits or {}
local khajiitCfg = racialCfg.khajiit or {}
if racialCfg.enabled ~= false then
    add({
        id = 'khajiit_night_eye',
        spellId = 'req_race_khajiit_nighteye',
        nameKey = 'RacialKhajiitNightEyeName',
        descriptionKey = 'RacialKhajiitNightEyeDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = 'nighteye',
        magnitude = math.max(0.0, tonumber(khajiitCfg.nightEyeMagnitude) or 50.0),
        selectorType = 'power',
        requiredRace = 'khajiit',
        testGrant = false,
    })
end


-- v0.96z81ca Alchemy mutation: permanent altered eyesight, exposed as the
-- same zero-cost toggle ability path as racial Night Eye. Ownership is gated
-- by the mutation perk and the selector is reconciled by alchemy_mutations_player.lua.
local mutationCfg = ((((balance.perks or {}).alchemy or {}).mutations) or {})
local nightVisionCfg = mutationCfg.nightVision or {}
if mutationCfg.enabled ~= false then
    add({
        id = 'alchemy_night_vision',
        spellId = 'requiem_alchemy_night_vision',
        nameKey = 'PerkAlchemyNightVisionAbilityName',
        descriptionKey = 'PerkAlchemyNightVisionAbilityDescription',
        cooldownSeconds = 0.0,
        mode = 'toggleEffect',
        effectId = 'nighteye',
        magnitude = math.max(0.0, tonumber(nightVisionCfg.magnitude) or 50.0),
        selectorType = 'power',
        requiredPerkId = 'requiem.alchemy.night_vision',
        testGrant = false,
    })
end

add({
    id = 'mystic_dodge', spellId = 'requiem_mystic_dodge',
    nameKey = 'MysticDodgeName', descriptionKey = 'MysticDodgeDescription',
    cooldownSeconds = 0, mode = 'toggleState', selectorType = 'power',
    selectorSchool = 'mysticism', requiredPerkId = 'requiem.mysticism.mystic_dodge',
    onMessageKey = 'MysticDodgeOn', offMessageKey = 'MysticDodgeOff',
    autoGrantPerk = true, testGrant = false, debugTag = '[Requiem:MysticDodge]',
})

local byId = {}
local bySpellId = {}
for _, def in ipairs(definitions) do
    byId[def.id] = def
    bySpellId[string.lower(def.spellId)] = def
end

function M.all()
    return definitions
end

function M.get(id)
    return byId[tostring(id or '')]
end

function M.getBySpellId(spellId)
    return bySpellId[string.lower(tostring(spellId or ''))]
end

function M.isAbilitySpell(spellId)
    return M.getBySpellId(spellId) ~= nil
end

return M
