-- Straight sword and shield strides follow the native gait. Lateral strides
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
local legsPriority = {[bones.LowerBody]=movement}
local bodyMask = mask.LowerBody + mask.Torso + mask.LeftArm
-- Above the base idle, below engine turns, movement and actions.
local idlePriority = anim.PRIORITY.Default + 1
local idleBodyPriority = {[bones.LowerBody]=idlePriority,[bones.Torso]=idlePriority,[bones.LeftArm]=idlePriority}
local idleHandPriority = {[bones.RightArm]=idlePriority}

local gaits = {requiemjogback='jogback',idle1h='idle',turnleft1h='turnleft',turnright1h='turnright'}
local bowRuns = {runforwardbow='runforward',runbackbow='runback',requiemjogbackbow='jogback'}
local guardArms = {requiemguardsword=true, requiemguardswordlower=true,
                   requiemguardsupported=true, requiemguardsupportedlower=true}
local actionPriority = {weapononehand='Weapon',jump1h='Jump',requiemjumpforward='Movement',
    requiemsprintforward='Movement',requiemsprintforwarddress='Movement',requiemsprintstop='Movement',
    rqlandlight='Movement',rqlandsoft='Movement',rqlandhard='Movement'}
for i=1,5 do actionPriority['hit'..i]='Hit' end
for _,dir in ipairs({'forward','backward','left','right'}) do
    actionPriority['requiemdodge'..dir]='Hit'
    actionPriority['requiemdodgesword'..dir]='Hit'
end
for _,dir in ipairs({'left','right'}) do
    for _,gait in ipairs({'walk','run'}) do actionPriority['requiemdodgestepshield'..gait..dir]='Hit' end
end

local swordDraw, swordSheath = 'requiemsworddraw','requiemswordsheath'
local crouchDraw, crouchDrawArmed, crouchSheath = 'rqcrouchdraw','rqcrouchdrawarmed','rqcrouchsheath'
local function crouchStow(group)
    return group==crouchSheath or group=='rqcrouchsheathright' or group=='rqcrouchsheathleft'
end
local hipBase={}
for _,base in ipairs({swordDraw,swordSheath,crouchDrawArmed,crouchSheath,'rqcrouchsheathleft','rqcrouchsheathright'}) do
    for _,kind in ipairs({'axe','mace'}) do hipBase[base..kind]=base end
end
local function transferBase(group)
    local base=group and group:gsub('shield$','')
    return hipBase[base] or base
end
local function swordTransfer(group)
    group=transferBase(group)
    return group==swordDraw or group==swordSheath or crouchStow(group) or group==crouchDraw or group==crouchDrawArmed
end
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
local function carriedWeaponType()
    local weapon = Actor.getEquipment(self,slots.CarriedRight)
    return weapon and types.Weapon.objectIsInstance(weapon) and types.Weapon.record(weapon).type
end

local function oneHanded(kind)
    local profile = kind and melee.forWeaponType(kind)
    return profile and profile.skill=='onehanded'
end

local cachedBluntId, cachedBluntKind
local function hipKind()
    local item=Actor.getEquipment(self,slots.CarriedRight)
    if not item or not types.Weapon.objectIsInstance(item) then return end
    local record=types.Weapon.record(item)
    if record.type==types.Weapon.TYPE.AxeOneHand then return 'axe' end
    if record.type~=types.Weapon.TYPE.BluntOneHand then return end
    if item.recordId~=cachedBluntId then
        local stats=require('scripts.Requiem.equipment_stats').getWeaponStats(item)
        local profile=stats and stats.handlingProfile
        local mace=profile=='mace1H' or not profile and (record.model or ''):lower():find('mace',1,true)
        cachedBluntId,cachedBluntKind=item.recordId,mace and 'mace' or nil
    end
    return cachedBluntKind
end

M.hipWeaponEquipped=hipKind

local function movingDraw()
    local c=self.controls
    local f,s=c.movement or 0,c.sideMovement or 0
    return f*f+s*s>config.movementInputThreshold^2
end

