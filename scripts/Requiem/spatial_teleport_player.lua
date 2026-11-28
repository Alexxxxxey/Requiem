---@omw-context player
-- One lock and one saved cooldown for Aimed, Random and Mystic Dodge.
local core=require('openmw.core')
local rules=require('scripts.Requiem.spatial_teleport_rules')
local cfg=require('scripts.Requiem.balance_config').spatialTeleport
local remaining=0
local pending
local sequence=0
local function available() return pending==nil and remaining<=0 end
local function acquire()
    if not available() then return nil end
    sequence=sequence+1
    pending={token=sequence,duration=rules.cooldown()}
    return sequence
end
local function complete(token,success)
    if not pending or pending.token~=token then return end
    remaining=success and pending.duration or 0
    pending=nil
end
return {
    interfaceName='RequiemSpatialTeleport',
    interface={canUse=available,acquire=acquire,complete=complete,
        getRemaining=function()return pending and pending.duration or remaining end},
    engineHandlers={
        onUpdate=function(dt)
            if not core.isWorldPaused() then remaining=math.max(0,remaining-math.max(0,dt)) end
        end,
        onSave=function()return {remaining=remaining,pendingDuration=pending and pending.duration}end,
        onLoad=function(data)
            -- Never replay an in-flight teleport; conservatively retain its lock duration.
            local value=type(data)=='table' and tonumber(data.pendingDuration or data.remaining) or 0
            if not value or value~=value then value=0 end
            remaining=math.max(0,math.min(cfg.cooldownSeconds,value));pending=nil
        end,
        onInit=function()remaining=0;pending=nil end,
    },
}
