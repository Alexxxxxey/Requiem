-- Morrowind Requiem v0.95g
-- Complete Requiem Crafting smithing catalogue.
-- This file contains record IDs and recipe structure only.
-- All tunable numeric costs/requirements/XP live in balance.lua.

local B = require('scripts.Requiem.crafting_balance')
local supportManifest = require('scripts.Requiem.equipment_set_manifest')
local C = B.costs
local smithing = {}

-- Technical perk capability is intentionally separate from recipe knowledge.
-- This lets one book unlock arbitrary recipes without forcing a 1:1 book/perk
-- relationship. The recipe keeps both dimensions explicitly.
local PERK_KEY_BY_MATERIAL = {
    basic = 'basic_smithing', iron = 'basic_smithing', steel = 'basic_smithing',
    silver = 'basic_smithing', netch = 'basic_smithing', nordic = 'basic_smithing',
    leather = 'basic_smithing', bear = 'basic_smithing', wolf = 'basic_smithing',
    snowbear = 'basic_smithing', snowwolf = 'basic_smithing', bone = 'bonemold_crafting',
    chitin = 'chitin_crafting', dreugh = 'dreugh_crafting',
    bonemold = 'bonemold_crafting',
    dwemer = 'complex_metals', orcish = 'complex_metals', adamantium = 'complex_metals',
    glass = 'glass_smithing', ebony = 'ebony_smithing', stalhrim = 'ebony_smithing',
    daedric = 'daedric_smithing',
}

local function ing(key, count)
    return { key = key, count = count }
end

local function add(result, material, complexity, category, knowledge, ingredients, opts)
    opts = opts or {}
    smithing[#smithing + 1] = {
        result = result,
        material = material,
        complexity = complexity,
        category = category,
        knowledge = knowledge,
        perkKey = opts.perkKey or PERK_KEY_BY_MATERIAL[material] or 'basic_smithing',
        ingredients = ingredients,
        ammunition = opts.ammunition == true,
        armorerRequirement = opts.armorerRequirement,
    }
end

local function genericArmor(result, material, costKey, materialKey, category, knowledge, unitScale)
    local c = assert(C.genericArmor[costKey])
    unitScale = unitScale or 1
    local ingredients = { ing(materialKey, c.units * unitScale) }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, material, c.complexity, category, knowledge, ingredients)
end

local function genericWeapon(result, material, costKey, materialKey, category, knowledge, unitScale)
    local c = assert(C.genericWeapon[costKey])
    unitScale = unitScale or 1
    local ingredients = { ing(materialKey, c.units * unitScale) }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, material, c.complexity, category, knowledge, ingredients)
end

local function netchArmor(result, costKey, category, opts)
    local c = assert(C.netchArmor[costKey])
    add(result, 'netch', c.complexity, category, 'basic_smithing', {
        ing('netchLeather', c.leather),
    }, opts)
end

local function hideArmor(result, material, resourceKey, costKey, category, knowledge)
    local c = assert(C.hideArmor[costKey])
    add(result, material, c.complexity, category, knowledge, {
        ing(resourceKey, c.pelts),
    }, { perkKey = 'basic_smithing' })
end

local function chitinArmor(result, costKey, category)
    local c = assert(C.chitinArmor[costKey])
    local ingredients = { ing('chitin', c.chitin) }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, 'chitin', c.complexity, category, 'chitin_crafting', ingredients)
end

local function chitinWeapon(result, costKey, category)
    local c = assert(C.chitinWeapon[costKey])
    local ingredients = { ing('chitin', c.chitin) }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, 'chitin', c.complexity, category, 'chitin_crafting', ingredients)
end

local function dreughArmor(result, costKey, category)
    local c = assert(C.dreughArmor[costKey])
    local ingredients = { ing('dreughShell', c.shell) }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, 'dreugh', c.complexity, category, 'dreugh_crafting', ingredients)
end

local function bonemoldArmor(result, costKey, category)
    local c = assert(C.bonemoldArmor[costKey])
    local ingredients = {
        ing('boneMeal', c.boneMeal),
        ing('shalkResin', c.resin),
    }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    add(result, 'bonemold', c.complexity, category, 'bonemold_crafting', ingredients)
end

