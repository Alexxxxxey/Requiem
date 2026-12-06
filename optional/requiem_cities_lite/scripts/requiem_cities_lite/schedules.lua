-- Loaded by Requiem's day planner only when this native world addon is active.
local home = "balmora, guar keeper's cottage"
local function ref(n) return ('Requiem_Cities_Lite.omwaddon:%06x'):format(n) end
local outer, inner, bed = ref(0x102), ref(0x103), ref(0x104)
return {
    interiors = {[home]='balmora'},
    apply = function(town, data)
        if town ~= 'balmora' then return end
        data.places[home] = {cell=home, private=true, outer=outer, inner=inner}
        data.edges[#data.edges+1] = {'street',home,outer,inner,{-20404,-9084,404},{105,-2,-80}}
        data.residents[ref(0x101)] = {
            id='rqcity_balmora_guar_keeper', role='townCivilian',
            day='street', point={-20028,-8905,333}, home=home, bed=bed,
            evening=home, seat=ref(0x202), homeSeat=ref(0x202)
        }
    end
}
