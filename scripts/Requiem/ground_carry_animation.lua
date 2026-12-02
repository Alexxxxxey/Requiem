-- Ordinary free-hand carry follows the native gait. Shield and lateral strides
-- drive their own root and footfalls at the current ground speed.
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local controller = I.AnimationController
local melee = require('scripts.Requiem.weapon_specializations')
local config = require('scripts.Requiem.balance_config').movement
local Actor, slots = types.Actor, types.Actor.EQUIPMENT_SLOT
local bones, mask, movement = anim.BONE_GROUP, anim.BLEND_MASK, anim.PRIORITY.Movement
local bodyPriority = {[bones.LowerBody]=movement,[bones.Torso]=movement,[bones.LeftArm]=movement}
local handPriority = {[bones.RightArm]=movement}
local bodyMask = mask.LowerBody + mask.Torso + mask.LeftArm
-- Above the base idle, below engine turns, movement and actions.
local idlePriority = anim.PRIORITY.Default + 1
local idleBodyPriority = {[bones.LowerBody]=idlePriority,[bones.Torso]=idlePriority,[bones.LeftArm]=idlePriority}
local idleHandPriority = {[bones.RightArm]=idlePriority}

local gaits = {requiemjogback='jogback',idle1h='idle',turnleft1h='turnleft',turnright1h='turnright'}
local guardArms = {requiemguardsword=true, requiemguardswordlower=true,
                   requiemguardsupported=true, requiemguardsupportedlower=true}
local actionPriority = {weapononehand='Weapon',jump1h='Jump',requiemjumpforward='Movement',
    requiemsprintforward='Movement',requiemsprintforwarddress='Movement',requiemsprintstop='Movement',
    rqlandlight='Movement',rqlandsoft='Movement',rqlandhard='Movement'}
for i=1,5 do actionPriority['hit'..i]='Hit' end
for _,dir in ipairs({'forward','backward','left','right'}) do actionPriority['requiemdodge'..dir]='Hit' end
for _,dir in ipairs({'left','right'}) do
    for _,gait in ipairs({'walk','run'}) do actionPriority['requiemdodgestepshield'..gait..dir]='Hit' end
end

local swordDraw = 'requiemsworddraw'
local sprintSources = {requiemsprintforward=true, requiemsprintforwarddress=true}

local function isTurn(group)
    return group=='turnleft1h' or group=='turnright1h'
end
for _, speed in ipairs({'walk','run'}) do
    for _, direction in ipairs({'forward','back','left','right'}) do
        gaits[speed..direction..'1h'] = speed..direction
    end
end

local viewPriority = {idle1h='Default', jump1h='Jump', weapononehand='Weapon',
    hit1='Hit', hit2='Hit', hit3='Hit', knockdown='Knockdown', knockout='Knockdown'}
for native in pairs(gaits) do
    if native:match('1h$') and native~='idle1h' then viewPriority[native]='Movement' end
end
for _,direction in ipairs({'forward','back','left','right'}) do viewPriority['sneak'..direction..'1h']='Movement' end
for _,direction in ipairs({'forward','backward','left','right'}) do viewPriority['requiemdodge'..direction]='Hit' end

local M = {}
local function hasOneHandedWeapon()
    local weapon = Actor.getEquipment(self,slots.CarriedRight)
    local profile = weapon and types.Weapon.objectIsInstance(weapon)
        and melee.forWeaponType(types.Weapon.record(weapon).type)
    return profile and profile.skill=='onehanded'
end

local function movingDraw()
    local c=self.controls
    local f,s=c.movement or 0,c.sideMovement or 0
    return f*f+s*s>config.movementInputThreshold^2
end

local function canDraw()
    local c=self.controls
    return c and not c.sneak and not c.jump and camera.getMode()~=camera.MODE.FirstPerson
        and not Actor.getEquipment(self,slots.CarriedLeft) and Actor.isOnGround(self)
        and not Actor.isSwimming(self) and hasOneHandedWeapon()
