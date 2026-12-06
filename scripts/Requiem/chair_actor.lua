---@omw-context player|npc
local self=require('openmw.self')
local types=require('openmw.types')
local core=require('openmw.core')
local util=require('openmw.util')
local nearby=require('openmw.nearby')
local anim=require('openmw.animation')
local I=require('openmw.interfaces')
local motion=require('scripts.Requiem.chair_motion')
local clothingCategories=require('scripts.Requiem.clothing_categories')
local step=require('scripts.Requiem.furniture_step')
local walk=require('scripts.Requiem.bed_approach')
local landing=require('scripts.Requiem.teleport_safety')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.nightRest
local player=self.type==types.Player
local camera,input,ui,view,frameFurniture,focus,furnitureInput
local L=core.l10n('Requiem')
if player then
    camera=require('openmw.camera')
    input=require('openmw.input')
    furnitureInput=require('scripts.Requiem.furniture_input')
    ui=require('openmw.ui')
    view=require('scripts.Requiem.character_preview_camera')
    frameFurniture=require('scripts.Requiem.furniture_camera')
    focus=require('scripts.Requiem.world_focus')
end
local switches={'Controls','Jumping','Fighting','Magic','Looking','ViewMode'}
local scene,serial,restore,cameraOffset=nil,0,false,nil
local furnitureHints=player and require('scripts.Requiem.furniture_hints').new('chair',function()
    return scene~=nil and scene.phase=='seated' and not restore
end)
local benchPrompt

local function send(move,atEntry)
    core.sendGlobalEvent('RequiemChairMove',{actor=self.object,chair=scene.chair,token=scene.token,
        move=move,fit=move=='claim' and scene.fit or nil,atEntry=atEntry,
        exitPosition=move=='place' and scene.sideExit or nil,matchPose=(move=='place' or move=='exit') and scene.bridge~=nil,
        supportZ=move=='place' and scene.supportZ or nil})
end
local function phase(name)
    scene.phase,scene.elapsed=name,0
end
local function owns(data)
    return scene and scene.token==data.token and scene.chair==data.chair
end
local function lock()
    if player then
        view.lease('RequiemChair',true)
        camera.setMode(camera.MODE.Static,true)
        for _,k in ipairs(switches) do types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH[k],false) end
    else self:enableAI(false) end
    scene.locked=true
end
local function finish()
    if not scene then return end
    if player then I.RequiemPropertyRest.cancel() end
    if furnitureHints then furnitureHints.destroy()end
    send('release')
    step.cancel(self,scene.bridge)
    if scene.locked then
        walk.stop(self)
        if scene.pose and anim.hasAnimation(self) then anim.cancel(self,scene.group) end
        if player then
            for k,v in pairs(scene.switches) do types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH[k],v) end
            view.lease('RequiemChair',false)
            view.restore(scene.view)
        else self:enableAI(true) end
    end
    scene,restore,cameraOffset=nil,false,nil
end
local function play(key,loops,speed,progress)
    if scene.pose then anim.cancel(self,scene.group) end
    local opts={startKey=key,stopKey='stop',loops=loops,autoDisable=false,
        speed=speed or 1,startPoint=progress or 0,priority=anim.PRIORITY.Scripted}
    I.AnimationController.playBlendedAnimation(scene.group,opts)
    scene.pose=not opts.skip and anim.isPlaying(self,scene.group)
    return scene.pose
end
local function leave()
    if not scene or scene.phase=='rise' then return end
    if player then I.RequiemPropertyRest.cancel() end
    if scene.phase=='seated' and play('loop stop',0) then phase('rise') else finish() end
end
local function available()
    if types.Actor.isDead(self) or not types.Actor.canMove(self) or not types.Actor.isOnGround(self) then return false end
    local control=I.RequiemIllusionControl
    if control and (control.isControlled() or control.isUsingBed()) then return false end
    if player then
        return not I.UI.getMode() and not core.isWorldPaused()
            and types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
    end
    local observer=I.RequiemStealthObserver
    if I.AI.isFleeing() or (observer and observer.getControlOwnershipSnapshot().ownsControls) then return false end
    local idle=true
    I.AI.forEachPackage(function(p) if p.type~='Wander' then idle=false end end)
    return idle
end
-- Reserve a dining place only if the actor can also stand at that end.
-- Within the walker footprint its current grounded position is already a
-- proven exit. Else keep a supported floor point for both walk and rise.
local function atFlank(fit)
    return motion.atFlank(self,fit)
end
local function diningEntry(fit)
    return motion.canEnter(self,fit,landing)
