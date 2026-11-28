---@omw-context player
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local camera = require('openmw.camera')
local input = require('openmw.input')
local furnitureInput=require('scripts.Requiem.furniture_input')
local approach = require('scripts.Requiem.bed_approach')
local anim = require('openmw.animation')
local step = require('scripts.Requiem.furniture_step')
local frameFurniture = require('scripts.Requiem.furniture_camera')
local util = require('openmw.util')
local ui = require('openmw.ui')
local motion = require('scripts.Requiem.bed_motion')
local cfg = require('scripts.Requiem.balance_config').nightRest
local view = require('scripts.Requiem.character_preview_camera')
local log = require('scripts.Requiem.debug_log')
local Player = types.Player
local L = core.l10n('Requiem')
local controls = {'Controls','Jumping','Fighting','Magic','ViewMode','Looking'}
local tag = 'RequiemBed'
local scene, restorePose, nativeBed, cameraOffset
local furnitureHints=require('scripts.Requiem.furniture_hints').new('bed',function()
    return scene~=nil and scene.phase=='resting' and not restorePose
end)
local admission = require('openmw.storage').globalSection('RequiemBedActivation')
local maskDeadline
local function releaseAdmission()
    if maskDeadline then
        ui._setWindowDisabled(I.UI.WINDOW.WaitDialog,false)
        maskDeadline=nil
    end
end
local function prepareAdmission(bed)
    -- Only entry consumes the native chooser. A lying actor, unsupported bed
    -- or native-animation fallback needs WaitDialog::onOpen to run: it hides
    -- the separate progress window before showing the hours chooser.
    if scene or bed and (nativeBed==bed or not motion.playerBed(bed)) then return end
    maskDeadline=core.getRealTime()+cfg.restMenuTimeoutSeconds
    ui._setWindowDisabled(I.UI.WINDOW.WaitDialog,true)
end
admission:subscribe(require('openmw.async'):callback(function(_,key)
    if key~='bed' or scene or I.UI.getMode() or not Player.isCharGenFinished(self)
        or not Player.getControlSwitch(self,Player.CONTROL_SWITCH.Controls) then return end
    prepareAdmission()
end))

local function move(which)
    core.sendGlobalEvent('RequiemPlayerBedMove',{actor=self.object,bed=scene.bed,north=scene.north,fit=scene.fit,move=which,
        token=scene.token,matchPose=scene.bridge~=nil and (which=='enter' or which=='mount' or which=='adjust' or which=='exit')})
end

local function walking()
    return scene.phase=='camera' or scene.phase=='walk'
end

local function ownView()
    view.lease(tag,true)
    camera.setMode(camera.MODE.Static,true)
    for _, key in ipairs(controls) do Player.setControlSwitch(self,Player.CONTROL_SWITCH[key],false) end
end

local function finish()
    if not scene then return end
    I.RequiemPropertyRest.cancel()
    furnitureHints.destroy()
    step.endBedLead(self,scene.path,true)
    step.endBedLead(self,scene.bridge,true)
    step.cancel(self,scene.bridge)
    if walking() or scene.phase=='turn' then approach.stop(self) end
    if scene.poseOwned and anim.hasAnimation(self) then anim.cancel(self,scene.group) end
    for key, value in pairs(scene.switches) do Player.setControlSwitch(self,Player.CONTROL_SWITCH[key],value) end
    view.lease(tag,false)
    view.restore(scene.view)
    scene, restorePose, cameraOffset = nil, false, nil
end

local function leave()
    if scene.phase ~= 'exit' then
        step.endBedLead(self,scene.path,true)
        step.endBedLead(self,scene.bridge,true)
        I.RequiemPropertyRest.cancel()
        if scene.phase=='turn' then approach.stop(self) end
        move('exit')
        scene.phase,scene.elapsed='exit',0
    end
end
local function beginExit(riseGroup)
    local h,w=motion.actorScales(self)
    scene.bridge={from=motion.standingKey(scene.bed,scene.north,self,scene.fit),height=h,width=w,
        riseGroup=riseGroup,keepGait=riseGroup~=nil}
    scene.armed=false
    scene.phase,scene.elapsed='exit',0
    move('exit')
end