end

function M.onWeaponEquip(group,options)
    if group=='weapononehand' and options.startKey=='equip start' and options.stopKey=='equip stop'
        and not options.skip and canDraw() and anim.hasGroup(self,swordDraw) then
        options.speed=(options.speed or 1)*config.oneHandedDrawSpeed
    end
end

local function isShield(item)
    return item and types.Armor.objectIsInstance(item) and types.Armor.record(item).type==types.Armor.TYPE.Shield
end

function M.jumpCarry()
    if not hasOneHandedWeapon() then return end
    local left=Actor.getEquipment(self,slots.CarriedLeft)
    if not left then return 'armed' end
    if isShield(left) then return 'shield' end
end

-- Carry clips have silent plant markers on the same clock as their footfalls.
-- Measure progress between successive plants, including the step over the seam.
local function plantClock(group)
    local start = anim.getTextKeyTime(self,group..': loop start')
    local stop = anim.getTextKeyTime(self,group..': loop stop')
    local left = anim.getTextKeyTime(self,group..': left plant')
    local right = anim.getTextKeyTime(self,group..': right plant')
    if start and stop and stop > start and left and right and left >= start and right >= start and left ~= right then
        local length=stop-start
        return {start=start, length=length, left=left, toRight=(right-left)%length}
    end
end

local runSide = {requiemgroundrunleft=-1, requiemgroundrunstrafeleft=-1,
                 requiemgroundrunright=1, requiemgroundrunstraferight=1}

local function matchStride(previous, time, nextGroup)
    if not time then return end
    local old, new = plantClock(previous), plantClock(nextGroup)
    if not old or not new or time < old.start then return end
    -- The leg lifts use opposite phase clocks. Keep the supporting foot
    -- through a reversal while the body blends to the new direction.
    if runSide[previous] and runSide[nextGroup]==-runSide[previous] then
        return (-(time-old.start)/old.length)%1
    end
    local elapsed = (time-old.left)%old.length
    local offset
    if elapsed < old.toRight then
        offset = elapsed/old.toRight*new.toRight
    else
        local swing = (elapsed-old.toRight)/(old.length-old.toRight)
        offset = new.toRight+swing*(new.length-new.toRight)
    end
    return ((new.left-new.start+offset)/new.length)%1
end

