-- Native bed scripts need at least one gameplay frame and can open Rest later.
-- Check the order of widget restoration relative to removing the admitted mode.
local cfg=require('scripts.Requiem.balance_config').nightRest
local now,mode,ready,controls,callback=0,nil,true,true,nil
local operations={}
local nativeDisabled=false
local restAllowed=true
local met={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},met)end
met.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
met.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
met.__mul=function(a,k)return vec(a.x*k,a.y*k,a.z*k)end
met.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
local function noop()end
local bed={cell='tavern',position=vec(20,0,0)}
function bed:isValid()return true end
local moved={}

package.loaded['openmw.self']={cell=bed.cell,position=vec(0,0,0),getBoundingBox=function()return {center=vec(0,0,0)}end}
package.loaded['openmw.core']={getRealTime=function()return now end,getSimulationTime=function()return now end,isWorldPaused=function()return false end,
    getGMST=function()return 192 end,
    sendGlobalEvent=function(_,d)table.insert(moved,d.move)end,l10n=function()return function(k)return k end end}
package.loaded['openmw.types']={Activator={record=function()return {name='Bed'}end},Player={CONTROL_SWITCH={Controls='Controls'},
    isCharGenFinished=function()return ready end,getControlSwitch=function()return controls end,setControlSwitch=noop},Actor={isDead=function()return false end}}
package.loaded['openmw.interfaces']={UI={MODE={Rest='Rest'},WINDOW={WaitDialog='WaitDialog'},
    getMode=function()return mode end,removeMode=function()table.insert(operations,'close') end},
    Combat={addOnHitHandler=function()end},RequiemPropertyRest={check=function()return restAllowed end,cancel=noop}}
package.loaded['openmw.ui']={_setWindowDisabled=function(w,v)
    assert(w=='WaitDialog');nativeDisabled=v;table.insert(operations,v and 'hide' or 'show')
end}
package.loaded['openmw.storage']={globalSection=function()
    return {subscribe=function(_,f)callback=f end}
end}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.nearby']={COLLISION_TYPE={World=1,Door=2},castRay=function()return {hit=false}end}
package.loaded['openmw.input']={ACTION={Rest=1}}
package.loaded['scripts.Requiem.bed_motion']={playerBed=function(b)return b==bed end}
package.loaded['scripts.Requiem.bed_approach']={choose=function()return nil end,settleTurn=function()return true end}
package.loaded['scripts.Requiem.debug_log']={}
local stillBlocked=false
package.loaded['openmw.util']={vector3=vec,vector2=vec}
package.loaded['openmw.animation']={hasGroup=function(_,g)return g~='requiemchairstep4' end}
package.loaded['openmw.camera']=setmetatable({MODE={Static=1},getMode=function()return 1 end},{__index=function()return noop end})
package.loaded['scripts.Requiem.character_preview_camera']={capture=function()return {} end,lease=noop,restore=noop}
local motion=package.loaded['scripts.Requiem.bed_motion']
motion.anchor=function()return bed.position end
motion.surface=motion.anchor
local sleepRolls=0
motion.group=function(_,_,_,_,variant)return 'requiembedsouth'..(variant==2 and 'sleep2'or'')end
motion.pickSleepVariant=function()sleepRolls=sleepRolls+1;return 2 end
motion.frame=function()return setmetatable({},{__mul=function(_,v)return v end})end
motion.atEntry=function()return not stillBlocked end
local approach=package.loaded['scripts.Requiem.bed_approach']
approach.shortcut=function()return {north=false,fit={}}end
approach.stop=noop
package.loaded['scripts.Requiem.world_focus']={withinReach=function(point)return point:length()<=192 end}
local player=dofile('scripts/Requiem/bed_player.lua')
assert(not player.interface.describe(bed,vec(193,0,0)), 'bed interaction reach extended')
local bedTitle,bedTooFar=player.interface.describe(bed,vec(193,0,0),true)
assert(bedTitle=='Bed' and bedTooFar, 'out-of-range bed descriptor vanished')
controls=false;assert(not player.interface.describe(bed,vec(193,0,0),true), 'bed preview bypassed control gate');controls=true
assert(not player.interface.isUsingBed(),'No resource suppression before an admitted furniture scene')
local function signal()callback(nil,'bed')end
local function expect(s)assert(table.concat(operations,',')==s,table.concat(operations,','));operations={} end
signal();expect('hide');restAllowed=false;mode='Rest'
player.eventHandlers.UiModeChanged({newMode=mode,arg=bed});expect('show')
assert(not player.interface.isUsingBed(),'denied rest cannot start a furniture scene')
restAllowed=true;mode=nil
signal();expect('hide')
for i=1,4 do now=now+.02;player.engineHandlers.onFrame(.02) end
expect('')
mode='Rest';player.eventHandlers.UiModeChanged({newMode=mode,arg=bed});expect('close,show')
assert(player.interface.isUsingBed(),'The shared HUD reader sees the whole admitted scene, including entry')
-- screenshot175: native Rest shows its progress window first, then the hours
-- dialog's onOpen hides it. Masking that dialog while already in a bed leaves
-- an empty progress shell. Exercise the real permission reply and bed owner.
do
    local I=package.loaded['openmw.interfaces']
    local core=package.loaded['openmw.core']
    local oldSend,oldAdd,oldRest,oldBed=core.sendGlobalEvent,I.UI.addMode,I.RequiemPropertyRest,I.RequiemBed
    local request,chooserVisible,progressVisible
    core.sendGlobalEvent=function(name,data)
        assert(name=='RequiemPropertyRestCheck');request=data
    end
    I.RequiemBed=player.interface
    I.UI.addMode=function(m,options)
        assert(m=='Rest' and options.target==bed);mode=m
        progressVisible=true -- native GuiModeState: ProgressBar before WaitDialog
        chooserVisible=not nativeDisabled
        if chooserVisible then progressVisible=false end -- WaitDialog::onOpen
    end
    local permission=dofile('scripts/Requiem/property_rest_player.lua')
    I.RequiemPropertyRest=permission.interface
    assert(not permission.interface.check(bed))
    mode=nil;permission.eventHandlers.UiModeChanged({oldMode='Rest'})
    permission.eventHandlers.RequiemPropertyRestResult({token=request.token,allowed=true})
    player.eventHandlers.UiModeChanged({newMode='Rest',arg=bed})
    assert(chooserVisible and not progressVisible,'approved bed Rest leaves an empty native progress shell')
    expect('close')
    core.sendGlobalEvent,I.UI.addMode,I.RequiemPropertyRest,I.RequiemBed=oldSend,oldAdd,oldRest,oldBed
