-- Exact Requiem-owned ENCH profiles shared by native content, input and charge/UI.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.staffTest
local types -- LOAD needs profiles but cannot access the runtime object types API.
local M={}
local all={cfg,cfg.stream,cfg.healing,cfg.magnus,cfg.hasedoki,cfg.demonLongbow,cfg.shadowBow}
local catalog=require('scripts.Requiem.spell_catalog')
for _,profile in ipairs(cfg.roster) do
    local meta=catalog.get(profile.spellId)
    profile.effectNameKey=profile.effectNameKey or assert(meta and meta.nameKey,profile.spellId)
    profile.school=profile.school or (meta and meta.school)
    local cast=balance.magicCasting.spells[profile.spellId]
    profile.markerTemplate=profile.markerTemplate or (cast and cast.vfxEffectId)
        or (meta and meta.effectId) or 'firedamage'
    profile.releaseSound=profile.releaseSound or (profile.school..' hit')
    all[#all+1]=profile
end
-- Append newly reviewed sources without changing existing roster indices.
all[#all+1]=cfg.devilLongbow
all[#all+1]=cfg.fiendLongbow
all[#all+1]=cfg.scourge
all[#all+1]=cfg.chrysamere
for _,profile in ipairs(cfg.boundWeaponItems) do all[#all+1]=profile end
all[#all+1]=cfg.waterSpear
all[#all+1]=cfg.bitterMercy
all[#all+1]=cfg.fleshChannel
all[#all+1]=cfg.luckyBreak
-- Runtime interfaces own generated profiles in each context. Module caches are
-- not assumed to be shared between scripts; LOAD never needs these lookups.
local function crafted(id)
    local ok,I=pcall(require,'openmw.interfaces')
    local api=ok and I.RequiemEnchanting
    return api and api.getCraftedStaffProfile and api.getCraftedStaffProfile(id)
end
function M.all() return all end
function M.byRecord(id)
    for _,profile in ipairs(all) do if profile.recordId==id then return profile end end
    return crafted(id)
end
function M.hasSpell(profile,id)
    if profile.spellId==id then return true end
    for _,extra in ipairs(profile.extraSpellIds or {}) do if extra==id then return true end end
    return false
end
function M.byKey(key)
    if type(key)=='string' and key:sub(1,8)=='crafted:' then return crafted(key:sub(9)) end
    for _,profile in ipairs(M.all()) do
        if profile.key==key then return profile end
    end
end
function M.bySpell(id)
    for _,profile in ipairs(M.all()) do
        if profile.spellId==id then return profile end
    end
end
function M.byEnchantment(id)
    for _,profile in ipairs(M.all()) do
        if profile.enchantmentId==id then return profile end
    end
end
function M.byBoundMarker(id)
    for _,profile in ipairs(all) do
        if profile.boundMarkerSpellId==id then return profile end
    end
end
function M.descriptionParams(profile)
    local def=balance.destructionStreams.spells[profile.spellId]
    local L=require('openmw.core').l10n('Requiem')
    local reviewed=balance.enchantingMvp.reviewedUniqueMelee
    local contact=profile.hybridActivation and (balance.enchantingMvp.weaponOnStrike[profile.key]
        or reviewed and reviewed.byKey and reviewed.byKey[profile.key])
    if contact and contact.enchantmentId~=profile.enchantmentId then contact=nil end
    return {effect=L(profile.effectNameKey),multiplier=profile.damageMultiplier or profile.powerMultiplier or profile.durationMultiplier,
        duration=profile.durationSeconds or cfg.soultrap.durationSeconds,
        damage=contact and (contact.damage or contact.effects and contact.effects[1] and contact.effects[1].magnitude),
        fireResistance=profile.passiveFireResistance,healing=profile.restoreHealth or profile.healingPerSecond,
        rate=def and def.resourceDps, power=profile.ward and profile.ward.maxPower,
        protection=profile.ward and profile.ward.physicalDamageReductionPercent,
        speed=profile.maintainedBuff and profile.maintainedBuff.movementSpeedPercent}
end
function M.forItem(item)
    types=types or require('openmw.types')
    if not item or not item:isValid() or not types.Weapon.objectIsInstance(item) then return nil end
    local record=types.Weapon.record(item)
    local profile=record and (M.byEnchantment(record.enchant) or crafted(item.recordId))
    if profile and profile.enchantmentId~=record.enchant then return nil end
    -- A shared/foreign ENCH does not turn another weapon into the artifact.
    if profile and profile.recordId and item.recordId~=profile.recordId then
        if not (profile.hybridActivation or profile.allowRegisteredTransforms)
            or require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)~=profile.recordId then return nil end
    end
    return profile
end
return M
