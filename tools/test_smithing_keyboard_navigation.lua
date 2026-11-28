-- Run the production crafting/tempering keyboard closures with the real shared
-- selection helper. Engine input/layout are mocked; transactions are traps.
local report=print
local function vector2(x,y) return {x=x,y=y} end
local input={KEY={W=26,S=22,UpArrow=82,DownArrow=81}}
local ui={TYPE={Image='Image',Text='Text',Container='Container',Flex='Flex',Widget='Widget'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},content=function(v)return setmetatable(v,{__index={add=table.insert}}) end,
    texture=function(v) return v end}
local interfaces={MWUI={templates={textNormal={},textHeader={}}}}
local currentMode='Interface'
interfaces.UI={getMode=function() return currentMode end}
local mocks={
    ['openmw.storage']={playerSection=function()
        local values={}
        return {getCopy=function(_,key)return values[key] end,set=function(_,key,value)values[key]=value end}
    end},
    ['openmw.async']={callback=function(_,fn) return fn end},
    ['openmw.core']={l10n=function() return function(key) return key end end},
    ['openmw.interfaces']=interfaces,['openmw.self']={},['openmw.input']=input,
    ['openmw.types']={Actor={},Item={},Weapon={},Armor={}},['openmw.ui']=ui,
    ['openmw.util']={vector2=vector2,color={rgb=function(r,g,b) return {r=r,g=g,b=b} end}},
    ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end,flatPanelAlpha=function()return .6 end},['scripts.Requiem.equipment_stats']={},
}
for name,value in pairs(mocks) do package.loaded[name]=value end
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
package.loaded['scripts.Requiem.item_picker_ui']=picker
local function origin(layout,screen)
    local p=layout.props
    return vector2(p.position.x+p.relativePosition.x*screen.x-p.anchor.x*p.size.x,
        p.position.y+p.relativePosition.y*screen.y-p.anchor.y*p.size.y)
end
local function source(path)
    local file=assert(io.open(path,'r'))
    local value=file:read('*a'); file:close(); return value
end
local function loadClosure(body,env)
    setmetatable(env,{__index=_G})
    local chunk=assert(loadstring(body))
    setfenv(chunk,env)
    return chunk()
end
local function key(name)
    return {code=assert(input.KEY[name]),symbol=(name=='W' or name=='S') and name:lower() or ''}
end
local entries={}
for i=1,9 do entries[i]={key='recipe'..i,canCraft=i~=2} end
local craftingEnv={M={},element={},pendingRecipe=nil,ownsInterfaceMode=true,
    windows={onKeyPress=function()return false end},
    I=interfaces,itemPicker=picker,displayedRecipes=entries,selectedKey='recipe1',
    scrollOffset=0,VISIBLE_ROWS=5,rebuilds=0,
    requestCraft=function() error('navigation attempted crafting') end}
craftingEnv.rebuild=function() craftingEnv.rebuilds=craftingEnv.rebuilds+1 end
picker.registerKeyboardMenu('smithing-crafting',function() return craftingEnv.element~=nil end)
local craftingSource=source('scripts/Requiem/smithing_crafting_ui.lua')
loadClosure(assert(craftingSource:match('(function M.onKeyPress.-)\nfunction M.onMouseWheel'))..'\nreturn M.onKeyPress',craftingEnv)
local navigateCraft=craftingEnv.M.onKeyPress
assert(navigateCraft(key('S'))==true and craftingEnv.selectedKey=='recipe2',
    'blocked recipe must remain selectable for inspection')
assert(craftingEnv.scrollOffset==0 and craftingEnv.rebuilds==1)
for _=1,4 do navigateCraft(key('DownArrow')) end
assert(craftingEnv.selectedKey=='recipe6' and craftingEnv.scrollOffset==1,
    'crafting selection did not advance and scroll beyond five rows')
for _=1,20 do navigateCraft(key('S')) end
assert(craftingEnv.selectedKey=='recipe9' and craftingEnv.scrollOffset==4,
    'crafting selection wrapped beyond last recipe')
for _=1,20 do navigateCraft(key('W')) end
assert(craftingEnv.selectedKey=='recipe1' and craftingEnv.scrollOffset==0,
    'crafting selection wrapped before first recipe')
picker.registerKeyboardMenu('fixture-overlay',function() return true end)
local beforeOverlay=craftingEnv.rebuilds
assert(navigateCraft(key('DownArrow'))==false and craftingEnv.rebuilds==beforeOverlay
    and craftingEnv.selectedKey=='recipe1','covered crafting window handled keyboard input')