function M.new()
    local source, body, hand, rate
    local compactPeriod, compactDistance
    local shieldPosture, postureRate
    local shieldArm, shieldArmRate
    local drawBelt
    local actionPosture, actionSource, lastActionTime, actionRate, actionMask
    local lastStrideTime
    local touchdownFoot

    local function strafing()
        local c = self.controls
        return c and not c.sneak and not c.jump and math.abs(c.movement or 0)<=config.movementInputThreshold
            and math.abs(c.sideMovement or 0)>config.movementInputThreshold
    end

    local function stop(replacing)
        if body and anim.hasAnimation(self) then
            local lower = anim.getActiveGroup(self,bones.LowerBody)
            local resume = not replacing and compactPeriod and self.controls
                and (math.abs(self.controls.sideMovement or 0)>0 or math.abs(self.controls.movement or 0)>0)
                and not self.controls.sneak and (lower==body or not gaits[lower])
                and Actor.getStance(self)==Actor.STANCE.Weapon and Actor.isOnGround(self) and not Actor.isSwimming(self)
                and not anim.isPlaying(self,source) and anim.hasGroup(self,source) and hasOneHandedWeapon()
            local phase
            if resume then
                local time = anim.getCurrentTime(self,body)
                phase = time and math.max(0,(time-anim.getTextKeyTime(self,body..': loop start'))/compactPeriod)%1 or 0
            end
            anim.cancel(self,body)
            if hand then anim.cancel(self,hand) end
            if resume then
                controller.playBlendedAnimation(source,{priority=movement,blendMask=mask.All,startKey='loop start',
                    stopKey='loop stop',startPoint=phase,loops=2147483647,forceLoop=true})
            end
        end
        source, body, hand, rate = nil, nil, nil, nil
        compactPeriod, compactDistance = nil, nil
        lastStrideTime = nil
    end

    local function stopShieldArm()
        if shieldArm and anim.hasAnimation(self) then anim.cancel(self,shieldArm) end
        shieldArm, shieldArmRate = nil, nil
    end

    local function stopShieldPosture()
        stopShieldArm()
        if shieldPosture and anim.hasAnimation(self) then anim.cancel(self,shieldPosture) end
        shieldPosture, postureRate = nil, nil
    end

    local function stopAll()
        touchdownFoot=nil
        stopShieldPosture()
        stop()
    end

    local function stopDrawBelt()
        if drawBelt and anim.hasAnimation(self) then anim.cancel(self,drawBelt) end
        drawBelt=nil
    end

    local function followDrawBelt(percent)
        if not body or not body:match('^requiemground') then stopDrawBelt(); return end
        local belt='rqdrawbelt'..percent
        local stamp=anim.getCurrentTime(self,body)
        if not stamp or stamp<0 or not anim.hasGroup(self,belt) then stopDrawBelt(); return end
        -- The leg controllers repeat the ground carry bank inside each belt
        -- group. Seek to the actual gait time, including turns and loop seams.
        local start=anim.getTextKeyTime(self,belt..': start')
        local period=anim.getTextKeyTime(self,belt..': stop')-start
        local current=drawBelt==belt and anim.getCurrentTime(self,belt)
        local speed=anim.getSpeed(self,body)
        if not current or math.abs(current-start-stamp)>1/60 then
            stopDrawBelt()
            controller.playBlendedAnimation(belt,{priority=movement+1,blendMask=mask.LowerBody,
                startPoint=stamp/period,speed=speed,loops=0,autoDisable=true})
            drawBelt=belt
        elseif anim.getSpeed(self,belt)~=speed then
            anim.setSpeed(self,belt,speed)
        end
    end

    local function stopAction()
        stopDrawBelt()
        if actionPosture and anim.hasAnimation(self) then anim.cancel(self,actionPosture) end
        actionPosture, actionSource, lastActionTime, actionRate, actionMask = nil,nil,nil,nil,nil
    end

    local function reset()
        stopAll()
        stopAction()
        -- A current-version save can restore a loop before our transient state.
        if not anim.hasAnimation(self) then return end
        for percent=0,100 do
            local belt='rqdrawbelt'..percent
            if anim.isPlaying(self,belt) then anim.cancel(self,belt) end
        end
        for group in pairs(actionPriority) do
            local name='requiemshieldalign'..group
            local time=anim.getCurrentTime(self,name)
            if time and time>=0 then anim.cancel(self,name) end
        end
        for _, name in ipairs({'requiemsprintswordcarry','requiemsprintshieldcarry',swordDraw}) do
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
        end
        for src in pairs(viewPriority) do
            local name='requiemshieldgrip'..src
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
        end
        local left = anim.getActiveGroup(self,bones.LeftArm)
        if left and left:match('^requiemguardshieldpose') then anim.cancel(self,left) end
        -- A higher-priority action can hide the restored upper-body loop on load.
        for native,gait in pairs(gaits) do
            for _,suffix in ipairs({native,gait}) do
                local name = 'requiemshieldfront'..suffix
                if anim.isPlaying(self,name) then
                    anim.cancel(self,name)
                    -- The arm shares this saved gait clock and may be hidden
                    -- underneath a reaction when the transient owners reset.
                    local prefix = 'requiemguardshieldpose'..suffix
                    for _,kind in ipairs({'lift','hit','bash'}) do
                        for i=0,16 do
                            local fitted=prefix..kind..i
                            if anim.isPlaying(self,fitted) then anim.cancel(self,fitted) end
                        end
                    end
                end
            end
        end
        for _, name in ipairs({'requiemgroundidle','requiemgroundshieldidle','requiemcarryidle','requiemgroundturnleft',
                               'requiemgroundturnright','requiemcarryturnleft','requiemcarryturnright'}) do
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
        end
        for _, lane in ipairs({bones.LowerBody,bones.RightArm}) do
            local name = anim.getActiveGroup(self,lane)
            if name and (name:match('^requiemground') or name:match('^requiemcarry')) and
                (name:match('walk') or name:match('run') or name:match('jog')) then
                anim.cancel(self,name)
            end
        end
    end

    local function updateGait(threshold, turnToMovement, controls, shield)
        if body and shield ~= (body:match('^requiemgroundshield') ~= nil) then stop() end

        local f, s = controls.movement or 0, controls.sideMovement or 0
        local moving = f*f+s*s > threshold*threshold
        local lower = anim.getActiveGroup(self,bones.LowerBody)
        if drawBelt and lower==drawBelt then lower=body end
        if touchdownFoot and (not strafing() or lower and not (gaits[lower] or lower=='jump1h'
            or lower=='idle' or lower:match('^requiemjump') or lower==body)) then touchdownFoot=nil end
        -- OpenMW turns the forward/backward walk onto the diagonal. Follow
        -- its actual gait even when Guard turns a held Run input into a walk.
        local carrier = lower==body and source or lower
        local shieldLongitudinal = shield and math.abs(f)>threshold
            and (math.abs(s)<=threshold or carrier and carrier:match('^walk'))
        if shield and moving and not shieldLongitudinal and not strafing() then stop(); return end
        local torso = anim.getActiveGroup(self,bones.Torso)
        if shieldPosture and torso==shieldPosture then torso=lower end
        local right = anim.getActiveGroup(self,bones.RightArm)
        local left = anim.getActiveGroup(self,bones.LeftArm)
        if shieldPosture and right==shieldPosture then right=lower end
        -- Prime the ordinary idle or stride under the draw. When the equip
        -- clock ends the feet and wrist already have their next pose.
        if actionPosture==swordDraw then
            if lower==swordDraw then lower='idle1h' end
            if torso==swordDraw then torso=lower end
            if right==swordDraw then right=lower==body and hand or lower end
            if left==swordDraw then left=lower end
        end
        -- Guard owns both arms through raise, hold and lower. Leave the
        -- current stride (including a planted idle or turn) running underneath.
        local guarding = guardArms[right] and left == right
        local swinging = moving and (right=='requiemgroundchopright' or right=='requiemgroundchopleft'
            or right=='requiemshieldchopright' or right=='requiemshieldchopleft')
        -- The engine can replace the outgoing group before our next update.
        if body and source ~= 'idle1h' then
            local time = anim.getCurrentTime(self,body)
            if time and time >= 0 then lastStrideTime = time end
        end
        if compactPeriod and lower == body then
            -- On a direct reversal the engine decelerates before switching its
            -- movement group. Finish the old stride on that physical clock.
            -- Keep the outgoing lateral loop through the native direction
            -- change. Restarting its stock entrance here breaks the stride.
            local enteringDiagonal = turnToMovement and math.abs(f)>threshold and math.abs(s)>threshold
                and (s<0 and source:find('left',1,true) or s>0 and source:find('right',1,true))
            -- With a shield both straight and side loops own the root. Keep the
            -- outgoing foot until OpenMW selects the next movement direction.
            local keepStride = strafing() or enteringDiagonal or shieldLongitudinal
            if keepStride and (swinging or torso == body and (guarding or right == body)) then
                local speed = Actor.getCurrentSpeed(self)*compactPeriod/compactDistance
                if speed ~= rate then anim.setSpeed(self,body,speed); rate=speed end
                return
            end
            stop()
            lower = anim.getActiveGroup(self,bones.LowerBody)
            if not shield then
                torso = anim.getActiveGroup(self,bones.Torso)
                right = anim.getActiveGroup(self,bones.RightArm)
                left = anim.getActiveGroup(self,bones.LeftArm)
            end
        end
        local native = lower
        if body and lower == body then
            native = source
            if not anim.isPlaying(self,native) then
                native = nil
                if not moving then
                    for _,group in ipairs({'turnleft1h','turnright1h','idle1h'}) do
                        if anim.isPlaying(self,group) then native=group; break end
                    end
                else
                    for group in pairs(gaits) do
                        if group~='idle1h' and not isTurn(group) and anim.isPlaying(self,group) then native=group; break end
                    end
                end
            end
        end
        local gait = gaits[native]
        if not gait or not anim.isPlaying(self,native) then stop(); return end
        local idle = gait == 'idle'
        local turning = isTurn(native)
        if (idle or turning) == moving then stop(); return end
        local armsAvailable = (right == native or right == hand or shield and right == body)
            and (not (idle or turning) or left == native or left == body or shield and left == shieldPosture or shield and left and left:match('^requiemguardshield'))
        if not swinging and ((torso ~= native and torso ~= body) or not (guarding or armsAvailable)) then stop(); return end

        local lateral = not turning and (gait:match('left$') or gait:match('right$'))
        if shield then
            if gait=='jogback' then gait='runback' end
            if turning or not (idle or lateral or shieldLongitudinal)
                or shieldLongitudinal and gait:match('^run') and not config.shieldStraightRunEnabled then stop(); return end
        end
        if lateral then
            -- Reversing a walking diagonal can briefly carry the actor
            -- sideways. Follow that footfall until the native gait changes.
            if not strafing() and not (shieldLongitudinal and gait:match('^walk')) then stop(); return end
            if not shield and not turnToMovement then gait=gait:gsub('left$','strafeleft'):gsub('right$','straferight') end
        elseif not shield and moving and turnToMovement and math.abs(s) > threshold and math.abs(s) >= .40*math.abs(f) then
            -- Keep the diagonal while the engine decelerates its forward/back
            -- carrier into a pure sidestep. Both clips now share the same foot.
            gait = gait .. (s < 0 and 'left' or 'right')
        end
        local wanted = (shield and 'requiemgroundshield' or 'requiemground')..gait
        local speed = anim.getSpeed(self,native)
        if shield and idle and body==wanted and anim.isPlaying(self,body) then return end
        if hand and body == wanted and source == native and anim.isPlaying(self,body) and anim.isPlaying(self,hand) then
            if rate ~= speed then anim.setSpeed(self,body,speed); anim.setSpeed(self,hand,speed); rate=speed end
            return
        end
        local grip = 'requiemcarry'..gait
        local previous, previousTime, previousSource = body, lastStrideTime, source
        local fromSide = compactPeriod ~= nil
        if not anim.hasGroup(self,wanted) or not shield and not anim.hasGroup(self,grip) then stop(); return end
        stop(true)
        local distanceDriven = lateral or shieldLongitudinal
        local matched = (distanceDriven or fromSide) and matchStride(previous,previousTime,wanted)
        local phase = matched
        if touchdownFoot and lateral then
            local clock=plantClock(wanted)
            if clock then
                local plant=clock.left+(touchdownFoot=='right' and clock.toRight or 0)
                phase=((plant-clock.start)/clock.length)%1
            end
            touchdownFoot=nil
        end
        if turning then
            phase = 0
            -- The same lifted leg retraces its arc when the turn reverses.
            if isTurn(previousSource) and previousSource~=native and previousTime then
                local a = anim.getTextKeyTime(self,previous..': loop start')
                local b = anim.getTextKeyTime(self,previous..': loop stop')
                if b>a and previousTime>=a then phase=(1-(previousTime-a)/(b-a))%1 end
            end
        end
        local startKey = (idle or not phase and (distanceDriven or not shield and not turning)) and 'start' or 'loop start'
        local start = anim.getTextKeyTime(self,native..': '..startKey)
        local last = anim.getTextKeyTime(self,native..(idle and ': stop' or ': loop stop'))
        if not phase then
            local time = anim.getCurrentTime(self,native)
            if not time or not start or not last or last <= start or time < start then return end
            phase = (time-start)/(last-start) % 1
        end
        local function play(name, priority, lanes)
            controller.playBlendedAnimation(name,{priority=priority,blendMask=lanes,startKey=startKey,
                stopKey='loop stop',startPoint=phase,loops=2147483647,forceLoop=true,autoDisable=true,speed=speed})
            return anim.isPlaying(self,name)
        end
        if shield and idle then
            speed = 1
            if play(wanted,idlePriority,mask.All) then body,source,rate=wanted,native,speed end
            return
        end
        if distanceDriven then
            local period = last-anim.getTextKeyTime(self,native..': loop start')
            local distance
            if shield then
                period = anim.getTextKeyTime(self,wanted..': loop stop') - anim.getTextKeyTime(self,wanted..': loop start')
                distance = (lateral and config.shieldStrafeDistance or config.shieldStraightDistance)[gait]
            elseif runSide[wanted] then
                distance = runSide[wanted] == 1 and config.crossoverRunRightDistance or config.crossoverRunLeftDistance
            else
                -- The bare sword hand leads. Its step mirrors the opposite shield walk.
                distance = config.shieldStrafeDistance[gait:match('left$') and 'walkright' or 'walkleft']
            end
            speed = Actor.getCurrentSpeed(self)*period/distance
            if play(wanted,movement,mask.All) then
                if anim.isPlaying(self,native) then anim.cancel(self,native) end
                body, source, rate = wanted, native, speed
                compactPeriod, compactDistance = period, distance
            end
            return
        end
        if fromSide and matched and moving and not turning then
            -- Non-lateral carry clips are silent. Align the native footstep
            -- carrier to the same two plants when resuming diagonal movement.
            anim.cancel(self,native)
            play(native,movement,mask.All)
        end
        body, hand, source, rate = wanted, grip, native, speed
        if not play(body,idle and idleBodyPriority or bodyPriority,bodyMask)
            or not play(hand,idle and idleHandPriority or handPriority,mask.RightArm) then stop() end
    end

    -- The shield stance belongs to the gait. Raising, holding and lowering
    -- the shield only change its arm, so the torso stays on the same clock.
    local function updateShieldPosture()
        local lower = anim.getActiveGroup(self,bones.LowerBody)
        local torso = anim.getActiveGroup(self,bones.Torso)
        if not lower or not torso or (torso~=lower and torso~=shieldPosture) then stopShieldPosture(); return end
        local suffix = lower:match('^requiemgroundshield(%a+)$') or (gaits[lower] and lower)
        if not suffix then stopShieldPosture(); return end
        local group = 'requiemshieldfront'..suffix
        local speed = anim.getSpeed(self,lower)
        local left = anim.getActiveGroup(self,bones.LeftArm)
        local stage = left and left:match('^requiemguardshield') and I.RequiemGuard
            and I.RequiemGuard.getGroundShieldPose and I.RequiemGuard.getGroundShieldPose()
        local arm = stage and ('requiemguardshieldpose'..suffix..stage) or nil
        local newPosture = shieldPosture~=group or not anim.isPlaying(self,group)
        local newArm = arm and (arm~=shieldArm or not anim.isPlaying(self,arm))

        if shieldArm and not arm then stopShieldArm() end
        if not newPosture and speed~=postureRate then anim.setSpeed(self,group,speed); postureRate=speed end
        if arm and not newArm and speed~=shieldArmRate then anim.setSpeed(self,arm,speed); shieldArmRate=speed end
        if not newPosture and not newArm then return end
        local start = anim.getTextKeyTime(self,lower..': start')
        local time = anim.getCurrentTime(self,lower)
        if not time or not start or start<0 or time<start then return end
        local loop = anim.getTextKeyTime(self,lower..': loop start')
        local finish = anim.getTextKeyTime(self,lower..': loop stop')
        if not loop or loop<start then loop=start end
        if not finish or finish<=loop then finish=anim.getTextKeyTime(self,lower..': stop') end
        if not finish or finish<=loop then return end
        local entry = time<loop
        local phase = entry and (time-start)/(finish-start) or ((time-loop)/(finish-loop))%1
        local function play(name,priority,lane)
            if not anim.hasGroup(self,name) then return false end
            controller.playBlendedAnimation(name,{priority=priority,blendMask=lane,
                startKey=entry and 'start' or 'loop start',stopKey='loop stop',startPoint=phase,
                speed=speed,loops=2147483647,forceLoop=true})
            return anim.isPlaying(self,name)
        end
        if newPosture then
            if shieldPosture then anim.cancel(self,shieldPosture) end
            shieldPosture, postureRate = nil,nil
            if play(group,movement+1,mask.Torso+mask.LeftArm+mask.RightArm) then shieldPosture,postureRate=group,speed end
        end
        if newArm then
            -- A separate priority leaves the underlying timed Guard action
            -- alive. Its stop/hit markers remain the sole gameplay authority.
            if play(arm,anim.PRIORITY.Block+1,mask.LeftArm) then
                shieldArm,shieldArmRate=arm,speed
            else
                stopShieldArm()
            end
        end
    end

    -- A weapon wind-up can freeze or jump to another follow-through on the
    -- same engine group. Both the body posture and the view grip follow its clock.
    local function updateAction()
        if not anim.hasAnimation(self) then stopAction(); return end
        local view=camera.getMode()==camera.MODE.FirstPerson
        local lane=view and bones.LeftArm or bones.Torso
        local src=anim.getActiveGroup(self,lane)
        if view and I.RequiemGuard and I.RequiemGuard.getState and I.RequiemGuard.getState()~='IDLE' then
            stopAction()
            return
        end
        if actionPosture and src==actionPosture then
            local right=anim.getActiveGroup(self,bones.RightArm)
            if actionPosture==swordDraw then
                src='weapononehand'
            elseif view then
                -- A native weapon action can own the arms alone. Ground
                -- chops already carry the shield grip on their own left lane.
                src=viewPriority[right] and right or anim.getActiveGroup(self,bones.Torso)
                if right and right:match('^requiemshieldchop') then src=nil end
            else
                local lower=anim.getActiveGroup(self,bones.LowerBody)
                src=(lower==actionSource or right==actionSource) and actionSource or nil
            end
        end
        local priorityKey=(view and viewPriority or actionPriority)[src]
        local priority=priorityKey and anim.PRIORITY[priorityKey]
        if not priority or Actor.getStance(self)~=Actor.STANCE.Weapon or Actor.isSwimming(self)
            or not hasOneHandedWeapon() then stopAction(); return end
        local left=Actor.getEquipment(self,slots.CarriedLeft)
        local shield=isShield(left)
        local sprint=not view and sprintSources[src] and anim.getActiveGroup(self,bones.LowerBody)==src
        local draw=src=='weapononehand' and canDraw()
        if not shield and not draw and (not sprint or left) then stopAction(); return end

        local group=(view and 'requiemshieldgrip' or 'requiemshieldalign')..src
        local priorities={[lane]=priority+1}
        local blendMask=view and mask.LeftArm or mask.Torso
        local firstKey=src=='weapononehand' and 'equip start' or 'start'
        local startKey,stopKey='start','stop'
        if draw then
            local walking=movingDraw()
            group=swordDraw
            priorities=priority+1
            blendMask=walking and mask.Torso+mask.RightArm+mask.LeftArm or mask.All
        elseif sprint then
            group=shield and 'requiemsprintshieldcarry' or 'requiemsprintswordcarry'
            priorities={[bones.RightArm]=priority+1}
            blendMask=mask.RightArm
            if shield then
                priorities[bones.LeftArm],priorities[bones.Torso]=priority+1,priority+1
                blendMask=blendMask+mask.LeftArm+mask.Torso
            end
            firstKey,startKey,stopKey='loop start','loop start','loop stop'
        end
        if not anim.hasGroup(self,group) then stopAction(); return end
        local first=anim.getTextKeyTime(self,src..': '..firstKey)
        local stamp=anim.getCurrentTime(self,src)
        local start=anim.getTextKeyTime(self,group..': '..startKey)
        local length=anim.getTextKeyTime(self,group..': '..stopKey)-start
        local sourceLength=draw and anim.getTextKeyTime(self,src..': equip stop')-first or length
        if not stamp or first<0 or length<=0 or sourceLength<=0 or stamp<first-.001
            or stamp>first+sourceLength+.001 then stopAction(); return end
        local elapsed=length*math.max(0,math.min(1,(stamp-first)/sourceLength))
        local speed=anim.getSpeed(self,src)*length/sourceLength
        if not sprint and actionSource==src and stamp==lastActionTime then speed=0 end
        local clock=actionPosture==group and anim.getCurrentTime(self,group)
        if not clock or actionMask~=blendMask or math.abs(clock-start-elapsed)>1/60 then
            stopAction()
            controller.playBlendedAnimation(group,{priority=priorities,blendMask=blendMask,
                startKey=startKey,stopKey=stopKey,startPoint=elapsed/length,speed=speed,
                loops=sprint and 2147483647 or 0,forceLoop=sprint or nil,autoDisable=false})
            actionPosture,actionSource,actionMask=group,src,blendMask
        elseif speed~=actionRate then
            anim.setSpeed(self,group,speed)
        end
        if draw and blendMask~=mask.All and stamp>=anim.getTextKeyTime(self,src..': equip attach') then
            followDrawBelt(math.floor(100*elapsed/length+.5))
        else
            stopDrawBelt()
        end
        lastActionTime,actionRate=stamp,speed
    end

    local function update(threshold, turnToMovement, landingFoot)
        local controls = self.controls
        if not controls or controls.sneak or controls.jump or camera.getMode() == camera.MODE.FirstPerson
            or not Actor.isOnGround(self) or Actor.isSwimming(self) or not Actor.canMove(self)
            or not anim.hasAnimation(self) or Actor.getStance(self) ~= Actor.STANCE.Weapon
            or not hasOneHandedWeapon() then stopAll(); return end

        local offHand = Actor.getEquipment(self,slots.CarriedLeft)
        local shield = not not offHand
        if shield and not isShield(offHand) then stopAll(); return end
        if landingFoot then touchdownFoot=landingFoot end
        if not shield then stopShieldPosture() end
        updateGait(threshold,turnToMovement,controls,shield)
        if shield then updateShieldPosture() end
    end

    return {
        update=update, updateAction=updateAction, stop=stopAll, reset=reset,
        ownsGroup=function(group)
            return group ~= nil and (group == body or group == hand or group == shieldPosture
                or group == actionPosture and sprintSources[actionSource]
                or group == actionPosture and group:match('^requiemshieldgrip')
                and (gaits[actionSource]~=nil or actionSource=='jump1h' or actionSource:match('^sneak')~=nil))
        end,
        isMoving=function()
            if actionPosture==swordDraw then return true end
            if not source and anim.hasAnimation(self) and anim.getActiveGroup(self,bones.Torso)=='weapononehand' then
                return true
            end
            if source=='idle1h' then return isTurn(anim.getActiveGroup(self,bones.LowerBody)) end
            return source~=nil
        end,
    }
end
return M