local function play(key,loops,startPoint,speed)
    local g=scene.group
    if anim.isPlaying(self,g) then anim.cancel(self,g) end
    local options={autoDisable=false,speed=speed or 1,startKey=key,stopKey='stop',priority=anim.PRIORITY.Scripted,loops=loops,startPoint=startPoint or 0}
    I.AnimationController.playBlendedAnimation(g,options)
    scene.poseOwned = not options.skip and anim.isPlaying(self,g)
    return scene.poseOwned
end

local function frameBed(bed,dt)
    local side=scene.cameraNorth and 1 or -1
    local rotation=motion.frame(bed)
    local target=motion.surface(bed,scene.cameraNorth)+rotation*util.vector3(-cfg.cameraTargetInset,side*cfg.cameraTargetInset,cfg.cameraTargetHeight)
    cameraOffset=frameFurniture(scene,target,rotation,side,dt,scene.phase=='resting',cameraOffset)
end

local function beginRest(bed)
    if scene then return end
    if nativeBed then
        local bypass=nativeBed==bed
        nativeBed=nil
        if bypass then return end
    end
    if not motion.playerBed(bed) or bed.cell~=self.cell then return end
    -- The original bed script has admitted Rest. Preserve that exact target.
    if not Player.getControlSwitch(self,Player.CONTROL_SWITCH.Controls) then return end
    local path=approach.choose(self,bed)
    local entry=path or approach.shortcut(self,bed)
    local switches={}
    for _,key in ipairs(controls) do switches[key]=Player.getControlSwitch(self,Player.CONTROL_SWITCH[key]) end
    local variant=motion.pickSleepVariant(bed,entry.fit)
    scene={bed=bed,north=entry.north,cameraNorth=entry.north,fit=entry.fit,path=path,sleepVariant=variant,group=motion.group(entry.north,bed,self,entry.fit,variant),phase='camera',elapsed=0,switches=switches,
        token=core.getRealTime(),view=view.capture()}
    I.UI.removeMode(I.UI.MODE.Rest)
    ownView()
    frameBed(bed,0)
end

local function uiChanged(data)
    if data.newMode==I.UI.MODE.Rest and I.UI.getMode()==I.UI.MODE.Rest then
        if I.RequiemPropertyRest.check(data.arg) then beginRest(data.arg) end
        -- If consumed, removal is already queued before restoring visibility.
        releaseAdmission()
    end
end

local function openRest()
    scene.phase,scene.elapsed,scene.menuSeen='menu',0,false
    I.UI.addMode(I.UI.MODE.Rest,{target=scene.bed})
end

local function startPlacement()
    local bed,north,fit=scene.bed,scene.north,scene.fit
    if anim.hasGroup(self,'requiemchairstep4') then
        scene.bridge=step.begin(self,motion.facing(bed,north),motion.anchor(bed,north,fit),
            motion.aisle(bed,north,fit),motion.actorScales(self))
        if not scene.bridge then finish();return end
        step.takeBedLead(self,scene.path,scene.bridge)
        scene.bridge.keepGait=true
    end
    scene.path=nil
    scene.armed=false
    scene.phase,scene.elapsed='placing',0
    move(scene.fit.returnPosition and 'mount' or 'enter')
end

local function endWalk()
    if anim.hasGroup(self,'requiemchairstep4') then scene.phase,scene.elapsed='turn',0
    else startPlacement() end
end

local function skipWalk()
    approach.stop(self)
    step.endBedLead(self,scene.path,true)
    scene.path=nil
    if not anim.hasGroup(self,'requiemchairstep4') then
        if scene.fit.returnPosition then endWalk()
        else scene.beforeShortcut=self.position;scene.phase,scene.elapsed='stage',0;move('stage')end
        return
    end
    -- Do not replace a blocked physical approach with a visible teleport.
    local delta=self.position-motion.aisle(scene.bed,scene.north,scene.fit)
    if math.sqrt(delta.x*delta.x+delta.y*delta.y)<=cfg.walkFinalArrival
        and math.abs(delta.z)<=cfg.walkStepHeight then endWalk()else finish()end
end

