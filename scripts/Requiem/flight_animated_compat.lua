-- Shared Requiem-side Flight Animated adapter for spell and staff pose owners.
-- Uses the normal animation-handler chain; external code/assets stay read-only.
local animation=require('openmw.animation')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local self=require('openmw.self')
local camera=require('openmw.camera')
local types=require('openmw.types')
local cfg=require('scripts.Requiem.balance_config').magicCasting.channelAnimation
local M={}
function M.new(log)
    local flightSettings=require('openmw.storage').playerSection('Settings_FlightAnimated')
    local flightAnimatedPresent=false
    local flightRefreshRemaining=nil
    log=log or function()end
    local function hasGroup(group)
        local ok,value=pcall(animation.hasGroup,self,group)
        return ok and value==true
    end
    -- Flight Animated 0.71 owns third-person locomotion/idle while native Levitate
    -- is active. Keep the logical channel alive but relinquish our upper-body pose.
    local function available(profileKey)
        local profile = (cfg.profiles or {})[profileKey] or {}
        if not profile.flightAnimatedCompatibility or not flightAnimatedPresent then return false end
        if camera.getMode() == camera.MODE.FirstPerson or flightSettings:get('animations') ~= true then return false end
        local race = types.NPC.races.records[types.NPC.record(self).race]
        -- Match Flight's beast-race opt-out; don't remove our fallback pose there.
        return race and not race.isBeast and hasGroup('idleflight')
    end

    -- Flight polls native Levitate every 0.1 s. A walk/run already playing when
    -- that poll flips its state receives no new engine animation event. Re-submit
    -- it once after the poll through the normal handler chain; Flight chooses the
    -- replacement. Do not copy its animation maps or force a flight pose ourselves.
    local function refreshFlightLocomotion(dt)
        if not flightRefreshRemaining then return end
        flightRefreshRemaining = flightRefreshRemaining - dt
        if flightRefreshRemaining > 0 then return end
        flightRefreshRemaining = nil
        local controls = self.controls
        if not controls or (controls.movement == 0 and controls.sideMovement == 0) then return end
        local ok, group = pcall(animation.getActiveGroup, self, animation.BONE_GROUP.LowerBody)
        if not ok or type(group) ~= 'string' or not (group:match('^walk') or group:match('^run')) then
            log('FLIGHT LOCOMOTION SKIP | lowerBody=' .. tostring(group) .. ' | ok=' .. tostring(ok))
            return
        end
        if I.AnimationController and I.AnimationController.playBlendedAnimation then
            local okLoops, loops = pcall(animation.getLoopCount, self, group)
            local options = { startKey='start', stopKey='stop',
                loops=okLoops and math.max(1, tonumber(loops) or 1) or 1,
                forceLoop=true, priority=animation.PRIORITY.Movement }
            local played, err = pcall(I.AnimationController.playBlendedAnimation, group, options)
            -- Flight sets skip only after playing its replacement. Remove the old
            -- land loop only in that case; otherwise retain the engine animation.
            if played and options.skip == true then pcall(animation.cancel, self, group) end
            local observed, active = pcall(animation.getActiveGroup, self, animation.BONE_GROUP.LowerBody)
            log('FLIGHT LOCOMOTION REFRESH | source=' .. group .. ' | ok=' .. tostring(played)
                .. ' | intercepted=' .. tostring(options.skip == true)
                .. ' | active=' .. tostring(observed and active or '<unavailable>')
                .. (played and '' or (' | error=' .. tostring(err))))
        end
    end

    local function probe()
        core.sendGlobalEvent('RequiemFlightAnimatedProbe', { actor = self.object })
    end

    return {
        available=available, probe=probe, update=refreshFlightLocomotion,
        begin=function() flightRefreshRemaining=cfg.flightAnimatedRefreshSeconds end,
        stop=function() flightRefreshRemaining=nil end,
        presence=function(data)
            flightAnimatedPresent=data and data.present==true
            log('FLIGHT PRESENCE | attached='..tostring(flightAnimatedPresent))
        end,
        reset=function() flightAnimatedPresent=false;flightRefreshRemaining=nil end,
    }
end
return M
