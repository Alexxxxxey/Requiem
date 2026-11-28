-- Rest admission shares the property catalog, but never changes legal access,
-- witness detection, bed records or their original scripts.
local types=require('openmw.types')
local M={}
local function named(v)return v~=nil and v~='' end

function M.cellAllowed(player,entry,cfg,quests,globals,permittedCells)
    local cellId=player.cell.id:lower()
    if permittedCells[cellId] then return true end
    for _,id in ipairs(entry.ownerNpcIds or {})do
        if id==player.recordId then return true end
    end
    local grant=cfg.housing[cellId]
    if not grant then return false end
    if grant.quest then
        local quest=quests[grant.quest]
        if quest and quest.stage>=grant.stage and (not grant.maxStage or quest.stage<=grant.maxStage) then return true end
    end
    return grant.global and (globals[grant.global] or 0)~=0 or false
end

function M.allowed(player,target,entry,cfg,quests,globals,permittedCells)
    if not cfg.enabled then return true end
    if target then
        if not target:isValid() or target.cell~=player.cell or target.enabled==false then
            return false,'PropertyRestUnavailable'
        end
        -- A whole-cell invitation does not override the original bed script:
        -- that script still has to admit Rest before reaching this check.
        if M.cellAllowed(player,entry,cfg,quests,globals,permittedCells) then return true end
        local owner=target.owner
        local foreign=named(owner.recordId) and owner.recordId~=player.recordId
        local faction=owner.factionId
        if named(faction)then
            local ok,rank=pcall(types.NPC.getFactionRank,player,faction)
            foreign=foreign or not ok or rank<(owner.factionRank or 1)
                or types.NPC.isExpelled(player,faction)
        end
        -- This is the same live reference permission used by native rented
        -- beds/quest grants. Never clear an owner or write its global.
        if foreign and named(target.globalVariable) and (globals[target.globalVariable] or 0)~=0 then
            foreign=false
        end
        if foreign then return false,'PropertyRestOwnedBed' end
        return true -- unowned, own, faction-permitted or rented bed
    end
    if not player.cell or player.cell.isExterior or entry.restPolicy~='RESTRICTED' then return true end
    if M.cellAllowed(player,entry,cfg,quests,globals,permittedCells)then return true end
    return false,'PropertyRestForeignBuilding'
end
return M
