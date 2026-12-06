local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').packGuar
local owner, mode, danger, observer, attacker, hitUntil
local elapsed, running, destination = 0, false, nil
local approaching=false

local function gait(run)
    if running == run then return end
    running=run
    core.sendGlobalEvent('RqCityPackGait',{actor=self.object,run=run})
end
local function stop()
    if destination then I.AI.removePackages('Travel') end
    destination,approaching=nil,false
    gait(false)
end
local function travel(point,run)
    local package = I.AI.getActivePackage()
    if not destination or not package or package.type ~= 'Travel'
            or (point-destination):length() >= cfg.repathDistance then
        I.AI.startPackage{type='Travel',destPosition=point}
        destination=point
    end
    gait(run)
end
local function retreat(origin)
    approaching=false
    local away=self.position-origin
    away=util.vector3(away.x,away.y,0)
    local distance=away:length()
    if distance >= cfg.retreatDistance then stop(); return end
    if distance < 1 then away=self.rotation*util.vector3(0,1,0) else away=away/distance end
    local package = I.AI.getActivePackage()
    if destination and running and package and package.type == 'Travel'
            and (destination-origin):length() >= cfg.retreatDistance-cfg.retreatMargin
            and (destination-self.position):length() > cfg.stopDistance then return end
    local options={agentBounds=types.Actor.getPathfindingAgentBounds(self),includeFlags=nearby.NAVIGATOR_FLAGS.Walk,
        searchAreaHalfExtents=util.vector3(cfg.navSearch,cfg.navSearch,cfg.navSearch)}
    for _,angle in ipairs({0,math.pi/4,-math.pi/4,math.pi/2,-math.pi/2}) do
        local dir=util.vector3(away.x*math.cos(angle)-away.y*math.sin(angle),
            away.x*math.sin(angle)+away.y*math.cos(angle),0)
        local point=nearby.findNearestNavMeshPosition(self.position+dir*(cfg.retreatDistance-distance+cfg.retreatMargin),options)
        if point and (point-origin):length() > distance and
                nearby.findPath(self.position,point,options) == nearby.FIND_PATH_STATUS.Success then
            travel(point,true)
            return
        end
    end
    stop()
end
local function noteHit(actor)
    attacker,hitUntil=actor,core.getSimulationTime()+cfg.hitMemorySeconds
    core.sendGlobalEvent('RqCityPackAttacked',{actor=self.object})
end
I.Combat.addOnHitHandler(function(hit)
    if hit.successful and hit.attacker then noteHit(hit.attacker) end
end)
local function update(dt)
    if not mode or types.Actor.isDead(self) then return end
    elapsed=elapsed+dt
    -- Cancel our own approach as soon as the owner's near edge is reached.
    if approaching and mode == 'follow' and not danger and not attacker
            and owner and owner:isValid() and self.cell:isInSameSpace(owner)
            and (owner.position-self.position):length() <= cfg.stopDistance then stop() end
    if elapsed >= cfg.updateSeconds then
        elapsed=0
        local enemy=I.AI.getTargets('Combat')[1]
        if enemy then noteHit(enemy); I.AI.removePackages('Combat') end
        if hitUntil and core.getSimulationTime() >= hitUntil then attacker,hitUntil=nil,nil end
        local outside=owner and owner:isValid() and self.cell.isExterior and self.cell:isInSameSpace(owner)
        local threat=attacker or (outside and danger and observer)
        if threat and threat:isValid() and self.cell:isInSameSpace(threat) and not types.Actor.isDead(threat) then
            retreat(threat.position)
        elseif outside and danger then
            retreat(owner.position)
        elseif outside and mode == 'follow' then
            local offset=self.position-owner.position
            local distance=offset:length()
            local package=approaching and I.AI.getActivePackage()
            if distance > cfg.followDistance or distance > cfg.stopDistance and package and package.type=='Travel' then
                -- Aim for the near side, interpolating the height on slopes.
                local point=owner.position+offset*(cfg.stopDistance/distance)
                travel(point,distance > cfg.runDistance)
                approaching=true
            else stop() end
        else stop() end
    end
end
local function sync() core.sendGlobalEvent('RqCityPackSync',{actor=self.object}) end
return {engineHandlers={
    onActive=sync,onUpdate=update,
    onSave=function() return {attacker=attacker,hitUntil=hitUntil} end,
    onLoad=function(s)
        attacker,hitUntil=s and s.attacker,s and s.hitUntil
        owner,mode,destination,running,approaching=nil,nil,nil,nil,false
    end,
},eventHandlers={
    RqCityPackOrder=function(e)
        if not mode then
            I.AI.removePackages('Wander')
            I.AI.removePackages('Travel')
        end
        owner,mode,danger,observer=e.owner,e.mode,e.danger,nil
        -- Detection reports runtime IDs, including dynamically spawned actors.
        if danger and e.source and self:isActive() then
            for _,actor in ipairs(nearby.actors) do
                if actor.id == e.source then observer=actor; break end
            end
        end
        elapsed=cfg.updateSeconds
    end,
}}
