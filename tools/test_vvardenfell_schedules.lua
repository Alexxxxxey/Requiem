-- Audit every base-game schedule, including repeatable rotation and actual graph hops.
local schedule=require('scripts.Requiem.settlement_schedule')
local index=require('scripts.Requiem.settlements.index')
local morvayn=schedule.get('ald_ruhn').residents[0x0204c8]
assert(morvayn.bed==0x0204d4 and morvayn.home==morvayn.day and not morvayn.uncertainHome)
for day=0,9 do
    local place,kind,bed=schedule.get('ald_ruhn').goal(morvayn,'night',false,false,day*24+23)
    assert(place==morvayn.home and kind=='bed' and bed==0x0204d4)
end
assert(not schedule.get('ald_ruhn').residents[0x0204c9].bed and not schedule.get('ald_ruhn').residents[0x0204ca].bed)
local towns={}
for _,name in pairs(index.grids) do towns[name]=true end
for cell,name in pairs(index.interiors) do
    assert(schedule.townOf({name=cell,isExterior=false})==name)
    towns[name]=true
end
for _,name in ipairs({'balmora','vivec','ebonheart','pelagiad','sadrith_mora','caldera_mining_settlement',
    'moonmoth_legion_fort','buckmoth_legion_fort','abaelun_mine','shulk_egg_mine',
    'urshilaku_camp','ahemmusa_camp','zainab_camp','erabenimsun_camp'}) do assert(towns[name],name) end
for _,name in ipairs({'Mournhold, Great Bazaar','Fort Frostmoth','Raven Rock, Mine'}) do
    assert(not schedule.townOf({name=name,isExterior=false}))
end
local count={towns=0,residents=0,protected=0,beds=0,private=0,shops=0,shopDoors=0,shopGuards=0,inns=0,doors=0,vary=0,posts=0}
local seen,usedBeds={},{}
for name in pairs(towns) do
    local town=schedule.get(name)
    count.towns=count.towns+1
    local reach,appointments={},{}
    local function route(from,to,passages)
        if from==to then return end
        local key=from..'/'..to..'/'..tostring(passages)
        if reach[key] then return end
        local path={}
        while from~=to do
            assert(not path[from],key);path[from]=true
            local edge=assert(schedule.nextHop(town,from,to,nil,passages),name..' '..key)
            assert(edge.to==to or edge.to=='street' or town.places[edge.to].transit or (passages and passages[edge.to]),key)
            from=edge.to
        end
        reach[key]=true
    end
    for k,site in pairs(town.places) do
        assert(town.place({name=site.cell,isExterior=false})==k)
        if site.private or site.shopOwner then
            assert(site.outer and site.inner and not site.publicNight and not site.transit)
            if site.private then count.private=count.private+1 else
                assert(site.shopOwner and not site.private)
                count.shops=count.shops+1
                local function checkDoor(entry)
                    local matched=false
                    for _,e in ipairs(town.links[entry.entryFrom]) do
                        if e.to==k and e.door==entry.outer and e.back==entry.inner then matched=true end
                    end
                    assert(matched,k);count.shopDoors=count.shopDoors+1
                end
                checkDoor(site)
                for _,entry in ipairs(site.additionalEntrances or {}) do checkDoor(entry) end
            end
        end
        if site.commonRoomSeats then assert(site.guestSeat and site.commonRoom);count.inns=count.inns+1 end
    end
    for from,links in pairs(town.links) do
        for _,e in ipairs(links) do
            local reciprocal=false
            for _,back in ipairs(town.links[e.to]) do
                if back.to==from and back.door==e.back and back.back==e.door then reciprocal=true;break end
            end
            assert(reciprocal)
            count.doors=count.doors+1
        end
    end
    local active={}
    for _,i in ipairs(town.roster) do active[i]=true end
    for i,row in pairs(town.residents) do
        assert(not seen[i]);seen[i]=name;count.residents=count.residents+1
        if row.role=='protected' or row.role=='intro' then count.protected=count.protected+1 end
        if row.role=='protected' then assert(not active[i]) end
        if name~='seyda_neen' and row.shiftPost then assert(town.residents[row.shiftPost].shiftPost==i) end
        if row.role=='watch' and town.places[row.day] and town.places[row.day].shopOwner then
            local post=assert(row.nightPost,row.day)
            assert(post.place~=row.day and not row.shiftPost)
            for _,h in ipairs({6,21.99,22,23.5,24,29.99,30}) do
                local period=schedule.period(h)
                local dest,kind,point=town.goal(row,period,false,true,h)
                assert(kind=='post' and dest==(period=='night' and post.place or row.day))
                assert(point==(period=='night' and post.point or row.point))
            end
            count.shopGuards=count.shopGuards+1
        end
        local available,activities={},{}
        for day=0,9 do for slot=0,47 do for _,wet in ipairs({false,true}) do
            local h=day*24+slot/2;local period=schedule.period(h)
            local dest,kind,target,_,pkg=town.goal(row,period,false,wet,h)
            assert(dest=='street' or town.places[dest],row.id)
            if row.role=='protected' then assert(kind=='native') end
            if row.role=='transport' then
                local nativeDay=period~='night' and row.nativeDay
                assert(dest==row.day and kind==(nativeDay and 'native' or 'post'))
            end
            if kind=='chair' then assert(type(target)=='number',row.id..' '..kind) end
            if kind=='bed' then
                assert(type(target)=='number' or (type(target)=='table' and type(target[1])=='number' and target[2]==2),row.id..' '..kind)
            end
            if kind=='bed' or kind=='pilot' then
                local bed=type(target)=='table' and table.concat(target,'/') or target or town.places[dest].bed
                if not usedBeds[bed] then usedBeds[bed]=i;count.beds=count.beds+1 end
                assert(usedBeds[bed]==i,row.id)
            end
            if kind=='shop' then assert(town.places[dest].counter and town.places[dest].vendor) end
            if not wet and (pkg=='shopVisit' or pkg=='tavernVisit') then
                local key=table.concat({h,pkg,dest},'/')
                assert(not appointments[key],key);appointments[key]=i
            end
            activities[dest..'/'..kind..'/'..(type(target)=='table' and table.concat(target,',') or tostring(target))]=true
            available[dest]=true
        end end end
        if row.role~='protected' and row.role~='intro' then
            if next(activities,next(activities)) then count.vary=count.vary+1 else count.posts=count.posts+1 end
        end
        for from in pairs(available) do
            route(row.day,from,row.homePassages)
            for dest in pairs(available) do route(from,dest,row.homePassages) end
        end
    end