local function frame(dt)
    -- Denied activations don't generate a Rest event.
    if maskDeadline and core.getRealTime()>=maskDeadline then releaseAdmission() end
    if not scene then return end
    local bed,phase,g=scene.bed,scene.phase,scene.group
    if not motion.playerBed(bed) or bed.cell~=self.cell or types.Actor.isDead(self) then
        move('exit');finish();return
    end
    if camera.getMode()~=camera.MODE.Static then camera.setMode(camera.MODE.Static,true) end
    frameBed(bed,dt)
    if (phase=='walk' or phase=='turn' or phase=='step' or ((phase=='placing' or phase=='exit') and scene.bridge))
        and (I.UI.getMode() or core.isWorldPaused()) then
        if phase=='walk' or phase=='turn' then approach.stop(self);step.endBedLead(self,scene.path,false) end
        if scene.bridge then step.pauseBedStride(self,scene.bridge) end
        return
    end
    scene.elapsed=scene.elapsed+dt
    local onBed=(self.position-motion.anchor(bed,scene.north,scene.fit)):length()<=cfg.placementTolerance
    if restorePose then
        ownView()
        if not anim.hasGroup(self,g) and scene.elapsed<cfg.placementTimeoutSeconds then return end
        restorePose=false
        if phase=='enter' or phase=='resting' or phase=='menu' or phase=='rise' then
            if not onBed or not anim.hasGroup(self,g) then leave();return end
            local key=(phase=='resting' or phase=='menu') and 'loop start' or phase=='rise' and 'loop stop' or 'start'
            if not play(key,phase=='rise' and 0 or cfg.poseLoops,scene.resumePoint) then leave();return end
            if phase=='menu' and not I.UI.getMode() then openRest() end
        elseif phase=='exit' then
            if scene.bridge and scene.exitRoot and (self.position-scene.exitRoot):length()<=cfg.placementTolerance then scene.armed=true
            else move('exit')end
        elseif phase=='stage' and not motion.atEntry(bed,scene.north,self,scene.fit) then move('stage')
        elseif phase=='placing' then
            if scene.bridge and scene.armed and motion.inColumn(bed,scene.north,self,scene.fit) then
                scene.fit.samplePos,scene.fit.steady=nil,nil
            elseif scene.bridge or not onBed then
                scene.armed=false
                move((scene.fit.returnPosition or onBed) and 'mount' or 'enter')
            end
        end
    end
    if phase=='camera' and not I.UI.getMode() then
        if not anim.hasGroup(self,g) then
            -- The first-person skeleton may survive the camera change for one frame.
            if scene.elapsed < cfg.placementTimeoutSeconds then return end
            nativeBed=bed
            finish()
            I.UI.addMode(I.UI.MODE.Rest,{target=bed})
            return
        end
        if scene.path then scene.phase,scene.elapsed='walk',0 else skipWalk() end
    elseif phase=='walk' then
        local result=approach.step(self,scene.path,dt,motion.facing(bed,scene.north):getYaw())
        if result=='arrived' then
            step.endBedLead(self,scene.path,false)
            endWalk()
        elseif result=='blocked' or scene.elapsed>=cfg.walkTimeoutSeconds then
            local entry=approach.shortcut(self,bed)
            scene.north,scene.fit=entry.north,entry.fit
            scene.group=motion.group(entry.north,bed,self,entry.fit,scene.sleepVariant)
            skipWalk()
        else
            step.leadBedWalk(self,scene.path,bed,scene.north,scene.fit,dt)
        end
    elseif phase=='stage' then
        if motion.atEntry(bed,scene.north,self,scene.fit) then
            endWalk()
        elseif scene.elapsed>=cfg.placementTimeoutSeconds then
            -- Physics pushed the actor out of the chosen stance.
            scene.fit.returnPosition=scene.beforeShortcut
            endWalk()
        end
    elseif phase=='turn' then
        local settled=approach.settleTurn(scene.path,dt)
        if (step.turn(self,motion.facing(bed,scene.north),dt,cfg.bedsideWalk) and settled) or scene.elapsed>=require('scripts.Requiem.balance_config').furnitureStep.finalTurnTimeout then
            approach.stop(self)
            startPlacement()
        end
    elseif phase=='placing' then
        local ready
        if scene.bridge then
            if not scene.armed then
                if scene.elapsed>=cfg.supportTimeoutSeconds then leave() end
                return
            end
            ready=step.alignBedEntry(self,bed,scene.north,scene.fit,scene.bridge,dt)
            if ready==nil then leave();return end
        else
            if not scene.placementPose and motion.inColumn(bed,scene.north,self,scene.fit) then
                scene.placementPose=play('start',cfg.poseLoops,0,0)
            end
            ready=motion.refine(bed,scene.north,self,scene.fit,dt,false)
        end
        if ready then
            local selected=motion.group(scene.north,bed,self,scene.fit,scene.sleepVariant)
            if scene.bridge then
                scene.group=selected
                move('aligned')
                scene.phase,scene.elapsed='step',0
                return
            end
            if scene.placementPose and selected==scene.group and anim.isPlaying(self,selected) then
                anim.setSpeed(self,selected,1)
            else
                if scene.poseOwned then anim.cancel(self,scene.group) end
                scene.group=selected
                if not play('start',cfg.poseLoops) then leave();return end
            end
            move('aligned')
            scene.phase,scene.elapsed='enter',0
        elseif scene.elapsed>=cfg.supportTimeoutSeconds then
            if motion.alternate(bed,scene.fit,self,scene.north) then
                scene.elapsed=0
                scene.armed=false
                move('adjust')
            else leave() end
        end
    elseif phase=='step' then
        if not onBed then leave();return end
        local done,startPoint=step.stepIntoBed(self,scene.bridge,motion.facing(bed,scene.north),scene.group,dt)
        if done==nil then leave()
        elseif done then
            if not play('start',cfg.poseLoops,startPoint) then leave();return end
            scene.bridge=nil
            scene.phase,scene.elapsed='enter',0
        end
    elseif phase=='exit' then
        if scene.bridge then
            if scene.armed and not scene.bridge.stride and not step.showBedTransfer(self,scene.bridge,motion.facing(bed,scene.north)) then finish();return end
            if scene.armed and scene.exitRoot and (self.position-scene.exitRoot):length()<=cfg.placementTolerance
                and types.Actor.isOnGround(self) then
                scene.bridge.target=scene.bridge.target or self.position
                local done=step.bedStride(self,scene.bridge,motion.facing(bed,scene.north),'requiemstridefloor0',nil,dt,cfg.bedsideStep)
                if done~=false then finish()end
            elseif scene.elapsed>=cfg.supportTimeoutSeconds then finish()end
        elseif not onBed or scene.elapsed>=cfg.placementTimeoutSeconds then finish() end
    elseif phase=='enter' or phase=='resting' or phase=='menu' or phase=='rise' then
        if phase=='rise' and onBed then
            if dt>0 and not core.isWorldPaused() and not I.UI.getMode() and step.leavingRise(self,g) then
                beginExit(g);return
            elseif anim.getCompletion(self,g)==1
                or anim.isPlaying(self,g) and anim.getCurrentTime(self,g)>=anim.getTextKeyTime(self,g..': stop') then
                beginExit();return
            end
        end
        if not onBed or not anim.isPlaying(self,g) then
            if log.enabled() and (not onBed or phase~='rise') then log.print('[Requiem:Bed] interrupted',bed.recordId,phase,g,self.position,
                motion.anchor(bed,scene.north,scene.fit),anim.isPlaying(self,g)) end
            leave();return
        end
        if phase=='enter' and anim.getCurrentTime(self,g)>=anim.getTextKeyTime(self,g..': loop start') then
            scene.phase,scene.elapsed='resting',0
        elseif phase=='menu' then
            if I.UI.getMode()==I.UI.MODE.Rest then scene.menuSeen=true
            elseif not I.UI.getMode() and (scene.menuSeen or scene.elapsed>=cfg.restMenuTimeoutSeconds) then
                if not play('loop stop',0) then leave();return end
                scene.phase,scene.elapsed='rise',0
            end
        elseif phase=='rise' and scene.elapsed>=cfg.riseTimeoutSeconds then leave() end
    end
