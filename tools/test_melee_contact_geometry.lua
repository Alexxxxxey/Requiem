-- Shared surface witnesses against independent physical boxes. A copied target
-- point is the only positional evidence available to the creature adapter.
local geometry=require('scripts.Requiem.melee_contact_geometry')
local function v(x,y,z) return {x=x,y=y,z=z or 0} end
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local function rayFraction(from,to,box)
    local low,high,inside=0,1,true
    for _,axis in ipairs({'x','y','z'}) do
        local minimum,maximum=box.center[axis]-box.half[axis],box.center[axis]+box.half[axis]
        inside=inside and from[axis]>minimum and from[axis]<maximum
        local delta=to[axis]-from[axis]
        if math.abs(delta)<1e-9 then
            if from[axis]<minimum or from[axis]>maximum then return nil end
        else
            local a,b=(minimum-from[axis])/delta,(maximum-from[axis])/delta
            if a>b then a,b=b,a end
            low,high=math.max(low,a),math.min(high,b)
            if low>high then return nil end
        end
    end
    if inside then return nil end
    return low
end
local function scenario()
    local f={queries={},walls={},navQueries=0}
    f.source={position=v(0,0,0),body={center=v(0,0,10),half=v(8,16,10)}}
    f.source.object=f.source
    f.source.visual={center=v(0,0,10),halfSize=v(8,16,10)}
    function f.source:getBoundingBox() return self.visual end
    -- Reading the player's body/position is forbidden even in first person.
    f.target=setmetatable({}, {__index=function(_,key)
        if key=='position' or key=='getBoundingBox' or key=='rotation' then error('target metadata read: '..key) end
    end})
    f.targetBody={center=v(0,100,40),half=v(20,20,40)}
    f.point=v(0,100,0)
    f.cfg={contactGeometry='surfaceGap',reach=32,contactHeightFractions={0.35,0.65}}
    f.util={vector3=v}
    f.nearby={}
    function f.nearby.castRay(from,to,options)
        f.queries[#f.queries+1]={from=from,to=to,ignore=options.ignore}
        if f.rayError then error('native ray error') end
        local candidates={{object=f.source,body=f.source.body},{object=f.target,body=f.targetBody}}
        for _,wall in ipairs(f.walls) do candidates[#candidates+1]=wall end
        local best,first=nil,math.huge
        for _,candidate in ipairs(candidates) do
            if options.ignore~=candidate.object then
                local fraction=rayFraction(from,to,candidate.body)
                if fraction and fraction<first then best,first=candidate.object,fraction end
            end
        end
        if not best then return {hit=false} end
        return {hit=true,hitObject=best,hitPos=v(from.x+(to.x-from.x)*first,
            from.y+(to.y-from.y)*first,from.z+(to.z-from.z)*first)}
    end
    function f.contact() return geometry.creatureContact(f.nearby,f.source,f.target,f.point,f.util,f.cfg) end
    return f
end

local f=scenario()
local contact,contactReason=f.contact()
assert(contact and contactReason==nil)
near(contact.gap,64);near(contact.sourceSurface.y,16);near(contact.targetSurface.y,80)
assert(contact.hitPos==contact.targetSurface and contact.gap>f.cfg.reach,
    'geometry applied reach itself and denied the far-gap witness needed for approach')
assert(#f.queries==4 and f.queries[1].ignore==f.source and f.queries[2].ignore==f.target)
near(f.queries[1].from.z,7);near(f.queries[3].from.z,13)
local first=contact.gap
f.source.visual.halfSize.x=1000;f.source.visual.halfSize.y=1000
near(assert(f.contact()).gap,first)
print('PASS: shared opposing physical surfaces supply far-gap/positions; render widths and player visual metadata grant no reach')

-- A different copied point cannot be silently replaced with the current target
-- location. Moving target metadata is deliberately unavailable in this model.
f=scenario();f.point=v(100,100,0)
local missing,reason=f.contact();assert(not missing and reason=='target-surface')
f.point=v(0,100,0);f.targetBody.center.y=180
missing,reason=f.contact();assert(not missing and reason=='target-surface')
print('PASS: copied/stale target point is honored without current-position homing')

f=scenario();f.walls={{object={},body={center=v(0,50,3),half=v(50,3,5)}}}
contact,contactReason=f.contact();assert(contact and not contactReason)
near(contact.gap,64);near(contact.hitPos.z,13)
print('PASS: one blocked configured sample cannot hide a valid higher physical-surface witness')

f=scenario();f.walls={{object={},body={center=v(0,50,20),half=v(50,3,20)}}}
missing,reason=f.contact();assert(not missing and reason=='target-surface')
f=scenario();f.targetBody.center.z=200
missing,reason=f.contact();assert(not missing and reason=='target-surface')
-- Even when roots belong to different levels and the height-shifted target ray
-- would otherwise connect, an intervening physical floor must reject the ray.
f=scenario();f.point.z=200;f.targetBody.center.z=240
f.walls={{object={},body={center=v(0,50,100),half=v(100,100,3)}}}
missing,reason=f.contact();assert(not missing and reason=='target-surface')
print('PASS: first collider, intervening wall and floor, and disjoint body heights deny contact')

f=scenario();f.rayError=true
missing,reason=f.contact();assert(not missing and reason=='ray-error')
for _,invalid in ipairs({0/0,math.huge,-math.huge}) do
    f=scenario();f.source.visual.center.z=invalid
    missing,reason=f.contact();assert(not missing and reason=='source-bounds' and #f.queries==0)
    f=scenario();f.point.z=invalid
    missing,reason=f.contact();assert(not missing and reason=='target-point' and #f.queries==0)
end
f=scenario();f.source.visual.halfSize.z=0
missing,reason=f.contact();assert(not missing and reason=='source-bounds')
f=scenario();f.cfg.contactHeightFractions={-1,0,1,2,0/0}
missing,reason=f.contact();assert(not missing and reason=='height-samples')
f=scenario();f.cfg.contactGeometry='bounds'
missing,reason=f.contact();assert(not missing and reason=='unsupported-geometry' and #f.queries==0)
print('PASS: malformed bounds, evidence, height config and native query errors fail closed')

-- Direct primitive retains the existing player's three-result failure contract,
-- including distinguishing a target first hit from the exact source reverse hit.
local source,target,blocker={},{},{}
local responses={}
local nearby={castRay=function()
    local result=table.remove(responses,1)
    if result=='error' then error('query') end
    return result
end}
local function sample(a,b) return geometry.surfaceGap(nearby,source,target,a or v(0,0,5),b or v(0,100,5)) end
responses={{hit=true,hitObject=target,hitPos=v(0,80,5)},
    {hit=true,hitObject=source,hitPos=v(0,16,5)}}
local gap,hitPos,why,witness=sample();near(gap,64);assert(hitPos.y==80 and not why and witness.sourceSurface.y==16)
responses={{hit=true,hitObject=blocker,hitPos=v(0,50,5)}}
gap,hitPos,why=sample();assert(not gap and not hitPos and why=='target-surface')
responses={{hit=true,hitObject=target,hitPos=v(0,80,5)},
    {hit=true,hitObject=blocker,hitPos=v(0,16,5)}}
gap,hitPos,why=sample();assert(not gap and not hitPos and why=='source-surface')
responses={'error'};gap,hitPos,why=sample();assert(not gap and not hitPos and why=='ray-error')
responses={{hit=true,hitObject=target,hitPos=v(0,80,5)},'error'}
gap,hitPos,why=sample();assert(not gap and not hitPos and why=='ray-error')
responses={{hit=true,hitObject=target,hitPos=v(0,0/0,5)}}
gap,hitPos,why=sample();assert(not gap and not hitPos and why=='ray-error')
responses={};gap,hitPos,why=sample(v(0,0/0,5));assert(not gap and not hitPos and why=='ray-error')
print('PASS: player primitive preserves target-surface/source-surface/ray-error outcomes and validates physical hit positions')
