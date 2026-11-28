-- Run with the optional addon visible and enabled, then with it disabled in a fresh registry.
package.path='optional/requiem_cities/?.lua;'..package.path
local active=true
local plugin='Requiem_Cities.omwaddon'
local core={contentFiles={has=function(file)return active and file==plugin end}}
core.getFormId=function(file,index) return file..':'..('%06x'):format(index) end
package.preload['openmw.core']=function() return core end
local room="balmora, guar keeper's cottage"
local inside={name=room,isExterior=false}
local street={name='Balmora',isExterior=true,gridX=-3,gridY=-2}
local keeper={cell=street,recordId='rqcity_balmora_guar_keeper'}
local keeperId=core.getFormId(plugin,0x101)
local api={getObjectByFormId=function(id) if id==keeperId then return keeper end end}
local schedule=require('scripts.Requiem.settlement_schedule')
local town=schedule.get('balmora')
local row=assert(schedule.resident(keeper,api,core))
assert(town.place(inside)==room)
assert(schedule.formId(core,123)==core.getFormId('Morrowind.esm',123))
assert(schedule.formId(core,row.bed)==core.getFormId(plugin,0x104))
assert(schedule.nextHop(town,'street',room).door==town.places[room].outer)
assert(schedule.nextHop(town,room,'street').door==town.places[room].inner)
for day=0,9 do
    for _,v in ipairs({{7,'street','post'},{20,room,'chair'},{23,room,'bed'}}) do
        local hour=day*24+v[1]
        local place,action=town.goal(row,schedule.period(hour),false,false,hour)
        assert(place==v[2] and action==v[3],row.id)
    end
end
local guild='balmora, guild of mages'
local function checkGuildDoors(plan, withSideExit)
    local entrances={[0xa0bb]=0xa3b6}
    if withSideExit then entrances[0x8027],entrances[0x802b]=0xde0f,0xa3b8 end
    for _,edge in ipairs(plan.links.street) do
        if edge.to==guild then
            assert(entrances[edge.door]==edge.back)
            entrances[edge.door]=nil
        end
    end
    assert(not next(entrances))
    local exits=plan.links[guild]
    assert(#exits==(withSideExit and 3 or 1))
    for _,edge in ipairs(exits) do
        assert(edge.to=='street' and (withSideExit or edge.door==0xa3b6))
    end
end
local fighters='balmora, guild of fighters'
assert(#town.links[fighters]==1 and town.links[fighters][1].door==0xdd8d)
assert(schedule.nextHop(town,'street',fighters).door==0x8029)
local eydis=town.residents[0x1081a]
assert(eydis.point[1]==480 and eydis.point[3]==-117)
assert(eydis.home==fighters and eydis.bed==core.getFormId(plugin,0x914))
assert(not eydis.factionBeds and not eydis.bedFaction and not eydis.preferredBunk)
assert(eydis.bedroomDoors[1][1]==core.getFormId(plugin,0x877))
assert(town.residents[0x1081e].bedroomDoors[1][1]==core.getFormId(plugin,0x87b))
checkGuildDoors(town,false)
assert(schedule.nextHop(town,'street',guild).approach[1]==-22323)
for actor=0x01081f,0x010825 do assert(not town.residents[actor]) end
assert(not town.places[guild].publicNight)
assert(not town.residents[0x05c451].factionBeds)
local lucky='balmora, lucky lockup'
assert(#town.places[lucky].commonRoomSeats==9)
assert(town.residents[0xa4cd].bed==core.getFormId(plugin,0x2493))
assert(town.residents[0x75c3d].bed==0xa4a2)
for _,edge in ipairs(town.links.street) do
    if edge.to==lucky then
        local p=edge.door==0xa0d7 and {279,-259,4} or {232,-217,260}
        local street=edge.door==0xa0d7 and {-22878,-16961,571} or {-22868,-16930,863}
        for i=1,3 do assert(edge.landing[i]==p[i] and edge.approach[i]==street[i]) end
    end
end
local shop='balmora, clagius clanler: outfitter'
assert(town.places[shop].counter[1]==196 and town.residents[0xa2b3].point[1]==307)
local clagius=town.residents[0xa2b3]
local quarters="balmora, outfitter's quarters"
assert(not town.places[quarters] and clagius.home==shop)
assert(clagius.bedroomDoors[1][1]==core.getFormId(plugin,0x1c20))
for day=0,9 do
    local hour=day*24+23
    local place,action,bed=town.goal(clagius,schedule.period(hour),false,false,hour)
    assert(place==shop and action=='bed' and bed==0x8489)
end
local arrivalByDoor={[0x1f06]=73,[0x7ff8]=768}
for _,edge in ipairs(town.links.street) do
    if edge.to==shop then assert(edge.landing[1]==arrivalByDoor[edge.door]) end
end
local function tavernApproaches(plan)
    local xs={}
    for _,edge in ipairs(plan.links.street) do
        if edge.to=='balmora, eight plates' then xs[edge.door]=edge.approach[1] end
    end
    return xs
end
local activeDoors=tavernApproaches(town)
assert(activeDoors[0x802c]==-22286 and activeDoors[0x802e]==-22304)
assert(town.residents[0xa292].point[2]==-12737)
for _,edge in ipairs(town.links.street) do
    if edge.to=='balmora, eight plates' then
        assert(edge.landing[1]==135 and edge.landing[3]==(edge.door==0x802e and 7 or -249))
    end
end
assert(town.residents[0x5c451].point[2]==790 and town.residents[0x149dc].point[2]==735)
local inn='balmora, eight plates'
local extraSeats=town.seatOptions(town.places[inn],town.places[inn].guestSeat)
assert(#extraSeats==22 and extraSeats[#extraSeats]=='Requiem_Cities.omwaddon:002024')
local count=#town.roster
local council='balmora, council club'
for _,id in ipairs({0x10826,0x10827,0x10828,0x10829,0x1082a,0x596fa}) do
    assert(not town.residents[id]) -- user deferred routes; native posts only
end
local clubEntry=schedule.nextHop(town,'street',council)
assert(clubEntry.door==0xa0d6 and clubEntry.landing[1]==640 and clubEntry.landing[3]==1)
-- Recreate the same module boundaries as a new game process.
active=false
for _,key in ipairs({'scripts.Requiem.settlements.balmora','scripts.Requiem.settlement_schedule'}) do
    package.loaded[key]=nil
end
schedule=require('scripts.Requiem.settlement_schedule')
assert(not schedule.townOf(inside) and not schedule.resident(keeper,api,core))
local baseTown=schedule.get('balmora')
assert(#baseTown.places[inn].commonRoomSeats==17)
assert(#baseTown.links[fighters]==3)
assert(baseTown.residents[0x1081a].point[3]==140 and baseTown.residents[0x1081a].factionBeds)
checkGuildDoors(baseTown,true)
local originalDoors=tavernApproaches(baseTown)
assert(originalDoors[0x802c]==-21774 and originalDoors[0x802e]==-21792)
assert(baseTown.residents[0xa292].point[2]==-12591)
assert(baseTown.residents[0xa2b3].point[1]==504 and baseTown.places[shop].counter[1]==456)
assert(baseTown.residents[0xa2b3].bed==0x8489 and not baseTown.places[quarters])
assert(#baseTown.roster==count+12 and not baseTown.residents[0x010824].bed)
assert(baseTown.residents[0x10826].seat==57101) -- disabled Cities retains original data
assert(#baseTown.residents[0x010822].factionBeds==4)
print('PASS: optional Cities home, resident, door and furniture sources, ten-day plans and disabled roster')
