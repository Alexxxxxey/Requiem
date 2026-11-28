-- Transient presentation owned by security_hidden_traps_player. Tool selection
-- and condition authority stay with their existing owners. Snapshot the model
-- before wear can consume the last probe; no disposable inventory item is made.
local animation = require('openmw.animation')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').security.hiddenTraps.inspectionView
local holster = require('scripts.Requiem.security_tool_holster')
local Actor = types.Actor
local RIGHT = Actor.EQUIPMENT_SLOT.CarriedRight
local VFX_ID = 'requiem_probe_inspection'
local M, state = {}, nil

local function carried(item)
    return item and item:isValid() and item.count > 0 and item.parentContainer == self.object
end

local function right()
    return Actor.getEquipment(self, RIGHT)
end

local function setRight(item)
    local equipment = {}
    for slot, equipped in pairs(Actor.getEquipment(self)) do equipment[slot] = equipped end
    equipment[RIGHT] = item
    return pcall(Actor.setEquipment, self, equipment)
end

local function removeVisual()
    pcall(animation.removeVfx, self, VFX_ID)
end

local function openingHand()
    local previous = carried(state.previous) and state.previous or nil
    local stance = state.stance
    if state.previous and not previous and stance == Actor.STANCE.Weapon then stance = Actor.STANCE.Nothing end
    return previous, stance
end

local function finishHand(completed)
    if not state then return end
    removeVisual()
    state.visible = false
    holster.release(state.stow)
    if state.phase == 'playing' then pcall(animation.cancel, self, 'pickprobe') end
    if state.transferRequested then state = nil; return end
    if completed and state.after then
        local after = state.after
        state.after, state.phase = nil, 'handoff'
        state.deadline = core.getRealTime()+cfg.settleTimeoutSeconds
        pcall(Actor.setStance, self, Actor.STANCE.Nothing)
        if after() == false then M.finish() end
        return
    end
    state.after = nil
    -- A request cancelled before its first update never touched the hands.
    if not state.submitted then
        local _, stance = openingHand()
        if state.holster then pcall(Actor.setStance, self, stance) end
        state = nil; return
    end
    local current, previous = right(), openingHand()
    if current and current ~= previous then state = nil; return end
    -- Supersede even an unapplied clear request, preserving fresh other slots.
    pcall(Actor.setStance, self, Actor.STANCE.Nothing)
    setRight(previous)
    state.phase = 'restoring'
    state.deadline = core.getRealTime() + cfg.settleTimeoutSeconds
end

function M.finish(completed, immediate)
    if not state then return end
    if state.visible and not immediate then
        state.completed = completed == true
        if not completed then state.after = nil end
        if state.phase ~= 'stowing' then
            state.stow = holster.beginToolStow(true)
            state.phase = 'stowing'
        end
        return
    end
    finishHand(completed)
end

function M.start(probe, object, play)
    if state then return false end
    local record = probe and types.Probe.record(probe)
    if not record or not record.model or record.model == '' then return false end
    if not animation.hasGroup(self, 'pickprobe') then return false end
    -- A legacy directly equipped probe already has its native hand model.
    if right() == probe then play(object); return true end
    removeVisual()
    state = {previous=right(), stance=Actor.getStance(self), model=record.model,
        object=object, play=play, phase='requested', cell=self.cell,
        deadline=core.getRealTime()+cfg.settleTimeoutSeconds}
    -- Begin on update. Cancellation before the first rendered frame must not
    -- leave an unobserved native hand clear queued.
    return true
end

