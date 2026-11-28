-- The real canonical resolver must defer metadata, then retain all entry rules.
local report = print
local Weapon, Armor = {TYPE={}}, {TYPE={}}
for index,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'}) do Weapon.TYPE[name]=index end
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
    'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}) do Armor.TYPE[name]=index end
local records, variants, origins = {}, {}, {}
local function record(id, owner, kind, extra)
    local rec={id=id,type=kind,name=id,weight=10,value=100,baseArmor=15,
        reach=1,speed=1,chopMinDamage=1,chopMaxDamage=15,slashMinDamage=1,
        slashMaxDamage=12,thrustMinDamage=1,thrustMaxDamage=10,enchant=''}
    for k,v in pairs(extra or {}) do rec[k]=v end
    records[id]=rec
    records[id:lower()]=rec
    rec.owner=owner
    return rec
end
local function lookup(value, owner)
    local id=type(value)=='string' and value or value and (value.recordId or value.id)
    if not id then return nil end
    -- Generated RefIds are case-sensitive in OpenMW; normal IDs are not.
    local rec=records[id:match('^[Gg]enerated:') and id or id:lower()]
    return rec and rec.owner==owner and rec or nil
end
Weapon.record=function(value)return lookup(value,Weapon)end
Armor.record=function(value)return lookup(value,Armor)end
Weapon.objectIsInstance=function(v)return v and v.type==Weapon end
Armor.objectIsInstance=function(v)return v and v.type==Armor end
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    magic={enchantments={records={soul={effects={{id='soultrap'}}}}}}}
package.loaded['openmw.storage']={globalSection=function(name)
    return {getCopy=function(_,key)
        if name=='RequiemSmithingUpgradeCache' and key=='variants' then return variants end
        if name=='RequiemWeaponPoisonCache' and key=='origins' then return origins end
        return {}
    end}
end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}

local metadata={'equipment_database','equipment_catalog','equipment_static_classification',
    'equipment_set_manifest','equipment_physical_material','equipment_armor_balance',
    'equipment_armor_economy_balance','equipment_weapon_blade_balance',
    'equipment_weapon_profile_balance','equipment_weapon_economy_balance',
    'equipment_weapon_unique_balance','equipment_weapon_handling'}
local loads={}
for _,shortName in ipairs(metadata) do
    local name='scripts.Requiem.'..shortName
    package.loaded[name]=nil
    package.preload[name]=function()
        loads[shortName]=(loads[shortName] or 0)+1
        return assert(loadfile('scripts/Requiem/'..shortName..'.lua'))()
    end
end
local stats=require('scripts.Requiem.equipment_stats')
assert(next(loads)==nil,'importing the resolver must not initialize equipment metadata')
assert(stats.recordId(nil)=='' and stats.recordId('')=='')
assert(stats.materialDisplayName('IRON')=='Iron')
for _,value in ipairs({false,'',{}}) do
    assert(stats.getEntry(value)==nil)
    assert(stats.getWeaponStats(value)==nil and stats.getArmorStats(value)==nil)
    assert(stats.getArmorSkillOverride(value)==nil)
    assert(stats.materialState(value)=='unknown' and stats.smithingPolicy(value)=='unclassified')
    assert(not stats.isSupported(value) and not stats.isCraftable(value) and not stats.isUpgradeable(value))
    assert(stats.getLogicalWeight(value)==0 and stats.getRequiemValue(value)==0)
    stats.logUnknown(value,'empty')
end
assert(stats.getRequiemValue({value=17})==17,'non-equipment native value fallback changed')
assert(next(loads)==nil,'empty/invalid queries must not initialize equipment metadata')
local material,known=stats.materialKey(nil)
assert(material=='basic' and known==false)
assert(loads.equipment_database==1,'empty material fallback must use the canonical database')
for _,name in ipairs(metadata) do
    if name~='equipment_database' then assert(loads[name]==nil,'empty fallback loaded '..name) end
end
local database=require('scripts.Requiem.equipment_database')
local originalDefault=database.defaultMaterial
database.defaultMaterial='fixture-default'
assert(stats.materialKey('')=='fixture-default','default material must not be duplicated in the resolver')
database.defaultMaterial=originalDefault