end

-- Combat still owns the hit. Only retire our furniture scene and its admitted menu.
I.Combat.addOnHitHandler(function(attack)
    if scene and attack.successful and attack.attacker and attack.attacker~=self.object then
        if scene.phase=='menu' and I.UI.getMode()==I.UI.MODE.Rest then I.UI.removeMode(I.UI.MODE.Rest) end
        if walking() then finish() else leave() end
    end
end)

local function save()
    if scene and scene.poseOwned and anim.hasAnimation(self) and anim.isPlaying(self,scene.group) then
        local key=(scene.phase=='resting' or scene.phase=='menu') and 'loop start' or scene.phase=='rise' and 'loop stop' or 'start'
        local start=anim.getTextKeyTime(self,scene.group..': '..key)
        local stop=anim.getTextKeyTime(self,scene.group..': stop')
        scene.resumePoint=math.max(0,math.min(1,(anim.getCurrentTime(self,scene.group)-start)/(stop-start)))
    end
    return scene
end

local function stand()
    I.RequiemPropertyRest.cancel()
    if play('loop stop',0) then scene.phase,scene.elapsed='rise',0 else leave() end
end

local function onAction(action)
    if action==input.ACTION.Rest then releaseAdmission() end
    if not scene or I.UI.getMode() or core.isWorldPaused() then return end
    if action==input.ACTION.Rest and scene.phase=='resting' then
        openRest()
    elseif action==input.ACTION.Activate then
        if scene.phase=='resting' then
            stand()
        elseif scene.phase=='walk' then finish()
        elseif scene.phase=='turn' then leave() end
    elseif scene.phase=='resting' and not restorePose and furnitureInput.isMovementAction(action) then
        stand()
    end
