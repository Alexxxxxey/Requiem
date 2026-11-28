-- Execute the generated single-owner overlay with the existing real-owner
-- fixture. The modeled engine capability closes physical native modals;
-- native rendering/input acceptance remains a separate custom-build check.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('tools/test_chargen_race_preview.lua')
local fixtureSource=assert(source:match('^(.-)\n%-%- Preview comes first'))
local function replace(old,new)
    local first=assert(fixtureSource:find(old,1,true),old)
    assert(not fixtureSource:find(old,first+#old,true),'Ambiguous fixture anchor: '..old)
    fixtureSource=fixtureSource:sub(1,first-1)..new..fixtureSource:sub(first+#old)
end
replace('local function fixture(saved,initialMode,width,height)',
    'local function fixture(saved,initialMode,width,height,capability)')
replace('    ui.layers={indexOf=', '    ui.REQUIEM_CHARGEN_MODE_CLEANUP=capability\n    ui.layers={indexOf=')
replace("s.api=loadModule('tools/engine_ui_source/chargen_race_preview.lua',modules)",
    "s.api=loadModule('extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua',modules)")
replace([[        removeMode=function(mode)
            assert(mode=='Alchemy');s.removed=mode
            s.pending[#s.pending+1]=function()if s.mode==mode then s.mode=nil end end
        end,isHudVisible]], [[        removeMode=function(mode)
            assert(mode=='Alchemy' or mode=='ChargenClass');s.removed=mode
            if mode=='ChargenClass' then s.classRemovalRequests=(s.classRemovalRequests or 0)+1 end
            local apply
            apply=function()
                if mode=='ChargenClass' and s.deferClassRemoval then
                    s.pending[#s.pending+1]=apply;return
                end
                if s.mode==mode then s.mode=nil end
                if mode=='ChargenClass' and capability==1 then s.nativeClassModal=false end
            end
            s.pending[#s.pending+1]=apply
        end,isHudVisible]])
local chunk=assert(loadstring(fixtureSource..'\nreturn fixture,open,click,assertRestored'))
local fixture,open,click,restored=chunk()
local overlayPath='extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua'
local first=assert(fixtureSource:find(overlayPath,1,true))
local coreFixtureSource=fixtureSource:sub(1,first-1)..'scripts/Requiem/chargen_race_preview.lua'
    ..fixtureSource:sub(first+#overlayPath)
local coreChunk=assert(loadstring(coreFixtureSource..'\nreturn fixture,open,click,assertRestored'))
local coreFixture,coreOpen,coreClick,coreRestored=coreChunk()
local function fallbackTrace(make)
    local state=make(nil,false)
    state.step()
    state.api.eventHandlers.Requiem_RacePreviewOpen({})
    state.step(3)
    assert(state.mode=='ChargenRace' and state.nativeOpenCount==1)
    assert(not state.api.interface.isOpen() and not state.element)
    restored(state)
    state.mode=nil;state.step(2)
    state.api.eventHandlers.Requiem_RacePreviewOpen({});state.step(2)
    assert(state.mode==nil and state.nativeOpenCount==1,
        'native confirmation reopened Race and could advance ClassChoice')
    return state.api.engineHandlers.onSave().phase
end
assert(fallbackTrace(fixture)==fallbackTrace(coreFixture),
    'without the engine capability, race entry differs from ordinary native core')
local function enhanced(saved,mode)return fixture(saved,mode,nil,nil,1)end
local function accept(s)
    assert(s.mode=='ChargenRace' and not s.api.interface.isOpen())
    s.mode='ChargenClass';s.nativeClassModal=true
end
local function editing(s)
    click(s,'ChargenRacePreviewEdit');s.step(2)
    assert(s.mode=='ChargenRace' and not s.api.interface.isOpen())
    restored(s)
end

local s=enhanced();open(s)
for visit=1,4 do
    editing(s);accept(s)
    s.deferClassRemoval=true;s.step(3)
    assert(s.mode=='ChargenClass' and s.nativeClassModal and not s.api.interface.isOpen())
    assert(s.classRemovalRequests==visit,'a queued removal was requested twice')
    assert(not s.tags.RequiemRacePreview and s.camera.mode==1,
        'preview/camera/pause were acquired before physical modal cleanup')
    s.deferClassRemoval=false;s.step(3)
    assert(s.mode=='Alchemy' and s.api.interface.isOpen() and not s.nativeClassModal)
    assert(s.api.engineHandlers.onSave().phase=='preview')
end
click(s,'ChargenRacePreviewContinue');s.step(2)
assert(not s.api.interface.isActive());restored(s)

-- Missing, nonnumeric or wrong-version markers use native entry, no review.
for _,capability in ipairs({false,'1',true,0,2})do
    fallbackTrace(function(saved,mode)return fixture(saved,mode,nil,nil,capability)end)
end
fallbackTrace(fixture)

-- A foreign window arriving while native removal is queued retains its focus.
s=enhanced();open(s);editing(s);accept(s);s.step()
s.mode='Console';s.tags.Foreign=true;s.step(3)
assert(s.mode=='Console' and not s.nativeClassModal and not s.api.interface.isOpen())
assert(s.camera.mode==1 and not s.tags.RequiemRacePreview and s.tags.Foreign)
s.mode=nil;s.step(3);assert(s.api.interface.isOpen() and s.tags.Foreign)

-- An unacknowledged lease cannot dismiss anything, including on current load.
s=enhanced();s.hold=false;s.holdPending=true;s.step(2);accept(s);s.step(2)
assert(not s.classRemovalRequests and s.mode=='ChargenClass')
local request=s.api.engineHandlers.onSave().requestId
s.api.eventHandlers.Requiem_RacePreviewHoldState({held=true,requestId=request});s.step(3)
assert(s.api.interface.isOpen() and s.classRemovalRequests==1)

-- Save during deferred acceptance: reissue once after a new acknowledged lease,
-- never reopen Race; save after physical removal also waits out foreign focus.
s=enhanced();open(s);editing(s);accept(s);s.deferClassRemoval=true;s.step()
local saved=s.api.engineHandlers.onSave();assert(saved.nativeCleanupPending and saved.phase=='native')
local resumed=enhanced(saved,'ChargenClass');resumed.nativeClassModal=true;resumed.deferClassRemoval=true
resumed.step(3);assert(resumed.classRemovalRequests==1 and not resumed.api.interface.isOpen())
assert(resumed.nativeOpenCount==0,'loading cleanup state reopened native appearance')
resumed.deferClassRemoval=false;resumed.step(3);assert(resumed.api.interface.isOpen())
resumed=enhanced(saved,'Console');resumed.tags.Foreign=true;resumed.step(3)
assert(resumed.mode=='Console' and not resumed.classRemovalRequests and resumed.nativeOpenCount==0)
resumed.mode=nil;resumed.step(3);assert(resumed.api.interface.isOpen() and resumed.nativeOpenCount==0)
resumed=enhanced(saved,false);resumed.step(3)
assert(resumed.api.interface.isOpen() and resumed.nativeOpenCount==0)
-- A saved ordinary native editor still resumes editing, not an assumed commit.
s=enhanced();s.step(2);saved=s.api.engineHandlers.onSave();assert(not saved.nativeCleanupPending)
resumed=enhanced(saved,'Console');resumed.step(2);assert(resumed.mode=='Console')
resumed.mode=nil;resumed.step(2);assert(resumed.mode=='ChargenRace' and resumed.nativeOpenCount==1)

-- Cleanup never applies to a native class route outside this race controller.
s=enhanced(nil,'ChargenClass');s.step(3)
assert(not s.api.interface.isActive() and not s.classRemovalRequests)
print('PASS: generated single-owner engine UI overlay, four repeated native edits, exact capability, native-only stock fallback equivalence, queued physical cleanup, lease/foreign focus and current-save recovery')
