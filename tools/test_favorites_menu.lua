-- Native layout contracts and input lifecycle; no game renderer is exercised.
package.path='optional/requiem_ui/?.lua;'..package.path
local chords=require('scripts.RequiemUI.favorites_bindings')
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
local function walk(layout,fn,x,y)
    local p=layout.props and layout.props.position or {x=0,y=0}
    x,y=(x or 0)+p.x,(y or 0)+p.y
    local result=fn(layout,x,y)
    if result then return result end
    for _,child in ipairs(layout.content or {}) do
        result=walk(child,fn,x,y);if result then return result end
    end
end
local function named(state,name)
    return walk(state.element.layout,function(node) if node.name==name then return node end end)
end
local function click(state,name)
    local node=assert(named(state,name),'Missing interactive widget '..name)
    local callback=node.events and (node.events.mouseRelease or node.events.mouseClick)
    assert(callback)
    return callback({button=1})
end
local function hover(state,id)
    return assert(named(state,'favoritesRow.'..id)).events.mouseMove({})
end
local function fixture()
    local state={mode=nil,screen={x=3200,y=1800},layer={x=1600,y=900},snapshotCount=0,
        bindings=chords.new(),assigned={},unbound={},activated={},messages={},added=0,removed=0,updates=0,destroys=0,
        sources={inventory=true,magic=true},focus={},entries={},selectionAreaAlpha=.50,windowAlpha=.60}
    for index=1,28 do
        state.entries[index]={id='entry'..index,name='Item '..index,kind=index%2==0 and 'spell' or 'item',
            category=({'weapon','apparel','magic','consumable','other'})[(index-1)%5+1],
            count=index==1 and 3 or 1,icon=index%3==0 and 'icons/test.dds' or nil,
            equipped=index==1,selected=index==3}
    end
    state.entries[3].effectIcons={'health.dds','carry.dds','unarmed.dds'}
    local keyNames={'Escape','Enter','NP_Enter','Delete','Backspace','UpArrow','DownArrow','LeftArrow','RightArrow',
        'Home','End','LeftShift','RightShift','LeftCtrl','RightCtrl','LeftAlt','RightAlt','LeftSuper','RightSuper','W','S','A','D','E','Q','K'}
    local keys={}
    for index,name in ipairs(keyNames) do keys[name]=index end
    setmetatable(keys,{__index=function(_,name) error('Unknown native key '..tostring(name)) end})
    state.keys=keys
    local interfaces={MWUI={templates={textHeader={}}},UI={
        getMode=function() return state.mode end,
        addMode=function(mode,options)
            assert(state.mode==nil and mode=='QuickKeysMenu')
            if state.addError then error('Fixture add mode error') end
            state.mode=mode;state.added=state.added+1
        end,
        removeMode=function(mode)
            assert(mode=='QuickKeysMenu');state.removed=state.removed+1
            if state.mode=='QuickKeysMenu' then state.mode=nil end
        end,
    }}
    local ui={TYPE={Widget='Widget',Container='Container',Text='Text',Image='Image',TextEdit='TextEdit'},
        ALIGNMENT={Start='Start',Center='Center'},content=function(value)return setmetatable(value,{__index={add=table.insert}})end,
        texture=function(value) return copy(value) end,screenSize=function() return copy(state.screen) end,
        showMessage=function(message) state.messages[#state.messages+1]=message end,
        layers=setmetatable({indexOf=function(name) state.viewportReads=(state.viewportReads or 0)+1;assert(name=='Windows');return state.noLayer and nil or 1 end},
            {__index=function(_,index) assert(index==1);return {size=copy(state.layer)} end}),
        create=function(layout)
            if state.createError then error('Fixture create error') end
            local element={layout=layout}
            function element:update()
                if state.updateError then error('Fixture update error') end
                assert(not self.destroyed);state.updates=state.updates+1
            end
            function element:destroy()
                assert(not self.destroyed,'A native element is destroyed once')
                self.destroyed=true;state.destroys=state.destroys+1
            end
            state.element=element;return element
        end}
    local function noModifiers(event)
        return not (event.withCtrl or event.withShift or event.withAlt or event.withSuper)
    end
    local picker={
        selectionAreaAlpha=function() return state.selectionAreaAlpha end,
        registerKeyboardMenu=function(owner,isOpen,mode)
            assert(mode=='QuickKeysMenu');state.focus[#state.focus+1]={owner=owner,isOpen=isOpen}
        end,
        unregisterKeyboardMenu=function(owner)
            for index=#state.focus,1,-1 do
                if state.focus[index].owner==owner then table.remove(state.focus,index) end
            end
        end,
        keyboardAllowed=function(owner)
            local top=state.focus[#state.focus]
            return top~=nil and top.owner==owner and top.isOpen() and state.mode=='QuickKeysMenu'
        end,
        isSelectionConfirmKey=function(event)
            return noModifiers(event) and (event.code==keys.Enter or event.code==keys.NP_Enter)
        end,
        selectionStep=function(total,index,direction,offset,rows)
            if total==0 then return nil,0 end
            index=math.max(1,math.min((index or 0)+direction,total))
            if index<=offset then offset=index-1 elseif index>offset+rows then offset=index-rows end
            return index,offset
        end,
        wheelOffset=function(offset,maximum,delta)
            if not delta or delta==0 then return offset end
            return math.max(0,math.min(offset+(delta>0 and -3 or 3),maximum))
        end,
        verticalScrollbar=function(options)
            state.scrollbar=options
            return {type='Widget',name='scrollbar',props={size={x=options.width,y=options.height}},
                events={mouseRelease=function(event) options.onOffsetChanged(event.offset or 1) end}}
        end,
    }
    state.picker=picker
    local preferences={}
    local storage={playerSection=function()return {
        get=function(_,key)return preferences[key]end,getCopy=function(_,key)return preferences[key]end,
        set=function(_,key,value)preferences[key]=value end,
    }end}
    local modules={
        ['openmw.storage']=storage,
        ['openmw.async']={callback=function(_,fn) return fn end},
        ['openmw.core']={l10n=function(context) assert(context=='RequiemUI' or context=='Requiem' or context=='RequiemLoadout' or context=='RequiemInventory');return function(key,params)
            assert(type(key)=='string','A localized error must always have a valid key')
            if params and params.name then return key..':'..params.name end
            if params and params.total then return key..':'..params.first..'-'..params.last..'/'..params.total end
            return key
        end end},
        ['openmw.interfaces']=interfaces,['openmw.input']={KEY=keys},['openmw.ui']=ui,
        ['openmw.util']={vector2=function(x,y) return {x=x,y=y} end,
            color={rgb=function(r,g,b) return {r=r,g=g,b=b} end}},
        ['scripts.Requiem.loadout_action_hints']={newMenu=function(active)
            return {update=function(screen,actions)state.hints=actions;state.hintScreen=copy(screen);return 48 end,
                onKeyPress=function()return false end,onFrame=function()
                    state.hintsVisible=active()
                    if state.hintsVisible and state.hintPressed then
                        for _,action in ipairs(state.hints or {})do
                            if action.key and state.hintPressed[action.key] and action.enabled~=false then action.run()end
                        end
                    end
                end,
                destroy=function()state.hints=nil;state.hintsVisible=false end}
        end},
        ['scripts.Requiem.item_picker_ui']=picker,
        ['scripts.Requiem.ui_style']={flatPanelAlpha=function() return state.windowAlpha end,
            flatPanelTemplate=function(opts) return opts end},
        ['openmw.self']={},['openmw.types']={},
        ['scripts.Requiem.balance_config']=dofile('scripts/Requiem/balance_config.lua'),
        ['scripts.Requiem.debug_log']={print=print,enabled=function() return false end},
        ['scripts.Requiem.equipment_stats']={},['scripts.Requiem.gameplay_input']={},
    }
    local environment=setmetatable({require=function(name) return assert(modules[name],'Unexpected module '..name) end},
        {__index=_G})
    modules['scripts.Requiem.magic_icons']={}
    modules['scripts.Requiem.magic_icon_catalog']=require('scripts.Requiem.magic_icon_catalog')
    local potion=assert(loadfile('scripts/Requiem/potion_icon.lua'));setfenv(potion,environment)
    modules['scripts.Requiem.potion_icon']=potion()
    local placement=assert(loadfile('scripts/Requiem/window_placement.lua'));setfenv(placement,environment)
    modules['scripts.Requiem.window_placement']=placement()
    local columns=assert(loadfile('scripts/Requiem/loadout_columns.lua'));setfenv(columns,environment)
    modules['scripts.Requiem.loadout_columns']=columns()
    local text=assert(loadfile('scripts/Requiem/perk_text_layout.lua'));setfenv(text,environment)
    modules['scripts.Requiem.perk_text_layout']=text()
    -- Render the real shared tab primitive, including Favorites' showAll option.
    local sharedChunk=assert(loadfile('scripts/Requiem/item_picker_ui.lua'));setfenv(sharedChunk,environment)
    local shared=sharedChunk();shared.selectionAreaAlpha=picker.selectionAreaAlpha
    picker.sectionTabs=shared.sectionTabs
    picker.navigationDirection=shared.navigationDirection
    local chunk=assert(loadfile('optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua'));setfenv(chunk,environment)
    state.menu=chunk()
    state.menu.configure{
        snapshot=function()
            state.snapshotCount=state.snapshotCount+1
            if state.snapshotError then error('Fixture snapshot error') end
            return {entries=copy(state.entries),sources=copy(state.sources)}
        end,
        bindingLabel=function(id)
            return chords.label(state.bindings.get('item:'..id),function(code) return keyNames[code] end)
        end,
        activate=function(id)
            state.activated[#state.activated+1]=id;return true
        end,
        assign=function(id,event)
            state.assigned[#state.assigned+1]={id=id,event=copy(event)}
            if state.assignError then error('Fixture assignment error') end
            if state.assignReject then return false,state.assignReason,{name='Fixture conflict'} end
            return state.bindings.assign('item:'..id,event)
        end,
        unbind=function(id) state.unbound[#state.unbound+1]=id;state.bindings.clear('item:'..id) end,
    }
    function state.show()
        if state.mode~=nil then return false end
        interfaces.UI.addMode('QuickKeysMenu')
        return state.menu.show()
    end
    return state
end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' ~= '..tostring(b))end
local function assertListArea(state)
    local layout=state.element.layout
    local area=assert(named(state,'favoritesListArea'),'Favorites must show the shared list background')
    local scale=layout.props.size.x/560
    local capacity=math.floor(area.props.size.y/(34*scale)+.5)
    assert(area.type=='Image' and area.props.propagateEvents==true and area.events==nil,
        'The single list background must not intercept list or scrollbar input')
    near(area.props.position.x,16*scale);near(area.props.position.y,84*scale)
    near(area.props.size.x,528*scale);near(area.props.size.y,capacity*34*scale)
    near(layout.props.size.y,area.props.position.y+area.props.size.y+16*scale)
    assert(capacity>=4 and capacity<=13,'Fit whole rows within the taller list')
    near(area.props.alpha,state.selectionAreaAlpha)
    assert(area.props.color.r==0 and area.props.color.g==0 and area.props.color.b==0,
        'List tint must use the same black surface as core item-picker areas')
    local shellAlpha=layout.content[1].props.alpha
    near(shellAlpha,state.windowAlpha)
    local composedListAlpha=1-(1-shellAlpha)*(1-area.props.alpha)
    assert(shellAlpha<composedListAlpha and composedListAlpha<1,
        'The list overlay composes over the shell, keeping surroundings lighter and the list translucent')
    local count,areaIndex,rows=0,nil,0
    for index,node in ipairs(layout.content)do
        if node.name=='favoritesListArea' then
            count=count+1;areaIndex=index
            assert(index>1,'The list overlay must render above the shell background')
        end
        if node.name and (node.name:match('^favoritesRow%.') or node.name=='favoritesScrollbar'
            or node.name=='favoritesEmpty')then
            assert(areaIndex and areaIndex<index,'The background must render below rows, scrollbar and empty-state text')
            local p=node.props
            if node.name:match('^favoritesRow%.') then
                rows=rows+1
                near(p.size.y,34*scale)
                near(p.position.y,area.props.position.y+(rows-1)*34*scale)
            end
            assert(p.position.x>=area.props.position.x-.001 and p.position.y>=area.props.position.y-.001
                and p.position.x+p.size.x<=area.props.position.x+area.props.size.x+.001
                and p.position.y+p.size.y<=area.props.position.y+area.props.size.y+.001,
                'The shared viewport background must contain its list content')
        end
    end
    assert(count==1,'Use exactly one viewport background without tinting every row again')
    if named(state,'favoritesScrollbar') then
        local bar=state.scrollbar
        assert(bar.visibleRows==capacity and rows==capacity)
        near(bar.height,area.props.size.y)
        local range=('FavoritesShowing:%d-%d/%d'):format(bar.offset+1,bar.offset+rows,bar.totalRows)
        assert(walk(layout,function(node) return node.props and node.props.text==range end),
            'Scrollbar and displayed item range must match the rendered rows')
    end
    return capacity
end

local state=fixture()
assert(not state.menu.show() and state.added==0,'Only the native QuickKeys owner can admit the menu')
assert(state.show() and state.menu.isOpen())
do
    local first=assert(named(state,'potionEffect1')).props
    local last=assert(named(state,'potionEffect3')).props
    local name=named(state,'favoritesName.entry3').props
    local binding=named(state,'favoritesBinding.entry3').props
    assert(last.position.y==first.position.y and last.position.x>=first.position.x+first.size.x)
    assert(last.position.x+last.size.x<=name.position.x and name.position.x+name.size.x<=binding.position.x)
end
assert(state.menu.show() and state.added==1,'Repeated native show must not toggle or add a second mode')
assert(assertListArea(state)==13 and named(state,'favoritesRow.entry13') and not named(state,'favoritesRow.entry14'))
assert(state.snapshotCount==1 and state.added==1 and #state.focus==1)
assert(named(state,'favoritesName.entry1').props.text=='Item 1 × 3')
assert(named(state,'favoritesEquippedMarker.entry1') and named(state,'favoritesEquippedMarker.entry3')
    and not named(state,'favoritesEquippedMarker.entry2'),'Mark actual equipment and selected magic')
assert(not walk(state.element.layout,function(node)
    return node.name and (node.name:match('^favoritesAssign') or node.name=='favoritesClear'
        or node.name=='favoritesClose' or node.name=='favoritesChoose' or node.name=='favoritesStatus')
        or node.props and (node.props.text=='FavoritesControlsHint' or node.props.text=='FavoritesBindingCaution')
end),'The list has no buttons for assignment, footer actions or hints')
assert(named(state,'favoritesBinding.entry1').props.text=='FavoritesNoBinding')
assert(named(state,'favoritesScrollbar'))
assert(state.element.layout.props.size.x==560 and state.element.layout.props.size.y==542,
    'Full-size Favorites must grow vertically and keep the original width')
local tabs=assert(named(state,'favoritesCategory'))
assert(#tabs.content==5 and tabs.content[1].name=='favoritesCategory.all',
    'Show every category for direct selection')
for i,id in ipairs({'all','weapons','apparel','spells','potions'}) do
    local icon=tabs.content[i].content[1]
    assert(icon.type=='Image' and icon.props.resource.path=='textures/requiem/ui/categories/'..id..'.dds')
end
local caption=named(state,'favoritesCategoryLabel')
assert(caption.props.text=='FavoritesAll')
tabs.content[2].events.mouseMove({})
assert(caption.props.text=='FavoritesWeapons' and named(state,'favoritesRow.entry2'))
tabs.content[2].events.focusLoss({})
assert(caption.props.text=='FavoritesAll')
assert(tabs.content[1].template.alpha==state.selectionAreaAlpha
    and tabs.content[2].template==nil and tabs.content[3].template==nil,
    'Active tab must join the list surface; other tabs stay on the shell')
local area=named(state,'favoritesListArea')
assert(tabs.props.position.y+tabs.props.size.y==area.props.position.y,
    'The list must begin immediately below the tabs without column headings or a gap')
assert(not walk(state.element.layout,function(node)
    return node.props and (node.props.text=='FavoritesName' or node.props.text=='FavoritesHotkey')
end),'Column headings must be removed')
assert(not named(state,'favoritesCategory.other') and named(state,'favoritesName.entry5'),
    'Remove only the Other tab, not its favorites from All')
local updates=state.updates
for _=1,20 do state.menu.onFrame(.1) end
assert(state.snapshotCount==1 and state.updates==updates,'Idle frames must never rebuild the catalogue or UI')
local staleRow=named(state,'favoritesRow.entry1').events.mouseRelease
state.menu.onKeyPress{code=state.keys.LeftShift,withShift=true}
assert(#state.assigned==0,'A modifier held on its own must not assign anything')
hover(state,'entry3')
local chord={code=state.keys.Q,withCtrl=true}
state.menu.onKeyPress(chord)
assert(#state.assigned==1 and state.assigned[1].id=='entry3' and state.assigned[1].event.withCtrl)
assert(named(state,'favoritesBinding.entry3').props.text=='Ctrl+Q')
state.menu.onKeyPress{code=state.keys.DownArrow}
state.menu.onKeyPress(chord)
assert(named(state,'favoritesBinding.entry4').props.text=='Ctrl+Q'
    and named(state,'favoritesBinding.entry3').props.text=='FavoritesNoBinding',
    'Pressing a chord on another row must transfer it and update both labels')
state.menu.onKeyPress(chord)
assert(named(state,'favoritesBinding.entry4').props.text=='FavoritesNoBinding',
    'Pressing the same chord again must clear the focused row')
assert(#state.activated==0 and #state.messages==0,'Binding and navigation must not use an item or show a prompt')
staleRow({button=1})
assert(#state.activated==0,'A reused callback from before the binding edit cannot use an item')
state.assignReject=true;state.assignReason='FavoritesConflict'
state.menu.onKeyPress(chord)
assert(state.messages[1]=='FavoritesConflict:Fixture conflict' and not named(state,'favoritesStatus'))
state.assignReject=false
state.menu.onKeyPress{code=state.keys.K,withAlt=true}
assert(named(state,'favoritesBinding.entry4').props.text=='Alt+K')
state.menu.onKeyPress{code=state.keys.Delete}
assert(state.unbound[1]=='entry4' and not state.bindings.get('item:entry4'))
state.menu.onKeyPress{code=state.keys.Escape}
assert(not state.menu.isOpen() and state.removed==1,'Escape must preserve native close behavior')
assert(state.show())
state.menu.onKeyPress{code=state.keys.DownArrow}
assert(#state.activated==0,'Keyboard navigation must not use an item')
state.menu.onKeyPress{code=state.keys.Enter}
assert(state.activated[1]=='entry2' and state.menu.isOpen() and state.removed==1 and #state.focus==1,
    'Confirmation must preserve the native mode and focus')
staleRow({button=1})
assert(#state.activated==1,'Callbacks from a previous opening cannot trigger stale actions')

state=fixture();assert(state.show())
local rowRelease=named(state,'favoritesRow.entry4').events.mouseRelease
hover(state,'entry4')
assert(named(state,'favoritesFocus.entry4').props.visible and not named(state,'favoritesFocus.entry1').props.visible)
assert(not named(state,'favoritesEquippedMarker.entry4') and named(state,'favoritesEquippedMarker.entry1')
    and named(state,'favoritesEquippedMarker.entry3'),'Pointer focus must not move the gold equipment stripe')
updates=state.updates
hover(state,'entry4')
assert(state.updates==updates and state.snapshotCount==1 and #state.activated==0)
rowRelease({button=1})
assert(#state.activated==1 and state.activated[1]=='entry4','Hover must not swallow the following click')
local oldHover=named(state,'favoritesRow.entry2').events.mouseMove
hover(state,'entry5')
state.menu.onKeyPress{code=state.keys.DownArrow}
oldHover({})
state.menu.onKeyPress{code=state.keys.Enter}
assert(state.activated[2]=='entry6','Arrows start from the hovered row and ignore stale pointer events')
hover(state,'entry2')
state.menu.onKeyPress{code=state.keys.E,symbol='у'}
assert(#state.activated==3 and state.activated[3]=='entry2' and #state.assigned==0 and state.menu.isOpen(),
    'Physical E uses the hovered favorite once and leaves the window open')
hover(state,'entry3')
state.menu.onKeyPress{code=state.keys.Delete}
assert(state.unbound[1]=='entry3','Delete clears the binding of the hovered row')
state.menu.onKeyPress{code=state.keys.K}
assert(named(state,'favoritesBinding.entry3').props.text=='K','A bare letter binds to the hovered row')

state=fixture();assert(state.show())
hover(state,'entry3')
state.menu.onMouseWheel(-1)
assert(named(state,'favoritesFocus.entry6').props.visible,'Scrolling keeps the row under a stationary pointer focused')
named(state,'favoritesRow.entry6').events.focusLoss()
state.menu.onMouseWheel(-1)
state.menu.onKeyPress{code=state.keys.Enter}
assert(state.activated[1]=='entry6','Moving outside the list leaves the last focus intact')

-- One click acts on that exact row, even when a different row was highlighted.
-- Keyboard movement remains navigation and requires an explicit confirmation.
for _,entryId in ipairs({'entry2','entry3','entry4'})do
    state=fixture();assert(state.show())
    local rowClick=named(state,'favoritesRow.'..entryId).events.mouseRelease
    rowClick({button=2})
    assert(#state.activated==0 and state.menu.isOpen(),'Only left click uses a favorite')
    assert(rowClick({button=1})==true)
    assert(#state.activated==1 and state.activated[1]==entryId and state.menu.isOpen(),
        'One row click must use the clicked favorite and keep the view open')
    rowClick({button=1})
    assert(#state.activated==1,'A stale row callback cannot use a second item')
end

-- Item use keeps the same category/scroll/focus through queued native results.
state=fixture();assert(state.show());state.menu.onMouseWheel(-1)
click(state,'favoritesRow.entry4')
local chooseAgain=named(state,'favoritesRow.entry4').events.mouseRelease
chooseAgain({button=1});chooseAgain({button=1})
assert(#state.activated==2 and state.menu.isOpen() and state.removed==0,
    'Each new confirmation works once; a reused callback must not use twice')
state.entries[4].count=16;state.entries[4].equipped=true
assert(state.menu.refresh() and named(state,'favoritesName.entry4').props.text=='Item 4 × 16')
assert(not named(state,'favoritesName.entry1') and #state.focus==1,
    'Queued count/equipment refresh must retain scroll and the native focus lease')
assert(named(state,'favoritesEquippedMarker.entry4'),'New equipment state must appear in the still-open row')
local removedRow=named(state,'favoritesRow.entry4').events.mouseRelease
table.remove(state.entries,4);assert(state.menu.refresh())
removedRow({button=1})
assert(#state.activated==2 and not named(state,'favoritesRow.entry4') and state.menu.isOpen(),
    'A consumed/removed row disappears without closing or replaying its callback')

state=fixture();assert(state.show())
state.menu.onKeyPress{code=state.keys.End}
assert(named(state,'favoritesName.entry28') and not named(state,'favoritesName.entry1'))
state.menu.onKeyPress{code=state.keys.Home}
assert(named(state,'favoritesName.entry1'))
state.menu.onMouseWheel(-100)
assert(named(state,'favoritesName.entry4') and not named(state,'favoritesName.entry1'))
state.menu.onKeyPress{code=state.keys.K}
assert(#state.assigned==0,'A scrolled-off row cannot receive an invisible binding edit')
state.menu.onMouseWheel(100)
assert(named(state,'favoritesName.entry1'))
click(state,'favoritesCategory.magic')
assert(named(state,'favoritesName.entry3') and not named(state,'favoritesName.entry1'))
state.menu.onKeyPress{code=state.keys.Enter}
assert(state.activated[1]=='entry3','Mouse filter and keyboard selection share the visible list')

state=fixture()
state.entries={state.entries[1],state.entries[3]}
assert(state.show())
assert(named(state,'favoritesCategory.apparel.icon').props.alpha < named(state,'favoritesCategory.magic.icon').props.alpha)
click(state,'favoritesCategory.apparel')
assert(named(state,'favoritesCategory.all.active'),'An empty category cannot be selected with the mouse')
state.menu.onKeyPress{code=state.keys.D}
state.menu.onKeyPress{code=state.keys.D}
assert(named(state,'favoritesCategory.magic.active'),'D skips the empty Apparel tab')
table.remove(state.entries,2)
assert(state.menu.refresh() and named(state,'favoritesCategory.all.active'),'Removing the last item leaves the empty tab')
state.menu.close()

state=fixture();assert(state.show())
for _,id in ipairs({'weapon','apparel','magic','consumable','all'})do
    state.menu.onKeyPress{code=state.keys.RightArrow}
    tabs=assert(named(state,'favoritesCategory'))
    assert(#tabs.content==5 and named(state,'favoritesCategory.'..id).template
        and not named(state,'favoritesCategory.other'),
        'All five categories must remain visible while keyboard changes the active page')
end
state.menu.onKeyPress{code=state.keys.LeftArrow}
assert(named(state,'favoritesCategory.consumable').template,
    'Keyboard navigation still wraps through every category')
-- A different layout can put an S symbol on the physical D key.
state.menu.onKeyPress{code=state.keys.D,symbol='s'}
assert(named(state,'favoritesCategory.all').template,'D must wrap from the last tab to the first')
state.menu.onKeyPress{code=state.keys.A}
assert(named(state,'favoritesCategory.consumable').template,'A must wrap from the first tab to the last')
state.menu.onKeyPress{code=state.keys.S}
assert(named(state,'favoritesFocus.entry9').props.visible,'S selects the next favorite within the tab')
state.menu.onKeyPress{code=state.keys.W}
assert(named(state,'favoritesFocus.entry4').props.visible,'W selects the preceding favorite')
assert(#state.assigned==0 and #state.activated==0,'Plain WASD must only navigate')
state.assignReject=true;state.assignReason='FavoritesReservedKey'
for _,key in ipairs({'W','A','S','D','E'}) do
    state.menu.onKeyPress{code=state.keys[key],withCtrl=true}
end
assert(#state.activated==0 and #state.assigned==5 and #state.messages==5 and named(state,'favoritesCategory.consumable').template
    and named(state,'favoritesFocus.entry4').props.visible and not state.bindings.get('item:entry4'),
    'Modified navigation and confirmation keys are rejected without using the row or moving focus')
click(state,'favoritesCategory.all');click(state,'favoritesRow.entry5')
assert(state.activated[1]=='entry5','Plain books/tools remain usable under All')

state=fixture();assert(state.show())
state.assignReject=true -- A malformed/missing error key still produces a readable generic error.
state.menu.onKeyPress{code=state.keys.K}
assert(state.messages[1]=='FavoritesAssignmentFailed')
state.assignError=true
state.menu.onKeyPress{code=state.keys.K}
assert(state.messages[2]=='FavoritesAssignmentFailed' and state.menu.isOpen())
state.entries={};assert(state.menu.refresh())
assert(named(state,'favoritesEmpty').props.text=='FavoritesEmpty')
assertListArea(state)
assert(state.snapshotCount==2)
state.menu.onKeyPress{code=state.keys.E};state.menu.onKeyPress{code=state.keys.K}
assert(#state.activated==0 and #state.assigned==2 and #state.messages==2,'Empty lists have no edit or use target')
state.menu.onKeyPress{code=state.keys.Escape}
assert(not state.menu.isOpen())

state=fixture();state.sources={inventory=false,magic=true};assert(state.show())
assert(state.messages[1]=='FavoritesInventoryUnavailable')
state.entries[1].count=7;assert(state.menu.refresh())
assert(#state.messages==1,'Updating row data must not repeat a missing-source warning')
state.sources={inventory=true,magic=false};assert(state.menu.refresh())
assert(#state.messages==2 and state.messages[2]=='FavoritesMagicUnavailable')
local previous=named(state,'favoritesRow.entry1').events.mouseRelease
state.menu.close();assert(state.show())
previous({button=1})
assert(#state.activated==0 and state.menu.isOpen(),'Widgets from a previous opening cannot act on a new session')
state.menu.close()
state=fixture();state.entries={};state.sources={inventory=false,magic=false};assert(state.show())
assert(named(state,'favoritesEmpty').props.text=='FavoritesSourceUnavailable' and #state.messages==0,
    'A fully unavailable empty list uses its existing centered label')

state=fixture();state.mode='Inventory'
assert(not state.show() and state.added==0 and state.snapshotCount==0)
state.mode=nil;assert(state.show())
local choose=named(state,'favoritesRow.entry1').events.mouseRelease
state.mode='Console'
choose({button=1});state.menu.onKeyPress{code=state.keys.Enter};state.menu.onKeyPress{code=state.keys.K}
assert(#state.activated==0 and #state.assigned==0,'A different native mode blocks edits and use immediately')
state.menu.onFrame(.1)
assert(not state.menu.isOpen() and state.removed==0 and state.mode=='Console')

state=fixture();assert(state.show())
choose=named(state,'favoritesRow.entry1').events.mouseRelease
state.picker.registerKeyboardMenu('NewerPopup',function() return true end,'QuickKeysMenu')
choose({button=1});state.menu.onKeyPress{code=state.keys.Enter};state.menu.onKeyPress{code=state.keys.K}
assert(#state.activated==0 and #state.assigned==0,'A newer same-mode popup owns keyboard and mouse callbacks')
state.menu.onFrame(.1)
assert(not state.menu.isOpen() and state.removed==0 and state.mode=='QuickKeysMenu')
assert(#state.focus==1 and state.focus[1].owner=='NewerPopup','Do not remove a newer modal lease')

-- Native UI hides replaced windows on mode transitions, before possibly showing
-- them again. A hide callback must not delete the native underlying mode.
state=fixture();assert(state.show());hover(state,'entry3')
state.menu.hide()
assert(not state.menu.isOpen() and state.mode=='QuickKeysMenu'
    and state.removed==0 and #state.focus==0,'Native hide must only release the view and focus')
assert(state.menu.show() and state.mode=='QuickKeysMenu' and state.added==1)
state.menu.hide();state.mode='Console';state.menu.hide()
assert(state.mode=='Console' and state.removed==0,'Late repeated hide must preserve foreign modes')

state=fixture();assert(state.show())
state.menu.onMouseWheel(-1)
local unchangedClick=named(state,'favoritesRow.entry4').events.mouseRelease
updates=state.updates
for _=1,5 do assert(state.menu.refresh()) end
assert(state.updates==updates and state.snapshotCount==6,
    'An unchanged real-time refresh must keep the same native widgets and click generation')
assert(named(state,'favoritesName.entry4') and not named(state,'favoritesName.entry1'),
    'Real-time refresh must not pull a wheel-scrolled viewport back to selection')
unchangedClick({button=1})
assert(state.activated[1]=='entry4','A mouse release remains valid across an unchanged source refresh')
state.entries[4].count=17
assert(state.menu.refresh() and state.updates==updates+2)
assert(named(state,'favoritesFocus.entry4').props.visible and named(state,'favoritesName.entry4').props.text=='Item 4 × 17',
    'Actual data changes update visible values while preserving selection')
state.menu.onKeyPress{code=state.keys.Escape}
assert(state.show())
state.menu.onKeyPress{code=state.keys.Home}
state.entries[1].name=string.rep('Long equipped item name ',5)
assert(state.menu.refresh())
assert(not named(state,'favoritesStatus') and named(state,'favoritesName.entry1').props.text==state.entries[1].name..' × 3',
    'Show the title in its row only, including after a live rename')
updates=state.updates
assert(state.bindings.assign('item:entry1',{code=state.keys.Q,withCtrl=true}))
assert(state.menu.refresh() and state.updates==updates+1)
assert(named(state,'favoritesBinding.entry1').props.text=='Ctrl+Q','Externally changed bindings must also redraw')
state.entries[1].equipped=false;state.entries[1].selected=true
assert(state.menu.refresh())
assert(named(state,'favoritesEquippedMarker.entry1'),'Active magic uses the same marker as equipped gear')
state.entries[1].selected=false
assert(state.menu.refresh() and named(state,'favoritesFocus.entry1').props.visible
    and not named(state,'favoritesEquippedMarker.entry1'),'Focus alone must never produce an equipment stripe')
state.menu.close()

for _,viewport in ipairs({{x=640,y=190,rows=4},{x=480,y=320,rows=6},{x=640,y=480,rows=9},
        {x=800,y=600,rows=12},{x=1024,y=768,rows=13},{x=1600,y=900,rows=13},{x=2560,y=1080,rows=13}}) do
    state=fixture();state.layer=viewport;state.selectionAreaAlpha=.36;state.windowAlpha=.52;assert(state.show())
    assert(assertListArea(state)==viewport.rows,'Unexpected row capacity at '..viewport.x..'x'..viewport.y)
    if viewport.y>=480 then
        assert(named(state,'favoritesRow.entry1').props.size.y==34,'Shorter screens should first fit fewer full-size rows')
    end
    if viewport.x>=800 and viewport.y>=640 then
        assert(state.element.layout.props.size.x==560 and state.element.layout.props.size.y==542,
            'Large displays must not enlarge the compact logical window')
    end
    local root=state.element.layout.props
    local anchor=root.anchor or {x=0,y=0}
    walk(state.element.layout,function(node,x,y)
        local size=node.props and node.props.size
        if size then
            assert(size.x>0 and size.y>0,'Native bounds must be positive')
            assert(x>=-.001 and y>=-.001 and x+size.x<=viewport.x+.001 and y+size.y<=viewport.y+.001,
                'Favorites and all actionable children must fit the logical layer')
        end
    end,(viewport.x-root.size.x)*anchor.x,(viewport.y-root.size.y)*anchor.y)
    local before=state.updates
    state.layer={x=viewport.x*.9,y=viewport.y*.9};state.menu.onFrame(.1)
    assert(state.updates==before+1 and state.snapshotCount==1,'Resize redraws existing data without querying mods again')
    assertListArea(state)
    state.menu.close()
end

do
    local window=fixture();assert(window.show())
    local element=window.element
    local function drag(name,dx,dy)
        local start={button=1,position={x=200,y=200}}
        local stop={button=1,position={x=200+dx,y=200+dy}}
        named(window,name).events.mousePress(start)
        named(window,name).events.mouseMove(stop)
        named(window,name).events.mouseRelease(stop)
    end
    local root=element.layout
    local left=root.props.relativePosition.x*(window.layer.x-root.props.size.x)
    near(left,window.layer.x*.085)
    drag('favoritesTitle',70,-30)
    drag('resizeGrip',150,102)
    root=element.layout
    near(root.props.size.x,710);near(root.props.size.y,644)
    near(root.props.relativePosition.x*(window.layer.x-root.props.size.x),left+70)
    assert(element==window.element and named(window,'favoritesRow.entry16')
        and not named(window,'favoritesRow.entry17') and window.snapshotCount==1)
    window.menu.close();assert(window.show())
    near(window.element.layout.props.size.x,710)
    assert(named(window,'favoritesRow.entry16'),'Reopening must keep the enlarged list')
    window.menu.close()
end

state=fixture();state.layer={x=640,y=480};assert(state.show())
state.menu.onKeyPress{code=state.keys.End}
assert(named(state,'favoritesRow.entry20') and not named(state,'favoritesRow.entry19'))
state.layer={x=1600,y=900};state.menu.onFrame(.1)
assert(assertListArea(state)==13 and named(state,'favoritesRow.entry16') and named(state,'favoritesFocus.entry28').props.visible,
    'A taller viewport must clamp the old end offset and fill the list')
state.menu.onKeyPress{code=state.keys.Home};hover(state,'entry13')
state.layer={x=640,y=480};state.menu.onFrame(.1)
assert(assertListArea(state)==9 and named(state,'favoritesFocus.entry13').props.visible,
    'When the viewport shrinks its previously visible selection must remain reachable')
state.menu.onKeyPress{code=state.keys.Q}
assert(state.assigned[1].id=='entry13','Resizing must keep edits on the selected row')
state.menu.close()

state=fixture()
for i=#state.entries,13,-1 do state.entries[i]=nil end
assert(state.show() and named(state,'favoritesRow.entry12') and not named(state,'favoritesScrollbar'),
    'A dozen favorites fit on the full-size page')
state.layer={x=640,y=480};state.menu.onFrame(.1)
assert(named(state,'favoritesScrollbar') and not named(state,'favoritesRow.entry11'))
hover(state,'entry9');state.menu.onKeyPress{code=state.keys.S}
assert(named(state,'favoritesFocus.entry10').props.visible and not named(state,'favoritesRow.entry1'),
    'Keyboard navigation scrolls by one when it crosses the current page boundary')
state.menu.close()

state=fixture();assert(state.show())
assert(state.hints[1].id=='favoritesUse' and state.hints[1].key=='E' and state.hints[1].enabled)
assert(state.hints[2].id=='favoritesClearBinding' and state.hints[2].key=='Backspace')
assert(state.hints[3].id=='favoritesClose' and state.hints[3].key=='Escape')
state.hints[1].run();assert(#state.activated==1)
state.hints[2].run();assert(state.unbound[1]=='entry1')
state.hints[3].run();assert(not state.menu.isOpen() and state.hints==nil)

state=fixture();assert(state.show())
local readsBeforePolledClose=state.viewportReads
state.hintPressed={Escape=true}
assert(pcall(state.menu.onFrame),'Polled Escape must close Favorites without a raw key event')
assert(not state.menu.isOpen() and state.hints==nil and state.element.destroyed)
assert(state.viewportReads==readsBeforePolledClose,'Favorites must stop its frame immediately after a polled close')

for _,failure in ipairs({'createError','snapshotError'}) do
    state=fixture();state[failure]=true
    assert(not state.show() and not state.menu.isOpen() and state.mode==nil and #state.focus==0)
end
state=fixture();assert(state.show());state.updateError=true
state.layer={x=800,y=600};state.menu.onFrame(.1)
assert(not state.menu.isOpen() and state.mode==nil and state.removed==1 and state.destroys==1)
print('PASS: compact Favorites list, direct binding transfer and toggle, hover, tabs, scrolling, focus ownership and cleanup')
