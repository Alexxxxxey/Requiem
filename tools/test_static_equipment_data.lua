-- Real data builders/resolvers with per-script caches and container interfaces.
-- Work is bounded by the static layers and representative live lookups;
-- this does not claim native memory/FPS or active equipment gameplay validation.
local prefix='scripts.Requiem.'
local layers={'equipment_database','equipment_catalog','equipment_static_classification',
    'equipment_set_manifest','equipment_physical_material','equipment_armor_balance',
    'equipment_armor_economy_balance','equipment_weapon_blade_balance','equipment_weapon_profile_balance',
    'equipment_weapon_economy_balance','equipment_weapon_unique_balance','equipment_weapon_handling',
    'reqtificator_generated'}
local Weapon,Armor={TYPE={}},{TYPE={}}
for index,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'}) do Weapon.TYPE[name]=index end
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
    'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}) do Armor.TYPE[name]=index end
local records,variants,origins={},{},{}
local function record(id,owner,kind,extra)
    local value={id=id,type=kind,name=id,weight=10,value=100,baseArmor=15,
        reach=1,speed=1,chopMinDamage=1,chopMaxDamage=15,slashMinDamage=1,
        slashMaxDamage=12,thrustMinDamage=1,thrustMaxDamage=10,enchant='',owner=owner}
    for key,field in pairs(extra or {}) do value[key]=field end
    records[id],records[id:lower()]=value,value
    return value
end
local function lookup(value,owner)
    local id=type(value)=='string' and value or value and (value.recordId or value.id)
    if not id then return end
    local value=records[id:match('^[Gg]enerated:') and id or id:lower()]
    return value and value.owner==owner and value or nil
end
Weapon.record=function(value) return lookup(value,Weapon) end
Armor.record=function(value) return lookup(value,Armor) end
Weapon.objectIsInstance=function(value) return value and value.type==Weapon end
Armor.objectIsInstance=function(value) return value and value.type==Armor end
local native={
    ['openmw.types']={Weapon=Weapon,Armor=Armor},
    ['openmw.core']={l10n=function() return function(key) return key end end,
        magic={enchantments={records={soul={effects={{id='soultrap'}}}}}}},
    ['openmw.storage']={globalSection=function(name)
        return {getCopy=function(_,key)
            if name=='RequiemSmithingUpgradeCache' and key=='variants' then return variants end
            if name=='RequiemWeaponPoisonCache' and key=='origins' then return origins end
            return {}
        end}
    end},
    ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
}
local function readonly(value)
    local proxy=newproxy(true)
    getmetatable(proxy).__index=value
    getmetatable(proxy).__newindex=function() error('read-only interface') end
    return proxy
end
local function container(kind) return {kind=kind,interfaces={}} end
local function sandbox(owner,interfacesAvailable)
    local loaded,loading,counts={},{},{}
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.print=function() error('static provider must not emit diagnostics') end
    env.require=function(name)
        if loaded[name]~=nil then return loaded[name] end
        assert(not loading[name],'recursive initialization: '..name)
        if name=='openmw.interfaces' then
            if interfacesAvailable==false then error('interfaces unavailable in LOAD') end
            return readonly(owner.interfaces)
        end
        if native[name] then return native[name] end
        assert(not name:match('^openmw%.'),'unexpected native dependency '..name)
        loading[name]=true;counts[name]=(counts[name] or 0)+1
        local chunk=assert(loadfile(name:gsub('%.','/')..'.lua'))
        setfenv(chunk,env)
        local value=chunk(name)
        loaded[name]=value;loading[name]=nil
        return value
    end
    return {require=env.require,loaded=loaded,counts=counts}
end
local function rawCount(value)
    local n=0;for _ in next,value do n=n+1 end;return n
end
local function equal(a,b,seen)
    if a==b then return end
    assert(type(a)==type(b),'equipment value type changed')
    if type(a)~='table' then error('equipment scalar changed: '..tostring(a)..' / '..tostring(b)) end
    seen=seen or {}
    if seen[a] then assert(seen[a]==b,'equipment alias changed');return end
    seen[a]=b
    assert(getmetatable(a)==getmetatable(b) and rawCount(a)==rawCount(b),'equipment table shape changed')
    for key,value in next,a do equal(value,rawget(b,key),seen) end
