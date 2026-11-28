-- Optional Arrow Stick bridge. The existing throw owner supplies one real
-- scenery collision; Arrow Stick owns placement, material/water and lifecycle.
local core=require('openmw.core')
local types=require('openmw.types')
local storage=require('openmw.storage')
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local flight=require('scripts.Requiem.offhand_throw_flight')
local settings=storage.globalSection('SettingsArrowStick')
local M={}
local function valid(object)
    local ok,result=pcall(function()return object and object:isValid()end)
    return ok and result==true
end
local function finite(number)
    return type(number)=='number' and number==number and math.abs(number)~=math.huge
end
local function point(value)
    local ok,result=pcall(function()return value and finite(value.x) and finite(value.y) and finite(value.z)end)
    return ok and result==true
end
function M.surface(shot,collision)
    if not cfg.enabled or type(shot)~='table' or type(collision)~='table'
        or shot.arrowStickAttempted then return false end
    shot.arrowStickAttempted=true
    if not core.contentFiles or not core.contentFiles.has('ArrowStick.omwscripts')
        or not valid(shot.actor) or not types.Player.objectIsInstance(shot.actor) or not shot.actor.cell
        or not point(shot.origin) or not point(shot.direction) or not point(collision.hitPos)
        or (collision.hitObject and (not valid(collision.hitObject)
            or types.Actor.objectIsInstance(collision.hitObject))) then return false end
    local ok,record=pcall(types.Weapon.record,shot.recordId)
    if not ok or not record or record.type~=types.Weapon.TYPE.MarksmanThrown then return false end
    local chance,stickEnchanted=settings:get('stickChance'),settings:get('stickEnchanted')
    -- No guessed defaults when an optional mod's settings are not initialized.
    if not finite(chance) or type(stickEnchanted)~='boolean' then return false end
    if not stickEnchanted and record.enchant and record.enchant~='' then return false end
    if chance<0 then chance=core.getGMST('fProjectileThrownStoreChance') end
    if not finite(chance) or math.random()>chance/100 then return false end
    local length=shot.direction:length()
    if not finite(length) or length<=0 then return false end
    local direction=shot.direction/length
    local rotation=flight.rotation(direction,record.model,cfg.flightModelYawDegrees)
    if not rotation then
        rotation=util.transform.rotateZ(math.atan2(direction.x,direction.y))
            *util.transform.rotateX(-math.asin(math.max(-1,math.min(1,direction.z))))
    end
    local position=collision.hitPos
    local waterPos=position
    local water=shot.actor.cell.waterLevel
    local dz=position.z-shot.origin.z
    if finite(water) and dz~=0 then
        local fraction=(water-shot.origin.z)/dz
        if fraction>=0 and fraction<=1 then waterPos=shot.origin+(position-shot.origin)*fraction end
    end
    core.sendGlobalEvent('ArrowStick_PlaceNewArrow',{
        id=record.id,position=position,rotation=rotation,actor=shot.actor,
        waterPos=waterPos,weapon=valid(shot.item) and shot.item or nil,hitObj=collision.hitObject,
    })
    return true
end
return M
