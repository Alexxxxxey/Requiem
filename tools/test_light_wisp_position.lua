-- Exercise the production PLAYER owner around a complete turn and in a low doorway.
local orb=require('scripts.Requiem.balance_config').magic.alteration.spells.requiem_alt_light.orb
local V={}
V.__index=V
local function vec(x,y,z) return setmetatable({x=x,y=y,z=z},V) end
function V.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function V.__sub(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
function V.__mul(a,n) return vec(a.x*n,a.y*n,a.z*n) end
function V.__eq(a,b) return a.x==b.x and a.y==b.y and a.z==b.z end
function V:length() return math.sqrt(self.x^2+self.y^2+self.z^2) end
function V:normalize() return self*(1/self:length()) end

local player={position=vec(100,200,300),cell={id='cave'},object={}}
player.object=player
local time, strength, wallDistance, sent, latest=0,30,nil,0,nil
package.loaded['openmw.self']=player
package.loaded['openmw.types']={Actor={
    activeEffects=function() return {getEffect=function(_,id)
        assert(id==orb.effectId); return {magnitude=strength}
    end} end,
    isDead=function() return false end,
    getPathfindingAgentBounds=function() return {halfExtents=vec(20,20,65)} end,
}}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.core']={getSimulationTime=function() return time end,
    sendGlobalEvent=function(name,data) assert(name=='RequiemLightWisp');sent=sent+1;latest=data end}
package.loaded['openmw.camera']={getTrackedPosition=function() return player.position+vec(0,0,124) end}
package.loaded['openmw.nearby']={castRay=function(head,dest,options)
    assert(options.ignore==player.object)
    if wallDistance then return {hit=true,hitPos=head+(dest-head):normalize()*wallDistance} end
    return {hit=false}
end}
local script=dofile('scripts/Requiem/light_wisp_player.lua')
local owner=script.engineHandlers
script.eventHandlers.RequiemActiveLightMarks({{key='light:A',expires=20,duration=60},{key='light:B',expires=4,duration=60}})
time=5
local marks=script.interface.getActiveStatuses()
assert(#marks==1 and marks[1].remaining==15 and marks[1].kind=='light' and marks[1].spellId=='requiem_alt_light_target')
owner.onLoad(nil)
assert(#script.interface.getActiveStatuses()==0)
local head=vec(0,0,124)
local function sample(t)
    time=t
    owner.onUpdate(0.1)
    return latest.position-player.position-head
end
local function close(a,b) return math.abs(a-b)<1e-6 end
for i,direction in ipairs({{1,0},{0,1},{-1,0},{0,-1},{1,0}}) do
    local offset=sample((i-1)*orb.orbitPeriod/4)
    assert(close(offset.x,orb.orbitRadius*direction[1]) and close(offset.y,orb.orbitRadius*direction[2]))
    assert(math.abs(offset.z-orb.aboveHead)<=orb.bobHeight+1e-6)
end
wallDistance=9
assert(close(sample(time):length(),wallDistance-orb.surfaceGap))
wallDistance=2
assert(close(sample(time):length(),0))
local before=sent
owner.onActive()
sample(time)
assert(sent==before+1)
strength=0
owner.onUpdate(0)
assert(latest.position)
owner.onUpdate(.1)
assert(not latest.position)
before=sent
owner.onUpdate(.1)
assert(sent==before)
strength,wallDistance=30,nil
local function advance(dt,velocity)
    time=time+dt
    player.position=player.position+velocity*dt
    owner.onUpdate(dt)
    local phase=2*math.pi*time/orb.orbitPeriod
    local bob=orb.bobHeight*math.sin(2*math.pi*time/orb.bobPeriod)
    local orbit=vec(orb.orbitRadius*math.cos(phase),orb.orbitRadius*math.sin(phase),orb.aboveHead+bob)
    return player.position+head+orbit-latest.position
end

for _,fps in ipairs({30,60,144}) do
    owner=dofile('scripts/Requiem/light_wisp_player.lua').engineHandlers
    time,player.position=0,vec(0,0,0)
    local dt=1/fps
    advance(dt,vec(0,0,0))
    local beforeRun=sent
    local lag
    for frame=1,fps do lag=advance(dt,vec(180,0,0)) end
    assert(sent-beforeRun==fps) -- every moving frame, even at 144 Hz
    assert(close(lag.x,180*orb.followSeconds*(1-math.exp(-1/orb.followSeconds))))
    local runningLag=lag.x
    -- Loading a current save during the chase preserves its springless return.
    local saved=owner.onSave()
    owner=dofile('scripts/Requiem/light_wisp_player.lua').engineHandlers
    owner.onLoad(saved)
    owner.onActive()
    for frame=1,fps do
        lag=advance(dt,vec(0,0,0))
        assert(close(lag.x,runningLag*math.exp(-frame*dt/orb.followSeconds)))
    end
    assert(lag.x<1)
    for frame=1,fps do lag=advance(dt,vec(-900,0,300)) end
    assert(close(lag.x,-orb.maxTrail) and close(lag.z,orb.maxVerticalTrail))
    player.cell={id='outside0',isExterior=true,worldSpaceId='world'}
    assert(advance(dt,vec(0,0,0)):length()<1e-6)
    for frame=1,fps do lag=advance(dt,vec(0,180,0)) end
    player.cell={id='outside1',isExterior=true,worldSpaceId='world'}
    assert(advance(dt,vec(0,180,0)).y>=lag.y) -- seamless exterior boundary
    wallDistance=9
    advance(dt,vec(0,180,0))
    assert(close((latest.position-player.position-head):length(),wallDistance-orb.surfaceGap))
    wallDistance=nil
    player.position=player.position+vec(900,0,0)
    assert(advance(dt,vec(0,0,0)):length()<1e-6)
    advance(dt,vec(180,0,0))
    owner.onTeleported()
    assert(advance(dt,vec(0,0,0)):length()<1e-6)
    player.cell={id='cave'}
end
print('PASS: orbit, frame-independent bounded trail and return, paused/load state, wall clearance, cell transitions and teleports')
