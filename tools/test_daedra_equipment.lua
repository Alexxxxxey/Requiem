-- Real equipment metadata and real poison/temper provenance; no live engine.
local report=print
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local sections={RequiemSmithingUpgradeCache={entries={},variants={}},
    RequiemWeaponPoisonCache={origins={}},RequiemDaedraEquipmentOrigins={origins={}}}
package.loaded['openmw.storage']={globalSection=function(name)
    local data=assert(sections[name],name)
    return {get=function(_,key)return data[key]end,
        getCopy=function(_,key)
            assert(name~='RequiemDaedraEquipmentOrigins','curse identity must not copy its map per stat read')
            return copy(data[key])
        end}
end}
local Weapon,Armor={TYPE={}},{TYPE={}}
for n,k in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
    'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow',
    'MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do Weapon.TYPE[k]=n end
for n,k in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots','LGauntlet',
    'RGauntlet','Shield','LBracer','RBracer'})do Armor.TYPE[k]=n end
local records={}
local function id(value)return type(value)=='string' and value or value and (value.recordId or value.id)end
local function lookup(value,owner)
    local key=id(value);local r=key and records[key:lower()]
    return r and r.owner==owner and r or nil
end
for _,owner in ipairs({Weapon,Armor})do
    owner.record=function(value)return lookup(value,owner)end
    owner.objectIsInstance=function(value)return value and value.type==owner end
end
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor}
package.loaded['scripts.Requiem.bound_equipment']={weaponState=function()end,armorState=function()end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local identities=require('scripts.Requiem.daedra_equipment_rules')
assert(not package.loaded['scripts.Requiem.equipment_catalog'],'identity import must remain light')
local stats=require('scripts.Requiem.equipment_stats')
local cache=require('scripts.Requiem.smithing_upgrade_cache')
local defs=identities.definitions();assert(#defs==10)
local function record(recordId,owner,kind)
    local rec={id=recordId,name='Daedric item',owner=owner,type=kind,value=100,weight=10,
        reach=1,speed=1,health=100,baseArmor=80,chopMaxDamage=30,slashMaxDamage=20,thrustMaxDamage=10}
    records[recordId:lower()]=rec;return rec
end
local function object(recordId,owner)return {id='object:'..recordId,recordId=recordId,type=owner}end
local function sameMetadata(source,value,kind)
    assert(stats.recordId(value)==source.id,'ordinary catalog identity lost')
    assert(stats.materialKey(value)=='daedric','Daedric material lost')
    assert(stats.getEntry(value)==stats.getEntry(source),'different canonical entry')
    assert(stats.getRequiemValue(value)==stats.getRequiemValue(source),'objective price changed')
    assert(stats.getLogicalWeight(value)==stats.getLogicalWeight(source),'logical weight changed')
    assert(stats.isUpgradeable(value)==stats.isUpgradeable(source),'tempering policy changed')
    local getter=kind=='weapon' and stats.getWeaponStats or stats.getArmorStats
    local expected,actual=getter(source),getter(value)
    for _,key in ipairs({'recordId','material','damageMaterial','damage','minRatio','speedProfile',
        'bladeProfile','combatProfile','rangedClass','weight','reach','known','baseArmor','nativeBaseArmor',
        'armorSkillOverride','requiemValue'})do assert(actual[key]==expected[key],'metadata mismatch: '..key)end
end
for n,row in ipairs(defs)do
    local owner=row.kind=='weapon' and Weapon or Armor
    local kind=owner==Weapon and Weapon.TYPE.LongBladeOneHand or Armor.TYPE.Shield
    local base=record(row.sourceId,owner,kind)
    record(row.cursedId,owner,kind)
    assert(identities.cursedId(row.sourceId:upper())==row.cursedId)
    for _,value in ipairs({row.cursedId:upper(),records[row.cursedId],object(row.cursedId,owner)})do
        local info=assert(identities.sourceInfo(value))
        assert(info.cursed and info.cursedId==row.cursedId and info.kind==row.kind)
        assert(identities.originalId(value)==row.sourceId and identities.isCursed(value))
        sameMetadata(base,value,row.kind)
    end
    assert(cache.originalRecordId(row.cursedId)==row.cursedId,'native base must stay cursed for tempering')
    assert(not identities.isCursed(base),'ordinary same-name/model gear became cursed')
    -- Enchant before temper; poison after both. Registered base remains cursed.
    local enchanted='Generated:ench'..n
    local tempered='Generated:temper'..n
    local poisoned='Generated:poison'..n
    for _,key in ipairs({enchanted,tempered,poisoned})do record(key,owner,kind)end
    sections.RequiemDaedraEquipmentOrigins.origins[enchanted:lower()]=row.cursedId
    sections.RequiemSmithingUpgradeCache.variants[tempered:lower()]={originalRecordId=enchanted,multiplier=1.25}
    sections.RequiemWeaponPoisonCache.origins[poisoned:lower()]=tempered
    for _,key in ipairs({enchanted,tempered,poisoned})do
        assert(identities.originalId(key)==row.sourceId,'transformation laundered curse')
        sameMetadata(base,object(key,owner),row.kind)
    end
    assert(cache.multiplier(object(poisoned,owner))==1.25,'poison removed temper multiplier')
    -- Temper first, then enchant. Readers must follow both orderings.
    local second='Generated:ench-temper'..n;record(second,owner,kind)
    sections.RequiemDaedraEquipmentOrigins.origins[second:lower()]=tempered
    assert(identities.isCursed(second) and identities.originalId(second)==row.sourceId)
    sameMetadata(base,second,row.kind)
end
defs[1].sourceId='foreign'
assert(identities.definitions()[1].sourceId=='daedric longsword','caller mutated shared identities')
for _,value in ipairs({false,'','rq_cursed_daedric_fake','daedric longsword','Generated:unknown'})do
    assert(not identities.isCursed(value),'unregistered identity accepted')
end
assert(not identities.isCursed(nil) and not identities.isCursed({}))
sections.RequiemDaedraEquipmentOrigins.origins['generated:cycle-a']='Generated:cycle-b'
sections.RequiemDaedraEquipmentOrigins.origins['generated:cycle-b']='Generated:cycle-a'
assert(not identities.isCursed('Generated:cycle-a'),'origin cycle did not terminate')
local state=copy(sections.RequiemDaedraEquipmentOrigins.origins)
sections.RequiemDaedraEquipmentOrigins.origins={}
assert(not identities.isCursed('Generated:ench1'),'stale origin retained after cache clear')
sections.RequiemDaedraEquipmentOrigins.origins=state
package.loaded['scripts.Requiem.daedra_equipment_rules']=nil
identities=require('scripts.Requiem.daedra_equipment_rules')
assert(identities.isCursed('Generated:ench1'),'current-save origins lost across context reload')
report('PASS: all ten cursed native identities retain ordinary stats/material/weight/value/shield policy through poison, temper and enchant chains; exact identity, lazy immutable origins, cycle and current-load checks')
