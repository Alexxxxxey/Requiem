---@omw-context global
local world=require('openmw.world')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local types=require('openmw.types')
local t=require('openmw.util').transform
local anchorRecord,active
local weaponRecords={}

-- The preview is never available to take, even in an unpaused exchange.
I.Activation.addHandlerForType(types.Weapon,function(item)
    if active and item==active.ref then return false end
end)

local function remove(ref)
    if ref and ref:isValid() then ref:remove() end
end

local function clear()
    if active then remove(active.ref);active=nil end
end

local function visualRecord(data)
    if data.weapon then
        -- A loose WEAP lets OpenMW choose the ground pose of the installed
        -- mesh. Playing that same NIF as VFX advances the bow's draw/release.
        if not weaponRecords[data.weapon] then
            local source=types.Weapon.record(data.weapon)
            local draft=types.Weapon.createRecordDraft{template=source,name='',mwscript='',value=0}
            weaponRecords[data.weapon]=world.createRecord(draft).id
        end
        return weaponRecords[data.weapon]
    end
    if not anchorRecord then
        local draft=types.Activator.createRecordDraft{name='',model='meshes/requiem/ui/inspection_anchor.nif'}
        anchorRecord=world.createRecord(draft).id
    end
    return anchorRecord
end

local function measureWeapon(ref,position,scale)
    local box=ref:getBoundingBox()
    local half=box.halfSize
    local extent=half:length()/scale
    if not (extent>0 and extent<math.huge) or math.min(half.x,half.y,half.z)<0 then
        error('Invalid ground weapon bounds: '..ref.recordId)
    end
    return (box.center-position)*(1/scale),extent
end

local function place(data,rotation)
    local scale=data.radius/active.extent
    if active.scale~=scale then
        active.ref:setScale(scale)
        active.scale=scale
    end
    if not rotation then
        local a=data.cameraAngles
        rotation=t.rotateZ(a.z)*t.rotateX(a.x)*t.rotateY(a.y)*t.rotateX(data.pitch)*t.rotateZ(data.yaw)
    end
    -- Rotate the displacement with exactly the orientation used by teleport.
    local position=data.center-rotation*(active.pivot*scale)
    active.ref:teleport(world.players[1].cell,position,{onGround=false,rotation=rotation})
end

local function render(data)
    if data.model then
        clear()
        local ref=world.createObject(visualRecord(data))
        active={serial=data.serial,ref=ref,pivot=data.pivot,extent=data.extent}
        if data.weapon then
            -- Stage the neutral ground pose already fitted to the screen.
            -- The loaded bow can have different bounds from the NIF template.
            active.pivot,active.extent=measureWeapon(ref,ref.startingPosition,1)
            active.pendingPose=data
            place(data,t.identity)
            core.sendGlobalEvent('RequiemInspectionScene',{measure=true,serial=data.serial})
            return
        end
        ref:addScript('scripts/Requiem/item_inspection_anchor.lua',{model=data.model,serial=data.serial,player=world.players[1]})
    end
    if not active or active.serial~=data.serial then return end
    if data.measure then
        if not active.pendingPose then return end
        local ref=active.ref
        if not ref.cell then
            -- Teleport is deferred. Measure only after the reference is placed.
            core.sendGlobalEvent('RequiemInspectionScene',data)
            return
        end
        active.pivot,active.extent=measureWeapon(ref,ref.position,ref.scale)
        data=active.pendingPose
        active.pendingPose=nil
    elseif active.pendingPose then
        -- A drag or resize during placement must not rotate the measuring pose.
        active.pendingPose=data
        return
    end
    place(data)
end

local function show(data)
    if data.close then
        if active and active.serial==data.close then clear() end
        return
    end
    local ok,err=pcall(render,data)
    if not ok then
        clear()
        print('[Requiem:ItemInspection] '..tostring(err))
        if world.players[1] then world.players[1]:sendEvent('RequiemInspectionFailed',data.serial) end
    end
end

return {eventHandlers={RequiemInspectionScene=show},engineHandlers={
    onSave=function() return {record=anchorRecord,weapons=weaponRecords,ref=active and active.ref} end,
    onLoad=function(data)
        clear()
        anchorRecord=data and data.record
        weaponRecords=data and data.weapons or {}
        remove(data and data.ref)
    end,
}}
