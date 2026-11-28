-- Shared eligibility/charge quotes for bows and explicitly owned melee powers.
-- Ammunition stays with OpenMW; never infer a hit's weapon from current equipment.
local core=require('openmw.core')
local types=require('openmw.types')
local enchanting=require('scripts.Requiem.balance_config').enchantingMvp
local cfg=enchanting.bowOnStrike
local nativeValues=require('scripts.Requiem.native_enchantment_values')
local display=require('scripts.Requiem.equipment_display_effects')
local M={}
function M.sunProfile(item,record)
    local profile=cfg.auriel
    if not profile or not record or record.enchant~=profile.enchantmentId then return end
    local original=record.id
    if original~=profile.recordId then
        -- Only registered poison/temper derivatives inherit the artifact power.
        original=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)
    end
    if original==profile.recordId then return profile end
end
function M.sunEligible(target)
    -- A lethal physical arrow may reach GLOBAL after the primary victim dies.
    local category=require('scripts.Requiem.detection_actor').classify(target,true)
    return category=='undead' or category=='daedra'
end
function M.source(item)
    if not cfg.enabled or not item or not item:isValid()
        or not types.Weapon.objectIsInstance(item) then return end
    local record=types.Weapon.record(item)
    if not record or record.type==nil or record.type~=types.Weapon.TYPE.MarksmanBow
        or not record.enchant then return end
    local enchant=core.magic.enchantments.records[record.enchant]
    if cfg.auriel and record.enchant==cfg.auriel.enchantmentId and not M.sunProfile(item,record) then return end
    if enchant and enchant.type==core.magic.ENCHANTMENT_TYPE.CastOnStrike then return record,enchant end
end
-- One authenticated source description for every Requiem-owned melee contact.
-- Real payload rows remain on the inert CastOnUse ENCH for learning/UI and the
-- native activeSpells API; native attacks no longer cast or debit these rows.
local meleeTypes={}
for _,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'AxeOneHand','AxeTwoHand','BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide'})do
    local value=types.Weapon.TYPE[name];if value~=nil then meleeTypes[value]=true end
end
local originsSection
local function craftedField(field,id)
    originsSection=originsSection or require('openmw.storage').globalSection('RequiemEnchantingOrigins')
    local rows=originsSection.get and originsSection:get(field) or originsSection:getCopy(field)
    return rows and rows[id]
end
local function craftedOrigin(id)
    if craftedField('kinds',id)~='weapon' then return end
    return craftedField('origins',id)
end
function M.isMeleeWeapon(item)
    if not item or not item:isValid() or not types.Weapon.objectIsInstance(item) then return false end
    local record=types.Weapon.record(item)
    if not record or not meleeTypes[record.type] then return false end
    if record.type==types.Weapon.TYPE.BluntTwoWide then
        local id=string.lower(record.id or item.recordId or '')
        if craftedField('kinds',id)=='staff' then return false end
        local original=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)
        if original and craftedField('kinds',string.lower(original))=='staff' then return false end
    end
    local staff=require('scripts.Requiem.staff_profiles').forItem(item)
    return not staff or staff.hybridActivation==true or record.type~=types.Weapon.TYPE.BluntTwoWide
