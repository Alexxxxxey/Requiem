-- The real shared furniture owner must keep both tiers through concurrent
-- placement, current-save reload and the departure of either sleeper.
local function vector(x,y,z)
    local value={x=x,y=y,z=z}
    return setmetatable(value,{
        __add=function(a,b)return vector(a.x+b.x,a.y+b.y,a.z+b.z)end,
        __sub=function(a,b)return vector(a.x-b.x,a.y-b.y,a.z-b.z)end,
        __mul=function(a,b)
            if type(a)=='number' then return vector(a*b.x,a*b.y,a*b.z) end
            return vector(a.x*b,a.y*b,a.z*b)
        end,
        __index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end},
    })
end
local rotation=setmetatable({getYaw=function()return 0 end},{__mul=function(_,v)return v end})
local room={name='test'}
local clock=0
local function actor(name)
    return {id=name,enabled=true,cell=room,position=vector(500,500,0),
        isValid=function()return true end,sendEvent=function()end,
        teleport=function(self,cell,position)self.cell=cell;self.position=position end}
end
local lower,upper,visitor=actor('lower'),actor('upper'),actor('visitor')
local bed={id='bunk',recordId='bunk',enabled=true,cell=room,position=vector(0,0,0),
    rotation=rotation,isValid=function()return true end}
local model='f/furn_com_bunk_01.nif'
local world={players={},activeActors={lower,upper,visitor}}
package.loaded['openmw.world']=world
package.loaded['openmw.core']={getSimulationTime=function()return clock end}
package.loaded['openmw.util']={vector3=vector,transform={rotateZ=function()return rotation end}}
package.loaded['openmw.types']={Actor={isDead=function()return false end},
    Activator={objectIsInstance=function(o)return o==bed end,record=function()return {model=model}end},
    NPC={objectIsInstance=function()return true end},Player={objectIsInstance=function()return false end}}
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function()end}}
package.loaded['openmw.storage']={LIFE_TIME={Temporary=2},
    globalSection=function()return {setLifeTime=function()end} end}
local motion=require('scripts.Requiem.bed_motion')
for name,count in pairs({
    ['f/active_de_bed_03.nif']=2, ['f/active_de_bed_09.nif']=2,
    ['f/furn_com_bunk_01.nif']=2, ['f/furn_com_bunk_02.nif']=2,
    ['f/furn_com_bed_01.nif']=1,
}) do
    model,bed.recordId=name,name
    assert(motion.capacity(bed)==count,name)
end
-- Owned low-pillow copies use the same berth capacity, exact placement
-- direction and existing fine-height approach; no parallel furniture owner.
for name,count in pairs({
    ['requiem/furniture/beds/req_bed_pillow_com02.nif']=1,
    ['requiem/furniture/beds/req_bed_pillow_com06.nif']=1,
    ['requiem/furniture/beds/req_bed_pillow_de16_reverse.nif']=1,
    ['requiem/furniture/beds/req_bed_pillow_bunk01.nif']=2,
}) do
    model,bed.recordId=name,name
    assert(motion.capacity(bed)==count,name)
    assert(motion.group(false,bed,lower,{kind='bed',contact=0},2)=='requiembedsouthsleep2lowpillow',name)
    local _,key=motion.standingKey(bed,false,lower,{kind='bed',contact=-57.93})
    assert(key=='requiemstridebedpillow58','retain the existing fine-height stride')
end
-- The same owner chooses measured pillow support before the contact-height suffix.
for _,name in ipairs({'f/furn_com_bed_01.nif','f/furn_com_bed_06.nif'}) do
    model,bed.recordId=name,name
    assert(motion.group(false,bed,lower,{kind='bed',contact=0},2)=='requiembedsouthsleep2pillow')
    assert(motion.group(false,bed,lower,{kind='bed',contact=-57.93},1)=='requiembedsouthpillowup58')
    local point,stride=motion.standingKey(bed,false,lower,{kind='bed',contact=-57.93})
    assert(stride=='requiemstridebedpillow58' and math.abs(point.z-lower.position.z-10)<1e-6,'fine bed/stride endpoint must agree')
    local _,classic=motion.standingKey(bed,false,lower,{kind='bed',contact=-60})
    assert(classic=='requiemstridebed28','existing five-unit stride name remains an integer')
    assert(motion.group(true,bed,lower,{kind='highbed',contact=-5},1)=='requiemhighbednorthpillowup5')
end
model,bed.recordId='f/furn_com_bed_03.nif','flat-bed'
assert(motion.group(false,bed,lower,{kind='bed',contact=0},2)=='requiembedsouthsleep2')
model,bed.recordId='f/furn_com_bunk_01.nif','bunk'
local owner=dofile('scripts/Requiem/night_rest_global.lua')
local events=owner.eventHandlers
local function settle(who,tier,token)
    events.RequiemNightRestPlace({actor=who,bed=bed,assigned=true,move='settle',
        north=false,fit={berth=tier},token=token,matchPose=true})
end
assert(motion.capacity(bed)==2)
assert((motion.anchor(bed,false,{berth=2})-motion.anchor(bed,false)):length()>90)
settle(lower,1,'a')
settle(upper,2,'b')
assert(not owner.interface.available(bed,visitor,1))
assert(not owner.interface.available(bed,visitor,2))
assert(owner.interface.available(bed,lower,1) and owner.interface.available(bed,upper,2))
clock=1
owner.engineHandlers.onUpdate()
assert((lower.position-motion.anchor(bed,false,{berth=1})):length()==0)
assert((upper.position-motion.anchor(bed,false,{berth=2})):length()==0)
local saved=owner.engineHandlers.onSave()
assert(saved[bed.id].actor==lower and saved[motion.slotKey(bed,2)].actor==upper)
owner.engineHandlers.onLoad(saved)
settle(visitor,2,'third')
assert(owner.engineHandlers.onSave()[motion.slotKey(bed,2)].actor==upper)
events.RequiemNightRestPlace({actor=lower,bed=bed,assigned=true,move='exit',
    fit={berth=1},token='stale'})
assert(not owner.interface.available(bed,visitor,1))
events.RequiemNightRestPlace({actor=lower,bed=bed,assigned=true,move='exit',fit={berth=1},token='a'})
assert(owner.interface.available(bed,visitor,1))
assert(not owner.interface.available(bed,visitor,2))
assert(owner.engineHandlers.onSave()[motion.slotKey(bed,2)].actor==upper)
upper.enabled=false
world.activeActors={lower,visitor}
assert(owner.interface.available(bed,visitor,2))
print('PASS both bunk tiers, concurrent placement, per-tier availability, reload, stale release and independent vacancy')
