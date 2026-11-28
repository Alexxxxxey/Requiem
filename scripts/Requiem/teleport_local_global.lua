-- GLOBAL final guard: same interior or continuous exterior world.
local world=require('openmw.world')
local destination=require('scripts.Requiem.teleport_destination')
local common=require('scripts.Requiem.balance_config').spatialTeleport
local debug=require('scripts.Requiem.debug_log')
return function(cfg,eventName)
    local last={}
    local function cast(data)
        if type(data)~='table' or not data.player or not data.player:isValid() then return end
        local actor=data.player
        if not data.token or last[actor.id]==data.token then return end
        last[actor.id]=data.token
        local ok=false
        local cell=actor.cell
        if cfg.enabled~=false and destination.allowed(actor) and cell and cell.id==data.cellId
            and (actor.position-data.origin):length()<=common.originTolerance then
            local p=data.destination
            local target=cell
            if cell.isExterior then
                local found,resolved=pcall(world.getExteriorCell,math.floor(p.x/8192),math.floor(p.y/8192),cell)
                target=found and resolved or nil
            end
            if target and (not cell.isExterior or (target.isExterior and target.worldSpaceId==cell.worldSpaceId)) then
                ok=destination.move(actor,target,p,actor.rotation)
            end
        end
        if cfg.debugLogging and debug.enabled() then debug.print('[Requiem:Mysticism:Teleport] EXECUTE | spell='..cfg.spellId..' | ok='..tostring(ok)..' | method='..tostring(data.method)) end
        actor:sendEvent(eventName..'Result',{token=data.token,success=ok==true})
    end
    return {eventHandlers={[eventName]=cast},engineHandlers={onLoad=function()last={}end,onInit=function()last={}end}}
end
