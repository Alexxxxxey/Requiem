-- Shared day planner. Each result names a place and either furniture or a post.
local seyda=require('scripts.Requiem.seyda_neen_residents')
local shelter=require('scripts.Requiem.settlement_shelter')
local directory=require('scripts.Requiem.settlements.index')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.settlementSchedule
local M,towns={},{}
local cities
local ok,engine=pcall(require,'openmw.core')
if ok and engine.contentFiles then
    if engine.contentFiles.has('Requiem_Cities_Lite.omwaddon') then
        cities=require('scripts.requiem_cities_lite.schedules')
    elseif engine.contentFiles.has('Requiem_Cities.omwaddon') then
        cities=require('scripts.requiem_cities.schedules')
    end
end

-- Vanilla bindings retain their numeric indexes. An optional placement names its owning file.
function M.formId(core,index)
    if type(index)=='number' then return core.getFormId('Morrowind.esm',index) end
    local file,hex=index:match('^(.+):(%x+)$')
    return core.getFormId(file,tonumber(hex,16))
end

local function referenceOrder(a,b)
    if type(a)==type(b) then return a<b end
    return type(a)=='number'
end
local seydaPlaces={}
for name,site in pairs(seyda.places) do seydaPlaces[site.cell]=name end

function M.townOf(cell)
    if not cell or not cell.name then return end
    if not cell.isExterior then
        local name=cell.name:lower()
        return directory.interiors[name] or (cities and cities.interiors[name])
    end
    if cell.gridX~=nil then return directory.grids[cell.gridX..','..cell.gridY] end
    if cell.name:lower()=='seyda neen' then return 'seyda_neen' end
end

function M.placeIn(town,cell)
    if M.townOf(cell)~=town then return end
    if cell.isExterior then return 'street' end
    local name=cell.name:lower()
    return town=='seyda_neen' and seydaPlaces[name] or name
end

function M.period(hours)
    local hour = hours % 24
    local rest = balance.nightRest
    if hour < rest.wakeHour then return 'night', math.floor(hours/24)-1, hour+24-rest.bedtimeHour end
    if hour >= rest.bedtimeHour then return 'night', math.floor(hours/24), hour-rest.bedtimeHour end
    if hour >= cfg.eveningHour then return 'evening', math.floor(hours/24), hour-cfg.eveningHour end
    if hour >= cfg.afternoonHour then return 'afternoon', math.floor(hours/24), hour-cfg.afternoonHour end
    return 'morning', math.floor(hours/24), hour-rest.wakeHour
end

local daylight={morning=true,afternoon=true}
local night={night=true}
local afternoon={afternoon=true}
local evening={evening=true}
local function native(row) return row.day,'native' end
local function daySeat(row)
    if row.seat then return row.day,'chair',row.seat end
end

local function appointmentAge(c,kind)
    local queue=c.queues and c.queues[kind]
    if not c.hour or not queue then return end
    local ordinal=0
    for n,visit in ipairs(cfg.visits) do
        if visit.kind==kind then
            -- Seyda Neen's five appointments share one authored calendar.
            -- Elsewhere each venue fills its own slots, once per visitor per day.
            local offset=c.town.sharedCalendar and n-1 or ordinal
            local age=c.hour-visit.hour
            if ordinal<queue.size and queue.order==(c.day+offset)%queue.size
                and age>=0 and age<cfg.visitHours then return age end
            ordinal=ordinal+1
        end
    end
end

