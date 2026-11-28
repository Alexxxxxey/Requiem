-- Shared referral/rank authority for the visible offer and GLOBAL settlement.
-- Discovery belongs to native quest journals, which already save with the game.
local types=require('openmw.types')
local cfg=require('scripts.Requiem.balance_config').economy.guildFences
local M={}
local profiles={}
if cfg.enabled then
    for _,p in ipairs(cfg.profiles)do profiles[p.recordId]=p end
end
function M.profile(actor)
    if not actor or not types.NPC.objectIsInstance(actor)then return nil end
    return profiles[tostring(actor.recordId):lower()]
end
function M.eligible(player,p)
    if not player or not p then return false end
    local ok,rank=pcall(types.NPC.getFactionRank,player,cfg.factionId)
    if not ok or type(rank)~='number' or rank<p.minimumRank then return false end
    local checked,expelled=pcall(types.NPC.isExpelled,player,cfg.factionId)
    return checked and expelled==false
end
function M.authorized(player,actor)
    local p=M.profile(actor)
    if not p or not M.eligible(player,p)then return false end
    local ok,stage=pcall(function()return types.Player.quests(player)[p.questId].stage end)
    return ok and type(stage)=='number' and stage>=cfg.discoveryStage
end
function M.tradeInfoId(p)return 'req_fence_'..p.key..'_trade'end
return M