local function isShield(item)
    return item and types.Armor.objectIsInstance(item) and types.Armor.record(item).type==types.Armor.TYPE.Shield
end

local shieldEvent, shieldRate
local nativeSwing = false
local function canDraw()
    local left=Actor.getEquipment(self,slots.CarriedLeft)
    local c=self.controls
    return c and not c.jump and camera.getMode()~=camera.MODE.FirstPerson
        and (not left or isShield(left) and anim.hasBone(self,'Bip01 AttachShield')) and Actor.isOnGround(self)
        and not Actor.isSwimming(self) and oneHanded(carriedWeaponType())
end

local function nativeTransfer(stamp)
    if nativeSwing or not stamp then return end
    if not canDraw() then shieldEvent=nil; return end
    for _,event in ipairs({'equip','unequip'}) do
        local first=anim.getTextKeyTime(self,'weapononehand: '..event..' start')
        local last=anim.getTextKeyTime(self,'weapononehand: '..event..' stop')
        if first and last and first>=0 and last>first and stamp>=first-.001 and stamp<=last+.001 then
            if not Actor.getEquipment(self,slots.CarriedLeft) or event==shieldEvent then return event end
        end
    end
end

function M.crouchTransferActive()
    local torso=anim.getActiveGroup(self,bones.Torso)
    local base=transferBase(torso)
    return base==crouchDraw or base==crouchDrawArmed or crouchStow(base)
        or torso=='weapononehand' and nativeTransfer(anim.getCurrentTime(self,torso))~=nil
end

local function weaponTransferGroup(drawing,gait)
    if not self.controls.sneak then return drawing and swordDraw or swordSheath end
    if not drawing then
        if gait and (gait:match('rightforward$') or gait:match('leftback$')) then return 'rqcrouchsheathright' end
        if gait and (gait:match('leftforward$') or gait:match('rightback$')) then return 'rqcrouchsheathleft' end
        return crouchSheath
    end
    local kind=carriedWeaponType()
    if kind==types.Weapon.TYPE.LongBladeOneHand or kind==types.Weapon.TYPE.ShortBladeOneHand then return crouchDraw end
    return crouchDrawArmed
end

local function transferGroup(drawing,gait)
    local group=weaponTransferGroup(drawing,gait)
    local hip=hipKind()
    if hip then group=group..hip end
    if isShield(Actor.getEquipment(self,slots.CarriedLeft)) then return group..'shield' end
    return group
end

function M.onWeaponEquip(group,options,owner)
    if options.skip then return end
    if group=='handtohand' then
        if (options.startKey or options.startkey)=='equip start'
            and (options.stopKey or options.stopkey)=='equip stop'
            and camera.getMode()~=camera.MODE.FirstPerson
            and not Actor.getEquipment(self,slots.CarriedRight)
            and not Actor.getEquipment(self,slots.CarriedLeft) then
            -- The HH idle or gait already supplies the ready pose. Keep the
            -- native equip clock for attack readiness without posing any bones.
            options.blendMask, options.blendmask = 0, 0
        end
        return
    end
    if group~='weapononehand' then return end
    -- Attacks and equipment transfers share one native group. Its play
    -- request already identifies a swing before input is polled each frame.
    local first=options.startKey or options.startkey or ''
    local direction=first:match('^(%a+) ')
    nativeSwing=direction=='chop' or direction=='slash' or direction=='thrust'
    local drawing=options.startKey=='equip start' and options.stopKey=='equip stop'
    local sheathing=options.startKey=='unequip start' and options.stopKey=='unequip stop'
    shieldEvent=nil
    local bound = I.RequiemBoundWeapons
    if sheathing and bound and bound.isBoundWeapon(Actor.getEquipment(self,slots.CarriedRight)) then return end
    if (drawing or sheathing) and canDraw() and anim.hasGroup(self,transferGroup(drawing)) then
        local speed=config.oneHandedDrawSpeed
        if isShield(Actor.getEquipment(self,slots.CarriedLeft)) then
            shieldEvent=drawing and 'equip' or 'unequip'
            speed=drawing and config.oneHandedDrawSpeed or config.shieldDrawSpeed
            shieldRate=speed
            if owner then owner.stopShieldArm() end
            local guard=I.RequiemGuard
            if guard and guard.interruptForShieldTransfer then guard.interruptForShieldTransfer() end
        end
        options.speed=(options.speed or 1)*speed
    end