end
local vivec=schedule.get('vivec')
local edge=assert(schedule.nextHop(vivec,'street','vivec, guild of mages'))
assert(edge.to~='vivec, guild of mages' and vivec.places[edge.to].transit)
assert(schedule.get('balmora').place({isExterior=true,gridX=11,gridY=16,name='Ahemmusa Camp'})==nil)
assert(count.residents>1500 and count.towns>50)
print(string.format('PASS %d territories, %d base placements (%d native), %d unique beds, %d private doors, %d shops with %d entrances and %d night guard posts, %d inns, %d reciprocal door pairs; ten days in fair/storm weather',
    count.towns,count.residents,count.protected,count.beds,count.private,count.shops,count.shopDoors,count.shopGuards,count.inns,count.doors/2))

print('Distinct goals in the ten-day sample',count.vary,'single duty or fallback',count.posts)
-- Switching cities halfway through a budgeted sweep discards the previous
-- cursor. No unrelated settlement is indexed or woken, even on reload.
local currentTown,probes='vivec',0
local player={cell={isExterior=true,name='Vivec',gridX=4,gridY=-11}}
local empty={getAll=function()return {}end}
local vacant={isValid=function()return false end}
local world={players={player},activeActors={},
    getObjectByFormId=function(i)
        assert(seen[i]==currentTown,'indexed a resident from '..tostring(seen[i]))
        probes=probes+1;return vacant
    end,
    getCellByName=function(k)assert(index.interiors[k]==currentTown);return empty end,
    getExteriorCell=function(x,y)assert(index.grids[x..','..y]==currentTown);return empty end}
package.loaded['openmw.core']={getFormId=function(_,i)return i end,getGameTime=function()return 23*3600 end,
    weather={getCurrent=function()return {name='Clear'}end}}
package.loaded['openmw.world']=world
package.loaded['openmw.util']={}
package.loaded['openmw.types']={NPC={},Door={},Lockable={}}
local engine=dofile('scripts/Requiem/settlement_schedule_global.lua').engineHandlers
engine.onUpdate(1)
assert(probes>0 and probes<=2*require('scripts.Requiem.balance_config').settlementSchedule.residentsPerFrame)
currentTown='urshilaku_camp';player.cell={name="Urshilaku Camp, Shara's Yurt"};probes=0
engine.onUpdate(.01);assert(probes>0)
engine.onLoad(engine.onSave());probes=0;engine.onUpdate(1);assert(probes>0)
currentTown=nil;player.cell={name='Mournhold, Great Bazaar'};probes=0;engine.onUpdate(1);assert(probes==0)
print('PASS bounded active-town sweep, mid-pass relocation, current save and expansion exclusion')

local patch=dofile('scripts/npcschedule/patches/requiem_vvardenfell.lua')
for city,indices in pairs({
    ebonheart={0x0241b2,0x0241b3,0x0241b4}, molag_mar={0x040034},
    tel_vos={0x04c2e5,0x04c1f8}, pelagiad={0x005989}, buckmoth_legion_fort={0x056364},
}) do
    local town=schedule.get(city)
    for _,index in ipairs(indices) do
        local row=town.residents[index]
        assert(row.role=='protected' and patch.data.EXEMPT_IDS[row.id],row.id)
    end
end
local telVos=schedule.get('tel_vos')
assert(telVos.residents[0x04c1fb].role=='townCivilian' and telVos.residents[0x04c1fc].role=='watch')
local pelagiad=schedule.get('pelagiad')
local ahnassi=pelagiad.residents[0x00be73]
assert(ahnassi.home=="pelagiad, ahnassi's house" and ahnassi.bed==0x0437d6 and patch.data.EXEMPT_IDS.ahnassi)
local entry=schedule.nextHop(pelagiad,'street',ahnassi.home)
assert(entry.door==ahnassi.keyedEntrance.door and entry.back==0x0437d5)
local function checkAhnassi(hour,native,invited,place,activity)
    local dest,kind=pelagiad.goal(ahnassi,schedule.period(hour),false,false,hour,native,nil,nil,invited)
    assert(dest==place and kind==activity)
end
for _,invited in ipairs({false,true}) do
    checkAhnassi(23,false,invited,ahnassi.home,'bed')
    checkAhnassi(23,true,invited,ahnassi.day,'native')
    checkAhnassi(7,false,invited,invited and ahnassi.home or ahnassi.day,'post')
end
assert(patch.contentFiles[1]=='Requiem.omwscripts' and patch.data.EXEMPT_IDS['dralosa athren'])
assert(not patch.data.EXEMPT_IDS['imperial guard'] and patch.data.EXEMPT_IDS['caius cosades'])
assert(patch.data.EXEMPT_IDS.thalestris and not patch.data.EXEMPT_IDS['ordinator stationary'])