local function indorilArmor(result, costKey, category)
    local c = assert(C.indorilArmor[costKey])
    local ingredients = {
        ing('boneMeal', c.boneMeal),
        ing('shalkResin', c.resin),
    }
    if c.netch > 0 then ingredients[#ingredients + 1] = ing('netchLeather', c.netch) end
    -- Temporary material policy: Indoril uses the Bone Armor perk/material,
    -- while its own book controls recipe knowledge independently.
    add(result, 'bonemold', c.complexity, category, 'indoril_crafting', ingredients, { perkKey = 'bonemold_crafting' })
end

local function daedricFromGeneric(result, kind, costKey, category)
    local tableRef = kind == 'armor' and C.genericArmor or C.genericWeapon
    local c = assert(tableRef[costKey])
    add(result, 'daedric', c.complexity, category, 'daedric_smithing', {
        ing('ebonyIngot', c.units),
        ing('daedraHeart', assert(C.daedricHearts[c.complexity])),
    })
end

local function ammo(result, material, category, knowledge, ingredients)
    add(result, material, 'simple', category, knowledge, ingredients, { ammunition = true })
end

local rangedIngredientOrder = {
    'chitin', 'steelIngot', 'boneMeal', 'shalkResin', 'dwarvenIngot', 'ebonyIngot', 'daedraHeart',
}

local function rangedWeapon(result, material, costKey, category, knowledge)
    local c = assert(C.rangedWeapon[costKey], 'Missing ranged weapon cost: ' .. tostring(costKey))
    local ingredients = {}
    for _, key in ipairs(rangedIngredientOrder) do
        local count = c[key]
        if count and count > 0 then
            ingredients[#ingredients + 1] = ing(key, count)
        end
    end
    add(result, material, c.complexity, category, knowledge, ingredients)
end

-- v0.89: generic ranged chassis for ordinary material families. This is
-- deliberately separate from rangedWeapon(), which remains for special
-- composite costs such as Bonemold and Daedric.
local function genericRanged(result, material, costKey, materialKey, category, knowledge, unitScale)
    local c = assert(C.genericRanged[costKey], 'Missing generic ranged cost: ' .. tostring(costKey))
    unitScale = unitScale or 1
    add(result, material, c.complexity, category, knowledge, {
        ing(materialKey, c.units * unitScale),
    })
end

-- ---------------------------------------------------------------------------
-- BASIC SMITHING: IRON
-- ---------------------------------------------------------------------------
local cat = '{10}Iron Armor'
genericArmor('iron_gauntlet_left',  'iron', 'hand', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_gauntlet_right', 'iron', 'hand', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_bracer_left',    'iron', 'hand', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_bracer_right',   'iron', 'hand', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_pauldron_left',  'iron', 'pauldron', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_pauldron_right', 'iron', 'pauldron', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_helmet',         'iron', 'helmet', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron boots',          'iron', 'boots', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_greaves',        'iron', 'greaves', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_cuirass',        'iron', 'cuirass', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_shield',         'iron', 'shield', 'ironIngot', cat, 'basic_smithing')
genericArmor('iron_towershield',    'iron', 'towerShield', 'ironIngot', cat, 'basic_smithing')

cat = '{11}Iron Weapons'
genericWeapon('iron dagger',     'iron', 'small', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron tanto',      'iron', 'small', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron shortsword', 'iron', 'small', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron wakizashi',  'iron', 'small', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron longsword',  'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron broadsword', 'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron saber',      'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron war axe',    'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron club',       'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron mace',       'iron', 'normal', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron spear',      'iron', 'spear', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron halberd',    'iron', 'halberd', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron claymore',   'iron', 'heavy', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron battle axe', 'iron', 'heavy', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron warhammer',  'iron', 'heavy', 'ironIngot', cat, 'basic_smithing')

cat = '{12}Iron Ammunition'
ammo('iron arrow', 'iron', cat, 'basic_smithing', { ing('ironIngot', C.ammo.ironIngot) })
ammo('iron bolt',  'iron', cat, 'basic_smithing', { ing('ironIngot', C.ammo.ironIngot) })

-- ---------------------------------------------------------------------------
-- BASIC SMITHING: STEEL
-- ---------------------------------------------------------------------------
cat = '{20}Steel Armor'
genericArmor('steel_gauntlet_left',  'steel', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_gauntlet_right', 'steel', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_pauldron_left',  'steel', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_pauldron_right', 'steel', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_helm',           'steel', 'helmet', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_boots',          'steel', 'boots', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_greaves',        'steel', 'greaves', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_cuirass',        'steel', 'cuirass', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_shield',         'steel', 'shield', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_towershield',    'steel', 'towerShield', 'steelIngot', cat, 'basic_smithing')

cat = '{21}Steel Weapons'
genericWeapon('steel dagger',      'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel tanto',       'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel shortsword',  'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel wakizashi',   'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel longsword',   'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel broadsword',  'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel saber',       'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel katana',      'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel axe',         'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel war axe',     'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel club',        'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel mace',        'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel staff',       'steel', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel spear',       'steel', 'spear', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel halberd',     'steel', 'halberd', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel claymore',    'steel', 'heavy', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel dai-katana',  'steel', 'heavy', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel battle axe',  'steel', 'heavy', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel warhammer',   'steel', 'heavy', 'steelIngot', cat, 'basic_smithing')
rangedWeapon('steel longbow',  'steel', 'steelLongbow', cat, 'basic_smithing')
rangedWeapon('steel crossbow', 'steel', 'steelCrossbow', cat, 'basic_smithing')

cat = '{22}Steel Ammunition'
ammo('steel arrow', 'steel', cat, 'basic_smithing', { ing('steelIngot', C.ammo.steelIngot) })
ammo('steel bolt',  'steel', cat, 'basic_smithing', { ing('steelIngot', C.ammo.steelIngot) })

-- ---------------------------------------------------------------------------
-- BASIC SMITHING: NETCH LEATHER
-- ---------------------------------------------------------------------------
cat = '{30}Netch Leather'
netchArmor('netch_leather_gauntlet_left',  'hand', cat)
netchArmor('netch_leather_gauntlet_right', 'hand', cat)
netchArmor('netch_leather_pauldron_left',  'pauldron', cat)
netchArmor('netch_leather_pauldron_right', 'pauldron', cat)
netchArmor('netch_leather_helm',           'helmet', cat)
netchArmor('netch_leather_boots',          'boots', cat)
netchArmor('netch_leather_greaves',        'greaves', cat)
netchArmor('netch_leather_cuirass',        'cuirass', cat)
netchArmor('netch_leather_shield',         'shield', cat)
netchArmor('netch_leather_towershield',    'towerShield', cat)
netchArmor('netch_leather_boiled_helm', 'helmet', cat, {
    armorerRequirement = B.armorer.overrides.netchBoiledHelm,
})
netchArmor('netch_leather_boiled_cuirass', 'cuirass', cat, {
    armorerRequirement = B.armorer.overrides.netchBoiledCuirass,
})

-- ---------------------------------------------------------------------------
-- BASIC SMITHING: SILVER (no ordinary vanilla Silver armor set)
-- ---------------------------------------------------------------------------
cat = '{40}Silver Weapons'
genericWeapon('silver dagger',     'silver', 'small', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver shortsword', 'silver', 'small', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver longsword',  'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver war axe',    'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver spear',      'silver', 'spear', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver staff',      'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver claymore',   'silver', 'heavy', 'silverIngot', cat, 'basic_smithing')
cat = '{41}Silver Ammunition'
ammo('silver arrow', 'silver', cat, 'basic_smithing', { ing('silverIngot', C.ammo.silverIngot) })
ammo('silver bolt',  'silver', cat, 'basic_smithing', { ing('silverIngot', C.ammo.silverIngot) })

-- ---------------------------------------------------------------------------
-- CHITIN CRAFTING
-- ---------------------------------------------------------------------------
cat = '{100}Chitin Armor'
chitinArmor('chitin guantlet - left',  'hand', cat)
chitinArmor('chitin guantlet - right', 'hand', cat)
chitinArmor('chitin pauldron - left',  'pauldron', cat)
chitinArmor('chitin pauldron - right', 'pauldron', cat)
chitinArmor('chitin helm',             'helmet', cat)
chitinArmor('chitin_mask_helm',        'helmet', cat)
chitinArmor('chitin boots',            'boots', cat)
chitinArmor('chitin greaves',          'greaves', cat)
chitinArmor('chitin cuirass',          'cuirass', cat)
chitinArmor('chitin_shield',           'shield', cat)
chitinArmor('chitin_towershield',      'towerShield', cat)

cat = '{101}Chitin Weapons'
chitinWeapon('chitin dagger',     'dagger', cat)
chitinWeapon('chitin shortsword', 'shortsword', cat)
chitinWeapon('chitin club',       'normal', cat)
chitinWeapon('chitin war axe',    'normal', cat)
chitinWeapon('chitin spear',      'spear', cat)
rangedWeapon('chitin short bow', 'chitin', 'chitinShortBow', cat, 'chitin_crafting')
rangedWeapon('ab_w_chitinlongbow', 'chitin', 'chitinLongBow', cat, 'chitin_crafting')

cat = '{102}Chitin Ammunition'
ammo('chitin arrow', 'chitin', cat, 'chitin_crafting', { ing('chitin', C.ammo.chitin) })

-- ---------------------------------------------------------------------------
-- DREUGH CRAFTING
-- ---------------------------------------------------------------------------
cat = '{105}Dreugh Armor'
dreughArmor('ab_a_dreughbracerl',   'hand', cat)
dreughArmor('ab_a_dreughbracerr',   'hand', cat)
dreughArmor('ab_a_dreughpldleft',   'pauldron', cat)
dreughArmor('ab_a_dreughpldright',  'pauldron', cat)
dreughArmor('dreugh_helm',           'helmet', cat)
dreughArmor('ab_a_dreughhelmclose', 'helmet', cat)
dreughArmor('ab_a_dreughboots',     'boots', cat)
dreughArmor('ab_a_dreughgreaves',   'greaves', cat)
dreughArmor('dreugh_cuirass',        'cuirass', cat)
dreughArmor('dreugh_shield',         'shield', cat)

cat = '{106}Dreugh Weapons'
genericWeapon('dreugh club',  'dreugh', 'normal', 'dreughShell', cat, 'dreugh_crafting')
genericWeapon('dreugh staff', 'dreugh', 'heavy',  'dreughShell', cat, 'dreugh_crafting')

-- ---------------------------------------------------------------------------
-- BONEMOLD CRAFTING
-- ---------------------------------------------------------------------------
cat = '{110}Bonemold Armor'
bonemoldArmor('bonemold_bracer_left',  'hand', cat)
bonemoldArmor('bonemold_bracer_right', 'hand', cat)
bonemoldArmor('bonemold_pauldron_l',   'pauldron', cat)
bonemoldArmor('bonemold_pauldron_r',   'pauldron', cat)
bonemoldArmor('bonemold_helm',         'helmet', cat)
bonemoldArmor('bonemold_boots',        'boots', cat)
bonemoldArmor('bonemold_greaves',      'greaves', cat)
bonemoldArmor('bonemold_cuirass',      'cuirass', cat)
bonemoldArmor('bonemold_shield',       'shield', cat)
bonemoldArmor('bonemold_towershield',  'towerShield', cat)

cat = '{111}Bonemold Weapons'
rangedWeapon('bonemold long bow', 'bonemold', 'bonemoldLongBow', cat, 'bonemold_crafting')

-- Vanilla Bonemold arrow/bolt are bone projectiles; they do not require a wood provider.
cat = '{112}Bonemold Ammunition'
ammo('bonemold arrow', 'bonemold', cat, 'bonemold_crafting', {
    ing('boneMeal', C.ammo.bonemoldBoneMeal),
    ing('shalkResin', C.ammo.bonemoldResin),
})
ammo('bonemold bolt', 'bonemold', cat, 'bonemold_crafting', {
    ing('boneMeal', C.ammo.bonemoldBoneMeal),
    ing('shalkResin', C.ammo.bonemoldResin),
})

-- ---------------------------------------------------------------------------
-- INDORIL / ORDINATOR ARMOR
-- Vanilla has no greaves for the ordinary Indoril set. Tamriel Data's
-- t_de_ordinator_greaves_01 is used solely to complete this vanilla family.
-- ---------------------------------------------------------------------------
cat = '{115}Indoril Armor'
indorilArmor('indoril left gauntlet',       'hand', cat)
indorilArmor('indoril right gauntlet',      'hand', cat)
indorilArmor('indoril pauldron left',       'pauldron', cat)
indorilArmor('indoril pauldron right',      'pauldron', cat)
indorilArmor('indoril helmet',              'helmet', cat)
indorilArmor('indoril boots',               'boots', cat)
indorilArmor('t_de_ordinator_greaves_01',   'greaves', cat)
indorilArmor('indoril cuirass',              'cuirass', cat)
indorilArmor('indoril shield',               'shield', cat)

-- ---------------------------------------------------------------------------
-- DWEMER METALLURGY
-- ---------------------------------------------------------------------------
cat = '{120}Dwemer Armor'
genericArmor('dwemer_bracer_left',    'dwemer', 'hand', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_bracer_right',   'dwemer', 'hand', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_pauldron_left',  'dwemer', 'pauldron', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_pauldron_right', 'dwemer', 'pauldron', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_helm',           'dwemer', 'helmet', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_boots',          'dwemer', 'boots', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_greaves',        'dwemer', 'greaves', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_cuirass',        'dwemer', 'cuirass', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericArmor('dwemer_shield',         'dwemer', 'shield', 'dwarvenIngot', cat, 'dwemer_metallurgy')

cat = '{121}Dwemer Weapons'
genericWeapon('dwarven shortsword', 'dwemer', 'small', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven mace',       'dwemer', 'normal', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven war axe',    'dwemer', 'normal', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven spear',      'dwemer', 'spear', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven halberd',    'dwemer', 'halberd', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven claymore',   'dwemer', 'heavy', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven battle axe', 'dwemer', 'heavy', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('dwarven warhammer',  'dwemer', 'heavy', 'dwarvenIngot', cat, 'dwemer_metallurgy')
rangedWeapon('dwarven crossbow', 'dwemer', 'dwarvenCrossbow', cat, 'dwemer_metallurgy')

-- ---------------------------------------------------------------------------
-- ORCISH SMITHING
-- ---------------------------------------------------------------------------
cat = '{130}Orcish Armor'
genericArmor('orcish_bracer_left',    'orcish', 'hand', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_bracer_right',   'orcish', 'hand', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_pauldron_left',  'orcish', 'pauldron', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_pauldron_right', 'orcish', 'pauldron', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_helm',           'orcish', 'helmet', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_boots',          'orcish', 'boots', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_greaves',        'orcish', 'greaves', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_cuirass',        'orcish', 'cuirass', 'orichalcumIngot', cat, 'orcish_smithing')
genericArmor('orcish_towershield',    'orcish', 'towerShield', 'orichalcumIngot', cat, 'orcish_smithing')

cat = '{131}Orcish Weapons'
genericWeapon('orcish battle axe', 'orcish', 'heavy', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('orcish warhammer',  'orcish', 'heavy', 'orichalcumIngot', cat, 'orcish_smithing')
cat = '{132}Orcish Ammunition'
ammo('orcish bolt', 'orcish', cat, 'orcish_smithing', { ing('orichalcumIngot', C.ammo.orichalcumIngot) })

-- ---------------------------------------------------------------------------
-- ADAMANTIUM SMITHING (Tribunal)
-- ---------------------------------------------------------------------------
cat = '{140}Adamantium Armor'
genericArmor('adamantium_bracer_left',    'adamantium', 'hand', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_bracer_right',   'adamantium', 'hand', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_pauldron_left',  'adamantium', 'pauldron', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_pauldron_right', 'adamantium', 'pauldron', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_helm',            'adamantium', 'helmet', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium boots',           'adamantium', 'boots', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_greaves',         'adamantium', 'greaves', 'adamantiumIngot', cat, 'adamantium_smithing')
genericArmor('adamantium_cuirass',         'adamantium', 'cuirass', 'adamantiumIngot', cat, 'adamantium_smithing')

cat = '{141}Adamantium Weapons'
genericWeapon('adamantium_shortsword', 'adamantium', 'small', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('adamantium_mace',       'adamantium', 'normal', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('adamantium_spear',      'adamantium', 'spear', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('adamantium_claymore',   'adamantium', 'heavy', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('adamantium_axe',        'adamantium', 'heavy', 'adamantiumIngot', cat, 'adamantium_smithing')

-- ---------------------------------------------------------------------------
-- GLASS SMITHING. Raw Glass = 2 units for each generic metal unit.
-- ---------------------------------------------------------------------------
local glassScale = C.glassRawPerMetalUnit
cat = '{150}Glass Armor'
genericArmor('glass_bracer_left',    'glass', 'hand', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_bracer_right',   'glass', 'hand', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_pauldron_left',  'glass', 'pauldron', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_pauldron_right', 'glass', 'pauldron', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_helm',           'glass', 'helmet', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_boots',          'glass', 'boots', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_greaves',        'glass', 'greaves', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_cuirass',        'glass', 'cuirass', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_shield',         'glass', 'shield', 'rawGlass', cat, 'glass_smithing', glassScale)
genericArmor('glass_towershield',    'glass', 'towerShield', 'rawGlass', cat, 'glass_smithing', glassScale)

cat = '{151}Glass Weapons'
genericWeapon('glass dagger',    'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass longsword', 'glass', 'normal', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass staff',     'glass', 'normal', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass war axe',   'glass', 'normal', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass halberd',   'glass', 'halberd', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass claymore',  'glass', 'heavy', 'rawGlass', cat, 'glass_smithing', glassScale)
cat = '{152}Glass Ammunition'
ammo('glass arrow', 'glass', cat, 'glass_smithing', { ing('rawGlass', C.ammo.rawGlass) })

-- ---------------------------------------------------------------------------
-- EBONY SMITHING
-- ---------------------------------------------------------------------------
cat = '{160}Ebony Armor'
genericArmor('ebony_bracer_left',    'ebony', 'hand', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_bracer_right',   'ebony', 'hand', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_pauldron_left',  'ebony', 'pauldron', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_pauldron_right', 'ebony', 'pauldron', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_closed_helm',    'ebony', 'helmet', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_boots',          'ebony', 'boots', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_greaves',        'ebony', 'greaves', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_cuirass',        'ebony', 'cuirass', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_shield',         'ebony', 'shield', 'ebonyIngot', cat, 'ebony_smithing')
genericArmor('ebony_towershield',    'ebony', 'towerShield', 'ebonyIngot', cat, 'ebony_smithing')

cat = '{161}Ebony Weapons'
genericWeapon('ebony shortsword', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony longsword',  'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony broadsword', 'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('Ebony scimitar',   'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony mace',       'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony spear',      'ebony', 'spear', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony staff',      'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony war axe',    'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
cat = '{162}Ebony Ammunition'
ammo('ebony arrow', 'ebony', cat, 'ebony_smithing', { ing('ebonyIngot', C.ammo.ebonyIngot) })

-- ---------------------------------------------------------------------------
-- DAEDRIC SMITHING. Actual material = Ebony ingots + Daedra Hearts.
-- Knowledge layer additionally requires Ebony Smithing.
-- ---------------------------------------------------------------------------
cat = '{170}Daedric Armor'
daedricFromGeneric('daedric_gauntlet_left',  'armor', 'hand', cat)
daedricFromGeneric('daedric_gauntlet_right', 'armor', 'hand', cat)
daedricFromGeneric('daedric_pauldron_left',  'armor', 'pauldron', cat)
daedricFromGeneric('daedric_pauldron_right', 'armor', 'pauldron', cat)
daedricFromGeneric('daedric_god_helm',        'armor', 'helmet', cat)
daedricFromGeneric('daedric_fountain_helm',   'armor', 'helmet', cat)
daedricFromGeneric('daedric_terrifying_helm', 'armor', 'helmet', cat)
daedricFromGeneric('daedric_boots',           'armor', 'boots', cat)
daedricFromGeneric('daedric_greaves',         'armor', 'greaves', cat)
daedricFromGeneric('daedric_cuirass',         'armor', 'cuirass', cat)
daedricFromGeneric('daedric_shield',          'armor', 'shield', cat)
daedricFromGeneric('daedric_towershield',     'armor', 'towerShield', cat)

cat = '{171}Daedric Weapons'
daedricFromGeneric('daedric dagger',      'weapon', 'small', cat)
daedricFromGeneric('daedric tanto',       'weapon', 'small', cat)
daedricFromGeneric('daedric shortsword',  'weapon', 'small', cat)
daedricFromGeneric('daedric wakizashi',   'weapon', 'small', cat)
daedricFromGeneric('daedric longsword',   'weapon', 'normal', cat)
daedricFromGeneric('daedric katana',      'weapon', 'normal', cat)
daedricFromGeneric('daedric club',        'weapon', 'normal', cat)
daedricFromGeneric('daedric mace',        'weapon', 'normal', cat)
daedricFromGeneric('daedric staff',       'weapon', 'normal', cat)
daedricFromGeneric('daedric spear',       'weapon', 'spear', cat)
daedricFromGeneric('daedric war axe',     'weapon', 'normal', cat)
daedricFromGeneric('daedric dai-katana',  'weapon', 'heavy', cat)
daedricFromGeneric('daedric claymore',    'weapon', 'heavy', cat)
daedricFromGeneric('daedric battle axe',  'weapon', 'heavy', cat)
daedricFromGeneric('daedric warhammer',   'weapon', 'heavy', cat)
rangedWeapon('daedric long bow', 'daedric', 'daedricLongBow', cat, 'daedric_smithing')
cat = '{172}Daedric Ammunition'
ammo('daedric arrow', 'daedric', cat, 'daedric_smithing', {
    ing('ebonyIngot', C.ammo.daedricEbonyIngot),
    ing('daedraHeart', C.ammo.daedricHeart),
})

-- ---------------------------------------------------------------------------
-- v0.95g CURATED OAAB/TD GAP-FILLERS
-- Artifacts and enchanted variants are intentionally excluded. Selected OAAB/TD
-- records live directly in their material/type category; there are no separate
-- technical "completion" categories in the player-facing Crafting UI.
-- World/vendor distribution is tracked separately in equipment_set_manifest.lua.
-- ---------------------------------------------------------------------------
cat = '{11}Iron Weapons'
genericWeapon('iron long spear', 'iron', 'spear', 'ironIngot', cat, 'basic_smithing')
genericWeapon('iron throwing knife', 'iron', 'small', 'ironIngot', cat, 'basic_smithing')
genericRanged('ab_w_ironlongbow', 'iron', 'bow', 'ironIngot', cat, 'basic_smithing')

cat = '{21}Steel Weapons'
genericWeapon('steel dart', 'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel throwing knife', 'steel', 'small', 'steelIngot', cat, 'basic_smithing')
genericWeapon('steel throwing star', 'steel', 'small', 'steelIngot', cat, 'basic_smithing')
cat = '{20}Steel Armor'
genericArmor('steel_gauntlet_left_ancient', 'steel', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_gauntlet_right_ancient', 'steel', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_pauldron_left_ancient', 'steel', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_pauldron_right_ancient', 'steel', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_helm_ancient', 'steel', 'helmet', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_boots_ancient', 'steel', 'boots', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_greaves_ancient', 'steel', 'greaves', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_cuirass_ancient', 'steel', 'cuirass', 'steelIngot', cat, 'basic_smithing')
genericArmor('steel_towershield_ancient', 'steel', 'towerShield', 'steelIngot', cat, 'basic_smithing')

cat = '{40}Silver Weapons'
genericWeapon('silver dart', 'silver', 'small', 'silverIngot', cat, 'basic_smithing')
genericWeapon('silver throwing star', 'silver', 'small', 'silverIngot', cat, 'basic_smithing')
cat = '{40}Silver Weapons'
genericRanged('ab_w_silverlongbow', 'silver', 'bow', 'silverIngot', cat, 'basic_smithing')
genericWeapon('ab_w_silverwarhammer', 'silver', 'heavy', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver dagger', 'silver', 'small', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver shortsword', 'silver', 'small', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver longsword', 'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver mace', 'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver axe', 'silver', 'normal', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver claymore', 'silver', 'heavy', 'silverIngot', cat, 'basic_smithing')
genericWeapon('bm nordic silver battleaxe', 'silver', 'heavy', 'silverIngot', cat, 'basic_smithing')

cat = '{101}Chitin Weapons'
chitinWeapon('chitin throwing star', 'dagger', cat)
cat = '{100}Chitin Armor'
chitinArmor('chitin_watchman_helm', 'helmet', cat)
cat = '{101}Chitin Weapons'
chitinWeapon('ab_w_chitingreatmace', 'heavy', cat)
chitinWeapon('ab_w_chitinhalberd', 'halberd', cat)
chitinWeapon('ab_w_chitinlongspear', 'spear', cat)
chitinWeapon('ab_w_chitinlongsword', 'normal', cat)
chitinWeapon('ab_w_chitinmace', 'normal', cat)
chitinWeapon('ab_w_chitindart', 'dagger', cat)
genericRanged('t_de_chitin_crossbow', 'chitin', 'crossbow', 'chitin', cat, 'chitin_crafting')

cat = '{110}Bonemold Armor'
bonemoldArmor('bonemold_armun-an_cuirass', 'cuirass', cat)
bonemoldArmor('bonemold_armun-an_helm', 'helmet', cat)
bonemoldArmor('bonemold_armun-an_pauldron_l', 'pauldron', cat)
bonemoldArmor('bonemold_armun-an_pauldron_r', 'pauldron', cat)
bonemoldArmor('bonemold_chuzei_helm', 'helmet', cat)
bonemoldArmor('bonemold_gah-julan_cuirass', 'cuirass', cat)
bonemoldArmor('bonemold_gah-julan_helm', 'helmet', cat)
bonemoldArmor('bonemold_gah-julan_pauldron_l', 'pauldron', cat)
bonemoldArmor('bonemold_gah-julan_pauldron_r', 'pauldron', cat)
bonemoldArmor('bonemold_tshield_hlaaluguard', 'towerShield', cat)
bonemoldArmor('bonemold_tshield_redoranguard', 'towerShield', cat)
bonemoldArmor('bonemold_tshield_telvanniguard', 'towerShield', cat)
cat = '{111}Bonemold Weapons'
add('t_de_bonemold_dart_01', 'bonemold', 'simple', cat, 'bonemold_crafting', { ing('boneMeal', C.ammo.bonemoldBoneMeal), ing('shalkResin', C.ammo.bonemoldResin) })
add('t_de_bonemold_throwstar_01', 'bonemold', 'simple', cat, 'bonemold_crafting', { ing('boneMeal', C.ammo.bonemoldBoneMeal), ing('shalkResin', C.ammo.bonemoldResin) })

cat = '{121}Dwemer Weapons'
genericWeapon('ab_w_dwrvdagger', 'dwemer', 'small', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('ab_w_dwrvlongsword', 'dwemer', 'normal', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('ab_w_dwrvlongspear', 'dwemer', 'spear', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('t_dwe_regular_greatmace_01', 'dwemer', 'heavy', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('ab_w_dwrvknife', 'dwemer', 'small', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericWeapon('ab_w_dwrvstar', 'dwemer', 'small', 'dwarvenIngot', cat, 'dwemer_metallurgy')
genericRanged('t_dwe_regular_longbow_01', 'dwemer', 'bow', 'dwarvenIngot', cat, 'dwemer_metallurgy')
cat = '{122}Dwemer Ammunition'
ammo('t_dwe_regular_arrow_01', 'dwemer', cat, 'dwemer_metallurgy', { ing('dwarvenIngot', C.ammo.dwarvenIngot) })
ammo('ab_w_dwrvbolt', 'dwemer', cat, 'dwemer_metallurgy', { ing('dwarvenIngot', C.ammo.dwarvenIngot) })

cat = '{131}Orcish Weapons'
genericWeapon('ab_w_orcishmace', 'orcish', 'normal', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_waraxe_01', 'orcish', 'normal', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_dagger_01', 'orcish', 'small', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_shortsword_01', 'orcish', 'small', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_longsword_01', 'orcish', 'normal', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_claymore_01', 'orcish', 'heavy', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_halberd_01', 'orcish', 'halberd', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_longspear_01', 'orcish', 'spear', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_throwingknife_01', 'orcish', 'small', 'orichalcumIngot', cat, 'orcish_smithing')
genericWeapon('t_orc_regular_throwingstar_01', 'orcish', 'small', 'orichalcumIngot', cat, 'orcish_smithing')
genericRanged('t_orc_regular_bow_01', 'orcish', 'bow', 'orichalcumIngot', cat, 'orcish_smithing')
genericRanged('t_orc_regular_crossbow_01', 'orcish', 'crossbow', 'orichalcumIngot', cat, 'orcish_smithing')
cat = '{132}Orcish Ammunition'
ammo('ab_w_orcisharrow', 'orcish', cat, 'orcish_smithing', { ing('orichalcumIngot', C.ammo.orichalcumIngot) })

cat = '{141}Adamantium Weapons'
genericWeapon('t_com_adamant_dagger_01', 'adamantium', 'small', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_longsword_01', 'adamantium', 'normal', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_broadsword_01', 'adamantium', 'normal', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_waraxe_01', 'adamantium', 'normal', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_warhammer_01', 'adamantium', 'heavy', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_halberd_01', 'adamantium', 'halberd', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_knife', 'adamantium', 'small', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_star', 'adamantium', 'small', 'adamantiumIngot', cat, 'adamantium_smithing')
genericWeapon('t_com_adamant_dart', 'adamantium', 'small', 'adamantiumIngot', cat, 'adamantium_smithing')
genericRanged('t_com_adamant_bow_01', 'adamantium', 'bow', 'adamantiumIngot', cat, 'adamantium_smithing')
genericRanged('t_com_adamant_crossbow_01', 'adamantium', 'crossbow', 'adamantiumIngot', cat, 'adamantium_smithing')
cat = '{142}Adamantium Ammunition'
ammo('t_com_adamant_arrow_01', 'adamantium', cat, 'adamantium_smithing', { ing('adamantiumIngot', C.ammo.adamantiumIngot) })
ammo('t_com_adamant_bolt_01', 'adamantium', cat, 'adamantium_smithing', { ing('adamantiumIngot', C.ammo.adamantiumIngot) })

cat = '{151}Glass Weapons'
genericWeapon('t_de_glass_shortsword_01', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glassmace', 'glass', 'normal', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glassbattleaxe', 'glass', 'heavy', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glasswarhammer', 'glass', 'heavy', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glassspear', 'glass', 'spear', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('t_de_glass_longspear_01', 'glass', 'spear', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glasskatana', 'glass', 'normal', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glassdkatana', 'glass', 'heavy', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glasstanto', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glasswakizashi', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('ab_w_glassdart', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass throwing knife', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericWeapon('glass throwing star', 'glass', 'small', 'rawGlass', cat, 'glass_smithing', glassScale)
genericRanged('t_de_glass_bow_01', 'glass', 'bow', 'rawGlass', cat, 'glass_smithing', glassScale)
cat = '{152}Glass Ammunition'
ammo('t_de_glass_bolt_01', 'glass', cat, 'glass_smithing', { ing('rawGlass', C.ammo.rawGlass) })

cat = '{161}Ebony Weapons'
genericWeapon('ab_w_ebonydagger', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonyclaymore', 'ebony', 'heavy', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('t_de_ebony_battleaxe_01', 'ebony', 'heavy', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonywarhammer', 'ebony', 'heavy', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonyhalberd', 'ebony', 'halberd', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonykatana', 'ebony', 'normal', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonydaikatana', 'ebony', 'heavy', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonytanto', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonywakizashi', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ab_w_ebonyknife', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony dart', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericWeapon('ebony throwing star', 'ebony', 'small', 'ebonyIngot', cat, 'ebony_smithing')
genericRanged('ab_w_ebonybow', 'ebony', 'bow', 'ebonyIngot', cat, 'ebony_smithing')
genericRanged('t_de_ebony_crossbow_01', 'ebony', 'crossbow', 'ebonyIngot', cat, 'ebony_smithing')
cat = '{162}Ebony Ammunition'
ammo('ab_w_ebonybolt', 'ebony', cat, 'ebony_smithing', { ing('ebonyIngot', C.ammo.ebonyIngot) })

cat = '{171}Daedric Weapons'
daedricFromGeneric('daedric dart', 'weapon', 'small', cat)
daedricFromGeneric('ab_w_daedrichalberd', 'weapon', 'halberd', cat)
daedricFromGeneric('ab_w_daelongpear', 'weapon', 'spear', cat)
daedricFromGeneric('ab_w_daedricknife', 'weapon', 'small', cat)
daedricFromGeneric('ab_w_daedricstar', 'weapon', 'small', cat)
rangedWeapon('t_dae_regular_crossbow_01', 'daedric', 'daedricCrossbow', cat, 'daedric_smithing')
cat = '{172}Daedric Ammunition'
ammo('t_dae_regular_bolt_01', 'daedric', cat, 'daedric_smithing', { ing('ebonyIngot', C.ammo.daedricEbonyIngot), ing('daedraHeart', C.ammo.daedricHeart) })

-- ---------------------------------------------------------------------------
-- BASIC SMITHING: BLOODMOON HIDE ARMOR
-- Four separate books teach the four sets; all share Smithing Fundamentals.
-- ---------------------------------------------------------------------------
cat = '{174}Bear Armor'
hideArmor('bm bear left gauntlet',  'bear', 'bearPelt', 'hand', cat, 'bear_armor')
hideArmor('bm bear right gauntlet', 'bear', 'bearPelt', 'hand', cat, 'bear_armor')
hideArmor('bm bear left pauldron',  'bear', 'bearPelt', 'pauldron', cat, 'bear_armor')
hideArmor('bm bear right pauldron', 'bear', 'bearPelt', 'pauldron', cat, 'bear_armor')
hideArmor('bm bear helmet',         'bear', 'bearPelt', 'helmet', cat, 'bear_armor')
hideArmor('bm bear boots',          'bear', 'bearPelt', 'boots', cat, 'bear_armor')
hideArmor('bm bear greaves',        'bear', 'bearPelt', 'greaves', cat, 'bear_armor')
hideArmor('bm bear cuirass',        'bear', 'bearPelt', 'cuirass', cat, 'bear_armor')
hideArmor('bm bear shield',         'bear', 'bearPelt', 'shield', cat, 'bear_armor')

cat = '{175}Wolf Armor'
hideArmor('bm wolf left gauntlet',  'wolf', 'wolfPelt', 'hand', cat, 'wolf_armor')
hideArmor('bm wolf right gauntlet', 'wolf', 'wolfPelt', 'hand', cat, 'wolf_armor')
hideArmor('bm wolf left pauldron',  'wolf', 'wolfPelt', 'pauldron', cat, 'wolf_armor')
hideArmor('bm wolf right pauldron', 'wolf', 'wolfPelt', 'pauldron', cat, 'wolf_armor')
hideArmor('bm wolf helmet',         'wolf', 'wolfPelt', 'helmet', cat, 'wolf_armor')
hideArmor('bm wolf boots',          'wolf', 'wolfPelt', 'boots', cat, 'wolf_armor')
hideArmor('bm wolf greaves',        'wolf', 'wolfPelt', 'greaves', cat, 'wolf_armor')
hideArmor('bm wolf cuirass',        'wolf', 'wolfPelt', 'cuirass', cat, 'wolf_armor')
hideArmor('bm wolf shield',         'wolf', 'wolfPelt', 'shield', cat, 'wolf_armor')

cat = '{176}Snow Bear Armor'
hideArmor('bm_bear_left_gauntlet_snow',  'snowbear', 'snowBearPelt', 'hand', cat, 'snow_bear_armor')
hideArmor('bm_bear_right_gauntlet_snow', 'snowbear', 'snowBearPelt', 'hand', cat, 'snow_bear_armor')
hideArmor('bm_bear_left_pauldron_snow',  'snowbear', 'snowBearPelt', 'pauldron', cat, 'snow_bear_armor')
hideArmor('bm_bear_right_pauldron_snow', 'snowbear', 'snowBearPelt', 'pauldron', cat, 'snow_bear_armor')
hideArmor('bm_bear_helmet_snow',          'snowbear', 'snowBearPelt', 'helmet', cat, 'snow_bear_armor')
hideArmor('bm_bear_boots_snow',           'snowbear', 'snowBearPelt', 'boots', cat, 'snow_bear_armor')
hideArmor('bm_bear_greaves_snow',         'snowbear', 'snowBearPelt', 'greaves', cat, 'snow_bear_armor')
hideArmor('bm_bear_cuirass_snow',         'snowbear', 'snowBearPelt', 'cuirass', cat, 'snow_bear_armor')

cat = '{177}Snow Wolf Armor'
hideArmor('bm_wolf_left_gauntlet_snow',  'snowwolf', 'snowWolfPelt', 'hand', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_right_gauntlet_snow', 'snowwolf', 'snowWolfPelt', 'hand', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_left_pauldron_snow',  'snowwolf', 'snowWolfPelt', 'pauldron', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_right_pauldron_snow', 'snowwolf', 'snowWolfPelt', 'pauldron', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_helmet_snow',          'snowwolf', 'snowWolfPelt', 'helmet', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_boots_snow',           'snowwolf', 'snowWolfPelt', 'boots', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_greaves_snow',         'snowwolf', 'snowWolfPelt', 'greaves', cat, 'snow_wolf_armor')
hideArmor('bm_wolf_cuirass_snow',         'snowwolf', 'snowWolfPelt', 'cuirass', cat, 'snow_wolf_armor')

cat = '{180}Nordic Armor'
genericArmor('bm_nordicmail_gauntletl', 'nordic', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_gauntletr', 'nordic', 'hand', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_pauldronl', 'nordic', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_pauldronr', 'nordic', 'pauldron', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_helmet', 'nordic', 'helmet', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_boots', 'nordic', 'boots', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_greaves', 'nordic', 'greaves', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_cuirass', 'nordic', 'cuirass', 'steelIngot', cat, 'basic_smithing')
genericArmor('bm_nordicmail_shield', 'nordic', 'shield', 'steelIngot', cat, 'basic_smithing')
cat = '{181}Nordic Weapons'
genericWeapon('nordic battle axe', 'nordic', 'heavy', 'steelIngot', cat, 'basic_smithing')
genericWeapon('nordic broadsword', 'nordic', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('nordic claymore', 'nordic', 'heavy', 'steelIngot', cat, 'basic_smithing')
genericWeapon('ab_w_nordicmace', 'nordic', 'normal', 'steelIngot', cat, 'basic_smithing')
genericWeapon('ab_w_nordiclongaxe', 'nordic', 'halberd', 'steelIngot', cat, 'basic_smithing')

cat = '{190}Stalhrim Armor'
genericArmor('bm_ice_gauntletl', 'stalhrim', 'hand', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_gauntletr', 'stalhrim', 'hand', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_pauldronl', 'stalhrim', 'pauldron', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_pauldronr', 'stalhrim', 'pauldron', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_helmet', 'stalhrim', 'helmet', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_boots', 'stalhrim', 'boots', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_greaves', 'stalhrim', 'greaves', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_cuirass', 'stalhrim', 'cuirass', 'rawStalhrim', cat, 'stalhrim_smithing')
genericArmor('bm_ice_shield', 'stalhrim', 'shield', 'rawStalhrim', cat, 'stalhrim_smithing')
cat = '{191}Stalhrim Weapons'
genericWeapon('bm ice dagger', 'stalhrim', 'small', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('bm ice longsword', 'stalhrim', 'normal', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('bm ice mace', 'stalhrim', 'normal', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('bm ice war axe', 'stalhrim', 'normal', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimshortsword_01', 'stalhrim', 'small', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimbroadsword_01', 'stalhrim', 'normal', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimclaymore_01', 'stalhrim', 'heavy', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimbattleaxe_01', 'stalhrim', 'heavy', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimwarhammer_01', 'stalhrim', 'heavy', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimspear_01', 'stalhrim', 'spear', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimhalberd_01', 'stalhrim', 'halberd', 'rawStalhrim', cat, 'stalhrim_smithing')
genericWeapon('t_nor_stalhrimstaff_01', 'stalhrim', 'normal', 'rawStalhrim', cat, 'stalhrim_smithing')
genericRanged('ab_w_stalhrimbow', 'stalhrim', 'bow', 'rawStalhrim', cat, 'stalhrim_smithing')
cat = '{192}Stalhrim Ammunition'
ammo('ab_w_stalhrimarrow', 'stalhrim', cat, 'stalhrim_smithing', { ing('rawStalhrim', C.ammo.rawStalhrim) })

-- ---------------------------------------------------------------------------
-- v0.95c canonical equipment-policy gate
-- ---------------------------------------------------------------------------
-- Recipes may still be declared above in convenient material blocks, but the
-- support manifest decides whether an ordinary item is actually craftable.
-- This also turns policy drift into a startup error instead of silently letting
-- an unsupported/misclassified recipe into the Smithing UI.
local function lower(value)
    return string.lower(tostring(value or ''))
end

local filteredSmithing = {}
local recipeCountById = {}

for _, recipe in ipairs(smithing) do
    local id = lower(recipe.result)
    local policy = (supportManifest.items or {})[id]
    assert(policy ~= nil, 'Requiem Smithing recipe missing equipment support policy: ' .. id)
    assert(policy.supported == true, 'Requiem Smithing recipe is not supported: ' .. id)
    assert(lower(policy.material) == lower(recipe.material), string.format(
        'Requiem Smithing material mismatch for %s: policy=%s recipe=%s',
        id, tostring(policy.material), tostring(recipe.material)))

    if policy.craftable == true then
        recipeCountById[id] = (recipeCountById[id] or 0) + 1
        filteredSmithing[#filteredSmithing + 1] = recipe
    elseif policy.craftable ~= false then
        error('Requiem equipment policy missing explicit craftable flag: ' .. id)
    end
end

for id, policy in pairs(supportManifest.items or {}) do
    if policy.supported ~= true then
        error('Requiem canonical equipment item must set supported=true: ' .. tostring(id))
    end
    if not policy.material or lower(policy.material) == '' then
        error('Requiem canonical equipment item missing material: ' .. tostring(id))
    end
    if policy.upgradeable == nil then
        error('Requiem canonical equipment item missing upgradeable flag: ' .. tostring(id))
    end
    if policy.craftable == nil then
        error('Requiem canonical equipment item missing craftable flag: ' .. tostring(id))
    end

    local count = recipeCountById[lower(id)] or 0
    if policy.craftable == true and count ~= 1 then
        error(string.format('Requiem craftable item must have exactly one Smithing recipe: %s count=%d', tostring(id), count))
    end
    if policy.craftable == false and count ~= 0 then
        error(string.format('Requiem non-craftable item leaked into Smithing catalogue: %s count=%d', tostring(id), count))
    end
end

return {
    smithing = filteredSmithing,
}
