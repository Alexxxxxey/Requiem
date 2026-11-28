-- Actual camera geometry and inventory lifecycle without opening OpenMW.
local vector = {}
vector.__index = vector
local function v(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__add(a,b) return v(a.x+b.x,a.y+b.y,a.z+b.z) end
function vector.__sub(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector.__mul(a,s) return v(a.x*s,a.y*s,a.z*s) end
function vector:length() return math.sqrt(self.x^2+self.y^2+self.z^2) end
local camera={MODE={Static=3}}
local state={mode=1,yaw=.1,pitch=.2,roll=.3,extraYaw=.4,extraPitch=.5,extraRoll=.6}
for _,field in ipairs({'mode','yaw','pitch','roll','extraYaw','extraPitch','extraRoll'}) do
    local suffix=field:sub(1,1):upper()..field:sub(2)
    camera['get'..suffix]=function() return state[field] end
    camera['set'..suffix]=function(value) state[field]=value end
end
local pos,offset=v(1,2,3),v(4,5)
camera.getPosition=function() return pos end
camera.setStaticPosition=function(value) pos=value end
camera.getProjectionOffset=function() return offset end
camera.setProjectionOffset=function(value) offset=value end
camera.getFieldOfView=function() return math.rad(60) end
local leased={}
local I={Camera={}}
for _,feature in ipairs({'ModeControl','Zoom','StandingPreview','HeadBobbing','ThirdPersonOffsetControl'}) do
    I.Camera['disable'..feature]=function(tag) assert(tag=='RequiemInventoryPreview');leased[feature]=true end
    I.Camera['enable'..feature]=function(tag) assert(tag=='RequiemInventoryPreview');leased[feature]=nil end
end
local casts,wall,fail=0,false,false
package.loaded['openmw.nearby']={COLLISION_TYPE={World=1,Door=2,HeightMap=4,Camera=8},castRay=function(a,b,opts)
    assert(opts.radius>0 and opts.collisionType==15)
    casts=casts+1
    if fail then error('simulated ray error') end
    if wall=='enclosed' then return {hit=true,hitPos=a+(b-a)*.01} end
    if wall and (b-a).y>(b-a):length()*.75 then return {hit=true,hitPos=a+(b-a)*.2} end
    return {hit=false}
end}
package.loaded['openmw.camera']=camera
package.loaded['openmw.interfaces']=I
local body={center=v(0,0,90),halfSize=v(25,20,90)}
local measures,meshReads=0,0
local actor={position=v(0,0,0),rotation={apply=function(_,f)return f end},
    getBoundingBox=function() meshReads=meshReads+1;return body end}
package.loaded['openmw.self']=actor
package.loaded['openmw.types']={Actor={getPathfindingAgentBounds=function(a)
    assert(a==actor)
    measures=measures+1
    return {halfExtents=v(25,20,90)}
end}}
local layoutByName,layer,down={},nil,false
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.input']={isMouseButtonPressed=function(button)assert(button==1);return down end}
package.loaded['openmw.ui']={screenSize=function()return v(2000,1400) end,TYPE={Widget='Widget'},
    layers={indexOf=function(name) assert(name=='RequiemInventoryOrbit'); return layer end,
        insertBefore=function(before,name,options)
            assert(not layer and before=='Windows' and name=='RequiemInventoryOrbit' and options.interactive)
            layer=3
        end},
    create=function(layout)
        assert(layer and layout.layer=='RequiemInventoryOrbit' and not layoutByName[layout.name])
        layoutByName[layout.name]=layout
        return {destroy=function()layoutByName[layout.name]=nil end}
    end}
package.loaded['openmw.util']={vector2=v,vector3=v}

local clock=20
package.loaded['openmw.core']={getRealTime=function()return clock end}
local preview=require('scripts.Requiem.inventory_preview')
local panel={x=360,y=0,w=640,h=700}
local view={bounds=function() return v(1000,700),{x=panel.x,y=panel.y,w=panel.w,h=panel.h} end}
local function frame(realElapsed)
    clock=clock+realElapsed
    preview.update(view)
end
preview.update(view)
assert(state.mode==3 and next(leased) and pos.y>180 and math.abs(pos.x)<.01 and offset.x==-640)
assert(math.abs(pos.z-180*.72)<.001 and offset.y>0 and state.pitch==0,'level eye at chest height')
local function screenY(z)
    return 700-offset.y-(z-pos.z)*700/(math.tan(camera.getFieldOfView()/2)*(pos.y-20))
end
assert(screenY(180)>0 and screenY(0)<1400 and math.abs((screenY(180)+screenY(0))*.5-700)<.01)
assert(casts==1 and measures==1 and meshReads==0 and preview.savedCamera().mode==1)
local openingEye=pos
body={center=v(12,4,96),halfSize=v(44,29,96)}
for _=1,120 do preview.update(view) end
assert(casts==1 and measures==1 and meshReads==0 and pos==openingEye,'animation and equipment must not move the camera')
panel.x=0
preview.update(view)
assert(casts==2 and measures==1 and offset.x==640 and (openingEye-pos):length()<.01,
    'moving the panel must reproject the original framing even mid-animation')
wall=true
actor.position=v(10,4,2)
preview.update(view)
assert(casts>3 and math.abs(pos.x)>100 and pos.y>0,'a blocked frontal eye must orbit to a clear angle')
assert(measures==1 and math.abs(pos.z-openingEye.z-2)<.01,'follow actual displacement without sampling the pose again')

local left=layoutByName.inventoryOrbitLeft.events
local right=layoutByName.inventoryOrbitRight.events
local margin=preview.panelEvents(function()return true end)
-- The automatic clear angle is tracked. A manual turn towards the wall must
-- stop on the arc instead of snapping across it to the next 30-degree probe.
right.focusGain();frame(.05);right.focusLoss()
local beforeYaw,blocked=state.yaw,false
local function angleBetween(a,b) return (a-b+math.pi)%(2*math.pi)-math.pi end
left.focusGain()
for _=1,180 do
    frame(1/60)
    local turn=math.abs(angleBetween(state.yaw,beforeYaw))
    if turn<.00001 then blocked=true end
    assert(turn<=math.rad(65)/60+.0001,'jump while approaching wall')
    beforeYaw=state.yaw
end
assert(blocked,'wall must stop rotation before clipping')
left.focusLoss();wall=false
local function orbit(seconds,fps) for _=1,seconds*fps do frame(1/fps) end end
local baseYaw=state.yaw
clock=clock+30
left.mouseMove({position=v(2,100)})
preview.update(view)
assert(state.yaw==baseYaw,'entering an edge must not apply the preceding idle time')
orbit(1,30)
assert(math.abs(math.abs(angleBetween(state.yaw,baseYaw))-math.rad(65))<.0001,'left edge orbit speed')
margin.mouseMove({position=v(999,350)});left.focusLoss()
down=true;local heldYaw=state.yaw;frame(1/30);assert(state.yaw==heldYaw)
down=false;orbit(1,120)
assert(math.abs(state.yaw-baseYaw)<.0001,'opposite edge cancels over equal time at different FPS')
margin.mouseMove({position=v(990,350)})
local stopped=state.yaw;orbit(1,60);assert(state.yaw==stopped,'centre must stop immediately')
right.focusGain();margin.focusLoss();frame(1/30)
assert(state.yaw~=stopped,'stale leave from the panel cannot cancel the opposite edge')
right.focusLoss();stopped=state.yaw;orbit(1,60);assert(stopped==state.yaw)
margin.mouseMove({position=v(999,350)})
local rebuilt=preview.panelEvents(function()return true end)
rebuilt.focusLoss();frame(1/30)
assert(state.yaw==stopped,'panel focus loss after layout rebuild releases its orbit')

local saved=preview.savedCamera()
preview.close()
assert(not next(layoutByName) and state.mode==1 and state.pitch==.2 and state.extraRoll==.6 and offset.x==4 and not next(leased))
state.mode=3;state.yaw=2
preview.close(saved)
assert(state.mode==1 and state.yaw==.1 and not preview.savedCamera(),'loading a saved preview must restore gameplay camera')

fail=true
preview.update(view)
assert(not next(leased) and state.mode==1 and not preview.savedCamera(),'a preview error must release all camera state')
local count=casts
preview.update(view)
assert(count==casts,'a failed preview should wait until next inventory open')
preview.close();fail=false;wall=false
panel={x=0,y=240,w=1000,h=460}
preview.update(view)
assert(offset.x==0 and offset.y>460 and state.mode==3 and measures==3,
    'a fresh opening measures the actor again and can use an above-panel region')
left.focusGain();local reopened=state.yaw;frame(1/30)
assert(state.yaw==reopened,'stale edge from the previous session cannot rotate a reopened inventory')
preview.close()
assert(not next(layoutByName))
wall='enclosed'
panel={x=360,y=0,w=640,h=700}
preview.update(view)
assert(math.abs(offset.y)<=700,'enclosing walls cannot send the vertical projection off screen')
preview.close()
print('PASS inventory camera: full standing body from chest height, steady gear/animation, real-time edge orbits in a paused menu, focus/drag and wall stops, fresh opening, movable UI and camera restore')
