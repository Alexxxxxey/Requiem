---@omw-context global
-- Global-only item condition write used by Requiem Guard.
-- Local actor scripts decide the durability loss; the global context performs
-- the itemData mutation, mirroring OpenMW's intended ownership model.

local types = require('openmw.types')
local common = require('scripts.Requiem.guard_common')

local function onConditionLoss(data)
    if type(data) ~= 'table' or not data.item then
        return
    end

    local amount = math.max(0.0, tonumber(data.amount) or 0.0)
    if amount <= 0.0 then
        return
    end

    local ok, itemData = pcall(types.Item.itemData, data.item)
    if not ok or not itemData or itemData.condition == nil then
        return
    end

    itemData.condition = math.max(0.0, (tonumber(itemData.condition) or 0.0) - amount)
end

return {
    eventHandlers = {
        [common.durabilityEvent] = onConditionLoss,
    },
}
