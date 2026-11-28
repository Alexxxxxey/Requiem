-- Shared live perk-derived values; no raw skill scaling.
local balance=require('scripts.Requiem.balance_config')
local I=require('openmw.interfaces')
local cfg=balance.spatialTeleport
local M={}
function M.mastery()
    local perks=I.RequiemPerks
    return perks and perks.isActive and perks.isActive(cfg.masteryPerkId)==true or false
end
function M.cooldown() return M.mastery() and cfg.masteryCooldownSeconds or cfg.cooldownSeconds end
function M.aimedRange() return M.mastery() and balance.aimedTeleport.masteryMaxDistance or balance.aimedTeleport.maxDistance end
function M.dodgeMultiplier() return M.mastery() and cfg.masteryDodgeDistanceMultiplier or 1 end
return M
