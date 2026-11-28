---@omw-context player
-- All Requiem teleports share one one-shot presentation after actual arrival.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local animation=require('openmw.animation')
local cfg=require('scripts.Requiem.balance_config').spatialTeleport.arrivalVfx
local debug=require('scripts.Requiem.debug_log')
local pending
local function reset() pending=nil end
local function update(dt)
    if not pending or core.isWorldPaused() then return end
    pending.left=pending.left-math.max(0,dt)
    if self.cell and self.cell.id==pending.cellId
        and (self.position-pending.position):length()<=cfg.positionTolerance then
        pending=nil
        local effect=core.magic.effects.records[cfg.effectId]
        local ok,record=pcall(types.Static.record,effect and effect.hitStatic or '')
        if ok and record and record.model then
            local played,err=pcall(animation.addVfx,self,record.model,{
                particleTextureOverride=effect.particle or '',loop=false})
            if not played and debug.enabled() then debug.print('[Requiem:TeleportVfx] '..tostring(err)) end
        end
    elseif pending.left<=0 then pending=nil end
end
return {eventHandlers={RequiemTeleportArrival=function(data)
    pending={cellId=data.cellId,position=data.position,left=cfg.timeoutSeconds}
end},engineHandlers={onUpdate=update,onLoad=reset,onInit=reset}}
