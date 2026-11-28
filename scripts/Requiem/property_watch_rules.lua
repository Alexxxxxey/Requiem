-- Shared policy; all tuning is in balance_config.propertyWatch.
local M={}
function M.contains(list,id)
    for _,value in ipairs(list or {}) do if value==id then return true end end
    return false
end
function M.restricted(entry,cellId,cfg,playerId)
    if cfg.enabled~=true or entry.reviewStatus~='REVIEWED' or entry.access~='PRIVATE' then return false end
    if (cfg.permittedCells or {})[cellId] then return false end
    if M.contains(entry.ownerNpcIds,playerId) then return false end
    return true
end
-- Watching a visitor is independent of prohibiting access to the whole cell.
function M.watchable(entry,cellId,cfg,playerId)
    if M.restricted(entry,cellId,cfg,playerId) then return true end
    local shop=cfg.watchShopOwners==true and entry.kind=='SHOP'
        and (entry.access=='PUBLIC' or entry.access=='MIXED')
    local home=cfg.watchMixedHomes==true and (entry.kind=='MANOR' or entry.kind=='RESIDENCE')
        and entry.access=='MIXED'
    return cfg.enabled==true and entry.reviewStatus=='REVIEWED' and (shop or home)
        and not (cfg.permittedCells or {})[cellId] and not M.contains(entry.ownerNpcIds,playerId)
end
function M.witness(entry,id,cfg)
    if entry.kind=='SHOP' and entry.access~='PRIVATE' then
        return not (cfg.excludedNpcIds or {})[id] and M.contains(entry.ownerNpcIds,id)
    end
    return M.resident(entry,id,cfg)
end
function M.resident(entry,id,cfg)
    return not (cfg.excludedNpcIds or {})[id]
        and (M.contains(entry.residentNpcIds,id) or M.contains(entry.ownerNpcIds,id))
end
function M.confirmed(snapshot,threshold)
    return snapshot and snapshot.visualContact==true and snapshot.invisibilityActive~=true
        and snapshot.engineCombat~=true
        and (tonumber(snapshot.awarenessScore) or 0)>=threshold
        and snapshot.state~='COMBAT' and snapshot.state~='SEARCHING' and snapshot.state~='WARNING'
end
-- A head/FOV turn with an unobstructed non-invisible visitor is not hiding.
-- This prevents a movement lease; it never creates confirmed visual contact.
function M.checkNeeded(snapshot)
    return snapshot and (snapshot.lineOfSight==false or snapshot.invisibilityActive==true)
end
function M.guard(actor,types,cfg)
    if cfg.heardInvestigationEnabled~=true then return false end
    local override=(cfg.heardInvestigationNpcIds or {})[actor.recordId]
    if override~=nil then return override==true end
    local ok,classId=pcall(function() return types.NPC.record(actor).class end)
    return ok and (cfg.heardInvestigationClassIds or {})[tostring(classId or ''):lower()]==true
end
function M.audible(snapshot,minimum)
    local rate=snapshot and tonumber(snapshot.noiseRate) or 0
    return snapshot and snapshot.heardPoint and rate>0
        and rate>=minimum and snapshot.engineCombat~=true
        and snapshot.state~='COMBAT' and snapshot.state~='SEARCHING' and snapshot.state~='WARNING'
end
return M