end
-- These native robes share the Ahemmusa skirt cut used for the side-sitting pose.
local sideSittingRobes = {req_ash_wise_robe=true, req_mab_seer_robe=true}
local function dressCushionGroup(fit)
    if fit.kind~='cushion' then return end
    local slots=types.Actor.EQUIPMENT_SLOT
    local robe=types.Actor.getEquipment(self,slots.Robe)
    if not (robe and sideSittingRobes[robe.recordId]) then
        local skirt=types.Actor.getEquipment(self,slots.Skirt)
        if not skirt or clothingCategories[skirt.recordId]~='Dress' then return end
    end
    local actor=types.NPC.record(self)
    if actor.isMale or types.NPC.races.records[actor.race].isBeast then return end
    local group=motion.dressCushionGroup(fit)
    if anim.hasGroup(self,group) then return group end
end
local function request(data)
    if scene or not self:isActive() then return end
    local chair=data and data.chair
    local row=motion.profile(chair)
    if not row or chair.cell~=self.cell or (chair.position-self.position):length()>cfg.walkMaxLength or not available() then return end
    local fit=motion.fit(chair,self,row,nearby,data.hit,diningEntry)
    if not fit then
        if player then ui.showMessage(L('SeatObstructed')) end
        return
    end
    fit.cushionGroup=dressCushionGroup(fit)
    serial=serial+1
    scene={chair=chair,token=serial,fit=fit,sideExit=fit.aisle,phase='claim',elapsed=0,schedule=data.schedule}
    send('claim')
    return true
end
local function granted(data)
    if not owns(data) then return end
    if restore then return end
    if scene.phase~='claim' then return end
    if not available() then finish();return end
    if player then
        scene.view=view.capture()
        scene.switches={}
        for _,k in ipairs(switches) do scene.switches[k]=types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH[k]) end
    end
    lock()
    phase('ready')
end
local function obstructed()
    if player then ui.showMessage(L('SeatObstructed')) end
    finish()
end
local function place(atEntry)
    local fit=scene.fit
    if not motion.clear(scene.chair,fit,nearby) then obstructed();return end
    if fit.side~=0 and not scene.sideExit then
        -- The navigator can stop just outside the last waypoint. A grounded
        -- footprint beside that waypoint is also a valid place to finish rising.
        if atFlank(fit) then
            scene.sideExit=self.position
        else
            local floor=landing.safe(self,fit.entry)
            if not floor or math.abs(floor.z-fit.entry.z)>cfg.walkArrival then obstructed();return end
            scene.sideExit=floor
        end
    end
    walk.stop(self)
    scene.path=nil
    scene.armed=false
    -- Under a dining table OpenMW may support the collision capsule on the
    -- top instead of the plank. Start at that same support immediately.
    if scene.bridge and fit.dining then
        scene.supportZ=motion.supportZ(scene.chair,self,fit,nearby)
    end
    phase('placing')
    send('place',atEntry)
end
local function endWalk(atEntry)
    walk.stop(self)
    if not atEntry then obstructed();return end
    scene.atEntry=atEntry
    phase('turn')
end

local function beginPlacement()
    local fit=scene.fit
    scene.bridge=step.begin(self,util.transform.rotateZ(fit.yaw),fit.anchor,fit.aisle or fit.entry,fit.height,fit.width)
    if not scene.bridge then obstructed();return end
    scene.bridge.keepGait=anim.hasGroup(self,'requiemchairstepbed4')
    place(scene.atEntry)
end

local function splice(fit)
    local profiles=balance.furnitureStep.seatSplice
    if fit.kind=='cushion' then return profiles.cushion end
    return fit.side~=0 and profiles.side or profiles.front
end

local function lastStep(dt)
    local fit=scene.fit
    local group=motion.group(fit,self.position.z)
    local done,progress=step.stepIntoSeat(self,scene.bridge,util.transform.rotateZ(fit.yaw),group,dt,splice(fit))
    if done==nil then return false end
    if done then
        scene.group=group
        if not play('start',cfg.poseLoops,nil,progress) then return false end
        scene.bridge=nil
        phase('enter')
    end
    return true
end
local function willPlace(data)
    if owns(data) and data.exiting and scene.phase=='exit' and scene.bridge then
        scene.exitRoot=data.root
        scene.armed=step.prepareBedTransfer(self,scene.bridge,util.transform.rotateZ(scene.fit.yaw),data.root,player)
        if not scene.armed then finish()end
        return
    end
    if not owns(data) or scene.phase~='placing' or not scene.bridge then return end
    scene.armed=step.prepareBedTransfer(self,scene.bridge,util.transform.rotateZ(scene.fit.yaw),data.root,player)
    if not scene.armed then obstructed() end