picker.unregisterKeyboardMenu('fixture-overlay')
for _,gate in ipairs({'closed','pending','not-owned','other-mode'}) do
    craftingEnv.element={}
    if gate=='closed' then craftingEnv.element=nil end
    craftingEnv.pendingRecipe=gate=='pending' and {} or nil
    craftingEnv.ownsInterfaceMode=gate~='not-owned'
    currentMode=gate=='other-mode' and 'Dialogue' or 'Interface'
    local before=craftingEnv.rebuilds
    assert(navigateCraft(key('S'))==false and craftingEnv.rebuilds==before
        and craftingEnv.selectedKey=='recipe1','crafting navigation ignored '..gate..' gate')
end
craftingEnv.element={};craftingEnv.pendingRecipe=nil;craftingEnv.ownsInterfaceMode=true;currentMode='Interface'
assert(navigateCraft({code=999})==false and craftingEnv.selectedKey=='recipe1')
craftingEnv.displayedRecipes={}
assert(navigateCraft(key('DownArrow'))==true and craftingEnv.selectedKey=='recipe1',
    'empty recipe list gained an invalid selection')
picker.unregisterKeyboardMenu('smithing-crafting')

local temperItems={}
for i=1,9 do temperItems[i]={item={id='item'..i},ui={canApply=i~=2}} end
local forwarded=0
local craftingOpen=false
local temperEnv={element={},currentView='temper',pendingUpgrade=false,ownsInterfaceMode=true,
    windows={onKeyPress=function()return false end},hubHints={onKeyPress=function()return false end},
    I=interfaces,itemPicker=picker,displayedTemperItems=temperItems,selectedTemperKey='item1',
    scrollOffset=0,VISIBLE_ROWS=5,rebuilds=0,
    temperKey=function(item) return item.id end,
    craftingUi={isOpen=function() return craftingOpen end,
        onKeyPress=function() forwarded=forwarded+1; return true end},
    improve=function() error('navigation attempted tempering') end}
temperEnv.rebuild=function() temperEnv.rebuilds=temperEnv.rebuilds+1 end
picker.registerKeyboardMenu('smithing-tempering',function() return temperEnv.element~=nil end)
local temperSource=source('scripts/Requiem/smithing_upgrade.lua')
local navigateTemper=loadClosure(assert(temperSource:match('(local function onKeyPress.-)\nlocal function resetInteractionState'))..'\nreturn onKeyPress',temperEnv)
navigateTemper(key('DownArrow'))
assert(temperEnv.selectedTemperKey=='item2' and temperEnv.rebuilds==1,
    'blocked tempering row must remain selectable for inspection')
for _=1,4 do navigateTemper(key('S')) end
assert(temperEnv.selectedTemperKey=='item6' and temperEnv.scrollOffset==1)
for _=1,20 do navigateTemper(key('DownArrow')) end
assert(temperEnv.selectedTemperKey=='item9' and temperEnv.scrollOffset==4)
for _=1,20 do navigateTemper(key('UpArrow')) end
assert(temperEnv.selectedTemperKey=='item1' and temperEnv.scrollOffset==0)
picker.registerKeyboardMenu('fixture-overlay',function() return true end)
beforeOverlay=temperEnv.rebuilds
navigateTemper(key('DownArrow'))
assert(temperEnv.rebuilds==beforeOverlay and temperEnv.selectedTemperKey=='item1',
    'covered tempering window handled keyboard input')
picker.unregisterKeyboardMenu('fixture-overlay')
for _,gate in ipairs({'closed','hub','pending','not-owned','other-mode'}) do
    temperEnv.element={}
    if gate=='closed' then temperEnv.element=nil end
    temperEnv.currentView=gate=='hub' and 'hub' or 'temper'
    temperEnv.pendingUpgrade=gate=='pending'
    temperEnv.ownsInterfaceMode=gate~='not-owned'
    currentMode=gate=='other-mode' and 'Console' or 'Interface'
    local before=temperEnv.rebuilds
    navigateTemper(key('S'))
    assert(temperEnv.rebuilds==before and temperEnv.selectedTemperKey=='item1',
        'tempering navigation ignored '..gate..' gate')