end
local function copy(value,seen)
    if type(value)~='table' then return value end
    seen=seen or {};if seen[value] then return seen[value] end
    local out={};seen[value]=out
    for key,field in next,value do out[key]=copy(field,seen) end
    return out
end
local function cold(scope,except)
    for _,name in ipairs(layers) do
        if name~=except then assert(scope.loaded[prefix..name]==nil,'unexpected metadata import: '..name) end
    end
end
local function publish(owner)
    local scope=sandbox(owner)
    local provider=scope.require(prefix..(owner.kind=='GLOBAL' and 'static_data_global' or 'static_data'))
    assert(provider.interfaceName=='RequiemStaticData' and provider.interface.version==1
        and not provider.engineHandlers and not provider.eventHandlers)
    owner.interfaces.RequiemStaticData=readonly(provider.interface)
    cold(scope)
    return scope,provider.interface
end
local function outputs(stats,value)
    local material,known=stats.materialKey(value)
    return {recordId=stats.recordId(value),entry=stats.getEntry(value),material=material,materialKnown=known,
        materialState=stats.materialState(value),smithingPolicy=stats.smithingPolicy(value),
        armorSkill=stats.getArmorSkillOverride(value),logicalWeight=stats.getLogicalWeight(value),
        value=stats.getRequiemValue(value),weapon=stats.getWeaponStats(value),armor=stats.getArmorStats(value),
        supported=stats.isSupported(value),craftable=stats.isCraftable(value),upgradeable=stats.isUpgradeable(value)}
end

record('iron longsword',Weapon,Weapon.TYPE.LongBladeOneHand)
record('steel spear',Weapon,Weapon.TYPE.SpearTwoWide)
record('steel longbow',Weapon,Weapon.TYPE.MarksmanBow)
record('chitin cuirass',Armor,Armor.TYPE.Cuirass)
record('katana_goldbrand_unique',Weapon,Weapon.TYPE.LongBladeOneHand)
record('Generated:tempered',Weapon,Weapon.TYPE.LongBladeOneHand)
variants['generated:tempered']={originalRecordId='iron longsword',multiplier=1.25}
record('Generated:poison',Weapon,Weapon.TYPE.LongBladeOneHand)
origins['generated:poison']='Generated:tempered'
record('Generated:bound',Weapon,Weapon.TYPE.LongBladeOneHand,{name='SpellBoundLongswordName',enchant='soul'})
record('unlisted fixture',Weapon,Weapon.TYPE.LongBladeOneHand,{weight=23,value=321})

-- Exact price overrides require the same native subtype inventory that exists
-- in game. This fixture's enums start at1; authored native types start at0.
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

-- Existing layer builders must not mutate already constructed inputs when the
-- same static graph is later shared by independent resolver instances.
local construction=sandbox(container('LOAD'),false)
for _,name in ipairs(layers) do
    local before={}
    for _,existing in ipairs(layers) do
        local value=construction.loaded[prefix..existing]
        if value then before[existing]=copy(value) end
    end
    construction.require(prefix..name)
    for existing,value in pairs(before) do equal(value,construction.loaded[prefix..existing]) end
end

local actor=container('PLAYER')
local owner,api=publish(actor)
local first,second=sandbox(actor),sandbox(actor)
local stats=first.require(prefix..'equipment_stats')
local stats2=second.require(prefix..'equipment_stats')
assert(stats~=stats2,'resolver module state crossed script caches')
cold(owner);cold(first);cold(second)
for _,value in ipairs({false,'',{}}) do
    assert(stats.getEntry(value)==nil and stats.getWeaponStats(value)==nil and stats.getArmorStats(value)==nil)
