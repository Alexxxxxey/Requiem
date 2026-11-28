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

function M.isHammer(recordId)
    return defs[lower(recordId)] ~= nil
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

local function condition(item, record)
    local maximum=math.max(0,tonumber(record and record.maxCondition) or 0)
    local ok,data=pcall(Item.itemData,item)
    if not ok or not data then return nil,maximum end
    local current=tonumber(data.condition)
    if current==nil or current<0 then current=maximum end
    return math.max(0,current),math.max(maximum,current)
end

local function itemUsable(item,record)
    if not item or (tonumber(item.count) or 0)<=0 then return false end
    local okValid, valid = pcall(function() return item:isValid() end)
    if okValid and valid == false then return false end
    local current=condition(item,record)
    return current~=nil and current>0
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
        local q,rec=M.recordQuality(id)
        if def and itemUsable(item,rec) then
            local remaining,maximum=condition(item,rec)
            local existing = seen[id]
            if existing then
                existing.count = existing.count + math.max(1, math.floor(tonumber(item.count) or 1))
                -- Display and consume the same concrete, most-used copy.
                if remaining<existing.condition or remaining==existing.condition and tostring(item.id)<tostring(existing.item.id) then
                    existing.item=item;existing.condition=remaining;existing.maxCondition=maximum
                end
            else
                local row = {
                    recordId = id,
                    item = item,
                    record = rec,
                    quality = q,
                    count = math.max(1, math.floor(tonumber(item.count) or 1)),
                    condition=remaining,maxCondition=maximum,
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

function M.useCost(action)
    if not M.enabled() then return 0 end
    local enabled=action=='craft' and cfg.consumeUseOnCraft or action=='temper' and cfg.consumeUseOnTemper
    return enabled and math.max(0,math.floor(tonumber(cfg.useCost) or 0)) or 0
end

-- Pure admission. A supplied concrete instance is never replaced with another
-- copy when it was removed, exhausted, transferred or changed after the preview.
function M.prepareUse(actor,recordId,requiredQuality,item,action)
    if not M.enabled() then return {cost=0} end
    recordId=lower(recordId)
    local okValid,valid=pcall(function()return item and item:isValid() end)
    if not okValid or not valid then return nil,'missing_tool' end
    if not item or not defs[recordId] or lower(item.recordId)~=recordId or item.parentContainer~=actor then return nil,'missing_tool' end
    local q,record=M.recordQuality(recordId)
    if not itemUsable(item,record) then return nil,'missing_tool' end
    if q+0.0001<math.max(0,tonumber(requiredQuality) or 0) then return nil,'tool_too_weak' end
    return {actor=actor,item=item,recordId=recordId,cost=M.useCost(action)}
end

-- Called only after the transaction has produced its result (or the protected
-- PLAYER ledger has acknowledged it). Retained receipts can retry a failed
-- native operation without applying an accepted wear/deletion twice.
local function returnRemainder(receipt)
    if not receipt.remainder then return true end
    local ok=pcall(function() receipt.remainder:moveInto(Actor.inventory(receipt.actor)) end)
    if not ok then return false,'tool_remainder_move_failed' end
    receipt.remainder=nil
    return true
end

local function invalidHandle(receipt)
    -- A previous split may already have succeeded. Preserve those copies even
    -- if the selected handle subsequently disappears before wear can finish.
    local ok,reason=returnRemainder(receipt)
    if not ok then return false,reason end
    return false,'tool_handle_invalid'
end

function M.consumeUse(receipt)
    if not receipt or (tonumber(receipt.cost) or 0)<=0 then return true end
    if not receipt.spent then
        local item=receipt.item
        local okCount,count=pcall(function()return tonumber(item.count) end)
        if okCount and count==0 then
            -- The exact reserved copy was consumed/removed after committing the
            -- action. Never charge a substitute from the remaining inventory.
            receipt.spent=true
        else
            local okValid,valid=pcall(function()return item and item:isValid() end)
            if not okCount or not count or not okValid or not valid then return invalidHandle(receipt) end
            local _,record=M.recordQuality(receipt.recordId)
            if lower(item.recordId)~=receipt.recordId then return invalidHandle(receipt) end
            if count>1 then
                local ok,remainder=pcall(item.split,item,count-1)
                if not ok or not remainder then return false,'tool_split_failed' end
                receipt.remainder=remainder
            end
            local before=condition(item,record)
            if before==nil then return false,'tool_condition_failed' end
            local after=math.max(0,before-receipt.cost)
            local ok
            if after<=0 then
                -- Do not write zero: native repair tools can otherwise turn into
                -- zero-count handles. Remove exactly the isolated exhausted copy.
                ok=pcall(item.remove,item,1)
            else
                ok=pcall(function() Item.itemData(item).condition=after end)
            end
            if not ok then return false,'tool_condition_failed' end
            receipt.spent=true
        end
    end
    return returnRemainder(receipt)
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
