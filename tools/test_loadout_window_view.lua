-- Run the shared personal window view and Interface host together. The native
-- GUI fixture retains old event handlers so late input can reach their guards.
local now, scans, updates = 0, 0, 0
local element, mode, keyboard, visible, pressed = nil, nil, nil, {}, {}
local window = {Inventory='Inventory',Magic='Magic',Map='Map',Stats='Stats'}
local permissions = {Inventory='Inventory'}
local keys = {}
for _, name in ipairs({'C','E','R','H','Enter','NP_Enter','Escape','UpArrow','DownArrow','LeftArrow','RightArrow','W','A','S','D',
        'Home','End','PageUp','PageDown','Space','Backspace'}) do
    keys[name] = name
end
local function v2(x,y) return {x=x,y=y} end
local size = v2(610,380)
local function node(name,props) return {name=name,props=props or {}} end
local function find(root,name)
    if root.name==name then return root end
    for _, child in ipairs(root.content or {}) do
        local result=find(child,name)
        if result then return result end
    end
end
local hintOwners={}
local function visibleHintOwner()
    for i=#hintOwners,1,-1 do
        if hintOwners[i].shown and hintOwners[i].layout then return hintOwners[i] end
    end
end
local function hintWidget(name)
    for i=#hintOwners,1,-1 do
        local owner=hintOwners[i]
        if owner.shown and owner.layout then
            local result=find(owner.layout,name)
            if result then return result end
        end
    end
end
local function widget(name) return assert(find(element.layout,name) or hintWidget(name),name) end
local function click(name) widget(name).events.mouseRelease{button=1} end
local picker = {
    selectionAreaAlpha=function()return .6 end,
    texture=function(path)return path end,
    registerKeyboardMenu=function(key)keyboard=key end,
    unregisterKeyboardMenu=function(key)if keyboard==key then keyboard=nil end end,
    keyboardAllowed=function(key)return keyboard==key end,
    sectionTabs=function(options)
        local t=node('tabs',{active=options.active,size=v2(options.width,options.height)});t.select=options.onSelect;return t
    end,
    itemRow=function(options)
        local row=node(options.title,{selected=options.selected});row.click=options.onClick;return row
    end,
    verticalScrollbar=function(options)
        local bar=node('scrollbar',{offset=options.offset,size=v2(options.width or 22,options.height)})
        bar.change=options.onOffsetChanged
        return bar
    end,
    wheelOffset=function(offset,maximum,delta)return math.min(maximum,math.max(0,offset-delta)) end,
    navigationDirection=function(event)
        if event.code==keys.S then return 1 end
        if event.code==keys.W then return -1 end
    end,
    isSelectionConfirmKey=function(event)return event.code==keys.Enter or event.code==keys.NP_Enter end,
}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
local savedPositions, positionWrites = {}, 0
local function unmodified() return false end
package.loaded['openmw.input']={KEY=keys,isKeyPressed=function(code)return pressed[code]==true end,
    isCtrlPressed=unmodified,isSuperPressed=unmodified,isShiftPressed=unmodified,isAltPressed=unmodified}
package.loaded['openmw.storage']={playerSection=function(name)
    if name=='OMWInputBindings' then return {get=function()end} end
    assert(name=='RequiemWindowPositions',name)
    return {
        getCopy=function(_,key)
            local point=savedPositions[key]
            return point and {x=point.x,y=point.y,width=point.width,height=point.height} or nil
        end,
        set=function(_,key,point)
            positionWrites=positionWrites+1
            savedPositions[key]=point and {x=point.x,y=point.y,width=point.width,height=point.height} or nil
        end,
    }
end}
package.loaded['openmw.util']={vector2=v2,color={rgb=function(r,g,b)return {r=r,g=g,b=b} end,hex=function(value)return value end}}
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,getRealTime=function()return now end}
package.loaded['openmw.self']={}
package.loaded['openmw.ui']={TYPE={Widget='Widget',Container='Container',Image='Image'},ALIGNMENT={Center='Center'},
    texture=function(params)return params end,
    content=function(children)return setmetatable(children,{__index={add=table.insert}}) end,layers={{size=size},indexOf=function()return 1 end},
    create=function(layout)
        local previous=element
        element={layout=layout,update=function()updates=updates+1 end,destroy=function()element=previous end}
        return element
    end}
package.loaded['openmw.interfaces']={UI={WINDOW=window,getMode=function()return mode end,
    getWindowsForMode=function()return permissions end,isWindowVisible=function(id)return visible[id]end,
    addMode=function(id,opts)assert(not mode and next(opts.windows)==nil);mode=id end,
    removeMode=function(id)assert(mode==id);mode=nil end}}
package.loaded['openmw.types']={Actor={isDead=function()return false end},Player={
    getControlSwitch=function()return true end,CONTROL_SWITCH={Controls='Controls'}}}
-- Use the production pure allocator in this otherwise modeled picker surface.
local pickerFile=assert(io.open('scripts/Requiem/item_picker_ui.lua'))
local pickerSource=pickerFile:read('*a');pickerFile:close()
picker.readingHeight=assert(loadstring('local M={}\n'..assert(pickerSource:match('(function M.readingHeight%b().-\nend)'))..'\nreturn M.readingHeight'))()
package.loaded['scripts.Requiem.item_picker_ui']=picker
package.loaded['scripts.Requiem.ui_style']={flatPanelTemplate=function()return {}end}
package.loaded['scripts.Requiem.perk_text_layout']={paragraph=function(o)
    assert(o.width>0 and o.height>0)
    return node(o.name,{text=o.text,textColor=o.color,position=v2(o.x,o.y),size=v2(o.width,o.height)})
end,
    document=function(content,o)return node(o.name,{text=content[1].text})end}
