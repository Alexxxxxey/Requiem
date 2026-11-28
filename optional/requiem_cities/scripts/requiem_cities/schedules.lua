-- Loaded by Requiem's day planner only when this native world addon is active.
local home = "balmora, guar keeper's cottage"
local function ref(n) return ('Requiem_Cities.omwaddon:%06x'):format(n) end
local outer, inner, bed = ref(0x102), ref(0x103), ref(0x104)
return {
    interiors = {[home]='balmora'},
    apply = function(town, data)
        if town ~= 'balmora' then return end
        local guild='balmora, guild of mages'
        local outfitter='balmora, clagius clanler: outfitter'
        local lucky='balmora, lucky lockup'
        local council='balmora, council club'
        -- Street travel uses the public ground-floor entrance.
        for i=#data.edges,1,-1 do
            local edge=data.edges[i]
            if edge[2]==guild then
                if edge[3]==0xa0bb then
                    edge[5],edge[6]={-22323,-14046,621},{-506,-495,-128}
                elseif edge[3]==0x8027 or edge[3]==0x802b then
                    table.remove(data.edges,i)
                end
            elseif edge[2]=='balmora, eight plates' then
                edge[5]={edge[5][1]-512,edge[5][2],edge[5][3]}
                if edge[3]==0x802c then edge[6]={135,441,-249} end
                if edge[3]==0x802e then edge[6]={135,435,7} end
            elseif edge[2]==lucky then
                edge[5]={edge[5][1]-704,edge[5][2]-64,edge[5][3]-40}
                edge[6]=edge[3]==0xa0d7 and {279,-259,4} or {232,-217,260}
            elseif edge[2]==council then
                edge[6]={640,64,1}
            elseif edge[2]==outfitter then
                if edge[3]==0x1f06 then edge[6]={73,414,-122} end
                if edge[3]==0x7ff8 then edge[6]={768,225,134} end
            elseif edge[2]=='balmora, guild of fighters' then
                if edge[3]==0x8029 then
                    edge[5],edge[6]={-22322,-13732,509},{253,192,-117}
                elseif edge[3]==0x8033 or edge[3]==0xa0ba then
                    table.remove(data.edges,i)
                end
            end
        end
        data.residents[0xa2aa].point={-24076,-16548,508}
        -- The guild leader receives visitors at the new reception table and
        -- has her own upstairs bed. Reuse the existing day/night planner.
        local fighters='balmora, guild of fighters'
        local eydis=data.residents[0x1081a]
        eydis.point,eydis.breakPoint={480,-15,-117},{480,-15,-117}
        eydis.home,eydis.bed=fighters,ref(0x914)
        eydis.factionBeds,eydis.bedFaction,eydis.preferredBunk=nil,nil,nil
        eydis.bedroomDoors={{ref(0x877),0}}
        data.residents[0x1081e].bedroomDoors={{ref(0x87b),0}}
        data.residents[0xa2aa].breakPoint={-22878,-16961,571}
        data.residents[0x1080d].breakPoint={-22868,-16930,863}
        local hall=data.places[lucky]
        hall.commonRoomSeats={}
        for i=0x2410,0x2418 do hall.commonRoomSeats[#hall.commonRoomSeats+1]=ref(i) end
        hall.guestSeat,hall.commonRoom,hall.counter=ref(0x2410),{76,-71,2},{384,-60,2}
        local posts={
            {0xa4cd,{394,107,2},0x2414}, {0xa4ce,{271,-62,2},0x2410},
            {0xa4cf,{-131,377,34},0x2411}, {0xa4d0,{-3,-113,2},0x2416},
            {0x75c3d,{309,-203,514},0x2418},
        }
        for _,post in ipairs(posts) do
            local actor=data.residents[post[1]]
            actor.point,actor.seat,actor.breakPoint=post[2],ref(post[3]),hall.commonRoom
        end
        data.residents[0xa4cd].bed=ref(0x2493)
        local innSeats=data.places['balmora, eight plates'].commonRoomSeats
        for _,id in ipairs({0x2015,0x2016,0x2018,0x2019,0x2024}) do
            innSeats[#innSeats+1]=ref(id)
        end
        data.residents[0xa292].point={-22143,-12737,526}
        data.places[outfitter].counter={196,444,-122}
        local clagius=data.residents[0xa2b3]
        clagius.point,clagius.breakPoint={307,559,-115},{104,474,-122}
        clagius.home,clagius.bed,clagius.homeSeat=outfitter,0x8489,ref(0x1c39)
        clagius.bedroomDoors={{ref(0x1c20),0}}
        -- Residents use their native stationary posts until schedules are authored.
        -- These personal and dormitory beds are reserved for guild residents.
        data.places[guild].publicNight=nil
        for actor=0x01081f,0x010825 do data.residents[actor]=nil end
        -- User deferred new Council Club NPC routes until the first in-game
        -- review. Native stationary posts replace the removed room/seat paths.
        for _,actor in ipairs({0x10826,0x10827,0x10828,0x10829,0x1082a,0x596fa}) do
            data.residents[actor]=nil
        end
        local itermerel=data.residents[0x05c451]
        itermerel.point={-232,790,-261}
        local dining=data.places['balmora, eight plates']
        dining.commonRoom,dining.counter={45,914,-261},{40,1082,-261}
        data.residents[0x1080f].point={30,1224,-261}
        data.residents[0x10810].point={60,540,-261}
        data.residents[0x10811].point={24,654,-261}
        data.residents[0x0149dc].point={196,735,-261}
        for _,id in ipairs({0x01080f,0x0149dc}) do
            data.residents[id].breakPoint={135,575,-261}
        end
        for _,id in ipairs({0x010811,0x05c451}) do
            data.residents[id].breakPoint={196,735,-261}
        end
        itermerel.factionBeds,itermerel.bedFaction=nil,nil
        data.places[home] = {cell=home, private=true, outer=outer, inner=inner}
        data.edges[#data.edges+1] = {'street',home,outer,inner,{-20404,-9084,404},{105,-2,-80}}
        data.residents[ref(0x101)] = {
            id='rqcity_balmora_guar_keeper', role='townCivilian',
            day='street', point={-20028,-8905,333}, home=home, bed=bed,
            evening=home, seat=ref(0x202), homeSeat=ref(0x202)
        }
    end
}
