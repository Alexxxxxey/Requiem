-- Lite adds the keeper to the original town and leaves ordinary Balmora routes intact.
package.path='optional/requiem_cities_lite/?.lua;'..package.path
local plugin='Requiem_Cities_Lite.omwaddon'
local enabled=false
local core={contentFiles={has=function(file) return enabled and file==plugin end}}
core.getFormId=function(file,index) return file..':'..('%06x'):format(index) end
package.loaded['openmw.core']=core
local function loadBalmora()
    package.loaded['scripts.Requiem.settlements.balmora']=nil
    package.loaded['scripts.Requiem.settlement_schedule']=nil
    local schedule=require('scripts.Requiem.settlement_schedule')
    return schedule,schedule.get('balmora')
end
local _,base=loadBalmora()
enabled=true
local schedule,town=loadBalmora()
local house="balmora, guar keeper's cottage"
local keeperId=core.getFormId(plugin,0x101)
local keeper={cell={name='Balmora',isExterior=true,gridX=-3,gridY=-2},recordId='rqcity_balmora_guar_keeper'}
local world={getObjectByFormId=function(id) if id==keeperId then return keeper end end}
local row=assert(schedule.resident(keeper,world,core))
assert(#town.roster==#base.roster+1 and not base.places[house])
assert(schedule.townOf({name=house,isExterior=false})=='balmora')
assert(schedule.nextHop(town,'street',house).door==core.getFormId(plugin,0x102))
assert(schedule.nextHop(town,house,'street').door==core.getFormId(plugin,0x103))
for _,goal in ipairs({{7,'street','post'},{20,house,'chair'},{23,house,'bed'}}) do
    local place,action,target=town.goal(row,schedule.period(goal[1]),false,false,goal[1])
    assert(place==goal[2] and action==goal[3])
    if action=='bed' then assert(schedule.formId(core,target)==core.getFormId(plugin,0x104)) end
end
for id,original in pairs(base.residents) do
    local actual=assert(town.residents[id])
    assert(actual.bed==original.bed and actual.home==original.home and actual.seat==original.seat)
end
for _,edge in ipairs(base.links.street) do
    local found=false
    for _,other in ipairs(town.links.street) do
        if other.door==edge.door then
            assert(edge.to==other.to and edge.back==other.back)
            for i=1,3 do
                assert(edge.approach[i]==other.approach[i] and edge.landing[i]==other.landing[i])
            end
            found=true
        end
    end
    assert(found)
end
print('PASS Lite keeper bed, doors and daily schedule, original Balmora roster and street entrances')
