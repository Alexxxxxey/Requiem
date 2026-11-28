local reg=require('scripts.Requiem.settlement_schedule')
local finder=require('scripts.Requiem.settlement_shelter')
local function pos(x,y)return {x,y or 0,0}end
-- A hall reached through a gallery can be nearer than a direct tavern.
-- The two doors into that gallery have different interior landings.
local town={hasNightShelter=true,links={},places={inn={publicNight=true},temple={publicNight=true},
    gallery={transit=true},private={private=true},office={}}}
local function door(from,to,id,origin,landing)
    town.links[from]=town.links[from] or {}
    table.insert(town.links[from],{to=to,door=id,back=-id,approach=pos(origin),landing=pos(landing)})
end
door('street','inn',1,250,0)
door('street','gallery',2,10,1000)
door('street','gallery',3,80,0)
door('gallery','temple',4,20,0)
door('street','private',5,2,0)
door('private','inn',6,1,0)
local function choose(x,blocked)
    return finder.nearest(town,'street',pos(x),function(_,edge)return not blocked[edge.door]end)
end
local route=choose(0,{})
assert(route.place=='temple' and route.edge.door==3)
assert(choose(230,{}).place=='inn')
assert(choose(0,{[4]=true}).place=='inn') -- locked intermediate door
assert(choose(0,{[3]=true,[1]=true}).edge.door==2)
assert(not choose(0,{[4]=true,[1]=true})) -- no shortcut through a house
assert(finder.nearest(town,'temple',pos(10),function()error('already inside')end).place=='temple')
local catalog=require('scripts.Requiem.settlements.index')
local towns={};for _,name in pairs(catalog.grids)do towns[name]=true end
local halls,rooms,participants,territories,without=0,0,0,0,0
for name in pairs(towns) do
    local city=reg.get(name)
    if city.hasNightShelter then territories=territories+1 end
    for _,site in pairs(city.places)do
        if site.publicNight then
            halls=halls+1;assert(not site.private and not site.shopOwner and (not site.vendor or (name=='seyda_neen' and site==city.places.tradehouse)))
            if not site.guestSeat then rooms=rooms+1 end
        end
    end
    for _,row in pairs(city.residents)do
        local eligible=(row.role=='townCivilian' or row.role=='townMerchant' or row.role=='townStaff' or
            row.role=='visitor' or row.role=='staff' or row.role=='regular') and not row.home and not row.bed and not row.uncertainHome
        local place,kind,_,_,pkg=city.goal(row,'night',false,false,23)
        if row.preferredBunk then
            assert(pkg=='factionQuarters' and kind=='bed')
            if eligible and city.normalShelter(row) then
                assert(select(5,city.goal(row,'night',false,false,23,false,nil,function()end))=='nightShelter')
            end
        elseif eligible and city.normalShelter(row) then
            assert(pkg=='nightShelter' and city.places[place].publicNight and (kind=='chair' or kind=='shelter'),row.id)
            participants=participants+1
            assert(select(5,city.goal(row,'night',false,false,23,false,function()return nil end))~='nightShelter')
        else
            assert(pkg~='nightShelter',row.id)
            if eligible then without=without+1 end
        end
        assert(select(5,city.goal(row,'morning',false,false,6))~='nightShelter')
    end
end
-- Two guest places at the inn, one in the temple. A full room still admits
-- its own residents. En-route guests already occupy their places.
door('inn','street',-1,0,250)
town.guestLimits={inn=2,temple=1}
town.roster={1,2,3,4,5}
town.residents={{day='street'},{day='street'},{day='street'},{day='street'},{day='inn'}}
local saved={}
local book=finder.guestBook(town,0,saved)
local function claim(id,source,x,blocked)
    local route=book.find(id,source,pos(x),function(_,edge)return edge.door~=blocked end)
    book.set(id,{day=book.night,route=route})
    return route and route.place
end
assert(claim(1,'street',250)=='inn' and claim(2,'street',250)=='inn')
book=finder.guestBook(town,0,saved) -- reload with both guests on the way
assert(claim(2,'street',0)=='inn') -- holds the original destination across legs
assert(claim(3,'inn',0)=='temple') -- an evening visitor already inside must also book
assert(not claim(4,'street',0))
assert(claim(5,'inn',0)=='inn')
book.set(3,nil) -- releases a place on receiving a bed or leaving the schedule
assert(claim(1,'street',250,1)=='temple') -- blocked inn reallocates its incoming guest
assert(claim(4,'street',250)=='inn')
book=finder.guestBook(town,1,saved)
assert(claim(3,'street',250)=='inn') -- previous-night claims expire

local ebonheart=reg.get('ebonheart')
local balance=require('scripts.Requiem.balance_config').settlementSchedule
for place,limit in pairs(ebonheart.guestLimits) do
    assert(limit==balance.nightGuestLimits[ebonheart.places[place].cell])
end
assert(ebonheart.guestLimits['ebonheart, six fishes']>ebonheart.guestLimits['ebonheart, imperial chapels'])
local configured=0
for _,limit in pairs(balance.nightGuestLimits) do
    assert(type(limit)=='number' and limit>=0 and limit==math.floor(limit))
    configured=configured+1
end
assert(configured==halls)
print(string.format('PASS nearest open public room, alternate portals, closed doors, homes and duties; %d halls (%d without a guest seat), %d territories, %d eligible with shelter, %d without a route',halls,rooms,territories,participants,without))
