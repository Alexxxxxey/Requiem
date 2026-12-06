-- A sub-action of the existing predator tactic and its shared navigation lease.
-- observe() is called only with confirmed sight: read the visible weapon pose
-- there, never target transforms/input or weapon state during frozen memory.
-- These exported third-person carry tracks own the visible hand at rest or
-- in motion. They have no weapon windup keys. Leave other mod groups open.
local carryPose={requiemgroundshieldidle=true,requiemshieldfrontidle=true,requiemshieldfrontidle1h=true}
for gait in ('idle turnleft turnright walkforward walkforwardleft walkforwardright walkback walkbackleft walkbackright '
        ..'walkleft walkright walkstrafeleft walkstraferight runforward runforwardleft runforwardright '
        ..'runback runbackleft runbackright runleft runright runstrafeleft runstraferight jogback jogbackleft jogbackright'):gmatch('%S+') do
    carryPose['requiemcarry'..gait]=true
    carryPose['requiemground'..gait]=true
end
local groundCut={requiemgroundchopright=true,requiemgroundchopleft=true,
    requiemshieldchopright=true,requiemshieldchopleft=true}
local M={}
function M.new(self,types,util,core,animation,cfg,runner,log,random)
    local Actor,Weapon=types.Actor,types.Weapon
    if not cfg or not cfg.enabled or not Weapon or not Weapon.TYPE or not Actor.getStance
        or not Actor.getEquipment or not animation.getActiveGroup or not animation.BONE_GROUP
        or not animation.getCurrentTime or not animation.getTextKeyTime then return nil end
    local report=log or function() end
    random=random or math.random
    local state,cue
    local counter,consumed,lastTime=0,0,-1
    local lastKey,lastTarget
    local observedAt=-math.huge
    local readyAt=0
    local poseError=false
    local function copy(p) return util.vector3(p.x,p.y,p.z) end
    local function planar(p) return util.vector3(p.x,p.y,0) end
    local bank
    local function observedBank(target)
        -- NPC records describe the humanoid animation model. On the player
        -- the shield transfer socket positively identifies our third-person
        -- rig; an unrecognized view/rig continues to read the live API.
        if not types.NPC or not types.NPC.objectIsInstance(target)
            or target.type==types.Player and (not animation.hasBone or not animation.hasBone(target,'RqShieldInTransit')) then
            bank=nil
            return
        end
        local record=types.NPC.record(target)
        if not record then bank=nil;return end
        local transformed=types.NPC.isWerewolf(target)
        if not bank or target~=bank.target or record.race~=bank.race or record.isMale~=bank.male
            or record.model~=bank.model or transformed~=bank.werewolf then
            bank={target=target,race=record.race,male=record.isMale,model=record.model,werewolf=transformed,times={}}
        end
        return bank.times
    end
    local function marker(target,name,times)
        if times and times[name]~=nil then return times[name] end
        local time=animation.getTextKeyTime(target,name)
        if times and time and time>=0 then times[name]=time end
        return time
    end
    local function pose(target)
        if Actor.getStance(target)~=Actor.STANCE.Weapon then return nil end
        local item=Actor.getEquipment(target,Actor.EQUIPMENT_SLOT.CarriedRight)
        if not item or not Weapon.objectIsInstance(item) then return nil end
        local record=Weapon.record(item)
        local t=record.type
        if t==Weapon.TYPE.MarksmanBow or t==Weapon.TYPE.MarksmanCrossbow or t==Weapon.TYPE.MarksmanThrown
            or t==Weapon.TYPE.Arrow or t==Weapon.TYPE.Bolt then return nil end
        local group=animation.getActiveGroup(target,animation.BONE_GROUP.RightArm)
        if not group or group=='' then return nil end
        group=group:lower()
        if carryPose[group] then return nil end
        -- The four owned cuts are silent visual overlays on the native hit
        -- clock. During a return pose the engine may already have stopped it.
        if groundCut[group] then group='weapononehand' end
        local time=animation.getCurrentTime(target,group)
        if not time or time<0 then return nil end
        local times=observedBank(target)
        for _,direction in ipairs({'chop','slash','thrust'}) do
            local prefix=group..': '..direction
            local first=marker(target,prefix..' start',times)
            if first and first>=0 and time>=first then
                local last=marker(target,prefix..' max attack',times)
                if last and last>first and time<=last then return group..':'..direction,time,record end
            end
        end
    end
    local function cancel(reason)
        if state then report('EVADE_CANCEL | reason='..tostring(reason)) end
        state=nil
    end
    local function threatReason(context)
        if cfg.flight and cue and cue.context then context=cue.context end
        local away=planar(self.position-context.point)
        local distance=away:length()
        local reach=math.min(cfg.maxDistance,core.getGMST('fCombatDistance')*cue.reach+cfg.reachMargin)
        if distance==0 or distance>reach or math.abs(self.position.z-context.point.z)>cfg.maxVerticalDistance then return 'range' end
        local facing=util.vector3(-math.sin(context.facing),math.cos(context.facing),0)
        if (away.x*facing.x+away.y*facing.y)/distance<math.cos(math.rad(cfg.threatFacingDegrees)) then return 'facing' end
    end
    local function sideGoal(context,side)
        local away=planar(self.position-context.point)
        local distance=away:length()
        local angle=math.rad(cfg.arcDegrees)*side
        local direction=util.vector3(away.x*math.cos(angle)-away.y*math.sin(angle),
            away.x*math.sin(angle)+away.y*math.cos(angle),0)*(1/distance)
        local goal=context.point+direction*(math.max(distance,cfg.minRadius)+cfg.outwardDistance)
        if cfg.flight then return util.vector3(goal.x,goal.y,self.position.z+cfg.upwardDistance) end
        return goal
    end
    local function observe(context)
        if not context then cue=nil;bank=nil;return end
        observedAt=core.getSimulationTime()
        local ok,key,time,record=pcall(pose,context.target)
        if not ok then
            if not poseError then report('EVADE_CUE_ERROR | '..tostring(key)) end
            poseError=true;cue=nil;return
        end
        poseError=false
        if key then
            if lastTarget~=tostring(context.target.id) or key~=lastKey or time<lastTime then counter=counter+1 end
            lastKey=key;lastTime=time;lastTarget=tostring(context.target.id)
            cue={serial=counter,reach=record.reach or 0,key=key,
                -- Flight reactions may keep using their last visible pose
                -- between observer samples, never a hidden target transform.
                context=cfg.flight and {target=context.target,point=copy(context.point),facing=context.facing} or nil}
        else
            cue=nil;lastKey=nil;lastTime=-1;lastTarget=tostring(context.target.id)
        end
    end
    local function update(context,dt,canStart)
        if dt<=0 then return state~=nil end
        local now=core.getSimulationTime()
        if state then
            if not canStart() then cancel('committed-or-reaction');return false,true end
            state.elapsed=state.elapsed+dt
            if state.phase=='delay' then
                if context.turnMemory or now-observedAt>cfg.maxSightAge or not cue or cue.serial~=state.serial then
                    cancel('windup-ended-or-lost');return false,true
                end
                if cfg.flight and cue.context.target~=context.target then cancel('target');return false,true end
                local reason=threatReason(context)
                if reason then cancel(reason);return false,true end
                if state.elapsed<cfg.reactionSeconds then
                    if runner.hold(dt,state.face) then return true end
                    cancel('owner');return false,true
                end
                local fatigue=Actor.stats.dynamic.fatigue(self)
                if fatigue.current<cfg.fatigueCost then cancel('fatigue');return false,true end
                fatigue.current=fatigue.current-cfg.fatigueCost
                local source=cfg.flight and cue.context or context
                state.face=copy(source.point);state.goal=sideGoal(source,state.side)
                state.phase='arc';state.elapsed=0
                report('EVADE_START | cue='..state.serial..' | side='..state.side)
            end
            if state.phase=='arc' then
                if state.elapsed>=cfg.moveSeconds or runner.hasArrived() then
                    state.phase='recover';state.elapsed=0
                elseif not runner.update(state.goal,dt,nil,cfg.turnDegreesPerSecond,nil,
                    cfg.flight and cfg.movementSpeed or nil)
                    or (cfg.flight and runner.isBlocked and runner.isBlocked()) then
                    cancel('route');return false,true
                else return true end
            end
            if cfg.flight then
                -- A flyer resumes its next approach after the outward leg;
                -- turning to face the attacker would undo that escape turn.
                if state.elapsed>=cfg.recoverySeconds then
                    report('EVADE_END | cue='..state.serial)
                    state=nil;return false,true
                end
                if not runner.hold(dt) then cancel('owner');return false,true end
                return true
            end
            local relative=self.rotation:inverse()*(state.face-self.position)
            local aligned=math.abs(math.atan2(relative.x,relative.y))<=math.rad(cfg.finishFacingDegrees)
            if (aligned and state.elapsed>=cfg.recoverySeconds and not context.turnMemory)
                or state.elapsed>=cfg.faceTimeoutSeconds then
                report('EVADE_END | cue='..state.serial)
                state=nil;return false,true
            end
            if not runner.hold(dt,state.face,cfg.turnDegreesPerSecond) then cancel('facing');return false,true end
            return true
        end
        if context.turnMemory or not cue or now-observedAt>cfg.maxSightAge or cue.serial<=consumed then return false end
        consumed=cue.serial -- One decision per observed windup, including rejection.
        local function skip(reason) report('EVADE_SKIP | cue='..cue.serial..' | reason='..reason);return false end
        if cfg.flight and cue.context.target~=context.target then return skip('target') end
        if not canStart() then return skip('committed-or-busy') end
        if now<readyAt then return skip('cooldown') end
        local reason=threatReason(context)
        if reason then return skip(reason) end
        if Actor.stats.dynamic.fatigue(self).current<cfg.fatigueCost then return skip('fatigue') end
        if random()>=cfg.chance then return skip('chance') end
        readyAt=now+cfg.cooldownSeconds
        local sum=cue.serial
        for i=1,#tostring(self.id) do sum=sum+string.byte(tostring(self.id),i) end
        local side=sum%2==0 and 1 or -1
        state={phase='delay',elapsed=0,serial=cue.serial,side=side,
            face=copy(context.point)}
        report('EVADE_PENDING | cue='..cue.serial..' | group='..cue.key)
        if not runner.hold(dt,state.face) then cancel('owner');return false end
        return true
    end
    return {
        observe=observe,cancel=cancel,
        update=function(...)
            local ok,handled,finished=pcall(update,...)
            if ok then return handled,finished end
            cancel('error:'..tostring(handled));return false,true
        end,
        keepTurnLeg=function() return state and state.phase~='delay' and runner.isOwned() or false end,
        save=function() return {remaining=math.max(0,readyAt-core.getSimulationTime()),counter=counter,
            consumed=consumed,key=lastKey,time=lastTime,target=lastTarget} end,
        recover=function(data)
            cancel('load');cue=nil;bank=nil;observedAt=-math.huge
            data=type(data)=='table' and data or {}
            readyAt=core.getSimulationTime()+math.max(0,tonumber(data.remaining) or 0)
            counter=tonumber(data.counter) or 0;consumed=tonumber(data.consumed) or 0
            lastKey=data.key;lastTime=tonumber(data.time) or -1;lastTarget=data.target
        end,
    }
end
return M
