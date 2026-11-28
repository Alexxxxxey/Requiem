-- Shared native NPC-sex predicate for social checks and Silver Tongue trade.
-- Unknown records/sex do not qualify; never infer it from a name/race/voice.
local M = {}

function M.oppositeSex(NPC, player, target)
    if not target or not NPC.objectIsInstance(target) then return false end
    local okPlayer, playerRecord = pcall(NPC.record, player)
    local okTarget, targetRecord = pcall(NPC.record, target)
    if not okPlayer or not okTarget or not playerRecord or not targetRecord then return false end
    if type(playerRecord.isMale) ~= 'boolean' or type(targetRecord.isMale) ~= 'boolean' then return false end
    return playerRecord.isMale ~= targetRecord.isMale
end

return M
