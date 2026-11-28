---@omw-context player
-- Existing normal resolver plus explicit empowered spatial mode.
-- Input, preparation and payment remain owned by the common casting controller.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.randomTeleport or {}
local Actor = types.Actor
local TAG = '[Requiem:RandomTeleport]'

local safety=require('scripts.Requiem.teleport_safety')
local common=balance.spatialTeleport
local function number(v,f)return tonumber(v) or f end

local function navOptions()
    local options = {}
    if nearby.NAVIGATOR_FLAGS and nearby.NAVIGATOR_FLAGS.Walk then
        if cfg.walkOnly ~= false then
            options.includeFlags = nearby.NAVIGATOR_FLAGS.Walk
        else
            local flags = nearby.NAVIGATOR_FLAGS.Walk
            if nearby.NAVIGATOR_FLAGS.Swim then flags = flags + nearby.NAVIGATOR_FLAGS.Swim end
            if nearby.NAVIGATOR_FLAGS.OpenDoor then flags = flags + nearby.NAVIGATOR_FLAGS.OpenDoor end
            if nearby.NAVIGATOR_FLAGS.UsePathgrid then flags = flags + nearby.NAVIGATOR_FLAGS.UsePathgrid end
            options.includeFlags = flags
        end
    end
    local okBounds, bounds = pcall(Actor.getPathfindingAgentBounds, self)
    if okBounds and bounds then options.agentBounds = bounds end
    return options
end

local function distanceFromPlayer(pos)
    if not pos then return math.huge end
    local ok, d = pcall(function() return (pos - self.position):length() end)
    if not ok then return math.huge end
    return d
end

local function candidateAcceptable(pos, minDistance, maxDistance)
    if not pos then return false, math.huge end
    local d = distanceFromPlayer(pos)
    if d == math.huge then return false, d end
    -- findRandomPointAroundCircle is approximate, so allow a small overshoot.
    if d > maxDistance * cfg.radiusToleranceMultiplier then return false, math.huge end
    local safe=safety.safe(self,pos)
    if not safe or not safety.reachable(self,safe) then return false,math.huge end
    return d >= minDistance, d
end

local function randomPointByHelper(options, minDistance, maxDistance, attempts)
    if type(nearby.findRandomPointAroundCircle) ~= 'function' then return nil, nil, nil end
    local best, bestDistance = nil, -1.0
    for i = 1, attempts do
        local ok, pos = pcall(nearby.findRandomPointAroundCircle, self.position, maxDistance, options)
        if ok and pos then
            local accepted, distance = candidateAcceptable(pos, minDistance, maxDistance)
            if distance < math.huge and distance > bestDistance then
                best, bestDistance = pos, distance
            end
            if accepted then return pos, distance, 'random-navmesh' end
        end
    end
    return best, bestDistance, 'random-navmesh-fallback'
end

local function randomPointByNavigationRay(options, minDistance, maxDistance, attempts)
    if type(nearby.castNavigationRay) ~= 'function' then return nil, nil, nil end
    local best, bestDistance = nil, -1.0
    for _ = 1, attempts do
        local angle = math.random() * math.pi * 2.0
        local wantedDistance = minDistance + math.random() * math.max(0.0, maxDistance - minDistance)
        local desired = self.position + util.vector3(
            math.cos(angle) * wantedDistance,
            math.sin(angle) * wantedDistance,
            0
        )
        local ok, pos = pcall(nearby.castNavigationRay, self.position, desired, options)
        if ok and pos then
            local accepted, distance = candidateAcceptable(pos, minDistance, maxDistance)
            if distance < math.huge and distance > bestDistance then
                best, bestDistance = pos, distance
            end
            if accepted then return pos, distance, 'navigation-ray' end
        end
    end
    return best, bestDistance, 'navigation-ray-fallback'
end

