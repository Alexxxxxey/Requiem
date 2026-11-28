-- One recognition predicate for owned action witnesses. Geometry, light,
-- concealment and awareness are supplied by the existing stealth observer.
local core=require('openmw.core')
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local M={}
function M.recognized(sight,ordinary)
    -- Illusion's existing conspicuous public-action exception is opt-out for
    -- theft: taking a thing uses ordinary acquired visual recognition.
    local open=not ordinary and sight and sight.sneaking==false
        and type(sight.openActionVisualRate)=='number' and sight.openActionVisualRate>0
    local cone=sight and sight.awarenessVisualContact==true and sight.inFront==true
        and type(sight.visualRate)=='number' and sight.visualRate>0
    local known=sight and (not ordinary and sight.sneaking==false
        or type(sight.visualAutoConfirmReason)=='string'
        or (sight.cachedAwarenessVisualContact==true
            and type(sight.awarenessScore)=='number' and sight.awarenessScore>=cfg.warningThreshold
            and type(sight.awarenessSampleAgeSeconds)=='number' and sight.awarenessSampleAgeSeconds>=0
            and sight.awarenessSampleAgeSeconds<=cfg.pulseTtlSeconds))
    return sight~=nil and cfg.enabled~=false and sight.fresh==true and sight.playerProfileReady==true
        and type(sight.distance)=='number' and sight.distance>=0
        and sight.distance<=math.max(0,tonumber(core.getGMST('fAlarmRadius')) or 0)
        and sight.lineOfSight==true and (open==true or (ordinary or sight.sneaking~=false) and cone==true)
        and sight.invisibilityActive~=true
        and type(sight.sampleAgeSeconds)=='number' and sight.sampleAgeSeconds>=0
        and sight.sampleAgeSeconds<=cfg.pulseTtlSeconds and known==true
end
-- Unknown leaders and cycles cannot supply independent testimony.
function M.followsPlayer(p,node,visiting)
    if node==p.player then return true end
    local row=p.actors[node.id]
    if not row or not row.reply or visiting[node.id] then return nil end
    visiting[node.id]=true
    local unknown=false
    for _,leader in ipairs(row.reply.follow) do
        if not leader:isValid() then unknown=true
        else
            local result=M.followsPlayer(p,leader,visiting)
            if result==true then visiting[node.id]=nil;return true end
            if result==nil then unknown=true end
        end
    end
    visiting[node.id]=nil
    if unknown then return nil end
    return false
end
return M
