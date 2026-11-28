-- The detailed Combat preview remains available to other views. This adapter
-- only presents its ordinary-attack values in Inventory Extender equipment cards.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local ui = require('openmw.ui')
local L = core.l10n('Requiem')
local M = {}

local damageRows = { chop = true, slash = true, thrust = true, attack = true }
local compactRows = { requiemCompactDamage = true, requiemCompactPenetration = true }
local statRows = {
    chop = true, slash = true, thrust = true, attack = true,
    requiemPenChop = true, requiemPenSlash = true, requiemPenThrust = true,
    requiemPenRanged = true, requiemPenAmmo = true, requiemCurrentAmmo = true,
}
local hiddenRows = { speed = true, range = true, reach = true }
local directionLabels = {
    chop = 'requiemApChop', slash = 'requiemApSlash', thrust = 'requiemApThrust',
}

local function asLayout(row)
    return row and (row.layout or row)
end

local function finite(value)
    value = tonumber(value)
    if value and value == value and value >= 0 and value < math.huge then return value end
end

local function rounded(value)
    return tostring(math.floor(value + 0.5))
end

local function damageValue(stats)
    if type(stats)~='table' then return nil end
    if stats.mode == 'melee' then
        local best
        for _, direction in ipairs({ 'chop', 'slash', 'thrust' }) do
            local entry = stats.directionalDamage and stats.directionalDamage[direction]
            local value = entry and finite(entry.normal)
            if value then best = math.max(best or value, value) end
        end
        return best
    end
    if stats.mode == 'ranged' or stats.mode == 'thrown' or stats.mode == 'ammo' then
        -- Combat's total already includes compatible currently equipped ammo,
        -- attributes, perks and tempering. Never add the old ammo row again.
        return finite(stats.maxDamage)
    end
end

-- Shared unrounded ordinary damage for inventory and projected result cards.
-- Callers apply a future temper ratio before their final display rounding.
M.damageValue=damageValue

local function penetrationText(stats)
    local ap = stats.armorPenetration
    local key, value
    if stats.mode == 'melee' then
        local direction = ap and ap.penetratingAttack
        key = directionLabels[direction]
        local range = key and ap[direction]
        -- For melee the API's minimum is Normal and maximum is Power.
        value = range and finite(range.min)
    else
        key = stats.armorPenetrationMode == 'Bow' and 'ArmorPenetrationBow'
            or stats.armorPenetrationMode == 'Crossbow' and 'ArmorPenetrationCrossbow'
            or 'ArmorPenetration'
        value = ap and finite(ap.min)
        if not value and stats.armorPenetrationMode == 'NeedsAmmo' then
            return L(key) .. ': ' .. L('DependsOnAmmo')
        end
    end
    if key and value then return L(key) .. ': ' .. rounded(value * 100) .. '%' end
end

function M.rangedTypeName(item, record)
    local weapon = types.Weapon
    if not weapon.TYPE or type(weapon.record) ~= 'function' then return nil end
    if not record then
        local ok,value=pcall(weapon.record,item)
        if not ok then return nil end
        record=value
    end
    if not record or record.type == nil then return nil end
    local subtype, kind = record.type, weapon.TYPE
    local key
    if subtype == kind.MarksmanBow or subtype == kind.MarksmanCrossbow then
        local bow = subtype == kind.MarksmanBow
        local class
        local loaded, classifier = pcall(require, 'scripts.Requiem.marksman_weapon_class')
        if loaded and type(classifier.classify) == 'function' then
            local classified, value = pcall(classifier.classify, item)
            if classified then class = value end
        end
        key = bow and 'InventoryWeaponBow' or 'InventoryWeaponCrossbow'
        if class == 'light' then key = bow and 'InventoryWeaponLightBow' or 'InventoryWeaponLightCrossbow'
        elseif class == 'heavy' then key = bow and 'InventoryWeaponHeavyBow' or 'InventoryWeaponHeavyCrossbow' end
    elseif subtype == kind.MarksmanThrown then key = 'InventoryWeaponThrown'
    elseif subtype == kind.Arrow then key = 'InventoryWeaponArrow'
    elseif subtype == kind.Bolt then key = 'InventoryWeaponBolt' end
    return key and L(key) or nil
end

local meleeTypes={
    ShortBladeOneHand={'shortblade',false},
    LongBladeOneHand={'longblade',false},LongBladeTwoHand={'longblade',true},
    AxeOneHand={'axe',false},AxeTwoHand={'axe',true},
    BluntOneHand={'bluntweapon',false},BluntTwoClose={'bluntweapon',true},BluntTwoWide={'bluntweapon',true},
    SpearTwoWide={'spear',true},
}