end
local staticMelee,staticEnchantments
local function staticSources()
    if staticMelee then return staticMelee end
    staticMelee={};staticEnchantments={}
    -- Preserved original payloads are the baseline. An individually reviewed
    -- power must win over the older transport-only entry for that same weapon.
    for _,group in ipairs({enchanting.remainingMeleeOnStrike or {},
        enchanting.elementalMelee or {},enchanting.standardMelee or {}})do
        for _,profile in ipairs(group.profiles or {})do
            staticEnchantments[profile.enchantmentId]=true
            staticMelee[string.lower(profile.recordId)]={enchantmentId=profile.enchantmentId,
                payloadEnchantmentId=profile.enchantmentId..'_payload',
                generic=true,nativeStrike=false,sourceKind='standard',free=false}
        end
    end
    for _,profile in pairs(enchanting.weaponOnStrike or {})do
        if profile.nativeStrike then
            local descriptor={};for k,v in pairs(profile)do descriptor[k]=v end
            descriptor.nativeStrike=false;descriptor.generic=true;descriptor.sourceKind='artifact'
            descriptor.payloadEnchantmentId=profile.enchantmentId..'_payload'
            staticMelee[string.lower(profile.recordId)]=descriptor
        else staticMelee[string.lower(profile.recordId)]=profile end
    end
    for _,profile in ipairs((enchanting.reviewedUniqueMelee or {}).profiles or {})do
        staticEnchantments[profile.enchantmentId]=true
        if profile.trigger=='on_strike' then
            local descriptor={};for k,v in pairs(profile)do descriptor[k]=v end
            descriptor.generic=true;descriptor.nativeStrike=false;descriptor.free=false
            descriptor.sourceKind='reviewed-unique'
            descriptor.payloadEnchantmentId=profile.enchantmentId..'_payload'
            staticMelee[string.lower(profile.recordId)]=descriptor
        elseif profile.trigger=='constant' or profile.trigger=='physical' then
            -- Replacing an original strike with a native constant removes it
            -- from paid contact delivery; its private ENCH remains protected.
            staticMelee[string.lower(profile.recordId)]=nil
        end
    end
    for _,profile in pairs(staticMelee)do staticEnchantments[profile.enchantmentId]=true end
    return staticMelee
end

local function logicalEnchantment(visibleId,payloadId)
    if type(payloadId)~='string' or payloadId=='' then return end
    local payload=core.magic.enchantments.records[payloadId]
    if not payload or payload.type~=core.magic.ENCHANTMENT_TYPE.CastOnUse then return end
    return {id=visibleId,type=payload.type,isAutocalc=payload.isAutocalc,
        cost=payload.cost,charge=payload.charge,effects=payload.effects}
end
function M.meleeProfile(item)
    if not M.isMeleeWeapon(item) then return end
    local record=types.Weapon.record(item)
    if not record.enchant then return end
    local enchant=core.magic.enchantments.records[record.enchant]
    if not enchant or enchant.type~=core.magic.ENCHANTMENT_TYPE.CastOnUse then return end
    local id=string.lower(record.id or item.recordId or '')
    local original=id
    local source=staticSources()[original]
    if not source then
        original=string.lower(require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item) or id)
        source=staticSources()[original]
    end
    if source then
        if record.enchant~=source.enchantmentId then return end
        if source.generic then
            local logical=logicalEnchantment(record.enchant,source.payloadEnchantmentId)
            if not logical then return end
            if source.hybridActivation then
                -- The shared pool also powers a held item channel. Only that
                -- exact authenticated source may retain its inert Self marker;
                -- actual contact effects remain solely in the private payload.
                local activation=require('scripts.Requiem.staff_profiles').forItem(item)
                local retained=display.strip(enchant.effects)
                local marker=retained[1]
                if not activation or not activation.hybridActivation or #retained~=1
                    or marker.id~=activation.markerEffectId or marker.range~=core.magic.RANGE.Self
                    or (tonumber(marker.area) or 0)~=0 or (tonumber(marker.duration) or 0)~=0 then return end
            else
                local summaries=require('scripts.Requiem.item_passive_summaries')
                if not display.matchesContact(enchant.effects,logical.effects,summaries.extras(original))then return end
            end
            enchant=logical
        end
        return record,enchant,source
    end
    if staticEnchantments[record.enchant] then return end -- An unrelated item cannot borrow a private source ENCH.
    local bound=require('scripts.Requiem.bound_weapon_records').get(original)
    if bound and bound.melee and record.enchant==bound.enchantmentId then
        local logical=logicalEnchantment(record.enchant,bound.payloadEnchantmentId)
        if not logical or not display.matchesContact(enchant.effects,logical.effects)then return end
        enchant=logical
        return record,enchant,{generic=true,free=true,nativeStrike=false,sourceKind='bound',
            payloadEnchantmentId=bound.payloadEnchantmentId,effects=enchant.effects}
    end
    if craftedOrigin(original) then
        if craftedField('enchantments',original)~=record.enchant then return end
        local payloadId=craftedField('payloads',original)
        local logical=payloadId and logicalEnchantment(record.enchant,payloadId)
        if not logical or not display.matchesContact(enchant.effects,logical.effects)then return end
        enchant=logical
        return record,enchant,{generic=true,free=false,nativeStrike=false,sourceKind='created',
            payloadEnchantmentId=payloadId,effects=enchant.effects}
    end
