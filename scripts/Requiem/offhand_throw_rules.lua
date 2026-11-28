-- Equipment/stance admission shared by the local preview and GLOBAL launch.
local types=require('openmw.types')
local duels=require('scripts.Requiem.quest_duel_rules')
local SLOT=types.Actor.EQUIPMENT_SLOT
local TYPE=types.Weapon.TYPE
local RIGHT_WEAPONS={
    [TYPE.ShortBladeOneHand]=true,[TYPE.LongBladeOneHand]=true,
    [TYPE.LongBladeTwoHand]=true,[TYPE.BluntOneHand]=true,
    [TYPE.BluntTwoClose]=true,[TYPE.BluntTwoWide]=true,
    [TYPE.SpearTwoWide]=true,[TYPE.AxeOneHand]=true,[TYPE.AxeTwoHand]=true,
    [TYPE.MarksmanThrown]=true,
}
local M={}
function M.canThrow(actor)
    if not duels.permission(actor,'throw') then return false end
    local stance=types.Actor.getStance(actor)
    if stance~=types.Actor.STANCE.Nothing and stance~=types.Actor.STANCE.Weapon then return false end
    -- A two-handed melee grip is released by the arm animation; an actual
    -- left-slot item (shield/torch) still occupies the throwing hand.
    if types.Actor.getEquipment(actor,SLOT.CarriedLeft) then return false end
    local right=types.Actor.getEquipment(actor,SLOT.CarriedRight)
    return not right or (types.Weapon.objectIsInstance(right)
        and RIGHT_WEAPONS[types.Weapon.record(right).type]==true)
end
return M
