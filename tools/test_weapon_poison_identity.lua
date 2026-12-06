-- Real metadata consumers with native record/storage interfaces modeled.
-- Isolating a held weapon must not turn its canonical stats into Basic fallback.
local report = print
local sections = {
    RequiemWeaponPoisonCache = {origins = {}, items = {}, coats = {}},
    RequiemSmithingUpgradeCache = {entries = {}, variants = {}},
    RequiemEnchantingOrigins = {origins = {}},
    RequiemBoundWeaponRecords = {},
}
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
end
local projectionReads, fullCopies = 0, 0
package.loaded['openmw.storage'] = {globalSection = function(name)
    local data = assert(sections[name], name)
    return {get=function(_,key)projectionReads=projectionReads+1;return data[key]end,
        getCopy=function(_,key)fullCopies=fullCopies+1;return copy(data[key])end,
        set=function(_,key,value)data[key]=copy(value)end}
end}
local Weapon, Armor = {TYPE = {}}, {TYPE = {}}
for index, name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'}) do
    Weapon.TYPE[name] = index
end
setmetatable(Weapon.TYPE, {__index = function(_, name) error('Key not found: '..name) end})
for index, name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron',
    'Greaves','Boots','LGauntlet','RGauntlet','Shield','LBracer','RBracer'}) do
    Armor.TYPE[name]=index
end
setmetatable(Armor.TYPE, {__index = function(_, name) error('Key not found: '..name) end})
local records = {}
Weapon.records = records
Weapon.objectIsInstance = function(value) return value and value.type == Weapon end
Armor.objectIsInstance = function() return false end
Weapon.record = function(value)
    if type(value) == 'string' then return records[value:lower()] end
    if value and value.recordId then return records[value.recordId:lower()] end
    return value and value.id and records[value.id:lower()] or nil
end
Armor.record = function() return nil end
-- This weapon-only fixture has no native armor records for the armor price ledger.
package.loaded['scripts.Requiem.equipment_armor_economy_balance']={items={}}
package.loaded['openmw.types'] = {Weapon = Weapon, Armor = Armor}
local boundName = 'Bound Longsword'
package.loaded['openmw.core'] = {
    l10n = function() return function(key)
        return key == 'SpellBoundLongswordName' and boundName or key
    end end,
    magic = {enchantments = {records = {
        soul_enchantment = {effects = {{id='soultrap', magnitudeMin=5, magnitudeMax=5}}},
    }}},
}
package.loaded['scripts.Requiem.debug_log'] = {print=function()end, enabled=function()return false end}
local function record(id, kind, extra)
    local value = {id=id, type=kind, name=id, model='weapons/model.nif',
        icon='weapons/icon.dds', weight=10, value=100, health=400, speed=1.25,
        reach=1.0, enchant='soul_enchantment', enchantCapacity=20,
        chopMinDamage=4, chopMaxDamage=12, slashMinDamage=4, slashMaxDamage=12,
        thrustMinDamage=4, thrustMaxDamage=12, isMagical=true, isSilver=false}
    for key, entry in pairs(extra or {}) do value[key] = entry end
    records[id:lower()] = value
    return value
end
local function item(id, recordId) return {id=id, recordId=recordId, type=Weapon} end
local W = Weapon.TYPE
local glass = record('glass longsword', W.LongBladeOneHand)
local daedric = record('daedric katana', W.LongBladeOneHand)
local iron = record('iron shortsword', W.ShortBladeOneHand)
local halberd = record('iron halberd', W.SpearTwoWide)
local scriptWeapon = record('scripted_weapon', W.LongBladeOneHand, {mwscript='quest_weapon_script'})
local artifact = record('katana_goldbrand_unique', W.LongBladeOneHand, {mwscript='artifact_script'})
local bound = record('Generated:bound', W.LongBladeOneHand, {name=boundName})
local function isolated(id, source)
    local cloned = copy(source)
    cloned.id=id
    records[id:lower()]=cloned
    sections.RequiemWeaponPoisonCache.origins[id:lower()]=source.id
    return item('instance:'..id, id), cloned
end
local poisonedGlass, glassRecord = isolated('Generated:glass', glass)
local poisonedDaedric, daedricRecord = isolated('Generated:daedric', daedric)
local poisonedHalberd, halberdRecord = isolated('Generated:halberd', halberd)
local tempered = record('Generated:tempered', W.LongBladeOneHand, {name='glass longsword [Q]'})
sections.RequiemSmithingUpgradeCache.variants['generated:tempered'] = {
    originalRecordId=glass.id, tier=3, multiplier=1.25, qualityNameKey='QualityName',
    qualityShortNameKey='QualityShort', displayVersion=3, resultValue=150,
}
local poisonedTempered, temperedRecord = isolated('Generated:poison-tempered', tempered)
local upgrade = require('scripts.Requiem.smithing_upgrade_cache')
local stats = require('scripts.Requiem.equipment_stats')
local archetypes = require('scripts.Requiem.weapon_archetypes')
local directional = require('scripts.Requiem.directional_melee')
local poison = require('scripts.Requiem.weapon_poison_cache')
local ordinary = item('instance:ordinary', iron.id)
stats.getWeaponStats(ordinary) -- one-time static metadata load
projectionReads, fullCopies = 0, 0
assert(stats.getWeaponStats(ordinary).recordId == iron.id)
assert(projectionReads == 3 and fullCopies == 0,
    'one weapon lookup must resolve instance, coating origin and variant exactly once')
