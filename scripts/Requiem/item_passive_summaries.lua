-- Display-only properties which are not present in an item's native effect
-- list. Real ConstantEffect rows stay owned by their existing gameplay owner.
-- Exact identities and abilities come from the canonical balance profiles;
-- this module contains no item allowlist or independent numeric balance.
local balance=require('scripts.Requiem.balance_config')
local M={}
local records,enchantments={},{}
local function lower(value)return string.lower(tostring(value or ''))end
local function add(target,id,descriptor)
    id=lower(id)
    if id=='' then return end
    local row=target[id]
    if not row then row={};target[id]=row end
    for _,existing in ipairs(row)do if existing.key==descriptor.key then return end end
    row[#row+1]=descriptor
end
local function bind(profile,key,nameKey)
    local descriptor={key=key,nameKey=nameKey}
    add(records,profile.recordId,descriptor)
    for _,id in ipairs(profile.recordIds or {})do add(records,id,descriptor)end
    add(enchantments,profile.enchantmentId,descriptor)
end
local function nativeConstantContains(profile,effectId)
    if profile.trigger~='constant' then return false end
    for _,effect in ipairs(profile.effects or {})do
        if effect.id==effectId then return true end
    end
    return false
end

local blocking=balance.blockingWards or {}
if blocking.enabled==true then
    for _,profile in pairs(blocking.profiles or {})do
        if profile.ward and profile.ward.reflectsProjectiles==true then
            bind(profile,'blockMirror','ItemSummaryBlockingReflection')
        end
    end
end

local enchant=balance.enchantingMvp or {}
local reviewed=(enchant.reviewedUniqueMelee or {}).profiles or {}
local reviewedByRecord={}
for _,profile in ipairs(reviewed)do
    reviewedByRecord[lower(profile.recordId)]=profile
    local passive=profile.passive
    if passive and passive.effectId=='resistmagicka'
        and not nativeConstantContains(profile,passive.effectId) then
        bind(profile,'equippedMagicResistance','ItemSummaryEquippedMagicResistance')
    end
    -- Chrysamere's equipped Fire Resistance belongs to the active-item summary
    -- owner. Native constant rows otherwise describe their own effects.
    if profile.mentalSequence then
        bind(profile,'fearThenCourage','ItemSummaryFearThenCourage')
    end
    if profile.mentalControl and profile.mentalControl.kind=='frenzy' then
        bind(profile,'frenzy','ItemSummaryFrenzy')
    end
    if profile.penetratingAttack=='slash' then
        -- Its native penetration row does not explain the attack direction.
        bind(profile,'slashingPenetration','ItemSummarySlashingPenetration')
    end
end

local impact=((balance.combat or {}).impact or {}).artifactWeapons or {}
for _,profile in pairs(impact)do
    local source=reviewedByRecord[lower(profile.recordId)]
    local identity={recordId=profile.recordId,recordIds=profile.recordIds,
        enchantmentId=profile.enchantmentId or source and source.enchantmentId}
    bind(identity,'staggerForce','ItemSummaryStaggerForce')
    bind(identity,'powerKnockdown','ItemSummaryPowerKnockdown')
end

local function copy(list)
    local result={}
    for _,descriptor in ipairs(list or {})do
        result[#result+1]={key=descriptor.key,nameKey=descriptor.nameKey}
    end
    table.sort(result,function(a,b)return a.key<b.key end)
    return result
end
function M.extras(recordIdOrEnchantId)
    local id=lower(recordIdOrEnchantId)
    return copy(records[id] or enchantments[id])
end
local function ids(rows)
    local result={};for id in pairs(rows)do result[#result+1]=id end
    table.sort(result);return result
end
function M.recordIds()return ids(records)end
function M.enchantmentIds()return ids(enchantments)end
return M
