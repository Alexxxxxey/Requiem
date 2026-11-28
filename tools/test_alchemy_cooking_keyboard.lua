-- Actual PLAYER consumers and shared picker; only OpenMW services/data are mocked.
local report=print
local balance=require('scripts.Requiem.balance_config')
local state={mode=nil,created={},events={},counts={},records={},labels={}}
local function vector2(x,y) return {x=x,y=y} end
local ui={TYPE={Image='Image',Text='Text',Container='Container',Flex='Flex',Widget='Widget'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},
    content=function(v)return setmetatable(v,{__index={add=table.insert}}) end,texture=function(value)return value end,
    screenSize=function()return state.screen or vector2(1920,1080)end,showMessage=function()end}
ui.layers=setmetatable({indexOf=function(name)assert(name=='Windows');return 1 end},
    {__index=function()return {size=state.layer or state.screen or vector2(1920,1080)}end})
function ui.create(layout)
    if state.failToolWindow and layout.name=='alchemyToolWindow' then error('modeled tool create failure') end
    local element={layout=layout,updates=0}
    function element:update()self.updates=self.updates+1 end
    function element:destroy()
        self.destroyed=true
        if state.tools==self then state.tools=nil end
        if state.tooltip==self then state.tooltip=nil end
    end
    state.created[#state.created+1]=element
    if layout.name=='alchemyToolWindow' then state.tools=element
    elseif layout.name=='sharedItemTooltip' then state.tooltip=element
    elseif layout.name~='RequiemLoadoutHints'then state.root=element end
    return element
end
local inventory={}
function inventory:countOf(id)return state.counts[id] or 0 end
function inventory:findAll()return {}end
local function record(value)return state.records[type(value)=='table' and value.recordId or value]end
local UI={getMode=function()return state.mode end,
    setMode=function(mode,opts)
        -- Registered inventory visibility changes on a mode transition, not
        -- merely because a same-mode call supplies a different window mask.
        if mode~=state.mode then
            state.inventoryVisible=mode=='Interface' and not (opts and opts.windows)
        end
        state.mode=mode
    end,
    addMode=function(mode,opts)state.mode=mode;state.inventoryVisible=not (opts and opts.windows) end,
    removeMode=function()state.mode=nil end}
local interfaces={UI=UI,MWUI={templates={textNormal={},textHeader={},box={}}},
    RequiemPerks={getAlchemyStatus=function()return {canBrew=true,tierCapKey='exclusive'}end}}
local input={KEY={W=17,S=31,UpArrow=200,DownArrow=208,Enter=28,NP_Enter=156,Escape=1},
    getBooleanActionValue=function()return false end}
local modules={
    ['openmw.storage']={playerSection=function()
        local values={}
        return {getCopy=function(_,key)return values[key] end,set=function(_,key,value)values[key]=value end}
    end},
    ['openmw.async']={callback=function(_,fn)return fn end},
    ['openmw.core']={getGMST=function()return nil end,l10n=function()return function(key,args)
        if key=='AlchemyUiSelectedCount' then return key..':'..tostring(args.count)end
        if key=='SmithingCraftIngredientCount' then return key..':'..args.have..'/'..args.need end
        if key=='AlchemyUiToolCap' then assert(args and args.quality,'Tool quality labels need interpolation');return key..':'..args.quality end
        return state.labels[key] or key
    end end,sendGlobalEvent=function(name,data)state.events[#state.events+1]={name=name,data=data}end,
        magic={effects={records={}},EFFECT_TYPE={StuntedMagicka='stuntedmagicka'}}},
    ['openmw.input']=input,
    ['openmw.interfaces']=interfaces,['openmw.ui']=ui,['openmw.self']={},
    ['openmw.types']={Actor={inventory=function()return inventory end,
        activeEffects=function()return {getEffect=function()return {magnitude=0}end}end},
        NPC={stats={skills={alchemy=function()return {modified=100}end}},objectIsInstance=function()return true end,
            record=function()return {race='breton'}end},
        Ingredient={record=record},Apparatus={records={},record=record},Potion={records={}},
        Item={},Weapon={},Armor={}},
    ['openmw.util']={vector2=vector2,color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}},
    ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
    ['scripts.Requiem.equipment_stats']={},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end,flatPanelAlpha=function()return .68 end},
    ['scripts.Requiem.racial_traits']={normalizeRace=function(value)return value end},
    ['scripts.Requiem.food_effects_data']={get=function()end},
}
for name,value in pairs(modules)do package.loaded[name]=value end
dofile('tools/fixtures/action_hints_ui.lua')
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
package.loaded['scripts.Requiem.item_picker_ui']=picker
local itemRow=picker.itemRow
picker.itemRow=function(opts)
    local layout=itemRow(opts);layout.testRow=opts;return layout
end
local function walk(node,fn)
    if fn(node) then return node end
    for _,child in ipairs(node.content or {})do local found=walk(child,fn);if found then return found end end
end
local function text(element,value)
    return walk(element.layout,function(node)return node.props and node.props.text==value end)
        or element==state.root and ui.findActionHint(value)
end
local function named(element,name)
    return assert(walk(element.layout,function(node)return node.name==name end))
end
local function effectTab(element,id)
    return named(element,'alchemyEffect.'..id)
