---@omw-context player
-- Relay shared evidence to reviewed home residents and shop owners; policy owns reactions.
local core=require('openmw.core')
local self=require('openmw.self')
local nearby=require('openmw.nearby')
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.propertyWatch
local catalog=require('scripts.Requiem.property_catalog')
local rules=require('scripts.Requiem.property_watch_rules')

local function onPulse(data)
    if type(data)~='table' or not self.cell or self.cell.isExterior then return end
    local id=self.cell.id
    local entry=catalog.lookup(id)
    if not rules.watchable(entry,id,cfg,self.recordId) then return end
    local sourceId=tostring(data.sourceId or '')
    if sourceId=='' then return end
    -- The observer's clear pulse has ttl=0; it must invalidate cached contact too.
    local ttl=math.max(0,math.min(tonumber(data.ttl) or balance.stealthPrototype.pulseTtlSeconds,
        balance.stealthPrototype.pulseTtlSeconds))
    for _,actor in ipairs(nearby.actors) do
        if tostring(actor.id)==sourceId and actor:isValid() and types.NPC.objectIsInstance(actor)
            and actor.cell and actor.cell.id==id and rules.witness(entry,actor.recordId,cfg) then
            -- Forward loss-of-contact/zero-score pulses too, so old sight is invalidated.
            actor:sendEvent('RequiemPropertyWatchPerception',{
                sourceId=sourceId,player=self.object,cellId=id,expiresAt=core.getSimulationTime()+ttl,
                visualContact=data.awarenessVisualContact==true or data.visualContact==true,
                awarenessScore=tonumber(data.awarenessScore) or tonumber(data.score) or 0,
                invisibilityActive=data.invisibilityActive==true,state=data.state,
                engineCombat=data.engineCombat==true,
                -- Existing sight factors are forwarded for WAIT diagnostics only.
                lineOfSight=data.lineOfSight,inFront=data.inFront,
                fovFactor=data.fovFactor,visibilityFactor=data.visibilityFactor,
                noiseRate=data.noiseRate,heardX=data.heardX,heardY=data.heardY,heardZ=data.heardZ,
            })
            return -- nil preserves delivery to the existing Threat/Sneak Eye consumer.
        end
    end
end

return {eventHandlers={Requiem_ThreatPulse=onPulse}}
