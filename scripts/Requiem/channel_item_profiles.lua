-- Explicit selected-item channels. Pure configuration is safe at LOAD time;
-- native object APIs are requested only by runtime authentication/UI readers.
local config=require('scripts.Requiem.balance_config').channelItems
local M={}
local function lower(value)return string.lower(tostring(value or ''))end
local function finite(value)return type(value)=='number'and value==value and value~=math.huge and value~=-math.huge end
local declared, enchantments={},{}
local sharedFields={'markerEffectId','nativeEffectId','spellId','castType','maxCharge','chargeCost',
    'chargePerSecond','chargeInterval','effectiveSkill','effectNameKey','descriptionKey','school','markerRange',
    'knockMaxTier','health','boundArmorBonus'}
for _,profile in ipairs(config.profiles)do
    assert(type(profile.recordId)=='string'and not declared[lower(profile.recordId)])
    local armor=profile.sourceKind=='armor'
    -- Native type numbers are configuration metadata; the runtime also checks
    -- the corresponding public Armor.TYPE enum before accepting a source.
    assert((armor and (profile.sourceArmorType==5 or profile.sourceArmorType==0)
            and profile.sourceType==profile.sourceArmorType
            and profile.sourceClothingType==nil)
        or ((profile.sourceKind==nil or profile.sourceKind=='clothing')
            and (profile.sourceClothingType==8 or profile.sourceClothingType==9)))
    assert(profile.castType=='channel' or profile.castType=='release')
    assert(type(profile.enchantmentId)=='string'and#profile.enchantmentId<=31 and profile.enchantmentId~=profile.sourceEnchantmentId)
    assert(type(profile.markerEffectId)=='string'and#profile.markerEffectId<=31)
    assert(finite(profile.maxCharge)and profile.maxCharge>0)
    assert(finite(profile.chargeCost)and profile.chargeCost>0 and profile.chargeCost<=profile.maxCharge)
    if profile.castType=='channel' then
        assert(finite(profile.chargePerSecond)and profile.chargePerSecond>0)
        assert(finite(profile.chargeInterval)and profile.chargeInterval>0
            and math.abs(profile.chargeCost-profile.chargePerSecond*profile.chargeInterval)<0.000001)
    else
        assert(profile.chargeInterval==nil and profile.chargePerSecond==nil)
    end
    assert(finite(profile.effectiveSkill)and profile.effectiveSkill>=0)
    if profile.markerRange~=nil then assert(profile.markerRange=='self' or profile.markerRange=='target')end
    if profile.knockMaxTier~=nil then
        assert(profile.castType=='release' and profile.school=='alteration'
            and profile.spellId=='requiem_alt_knock_1' and profile.markerRange=='target'
            and (profile.knockMaxTier==1 or profile.knockMaxTier==2))
    end
    if profile.boundArmorBonus~=nil then
        assert(armor and profile.sourceArmorType==0 and profile.castType=='release'
            and profile.school=='conjuration' and profile.markerRange==nil
            and profile.spellId==config.boundArmor.spellId
            and config.boundArmor.bonuses[profile.boundArmorBonus])
    elseif armor then assert(profile.sourceArmorType==5)end
    assert((profile.disenchantable==false and profile.reason=='channel-item')
        or (profile.disenchantable==true and type(profile.teaches)=='string'and profile.reason=='ok'))
    local previous=enchantments[lower(profile.enchantmentId)]
    if previous then
        for _,field in ipairs(sharedFields)do
            assert(profile[field]==previous[field],'conflicting selected-item enchantment alias: '..field)
        end
    else enchantments[lower(profile.enchantmentId)]=profile end
    declared[lower(profile.recordId)]=profile
end
function M.all()return config.enabled==true and config.profiles or{}end
local function crafted(id)
    local ok,I=pcall(require,'openmw.interfaces')
    local api=ok and I.RequiemEnchanting
    return api and api.getCraftedItemProfile and api.getCraftedItemProfile(id)
end
-- Numeric inputs and disabled-selector cleanup need canonical metadata too.
-- This ungated lookup never authorizes selecting, paying for or casting a copy.
function M.declaredByRecord(id)return declared[lower(id)]or crafted(id)end
function M.byRecord(id)return config.enabled==true and M.declaredByRecord(id)or nil end
function M.forItem(item, includeDisabled)
    if not item or not item.isValid or not item:isValid()or(tonumber(item.count)or 0)<1 then return nil end
    local profile=includeDisabled == true and (declared[lower(item.recordId)]or crafted(item.recordId)) or M.byRecord(item.recordId)
    if not profile or item.recordId~=profile.recordId then return nil end
    local types=require('openmw.types')
    local objectType=profile.sourceKind=='armor'and types.Armor or types.Clothing
    if not objectType or not objectType.objectIsInstance(item)then return nil end
    local record=objectType.record(item)
    if not record or record.type~=(profile.sourceType or profile.sourceClothingType)
        or record.enchant~=profile.enchantmentId then return nil end
    local declaredArmor=profile.sourceKind=='armor' and declared[lower(item.recordId)]==profile
    if declaredArmor then
        local expected=types.Armor.TYPE and (profile.boundArmorBonus
            and types.Armor.TYPE.Helmet or types.Armor.TYPE.Boots)
        if expected==nil or record.type~=expected then return nil end
    end
    local core=require('openmw.core')
    local enchantment=core.magic.enchantments.records[record.enchant]
    if not enchantment or enchantment.type~=core.magic.ENCHANTMENT_TYPE.CastOnUse then return nil end
    if profile.craftedEffectKey or declaredArmor then
        if not require('scripts.Requiem.active_item_enchanting').payloadMatches(profile,enchantment)then return nil end
    end
    return profile
end
function M.descriptionParams(profile,item)
    local current=profile.maxCharge
    if item then
        local ok,data=pcall(require('openmw.types').Item.itemData,item)
        if not ok or not data then return nil end
        if data.enchantmentCharge~=nil then
            current=tonumber(data.enchantmentCharge)
            if not finite(current)then return nil end
        end
    end
    current=math.max(0,math.min(profile.maxCharge,current))
    -- A partial packet cannot authorize gameplay. Describe actual payable
    -- channel time rather than promising an unusable fraction of one packet.
    local uses=math.floor((current+0.000001)/profile.chargeCost)
    if profile.castType=='release' then
        local health=profile.health or (profile.spellId==config.ashamanu.spellId and config.ashamanu.health or nil)
        local params={charge=current,maxCharge=profile.maxCharge,cost=profile.chargeCost,uses=uses,health=health}
        if profile.boundArmorBonus then
            local cfg=assert(config.boundArmor)
            local bonus=assert(cfg.bonuses[profile.boundArmorBonus])
            params.baseDuration=cfg.baseDuration
            params.magicResistance=bonus.magicResistance
            params.spellAbsorption=bonus.spellAbsorption
            params.shockResistance=bonus.shockResistance
        end
        return params
    end
    return{charge=current,maxCharge=profile.maxCharge,rate=profile.chargePerSecond,seconds=uses*profile.chargeInterval}
end
function M.chargeDescriptionKey(profile)
    return profile.castType=='release' and 'ReleaseItemChargeDetails' or 'ChannelItemChargeDetails'
end
return M
