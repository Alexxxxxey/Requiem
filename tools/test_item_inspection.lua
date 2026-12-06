-- Test the actual PLAYER, GLOBAL and attachment owners together. The fake
-- camera exposes only getters, so any camera movement fails the test.
local vector={}
vector.__index=vector
local function vec(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function vector.__sub(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector.__mul(a,b) return vec(a.x*b,a.y*b,a.z*b) end
function vector:length() return math.sqrt(self.x^2+self.y^2+self.z^2) end
local function near(a,b) return (a-b):length()<1e-6 end
local transform={}
transform.__index=transform
local function tr(fn) return setmetatable({apply=fn},transform) end
function transform.__mul(a,b)
    if getmetatable(b)==transform then return tr(function(p)return a.apply(b.apply(p))end) end
    return a.apply(b)
end
local function rz(a) return tr(function(p)
    return vec(p.x*math.cos(a)+p.y*math.sin(a),p.y*math.cos(a)-p.x*math.sin(a),p.z)
end) end
local function rx(a) return tr(function(p)
    return vec(p.x,p.y*math.cos(a)+p.z*math.sin(a),p.z*math.cos(a)-p.y*math.sin(a))
end) end
local function ry(a) return tr(function(p)
    return vec(p.x*math.cos(a)-p.z*math.sin(a),p.y,p.x*math.sin(a)+p.z*math.cos(a))
end) end
-- A guard, a tip and two ends of a curved limb give asymmetric silhouettes.
-- Compute bounds from transformed vertices as the engine does for loose stock.
local weaponPoints={
    ['devil longbow']={vec(4,-9,-66),vec(5,28,-5),vec(12,48,3),vec(9,14,10),vec(8,-6,72)},
    ['fixture crossbow']={vec(-32,18,8),vec(36,24,12),vec(-3,-68,-9),vec(0,51,14)},
}
local function bounds(points,rotation,scale,origin)
    local lx,ly,lz,hx,hy,hz=math.huge,math.huge,math.huge,-math.huge,-math.huge,-math.huge
    for _,p in ipairs(points) do
        p=origin+rotation*(p*scale)
        lx,ly,lz=math.min(lx,p.x),math.min(ly,p.y),math.min(lz,p.z)
        hx,hy,hz=math.max(hx,p.x),math.max(hy,p.y),math.max(hz,p.z)
    end
    local low,high=vec(lx,ly,lz),vec(hx,hy,hz)
    return {center=(low+high)*.5,halfSize=(high-low)*.5}
end
local eye=vec(20,-12,134)
local screen,shift=vec(1728,1117),vec(0,0)
local fov,yaw,pitch,roll=math.rad(65),.37,.13,-.05
local function cameraAxes() return rz(yaw)*rx(pitch)*ry(roll) end
local camera={
    getViewTransform=function()return {inverse=function()
        return tr(function(p)return eye+cameraAxes()*vec(p.x,-p.z,p.y)end)
    end} end,
    getProjectionOffset=function()return shift end,getFieldOfView=function()return fov end,
    getYaw=function()return yaw end,getPitch=function()return pitch end,getRoll=function()return roll end,
    getExtraYaw=function()return 0 end,getExtraPitch=function()return 0 end,getExtraRoll=function()return 0 end,
}
local anchor,script,overlay,failed,missing
local instances,attachments,records,moves=0,0,0,0
local player={cell={},sendEvent=function(_,name,id)assert(name=='RequiemInspectionFailed');failed=id end}
local weaponRecords={
    ['devil longbow']={id='devil longbow',model='meshes/w/w_longbow_steel.nif',enchant='devil longbow_en'},
    ['fixture crossbow']={id='fixture crossbow',model='meshes/modded/crossbow.nif',mwscript='quest'},
}
local weapon,activate={},nil
function weapon.record(source)
    return assert(weaponRecords[type(source)=='table' and source.recordId or source])
end
function weapon.createRecordDraft(draft)
    assert(draft.template==weaponRecords[draft.template.id] and draft.mwscript=='' and draft.value==0)
    return draft
end
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function(t,fn)
    assert(t==weapon);activate=fn
end}}
local ws={players={player},createRecord=function(draft)
    assert(draft.name=='')
    records=records+1
    if draft.template then return {id='display:'..draft.template.id} end
    assert(draft.model=='meshes/requiem/ui/inspection_anchor.nif')
    return {id='anchor'}
end}
function ws.createObject(id)
    assert(not anchor)
    local source=id:match('^display:(.*)')
    assert(id=='anchor' or weaponRecords[source])
    instances=instances+1
    local ref={valid=true,startingPosition=vec(0,0,0),model=source and weaponRecords[source].model,isValid=function(self)return self.valid end,
        setScale=function(self,scale)self.scale=scale end,
        remove=function(self) self.valid=false;anchor=nil end}
    function ref:getBoundingBox()
        assert(source)
        if not self.cell then
            local box=bounds(weaponPoints[source],rx(0),1,self.startingPosition)
            -- Unloaded animation bounds need not match the loose resting pose.
            box.center=box.center+vec(13,-6,9)
            box.halfSize=box.halfSize*1.3
            return box
        end
        assert(not self.measured and self.rotation==package.loaded['openmw.util'].transform.identity)
        self.measured=true
        return bounds(weaponPoints[source],self.rotation,self.scale,self.position)
    end
    function ref:addScript(path,data)
        assert(not source and data.model)
        package.loaded['openmw.self']=self
        script=dofile(path)
        script.engineHandlers.onInit(data)
    end
    function ref:teleport(cell,pos,opts)
        assert(opts.onGround==false and cell==player.cell)
        moves=moves+1
        self.position,self.rotation=pos,opts.rotation
        if not self.cell then
            self.cell=cell
            if not source then script.engineHandlers.onActive() end
        end
    end
    anchor=ref
    return ref
