-- Actual ordinary PLAYER entry + shared GLOBAL dock bridge. Native operations
-- and both event directions are queued; no game or third-party files are used.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function loadModule(path,modules)
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local chunk=assert(loadstring(read(path),'@'..path));setfenv(chunk,env);return chunk()
end
local function fixture(saved,current)
    local s={state=saved and saved.state or 30,timer=.7,mode=current,pending={},opens=0,finished=false}
    local player,bridge,api
    local function queue(fn)s.pending[#s.pending+1]=fn end
    player={sendEvent=function(_,name,data)
        queue(function()local fn=api.eventHandlers[name];if fn then fn(data)end end)
    end}
    local script={recordId='chargenracenpc',variables=s}
    local modules={['openmw.self']=player,['openmw.types']={Player={
        isCharGenFinished=function()return s.finished end,birthSigns={records={}}}},
        ['openmw.core']={sendGlobalEvent=function(name,data)
            queue(function()assert(bridge.eventHandlers[name],name)(data)end)
        end},['openmw.interfaces']={UI={getMode=function()return s.mode end,
            setMode=function(mode)
                assert(mode=='ChargenRace','Only the real race dialog may be opened')
                s.opens=s.opens+1;queue(function()s.mode=mode end)
            end}},['openmw.world']={players={player},activeActors={script},mwscript={
            getLocalScript=function(actor)assert(actor==script);return actor end}},
        ['scripts.Requiem.starting_spell_rules']=require('scripts.Requiem.starting_spell_rules'),
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}}
    modules['scripts.Requiem.native_race_menu']=loadModule('scripts/Requiem/native_race_menu.lua',modules)
    api=loadModule('scripts/Requiem/chargen_race_preview.lua',modules)
    bridge=loadModule('scripts/Requiem/chargen_bridge.lua',modules)
    if saved then bridge.engineHandlers.onLoad(saved.bridge);api.engineHandlers.onLoad(saved.player)end
    function s.step(n)
        for _=1,n or 1 do
            local pending=s.pending;s.pending={};for _,fn in ipairs(pending)do fn()end
            api.engineHandlers.onFrame()
            -- Like the stock script, the dock timer only runs outside MenuMode.
            if s.mode==nil then bridge.engineHandlers.onUpdate()end
        end
    end
    function s.save()return {state=s.state,player=api.engineHandlers.onSave(),bridge=bridge.engineHandlers.onSave()}end
    s.api=api;s.bridge=bridge
    return s
end

local s=fixture();s.step(3)
assert(s.state==30 and s.opens==0,'Do not skip the dock speech')
s.state=40;s.step(8)
assert(s.mode=='ChargenRace' and s.opens==1 and s.state==40 and s.timer==0)
assert(not s.api.interface.isOpen() and s.api.interface.isActive())
assert(s.save().bridge.racePreviewOfferConsumed and not s.save().bridge.racePreviewRequested)
-- No preview rotation/camera/HUD/pause API exists in this fixture. Trying to
-- take any of them, create an overlay or open ClassChoice would fail the test.
for _=1,6 do s.api.eventHandlers.Requiem_RacePreviewOpen({})end
s.step(5);assert(s.opens==1 and s.mode=='ChargenRace')
local nativeSave=s.save()
s.mode='Console';s.step(3);assert(s.api.engineHandlers.onSave().phase=='native')
s.mode='MainMenu';s.step(3);assert(s.api.engineHandlers.onSave().phase=='native')
s.mode='ChargenRace';s.step();s.mode=nil;s.step(6)
assert(s.opens==1 and s.mode==nil and s.api.engineHandlers.onSave().phase=='complete')
s.timer=.7;s.bridge.eventHandlers.Requiem_RacePreviewNative({});s.step(3)
assert(s.timer==.7,'A duplicate native acknowledgement restarted the original delay')
local complete=s.save();local loaded=fixture(complete);loaded.step(8)
assert(loaded.mode==nil and loaded.opens==0 and loaded.timer==.7)
-- A later native Back/review/console race window is never intercepted/reopened.
for _,mode in ipairs({'ChargenClass','ChargenRace','ChargenName','ChargenRace'})do
    s.mode=mode;s.step(3);assert(s.opens==1 and s.mode==mode)
end

-- Current saves before initial delivery, while the dialog is queued and while
-- it is open resume one native transaction after foreign focus closes.
for _,saved in ipairs({nativeSave})do
    loaded=fixture(saved,'Console');loaded.step(4)
    assert(loaded.mode=='Console' and loaded.opens==0)
    loaded.mode=nil;loaded.step(8)
    assert(loaded.mode=='ChargenRace' and loaded.opens==1 and loaded.state==40)
    loaded.mode=nil;loaded.step(6);assert(loaded.opens==1)
end
s=fixture();s.state=40;s.bridge.engineHandlers.onUpdate()
local offered=s.save();assert(offered.state==41 and offered.bridge.racePreviewOfferPending)
loaded=fixture(offered,'Console');loaded.step(6)
assert(loaded.state==41 and loaded.opens==0)
loaded.mode=nil;loaded.step(8)
assert(loaded.mode=='ChargenRace' and loaded.state==40 and loaded.opens==1)
-- The save can land after native confirmation but before GLOBAL receives its
-- queued ACK. Replay the receipt on load without offering another RaceDialog.
local committed=loaded.save()
committed.state=41;committed.bridge=offered.bridge;committed.player.phase='complete'
local recovered=fixture(committed,'Console');recovered.step(4)
assert(recovered.state==40 and recovered.opens==0 and recovered.mode=='Console')
recovered.mode=nil;recovered.step(5);assert(recovered.opens==0)
-- A native ACK cannot release the optional patched editor's acknowledged hold.
s=fixture()
s.bridge.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='patched'})
s.state=41
s.bridge.eventHandlers.Requiem_RacePreviewNative({})
assert(s.state==41 and s.save().bridge.racePreviewRequested)
print('PASS: ordinary native race entry, queued initial offer/ACK, one confirmation, no camera/preview/class diversion, foreign focus, duplicate events and current-save recovery; optional editor lease remains isolated')
