-- Morrowind Requiem v0.96z81h
-- Canonical player-enchanting knowledge catalogue v2.
-- This module describes WHAT can be learned. Item-specific exceptions live in
-- enchanting_item_overrides.lua; actual enchanting/capacity formulas come later.

local balance = require('scripts.Requiem.balance_config')

local pure = ((balance.pureBonuses or {}).effects or {})
local detect = balance.detectLife or {}
local detectObjects = balance.detectObjects or {}

local M = {}

local entries = {
    fire_damage = {
        nameKey = 'EnchantingArchetypeFireDamage', policy = 'learnable',
        aliases = { 'firedamage' }, applyTo = { weapon = true },
    },
    frost_damage = {
        nameKey = 'EnchantingArchetypeFrostDamage', policy = 'learnable',
        aliases = { 'frostdamage' }, applyTo = { weapon = true },
    },
    shock_damage = {
        nameKey = 'EnchantingArchetypeShockDamage', policy = 'learnable',
        aliases = { 'shockdamage' }, applyTo = { weapon = true },
    },
    shield = {
        nameKey = 'EnchantingArchetypeShield', policy = 'learnable',
        aliases = { 'shield' }, applyTo = { armor = true, clothing = true },
    },
    fortify_health = {
        nameKey = 'EnchantingArchetypeFortifyHealth', policy = 'learnable',
        aliases = { (pure.maxHealth or {}).id, 'fortifyhealth' },
        applyTo = { armor = true, clothing = true },
    },
    fortify_magicka = {
        nameKey = 'EnchantingArchetypeFortifyMagicka', policy = 'learnable',
        aliases = { (pure.maxMagicka or {}).id, 'fortifymagicka' },
        applyTo = { armor = true, clothing = true },
    },
    fortify_stamina = {
        nameKey = 'EnchantingArchetypeFortifyStamina', policy = 'learnable',
        aliases = { (pure.maxFatigue or {}).id, 'fortifyfatigue' },
        applyTo = { armor = true, clothing = true },
    },
    magicka_regeneration = {
        nameKey = 'EnchantingArchetypeMagickaRegeneration', policy = 'learnable',
        aliases = { (pure.magickaRegeneration or {}).id },
        applyTo = { armor = true, clothing = true },
    },
    movement_speed = {
        nameKey = 'EnchantingArchetypeMovementSpeed', policy = 'learnable',
        aliases = { (pure.movementSpeed or {}).id },
        applyTo = { armor = true, clothing = true },
    },

    -- Retained from the current enchanting design. They are in the catalogue now
    -- even though the first MVP fixture focuses on the nine effects above.
    soul_trap = {
        nameKey = 'EnchantingArchetypeSoulTrap', policy = 'learnable',
        aliases = { 'soultrap' }, applyTo = { weapon = true },
    },
    paralysis = {
        nameKey = 'EnchantingArchetypeParalysis', policy = 'learnable',
        aliases = { 'paralyze' }, applyTo = { weapon = true },
    },
    turn_undead = {
        nameKey = 'EnchantingArchetypeTurnUndead', policy = 'learnable',
        aliases = { 'requiem_turn_undead_weapon' }, applyTo = { weapon = true },
    },
    banish_daedra = {
        nameKey = 'EnchantingArchetypeBanishDaedra', policy = 'learnable',
        aliases = { 'requiem_banish_daedra_weapon' }, applyTo = { weapon = true },
    },

    -- Unique/artifact-only effects. They can exist on authored items but never
    -- enter the player's learned archetype library.
    detect_life = {
        nameKey = 'EnchantingArchetypeDetectLife', policy = 'unique',
        aliases = { detect.effectId or 'requiem_detect_life' },
    },
    detect_key = {
        nameKey = 'EnchantingArchetypeDetectKey', policy = 'unique',
        aliases = { ((detectObjects.key or {}).effectId) or 'requiem_detect_key' },
    },
    detect_enchantment = {
        nameKey = 'EnchantingArchetypeDetectEnchantment', policy = 'unique',
        aliases = { ((detectObjects.enchantment or {}).effectId) or 'requiem_detect_enchantment' },
    },
    absorb_health = {
        nameKey = 'EnchantingArchetypeAbsorbHealth', policy = 'unique', aliases = { 'absorbhealth' },
    },
    absorb_magicka = {
        nameKey = 'EnchantingArchetypeAbsorbMagicka', policy = 'unique', aliases = { 'absorbmagicka' },
    },
    absorb_stamina = {
        nameKey = 'EnchantingArchetypeAbsorbStamina', policy = 'unique', aliases = { 'absorbfatigue' },
    },
    fortify_barter = {
        nameKey = 'EnchantingArchetypeBarter', policy = 'unique', aliases = { (pure.barter or {}).id },
    },
    fortify_speech = {
        nameKey = 'EnchantingArchetypeSpeech', policy = 'unique', aliases = { (pure.speechChecks or {}).id },
    },

    -- Reserved name for the later unified poison enchantment. It intentionally
    -- has no active alias until that custom MagicEffect is authored.
    poison_damage = {
        nameKey = 'EnchantingArchetypePoisonDamage', policy = 'unique', aliases = { 'requiem_poison_damage' },
    },
}

