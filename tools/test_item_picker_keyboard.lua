-- Actual shared input, ownership, viewport and row layout helpers. Native
-- OpenMW key delivery/font/rendering still require a separate gameplay check.
local report=print
local mode='Interface'
local function vector2(x,y)return {x=x,y=y}end
local function rgb(r,g,b)return {r=r,g=g,b=b}end
local I={UI={getMode=function()return mode end},MWUI={templates={textNormal={},textHeader={},box={}}}}
local input={KEY={W=17,S=31,UpArrow=200,DownArrow=208,Enter=28,NP_Enter=156}}
local ui={TYPE={Text='Text',Image='Image',Container='Container',Flex='Flex'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},texture=function(value)return value end,
    content=function(value)return value end}
local modules={
    ['openmw.async']={callback=function(_,fn)return fn end},
    ['openmw.core']={l10n=function()return function(key)return key end end},
    ['openmw.interfaces']=I,['openmw.self']={},['openmw.types']={},['openmw.ui']=ui,
    ['openmw.util']={vector2=vector2,color={rgb=rgb}},['openmw.input']=input,
    ['scripts.Requiem.debug_log']={print=report,enabled=function()return false end},
    ['scripts.Requiem.equipment_stats']={},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end},
}
for name,value in pairs(modules)do package.loaded[name]=value end
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
local function event(key,symbol)return {code=input.KEY[key],symbol=symbol or ''}end
for _,case in ipairs({{'W','ц',-1},{'S','ы',1},{'UpArrow','',-1},{'DownArrow','',1},
    {'W','s',-1},{'S','w',1},{'UpArrow','s',-1},{'DownArrow','w',1}})do
    assert(picker.navigationDirection(event(case[1],case[2]))==case[3],case[1]..' physical code ignored')
end
for _,case in ipairs({{'w',-1},{'W',-1},{'s',1},{'S',1}})do
    assert(picker.navigationDirection({symbol=case[1]})==case[2],'symbol fallback '..case[1])
end
assert(picker.navigationDirection({code=999,symbol='w'})==-1)
for _,symbol in ipairs({'ц','ы','','up','down','arrowdown','a','enter'})do
    assert(picker.navigationDirection({code=999,symbol=symbol})==nil,'unrequested symbol '..symbol)
end
assert(picker.navigationDirection(nil)==nil and picker.navigationDirection({})==nil)
assert(picker.isSelectionConfirmKey(event('Enter'))and picker.isSelectionConfirmKey(event('NP_Enter')))
assert(not picker.isSelectionConfirmKey(nil)and not picker.isSelectionConfirmKey({symbol='Enter'}))
for _,key in ipairs({'W','S','UpArrow','DownArrow'})do assert(not picker.isSelectionConfirmKey(event(key)))end
for _,modifier in ipairs({'withCtrl','withAlt','withShift','withSuper'})do
    for _,key in ipairs({'W','S','UpArrow','DownArrow','Enter','NP_Enter'})do
        local pressed=event(key,key=='W'and'w'or(key=='S'and's'or''));pressed[modifier]=true
        assert(picker.navigationDirection(pressed)==nil,modifier..' navigation chord intercepted')
        assert(not picker.isSelectionConfirmKey(pressed),modifier..' confirmation chord intercepted')
    end
end

local function step(total,index,direction,offset,visible,expectedIndex,expectedOffset)
    local nextIndex,nextOffset=picker.selectionStep(total,index,direction,offset,visible)
    assert(nextIndex==expectedIndex and nextOffset==expectedOffset,
        'viewport step: '..tostring(nextIndex)..'/'..tostring(nextOffset))
