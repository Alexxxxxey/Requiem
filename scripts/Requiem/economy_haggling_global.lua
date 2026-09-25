---@omw-context global
-- Morrowind Requiem v0.92n permanent barter-disposition consequences.
-- Kept global because OpenMW only allows modifying another NPC's base
-- disposition from a global script (or from that NPC's own local script).

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')

local NPC = types.NPC
local PREFIX = '[Requiem:EconomyHaggleGlobal] '

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function onModifyDisposition(data)
    if type(data) ~= 'table' then return end
    local merchant = data.merchant
    local player = data.player
    local amount = tonumber(data.amount) or 0
    if not merchant or not player or not NPC.objectIsInstance(merchant) then return end
    if amount == 0 then return end

    local ok, before = pcall(NPC.getBaseDisposition, merchant, player)
    if not ok then
        if requiemDebugEnabled() then print(PREFIX .. 'FAIL|getBaseDisposition|' .. tostring(before)) end
        return
    end
    local target = clamp((tonumber(before) or 50) + amount, 0, 100)
    local okSet, err = pcall(NPC.setBaseDisposition, merchant, player, target)
    if not okSet then
        if requiemDebugEnabled() then print(PREFIX .. 'FAIL|setBaseDisposition|' .. tostring(err)) end
        return
    end

    if requiemDebugEnabled() then print(PREFIX .. string.format(
        'DISPOSITION|merchant=%s|baseBefore=%.0f|amount=%+.0f|baseAfter=%.0f|reason=%s',
        tostring(merchant.recordId), tonumber(before) or 0, amount, target, tostring(data.reason or 'haggle')
    )) end
end

return {
    eventHandlers = {
        RequiemEconomyModifyDisposition = onModifyDisposition,
    },
}
