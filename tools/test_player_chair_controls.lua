-- Real PLAYER chair owner: enter the reserved scene, then exercise stable-pose
-- input independently of the already-tested physical placement/animation path.
local function noop()end
local vector={};vector.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
local function vec(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},vector)end
vector.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
vector.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
local cell={id='balmora, eight plates'}
local Player,NPC={},{}
local actor={type=Player,cell=cell,position=vec(),object={},isActive=function()return true end}
local chair={cell=cell,position=vec()}
local supported=true
local fit={side=0,anchor=actor.position,seat=actor.position,entry=actor.position}
local controls,mode,paused=true,nil,false
local messages,clips,cancelled,opened={},0,0,0
local input={KEY={W=10,A=11,S=12,D=13,F=14},
    ACTION={Activate=1,Rest=2,MoveForward=3,MoveBackward=4,MoveLeft=5,MoveRight=6}}
Player.CONTROL_SWITCH=setmetatable({},{__index=function(_,k)return k end})
Player.getControlSwitch=function()return controls end
Player.setControlSwitch=function(_,key,value)if key=='Controls'then controls=value end end
package.loaded['openmw.self']=actor
package.loaded['openmw.types']={Player=Player,NPC=NPC,Actor={isDead=function()return false end,
    canMove=function()return true end,isOnGround=function()return true end}}
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
    isWorldPaused=function()return paused end,sendGlobalEvent=function(name,data)
        assert(name=='RequiemChairMove');messages[#messages+1]=data
    end}
package.loaded['openmw.input']=input
package.loaded['openmw.ui']={showMessage=noop}
package.loaded['openmw.util']={clamp=function(x)return x end}
package.loaded['openmw.nearby']={}
package.loaded['openmw.camera']={MODE={Static=1},getMode=function()return 1 end,setMode=noop}
package.loaded['openmw.animation']={hasAnimation=function()return true end,isPlaying=function()return true end,
    cancel=noop,getCurrentTime=function()return 0 end,getTextKeyTime=function(_,k)return k:find('stop',1,true) and 1 or 0 end,
    PRIORITY={Scripted=1}}