end

function M.weaponTransferActive(owner,shieldOnly)
    if not anim.hasAnimation(self) or camera.getMode()==camera.MODE.FirstPerson then return false end
    if owner and owner.ownsTransfer(shieldOnly) then return true end
    if nativeSwing then return false end
    -- The native equipment clock starts before updateAction installs the arm clip.
    return anim.isPlaying(self,'weapononehand')
        and (not shieldOnly or shieldEvent~=nil and isShield(Actor.getEquipment(self,slots.CarriedLeft)))
        and nativeTransfer(anim.getCurrentTime(self,'weapononehand'))~=nil
end

-- The KF preserves the native hilt event but packs the rest of the blade
-- travel into a shorter interval. Convert native time into plain-sword time
-- for both the playback rate and the moving scabbard.
local function shieldTiming(group,start,length,elapsed,drawing)
    local function drawFraction(time)
        local fraction=(time-start)/length
        return drawing and fraction or 1-fraction
    end
    local phase=drawFraction(start+elapsed)
    local grip=drawFraction(anim.getTextKeyTime(self,group..': grip phase'))
    local finish=drawFraction(anim.getTextKeyTime(self,group..': blade end'))
    if phase>=finish then return 1,config.shieldDrawSpeed end
    if phase<=grip then return phase,config.oneHandedDrawSpeed end
    local packed=(finish-grip)/(1-grip)
    return grip+(phase-grip)/packed,config.oneHandedDrawSpeed*packed
end

function M.jumpCarry()
    if not Actor.getEquipment(self,slots.CarriedRight) and not Actor.getEquipment(self,slots.CarriedLeft) then return 'hh' end
    local kind = carriedWeaponType()
    if kind == types.Weapon.TYPE.MarksmanBow then return 'bow' end
    if not oneHanded(kind) then return end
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

for _,mode in ipairs({'walk','run'}) do
    for _,direction in ipairs({'forward','back','left','right'}) do
        gaits[mode..direction..'hh']=mode..direction
    end
