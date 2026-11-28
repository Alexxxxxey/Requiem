-- Drive the actual player presentation through native lanes and controlling inputs.
local cfg = require('scripts.Requiem.balance_config').alcohol.animation
local state = {lane='idle', yaw=0, stance=0, speed=130, view=2}
local controls = {movement=0, sideMovement=0}
local actor = {controls=controls, cell={id='test'}, rotation={getYaw=function() return state.yaw end}}
local current, options, starts = nil, nil, 0
local animations = {
    BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},
    BLEND_MASK={All=15,LowerBody=1}, PRIORITY={Movement=5,Hit=6},
    hasAnimation=function() return true end,
    hasGroup=function(_,n) return n ~= state.missing end,
    isPlaying=function(_,n) return n == current or n == state.lane end,
    cancel=function(_,n) assert(n == current); current=nil end,
    setSpeed=function(_,n,rate) assert(n == current); options.speed=rate end,
    getActiveGroup=function() return state.external or current or state.lane end,
}
local interfaces = {
    AnimationController={playBlendedAnimation=function(n,o) starts=starts+1; current,options=n,o end},
    RequiemChair={isUsingChair=function() return state.chair end},
    RequiemBed={isUsingBed=function() return state.bed end},
    RequiemMovement={isSprinting=function() return state.sprint end,isDodging=function() return state.dodge end},
}
local api = {
    ['openmw.self']=actor, ['openmw.animation']=animations, ['openmw.interfaces']=interfaces,
    ['openmw.camera']={MODE={FirstPerson=1},getMode=function() return state.view end},
    ['openmw.types']={Actor={STANCE={Nothing=0},getStance=function() return state.stance end,
        canMove=function() return not state.lock end, isDead=function() return state.dead end,
        isSwimming=function() return state.swim end, isOnGround=function() return not state.air end,
        activeEffects=function() return {getEffect=function() return {magnitude=state.levitate and 5 or 0} end} end,
        getCurrentSpeed=function() return state.speed end}},
    ['scripts.Requiem.native_knockout']={isActive=function() return state.knockout end},
}
local chunk=assert(loadfile('scripts/Requiem/intoxication_animation.lua'))
setfenv(chunk,setmetatable({require=function(n) return api[n] or require(n) end},{__index=_G}))
local motion=chunk()
local function tick(dt) motion.update(dt or 1/60) end
local function expect(name) assert(current==name, tostring(current)..' instead of '..tostring(name)) end
state.stance,state.lane=1,'requiemgroundidle'
tick();expect('requiemdrunkidle');assert(options.blendMask==animations.BLEND_MASK.LowerBody)
motion.reset();state.stance,state.lane=0,'idle'
controls.movement=0;tick();expect('requiemdrunkidle')
controls.movement=1;tick();expect('requiemfirststep')
current=nil;tick();expect('requiemdrunkwalk');assert(options.startPoint==5/90 and options.loops>1)
local before=starts;state.speed=90;tick();assert(starts==before and math.abs(options.speed-90/67.98)<.01)
controls.movement=-1;tick();expect('requiemdrunkwalkbackwards')
controls.run=true;tick();expect('requiemdrunkrunbackward')
controls.movement=1;tick();expect('requiemdrunkrunforward')
state.stance=1;tick();assert(options.blendMask==1)
state.stance=0;tick();assert(options.blendMask==15)
for _,test in ipairs({
    {0,false,'requiemdrunkturn'}, {1,false,'requiemdrunkwalkingturn'}, {-1,false,'requiembackwardwalkingturn'},
    {1,true,'requiemdrunkrunningleftturn'}, {-1,true,'requiemrunbackwardarcright'},
}) do
    for _,sign in ipairs({-1,1}) do
        motion.reset(); state.yaw=0; controls.movement,controls.run=test[1],test[2]; tick()
        for _=1,16 do state.yaw=state.yaw+sign*math.rad(3);tick() end
        local name=test[3]..(sign>0 and 'mirror' or '')
        expect(name);assert(options.loops==0)
        for _=1,5 do state.yaw=state.yaw-sign*math.rad(3);tick() end
        assert(current~=name,'reverse must interrupt finite turn')
    end
end
controls.movement,controls.run=0,false;motion.reset()
for _=1,cfg.idleIntervalSeconds do tick(1) end
expect('requiemdrunkidlevariation2')
current=nil;tick();expect('requiemdrunkidle')
for _=1,cfg.idleIntervalSeconds do tick(1) end
expect('requiemdrunkidlevariation')
current=nil;tick();expect('requiemdrunkidle')
for _,gate in ipairs({'bed','chair','lock','dead','swim','air','levitate','sprint','dodge','knockout'}) do
    state[gate]=true;tick();expect(nil);state[gate]=false;tick();expect('requiemdrunkidle')
end
for _,gate in ipairs({'sneak','jump'}) do
    controls[gate]=true;tick();expect(nil);controls[gate]=false;tick();expect('requiemdrunkidle')
end
controls.movement,controls.run=1,true;state.sprint=true
motion.update(1/60,true);expect('requiemdrunkrunforward')
state.external='requiemfastrun';motion.update(1/60,true);expect(nil)
controls.movement,controls.run=0,false;state.sprint=false
state.external='hit1';tick();expect(nil);state.external=nil;tick()
state.view=1;tick();expect(nil);state.view=2;tick();expect('requiemdrunkidle')
-- The eight keyboard directions use the native facing. A change of
-- lateral key within an oriented gait must keep the same stride clock.
for _,run in ipairs({false,true}) do
    local prefix=run and 'run' or 'walk'
    controls.run=run
    local forward=run and 'requiemdrunkrunforward' or 'requiemdrunkwalk'
    local back=run and 'requiemdrunkrunbackward' or 'requiemdrunkwalkbackwards'
    for _,side in ipairs({-1,1}) do
        controls.sideMovement=side
        state.lane=prefix..'forward';controls.movement=0;tick();expect(forward)
        local activeStarts=starts
        controls.movement=1;tick();expect(forward);assert(starts==activeStarts)
        state.lane=prefix..'back';controls.movement=-1;tick();expect(back)
        controls.sideMovement=0;tick();expect(back)
        controls.sideMovement=side;controls.movement=0
        state.lane=prefix..(side<0 and 'left' or 'right');tick()
        expect('requiemdrunk'..state.lane);assert(options.blendMask==15)
        activeStarts=starts;tick();assert(starts==activeStarts)
        state.stance=1;tick();expect(nil)
        state.stance=0;tick();expect('requiemdrunk'..state.lane)
    end
end
controls.run=true;controls.movement=-1;controls.sideMovement=-1
state.lane='requiemjogbackleft';tick();expect('requiemdrunkrunbackward')
controls.run=false;controls.movement=0;controls.sideMovement=0;state.lane='idle';tick()
controls.movement=1;state.missing='requiemfirststep';tick();expect('requiemdrunkwalk')
motion.reset();expect(nil)
print('PASS severe intoxication: both idle variations, eight sheathed directions, fixed-facing strafes, five turn pairs, step transition, loop speed, missing clip, armed mask and interruptions')
