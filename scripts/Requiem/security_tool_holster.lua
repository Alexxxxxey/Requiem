-- Shared native weapon-sheath gate for equipment changes and security tools.
-- Keep the real weapon equipped until its unequip motion has finished.
local animation = require('openmw.animation')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').security.toolPresentation
local Actor, Weapon = types.Actor, types.Weapon
local groups = {}
for _, entry in ipairs({
    {'weapononehand', 'ShortBladeOneHand', 'LongBladeOneHand', 'BluntOneHand', 'AxeOneHand'},
    {'weapontwohand', 'LongBladeTwoHand', 'BluntTwoClose'},
    {'weapontwowide', 'BluntTwoWide', 'SpearTwoWide', 'AxeTwoHand'},
    {'bowandarrow', 'MarksmanBow'}, {'crossbow', 'MarksmanCrossbow'}, {'throwweapon', 'MarksmanThrown'},
}) do
    for index=2,#entry do
        local kind = Weapon.TYPE[entry[index]]
        if kind ~= nil then groups[kind] = entry[1] end
    end
end
local M = {}

function M.beginToolStow(visualOnly)
    local held = Actor.getEquipment(self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not visualOnly and held and Weapon.objectIsInstance(held) then return M.begin() end
    local group = 'pickprobe'
    local first = animation.getTextKeyTime(self, group..': unequip start')
    local last = animation.getTextKeyTime(self, group..': unequip stop')
    local speed = animation.getSpeed(self, group)
    local duration = first and last and last>first and (last-first)/(speed and speed>0 and speed or 1)
        or cfg.toolStowFallbackSeconds
    local now = core.getRealTime()
    local state = {group=group, first=first, last=last, readyAt=now+duration+cfg.holsterEndGraceSeconds,
        deadline=now+cfg.holsterTimeoutSeconds, seen=false, progressAt=now, tool=true}
    if first and last and last>first and animation.hasGroup(self, group) then
        -- Both native picks and visual probes use the installed put-away keys.
        -- Nothing stance alone changes before this motion has actually ended.
        pcall(animation.cancel, self, group)
        local options = {startKey='unequip start', stopKey='unequip stop', loops=0,
            blendMask=animation.BLEND_MASK.RightArm, priority=animation.PRIORITY.Block, autoDisable=false,
            speed=speed and speed>0 and speed or 1}
        if I.AnimationController and I.AnimationController.playBlendedAnimation then
            state.owned = pcall(I.AnimationController.playBlendedAnimation, group, options)
        else state.owned = pcall(animation.playBlended, self, group, options) end
        if not state.owned then state.failed=true end
    end
    if not pcall(Actor.setStance, self, Actor.STANCE.Nothing) then state.failed=true end
    return state
end

function M.release(state)
    if state and (state.owned or state.failed) then pcall(animation.cancel, self, state.group) end
end

function M.begin(simulationClock, alreadyStowing)
    local weapon = Actor.getEquipment(self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if (not alreadyStowing and Actor.getStance(self) ~= Actor.STANCE.Weapon) or not weapon
        or not Weapon.objectIsInstance(weapon) then return nil end
    local record = Weapon.record(weapon)
    local group = record and groups[record.type]
    -- Native/replacer one-hand clips may use the alternate group name.
    if group == 'weapononehand' and animation.isPlaying(self, 'weapononehand1') then group = 'weapononehand1' end
    local first = group and animation.getTextKeyTime(self, group..': unequip start')
    local last = group and animation.getTextKeyTime(self, group..': unequip stop')
    local speed = group and animation.getSpeed(self, group)
    local duration = first and last and last > first and (last-first)/(speed and speed>0 and speed or 1)
        or cfg.holsterFallbackSeconds
    local now = simulationClock and core.getSimulationTime() or core.getRealTime()
    local state = {group=group, first=first, last=last, readyAt=now+duration+cfg.holsterEndGraceSeconds,
        deadline=now+cfg.holsterTimeoutSeconds, seen=false, simulationClock=simulationClock, allowTimedSettle=alreadyStowing}
    if not alreadyStowing and not pcall(Actor.setStance, self, Actor.STANCE.Nothing) then state.failed=true end
    return state
end

function M.waiting(state)
    if not state or state.failed then return false end
    local now = state.simulationClock and core.getSimulationTime() or core.getRealTime()
    local time = state.group and animation.getCurrentTime(self, state.group)
    local playing = state.group and animation.isPlaying(self, state.group)
    if playing and time and state.first and state.last and time >= state.first and time < state.last then
        if time ~= state.lastTime then state.progressAt, state.lastTime = now, time end
        if state.tool and now-(state.progressAt or now)>=cfg.holsterTimeoutSeconds then state.failed=true;return false end
        if state.simulationClock then
            state.deadline = state.progressAt + cfg.holsterTimeoutSeconds
        end
        if not state.tool and now>=state.deadline then state.failed=true;return false end
        state.seen=true
        return true
    end
    if state.seen and (not state.simulationClock or state.allowTimedSettle or (time and time >= state.last)) then
        return false
    end
    if state.tool and state.owned and time and state.last and time >= state.last and now >= state.readyAt then return false end
    if now >= state.deadline then state.failed=true; return false end
    if Actor.getStance(self) ~= Actor.STANCE.Nothing then return true end
    -- A drawn-weapon swap with authored keys waits for playback or its stop
    -- event. The stance can change well before a busy actor begins the clip.
    if state.simulationClock and not state.allowTimedSettle and state.first and state.first >= 0
        and state.last and state.last > state.first then return true end
    -- A low frame rate can skip the entire clip; missing keys use the shared
    -- fallback. Neither case replaces the weapon on the stance-change frame.
    return now < state.readyAt
end

return M
