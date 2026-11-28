-- Frozen ten-day reference from the planner before conversion to ordered packages.
-- Each digest covers all 29 placements every half-hour, with both weather and
-- lookout states. It includes destination, action, binding and appointment age.
local plan=require('scripts.Requiem.settlement_schedule')
local expected={2456925099,3051715514,113557123,2495337286,3273387986,
    3326056166,1987563362,3427341619,4261717466,2193478062}
local ids={}
for id in pairs(plan.residents) do ids[#ids+1]=id end
table.sort(ids)
local seen={}
for day=0,9 do
    local a,b=1,0 -- Adler-32, independently calculated from the old planner's TSV.
    for slot=0,47 do
        local hour=day*24+slot/2
        for _,storm in ipairs({false,true}) do
            for _,quest in ipairs({false,true}) do
                for _,id in ipairs(ids) do
                    local place,kind,target,age,package=plan.goal(plan.residents[id],plan.period(hour),quest,storm,hour)
                    seen[package]=true
                    -- Released office staff now spend the night in Arrille's public room.
                    -- Compare the old binding for these two intentional changes only.
                    if plan.period(hour)=='night' and (id==0x2a33a or id==0x1d354) then
                        assert(package=='nightShelter' and place=='tradehouse' and kind=='chair'
                            and target==plan.places.tradehouse.guestSeat)
                        place,target='office',plan.residents[id].seat
                    end
                    if type(target)=='table' then target=table.concat(target,',') end
                    local line=table.concat({hour,tostring(storm),tostring(quest),id,place,kind,
                        tostring(target),tostring(age)},'\t')..'\n'
                    for i=1,#line do a=(a+line:byte(i))%65521;b=(b+a)%65521 end
                end
            end
        end
    end
    assert(b*65536+a==expected[day+1],'baseline mismatch on day '..day)
end
local function packageFor(id,h,exempt)
    return select(5,plan.goal(plan.residents[id],plan.period(h),true,true,h,exempt))
end
for _,id in ipairs({0x1f7c2,0x2a339,0x2a33a,0x1d354}) do
    assert(packageFor(id,23,true)=='nativeQuest' and packageFor(id,23,false)~='nativeQuest')
end
assert(packageFor(0x1f7c4,23,false)=='lookout')
assert(packageFor(0x1f7c0,23,false)=='sleepAtHome')
assert(packageFor(0x2a330,23,false)=='native' and packageFor(0x2a334,7,false)=='native')
for _,stack in pairs(require('scripts.Requiem.seyda_neen_residents').rolePackages) do
    for _,name in ipairs(stack) do assert(seen[name],name) end
end
print('PASS 55,680 historical comparisons with the two revised overnight staff duties, every role package, lookout, departure and chargen overrides')
