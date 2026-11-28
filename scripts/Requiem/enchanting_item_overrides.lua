-- Morrowind Requiem v0.96z81h
-- Per-record disenchant policy overrides.
-- Add explicit exceptions here as vanilla/TD/OAAB enchanted equipment is audited.

local M = {}

-- Schema:
-- [recordId] = {
--   disenchantable = true/false,
--   teaches = 'archetype_key' or {'key1','key2'},
--   reason = 'optional-debug-reason',
-- }
local overrides = {
    -- New resource archetypes do not automatically approve old named sources.
    -- These source payloads/placements still need their own item review.
    ["karpal's friend"] = {disenchantable=false,reason='item-blocked'},
    ['dagoth dagger'] = {disenchantable=false,reason='item-blocked'},
    ['daedric dagger_soultrap'] = {disenchantable=false,reason='quest-item'},
    ['dwarven axe_soultrap'] = {disenchantable=false,reason='special-unique'},
    ['dwarven halberd_soultrap'] = {disenchantable=false,reason='special-unique'},
    ['water spear'] = {disenchantable=false,reason='channel-weapon'},
}
local ownedEnchantments={}
local enchanting=require('scripts.Requiem.balance_config').enchantingMvp or {}
for _,family in ipairs({'elementalMelee','standardMelee','constantMelee','reviewedUniqueMelee','sanguineArtifacts','glovePassives','shoePassives','beltPassives','robePassives','amuletPassives','ringPassives','shieldPassives','bootPassives','greavesPassives','gauntletPassives','helmetPassives','cuirassPassives'})do
    local melee=enchanting[family]
    for _,profile in ipairs(melee and melee.profiles or {})do
        overrides[string.lower(profile.recordId)]=profile
        ownedEnchantments[string.lower(profile.enchantmentId)]=profile
    end
end

-- Explicit active clothing replaces the source payload without adding learning.
for _,profile in ipairs(require('scripts.Requiem.balance_config').channelItems.profiles)do
    overrides[string.lower(profile.recordId)]=profile
    ownedEnchantments[string.lower(profile.enchantmentId)]=profile
end

local function lower(v) return string.lower(tostring(v or '')) end

function M.get(recordId)
    return overrides[lower(recordId)]
end

function M.looksUnique(recordId)
    local id = lower(recordId)
    if id == '' then return false end
    if id:find('_unique', 1, true) then return true end
    if id:find('[unique]', 1, true) then return true end
    if id:find('artifact', 1, true) then return true end
    return false
end

function M.defaultPolicy(recordId, record)
    local script = record and tostring(record.mwscript or '') or ''
    if script ~= '' then
        return { disenchantable=false, reason='script-sensitive' }
    end
    -- The curated artifact database also covers IDs without a unique suffix.
    -- Do not infer this status from value, enchantment strength or native flags.
    local entry=require('scripts.Requiem.equipment_database').items[lower(recordId)]
    if entry and entry.artifact==true then
        return {disenchantable=false,reason='unique-or-quest-id'}
    end
    local explicit = M.get(recordId)
    if explicit then
        if explicit.disenchantable~=false and explicit.enchantmentId
            and lower(record and record.enchant)~=lower(explicit.enchantmentId) then
            return {disenchantable=false,reason='item-blocked'}
        end
        return explicit
    end
    if M.looksUnique(recordId) then
        return { disenchantable=false, reason='unique-or-quest-id' }
    end
    return { disenchantable=true, reason='generic-safe' }
end

-- Shared read-only identity used by policy and logical capacity. Only the
-- existing smithing/coating caches and current crafted ledger supply origins.
function M.sourceRecordId(item,record)
    -- Only registered tempering/coating origins identify a derived source.
    -- Generated record names alone never bypass a protected original's policy.
    local id=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)
        or (item and item.recordId) or (record and record.id)
    if type(id)~='string' or id=='' then return nil,'item-blocked' end
    -- The existing GLOBAL crafted ledger also owns apparel origins. Follow its
    -- read-only projection before consulting source protections; enchanting a
    -- named artifact must never wash its identity into a generic generated ID.
    local seen={}
    for depth=1,16 do
        local key=lower(id)
        if seen[key]then return nil,'item-blocked' end
        seen[key]=true
        if key:sub(1,10)~='generated:'then break end
        local ok,origin=pcall(function()
            local section=require('openmw.storage').globalSection('RequiemEnchantingOrigins')
            local origins=section:get('origins')
            return origins and origins[key]
        end)
        if not ok or not origin then break end
        if type(origin)~='string' or origin=='' then return nil,'item-blocked' end
        id=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(origin)or origin
        if type(id)~='string' or id=='' then return nil,'item-blocked' end
        if depth==16 then return nil,'item-blocked' end
    end
    return id,'ok'
end

function M.resolvePolicy(item,record)
    local id,reason=M.sourceRecordId(item,record)
    if not id then return {disenchantable=false,reason=reason or 'item-blocked'} end
    if require('scripts.Requiem.bound_weapon_records').get(id) then
        return {disenchantable=false,reason='item-blocked'}
    end
    local policy=M.defaultPolicy(id,record)
    if not M.get(id) and ownedEnchantments[lower(record and record.enchant)] then
        return {disenchantable=false,reason='item-blocked'}
    end
    return policy
end

M.overrides = overrides
return M