-- A missing binding or an inapplicable appointment falls through to the next package.
local packages={
    native={goal=native},
    nativeDay={goal=function(row,c)
        if c.period~='night' then return native(row) end
    end},
    nativeRest={periods=night,goal=function(row)
        if row.nativeDay then return native(row) end
    end},
    nativeQuest={goal=function(row,c)
        if c.exempt then return native(row) end
    end},
    relocatedHome={goal=function(row,c)
        if c.relocated and c.period~='night' then return row.home,'post',row.questResidence.point end
    end},
    lookout={goal=function(row,c)
        if c.questScene then return 'street','quest' end
    end},
    sleepAtHome={periods=night,goal=function(row,c)
        local site=c.town.places[c.home]
        local bed=row.bed or (site and site.bed)
        if not bed then return end
        if row.bedRoutine then return c.home,row.bedRoutine end
        return c.home,'bed',row.bedBerth==2 and {bed,2} or bed
    end},
    factionQuarters={periods=night,goal=function(row,c)
        if not row.factionBeds then return end
        local bed,edge
        if c.findBunk then bed,edge=c.findBunk() else bed=row.preferredBunk end
        if bed then return bed[1],'bed',bed[3] and {bed[2],bed[3]} or bed[2],nil,edge end
    end},
    shelterAtHome={weather='storm',goal=function(row,c)
        if c.period=='night' or c.home=='street' then return end
        if row.seat and row.evening==c.home then return c.home,'chair',row.seat end
        return c.home,'shelter'
    end},
    nightShelter={periods=night,goal=function(row,c)
        if row.home or row.bed or row.uncertainHome then return end
        local route
        if c.findShelter then route=c.findShelter() else route=c.town.normalShelter(row) end
        if not route then return end
        local site=c.town.places[route.place]
        local seat=(row.evening or row.day)==route.place and row.seat or site.guestSeat
        return route.place,seat and 'chair' or 'shelter',seat,nil,route.edge
    end},
    visitInn={goal=function(row,c)
        if (c.storm and c.period~='night') or c.period=='evening' then return 'tradehouse','chair',row.seat end
    end},
    shopVisit={periods=daylight,weather='fair',goal=function(row,c)
        local age=appointmentAge(c,'shop')
        local market=row.market or c.town.market
        if age and market then return market,'shop',c.town.places[market].counter,age end
    end},
    tavernVisit={periods=daylight,weather='fair',goal=function(row,c)
        local age=appointmentAge(c,'tavern')
        local inn=row.inn or c.town.inn
        if age and inn then return inn,'chair',c.town.places[inn].guestSeat,age end
    end},
    homeBreak={periods=daylight,weather='fair',goal=function(row,c)
        if not c.hour or not row.home then return end
        local start=cfg.homeBreakStarts[1+(c.order+c.day)%#cfg.homeBreakStarts]
        local elapsed=c.hour-start
        if elapsed>=0 and elapsed<cfg.homeBreakHours then
            local seat=row.homeSeat or row.seat
            if seat then return c.home,'chair',seat,elapsed end
            return c.home,'shelter',nil,elapsed
        end
    end},
    eveningAtHome={periods=evening,goal=function(row,c)
        if c.day and row.evening=='tradehouse' and row.homeSeat
            and (c.day+c.order)%cfg.eveningInnEveryDays~=0 then return c.home,'chair',row.homeSeat end
    end},
    eveningSeat={periods=evening,goal=function(row)
        if row.seat then return row.evening or row.day,'chair',row.seat end
    end},
    nightSeat={periods=night,goal=function(row)
        if row.seat then return row.evening or row.day,'chair',row.seat end
    end},
    afternoonSeat={periods=afternoon,goal=daySeat},
    afternoonOuting={periods=afternoon,weather='fair',goal=function(row,c)
        if row.afternoonPost then return 'street','post',c.town.residents[row.afternoonPost].point end
    end},
    nightWatch={periods=night,goal=function(row,c)
        if row.nightPost then return row.nightPost.place,'post',row.nightPost.point end
        local relief=c.town.residents[row.shiftPost]
        if relief then return relief.day,'post',relief.point end
        if row.shiftPoint then return row.day,'post',row.shiftPoint end
    end},
    publicOuting={periods=afternoon,weather='fair',goal=function(row,c)
        if row.socialPoint and c.day and (c.order+c.day)%cfg.publicOutingEveryDays==0 then
            return 'street','post',row.socialPoint
        end
    end},
    innShelter={weather='storm',goal=function(row,c)
        if row.day=='street' and not row.home and row.inn and c.period~='night' then
            return row.inn,'chair',c.town.places[row.inn].guestSeat
        end
    end},
    localRest={goal=function(row,c)
        if c.period=='morning' then return end
        if c.period=='afternoon' and c.order and c.hour then
            local start=cfg.homeBreakStarts[1+(c.day+c.order)%#cfg.homeBreakStarts]
            if c.hour<start or c.hour>=start+cfg.homeBreakHours then return end
        end
        if row.home and row.home~=row.day then return row.home,'shelter' end
        if row.breakPoint then return row.day,'post',row.breakPoint end
    end},
    nightBreak={periods=night,goal=function(row)
        if row.breakPoint then return row.day,'post',row.breakPoint end
    end},
    dayPost={goal=function(row) return row.day,'post',row.point end},
}

local roles=setmetatable({},{__index=seyda.rolePackages})
roles.townCivilian={'sleepAtHome','factionQuarters','nightShelter','nativeRest','shelterAtHome','innShelter','shopVisit','tavernVisit','homeBreak','publicOuting','eveningSeat','nightSeat','localRest','dayPost'}
roles.townStaff={'sleepAtHome','factionQuarters','nightShelter','nativeRest','eveningSeat','nightSeat','localRest','dayPost'}
roles.townMerchant={'sleepAtHome','factionQuarters','nightShelter','nativeRest','nightSeat','nightBreak','dayPost'}
roles.protected={'native'}
roles.transport={'dayPost'}

local function addEdge(town,a,b,door,back,approach,landing)
    town.links[a]=town.links[a] or {}
    table.insert(town.links[a],{to=b,door=door,back=back,approach=approach,landing=landing})
end

function M.get(name)
    if towns[name] then return towns[name] end
    local data=name=='seyda_neen' and seyda or require('scripts.Requiem.settlements.'..name)
    if cities then cities.apply(name,data) end
    local town=setmetatable({name=name,places=data.places,residents=data.residents,links={},roster={},
        grids=data.grids or {{-2,-9},{-2,-10}},byRecord={}},{__index=M})
    towns[name]=town
    if name=='seyda_neen' then
        town.market,town.inn,town.sharedCalendar='tradehouse','tradehouse',true
        town.places.tradehouse.vendor=0x50ed1
        for place,site in pairs(data.places) do
            local points=site.nightApproach or {}
            addEdge(town,'street',place,site.outer,site.inner,points[1],points[2])
            addEdge(town,place,'street',site.inner,site.outer,points[2],points[1])
        end
    else
        for _,edge in ipairs(data.edges) do
            addEdge(town,edge[1],edge[2],edge[3],edge[4],edge[5],edge[6])
            addEdge(town,edge[2],edge[1],edge[4],edge[3],edge[6],edge[5])
        end
    end
    town.guestLimits={}
    for place,site in pairs(data.places) do
        if site.publicNight then
            town.hasNightShelter=true
            town.guestLimits[place]=assert(cfg.nightGuestLimits[site.cell],site.cell)
        end
    end
    local normalRoutes={}
    town.normalShelter=function(row)
        if normalRoutes[row]==nil then
            normalRoutes[row]=shelter.nearest(town,row.day,row.point) or false
        end
        return normalRoutes[row]
    end
    local visitors,visitOrder,stacks={},{},{}
    for index,row in pairs(data.residents) do
        if row.role~='protected' then
            town.roster[#town.roster+1]=index
            local entries=town.byRecord[row.id] or {}
            entries[#entries+1]=index
            town.byRecord[row.id]=entries
        end
        local stack={}
        for _,pkg in ipairs(row.overrides or {}) do stack[#stack+1]=pkg end
        if row.nativeDay then stack[#stack+1]='nativeDay' end
        for _,pkg in ipairs(assert(roles[row.role],row.role)) do
            stack[#stack+1]=pkg
            if pkg=='shopVisit' then visitors[#visitors+1]=index end
        end
        stacks[row]=stack
    end
    table.sort(town.roster,referenceOrder)
    table.sort(visitors,referenceOrder)
    for n,index in ipairs(visitors) do visitOrder[data.residents[index]]=n-1 end
    local appointments={}
    for _,binding in ipairs({{'shop','market'},{'tavern','inn'}}) do
        local groups={}
        for _,index in ipairs(visitors) do
            local row=data.residents[index]
            local venue=row[binding[2]] or town[binding[2]]
            if venue then
                groups[venue]=groups[venue] or {}
                table.insert(groups[venue],row)
            end
        end
        for _,group in pairs(groups) do
            for n,row in ipairs(group) do
                appointments[row]=appointments[row] or {}
                appointments[row][binding[1]]={order=n-1,size=#group}
            end
        end
    end
    town.place=function(cell) return M.placeIn(name,cell) end
    town.goal=function(row,period,questScene,storm,hours,exempt,findShelter,findBunk,relocated)
        local context={period=period,storm=storm,questScene=questScene,exempt=exempt,relocated=relocated,home=row.home or row.day,
            hour=hours and hours%24,day=hours and math.floor(hours/24),order=visitOrder[row],town=town,queues=appointments[row],findShelter=findShelter,findBunk=findBunk}
        local weather=storm and 'storm' or 'fair'
        for _,key in ipairs(stacks[row]) do
            local pkg=packages[key]
            if (not pkg.periods or pkg.periods[period]) and (not pkg.weather or pkg.weather==weather) then
                local place,kind,target,age,edge=pkg.goal(row,context)
                if place then return place,kind,target,age,key,edge end
            end
        end
        error('No schedule package for '..row.id)
    end
    return town
end

-- Only the street and declared public corridors may be intermediate stops.
function M.nextHop(town,source,goal,passable,passages)
    local queue,first={source},{[source]=false}
    local cursor=1
    while cursor<=#queue do
        local from=queue[cursor]
        cursor=cursor+1
        for _,edge in ipairs(town.links[from] or {}) do
            local reachable=edge.to==goal or edge.to=='street' or town.places[edge.to].transit
                or (passages and passages[edge.to])
            if reachable and first[edge.to]==nil and (not passable or passable(from,edge)) then
                first[edge.to]=first[from] or edge
                if edge.to==goal then return first[edge.to] end
                queue[#queue+1]=edge.to
            end
        end
    end
end

function M.resident(actor,api,core)
    if not actor then return end
    local name=M.townOf(actor.cell)
    if not name and actor.cell then return end
    local town=M.get(name or 'seyda_neen')
    for _,index in ipairs(town.byRecord[actor.recordId] or {}) do
        api=api or require('openmw.nearby')
        if actor==api.getObjectByFormId(M.formId(core,index)) then return town.residents[index] end
    end
end

-- Only seats assigned to the public common room participate; the shop-floor
-- stool and household furniture keep their own bindings.
function M.seatOptions(site,preferred)
    for _,seat in ipairs(site.commonRoomSeats or {}) do
        if seat==preferred then
            local options={preferred}
            for _,other in ipairs(site.commonRoomSeats) do
                if other~=preferred then options[#options+1]=other end
            end
            return options
        end
    end
end

function M.shopClosed(actor,api,core)
    local row=M.resident(actor,api,core)
    return row~=nil and (row.role=='merchant' or row.closesShop==true)
        and M.period(core.getGameTime()/3600)=='night'
end

function M.lookoutReserved(quest, hours)
    if not quest or not quest.isRunning then return false end
    local v = quest.variables
    if v.outing == 1 then return true end
    return v.initialized == 1 and v.deposited == 0
        and hours >= v.due - cfg.lookoutLeadHours and hours < v.due + balance.fargothLookout.nightHours
end
return M.get('seyda_neen')
