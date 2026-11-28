---@omw-context player
local effects=require('scripts.RequiemHUD.effect_rows')
local core=require('openmw.core')
local camera=require('openmw.camera')
local storage=require('openmw.storage')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local view=require('scripts.RequiemHUD.hud_view')
local enemies=require('scripts.RequiemHUD.enemy_health')
local knockout=require('scripts.Requiem.native_knockout')
local settings=storage.playerSection('Settings_RequiemHUD')
local nextSample,cellId,north=0,nil,0
local furnitureActive=false

-- The existing core owners still read awareness and authoritative Ward Power.
-- This optional interface supplies their presentation while the HUD is enabled.
local centerStyle={
    eye={closed='textures/Requiem/hud/eye_closed.png',searching='textures/Requiem/hud/eye_searching.png',
        open='textures/Requiem/hud/eye_open.png',width=54,height=27,minSearchingHeight=11,
        alpha=.94,color='d8ccb2',dot='textures/target.dds',dotSize=27},
    ward={width=144,height=94,segmentCount=32,track='textures/Requiem/hud/ward_track.png',
        segmentPrefix='textures/Requiem/hud/ward_segment_',color='d8b979',trackAlpha=.25,
        fillAlpha=.95},
}

local function getCenterStyle()
    if settings:get('showHud')~=false then return centerStyle end
end

local function hide()
    nextSample=0
    furnitureActive=false
    enemies.reset()
    view.clear()
end

local function ammoCaption()
    local actor=types.Actor
    local ammo=actor.getEquipment(self,actor.EQUIPMENT_SLOT.Ammunition)
    if not ammo then
        local throws=I.RequiemOffhandThrowTest
        ammo=throws and throws.getSelected()
        if not ammo then
            local weapon=actor.getEquipment(self,actor.EQUIPMENT_SLOT.CarriedRight)
            if weapon and weapon:isValid() and types.Weapon.objectIsInstance(weapon)
                and types.Weapon.record(weapon).type==types.Weapon.TYPE.MarksmanThrown then ammo=weapon end
        end
    end
    if ammo and ammo:isValid() and ammo.count>0 then
        return ('%s x %d'):format(ammo.type.record(ammo).name,ammo.count)
    end
end

local function magicCaption()
    local spell=types.Actor.getSelectedSpell(self)
    if spell then return spell.name end
    local item=types.Actor.getSelectedEnchantedItem(self)
    if item and item:isValid() and item.count>0 then return item.type.record(item).name end
end

local function frame()
    if settings:get('showHud')==false or not self.cell or I.UI.getMode()
        or not I.UI.isHudVisible() or core.isWorldPaused() then hide();return end
    local size=view.viewport()
    if not size then return end
    local cell=self.cell
    if cellId~=cell.id then
        cellId,north=cell.id,0
        if not cell.isExterior then core.sendGlobalEvent('RequiemHUDCompassNorth',{cell=cell.id}) end
    end
    enemies.frame(size)
    local permissions=I.UI.getWindowsForMode('Interface')
    local bed,chair=I.RequiemBed,I.RequiemChair
    local usingFurniture=(bed and bed.isUsingBed and bed.isUsingBed())
        or (chair and chair.isUsingChair and chair.isUsingChair())or false
    if usingFurniture~=furnitureActive then
        furnitureActive=usingFurniture;nextSample=0
    end
    view.compass(size, permissions.Map, camera.getYaw()+camera.getExtraYaw()-north)
    local now=core.getRealTime()
    if now>=nextSample then
        nextSample=now+.1
        local stats=types.Actor.stats.dynamic
        local showMeters=permissions.Stats and not furnitureActive
        local captions={fatigue=showMeters and permissions.Inventory and ammoCaption(),
            magicka=showMeters and permissions.Magic and magicCaption()}
        for _,id in ipairs({'fatigue','health','magicka'}) do
            local stat=stats[id](self)
            local value=id=='fatigue' and knockout.virtualCurrent() or stat.current
            view.meter(size,id,showMeters,value,stat.base+stat.modifier,captions[id])
        end
        view.effects(size,permissions.Magic and effects() or {})
    end
end

return {interfaceName='RequiemHUD',interface={version=1,getCenterStyle=getCenterStyle},
    engineHandlers={onFrame=frame,onLoad=function() hide();cellId=nil end,onInactive=hide},
    eventHandlers={RequiemActorCombatTargetState=enemies.changed,RequiemHUDCompassBearing=function(data)
        if data.cell==cellId then north=data.north end
    end}}