local I={UI={MODE={Rest='Rest'},getMode=function()return mode end,addMode=function(m,options)
    assert(m=='Rest' and (not options or not options.target),'a chair must not become a bed target')
    mode=m;opened=opened+1
end},Combat={addOnHitHandler=noop},RequiemPropertyRest={cancel=function()cancelled=cancelled+1 end},
AnimationController={playBlendedAnimation=function(_,options)
    assert(options.startKey=='loop stop' and options.loops==0);clips=clips+1
end}}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.chair_motion']={profile=function(o)return supported and o==chair and {} end,fit=function()return fit end}
package.loaded['scripts.Requiem.furniture_step']={cancel=noop}
package.loaded['scripts.Requiem.bed_approach']={stop=noop}
package.loaded['scripts.Requiem.teleport_safety']={}
package.loaded['scripts.Requiem.character_preview_camera']={capture=function()return {} end,lease=noop,restore=noop}
package.loaded['scripts.Requiem.furniture_camera']=noop
package.loaded['scripts.Requiem.world_focus']={}
package.loaded['scripts.Requiem.furniture_hints']={new=function()return {update=noop,destroy=noop}end}
local function seated()
    controls,mode,paused=true,nil,false
    local owner=dofile('scripts/Requiem/chair_actor.lua');I.RequiemChair=owner.interface
    owner.eventHandlers.RequiemUseChair({chair=chair})
    local request=messages[#messages];assert(request.move=='claim')
    owner.eventHandlers.RequiemChairGranted({chair=chair,token=request.token})
    assert(not controls,'furniture still owns the native movement lock')
    local scene=owner.engineHandlers.onSave().scene
    scene.phase,scene.pose,scene.group='seated',true,'requiemchairsit'
    return owner,scene
end
local owner,scene=seated()
owner.engineHandlers.onInputAction(input.ACTION.Rest)
assert(mode=='Rest' and opened==1 and owner.interface.isSeated())
owner.engineHandlers.onKeyPress({code=input.KEY.W});assert(scene.phase=='seated')
owner.engineHandlers.onInputAction(input.ACTION.Activate);assert(scene.phase=='seated')
mode=nil;assert(owner.interface.isSeated(),'closing waiting leaves the character seated')
for _,key in ipairs({10,11,12,13})do
    owner,scene=seated();local before,c=clips,cancelled
    owner.engineHandlers.onKeyPress({code=key})
    assert(scene.phase=='rise' and clips==before+1 and cancelled==c+1)
    owner.engineHandlers.onKeyPress({code=key});assert(clips==before+1)
    assert(owner.interface.isUsingChair() and not controls,'reserve chair and controls through the rise')
end
for _,action in ipairs({3,4,5,6})do
    owner,scene=seated();owner.engineHandlers.onInputAction(action);assert(scene.phase=='rise')
end
owner,scene=seated();paused=true
owner.engineHandlers.onInputAction(input.ACTION.Rest);owner.engineHandlers.onKeyPress({code=10})
assert(scene.phase=='seated' and mode==nil);paused=false
owner.engineHandlers.onKeyPress({code=14});assert(scene.phase=='seated')
mode='Inventory';owner.engineHandlers.onKeyPress({code=11});assert(scene.phase=='seated');mode=nil
scene.phase='enter';local before=opened
owner.engineHandlers.onInputAction(input.ACTION.Rest);owner.engineHandlers.onKeyPress({code=10})
assert(scene.phase=='enter' and opened==before,'do not exit/open waiting during placement')
owner.engineHandlers.onLoad({scene=scene,serial=1});scene.phase='seated'
owner.engineHandlers.onInputAction(input.ACTION.Rest);owner.engineHandlers.onKeyPress({code=10})
assert(scene.phase=='seated' and opened==before,'load must restore the pose before accepting movement')
owner,scene=seated();supported=false
owner.engineHandlers.onFrame(.1)
assert(not owner.interface.isUsingChair() and controls,'losing an upright seat releases the scene and movement lock')
assert(messages[#messages].move=='release','a tipped chair must release its reservation')
supported=true
actor.type=NPC
local npc=dofile('scripts/Requiem/chair_actor.lua')
assert(not npc.engineHandlers.onInputAction and not npc.engineHandlers.onKeyPress,'NPCs do not receive player input')
print('PASS: actual chair waiting, WASD/rebound rise, reservation, menu/pause/load guards and NPC isolation')
-- Completed native clips can stop before the next owner update. Retain the
-- last standing body across the deferred root move instead of dropping it.
actor.type=Player
local motion=package.loaded['scripts.Requiem.chair_motion']
motion.inColumn=function()return true end
motion.group=function()return 'requiemchair35' end
motion.standingKey=function()return vec(0,52,0),'requiemstridechairfront25' end
package.loaded['openmw.util'].transform={rotateZ=function()return {}end}
package.loaded['openmw.util'].vector3=vec
local step=package.loaded['scripts.Requiem.furniture_step']
step.prepareBedTransfer=function(_,bridge,_,root,immediate)
 assert(immediate and root~=actor.position)
 bridge.transferRoot=root
 return true
end
step.showBedTransfer=function(_,bridge)
 if bridge.transferRoot==actor.position then bridge.transferRoot=nil end
 return true
end
local done=false
step.bedStride=function(_,bridge,_,group)
 bridge.stride=bridge.stride or {group=group,playing=true,point=.4}
 bridge.stride.playing=true
 return done
end
step.pauseBedStride=noop
package.loaded['openmw.animation'].getCompletion=function()return 1 end
package.loaded['openmw.animation'].hasGroup=function()return true end
owner,scene=seated();actor.position=vec(0,0,35)
scene.anchor=actor.position;scene.fit.height=1;scene.fit.width=1;scene.fit.yaw=0
scene.phase='rise';scene.group='requiemchair35';scene.pose=true
owner.engineHandlers.onFrame(.02)
assert(scene.phase=='exit' and messages[#messages].move=='exit' and messages[#messages].matchPose and not controls)
local exit=vec(0,52,0)
owner.eventHandlers.RequiemChairWillPlace({chair=chair,token=scene.token+1,root=exit,exiting=true})
assert(not scene.armed)
owner.eventHandlers.RequiemChairWillPlace({chair=chair,token=scene.token,root=exit,exiting=true})
owner.engineHandlers.onFrame(.02);assert(owner.interface.isUsingChair() and not scene.bridge.stride)
actor.position=exit;owner.engineHandlers.onTeleported()
assert(not scene.bridge.transferRoot,'the player compensates on the physical move')
owner.engineHandlers.onFrame(.02)
assert(scene.bridge.stride.group=='requiemstridefloor0' and not controls)
local saved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(saved)
assert(not scene.bridge.stride.playing)
owner.engineHandlers.onFrame(.02);assert(scene.bridge.stride.playing and not controls)
done=true;owner.engineHandlers.onFrame(.02)
assert(not owner.interface.isUsingChair() and controls and messages[#messages].move=='release')
print('PASS actual chair completed-rise handoff, stale cue, deferred floor move, exit stride/current load and control release')

-- Loading on the same support must not queue another capsule move while
-- the saved stride is waiting for its first native playback frame.
owner,scene=seated()
local stride={playing=true,group='requiemstridechairfront35',point=.75}
scene.phase,scene.pose,scene.armed='step',false,true
scene.bridge={stride=stride}
scene.anchor,scene.fit.anchor,scene.fit.seat=actor.position,actor.position,actor.position
motion.clear=function()return true end
step.loseSupport=function()return true end
local sampled=false
step.alignSupportedStride=function(_,bridge,_,_,_,_,ready)
    assert(bridge.stride==stride and stride.point==.75)
    sampled=true
    return ready
end
owner.engineHandlers.onLoad(owner.engineHandlers.onSave())
assert(not stride.playing)
local sent=#messages
for _=1,20 do
    owner.engineHandlers.onFrame(.02)
    if scene.phase=='step' then break end
end
assert(sampled and scene.phase=='step' and scene.armed)
for i=sent+1,#messages do assert(messages[i].move~='place') end
print('PASS current chair step resumes its fitted ray after rechecking the saved support')

-- Choose the clothing pose once at reservation time. A dress only has fitted
-- clips for the ordinary female rig and some cushion heights.
local worn,male,beast,hasClip
local actorType=package.loaded['openmw.types'].Actor
actorType.EQUIPMENT_SLOT={Skirt=8,Robe=9}
actorType.getEquipment=function(_,slot)
    assert(slot==actorType.EQUIPMENT_SLOT.Skirt or slot==actorType.EQUIPMENT_SLOT.Robe)
    local isRobe=worn and (worn:match('_robe$') or worn=='common_robe_04')
    if worn and slot==(isRobe and actorType.EQUIPMENT_SLOT.Robe or actorType.EQUIPMENT_SLOT.Skirt) then
        return {recordId=worn}
    end
end
NPC.record=function()return {race='test',isMale=male} end
NPC.races={records={test={}}}
motion.dressCushionGroup=function()return 'requiemcushionsidefold15' end
package.loaded['openmw.animation'].hasGroup=function(_,group)
    assert(group=='requiemcushionsidefold15');return hasClip
end
for _,case in ipairs({
    {'cushion','req_ahem_robert_linen',false,false,true,true},
    {'cushion','req_ahem_robert_wrap',false,false,true,true},
    {'cushion','req_ash_wise_robe',false,false,true,true},
    {'cushion','req_mab_seer_robe',false,false,true,true},
    {'cushion','common_robe_04',false,false,true,false},
    {'cushion','req_mab_seer_robe',true,false,true,false},
    {'cushion','common_skirt_01',false,false,true,false},
    {'cushion',false,false,false,true,false},
    {'cushion','req_ahem_robert_wrap',true,false,true,false},
    {'cushion','req_ahem_robert_linen',false,true,true,false},
    {'cushion','req_ahem_robert_linen',false,false,false,false},
    {'bench','req_ahem_robert_linen',false,false,true,false},
}) do
    fit.kind,worn,male,beast,hasClip=unpack(case)
    NPC.races.records.test.isBeast=beast
    owner,scene=seated()
    assert((scene.fit.cushionGroup=='requiemcushionsidefold15')==case[6])
    local saved=owner.engineHandlers.onSave()
    worn=false
    owner.engineHandlers.onLoad(saved)
    local restored=owner.engineHandlers.onSave().scene
    assert((restored.fit.cushionGroup=='requiemcushionsidefold15')==case[6])
end
print('PASS cushion pose selection by dress, rig, available height and seat kind')
