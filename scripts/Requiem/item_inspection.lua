---@omw-context player
-- Frame the ground mesh in the live inventory view. The camera belongs to
-- the inventory (or gameplay in paired menus) throughout inspection.
local async=require('openmw.async')
local camera=require('openmw.camera')
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local ui=require('openmw.ui')
local util=require('openmw.util')
local vfs=require('openmw.vfs')
local actionHints=require('scripts.Requiem.loadout_action_hints')
local placement=require('scripts.Requiem.window_placement')
local L=core.l10n('RequiemLoadout')
local R=core.l10n('Requiem')
local v2,v3=util.vector2,util.vector3
local depth=16
local serial=0
local scene
local M={}

local function frame(s,model)
    local screen=ui.screenSize()
    local tangent=math.tan(camera.getFieldOfView()/2)
    local projection=camera.getProjectionOffset()
    -- Undo the inventory portrait's lens shift at this depth. This uses the
    -- same physical pixels and vertical FOV as character_preview_camera.
    local unitsPerPixel=2*depth*tangent/screen.y
    local center=camera.getViewTransform():inverse()*v3(-projection.x*unitsPerPixel,
        -projection.y*unitsPerPixel,-depth)
    local aperture=.72*tangent*math.min(1,screen.x/screen.y)
    local radius=depth*aperture/math.sqrt(1+aperture*aperture)
    local heading=camera.getYaw()+camera.getExtraYaw()
    local pitch=camera.getPitch()+camera.getExtraPitch()
    local roll=camera.getRoll()+camera.getExtraRoll()
    if s.center and (center-s.center):length()<.0001 and radius==s.radius and heading==s.heading
        and pitch==s.cameraPitch and roll==s.roll and s.yaw==s.lastYaw and s.pitch==s.lastPitch then return end
    s.center,s.radius,s.heading,s.cameraPitch,s.roll=center,radius,heading,pitch,roll
    s.lastYaw,s.lastPitch=s.yaw,s.pitch
    core.sendGlobalEvent('RequiemInspectionScene',{serial=s.serial,model=model,weapon=model and s.weapon,
        pivot=model and s.pivot,extent=model and s.extent,center=center,radius=radius,
        cameraAngles=v3(pitch,roll,heading),yaw=s.yaw,pitch=s.pitch})
end

local function overlay(s)
    local function move(event)
        if scene~=s or not s.pointer then return false end
        if event.button~=1 then s.pointer=nil;return false end
        local delta=event.position-s.pointer
        s.pointer=event.position
        s.yaw=util.normalizeAngle(s.yaw-delta.x*.012)
        s.pitch=util.clamp(s.pitch-delta.y*.012,-math.pi*.495,math.pi*.495)
        return false
    end
    return ui.create{name='RequiemItemOrbit',type=ui.TYPE.Widget,layer='Windows',
        props={relativeSize=v2(1,1),propagateEvents=false},
        events={mousePress=async:callback(function(event)
            if scene==s and event.button==1 then s.pointer=event.position end
            return false
        end),mouseMove=async:callback(move),mouseRelease=async:callback(function(event)
            if scene==s and event.button==1 then s.pointer=nil end
            return false
        end)}}
end

local function updateHints(s)
    local size=placement.viewport()
    if s.hintWidth==size.x and s.hintHeight==size.y then return end
    s.hints.update(size,{
        {id='rotate',keyLabel=R('SettingsBindingMouseLeft'),label=L('InspectRotate')},
        {id='return',keyLabel=actionHints.keyLabel('C'),label=L('InspectReturn')},
    })
    s.hintWidth,s.hintHeight=size.x,size.y
end

function M.close(owner)
    local s=scene
    if not s or (owner and owner~=s.owner) then return end
    scene=nil
    if s.hints then s.hints.destroy() end
    if s.overlay then s.overlay:destroy() end
    core.sendGlobalEvent('RequiemInspectionScene',{close=s.serial})
end

local function begin(owner,item)
    if scene or not item or not item:isValid() or item.count<1 then return false end
    local record=item.type.record(item)
    local model=record and record.model
    if not model or model=='' or not vfs.fileExists(model) then return false end
    local weapon=item.type==types.Weapon and item.recordId or nil
    local pivot,extent
    if not weapon then
        -- Socket effects have no independent ground reference to measure.
        local box=item:getBoundingBox()
        local position=item.cell and item.position or item.startingPosition
        local rotation=item.cell and item.rotation or item.startingRotation
        extent=box.halfSize:length()/item.scale
        if not (extent>0 and extent<math.huge) or math.min(box.halfSize.x,box.halfSize.y,box.halfSize.z)<0 then return false end
        pivot=(rotation:inverse()*(box.center-position))*(1/item.scale)
    end
    serial=serial+1
    local s={owner=owner,item=item,container=item.parentContainer,cell=self.cell,weapon=weapon,
        extent=extent,pivot=pivot,serial=serial,yaw=math.rad(-22),pitch=math.rad(-20)}
    scene=s
    frame(s,model)
    s.overlay=overlay(s)
    s.hints=actionHints.new{passive=true,layer='Notification'}
    updateHints(s)
    return true
end

function M.open(owner,item)
    local ok,result=pcall(begin,owner,item)
    if not ok then
        M.close(owner)
        print('[Requiem:ItemInspection] '..tostring(result))
    end
    if not ok or not result then ui.showMessage(L('InspectUnavailable'));return false end
    return true
end

function M.update(owner)
    local s=scene
    if not s or s.owner~=owner then return false end
    if s.failed or self.cell~=s.cell or not s.item:isValid() or s.item.count<1 or s.item.parentContainer~=s.container then
        M.close(owner)
        return false
    end
    frame(s)
    updateHints(s)
    return true
end

function M.failed(id)
    if scene and scene.serial==id then
        scene.failed=true
        ui.showMessage(L('InspectUnavailable'))
    end
end

return M
