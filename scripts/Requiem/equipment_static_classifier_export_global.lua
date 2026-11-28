---@omw-context global
-- Morrowind Requiem v0.96z81da STATIC WEAPON CLASSIFICATION EXPORT
-- Development-only audit: compares exact WeaponRecord model + type in OpenMW,
-- but NEVER changes gameplay policy. Accepted rows are intended to be converted
-- into equipment_static_classification.lua offline and committed explicitly.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local catalog = require('scripts.Requiem.equipment_catalog')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local manifest = require('scripts.Requiem.equipment_set_manifest')

local Weapon = types.Weapon
local TAG = '[Requiem:StaticWeaponClassify]'
local ran = false

local function lower(v) return string.lower(tostring(v or '')) end

local function esc(v)
    local s = tostring(v or '')
    -- Percent-escape delimiters/control bytes so the log remains machine-readable.
    return (s:gsub('([%%|=\r\n\t])', function(c)
        return string.format('%%%02X', string.byte(c))
    end))
end

local function normalizedModel(record)
    local value = lower(record and record.model or '')
    value = string.gsub(value, '\\', '/')
    value = string.gsub(value, '^%s+', '')
    value = string.gsub(value, '%s+$', '')
    return value
end

local function modelKey(record)
    local model = normalizedModel(record)
    if model == '' or not record or record.type == nil then return '' end
    return tostring(record.type) .. '|' .. model
end

local function hasEnchant(record)
    if not record then return false end
    local value = record.enchant
    return value ~= nil and tostring(value) ~= ''
end

local function isAmmo(record)
    if not record or record.type == nil then return false end
    return record.type == Weapon.TYPE.Arrow or record.type == Weapon.TYPE.Bolt
end

local function perkList(entry)
    local out = {}
    for _, id in ipairs((entry and entry.requiredPerks) or {}) do
        out[#out + 1] = tostring(id)
    end
    table.sort(out)
    return table.concat(out, ',')
end

local function policySignature(entry)
    return table.concat({
        lower(entry and entry.material),
        lower(entry and (entry.temperMaterial or entry.material)),
        tostring(entry and entry.materialPerk or ''),
        perkList(entry),
        tostring(entry and entry.maxTier or ''),
        tostring(entry and entry.multiplier or ''),
    }, '|')
end

local function buildCanonicalIndex()
    local index = {}
    for id, support in pairs((manifest or {}).items or {}) do
        if support.kind == 'weapon' and support.supported == true
            and support.upgradeable == true and support.artifact ~= true then
            local entry = equipmentStats.getEntry(id)
            if entry and entry.sourceGroup == 'base' and entry.artifact ~= true then
                local ok, rec = pcall(Weapon.record, id)
                if ok and rec and not isAmmo(rec) and not hasEnchant(rec) then
                    local key = modelKey(rec)
                    if key ~= '' then
                        local policy = {
                            recordId = lower(id),
                            material = lower(entry.material),
                            temperMaterial = lower(entry.temperMaterial or entry.material),
                            materialPerk = tostring(entry.materialPerk or ''),
                            requiredPerks = entry.requiredPerks or {},
                            maxTier = entry.maxTier,
                            multiplier = entry.multiplier,
                            model = normalizedModel(rec),
                            weaponType = rec.type,
                        }
                        local sig = policySignature(policy)
                        local slot = index[key]
                        if not slot then
                            index[key] = { signature = sig, policy = policy, bases = { policy.recordId } }
                        elseif slot.signature == sig then
                            slot.bases[#slot.bases + 1] = policy.recordId
                            table.sort(slot.bases)
                            if policy.recordId < slot.policy.recordId then slot.policy = policy end
                        else
                            slot.ambiguous = true
                            slot.bases[#slot.bases + 1] = policy.recordId
                            table.sort(slot.bases)
                        end
                    end
                end
            end
        end
    end
    return index
end

local function exportOnce()
    if ran then return end
    ran = true

    local index = buildCanonicalIndex()
    local total, enchanted, candidates, ambiguous, noMatch = 0, 0, 0, 0, 0
    local explicit, artifacts = 0, 0

    if requiemDebugEnabled() then print(TAG .. ' BEGIN|version=v0.96z81da|mode=development-only|gameplayModelInference=false') end

    for _, rec in ipairs(Weapon.records) do
        local id = lower(rec and rec.id)
        local cat = id ~= '' and (catalog.items or {})[id] or nil
        if cat and cat.sourceGroup == 'base' and not isAmmo(rec) then
            total = total + 1
            if hasEnchant(rec) then
                enchanted = enchanted + 1
                local support = (manifest.items or {})[id]
                local resolved = equipmentStats.getEntry(id)
                if support and (support.supported == true or support.upgradeable == false) then
                    explicit = explicit + 1
                elseif resolved and resolved.artifact == true then
                    artifacts = artifacts + 1
                else
                    local key = modelKey(rec)
                    local slot = key ~= '' and index[key] or nil
                    if slot and slot.ambiguous then
                        ambiguous = ambiguous + 1
                        if requiemDebugEnabled() then print(string.format(
                            '%s AMBIGUOUS|id=%s|model=%s|weaponType=%s|bases=%s',
                            TAG, esc(id), esc(normalizedModel(rec)), esc(rec.type), esc(table.concat(slot.bases, ',')))) end
                    elseif slot and slot.policy and slot.policy.recordId ~= id then
                        candidates = candidates + 1
                        local p = slot.policy
                        if requiemDebugEnabled() then print(string.format(
                            '%s MATCH|id=%s|base=%s|model=%s|weaponType=%s|material=%s|temperMaterial=%s|materialPerk=%s|requiredPerks=%s|maxTier=%s|multiplier=%s|scripted=%s|source=%s',
                            TAG,
                            esc(id), esc(p.recordId), esc(p.model), esc(p.weaponType),
                            esc(p.material), esc(p.temperMaterial), esc(p.materialPerk),
                            esc(perkList(p)), esc(p.maxTier), esc(p.multiplier),
                            tostring(tostring(rec.mwscript or '') ~= ''), esc(cat.source))) end
                    else
                        noMatch = noMatch + 1
                    end
                end
            end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s END|baseWeapons=%d|enchanted=%d|matches=%d|ambiguous=%d|noMatch=%d|explicit=%d|artifacts=%d|next=generate-static-lua',
        TAG, total, enchanted, candidates, ambiguous, noMatch, explicit, artifacts)) end
end

-- Historical manual weapon-classification audit only; not registered at startup.
return {
    eventHandlers = { RequiemStaticWeaponClassificationExport=exportOnce },
}