local function resolveDestination(empowered)
    local minDistance = math.max(0.0, number(cfg.minDistance, 1500.0))
    local maxDistance = math.max(minDistance + 1.0, number(cfg.maxDistance, 3200.0))
    local fallbackMin = math.max(0.0, number(cfg.fallbackMinDistance, 300.0))
    local attempts = math.max(1, math.floor(number(cfg.attempts, 14)))
    local options = navOptions()
    local interior=self.cell and not self.cell.isExterior
    if interior then
        minDistance=cfg.interiorMinDistance
        fallbackMin=cfg.interiorMinDistance
    end

    if empowered then
        local best,bestDistance
        local rejected={}
        local tested=0
        local function reject(reason)
            rejected[reason]=(rejected[reason] or 0)+1
        end
        local function searchBand(lower,upper)
            for _=1,attempts do
                tested=tested+1
                local angle=math.random()*math.pi*2
                local distance=lower+math.random()*(upper-lower)
                local desired=self.position+util.vector3(math.cos(angle)*distance,math.sin(angle)*distance,0)
                options.searchAreaHalfExtents=util.vector3(common.randomSearchHorizontal,common.randomSearchHorizontal,common.randomSearchVertical)
                local candidate=nearby.findNearestNavMeshPosition(desired,options)
                if candidate then
                    local safe,reason=safety.safe(self,candidate)
                    if safe then
                        local d=(safe-self.position):length()
                        if d<=maxDistance*cfg.radiusToleranceMultiplier and d>=fallbackMin then
                            if d>=minDistance then return safe end
                            if not bestDistance or d>bestDistance then best,bestDistance=safe,d end
                        else reject('distance') end
                    else reject(reason or 'unsafe') end
                else reject('no-candidate-navmesh') end
            end
        end
        local point=searchBand(minDistance,maxDistance)
        local method='safe-unrestricted'
        local scale=cfg.empoweredFallbackRadiusScale
        if interior then
            -- No distance floor indoors. Bounded shrinking disks also sample
            -- small rooms reliably when the full-radius search misses them.
            local radius=maxDistance
            for _=1,cfg.interiorNearSearchPasses do
                if point then break end
                radius=radius*scale
                point=searchBand(minDistance,radius)
                method='safe-unrestricted-fallback'
            end
        else
            local upper=minDistance
            while not point and not best and upper>fallbackMin do
                local lower=math.max(fallbackMin,upper*scale)
                point=searchBand(lower,upper)
                upper=lower
            end
        end
        if not point then point=best;method='safe-unrestricted-fallback' end
        -- Empowered is also allowed to use an ordinary reachable point when
        -- disconnected sampling missed all valid islands in a cramped room.
        if not point then
            point=resolveDestination(false)
            method='safe-reachable-fallback'
        end
        if cfg.debugLogging and requiemDebugEnabled() then
            local reasons={}
            for reason,count in pairs(rejected) do reasons[#reasons+1]=reason..'='..count end
            table.sort(reasons)
            print(TAG..' SEARCH | interior='..tostring(not self.cell.isExterior)..' | samples='..tested
                ..' | accepted='..tostring(point~=nil)..' | '..table.concat(reasons,','))
        end
        return point,point and method or 'no-safe-destination'
    end

    local pos, distance, method = randomPointByHelper(options, minDistance, maxDistance, attempts)
    if pos and distance and distance >= minDistance then
        return safety.safe(self,pos),method
    end

    local rayPos, rayDistance, rayMethod = randomPointByNavigationRay(options, minDistance, maxDistance, attempts)
    if rayPos and rayDistance and rayDistance >= minDistance then
        return safety.safe(self,rayPos),rayMethod
    end

    -- Tight interiors may simply not contain a point as far away as the normal
    -- escape radius. Prefer a shorter valid teleport over consuming the spell
    -- with no movement at all.
    local bestPos, bestDistance, bestMethod = pos, distance or -1.0, method
    if rayPos and (rayDistance or -1.0) > (bestDistance or -1.0) then
        bestPos, bestDistance, bestMethod = rayPos, rayDistance, rayMethod
    end
    if bestPos and bestDistance and bestDistance >= fallbackMin then
        return safety.safe(self,bestPos),bestMethod
    end

    return nil,'no-safe-reachable-destination'
end

return require('scripts.Requiem.teleport_local_cast')(cfg,'RequiemRandomTeleport','RequiemRandomTeleportRequest',resolveDestination)