end
mode=nil;player.engineHandlers.onFrame(.02);player.engineHandlers.onFrame(.02)
assert(table.concat(moved,',')=='stage,enter')
player.eventHandlers.RequiemBedRefused({bed=bed})
assert(not player.interface.isUsingBed(),'Refusal clears furniture HUD suppression')
-- If physics moves the actor away from a staged landing, mount directly.
signal();mode='Rest';player.eventHandlers.UiModeChanged({newMode=mode,arg=bed})
mode=nil;stillBlocked=true;player.engineHandlers.onFrame(.02)
player.engineHandlers.onFrame(cfg.placementTimeoutSeconds)
assert(table.concat(moved,',')=='stage,enter,stage,mount')
player.eventHandlers.RequiemBedRefused({bed=bed});expect('hide,close,show')
-- An unrelated targetless Wait remains visible. A native refusal times out.
mode=nil;signal();player.engineHandlers.onInputAction(1);expect('hide,show')
mode='Rest';player.eventHandlers.UiModeChanged({newMode=mode});expect('')
mode=nil;signal();now=now+cfg.restMenuTimeoutSeconds;player.engineHandlers.onFrame(0);expect('hide,show')
signal();player.engineHandlers.onLoad(nil);expect('hide,show')
ready=false;signal();ready=true;controls=false;signal();expect('')
player.interface.prepareAdmission({cell=bed.cell});expect('') -- unsupported/native-only bed
print('PASS: bed admission, delayed MWScript, refusal, ordinary Wait, load and control/chargen gates')

-- With the standing-pose asset present the owner must arm the pose before
-- OpenMW commits the move. Loading during a stride retains the caller's
-- phase and never opens the hours menu on the spot.
local actor=package.loaded['openmw.self']
local A=package.loaded['openmw.animation']
local U=package.loaded['openmw.util']
local rot={getYaw=function()return 0 end}
rot.inverse=function()return rot end
setmetatable(rot,{__mul=function(_,v)return v end})
met.__div=function(a,k)return a*(1/k)end
U.normalizeAngle=function(a)return a end
U.clamp=function(a,lo,hi)return math.max(lo,math.min(hi,a))end
actor.controls={};actor.rotation=rot
local aisle=vec(0,0,0)
motion.facing=function()return rot end
motion.aisle=function()return aisle end
motion.actorScales=function()return 1,1 end
motion.inColumn=function(_,_,a)return a.position==bed.position end
local supportReady,observedContact,supportRise=false,0,0
motion.standingKey=function(_,_,_,_,contact)
    if contact==5 then return vec(11,0,5),'requiemstridebed15' end
    return vec(11,0,supportRise),'requiemstridebed16'