local favoriteKey='Mouse3'
local favoriteConflict,hintHeight=nil,28
package.loaded['scripts.Requiem.loadout_action_hints']={
    bottomMargin=12,keyLabel=function(name)return name end,favoriteLabel=function()return favoriteKey end,
    favoriteKeyConflict=function(name)return favoriteConflict==name end,clickLabel=function()return 'Mouse Left' end,
    new=function()
        local owner={shown=true}
        hintOwners[#hintOwners+1]=owner
        return {
            update=function(screen,hints)
                if not owner.layout then owner.shown=true end
                local children={}
                local span=math.max(1,(screen.x-16)/math.max(1,#hints))
                for i,hint in ipairs(hints) do
                    local item=node(hint.id,{position=v2((i-1)*span,0),size=v2(span,hintHeight),
                        text=hint.label,keyLabel=hint.keyLabel,enabled=hint.enabled})
                    item.hint=hint
                    item.events={mouseRelease=function(event)
                        if hint.enabled~=false and (not event or not event.button or event.button==1) then hint.run(event) end
                    end}
                    children[#children+1]=item
                end
                owner.layout={name='bottomActionHints',props={position=v2(8,screen.y-12-hintHeight),size=v2(screen.x-16,hintHeight)},content=children}
                return hintHeight
            end,
            visible=function(shown)owner.shown=shown end,
            destroy=function()owner.layout=nil;owner.shown=false end,
        }
    end,
}
local viewModule=require('scripts.Requiem.loadout_window_view')
local hostModule=require('scripts.Requiem.loadout_window_host')
local rows, other, used = {}, {}, {}
for i=1,16 do rows[i]={id='item'..i,name='Sword '..i,detail='Stats '..i} end
other[1]={id='b1',name='Book',detail='Pages'}
local host
local view=viewModule.new{name='Bags',title='Inventory',tabs={{id='all',label='All'},{id='books',label='Books'}},
    rows=function(tab)scans=scans+1;return tab=='all' and rows or other end,
    actions=function(row)return row and {{label='Use',run=function()used[#used+1]=row.id end}} or {} end,
    close=function()host.close()end}
host=hostModule.new('Inventory',view)
local function key(code,ctrl) host.onKeyPress{code=keys[code],withCtrl=ctrl} end
local function frame(time) now=time;host.onFrame(0) end
pressed.Enter=true;assert(host.open() and mode=='Interface' and element)
key('Enter');assert(#used==0,'opening batch')
frame(.1);key('Enter');assert(#used==0,'held opener still suppressed')
pressed.Enter=nil;frame(.11);key('Enter');assert(#used==1 and used[1]=='item1')
assert(element.layout.props.size.x==590 and widget('selection').props.text=='Sword 1')
local oldUse=widget('action1').events.mouseRelease
local oldRow=widget('Sword 1').click
key('S');assert(widget('selection').props.text=='Sword 2')
oldUse{button=1};oldRow();assert(#used==1 and widget('selection').props.text=='Sword 2')
key('Enter',true);assert(#used==1)
local before=scans
rows[2].detail='Updated sword';frame(.49)
assert(scans==before and widget('detail').props.text=='Stats 2')
frame(.50);assert(scans==before+1 and widget('detail').props.text=='Updated sword')
local renders=updates
frame(1);assert(scans==before+2 and updates==renders,'paused unchanged data avoids repaint')
host.onMouseWheel(-2);assert(widget('scrollbar').props.offset==2)
widget('detail').events.mouseMove();host.onMouseWheel(-1);assert(widget('scrollbar').props.offset==2)
assert(widget('detail').props.autoSize and widget('detail').props.anchor.y>0
    and widget('detail').props.relativePosition.y==widget('detail').props.anchor.y)
key('End');assert(widget('detail').props.anchor.y==1)
key('Home');assert(widget('detail').props.anchor.y==0)
key('PageDown');assert(widget('detail').props.anchor.y>0)
widget('detail').events.focusLoss();host.onMouseWheel(-1);assert(widget('scrollbar').props.offset==3)
local staleTabs=widget('tabs').select
local staleDetail=widget('detail').events
key('D');assert(widget('tabs').props.active=='books' and widget('selection').props.text=='Book')
assert(widget('detail').props.anchor.y==0,'New entry must show the first line')
staleTabs('all');assert(widget('tabs').props.active=='books')
click('action1');assert(used[2]=='b1')
widget('tabs').select('all');assert(widget('selection').props.text=='Sword 1')
staleDetail.mouseMove();host.onMouseWheel(-1);assert(widget('scrollbar').props.offset==1)
widget('detail').events.mouseMove();staleDetail.focusLoss();host.onMouseWheel(-1)
assert(widget('scrollbar').props.offset==1,'a stale description cannot capture or release current scroll focus')
local oldClose=widget('close').events.mouseRelease
keyboard='another-ui'
oldClose{button=1};key('Enter');assert(mode=='Interface' and #used==2)
frame(1.1);assert(not element and mode=='Interface' and keyboard=='another-ui')
mode,keyboard=nil,nil;assert(host.open());frame(1.2)
oldClose{button=1};assert(host.isOpen(),'late callback after reopening')
visible.Magic=true;frame(1.3);assert(not host.isOpen() and mode=='Interface','retain visible native owner')
mode=nil;visible.Magic=nil;permissions.Inventory=nil;assert(not host.open() and not element)
permissions.Inventory='Inventory';assert(host.open());frame(1.4);key('Escape');assert(not mode and not element)
print('PASS: real shared view/host, held opener, paused refresh, tabs, wheel, stale input, focus and native permissions')

do
    local available={all=true,books=true,effects=true}
    local function personal(name,remember)
        return viewModule.new{name=name,title=name,rememberTab=remember,
            tabs={{id='all',label='All'},{id='books',label='Books'},{id='effects',label='Effects'}},
            tabAvailability=function()return available end,
            rows=function(id)return {{id=id,name=id}}end,actions=function()return {}end,close=function()end}
    end
    local writes=positionWrites
    local inventory,magic=personal('RememberInventory',true),personal('RememberMagic',true)
    inventory.show();assert(widget('tabs').props.active=='all')
    widget('tabs').select('books');inventory.hide()
    magic.show();assert(widget('tabs').props.active=='all','Inventory category leaked into Magic')
    magic.onKeyPress{code=keys.D};magic.onKeyPress{code=keys.D}
    assert(widget('tabs').props.active=='effects');magic.hide()
    inventory.show();assert(widget('tabs').props.active=='books','Mouse-selected tab was reset on reopening')
    inventory.hide();magic.show()
    assert(widget('tabs').props.active=='effects','Keyboard-selected tab was reset on reopening')
    magic.hide()
    available.books=nil
    inventory.show();assert(widget('tabs').props.active=='all','An empty remembered category must use existing available-tab fallback')
    widget('tabs').select('books');assert(widget('tabs').props.active=='all','Remembering tabs must not admit an empty category')
    inventory.hide();available.books=true
    local fresh=personal('RememberMagic',true)
    fresh.show();assert(widget('tabs').props.active=='all','A new view must not restore a stored category')
    fresh.hide()
    local ordinary=personal('Ordinary',false)
    ordinary.show();widget('tabs').select('books');ordinary.hide();ordinary.show()
    assert(widget('tabs').props.active=='all','Other callers must retain their initial-tab policy')
    ordinary.hide()
    assert(positionWrites==writes,'Tab changes must not write persistent UI storage')
end
print('PASS: independent in-memory personal tabs, mouse/keyboard reopen, empty-tab fallback, fresh-instance defaults and no storage writes')

local selectedRow, actionCount=true,4
local actions={}
for i=1,6 do actions[i]={label='Действие '..i} end
local geometry=viewModule.new{name='Trade',title='Торговля',tabs={{id='all',label='Товары'}},
    status=function()return 'Золото: 300 / у торговца: 1000'end,
    rows=function()return selectedRow and {{id='weapon',name='Стальной кинжал',detail='Описание'}} or {} end,
    actions=function()local result={};for i=1,actionCount do result[i]=actions[i] end;return result end,
    close=function()end}
local function box(name,parent)
    local p=widget(name).props
    local pos,dimensions=p.position,p.size
    assert(dimensions.x>0 and dimensions.y>0,name)
    local x=pos.x+(parent and parent.x or 0)
    local y=pos.y+(parent and parent.y or 0)
    return {x=x,y=y,r=x+dimensions.x,b=y+dimensions.y}
end
local function inside(a,b) return a.x>=b.x and a.y>=b.y and a.r<=b.r and a.b<=b.b end
local function separate(a,b) return a.r<=b.x or b.r<=a.x or a.b<=b.y or b.b<=a.y end
for _,screen in ipairs({{320,240},{400,280}}) do
    size.x,size.y=screen[1],screen[2]
    for _,n in ipairs({1,4,6}) do
        actionCount=n;selectedRow=n~=1
        geometry.show()
        local rootSize=element.layout.props.size
        local root={x=0,y=0,r=rootSize.x,b=rootSize.y}
        local rectangles={box('Trade.title'),box('Trade.status'),box('close'),box('tabs'),box('list'),box('description')}
        for i=1,n do rectangles[#rectangles+1]=box('action'..i) end
        for i,a in ipairs(rectangles) do
            assert(inside(a,root))
            for j=1,i-1 do assert(separate(a,rectangles[j]),'overlapping compact siblings '..i..' and '..j) end
        end
        if selectedRow then
            local panel=box('description')
            local name,details=box('selection',panel),box('detailViewport',panel)
            assert(inside(name,panel) and inside(details,panel) and separate(name,details))
            assert(details.b-details.y>=16,'at least one description line must remain visible')
        else
            local list=box('list')
            assert(inside(box('empty',list),list) and not find(element.layout,'detailViewport'))
        end
        geometry.hide()
    end
end
size.x,size.y=480,340;selectedRow,actionCount=true,4;geometry.show()
assert(box('list').x==14 and box('list').y==88 and box('tabs').y==45)
assert(box('detailViewport').y==50 and widget('action1').props.size.y==38)
assert(find(widget('description'),'action1'),'regular action buttons stay in the detail panel')
geometry.hide()
print('PASS: 320x240/400x280 compact bounds for header, tabs, empty list, descriptions and 1/4/6 actions; regular 480x340 geometry preserved')

-- Drive the actual header event lifecycle in the coordinate space of the
-- Windows layer. Hold references to detached callbacks like queued MyGUI input.
local function location(point,x,y)
    assert(point and math.abs(point.x-x)<.0001 and math.abs(point.y-y)<.0001,
        ('expected position (%g,%g), got (%s,%s)'):format(x,y,tostring(point and point.x),tostring(point and point.y)))
end
local function at(x,y)
    local props=element.layout.props
    location(props.relativePosition,x,y)
    location(props.anchor,x,y)
end
local function mouse(header,event,button,x,y)
    header[event]{button=button,position=v2(x,y)}
end
size.x,size.y=1216,854 -- 936x614 window, 280x240 available travel.
assert(host.open())
local function title() return widget('Bags.title').events end
at(.5,.5)
mouse(title(),'mousePress',3,170,135)
mouse(title(),'mouseMove',3,240,195)
mouse(title(),'mouseRelease',3,240,195)
mouse(title(),'mousePress',1,170,135)
mouse(title(),'mouseRelease',1,170,135)
at(.5,.5)
assert(positionWrites==0,'ordinary clicks must not change preferences')

local firstTitle=title()
mouse(firstTitle,'mousePress',1,170,135)
mouse(firstTitle,'mouseMove',1,240,75)
at(.75,.25)
rows[1].detail='Refreshed while dragging'
view.refresh()
assert(widget('detail').props.text==rows[1].detail)
at(.75,.25)
mouse(title(),'mouseMove',1,10000,-10000)
at(1,0)
mouse(title(),'mouseRelease',1,10000,-10000)
location(savedPositions.Bags,1,0)
local writes=positionWrites
mouse(title(),'mouseMove',nil,240,195)
at(1,0)
assert(positionWrites==writes)

host.close()
assert(host.open())
mouse(firstTitle,'mousePress',1,100,70)
mouse(firstTitle,'mouseMove',1,32,430)
mouse(firstTitle,'mouseRelease',1,32,430)
at(1,0)
assert(positionWrites==writes,'callbacks from an earlier opening must be inert')
size.x,size.y=320,240
frame(3)
at(1,0)
local extent=element.layout.props.size
assert(extent.x==300 and extent.y==220)
mouse(title(),'mousePress',1,34,10)
mouse(title(),'mouseMove',1,24,30)
mouse(title(),'mouseRelease',1,24,30)
at(.5,1)
location(savedPositions.Bags,.5,1)
host.close()

size.x,size.y=1216,854
geometry.show()
at(.5,.5)
local tradeHeader=widget('Trade.title').events
mouse(tradeHeader,'mousePress',1,170,135)
mouse(tradeHeader,'mouseMove',1,30,255)
mouse(tradeHeader,'mouseRelease',1,30,255)
at(0,1)
location(savedPositions.Trade,0,1)
location(savedPositions.Bags,.5,1)
geometry.hide()
assert(host.open());at(.5,1)
size.x,size.y=100,130 -- No travel remains in either axis.
frame(4)
extent=element.layout.props.size
assert(extent.x==100 and extent.y==130)
mouse(title(),'mousePress',1,10,10)
mouse(title(),'mouseMove',1,500,-200)
mouse(title(),'mouseRelease',1,500,-200)
size.x,size.y=1216,854
frame(5)
at(.5,1)
mouse(title(),'mousePress',1,158,255)
mouse(title(),'mouseMove',1,88,195)
size.x,size.y=1100,760
frame(6)
at(.25,.75)
mouse(title(),'mouseRelease',1,1000,600)
at(.25,.75)
location(savedPositions.Bags,.25,.75)
mouse(title(),'mousePress',1,64,124)
mouse(title(),'mouseMove',1,23,51)
host.close()
location(savedPositions.Bags,0,.25)
local restored=viewModule.new{name='Bags',title='Inventory',tabs={{id='all',label='All'}},
    rows=function()return {} end,actions=function()return {} end,close=function()end}
restored.show();at(0,.25);restored.hide()
print('PASS: left-button caption dragging, live redraw, release and reopen, independent window positions, stale input and layer resize')

-- The bottom-right corner follows the mouse; the top-left and selection stay put.
size.x,size.y=1400,1000
local function browser()
    return viewModule.new{name='Resizable',title='Window',tabs={{id='all',label='All'}},
        rows=function()return rows end,actions=function()return {} end,close=function()end}
end
local display=browser()
local function topLeft()
    local p=element.layout.props
    return math.floor((size.x-p.size.x)*p.anchor.x+.5), math.floor((size.y-p.size.y)*p.anchor.y+.5)
end
local function resize(phase,button,px,py) mouse(widget('resizeGrip').events,phase,button,px,py) end
display.show()
local left,top=topLeft()
widget('Sword 12').click()
local oldGrip=widget('resizeGrip').events
resize('mousePress',1,1000,700)
resize('mouseMove',1,765,490)
assert(element.layout.props.size.x==701 and element.layout.props.size.y==404)
assert(topLeft()==left and select(2,topLeft())==top)
assert(not find(element.layout,'Sword 1') and widget('Sword 12').props.selected,
    'a shorter list must keep the previously visible selection in view')
resize('mouseRelease',1,735,440)
assert(savedPositions.Resizable.width==671 and savedPositions.Resizable.height==354)
mouse(oldGrip,'mouseRelease',1,1220,900)
display.hide()
display=browser();display.show()
assert(element.layout.props.size.x==671 and element.layout.props.size.y==354)
assert(topLeft()==left and select(2,topLeft())==top)
resize('mousePress',1,500,500)
resize('mouseRelease',1,-1000,-1000)
assert(element.layout.props.size.x==300 and element.layout.props.size.y==220)
resize('mousePress',1,500,500)
resize('mouseMove',1,9999,9999)
resize('mouseRelease',1,9999,9999)
assert(element.layout.props.size.x==size.x-left and element.layout.props.size.y==size.y-top)
local largeW,largeH=element.layout.props.size.x,element.layout.props.size.y
display.hide()
size.x,size.y=460,320
display=browser();display.show()
assert(element.layout.props.size.x<=size.x and element.layout.props.size.y<=size.y)
display.hide();size.x,size.y=1400,1000
display=browser();display.show()
assert(element.layout.props.size.x==largeW and element.layout.props.size.y==largeH)
display.hide()
print('PASS: resize at a fixed opposite corner, reflow, min/max bounds and restored logical size')

-- Personal tables and the older single-list callers share a window host.
picker.texture=function(path) return path end
picker.selectionAccent=function()return node('accent')end
local originalTabs=picker.sectionTabs
picker.sectionTabs=function(opts)
    local bar=originalTabs(opts)
    assert(opts.showAll and opts.icons and opts.onHover)
    bar.hover,bar.available=opts.onHover,opts.available
    return bar
end
local columnSpecs={{id='name',label='Название'},{id='value',label='Цена',width=64},
    {id='weight',label='Вес',width=72},{id='rank',label='Ранг',width=92},{id='kind',label='Тип',width=100}}
local catalogue={
    {id='a',name='Янтарь',equipped=true,cells={value=2,weight=10.02,rank=4,kind='Камень'},cellText={weight='10.0'}},
    {id='b',name='Ёлка',detail='Описание ёлки',icon='icons/selected.dds',cells={value=10,weight=9,rank=2}},
    {id='c',name='ель',cells={value=10,rank=2}},
    {id='d',name='Жало',cells={rank=1}},
}
local clicks,activated,dropped=0,{},{}
local marksView=viewModule.new{name='Personal',title='Инвентарь',inventoryRows=true,
    tabs={{id='all',label='Все',icon='all.dds'},{id='favorites',label='Избранное',icon='favorite.dds'}},
    columns=function()return columnSpecs end,
    rows=function(tab)
        local out={}
        for _,r in ipairs(catalogue) do if tab=='all' or r.marked then out[#out+1]=r end end
        return out
    end,
    toggleFavorite=function(row)clicks=clicks+1;row.marked=not row.marked;return true end,
    activate=function(row)activated[#activated+1]=row.id end,
    drop=function(row)dropped[#dropped+1]=row.id end,
    actions=function(row)
        if not row then return {} end
        return {{label='Надеть',hintKey='E'},{label='Отметить',hintBinding='favorite'},{label='Скрыть',hintKey='H'}}
    end,
    status=function()return 'Вес: 80/100' end,close=function()end}
local function selectHeader(id) widget('column.'..id).events.mouseClick{button=1} end
local function order()
    local ids={}
    for _,e in ipairs(widget('list').content) do
        local id=e.name and e.name:match('^row%.(.*)')
        if id then ids[#ids+1]=id end
    end
    return table.concat(ids,',')
end
size.x,size.y=1250,900
marksView.show()
assert(not find(element.layout,'close') and not find(element.layout,'action1'),
    'profiled inventory must move Close and item actions out of the panel')
assert(widget('description').props.size.x==widget('list').props.size.x,
    'moving actions out must release the whole item-card width')
assert(widget('description').props.size.y>=240 and widget('description').props.size.y<=260,
    'The regular inventory must fit complex item facts without an oversized empty reading area')
assert(hintWidget('close').props.keyLabel=='Escape' and hintWidget('action1').props.keyLabel=='E')
assert(hintWidget('action2').props.keyLabel=='Mouse3' and hintWidget('action3').props.keyLabel=='H')
assert(order()=='c,b,d,a','Russian case and Ё must sort alphabetically')
assert(widget('row.b').props.size.y==40 and find(widget('row.b'),'rowIcon').props.size.x==32,
    'personal inventory must enlarge both the item and its hit row')
local made=updates
marksView.refresh();assert(made==updates,'unchanged cells rebuilt')
favoriteKey='F8';marksView.refresh()
assert(hintWidget('action2').props.keyLabel=='F8','a changed favorite binding must refresh its hint')
favoriteKey='Mouse3';marksView.refresh()
-- A translated binding label may stay identical while its physical key changes.
-- Conflicts must therefore invalidate hint rendering independently of the label.
favoriteConflict='E';marksView.refresh()
assert(hintWidget('action1').props.keyLabel=='Enter' and hintWidget('action2').props.keyLabel=='Mouse3')
favoriteConflict='H';marksView.refresh()
assert(hintWidget('action1').props.keyLabel=='E' and hintWidget('action3').props.keyLabel=='Backspace')
favoriteConflict='Escape';marksView.refresh()
assert(hintWidget('close').props.keyLabel=='Backspace' and hintWidget('action3').props.keyLabel=='H')
favoriteConflict=nil;marksView.refresh()
assert(hintWidget('close').props.keyLabel=='Escape' and hintWidget('action1').props.keyLabel=='E')
local oldHover=widget('tabs').hover
oldHover('favorites',true);assert(widget('categoryLabel').props.text=='Избранное')
oldHover('favorites',false);assert(widget('categoryLabel').props.text=='Все')
assert(find(widget('row.c'),'rowHighlight') and not find(widget('row.c'),'equippedMark'))
assert(find(widget('row.a'),'equippedMark') and not find(widget('row.a'),'rowHighlight'))
local originalB=widget('row.b').events
originalB.mouseMove()
assert(widget('selection').props.text=='Ёлка' and widget('detail').props.text=='Описание ёлки')
assert(widget('detailIcon').props.resource=='icons/selected.dds')
assert(find(widget('row.b'),'rowHighlight') and find(widget('row.a'),'equippedMark') and #activated==0)
-- Outcome tint covers every visible cell and the icon, even under selection.
catalogue[2].tint='bf5542'
marksView.refresh()
assert(find(widget('row.b'),'rowIcon').props.color=='bf5542')
for _,column in ipairs(columnSpecs) do
    assert(find(widget('row.b'),'cell.'..column.id).props.textColor=='bf5542',column.id)
end
widget('row.a').events.mouseMove()
assert(find(widget('row.b'),'cell.name').props.textColor=='bf5542')
catalogue[2].tint=nil
marksView.refresh()
assert(find(widget('row.b'),'rowIcon').props.color==nil)
assert(find(widget('row.b'),'cell.name').props.textColor~='bf5542')
widget('row.b').events.mouseMove()
originalB=widget('row.b').events
originalB.mouseClick{button=2};assert(#activated==0)
originalB.mouseClick{button=1};assert(#activated==1 and activated[1]=='b','click queued with hover lost or doubled')
marksView.onKeyPress{code=keys.E};assert(#activated==2 and activated[2]=='b')
marksView.onKeyPress{code=keys.R,withShift=true};assert(#dropped==0)
marksView.onKeyPress{code=keys.R};assert(#dropped==1 and dropped[1]=='b')
-- Charge is read only for the selected item. A fresh quote table with the same
-- values must not repaint; exact resource/cost changes must repaint even when
-- the item, document and rounded caption are identical.
local function chargeGeometry(current,maximum,cost,caption)
    local bar=widget('detailCharge').props
    local span=bar.size.x-10
    local fill=widget('detailChargeFill').props
    local gold=widget('detailChargeCostPreview').props
    local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
    near(fill.size.x,span*current/maximum)
    near(gold.position.x,5+span*math.max(0,current-cost)/maximum)
    near(gold.size.x,span*math.min(current,cost)/maximum)
    near(gold.position.x+gold.size.x,fill.position.x+fill.size.x)
    assert(widget('detailChargeText').props.text==caption)
end
local quote={current=42.5,maximum=100,cost=10.25,text='Stable caption'}
catalogue[2].charge=function(row)
    assert(row==catalogue[2])
    return {current=quote.current,maximum=quote.maximum,cost=quote.cost,text=quote.text}
end
marksView.refresh()
chargeGeometry(42.5,100,10.25,'Stable caption')
local chargeUpdates=updates
marksView.refresh();assert(updates==chargeUpdates,'Equivalent fresh charge quote repainted the selected card')
for _,change in ipairs({{'current',40.25},{'maximum',200},{'cost',5.5},{'text','Changed caption'}}) do
    quote[change[1]]=change[2]
    marksView.refresh()
    assert(updates>chargeUpdates,'Selected '..change[1]..' change was missing from the rebuild signature')
    chargeUpdates=updates
    chargeGeometry(quote.current,quote.maximum,quote.cost,quote.text)
    assert(widget('detail').props.text=='Описание ёлки','Charge refresh changed the effect document')
end
widget('row.c').events.mouseMove()
assert(not find(element.layout,'detailCharge'),'Selecting a nonenchanted item kept the old charge bar')
widget('row.b').events.mouseMove();chargeGeometry(40.25,200,5.5,'Changed caption')
catalogue[2].charge=nil;marksView.refresh()
assert(not find(element.layout,'detailCharge'))
selectHeader('value')
originalB.mouseClick{button=1};originalB.mouseMove();assert(#activated==2,'stale sorted-out row activated')
assert(order()=='a,c,b,d' and widget('selection').props.text=='Ёлка','numeric sort / nil last / stable name ties')
selectHeader('value')
assert(order()=='c,b,a,d' and widget('selection').props.text=='Ёлка')
local staleSort=widget('column.weight').events.mouseClick
catalogue[1].cells.value=20
marksView.refresh()
assert(order()=='a,c,b,d' and find(widget('row.a'),'cell.value').props.text=='20','refresh should re-sort actual values')
staleSort{button=1};assert(order()=='a,c,b,d')
assert(find(widget('row.a'),'cell.weight').props.text=='10.0','cell formatting lost')
assert(marksView.onFavoriteShortcut() and catalogue[2].marked and find(widget('row.b'),'favoriteMark'))
assert(widget('selection').props.text=='Ёлка · Marked')
widget('tabs').select('favorites')
assert(order()=='b');assert(marksView.onFavoriteShortcut() and order()=='' and clicks==2)
assert(not marksView.onFavoriteShortcut() and clicks==2,'empty list toggled stale favorite')
marksView.onKeyPress{code=keys.E};marksView.onKeyPress{code=keys.Enter};assert(#activated==2)
marksView.onKeyPress{code=keys.R};assert(#dropped==1,'empty list dropped stale item')
widget('tabs').select('all')
assert(order()=='a,c,b,d','per-category sorting was lost')
oldHover('favorites',true);assert(widget('categoryLabel').props.text=='Все','stale hover rewrote active caption')
local allowed=false
marksView.setActiveCheck(function()return allowed end)
assert(not marksView.onFavoriteShortcut() and clicks==2)
widget('row.b').events.mouseMove();widget('row.b').events.mouseClick{button=1};marksView.onKeyPress{code=keys.E}
marksView.onKeyPress{code=keys.R};assert(#dropped==1)
assert(#activated==2 and widget('selection').props.text=='Янтарь' and find(widget('row.a'),'equippedMark'))
allowed=true

-- Leave the screen-bottom hints outside the compact panel's logical minimum.
size.x,size.y=320,300
marksView.refresh()
do
    local first=widget('row.'..order():match('^[^,]+'))
    assert(first.props.size.y==30,'compact inventory must retain the larger rows')
end
local rects={box('Personal.title'),box('Personal.status'),box('categoryLabel'),box('tabs'),box('list'),box('description')}
local bounds={x=0,y=0,r=element.layout.props.size.x,b=element.layout.props.size.y}
for i,a in ipairs(rects) do
    assert(inside(a,bounds),'compact table escaped the window')
    for j=1,i-1 do assert(separate(a,rects[j]),'compact table overlaps sibling '..i..'/'..j) end
end
local seen={}
for i=1,#columnSpecs do
    local list=widget('list')
    assert(find(list,'column.name') and order()~='','pinned column and at least one row must be visible')
    for _,column in ipairs(columnSpecs) do
        local header=find(list,'column.'..column.id)
        if header then
            assert(header.props.position.x+header.props.size.x<=list.props.size.x)
            seen[column.id]=true
        end
    end
    widget('nextColumns').events.mouseClick{button=1}
end
for _,col in ipairs(columnSpecs) do assert(seen[col.id],'unreachable column '..col.id) end
local desc=box('description')
for i=1,3 do
    assert(not find(element.layout,'action'..i) and hintWidget('action'..i),'compact inventory lost its bottom action')
end
-- The real renderer may wrap into a108px bar on a320x240 screen. Its full
-- height, bottom margin and breathing room must be reserved by the panel.
hintHeight=108;size.x,size.y=320,240;marksView.refresh()
do
    local _,panel=marksView.bounds()
    local bar=visibleHintOwner().layout.props
    assert(bar.size.y==108 and bar.position.y==size.y-12-108)
    assert(panel.y+panel.h<=size.y-12-108-8,
        'wrapped screen-bottom hints overlap the compact inventory')
end
hintHeight=28;size.x,size.y=320,300;marksView.refresh()
-- At a large native GUI scale, the Windows layer can be smaller than the
-- normal one-row design. Build positive text bounds before scaling the tree.
for _,small in ipairs({{213,133},{180,124}}) do
    size.x,size.y=small[1],small[2]
    marksView.refresh()
    local sizeOnScreen=element.layout.props.size
    assert(sizeOnScreen.x<=size.x and sizeOnScreen.y<=size.y)
    local outer={x=0,y=0,r=sizeOnScreen.x,b=sizeOnScreen.y}
    local list,description=box('list'),box('description')
    assert(inside(list,outer) and inside(description,outer) and separate(list,description))
    assert(inside(box('column.name',list),list) and order()~='')
    for i=1,3 do assert(not find(element.layout,'action'..i) and hintWidget('action'..i)) end
    assert(inside(box('detailViewport',description),description))
    widget('nextColumns').events.mouseClick{button=1}
    assert(order()~='' and marksView.onFavoriteShortcut(),'small-layer row action failed')
end
-- Wheel movement changes the object under a stationary pointer. Neither the
-- old row callback nor a hover from before a tab switch may target a new item.
local first=order():match('^[^,]+')
local previous=widget('row.'..first).events
previous.mouseMove();marksView.onMouseWheel(-1)
local nextID=order():match('^[^,]+')
assert(nextID~=first)
marksView.onKeyPress{code=keys.E};assert(activated[#activated]==nextID)
local actionCount=#activated
previous.mouseClick{button=1};assert(#activated==actionCount)
marksView.isFavoriteClick=function()return true end
local rowToMark=widget('row.'..nextID)
local wasMarked=find(rowToMark,'favoriteMark')~=nil
local markCount=clicks
rowToMark.events.mouseClick{button=1}
assert(#activated==actionCount and clicks==markCount+1 and
    (find(widget('row.'..nextID),'favoriteMark')~=nil)~=wasMarked,'favorite click activated or double-marked')
marksView.hide();assert(not marksView.onFavoriteShortcut())
assert(not marksView.bounds())

-- Inventory totals are independent of the highlighted row and active filter.
local gold,reads,english='1234567890',0,false
local totalRows=catalogue
local totals=viewModule.new{name='Totals',title='Inventory',characterPreview=true,inventoryRows=true,
    tabs={{id='all',label='All'},{id='empty',label='Empty'}},columns=function()return columnSpecs end,
    rows=function(tab)return tab=='all' and totalRows or {} end,
    tabAvailability=function()return {all=#totalRows>0} end,
    actions=function(row)return row and {{label='Use',hintKey='E'},{label='Mark',hintBinding='favorite'},{label='Drop',hintKey='R'}} or {} end,
    footer=function()
        reads=reads+1
        return {{id='armor',label=english and 'Armor' or 'Броня',value='120.5'},
            {id='gold',label=english and 'Gold' or 'Золото',value=gold},
            {id='weight',label=english and 'Weight' or 'Вес',value='12000.5 / 25800.0'}}
    end,close=function()end}
size.x,size.y=1400,1000
totals.show()
assert(not find(element.layout,'Totals.status') and widget('footer.gold.value').props.text==gold)
assert(widget('footer.armor.label').props.text=='Броня' and widget('footer.weight.label').props.text=='Вес')
widget('row.b').events.mouseMove();totals.onKeyPress{code=keys.S}
assert(reads==1,'hover/keyboard repaints must reuse current totals')
local beforeFooter=updates
totals.refresh();assert(updates==beforeFooter,'unchanged totals must not repaint')
gold='1501';english=true;now=now+.51;totals.onFrame()
assert(widget('footer.gold.value').props.text=='1501' and widget('footer.gold.label').props.text=='Gold')
gold='1502';now=now+.51;totals.onFrame()
assert(widget('footer.gold.value').props.text=='1502','gold-only change did not repaint')
gold='2147483647'
for _,vp in ipairs({{1400,1000},{320,240},{213,133},{180,124}}) do
    size.x,size.y=vp[1],vp[2]
    totals.refresh()
    local dimensions=element.layout.props.size
    local footer=box('inventoryFooter')
    assert(box('description').b<=footer.y and footer.b<=dimensions.y and footer.r<=dimensions.x-18)
    assert(box('list').b<=box('description').y and order()~='')
    local last=footer.x
    for _,id in ipairs({'armor','gold','weight'}) do
        local label,value=box('footer.'..id..'.label',footer),box('footer.'..id..'.value',footer)
        assert(separate(label,value) and inside(label,footer) and inside(value,footer))
        assert(label.x>=last and value.x>=last,'footer groups overlap')
        last=math.max(label.r,value.r)
    end
    assert(widget('footer.gold.value').props.text==gold and widget('footer.weight.value').props.text=='12000.5 / 25800.0')
    for i=1,3 do assert(not find(element.layout,'action'..i) and hintWidget('action'..i)) end
end
widget('tabs').select('empty')
assert(widget('tabs').props.active=='all' and not widget('tabs').available.empty)
totals.onKeyPress{code=keys.D};assert(widget('tabs').props.active=='all','cannot navigate into an empty category')
totalRows={};totals.refresh()
assert(find(element.layout,'empty') and not find(element.layout,'action1') and widget('footer.armor.value').props.text=='120.5')
totals.hide();print('PASS: persistent bottom inventory totals, live refresh and compact bounds clear of actions and resize grip')

-- The inventory camera and its draggable panel share logical screen space.
size.x,size.y=1250,900
savedPositions.Preview={width=1200,height=614,x=.25,y=.5}
local preview=viewModule.new{name='Preview',title='Inventory',characterPreview=true,tabs={{id='all',label='All'}},
    columns=function()return columnSpecs end,rows=function()return {} end,actions=function()return {} end,close=function()end}
preview.show()
local screen,rectangle=preview.bounds()
assert(screen==size and rectangle.w<=size.x*.75 and rectangle.x==(size.x-rectangle.w)*.25)
assert(savedPositions.Preview.width==1200,'clamping the preview overwrote the saved width')
local grip=widget('Preview.title').events
mouse(grip,'mousePress',1,100,50);mouse(grip,'mouseMove',1,135,70);mouse(grip,'mouseRelease',1,135,70)
local _,moved=preview.bounds()
assert(moved.x==rectangle.x+35 and moved.y==rectangle.y+20)
preview.hide()
local hiddenByKey=0
local spellTable=viewModule.new{name='SharedSpellbook',title='Magic',inventoryRows=true,
    tabs={{id='all',label='All'}},columns=function()return columnSpecs end,
    rows=function()return {catalogue[2]} end,actions=function()
        return {{label='Select',hintKey='E',run=function()end},
            {label='Hide',hintKey='H',run=function()hiddenByKey=hiddenByKey+1 end}}
    end,close=function()end}
spellTable.show()
assert(hintWidget('action2').props.keyLabel=='H' and not find(element.layout,'action2'))
spellTable.onKeyPress{code=keys.H};spellTable.onKeyPress{code=keys.H}
assert(hiddenByKey==1,'a metadata shortcut must run once per press')
spellTable.onFrame();spellTable.onKeyPress{code=keys.H}
assert(hiddenByKey==2,'a released metadata shortcut must be usable again')
favoriteConflict='H';spellTable.refresh();spellTable.onFrame()
assert(hintWidget('action2').props.keyLabel=='Backspace')
spellTable.onKeyPress{code=keys.Backspace};spellTable.onKeyPress{code=keys.Backspace}
assert(hiddenByKey==3,'the advertised alternative must work without clicking the hint, once per press')
favoriteConflict=nil;spellTable.refresh()
assert(widget('row.b').props.size.y==40 and find(widget('row.b'),'rowIcon').props.size.x==32,
    'Magic and Inventory must share the larger row and icon sizes')
size.x,size.y=320,300;spellTable.refresh()
assert(widget('row.b').props.size.y==30 and find(widget('row.b'),'rowIcon').props.size.x==24,
    'compact Magic and Inventory must share the same metrics')
spellTable.hide()
size.x,size.y=1400,1000
print('PASS: personal tables, RU/EN stable sorting, numeric/empty cells, selection/refresh, guarded favorites, category captions, compact columns and buttons')

-- Same item ID on both sides must still act on the highlighted owner only.
do
    local tabs={}
    for _,id in ipairs({'all','weapons','apparel','potions','food','ingredients','books','other','favorites'}) do
        tabs[#tabs+1]={id=id,label=id,icon=id..'.dds'}
    end
    local totals={{id='armor',label='Броня',value='46.1'},{id='gold',label='Золото',value='600'},
        {id='weight',label='Вес',value='52 / 320'}}
    package.loaded['scripts.Requiem.inventory_catalog']={tabs=tabs,columns=function()return columnSpecs end,
        playerState=function()return {} end,footer=function()return totals end,
        present=function(row,category)
            if category=='all' or category==row.category or (category=='favorites' and row.marked) then return row end
        end}
    -- Measure the actual personal window with the user's resized panel. Both
    -- pair halves fit at this viewport, so their geometry should match exactly.
    savedPositions.RequiemInventory={width=884,height=954}
    size.x,size.y=1960,1117
    local personal=viewModule.new{name='RequiemInventory',characterPreview=true,inventoryRows=true,
        title='Inventory',tabs={tabs[1]},columns=function()return columnSpecs end,
        rows=function()return {catalogue[2]} end,actions=function()return {} end,
        footer=function()return totals end,close=function()end}
    local inspected,inspectionOwner
    local services=package.loaded['openmw.interfaces']
    services.RequiemInventoryWindow={
        beginInspection=function(owner,item)
            assert(not inspected and item)
            inspected,inspectionOwner=item,owner
            return true
        end,
        endInspection=function(owner)
            assert(owner==inspectionOwner)
            inspected,inspectionOwner=nil,nil
        end,
        updateInspection=function(owner) return owner==inspectionOwner end,
    }
    catalogue[2].item={count=1}
    personal.show()
    personal.onMouseWheel(1)
    assert(not inspected)
    personal.onKeyPress{code=keys.C}
    assert(inspected==catalogue[2].item and personal.isOpen() and not personal.bounds())
    assert(element.layout.props.visible==false and not hintWidget('close'))
    personal.onKeyPress{code=keys.C}
    assert(personal.isInspecting(),'held C immediately closed the inspection')
    personal.onMouseWheel(-1)
    assert(personal.isInspecting())
    personal.onFrame()
    personal.onKeyPress{code=keys.C}
    assert(not inspected and widget('selection').props.text==catalogue[2].name)
    catalogue[2].item=nil
    local personalList,personalCard=box('list'),box('description')
    local personalDoc=box('detailViewport',personalCard)
    personal.hide()
    picker.sectionTabs=function(opts)
        local isLeft=opts.name=='pane.left.tabs'
        assert(#opts.tabs==(isLeft and 9 or 8) and opts.showAll and opts.icons)
        assert((opts.tabs[#opts.tabs].id=='favorites')==isLeft)
        local bar=originalTabs(opts);bar.name=opts.name;bar.hover=opts.onHover;bar.available=opts.available;return bar
    end
    local stocks={left={},right={}}
    for _,side in ipairs({'left','right'}) do
        for i=1,32 do
            local n=('%02d'):format(i)
            stocks[side][i]={id=n,name=side..n,detail='Details '..i,category=i%2==0 and 'weapons' or 'apparel',
                icon='icons/mock-item.dds',
                equipped=i==2 and side=='left',disabled=side=='left',cells={value=33-i,weight=i}}
        end
    end
    local calls,confirmed,submitted=0,{},0
    local haggle,quoteClicks=false,0
    local exchange=viewModule.new{name='Exchange',title='Торговля',initialPane='right',
        panes={{id='left',label='Ваш инвентарь'},{id='right',label=function() return 'Аррилл' end}},
        rows=function(side) calls=calls+1;return stocks[side] end,
        status=function() return 'Золото торговца: 1000' end,offerStatus=function()return 'К оплате: 10' end,
        offerActions=function()
            local choices={{label='Предложить',run=function() submitted=submitted+1 end}}
            if haggle then choices[#choices+1]={label='+1',run=function()quoteClicks=quoteClicks+1 end} end
            return choices
        end,
        actions=function(row,side)
            if not row or side=='left' then return {} end
            return {{label='Добавить',quantity=row.count or 1,run=function(n)
                confirmed[#confirmed+1]=row.name;confirmed.count=n
            end}}
        end,close=function()end}
    local function press(code) exchange.onKeyPress{code=keys[code]} end
    local function insideSide(side,name) return find(widget('pane.'..side),name) end
    local function row(side,n) return assert(insideSide(side,'row.'..n)) end
    local function chooseTab(side,id) widget('pane.'..side..'.tabs').select(id) end
    exchange.show()
    for _,side in ipairs({'left','right'}) do
        local pane=widget('pane.'..side).props.size
        assert(pane.x==884 and pane.y==954,'both inventories must inherit the personal size')
        local list=box('pane.'..side..'.list')
        assert(list.y==personalList.y and list.b==personalList.b)
    end
    local card=box('description')
    local doc=box('detailViewport',card)
    assert(card.x==personalCard.x and card.r==personalCard.r and card.y==personalCard.y and card.b==personalCard.b)
    assert(doc.y==personalDoc.y and doc.b==personalDoc.b)
    exchange.hide()
    savedPositions.RequiemInventory={width=730,height=910}
    exchange.show()
    assert(widget('pane.left').props.size.x==730 and widget('pane.right').props.size.y==910,
        'reopening must pick up the latest personal size')
    exchange.hide()
    savedPositions.RequiemInventory=nil
    calls=0
    size.x,size.y=1060,680
    pressed[keys.R]=true
    exchange.show()
    exchange.onFrame()
    assert(submitted==0,'opening with R held must not submit')
    pressed[keys.R]=nil;exchange.onFrame()
    assert(widget('pane.right.title').props.text=='Аррилл' and widget('selection').props.text=='right01')
    for _,side in ipairs({'left','right'}) do
        assert(row(side,'01').props.size.y==40 and find(row(side,'01'),'rowIcon').props.size.x==32,
            'both exchange panes must use the personal inventory row size')
    end
    assert(widget('footer.gold.value').props.text=='600' and widget('offerStatus').props.text=='К оплате: 10')
    assert(not find(element.layout,'close') and not find(element.layout,'action1') and not find(element.layout,'offerAction1'))
    assert(hintWidget('action1').props.keyLabel=='E' and hintWidget('offerAction1').props.keyLabel=='R')
    assert(calls==2,'opening the pair must read each inventory once')
    haggle=true;exchange.refresh()
    assert(find(element.layout,'offerAction2') and not hintWidget('offerAction2'),
        'specialized haggle controls must remain inside the merchant pane')
    click('offerAction2');assert(quoteClicks==1)
    haggle=false;exchange.refresh()
    assert(not find(element.layout,'offerAction2'),'ineligible haggling must leave no control')
    local cachedCalls=calls
    local stale=widget('action1').events.mouseRelease
    for _,side in ipairs({'left','right'}) do
        local chosen=stocks[side][3]
        chosen.item={count=1}
        row(side,'03').events.mouseMove()
        exchange.onMouseWheel(-1)
        assert(not insideSide(side,'row.01'))
        exchange.onMouseWheel(1)
        assert(not inspected and insideSide(side,'row.01') and widget('selection').props.text==chosen.name)
        exchange.onKeyPress{code=keys.C}
        assert(inspected==chosen.item and inspectionOwner=='Exchange')
        assert(element.layout.props.visible==false and not hintWidget('offerAction1'))
        local before=#confirmed
        exchange.onKeyPress{code=keys.E}
        exchange.onKeyPress{code=keys.R}
        exchange.onMouseWheel(2)
        exchange.onMouseWheel(-1)
        exchange.onFrame()
        assert(inspected==chosen.item and #confirmed==before and submitted==0)
        exchange.onKeyPress{code=keys.C}
        assert(not inspected and widget('selection').props.text==chosen.name)
        exchange.onFrame()
        chosen.item=nil
    end
    cachedCalls=calls
    row('left','03').events.mouseMove()
    assert(widget('selection').props.text=='left03' and not find(element.layout,'action1'))
    press('Enter');stale{button=1};assert(#confirmed==0)
    assert(calls==cachedCalls,'hovering rows or switching sides must reuse cached inventories')
    local old=row('right','02').events
    old.mouseMove()
    assert(widget('selection').props.text=='right02' and #confirmed==0)
    old.mouseClick{button=1}
    assert(confirmed[1]=='right02' and confirmed.count==1)
    assert(find(row('left','02'),'equippedMark') and not find(row('right','02'),'equippedMark'))

    -- Both panes use the selected owner's quote, even for matching stack IDs.
    stocks.right[2].charge={current=60,maximum=100,cost=15,text='Merchant charge'}
    stocks.left[2].charge={current=20,maximum=40,cost=5,text='Carried charge'}
    exchange.refresh();chargeGeometry(60,100,15,'Merchant charge')
    local beforeCharge=updates
    exchange.refresh();assert(updates==beforeCharge,'Unchanged exchange charge repainted')
    stocks.right[2].charge.cost=12.5
    exchange.refresh();assert(updates>beforeCharge,'Exchange ignored a cost-only change')
    chargeGeometry(60,100,12.5,'Merchant charge')
    row('left','02').events.mouseMove();chargeGeometry(20,40,5,'Carried charge')
    row('left','03').events.mouseMove()
    assert(not find(element.layout,'detailCharge'),'Unenchanted exchange row inherited another item charge')
    row('right','02').events.mouseMove();chargeGeometry(60,100,12.5,'Merchant charge')
    stocks.right[2].charge,stocks.left[2].charge=nil,nil
    exchange.refresh();assert(not find(element.layout,'detailCharge'))

    chooseTab('left','weapons');assert(not insideSide('left','row.01') and insideSide('right','row.01'))
    assert(widget('pane.left.category').props.text=='weapons' and widget('pane.right.category').props.text=='all')
    local right=widget('pane.right.tabs')
    right.hover('apparel',true,'apparel');assert(widget('pane.right.category').props.text=='apparel')
    right.hover('apparel',false,'apparel');assert(widget('pane.right.category').props.text=='all')
    insideSide('right','column.value').events.mouseClick{button=1}
    press('Home');assert(widget('selection').props.text=='right32','numeric ascending')
    insideSide('right','column.value').events.mouseClick{button=1}
    press('Home');assert(widget('selection').props.text=='right01','numeric descending')
    assert(insideSide('left','row.02'),'other side must retain its own category/sort/offset')
    local prior=row('right','03').events
    row('right','01').events.mouseMove()
    exchange.onMouseWheel(-3);assert(widget('selection').props.text=='right04' and not insideSide('right','row.01'))
    prior.mouseClick{button=1};assert(#confirmed==1)
    local gone=row('right','04').events
    table.remove(stocks.right,4);exchange.refresh();gone.mouseClick{button=1}
    assert(#confirmed==1 and widget('selection').props.text=='right05','removed exact instance')

    local function category(side) return widget('pane.'..side..'.category').props.text end
    assert(not widget('pane.right.tabs').available.potions)
    chooseTab('right','potions');assert(category('right')=='all' and widget('offerAction1'),'disabled click')
    press('LeftArrow');assert(category('left')=='apparel' and widget('selection').props.text=='left01')
    press('RightArrow');assert(widget('selection').props.text:match('^right') and category('right')=='all')
    press('D');assert(category('right')=='weapons')
    exchange.onFrame();press('D');assert(category('right')=='apparel')
    press('RightArrow');assert(category('right')=='apparel' and widget('selection').props.text:match('^right'))
    press('LeftArrow');assert(category('right')=='weapons')
    press('A');assert(category('right')=='all')
    exchange.onFrame();press('A');assert(category('left')=='apparel')
    press('LeftArrow');assert(category('left')=='weapons')
    exchange.onFrame()
    exchange.onKeyPress{code=keys.Enter,withCtrl=true};assert(submitted==0,'no settlement from a read-only row')
    exchange.onKeyPress{code=keys.Space,withCtrl=true};assert(submitted==0,'retired Ctrl+Space must not submit')
    for _,modifier in ipairs({'withCtrl','withShift','withAlt','withSuper'}) do
        exchange.onKeyPress{code=keys.R,[modifier]=true}
        assert(submitted==0,'modified R must not submit')
        exchange.onFrame()
    end
    press('R');assert(submitted==1)
    press('R');assert(submitted==1,'held settlement must not repeat')
    exchange.onFrame()
    pressed[keys.R]=true;exchange.onFrame()
    assert(submitted==2,'GUI-consumed R must still submit')
    exchange.onFrame();press('R');assert(submitted==2,'polled settlement must not repeat')
    pressed[keys.R]=nil;exchange.onFrame()
    chooseTab('right','all');row('left','02').events.mouseMove()
    pressed[keys.S]=true;exchange.onFrame();press('S');assert(widget('selection').props.text=='left04')
    pressed[keys.S]=nil;exchange.onFrame()
    row('right','02').events.mouseMove();press('E');assert(confirmed[2]=='right02')
    -- An incoming stack stays at the top even under descending numeric sort.
    -- Reveal it when the passive pane's current category would hide it.
    local offer={id='preview',name='Incoming x 3',count=3,category='apparel',offerCount=3,offerOrder=7,stolenCount=1,cells={value=0}}
    stocks.left[#stocks.left+1]=offer
    exchange.refresh()
    assert(category('left')=='all' and insideSide('left','row.preview') and widget('selection').props.text=='right02')
    local leftList=widget('pane.left.list')
    assert(find(leftList,'row.preview').props.position.y<find(leftList,'row.01').props.position.y)
    insideSide('left','column.value').events.mouseClick{button=1}
    insideSide('left','column.value').events.mouseClick{button=1}
    assert(row('left','preview').props.position.y<row('left','01').props.position.y)
    local offered=row('left','preview')
    local offerMark=find(offered,'offerMark')
    local theftMark=find(offered,'theftMark')
    assert(offerMark and theftMark and offerMark.props.position.x+offerMark.props.size.x<=theftMark.props.position.x)
    assert(find(offered,'cell.name').props.text=='Incoming x 3' and not find(row('left','01'),'offerMark'))
    assert(not find(offered,'readBookMark'))
    offer.bookRead=true
    exchange.refresh()
    offered=row('left','preview')
    local readMark=assert(find(offered,'readBookMark'))
    local cellName=find(offered,'cell.name')
    assert(cellName.props.position.x+cellName.props.size.x<=readMark.props.position.x)
    assert(readMark.props.position.x+readMark.props.size.x<=find(offered,'offerMark').props.position.x)

    local markedWeapon=stocks.left[1]
    markedWeapon.icon='icons/test-dagger.dds'
    markedWeapon.poisoned=true
    exchange.refresh()
    local markedRow=row('left','01')
    local badge=find(markedRow,'poisonMark').props
    assert(badge.color.r==.54 and badge.color.g==.92 and badge.color.b==.40,
        'matching bottled poison must preserve the weapon mark\'s original tint')
    local blade
    for _,child in ipairs(markedRow.content) do
        if child.props.resource==markedWeapon.icon then blade=child.props end
    end
    assert(badge.propagateEvents and badge.position.x>blade.position.x and badge.position.x<blade.position.x+blade.size.x)
    assert(math.abs(badge.position.y+badge.size.y-blade.position.y-blade.size.y)<.01)
    assert(badge.position.x+badge.size.x<=find(markedRow,'cell.name').props.position.x)
    markedRow.events.mouseMove()
    local detailMark
    for _,child in ipairs(widget('description').content) do
        if child.name=='poisonMark' then detailMark=child.props end
    end
    local detailBlade=widget('detailIcon').props
    assert(detailMark and detailMark.resource==badge.resource and detailMark.position.x<detailBlade.position.x+detailBlade.size.x)
    markedWeapon.poisoned=false
    exchange.refresh()
    assert(not find(row('left','01'),'poisonMark'))
    local stack=stocks.right[2]
    stack.icon='icons/merchant-item.dds'
    local art=require('scripts.Requiem.magic_icon_catalog')
    stack.effectIcons={art.activeByIcon[art.effects.restorehealth],art.activeByIcon[art.effects.restoremagicka],
        art.activeByIcon[art.effects.restorefatigue]}
    stack.count,stack.stolenCount,stack.marked,stack.bookRead=8,3,true,true
    exchange.refresh()
    local stackEntry=row('right','02');stackEntry.events.mouseMove()
    assert(widget('detailIcon').props.resource==stack.icon)
    for i,path in ipairs(stack.effectIcons) do
        local badge=assert(find(stackEntry,'potionEffect'..i)).props
        assert(badge.resource==path and badge.propagateEvents)
        local first=find(stackEntry,'potionEffect1').props
        assert(badge.size.x==first.size.x and badge.position.y==first.position.y)
        if i>1 then
            local prev=find(stackEntry,'potionEffect'..(i-1)).props
            local left=badge.position.x+art.inkBounds[path][1]*badge.size.x
            local right=prev.position.x+art.inkBounds[prev.resource][2]*prev.size.x
            assert(left>=right-.01 and left-right<=1.01,'visible glyphs must almost touch')
            assert(badge.position.x<prev.position.x+prev.size.x,'transparent margins overlap')
        end
        assert(badge.position.x+badge.size.x<=find(stackEntry,'cell.name').props.position.x)
        assert(badge.position.y>=0 and badge.position.y+badge.size.y<=stackEntry.props.size.y)
    end
    local last=find(stackEntry,'potionEffect3').props
    assert(last.position.x+last.size.x>29)
    local docIcon=widget('detailIcon')
    local detailBadges={}
    for _,child in ipairs(widget('description').content) do
        if child.name and child.name:match('^potionEffect') then detailBadges[#detailBadges+1]=child end
    end
    assert(#detailBadges==3 and detailBadges[1].props.resource==stack.effectIcons[1])
    assert(detailBadges[1].props.position.x>docIcon.props.position.x)
    local lastDetail=detailBadges[3].props
    assert(lastDetail.position.x+lastDetail.size.x>docIcon.props.position.x+docIcon.props.size.x)
    assert(lastDetail.position.x+lastDetail.size.x<=widget('selection').props.position.x)
    assert(find(stackEntry,'theftMark') and find(stackEntry,'favoriteMark') and widget('detail').props.text:match('StolenInStack'))
    assert(find(stackEntry,'readBookMark') and widget('detail').props.text:match('BookRead'))
    -- Scrolls use the same physical overlay offsets as potions, while a
    -- single glyph reserves only its own slot ahead of the item name.
    local bottleIcon,bottleEffects=stack.icon,stack.effectIcons
    stack.icon='icons/requiem/scroll_base.png'
    stack.effectIcons={art.scrollGlyphs.requiem_scroll_fireball,reservedSlots=1}
    exchange.refresh()
    local scrollEntry=row('right','02')
    local paper=assert(find(scrollEntry,'rowIcon')).props
    local symbol=assert(find(scrollEntry,'potionEffect1')).props
    assert(math.abs(symbol.position.x-paper.position.x-paper.size.x*.58)<.001)
    assert(symbol.position.x+symbol.size.x>paper.position.x+paper.size.x)
    assert(symbol.position.x+symbol.size.x<=find(scrollEntry,'cell.name').props.position.x)
    assert(symbol.position.y>=0 and symbol.position.y+symbol.size.y<=scrollEntry.props.size.y)
    assert(widget('detailIcon').props.resource==stack.icon)
    stack.icon,stack.effectIcons=bottleIcon,bottleEffects
    exchange.refresh();stackEntry=row('right','02')
    stackEntry.events.mouseClick{button=1,withShift=true}
    assert(confirmed.count==8)
    exchange.onFrame()
    exchange.onKeyPress{code=keys.Enter,withCtrl=true}
    assert(confirmed.count==1 and submitted==2,'Ctrl+Enter transfers one, without settlement')
    local oldButton=widget('action1').events.mouseRelease
    exchange.onFrame();press('E')
    assert(element.layout.name=='stackQuantity' and widget('stackCount').props.text=='8 / 8')
    assert(not hintWidget('action1') and not hintWidget('offerAction1'),'quantity picker must hide background hints')
    oldButton{button=1};press('E')
    assert(element.layout.name=='stackQuantity','opening E or a covered button cannot commit')
    -- OpenMW mouseClick carries nil, unlike mousePress/mouseRelease.
    local retiredMinus=widget('stackMinus').events.mouseClick
    local retiredConfirm=widget('stackConfirm').events.mouseRelease
    widget('stackPlus').events.mouseClick()
    assert(widget('stackCount').props.text=='8 / 8')
    retiredMinus()
    assert(widget('stackCount').props.text=='7 / 8')
    widget('stackPlus').events.mouseClick()
    assert(widget('stackCount').props.text=='8 / 8')
    press('LeftArrow');press('LeftArrow')
    assert(widget('stackCount').props.text=='6 / 8')
    retiredConfirm()
    assert(confirmed.count==6 and widget('selection').props.text=='right02')
    local commits=#confirmed
    retiredConfirm()
    assert(#confirmed==commits,'closed picker submitted twice')
    exchange.onFrame();assert(hintWidget('action1'),'closing a modal must restore hints on the next frame')
    click('action1');assert(element.layout.name=='stackQuantity')
    retiredMinus();retiredConfirm()
    assert(widget('stackCount').props.text=='8 / 8' and #confirmed==commits,
        'retired picker changed the new quantity or submitted it')
    stack.count=6
    widget('stackConfirm').events.mouseRelease()
    assert(#confirmed==commits and widget('selection').props.text=='right02','stale maximum submitted')
    exchange.onFrame()
    click('action1');stack.theftRisk=true
    widget('stackConfirm').events.mouseRelease()
    assert(#confirmed==commits and widget('detail').props.text:match('TheftRisk'),'newly illegal withdrawal submitted')
    exchange.onFrame()
    click('action1');widget('stackCancel').events.mouseRelease()
    assert(#confirmed==commits and widget('pane.right.list'),'mouse cancellation transferred items')
    exchange.onFrame()
    click('action1');press('Escape');assert(#confirmed==commits and not find(element.layout,'stackDialog'))
    exchange.onFrame()
    click('action1');press('Backspace');assert(#confirmed==commits and widget('pane.right.list'))
    exchange.onFrame()
    stack.icon='icons/merchant-item.dds'
    stack.count,stack.stolenCount,stack.marked=nil,nil,nil
    exchange.refresh()
    assert(find(row('right','02'),'theftMark') and widget('detail').props.text:match('TheftRisk'))
    stack.theftRisk=nil
    stack.detail=string.rep('Описание длинного эффекта\n',30)..'Последняя строка'
    exchange.refresh()
    local read=widget('detailScrollbar')
    read.change(100)
    assert(widget('detail').props.anchor.y==1 and widget('detail').props.text:match('Последняя строка'))
    read.change(0)
    assert(widget('detail').props.anchor.y==1,'a retired scrollbar cannot change the new layout')
    widget('detailScrollbar').change(0)
    assert(widget('detail').props.anchor.y==0)
    stack.detail='Цена за штуку\nВес\nСтоимость\nСнижает входящий урон\nДлительность'
    exchange.refresh()
    size.x,size.y=1720,1080;exchange.refresh()
    assert(widget('detailViewport').props.size.y>=5*17 and not find(element.layout,'detailScrollbar'),
        'ordinary merchant item effects should fit together with price, weight and value')
    local listBottom=box('pane.right.list').b
    stack.detail=string.rep('Длинное описание\n',30)
    exchange.refresh()
    assert(widget('detailScrollbar') and box('pane.right.list').b==listBottom,
        'changing the inspected card must leave the table rows stationary')
    for _,vp in ipairs({{936,614},{660,360},{320,240},{213,133}}) do
        size.x,size.y=vp[1],vp[2];exchange.refresh()
        local left,right=box('pane.left'),box('pane.right')
        assert(left.r<right.x and right.r<=size.x+.001 and right.b<=size.y+.001)
        for _,side in ipairs({'left','right'}) do
            local pane=side=='left' and left or right
            local list=box('pane.'..side..'.list',pane)
            assert(inside(list,pane) and separate(box('pane.'..side..'.tabs',pane),list))
        end
        local card=box('description',left)
        local desc,foot=box('detailViewport',card),box('inventoryFooter',left)
        assert(inside(desc,card))
        assert(inside(foot,left) and separate(desc,foot) and separate(desc,box('pane.left.list',left)))
        assert(not find(element.layout,'offerAction1') and not find(element.layout,'action1'))
        assert(hintWidget('offerAction1') and hintWidget('action1'))
        local _,bounds=exchange.bounds()
        local owner=visibleHintOwner()
        assert(bounds.y+bounds.h<=owner.layout.props.position.y,
            'paired inventories overlap the screen-bottom hint strip')
    end
    size.x,size.y=1960,1000;exchange.refresh()
    local grip=widget('pane.right.title').events
    mouse(grip,'mousePress',1,800,140);mouse(grip,'mouseMove',1,835,155);mouse(grip,'mouseRelease',1,835,155)
    assert(savedPositions.Exchange and savedPositions.Exchange.x>.5 and savedPositions.Exchange.y>.5)
    exchange.hide();stale{button=1};assert(#confirmed==commits)
    print('PASS: reachable nonempty tabs span both panes; bottom hints, retained haggle controls, destination offer sorting, theft badges, stack shortcuts, modal confirmation, stale-stack cancellation and compact controls')
end

-- The actual shared modal owner handles merchant-funds consent without a
-- quantity slider, native mode changes or background activation.
do
    picker.sectionTabs=originalTabs
    size.x,size.y=1280,800
    local accepted,cancelled,used,available=0,0,0,true
    local modalView=viewModule.new{name='FundsConsent',title='Trade',inventoryRows=true,
        tabs={{id='all',label='All'}},columns=function()return columnSpecs end,
        rows=function()return {catalogue[2]} end,actions=function()return {} end,
        activate=function()used=used+1 end,active=function()return available end,close=function()end}
    modalView.show()
    local background=widget('row.b').events.mouseClick
    local options={title='Недостаточно золота',
        message='Торговец согласен на сделку за 7000, но у него осталось только 200 золота. Продать за всё золото торговца?',
        cancelLabel='Отказаться',confirmLabel='Продать за 200'}
    local function ask()
        return modalView.confirm(options,function()accepted=accepted+1 end,function()cancelled=cancelled+1 end)
    end
    pressed.Enter=true
    assert(ask() and not ask(),'one modal owner must block a second question')
    local stale=widget('confirmationAccept').events.mouseRelease
    background{button=1}
    modalView.onFrame();modalView.onKeyPress{code=keys.Enter}
    modalView.onKeyPress{code=keys.LeftArrow};modalView.onMouseWheel(1)
    assert(accepted==0 and cancelled==0 and used==0,'opening Enter/background input accepted a trade')
    pressed.Enter=nil;modalView.onFrame()
    modalView.onKeyPress{code=keys.Escape}
    assert(cancelled==1 and accepted==0 and not find(element.layout,'confirmationDialog'))
    stale();assert(accepted==0,'a retired confirmation callback accepted a trade')
    assert(ask())
    widget('confirmationAccept').events.mouseRelease() -- Hints also accept payload-free callbacks.
    assert(accepted==1 and cancelled==1)
    assert(ask());widget('confirmationCancel').events.mouseRelease()
    assert(accepted==1 and cancelled==2)
    for _,vp in ipairs({{1280,800},{320,240},{213,133},{180,124}}) do
        size.x,size.y=vp[1],vp[2];modalView.refresh();assert(ask())
        local props=widget('confirmationDialog').props
        local x=size.x*props.relativePosition.x-props.size.x*props.anchor.x+(props.position and props.position.x or 0)
        local y=size.y*props.relativePosition.y-props.size.y*props.anchor.y+(props.position and props.position.y or 0)
        local dialog={x=x,y=y,r=x+props.size.x,b=y+props.size.y}
        assert(inside(dialog,{x=0,y=0,r=size.x,b=size.y}))
        for _,name in ipairs({'confirmationTitle','confirmationMessage'}) do
            assert(inside(box(name,dialog),dialog),'confirmation content escaped its panel: '..name)
        end
        assert(not find(element.layout,'confirmationAccept') and not find(element.layout,'confirmationCancel'))
        assert(hintWidget('confirmationAccept') and hintWidget('confirmationCancel'))
        assert(dialog.b<=visibleHintOwner().layout.props.position.y-8,'modal overlaps its screen actions')
        modalView.onKeyPress{code=keys.Backspace}
    end
    assert(ask());available=false;modalView.onFrame()
    assert(cancelled==7 and accepted==1,'losing the trade must cancel the question once')
    available=true;assert(ask());modalView.hide()
    assert(cancelled==8 and accepted==1,'hiding the menu must cancel unsubmitted consent')
    print('PASS: real two-choice consent, held-opener guard, stale/background input, cancellation/lifecycle and compact dialog bounds')
end
