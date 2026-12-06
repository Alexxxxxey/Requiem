-- Optional navigation's actual player + menu. The native-shaped UI fixture
-- preserves addMode's immediate Lua-stack update and setMode's delayed one.
local base='optional/requiem_ui/scripts/RequiemUI/'
local common=dofile(base..'common.lua')
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
local function find(layout,name)
    if layout.name==name then return layout end
    for _,child in ipairs(layout.content or {}) do
        local result=find(child,name);if result then return result end
    end
end
local function fixture(options)
    options=options or {}
    local f={stack={},events={},overrides={},messages={},triggers={},focus={},held={},modifiers={},visible={},
        -- OpenMW _getAllowedWindows is a name -> name set, not name -> boolean.
        allowed={Inventory='Inventory',Magic='Magic',Map='Map',Stats='Stats'},controls=true,dead=false,
        werewolf=false,charged=true,paused=false,settings={},loaded=options.loaded or {},actions={},
        screen={x=3200,y=1800},layer={x=1600,y=900},elements={},updates=0,destroys=0,
        setModes=0,adds={},removes={},favorites=0,perkshows=0,perkAttempts=0,override=false,
        perksAvailable=options.perksAvailable~=false,perksCanOpen=options.perksCanOpen~=false}
    f.settings.RequiemUI_NavigationEnabled=options.enabled
    f.settings[common.closeEnabledSettingKey]=options.closeEnabled
    local sections={
        [common.settingsGroupKey]={values=f.settings,subscribers={}},
        [common.closeModesGroupKey]={values={},subscribers={}},
        OMWInputBindings={values={},subscribers={}},
    }
    for _,section in pairs(sections) do
        function section:get(key) return self.values[key] end
        function section:subscribe(callback) self.subscribers[#self.subscribers+1]=callback end
    end
    f.sections=sections
    function f.change(sectionName,key,value)
        local section=assert(sections[sectionName])
        section.values[key]=value
        for _,callback in ipairs(section.subscribers) do callback(sectionName,key) end
    end
    local keys={}
    for index,name in ipairs({'Escape','Enter','NP_Enter','UpArrow','DownArrow','LeftArrow','RightArrow','W','A','S','D','Tab','I','E','R','H','Backspace','C'}) do
        keys[name]=index
    end
    setmetatable(keys,{__index=function(_,name) error('Invalid native KEY: '..name) end})
    f.KEY=keys
    local function mode() return f.stack[#f.stack] end
    local function queue(stack,opts)
        local visible={}
        if stack[#stack]=='Interface' then
            if opts and opts.windows then
                for _,window in ipairs(opts.windows) do visible[window]=true end
            else
                for window,allowed in pairs(f.allowed) do if allowed then visible[window]=true end end
            end
        end
        -- Native mutations are immediate even when setMode leaves its public
        -- Lua stack delayed. Engine UiModeChanged re-queries this current
        -- native state; it does not replay the obsolete event's old stack.
        f.nativeStack=copy(stack);f.nativeVisible=visible
        f.events[#f.events+1]={oldMode=f.lastMode,newMode=stack[#stack]}
        f.lastMode=stack[#stack]
    end
    local UI={WINDOW={Inventory='Inventory',Magic='Magic',Map='Map',Stats='Stats'},getMode=mode,
        getWindowsForMode=function(value) assert(value=='Interface');return f.allowed end,
        isWindowVisible=function(window) return f.visible[window]==true end,
        addMode=function(value,opts)
            if f.addError then error('native addMode fixture error') end
            f.stack[#f.stack+1]=value
            f.adds[#f.adds+1]={mode=value,options=copy(opts)}
            queue(f.stack,opts)
        end,
        removeMode=function(value)
            f.removes[#f.removes+1]=value
            for index=#f.stack,1,-1 do if f.stack[index]==value then table.remove(f.stack,index) end end
            queue(f.stack)
        end,
        setMode=function(value,opts)
            f.setModes=f.setModes+1
            -- The built-in UI does NOT update its Lua modeStack here.
            queue(value and {value} or {},opts)
        end}
    local I={UI=UI,MWUI={templates={textNormal={name='MWUITextNormal'}}},Controls={overrideUiControls=function(value)
        f.overrides[#f.overrides+1]=value;f.override=value
    end},RequiemFavorites={show=function()
        assert(mode()==nil,'favorites native-mode request started above a foreign menu')
        f.favorites=f.favorites+1;UI.addMode('QuickKeysMenu')
    end}}
    if not options.missingPerks then
        I.RequiemPerkMenu={
            isAvailable=function()
                if f.perksAvailableError then error('perk availability fixture error') end
                return f.perksAvailable
            end,
            canOpen=function()
                if f.perksCanOpenError then error('perk canOpen fixture error') end
                return mode()==nil and f.perksCanOpen
            end,
            show=function()
                assert(mode()==nil,'navigation did not release its Interface before perks')
                f.perkAttempts=f.perkAttempts+1
                if f.perksShowError then error('perk show fixture error') end
                if f.perksShowMode then UI.addMode(f.perksShowMode);return false end
                if f.perksShowRefused then return false end
                f.perkshows=f.perkshows+1;UI.addMode('Interface',{windows={}});return true
            end,
        }
    end
    local picker={registerKeyboardMenu=function(owner,isOpen,expected)
        f.focus[#f.focus+1]={owner=owner,isOpen=isOpen,mode=expected}
    end,unregisterKeyboardMenu=function(owner)
        for index=#f.focus,1,-1 do if f.focus[index].owner==owner then table.remove(f.focus,index) end end
    end,keyboardAllowed=function(owner)
        local top=f.focus[#f.focus]
        return top and top.owner==owner and top.isOpen() and mode()==top.mode or false
    end,navigationDirection=function(event)
        if event.withCtrl or event.withAlt or event.withShift or event.withSuper then return end
        if event.code==keys.UpArrow or event.code==keys.W then return -1 end
        if event.code==keys.DownArrow or event.code==keys.S then return 1 end
    end,isSelectionConfirmKey=function(event)
        return not (event.withCtrl or event.withAlt or event.withShift or event.withSuper)
            and (event.code==keys.Enter or event.code==keys.NP_Enter)
    end}
    local ui={TYPE={Widget='Widget',Image='Image',Text='Text'},ALIGNMENT={Start='Start',Center='Center'},
        texture=function(value) return value end,content=function(value) return value end,
        screenSize=function() return copy(f.screen) end,
        layers=setmetatable({indexOf=function(name) f.viewportReads=(f.viewportReads or 0)+1;assert(name=='Windows');return f.noLayer and nil or 1 end},
            {__index=function(_,index) assert(index==1);return {size=f.layer} end}),
        create=function(layout)
            if f.createError then error('native ui.create fixture error') end
            local element={layout=layout}
            function element:update()
                assert(not self.destroyed)
                if f.updateError then error('native ui.update fixture error') end
                f.updates=f.updates+1
            end
            function element:destroy()
                assert(not self.destroyed,'native element destroyed twice')
                self.destroyed=true;f.destroys=f.destroys+1
            end
            f.elements[#f.elements+1]=element;f.element=element;return element
        end,showMessage=function(value) f.messages[#f.messages+1]=value end}
    local modules={
        ['openmw.async']={callback=function(_,fn) return fn end},
        ['openmw.core']={contentFiles={has=function(name)
            for _,value in ipairs(f.loaded) do if value:lower()==name:lower() then return true end end
            return false
        end},isWorldPaused=function() return f.paused end,getGMST=function(key) return key end,
            l10n=function(context) assert(context=='RequiemUI' or context=='RequiemInventory' or context=='RequiemLoadout');return function(key) return key end end},
        ['scripts.Requiem.loadout_action_hints']={newMenu=function(active)
            return {update=function(screen,actions)f.hints=actions;f.hintScreen=copy(screen);return 48 end,
                onKeyPress=function()return false end,onFrame=function()
                    f.hintsVisible=active()
                    if f.hintsVisible and f.hintPressed then
                        for _,action in ipairs(f.hints or {})do
                            if action.key and f.hintPressed[action.key] and action.enabled~=false then action.run()end
                        end
                    end
                end,
                destroy=function()f.hints=nil;f.hintsVisible=false end}
        end},
        ['openmw.input']={KEY=keys,isKeyPressed=function(code) return f.held[code]==true end,
            isCtrlPressed=function() return f.modifiers.withCtrl==true end,
            isAltPressed=function() return f.modifiers.withAlt==true end,
            isShiftPressed=function() return f.modifiers.withShift==true end,
            isSuperPressed=function() return f.modifiers.withSuper==true end,
            getBooleanActionValue=function(id)
                assert(id==common.closeActionKey,'unknown close action');return f.actions[id]==true
            end,
            registerTriggerHandler=function(id,callback)
                assert(not f.triggers[id]);f.triggers[id]=callback
            end},
        ['openmw.storage']={playerSection=function(name)
            return assert(sections[name],'unexpected storage section: '..name)
        end},
        ['openmw.types']={Actor={isDead=function() return f.dead end},Player={
            CONTROL_SWITCH={Controls='Controls'},getControlSwitch=function() return f.controls end,
            isWerewolf=function() return f.werewolf end,isCharGenFinished=function() return f.charged end}},
        ['openmw.self']={},['openmw.interfaces']=I,['openmw.ui']=ui,
        ['openmw.util']={vector2=function(x,y) return {x=x,y=y} end,
            color={rgb=function(r,g,b) return {r=r,g=g,b=b} end}},
        ['scripts.Requiem.item_picker_ui']=picker,
        ['scripts.Requiem.guard_common']=dofile('scripts/Requiem/guard_common.lua'),
        ['scripts.RequiemUI.common']=common,
    }
    local env=setmetatable({require=function(id) return assert(modules[id],'unexpected import '..id) end},{__index=_G})
    local function load(path) local chunk=assert(loadfile(path));setfenv(chunk,env);return chunk() end
    modules['scripts.Requiem.poll_menu_keys']=load('scripts/Requiem/poll_menu_keys.lua')
    if options.loadouts then
        -- Install the real personal controllers and mode host. This fixture
        -- exercises selection/lease transitions; the body has its own view test.
        local localize=modules['openmw.core'].l10n
        modules['openmw.core'].l10n=function(scope)
            if scope=='RequiemUI' then return localize(scope) end
            return function(key)return key end
        end
        modules['scripts.Requiem.loadout_window_host']=load('scripts/Requiem/loadout_window_host.lua')
        modules['scripts.Requiem.loadout_columns']=load('scripts/Requiem/loadout_columns.lua')
        modules['scripts.Requiem.loadout_window_view']={new=function(spec)
            local shown=false
            return {setActiveCheck=function()end,isOpen=function()return shown end,
                show=function()
                    if f.refuseLoadout then error('body unavailable') end
                    shown=true
                end, hide=function()shown=false end,onFrame=function()end}
        end}
        for _,name in ipairs({'ingredient_database','consumable_database','spell_presentation','spell_catalog','equipment_stats',
            'spell_buying_description','magic_active_effects','potion_icon',
            'book_read_rules','item_inspection','carried_item','inventory_catalog','inventory_enchantment_presentation','channel_scroll_rules','channel_item_profiles'}) do
            modules['scripts.Requiem.'..name]={}
        end
        modules['scripts.Requiem.balance_config']={offhandThrowTest={enabled=true}}
        modules['scripts.Requiem.inventory_preview']={update=function()end,close=function()end}
        modules['scripts.Requiem.magic_window_extender_integration']={interface={}}
        for _,file in ipairs({'inventory_window','magic_window_player'}) do
            local owner=load('scripts/Requiem/'..file..'.lua')
            owner.engineHandlers.onInit()
            I[owner.interfaceName]=owner.interface
        end
    end
    I.RequiemLeveling={isGameplayReady=function()return f.charged or f.paperReady==true end}
    modules['scripts.Requiem.chargen_progress']=load('scripts/Requiem/chargen_progress.lua')
    modules['scripts.Requiem.gameplay_input']=load('scripts/Requiem/gameplay_input.lua')
    local gameplayInput=modules['scripts.Requiem.gameplay_input']
    gameplayInput.registerMenu('native-chargen',function()return not I.RequiemLeveling.isGameplayReady() end,true)
    f.gameplayInput=gameplayInput
    modules['scripts.Requiem.perk_text_layout']=load('scripts/Requiem/perk_text_layout.lua')
    f.closer=load(base..'menu_closer.lua')
    modules['scripts.RequiemUI.menu_closer']=f.closer
    f.menu=load(base..'navigation_menu.lua')
    modules['scripts.RequiemUI.navigation_menu']=f.menu
    f.script=load(base..'navigation_player.lua')
    I.RequiemUINavigation=f.script.interface
    f.I,f.ui,f.picker,f.mode=I,ui,picker,mode
    function f.flush()
        local count=0
        while #f.events>0 do
            count=count+1;assert(count<20,'mode cleanup event loop')
            local event=table.remove(f.events,1);f.stack=copy(f.nativeStack);f.visible=copy(f.nativeVisible)
            f.script.eventHandlers.UiModeChanged(event)
        end
    end
    function f.nativeTrigger(id)
        if f.override or not f.controls then return end
        if id=='Inventory' then
            if mode()==nil then UI.setMode('Interface')
            elseif mode()=='Interface' or mode()=='Container' then UI.removeMode(mode()) end
        elseif id=='Journal' then
            if mode()=='Journal' then UI.removeMode('Journal')
            elseif f.allowed.Magic then UI.addMode('Journal') end
        elseif id=='QuickKeysMenu' then
            if mode()=='QuickKeysMenu' then UI.removeMode('QuickKeysMenu')
            elseif not f.werewolf and f.charged then UI.addMode('QuickKeysMenu') end
        end
    end
    function f.dispatch(id,customFirst)
        if customFirst then f.triggers[id]();f.nativeTrigger(id)
        else f.nativeTrigger(id);f.triggers[id]() end
        f.flush()
    end
    function f.frame()
        f.script.engineHandlers.onFrame();f.flush()
    end
    function f.trigger(id,customFirst)
        f.dispatch(id,customFirst)
        -- Inventory waits through one complete frame before acquiring Interface.
        f.frame();f.frame()
    end
    function f.key(name,modifiers,keepHeld)
        local value={code=keys[name]}
        for key,flag in pairs(modifiers or {}) do value[key]=flag end
        f.held[value.code]=true;f.script.engineHandlers.onKeyPress(value)
        if not keepHeld then f.held[value.code]=nil;f.script.engineHandlers.onKeyRelease(value) end
        f.flush()
    end
    -- A native GUI may consume a key event before Lua receives it. Physical
    -- state still changes, so test this route without either key handler.
    function f.physical(name,pressed)
        f.held[keys[name]]=pressed or nil;f.frame()
    end
    function f.click(name)
        local node=assert(find(f.element.layout,'navigation.'..name),'missing menu widget '..name)
        assert(node.events.mouseRelease);node.events.mouseRelease({button=1});f.flush()
    end
    function f.hover(name)
        local node=assert(find(f.element.layout,'navigation.'..name),'missing menu widget '..name)
        assert(node.events.mouseMove);node.events.mouseMove({});f.flush()
    end
    function f.setting(value)
        f.change(common.settingsGroupKey,common.hubEnabledSettingKey,value);f.flush()
    end
    f.script.engineHandlers.onInit();f.flush()
    return f
end

local f=fixture()
assert(f.override and f.script.interface.isEnabled() and #f.overrides==1)
f.trigger('Inventory')
assert(f.menu.isOpen() and f.mode()=='Interface' and #f.focus==1)
assert(f.hints==nil and #f.elements==1,'Navigation creates only the compass, without a bottom hint surface')
assert(f.setModes==0 and #f.adds==1 and next(f.adds[1].options.windows)==nil,
    'navigation must acquire exactly one additive Interface, never delayed setMode')
assert(f.element.layout.props.size.x==360 and f.element.layout.props.size.y==360,
    'Retina UI uses a compact square in logical Windows-layer dimensions')
assert(f.element.layout.props.position.y==(f.layer.y-360)/2,'The compass has no unused footer inset')
-- There is no implicit selection on opening: Enter must not silently pick a
-- previous/default target, and hovering only highlights the intended direction.
f.key('Enter');assert(f.menu.isOpen() and #f.adds==1)
local stale=assert(find(f.element.layout,'navigation.Map')).events.mouseRelease
f.layer={x=1420,y=900};f.frame() -- Only a true rebuild invalidates old widget callbacks.
f.hover('Magic');assert(f.menu.isOpen() and #f.adds==1)
stale({button=1})
assert(f.menu.isOpen(),'a callback from a replaced layout must not select another window')
f.key('Enter')
assert(not f.menu.isOpen() and f.mode()=='Interface' and #f.focus==0)
assert(f.adds[#f.adds].options.windows[1]=='Magic')
f.trigger('Inventory',true)
assert(f.mode()==nil,'native Inventory trigger closes selected native panel')
f.trigger('Inventory',true);assert(f.menu.isOpen())
f.key('Escape');assert(not f.menu.isOpen() and f.mode()==nil)
stale({button=1});assert(f.mode()==nil,'a destroyed native widget cannot regain UI ownership')

-- Exactly four non-overlapping compass targets: perks is above, map below,
-- magic to the left and inventory to the right. Stats remains a foreign-window
-- takeover signal, not an extra target; favorites replaces native QuickKeys.
local compass={Perks={'UpArrow','W'},Magic={'LeftArrow','A'},Inventory={'RightArrow','D'},Map={'DownArrow','S'}}
local directionKeys={}
for _,keys in pairs(compass) do for _,key in ipairs(keys) do directionKeys[#directionKeys+1]=key end end
f=fixture();f.trigger('Inventory')
local rects={}
for name in pairs(compass) do
    local node=assert(find(f.element.layout,'navigation.'..name))
    assert(node.events and node.events.mouseRelease and node.events.mouseMove)
    local p,z=node.props.position,node.props.size
    assert(z.x>0 and z.y>0 and p.x>=0 and p.y>=0)
    assert(p.x+z.x<=f.element.layout.props.size.x and p.y+z.y<=f.element.layout.props.size.y,
        'compass target stays inside its root footprint: '..name)
    rects[name]={x=p.x,y=p.y,w=z.x,h=z.y,cx=p.x+z.x/2,cy=p.y+z.y/2}
end
assert(not find(f.element.layout,'navigation.Stats') and not find(f.element.layout,'navigation.Favorites'))
local function targetCount(node)
    local count=node.name and node.name:match('^navigation%.') and node.events and node.events.mouseRelease and 1 or 0
    for _,child in ipairs(node.content or {}) do count=count+targetCount(child) end
    return count
end
assert(targetCount(f.element.layout)==4,'the compass must expose exactly four choices')
local function descendantsOfType(node,kind,items)
    items=items or {}
    if node.type==kind then items[#items+1]=node end
    for _,child in ipairs(node.content or {}) do descendantsOfType(child,kind,items) end
    return items
end
local captions=descendantsOfType(f.element.layout,f.ui.TYPE.Text)
assert(#captions==4,'the compact compass has only four captions, without a footer or key hint')
for _,caption in ipairs(captions) do
    assert(caption.template==f.I.MWUI.templates.textNormal,
        'compass captions retain the native menu text template')
    assert(caption.props.autoSize==false,
        'native text autosizing must not replace the centered caption rectangle')
    assert(caption.props.textColor==nil,'unselected available captions inherit the native theme color')
end
local centers={Perks={180,86},Magic={86,180},Inventory={274,180},Map={180,274}}
for name,center in pairs(centers) do
    local node=assert(find(f.element.layout,'navigation.'..name))
    local caption=descendantsOfType(node,f.ui.TYPE.Text)[1]
    local offset=caption.props.position or {x=0,y=0}
    local x=node.props.position.x+offset.x+caption.props.size.x/2
    local y=node.props.position.y+offset.y+caption.props.size.y/2
    assert(x==center[1] and y==center[2],
        'the caption rectangle must be centered on its visible arrow arm: '..name)
    assert(caption.props.textAlignH==f.ui.ALIGNMENT.Center and caption.props.textAlignV==f.ui.ALIGNMENT.Center,
        'the native text must be centered within its fixed caption rectangle: '..name)
end
local images=descendantsOfType(f.element.layout,f.ui.TYPE.Image)
assert(#images==1 and images[1].props.resource.path=='textures/RequiemUI/navigation_cross.png',
    'the compass uses one owned cross texture, without rectangle highlights or geometric arrows')
f.hover('Magic')
local caption=descendantsOfType(assert(find(f.element.layout,'navigation.Magic')),f.ui.TYPE.Text)[1]
assert(caption.props.textColor.r==1 and caption.props.textColor.g==.3 and caption.props.textColor.b==0,
    'hover uses the familiar orange menu caption')
assert(find(f.element.layout,'navigation.Magic')).events.focusLoss({})
assert(caption.props.textColor==nil,'focus loss restores the native theme color')
for a,ra in pairs(rects) do
    for b,rb in pairs(rects) do
        if a<b then
            assert(ra.x+ra.w<=rb.x or rb.x+rb.w<=ra.x or ra.y+ra.h<=rb.y or rb.y+rb.h<=ra.y,
                'compass hit targets overlap: '..a..' / '..b)
        end
    end
end
assert(rects.Perks.cy<rects.Magic.cy and rects.Perks.cy<rects.Inventory.cy)
assert(rects.Map.cy>rects.Magic.cy and rects.Map.cy>rects.Inventory.cy)
assert(rects.Magic.cx<rects.Perks.cx and rects.Inventory.cx>rects.Perks.cx)
for target,keys in pairs(compass) do
    for _,key in ipairs(keys) do
        f=fixture();f.trigger('Inventory');f.key(key)
        assert(not f.menu.isOpen() and f.mode()=='Interface','a direction chooses immediately: '..key..' -> '..target)
        if target=='Perks' then assert(f.perkshows==1)
        else assert(f.adds[#f.adds].options.windows[1]==target and f.perkshows==0) end
    end
end
-- Hover only tints existing widgets, so the release already queued by the
-- same mouse click remains valid. Focus loss clears the optional Enter target.
f=fixture();f.trigger('Inventory')
local sameClick=assert(find(f.element.layout,'navigation.Inventory')).events.mouseRelease
f.hover('Inventory');sameClick({button=1});f.flush()
assert(not f.menu.isOpen() and f.adds[#f.adds].options.windows[1]=='Inventory')
f=fixture();f.trigger('Inventory');f.hover('Magic')
assert(find(f.element.layout,'navigation.Magic')).events.focusLoss({});f.key('Enter')
assert(f.menu.isOpen(),'Enter after hover focus loss cannot choose the previous target')
-- All modifiers are ignored, and already-held directions are latched when
-- acquiring the hub so a key pressed for movement cannot choose a menu.
for _,modifier in ipairs({'withCtrl','withAlt','withShift','withSuper'}) do
    f=fixture();f.trigger('Inventory')
    for _,key in ipairs(directionKeys) do f.key(key,{[modifier]=true});assert(f.menu.isOpen()) end
end
for _,key in ipairs(directionKeys) do
    f=fixture();f.held[f.KEY[key]]=true;f.trigger('Inventory')
    f.script.engineHandlers.onKeyPress{code=f.KEY[key]};f.flush()
    assert(f.menu.isOpen(),'opening must latch an already-held direction: '..key)
    f.held[f.KEY[key]]=nil;f.script.engineHandlers.onKeyRelease{code=f.KEY[key]}
    f.key(key);assert(not f.menu.isOpen(),'a released direction may choose on the next fresh press')
end
-- Choosing with a held WASD key must not choose another target when the hub
-- is reopened. Native repeats belong to the original press until release.
for _,key in ipairs({'W','A','S','D'}) do
    f=fixture();f.trigger('Inventory');f.key(key,nil,true)
    assert(not f.menu.isOpen() and f.mode()=='Interface')
    f.trigger('Inventory');f.trigger('Inventory');assert(f.menu.isOpen())
    local additions,perkshows=#f.adds,f.perkshows
    for _=1,3 do f.script.engineHandlers.onKeyPress{code=f.KEY[key]};f.flush() end
    assert(f.menu.isOpen() and #f.adds==additions and f.perkshows==perkshows,
        'held movement-key repeats cannot select a reopened compass: '..key)
    f.held[f.KEY[key]]=nil;f.script.engineHandlers.onKeyRelease{code=f.KEY[key]}
    f.key(key);assert(not f.menu.isOpen(),'a fresh movement-key press selects after release: '..key)
end

-- SDL/MyGUI can consume letter key events while GUI text input is active.
-- Directions must still work from the physical state observed each
-- frame, while sharing one press latch with any delivered Lua key event.
local function assertChosen(value,target,reason)
    assert(not value.menu.isOpen() and value.mode()=='Interface',reason)
    if target=='Perks' then assert(value.perkshows==1,reason)
    else assert(value.adds[#value.adds].options.windows[1]==target and value.perkshows==0,reason) end
end
for target,keys in pairs(compass) do
    for _,key in ipairs(keys) do
        f=fixture();f.trigger('Inventory');f.physical(key,true)
        assertChosen(f,target,'a physical direction must work without a Lua key event: '..key)
        local additions,attempts=#f.adds,f.perkAttempts
        f.script.engineHandlers.onKeyPress{code=f.KEY[key]};f.flush();f.frame()
        assert(#f.adds==additions and f.perkAttempts==attempts,
            'a late key event must not duplicate a polled press: '..key)
    end
end
for target,keys in pairs(compass) do
    for _,key in ipairs(keys) do
        f=fixture();f.held[f.KEY[key]]=true;f.trigger('Inventory');f.frame()
        assert(f.menu.isOpen(),'a physical direction held before opening must remain latched: '..key)
        f.physical(key,false);assert(f.menu.isOpen())
        f.physical(key,true)
        assertChosen(f,target,'a physical release and fresh press must rearm without Lua key events: '..key)
    end
end
-- A failed perk opener immediately restores this hub. Its original physical
-- press must not retry through polling or repeat events while the key is held.
for _,eventFirst in ipairs({false,true}) do
    f=fixture();f.perksShowRefused=true;f.trigger('Inventory')
    if eventFirst then f.key('W',nil,true) else f.physical('W',true) end
    assert(f.menu.isOpen() and f.perkAttempts==1 and f.perkshows==0)
    f.frame();f.script.engineHandlers.onKeyPress{code=f.KEY.W};f.flush();f.frame()
    assert(f.menu.isOpen() and f.perkAttempts==1,
        'polling and key events must share the refused press latch')
    f.perksShowRefused=false;f.frame()
    assert(f.menu.isOpen() and f.perkAttempts==1,'an opener becoming available cannot reuse a held press')
    f.physical('W',false);f.physical('W',true)
    assert(f.perkshows==1 and f.perkAttempts==2 and not f.menu.isOpen())
end
for _,modifier in ipairs({'withCtrl','withAlt','withShift','withSuper'}) do
    for _,key in ipairs(directionKeys) do
        f=fixture();f.trigger('Inventory');f.modifiers[modifier]=true;f.physical(key,true)
        assert(f.menu.isOpen(),'physical polling must preserve the modifier guard: '..modifier..' + '..key)
        f.modifiers[modifier]=nil;f.frame()
        assert(f.menu.isOpen(),'releasing a modifier alone cannot select with an already-held direction')
        f.physical(key,false);f.physical(key,true)
        assert(not f.menu.isOpen(),'a fresh unmodified physical direction rearms after release: '..key)
    end
end
f=fixture();f.perksAvailable=false;f.trigger('Inventory');f.physical('W',true)
assert(f.menu.isOpen() and f.perkAttempts==0,'polling must honor the destination availability guard')
f.perksAvailable=true;f.frame()
assert(f.menu.isOpen() and f.perkAttempts==0,'availability changes cannot reuse a held direction')
f.physical('W',false);f.physical('W',true);assert(f.perkshows==1)
local physicalBlockers={
    ['foreign keyboard focus']=function(value)
        value.picker.registerKeyboardMenu('ForeignPopup',function() return true end,'Interface')
    end,
    ['disabled hub']=function(value) value.setting(false) end,
    ['native window takeover']=function(value) value.visible.Stats=true end,
}
for name,block in pairs(physicalBlockers) do
    f=fixture();f.trigger('Inventory');local additions=#f.adds;block(f);f.physical('W',true)
    assert(not f.menu.isOpen() and f.perkAttempts==0 and #f.adds==additions,
        'physical polling must not choose after '..name)
end

-- The installed tabToClose polls its selected physical key in onFrame, then
-- setMode(nil) on the rising edge when the current mode is Interface. Preserve
-- this documented input model without importing or editing the external mod.
for _,navigationFirst in ipairs({false,true}) do
    f=fixture()
    local previous=false
    local function closerFrame()
        local pressed=f.held[f.KEY.Tab]==true
        if pressed and not previous and f.mode()=='Interface' then f.I.UI.setMode(nil) end
        previous=pressed
    end
    local function frame()
        if navigationFirst then f.script.engineHandlers.onFrame();closerFrame()
        else closerFrame();f.script.engineHandlers.onFrame() end
        f.flush()
    end
    f.held[f.KEY.Tab]=true;f.dispatch('Inventory',navigationFirst)
    assert(f.mode()==nil and not f.menu.isOpen(),'Inventory opening must not enter Interface during its trigger')
    frame()
    assert(f.mode()==nil and not f.menu.isOpen(),'skip the complete opening frame before acquiring Interface')
    frame()
    assert(f.menu.isOpen() and f.mode()=='Interface','held Inventory survives a physical-key close poll in either order')
    frame();assert(f.menu.isOpen(),'a held opening key must not close or requeue the hub')
    f.held[f.KEY.Tab]=nil;frame()
    f.held[f.KEY.Tab]=true;f.dispatch('Inventory',navigationFirst);frame()
    assert(not f.menu.isOpen() and f.mode()==nil,'a fresh Inventory press still closes the hub')
end

-- The delay belongs to Inventory, not a hardcoded physical Tab key. A remapped
-- key or an arbitrary controller/mod trigger follows exactly the same route.
for _,physical in ipairs({'I','none'}) do
    f=fixture()
    if physical~='none' then f.held[f.KEY[physical]]=true end
    f.dispatch('Inventory');f.frame()
    assert(f.mode()==nil and not f.menu.isOpen())
    f.frame();assert(f.menu.isOpen(),'Inventory queue must not depend on a specific physical key')
end

-- A canceled request cannot appear later after its blocker has disappeared.
local cancellations={
    ['second Inventory']=function(value) value.dispatch('Inventory') end,
    ['explicit close']=function(value) value.script.interface.close();value.flush() end,
    ['foreign mode']=function(value)
        value.I.UI.addMode('Dialogue');value.flush();value.frame()
        value.I.UI.removeMode('Dialogue');value.flush()
    end,
    ['disabled selector']=function(value) value.setting(false) end,
    ['death']=function(value) value.dead=true;value.frame();value.dead=false end,
    ['controls unavailable']=function(value) value.controls=false;value.frame();value.controls=true end,
    ['paused world']=function(value) value.paused=true;value.frame();value.paused=false end,
    ['native permissions unavailable']=function(value)
        local allowed=value.allowed;value.allowed={};value.frame();value.allowed=allowed
    end,
    ['load']=function(value) value.script.engineHandlers.onLoad();value.flush() end,
    ['inactive']=function(value) value.script.engineHandlers.onInactive();value.flush() end,
    ['Journal']=function(value)
        value.dispatch('Journal');assert(value.mode()=='Journal')
        value.I.UI.removeMode('Journal');value.flush()
    end,
    ['QuickKeysMenu']=function(value)
        value.dispatch('QuickKeysMenu');assert(value.mode()=='QuickKeysMenu')
        value.I.UI.removeMode('QuickKeysMenu');value.flush()
    end,
    ['unavailable Journal']=function(value) value.allowed.Magic=false;value.dispatch('Journal') end,
    ['unavailable QuickKeysMenu']=function(value) value.charged=false;value.dispatch('QuickKeysMenu') end,
}
for name,cancel in pairs(cancellations) do
    f=fixture();f.dispatch('Inventory');cancel(f);f.frame();f.frame()
    assert(not f.menu.isOpen() and f.mode()==nil and #f.focus==0,
        'pending Inventory must be discarded after '..name)
    for _,addition in ipairs(f.adds) do
        assert(addition.mode~='Interface','canceled Inventory must never acquire an Interface after '..name)
    end
end

f=fixture();f.dispatch('Inventory')
f.script.eventHandlers.UiModeChanged{oldMode=nil,newMode='Interface'}
f.frame();f.frame()
assert(f.menu.isOpen(),'a stale mode event must not cancel Inventory when the current mode is empty')
f=fixture();f.dispatch('Inventory');assert(f.script.interface.show());f.flush()
f.frame();f.frame()
assert(f.menu.isOpen() and #f.adds==1,'public immediate show consumes the queued request instead of duplicating it')
f=fixture();f.createError=true;f.dispatch('Inventory');f.frame();f.frame()
f.createError=false;f.frame();f.frame()
assert(f.mode()==nil and not f.menu.isOpen() and #f.focus==0,
    'an unsuccessful queued opening must not silently retry on later frames')

for _,name in ipairs({'Inventory','Magic','Map','Perks'}) do
    f=fixture();f.trigger('Inventory');f.click(name)
    assert(not f.menu.isOpen() and f.mode()=='Interface')
    if name=='Perks' then assert(f.perkshows==1)
    else assert(f.adds[#f.adds].options.windows[1]==name) end
end

for _,target in ipairs({'Inventory','Magic'}) do
    f=fixture{loadouts=true};f.trigger('Inventory')
    local owner=f.I['Requiem'..target..'Window']
    if target=='Inventory' then f.click(target) else f.key('LeftArrow') end
    assert(owner.isOpen() and not f.menu.isOpen() and f.mode()=='Interface')
    assert(#f.stack==1 and #f.focus==1 and f.focus[1].owner=='RequiemLoadout.'..target)
    assert(next(f.adds[#f.adds].options.windows)==nil,'owned pane received only its blank host')
    owner.close();f.flush();assert(not owner.isOpen() and not f.mode() and #f.focus==0)

    f.refuseLoadout=true;f.trigger('Inventory');f.click(target)
    assert(not owner.isOpen() and f.menu.isOpen() and #f.stack==1 and #f.focus==1,
        'failed body must return to exactly one focused picker')
    f.refuseLoadout=false;f.click(target);assert(owner.isOpen() and not f.menu.isOpen())
    owner.close();f.flush()
    f.allowed[target]=false;f.trigger('Inventory');f.click(target)
    assert(f.menu.isOpen() and not owner.isOpen(),'disallowed native destination cannot acquire the custom host')
end

-- Actual current native allowed-window permissions, not chargen assumptions.
f=fixture();f.allowed.Magic=false;f.trigger('Inventory');f.click('Magic')
assert(f.menu.isOpen() and #f.adds==1,'unavailable native windows cannot be opened with mouse')
local disabledCaption=descendantsOfType(assert(find(f.element.layout,'navigation.Magic')),f.ui.TYPE.Text)[1]
assert(disabledCaption.props.textColor and disabledCaption.props.textColor.r<1,
    'unavailable windows use a muted caption instead of the selected orange')
f.hover('Magic')
assert(disabledCaption.props.textColor.r<1,'hover cannot give an unavailable window the selected color')
f.key('LeftArrow');assert(f.menu.isOpen(),'unavailable native windows cannot be opened with keyboard')
f.key('A');assert(f.menu.isOpen(),'unavailable native windows cannot be opened with WASD')
f.allowed.Magic='Magic';f.key('A');assert(not f.menu.isOpen())
-- Perks availability is independent of the hub Interface. The public canOpen
-- gate may require nil-mode, so it must run after releasing the hub's lease.
f=fixture();f.trigger('Inventory');f.key('UpArrow')
assert(f.perkshows==1 and f.perkAttempts==1)
for _,restriction in ipairs({'Stats','missing','unavailable','availability error','canOpen false','canOpen error','show refused','show error'}) do
    f=fixture{missingPerks=restriction=='missing',perksAvailable=restriction~='unavailable'}
    if restriction=='Stats' then f.allowed.Stats=false
    elseif restriction=='availability error' then f.perksAvailableError=true
    elseif restriction=='canOpen false' then f.perksCanOpen=false
    elseif restriction=='canOpen error' then f.perksCanOpenError=true
    elseif restriction=='show refused' then f.perksShowRefused=true
    elseif restriction=='show error' then f.perksShowError=true end
    f.trigger('Inventory');f.key('UpArrow')
    assert(f.perkshows==0 and f.menu.isOpen() and f.mode()=='Interface' and #f.focus==1,
        'unavailable/refused perks must safely keep or restore the hub: '..restriction)
end
for _,method in ipairs({'isAvailable','canOpen','show'}) do
    f=fixture();f.I.RequiemPerkMenu[method]=nil;f.trigger('Inventory');f.key('UpArrow')
    assert(f.perkshows==0 and f.menu.isOpen() and f.mode()=='Interface' and #f.focus==1,
        'an incomplete public perk interface must keep or restore the hub: '..method)
end
f=fixture();f.perksShowMode='Dialogue';f.trigger('Inventory');f.key('UpArrow')
assert(not f.menu.isOpen() and f.mode()=='Dialogue' and #f.focus==0,
    'a refused perk request cannot restore the hub over a newly acquired foreign mode')
f=fixture();for key in pairs(f.allowed) do f.allowed[key]=false end
f.trigger('Inventory');assert(not f.menu.isOpen() and f.mode()==nil)
f=fixture();f.controls=false;f.trigger('Inventory');assert(f.mode()==nil)
f.controls=true;f.dead=true;f.trigger('Inventory');assert(f.mode()==nil)
f.dead=false;f.paused=true;f.trigger('Inventory');assert(f.mode()==nil)

-- Native inventory permission is enabled when the player activates the papers,
-- before leaving the tutorial (isCharGenFinished still false). The native Tab
-- route must obey those permissions rather than the gameplay-action unlock.
f=fixture();f.charged=false;f.perksAvailable=false
for key in pairs(f.allowed)do f.allowed[key]=false end
f.trigger('Inventory');assert(f.mode()==nil and not f.menu.isOpen(),
    'the companion must not enable native windows before the tutorial does')
f.allowed.Inventory='Inventory';f.allowed.Stats='Stats'
assert(not f.gameplayInput.allowed() and f.gameplayInput.menuAllowed(),
    'early native UI navigation must not lift the strict gameplay shortcut gate')
f.trigger('Inventory');assert(f.menu.isOpen() and f.mode()=='Interface' and not f.charged,
    'native Inventory must open as soon as papers enable it, before tutorial completion')
f.key('UpArrow');assert(f.menu.isOpen() and f.perkshows==0,
    'early inventory access must not bypass the confirmed-profile gate for perks')
f.key('RightArrow');assert(f.mode()=='Interface' and f.visible.Inventory and not f.menu.isOpen(),
    'the early selector must hand off to the native enabled inventory window')
f.trigger('Inventory');assert(f.mode()==nil)
f.allowed.Magic='Magic';f.trigger('Journal');assert(f.mode()=='Journal' and not f.charged,
    'native Journal keeps its own Magic permission before final tutorial completion')
f.trigger('Journal');assert(f.mode()==nil)
f.trigger('QuickKeysMenu');assert(f.mode()==nil,
    'QuickKeys must wait for the committed paper-stage profile')
f.paperReady=true;f.trigger('QuickKeysMenu');assert(f.mode()=='QuickKeysMenu' and not f.charged,
    'QuickKeys must be available after the paper-stage commit')
f.trigger('QuickKeysMenu',true);assert(f.mode()==nil)
local editorActive=true
f.gameplayInput.registerMenu('RequiemChargenEditor',function()return editorActive end)
f.trigger('Inventory');assert(f.mode()==nil and not f.menu.isOpen(),
    'an active class/sign window must block navigation before its native host propagates')
editorActive=false;f.controls=false;f.trigger('Inventory');assert(f.mode()==nil)
f.controls=true;f.trigger('Inventory');assert(f.menu.isOpen())
f.key('Escape');assert(f.mode()==nil)

-- Native Journal and QuickKeys permissions/closing survive a UI override.
f=fixture();f.allowed.Magic=false;f.trigger('Journal');assert(f.mode()==nil)
f.allowed.Magic='Magic';f.trigger('Journal');assert(f.mode()=='Journal')
f.trigger('Journal',true);assert(f.mode()==nil)
f.trigger('Inventory');f.trigger('Journal');assert(f.menu.isOpen() and f.mode()=='Interface',
    'Journal cannot replace an open Requiem selector')
f.key('Escape');f.charged=false;f.trigger('QuickKeysMenu');assert(f.mode()==nil)
f.charged=true;f.werewolf=true;f.trigger('QuickKeysMenu')
assert(f.mode()==nil and f.messages[#f.messages]=='sWerewolfRefusal')
f.werewolf=false;f.trigger('QuickKeysMenu');assert(f.mode()=='QuickKeysMenu')
f.trigger('QuickKeysMenu',true);assert(f.mode()==nil)
f.trigger('Inventory');f.trigger('QuickKeysMenu');assert(f.menu.isOpen() and f.mode()=='Interface',
    'QuickKeysMenu cannot replace an open Requiem selector')
for _,mode in ipairs({'ChargenName','ChargenClassCreate','ChargenRace','ChargenBirth',
    'Console','Interface','Barter','Journal','Alchemy','Enchanting'}) do
    f=fixture();f.I.UI.addMode(mode);f.flush();local adds=#f.adds
    for _,id in ipairs({'Journal','QuickKeysMenu'}) do
        if mode~=id then
            f.trigger(id)
            assert(f.mode()==mode and #f.adds==adds,'native shortcut opened over '..mode)
        end
    end
end

-- Modes outside the default close list retain their stack and targets.
for _,mode in ipairs({'Barter','Alchemy','Enchanting','Console','MainMenu'}) do
    f=fixture();f.I.UI.addMode(mode);f.flush();local adds=#f.adds
    f.trigger('Inventory');assert(f.mode()==mode and #f.adds==adds and not f.menu.isOpen())
end
for _,mode in ipairs({'Interface','Container','Book','Scroll','Journal','Rest','QuickKeysMenu','Repair'}) do
    for _,customFirst in ipairs({false,true}) do
        f=fixture();f.I.UI.addMode('Dialogue');f.I.UI.addMode(mode);f.flush()
        f.trigger('Inventory',customFirst)
        assert(f.mode()==nil and #f.stack==0 and not f.menu.isOpen(),
            'Inventory closes the entire permitted stack: '..mode)
    end
end
f=fixture();f.I.UI.addMode('Dialogue');f.I.UI.addMode('Container');f.flush()
f.trigger('Inventory');assert(f.mode()==nil and #f.stack==0)
-- Disabling the optional closer preserves the earlier native close behavior.
f=fixture{closeEnabled=false};f.I.UI.addMode('Dialogue');f.I.UI.addMode('Container');f.flush()
f.trigger('Inventory');assert(f.mode()=='Dialogue' and #f.stack==1)
f=fixture();f.trigger('Inventory');f.I.UI.addMode('Dialogue');f.flush()
assert(not f.menu.isOpen() and #f.focus==0 and f.mode()=='Dialogue' and #f.stack==1,
    'foreign mode obscuring hub must not retain a hidden navigation Interface')
f=fixture();f.trigger('Inventory')
f.I.UI.addMode('Interface',{windows={'Stats'}});f.flush()
assert(not f.menu.isOpen() and f.mode()=='Interface',
    'foreign Interface keeps its mode after navigation widgets are removed')

-- Delayed messages describe older UI states. The newly acquired current mode,
-- native window visibility and keyboard focus must decide ownership instead.
f=fixture();f.trigger('Inventory')
local removed=#f.removes
for _,data in ipairs({{oldMode='Interface',newMode=nil},{oldMode=nil,newMode='Interface'},
    {oldMode='Dialogue',newMode=nil},{oldMode='Interface',newMode='Interface'}}) do
    f.script.eventHandlers.UiModeChanged(data)
    assert(f.menu.isOpen() and f.mode()=='Interface' and #f.removes==removed,
        'an out-of-date mode event cannot close a fresh navigation hub')
end
f.script.engineHandlers.onKeyRelease({}) -- Missing native code must be harmless.
f.key('Escape');f.trigger('Inventory')
f.script.eventHandlers.UiModeChanged{oldMode='Interface',newMode=nil}
f.script.eventHandlers.UiModeChanged{oldMode=nil,newMode='Interface'}
assert(f.menu.isOpen(),'events from the previous hub cannot close the reopened instance')
f.visible.Stats=true
f.script.eventHandlers.UiModeChanged{oldMode=nil,newMode=nil}
assert(not f.menu.isOpen() and f.mode()=='Interface',
    'actual visible native takeover wins even when a queued event has stale mode values')

-- A newer Requiem popup can share Interface and must survive stale cleanup.
f=fixture();f.trigger('Inventory')
f.picker.registerKeyboardMenu('ForeignPopup',function() return true end,'Interface')
f.script.engineHandlers.onFrame();f.flush()
assert(not f.menu.isOpen() and f.mode()=='Interface' and #f.focus==1)

f=fixture();f.trigger('Inventory');f.layer={x=1280,y=720}
f.script.engineHandlers.onFrame()
assert(f.updates==1 and f.element.layout.props.size.x==288 and f.element.layout.props.size.y==288)
f.hover('Magic');local updates=f.updates
local staleHover=assert(find(f.element.layout,'navigation.Map')).events.mouseMove
f.hover('Inventory');assert(f.updates==updates+1,'a new hover highlights without opening')
f.layer={x=1200,y=700};f.frame();assert(f.updates==updates+2)
staleHover({});assert(f.updates==updates+2,'a replaced layout cannot change the current highlight')
f.key('Enter',{withCtrl=true});assert(f.menu.isOpen(),'modified confirm is ignored')
f.key('Escape');assert(not f.menu.isOpen())

f=fixture();f.trigger('Inventory');f.setting(false)
assert(not f.menu.isOpen() and f.mode()==nil and not f.override and #f.focus==0)
assert(#f.overrides==2 and f.overrides[2]==false)
f.setting(false);assert(#f.overrides==2,'do not release an override we no longer own')
f.trigger('Inventory');assert(f.mode()=='Interface' and f.setModes==1,'disabled hub restores native controls')
f.trigger('Inventory');f.setting(true);assert(f.override and #f.overrides==3)
f.trigger('Inventory');f.script.engineHandlers.onLoad();f.flush()
assert(not f.menu.isOpen() and f.mode()==nil and #f.focus==0 and f.override)
f.trigger('Inventory');f.script.engineHandlers.onInactive();f.flush()
assert(not f.override and not f.menu.isOpen() and f.mode()==nil)
f.script.engineHandlers.onFrame();assert(f.override,'reactivated optional host can reclaim its enabled override')

for _,file in ipairs({'UiModes.omwscripts','UiModes.omwscripts.esp','UIMODES.OMWSCRIPTS.ESP'}) do
    f=fixture{loaded={file}}
    assert(not f.override and #f.overrides==0 and #f.messages==1)
    assert(f.messages[1]=='NavigationUiModesConflict')
    f.setting(true);f.script.engineHandlers.onLoad();f.flush()
    assert(#f.overrides==0 and #f.messages==1,'UiModes coexistence never overwrites Controls or spams warnings')
    assert(not f.script.interface.show(),'conflicted hub cannot open through its public interface')
    f.I.RequiemFavorites.show();f.flush();assert(f.favorites==1,'favorites remains available with UiModes')
end
f=fixture{enabled=false,loaded={'UiModes.omwscripts'}}
assert(#f.overrides==0 and #f.messages==0)
f=fixture{enabled=false}
assert(not f.script.interface.isEnabled() and #f.overrides==0)
f.trigger('Inventory');assert(f.mode()=='Interface' and not f.menu.isOpen(),
    'an initially disabled companion must leave builtin Inventory active')
for _,customFirst in ipairs({false,true}) do
    f=fixture{enabled=false}
    f.trigger('QuickKeysMenu',customFirst)
    assert(f.mode()=='QuickKeysMenu' and not f.menu.isOpen() and not f.override,
        'disabled navigation must preserve the native QuickKeys trigger for the Favorites replacement')
    f.trigger('QuickKeysMenu',customFirst)
    assert(f.mode()==nil,'disabled navigation must preserve native QuickKeys closing')
end

-- Closer is independent of the navigation override, permissions and pause.
-- setMode's delayed public stack prevents builtin Inventory from reopening a
-- dismissed window regardless of handler order when the hub is disabled.
for _,customFirst in ipairs({false,true}) do
    for _,mode in ipairs({'Interface','Container','Journal','Book','Dialogue'}) do
        f=fixture{enabled=false};f.I.UI.addMode(mode);f.flush()
        f.trigger('Inventory',customFirst)
        assert(not f.override and not f.menu.isOpen() and f.mode()==nil,
            'disabled hub must close permitted menus without native reopen: '..mode)
        assert(#f.overrides==0)
    end
end
-- Without the navigation override, builtin Inventory can remove its current
-- Interface/Container before our callback sees it, or queue that pop after
-- our close-all request. Preserve that native fallback; its underlying
-- opt-out Dialogue is not independently eligible for forced dismissal.
for _,mode in ipairs({'Interface','Container'}) do
    for _,customFirst in ipairs({false,true}) do
        f=fixture{enabled=false}
        f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..'Dialogue',false)
        f.I.UI.addMode('Dialogue');f.I.UI.addMode(mode);f.flush()
        f.trigger('Inventory',customFirst)
        assert(f.mode()=='Dialogue' and #f.stack==1 and not f.menu.isOpen())
    end
end
f=fixture{enabled=false};f.controls=false;f.dead=true;f.paused=true
f.I.UI.addMode('Book');f.flush();f.trigger('Inventory')
assert(f.mode()==nil,'closing a dismissible window must not depend on gameplay-open permissions')
f=fixture{enabled=false,closeEnabled=false};f.I.UI.addMode('Journal');f.flush()
f.trigger('Inventory');assert(f.mode()=='Journal' and f.setModes==0,
    'both optional features disabled retain the native foreign-mode behavior')

-- Physical polling survives GUI consumption (no trigger/key event delivered).
f=fixture();f.I.UI.addMode('Dialogue');f.flush();f.held[f.KEY.Tab]=true;f.frame()
assert(f.mode()==nil and f.setModes==1)
f.I.UI.addMode('Journal');f.flush();f.frame()
assert(f.mode()=='Journal','a held physical close key must not close the next window')
f.held[f.KEY.Tab]=nil;f.frame();f.held[f.KEY.Tab]=true;f.frame()
assert(f.mode()==nil)
f=fixture();f.trigger('Inventory');f.held[f.KEY.Tab]=true;f.frame()
assert(not f.menu.isOpen() and f.mode()==nil and #f.focus==0,
    'physical-only close tears down real selector widgets and keyboard focus')
f=fixture();f.held[f.KEY.Tab]=true;f.script.engineHandlers.onLoad();f.flush()
f.I.UI.addMode('Book');f.flush();f.frame()
assert(f.mode()=='Book','loading latches the already-held physical close key')
f.held[f.KEY.Tab]=nil;f.frame();f.held[f.KEY.Tab]=true;f.frame();assert(f.mode()==nil)

-- Changed storage has separate subscribers for navigation and close behavior.
f=fixture();f.I.UI.addMode('Dialogue');f.flush()
f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..'Dialogue',false)
f.trigger('Inventory');assert(f.mode()=='Dialogue','mode opt-out is read by actual closer')
f=fixture();f.I.UI.addMode('Book');f.flush()
f.change('OMWInputBindings',common.closeBindingSettingKey,{})
f.held[f.KEY.Tab]=true;f.frame();assert(f.mode()=='Book','cleared close binding disables raw Tab')
f.actions[common.closeActionKey]=true;f.frame();assert(f.mode()=='Book',
    'configured gameplay close action is suppressed while the native menu is open')
f=fixture();f.dispatch('Inventory');f.I.UI.addMode('Book')
f.held[f.KEY.Tab]=true;f.frame();f.frame();f.frame()
assert(f.mode()==nil and not f.menu.isOpen(),'physical dismissal cancels a pending hub open')

f=fixture();f.trigger('Inventory')
f.held[f.KEY.Escape]=true
assert(pcall(f.frame),'Polled Escape must close navigation without a raw key event or visible footer')
assert(not f.menu.isOpen() and f.hints==nil and f.element.destroyed and f.mode()==nil)
for _,name in ipairs({'Enter','NP_Enter'})do
    f=fixture();f.trigger('Inventory');f.hover('Map');f.held[f.KEY[name]]=true
    f.frame()
    assert(not f.menu.isOpen() and f.adds[#f.adds].options.windows[1]=='Map',
        'The existing player poll keeps '..name..' confirmation without a hint surface')
end

-- Failures must not leave a stranded Interface or keyboard focus.
f=fixture();f.createError=true;assert(not f.script.interface.show())
assert(f.mode()==nil and #f.focus==0)
f=fixture();f.addError=true;assert(not f.script.interface.show())
assert(f.mode()==nil and #f.focus==0 and f.destroys==1)
f=fixture();f.trigger('Inventory');f.updateError=true;f.layer={x=1000,y=700}
f.script.engineHandlers.onFrame();f.flush()
assert(f.mode()==nil and not f.menu.isOpen() and #f.focus==0)
print('PASS: optional navigation, native trigger permissions, exclusive override and UI lifecycle')
