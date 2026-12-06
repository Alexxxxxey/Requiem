-- Native attacks own their combat keys. All three directions share the
-- standing step when a swing begins at rest.
local anim = require('openmw.animation')
local cam = require('openmw.camera')
local self = require('openmw.self')
local types = require('openmw.types')
local Actor = types.Actor
local controller = require('openmw.interfaces').AnimationController
local B, mask = anim.BONE_GROUP, anim.BLEND_MASK
local upper = mask.Torso + mask.LeftArm + mask.RightArm
local priority = {[B.LowerBody]=anim.PRIORITY.SneakIdleLowerBody,[B.Torso]=anim.PRIORITY.Weapon,
    [B.LeftArm]=anim.PRIORITY.Weapon,[B.RightArm]=anim.PRIORITY.Weapon}
local attackTypes = {chop='Chop', slash='Slash', thrust='Thrust'}
local balance = require('scripts.Requiem.balance_config')
local moveThreshold = balance.movement.movementInputThreshold
local stepPriority = {[B.LowerBody]=anim.PRIORITY.Hit,[B.Torso]=priority[B.Torso],
    [B.LeftArm]=priority[B.LeftArm],[B.RightArm]=priority[B.RightArm]}
local windupEnd = {start='ready', carry='raised', entry='raised', home='replant ready'}
local strikeEnd = {start='reach', carry='stop', entry='stop', home='replant reach'}

local function fraction(value, first, last)
    return math.max(0,math.min(1,(value-first)/(last-first)))
end

local function stepCurve(t)
    return t*t*(3-2*t)
end

local function onGroundWithWeapon()
    return Actor.isOnGround(self) and not Actor.isSwimming(self)
        and Actor.getStance(self)==Actor.STANCE.Weapon
end

local function maskNativePose(o,hideLower)
    local nativeMask=o.blendMask or o.blendmask or mask.All
    o.blendMask=hideLower and 0 or math.floor(nativeMask/mask.LowerBody)%2*mask.LowerBody
    o.blendmask=o.blendMask
end