end
assert(stats.recordId(nil)=='' and stats.materialState(nil)=='unknown' and stats.getLogicalWeight(nil)==0)
cold(owner)
local material,known=stats.materialKey(nil)
assert(material=='basic' and known==false)
local database=api.getEquipmentDatabase()
assert(owner.loaded[prefix..'equipment_database']==database)
cold(owner,'equipment_database')
local default=database.defaultMaterial
database.defaultMaterial='fixture-default'
assert(stats2.materialKey('')=='fixture-default' and stats.materialKey('')=='fixture-default',
    'empty default must come from the same canonical DB, not a copied constant')
database.defaultMaterial=default
cold(owner,'equipment_database')

local entry=assert(stats.getEntry('IRON LONGSWORD'))
local metadata=api.getEquipmentMetadata()
assert(rawCount(metadata)==13 and metadata.database==database and api.getEquipmentMetadata()==metadata)
for _,name in ipairs(layers) do assert(owner.counts[prefix..name]==1,'layer not loaded exactly once: '..name) end
cold(first);cold(second)
local before=copy(metadata)
local entry2=assert(stats2.getEntry('iron longsword'))
assert(stats.getEntry('iron longsword')==entry and entry~=entry2,
    'per-resolver cache identity must remain private')
local oldWeight=entry.weight
entry.weight=oldWeight+100
assert(entry2.weight==oldWeight,'mutable resolved cache leaked to another script')
entry.weight=oldWeight
assert(entry.nativeDamage==entry2.nativeDamage,'canonical static snapshot was copied per consumer')

local standalone=sandbox(container('LOAD'),false)
local canonical=standalone.require(prefix..'equipment_stats')
for _,id in ipairs({'iron longsword','steel longbow','chitin cuirass','katana_goldbrand_unique',
    'Generated:tempered','Generated:poison','Generated:bound','unlisted fixture'}) do
    local rec=records[id]
    local object={id='instance:'..id,recordId=id,type=rec.owner}
    local nativeRecord=readonly(rec)
    for _,value in ipairs({id,rec,object,nativeRecord}) do
        equal(outputs(stats,value),outputs(canonical,value))
    end
    equal(stats.getEntry(id..'_x'),canonical.getEntry(id..'_x'))
end
assert(standalone.loaded[prefix..'equipment_catalog'],'LOAD must retain canonical construction')

for _,kind in ipairs({'NPC','GLOBAL'}) do
    local other=container(kind)
    local otherOwner,otherApi=publish(other)
    local a,b=sandbox(other),sandbox(other)
    local aStats,bStats=a.require(prefix..'equipment_stats'),b.require(prefix..'equipment_stats')
    cold(otherOwner)
    equal(outputs(canonical,'iron longsword'),outputs(aStats,'iron longsword'))
    local aEntry,bEntry=aStats.getEntry('iron longsword'),bStats.getEntry('iron longsword')
    assert(aEntry~=bEntry and aEntry.nativeDamage==bEntry.nativeDamage)
    assert(aEntry.nativeDamage~=entry.nativeDamage and otherApi.getEquipmentMetadata()~=metadata,
        'metadata crossed actor/GLOBAL container boundaries')
    for _,name in ipairs(layers) do assert(otherOwner.counts[prefix..name]==1) end
    cold(a);cold(b)
end