end
gaits.requiemjogbackhh='jogback'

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
    local gaitPosture, postureRate
    local shieldArm, shieldArmRate
    local drawBelt, nativeBeltGait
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
                and not anim.isPlaying(self,source) and anim.hasGroup(self,source)
                and oneHanded(carriedWeaponType())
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

    local function stopGaitPosture()
        stopShieldArm()
        if gaitPosture and anim.hasAnimation(self) then anim.cancel(self,gaitPosture) end
        gaitPosture, postureRate = nil, nil
    end

    local function stopAll()
        touchdownFoot=nil
        stopGaitPosture()
        stop()
    end

    local function stopDrawBelt()
        if drawBelt and anim.hasAnimation(self) then anim.cancel(self,drawBelt) end
        drawBelt,nativeBeltGait=nil,nil
    end

    local function followDrawBelt(percent,crouchGait,shield)
        local gait=crouchGait or body
        local native
        if not gait and shield then
            -- Native equip can leave the ordinary stride in charge of the legs
            -- before the armed carry owner adopts it (and after stance drops).
            native=anim.getActiveGroup(self,bones.LowerBody)
            if drawBelt and native==drawBelt then native=nativeBeltGait end
            local suffix=native and (gaits[native] or gaits[native..'1h'])
            if suffix and (suffix:match('^walk') or suffix:match('^run') or suffix=='jogback') then
                gait='requiemgroundshield'..suffix
            end
        end
        if not gait or gait:match('^requiemgroundshieldturn') then stopDrawBelt(); return end
        local lateralShield=gait:match('^requiemgroundshield%a*left$') or gait:match('^requiemgroundshield%a*right$')
        local belt=(crouchGait and 'rqcrouchbelt' or lateralShield and 'rqshieldbelt' or 'rqdrawbelt')..percent
        local clock=native or gait
        local stamp=anim.getCurrentTime(self,clock)
        local speed=anim.getSpeed(self,clock)
        if native and stamp and stamp>=0 and anim.hasGroup(self,gait) then
            local loop=anim.getTextKeyTime(self,native..': loop start')
            local looping=stamp>=loop
            local firstKey=looping and ': loop start' or ': start'
            local lastKey=looping and ': loop stop' or ': loop start'
            local first=anim.getTextKeyTime(self,native..firstKey)
            local length=anim.getTextKeyTime(self,native..lastKey)-first
            local target=anim.getTextKeyTime(self,gait..firstKey)
            local span=anim.getTextKeyTime(self,gait..lastKey)-target
            if length<=0 or target<0 or span<=0 then stopDrawBelt(); return end
            stamp=target+(stamp-first)*span/length
            speed=speed*span/length
        elseif native then stopDrawBelt(); return end
        if crouchGait and stamp then
            local base=gait:gsub('armedshield$',''):gsub('sword$',''):gsub('armed$','')
            local target=base=='requiemcrouchforwarddress' and 'rqcrouchbeltdress' or base
            stamp=stamp-anim.getTextKeyTime(self,gait..': start')+anim.getTextKeyTime(self,target..': start')
        end
        if not stamp or stamp<0 or not anim.hasGroup(self,belt) then stopDrawBelt(); return end
        -- The leg controllers repeat the ground carry bank inside each belt
        -- group. Seek to the actual gait time, including turns and loop seams.
        local start=anim.getTextKeyTime(self,belt..': start')
        local period=anim.getTextKeyTime(self,belt..': stop')-start
        local current=drawBelt==belt and anim.getCurrentTime(self,belt)
        if not current or math.abs(current-start-stamp)>1/60 then
            stopDrawBelt()
            controller.playBlendedAnimation(belt,{priority=movement+1,blendMask=mask.LowerBody,
                startPoint=stamp/period,speed=speed,loops=0,autoDisable=true})
            drawBelt,nativeBeltGait=belt,native
        elseif anim.getSpeed(self,belt)~=speed then
            anim.setSpeed(self,belt,speed)
        end
    end

    local hipMount
    local function playHipMount(group)
        if anim.hasGroup(self,group) then
            controller.playBlendedAnimation(group,{priority=anim.PRIORITY.Weapon+1,blendMask=mask.LowerBody,
                loops=0,autoDisable=true})
        end
    end
    local function updateHipMount()
        if camera.getMode()==camera.MODE.FirstPerson or not anim.hasAnimation(self) then
            if hipMount then hipMount=false end
            return
        end
        local kind=hipKind()
        if kind==hipMount then return end
        -- The engine shares axe/longblade and mace/club attachments. Restore
        -- the previous node on a switch, including a switch while sheathed.
        playHipMount('rqhip'..(kind or 'reset'))
        hipMount=kind
    end

    local restPending, restPlaying
    local function restoreMounts()
        -- A cancelled KF can leave either attachment at its last sampled
        -- transform; the stock idle need not contain a track for that node.
        if restPending and camera.getMode()~=camera.MODE.FirstPerson and anim.hasAnimation(self)
            and anim.hasGroup(self,restPending) then
            restPlaying=restPending
            controller.playBlendedAnimation(restPlaying,{priority=anim.PRIORITY.Weapon+1,
                blendMask=mask.Torso+mask.LeftArm,loops=0,autoDisable=true})
            restPending=false
        end
    end

    local function stopAction(continuingShield)
        if not continuingShield and swordTransfer(actionPosture) and actionPosture:match('shield$') then
            local drawing=actionPosture:find('draw',1,true)~=nil
            local event=drawing and 'equip' or 'unequip'
            local stamp=anim.getCurrentTime(self,'weapononehand')
            local stop=anim.getTextKeyTime(self,'weapononehand: '..event..' stop')
            local clock=anim.getCurrentTime(self,actionPosture)
            local endpoint=anim.getTextKeyTime(self,actionPosture..': stop')
            -- Native equip can disappear halfway through a transfer. Only use
            -- the full-body release pose when one of the clocks reached its end.
            local finished=stamp and stop and stop>=0 and math.abs(stamp-stop)<=.001
                or clock and endpoint and endpoint>=0 and clock>=endpoint-.001
            restPending=finished and actionPosture..'rest' or 'rqshieldmountrest'
        end
        stopDrawBelt()
        if actionPosture and anim.hasAnimation(self) then anim.cancel(self,actionPosture) end
        actionPosture, actionSource, lastActionTime, actionRate, actionMask = nil,nil,nil,nil,nil
        restoreMounts()
    end

    local function reset()
        -- A restored native clock can precede its next play notification.
        nativeSwing=false
        hipMount=nil
        stopAll()
        stopAction()
        -- A current-version save can restore a loop before our transient state.
        if not anim.hasAnimation(self) then return end
        for percent=0,100 do
            for _,prefix in ipairs({'rqdrawbelt','rqcrouchbelt','rqshieldbelt'}) do
                local belt=prefix..percent
                if anim.isPlaying(self,belt) then anim.cancel(self,belt) end
            end
        end
        for group in pairs(actionPriority) do
            local name='requiemshieldalign'..group
            local time=anim.getCurrentTime(self,name)
            if time and time>=0 then anim.cancel(self,name) end
        end
        for _, name in ipairs({'requiemsprintswordcarry','requiemsprintshieldcarry'}) do
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
        end
        for name in pairs(hipBase) do
            for _,suffix in ipairs({'','shield'}) do
                if anim.isPlaying(self,name..suffix) then
                    anim.cancel(self,name..suffix)
                    if suffix=='shield' then restPending='rqshieldmountrest' end
                end
            end
        end
        for _, name in ipairs({swordDraw,swordSheath,crouchSheath,'rqcrouchsheathright','rqcrouchsheathleft',crouchDraw,crouchDrawArmed}) do
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
            if anim.isPlaying(self,name..'shield') then anim.cancel(self,name..'shield'); restPending='rqshieldmountrest' end
        end
        for _,gait in pairs(bowRuns) do
            for _,side in ipairs({'left','right'}) do
                local name='requiembowposture'..gait..side
                if anim.isPlaying(self,name) then anim.cancel(self,name) end
            end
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
                               'requiemgroundturnright','requiemgroundshieldturnleft','requiemgroundshieldturnright','requiemcarryturnleft','requiemcarryturnright'}) do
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

    local function updateGait(threshold, turnToMovement, controls, shield, fists)
        if body and (body:sub(-2)=='hh') ~= (fists==true) then stop() end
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
        if gaitPosture and torso==gaitPosture then torso=lower end
        local right = anim.getActiveGroup(self,bones.RightArm)
        local left = anim.getActiveGroup(self,bones.LeftArm)
        if gaitPosture and right==gaitPosture then right=lower end
        -- Prime the ordinary idle or stride under the draw. When the equip
        -- clock ends the feet and wrist already have their next pose.
        local heldRest=restPlaying and torso==restPlaying and transferBase(restPlaying:gsub('rest$',''))==swordDraw
        if heldRest then torso=lower; if left==restPlaying then left=lower end end
        if swordTransfer(actionPosture) then
            if lower==actionPosture then lower='idle1h' end
            if torso==actionPosture then torso=lower end
            if right==actionPosture then right=lower==body and hand or lower end
            if left==actionPosture then left=lower end
        end
        -- Guard owns both arms through raise, hold and lower. Leave the
        -- current stride (including a planted idle or turn) running underneath.
        local guarding = left == right and (guardArms[right] or fists and right and right:match('^requiemguardunarmed'))
        local swinging = moving and (right=='requiemgroundchopright' or right=='requiemgroundchopleft'
            or right=='requiemshieldchopright' or right=='requiemshieldchopleft'
            or right=='requiemfistpunchright' or right=='requiemfistpunchleft')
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
            -- Keep the outgoing side step until OpenMW selects the next direction.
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
        if not gait or not anim.isPlaying(self,native) or (native:sub(-2)=='hh') ~= (fists==true) then stop(); return end
        local idle = gait == 'idle'
        local turning = isTurn(native)
        if (idle or turning) == moving then stop(); return end
        -- Independent shield transfers own only the left arm. The planted
        -- combat idle and the weapon hand still belong to ground carry.
        local idleShieldOverlay = idle and left and (left:match('^rqshieldonly') or left=='rqshieldhandrest')
        local armsAvailable = (right == native or right == hand or (shield or fists) and right == body)
            and (not (idle or turning) or idleShieldOverlay or left == native or left == body
                or shield and left == gaitPosture or shield and left and left:match('^requiemguardshield'))
        if not swinging and ((torso ~= native and torso ~= body) or not (guarding or armsAvailable)) then stop(); return end

        local lateral = not turning and (gait:match('left$') or gait:match('right$'))
        if shield then
            local outgoing = body and native==source and strafing()
            if not (idle or turning or lateral or shieldLongitudinal or outgoing) then stop(); return end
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
        -- Cardinal HH groups already contain the complete sword gait, including
        -- the crossover. Only a diagonal or alternate strafe needs visual layers.
        if fists and gait==gaits[native] then stop(); return end
        local wanted = (shield and 'requiemgroundshield' or 'requiemground')..gait..(fists and 'hh' or '')
        local speed = anim.getSpeed(self,native)
        if shield and idle and body==wanted and anim.isPlaying(self,body) then return end
        if body == wanted and source == native and anim.isPlaying(self,body)
            and (shield or hand and anim.isPlaying(self,hand)) then
            if rate ~= speed then
                anim.setSpeed(self,body,speed)
                if hand then anim.setSpeed(self,hand,speed) end
                rate=speed
            end
            return
        end
        local grip = 'requiemcarry'..gait..(fists and 'hh' or '')
        local previous, previousTime, previousSource = body, lastStrideTime, source
        local fromSide = compactPeriod ~= nil
        if not anim.hasGroup(self,wanted) or not shield and not anim.hasGroup(self,grip) then stop(); return end
        stop(true)
        local matched = (lateral or fromSide) and matchStride(previous,previousTime,wanted)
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
        local startKey = (idle or not phase and not turning) and 'start' or 'loop start'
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
        if lateral and not fists then
            local period = last-anim.getTextKeyTime(self,native..': loop start')
            local distance
            if shield then
                period = anim.getTextKeyTime(self,wanted..': loop stop') - anim.getTextKeyTime(self,wanted..': loop start')
                distance = config.shieldStrafeDistance[gait]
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
        if shield then
            -- The straight body is on the one-handed carrier clock, including
            -- its entrance and audible plants. Guard still owns its arm.
            if play(wanted,legsPriority,mask.LowerBody) then body,source,rate=wanted,native,speed end
            return
        end
        body, hand, source, rate = wanted, grip, native, speed
        if not play(body,idle and idleBodyPriority or bodyPriority,bodyMask)
            or not play(hand,idle and idleHandPriority or handPriority,mask.RightArm) then stop() end
    end

    -- Both torso layers follow the active leg clock. The shield can also
    -- carry a separate timed Guard layer on the left arm.
    local function updateGaitPosture(bowSide, bowGait)
        local lower = anim.getActiveGroup(self,bones.LowerBody)
        local torso = anim.getActiveGroup(self,bones.Torso)
        -- Prime the receiving shield stance underneath the transfer. Otherwise
        -- the bare lower-body bank can expose its old wrist pose for one tick.
        if body and torso and torso:find('shield',1,true) and transferBase(torso:gsub('rest$',''))==swordDraw then
            if lower==torso or lower==drawBelt then lower=body end
            torso=lower
        end
        if not lower or not torso or (torso~=lower and torso~=gaitPosture
            and not (lower==body and torso==source)) then stopGaitPosture(); return end
        local suffix = bowGait or lower:match('^requiemgroundshield(%a+)$') or (gaits[lower] and lower)
        if not suffix then stopGaitPosture(); return end
        local group = bowSide and ('requiembowposture'..suffix..bowSide) or ('requiemshieldfront'..suffix)
        local speed = anim.getSpeed(self,lower)
        local left = anim.getActiveGroup(self,bones.LeftArm)
        if bowSide and (left~=lower or anim.getActiveGroup(self,bones.RightArm)~=lower) then
            stopGaitPosture(); return
        end
        local stage = left and left:match('^requiemguardshield') and I.RequiemGuard
            and I.RequiemGuard.getGroundShieldPose and I.RequiemGuard.getGroundShieldPose()
        local arm = stage and ('requiemguardshieldpose'..suffix..stage) or nil
        local newPosture = gaitPosture~=group or not anim.isPlaying(self,group)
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
            if gaitPosture then anim.cancel(self,gaitPosture) end
            gaitPosture, postureRate = nil,nil
            local lanes=bowSide and mask.Torso or mask.Torso+mask.LeftArm+mask.RightArm
            if play(group,movement+1,lanes) then gaitPosture,postureRate=group,speed end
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
    local function updateAction(crouchGait)
        restoreMounts()
        local bound = I.RequiemBoundWeapons
        if bound and bound.isDismissing and bound.isDismissing() then stopAction(); return end
        if not anim.hasAnimation(self) then stopAction(); return end
        local view=camera.getMode()==camera.MODE.FirstPerson
        local lane=view and bones.LeftArm or bones.Torso
        local src=anim.getActiveGroup(self,lane)
        if restPlaying and src==restPlaying and nativeTransfer(anim.getCurrentTime(self,'weapononehand')) then
            src='weapononehand'
        end
        if view and I.RequiemGuard and I.RequiemGuard.getState and I.RequiemGuard.getState()~='IDLE' then
            stopAction()
            return
        end
        if actionPosture and src==actionPosture then
            local right=anim.getActiveGroup(self,bones.RightArm)
            if swordTransfer(actionPosture) then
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
        local stamp=src and anim.getCurrentTime(self,src)
        local transfer=src=='weapononehand' and nativeTransfer(stamp)
        if not priority or Actor.getStance(self)~=Actor.STANCE.Weapon and transfer~='unequip'
            or Actor.isSwimming(self) or not oneHanded(carriedWeaponType()) then stopAction(); return end
        local left=Actor.getEquipment(self,slots.CarriedLeft)
        local shield=isShield(left)
        local sprint=not view and sprintSources[src] and anim.getActiveGroup(self,bones.LowerBody)==src
        if not shield and not transfer and (not sprint or left) then stopAction(); return end

        local group=(view and 'requiemshieldgrip' or 'requiemshieldalign')..src
        local priorities={[lane]=priority+1}
        local blendMask=view and mask.LeftArm or mask.Torso
        local firstKey=src=='weapononehand' and 'equip start' or 'start'
        local startKey,stopKey='start','stop'
        if transfer then
            local walking=movingDraw()
            group=transferGroup(transfer=='equip',crouchGait)
            firstKey=transfer..' start'
            priorities=priority+1
            blendMask=(self.controls.sneak and crouchGait or not self.controls.sneak and walking)
                and mask.Torso+mask.RightArm+mask.LeftArm or mask.All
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
        local start=anim.getTextKeyTime(self,group..': '..startKey)
        local length=anim.getTextKeyTime(self,group..': '..stopKey)-start
        local sourceLength=transfer and anim.getTextKeyTime(self,src..': '..transfer..' stop')-first or length
        if not stamp or first<0 or length<=0 or sourceLength<=0 or stamp<first-.001
            or stamp>first+sourceLength+.001 then stopAction(); return end
        local elapsed=length*math.max(0,math.min(1,(stamp-first)/sourceLength))
        local nativeSpeed=anim.getSpeed(self,src)
        local drawing=transfer=='equip'
        local beltPhase=drawing and elapsed/length or 1-elapsed/length
        if transfer and shield then
            local rate
            beltPhase,rate=shieldTiming(group,start,length,elapsed,drawing)
            if rate~=shieldRate and nativeSpeed>0 then
                nativeSpeed=nativeSpeed*rate/shieldRate
                anim.setSpeed(self,src,nativeSpeed)
                shieldRate=rate
            end
        end
        local speed=nativeSpeed*length/sourceLength
        if not sprint and actionSource==src and stamp==lastActionTime then speed=0 end
        local clock=actionPosture==group and anim.getCurrentTime(self,group)
        if not clock or actionMask~=blendMask or math.abs(clock-start-elapsed)>1/60 then
            stopAction(transfer and shield)
            if transfer and shield and restPlaying and anim.isPlaying(self,restPlaying) then anim.cancel(self,restPlaying) end
            controller.playBlendedAnimation(group,{priority=priorities,blendMask=blendMask,
                startKey=startKey,stopKey=stopKey,startPoint=elapsed/length,speed=speed,
                loops=sprint and 2147483647 or 0,forceLoop=sprint or nil,autoDisable=false})
            actionPosture,actionSource,actionMask=group,src,blendMask
        elseif speed~=actionRate then
            anim.setSpeed(self,group,speed)
        end
        if transfer and blendMask~=mask.All and not hipBase[(group:gsub('shield$',''))] then
            followDrawBelt(math.floor(100*beltPhase+.5),self.controls.sneak and crouchGait,shield)
        else
            stopDrawBelt()
        end
        lastActionTime,actionRate=stamp,speed
    end

    local function update(threshold, turnToMovement, landingFoot)
        local controls = self.controls
        if not controls or controls.sneak or controls.jump or camera.getMode() == camera.MODE.FirstPerson
            or not Actor.isOnGround(self) or Actor.isSwimming(self) or not Actor.canMove(self)
            or not anim.hasAnimation(self) or (Actor.getStance(self) ~= Actor.STANCE.Weapon
                and transferBase(actionPosture)~=swordSheath) then stopAll(); return end

        local kind=carriedWeaponType()
        if kind==types.Weapon.TYPE.MarksmanBow then
            local f,s=controls.movement or 0,controls.sideMovement or 0
            stop()
            local gait=bowRuns[anim.getActiveGroup(self,bones.LowerBody)]
            if turnToMovement and gait and math.abs(f)>threshold and math.abs(s)>threshold
                and math.abs(s)>=.40*math.abs(f) and ((f>0)==(gait=='runforward')) then
                updateGaitPosture(s<0 and 'left' or 'right',gait)
            else stopGaitPosture() end
            return
        end
        local fists=not kind and M.jumpCarry()=='hh'
        if not fists and not oneHanded(kind) then stopAll(); return end

        local offHand = Actor.getEquipment(self,slots.CarriedLeft)
        local shield = not not offHand
        if shield and not isShield(offHand) then stopAll(); return end
        if landingFoot then touchdownFoot=landingFoot end
        if not shield then stopGaitPosture() end
        updateGait(threshold,turnToMovement,controls,shield,fists)
        if shield then updateGaitPosture() end
    end

    return {
        updateHipMount=updateHipMount, update=update, updateAction=updateAction, stop=stopAll, reset=reset,
        stopShieldArm=stopShieldArm,
        ownsTransfer=function(shieldOnly)
            return (swordTransfer(actionPosture) and (not shieldOnly or actionPosture:match('shield$')~=nil))
                or restPlaying~=nil and anim.isPlaying(self,restPlaying)
        end,
        ownsGroup=function(group)
            return group ~= nil and (group == body or group == hand or group == gaitPosture
                or group == actionPosture and sprintSources[actionSource]
                or group == actionPosture and group:match('^requiemshieldgrip')
                and (gaits[actionSource]~=nil or actionSource=='jump1h' or actionSource:match('^sneak')~=nil))
        end,
        isMoving=function()
            if swordTransfer(actionPosture) then return true end
            if not source and anim.hasAnimation(self) and anim.getActiveGroup(self,bones.Torso)=='weapononehand' then
                return true
            end
            if source=='idle1h' then return isTurn(anim.getActiveGroup(self,bones.LowerBody)) end
            return source~=nil
        end,
    }
end
return M