-- In-place artifact improvements take priority over the record variant. A
-- revised ledger is visible on the next query and public entry rows are private.
local entries = sections.RequiemSmithingUpgradeCache.entries
entries[poisonedTempered.id] = {originalRecordId=iron.id, multiplier=1.5}
local protected = assert(upgrade.entry(poisonedTempered))
protected.multiplier = 9
assert(upgrade.multiplier(poisonedTempered) == 1.5)
assert(stats.getWeaponStats(poisonedTempered).recordId == iron.id)
entries[poisonedTempered.id] = nil
assert(upgrade.multiplier(poisonedTempered) == 1.25)
assert(stats.getWeaponStats(poisonedTempered).recordId == glass.id and fullCopies == 0)
local function sameMetadata(base, isolatedItem, isolatedRecord)
    local expected = assert(stats.getWeaponStats(base))
    for _, value in ipairs({isolatedItem, isolatedRecord, isolatedRecord.id}) do
        local observed = assert(stats.getWeaponStats(value))
        assert(observed.recordId==expected.recordId, 'canonical identity drift')
        for _, field in ipairs({'material','damageMaterial','damage','minRatio','speedProfile',
            'rangedClass','bladeProfile','combatProfile','weight','reach','known'}) do
            assert(observed[field]==expected[field], 'metadata changed: '..field)
        end
        assert(stats.getRequiemValue(value)==stats.getRequiemValue(base), 'objective value drift')
        assert(stats.isUpgradeable(value)==stats.isUpgradeable(base), 'tempering policy drift')
        assert(directional.profileKey(Weapon.record(value))==directional.profileKey(base), 'directional profile drift')
    end
end
local daedricArrow=record('daedric arrow',W.Arrow)
local carrier,carrierRecord=isolated('Generated:shot-arrow',daedricArrow)
sameMetadata(daedricArrow,carrier,carrierRecord)
assert(stats.materialKey(carrier)=='daedric','shot carrier changed arrow damage/AP material')
sameMetadata(glass, poisonedGlass, glassRecord)
sameMetadata(daedric, poisonedDaedric, daedricRecord)
sameMetadata(halberd, poisonedHalberd, halberdRecord)
assert(stats.materialKey(poisonedGlass)=='glass' and stats.materialKey(poisonedDaedric)=='daedric')
assert(stats.materialKey(iron)=='iron')
assert(directional.profileKey(daedricRecord)=='katana1H')
for _, value in ipairs({poisonedHalberd, halberdRecord, halberdRecord.id}) do
    assert(archetypes.isHalberd(value), 'isolated halberd was classified as a spear')
end
assert(not archetypes.isHalberd(poisonedGlass))
sameMetadata(glass, poisonedTempered, temperedRecord)
for _, value in ipairs({poisonedTempered, temperedRecord, temperedRecord.id}) do
    assert(upgrade.originalRecordId(value)==glass.id)
    assert(upgrade.multiplier(value)==1.25, 'poison removed tempering multiplier')
    local entry = assert(upgrade.entry(value))
    assert(entry.tier==3 and entry.qualityNameKey=='QualityName' and entry.qualityShortNameKey=='QualityShort')
end
assert(Weapon.record(poisonedTempered).name==tempered.name, 'tempered display name changed')
-- Metadata aliases outlive the charge row, including after a current save reload.
sections.RequiemWeaponPoisonCache.items={}
sections.RequiemWeaponPoisonCache.coats={}
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
poison=require('scripts.Requiem.weapon_poison_cache')
assert(not poison.entry(poisonedTempered))
assert(poison.sourceRecordId(temperedRecord.id)==tempered.id)
assert(stats.materialKey(poisonedTempered)=='glass' and upgrade.multiplier(poisonedTempered)==1.25)
-- Original script/artifact/Bound identities are not aliases and keep their semantics.
for _, native in ipairs({scriptWeapon, artifact, bound}) do
    local object=item('instance:'..native.id, native.id)
    assert(poison.sourceRecordId(object)==nil)
    assert(upgrade.originalRecordId(object)==native.id)
    assert(Weapon.record(object)==native)
end
assert(stats.getEntry(artifact).artifact==true)
local boundStats=assert(stats.getWeaponStats(bound))
assert(boundStats.boundWeapon and boundStats.material=='bound' and boundStats.damageMaterial=='ebony')
report('PASS poison weapon identity: canonical glass/daedric/halberd stats, temper multiplier/quality, spent/load aliases and unchanged script/artifact/Bound identities')