local M = {}
function M.new(readRange,readKeyTime)
    local function keyTime(group,key)
        return readKeyTime(group,key) or -1
    end
    local clip, weapon, phase, windupStart, attackType, standingStart
    local queued, requestedSide, startingWindup
    local step, playing, swingSide, shieldItem, nativeGroup
    local lunge
    local function stopLunge()
        if lunge and lunge.group and anim.hasAnimation(self) then anim.cancel(self,lunge.group) end
        lunge=nil
    end
    local function lungeSection(first,last,duration)
        if cam.getMode()==cam.MODE.FirstPerson then
            lunge.group=nil -- The view rig has no leg tracks.
            return
        end
        lunge.group=lunge.name
        if not anim.hasGroup(self,lunge.group) then stopLunge();return end
        anim.cancel(self,lunge.group)
        controller.playBlendedAnimation(lunge.group,{startKey=first,stopKey=last,
            priority=anim.PRIORITY.Hit,blendMask=mask.LowerBody,speed=1/duration,
            autoDisable=last=='stop',loops=0})
        if not anim.isPlaying(self,lunge.group) then stopLunge() end
    end
    local function beginLunge(duration,shield)
        local distance=balance.combat.forwardPowerLungeDistance
        if distance<=0 or not Actor.canMove(self) then return end
        lunge={origin=self.position,distance=distance,speed=distance/duration,
            name=shield and 'requiemforwardlungeshield' or 'requiemforwardlunge'}
        lungeSection('start','plant',duration)
    end
    local function recoverLunge(duration)
        lunge.speed=nil
        lungeSection('plant','stop',duration)
    end
    local function stop()
        stopLunge()
        if requestedSide and self.controls.use==attackType then
            self.controls.use=self.ATTACK_TYPE.NoAttack
        end
        if clip and anim.hasAnimation(self) then anim.cancel(self,clip) end
        clip,weapon,phase,windupStart,attackType,standingStart=nil,nil,nil,nil,nil,nil
        queued,requestedSide,startingWindup=nil,nil,nil
        step,playing,swingSide,shieldItem,nativeGroup=nil,nil,nil,nil,nil
    end

    local function entry(item)
        if not clip or phase~='follow' or weapon~=item or not anim.isPlaying(self,clip) then return 'right','carry',0 end
        local t=anim.getCurrentTime(self,clip)
        local reach,poised,relax,carry=keyTime(clip,'reach'),keyTime(clip,'poised'),keyTime(clip,'relax'),keyTime(clip,'carry')
        if not t or t<reach then return 'right','carry',0 end
        if t>=carry then
            local home=keyTime(clip,'home')
            if cam.getMode()~=cam.MODE.FirstPerson and swingSide=='right' and home and home>carry and t<home then
                -- A fresh right opener retraces the unfinished step back.
                return 'right','home',fraction(home-t,0,keyTime(clip,'replant ready')-home)
            end
            return 'right','carry',0
        end
        local side=swingSide=='right' and 'left' or 'right'
        -- Half of the next windup duplicates this follow, down to each joint.
        if t<=relax then return side,'start',.5*fraction(t,reach,poised) end
        -- The first half of an idle entry reverses the outgoing idle return.
        return side,'carry',.5*(1-fraction(t,relax,carry))
    end

    local function apply(group,o,powerLockRemaining,mode,forwardPower)
        local fists=group=='handtohand'
        if not fists and group~='weapononehand' then return end
        local first,last=o.startKey or o.startkey,o.stopKey or o.stopkey
        local offHand=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft)
        if (clip and group~=nativeGroup) or (clip or lunge) and offHand~=shieldItem then stop() end
        if not first or not last or not onGroundWithWeapon() or fists and offHand then
            stop()
            return
        end
        local direction,firstKey=first:match('^(%a+) (.+)$')
        local lastDirection,lastKey=last:match('^(%a+) (.+)$')
        if not attackTypes[direction] or direction~=lastDirection then stop();return end
        local nativeType=self.ATTACK_TYPE[attackTypes[direction]]
        local windup=firstKey=='start' and lastKey=='max attack'
        local release=firstKey=='max attack' and lastKey=='hit'
        local follow=firstKey:match('follow start$') and lastKey:match('follow stop$')
        if not (windup or release or follow) then stop();return end
        local a,b=keyTime(group,first),keyTime(group,last)
        local offset=o.startPoint or o.startpoint or 0
        if not a or not b or a<0 or b<=a or offset>=1 or (o.speed or 1)<=0 then stop();return end
        local duration=(b-a)*(1-offset)/(o.speed or 1)
        local nativeDuration=duration
        local item=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)
        if fists and item then stop();return end
        local nativeArms=offHand and (not types.Armor.objectIsInstance(offHand)
            or types.Armor.record(offHand).type~=types.Armor.TYPE.Shield)
        if nativeArms then
            -- A torch keeps its native upper-body clock. Only substitute legs.
            if windup or not item or lunge and (weapon~=item or shieldItem~=offHand) then stop();return end
            if release and not lunge and forwardPower and mode=='POWER' then
                weapon,shieldItem=item,offHand
                beginLunge(duration,false)
            elseif follow and lunge and lunge.speed then
                recoverLunge(duration)
            end
            if lunge and lunge.group then
                local lanes=o.blendMask or o.blendmask or mask.All
                o.blendMask=lanes-math.floor(lanes/mask.LowerBody)%2*mask.LowerBody
                o.blendmask=o.blendMask
            end
            return
        end
        local from,to,point,speed
        -- OpenMW can select the other cut if the player changes direction.
        -- The arm continues from the same pose; the new native keys own its type.
        local chained=windup and requestedSide and weapon==item
        if windup then
            local side
            side,from,point=entry(item)
            if chained and side~=requestedSide then
                side,from,point=requestedSide,'carry',0
            end
            local plantedOpener=standingStart
            requestedSide=nil
            stop()
            local name=(fists and 'requiemfistpunch' or offHand and 'requiemshieldchop' or 'requiemgroundchop')..side
            if not fists and not item or not anim.hasGroup(self,name) then return end
            local forward,sideways=self.controls.movement or 0,self.controls.sideMovement or 0
            standingStart=not fists and not self.controls.sneak and forward*forward+sideways*sideways<=moveThreshold*moveThreshold
                and (side=='right' or plantedOpener)
            if from=='home' and not standingStart then from,point='carry',0 end
            -- getTextKeyTime can prefix-match "entryguard" in the view bank.
            if not fists and from=='carry' and cam.getMode()~=cam.MODE.FirstPerson and (keyTime(name,'entry') or -1)>=0 then from='entry' end
            clip,weapon,windupStart,attackType=name,item,from,nativeType
            swingSide,shieldItem,nativeGroup=side,offHand,group
            to=windupEnd[from]
            if standingStart and side=='right' and balance.combat.standingAttackStepDistance>0 then
                local plant=keyTime(name,to)
                step={origin=self.position,plant=plant,takeoff=plant-.75,initial=0,travelled=0}
                if from=='home' then
                    local home=keyTime(name,'home')
                    local returnDuration=home-keyTime(name,'carry')
                    step.takeoff,step.plant=home,home+returnDuration
                    step.initial=stepCurve(fraction(home+(plant-home)*point,home,step.plant))
                end
            end
        elseif not clip or item~=weapon or attackType~=nativeType then stop();return
        elseif release and phase=='release' or follow and phase=='follow' then
            maskNativePose(o,fists or lunge and lunge.group)
            return
        elseif release then
            if forwardPower and mode=='POWER' and not fists then standingStart,step=false,nil end
            from=windupStart
            to=fists and from=='carry' and 'power contact' or strikeEnd[from]
            local loaded=keyTime(clip,windupEnd[from])
            local now=anim.getCurrentTime(self,clip)
            if not now or now<keyTime(clip,from) then now=loaded end
            -- A tap can release before the windup reaches its last pose.
            -- Traverse the remaining arc on the very same track through impact.
            local begin=keyTime(clip,from)
            if fists and mode~='POWER' then
                -- Enter the short strike at the exact pose reached while charging.
                -- Late Normal releases retrace the deeper anticipation.
                local u=fraction(now,begin,loaded)
                if u>.5 then
                    from,to,point='quick charged','short charged end',1-u
                elseif from=='start' then
                    from,to,point='quick combo','short combo end',u
                else
                    from,to,point='quick carry','short opener end',u
                end
                point=point/(keyTime(clip,to)-keyTime(clip,from))
            else
                point=fraction(math.min(now,loaded),begin,keyTime(clip,to))
            end
        else
            from,to,point='reach','carry',0
            step=nil
            -- Keep moving into the return while the native input lock expires.
            duration=duration+math.max(duration,powerLockRemaining or 0)
        end
        speed=speed or (keyTime(clip,to)-keyTime(clip,from))*(1-point)/duration
        local lanes=upper
        if cam.getMode()==cam.MODE.FirstPerson then
            lanes=mask.RightArm+((shieldItem or fists) and mask.LeftArm or 0)
        elseif standingStart and not self.controls.sneak then
            local footPlant=keyTime(clip,'foot plant')
            if footPlant and footPlant>=0 then lanes=mask.All end
        end
        -- Keep the hand and combo on their original clock. The foot alone
        -- finishes returning after the right cut's input window has closed.
        if follow and lanes==mask.All and swingSide=='right' and (keyTime(clip,'home') or -1)>=0 then
            to='home'
        end
        anim.cancel(self,clip)
        local keepStepLegs=standingStart and swingSide=='right' and lanes==mask.All
        playing={startKey=from,stopKey=to,startPoint=point,priority=keepStepLegs and stepPriority or priority,
            blendMask=lanes,speed=speed,autoDisable=follow and true or false,loops=0}
        controller.playBlendedAnimation(clip,playing)
        if not anim.isPlaying(self,clip) then stop();return end
        if release and forwardPower and mode=='POWER' and not fists then
            beginLunge(nativeDuration,shieldItem)
        elseif follow and lunge then
            recoverLunge(nativeDuration)
        end
        phase=windup and 'windup' or release and 'release' or 'follow'
        maskNativePose(o,fists or lunge and lunge.group)
        if chained then
            startingWindup=true
            self.controls.use=attackType
            return true
        end
    end

    local function manualMovement()
        local forward=readRange('MoveForward')-readRange('MoveBackward')
        local sideways=readRange('MoveRight')-readRange('MoveLeft')
        return forward*forward+sideways*sideways>moveThreshold*moveThreshold
    end
    local function update(dt)
        if not clip and not lunge then return end
        local offHand=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft)
        if shieldItem~=offHand or not onGroundWithWeapon() or Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)~=weapon
            or phase=='follow' and not anim.isPlaying(self,clip)
            or not clip and lunge and not lunge.speed and (not lunge.group or not anim.isPlaying(self,lunge.group)) then
            stop()
            return
        end
        if not dt or dt<=0 or not playing or (not step and playing.priority~=stepPriority) then return end
        local c=self.controls
        local now=anim.getCurrentTime(self,clip)
        if not now then stop();return end
        if manualMovement() or c.jump or c.sneak
            or not Actor.canMove(self) or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
            or not require('scripts.Requiem.gameplay_input').allowed() then
            step,standingStart=nil,false
            if playing.priority==stepPriority then
                playing.startPoint=math.min(1-1e-6,fraction(now,keyTime(clip,playing.startKey),keyTime(clip,playing.stopKey)))
                playing.priority,playing.blendMask=priority,upper
                anim.cancel(self,clip)
                controller.playBlendedAnimation(clip,playing)
            end
            return
        end
        if not step then return end
        -- Ask native walking physics for only the distance due on this KF
        -- sample. A blocked step expires at contact and never pushes on the reverse.
        local delta=self.position-step.origin
        local travelled=math.sqrt(delta.x*delta.x+delta.y*delta.y)
        local nextTime=now+playing.speed*dt
        local f=fraction(nextTime,step.takeoff,step.plant)
        local target=balance.combat.standingAttackStepDistance*(stepCurve(f)-step.initial)
        -- The last walking command can still be in the physics queue. Brake
        -- for the displacement already measured during that frame.
        local remaining=target-travelled-math.max(0,travelled-step.travelled)*2
        step.travelled=travelled
        if now>=step.plant then step.plantedTime=(step.plantedTime or 0)+dt end
        if remaining<=0 or (step.plantedTime or 0)>=balance.combat.standingAttackStepSettleSeconds then return end
        local speed=Actor.getWalkSpeed(self)
        if speed>0 then
            c.run=false
            c.movement=math.min(1,remaining/(speed*dt))
        end
    end
    local function comboInput(pressed,activeAttack)
        local use=self.ATTACK_TYPE
        if phase=='windup' and startingWindup then
            if not activeAttack then return attackType end
            startingWindup=false
        end
        if phase=='release' then return use.NoAttack end
        if phase~='follow' then return end
        local raw=self.controls.use
        local acceptsCombo=raw==use.Any or raw==attackType or raw==use.NoAttack
        local now, beforeCarry
        if acceptsCombo and not requestedSide then
            now=anim.getCurrentTime(self,clip)
            beforeCarry=not now or now<keyTime(clip,'carry')
            -- While the previous strike owns the input, an empty queue yields
            -- NoAttack in either menu state. Only a new or pending press needs the gate.
            if beforeCarry and not pressed and not queued then return use.NoAttack end
        end
        if not require('scripts.Requiem.gameplay_input').allowed() then
            queued,requestedSide=nil,nil
            return use.NoAttack
        end
        if not acceptsCombo then
            queued,requestedSide=nil,nil
            return
        end
        if requestedSide then return attackType end
        if not beforeCarry then return end
        if pressed and raw~=use.NoAttack then queued=true end
        if not queued then return use.NoAttack end
        if not now or now<keyTime(clip,'poised') then return use.NoAttack end
        requestedSide=entry(weapon)
        queued=nil
        -- Hit has already fired. End only the old native follow; the next
        -- controls.use press goes through the engine's regular windup and Hit.
        if anim.isPlaying(self,nativeGroup) then anim.cancel(self,nativeGroup) end
        return attackType
    end
    local function reset()
        stop()
        if anim.hasAnimation(self) then
            for _,name in ipairs({'requiemgroundchopright','requiemgroundchopleft','requiemshieldchopright','requiemshieldchopleft',
                                      'requiemfistpunchright','requiemfistpunchleft','requiemforwardlunge','requiemforwardlungeshield'}) do
                if anim.hasGroup(self,name) then anim.cancel(self,name) end
            end
        end
    end
    return {apply=apply,update=update,comboInput=comboInput,
        forwardLungeSpeed=function()
            if not lunge or not lunge.speed then return nil end
            local d=self.position-lunge.origin
            return d.x*d.x+d.y*d.y<lunge.distance*lunge.distance and lunge.speed or 0
        end,
        isSteppingFromRest=function() return step~=nil and not manualMovement() end,
        awaitingWindup=function() return requestedSide~=nil end,stop=stop,reset=reset}
end
return M
