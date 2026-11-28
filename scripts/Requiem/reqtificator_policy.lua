-- Offline policy bridge for the standalone Reqtificator. This module writes no
-- records and does not load in an attached OpenMW script. Its native-record
-- adapter lets the existing equipment resolver calculate exactly the same
-- authored metadata as gameplay, without copying balance formulas into Go.
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.reqtificator,'Missing Reqtificator policy')
local M={schemaVersion=1}
local function lower(value)return string.lower(tostring(value or ''))end
local function copy(row)
    local out={};for key,value in pairs(row or {})do out[key]=value end;return out
end
local function sortedKeys(rows)
    local keys={};for key in pairs(rows or {})do keys[#keys+1]=key end
    table.sort(keys);return keys
end
local function number(value)return type(value)=='number' and value or nil end
local official={['morrowind.esm']=true,['tribunal.esm']=true,['bloodmoon.esm']=true}

-- TES3's serialized enums are a file-format contract, not configurable tuning.
-- All runtime owners still use named enum members through this read-only API.
local weaponTypes={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,
    AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local armorTypes={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
local clothingTypes={Pants=0,Shoes=1,Shirt=2,Belt=3,Robe=4,RGlove=5,LGlove=6,
    Skirt=7,Ring=8,Amulet=9}

local function profiles()
    local out={}
    local function enroll(profile,kind,reason,clear)
        if not profile then return end
        local id=lower(profile.recordId)
        assert(id~='' and id==profile.recordId,'Invalid reviewed item identity')
        local row={kind=kind,sourceType=profile.sourceWeaponType or profile.sourceArmorType
            or profile.sourceClothingType or profile.sourceType,
            enchantment=clear and {clear=true} or {id=assert(profile.enchantmentId,id)},
            enchantmentPolicy=reason,sourceEnchantmentId=profile.sourceEnchantmentId,
            displayNames=profile.nativeDisplayNames}
        local old=out[id]
        if old then
            -- Reviewed uniques supersede their earlier contact transport,
            -- exactly as the production native builder already does.
            local reviewedSupersedes=reason=='reviewedUniqueMelee'
                and old.enchantmentPolicy=='remainingMeleeOnStrike'
                and old.sourceEnchantmentId==row.sourceEnchantmentId
            assert(old.kind==kind and (reviewedSupersedes
                or old.enchantment.id==row.enchantment.id
                and old.enchantment.clear==row.enchantment.clear),
                'Conflicting reviewed enchantment policy: '..id)
            if not row.sourceType then row.sourceType=old.sourceType end
            if not row.displayNames then row.displayNames=old.displayNames end
        end
        if number(profile.weight) then row.nativeWeight=profile.weight end
        out[id]=row
    end
    local staff=balance.staffTest or {}
    for _,p in ipairs(staff.roster or {})do enroll(p,'weapon','staff')end
    for _,key in ipairs({'fleshChannel','luckyBreak','chrysamere','waterSpear',
        'magnus','hasedoki','scourge','bitterMercy','demonLongbow','devilLongbow',
        'fiendLongbow','shadowBow'})do
        enroll(staff[key],'weapon','active-weapon')
    end
    for _,p in ipairs(staff.boundWeaponItems or {})do enroll(p,'weapon','bound-weapon-item')end
    local enchant=balance.enchantingMvp or {}
    for _,family in ipairs({'bowOnStrike','weaponOnStrike'})do
        for _,p in pairs(enchant[family] or {})do
            if type(p)=='table' and p.recordId then enroll(p,'weapon',family)end
        end
    end
    for _,family in ipairs({'elementalMelee','standardMelee','constantMelee',
        'remainingMeleeOnStrike','reviewedUniqueMelee','projectileEnchantments'})do
        for _,p in ipairs((enchant[family] or {}).profiles or {})do enroll(p,'weapon',family)end
    end
    for _,family in ipairs({'sanguineArtifacts','glovePassives','shoePassives',
        'beltPassives','robePassives','amuletPassives','ringPassives'})do
        for _,p in ipairs((enchant[family] or {}).profiles or {})do enroll(p,'clothing',family)end
    end
    for _,family in ipairs({'shieldPassives','bootPassives','greavesPassives',
        'gauntletPassives','helmetPassives','cuirassPassives'})do
        for _,p in ipairs((enchant[family] or {}).profiles or {})do enroll(p,'armor',family)end
    end
    for _,p in ipairs(enchant.unenchantedApparel and enchant.unenchantedApparel.profiles or {})do
        enroll(p,'clothing','reviewed-clear',true)
    end
    for _,p in ipairs(enchant.unenchantedArmor and enchant.unenchantedArmor.profiles or {})do
        enroll(p,'armor','reviewed-clear',true)
    end
    for _,p in ipairs((balance.channelItems or {}).profiles or {})do
        enroll(p,p.sourceKind=='armor' and 'armor' or 'clothing','active-apparel')
    end
    for id,p in pairs(cfg.ownedNativeEnchantments or {})do
        local row=copy(p);row.recordId=id;row.sourceType=p.nativeType
        enroll(row,p.kind,'owned-existing-enchantment')
    end
    -- An intrinsic artifact power can need a native hover carrier even when
    -- its canonical source has no ENAM. The carrier grants no gameplay effect.
    for _,profile in ipairs((balance.itemWorldSummary or{}).intrinsicItems or{})do
        local row=copy(profile);row.sourceType=profile.nativeType
        enroll(row,assert(profile.kind),'display-only-property')
    end
    local sanguine=((balance.combat or {}).rangedHandling or {}).sanguineBow
    if sanguine then
        enroll(sanguine,'weapon','sanguine-bow')
        out[lower(sanguine.recordId)].visualTemplateId=sanguine.templateId
    end
    return out
end

-- This adapter is intentionally offline-only and current-run-only. No record,
-- storage ledger or gameplay state can be created or changed through it.
local adapterModules={'openmw.types','openmw.core','openmw.storage','openmw.interfaces'}
local ownerModules={'scripts.Requiem.equipment_stats','scripts.Requiem.debug_log',
    'scripts.Requiem.smithing_upgrade_cache','scripts.Requiem.weapon_poison_cache',
    'scripts.Requiem.bound_equipment','scripts.Requiem.equipment_weapon_economy_balance',
    'scripts.Requiem.equipment_weapon_unique_balance','scripts.Requiem.equipment_armor_economy_balance',
    'scripts.Requiem.equipment_enchantment_capacity'}
local function withRecords(records,callback)
    local saved={}
    local previousPrint,previousDebug=print,requiemDebugEnabled
    local function save(name)saved[name]={value=package.loaded[name]};package.loaded[name]=nil end
    for _,name in ipairs(adapterModules)do save(name)end
    for _,name in ipairs(ownerModules)do save(name)end
    local types={}
    for kind,enums in pairs({weapon=weaponTypes,armor=armorTypes,clothing=clothingTypes})do
        local captured=kind
        local object={TYPE=enums}
        object.record=function(value)
            local id=type(value)=='string' and value or value and (value.recordId or value.id)
            local row=records[lower(id)]
            return row and row.kind==captured and row or nil
        end
        object.objectIsInstance=function(value)return object.record(value)~=nil end
        types[({weapon='Weapon',armor='Armor',clothing='Clothing'})[kind]]=object
    end
    local emptySection={get=function()return nil end,getCopy=function()return {} end}
    package.loaded['openmw.types']=types
    package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
    package.loaded['openmw.storage']={globalSection=function()return emptySection end}
    package.loaded['openmw.interfaces']={}
    local ok,result=pcall(callback)
    for name,row in pairs(saved)do package.loaded[name]=row.value end
    print,requiemDebugEnabled=previousPrint,previousDebug
    if not ok then error(result,0)end
    return result
end

local function normalizedRecords(records)
    local out={}
    for id,record in pairs(records or {})do
        assert(type(id)=='string' and id~='' and lower(id)==id,'Expected exact lower-case item ID')
        assert(type(record)=='table','Expected native record row: '..id)
        if record.kind=='weapon' or record.kind=='armor' or record.kind=='clothing' then
            local row=copy(record)
            row.id=id;row.type=record.nativeType or record.type
            local maximum=({weapon=13,armor=10,clothing=9})[row.kind]
            assert(type(row.type)=='number' and row.type>=0 and row.type<=maximum
                and row.type==math.floor(row.type),'Invalid native equipment subtype: '..id)
            out[id]=row
        end
    end
    return out
end

function M.enchantments()return profiles()end

-- Exact availability contract with the existing LOAD owners. Private ENCH
-- definitions are created by these handlers, not necessarily by an addon.
-- This reads their actual shared profile collections; it neither duplicates
-- target IDs/numerical payloads nor claims to emulate the native LOAD context.
-- The standalone compiler separately verifies active LOAD registration and
-- hashes the installed omwscripts/source files before accepting this contract.
function M.loadOwnedEnchantments()
    local out,staffTargets={},{}
    for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do
        if profile.enchantmentId then staffTargets[lower(profile.enchantmentId)]=true end
    end
    local wornFamilies={sanguineArtifacts=true,glovePassives=true,shoePassives=true,
        beltPassives=true,robePassives=true,amuletPassives=true,ringPassives=true,
        shieldPassives=true,bootPassives=true,greavesPassives=true,
        gauntletPassives=true,helmetPassives=true,cuirassPassives=true}
    for _,row in pairs(profiles())do
        local id=row.enchantment.id and lower(row.enchantment.id)
        if id then
            local declaration={owner='scripts/Requiem/content.lua',creates=true,
                profileFamily=row.enchantmentPolicy}
            if staffTargets[id] then
                declaration.owner='scripts/Requiem/staff_test_content.lua'
                if balance.staffTest.enabled~=true then declaration=nil end
            elseif row.enchantmentPolicy=='display-only-property' then
                declaration.owner='scripts/Requiem/item_world_summaries_content.lua'
            elseif row.enchantmentPolicy=='owned-existing-enchantment' then
                declaration.creates=false
                if id==lower(balance.speechcraft.moonAndStar.enchantmentId) then
                    declaration.owner='scripts/Requiem/pure_bonus_migration.lua'
                end
            elseif wornFamilies[row.enchantmentPolicy]
                or row.enchantmentPolicy=='active-apparel' then
                declaration.requiresNativeSource=lower(row.sourceEnchantmentId or id)
            end
            if declaration then
                local old=out[id]
                assert(not old or old.owner==declaration.owner
                    and old.creates==declaration.creates
                    and old.requiresNativeSource==declaration.requiresNativeSource,
                    'Conflicting LOAD enchantment ownership: '..id)
                out[id]=declaration
            end
        end
    end
    return out
end

local function modelKey(value)
    if type(value)~='string' or value=='' then return nil end
    return lower(value):gsub('\\','/')
end
local function signature(kind,nativeType,model)
    local normalized=modelKey(model)
    return normalized and kind..'/'..tostring(nativeType)..'/'..normalized or nil
end
local consensusFields={'material','class','handlingProfile','combatProfile','bladeProfile','rangedClass'}
local function reference(row)
    local logical=row.logical or {}
    return {material=row.material,class=logical.class,handlingProfile=row.handlingProfile,
        combatProfile=logical.combatProfile,bladeProfile=logical.bladeProfile,rangedClass=logical.rangedClass}
end
local function classifyUnknown(result,records,handling)
    local index={}
    for _,id in ipairs(sortedKeys(result.known))do
        local row,record=result.known[id],records[id]
        if row.materialState=='known' and row.material and row.material~='basic' then
            local key=signature(row.kind,row.nativeType,record.model)
            if key then
                local bucket=index[key] or {};index[key]=bucket
                bucket[#bucket+1]={id=id,metadata=reference(row)}
            end
        end
    end
    result.counts.classified=0;result.counts.unresolvedMaterials=0
    for _,id in ipairs(sortedKeys(result.unknown))do
        local row,record=result.unknown[id],records[id]
        local explicit=(cfg.itemOverrides or {})[id]
        local metadata,evidence
        if explicit then
            local origin=lower(record.originPlugin or record.sourcePlugin)
            if explicit.sourcePlugin and lower(explicit.sourcePlugin)~=origin then
                evidence={method='explicit-rule-rejected',reason='source-plugin-mismatch'}
            elseif explicit.kind and explicit.kind~=row.kind
                or explicit.nativeType~=nil and explicit.nativeType~=row.nativeType then
                evidence={method='explicit-rule-rejected',reason='record-type-mismatch'}
            elseif explicit.material and balance.enchantingMvp.itemCapacity.materials[explicit.material] then
                metadata=explicit;evidence={method='explicit-rule'}
            else
                evidence={method='explicit-rule-rejected',reason='unknown-material-policy'}
            end
        else
            local bucket=index[signature(row.kind,row.nativeType,record.model)]
            if bucket and #bucket>0 then
                local candidate=bucket[1].metadata
                local ambiguous=false
                local ids={}
                for _,ref in ipairs(bucket)do
                    ids[#ids+1]=ref.id
                    for _,field in ipairs(consensusFields)do
                        if ref.metadata[field]~=candidate[field] then ambiguous=true end
                    end
                end
                evidence={method='exact-model',referenceIds=ids}
                if ambiguous then evidence.reason='ambiguous-reference-metadata'
                else metadata=candidate end
            else
                evidence={method='unresolved',reason=modelKey(record.model)
                    and 'no-exact-model-reference' or 'missing-model'}
            end
        end
        row.classification=evidence
        if metadata then
            row.material=metadata.material;row.materialState='known'
            for _,field in ipairs(consensusFields)do
                if field~='material' and metadata[field]~=nil then row[field]=metadata[field]end
            end
            if row.kind=='weapon' then
                local h=row.handlingProfile and handling.get(row.handlingProfile)
                if h then row.nativeFields.speed=h.nativeSpeed;row.nativeFields.reach=h.reach end
            end
            local capacityEligible=row.kind=='armor' or row.kind=='weapon' and row.nativeType<11
            local capacity=capacityEligible and balance.enchantingMvp.itemCapacity.materials[row.material]
            if capacity then row.enchantCapacity=capacity end
            result.counts.classified=result.counts.classified+1
        else
            result.counts.unresolvedMaterials=result.counts.unresolvedMaterials+1
        end
        local runtime=copy(row);runtime.nativeFields=nil
        result.items[id]=runtime
    end
end

function M.build(input)
    local records=normalizedRecords(input)
    return withRecords(records,function()
        local catalog=require('scripts.Requiem.equipment_catalog').items
        local manifest=require('scripts.Requiem.equipment_set_manifest').items
        local capacity=require('scripts.Requiem.equipment_enchantment_capacity')
        local stats=require('scripts.Requiem.equipment_stats')
        local handling=require('scripts.Requiem.melee_handling_rules')
        local curses=require('scripts.Requiem.daedra_equipment_rules')
        local reviewed=profiles()
        local cursed={};for _,row in ipairs(curses.definitions())do cursed[row.cursedId]=row.sourceId end
        local result={schemaVersion=M.schemaVersion,known={},unknown={},items={},
            loadOwnedEnchantments=M.loadOwnedEnchantments(),
            counts={known=0,unknown=0,assignedEnchantments=0,clearedEnchantments=0,
                preservedUnreviewedEnchantments=0}}
        for _,id in ipairs(sortedKeys(records))do
            local record=records[id]
            local sourceId=cursed[id] or id
            local cat,support=catalog[sourceId],manifest[sourceId]
            local profile=reviewed[id]
            local inScope=(cat and cat.sourceGroup=='base')
                or (support and support.supported==true and support.craftable==true)
                or profile~=nil or capacity.clothing[id]~=nil
                or (record.kind=='clothing' and official[lower(record.originPlugin or record.sourcePlugin)])
            -- Bound templates and the werewolf body are system implementation
            -- records, never candidates for world equipment normalization.
            local technical=sourceId:sub(1,6)=='bound_' or sourceId=='werewolfrobe'
            if not technical then
                if inScope then
                    local entry=record.kind~='clothing' and stats.getEntry(sourceId) or nil
                    if entry and entry.kind and entry.kind~=record.kind then
                        error('Winning record kind changed for authored item: '..id)
                    end
                    if profile and profile.kind~=record.kind then
                        error('Winning record kind changed for reviewed enchantment: '..id)
                    end
                    local row={kind=record.kind,nativeType=record.type,sourceId=sourceId,
                        sourcePlugin=record.sourcePlugin,originPlugin=record.originPlugin,
                        material=entry and entry.material,
                        materialState=entry and entry.materialState or 'not-applicable',
                        nativeFields={}}
                    if record.kind=='weapon' then
                        row.weaponType=record.type
                        row.handlingProfile=entry and entry.handlingProfile
                        local h=row.handlingProfile and handling.get(row.handlingProfile)
                        if h then row.nativeFields.speed=h.nativeSpeed;row.nativeFields.reach=h.reach end
                    elseif record.kind=='armor' then
                        row.armorType=record.type
                        -- Only the established native armor price pass is
                        -- materialized; logical AR/mass remain gameplay-owned.
                        if entry then row.nativeFields.value=number(entry.requiemValue)end
                    else
                        row.clothingType=record.type
                        row.nativeFields.value=(balance.economy.apparelValues or {})[id]
                        local cloth=capacity.clothing[id]
                        if cloth then row.quality=cloth.quality;row.capacityGroup=cloth.group end
                    end
                    if entry then
                        row.logical={damage=number(entry.damage),baseArmor=number(entry.baseArmor),
                            weight=number(entry.weight),requiemValue=number(entry.requiemValue),
                            class=entry.class,bladeProfile=entry.bladeProfile,combatProfile=entry.combatProfile,
                            rangedClass=entry.rangedClass,reach=number(entry.reach)}
                    end
                    if profile then
                        row.expectedNativeType=profile.sourceType
                        row.enchantment=copy(profile.enchantment)
                        row.enchantmentPolicy=profile.enchantmentPolicy
                        row.sourceEnchantmentId=profile.sourceEnchantmentId
                        row.displayNames=profile.displayNames and copy(profile.displayNames)
                        row.visualTemplateId=profile.visualTemplateId
                        if profile.nativeWeight then row.nativeFields.weight=profile.nativeWeight end
                        if row.enchantment.clear then result.counts.clearedEnchantments=result.counts.clearedEnchantments+1
                        else result.counts.assignedEnchantments=result.counts.assignedEnchantments+1 end
                    elseif record.enchant and record.enchant~='' then
                        row.enchantmentPolicy='preserve-unreviewed'
                        result.counts.preservedUnreviewedEnchantments=result.counts.preservedUnreviewedEnchantments+1
                    end
                    local nativeWeight=(cfg.nativeWeightOverrides or {})[id]
                    if nativeWeight~=nil then row.nativeFields.weight=nativeWeight end
                    result.known[id]=row;result.counts.known=result.counts.known+1
                else
                    local row={kind=record.kind,nativeType=record.type,
                        sourcePlugin=record.sourcePlugin,originPlugin=record.originPlugin,
                        material=cfg.unknownMaterial,materialState=cfg.unknownMaterialState,
                        supported=false,craftable=false,upgradeable=false,smithingPolicy='excluded',
                        nativeFields={}}
                    if record.kind=='weapon' then
                        row.handlingProfile=cfg.unknownWeaponHandlingByNativeType[record.type]
                        row.combatProfile=cfg.unknownWeaponCombatByNativeType[record.type]
                        local h=row.handlingProfile and handling.get(row.handlingProfile)
                        if h then row.nativeFields.speed=h.nativeSpeed;row.nativeFields.reach=h.reach end
                    end
                    row.enchantCapacity=number(record.enchantCapacity)
                    -- Exported metadata contains only non-native runtime fields.
                    local runtime=copy(row);runtime.nativeFields=nil
                    result.items[id]=runtime
                    result.unknown[id]=row;result.counts.unknown=result.counts.unknown+1
                end
            end
        end
        classifyUnknown(result,records,handling)
        result.consumables=require('scripts.Requiem.reqtificator_consumable_policy').plans()
        return result
    end)
end
return M