end
craftingOpen=true
assert(navigateTemper(key('S'))==true and forwarded==1,
    'smithing input was not forwarded exactly once to the open crafting window')
assert(temperEnv.selectedTemperKey=='item1','forwarded crafting input changed hidden tempering selection')
currentMode='Interface'
craftingEnv.displayedRecipes=entries
craftingEnv.hoveredHammer='panel';craftingEnv.selectedHammerId='hammer1'
craftingEnv.smithingTools={inventoryHammers=function()return {{recordId='hammer1'},{recordId='hammer2'}}end}
picker.registerKeyboardMenu('smithing-crafting',function()return true end)
local recipeBefore=craftingEnv.selectedKey
navigateCraft(key('S'))
assert(craftingEnv.selectedHammerId=='hammer2' and craftingEnv.selectedKey==recipeBefore,'Tool keyboard input moved recipes')
craftingEnv.hoveredHammer=nil;picker.unregisterKeyboardMenu('smithing-crafting')
craftingOpen=false;temperEnv.element={};temperEnv.currentView='temper';temperEnv.pendingUpgrade=false
currentMode='Interface';temperEnv.ownsInterfaceMode=true;temperEnv.hoveredHammer='panel';temperEnv.selectedHammerId='hammer1'
temperEnv.smithingTools=craftingEnv.smithingTools
picker.registerKeyboardMenu('smithing-tempering',function()return true end)
local itemBefore=temperEnv.selectedTemperKey
navigateTemper(key('S'))
assert(temperEnv.selectedHammerId=='hammer2' and temperEnv.selectedTemperKey==itemBefore,'Tool keyboard input moved temperable items')
temperEnv.hoveredHammer=nil;picker.unregisterKeyboardMenu('smithing-tempering')
report('PASS: production crafting/tempering keyboard handlers use shared navigation, inspect blocked rows, scroll and clamp, respect top-owner/host/pending/closed/hub gates, and delegate crafting input once without actions')

-- Execute both production hammer-list builders with the real shared row layout.
-- Inventory metadata is stubbed; selection/gating and UI bounds are not.
do
    local balance=require('scripts.Requiem.balance_config')