local iron=record('iron longsword',Weapon,Weapon.TYPE.LongBladeOneHand)
local bow=record('steel longbow',Weapon,Weapon.TYPE.MarksmanBow)
local chitin=record('chitin cuirass',Armor,Armor.TYPE.Cuirass)
local artifact=record('katana_goldbrand_unique',Weapon,Weapon.TYPE.LongBladeOneHand)
-- Supply native subtypes for every exact reviewed price. The resolver remains
-- cold: constructing native fixture records does not import metadata layers.
local priceBalance=dofile('scripts/Requiem/balance_config.lua')
local armorNames={'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
    'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}
local pricePhysical=dofile('scripts/Requiem/equipment_physical_material.lua').items
local function supplyPriceRecord(id,kind,seen)
    seen=seen or {};assert(not seen[id], 'cyclic physical base fixture')
    seen[id]=true
    if not records[id] then record(id,Armor,kind) end
    local parent=pricePhysical[id] and pricePhysical[id].modelMatchBase
    if parent then supplyPriceRecord(parent,kind,seen) end
end
for _,group in pairs(priceBalance.enchantingMvp) do
    if type(group)=='table' then for _,profile in ipairs(group.profiles or {}) do
        if priceBalance.economy.armorValues[profile.recordId] and profile.sourceArmorType then
            supplyPriceRecord(profile.recordId,Armor.TYPE[armorNames[profile.sourceArmorType+1]])
        end
    end end
end
for _,profile in ipairs(priceBalance.channelItems.profiles) do
    if profile.sourceKind=='armor' then
        supplyPriceRecord(profile.recordId,Armor.TYPE[armorNames[profile.sourceArmorType+1]])
    end
end
record('tenpaceboots',Armor,Armor.TYPE.Boots)
record('tenpaceboots_x',Armor,Armor.TYPE.Boots)
supplyPriceRecord('ebony_shield_auriel',Armor.TYPE.Shield)
supplyPriceRecord('ebony_shield_auriel_x',Armor.TYPE.Shield)
local ironEntry=assert(stats.getEntry('IRON LONGSWORD'))
for _,name in ipairs(metadata) do assert(loads[name]==1,'metadata must initialize once: '..name) end
assert(ironEntry.material=='iron' and ironEntry.supported and ironEntry.craftable)
assert(stats.getEntry('iron longsword')==ironEntry,'resolved-entry cache identity changed')
assert(stats.getEntry('iron longsword_x').material==ironEntry.material,'_x alias lost its base')
local weapon=assert(stats.getWeaponStats(iron))
assert(weapon.material=='iron' and weapon.known and weapon.record==iron)
assert(weapon.weight==ironEntry.weight and stats.getLogicalWeight(iron)==ironEntry.weight)
assert(stats.getRequiemValue(iron)==ironEntry.requiemValue)
assert(stats.isSupported(iron) and stats.isCraftable(iron) and stats.isUpgradeable(iron))
assert(stats.getWeaponStats(bow).rangedClass=='heavy','steel bow classification changed')
local armor=assert(stats.getArmorStats(chitin))
local armorEntry=assert(stats.getEntry(chitin))
assert(armor.material=='chitin' and armor.armorSkillOverride=='lightarmor')
assert(armor.baseArmor==armorEntry.baseArmor and armor.weight==armorEntry.weight)
assert(stats.getArmorSkillOverride(chitin)=='lightarmor')
assert(stats.getRequiemValue(chitin)==armorEntry.requiemValue)
assert(stats.getEntry(artifact).artifact and stats.getWeaponStats(artifact).damage>0)

database.items.lazy_fixture_child={inherits='iron longsword',reach=9}
local child=assert(stats.getEntry('lazy_fixture_child'))
assert(child.reach==9 and child.material==ironEntry.material and child.weight==ironEntry.weight,
    'deferred initialization changed canonical inheritance/overlay order')
local generated=record('Generated:fixture',Weapon,Weapon.TYPE.LongBladeOneHand)
variants['generated:fixture']={originalRecordId='iron longsword',multiplier=1.25}
assert(stats.getWeaponStats(generated).record==generated)
assert(stats.getWeaponStats(generated).recordId=='iron longsword')
assert(stats.getLogicalWeight(generated)==ironEntry.weight)
local poisoned=record('Generated:poison-fixture',Weapon,Weapon.TYPE.LongBladeOneHand)
origins['generated:poison-fixture']='Generated:fixture'
assert(stats.getWeaponStats(poisoned).material=='iron','poison/temper canonical identity changed')

local bound=record('Generated:bound-fixture',Weapon,Weapon.TYPE.LongBladeOneHand,
    {name='SpellBoundLongswordName',enchant='soul'})
local boundStats=assert(stats.getWeaponStats(bound))
assert(boundStats.boundWeapon and boundStats.material=='bound' and boundStats.damageMaterial=='ebony')
local boundArmor=record('Generated:bound-armor-fixture',Armor,Armor.TYPE.Cuirass,
    {name='BoundArmorCuirassName',baseArmor=59,weight=2})
-- Use the actual authored weight so this is insensitive to balance tuning.
local conj=require('scripts.Requiem.balance_config').perks.conjuration
boundArmor.weight=conj.boundArmor.pieceWeights.cuirass
boundArmor.baseArmor=conj.boundArmor.baseArmorPerPiece
local boundArmorStats=assert(stats.getArmorStats(boundArmor))
assert(boundArmorStats.boundArmor and boundArmorStats.material=='bound')
assert(boundArmorStats.armorSkillOverride=='mediumarmor')
assert(stats.getLogicalWeight(boundArmor)==boundArmor.weight)
local unknown=record('unlisted fixture',Weapon,Weapon.TYPE.LongBladeOneHand,{weight=23,value=321})
local unknownStats=assert(stats.getWeaponStats(unknown))
assert(not unknownStats.known and unknownStats.material=='basic')
assert(stats.getLogicalWeight(unknown)==23 and stats.getRequiemValue(unknown)==321)
for _,name in ipairs(metadata) do assert(loads[name]==1,'metadata reinitialized after later queries: '..name) end
report('PASS equipment lazy metadata import, empty/default behavior and canonical resolver parity')