-- Contact events cross actor containers by value. Exercise the same resolver
-- and directional consumer that the victim's synchronous Combat callback uses.
local function testMeleeContactMetadata()
    local function victim()
        local creature=container('CREATURE')
        local provider=publish(creature)
        local scope=sandbox(creature)
        return scope.require(prefix..'equipment_stats'),scope.require(prefix..'directional_melee'),provider,scope
    end
    local function contactResult(resolver,directional,rec)
        local material,explicit=resolver.materialKey(rec)
        local multipliers,profile=directional.multipliers(rec)
        return {weapon=resolver.getWeaponStats(rec),entry=resolver.getEntry(rec),
            material=material,explicit=explicit,multipliers=multipliers,profile=profile}
    end
    local function assertCanonicalImport(provider)
        for _,name in ipairs(layers) do
            assert(provider.counts[prefix..name]==1,'expected canonical fallback for '..name)
        end
    end
    local sword,spear=records['iron longsword'],records['steel spear']
    local directional=first.require(prefix..'directional_melee')
    local receipts,expected={},{}
    for _,rec in ipairs({sword,spear}) do
        local weapon=stats.getWeaponStats(rec)
        local snapshot=assert(stats.meleeContactSnapshot(weapon,rec.id))
        assert(snapshot.recordId==rec.id)
        equal(snapshot.entry,weapon.entry)
        receipts[rec.id]=copy(snapshot)
        expected[rec.id]=contactResult(stats,directional,rec)
    end

    local target,directions,provider,consumer=victim()
    for _,rec in ipairs({sword,spear}) do
        local ok,result=target.tryMeleeContact(rec,receipts[rec.id],contactResult,target,directions,rec)
        assert(ok,result)
        equal(expected[rec.id],result)
        cold(provider)
        cold(consumer)
    end
    -- An ordinary lookup after a completed contact must use the victim's own cache.
    equal(expected[sword.id],contactResult(target,directions,sword))
    assertCanonicalImport(provider)

    target,directions,provider,consumer=victim()
    local ok,message=target.tryMeleeContact(sword,receipts[sword.id],function()
        local nestedOk,nestedResult=target.tryMeleeContact(spear,receipts[spear.id],
            contactResult,target,directions,spear)
        assert(nestedOk,nestedResult)
        equal(expected[spear.id],nestedResult)
        equal(expected[sword.id],contactResult(target,directions,sword))
        cold(provider)
        cold(consumer)
        local nestedMessage
        nestedOk,nestedMessage=target.tryMeleeContact(spear,receipts[spear.id],function()
            equal(expected[spear.id],contactResult(target,directions,spear))
            error('inner contact failed',0)
        end)
        assert(not nestedOk and nestedMessage=='inner contact failed',nestedMessage)
        equal(expected[sword.id],contactResult(target,directions,sword))
        error('outer contact failed',0)
    end)
    assert(not ok and message=='outer contact failed',message)
    cold(provider)
    cold(consumer)
    equal(expected[sword.id],contactResult(target,directions,sword))
    assertCanonicalImport(provider)

    assert(stats.meleeContactSnapshot(stats.getWeaponStats(sword),spear.id)==nil)
    target,directions,provider=victim()
    ok,message=target.tryMeleeContact(spear,receipts[sword.id],function()
        -- Query the ID named by the receipt, so an incorrectly accepted
        -- mismatched receipt cannot hide behind an ordinary spear lookup.
        equal(expected[sword.id],contactResult(target,directions,sword))
    end)
    assert(ok,message)
    assertCanonicalImport(provider)

    for _,id in ipairs({'Generated:tempered','Generated:poison','Generated:bound',
        'katana_goldbrand_unique','unlisted fixture'}) do
        local rec=records[id]
        assert(stats.meleeContactSnapshot(stats.getWeaponStats(rec),id)==nil,
            'runtime, artifact or unknown equipment produced a contact snapshot: '..id)
    end
    local enchanted=record('steel longsword',Weapon,Weapon.TYPE.LongBladeOneHand,{enchant='fixture enchant'})
    local enchantedStats=stats.getWeaponStats(enchanted)
    assert(enchantedStats.entry.craftable and enchantedStats.entry.supported)
    assert(stats.meleeContactSnapshot(enchantedStats,enchanted.id)==nil,
        'an enchanted native record produced a contact snapshot')
end
testMeleeContactMetadata()

-- Current-version reinitialization constructs a fresh owner, with lazy metadata
-- and independent resolver caches. No saved metadata or gameplay state is used.
actor.interfaces={}
local newOwner,newApi=publish(actor)
local newStats=sandbox(actor).require(prefix..'equipment_stats')
cold(newOwner)
equal(outputs(canonical,'iron longsword'),outputs(newStats,'iron longsword'))
assert(newApi.getEquipmentMetadata()~=metadata and newStats.getEntry('iron longsword')~=entry)
equal(before,metadata)
for _,name in ipairs(layers) do assert(owner.counts[prefix..name]==1) end
print('PASS: static layer construction and isolation, contact metadata and directional parity, fallback and nested callback cleanup, generated/poison/Bound parity and current reinitialization')