end
function M.meleeSource(item) return M.meleeProfile(item) end
function M.isOwnedMeleeSelector(item)
    if not item or not item:isValid() or not types.Weapon.objectIsInstance(item) then return false end
    local record=types.Weapon.record(item)
    if not record or not record.enchant then return false end
    staticSources()
    if staticEnchantments[record.enchant] then return true end
    local original=string.lower(require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)
        or record.id or item.recordId or '')
    local bound=require('scripts.Requiem.bound_weapon_records').get(original)
    return bound and bound.melee and bound.enchantmentId==record.enchant
        or craftedField('enchantments',original)==record.enchant
end
function M.ownsPhysicalContact(item)
    if not M.isMeleeWeapon(item) then return false end
    local record=types.Weapon.record(item)
    local enchant=record.enchant and core.magic.enchantments.records[record.enchant]
    -- Unreviewed third-party native strikes keep their existing contact owner.
    return not enchant or enchant.type~=core.magic.ENCHANTMENT_TYPE.CastOnStrike
        or M.meleeSource(item)~=nil
end

-- Shared scope for accuracy, the animation owner and victim-side suppression.
-- Disabling any part restores the complete native NPC route.
function M.ownsNpcContact(actor, item)
    local combat=require('scripts.Requiem.balance_config').combat
    local contact,tempo=combat.meleeContact,combat.attackTempo
    return actor and actor.type==types.NPC and contact and contact.enabled==true
        and contact.npc and contact.npc.enabled==true
        and tempo.enabled~=false and tempo.npc and tempo.npc.enabled==true
        and combat.rangedHandling.enabled~=false and combat.attackStamina.enabled~=false
        and M.ownsPhysicalContact(item)==true or false
end

function M.weaponDefinition(hitSpellId)
    if type(hitSpellId)~='string' then return end
    for _,profile in pairs(enchanting.weaponOnStrike or {}) do
        if profile.hitSpellId and hitSpellId==profile.hitSpellId then return profile end
    end
end
function M.allowed(effect)
    -- Requiem never grants native Reflect, including inherited item payloads.
    return effect.id~='reflect' and not display.isDisplayEffect(effect)
end
local originalAutocalc={}
for _,profile in ipairs((enchanting.remainingMeleeOnStrike or {}).profiles or {})do
    if profile.isAutocalc then originalAutocalc[profile.enchantmentId]=profile end
end
local reviewedValues={}
for _,profile in ipairs((enchanting.reviewedUniqueMelee or {}).profiles or {})do
    reviewedValues[profile.enchantmentId]=profile
end
function M.values(enchant)
    -- Private originals materialize the Strike pool at LOAD so the engine's
    -- Use tooltip/recharge cannot halve it. Native ENDT cost is integer; keep
    -- the original fractional contact quote from its exact source metadata.
    local source=reviewedValues[enchant.id] or originalAutocalc[enchant.id] or enchant
    return nativeValues.values(source,core.magic.effects.records,core.magic.RANGE.Target,core.getGMST)
end
-- GLOBAL payment and read-only presentation quote the same weapon charge cost.
function M.shotCost(enchant,reduction,profile,actor)
    if profile and profile.free then return 0 end
    -- A hybrid uses its native ENCH cost for activation and an explicitly
    -- authored contact cost. Ordinary bow/melee quotes retain the native cost.
    local baseCost=profile and profile.hybridActivation and profile.cost or M.values(enchant)
    return require('scripts.Requiem.weapon_charge_cost').cost(baseCost,actor,reduction)
end
return M
