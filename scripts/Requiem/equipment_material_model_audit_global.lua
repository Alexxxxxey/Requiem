---@omw-context global
-- Morrowind Requiem v0.96z81di MATERIAL/MODEL AUDIT
-- Development-only one-shot audit.
-- Reads the exact WeaponRecord/ArmorRecord model from the active OpenMW load order
-- and compares unresolved real equipment against already classified records using
-- exact (kind + record type + model) matches. Gameplay metadata is NOT changed.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local catalog = require('scripts.Requiem.equipment_catalog')
local manifest = require('scripts.Requiem.equipment_set_manifest')

local Weapon = types.Weapon
local Armor = types.Armor

local TAG = '[Requiem:MaterialModelAudit]'
local ran = false

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function normalizedModel(record)
    local value = lower(record and record.model or '')
    value = string.gsub(value, '\\', '/')
    value = string.gsub(value, '^%s+', '')
    value = string.gsub(value, '%s+$', '')
    return value
end

local function esc(v)
    local s = tostring(v or '')
    return (s:gsub('([%%|=\r\n\t])', function(c)
        return string.format('%%%02X', string.byte(c))
    end))
end

local function modelKey(kind, record)
    local model = normalizedModel(record)
    if model == '' or not record or record.type == nil then return '' end
    return kind .. '|' .. tostring(record.type) .. '|' .. model
end

local function nativeSignature(entry, kind)
    if not entry then return '' end
    if kind == 'weapon' then
        local d = entry.nativeDamage
        if type(d) ~= 'table' then return '' end
        local function pair(v)
            if type(v) ~= 'table' then return ':' end
            return tostring(v[1] or '') .. ':' .. tostring(v[2] or '')
        end
        return pair(d.chop) .. '/' .. pair(d.slash) .. '/' .. pair(d.thrust)
    end
    if kind == 'armor' then
        return tostring(entry.nativeBaseArmor or '')
    end
    return ''
end

local function isTechnical(id, record)
    id = lower(id)
    local name = lower(record and record.name or '')
    if string.match(id, '^vfx_') then return true end
    if id == 'magic_bolt' or id == 'shield_bolt' or id == 'shock_bolt' then return true end
    if id == 'false_sunder' or id == 'sunder_fake' then return true end
    if string.match(id, '^centurion_projectile_') then return true end
    if name == 'for spell casting' then return true end
    return false
end



local BASE_SOURCES = {
    ['morrowind.esm'] = true,
    ['tribunal.esm'] = true,
    ['bloodmoon.esm'] = true,
}

local function isBaseSource(entry)
    if not entry then return false end
    if lower(entry.sourceGroup) == 'base' then return true end
    return BASE_SOURCES[lower(entry.source)] == true
end

local function isApprovedExternal(id, entry)
    if not entry then return false end
    local group = lower(entry.sourceGroup)
    if group ~= 'oaab' and group ~= 'td' then return false end
    local policy = manifest and manifest.items and manifest.items[id]
    return policy ~= nil and policy.supported == true
end

local function inRequiemEquipmentScope(id, entry)
    return isBaseSource(entry) or isApprovedExternal(id, entry)
end

local function countApprovedExternal()
    local n = 0
    for id, policy in pairs((manifest and manifest.items) or {}) do
        if policy and policy.supported == true then
            local entry = equipmentStats.getEntry(id)
            local group = lower(entry and entry.sourceGroup)
            if group == 'oaab' or group == 'td' then n = n + 1 end
        end
    end
    return n
end

local function addIndex(index, kind, record)
    local id = lower(record and record.id)
    if id == '' then return end
    local entry = equipmentStats.getEntry(id)
    if not entry then return end
    if not inRequiemEquipmentScope(id, entry) then return end

    local material = lower(entry.material)
    if material == '' or material == 'basic' then return end
    if lower(entry.materialState) == 'unknown' or lower(entry.materialState) == 'pending' then return end

    local key = modelKey(kind, record)
    if key == '' then return end

    local slot = index[key]
    if not slot then
        slot = { candidates = {} }
        index[key] = slot
    end

    slot.candidates[#slot.candidates + 1] = {
        id = id,
        material = material,
        nativeSignature = nativeSignature((catalog.items or {})[id], kind),
    }
end

local function buildIndex()
    local index = {}
    for _, rec in ipairs(Weapon.records) do addIndex(index, 'weapon', rec) end
    for _, rec in ipairs(Armor.records) do addIndex(index, 'armor', rec) end
    return index
end

