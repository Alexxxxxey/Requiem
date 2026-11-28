-- Actual generated owner and all companion modules. Only OpenMW engine/native
-- widgets are modeled; existing shared list helpers have their separate suite.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=assert(read('tools/test_chargen_race_preview.lua'):match('^(.-)\n%-%- Preview comes first'))
local function replace(old,new)
    local first=assert(source:find(old,1,true),old)
    assert(not source:find(old,first+#old,true),'ambiguous fixture anchor')
    source=source:sub(1,first-1)..new..source:sub(first+#old)
end
replace('local function fixture(saved,initialMode,width,height)',
    'local function fixture(saved,initialMode,width,height,engine)')
replace('    ui.layers={indexOf=', '    ui.REQUIEM_CHARGEN_MODE_CLEANUP=1\n    ui._requiemChargenAppearance=engine.api\n    ui.layers={indexOf=')
replace("NPC={record=function()return {race=s.race,isMale=true}end}",
    "NPC={record=function()return {race=s.race,isMale=s.male~=false,head=s.head or 'dark_m_1',hair=s.hair or 'dark_h_1'}end}")
replace("getBoundingBox=function()return {center=v(0,0,90),halfSize=v(25,25,s.zeroBox and 0 or 90)}end}",
    "getBoundingBox=function()local half=(s.actorHeight or 180)/2;return {center=v(0,0,half),halfSize=v(25,25,s.zeroBox and 0 or half)}end}")
replace("    s.api=loadModule('tools/engine_ui_source/chargen_race_preview.lua',modules)", [=[
    s.keys={E=18};s.keyDown={}
    s.equipment={};s.footwearRequests=0
    s.races={['dark elf']={isBeast=false},imperial={isBeast=false},
        argonian={isBeast=true},khajiit={isBeast=true},custom_beast={isBeast=true}}
    modules['openmw.types'].NPC.races={records=s.races}
    modules['openmw.types'].Actor.EQUIPMENT_SLOT={Boots='Boots'}
    modules['openmw.types'].Actor.getEquipment=function(_,slot)return s.equipment[slot]end
    interfaces.RequiemEquipmentCompatibility={requestUnequip=function(item)
        s.footwearRequests=s.footwearRequests+1
        assert(item==s.equipment.Boots,'preview requested removal of unrelated equipment')
        if s.rejectUnequip then return false end
        if not s.delayUnequip then
            s.pending[#s.pending+1]=function()if s.equipment.Boots==item then s.equipment.Boots=nil end end
        end
        return true
    end}
    modules['openmw.input']={KEY=s.keys,isKeyPressed=function(code)return s.keyDown[code]==true end,
        getKeyName=function(code)assert(code==s.keys.E);return 'E'end}
    modules['scripts.Requiem.guard_common']={}
    modules['scripts.Requiem.context_ui']={keycap=function(label)
        local width=math.max(24,#label*8+12)
        return {type='Widget',props={size=v(width,24)},content={
            {type='Image',props={}},{type='Text',props={text=label,size=v(width,24)}}}}
    end}
    local indexOf=ui.layers.indexOf
    local inserted=false
    ui.layers.indexOf=function(name)
        if name=='RequiemChargenActionHints' then return inserted and 2.5 or nil end
        return indexOf(name)
    end
    ui.layers.insertAfter=function(after,name,options)
        assert(after=='RequiemPostChargenEditor' and name=='RequiemChargenActionHints' and options.interactive)
        inserted=true
    end
    local create=ui.create
    ui.create=function(layout)
        if layout.name~='RequiemLoadoutHints' then return create(layout)end
        local root=s.element
        local hints=create(layout);s.element=root;s.hints=hints
        local destroy=hints.destroy
        hints.destroy=function(element)destroy(element);if s.hints==element then s.hints=nil end end
        return hints
    end
    modules['scripts.Requiem.item_picker_ui']={disabledTextColor=v(.5,.5,.5),
        selectionSlot=function(inner,width,height,selected,onClick)
            return {type='Container',props={size=v(width,height)},content=ui.content({inner}),
                events={mouseClick=function()onClick();return false end},selected=selected}
        end,
        verticalScrollbar=function(opts)return {name='sharedScrollbar',props={size=v(22,opts.height)}}end,
        area=function(content,width,height)return {props={size=v(width,height)},content=ui.content(content)}end,
        sectionTabs=function(opts)
            local rows={}
            for _,tab in ipairs(opts.tabs)do
                local id=tab.id
                rows[#rows+1]={name=opts.name..'.'..id,props={text=tab.label},events={mouseClick=function()
                    if opts.enabled~=false then opts.onSelect(id)end
                end}}
            end
            return {name=opts.name,props={size=v(opts.width,opts.height)},content=ui.content(rows)}
        end}
    modules['scripts.Requiem.loadout_action_hints']=loadModule('scripts/Requiem/loadout_action_hints.lua',modules)
    for _,name in ipairs({'presentation_config','appearance_selection','appearance_controller','appearance_view','appearance_editor'})do
        modules['scripts.RequiemEngineUI.'..name]=loadModule('extras/requiem_engine_ui/scripts/RequiemEngineUI/'..name..'.lua',modules)
    end
    engine.attach(s)
    s.api=loadModule('extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua',modules)
]=])
local fixtureChunk=assert(loadstring(source..'\nreturn fixture,named,walk,assertRestored,origin'))
local fixture,rootNamed,walk,restored,origin=fixtureChunk()
local function named(s,name)
    return rootNamed(s,name) or s.hints and walk(s.hints.layout,function(node)return node.name==name end)
end
local function clone(value)local result={};for key,item in pairs(value)do result[key]=item end;return result end
local function engineFixture()
    local e={queue={},generation=0,applyCalls=0,finishCalls=0,
        actual={race='dark elf',male=true,head='dark_m_1',hair='dark_h_1'}}
    local current,session,state
    e.api={version=1}
    function e.attach(s)e.owner=s end
    local function synchronize(value)
        e.actual=clone(value)
        if not e.skipNpc then
            e.owner.race=value.race;e.owner.male=value.male;e.owner.head=value.head;e.owner.hair=value.hair
            e.owner.actorHeight=value.race=='imperial' and not value.male and 160 or 180
        end
    end
    local function valid(s)assert(s==session,'appearance-invalid-session')end
    function e.api.begin()
        e.forceClosedReceipt=false
        e.generation=e.generation+1;session='session'..e.generation;current=nil
        state={session=session,status='idle',actual=clone(e.actual)};return session
    end
    function e.api.get(_,s)
        valid(s);local result=clone(state);result.actual=clone(e.actual)
        if e.forceClosedReceipt then result.status='error';result.errorCode='appearance-session-closed' end
        if e.forceOldId then result.requestId=e.forceOldId end
        return result
    end
    function e.api.races(_,s)
        valid(s);if e.raceRows then return e.raceRows end;return {{id='dark elf',name='Dark Elf'},{id='imperial',name='Imperial'},{id='argonian',name='Argonian'}}
    end
    function e.api.choices(_,s,race,male)
        valid(s)
        if e.forceClosedReceipt then error('appearance-session-closed')end
        local prefix=race=='dark elf' and 'dark' or race
        local sex=male and 'm' or 'f'
        return {heads={prefix..'_'..sex..'_1',prefix..'_'..sex..'_2',prefix..'_'..sex..'_3'},
            hairs=race=='argonian' and {}or {prefix..'_h_1',prefix..'_h_2'}}
    end
    function e.api.apply(_,s,value)
        valid(s);e.applyCalls=e.applyCalls+1
        assert(not (e.owner.races[value.race] and e.owner.races[value.race].isBeast and e.owner.equipment.Boots),
            'beast appearance was applied before actual boot removal')
        if e.throwApply then error('appearance-invalid-head')end
        current=value.id;state={session=s,status='pending',requestId=current}
        local request=clone(value)
        e.queue[#e.queue+1]=function()
            if session~=s or current~=request.id then return end
            if e.reject then state.status='error';state.errorCode='appearance-rebuild-failed';return end
            synchronize({race=request.race,male=request.male,head=request.head,hair=request.hair})
            state={session=s,status='applied',requestId=request.id}
        end
    end
    function e.api.finish(_,s,id)
        valid(s);assert(id==current and state.status=='applied','appearance-not-applied')
        e.finishCalls=e.finishCalls+1;state.status='finishing'
        e.queue[#e.queue+1]=function()
            if session==s and current==id then state.status='finished' end
        end
    end
    function e.execute()
        local queue=e.queue;e.queue={};for _,fn in ipairs(queue)do fn()end
    end
    function e.correctNpc()synchronize(e.actual)end
    return e
end
local function make(saved,initial,width,height,e)
    e=e or engineFixture()
    local s=fixture(saved,initial,width,height,e);s.engine=e
    return s
end
local function press(s,name)
    local node=assert(named(s,name)or named(s,'hint.'..name),name)
    local callback=node.events and (node.events.mouseClick or node.events.mouseRelease)
    assert(callback,name);callback({button=1})
end
local function start(s)
    s.mode=nil;s.api.eventHandlers.Requiem_RacePreviewOpen({});s.step(3)
    assert(s.api.interface.isOpen() and s.engine.applyCalls==1 and s.nativeOpenCount==0)
    assert(s.camera.mode==1,'unverified initial body was reframed')
end
local function settle(s)s.engine.execute();s.step(2)end
local function savedDraft(s)return s.api.engineHandlers.onSave().appearanceEditor.selection end

local s=make();start(s)
assert(not named(s,'racePreviewFooter') and named(s,'hint.appearanceContinue.key'),
    'Continue must use the shared E keycap instead of a separate footer panel')
assert(named(s,'hint.appearanceContinue.label').props.textColor.x==.5,
    'pending Continue must look disabled, not just reject the callback')
assert(named(s,'hint.appearanceOrbitHint.label').props.text=='ChargenRaceOrbitHint'
    and named(s,'hint.appearanceZoomHint.label').props.text=='ChargenRaceZoomHint')
assert(not named(s,'hint.appearanceOrbitHint.key') and not named(s,'hint.appearanceZoomHint.key'),
    'camera gesture guidance must not invent additional key bindings')
press(s,'appearanceContinue');assert(s.engine.finishCalls==0 and s.api.interface.isActive())
settle(s);assert(s.camera.mode==3 and s.race=='dark elf')
local stable=s.element;s.step(5);assert(s.element==stable,'unchanged polling rebuilt the panel/scroll position')
press(s,'appearanceNext.hair');s.step();stable=s.element;s.step(5)
assert(s.element==stable,'pending polling rebuilt the panel every frame');settle(s)
press(s,'appearanceNext.head');press(s,'appearanceNext.head');press(s,'appearanceNext.head')
assert(savedDraft(s).draft.head=='dark_m_1','rapid head cycling did not wrap from the current draft')
settle(s);assert(s.head=='dark_m_1' and s.engine.applyCalls==5)
press(s,'appearanceRace.imperial');press(s,'appearanceSex.female')
assert(savedDraft(s).draft.head=='imperial_f_1' and savedDraft(s).draft.hair=='imperial_h_1')
settle(s);assert(s.race=='imperial' and s.male==false and s.head=='imperial_f_1')
assert(s.camera.position.z<129.6 and s.camera.position.z>115.2,'race change must interpolate instead of snapping')
s.step(90);assert(math.abs(s.camera.position.z-115.2)<.01,'camera did not settle at the new chest height')
assert(s.profileCalls[#s.profileCalls].race=='imperial' and s.profileCalls[#s.profileCalls].isMale==false,
    'canonical racial profile stayed on the previous race/sex')
press(s,'appearanceRace.argonian');settle(s)
assert(s.hair=='' and savedDraft(s).draft.hair=='','empty hair enum was not normalized')
press(s,'appearanceContinue');assert(s.engine.finishCalls==1 and s.api.interface.isActive())
s.step(3);assert(s.api.interface.isActive(),'Continue released the race lease before native finished')
settle(s);assert(not s.api.interface.isActive() and s.nativeOpenCount==0);restored(s)

-- The common hint owner covers physical/polled E, pending readiness and stale
-- or foreign-mode clicks, without changing the native finish receipt authority.
do
    local keyboard=make();start(keyboard)
    keyboard.keyDown[keyboard.keys.E]=true;keyboard.step()
    settle(keyboard);keyboard.step(3)
    assert(keyboard.engine.finishCalls==0,'held E from pending state skipped appearance review')
    keyboard.keyDown={};keyboard.step()
    keyboard.keyDown[keyboard.keys.E]=true;keyboard.step()
    assert(keyboard.engine.finishCalls==1 and keyboard.api.interface.isActive())
    keyboard.api.engineHandlers.onKeyPress{code=keyboard.keys.E};keyboard.step(2)
    assert(keyboard.engine.finishCalls==1,'raw/polled held E repeated native completion')
    settle(keyboard);assert(not keyboard.api.interface.isActive() and keyboard.hints==nil)

    keyboard=make();start(keyboard);settle(keyboard)
    local stale=named(keyboard,'hint.appearanceContinue')
    keyboard.mode='Console';keyboard.step()
    assert(keyboard.hints==nil)
    stale.events.mouseRelease{button=1}
    keyboard.api.engineHandlers.onKeyPress{code=keyboard.keys.E}
    assert(keyboard.engine.finishCalls==0 and keyboard.mode=='Console','foreign focus accepted Continue')
    keyboard.api.engineHandlers.onInactive()
end

-- Engine applied receipt alone is insufficient until actual NPC fields match.
s=make();start(s);s.engine.skipNpc=true;press(s,'appearanceRace.imperial');settle(s)
assert(s.camera.mode==1 and s.race=='dark elf')
press(s,'appearanceContinue');assert(s.engine.finishCalls==0)
s.engine.skipNpc=false;s.engine.correctNpc();s.step(2);assert(s.camera.mode==3)
press(s,'appearanceContinue');assert(s.engine.finishCalls==1)

-- The current actual tuple cannot authorize an old request's receipt.
s=make();start(s);settle(s)
local previous=savedDraft(s).requestId
press(s,'appearanceRace.imperial');s.engine.execute();s.engine.forceOldId=previous;s.step(2)
assert(s.profileCalls[#s.profileCalls].race=='dark elf')
press(s,'appearanceContinue');assert(s.engine.finishCalls==0)
s.engine.forceOldId=nil;s.step(2)
assert(s.profileCalls[#s.profileCalls].race=='imperial')

-- Native execution errors and synchronous validation errors both expose retry.
for _,kind in ipairs({'queued','sync'})do
    s=make();start(s);settle(s)
    if kind=='queued'then s.engine.reject=true else s.engine.throwApply=true end
    press(s,'appearanceRace.imperial');settle(s)
    assert(named(s,'appearanceRetry') and named(s,'appearanceStatus').props.text=='AppearanceError',
        'internal error codes leaked into the player-facing status')
    press(s,'appearanceContinue');assert(s.engine.finishCalls==0)
    s.engine.reject=false;s.engine.throwApply=false;press(s,'appearanceRetry');settle(s)
    assert(s.race=='imperial' and not named(s,'appearanceRetry'))
end

-- A closed-session receipt must discard the token, not retry it forever.
s=make();start(s);settle(s);press(s,'appearanceRace.imperial');settle(s)
local sessions=s.engine.generation;s.engine.forceClosedReceipt=true;s.step()
assert(named(s,'appearanceRetry'))
press(s,'appearanceRetry');settle(s)
assert(s.engine.generation==sessions+1 and s.race=='imperial' and not named(s,'appearanceRetry'))
press(s,'appearanceContinue');s.engine.forceClosedReceipt=true;s.step()
local finishes=s.engine.finishCalls;press(s,'appearanceRetry');settle(s)
assert(s.engine.finishCalls==finishes+1 and s.api.interface.isActive(),
    'closed-session retry lost the queued completion intent')
settle(s);assert(not s.api.interface.isActive());restored(s)

-- Repair a race-specific apply failure by selecting a different playable race.
s=make();start(s);settle(s);s.engine.reject=true
press(s,'appearanceRace.imperial');settle(s);assert(named(s,'appearanceRetry'))
s.engine.reject=false;press(s,'appearanceRace.argonian');settle(s)
assert(s.race=='argonian' and not named(s,'appearanceRetry'))

-- Foreign focus suppresses updates/input/camera; old UI callbacks cannot queue.
s=make();start(s);settle(s)
local stale=named(s,'appearanceNext.head');local count=s.engine.applyCalls
s.mode='Console';s.step();stale.events.mouseClick({button=1})
assert(s.engine.applyCalls==count and s.mode=='Console' and s.camera.mode==1)
s.mode='Alchemy';s.step(2);assert(s.api.interface.isOpen() and s.camera.mode==3)
s.api.engineHandlers.onInactive();s.step();restored(s)

-- Load never trusts a saved session or queued operation. Reacquire the lease,
-- begin again and reissue only the desired tuple, including finish intent.
s=make();start(s);settle(s);press(s,'appearanceRace.imperial')
local saved=s.api.engineHandlers.onSave();local before=s.engine.applyCalls
assert(saved.appearanceEditor.selection.session==nil
    and not saved.appearanceEditor.selection.requestId:find('session',1,true),
    'ephemeral native session leaked into current-save state')
local resumed=make(saved,'Console',nil,nil,s.engine);resumed.step(2)
assert(s.engine.applyCalls==before and resumed.mode=='Console')
resumed.mode=nil;resumed.step(3)
assert(s.engine.applyCalls==before+1 and savedDraft(resumed).draft.race=='imperial')
settle(resumed);assert(resumed.race=='imperial')
press(resumed,'appearanceContinue');saved=resumed.api.engineHandlers.onSave()
local finishBefore=s.engine.finishCalls
local finishedLoad=make(saved,false,nil,nil,s.engine);finishedLoad.step(3);settle(finishedLoad)
assert(s.engine.finishCalls==finishBefore+1 and finishedLoad.api.interface.isActive())
settle(finishedLoad);assert(not finishedLoad.api.interface.isActive());restored(finishedLoad)

-- Logical bounds stay usable at both native and Retina pixel ratios. Current
-- shared placement still attaches movable/resizable panes on the same owner.
for _,size in ipairs({{320,240},{480,360},{640,480},{800,600},{1280,800},{1920,1080}})do
    for _,scale in ipairs({1,2})do
        s=make(nil,nil,size[1],size[2]);s.physicalScale=scale;start(s);settle(s)
        for _,name in ipairs({'appearanceEditor'})do
            local node=assert(named(s,name));local p=origin(node,s.viewport)
            assert(p.x>=0 and p.y>=0 and p.x+node.props.size.x<=s.viewport.x+.01
                and p.y+node.props.size.y<=s.viewport.y+.01,'pane escaped logical bounds: '..name)
            assert(walk(node,function(child)return child.name=='resizeGrip'end),'shared resize grip missing')
        end
        assert(not named(s,'racePreviewFooter'),'inline editor retained the old action panel')
        assert(s.hints and s.hints.layout.layer=='RequiemChargenActionHints','hints must be above the full-screen input shield')
        local hints=s.hints.layout
        local y=s.viewport.y+hints.props.position.y-hints.props.size.y
        assert(y>=0 and y+hints.props.size.y<=s.viewport.y)
        local panel=named(s,'appearanceEditor');local bounds=origin(panel,s.viewport)
        assert(bounds.y+panel.props.size.y<=y,'movable appearance panel covers bottom actions')
        assert(not walk(named(s,'racePreviewCamera'),function(n)
            return n.props and (n.props.text=='ChargenRaceOrbitHint' or n.props.text=='ChargenRaceZoomHint')end),
            'camera guide remained above/in the model area')
        local panel=named(s,'appearanceEditor')
        for _,name in ipairs({'appearanceNext.hair','appearanceStatus'})do
            local node=named(s,name)
            assert(node.props.position.y+node.props.size.y<=panel.props.size.y,'appearance controls overflowed panel')
        end
        assert(named(s,'appearanceTraitsText') or named(s,'appearanceTabs'))
        assert(not walk(s.element.layout,function(n)return n.props and n.props.text=='ChargenRacePreviewEdit'end),
            'capable view still routed through the native appearance dialog')
    end
end
print('PASS: actual inline appearance owner/modules, latest queued tuple/NPC ACK, normalized race/sex/head/hair, forced default/finish, retry, foreign focus/current loads and logical/Retina panes')

do
    local e=engineFixture();e.raceRows={}
    for _,id in ipairs({'dark elf','imperial','argonian','breton','high elf','wood elf','nord','orc','khajiit','redguard'})do
        e.raceRows[#e.raceRows+1]={id=id,name=id}
    end
    local view=make(nil,nil,1728,1084,e);start(view);settle(view)
    for _,race in ipairs(e.raceRows)do assert(named(view,'appearanceRace.'..race.id),'race hidden behind scrollbar: '..race.id)end
    assert(not named(view,'sharedScrollbar'),'fitting race list still has a scrollbar')
end
print('PASS tall left pane shows all ten races without scrolling')

-- A preserved humanoid outfit must not distort a beast body. Wait on the
-- existing deferred equipment owner before native appearance apply, not merely
-- after the native receipt; no item is deleted or restored automatically.
for _,race in ipairs({'khajiit','argonian','custom_beast'})do
    local engine=engineFixture()
    engine.raceRows={{id='dark elf',name='Dark Elf'},{id=race,name=race}}
    local beast=make(nil,nil,nil,nil,engine)
    local boots,shirt,weapon={id='boots'},{id='shirt'},{id='weapon'}
    beast.equipment={Boots=boots,Shirt=shirt,CarriedRight=weapon};beast.inventory={boots,shirt,weapon}
    start(beast);settle(beast)
    assert(beast.equipment.Boots==boots and beast.footwearRequests==0,'humanoid preview changed its footwear')
    local calls=engine.applyCalls
    beast.delayUnequip=true
    press(beast,'appearanceRace.'..race);beast.step(4)
    press(beast,'appearanceContinue')
    assert(engine.applyCalls==calls and engine.finishCalls==0 and beast.equipment.Boots==boots,
        'pending boot removal did not block beast apply/Continue')
    beast.delayUnequip=false;beast.step(2);settle(beast)
    assert(beast.race==race and beast.equipment.Boots==nil and beast.inventory[1]==boots)
    assert(beast.equipment.Shirt==shirt and beast.equipment.CarriedRight==weapon,'preview changed unrelated slots')
    local removed=beast.footwearRequests
    press(beast,'appearanceSex.female');settle(beast)
    assert(beast.footwearRequests==removed and beast.equipment.Boots==nil,'sex edit repeated a completed removal')
    press(beast,'appearanceRace.dark elf');settle(beast)
    assert(beast.equipment.Boots==nil and beast.inventory[1]==boots,'returning to humanoid deleted or silently re-equipped boots')
    beast.api.engineHandlers.onInactive()
end
do
    local engine=engineFixture();engine.raceRows={{id='argonian',name='Argonian'}}
    local beast=make(nil,nil,nil,nil,engine);local boots={id='boots'}
    beast.equipment.Boots=boots;beast.rejectUnequip=true
    beast.mode=nil;beast.api.eventHandlers.Requiem_RacePreviewOpen({});beast.step(4)
    assert(engine.applyCalls==0 and named(beast,'appearanceRetry'),'equipment refusal did not expose the existing retry route')
    beast.rejectUnequip=false;press(beast,'appearanceRetry');beast.step(2);settle(beast)
    assert(beast.race=='argonian' and beast.equipment.Boots==nil)
    beast.api.engineHandlers.onInactive()

    engine=engineFixture();engine.raceRows={{id='argonian',name='Argonian'}}
    beast=make(nil,nil,nil,nil,engine);beast.equipment.Boots=boots;beast.delayUnequip=true
    beast.mode=nil;beast.api.eventHandlers.Requiem_RacePreviewOpen({});beast.step(4)
    local saved=beast.api.engineHandlers.onSave()
    local resumed=make(saved,'Console',nil,nil,engine);resumed.equipment.Boots=boots
    resumed.step(2);assert(resumed.equipment.Boots==boots and engine.applyCalls==0,'foreign-focus load removed gear')
    resumed.mode=nil;resumed.step(4);settle(resumed)
    assert(resumed.race=='argonian' and resumed.equipment.Boots==nil and engine.applyCalls==1)
    resumed.api.engineHandlers.onInactive()
end
print('PASS beast preview footwear: native race flag, deferred removal before apply, unrelated slots/items, pending Continue, retry, sex changes and current-save/foreign-focus recovery')
