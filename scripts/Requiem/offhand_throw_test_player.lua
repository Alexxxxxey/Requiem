---@omw-context player
-- Left-hand throw. Inventory choice and committed contacts are GLOBAL-owned.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local input=require('openmw.input')
local gameplayInput=require('scripts.Requiem.gameplay_input')
local storage=require('openmw.storage')
local animation=require('openmw.animation')
local camera=require('openmw.camera')
local ui=require('openmw.ui')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local common=require('scripts.Requiem.guard_common')
local aim=require('scripts.Requiem.elemental_projectile_aim')
local castAnimation=require('scripts.Requiem.cast_animation')
local rules=require('scripts.Requiem.offhand_throw_rules')
local inventory=require('scripts.Requiem.offhand_throw_inventory')
local debug=require('scripts.Requiem.debug_log')
local L=core.l10n(common.l10n)
local bindings=storage.playerSection('OMWInputBindings')
local function physicalInput()
    return bindings:get(common.offhandThrowBindingSettingKey)==nil and input.isKeyPressed(input.KEY.G)==true
end
gameplayInput.registerPhysical(common.offhandThrowActionKey..':physical',physicalInput)
local state,serial=nil,0
local heldLast=true -- Opening/loading with a held key is never a new throw.
local cooldownUntil=0
local SLOT=types.Actor.EQUIPMENT_SLOT
local startingAside=false
local hasPlayHook=I.AnimationController and type(I.AnimationController.addPlayBlendedAnimationHandler)=='function'
local blockedGroups={'weapononehand','weapononehand1','weapontwohand','weapontwowide',
    'bluntonehand','shortbladeonehand','bowandarrow','crossbow','throwweapon',
    'handtohand','spellcast','hit1','hit2','hit3','hit4','hit5','knockdown','knockout',
    'swimhit1','swimhit2','swimhit3','pickprobe'}