-- Accept the real object or a recipe record ID. Ranged identity keeps the same
-- canonical class owner; melee uses the native skill/handedness names IE shows.
function M.weaponTypeName(itemOrRecordId)
    local weapon=types.Weapon
    if not weapon or not weapon.TYPE or type(weapon.record)~='function' then return nil end
    local ok,record=pcall(weapon.record,itemOrRecordId)
    if not ok or not record or record.type==nil then return nil end
    local ranged=M.rangedTypeName(itemOrRecordId,record)
    if ranged then return ranged end
    for enum,info in pairs(meleeTypes) do
        if weapon.TYPE[enum]~=nil and record.type==weapon.TYPE[enum] then
            local skillOk,skill=pcall(core.getGMST,'sSkill'..info[1])
            local handOk,hand=pcall(core.getGMST,info[2] and 'sTwoHanded' or 'sOneHanded')
            if skillOk and handOk and type(skill)=='string' and skill~=''
                and type(hand)=='string' and hand~='' then return skill..', '..hand end
            return nil
        end
    end
end

local function rangedTypeText(item)
    local name=M.rangedTypeName(item)
    return name and L('InventoryWeaponTypeLabel')..': '..name or nil
end

local function typeRow(original, text)
    local row, props, data = {}, {}, {}
    for key, value in pairs(original) do row[key] = value end
    for key, value in pairs(original.props or {}) do props[key] = value end
    if type(original.userData) == 'table' then
        for key, value in pairs(original.userData) do data[key] = value end
    end
    props.text = text
    data.requiemWeaponType = { original=original }
    row.props, row.userData = props, data
    return row
end

function M.modify(item, layout)
    local ok, inner = pcall(function()
        return layout.content.padding.content.tooltip.content
    end)
    if not ok or not inner then return layout end

    -- Staff and equipment callbacks can run in different Lua environments, and
    -- native UI content can return new layout proxies. Recognize our rows by
    -- their stable names, keeping restoration data in supported layout userData.
    -- Prefer fresh source rows supplied by another callback over saved ones.
    local source, present, originals, position, changed = {}, {}, nil, nil, false
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        local name = row and row.name
        local priorType = name == 'type' and type(row.userData) == 'table'
            and row.userData.requiemWeaponType
        if priorType and priorType.original then
            child, row = priorType.original, asLayout(priorType.original)
            changed = true
        end
        if compactRows[name] then
            position = position or #source + 1
            local saved = row.userData and row.userData.requiemCompactStats
            originals = originals or saved and saved.originals
            changed = true
        else
            source[#source + 1] = child
            if statRows[name] then present[name] = true end
        end
    end
    for _, original in ipairs(originals or {}) do
        local row = asLayout(original)
        local name = row and row.name
        if statRows[name] and not present[name] then
            table.insert(source, position, original)
            position = position + 1
            present[name] = true
        end
    end

    local weapon = types.Weapon
    local isWeapon = item and weapon and weapon.objectIsInstance(item)
    local typeText = isWeapon and rangedTypeText(item)
    local combat = I.Combat
    local stats, damage
    if isWeapon and combat and type(combat.getRequiemWeaponDisplayStats) == 'function' then
        local success, result = pcall(combat.getRequiemWeaponDisplayStats, item)
        if success and type(result) == 'table' and result.kind == 'weapon' then
            stats = result
            damage = damageValue(stats)
        end
    end

    local base = I.InventoryExtender and I.InventoryExtender.Templates
        and I.InventoryExtender.Templates.BASE
    local reference
    for _, child in ipairs(source) do
        local row = asLayout(child)
        if row and damageRows[row.name] then reference = row; break end
    end
    local template = reference and reference.template or base and base.textNormal
    local compact = damage ~= nil and template ~= nil
    local originals, rebuilt, position = {}, {}, nil
    for _, child in ipairs(source) do
        local row = asLayout(child)
        local name = row and row.name
        if name == 'type' and typeText then
            rebuilt[#rebuilt + 1] = typeRow(row, typeText)
            changed = true
        elseif isWeapon and hiddenRows[name] then
            changed = true
        elseif compact and statRows[name] then
            position = position or #rebuilt + 1
            originals[#originals + 1] = child
            changed = true
        else
            rebuilt[#rebuilt + 1] = child
        end
    end
    if compact then
        if not position then
            for index, child in ipairs(rebuilt) do
                local row = asLayout(child)
                if row and row.name == 'type' then position = index + 1; break end
            end
        end
        position = position or 1
        local group = { originals = originals }
        local damageRow = {
            name = 'requiemCompactDamage', template = template,
            props = { text = L('requiemDamage') .. ': ' .. rounded(damage) },
            userData = { requiemCompactStats = group },
        }
        table.insert(rebuilt, position, damageRow)
        local penetration = penetrationText(stats)
        if penetration then
            local apRow = {
                name = 'requiemCompactPenetration', template = template,
                props = { text = penetration },
                userData = { requiemCompactStats = group },
            }
            table.insert(rebuilt, position + 1, apRow)
        end
        changed = true
    end
    if changed then layout.content.padding.content.tooltip.content = ui.content(rebuilt) end
    return layout
end

return M