end

local function keyPress(event)
    if scene and scene.phase=='resting' and not restorePose and not I.UI.getMode()
        and not core.isWorldPaused() and furnitureInput.isMovementKey(event) then stand() end
end

return {interfaceName='RequiemBed',interface={prepareAdmission=prepareAdmission,
    finishAdmission=releaseAdmission,isUsingBed=function()return scene~=nil end,describe=function(object,hit,preview)
        if scene or not hit or not motion.playerBed(object) or object.cell~=self.cell
            or not Player.getControlSwitch(self,Player.CONTROL_SWITCH.Controls) then return end
        local tooFar=not require('scripts.Requiem.world_focus').withinReach(hit)
        if tooFar and not preview then return end
        local name=types.Activator.record(object).name
        return name and name~='' and name or L('FurnitureBed'),tooFar
    end},engineHandlers={onFrame=function(dt)frame(dt);furnitureHints.update()end,
    onTeleported=function()
        -- OpenMW calls PLAYER onFrame before applying its queued teleport,
        -- then onTeleported synchronously before rendering. Match the visible
        -- feet here instead of predicting the commit from simulation time.
        if scene and scene.armed and scene.bridge and not scene.bridge.stride
            and (scene.phase=='placing' or scene.phase=='exit') then
            step.showBedTransfer(self,scene.bridge,motion.facing(scene.bed,scene.north))
        end
    end,
    onInputAction=function(action)onAction(action);furnitureHints.update()end,
    onKeyPress=function(event)keyPress(event);furnitureHints.update()end,onSave=save,
    onInactive=function()releaseAdmission();furnitureHints.destroy()end,onLoad=function(data)
        furnitureHints.destroy()
        releaseAdmission()
        scene,restorePose,nativeBed,cameraOffset=data,data~=nil,nil,nil
        if scene then
            scene.elapsed=0
            if scene.bridge then scene.bridge.keepGait,scene.bridge.lead,scene.bridge.leadDrop=nil,nil,nil end
            if scene.bridge and scene.bridge.stride then scene.bridge.stride.playing=false end
        end
    end},eventHandlers={UiModeChanged=uiChanged,RequiemBedWillPlace=function(data)
        if scene and scene.token==data.token and scene.bed==data.bed and data.exiting
            and scene.phase=='exit' and scene.bridge then
            scene.exitRoot=data.root
            scene.armed=step.prepareBedTransfer(self,scene.bridge,motion.facing(scene.bed,scene.north),data.root,true)
            if not scene.armed then finish()end
            return
        end
        if not scene or scene.token~=data.token or scene.bed~=data.bed or scene.phase~='placing' or not scene.bridge then return end
        scene.armed=true
        if not step.prepareBedTransfer(self,scene.bridge,motion.facing(scene.bed,scene.north),data.root,true) then leave() end
    end,RequiemBedRefused=function(data)
        if scene and scene.bed==data.bed and (not data.token or scene.token==data.token) then
            if data.occupied then ui.showMessage(L('BedOccupied')) end
            finish()
        end
    end}}