end
local function beginExit()
    local fit=scene.fit
    scene.bridge={from=motion.standingKey(fit,self.position),height=fit.height,width=fit.width or fit.height}
    if anim.hasGroup(self,'requiemchairstepbed4') then scene.bridge.keepGait,scene.bridge.riseGroup=true,scene.group end
    scene.armed=false
    phase('exit');send('exit')
end
local function segment(name)
    if name=='seated' then return 'loop start',cfg.poseLoops end
    if name=='rise' then return 'loop stop',0 end
    return 'start',cfg.poseLoops
end

local function update(dt)
    if not scene then return end
    local chair,fit=scene.chair,scene.fit
    if not motion.profile(chair) or chair.cell~=self.cell or types.Actor.isDead(self) then finish();return end
    if restore then
        if scene.locked then lock() end
        if not anim.hasGroup(self,motion.group(fit,fit.seat.z)) and scene.locked then
            scene.elapsed=scene.elapsed+dt
            if scene.elapsed>=cfg.placementTimeoutSeconds then finish() end
            return
        end
        restore=false
        if scene.phase=='claim' then send('claim')
        else
            send('resume')
            if scene.phase=='enter' or scene.phase=='seated' or scene.phase=='rise' then
                if (self.position-fit.anchor):length()>cfg.maxBedDisplacement then finish();return end
                scene.resumePhase=scene.phase
                scene.pose,scene.sample=false,nil
                phase('placing')
                place(false);return
            elseif scene.phase=='exit' then
                if scene.exitRoot and (self.position-scene.exitRoot):length()<=cfg.placementTolerance then scene.armed=true
                else scene.armed=false;send('exit')end
            elseif scene.phase=='placing' or scene.phase=='step' then
                scene.pose,scene.sample=false,nil
                if scene.phase=='step' and scene.anchor and (self.position-scene.anchor):length()<=cfg.supportEpsilon
                    and motion.inColumn(self.position,fit.anchor) and types.Actor.isOnGround(self) then
                    -- The saved capsule is already on its confirmed support.
                    -- Recheck contact here and resume the saved native clock.
                    if not motion.clear(chair,fit,nearby) then obstructed();return end
                    phase('placing')
                else
                    place(false);return
                end
            end
        end
    end
    if scene.locked and player then
        if camera.getMode()~=camera.MODE.Static then camera.setMode(camera.MODE.Static,true) end
        local target=fit.seat+util.vector3(0,0,balance.chairs.cameraTargetHeight)
        cameraOffset=frameFurniture(scene,target,util.transform.rotateZ(fit.yaw),1,dt,scene.phase=='seated',cameraOffset)
    end
    if core.isWorldPaused() or (player and I.UI.getMode()) then
        if scene.phase=='walk' then walk.stop(self) end
        if scene.bridge then step.pauseBedStride(self,scene.bridge)end
        return
    end
    scene.elapsed=scene.elapsed+dt
    local control=I.RequiemIllusionControl
    if scene.locked and ((control and control.isControlled()) or (not player and I.AI.getActiveTarget('Combat'))) then finish();return end
    if scene.phase=='claim' then
        if scene.elapsed>=cfg.placementTimeoutSeconds then finish() end
    elseif scene.phase=='ready' then
        if not anim.hasGroup(self,motion.group(fit,fit.seat.z)) or not anim.hasGroup(self,'requiemchairstep4') then
            if scene.elapsed>=cfg.placementTimeoutSeconds then finish() end
            return
        end
        scene.path=walk.pathTo(self,fit.aisle or fit.entry,types.Actor.getPathfindingAgentBounds(self))
        if scene.path then phase('walk') else endWalk(false) end
    elseif scene.phase=='walk' then
        local result=walk.step(self,scene.path,dt,fit.yaw)
        if result=='arrived' then endWalk(true)
        elseif result=='blocked' or scene.elapsed>=cfg.walkTimeoutSeconds then endWalk(false) end
    elseif scene.phase=='turn' then
        local settled=walk.settleTurn(scene.path,dt)
        if (step.turn(self,util.transform.rotateZ(fit.yaw),dt,cfg.bedsideWalk) and settled) or scene.elapsed>=balance.furnitureStep.finalTurnTimeout then
            beginPlacement()
        end
    elseif scene.phase=='placing' then
        local rotation=util.transform.rotateZ(fit.yaw)
        local supported=motion.inColumn(self.position,fit.anchor) and types.Actor.isOnGround(self)
        if scene.bridge and scene.armed and not scene.bridge.stride and not step.showBedTransfer(self,scene.bridge,rotation,supported) then obstructed();return end
        if supported and (not scene.bridge or scene.armed and not scene.bridge.transferRoot) then
            local group=motion.group(fit,self.position.z)
            if not scene.bridge and (scene.group~=group or not scene.pose) then
                if scene.pose then anim.cancel(self,scene.group);scene.pose=false end
                scene.group=group
                local key,loops=segment(scene.resumePhase)
                if not play(key,loops,0,scene.resumePhase and scene.progress) then finish();return end
            end
            if scene.sample and (self.position-scene.sample):length()<=cfg.supportEpsilon then
                scene.steady=scene.steady+dt
                scene.samples=scene.samples+1
                local ready=scene.steady>=cfg.supportSettleSeconds and scene.samples>=balance.furnitureStep.settleFrames
                if scene.bridge or ready then
                    local delta=self.position-fit.anchor
                    local shift=util.vector3(delta.x,delta.y,0)
                    if shift:length()>cfg.supportEpsilon and not motion.clear(chair,fit,nearby,shift) then
                        obstructed();return
                    end
                end
                if scene.bridge then
                    local target,strideGroup=motion.standingKey(fit,self.position)
                    if step.alignSupportedStride(self,scene.bridge,rotation,target,strideGroup,dt,ready)==nil then finish();return end
                end
                if ready then
                    scene.anchor=self.position
                    send('aligned')
                    if scene.bridge then
                        phase('step')
                    else
                        anim.setSpeed(self,group,1)
                        phase(scene.resumePhase or 'enter')
                    end
                    scene.resumePhase,scene.progress=nil,nil
                end
            else
                scene.sample,scene.steady,scene.samples=self.position,0,0
                if not step.loseSupport(self,scene.bridge,rotation) then obstructed();return end
            end
        else
            scene.sample=nil
            if not step.loseSupport(self,scene.bridge,rotation) then obstructed();return end
        end
        if scene.elapsed>=cfg.supportTimeoutSeconds then finish() end
    elseif scene.phase=='step' then
        if not motion.inColumn(self.position,fit.anchor) or not lastStep(dt) then finish();return end
    elseif scene.phase=='exit' then
        if scene.armed and not scene.bridge.stride and not step.showBedTransfer(self,scene.bridge,util.transform.rotateZ(fit.yaw)) then finish();return end
        if scene.armed and scene.exitRoot and (self.position-scene.exitRoot):length()<=cfg.placementTolerance
            and types.Actor.isOnGround(self) then
            scene.bridge.target=scene.bridge.target or self.position
            local done=step.bedStride(self,scene.bridge,util.transform.rotateZ(fit.yaw),'requiemstridefloor0',nil,dt,balance.furnitureStep.seatDeparture)
            if done~=false then finish()end
        elseif scene.elapsed>=cfg.supportTimeoutSeconds then finish()end
    else
        if scene.phase=='rise' and motion.inColumn(self.position,fit.anchor) and
            (anim.getCompletion(self,scene.group)==1 or scene.elapsed>=cfg.riseTimeoutSeconds
                or dt>0 and step.leavingRise(self,scene.group,splice(fit).riseSeconds)) then beginExit();return end
        -- A wide collision shape can settle on the backrest after loading.
        -- Keep the hips at seat height while the root remains over this chair.
        if scene.phase=='seated' and motion.inColumn(self.position,fit.anchor) and types.Actor.isOnGround(self)
            and (self.position-scene.anchor):length()>cfg.supportEpsilon then
            scene.anchor=self.position
            local group=motion.group(fit,scene.anchor.z)
            if group~=scene.group then
                anim.cancel(self,scene.group)
                scene.group,scene.pose=group,false
                if not play('loop start',cfg.poseLoops) then finish();return end
            end
        end
        if not motion.inColumn(self.position,fit.anchor) or (self.position-scene.anchor):length()>cfg.placementTolerance or not anim.isPlaying(self,scene.group) then finish();return end
        local time=anim.getCurrentTime(self,scene.group)
        if scene.phase=='enter' and time>=anim.getTextKeyTime(self,scene.group..': loop start') then
            phase('seated')
        elseif scene.phase=='rise' and (time>=anim.getTextKeyTime(self,scene.group..': stop') or scene.elapsed>=cfg.riseTimeoutSeconds) then
            beginExit()
        end
    end