-- Effects deliberately excluded from player enchanting. Keeping this policy in
-- the same module prevents accidental future learning when generic item scanning
-- is expanded.
local removedEffects = {
    reflect=true, nighteye=true, sanctuary=true, chameleon=true, invisibility=true,
    resistnormalweapons=true,
    damagehealth=true, damagemagicka=true, damagefatigue=true,
    weaknesscommonDisease=true, weaknessblightdisease=true, weaknesscorprusdisease=true,
    weaknesspoison=true, weaknessfire=true, weaknessfrost=true, weaknessshock=true,
    weaknessmagicka=true, weaknessnormalweapons=true,
    fortifyattribute=true, damageattribute=true, absorbattribute=true,
    fortifyskill=true, damageskill=true, drainskill=true, absorbskill=true,
    silence=true, dispel=true, blind=true, burden=true,
    commandcreature=true, commandhumanoid=true,
    calmcreature=true, calmhumanoid=true,
    frenzycreature=true, frenzyhumanoid=true,
    demoralizecreature=true, demoralizehumanoid=true,
}

local byEffect = {}
local function norm(v)
    if v == nil then return '' end
    return string.lower(tostring(v))
end

for key, def in pairs(entries) do
    def.key = key
    for _, alias in ipairs(def.aliases or {}) do
        local id = norm(alias)
        if id ~= '' then byEffect[id] = key end
    end
end

local normalizedRemoved = {}
for id, value in pairs(removedEffects) do
    if value then normalizedRemoved[norm(id)] = true end
end

M.entries = entries

function M.get(key)
    return entries[tostring(key or '')]
end

function M.resolveEffect(effectOrId)
    -- OpenMW record lists expose MagicEffectWithParams as strongly typed values,
    -- not necessarily as ordinary Lua tables. Reading `.id` only when
    -- type(value) == 'table' makes every runtime enchantment look unsupported.
    local id = effectOrId
    if effectOrId ~= nil and type(effectOrId) ~= 'string' and type(effectOrId) ~= 'number' then
        local ok, value = pcall(function() return effectOrId.id end)
        if ok and value ~= nil then id = value end
    end
    id = norm(id)
    local key = byEffect[id]
    if key then return entries[key], key, 'catalogue' end
    if normalizedRemoved[id] then return nil, nil, 'removed' end
    return nil, nil, 'unsupported'
end

function M.isLearnable(key)
    local def = M.get(key)
    return def ~= nil and def.policy == 'learnable'
end

function M.learnableKeys()
    local out = {}
    for key, def in pairs(entries) do
        if def.policy == 'learnable' then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end

return M