local function suggestionFor(index, kind, record, id)
    local key = modelKey(kind, record)
    local slot = key ~= '' and index[key] or nil
    if not slot or #slot.candidates == 0 then
        return 'none', '', ''
    end

    local currentSig = nativeSignature((catalog.items or {})[id], kind)
    local pool = slot.candidates

    -- Exact model can still be shared by multiple material variants. If the old
    -- immutable native stat snapshot distinguishes them, narrow by that too.
    if currentSig ~= '' then
        local narrowed = {}
        for _, c in ipairs(pool) do
            if c.nativeSignature ~= '' and c.nativeSignature == currentSig then
                narrowed[#narrowed + 1] = c
            end
        end
        if #narrowed > 0 then pool = narrowed end
    end

    local materials = {}
    local materialCount = 0
    local ids = {}
    for _, c in ipairs(pool) do
        ids[#ids + 1] = c.id
        if not materials[c.material] then
            materials[c.material] = true
            materialCount = materialCount + 1
        end
    end
    table.sort(ids)

    local materialList = {}
    for material in pairs(materials) do materialList[#materialList + 1] = material end
    table.sort(materialList)

    if materialCount == 1 then
        return currentSig ~= '' and 'exact_model+native_stats' or 'exact_model', materialList[1], table.concat(ids, ',')
    end
    return 'ambiguous_exact_model', table.concat(materialList, ','), table.concat(ids, ',')
end

local function needsPhysicalMaterial(entry)
    if not entry then return false end
    local material = lower(entry.material)
    local state = lower(entry.materialState)
    return material == '' or material == 'basic'
        or state == 'unknown' or state == 'pending' or state == 'not_required'
end

local function auditKind(index, kind, records)
    local total, realCount, technicalCount, uniqueSuggestions, ambiguousSuggestions, noSuggestion = 0, 0, 0, 0, 0, 0
    local skippedExternal = 0

    for _, rec in ipairs(records) do
        local id = lower(rec and rec.id)
        local entry = id ~= '' and equipmentStats.getEntry(id) or nil
        if entry and needsPhysicalMaterial(entry) then
            if not inRequiemEquipmentScope(id, entry) then
                local group = lower(entry.sourceGroup)
                if group == 'oaab' or group == 'td' then skippedExternal = skippedExternal + 1 end
            else
                total = total + 1
                local technical = isTechnical(id, rec)
                if technical then
                    technicalCount = technicalCount + 1
                else
                    realCount = realCount + 1
                    local method, suggested, bases = suggestionFor(index, kind, rec, id)
                    if method == 'exact_model' or method == 'exact_model+native_stats' then
                        uniqueSuggestions = uniqueSuggestions + 1
                    elseif method == 'ambiguous_exact_model' then
                        ambiguousSuggestions = ambiguousSuggestions + 1
                    else
                        noSuggestion = noSuggestion + 1
                    end

                    if requiemDebugEnabled() then print(string.format(
                        '%s ITEM|kind=%s|id=%s|name=%s|model=%s|type=%s|source=%s|sourceGroup=%s|material=%s|materialState=%s|smithingPolicy=%s|craftable=%s|upgradeable=%s|suggestMethod=%s|suggestMaterial=%s|suggestBases=%s',
                        TAG,
                        esc(kind), esc(id), esc(rec and rec.name), esc(normalizedModel(rec)), esc(rec and rec.type),
                        esc(entry.source), esc(entry.sourceGroup), esc(entry.material), esc(entry.materialState), esc(entry.smithingPolicy),
                        tostring(entry.craftable), tostring(entry.upgradeable),
                        esc(method), esc(suggested), esc(bases))) end
                end
            end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s SUMMARY|kind=%s|inScopeBasicOrUnresolved=%d|realLogged=%d|technicalSkipped=%d|externalNotAllowlistedSkipped=%d|uniqueModelSuggestions=%d|ambiguousModelSuggestions=%d|noModelSuggestion=%d',
        TAG, kind, total, realCount, technicalCount, skippedExternal, uniqueSuggestions, ambiguousSuggestions, noSuggestion)) end
end

local function auditOnce()
    if ran then return end
    ran = true

    if requiemDebugEnabled() then print(string.format('%s BEGIN|version=v0.96z81di|mode=development-only|gameplayChanges=physical-material-classification-complete|scope=base-esms+manifest-supported-external|approvedExternal=%d|technicalItems=summary-only|rule=physical-material-independent-of-smithing-policy', TAG, countApprovedExternal())) end
    local index = buildIndex()
    auditKind(index, 'weapon', Weapon.records)
    auditKind(index, 'armor', Armor.records)
    if requiemDebugEnabled() then print(TAG .. ' END|next=review-remaining-ambiguous-and-no-model-materials') end
end

return {
    engineHandlers = {
        onPlayerAdded = auditOnce,
    },
}
