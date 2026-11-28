-- Actual item -> existing registered bridge -> actual global diagnostics and master log gate.
local itemPath=rawget(_G,'REQUIEM_THEFT_CANDIDATE') or 'scripts/Requiem/property_theft_item.lua'
local canonical=require('scripts.Requiem.balance_config')
local cfg=canonical.stealthPrototype
local originalFlag=cfg.theftDebugLogging
local logs,events,hooks={},{},{}
local masterEnabled=false
local subscription
local statQueries,bountyQueries,itemConfigRequests=0,0,0
local now=0
local function loadActual(path,imports,extra)
    local env=setmetatable(extra or {},{__index=_G})
    env.require=function(name)
        assert(imports[name]~=nil,'unexpected dependency '..tostring(name)..' in '..path)
        return imports[name]
    end
    local chunk=assert(loadfile(path));setfenv(chunk,env);return chunk()
end
-- Exercise the real storage-backed master log gate rather than a test replacement.
local section={
    get=function(_,key)assert(key=='enabled');return masterEnabled end,
    subscribe=function(_,callback)subscription=callback end,
}
local debugLog=loadActual('scripts/Requiem/debug_log.lua',{
    ['openmw.storage']={globalSection=function(name)assert(name=='RequiemDebugSettings');return section end},
    ['openmw.async']={callback=function(_,callback)return callback end},
},{print=function(line)logs[#logs+1]=line end})
local function setMaster(value)
    masterEnabled=value
    assert(subscription,'actual debug gate must subscribe to its existing setting')
    subscription(section,'enabled')
    assert(debugLog.enabled()==value)
end
local function object(t)
    function t:isValid()return true end
    return t
end
local player=object({type='Player',id='player',recordId='player',crime=0})
local otherPlayer=object({type='Player',id='player-other',recordId='player',crime=0})
local npc=object({type='NPC',id='npc',recordId='player',crime=0})
local types={
    Player={objectIsInstance=function(actor)return actor and actor.type=='Player' end,
        getCrimeLevel=function(actor)bountyQueries=bountyQueries+1;return actor.crime end},
    NPC={stats={skills={sneak=function(actor)
        assert(actor==player or actor==otherPlayer)
        statQueries=statQueries+1;return {base=100,modified=0}
    end}}},
}
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous',
    'Book','Apparatus','Lockpick','Probe','Repair','Light'})do types[name]={name=name}end
local core={getSimulationTime=function()return now end,
    sendGlobalEvent=function(name,payload)events[#events+1]={name=name,payload=payload}end}
local interfaces={Activation={addHandlerForType=function(kind,callback)hooks[kind]=callback end},
    Crimes={commitCrime=function()error('diagnostics must never commit crime')end}}
local theft=loadActual('scripts/Requiem/property_theft_debug.lua',{
    ['openmw.core']=core,['openmw.types']=types,['openmw.interfaces']=interfaces,
    ['scripts.Requiem.balance_config']=canonical,['scripts.Requiem.debug_log']=debugLog,
})
local bridge=loadActual('scripts/Requiem/stealth_profile_bridge_global.lua',{
    ['openmw.world']={activeActors={}},['scripts.Requiem.property_theft_debug']=theft,
})
bridge.engineHandlers.onInit()
local hookCount=0;for _ in pairs(hooks)do hookCount=hookCount+1 end
assert(hookCount==12)
assert(bridge.eventHandlers.RequiemPropertyPickupConfirm==theft.confirm,
    'use the real existing global event registration')
local function newItem(id)
    return object({id=id,recordId='book_same_record',count=1,
        owner={recordId='resident',factionId=''}})
end
local function itemScript(item,count)
    local self={object=item,count=count}
    local env=setmetatable({require=function(name)
        if name=='scripts.Requiem.balance_config' then
            itemConfigRequests=itemConfigRequests+1
            error('item must never request full config, including actual pickup')
        end
        if name=='openmw.core'then return core end
        if name=='openmw.self'then return self end
        if name=='openmw.types'then return types end
        error('unexpected item import '..tostring(name))
    end},{__index=_G})
    local chunk=assert(loadfile(itemPath));setfenv(chunk,env)
    local script=chunk()
    for name in pairs(script)do assert(name=='engineHandlers')end
    for name in pairs(script.engineHandlers)do assert(name=='onActivated')end
    return script.engineHandlers.onActivated,self
end
local function deliver(event)
    assert(event.name=='RequiemPropertyPickupConfirm')
    return bridge.eventHandlers[event.name](event.payload)
end
local hook=hooks[types.Book]
local cases=0
for _,theftFlag in ipairs({false,true})do
    for _,masterFlag in ipairs({false,true})do
        cases=cases+1
        theft.reset();logs={};events={};statQueries=0;bountyQueries=0
        cfg.theftDebugLogging=theftFlag;setMaster(masterFlag)
        local item=newItem('item-'..cases)
        local sameRecord=newItem('other-item-'..cases)
        local callback,self=itemScript(item,1)
        assert(itemConfigRequests==0 and #events==0,'idle import must stay configuration-free')
        assert(hook(item,player)==nil,'normal native activation must continue')
        assert(callback(player)==nil and #events==0,'book reading must not send a pickup')
        self.count=0;item.count=0
        assert(callback(npc)==nil and callback(nil)==nil and #events==0,'only Player count-zero callbacks qualify')
        assert(callback(player)==nil and #events==1,'one private confirmation per genuine pickup regardless of log settings')
        local event=events[1]
        assert(event.name=='RequiemPropertyPickupConfirm')
        assert(event.payload.item==item and event.payload.item~=sameRecord
            and event.payload.player==player and event.payload.player~=otherPlayer,
            'payload must retain complete exact object identity')
        local fields=0
        for key in pairs(event.payload)do assert(key=='item' or key=='player');fields=fields+1 end
        assert(fields==2)
        assert(deliver(event)==nil)
        if theftFlag and masterFlag then
            assert(#logs==2 and logs[1]:find('ACTIVATE',1,true) and logs[2]:find('PICKUP',1,true)
                and logs[2]:find('paired=true',1,true) and logs[2]:find('owner=resident',1,true))
            assert(statQueries==1 and bountyQueries==2)
        else
            assert(#logs==0 and statQueries==0 and bountyQueries==0,
                'the existing central gates must silently ignore disabled diagnostics')
        end
        assert(itemConfigRequests==0)
        assert(item.count==0 and item.owner.recordId=='resident' and item.parentContainer==nil)
        assert(player.crime==0 and npc.crime==0,'diagnostics must not alter crime')
    end
end
-- Each disabled central gate must return before accessing even the first payload field.
local payloadReads=0
local poison=setmetatable({},{__index=function()
    payloadReads=payloadReads+1;error('disabled global handler read an event payload field')
end})
for _,flags in ipairs({{false,false},{false,true},{true,false}})do
    cfg.theftDebugLogging=flags[1];setMaster(flags[2])
    local priorLogs,priorBounty,priorStats=#logs,bountyQueries,statQueries
    assert(bridge.eventHandlers.RequiemPropertyPickupConfirm(poison)==nil)
    assert(payloadReads==0 and #logs==priorLogs and bountyQueries==priorBounty and statQueries==priorStats)
end
-- Prove that the poison payload is meaningful when diagnostics are enabled.
cfg.theftDebugLogging=true;setMaster(true)
local ok,err=pcall(bridge.eventHandlers.RequiemPropertyPickupConfirm,poison)
assert(not ok and tostring(err):find('event payload field',1,true) and payloadReads==1)
-- Delivery-time central policy is explicit: a false -> true toggle can report an unpaired pickup.
theft.reset();logs={};events={}
cfg.theftDebugLogging=false;setMaster(true)
local item=newItem('delivery-policy')
local callback,self=itemScript(item,0);item.count=0
assert(callback(player)==nil and #events==1 and #logs==0)
cfg.theftDebugLogging=true
deliver(events[1])
assert(#logs==1 and logs[1]:find('PICKUP',1,true) and logs[1]:find('paired=false',1,true))
-- A disable before delivery still discards the pending confirmation without reading its payload.
cfg.theftDebugLogging=true;logs={};events={}
local other=newItem('disabled-delivery')
hook(other,player)
local otherCallback,otherSelf=itemScript(other,0);other.count=0
otherCallback(player);assert(#events==1 and #logs==1)
cfg.theftDebugLogging=false
deliver(events[1]);assert(#logs==1)
assert(itemConfigRequests==0 and player.crime==0)
-- Reinitialize the current item script after a real pickup: initialization itself never replays it.
cfg.theftDebugLogging=true;setMaster(true);theft.reset();logs={};events={}
local reinitializedItem=newItem('current-item-reinitialization')
reinitializedItem.count=0
local initialCallback=itemScript(reinitializedItem,0)
assert(#events==0 and #logs==0 and itemConfigRequests==0)
initialCallback(player)
assert(#events==1)
deliver(events[1])
assert(#logs==1 and logs[1]:find('paired=false',1,true))
for _=1,2 do
    local priorEvents,priorLogs=#events,#logs
    local reloadedCallback,reloadedSelf=itemScript(reinitializedItem,0)
    -- itemScript also rejects every export/engine handler except the existing onActivated:
    -- no new save/load handlers or saved deduplication state may be added.
    assert(#events==priorEvents and #logs==priorLogs and itemConfigRequests==0,
        'current item reinitialization must not replay a pickup or request config')
    reloadedCallback(npc);reloadedSelf.count=1;reloadedCallback(player)
    assert(#events==priorEvents and #logs==priorLogs)
end
assert(itemConfigRequests==0 and player.crime==0)
cfg.theftDebugLogging=originalFlag
print('PASS: actual item/global/bridge/master-log gates; all flag pairs, guard before payload, exact identity and zero item-config requests on pickup')
