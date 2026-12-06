local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').packGuar
local plugin = 'Requiem_Cities_Lite.omwaddon'
if not core.contentFiles.has(plugin) then return {} end
local id = core.getFormId(plugin, 0x160)
local actorScript = 'scripts/requiem_cities_lite/pack_actor.lua'
local mode, announced, danger, source, recall
local elapsed, nextCall, hitUntil = 0, 0, 0

local function animal()
    return world.getObjectByFormId(id)
end
local function living(a)
    return a and a:isValid() and a.enabled and not types.Actor.isDead(a)
end
local function sameRoad(p,a)
    return p.cell and p.cell.isExterior and a.cell and a.cell.isExterior and p.cell:isInSameSpace(a)
end
local function sendOrder(a)
    local player=world.players[1]
    if player then player:sendEvent('RqCityPackOwned',{animal=a,mode=mode}) end
    a:sendEvent('RqCityPackOrder', {owner=world.players[1], mode=mode, danger=danger, source=source})
end
local function message(p,key)
    p:sendEvent('RqCityPackMessage',key)
end
local function update(dt)
    elapsed = elapsed + dt
    if elapsed < cfg.updateSeconds then return end
    elapsed = 0
    local p = world.players[1]
    if not p or announced then return end
    if world.mwscript.getGlobalVariables(p).rqcity_guar_sold ~= 1 then return end
    local a = animal()
    if not a:isValid() and not mode then
        world.getExteriorCell(-3,-2):getAll(types.Creature)
    end
    if living(a) then
        if not a:hasScript(actorScript) then a:addScript(actorScript) end
        if not mode then
            -- Velas hands over the animal on the road side of the closed gate.
            a:teleport(world.getExteriorCell(-3,-2),util.vector3(-19959,-8914,333),{onGround=true})
            mode = 'follow'
            message(p,'bought')
        end
        sendOrder(a)
    end
    announced = true
    if not living(a) then p:sendEvent('RqCityPackOwned',{animal=a,mode=mode}) end
end

I.Activation.addHandlerForType(types.Creature,function(a,p)
    if p ~= world.players[1] or a ~= animal() or not living(a) then return end
    if mode then p:sendEvent('RqCityPackCargo',a) else message(p,'keeper') end
    return false
end)

local function whistle(e)
    local p,a = world.players[1],animal()
    if not mode or e.player ~= p then return end
    if not living(a) then message(p,'lost'); return end
    if not sameRoad(p,a) then message(p,'outside'); return end
    local now = core.getSimulationTime()
    if now < nextCall then return end
    nextCall = now + cfg.whistleCooldown
    p:sendEvent('RqCityPackWhistleSound',{})
    if danger or e.danger or now < hitUntil then message(p,'danger'); return end
    recall = nil
    if (p.position-a.position):length() > cfg.recallDistance then
        recall = {cell=p.cell, origin=p.position, issued=now}
        p:sendEvent('RqCityPackFindRoad',{issued=now})
        return
    end
    mode = 'follow'
    sendOrder(a)
    message(p,mode)
end

local function arrival(e)
    local request = recall
    if not request or e.issued ~= request.issued then return end
    recall = nil
    local p,a = world.players[1],animal()
    if p ~= e.player or not living(a) or not sameRoad(p,a) or danger or e.danger or core.getSimulationTime() < hitUntil then return end
    if request.cell ~= p.cell or (p.position-request.origin):length() > cfg.navSearch then return end
    if (p.position-a.position):length() <= cfg.recallDistance then return end
    if not e.point or (e.point-p.position):length() > cfg.arrivalDistance+cfg.navSearch then
        message(p,'noRoad'); return
    end
    a:teleport(p.cell,e.point,{onGround=true})
    mode = 'follow'
    sendOrder(a)
    message(p,mode)
end

return {engineHandlers={
    onUpdate=update,
    onSave=function() return {mode=mode,hitUntil=hitUntil} end,
    onLoad=function(s) mode=s and s.mode; hitUntil=s and s.hitUntil or 0; announced=nil; danger=false; source=nil; recall=nil; nextCall=0 end,
},eventHandlers={
    RqCityPackCommand=function(e)
        local p,a=world.players[1],animal()
        if not mode or e.player ~= p or e.actor ~= a or e.expected ~= mode or not living(a)
            or not sameRoad(p,a) or danger or e.danger or core.getSimulationTime() < hitUntil
            or not require('scripts.Requiem.world_interaction_range').originsInRange(p,a,e.reach) then return end
        recall=nil
        mode=mode=='follow' and 'wait' or 'follow'
        sendOrder(a)
        message(p,mode)
    end,
    RqCityPackCall=whistle, RqCityPackArrival=arrival,
    RqCityPackGait=function(e)
        if mode and e.actor == animal() and living(e.actor) then
            local script=world.mwscript.getLocalScript(e.actor,world.players[1])
            if script then script.variables.hurry=e.run and 1 or 0 end
        end
    end,
    RqCityPackAttacked=function(e)
        if mode and e.actor == animal() then hitUntil=core.getSimulationTime()+cfg.hitMemorySeconds; recall=nil end
    end,
    RqCityPackSync=function(e)
        if mode and living(e.actor) and e.actor == animal() then sendOrder(e.actor) end
    end,
    RqCityPackDanger=function(e)
        if not mode or e.player ~= world.players[1] then return end
        danger,source=e.danger,e.source
        if danger then recall=nil end
        local a=animal()
        if living(a) then sendOrder(a) end
    end,
}}