function M.update()
    if not state then return false end
    local now = core.getRealTime()
    if state.phase == 'stowing' then
        if right() ~= nil then M.finish(false, true); return state ~= nil end
        if not state.transferRequested and ((I.UI and I.UI.getMode() ~= nil) or core.isWorldPaused()
            or self.cell ~= state.cell or Actor.stats.dynamic.health(self).current <= 0) then
            state.completed, state.after = false, nil
        end
        if holster.waiting(state.stow) then return true end
        finishHand(state.completed and not state.stow.failed)
        return state ~= nil
    end
    if state.phase == 'transfer-holster' then
        if holster.waiting(state.holster) then return true end
        state = nil; return false
    end
    if state.phase == 'transfer-restore' then
        if right() == openingHand() or right() ~= nil or now >= state.deadline then state = nil;return false end
        setRight(openingHand()); return true
    end
    if state.phase == 'handoff' then
        if now >= state.deadline then M.finish() end
        return state ~= nil
    end
    if state.phase == 'restoring' then
        local previous, stance = openingHand()
        local current = right()
        if current == previous then
            pcall(Actor.setStance, self, stance)
            state = nil
        elseif current or now >= state.deadline then state = nil
        else setRight(previous) end
        return state ~= nil
    end
    local mode = I.UI and I.UI.getMode()
    if mode ~= nil or core.isWorldPaused() or self.cell ~= state.cell
        or Actor.stats.dynamic.health(self).current <= 0 then
        M.finish(); return state ~= nil
    end
    local current = right()
    if current and current ~= state.previous then M.finish(false, true); return state ~= nil end
    if state.phase == 'requested' then
        if not state.holster then
            state.holster = holster.begin()
            if state.holster then state.phase = 'holstering'; return true end
        end
        if not setRight(nil) then M.finish(); return state ~= nil end
        state.submitted, state.phase = true, 'clearing'
        return true
    elseif state.phase == 'holstering' then
        if holster.waiting(state.holster) then return true end
        if state.holster.failed then M.finish(); return state ~= nil end
        state.phase = 'requested'
        state.deadline = now+cfg.settleTimeoutSeconds
    elseif state.phase == 'clearing' then
        if current then
            if now >= state.deadline then M.finish() end
            return state ~= nil
        end
        pcall(Actor.setStance, self, Actor.STANCE.Weapon)
        local bone = animation.hasBone(self, 'Weapon Bone') and 'Weapon Bone' or 'Bip01 R Hand'
        local shown = pcall(animation.addVfx, self, state.model, {
            boneName=bone, loop=true, vfxId=VFX_ID, useAmbientLight=false})
        state.visible = shown
        if not shown or not state.play(state.object) then M.finish(); return state ~= nil end
        state.phase = 'playing'
        state.seen = animation.isPlaying(self, 'pickprobe')
        local start = animation.getTextKeyTime(self, 'pickprobe: start')
        local stop = animation.getTextKeyTime(self, 'pickprobe: stop')
        local duration = start and stop and stop > start and stop-start or cfg.durationFallbackSeconds
        state.deadline = now + duration + cfg.endGraceSeconds
    elseif state.phase == 'playing' then
        local playing = animation.isPlaying(self, 'pickprobe')
        if playing then state.seen = true end
        if current then M.finish(false, true)
        elseif (state.seen and not playing) or now >= state.deadline then M.finish(not playing) end
    end
    return state ~= nil
end

function M.after(action)
    if not state or state.phase == 'restoring' or state.phase == 'handoff' then return false end
    state.after = action
    return true
end

function M.save()
    if not state or (not state.submitted and not state.holster) then return nil end
    local previous, stance = openingHand()
    return {previous=previous, stance=stance}
end

-- The existing lockpick owner takes over the native hand. Transfer the opening
-- weapon/stance instead of leaving a delayed restoration behind its new pick.
function M.handoff()
    if not state then return nil end
    local snapshot = M.save()
    if not snapshot then removeVisual(); state=nil; return nil end
    state.transferRequested, state.after = true, nil
    if state.visible then M.finish(false)
    elseif state.phase == 'holstering' then state.phase = 'transfer-holster'
    elseif state.phase == 'restoring' then state.phase = 'transfer-restore'
    else state = nil end
    snapshot.pending = state ~= nil
    return snapshot
end

function M.busy() return state ~= nil end

function M.load(data)
    removeVisual()
    if state then holster.release(state.stow) end
    if state and state.phase == 'playing' then pcall(animation.cancel, self, 'pickprobe') end
    state = nil
    if type(data) ~= 'table' then return end
    state = {previous=data.previous, stance=data.stance, submitted=true, phase='loading'}
    M.finish(false, true)
end

return M