end
package.loaded['openmw.world']=ws
package.loaded['openmw.animation']={hasAnimation=function(self)return self.cell~=nil end,addVfx=function(self,model,opts)
    assert(self==anchor and opts.boneName=='InspectionSocket' and opts.loop)
    if model=='broken' then error('fixture: broken mesh') end
    self.model=model;attachments=attachments+1
end}
package.loaded['openmw.types']={Weapon=weapon,Activator={createRecordDraft=function(r)return r end}}
package.loaded['openmw.util']={vector2=vec,vector3=vec,transform={rotateZ=rz,rotateX=rx,rotateY=ry,identity=rx(0)},
    clamp=function(x,l,h)return math.max(l,math.min(h,x))end,normalizeAngle=function(a)return a%(2*math.pi)end}
local global,queuedMeasure
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)
        if data.measure then queuedMeasure=data else global.eventHandlers[name](data) end
    end}
global=dofile('scripts/Requiem/item_inspection_global.lua')
package.loaded['openmw.camera']=camera
package.loaded['openmw.self']=player
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.vfs']={fileExists=function(model)return model~=missing end}
package.loaded['openmw.ui']={TYPE={Widget='widget',Text='text'},screenSize=function()return screen end,
    ALIGNMENT={Center=1,End=2},content=function(x)return x end,showMessage=function()end,
    create=function(layout)overlay=layout; return {destroy=function()overlay=nil end}end}
