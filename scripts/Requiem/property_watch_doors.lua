-- Door interaction on an actor's already selected route.
-- Never reads the player, changes locks, or replaces native activation handlers.
local M={}
function M.new(self,nearby,types,util,cfg,log,requestUnlock,onRequest)
    local elapsed,retry=cfg.doorProbeSeconds,0
    local report=log or function() end
    local function tryOpen(door,hitPosition)
        if cfg.openDoors~=true or retry>0 or not door or not hitPosition then return false end
        local ok,result=pcall(function()
            local Door,Lockable=types.Door,types.Lockable
            if not Door or not Lockable or not door:isValid() or door.enabled==false
                or not self.cell or not door.cell or self.cell.id~=door.cell.id
                or not Door.objectIsInstance(door) or Door.isTeleport(door)
                or not Door.isClosed(door)
                or Lockable.getTrapSpell(door)~=nil then return false end
            local bounds=types.Actor.getPathfindingAgentBounds(self)
            local from=self.position+util.vector3(0,0,bounds.halfExtents.z)
            if (hitPosition-from):length()>cfg.doorReachDistance then return false end
            -- Only the caller's global owner can authorise a locked route.
            -- Property Watch supplies no callback and retains its old policy.
            if Lockable.isLocked(door) then return requestUnlock and requestUnlock(door)==true or false end
            -- isClosed excludes opening/closing/open doors, so normal toggle
            -- activation cannot accidentally close a door already being opened.
            door:activateBy(self.object)
            report('DOOR_OPEN_REQUEST | record='..tostring(door.recordId)..' | object='..tostring(door.id))
            return true
        end)
        if not ok then
            retry=cfg.doorRetrySeconds
            report('DOOR_ERROR | '..tostring(result):gsub('[\r\n]',' '))
            return false
        end
        if result then
            retry=cfg.doorRetrySeconds
            if onRequest then onRequest(door) end
        end
        return result==true
    end
    local function probe(destination,dt)
        if dt<=0 then return false end
        retry=math.max(0,retry-dt);elapsed=elapsed+dt
        if cfg.openDoors~=true or not destination or elapsed<cfg.doorProbeSeconds or retry>0 then return false end
        elapsed=0
        local ok,result=pcall(function()
            local position=self.position
            local delta=destination-position
            local distance=math.sqrt(delta.x*delta.x+delta.y*delta.y)
            if distance==0 then return false end
            local bounds=types.Actor.getPathfindingAgentBounds(self)
            local half=bounds.halfExtents
            local radius=math.sqrt(half.x*half.x+half.y*half.y)
            local direction=util.vector3(delta.x/distance,delta.y/distance,0)
            local side=util.vector3(-direction.y,direction.x,0)
            local length=math.min(cfg.doorReachDistance,distance+cfg.doorProbePastPointDistance)
            local collision=nearby.COLLISION_TYPE
            for _,offset in ipairs({0,-radius,radius}) do
                local from=position+util.vector3(0,0,half.z)+side*offset
                local hit=nearby.castRay(from,from+direction*length,{ignore=self.object,
                    collisionType=collision.World+collision.Door+collision.HeightMap})
                -- Only the first physical hit may be activated. A door behind
                -- a wall never becomes a candidate through a door-only ray.
                if hit and hit.hit and tryOpen(hit.hitObject,hit.hitPos) then return true end
            end
            return false
        end)
        if not ok then
            retry=cfg.doorRetrySeconds
            report('DOOR_ERROR | '..tostring(result):gsub('[\r\n]',' '))
            return false
        end
        return result==true
    end
    return {tryOpen=tryOpen,probe=probe,
        reset=function() elapsed=cfg.doorProbeSeconds;retry=0 end}
end
return M
