-- Owned record identities, not material/name inference or numeric balance.
-- Keep the cursed native base for transformations; only equipment metadata
-- resolves to its ordinary source. No equipment catalogs load on import.
local M = {}
local definitions = {
    {'daedric longsword', 'rq_cursed_daedric_longsword', 'weapon', 'Daedric Longsword'},
    {'daedric shortsword', 'rq_cursed_daedric_shortsword', 'weapon', 'Daedric Shortsword'},
    {'daedric mace', 'rq_cursed_daedric_mace', 'weapon', 'Daedric Mace'},
    {'daedric war axe', 'rq_cursed_daedric_war_axe', 'weapon', 'Daedric War Axe'},
    {'daedric claymore', 'rq_cursed_daedric_claymore', 'weapon', 'Daedric Claymore'},
    {'daedric battle axe', 'rq_cursed_daedric_battle_axe', 'weapon', 'Daedric Battle Axe'},
    {'daedric spear', 'rq_cursed_daedric_spear', 'weapon', 'Daedric Spear'},
    {'daedric warhammer', 'rq_cursed_daedric_warhammer', 'weapon', 'Daedric Warhammer'},
    {'daedric_shield', 'rq_cursed_daedric_shield', 'armor', 'Daedric Shield'},
    {'daedric_towershield', 'rq_cursed_daedric_towershield', 'armor', 'Daedric Tower Shield'},
}
local bySource, byCursed = {}, {}
for _, row in ipairs(definitions) do
    bySource[row[1]], byCursed[row[2]] = row, row
end

local function nativeId(value)
    if type(value) == 'string' then return value end
    if not value then return '' end
    local ok, id = pcall(function() return value.recordId end)
    if not ok or not id then ok, id = pcall(function() return value.id end) end
    return ok and id and tostring(id) or ''
end

local function lower(value) return string.lower(tostring(value or '')) end

-- Builder metadata is copied so consumers cannot mutate the identity map.
function M.definitions()
    local out = {}
    for _, row in ipairs(definitions) do
        out[#out + 1] = {sourceId=row[1], cursedId=row[2], kind=row[3], englishName=row[4]}
    end
    return out
end

function M.cursedId(sourceId)
    local row = bySource[lower(nativeId(sourceId))]
    return row and row[2] or nil
end

local function enchantOrigin(id)
    -- The enchanting authority publishes its current-save origins here. Reads
    -- are lazy: authored ordinary/cursed items do not retain this projection.
    local ok, source = pcall(function()
        local section = require('openmw.storage').globalSection('RequiemDaedraEquipmentOrigins')
        local origins = section:get('origins')
        return origins and origins[lower(id)] or nil
    end)
    return ok and source or nil
end

function M.sourceInfo(value)
    local id, seen = nativeId(value), {}
    for _ = 1, 16 do
        local key = lower(id)
        if key == '' or seen[key] then return nil end
        seen[key] = true
        local row = byCursed[key]
        if row then
            return {recordId=row[2], cursedId=row[2], originalId=row[1],
                sourceId=row[1], kind=row[3], cursed=true}
        end
        -- Owned transformations use generated native records. A plain authored
        -- record ID cannot acquire a curse from a name/model/material match.
        if string.sub(key, 1, 10) ~= 'generated:' then return nil end
        -- Poison origins retain tempered records; the shared upgrade cache
        -- unwraps both without changing a cursed base into an ordinary one.
        local ok, original = pcall(function()
            return require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(value)
        end)
        if ok and original and lower(original) ~= key then
            id, value = tostring(original), tostring(original)
        else
            local source = enchantOrigin(id)
            if not source or lower(source) == key then return nil end
            id, value = tostring(source), tostring(source)
        end
    end
    return nil
end

function M.originalId(value)
    local info = M.sourceInfo(value)
    return info and info.originalId or nil
end

function M.isCursed(value) return M.sourceInfo(value) ~= nil end

return M