end
step(0,nil,1,999,5,nil,0);step(-4,2,-1,-3,5,nil,0)
step(8,nil,1,4,5,1,0);step(8,nil,-1,0,5,8,3)
step(8,0,1,0,5,1,0);step(8,99,-1,0,5,8,3)
step(8,1,-1,0,5,1,0);step(8,8,1,3,5,8,3)
step(8,4,1,0,5,5,0);step(8,5,1,0,5,6,1)
step(8,4,-1,3,5,3,2);step(1,nil,1,88,5,1,0)
step(8,4,0,1,5,4,1);step(8,nil,0,1,5,nil,1)
for total=1,17 do
    for visible=1,7 do
        local index,offset=nil,0
        for _=1,total+3 do
            local previous=index
            index,offset=picker.selectionStep(total,index,1,offset,visible)
            assert(index==(previous and math.min(previous+1,total)or 1),'Down skips/wraps a row')
            assert(index>offset and index<=offset+visible,'Down cursor escaped viewport')
            assert(offset>=0 and offset<=math.max(0,total-visible),'Down offset escaped bounds')
        end
        for _=1,total+3 do
            local previous=index
            index,offset=picker.selectionStep(total,index,-1,offset,visible)
            assert(index==math.max(previous-1,1),'Up skips/wraps a row')
            assert(index>offset and index<=offset+visible,'Up cursor escaped viewport')
            assert(offset>=0 and offset<=math.max(0,total-visible),'Up offset escaped bounds')
        end
    end
end

-- Keyboard goes only to the latest live owner of the matching host mode.
assert(not picker.keyboardAllowed('base'))
local baseOpen=true
picker.registerKeyboardMenu('base',function()return baseOpen end)
assert(picker.keyboardAllowed('base'))
picker.registerKeyboardMenu('overlay',function()return true end)
assert(picker.keyboardAllowed('overlay')and not picker.keyboardAllowed('base'))
picker.registerKeyboardMenu('base',function()return baseOpen end)
assert(picker.keyboardAllowed('overlay')and not picker.keyboardAllowed('base'),'background rebuild stole input')
picker.unregisterKeyboardMenu('overlay');assert(picker.keyboardAllowed('base'))
picker.registerKeyboardMenu('stale',function()return false end)
assert(picker.keyboardAllowed('base'),'closed owner did not expire')
picker.registerKeyboardMenu('broken',function()error('closed native object')end)
assert(picker.keyboardAllowed('base'),'broken owner did not expire')
picker.registerKeyboardMenu('shop',function()return true end,'SpellBuying')
assert(not picker.keyboardAllowed('shop')and not picker.keyboardAllowed('base'))
mode='SpellBuying';assert(picker.keyboardAllowed('shop')and not picker.keyboardAllowed('base'))
picker.registerKeyboardMenu('base',function()return baseOpen end)
assert(picker.keyboardAllowed('shop'),'rebuilding default-mode owner stole shop focus')
for _,other in ipairs({'Dialogue','Console','Inventory','Barter','Container'})do
    mode=other;assert(not picker.keyboardAllowed('base')and not picker.keyboardAllowed('shop'),other)
end
mode=nil;assert(not picker.keyboardAllowed('shop'))
picker.unregisterKeyboardMenu('shop');mode='Interface';assert(picker.keyboardAllowed('base'))
baseOpen=false;assert(not picker.keyboardAllowed('base'))
picker.registerKeyboardMenu('new',function()return true end)
assert(picker.keyboardAllowed('new'))
local UI=I.UI;I.UI=nil;assert(not picker.keyboardAllowed('new'));I.UI=UI
picker.unregisterKeyboardMenu('new');picker.unregisterKeyboardMenu('new')
assert(not picker.keyboardAllowed('new'))

local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end
    return true
end
local function texture(node,path)
    return node.props and node.props.resource and node.props.resource.path==path