for _,profile in pairs(require('scripts.Requiem.balance_config').magicCasting.channelAnimation.profiles) do
    if profile.group then
        for _,variant in ipairs({'left','right','rightweapon','both'}) do
            blockedGroups[#blockedGroups+1]=profile.group..variant
            blockedGroups[#blockedGroups+1]=profile.group..'channel'..variant
        end
    end
end
local function rightHand()
    return types.Actor.getEquipment(self,SLOT.CarriedRight)
end
local function held()
    if bindings:get(common.offhandThrowBindingSettingKey)~=nil then
        return gameplayInput.booleanAction(common.offhandThrowActionKey)
    end
    return gameplayInput.filter(common.offhandThrowActionKey..':physical',physicalInput())
end
local function allowed()
    if not cfg.enabled or not gameplayInput.allowed() or types.Actor.isDead(self)
        or not types.Actor.canMove(self) or require('scripts.Requiem.physical_attack_gate').blocked(types.Actor,self,I.RequiemMovement)
        or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
        or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting)
        or not rules.canThrow(self) then return false end
    if input.getBooleanActionValue('Use')
        or (self.controls.use and self.controls.use~=self.ATTACK_TYPE.NoAttack) then return false end
    if I.OSSC and type(I.OSSC.isCasting)=='function' and I.OSSC.isCasting() then return false end
    if I.RequiemCastingController and I.RequiemCastingController.getMode()~='none' then return false end
    if I.RequiemStaffCasting and I.RequiemStaffCasting.isBusy() then return false end
    if I.RequiemGuard and I.RequiemGuard.getState()~='IDLE' then return false end
    for _,group in ipairs(blockedGroups) do
        local ownAside=state and state.aside and state.aside.group==group and state.aside.owns()
        if not ownAside and animation.isPlaying(self,group) then return false end
    end
    return true
end
local function clear(reason)
    local previous=state
    state=nil
    pcall(animation.removeVfx,self,cfg.vfxId)
    if previous and previous.timeline then previous.timeline.cancel()
    else pcall(animation.cancel,self,cfg.group) end
    if previous and previous.aside then previous.aside.cancel() end
    if previous then debug.print('[Requiem:OffhandThrow] END | '..tostring(reason)) end
end
local function current()
    return state and allowed() and rightHand()==state.rightWeapon
        and types.Actor.getStance(self)==state.stance and state.aside and state.aside.owns()
        and self.cell==state.cell and camera.getMode()==state.cameraMode
        and (state.released or inventory.getSelected()==state.item)
end
local function release()
    if not state or state.released or state.phase~='release' then return end
    if not current() then clear('interrupted-before-release');return end
    -- Same view-matrix/near-wall/reticle convergence as the existing staff aim.
    local origin,direction=aim.resolveStaff(cfg.aimFeet,cfg)
    state.released=true -- Consume the animation event before any external call.
    state.phase='recovery'
    animation.removeVfx(self,cfg.vfxId)
    if not origin then debug.print('[Requiem:OffhandThrow] RELEASE | near-wall');return end
    core.sendGlobalEvent('RequiemOffhandThrowLaunch',{actor=self.object,
        sequence=state.sequence,item=state.item,recordId=state.recordId,
        origin=origin,direction=direction,rightWeapon=state.rightWeapon,stance=state.stance})
    debug.print('[Requiem:OffhandThrow] RELEASE | '..state.recordId)
end
local function keyTime(key)
    local ok,value=pcall(animation.getTextKeyTime,self,cfg.group..': '..key)
    return ok and type(value)=='number' and value>=0 and value or nil
end
local function showKnife(model)
    pcall(animation.removeVfx,self,cfg.vfxId)
    return pcall(animation.addVfx,self,model,{boneName=cfg.socketBone,
        loop=true,vfxId=cfg.vfxId,useAmbientLight=false})
end
local function beginRelease()
    if not current() then clear('interrupted-before-resume');return end
    -- The selected original model follows the owned socket on the same KF
    -- clock as the arm, including the indefinite READY hold.
    if not state.timeline.resume() then
        clear('resume-unavailable');ui.showMessage(L('OffhandThrowTestUnavailable'));return
    end
    state.phase='release'
    state.deadline=core.getSimulationTime()+cfg.timeoutSeconds
    debug.print('[Requiem:OffhandThrow] RESUME | button-up')
end
local function start()
    if state or core.getSimulationTime()<cooldownUntil then return end
    local duels=require('scripts.Requiem.quest_duel_rules')
    if not duels.permission(self,'throw') then duels.reportViolation(self,'throw');return end
    if not allowed() then ui.showMessage(L('OffhandThrowTestBusy'));return end
    local item=inventory.getSelected()
    if not item then ui.showMessage(L('OffhandThrowNoSelection'));return end
    local record=types.Weapon.record(item)
    if not record or not record.model or record.model=='' then return end
    local first,ready,releaseTime,last=keyTime('start'),keyTime('ready'),keyTime('release'),keyTime('stop')
    if not first or not ready or not releaseTime or not last or ready<=first
        or releaseTime<=ready or last<=releaseTime
        or not animation.hasGroup(self,cfg.group) or not animation.hasBone(self,cfg.socketBone)
        or not hasPlayHook then
        ui.showMessage(L('OffhandThrowTestUnavailable'));return
    end
    serial=serial+1
    local timeline=castAnimation.new(function(message) debug.print('[Requiem:OffhandThrow] '..message) end)
    state={rightWeapon=rightHand(),cell=self.cell,cameraMode=camera.getMode(),item=item,recordId=record.id,
        stance=types.Actor.getStance(self),
        sequence=serial,releaseTime=releaseTime,stopTime=last,
        deadline=core.getSimulationTime()+cfg.windupSeconds+cfg.timeoutSeconds,
        phase='windup',timeline=timeline,released=false,releaseRequested=false}
    -- Extend the common prepared timeline only through an explicit visual route;
    -- ordinary spells/staves retain both-arm masks and same-state freeze/resume.
    local route={group=cfg.group,startKey='start',readyKey='ready',releaseKey='release',stopKey='stop',
        backend='native',mode='offhand-throw',leftArmOnly=true,clampAtReady=true,
        releaseSpeed=cfg.animationSpeed}
    if not timeline.start(route,cfg.windupSeconds,cfg.spellId) then
        clear('animation-unavailable');ui.showMessage(L('OffhandThrowTestUnavailable'));return
    end
    startingAside=true
    state.aside=castAnimation.holdRightArm(state.rightWeapon~=nil)
    startingAside=false
    if not state.aside or not showKnife(record.model) then
        clear('animation-unavailable');ui.showMessage(L('OffhandThrowTestUnavailable'));return
    end
    cooldownUntil=core.getSimulationTime()+cfg.cooldownSeconds
    debug.print('[Requiem:OffhandThrow] START | '..record.id..' | view='..tostring(state.cameraMode))
end
local function frame(dt)
    inventory.update(dt or 0) -- Inventory/ammo changes also arrive while paused.
    local down=held()
    if state and not current() then clear('interrupted') end
    if down and not heldLast then start() end
    if state and not down and heldLast then state.releaseRequested=true end
    heldLast=down
    if state then self.controls.use=self.ATTACK_TYPE.NoAttack end
end
local function update(dt)
    if not state or core.isWorldPaused() then return end
    if not current() then clear('interrupted');return end
    state.timeline.update(dt)
    if not state then return end
    local phase=state.timeline.phase()
    if phase=='none' then clear('finished');return end
    if phase=='hold' then
        state.phase='hold';state.deadline=nil -- G can be held indefinitely.
        if state.releaseRequested then beginRelease() end
    end
    if not state then return end
    local ok,time=pcall(animation.getCurrentTime,self,cfg.group)
    if not ok or type(time)~='number' or time<0 then clear('animation-lost');return end
    -- Poll as well as listening: a long frame may cross both release and stop.
    if time>=state.releaseTime then release() end
    if state and ((state.phase=='recovery' and time>=state.stopTime)
        or (state.deadline and core.getSimulationTime()>=state.deadline)) then clear('finished') end
end
local function reset()
    clear('load-or-inactive');heldLast=true;cooldownUntil=0
end
if hasPlayHook then
    I.AnimationController.addPlayBlendedAnimationHandler(function(group)
        -- Shared OSSC groups must be released BEFORE a real cast plays them:
        -- replaying an existing group can otherwise keep the frozen sequence.
        if not startingAside and state and state.aside and group==state.aside.group then
            clear('weapon-pose-yield')
        end
    end)
end
if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler(cfg.group,function(_,key)
        if key==cfg.group..': release' or key=='release' then release() end
    end)
end
return {interfaceName='RequiemOffhandThrowTest',interface={
        isBusy=function() return state~=nil end,
        getSelected=inventory.getSelected,
    },
    eventHandlers=inventory.eventHandlers,
    engineHandlers={onFrame=frame,onUpdate=update,onLoad=function(data)
        inventory.reset();serial=data and data.serial or 0;reset()
    end,onInactive=reset,
        onSave=function() return {serial=serial} end,onInit=function() inventory.reset();reset() end},
}