local strip,redraws=nil,0
local viewport=vec(860,555)
package.loaded['scripts.Requiem.window_placement']={viewport=function()return viewport end}
package.loaded['scripts.Requiem.loadout_action_hints']={
    keyLabel=function(name)assert(name=='C');return 'C' end,
    new=function(options)
        assert(options.passive and options.layer=='Notification')
        return {update=function(size,rows)
            assert(size==viewport and #rows==2)
            assert(rows[1].keyLabel=='SettingsBindingMouseLeft' and rows[1].label=='InspectRotate')
            assert(rows[2].keyLabel=='C' and rows[2].label=='InspectReturn')
            strip=rows;redraws=redraws+1
        end,destroy=function()strip=nil end}
    end,
}
local renderer=dofile('scripts/Requiem/item_inspection.lua')
local rec={model='meshes/test_ground_model.nif'}
local rot=rz(.8); rot.inverse=function()return rz(-.8)end
local localCenter=vec(4,17,-2)
local half=vec(10,40,2)
local item={count=1,scale=2,parentContainer={},startingRotation=rot,startingPosition=vec(13,5,72),
    type={record=function()return rec end},isValid=function()return true end}
function item:getBoundingBox()
    return {halfSize=half*self.scale,center=(self.cell and self.position or self.startingPosition)+rot*(localCenter*self.scale)}
end
local function centered(pivot)
    local center=anchor.position+anchor.rotation*((pivot or localCenter)*anchor.scale)
    local relative=(ry(-roll)*rx(-pitch)*rz(-yaw))*(center-eye)
    local pixels=screen.y/(2*math.tan(fov/2)*relative.y)
    assert(relative.y>0 and near(vec(relative.x*pixels+shift.x,relative.z*pixels+shift.y),vec(0,0)))
end
for _,owner in ipairs({'exchange','personal'}) do
    if owner=='personal' then shift=vec(470,-75)
    else item.cell=player.cell;item.position=vec(-100,55,0);item.rotation=rot;item.parentContainer=nil end
    if owner=='personal' then item.cell=nil;item.parentContainer={} end
    assert(renderer.open(owner,item) and anchor.model==rec.model)
    centered()
    local ref,angle,before=anchor,anchor.rotation*vec(1,0,0),moves
    local previousRedraws=redraws
    assert(strip and not overlay.content)
    local callbacks=overlay.events
    callbacks.mousePress{button=1,position=vec(100,50)}
    callbacks.mouseMove{button=1,position=vec(150,80)}
    assert(renderer.update(owner) and ref==anchor and not near(angle,anchor.rotation*vec(1,0,0)))
    centered()
    assert(renderer.update(owner) and moves==before+1)
    callbacks.mouseRelease{button=1}
    callbacks.mouseMove{button=1,position=vec(230,110)}
    assert(renderer.update(owner) and moves==before+1)
    assert(redraws==previousRedraws)
    viewport=vec(viewport.x+10,viewport.y)
    eye=eye+vec(10,20,30);screen=vec(1100,1200);fov=fov+.1
    assert(renderer.update(owner) and moves==before+2)
    centered()
    assert(redraws==previousRedraws+1)
    renderer.close('other');assert(anchor and overlay and strip)
    renderer.close(owner);assert(not anchor and not overlay and not strip)
end
assert(records==1 and instances==2 and attachments==2)
missing=rec.model
assert(not renderer.open('personal',item) and not anchor)
rec.model='broken'
assert(renderer.open('personal',item) and failed)
renderer.failed(failed)
assert(not renderer.update('personal') and not overlay and not anchor and not strip)
rec.model='intact'
assert(renderer.open('pockets',item))
item.count=0
assert(not renderer.update('pockets') and not overlay and not anchor and not strip)
item.count=1
assert(renderer.open('chest',item))
local saved=global.engineHandlers.onSave()
global=dofile('scripts/Requiem/item_inspection_global.lua')
global.engineHandlers.onLoad(saved)
assert(not saved.ref:isValid())
renderer.close('chest')
local before=attachments
local beforeRecords=records
item.type=weapon
for i,id in ipairs({'devil longbow','fixture crossbow','devil longbow'}) do
    item.recordId=id
    local points=weaponPoints[id]
    local neutral=bounds(points,rx(0),1,vec(0,0,0))
    item.scale=i*.7
    if i==1 then item.cell=nil;item.parentContainer={}
    else item.cell=player.cell;item.parentContainer=nil end
    item.position=vec(125,31,-12)
    item.rotation=rz(.8)*rx(.35)
    function item:getBoundingBox()
        return bounds(points,self.rotation,self.scale,self.position)
    end
    local sourcePivot=(rx(-.35)*rz(-.8))*(item:getBoundingBox().center-item.position)*(1/item.scale)
    assert(not near(sourcePivot,neutral.center),'fixture must expose the rotated world-box error')
    assert(renderer.open('exchange',item) and anchor.model==weaponRecords[id].model)
    local ref=anchor
    assert(not ref.measured and activate(ref)==false and activate(item)==nil)
    local calibration=assert(queuedMeasure)
    queuedMeasure=nil
    if i==1 then
        local cell=ref.cell
        ref.cell=nil
        global.eventHandlers.RequiemInspectionScene(calibration)
        assert(queuedMeasure and not ref.measured)
        ref.cell=cell
        calibration=queuedMeasure
        queuedMeasure=nil
    end
    overlay.events.mousePress{button=1,position=vec(0,0)}
    overlay.events.mouseMove{button=1,position=vec(15,-13)}
    assert(renderer.update('exchange') and not ref.measured)
    global.eventHandlers.RequiemInspectionScene(calibration)
    assert(ref.measured)
    centered(neutral.center)
    local refScale=ref.scale
    overlay.events.mousePress{button=1,position=vec(0,0)}
    for _,p in ipairs({vec(65,-50),vec(180,20),vec(310,75),vec(460,10),vec(2*math.pi/.012,0)}) do
        overlay.events.mouseMove{button=1,position=p}
        assert(renderer.update('exchange') and anchor==ref and item.count==1 and ref.scale==refScale)
        centered(neutral.center)
    end
    if i==2 then
        local state=global.engineHandlers.onSave()
        global=dofile('scripts/Requiem/item_inspection_global.lua')
        global.engineHandlers.onLoad(state)
        assert(not ref:isValid())
    end
    renderer.close('exchange');assert(not anchor and not strip)
end
assert(records==beforeRecords+2 and attachments==before)
assert(renderer.open('exchange',item));local stale=queuedMeasure
renderer.close('exchange');assert(renderer.open('exchange',item))
global.eventHandlers.RequiemInspectionScene(stale);assert(not anchor.measured)
global.eventHandlers.RequiemInspectionScene(queuedMeasure);assert(anchor.measured)
renderer.close('exchange')
print('PASS: neutral ground-pose pivot, asymmetric rotated stock, full turn and tilt, input and close during calibration')
print('PASS: loose weapon rendering, exact bow/crossbow models, no VFX/quest script/pickup, reused records after load')
print('PASS: live scene with shifted and centered projection, rotating ground mesh, camera motion and resize, single attachment, failure, cancellation and save cleanup')
