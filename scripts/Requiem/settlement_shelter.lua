-- A state is an arrival at a particular portal. Two doors into the same
-- canton can be a long walk apart, so a cell name alone is not a distance.
local M={}
local function shortest(town,source,point,unusable,accept)
    local queue={{place=source,point=point,distance=0}}
    local best={}
    while #queue>0 do
        local nearest=1
        for i=2,#queue do
            if queue[i].distance<queue[nearest].distance then nearest=i end
        end
        local at=table.remove(queue,nearest)
        local site=town.places[at.place]
        if site and site.publicNight and (not accept or accept(at.place)) then return at end
        if not at.edge or (at.distance==best[at.edge.door] and (at.place=='street' or site.transit)) then
            for _,edge in ipairs(town.links[at.place] or {}) do
                local dest=town.places[edge.to]
                if edge.approach and not unusable[edge.door] and (edge.to=='street' or dest.transit or dest.publicNight)
                    and (not at.edge or at.edge.back~=edge.door) then
                    local p=edge.approach
                    local dx,dy,dz=p[1]-at.point[1],p[2]-at.point[2],p[3]-at.point[3]
                    local distance=at.distance+math.sqrt(dx*dx+dy*dy+dz*dz)
                    if not best[edge.door] or distance<best[edge.door] then
                        best[edge.door]=distance
                        queue[#queue+1]={place=edge.to,point=edge.landing,distance=distance,edge=edge,previous=at}
                    end
                end
            end
        end
    end
end

function M.nearest(town,source,point,passable,accept)
    if not source or not town.hasNightShelter then return end
    local blocked={}
    while true do
        local at=shortest(town,source,point,blocked,accept)
        if not at then return end
        local destination,first=at.place,nil
        while at.edge do
            first=at.edge
            if passable and not passable(at.previous.place,first) then
                blocked[first.door]=true
                break
            end
            at=at.previous
        end
        if not at.edge then return {place=destination,edge=first} end
    end
end

-- The saved route is the reservation, including while the guest is on the road.
-- Index only the current town and night. Rebuild once on return or load.
function M.guestBook(town,night,routes)
    local counts={}
    local function guestPlace(index,entry)
        local row=town.residents[index]
        if row and entry and entry.day==night and entry.route and entry.route.place~=row.day then
            return entry.route.place
        end
    end
    for _,index in ipairs(town.roster) do
        local place=guestPlace(index,routes[index])
        if place then counts[place]=(counts[place] or 0)+1 end
    end
    local book={town=town,night=night}
    function book.set(index,entry)
        local old=guestPlace(index,routes[index])
        local new=guestPlace(index,entry)
        if old~=new then
            if old then counts[old]=counts[old]-1 end
            if new then counts[new]=(counts[new] or 0)+1 end
        end
        routes[index]=entry
    end
    function book.find(index,source,point,passable)
        local row=town.residents[index]
        local reserved=guestPlace(index,routes[index])
        if reserved then
            local route=M.nearest(town,source,point,passable,function(place)return place==reserved end)
            if route then return route end
        end
        local function available(place)
            return row.day==place or (counts[place] or 0)<town.guestLimits[place]
        end
        for place in pairs(town.guestLimits) do
            if available(place) then return M.nearest(town,source,point,passable,available) end
        end
    end
    return book
end
return M
