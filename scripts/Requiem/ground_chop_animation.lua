-- The native Chop owns combat keys. Its silent upper-body layer can continue
-- directly from the previous cut or rejoin it while the hand settles to idle.
local anim = require('openmw.animation')
local cam = require('openmw.camera')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local controller = require('openmw.interfaces').AnimationController
local B, mask = anim.BONE_GROUP, anim.BLEND_MASK
local upper = mask.Torso + mask.LeftArm + mask.RightArm
local priority = {[B.Torso]=anim.PRIORITY.Weapon,[B.LeftArm]=anim.PRIORITY.Weapon,[B.RightArm]=anim.PRIORITY.Weapon}

local function keyTime(group, key)
    return anim.getTextKeyTime(self,group..': '..key)
end

local function fraction(value, first, last)
    return math.max(0,math.min(1,(value-first)/(last-first)))
end

local function eligible()
    return cam.getMode()~=cam.MODE.FirstPerson and Actor.isOnGround(self) and not Actor.isSwimming(self)
        and Actor.getStance(self)==Actor.STANCE.Weapon and not Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft)
end

local function keepNativeLegs(o)
    local nativeMask=o.blendMask or o.blendmask or mask.All
    o.blendMask=math.floor(nativeMask/mask.LowerBody)%2*mask.LowerBody
    o.blendmask=o.blendMask
end

local M = {}
function M.new()
    local nextSide = 'right'
    local clip, weapon, phase, windupStart, followSpeed, waitingForInput
    local function stop()
        if clip and anim.hasAnimation(self) then anim.cancel(self,clip) end
        clip,weapon,phase,windupStart,followSpeed,waitingForInput=nil,nil,nil,nil,nil,false
    end

    local function entry(item)
        if phase~='follow' or weapon~=item or not anim.isPlaying(self,clip) then return 'carry',0 end
        local t=anim.getCurrentTime(self,clip)
        local reach,poised,relax,carry=keyTime(clip,'reach'),keyTime(clip,'poised'),keyTime(clip,'relax'),keyTime(clip,'carry')
        if t<reach or t>=carry then return 'carry',0 end
        -- Half of the next windup duplicates this follow, down to each joint.
        if t<=relax then return 'start',.5*fraction(t,reach,poised) end
        -- The first half of an idle entry reverses the outgoing idle return.
        return 'carry',.5*(1-fraction(t,relax,carry))
    end

    local function apply(group,o)
        if group~='weapononehand' then return end
        local first,last=o.startKey or o.startkey,o.stopKey or o.stopkey
        if not first or not last or not eligible() then stop();return end
        local windup=first=='chop start' and last=='chop max attack'
        local release=first=='chop max attack' and last=='chop hit'
        local follow=first:match('^chop .*follow start$') and last:match('follow stop$')
        if not (windup or release or follow) then stop();return end
        local a,b=keyTime(group,first),keyTime(group,last)
        local offset=o.startPoint or o.startpoint or 0
        if not a or not b or a<0 or b<=a or offset>=1 or (o.speed or 1)<=0 then stop();return end
        local duration=(b-a)*(1-offset)/(o.speed or 1)
        local item=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)
        local from,to,point,speed
        if windup then
            from,point=entry(item)
            stop()
            local name='requiemgroundchop'..nextSide
            if not item or not anim.hasGroup(self,name) then return end
            clip,weapon,windupStart=name,item,from
            to=from=='carry' and 'raised' or 'ready'
        elseif not clip or item~=weapon then stop();return
        elseif release and phase=='release' or follow and phase=='follow' then
            keepNativeLegs(o)
            return
        elseif release then
            from=windupStart
            to=from=='carry' and 'stop' or 'reach'
            local loaded=keyTime(clip,from=='carry' and 'raised' or 'ready')
            local now=anim.getCurrentTime(self,clip)
            if not now or now<keyTime(clip,from) then now=loaded end
            -- A tap can release before the windup reaches its last pose.
            -- Traverse the remaining arc on the very same track through impact.
            point=fraction(math.min(now,loaded),keyTime(clip,from),keyTime(clip,to))
        else
            from,to,point='reach','carry',0
            -- Reach the other side over the normal recovery clock, then
            -- hold and relax visually while native input is already available.
            speed=(keyTime(clip,'poised')-keyTime(clip,'reach'))/duration
        end
        speed=speed or (keyTime(clip,to)-keyTime(clip,from))*(1-point)/duration
        anim.cancel(self,clip)
        controller.playBlendedAnimation(clip,{startKey=from,stopKey=to,startPoint=point,
            priority=priority,blendMask=upper,speed=speed,autoDisable=follow and true or false,loops=0})
        if not anim.isPlaying(self,clip) then stop();return end
        if release and phase=='windup' then nextSide=nextSide=='right' and 'left' or 'right' end
        phase=windup and 'windup' or release and 'release' or 'follow'
        if follow then followSpeed=speed end
        keepNativeLegs(o)
    end

    local function update(powerLockRemaining)
        if clip and (not eligible() or Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)~=weapon
            or phase=='follow' and not anim.isPlaying(self,clip)) then stop();return end
        if phase~='follow' then return end
        -- The stock Power follow can finish before the next input is allowed.
        -- Spend that time at the side pose, then allow the ordinary idle exit.
        if (powerLockRemaining or 0)>0 then
            local at=anim.getCurrentTime(self,clip)
            if not waitingForInput and at>=keyTime(clip,'poised') and at<=keyTime(clip,'relax') then
                anim.setSpeed(self,clip,0)
                waitingForInput=true
            end
        elseif waitingForInput then
            anim.setSpeed(self,clip,followSpeed)
            waitingForInput=false
        end
    end
    local function load(side)
        stop()
        if anim.hasAnimation(self) then
            for _,name in ipairs({'requiemgroundchopright','requiemgroundchopleft'}) do
                if anim.hasGroup(self,name) then anim.cancel(self,name) end
            end
        end
        nextSide=side=='left' and 'left' or 'right'
    end
    return {apply=apply,update=update,stop=stop,save=function() return nextSide end,load=load}
end
return M
