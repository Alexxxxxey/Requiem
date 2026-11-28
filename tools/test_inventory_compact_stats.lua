-- Real compact adapter plus the actual Combat display API function. Game font
-- and layout sizing still require native visual acceptance.
local function read(path)
    local file = assert(io.open(path)); local value = file:read('*a'); file:close(); return value
end
local locale = 'ru'
local function L(key)
    local source = read('l10n/Requiem/' .. locale .. '.yaml')
    return assert(source:match('\n' .. key .. ': "([^\n]*)"'), key)
end
local function asLayout(row) return row and (row.layout or row) end
local function clone(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, child in pairs(value) do result[clone(key, seen)] = clone(child, seen) end
    return result
end
local copyUiContent = false
local function content(rows)
    -- ui.content/native layout conversion need not preserve Lua row identity.
    if copyUiContent then rows = clone(rows) end
    for _, child in ipairs(rows) do
        local row = asLayout(child)
        if row.name then rows[row.name] = child end
    end
    return rows
end
local actor, equippedAmmo = {}, { name = 'Current ammunition' }
local env = setmetatable({
    self = actor,
    resolveWeaponRecordForDisplay = function(item) return item.record, item end,
    getCurrentRequiemWeaponDamageRange = function(item)
        return item.totalMin or 10, item.totalMax or 110, { detail = 'preserved' }
    end,
    equipmentStats = { getWeaponStats = function(item)
        return { known = true, weight = 12, reach = 1.3, material = 'steel' }
    end },
    getMeleeTooltipDamageRange = function(record) if record.type == 1 then return 10 end end,
    getCurrentRequiemMeleeAttackDamageValues = function(item)
        return item.normal or 41.75, item.power or 123, {
            directionMultipliers = { chop = .8, slash = 1.2, thrust = 1 },
        }
    end,
    getMeleeTooltipAP = function() return {
        penetratingAttack = 'thrust', chop = { min = 0, max = 0 },
        slash = { min = 0, max = 0 }, thrust = { min = .125, max = .25 },
    } end,
    RANGED_DAMAGE_PROFILES = { [2] = {}, [3] = { thrown = true } },
    getEquippedAmmoRecordForTooltip = function() return equippedAmmo end,
    getRangedTooltipAP = function(record, ammo)
        if record.type == 3 then return { min = .2, max = .2 }, 'Thrown' end
        if not ammo then return nil, 'NeedsAmmo' end
        return { min = .35, max = .35 }, 'Bow'
    end,
    getAmmoTooltipAP = function() return { min = .15, max = .15 }, 'Crossbow' end,
}, { __index = _G })
local combatSource = read('scripts/Requiem/combat.lua')
local first = assert(combatSource:find('local function getRequiemWeaponDisplayStats(', 1, true))
local last = assert(combatSource:find('local function tooltipPrefix(', first, true))
local apiChunk = assert(loadstring(combatSource:sub(first, last - 1)
    .. '\nreturn getRequiemWeaponDisplayStats', '@real_combat_display_api'))
setfenv(apiChunk, env)
local displayStats = apiChunk()
local interfaces = {
    Combat = { getRequiemWeaponDisplayStats = displayStats },
    InventoryExtender = { Templates = { BASE = { textNormal = 'ordinary text' } } },
}
package.loaded['openmw.core'] = { l10n = function() return L end }
package.loaded['openmw.interfaces'] = interfaces
package.loaded['openmw.types'] = {
    Weapon = { objectIsInstance = function(item) return item.kind == 'weapon' end },
}
package.loaded['openmw.ui'] = { content = content }
local module = require('scripts.Requiem.inventory_compact_stats')
assert(module.damageValue(nil)==nil and module.damageValue({mode='unknown',maxDamage=123})==nil)
local previewStats={mode='melee',maxDamage=999,directionalDamage={
    chop={normal=40.2,power=180},slash={normal=50.1,power=200},thrust={normal=42,power=300}}}
assert(module.damageValue(previewStats)==50.1 and module.damageValue(previewStats)*1.25==62.625,
    'Projected tempering scales the shared unrounded ordinary maximum, never Power or an early rounded value')
for _,mode in ipairs({'ranged','thrown','ammo'})do
    assert(module.damageValue({mode=mode,minDamage=7,maxDamage=70.25,usedAmmo={damage=40}})==70.25,
        'The shared ranged value is the existing complete maximum, without adding ammo twice')
    for _,bad in ipairs({-1,math.huge,'invalid'})do assert(module.damageValue({mode=mode,maxDamage=bad})==nil) end
end
-- StaffCharge and EquipmentStats load their own copy of this shared finalizer.
-- A module-local ownership map cannot identify rows created by the other one.
local otherModule = assert(loadfile('scripts/Requiem/inventory_compact_stats.lua'))()
local function item(recordType)
    return { kind = 'weapon', record = { id = 'test_weapon', type = recordType, weight = 25 } }
end
local function wrap(row, wrapped) return wrapped and { layout = row } or row end
local function layout(wrapped, ranged)
    local rows = {
        { name = 'name', props = { text = 'Item name' } },
        { name = 'type', props = { text = 'Native type' } },
    }
    if ranged then
        rows[#rows + 1] = { name = 'attack', template = 'damage style', props = { text = 'launcher only' } }
    else
        for _, name in ipairs({ 'chop', 'slash', 'thrust' }) do
            rows[#rows + 1] = { name = name, template = 'damage style', props = { text = 'normal / power' } }
        end
    end
    for _, name in ipairs({ 'requiemPenThrust', 'requiemPenRanged', 'requiemPenAmmo',
        'requiemCurrentAmmo', 'range', 'reach', 'speed', 'effects', 'charge', 'weight', 'value',
        'pricebar', 'foreign' }) do
        rows[#rows + 1] = { name = name, props = { text = name } }
    end
    local children = {}
    for _, row in ipairs(rows) do children[#children + 1] = wrap(row, wrapped) end
    return { content = { padding = { content = { tooltip = { content = content(children) } } } } }
end
local function rows(view) return view.content.padding.content.tooltip.content end
local function named(view, name) return asLayout(rows(view)[name]) end
local function assertCompact(view, damage, ap)
    assert(named(view, 'requiemCompactDamage').props.text == damage)
    local penetration = named(view, 'requiemCompactPenetration')
    assert(penetration and penetration.props.text == ap)
    for _, name in ipairs({ 'chop', 'slash', 'thrust', 'attack', 'requiemPenThrust',
        'requiemPenRanged', 'requiemPenAmmo', 'requiemCurrentAmmo', 'range', 'reach', 'speed' }) do
        assert(not named(view, name), 'Old statistic survived: ' .. name)
    end
    assert(named(view, 'effects') and named(view, 'charge') and named(view, 'weight')
        and named(view, 'value') and named(view, 'pricebar') and named(view, 'foreign'),
        'Unrelated row removed')
    local count = 0
    for _, child in ipairs(rows(view)) do
        local name = asLayout(child).name
        if name == 'requiemCompactDamage' or name == 'requiemCompactPenetration' then count = count + 1 end
    end
    assert(count == 2, 'Compact rows duplicated')
end

for _, language in ipairs({ 'ru', 'en' }) do
    locale = language
    for _, wrapped in ipairs({ false, true }) do
        copyUiContent = wrapped
        local weapon = item(1)
        local stats = displayStats(weapon)
        assert(stats.directionalDamage.slash.normal == 50.1)
        assert(stats.directionalDamage.slash.power > 140)
        assert(stats.maxDamage == 110 and stats.logicalWeight == 12,
            'Detailed Combat API contract changed')
        local view = layout(wrapped)
        module.modify(weapon, view)
        assertCompact(view, L('requiemDamage') .. ': 50', L('requiemApThrust') .. ': 13%')
        module.modify(weapon, view)
        assertCompact(view, L('requiemDamage') .. ': 50', L('requiemApThrust') .. ': 13%')
        otherModule.modify(weapon, view)
        assertCompact(view, L('requiemDamage') .. ': 50', L('requiemApThrust') .. ': 13%')
        view = clone(view)
        otherModule.modify(weapon, view)
        assertCompact(view, L('requiemDamage') .. ': 50', L('requiemApThrust') .. ': 13%')
        weapon.normal = 60
        module.modify(weapon, view)
        assertCompact(view, L('requiemDamage') .. ': 72', L('requiemApThrust') .. ': 13%')

        local ranged = item(2)
        ranged.totalMin, ranged.totalMax = 18, 88.6
        module.modify(ranged, view)
        assertCompact(view, L('requiemDamage') .. ': 89', L('ArmorPenetrationBow') .. ': 35%')
        view = clone(view)
        otherModule.modify(ranged, view)
        assertCompact(view, L('requiemDamage') .. ': 89', L('ArmorPenetrationBow') .. ': 35%')
        module.modify(ranged, view)
        assertCompact(view, L('requiemDamage') .. ': 89', L('ArmorPenetrationBow') .. ': 35%')
        equippedAmmo = nil
        module.modify(ranged, view)
        assertCompact(view, L('requiemDamage') .. ': 89', L('ArmorPenetration') .. ': ' .. L('DependsOnAmmo'))
        equippedAmmo = {}

        for _, fixture in ipairs({
            { type = 3, key = 'ArmorPenetration', value = '20%' },
            { type = 4, key = 'ArmorPenetrationCrossbow', value = '15%' },
        }) do
            local projectile = item(fixture.type)
            projectile.totalMax = 31.25
            local projectileView = layout(wrapped, true)
            module.modify(projectile, projectileView)
            assertCompact(projectileView, L('requiemDamage') .. ': 31', L(fixture.key) .. ': ' .. fixture.value)
        end

        -- API failure and incomplete/future modes retain original damage data;
        -- a copied layout restores its source rows in either Lua environment.
        local savedApi = interfaces.Combat.getRequiemWeaponDisplayStats
        interfaces.Combat.getRequiemWeaponDisplayStats = function() error('unavailable') end
        view = clone(view)
        otherModule.modify(weapon, view)
        assert(not named(view, 'requiemCompactDamage') and named(view, 'chop'))
        assert(not named(view, 'range') and not named(view, 'speed'))
        local length = #rows(view)
        module.modify(weapon, view)
        assert(#rows(view) == length, 'Failure restoration duplicated rows')
        interfaces.Combat.getRequiemWeaponDisplayStats = function()
            return { kind = 'weapon', mode = 'future', maxDamage = 999 }
        end
        module.modify(weapon, view)
        assert(not named(view, 'requiemCompactDamage') and named(view, 'chop'))
        interfaces.Combat.getRequiemWeaponDisplayStats = savedApi

        -- Prefer a source row refreshed after compaction to its saved fallback.
        local refreshed = layout(wrapped)
        module.modify(weapon, refreshed)
        refreshed = clone(refreshed)
        local current = rows(refreshed)
        current[#current + 1] = wrap({ name = 'chop', template = 'new style',
            props = { text = 'fresh native damage' } }, wrapped)
        refreshed.content.padding.content.tooltip.content = content(current)
        interfaces.Combat.getRequiemWeaponDisplayStats = function() return nil end
        otherModule.modify(weapon, refreshed)
        assert(named(refreshed, 'chop').props.text == 'fresh native damage')
        assert(named(refreshed, 'slash') and named(refreshed, 'thrust'))
        local chopCount = 0
        for _, child in ipairs(rows(refreshed)) do
            if asLayout(child).name == 'chop' then chopCount = chopCount + 1 end
        end
        assert(chopCount == 1, 'Fresh source row duplicated by saved fallback')
        assert(not named(refreshed, 'requiemCompactDamage')
            and not named(refreshed, 'requiemCompactPenetration'))
        interfaces.Combat.getRequiemWeaponDisplayStats = savedApi

        local armor = { kind = 'armor' }
        local untouched = layout(wrapped)
        local original = rows(untouched)
        module.modify(armor, untouched)
        assert(rows(untouched) == original, 'Nonweapon layout changed')
    end
end
copyUiContent = false

-- Invalid ordinary damage never falls back to the power/aggregate melee value.
for _, value in ipairs({ 'not a number', -1, math.huge }) do
    interfaces.Combat.getRequiemWeaponDisplayStats = function()
        return { kind = 'weapon', mode = 'melee', maxDamage = 999,
            directionalDamage = { chop = { normal = value, power = 900 } } }
    end
    local view = layout(false)
    module.modify(item(1), view)
    assert(not named(view, 'requiemCompactDamage') and named(view, 'chop'))
end
-- Native IE names the Marksman skill here. Replace only that type row, using
-- the shared classification on the actual object, never its name or weight.
do
    local weapon=package.loaded['openmw.types'].Weapon
    local oldTypes,oldRecord=weapon.TYPE,weapon.record
    local oldGMST=package.loaded['openmw.core'].getGMST
    local oldClassifier=package.loaded['scripts.Requiem.marksman_weapon_class']
    weapon.TYPE={MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
    local records={}
    weapon.record=function(value)return type(value)=='string' and records[value] or value.record end
    package.loaded['openmw.core'].getGMST=function(id)return locale..':'..id end
    local classifiedItem
    package.loaded['scripts.Requiem.marksman_weapon_class']={classify=function(value)
        classifiedItem=value
        local source=type(value)=='string' and records[value] or value
        if source.failClass then error('Unavailable metadata') end
        return source.rangedClass
    end}
    for _,lang in ipairs({'ru','en'}) do
        locale=lang
        for _,wrapped in ipairs({false,true}) do
            for _,case in ipairs({
                {9,'light','InventoryWeaponLightBow'}, {9,'heavy','InventoryWeaponHeavyBow'},
                {10,'light','InventoryWeaponLightCrossbow'}, {10,'heavy','InventoryWeaponHeavyCrossbow'},
                {11,false,'InventoryWeaponThrown'}, {12,false,'InventoryWeaponArrow'}, {13,false,'InventoryWeaponBolt'},
            }) do
                local view=layout(wrapped,true)
                local original=named(view,'type')
                local object=item(case[1]);object.rangedClass=case[2]
                object.record.weight=case[2]=='light' and 1000 or 0.1
                for _,adapter in ipairs({module,otherModule,module}) do
                    view=clone(view)
                    adapter.modify(object,view)
                    assert(named(view,'type').props.text==L('InventoryWeaponTypeLabel')..': '..L(case[3]))
                end
                if case[1]==9 or case[1]==10 then
                    assert(classifiedItem==object,'Classifier must receive the actual item')
                end
                assert(module.weaponTypeName(object)==L(case[3]))
                records.preview={type=case[1],rangedClass=case[2]}
                assert(module.weaponTypeName('preview')==L(case[3]),'Recipe record IDs share the same type formatter')
                if case[1]==9 or case[1]==10 then assert(classifiedItem=='preview') end
                otherModule.modify(item(1),view)
                assert(named(view,'type').props.text==original.props.text,
                    'Ranged type leaked into melee after layout reuse')
            end
            local view=layout(wrapped,true)
            local object=item(9);object.failClass=true
            module.modify(object,view)
            assert(named(view,'type').props.text==L('InventoryWeaponTypeLabel')..': '..L('InventoryWeaponBow'),
                'Missing metadata must not fabricate a Light/Heavy class')
            object.record.type=10
            otherModule.modify(object,view)
            assert(named(view,'type').props.text==L('InventoryWeaponTypeLabel')..': '..L('InventoryWeaponCrossbow'))
        end
        for index,case in ipairs({
            {'ShortBladeOneHand','shortblade',false},
            {'LongBladeOneHand','longblade',false},{'LongBladeTwoHand','longblade',true},
            {'AxeOneHand','axe',false},{'AxeTwoHand','axe',true},
            {'BluntOneHand','bluntweapon',false},{'BluntTwoClose','bluntweapon',true},{'BluntTwoWide','bluntweapon',true},
            {'SpearTwoWide','spear',true},
        })do
            weapon.TYPE[case[1]]=100+index
            local object=item(100+index)
            local expected=locale..':sSkill'..case[2]..', '..locale..':'..(case[3] and 'sTwoHanded' or 'sOneHanded')
            assert(module.weaponTypeName(object)==expected)
            records.melee=object.record
            assert(module.weaponTypeName('melee')==expected,'Melee recipe previews use IE native skill and handedness GMSTs')
            local view=layout(false)
            module.modify(object,view)
            assert(named(view,'type').props.text=='Native type','Exporting melee names must not rewrite IE native type rows')
        end
    end
    assert(module.weaponTypeName(item(999))==nil,'Unknown weapon types must not invent a category')
    package.loaded['openmw.core'].getGMST=function()error('Unavailable GMST')end
    assert(module.weaponTypeName(item(weapon.TYPE.ShortBladeOneHand))==nil)
    package.loaded['openmw.core'].getGMST=oldGMST
    weapon.TYPE,weapon.record=oldTypes,oldRecord
    package.loaded['scripts.Requiem.marksman_weapon_class']=oldClassifier
end
print('inventory_compact_stats: PASS (actual Combat API, RU/EN, ranged types/classes, independent callbacks, copied layouts, reuse and failure preservation)')
