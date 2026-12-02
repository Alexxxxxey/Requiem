---@omw-context player npc creature
-- One equipment policy for animation and projectile emission.
local M={}
function M.resolve(self,mode,profile)
    local types=require('openmw.types')
    if mode=='preparedEmpowered' or mode=='channelEmpowered' then return 'both',false end
    if profile and profile.animationHand=='both' then return 'both',false end
    -- Bound bows materialize in the left hand, including a drawn bow's own binding.
    if profile and profile.animationHand=='left' then return 'left',false end
    local requested=profile and profile.animationHand=='right' and 'right' or nil
    local actor=types.Actor
    if not actor or not actor.getEquipment or not actor.getStance then return requested or 'left',false end
    local stance=actor.getStance(self)
    if stance==actor.STANCE.Spell then return requested or 'left',false end
    local slots=actor.EQUIPMENT_SLOT
    local right=slots.CarriedRight and actor.getEquipment(self,slots.CarriedRight)
    local left=slots.CarriedLeft and actor.getEquipment(self,slots.CarriedLeft)
    local weapon=right and types.Weapon and types.Weapon.objectIsInstance and types.Weapon.objectIsInstance(right)
    local kind=weapon and types.Weapon.record(right).type
    local kinds=types.Weapon and types.Weapon.TYPE or {}
    if stance==actor.STANCE.Weapon and kind~=nil and kind==kinds.MarksmanBow then return 'right',false end
    if requested=='right' then return 'right',weapon==true and stance==actor.STANCE.Weapon end
    if stance==actor.STANCE.Weapon and kind~=nil then
        if kind==kinds.LongBladeTwoHand or kind==kinds.BluntTwoClose or kind==kinds.BluntTwoWide
            or kind==kinds.SpearTwoWide or kind==kinds.AxeTwoHand
            or kind==kinds.MarksmanCrossbow then return 'left',false end
    end
    if left then return 'right',weapon==true and stance==actor.STANCE.Weapon end
    return 'left',false
end
function M.free(self)
    local actor=require('openmw.types').Actor
    local slots=actor and actor.EQUIPMENT_SLOT
    if not slots or not actor.getEquipment then return false end
    return actor.getEquipment(self,slots.CarriedLeft)==nil
        and actor.getEquipment(self,slots.CarriedRight)==nil
end
function M.variant(self,hands,grip)
    if hands~='left' then return hands..(grip and 'weapon' or '') end
    local types=require('openmw.types');local actor=types.Actor
    if not actor or not actor.getStance or not actor.getEquipment or actor.getStance(self)~=actor.STANCE.Weapon then return hands end
    local right=actor.getEquipment(self,actor.EQUIPMENT_SLOT.CarriedRight)
    if not right or not types.Weapon or not types.Weapon.objectIsInstance or not types.Weapon.objectIsInstance(right) then return hands end
    local kind=types.Weapon.record(right).type;local kinds=types.Weapon.TYPE or {}
    if kind~=nil then
        if kind==kinds.LongBladeTwoHand or kind==kinds.BluntTwoClose or kind==kinds.AxeTwoHand then return 'left2c' end
        if kind==kinds.BluntTwoWide or kind==kinds.SpearTwoWide then return 'left2w' end
        if kind==kinds.MarksmanCrossbow then return 'leftcrossbow' end
    end
    -- Single-handed and thrown weapons use the one-hand gesture.
    return 'left1h'
end
return M
