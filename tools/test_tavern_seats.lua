local plan=require('scripts.Requiem.settlement_schedule')
local cfg=require('scripts.Requiem.balance_config').settlementSchedule
local room=plan.places.tradehouse
local options=plan.seatOptions(room,room.guestSeat)
assert(#options==8 and options[1]==room.guestSeat)
for _,favorite in ipairs(options) do
    local order=plan.seatOptions(room,favorite)
    local seen={}
    for _,id in ipairs(order) do assert(not seen[id]);seen[id]=true end
    assert(order[1]==favorite and #order==#options)
end
assert(not plan.seatOptions(room,0x50f90) and not plan.seatOptions(plan.places.fargoth,0x4e7e0))

local meta={}
local function point(x)return setmetatable({x=x,z=385},meta)end
meta.__sub=function(a,b)return point(a.x-b.x)end
meta.__index={length=function(v)return math.abs(v.x)end}
local cell={name=room.cell}
local self={cell=cell,position=point(0),isActive=function()return true end}
local seats={}
for _,id in ipairs(options) do
    seats[id]={id=id,position=point(0),cell=cell,owner={},enabled=true,isValid=function()return true end}
end
local time=0
local pending,seated,owner,release=nil,false,nil,false
local attempts={}
local chair={
    isUsingChair=function()return pending~=nil end,isSeated=function()return seated end,
    scheduleOwner=function()return owner end,
    useScheduledChair=function(obj,key)
        attempts[#attempts+1]=obj.id
        if obj.blocked then return false end -- no clear standing/sitting position
        assert(not pending)
        pending,owner=obj.id,key
        return true -- result of the furniture owner's queued claim comes later
    end,
    leaveScheduledChair=function()pending,owner,seated,release=nil,nil,false,true end,
}
local core={getFormId=function(_,id)return id end,getGameTime=function()return 11.5*3600 end,
    getSimulationTime=function()return time end}
package.loaded['openmw.self']=self
package.loaded['openmw.core']=core
package.loaded['openmw.nearby']={getObjectByFormId=function(id)return seats[id] end}
package.loaded['openmw.types']={Actor={canMove=function()return true end,isDead=function()return false end},
    Static={objectIsInstance=function()return true end}}
package.loaded['openmw.interfaces']={RequiemChair=chair,AI={isFleeing=function()return false end,
    forEachPackage=function()end}}
local controller=dofile('scripts/Requiem/settlement_schedule_actor.lua')
local h,e=controller.engineHandlers,controller.eventHandlers
local task={key='visit',kind='tavernSeat',source='tradehouse',seats=options,
    period='morning',day=0,landing=point(0)}
local function tick(dt)time=time+dt;h.onUpdate(dt)end
local function refuse()pending,owner=nil,nil end
e.RequiemSettlementTask(task)
assert(pending==options[1])
e.RequiemSettlementTask(task);assert(#attempts==1)
refuse() -- another occupant won the same chair, e.g. the player
h.onLoad(h.onSave())
seats[options[2]].enabled=false
seats[options[3]].owner.recordId='someone else'
seats[options[4]].cell={name='downstairs'}
seats[options[5]].blocked=true
tick(1)
assert(pending==options[6] and #attempts==3)
seated=true
tick(1);e.RequiemSettlementTask(task);assert(pending==options[6] and #attempts==3)
e.RequiemSettlementTask({key='duty',kind='shelter',source='tradehouse',period='morning',day=0})
assert(release and not pending)
-- Full room: try once per seat, pause, then take the first one freed.
for _,id in ipairs(options) do
    local s=seats[id]
    s.enabled,s.owner,s.cell,s.blocked=true,{},cell,false
end
e.RequiemSettlementTask(task)
for _,id in ipairs(options) do assert(pending==id);refuse();tick(1) end
local fullCount=#attempts
e.RequiemSettlementTask(task);tick(cfg.routeRetrySeconds-1)
assert(not pending and #attempts==fullCount)
tick(1);assert(pending==options[1])
print('PASS alternate tavern seats, reservation race, missing/private/blocked seats, repeat, current save and full room')