end
local function activate(action)
    if I.UI.getMode() or core.isWorldPaused() then return end
    if scene then
        if action==input.ACTION.Activate then leave()
        elseif scene.phase=='seated' and not restore then
            if action==input.ACTION.Rest then I.UI.addMode(I.UI.MODE.Rest)
            elseif furnitureInput.isMovementAction(action) then leave() end
        end
        return
    end
    if action~=input.ACTION.Activate then return end
    if not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls) then return end
    local origin,endpoint=focus.rayEndpoints()
    local hit=nearby.castRenderingRay(origin,endpoint,{ignore=self.object})
    if hit.hitObject and focus.withinReach(hit.hitPos) then request({chair=hit.hitObject,hit=hit.hitPos}) end
end
local function save()
    if scene and scene.pose and not scene.bridge and anim.hasAnimation(self) and anim.isPlaying(self,scene.group) then
        local key=scene.phase=='seated' and 'loop start' or scene.phase=='rise' and 'loop stop' or 'start'
        local a=anim.getTextKeyTime(self,scene.group..': '..key)
        local b=anim.getTextKeyTime(self,scene.group..': stop')
        scene.progress=util.clamp((anim.getCurrentTime(self,scene.group)-a)/(b-a),0,1)
    end
    if scene or serial>0 then return {scene=scene,serial=serial} end
