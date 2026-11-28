-- Cold production imports and current-state behavior; not a native heap test.
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local configName='scripts.Requiem.balance_config'
package.loaded[configName]=nil
local allowConfig,configLoads=false,0
local allowCore,coreLoads=false,0
local debugLoads=0
package.loaded['scripts.Requiem.debug_log']=nil
package.preload['scripts.Requiem.debug_log']=function()
    debugLoads=debugLoads+1
    return {enabled=function()return false end,print=function()error('disabled poison debug emitted output')end}
end
package.loaded['openmw.core']=nil
package.preload['openmw.core']=function()
    assert(allowCore,'idle poison adapter imported core')
    coreLoads=coreLoads+1
    return {isWorldPaused=function()return false end}
end
package.preload[configName]=function()
    assert(allowConfig,'idle poison adapter imported the full balance config')
    configLoads=configLoads+1
    return assert(loadfile('scripts/Requiem/balance_config.lua'))()
end
local values={resistpoison=0,weaknesstopoison=0,paralyze=4}
local health={current=100}
local spells={}
local effectReads,spellReads,healthReads=0,0,0
local effects={
    getEffect=function(_,id) return {magnitude=values[id] or 0} end,
    modify=function() error('poison receiver must not write native Paralyze') end,
}
local leases,beginCalls={},0
local owner={has=function(key)return leases[key]==true end,
    begin=function(key)beginCalls=beginCalls+1;leases[key]=true;return true end,
    releaseOthers=function(prefix,keep)
        for key in pairs(leases)do if key:sub(1,#prefix)==prefix and key~=keep then leases[key]=nil end end
        return true
    end}
local allowKnockout,knockoutLoads,interfaceLoads=false,0,0
package.loaded['openmw.interfaces']=nil
package.preload['openmw.interfaces']=function()
    assert(allowKnockout,'idle poison receiver imported knockout interfaces')
    interfaceLoads=interfaceLoads+1
    return {Combat={requiemNativeKnockout=owner}}
end
package.loaded['scripts.Requiem.native_knockout']=nil
package.preload['scripts.Requiem.native_knockout']=function()
    assert(allowKnockout,'idle poison receiver imported knockout facade')
    knockoutLoads=knockoutLoads+1
    return assert(loadfile('scripts/Requiem/native_knockout.lua'))()
end
package.loaded['openmw.self']={}
package.loaded['openmw.types']={Actor={
    activeEffects=function() effectReads=effectReads+1;return effects end,
    activeSpells=function() spellReads=spellReads+1;return spells end,
    stats={dynamic={health=function() healthReads=healthReads+1;return health end}},
}}
local function poison() return dofile('scripts/Requiem/alchemy_poison_actor.lua').engineHandlers end
local function active()
    near(values.paralyze,4)
    return leases['poison-paralysis:live:1'] or leases['poison-paralysis:live:2']
end
local handlers=poison()
for _=1,100 do handlers.onUpdate() end
assert(configLoads==0 and coreLoads==0 and debugLoads==0 and knockoutLoads==0 and interfaceLoads==0
    and effectReads==100 and spellReads==100 and healthReads==100,
    'untouched poison receiver imported a demand-only owner/config/logger')
near(values.paralyze,4)
local function source(id,duration)
    return {activeSpellId=id,effects={
        {id='requiem_poison_paralysis',duration=duration,durationLeft=duration,magnitudeThisFrame=0},
        {id='poison',duration=duration,durationLeft=duration,magnitudeThisFrame=0}}}
end
spells={source('live:1',5)};health.current=0
handlers.onUpdate();near(values.paralyze,4)
assert(configLoads==0 and coreLoads==0 and knockoutLoads==0 and interfaceLoads==0)

-- Current saves adopt the separately restored Combat lease without importing
-- anything in onLoad or creating another owner/technical resource offset.
health.current=100
leases['poison-paralysis:live:1']=true
handlers=poison();handlers.onLoad({leaseKey='poison-paralysis:live:1',episode='live:1',episodeApplied=true})
assert(configLoads==0 and coreLoads==0 and knockoutLoads==0 and interfaceLoads==0)
allowConfig=true;allowCore=true;allowKnockout=true
handlers.onUpdate();assert(active() and beginCalls==0)
assert(configLoads==1 and coreLoads==1 and knockoutLoads==1 and interfaceLoads==1)
local threshold=package.loaded[configName].alchemyPoison.paralysisResistanceThresholdPercent
values.resistpoison=threshold
handlers.onUpdate();assert(not active())
values.resistpoison=threshold-.01
handlers.onUpdate();assert(active())
values.resistpoison=threshold+10;values.weaknesstopoison=11
handlers.onUpdate();assert(active())
local saved=handlers.onSave();local starts=beginCalls
handlers=poison();handlers.onLoad(saved);handlers.onUpdate()
assert(active() and beginCalls==starts and configLoads==1 and knockoutLoads==1,
    'normal require cache or current shared lease adoption changed')
spells={};handlers.onUpdate();assert(not active())
handlers.onUpdate(10)
spells={source('live:2',2)}
handlers.onUpdate();assert(active())
spells[1].effects[1].durationLeft=0;spells[1].effects[2].durationLeft=0
handlers.onUpdate();assert(not active())
leases['poison-paralysis:stale']=true;leases['sleep:other']=true
handlers=poison();handlers.onLoad({leaseKey='poison-paralysis:stale'});handlers.onUpdate()
assert(not leases['poison-paralysis:stale'] and leases['sleep:other'])

-- Catalog has only its existing lookup export. Import must leave generated
-- rows unloaded; first real lookup materializes them through the normal cache.
local dataName='scripts.Requiem.property_catalog_data'
package.loaded[dataName]=nil
package.loaded['scripts.Requiem.property_catalog']=nil
local allowData,dataLoads,data=false,0,nil
package.preload[dataName]=function()
    assert(allowData,'importing a property lookup helper loaded all interior rows')
    dataLoads=dataLoads+1
    data=assert(loadfile('scripts/Requiem/property_catalog_data.lua'))()
    return data
end
local catalog=require('scripts.Requiem.property_catalog')
assert(dataLoads==0 and type(catalog.lookup)=='function' and getmetatable(catalog)==nil)
local exports=0;for _ in pairs(catalog) do exports=exports+1 end
assert(exports==1,'public catalog exports changed')
allowData=true
local unknown=catalog.lookup(nil)
assert(dataLoads==1 and unknown.kind=='UNKNOWN' and unknown.access=='UNKNOWN'
    and unknown.reviewStatus=='UNLISTED' and next(unknown.ownerNpcIds)==nil
    and next(unknown.residentNpcIds)==nil)
local reviewed,proposed
for id,row in pairs(data.cells) do
    if row.reviewStatus=='REVIEWED' then reviewed=id end
    if row.reviewStatus=='PROPOSED' then proposed=id end
    if reviewed and proposed then break end
end
assert(reviewed and proposed,'canonical catalog fixture lacks review states')
for _,id in ipairs({reviewed,proposed}) do
    local source=data.cells[id]
    local row=catalog.lookup(id:upper())
    assert(row.kind==source.kind and row.proposedAccess==source.access
        and row.reviewStatus==source.reviewStatus and row.ownerNpcIds==source.ownerNpcIds
        and row.factionId==source.factionId and row.notes==source.notes)
    assert(row.access==(source.reviewStatus=='REVIEWED' and source.access or 'UNKNOWN'))
    assert(row.residentNpcIds==source.residentNpcIds or
        (source.residentNpcIds==nil and next(row.residentNpcIds)==nil))
    row.kind='changed snapshot'
    assert(catalog.lookup(id).kind==source.kind,'lookup result became a retained mutable snapshot')
end
assert(dataLoads==1,'repeated lookup bypassed the normal require cache')
print('PASS: idle poison/config cold trap, lazy Combat KO facade/current-save adoption/threshold/expiry and own-prefix cleanup; lazy property data, unchanged exports and canonical lookup snapshots')
