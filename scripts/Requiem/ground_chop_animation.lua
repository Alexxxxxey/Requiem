-- A silent upper-body layer follows the original one-handed Chop through its three phases.
local anim = require('openmw.animation')
local cam = require('openmw.camera')
local self = require('openmw.self')
local types = require('openmw.types')
local controller = require('openmw.interfaces').AnimationController
local Actor = types.Actor
local B, mask = anim.BONE_GROUP, anim.BLEND_MASK
local upper = mask.Torso + mask.LeftArm + mask.RightArm
local priority = {[B.Torso]=anim.PRIORITY.Weapon,[B.LeftArm]=anim.PRIORITY.Weapon,[B.RightArm]=anim.PRIORITY.Weapon}

local M = {}
function M.new()
    local nextSide, clip, weapon, committed, following = 'right'
    local function stop()
        if clip and anim.hasAnimation(self) then anim.cancel(self,clip) end
        clip,weapon,committed,following=nil,nil,false,false
    end
    local function eligible()
        return cam.getMode()~=cam.MODE.FirstPerson and Actor.isOnGround(self) and not Actor.isSwimming(self)
            and Actor.getStance(self)==Actor.STANCE.Weapon and not Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft)
    end
    local function apply(group,o)
        if group~='weapononehand' then return end
        local first,last=o.startKey or o.startkey,o.stopKey or o.stopkey
        if not first or not last or not eligible() then stop();return end
        local windup=first=='chop start' and last=='chop max attack'
        local release=first=='chop max attack' and last=='chop hit'
        local follow=first:match('^chop .*follow start$') and last:match('follow stop$')
        if not (windup or release or follow) then stop();return end
        local item=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)
        if windup then
            stop()
            local name='requiemgroundchop'..nextSide
            if not item or not anim.hasGroup(self,name) then return end
            clip,weapon=name,item
        elseif not clip or item~=weapon then stop();return end
        local a=anim.getTextKeyTime(self,group..': '..first)
        local b=anim.getTextKeyTime(self,group..': '..last)
        local fraction=o.startPoint or o.startpoint or 0
        if not a or not b or a<0 or b<=a or fraction>=1 or (o.speed or 1)<=0 then stop();return end
        local duration=(b-a)*(1-fraction)/(o.speed or 1)
        local beginKey=windup and 'start' or release and 'ready' or 'reach'
        local endKey=windup and 'ready' or release and 'reach' or 'stop'
        anim.cancel(self,clip)
        controller.playBlendedAnimation(clip,{
            startKey=beginKey,stopKey=endKey,priority=priority,blendMask=upper,
            speed=1/duration,autoDisable=true,
        })
        if not anim.isPlaying(self,clip) then stop();return end
        following=endKey=='stop'
        if release and not committed then
            nextSide=nextSide=='right' and 'left' or 'right'
            committed=true
        end
        -- Only suppress the native tracks replaced above. Its text keys, sound,
        -- contact and animation speed are still delivered by the engine.
        local nativeMask=o.blendMask or o.blendmask or mask.All
        o.blendMask=math.floor(nativeMask/mask.LowerBody)%2*mask.LowerBody
        o.blendmask=o.blendMask
    end
    local function update()
        if clip and (not eligible() or Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)~=weapon
            or following and not anim.isPlaying(self,clip)) then stop() end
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