dofile('tools/fixtures/action_hints_ui.lua')
    assert(#balance.perks.smithing.tools.hammers<=5,'Supported hammer catalogue outgrew the visible tool list')
    for _,recipe in ipairs(require('scripts.Requiem.crafting_recipe_catalog').smithing)do
        assert(#recipe.ingredients<=4,'Material panel needs more rows for '..recipe.key)
    end
    mocks['scripts.Requiem.ui_style'].flatPanelTemplate=function(opts)return opts end
    local oldTooltip,oldHide,oldSpec=picker.showTooltip,picker.hideTooltip,picker.itemTooltipSpec
    local tooltip,hidden
    picker.showTooltip=function(key,position,spec)tooltip={key=key,position=position,spec=spec}end
    picker.hideTooltip=function()tooltip=nil;hidden=(hidden or 0)+1 end
    picker.itemTooltipSpec=function(item)return {title=item.name}end
    for _,case in ipairs({
        {prefix='smithing',source=craftingSource,next='buildLayout',pending='pendingRecipe'},
        {prefix='temper',source=temperSource,next='buildTemperLayout',pending='pendingUpgrade'},
    })do
        local hammers={}
        for i=1,5 do hammers[i]={recordId='hammer'..i,quality=i,
            record={name='Hammer '..i,icon='hammer.dds'},item={name='Hammer '..i},condition=10-i,maxCondition=20}end
        local env={element={},ownsInterfaceMode=true,profession='smithing',currentView='temper',
            serviceMode=false,toolUiGeneration=1,selectedHammerId='hammer5',I=interfaces,
            itemPicker=picker,ui=ui,util={vector2=vector2},async=mocks['openmw.async'],
            L=function(key)return key end,l10n=function(key)return key end,
            text=function(value,width)return {type=ui.TYPE.Text,props={text=value,size=vector2(width,28)}}end,
            requiredHammerName=function()return 'Hammer 3'end,
            smithingTools={inventoryHammers=function()return hammers end,
                qualifies=function(tool,skill)return tool.quality>=skill end},rebuilds=0}
        env.rebuild=function()env.rebuilds=env.rebuilds+1;env.toolUiGeneration=env.toolUiGeneration+1;picker.hideTooltip()end
        env.windowShell=loadClosure(assert(case.source:match('(local function windowShell.-\nend)'))..'\nreturn windowShell',env)
        local metrics={sideWidth=302,sideHeight=392,hammerHeight=64,sideX=482,viewport=vector2(800,600)}
        local builder=loadClosure(assert(case.source:match('(local function hammerList.-)\nlocal function '..case.next))..'\nreturn hammerList',env)
        currentMode='Interface'
        local panel=builder(hammers,3,true,{},metrics)
        assert(panel.name==case.prefix..'HammerList' and panel.props.size.x==302 and panel.props.size.y==392)
        local list=panel.content[1].content[1].content[2]
        assert(list.props.horizontal==false and #list.content==5 and list.props.size.y==336,
            'All five supported hammer types must be visible in the independent right pane')
        local height=0
        for i,row in ipairs(list.content)do
            assert(row.name==case.prefix..'Hammer.hammer'..i and row.props.size.x==274)
            height=height+row.props.size.y+(i>1 and list.props.gap or 0)
        end
        assert(height<=list.props.size.y and 28+4+list.props.size.y+24<=panel.props.size.y,
            'Hammer list and heading must fit the fixed requirement panel')
        local oldRow=list.content[1]
        oldRow.events.mouseMove({position=vector2(100,100)})
        assert(env.hoveredHammer=='hammer1' and env.selectedHammerId=='hammer5' and env.rebuilds==0
            and tooltip.spec.footer:find('SmithingToolTooWeak',1,true),'Hover must inspect suitability without selecting')
        oldRow.events.mouseClick()
        assert(env.selectedHammerId=='hammer1' and env.rebuilds==1 and not tooltip,
            'A weak hammer remains selectable; existing craft gates decide whether work is possible')
        oldRow.events.mouseClick();oldRow.events.mouseMove({position=vector2(100,100)})
        assert(env.rebuilds==1 and not tooltip,'Old row callbacks cannot change a rebuilt menu')
        local nextPanel=builder(hammers,3,true,{},metrics)
        local row=nextPanel.content[1].content[1].content[2].content[3]
        row.events.mouseMove({position=vector2(100,100)})
        oldRow.events.focusLoss()
        assert(env.hoveredHammer=='hammer3' and tooltip,'Old focus loss cannot clear the new hover target')
        row.events.focusLoss();assert(not env.hoveredHammer and not tooltip)
        for _,gate in ipairs({'pending','closed','foreign','service','not-owned'})do
            env[case.pending]=gate=='pending' and {} or nil
            env.element={};if gate=='closed' then env.element=nil end
            env.serviceMode=gate=='service';env.ownsInterfaceMode=gate~='not-owned'
            currentMode=gate=='foreign' and 'Console' or 'Interface'
            row.events.mouseClick();row.events.mouseMove({position=vector2(100,100)})
            assert(env.rebuilds==1 and env.selectedHammerId=='hammer1' and not tooltip,
                'Hammer callbacks ignored '..gate..' guard')
        end
        env.element={};env[case.pending]=nil;env.serviceMode=false;env.ownsInterfaceMode=true;currentMode='Interface'
        hammers={};row.events.mouseClick()
        assert(env.rebuilds==1,'A removed hammer must not become selected')
        local empty=builder(hammers,3,true,{},metrics)
        assert(empty.props.size.y==panel.props.size.y and empty.content[1].content[1].content[2].content[1].props.text=='SmithingToolNone')

        -- A wheel over tools must not move the independent recipe/item list.
        env.hoveredHammer='panel'
        env.M={};env.craftingUi={isOpen=function()return false end}
        env.availableRecipes=function()error('Hammer hover scrolled recipes')end
        env.inventoryItems=function()error('Hammer hover scrolled temperable items')end
        local wheelSource=case.prefix=='smithing'
            and assert(case.source:match('(function M.onMouseWheel.-)\nfunction M.update'))
            or assert(case.source:match('(local function onMouseWheel.-)\nlocal function onKeyPress'))
        local wheel=loadClosure(wheelSource..'\nreturn '..(case.prefix=='smithing' and 'M.onMouseWheel' or 'onMouseWheel'),env)
        wheel(-1,0)
    end
    picker.showTooltip,picker.hideTooltip,picker.itemTooltipSpec=oldTooltip,oldHide,oldSpec
end
report('PASS: companion hammer lists expose all five tools, preserve fixed bounds, selection and weak-tool inspection, reject stale/pending/foreign/removed choices and isolate tool hover from recipe scrolling')

-- Actual geometry and menu builders, including the compact 800x600 logical
-- viewport. Rendering pixels and font metrics remain native acceptance work.
do
    local oldSpec,oldTooltip,oldHide,oldItemSpec=picker.recordTooltipSpec,picker.showTooltip,picker.hideTooltip,picker.itemTooltipSpec
    local tooltip
    picker.recordTooltipSpec=function(id,opts)
        assert(opts and opts.weaponSummary,'Crafting recipe/result/material omitted the shared weapon summary')
        return {title=opts.title or id,subtitle='Type: Sword',icon='item.dds',recordId=id,rows={{label='Damage',value='10'}}}
    end
    picker.itemTooltipSpec=function(item,opts)
        if item.id:match('^item%d') then
            assert(opts and opts.weaponSummary and opts.title,'Tempering source hover omitted compact stats or its tempered name')
            return {title=opts.title,subtitle='Type: Sword',rows={{label='Damage',value='10'}}}
        end
        return {title=item.id,rows={{label='Condition',value='3/10'}}}
    end
    picker.showTooltip=function(key,position,spec)tooltip=spec end
    picker.hideTooltip=function()tooltip=nil end
    local function find(node,name)
        if node.name==name then return node end
        for _,child in ipairs(node.content or {}) do local found=find(child,name);if found then return found end end
    end
    local allRecipes={}
    for i=1,9 do
        local ingredients={}
        for n=1,4 do ingredients[n]={recordId='material'..n,count=1} end
        allRecipes[i]={key='recipe'..i,material=i<5 and 'iron' or 'steel',resultId='result'..i,
            resultCount=2,skillRequirement=10,ingredients=ingredients,profession='smithing'}
    end
    local hammers={}
    for i=1,5 do hammers[i]={recordId='hammer'..i,record={name='Hammer '..i,icon='hammer.dds'},
        item={id='hammeritem'..i},condition=3,maxCondition=10} end
    for _,case in ipairs({{source=craftingSource,prefix='smithing',builder='buildLayout'},
            {source=temperSource,prefix='temper',builder='buildTemperLayout'}}) do
        local logical=vector2(800,600)
        ui.layers={[1]={size=logical},indexOf=function()return 1 end}
        ui.screenSize=function()return vector2(logical.x*2,logical.y*2)end -- Retina backing dimensions
        local env={I=interfaces,ui=ui,util={vector2=vector2},async=mocks['openmw.async'],
            itemPicker=picker,element={},ownsInterfaceMode=true,toolUiGeneration=1,profession='smithing',
            serviceMode=false,currentView='temper',materialIndex=1,scrollOffset=0,selectedKey='recipe1',
            selectedHammerId='hammer1',UI_LAYER='Windows',M={close=function()end},cfg={tiers={{skill=10}}},
            L=function(key)return key end,l10n=function(key)return key end,lower=string.lower,
            availableRecipes=function()return allRecipes end,materialsFor=function()return {'iron','steel'}end,
            recipeStatus=function()return true,true,true,true,'Ready',hammers[1],{}end,
            recipeName=function(recipe)return recipe.resultId end,recordInfo=function(id)return {icon='item.dds',name=id}end,
            materialName=function(value)return type(value)=='table' and value.recordId or value end,
            ingredientName=function(req)return req.recordId end,inventoryCount=function()return 5 end,
            hammerState=function()return hammers,hammers[1],true,{}end,requiredHammerName=function()return 'Hammer'end,
            smithingTools={inventoryHammers=function()return hammers end,qualifies=function()return true end},
            requestCraft=function()error('hover/selection crafted an item')end,
            recipeServiceValues=function()return 10,2 end,playerGold=function()return 50 end,
            hammerStateForTarget=function()return hammers,hammers[1],true,{}end,
            temperServiceValues=function()return 10,2 end,
            futureTemperPreview=function()return {name='Tempered sword',icon='sword.dds',tooltip={rows={{label='Damage',value='25'}}}}end,
            temperKey=function(item)return item.id end,destroyUi=function()end,improve=function()error('hover improved an item')end}
        env.rebuild=function()env.toolUiGeneration=env.toolUiGeneration+1;picker.hideTooltip()end
        env.windows=require('scripts.Requiem.crafting_window_pair').new(case.prefix,function()return env.element end,function()return true end)
        env.selectFirst=function(filtered,first)return filtered[first]end
        local itemRows={}
        for i=1,9 do itemRows[i]={item={id='item'..i,count=1},rec={icon='sword.dds'},name='Sword '..i,
            ui={rule={},target=1,status='Ready',canApply=true,requirements={{recordId='iron',count=1},{recordId='bone',count=1}}}}end
        env.inventoryItems=function()return itemRows end
        local helpers=case.source:match('(local function text.-)\nlocal function lower')
            or case.source:match('(local function text.-)\nlocal rebuild')
        local hammer=assert(case.source:match('(local function hammerList.-)\nlocal function '..case.builder))
        local body=case.source:match('(local function '..case.builder..'.-)\nrebuild=')
            or case.source:match('(local function '..case.builder..'.-)\nlocal openCraftingProfession')
        local build=loadClosure(helpers..'\n'..hammer..'\n'..assert(body)..'\nreturn '..case.builder,env)
        for _,size in ipairs({{640,480},{800,600},{864,540},{960,540},{1024,768},{1600,900}}) do
            logical.x,logical.y=size[1],size[2]
            for _,service in ipairs({false,true}) do
                env.serviceMode=service;currentMode='Interface'
                local layout=build()
                assert(layout.props.size==logical,'Menu used backing pixels instead of its logical layer')
                assert(#layout.content==(service and 1 or 2),'Services must not gain a hammer pane')
                local main=find(layout,case.prefix..'MainWindow')
                for _,window in ipairs(layout.content)do
                    local pos=origin(window,logical)
                    assert(pos.x>=-.001 and pos.y>=-.001
                        and pos.x+window.props.size.x<=logical.x+.001
                        and pos.y+window.props.size.y<=logical.y+.001,'Window exceeded logical bounds')
                    local flex=window.content[1].content[1]
                    local consumed=0
                    for _,child in ipairs(flex.content)do consumed=consumed+child.props.size.y end
                    consumed=consumed+(#flex.content-1)*flex.props.gap
                    assert(consumed<=flex.props.size.y+.001,'Fixed window content overflowed its available height: '..case.prefix..' '..logical.x..'x'..logical.y..' '..consumed..'/'..flex.props.size.y)
                end
                if not service then
                    local tool=find(layout,case.prefix..'HammerList')
                    assert(origin(main,logical).x+main.props.size.x+11.999<=origin(tool,logical).x,'Main window overlaps tools')
                    assert(#find(tool,case.prefix..'HammerRows').content==5)
                end
                local preview=find(layout,case.prefix=='smithing' and 'smithingResultPreview' or 'temperResultPreview')
                assert(preview and not preview.events,'Result preview must remain visible without hover interaction')
                assert(find(preview,'detail').props.text:find('Damage:',1,true),
                    'Result preview lost its authoritative inline statistics')
                if logical.y>=900 then
                    assert(preview.props.size.y>=160 and not find(preview,'detailScrollbar'),
                        'Regular smithing/tempering must show ordinary result facts without scrolling')
                end
                local list=find(layout,case.prefix=='smithing' and 'smithingRecipeList' or 'temperItemList')
                local function firstHover(node)
                    if node.events and node.events.mouseMove then return node end
                    for _,child in ipairs(node.content or {})do local found=firstHover(child);if found then return found end end
                end
                local sourceRow=assert(firstHover(list))
                env.hoveredHammer='panel';tooltip=nil
                sourceRow.events.mouseMove({position=vector2(100,100)})
                assert(not env.hoveredHammer and tooltip and tooltip.subtitle=='Type: Sword',
                    'Source weapon hover did not show compact description/release tool focus')
                env.toolUiGeneration=env.toolUiGeneration+1;picker.hideTooltip()
                sourceRow.events.mouseMove({position=vector2(100,100)})
                assert(not tooltip,'Replaced source row recreated a stale tooltip')
            end
        end
        if case.prefix=='smithing' then
            env.serviceMode=false;env.profession='smelting'
            assert(#build().content==1,'Resource processing gained a hammer pane')
            env.profession='smithing'
            local layout=build()
            local tabs=find(layout,'smithingMaterialTabs')
            assert(tabs and #tabs.content==2,'Materials did not use neighboring-title tabs')
            local nextTab=find(tabs,'smithingMaterialTabs.steel')
            nextTab.events.mouseClick();assert(env.materialIndex==2 and env.scrollOffset==0,'Material tab did not switch recipes')
            nextTab.events.mouseClick();assert(env.materialIndex==2,'A stale material tab changed selection')
        end
        env.serviceMode=false;env.element.update=function()end
        env.rebuild=function()env.element.layout=build()end
        env.rebuild()
        local function main()return env.element.layout.content[1]end
        local function tools()return env.element.layout.content[2]end
        local function title(panel)return panel.content[1].content[1].content[1]end
        local function gesture(widget,dx,dy)
            widget.events.mousePress({button=1,position=vector2(100,100)})
            widget.events.mouseRelease({button=1,position=vector2(100+dx,100+dy)})
        end
        local function near(actual,expected)assert(math.abs(actual-expected)<.01,actual..' / '..expected)end
        local initial=origin(tools(),logical)
        gesture(title(main()),-100,-30)
        near(origin(tools(),logical).x,initial.x-100)
        gesture(title(tools()),-20,12)
        near(origin(tools(),logical).x,initial.x-120)
        gesture(title(main()),50,20)
        near(origin(tools(),logical).x,initial.x-120)
        local count,oldSize=env.VISIBLE_ROWS,main().props.size
        gesture(find(main(),'resizeGrip'),55,61)
        near(main().props.size.x,oldSize.x+55)
        local reserved=ui.actionHints and ui.actionHints.layout.props.size.y+20 or 0
        near(main().props.size.y,math.min(oldSize.y+61,logical.y-reserved-32,
            logical.y-reserved-origin(main(),logical).y))
        assert(env.VISIBLE_ROWS>=count and env.VISIBLE_ROWS<=count+1 and #main().content==2 and #tools().content==2,
            'Resizing above the reserved hint strip must retain the visible recipes and both panes')
        local toolSize=tools().props.size
        gesture(find(tools(),'resizeGrip'),-30,-70)
        near(tools().props.size.x,toolSize.x-30);near(tools().props.size.y,toolSize.y-70)
    end
    picker.recordTooltipSpec,picker.showTooltip,picker.hideTooltip,picker.itemTooltipSpec=oldSpec,oldTooltip,oldHide,oldItemSpec
end
report('PASS: actual crafting/tempering builders fit 800x600,960x540,1024x768,1600x900 and logical Retina; separate tool panes, tool-free services/processing, material tabs, visible result statistics and fixed content bounds')

-- Pause does not run simulation timers, but foreign native modes must still
-- clear our hover windows without closing Console or another owner's menu.
do
    local oldHide=picker.hideTooltip
    local hidden,removed,disposed=0,{},0
    picker.hideTooltip=function()hidden=hidden+1 end
    interfaces.UI.removeMode=function(mode)removed[#removed+1]=mode end
    currentMode='Console'
    for _,case in ipairs({{source=craftingSource,craft=true},{source=temperSource}})do
        local env={M={},element={destroy=function()disposed=disposed+1 end},ownsInterfaceMode=true,
            toolUiGeneration=1,hoveredHammer='hammer1',itemPicker=picker,I=interfaces,
            windows={finish=function()end,onFrame=function()end},hubWindow={finish=function()end},
            hubHints={onFrame=function()end,destroy=function()end},currentView='temper',portablePressedLastFrame=false,
            gameplayInput={booleanAction=function()return false end},common={smithingActionKey='unused'},
            portableModeEnabled=function()return false end,craftingUi={onFrame=function()end},
            logicalViewport=function()error('Closed foreign-mode window tried to resize')end}
        local close=case.craft and assert(case.source:match('(local function destroyElement.-)\nlocal function selectFirst'))
            or assert(case.source:match('(local function destroyUi.-)\nlocal function text'))
        local frame=case.craft and assert(case.source:match('(function M.onFrame.-)\nfunction M.onCraftResult'))
            or assert(case.source:match('(local function onFrame.-)\nlocal function onMouseWheel'))
        local run=loadClosure(close..'\n'..frame..'\nreturn '..(case.craft and 'M.onFrame' or 'onFrame'),env)
        run()
        assert(not env.element and not env.hoveredHammer and not env.ownsInterfaceMode)
        assert(removed[#removed]=='Interface' and currentMode=='Console','Cleanup removed a foreign native mode')
    end
    assert(hidden==2 and disposed==2)
    picker.hideTooltip=oldHide
end
report('PASS: actual paused frame cleanup hides tool popups, disposes both owned windows and removes only Interface')