end
local clicks=0
for _,available in ipairs({true,false})do
    for _,selected in ipairs({true,false})do
        local opts={width=360,height=50,icon='fixture/item.dds',iconSize=38,title='Item',detail='Reason',
            rightText='x12',rightWidth=42,available=available,selected=selected,onClick=function()clicks=clicks+1 end}
        local base=picker.itemRow(opts)
        opts.keyboardFocused=true
        local focused=picker.itemRow(opts)
        assert(#focused.content==#base.content,'keyboard focus must not add border edges')
        local stripeCount=0
        for index,node in ipairs(base.content)do
            local current=focused.content[index]
            if texture(node,'white')then
                stripeCount=stripeCount+1
                local expected=picker.selectionAccent(true,50)
                assert(equal(current,expected),'keyboard focus must use the original left stripe')
            else assert(equal(node,current),'keyboard focus changed selection/availability content')end
        end
        assert(stripeCount==1,'selected and focused must share exactly one left stripe')
        local icon,title,marker,accent
        for _,node in ipairs(base.content)do
            if texture(node,'fixture/item.dds')then icon=node end
            if node.props and node.props.text=='Item'then title=node end
            if texture(node,'textures/Requiem/available.png')or texture(node,'textures/Requiem/unavailable.png')then marker=node end
            if texture(node,'white')then accent=node end
        end
        assert(icon and title and marker and accent)
        assert((accent.props.alpha>0)==selected,'unfocused stripe must follow selected state')
        assert(texture(marker,available and'textures/Requiem/available.png'or'textures/Requiem/unavailable.png'))
        assert(equal(title.props.textColor,available and picker.selectedTextColor or picker.disabledTextColor))
        assert((icon.props.alpha==1)==available,'keyboard focus brightens a blocked item')
        assert(opts.selected==selected,'focus mutated multi-selection')
        local before=clicks
        focused.events.mouseClick();assert(clicks==before+1,'focus changed ordinary mouse selection')
    end
end
-- A focus-only cursor must not inherit the brighter selected-row styling.
local custom={r=.2,g=.3,b=.4}
local unclassified=picker.itemRow{width=360,height=50,title='Custom',detail='Detail',
    rightText='x2',rightWidth=30,titleColor=custom,detailColor=custom,rightTextColor=custom,
    keyboardFocused=true,selected=false}
for _,node in ipairs(unclassified.content)do
    if node.props and node.props.text then assert(equal(node.props.textColor,custom))end
end
report('PASS: actual shared physical-code/symbol/modifier/Enter input, clamped viewport navigation, live modal ownership/host modes, stale cleanup, and one original left stripe preserving selection/availability/mouse callbacks')

-- Page navigation is presentation only: previous/current/next with centered
-- active title. Clicks dispatch to the existing owner, never a craft action.
local tabLabels={
    {'Специализация','Избранные характеристики','Навыки','Знак рождения'},
    {'Specialization','Favored Attributes','Skills','Birthsign'},
}
local function tabPart(tab,suffix)
    for _,node in ipairs(tab.content)do
        if node.name==tab.name..suffix then return node end
    end
end
local function assertPageSurface(tab,active)
    assert(#tab.content==1 and tab.content[1].type=='Text',
        'Page titles must retain one caption without outlines, stripes or arrows')
    if active then
        assert(tab.template and tab.template.alpha==picker.selectionAreaAlpha()
            and tab.template.padding==0,
            'The active title slot must use the shared list background without padding')
    else
        assert(tab.template==nil,'Neighbor titles must remain transparent')
    end
end
for _,labels in ipairs(tabLabels)do
    for _,width in ipairs({650,704,900})do
      for _,height in ipairs({30,40})do
       for _,count in ipairs({3,4})do
        local definitions={}
        for index=1,count do definitions[index]={id=tostring(index),label=labels[index]}end
        for current=1,count do
            local selected={}
            local tabs=picker.sectionTabs{name='fixtureSections',width=width,height=height,
                tabs=definitions,active=tostring(current),
                onSelect=function(id)selected[#selected+1]=id end}
            assert(tabs.props.size.x==width and tabs.props.size.y==height and #tabs.content==3)
            local expected={(current-2)%count+1,current,current%count+1}
            local lastRight=0
            for slot,tab in ipairs(tabs.content)do
                local caption=tab.content[1]
                assert(tab.name=='fixtureSections.'..expected[slot]
                    and caption.props.text==labels[expected[slot]] and caption.props.wordWrap,
                    'Show the previous/current/next full localized names in cyclic order')
                assertPageSurface(tab,slot==2)
                assert(caption.props.textSize==(slot==2 and 17 or 14)
                    and caption.props.textColor==(slot==2 and picker.selectedTextColor or picker.disabledTextColor),
                    'Keep the current title larger and bright, neighbors smaller and gray')
                assert(tab.props.position.x>=lastRight
                    and tab.props.position.x+tab.props.size.x<=width+1e-6)
                assert(caption.props.position.x>=0
                    and caption.props.position.x+caption.props.size.x<=tab.props.size.x)
                assert(tab.props.position.y==0 and tab.props.size.y==height
                    and caption.props.position.y+caption.props.size.y<=height)
                lastRight=tab.props.position.x+tab.props.size.x
            end
            local middle=tabs.content[2].props
            assert(math.abs(middle.position.x+middle.size.x/2-width/2)<1e-6,
                'The active title must stay at the center after every change')
            tabs.content[2].events.mouseClick({button=1})
            tabs.content[3].events.mouseClick({button=2})
            assert(#selected==0,'Current/right clicks must not change pages')
            tabs.content[1].events.mouseClick({button=1})
            tabs.content[3].events.mouseClick({button=1})
            assert(#selected==2 and selected[1]==tostring(expected[1]) and selected[2]==tostring(expected[3]),
                'Gray neighbors remain clickable and dispatch their own previous/next id')
        end
       end
      end
    end
end
-- The opt-in Favorites strip shows every page in fixed order while retaining
-- page surfaces/text styling (not the closed brewing-toggle outlines).
local favoriteTabIds={'all','weapon','apparel','magic','consumable'}
local favoriteTabLabels={
    {'Все','Оружие','Экипировка','Магия','Расходники'},
    {'All','Weapons','Apparel','Magic','Consumables'},
}
for _,labels in ipairs(favoriteTabLabels)do
    local definitions={}
    for index,id in ipairs(favoriteTabIds)do definitions[index]={id=id,label=labels[index]}end
    for _,scale in ipairs({1,456/502})do
        local width,height,gap=528*scale,36*scale,4*scale
        for current=1,#definitions do
            local selected={}
            local tabs=picker.sectionTabs{name='allFavoriteTabs',width=width,height=height,
                gap=gap,labelPadding=4*scale,textSize=14*scale,neighborTextSize=14*scale,
                showAll=true,active=definitions[current].id,tabs=definitions,
                onSelect=function(id)selected[#selected+1]=id end}
            assert(#tabs.content==5,'All five Favorites pages must remain visible together')
            local lastRight=-gap
            for index,tab in ipairs(tabs.content)do
                local caption=tab.content[1].props
                local active=index==current
                assert(tab.name=='allFavoriteTabs.'..favoriteTabIds[index]
                    and caption.text==labels[index] and caption.wordWrap and caption.multiline,
                    'All-page navigation must keep stable order and complete RU/EN labels')
                assertPageSurface(tab,active)
                assert(caption.textSize==14*scale and caption.textColor==
                    (active and picker.selectedTextColor or picker.disabledTextColor),
                    'All-page navigation must keep the shared page typography and active color')
                assert(tab.props.position.x>=lastRight+gap-1e-6
                    and tab.props.position.x+tab.props.size.x<=width+1e-6,
                    'All-page slots must fit without overlap at compact and scaled widths')
                assert(caption.position.x>=0 and caption.size.x>0
                    and caption.position.x+caption.size.x<=tab.props.size.x+1e-6
                    and caption.position.y+caption.size.y<=height+1e-6,
                    'Full localized caption bounds must stay inside each page slot')
                lastRight=tab.props.position.x+tab.props.size.x
            end
            -- Two positions away was unreachable by one click in the carousel.
            local distant=(current+1)%#definitions+1
            tabs.content[distant].events.mouseClick({button=2})
            tabs.content[current].events.mouseClick({button=1})
            assert(#selected==0,'Current-page and right clicks must remain inert')
            tabs.content[distant].events.mouseClick({button=1})
            assert(#selected==1 and selected[1]==favoriteTabIds[distant],
                'One click must directly select a distant visible page')
        end
    end
    local calls=0
    local disabled=picker.sectionTabs{width=528,height=36,showAll=true,enabled=false,
        tabs=definitions,active='all',onSelect=function()calls=calls+1 end}
    for _,tab in ipairs(disabled.content)do tab.events.mouseClick({button=1})end
    assert(calls==0,'Disabling all tabs during key capture must block every direct page click')
    definitions[4].enabled=false
    local mixed=picker.sectionTabs{width=528,height=36,showAll=true,
        tabs=definitions,active='all',onSelect=function()calls=calls+1 end}
    mixed.content[4].events.mouseClick({button=1});assert(calls==0,'Per-page disabled state was lost in showAll')
    mixed.content[5].events.mouseClick({button=1});assert(calls==1,'Enabled distant page was blocked by a disabled neighbor')
end
do
    local tabs=picker.sectionTabs{width=528,height=36,gap=4,showAll=true,activeWidth=300,
        tabs={{id='a',label='First'},{id='b',label='Second'},{id='c',label='Third'}},active='b'}
    local expected=(528-8)/3
    for index,tab in ipairs(tabs.content)do
        assert(math.abs(tab.props.size.x-expected)<1e-6
            and math.abs(tab.props.position.x-(index-1)*(expected+4))<1e-6,
            'showAll must not inherit the centered three-column activeWidth override')
    end
end
-- Companion-only width overrides preserve a centered active title and full
-- neighboring labels while ordinary section/toggle geometry above stays equal.
for _,width in ipairs({262,320})do
    local small=width<300
    local tabs=picker.sectionTabs{width=width,height=40,gap=4,labelPadding=1,
        activeWidth=math.floor(width*.375),textSize=small and 15 or nil,neighborTextSize=small and 12 or nil,
        tabs={{id='alembic',label='Перегонный куб'},{id='calcinator',label='Кальцинатор'},{id='mortar',label='Ступка'}},
        active='calcinator'}
    local lastRight=0
    for index,tab in ipairs(tabs.content)do
        local caption=tab.content[1].props
        assert(tab.props.position.x>=lastRight and tab.props.position.x+tab.props.size.x<=width)
        assert(caption.position.x==1 and caption.size.x==tab.props.size.x-2)
        assert(caption.textSize==(index==2 and (small and 15 or 17) or (small and 12 or 14)))
        if index==2 then
            assert(tab.props.position.x+tab.props.size.x/2==width/2)
            assert(caption.size.x>=(small and 94 or 105),'Full Calcinator title needs room at the chosen text size')
        else
            assert(caption.size.x>=(small and 74 or 84),'Neighbors must also fit the longest single apparatus word')
        end
        lastRight=tab.props.position.x+tab.props.size.x
    end
end
for _,count in ipairs({1,2})do
    local definitions={{id='item',label='Зачарованный предмет'}}
    if count==2 then definitions[2]={id='soul',label='Камень душ'}end
    for current=1,count do
        local tabs=picker.sectionTabs{name='shortSections',width=666,height=40,
            tabs=definitions,active=definitions[current].id}
        assert(#tabs.content==count,'Do not repeat the only neighbor in a two-page menu')
        for _,tab in ipairs(tabs.content)do
            local middle=tab.props.position.x+tab.props.size.x/2
            local active=tab.name=='shortSections.'..definitions[current].id
            assertPageSurface(tab,active)
            if active then
                assert(math.abs(middle-333)<1e-6)
            else
                assert(current==1 and middle>333 or current==2 and middle<333)
            end
        end
    end
end
do
    local config=require('scripts.Requiem.balance_config').uiPresentation
    local original=config.itemPickerAreaAlpha
    config.itemPickerAreaAlpha=.73
    local tabs=picker.sectionTabs{width=666,height=40,
        tabs={{id='item',label='Item'},{id='soul',label='Soul Gem'},{id='effect',label='Effect'}},active='soul'}
    assert(picker.selectionAreaAlpha()==.73 and picker.area({},1,1).template.alpha==.73)
    for index,tab in ipairs(tabs.content)do assertPageSurface(tab,index==2)end
    config.itemPickerAreaAlpha=original
end
for _,active in ipairs({'potion','poison'})do
    local tabs=picker.sectionTabs{width=180,height=32,variant='toggle',gap=0,
        tabs={{id='potion',label='Зелья'},{id='poison',label='Яды'}},active=active}
    assert(#tabs.content==2 and tabs.content[2].props.position.x==90)
    for _,tab in ipairs(tabs.content)do
        assert(tab.props.position.y==0 and tab.props.size.y==32)
        assert(tabPart(tab,'.pageEdge'),'A mode switch must have a closed outline on both segments')
    end
end
for _,enabled in ipairs({false,true})do
    local calls=0
    local tabs=picker.sectionTabs{width=180,height=32,enabled=enabled,
        tabs={{id='potion',label='Зелья'},{id='poison',label='Яды',enabled=not enabled}},
        active='potion',onSelect=function()calls=calls+1 end}
    tabs.content[2].events.mouseClick({button=1})
    tabs.content[1].events.mouseClick({button=1})
    assert(calls==0,'Disabled or current tabs must not invoke the owner')
end
-- Shared right-side tool placement must not cover the main crafting menu,
-- including small logical viewports independently of Retina backing pixels.
for _,size in ipairs({{800,600},{960,540},{1024,768},{1600,900},{1920,1080}})do
    local g=picker.rightToolLayout(vector2(size[1],size[2]),{mainWidth=706,sideWidth=360})
    assert(g.mainX>=16 and g.mainWidth>0 and g.sideWidth>=280)
    assert(g.mainX+g.mainWidth+g.gap<=g.sideX)
    assert(g.sideX+g.sideWidth<=size[1]-16 and g.availableHeight==size[2]-32)
end
local wide=picker.rightToolLayout(vector2(1920,1080))
assert(wide.mainX==(1920-wide.mainWidth)/2,'Keep the main menu centered when both windows fit')
assert(picker.cleanDisplayText('First\n________\nNext __ line\nid__kept')=='First\nNext  line\nid__kept')
assert(picker.cleanDisplayText('__none__')=='__none__','Do not rewrite identifiers')
local cleanRow=picker.itemRow{width=300,height=64,title='Name\n____',detail='Info __ detail',wrapTitle=true}
assert(cleanRow.content[1].props.text=='Name' and cleanRow.content[1].props.wordWrap==true)
assert(cleanRow.content[2].props.text=='Info  detail')
local hovered,offsets={},{}
local scroll=picker.verticalScrollbar{totalRows=12,visibleRows=5,offset=2,height=240,
    onPointerFocus=function(value)hovered[#hovered+1]=value end,
    onOffsetChanged=function(value)offsets[#offsets+1]=value end}
for _,part in ipairs(scroll.content)do
    part.events.mouseMove({offset=vector2(0,30)})
    assert(hovered[#hovered]==true)
    part.events.focusLoss()
    assert(hovered[#hovered]==false)
end
assert(#offsets==0,'Hover must not scroll')
scroll.content[3].events.mouseClick()
assert(offsets[1]==3 and hovered[#hovered]==true)
scroll.content[2].events.mouseMove({button=1,offset=vector2(0,190)})
assert(offsets[#offsets]==7,'Scrollbar drag must retain its bounded behavior')
report('PASS: shared keyboard/tabs, non-overlapping right-side tools, display-only divider cleanup, optional row wrapping and scrollbar focus/drag')
-- Personal magic has thirteen categories. Icon slots remain independently
-- clickable, including at the narrowest user-selectable panel width.
do
    local categories={}
    for i=1,13 do categories[i]={id='cat'..i,label='Category '..i,icon='test/'..i..'.dds'} end
    local chosen,hovered
    local bar=picker.sectionTabs{tabs=categories,active='cat9',icons=true,showAll=true,width=286,height=26,gap=2,
        onSelect=function(id)chosen=id end,onHover=function(id,over)hovered=over and id or nil end}
    assert(#bar.content==13)
    local right=0
    for i,tab in ipairs(bar.content) do
        local icon=tab.content[1]
        assert(tab.props.position.x>=right-0.0001)
        right=tab.props.position.x+tab.props.size.x
        assert(right<=286.0001 and icon.type==ui.TYPE.Image and icon.props.resource.path==categories[i].icon)
        assert(icon.props.position.x>=0 and icon.props.position.x+icon.props.size.x<=tab.props.size.x+.0001)
        assert(#tab.content==(i==9 and 2 or 1))
        tab.events.mouseMove();assert(hovered==categories[i].id)
        tab.events.focusLoss();assert(not hovered)
        tab.events.mouseClick({button=1})
        if i~=9 then assert(chosen==categories[i].id) end
    end
    assert(math.abs(right-286)<.0001)
    local filtered=picker.sectionTabs{tabs=categories,available={cat1=true},active='cat1',icons=true,
        showAll=true,width=286,height=26,onSelect=function(id)chosen=id end}
    chosen=nil
    local empty=filtered.content[2]
    empty.events.mouseClick{button=1}
    assert(not chosen and empty.content[1].props.color==picker.disabledTextColor
        and empty.content[1].props.alpha<filtered.content[1].content[1].props.alpha)
end
print('PASS: thirteen simultaneously visible icon tabs, distinct callbacks, active underline and hover labels at 286 logical px')