end
local handlers={onSave=save,onLoad=function(data)
    if furnitureHints then furnitureHints.destroy()end
    benchPrompt=nil
    scene=data and data.scene
    serial=data and data.serial or 0
    restore=scene~=nil
    cameraOffset=nil
    if scene then scene.elapsed=0 end
    if scene and scene.bridge then scene.bridge.keepGait=nil end
    if scene and scene.bridge and scene.bridge.stride then scene.bridge.stride.playing=false end
end,onInactive=function()
    if furnitureHints then furnitureHints.destroy()end
    -- Loading a save temporarily deactivates even the player while the
    -- cell and skeleton are being rebuilt. Keep the saved transition.
    if scene and not restore then
        if scene.phase=='seated' then restore=true else finish() end
    end
end}
if player then
    handlers.onTeleported=function()
        if scene and scene.armed and scene.bridge and not scene.bridge.stride and (scene.phase=='placing' or scene.phase=='exit') then
            step.showBedTransfer(self,scene.bridge,util.transform.rotateZ(scene.fit.yaw))
        end
    end
    handlers.onFrame=function(dt)update(dt);furnitureHints.update()end
    handlers.onInputAction=function(action)activate(action);furnitureHints.update()end
    handlers.onKeyPress=function(event)
        if scene and scene.phase=='seated' and not restore and not I.UI.getMode()
            and not core.isWorldPaused() and furnitureInput.isMovementKey(event) then leave() end
        furnitureHints.update()
    end
else handlers.onUpdate=update end
I.Combat.addOnHitHandler(function(hit)
    if scene and hit.successful and hit.attacker and hit.attacker~=self.object then finish() end
end)
local function describe(chair,hit,preview)
    if not player or scene or not hit then return end
    local row=motion.profile(chair)
    if not row or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls) then return end
    local tooFar=not focus.withinReach(hit)
    if tooFar and not preview then return end
    if row.benchAxis or row.kind=='cushion' then
        local now=core.getSimulationTime()
        if not benchPrompt or benchPrompt.chair~=chair or now>=benchPrompt.expires
            or (self.position-benchPrompt.position):length()>cfg.walkArrival then
            benchPrompt={chair=chair,position=self.position,expires=now+balance.chairs.benchPromptSeconds,
                allowed=motion.fit(chair,self,row,nearby,hit,diningEntry)~=nil}
        end
        return L(row.titleKey),benchPrompt.allowed,tooFar
    end
    return L(row.titleKey),motion.seat(chair,self,row,nearby,hit)~=nil,tooFar
end

return {interfaceName='RequiemChair',interface={describe=describe,canOffer=function(chair,hit)
        local _,allowed=describe(chair,hit)
        return allowed==true
    end,isUsingChair=function()return scene~=nil end,
    isSeated=function()return scene~=nil and scene.phase=='seated' end,
    scheduleOwner=function()return scene and scene.schedule end,
    useScheduledChair=function(chair,key)return request({chair=chair,schedule=key})end,
    leaveScheduledChair=function()
        if scene and scene.schedule then
            if self:isActive() then leave() else finish();restore=false end
        end
    end},
    engineHandlers=handlers,eventHandlers={RequiemUseChair=request,RequiemLeaveChair=leave,
        RequiemChairGranted=granted,RequiemChairWillPlace=willPlace,RequiemChairRefused=function(data)
            if owns(data) then
                if data.occupied and player then ui.showMessage(L('ChairOccupied')) end
                finish()
            end
        end}}
