---@omw-context player
local camera = require('openmw.camera')
local core = require('openmw.core')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local util = require('openmw.util')
local orb = require('scripts.Requiem.balance_config').magic.alteration.spells.requiem_alt_light.orb

local elapsed, lastPosition, lastCell, lit = 0, nil, nil, nil
local motion = require('scripts.Requiem.light_wisp_motion')
local follow = {}

local function clearFollow()
    follow = {}
    lastPosition, lastCell = nil, nil
end

local function update(dt)
    if dt <= 0 then return end
    elapsed = elapsed + dt
    if lit == false and elapsed < 0.10 then return end
    elapsed = 0
    local effect = Actor.activeEffects(self):getEffect(orb.effectId)
    local active = effect.magnitude > 0 and not Actor.isDead(self)
    if not active then
        if lit ~= false then
            core.sendGlobalEvent('RequiemLightWisp', {})
            clearFollow()
        end
        lit = false
        return
    end

    -- Track the actor, including in first person where rendered bounds contain
    -- the arms and weapon. The offset stays upright when looking up or down.
    local feet = self.position
    local head = camera.getTrackedPosition()
    local standingHeight = Actor.getPathfindingAgentBounds(self).halfExtents.z * 2
    local height = head.z - feet.z
    if height <= 0 or height > standingHeight * 1.5 then height = standingHeight end
    head = feet + util.vector3(0, 0, height)
    local cell = self.cell
    local position = motion.position(follow, head, self.object, dt)
    if position ~= lastPosition or cell.id ~= lastCell then
        core.sendGlobalEvent('RequiemLightWisp', {position=position, origin=feet, cellId=cell.id})
        lastPosition, lastCell = position, cell.id
    end
    lit = true
end

local marks={}
local function activeMarks()
    local result={}
    local now=core.getSimulationTime()
    for _,mark in ipairs(marks) do
        if mark.expires>now then
            result[#result+1]={key=mark.key,kind='light',iconId='light',nameKey='SpellLightName',
                spellId='requiem_alt_light_target',duration=mark.duration,remaining=mark.expires-now}
        end
    end
    return result
end

return {interfaceName='RequiemTargetLight',interface={getActiveStatuses=activeMarks},
eventHandlers={RequiemActiveLightMarks=function(active)marks=active end},engineHandlers={
    onUpdate=update,
    onActive=function() lit, lastPosition, lastCell = nil, nil, nil end,
    onTeleported=clearFollow,
    onSave=function()
        if follow.head then return follow end
    end,
    onLoad=function(saved)
        marks={}
        clearFollow()
        lit = nil
        if saved then follow = saved end
    end,
}}
