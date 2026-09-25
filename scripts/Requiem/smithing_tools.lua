---@omw-context player global
-- Morrowind Requiem v0.96z80zm — shared smithing hammer capability rules.
-- Existing Morrowind Armorer hammers are reused as technical gates for
-- Requiem crafting/tempering. Repair Prongs are intentionally excluded.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor, Item, Repair = types.Actor, types.Item, types.Repair
local cfg = (((balance.perks or {}).smithing or {}).tools or {})

local M = {}

local function lower(v) return string.lower(tostring(v or '')) end

local defs = {}
for _, entry in ipairs(cfg.hammers or {}) do
    defs[lower(entry.recordId)] = {
        recordId = lower(entry.recordId),
        quality = tonumber(entry.quality) or 0,
    }
end

function M.enabled()
    return cfg.enabled ~= false
end

function M.requirementForSkill(skill)
    if not M.enabled() then return nil end
    skill = math.max(0, tonumber(skill) or 0)
    local best = nil
    for _, entry in ipairs(cfg.minimumQualityBySkill or {}) do
        local threshold = math.max(0, tonumber(entry.skill) or 0)
        if skill >= threshold and (not best or threshold >= best.skill) then
            best = {
                skill = threshold,
                quality = math.max(0, tonumber(entry.quality) or 0),
                recordId = lower(entry.recordId),
            }
        end
    end
    return best
end

function M.recordQuality(recordId)
    recordId = lower(recordId)
    local def = defs[recordId]
    local fallback = def and def.quality or 0
    if Repair and Repair.record and recordId ~= '' then
        local ok, rec = pcall(Repair.record, recordId)
        if ok and rec and tonumber(rec.quality) then
            return tonumber(rec.quality), rec
        end
    end
    return fallback, nil
end

local function itemUsable(item)
    if not item then return false end
    local okValid, valid = pcall(function() return item:isValid() end)
    if okValid and valid == false then return false end
    if Item and Item.itemData then
        local ok, data = pcall(Item.itemData, item)
        if ok and data and data.condition ~= nil and tonumber(data.condition) and tonumber(data.condition) <= 0 then
            return false
        end
    end
    return true
end

function M.inventoryHammers(actor)
    local out, seen = {}, {}
    if not M.enabled() or not actor or not Actor or not Repair then return out end
    local okInv, inv = pcall(Actor.inventory, actor)
    if not okInv or not inv then return out end
    local okAll, items = pcall(function() return inv:getAll(Repair) end)
    if not okAll or not items then return out end
    for _, item in ipairs(items) do
        local id = lower(item and item.recordId)
        local def = defs[id]
        if def and itemUsable(item) then
            local q, rec = M.recordQuality(id)
            local existing = seen[id]
            if existing then
                existing.count = existing.count + math.max(1, math.floor(tonumber(item.count) or 1))
            else
                local row = {
                    recordId = id,
                    item = item,
                    record = rec,
                    quality = q,
                    count = math.max(1, math.floor(tonumber(item.count) or 1)),
                }
                out[#out + 1] = row
                seen[id] = row
            end
        end
    end
    table.sort(out, function(a, b)
        if math.abs((a.quality or 0) - (b.quality or 0)) > 0.0001 then
            return (a.quality or 0) < (b.quality or 0)
        end
        return a.recordId < b.recordId
    end)
    return out
end

function M.select(hammers, selectedRecordId)
    selectedRecordId = lower(selectedRecordId)
    for i, tool in ipairs(hammers or {}) do
        if tool.recordId == selectedRecordId then return tool, i end
    end
    if hammers and #hammers > 0 then return hammers[#hammers], #hammers end -- auto-best
    return nil, 0
end

function M.cycle(hammers, selectedRecordId, delta)
    if not hammers or #hammers == 0 then return nil end
    local _, index = M.select(hammers, selectedRecordId)
    if index <= 0 then index = #hammers end
    index = ((index - 1 + (tonumber(delta) or 0)) % #hammers) + 1
    return hammers[index]
end

function M.qualifies(tool, skill)
    if not M.enabled() then return true, nil end
    local req = M.requirementForSkill(skill)
    if not req then return true, nil end
    if not tool then return false, req end
    return (tonumber(tool.quality) or 0) + 0.0001 >= req.quality, req
end

function M.hasSelectedHammer(actor, recordId, requiredQuality)
    if not M.enabled() or (tonumber(requiredQuality) or 0) <= 0 then return true end
    recordId = lower(recordId)
    if recordId == '' or not defs[recordId] then return false end
    local required = math.max(0, tonumber(requiredQuality) or 0)
    for _, tool in ipairs(M.inventoryHammers(actor)) do
        if tool.recordId == recordId and (tonumber(tool.quality) or 0) + 0.0001 >= required then
            return true
        end
    end
    return false
end

function M.requirementRecord(skill)
    local req = M.requirementForSkill(skill)
    if not req or not Repair or not Repair.record then return nil, req end
    local ok, rec = pcall(Repair.record, req.recordId)
    return ok and rec or nil, req
end

return M