end
local function origin(layout,screen)
    local p=layout.props
    return vector2(p.position.x+p.relativePosition.x*screen.x-p.anchor.x*p.size.x,
        p.position.y+p.relativePosition.y*screen.y-p.anchor.y*p.size.y)
end
local function fixedFlexBounds(element)
    walk(element.layout,function(node)
        local props=node.props or {}
        if node.type==ui.TYPE.Flex and props.autoSize==false and props.size then
            local axis,cross=props.horizontal and 'x' or 'y',props.horizontal and 'y' or 'x'
            local extent=0
            for _,child in ipairs(node.content or {})do
                local size=assert(child.props and child.props.size,'Fixed list child must have an explicit size')
                extent=extent+size[axis]
                assert(size[cross]<=props.size[cross]+.001,'Fixed list child exceeds its cross-axis bounds')
            end
            extent=extent+math.max(0,#(node.content or {})-1)*(props.gap or 0)
            assert(extent<=props.size[axis]+.001,'Fixed contents exceed the declared menu/list height: '..tostring(node.name)..' '..axis..' '..tostring(extent)..'/'..tostring(props.size[axis]))
        end
    end)
end
local function rows(element,prefix)
    local result={}
    walk(element.layout,function(node)
        if node.testRow and not (node.name or ''):find('alchemySelectedIngredient.',1,true)
            and node.testRow.title:sub(1,#prefix)==prefix then result[#result+1]=node.testRow end
    end)
    return result
end
local function chosen(element,prefix,field)
    local count,name=0,nil
    for _,row in ipairs(rows(element,prefix))do if row[field or 'selected'] then count=count+1;name=row.title end end
    assert(count<=1,'multiple keyboard/single-choice selections')
    return name
end
local function clickIngredient(element,name)
    for _,row in ipairs(rows(element,'Ingredient '))do if row.title==name then row.onClick();return end end
    error('ingredient not visible '..name)
end
local function key(script,symbol)
    local aliases={Up='UpArrow',Down='DownArrow',Return='Enter'}
    return script.engineHandlers.onKeyPress({symbol=(symbol=='W' or symbol=='S') and symbol:lower() or '',code=input.KEY[aliases[symbol] or symbol]})
end
local ingredients={}
for i=1,8 do
    local id='ingredient_'..i
    state.records[id]={id=id,name='Ingredient '..i,icon='ingredient.dds'}
    state.counts[id]=5
    ingredients[id]={source='Fixture',effects={}}
end
state.records.fixture_mortar_01={id='fixture_mortar_01',name='Mortar',quality=1,icon='mortar.dds'}
state.counts.fixture_mortar_01=1
modules['openmw.types'].Apparatus.records.fixture_mortar_01=state.records.fixture_mortar_01
for _,kind in ipairs({'mortar','retort','alembic','calcinator'})do
    for grade=2,5 do
        local id='fixture_'..kind..'_'..grade
        state.records[id]={id=id,name=kind..' '..grade,quality=grade/2,icon=kind..'.dds'}
        state.counts[id]=1;modules['openmw.types'].Apparatus.records[id]=state.records[id]
    end
end
package.loaded['scripts.Requiem.alchemy_mvp_data']={ingredients=ingredients,get=function(id)return ingredients[id]end}
balance.alchemyMvp.enabled=true
state.labels.AlchemyUiSubtitleSimple='Intro\n________\nMore __ text\nid__kept'
local alchemy=dofile('scripts/Requiem/alchemy_mvp_player.lua')
assert(key(alchemy,'S')==false,'closed alchemy consumes keys')
-- Stock setMode does not publish getMode until the next engine event.
-- With the old opener onFrame destroyed both windows during this interval.
local function enterLaboratory(args)
    alchemy.interface.open(args)
    assert(state.root.layout.name=='alchemyModeChoice' and not state.tools)
    assert(key(alchemy,'Return') and state.root.layout.name=='alchemyLaboratory')
end
-- Both entry points must leave a locked player's existing UI and mode intact.
local status=interfaces.RequiemPerks.getAlchemyStatus
interfaces.RequiemPerks.getAlchemyStatus=function()return {canBrew=false}end
state.mode='Interface';state.inventoryVisible=true
alchemy.eventHandlers.RequiemAlchemyMvpOpen({source='inventory-apparatus'})
assert(not state.root and state.mode=='Interface' and state.inventoryVisible)
state.mode=nil
alchemy.interface.open({source='world-context'})
assert(not state.root and not state.mode and not alchemy.interface.canOpen())
interfaces.RequiemPerks.getAlchemyStatus=status
local oldSetMode=UI.setMode
UI.setMode=function()end
alchemy.eventHandlers.RequiemAlchemyMvpOpen({})
alchemy.engineHandlers.onFrame()
assert(state.root and state.root.layout.name=='alchemyModeChoice' and not state.tools and state.mode=='Interface',
    tostring(state.root and state.root.layout.name)..' / '..tostring(state.mode))
assert(key(alchemy,'Escape') and state.mode==nil and not state.tools)
alchemy.engineHandlers.onInactive()
UI.setMode=oldSetMode
state.mode='Interface';state.inventoryVisible=true
alchemy.eventHandlers.RequiemAlchemyMvpOpen({source='inventory-apparatus',apparatusId='fixture_mortar_01'})
assert(state.mode=='Interface' and not state.inventoryVisible,'alchemy left inventory visible')
local choices=named(state.root,'contextChoiceList').content[1].content
assert(text(state.root,'AlchemyMixIngredients') and text(state.root,'AlchemyMixPotions') and not state.tools)
choices[1].events.mouseClick()
choices[2].events.mouseClick()
assert(state.tools and state.root.layout.name=='alchemyLaboratory' and not text(state.root,'AlchemyMixToBottles'))
local element=state.root
assert(#rows(element,'Ingredient ')==5 and text(element,'AlchemyUiSelectedCount:0'))
assert(element.layout.props.size.x==706 and element.layout.props.size.y<=ui.screenSize().y-32,
    'Expanded laboratory shell must fit the viewport')
fixedFlexBounds(element)
assert(named(element,'detailViewport').props.size.y>=200,'The regular laboratory needs room for the whole result')
assert(text(element,'Intro\nMore  text\nid__kept') and state.labels.AlchemyUiSubtitleSimple:find('________',1,true),
    'Display cleanup removes underscore dividers without modifying source strings or identifiers')
assert(not text(element,'AlchemyPotionTab') and not text(element,'AlchemyPoisonTab'),
    'Brewing must no longer ask for a potion/poison mode')
assert(not walk(element.layout,function(node)return (node.name or ''):find('alchemyApparatusSummary',1,true)end),
    'Tool choices live only in the right companion window')
assert(state.tools and state.root==element and state.mode=='Interface',
    'The tool window is visible immediately beside the laboratory')
local firstTools=state.tools
assert(firstTools.layout.name=='alchemyToolWindow' and firstTools.layout.props.size.x==360)
assert(not firstTools.layout.events and not walk(firstTools.layout,function(node)return node.name=='alchemyToolBack' end),
    'The companion is a bounded window without a modal shield or Back control')
fixedFlexBounds(firstTools)
local firstMortar=named(firstTools,'alchemyToolChoice.fixture_mortar_01')
local weakerMortar=named(firstTools,'alchemyToolChoice.fixture_mortar_2')
assert(weakerMortar.testRow.icon=='mortar.dds' and weakerMortar.testRow.detail:find('AlchemyUiToolCap:',1,true)==1
    and weakerMortar.testRow.title=='mortar 2' and weakerMortar.testRow.height==72
    and weakerMortar.testRow.wrapTitle and weakerMortar.testRow.wrapDetail,
    'Rich rows retain normal icons, canonical names and wrapped quality descriptions')
weakerMortar.events.mouseClick({button=1})
assert(firstTools==state.tools and named(state.tools,'alchemyToolChoice.fixture_mortar_2').testRow.selected,
    'A click applies the selection immediately and refreshes both windows')
firstMortar.events.mouseClick({button=1})
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_2').testRow.selected,
    'A stale tool row cannot change selection after rebuilding')
key(alchemy,'Down')
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_3').testRow.keyboardFocused
    and named(state.tools,'alchemyToolChoice.fixture_mortar_2').testRow.selected
    and text(element,'AlchemyUiSelectedCount:0'),'Tool cursor movement must not select ingredients or a new tool')
key(alchemy,'Return')
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_3').testRow.selected and #state.events==0)
named(state.tools,'alchemyToolChoice.fixture_mortar_2').events.mouseClick({button=1})
for _,kind in ipairs({'retort','alembic','calcinator','mortar'})do
    named(state.tools,'alchemyToolType.'..kind).events.mouseClick({button=1})
    assert(named(state.tools,'alchemyToolType.'..kind).template,
        'Each apparatus type is reachable through the shared neighboring-title tabs')
end
local hoverRow=named(state.tools,'alchemyToolChoice.fixture_mortar_2')
hoverRow.events.mouseMove({position=vector2(1700,300)})
assert(state.tooltip)
hoverRow.events.focusLoss()
assert(not state.tooltip,'Leaving the tool list hides its tooltip and restores ingredient navigation')
key(alchemy,'Return')
assert(text(element,'AlchemyUiSelectedCount:0') and #state.events==0,'Enter without an ingredient cursor selects/brews')
key(alchemy,'S')
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 1')
for _=1,5 do key(alchemy,'Down')end
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 6')
assert(rows(element,'Ingredient ')[1].title=='Ingredient 2','alchemy cursor did not scroll into view')
assert(text(element,'AlchemyUiSelectedCount:0') and #state.events==0,'cursor movement altered mixture/brewed')
clickIngredient(element,'Ingredient 5')
key(alchemy,'W')
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 4' and text(element,'AlchemyUiSelectedCount:1'),
    'cursor movement removed or added an ingredient')
for _=1,20 do key(alchemy,'Up')end
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 1' and rows(element,'Ingredient ')[1].title=='Ingredient 1')
for _=1,20 do key(alchemy,'S')end
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 8' and rows(element,'Ingredient ')[1].title=='Ingredient 4')
assert(text(element,'AlchemyUiSelectedCount:1') and #state.events==0,'cursor must not toggle selected ingredients')
key(alchemy,'Return');assert(text(element,'AlchemyUiSelectedCount:2') and #state.events==0)
key(alchemy,'Return');assert(text(element,'AlchemyUiSelectedCount:1') and #state.events==0,
    'Enter toggles the cursor through the normal ingredient-selection path')
picker.registerKeyboardMenu('fixture-overlay',function()return true end)
assert(key(alchemy,'W')==false and key(alchemy,'Return')==false,'covered alchemy consumed selection input')
alchemy.interface.open({apparatusId='fixture_mortar_2'})
assert(key(alchemy,'W')==false,'rebuilding covered alchemy stole keyboard focus')
picker.unregisterKeyboardMenu('fixture-overlay')
state.mode='Console';assert(key(alchemy,'Up')==false)
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 8')
state.mode='Interface';assert(alchemy.engineHandlers.onKeyPress({symbol=999,code=999})==false)
-- Main controls stay usable while tools are visible; only pending and ownership
-- gates freeze the two panels. Tool choice is passed through the existing craft.
clickIngredient(element,'Ingredient 6')
assert(text(element,'AlchemyUiSelectedCount:2') and state.tools)
local staleTool=named(state.tools,'alchemyToolChoice.fixture_mortar_01')
local staleTab=named(state.tools,'alchemyToolType.retort')
state.mode='Console';staleTool.events.mouseClick({button=1});state.mode='Interface'
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_2').testRow.selected,
    'A covered window must not change apparatus')
local oldBrew=text(element,'AlchemyMvpBrew').events.mouseClick
assert(key(alchemy,'E'),'the displayed brew shortcut must run the existing transaction')
assert(oldBrew()==false,'the retired pre-pending hint remains inert')
assert(#state.events==1 and state.events[1].name=='RequiemAlchemyMvpCraft')
assert(state.events[1].data.craftKind==nil and state.events[1].data.apparatusId=='fixture_mortar_2',
    'The authoritative brew classifies the result and uses the selected tool')
local pendingSelected=named(element,'alchemySelectedIngredient.ingredient_5')
pendingSelected.events.mouseClick({button=1})
assert(text(element,'AlchemyUiSelectedCount:2'),'Pending selected-ingredient click changed the committed mixture')
local pendingTool=named(state.tools,'alchemyToolChoice.fixture_mortar_01')
pendingTool.events.mouseClick({button=1});staleTool.events.mouseClick({button=1});staleTab.events.mouseClick({button=1})
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_2').testRow.selected)
assert(key(alchemy,'Up')==false and chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 6')
alchemy.eventHandlers.RequiemAlchemyMvpCraftResult({token=state.events[1].data.token,ok=false})
key(alchemy,'Up');assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 5')
alchemy.engineHandlers.onInactive()
assert(key(alchemy,'S')==false and not state.tools)
local createCount=#state.created
staleTool.events.mouseClick({button=1})
assert(#state.created==createCount,'A stale tool callback must not reopen closed alchemy')
enterLaboratory({});element=state.root
assert(chosen(element,'Ingredient ','keyboardFocused')==nil and text(element,'AlchemyUiSelectedCount:0'))
key(alchemy,'Up')
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 8','Up without a cursor selects the last item')
for i=8,5,-1 do key(alchemy,'Return');if i>5 then key(alchemy,'Up')end end
assert(text(element,'AlchemyUiSelectedCount:4'))
local selectedPanel=named(element,'alchemySelectedIngredients')
local main=element.layout.content[1].content[1]
assert(main.content[2]==named(element,'alchemyIngredientChoices') and main.content[3]==selectedPanel
    and main.content[4]==named(element,'alchemyResult'),'Selected ingredients must sit between choices and result')
local selectedCount=0
walk(selectedPanel,function(node)
    if node.testRow then
        selectedCount=selectedCount+1
        assert(tostring(type(node.testRow.icon)=='table' and node.testRow.icon.path or node.testRow.icon):find('ingredient.dds',1,true) and node.testRow.iconSize==32 and node.testRow.height==44
            and node.testRow.detail=='SmithingCraftIngredientCount:5/1','Selection card lost ingredient icon/name/count: '..tostring(node.testRow.icon)..' '..tostring(node.testRow.detail))
    end
end)
assert(selectedCount==4 and selectedPanel.props.size.y==122,'All four chosen ingredients need stable 2-by-2 slots')
fixedFlexBounds(element)
local remove=named(element,'alchemySelectedIngredient.ingredient_5')
remove.events.mouseClick({button=1})
assert(text(element,'AlchemyUiSelectedCount:3'),'Selected ingredient click should remove its choice')
remove.events.mouseClick({button=1})
assert(text(element,'AlchemyUiSelectedCount:3'),'Stale selected card toggled a newer mixture')
key(alchemy,'Return');assert(text(element,'AlchemyUiSelectedCount:4'))
key(alchemy,'Up');key(alchemy,'Return')
assert(text(element,'AlchemyUiSelectedCount:4') and #state.events==1,'keyboard bypassed the four-ingredient limit')
text(element,'AlchemyUiClear').events.mouseClick()
assert(text(element,'AlchemyUiSelectedCount:0') and text(element,'AlchemyUiMultiSelectHint'),
    'Clear must reset the selected panel without resizing its fixed area')
alchemy.engineHandlers.onInactive()
ingredients.ingredient_1.effects={{key='restoreHealth',slot=1,potency=1}}
alchemy.engineHandlers.onLoad({schema=1,knowledge={ingredient_1={[1]=true}}})
enterLaboratory({});element=state.root
clickIngredient(element,'Ingredient 2')
local staleFilter=effectTab(element,'restoreHealth')
state.mode='Console';staleFilter.events.mouseClick({button=1});state.mode='Interface'
assert(#rows(element,'Ingredient ')==5,'Foreign mode must suppress effect-tab changes')
assert(staleFilter.events.mouseClick({button=1})==false)
assert(#rows(element,'Ingredient ')==1 and rows(element,'Ingredient ')[1].title=='Ingredient 1' and state.tools,
    'Effect tabs continue to filter the real inventory beside the tool window')
local filteredChoice=named(element,'alchemySelectedIngredient.ingredient_2')
assert(filteredChoice.testRow.title=='Ingredient 2','Filtering hid a previously chosen ingredient')
filteredChoice.events.mouseClick({button=1})
assert(text(element,'AlchemyUiSelectedCount:0'),'A filtered-out choice cannot be removed from its selected panel')
key(alchemy,'Down');key(alchemy,'Return')
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 1' and text(element,'AlchemyUiSelectedCount:1'))
key(alchemy,'Down');assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 1')
assert(effectTab(element,'all').events.mouseClick({button=1})==false)
assert(#rows(element,'Ingredient ')==5 and chosen(element,'Ingredient ','keyboardFocused')==nil)
staleFilter.events.mouseClick({button=1})
assert(#rows(element,'Ingredient ')==5,'Stale effect callbacks cannot change a newer list')
alchemy.engineHandlers.onInactive()
for id in pairs(ingredients)do state.counts[id]=0 end
enterLaboratory({});element=state.root
key(alchemy,'Down');assert(#rows(element,'Ingredient ')==0 and #state.events==1)
alchemy.engineHandlers.onInactive()

-- Use the bottle picker as a player would, including two copies in one stack.
do
    local id='p_restore_health_b'
    local bottles=modules['openmw.types'].Potion.records
    bottles[id]={id=id,name='Test bottle',effects={{id='restorehealth',effect={id='restorehealth'},duration=20,magnitudeMin=3}},icon='bottle.dds'}
    bottles.p_restore_health_c={id='p_restore_health_c',name='Stronger bottle',effects={{id='restorehealth',effect={id='restorehealth'},duration=20,magnitudeMin=5}}}
    state.counts[id]=2
    function inventory:getAll() return {{recordId=id,count=2}} end
    alchemy.interface.open({});element=state.root
    key(alchemy,'Down');key(alchemy,'Return')
    assert(element.layout.name=='alchemyLaboratory' and text(element,'AlchemyMixPotions'))
    rows(element,'Test bottle')[1].onClick()
    rows(element,'Test bottle')[1].onClick()
    assert(text(element,'AlchemyUiSelectedCount:2'))
    local expected='icons/requiem/magic/potions/health/resource_health_restore.png'
    for _,node in ipairs({named(element,'alchemyIngredientChoices'),named(element,'alchemySelectedIngredients'),named(element,'alchemyResult')}) do
        local badge=assert(walk(node,function(child)return child.name=='potionEffect1' end))
        assert(badge.props.resource.path==expected and badge.props.propagateEvents)
    end
    named(element,'alchemySelectedIngredient.'..id..'2').testRow.onClick()
    assert(text(element,'AlchemyUiSelectedCount:1'))
    rows(element,'Test bottle')[1].onClick()
    assert(text(element,'AlchemyMixAction'),'upgrade is available with two eligible bottles')
    text(element,'AlchemyMixAction').events.mouseClick()
    local packet=state.events[#state.events].data
    assert(not packet.ingredients and packet.bottles[1]==id and packet.bottles[2]==id)
    table.remove(state.events)
    alchemy.engineHandlers.onInactive()
end

-- Bounds are measured in logical Windows coordinates, including Retina. Both
-- windows and their footers fit together without overlapping or scaling text.
for id in pairs(ingredients)do state.counts[id]=5 end
for _,size in ipairs({{640,480,640,480},{864,540,864,540},{800,600,800,600},{960,540,960,540},{1024,768,1024,768},{1600,900,1600,900},
    {800,600,1600,1200},{1024,768,2048,1536}})do
    state.layer=vector2(size[1],size[2]);state.screen=vector2(size[3],size[4])
    enterLaboratory({apparatusId='fixture_mortar_01'});element=state.root
    local tools=assert(state.tools)
    for _,window in ipairs({element,tools})do
        local pos,bounds=origin(window.layout,state.layer),window.layout.props.size
        local verticalMargin=state.layer.y<500 and 0 or 15.999
        assert(pos.x>=15.999 and pos.y>=verticalMargin and pos.x+bounds.x<=state.layer.x-15.999 and pos.y+bounds.y<=state.layer.y-verticalMargin,
            'Both companion windows must fit the logical viewport with margins')
        fixedFlexBounds(window)
    end
    assert(origin(element.layout,state.layer).x+element.layout.props.size.x+11.999<=origin(tools.layout,state.layer).x,
        'The right tool window must not overlap the laboratory')
    local main=element.layout.content[1].content[1]
    local total=(#main.content-1)*main.props.gap
    for _,child in ipairs(main.content)do total=total+child.props.size.y end
    assert(total<=main.props.size.y+.001 and main.content[#main.content]==named(element,'alchemyFooter'),
        'The residual footer remains inside the fixed shell after actions move to the screen')
    local expectedIngredients=state.layer.y<=540 and 1 or state.layer.y==600 and 2 or 5
    assert(#rows(element,'Ingredient ')>=1 and #rows(element,'Ingredient ')<=expectedIngredients,
        'Compact layouts reserve hint space while retaining at least one ingredient row')
    local tool=assert(walk(tools.layout,function(node)return node.testRow and (node.name or ''):match('^alchemyToolChoice%.')end))
    assert(tool.testRow.iconSize==44 and tool.testRow.height==72 and tool.testRow.wrapTitle,
        'Rich tool icons and text retain normal size at small and Retina viewports')
    tool.events.mouseClick({button=1})
    assert(named(state.tools,tool.name).testRow.selected)
    clickIngredient(element,'Ingredient 1')
    assert(text(element,'AlchemyUiSelectedCount:1') and state.tools,
        'Selecting an ingredient is available beside the apparatus list')
    for _=2,4 do key(alchemy,'Down');key(alchemy,'Return')end
    assert(text(element,'AlchemyUiSelectedCount:4'),'Small layouts must expose all four selected slots')
    fixedFlexBounds(element)
    key(alchemy,'Escape')
    assert(not state.tools and element.destroyed and state.mode==nil,'Escape closes both owned windows')
end
-- Use the shipped RU/EN apparatus captions, including both long one-word and
-- two-word names, in every active/neighbor position at the narrow/wide sizes.
local apparatusLabels={mortar='AlchemyUiMortar',retort='AlchemyUiRetort',alembic='AlchemyUiAlembic',calcinator='AlchemyUiCalcinator'}
for _,locale in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..locale..'.yaml','r'))
    local source=file:read('*a');file:close()
    for _,label in pairs(apparatusLabels)do
        state.labels[label]=assert(source:match('\n'..label..': "([^"\n]+)"'))
    end
    for _,width in ipairs({800,1600})do
        state.layer=vector2(width,900);state.screen=vector2(width,900)
        enterLaboratory({apparatusId='fixture_mortar_01'});element=state.root
        for _,kind in ipairs({'retort','alembic','calcinator','mortar'})do
            named(state.tools,'alchemyToolType.'..kind).events.mouseClick({button=1})
            local nav=named(state.tools,'alchemyToolType')
            for _,tab in ipairs(nav.content)do
                local id=tab.name:match('%.(.+)$')
                local caption=tab.content[1].props
                assert(caption.text==state.labels[apparatusLabels[id]],'Never abbreviate localized apparatus names')
                local active=id==kind
                assert(caption.textSize==(width==800 and (active and 15 or 12) or (active and 17 or 14)))
                assert(caption.size.x>=(width==800 and (active and 94 or 74) or (active and 105 or 84)),
                    'Apparatus titles retain enough width in active and neighboring slots')
                if active then assert(tab.props.position.x+tab.props.size.x/2==nav.props.size.x/2) end
            end
        end
        alchemy.engineHandlers.onInactive()
    end
end
for _,label in pairs(apparatusLabels)do state.labels[label]=nil end
state.layer=vector2(1600,900);state.screen=vector2(1600,900)
enterLaboratory({});element=state.root
local beforeResize=state.tools
state.layer=vector2(800,600);state.screen=vector2(1600,1200)
alchemy.engineHandlers.onFrame()
assert(element.layout.props.size.x==454 and element.layout.props.size.y<=539
    and beforeResize==state.tools and state.tools.layout.props.size.x==302,
    'Live resize reflows both windows against logical dimensions')
fixedFlexBounds(element);fixedFlexBounds(state.tools)
alchemy.engineHandlers.onInactive();state.layer=nil;state.screen=nil

-- Hover routes wheel/keys to the apparatus list. Returning to the main panel
-- routes back to ingredients; scrollbars participate in the same focus policy.
for grade=6,7 do
    local id='fixture_mortar_'..grade
    state.records[id]={id=id,name='mortar '..grade,quality=grade/2,icon='mortar.dds'}
    state.counts[id]=1;modules['openmw.types'].Apparatus.records[id]=state.records[id]
end
enterLaboratory({apparatusId='fixture_mortar_01'});element=state.root
local oldRow=named(state.tools,'alchemyToolChoice.fixture_mortar_01')
oldRow.events.mouseMove({position=vector2(1700,300)})
local tooltip=assert(state.tooltip)
alchemy.engineHandlers.onMouseWheel(-1,0)
assert(tooltip.destroyed and named(state.tools,'alchemyToolChoice.fixture_mortar_7')
    and rows(element,'Ingredient ')[1].title=='Ingredient 1','Tool wheel must never scroll ingredients')
oldRow.events.focusLoss()
key(alchemy,'Down')
assert(chosen(element,'Ingredient ','keyboardFocused')=='Ingredient 1',
    'A delayed leave from the replaced tool row releases its old input focus')
effectTab(element,'all').events.mouseMove({})
alchemy.engineHandlers.onMouseWheel(-1,0)
assert(rows(element,'Ingredient ')[1].title=='Ingredient 4'
    and named(state.tools,'alchemyToolChoice.fixture_mortar_7'),'Main hover routes wheel back to ingredients')
local toolArrow=text(state.tools,'^')
toolArrow.events.mouseMove({});alchemy.engineHandlers.onMouseWheel(1,0)
assert(named(state.tools,'alchemyToolChoice.fixture_mortar_01') and rows(element,'Ingredient ')[1].title=='Ingredient 4',
    'Hovering the tool scrollbar routes wheel to tools')
named(state.tools,'alchemyToolType.retort').events.mouseClick({button=1})
local nextRow=named(state.tools,'alchemyToolChoice.fixture_retort_2')
nextRow.events.mouseMove({position=vector2(1700,300)})
tooltip=assert(state.tooltip);oldRow.events.focusLoss()
assert(state.tooltip==tooltip and not tooltip.destroyed,'Old focus loss cannot hide a new tab tooltip')
picker.registerKeyboardMenu('fixture-overlay',function()return true end)
local covered=state.tools
assert(key(alchemy,'Down')==false);alchemy.engineHandlers.onMouseWheel(-1,0)
assert(state.tools==covered,'Another registered window suppresses companion keyboard and wheel input')
picker.unregisterKeyboardMenu('fixture-overlay')
state.mode='Console';alchemy.engineHandlers.onFrame()
assert(not state.tools and tooltip.destroyed and not element.destroyed and state.mode=='Console',
    'UI-frame cleanup runs under paused foreign modes without removing their mode')
nextRow.events.mouseClick({button=1})
assert(not state.tools and state.mode=='Console')
state.mode='Interface';alchemy.engineHandlers.onFrame()
assert(state.tools and named(state.tools,'alchemyToolType.retort').template,
    'Returning from a foreign mode restores the same tool type')
local staleCompanion=named(state.tools,'alchemyToolChoice.fixture_retort_2')
alchemy.engineHandlers.onInactive()
assert(not state.tools and element.destroyed)
staleCompanion.events.mouseClick({button=1});assert(not state.tools,'Inactive callbacks cannot reopen the laboratory')
state.failToolWindow=true
enterLaboratory({apparatusId='fixture_mortar_01'});element=state.root
assert(not state.tools and not element.destroyed and state.mode=='Interface',
    'A failed companion creation leaves the laboratory usable in the same mode')
state.failToolWindow=false
clickIngredient(element,'Ingredient 1')
assert(state.tools,'The next normal main update retries the companion')
local removed=named(state.tools,'alchemyToolChoice.fixture_mortar_2')
state.counts.fixture_mortar_2=0
removed.events.mouseClick({button=1})
assert(not walk(state.tools.layout,function(node)return node.name=='alchemyToolChoice.fixture_mortar_2' end),
    'An apparatus removed since rendering cannot be selected')
state.counts.fixture_mortar_2=1
alchemy.engineHandlers.onLoad({schema=1,knowledge={}})
assert(not state.tools and element.destroyed,'Current load discards both transient windows')

-- Move the real two-element laboratory pair, detach its companion, resize in
-- two drag events across a live redraw, and reopen with the same geometry.
do
    state.layer=vector2(1920,1080)
    enterLaboratory({})
    local lab,tools=state.root,state.tools
    local function gesture(widget,dx,dy)
        widget.events.mousePress({button=1,position=vector2(100,100)})
        widget.events.mouseRelease({button=1,position=vector2(100+dx,100+dy)})
    end
    local function near(actual,expected)assert(math.abs(actual-expected)<.01,actual..' / '..expected)end
    local initial=origin(tools.layout,state.layer)
    local originalMain=origin(lab.layout,state.layer)
    gesture(text(lab,'AlchemyUiTitle'),-140,-50)
    local mainShiftY=origin(lab.layout,state.layer).y-originalMain.y
    near(origin(tools.layout,state.layer).x,initial.x-140)
    near(origin(tools.layout,state.layer).y,initial.y+mainShiftY)
    gesture(text(tools,'AlchemyUiLaboratory'),-35,35)
    near(origin(tools.layout,state.layer).x,initial.x-175)
    near(origin(tools.layout,state.layer).y,initial.y+mainShiftY+35)
    gesture(text(lab,'AlchemyUiTitle'),75,20)
    near(origin(tools.layout,state.layer).x,initial.x-175)
    local grip=named(lab,'resizeGrip')
    local beforeResizeHeight=lab.layout.props.size.y
    local beforeResizeRows=#rows(lab,'Ingredient ')
    grip.events.mousePress({button=1,position=vector2(100,100)})
    grip.events.mouseMove({button=1,position=vector2(145,150)})
    named(lab,'resizeGrip').events.mouseRelease({button=1,position=vector2(180,200)})
    local resizedHeight=lab.layout.props.size.y
    assert(lab.layout.props.size.x==786 and resizedHeight>beforeResizeHeight and resizedHeight<=state.layer.y-32
        and #rows(lab,'Ingredient ')>=beforeResizeRows,'Expanded result still permits bounded resizing and list reflow')
    local oldHeight=tools.layout.props.size.y
    gesture(named(tools,'resizeGrip'),-16,-152)
    near(tools.layout.props.size.y,oldHeight-152)
    fixedFlexBounds(lab);fixedFlexBounds(tools)
    assert(#lab.layout.content==2 and #tools.layout.content==2,'Only one grip belongs to each live window')
    alchemy.engineHandlers.onInactive()
    enterLaboratory({})
    assert(state.root.layout.props.size.y==resizedHeight and state.tools.layout.props.size.y==oldHeight-152)
    near(origin(state.tools.layout,state.layer).x,initial.x-175)
    alchemy.engineHandlers.onInactive();state.layer=nil
end

local recipes={}
state.counts.cooking_material=10
state.records.cooking_material={id='cooking_material',name='Material'}
for i=1,8 do
    local id='recipe_'..i
    state.records[id]={id=id,name='Recipe '..i,icon='food.dds',weight=.05,value=12}
    recipes[i]={key=id,resultId=id,ingredients={{recordId='cooking_material',count=i==8 and 99 or 1}}}
end
package.loaded['scripts.Requiem.cooking_data']={recipes=recipes}
modules['scripts.Requiem.food_effects_data'].get=function(id)
    if id=='recipe_1' then return {categories={'meat'}} end
end
local cooking=dofile('scripts/Requiem/cooking_player.lua')
assert(key(cooking,'S')==false)
cooking.interface.open({replaceMode=true})
element=state.created[#state.created]
assert(chosen(element,'Recipe ')=='Recipe 1')
local meal=named(element,'detail').props.text
assert(meal:find('requiemWeight: 0.05',1,true) and meal:find('ItemPickerValue: 12',1,true)
    and meal:find('FoodTooltipMeat',1,true),'meal effects obscured its weight or value')
picker.registerKeyboardMenu('fixture-overlay',function()return true end)
assert(key(cooking,'S')==false and chosen(element,'Recipe ')=='Recipe 1','covered cooking consumed selection input')
cooking.interface.open({replaceMode=true})
assert(key(cooking,'S')==false,'rebuilding a covered cooking window stole keyboard focus')
picker.unregisterKeyboardMenu('fixture-overlay')
key(cooking,'S');assert(chosen(element,'Recipe ')=='Recipe 2')
for _=1,6 do key(cooking,'Down')end
assert(chosen(element,'Recipe ')=='Recipe 8' and rows(element,'Recipe ')[1].title=='Recipe 4')
local last=rows(element,'Recipe ')[5]
assert(last.title=='Recipe 8' and last.available==false,'blocked recipe must remain previewable')
assert(#state.events==1,'navigation crafted an item')
local updates=element.updates
key(cooking,'S');assert(element.updates==updates,'bottom boundary wrapped/rebuilt')
state.mode='Console';assert(key(cooking,'W')==false)
assert(chosen(element,'Recipe ')=='Recipe 8')
state.mode='Interface'
for _=1,20 do key(cooking,'W')end
assert(chosen(element,'Recipe ')=='Recipe 1' and rows(element,'Recipe ')[1].title=='Recipe 1')
local oldCook=text(element,'CookingCook').events.mouseClick
assert(key(cooking,'E'),'the displayed cook shortcut must run the existing transaction')
assert(oldCook()==false)
assert(#state.events==2 and state.events[2].name=='RequiemCookingCraft')
assert(key(cooking,'Down')==false and chosen(element,'Recipe ')=='Recipe 1')
cooking.eventHandlers.RequiemCookingCraftResult({token=state.events[2].data.token,ok=false})
key(cooking,'Down');assert(chosen(element,'Recipe ')=='Recipe 2')
cooking.interface.close();assert(key(cooking,'S')==false)
cooking.interface.open({replaceMode=true});element=state.created[#state.created]
assert(chosen(element,'Recipe ')=='Recipe 1','reopen retained stale selection')
local grip=assert(walk(element.layout,function(node)return node.name=='resizeGrip'end))
local beforeCookingHeight=element.layout.props.size.y
local beforeCookingRows=#rows(element,'Recipe ')
grip.events.mousePress({button=1,position=vector2(0,0)})
grip.events.mouseRelease({button=1,position=vector2(80,106)})
assert(element.layout.props.size.x==786 and element.layout.props.size.y>beforeCookingHeight
    and element.layout.props.size.y<=ui.screenSize().y-32)
assert(#rows(element,'Recipe ')>=beforeCookingRows and chosen(element,'Recipe ')=='Recipe 1')
assert(#state.events==2,'resizing must not craft the selected recipe')

cooking.interface.close()
package.loaded['scripts.Requiem.cooking_data'].recipes={}
cooking.interface.open({replaceMode=true});element=state.created[#state.created]
key(cooking,'Down');assert(#rows(element,'Recipe ')==0 and #state.events==2)
report('PASS: actual alchemy/cooking PLAYER navigation, cursor versus mixture, adjacent selection/autoscroll/bounds, blocked previews, pending/closed/foreign-menu gates, unchanged craft callbacks and empty/reopen lifecycle')