end
motion.refine=function(_,_,a)
    if a.position~=bed.position then return false end
    return supportReady,observedContact
end
package.loaded['openmw.types'].Actor.getPathfindingAgentBounds=function()return {halfExtents=vec(20,20,50)}end
package.loaded['openmw.types'].Actor.getWalkSpeed=function()return 166 end
local pose,point,speed,plays=nil,0,1,0
local span=1
A.getCompletion=function(_,g)if g==pose then return point end end
A.getTextKeyTime=function()return 0 end
A.getCurrentTime=function()return point*span end
A.setSpeed=function(_,_,v)speed=v end
A.hasAnimation=function()return true end
A.hasGroup=function()return true end
A.isPlaying=function(_,g)return pose==g end
A.PRIORITY={Scripted=13}
A.cancel=function()pose=nil end
package.loaded['openmw.interfaces'].AnimationController={playBlendedAnimation=function(g,opts)
 local ray=opts.stopKey and opts.stopKey:match('^e(%d+)$');span=ray and 2*tonumber(ray)+2 or 1
 pose,point,speed=g,opts.startPoint,opts.speed;plays=plays+1 end}
approach.choose=function()return {north=false,fit={}}end
approach.step=function()return 'arrived' end
local moves={}
package.loaded['openmw.core'].sendGlobalEvent=function(_,d)moves[#moves+1]=d end
ready,controls,mode,stillBlocked=true,true,'Rest',false
player.eventHandlers.UiModeChanged({newMode=mode,arg=bed});mode=nil
local function frame()player.engineHandlers.onFrame(.02)end
frame();frame();frame()
local claim=assert(moves[1]);assert(claim.move=='enter' and claim.matchPose)
frame();assert(not pose)
player.eventHandlers.RequiemBedWillPlace({bed=bed,token=claim.token+1,root=bed.position});assert(not pose)
player.eventHandlers.RequiemBedWillPlace({bed=bed,token=claim.token,root=bed.position})
assert(pose:match('^requiemchairstepbed%d+$') and actor.position~=bed.position)
local preCommitPlays=plays
now=now+.02;frame();assert(plays==preCommitPlays,'pending PLAYER transfer must retain its old-world pose')
actor.position=bed.position;player.engineHandlers.onTeleported()
assert(plays==preCommitPlays+1,'PLAYER teleport must match the pose before rendering')
frame()
local saved=player.engineHandlers.onSave()
assert(saved.phase=='placing' and not moves[2] and saved.bridge.probing)
assert(pose=='requiemstridebed16' and speed==0 and saved.bridge.stride.pace)
local startingPlays=plays
supportRise=1
frame()
assert(plays==startingPlays,'vertical settling within the same tier must not restart the step')
supportRise=0
assert(speed>0,'bedside step accelerates from rest')
point=point+2/(64*span) -- two units already played before losing the first support
observedContact=nil
frame()
assert(not saved.bridge.stride and pose:match('^requiemchairstep') and not moves[2])
assert(math.abs(saved.bridge.from.x-2)<.001,'lost support must keep the travelled distance')
observedContact=5
frame()
assert(pose=='requiemstridebed15' and saved.bridge.probing)
observedContact=0
frame()
assert(pose=='requiemstridebed16' and math.abs(saved.bridge.from.x-2)<.001,'changed support uses its real tier')
frame()
mode='Inventory';frame();assert(speed==0);mode=nil
player.engineHandlers.onLoad(saved);pose=nil;frame()
assert(saved.phase=='placing' and saved.bridge.probing and pose=='requiemstridebed16')
local provisionalPlays=plays
supportReady=true;frame()
assert(saved.phase=='step' and moves[2].move=='aligned' and plays==provisionalPlays,'carry the playing stride through confirmation')
assert(saved.sleepVariant==2 and saved.group:find('sleep2',1,true),'PLAYER keeps the chosen sleep style')
local rollsBeforeLoad=sleepRolls
point=point+speed*.02/span
frame()
local count=plays
for _=1,5 do frame() end
assert(plays==count and saved.bridge.stride.point==point)
mode='Interface';frame();assert(speed==0);mode=nil;frame();assert(speed>0)
local checkpoint=point
player.engineHandlers.onLoad(saved);pose=nil
assert(sleepRolls==rollsBeforeLoad,'PLAYER current-state load must not reroll the pose')
assert(player.interface.isUsingBed(),'Current load preserves the existing furniture scene for the HUD reader')
frame();assert(pose=='requiemstridebed16' and point==checkpoint and plays==count+1)
local function reachBedsideStop(phase)
    point=1 -- a rounded native clock can arrive before the scheduled stop
    for _=1,100 do
        frame()
        if not player.interface.isUsingBed() or saved.phase~=phase then return end
    end
    error('bedside stride did not release at the end of its braking curve')
end
reachBedsideStop('step')
assert(pose==saved.group and not mode)
print('PASS: matched player bed entry, stale cue, physical commit and mid-stride save/load')

-- Input operates on the restored real owner and uses its normal rise clip.
do
    local I=package.loaded['openmw.interfaces']
    local input=package.loaded['openmw.input']
    local core=package.loaded['openmw.core']
    input.KEY={W=10,A=11,S=12,D=13,F=14}
    input.ACTION={Rest=1,Activate=2,MoveForward=3,MoveBackward=4,MoveLeft=5,MoveRight=6}
    I.UI.isHudVisible=function()return false end
    A.getCurrentTime=function()return 0 end
    A.getTextKeyTime=function(_,key)return key:find('stop',1,true) and 1 or 0 end
    local cancelled,paused=0,false
    core.isWorldPaused=function()return paused end
    I.RequiemPropertyRest.cancel=function()cancelled=cancelled+1 end
    local function resting()
        saved.phase='resting';saved.poseOwned=true;pose=saved.group;mode=nil
    end
    for _,key in ipairs({input.KEY.W,input.KEY.A,input.KEY.S,input.KEY.D})do
        resting();local before=plays;local c=cancelled
        player.engineHandlers.onKeyPress({code=key})
        assert(saved.phase=='rise' and plays==before+1 and cancelled==c+1)
        player.engineHandlers.onKeyPress({code=key})
        assert(plays==before+1,'held/repeat movement cannot restart rising')
    end
    for _,action in ipairs({3,4,5,6})do
        resting();player.engineHandlers.onInputAction(action);assert(saved.phase=='rise')
    end
    resting();mode='Inventory';player.engineHandlers.onKeyPress({code=input.KEY.W})
    assert(saved.phase=='resting','menu navigation cannot leave bed')
    mode=nil;paused=true;player.engineHandlers.onKeyPress({code=input.KEY.W})
    assert(saved.phase=='resting');paused=false
    player.engineHandlers.onKeyPress({code=input.KEY.F});assert(saved.phase=='resting')
    I.UI.addMode=function(m,options)assert(m=='Rest' and options.target==bed);mode=m end
    player.engineHandlers.onInputAction(input.ACTION.Rest)
    assert(saved.phase=='menu' and mode=='Rest','bed still opens sleeping hours')
    player.engineHandlers.onKeyPress({code=input.KEY.W});assert(saved.phase=='menu')
end
print('PASS: bed WASD/rebound movement rise, repeat/menu/pause guards, pending-rest cancellation and sleeping hours')
-- A completed rise must retain controls until the matched floor transfer and
-- exit stride finish, including a current save between those two operations.
mode=nil;saved.phase='rise';saved.elapsed=0;pose=saved.group;point=1;actor.position=bed.position
package.loaded['openmw.types'].Actor.isOnGround=function()return true end
frame();assert(saved.phase=='exit' and saved.bridge and moves[#moves].move=='exit' and moves[#moves].matchPose)
local exit=vec(0,0,-50)
player.eventHandlers.RequiemBedWillPlace({bed=bed,token=saved.token+1,root=exit,exiting=true})
assert(not saved.armed)
player.eventHandlers.RequiemBedWillPlace({bed=bed,token=saved.token,root=exit,exiting=true})
assert(saved.armed and actor.position~=exit)
frame();assert(player.interface.isUsingBed(),'do not release before the deferred move')
actor.position=exit;frame();assert(saved.bridge.stride.group=='requiemstridefloor0')
point=(1+point)/2;frame();local exitPoint=saved.bridge.stride.point
player.engineHandlers.onLoad(saved);pose=nil;frame()
assert(player.interface.isUsingBed() and pose=='requiemstridefloor0' and point==exitPoint)
reachBedsideStop('exit');assert(not player.interface.isUsingBed() and controls)
print('PASS actual player bed matched exit, stale cue, deferred commit, exit stride across load and control release')
