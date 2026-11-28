-- Exercise actual shared layouts. Engine rendering is mocked; availability,
-- selection, spacing and callback behavior remain the production implementation.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = assert(balance.uiPresentation.itemAvailability)
local F = {created={}, clicked=0, destroyed=0, updated=0}
local function vector2(x,y) return {x=x,y=y} end
local ui = {
    TYPE={Image='Image',Text='Text',Container='Container',Flex='Flex'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},
    content=function(children)return setmetatable(children,{__index={add=table.insert}})end,
    texture=function(spec) return {path=spec.path} end,
    screenSize=function() return vector2(1920,1080) end,
}
function ui.create(layout)
    local element={layout=layout}
    function element:update() F.updated=F.updated+1 end
    function element:destroy() F.destroyed=F.destroyed+1 end
    F.created[#F.created+1]=element
    return element
end
local modules={
    ['openmw.async']={callback=function(_,fn) return fn end},
    ['openmw.core']={l10n=function() return function(key) return key end end},
    ['openmw.interfaces']={MWUI={templates={textNormal={},textHeader={},box={}}}},
    ['openmw.self']={}, ['openmw.types']={Actor={},Item={},Weapon={},Armor={}},
    ['openmw.ui']=ui, ['openmw.storage']={playerSection=function()return {getCopy=function() end}end},
    ['openmw.input']={KEY={}},
    ['openmw.util']={vector2=vector2,color={rgb=function(r,g,b) return {r=r,g=g,b=b} end}},
    ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts) return opts end,
        flatPanelAlpha=function() return balance.uiPresentation.flatPanelAlpha end},
    ['scripts.Requiem.equipment_stats']={},
}
for name,module in pairs(modules) do package.loaded[name]=module end
dofile('tools/fixtures/action_hints_ui.lua')
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
package.loaded['scripts.Requiem.item_picker_ui']=picker
local selectionAlpha=balance.uiPresentation.itemPickerAreaAlpha
assert(picker.selectionAreaAlpha()==selectionAlpha)
local shellAlpha=balance.uiPresentation.flatPanelAlpha
local composedListAlpha=1-(1-shellAlpha)*(1-selectionAlpha)
assert(math.abs(composedListAlpha-0.80)<0.001 and composedListAlpha>shellAlpha,
    'Selection overlays must compose to a moderately denser background than the shell')
balance.uiPresentation.itemPickerAreaAlpha=0.27
assert(picker.area({},100,100).template.alpha==0.27
    and picker.selectionAreaAlpha()==0.27,'Selection surfaces must share one configurable opacity')
assert(picker.area({},100,100,{alpha=0}).template.alpha==0
    and picker.area({},100,100,{alpha=0.30}).template.alpha==0.30,
    'Transparent layout hosts and lighter result previews retain their explicit roles')
assert(modules['scripts.Requiem.ui_style'].flatPanelAlpha()==0.60)
balance.uiPresentation.itemPickerAreaAlpha=selectionAlpha
local availablePath='textures/Requiem/available.png'
local unavailablePath='textures/Requiem/unavailable.png'
local function find(layout,predicate)
    if predicate(layout) then return layout end
    for _,child in ipairs(layout.content or {}) do
        local found=find(child,predicate)
        if found then return found end
    end
end
local function imageByPath(layout,path)
    return find(layout,function(node)
        return node.type==ui.TYPE.Image and node.props.resource and node.props.resource.path==path
    end)
end
local function text(layout,value)
    return assert(find(layout,function(node)
        return node.type==ui.TYPE.Text and node.props.text==value
    end),'missing visible text '..value)
end
local function marker(layout)
    local yes=imageByPath(layout,availablePath)
    local no=imageByPath(layout,unavailablePath)
    assert(not (yes and no),'row shows conflicting availability markers')
    return yes or no
end
local function right(node) return node.props.position.x+node.props.size.x end
local function within(parent,node)
    local p,s=node.props.position,node.props.size
    assert(p.x>=0 and p.y>=0 and right(node)<=parent.props.size.x,
        'availability element is outside horizontal row bounds')
    assert(p.y+s.y<=parent.props.size.y,'availability element is outside vertical row bounds')
end
local function row(opts)
    local options={width=620,height=50,icon='fixture_item.dds',title='Fixture recipe',
        detail='Materials / skill / perk requirements',rightText='x99',rightWidth=44,
        onClick=function() F.clicked=F.clicked+1 end,
        tooltipSpec=function() return {title='Requirements',rows={{label='Missing',value='Iron'}}} end,
    }
    for key,value in pairs(opts or {}) do options[key]=value end
    return picker.itemRow(options)
end

-- Selection cannot erase availability. Check an available unselected recipe
-- explicitly: the old caller/selected-color interaction made this one gray.
do
    local oldRow,newRow=row(),row()
    oldRow.events.mouseMove({position=vector2(100,100)})
    newRow.events.mouseMove({position=vector2(110,110)})
    local before=F.destroyed
    oldRow.events.focusLoss()
    assert(F.destroyed==before,'A stale row leave must not clear a newer tooltip with the same key')
    newRow.events.focusLoss()
    assert(F.destroyed==before+1,'The current row must still clear its own tooltip')
end
for _,available in ipairs({true,false}) do
    for _,selected in ipairs({false,true}) do
        local layout=row{available=available,selected=selected}
        local expectedColor=available and picker.selectedTextColor or picker.disabledTextColor
        for _,value in ipairs({'Fixture recipe','Materials / skill / perk requirements','x99'}) do
            assert(text(layout,value).props.textColor==expectedColor,
                'selection changed or omitted known availability text color')
        end
        local icon=assert(imageByPath(layout,'fixture_item.dds'))
        assert(icon.props.alpha==(available and 1 or cfg.disabledIconAlpha),
            'item icon does not reflect recipe availability')
        local badge=assert(marker(layout),'known availability has no shape cue')
        assert(badge.props.resource.path==(available and availablePath or unavailablePath))
        assert(badge.props.color==expectedColor and badge.props.propagateEvents==true)
        within(layout,badge)
        assert(right(text(layout,'x99'))+cfg.markerGap<=badge.props.position.x,
            'quantity overlaps or crowds the availability badge')
        assert(right(text(layout,'Fixture recipe'))<=text(layout,'x99').props.position.x,
            'recipe title overlaps quantity')
        assert(right(text(layout,'Materials / skill / perk requirements'))<=text(layout,'x99').props.position.x,
            'requirements overlap quantity')
        local accent=assert(imageByPath(layout,'white'))
        assert(accent.props.color==picker.accentColor)
        assert((accent.props.alpha>0)==selected,'gold selection cue follows availability instead of selection')
        local clicks=F.clicked
        assert(layout.events.mouseClick()==false and F.clicked==clicks+1,
            'unavailable recipes must remain selectable for inspection')
        local before=#F.created
        assert(layout.events.mouseMove({position=vector2(200,200)})==false)
        assert(#F.created==before+1,'recipe tooltip no longer opens')
        assert(text(F.created[#F.created].layout,'Missing: Iron'))
        local destroyed=F.destroyed
        assert(layout.events.focusLoss()==false and F.destroyed==destroyed+1,
            'availability styling broke tooltip cleanup')
    end
end

-- Opt-in class descriptions share tooltip ownership while using their custom
-- layer and logical viewport. Ordinary recipe rows retain the original layout.
do
    local source='Описание характеристики.\nДлинное слово: '..string.rep('Сверхдлинное',25)..' #ABCDEF'
    local spec={title='Характеристика',layer='RequiemPostChargenEditor',viewport=vector2(640,480),
        width=430,description=source,descriptionHeight=220,rows={{label='Bonus',value='+10'}},footer='Class choice'}
    picker.showTooltip('class-fixture',vector2(638,478),spec)
    local element=F.created[#F.created]
    local layout=element.layout
    assert(layout.name=='sharedItemTooltip' and layout.layer==spec.layer)
    assert(layout.props.size.x==430 and layout.props.size.y==324)
    assert(layout.props.position.x>=0 and layout.props.position.y>=0
        and layout.props.position.x+layout.props.size.x<=spec.viewport.x
        and layout.props.position.y+layout.props.size.y<=spec.viewport.y,
        'Tooltip must clamp to its logical layer, not the larger backing-pixel screen')
    local paragraph=assert(find(layout,function(node)return node.name=='sharedItemTooltipDescription'end))
    assert(paragraph.type=='Text' and paragraph.props.autoSize==false
        and paragraph.props.multiline and paragraph.props.wordWrap
        and paragraph.props.textAlignV=='Start','Descriptions require bounded native paragraph wrapping')
    assert(paragraph.template==modules['openmw.interfaces'].MWUI.templates.textNormal)
    assert(paragraph.props.text==source:gsub('#','##'),
        'Descriptions retain full UTF-8 content and paragraphs, with literal color-tag hashes escaped')
    assert(paragraph.props.size.y==220 and paragraph.props.size.x==410)
    assert(text(layout,'Характеристика').props.textSize==15 and paragraph.props.textSize==13,
        'Tooltip typography defaults must remain unchanged for existing callers')
    within(layout,paragraph)
    assert(text(layout,'Bonus: +10').props.position.y<paragraph.props.position.y)
    assert(text(layout,'Class choice').props.position.y>=paragraph.props.position.y+paragraph.props.size.y)
    local created,updated=#F.created,F.updated
    picker.showTooltip('class-fixture',vector2(20,30),spec)
    assert(#F.created==created and F.updated==updated+1,'Same hover must move its existing tooltip')
    spec.titleTextSize=18;spec.descriptionTextSize=16
    picker.showTooltip('class-fixture',vector2(20,30),spec)
    assert(#F.created==created+1,'Changed typography must refresh an already visible tooltip')
    layout=F.created[#F.created].layout
    paragraph=assert(find(layout,function(node)return node.name=='sharedItemTooltipDescription'end))
    assert(text(layout,'Характеристика').props.textSize==18 and paragraph.props.textSize==16,
        'Class descriptions opt into larger title and paragraph text')
    assert(text(layout,'Bonus: +10').props.textSize==13 and text(layout,'Class choice').props.textSize==13,
        'Opt-in description typography must not restyle ordinary metadata and footer rows')
    created=#F.created
    spec.viewport=vector2(360,300)
    picker.showTooltip('class-fixture',vector2(359,299),spec)
    assert(#F.created==created+1,'A smaller logical viewport must rebuild bounded description geometry')
    layout=F.created[#F.created].layout
    paragraph=assert(find(layout,function(node)return node.name=='sharedItemTooltipDescription'end))
    assert(layout.props.size.x==344 and layout.props.size.y==284)
    assert(layout.props.position.x+layout.props.size.x<=360 and layout.props.position.y+layout.props.size.y<=300)
    within(layout,paragraph)
    created=#F.created
    spec.layer='AnotherOwnedLayer'
    picker.showTooltip('class-fixture',vector2(40,40),spec)
    assert(#F.created==created+1 and F.created[#F.created].layout.layer==spec.layer,
        'Changing the owner layer must not reuse a tooltip from the previous layer')
    created=#F.created
    spec.description='Новое описание'
    picker.showTooltip('class-fixture',vector2(40,40),spec)
    assert(#F.created==created+1 and text(F.created[#F.created].layout,spec.description),
        'Changed description content must refresh even under the same semantic key')
    local destroyed=F.destroyed
    picker.hideTooltip();assert(F.destroyed==destroyed+1)
    picker.showTooltip('ordinary-fixture',vector2(200,200),{title='Item',rows={{label='Weight',value='1'}}})
    layout=F.created[#F.created].layout
    assert(layout.layer=='Windows' and layout.props.size.x==390 and layout.props.size.y==76)
    assert(text(layout,'Weight: 1').props.position.y==38)
    assert(text(layout,'Item').props.textSize==15 and text(layout,'Weight: 1').props.textSize==13)
    assert(not find(layout,function(node)return node.name=='sharedItemTooltipDescription'end),
        'Existing item rows must not acquire an empty description viewport')
    picker.hideTooltip()
end

-- Rows without a recipe/output gate keep their former selection and caller
-- colors; legacy disabled rows dim their icon without inventing a recipe badge.
local customColor={r=0.2,g=0.3,b=0.4}
for _,selected in ipairs({false,true}) do
    local layout=row{selected=selected,titleColor=customColor,detailColor=customColor,rightTextColor=customColor}
    assert(marker(layout)==nil and imageByPath(layout,'fixture_item.dds').props.alpha==1)
    assert(text(layout,'Fixture recipe').props.textColor==(selected and picker.selectedTextColor or customColor))
    local disabled=row{selected=selected,disabled=true}
    assert(marker(disabled)==nil,'ordinary disabled source rows gained recipe availability badges')
    assert(text(disabled,'Fixture recipe').props.textColor==picker.disabledTextColor)
    assert(imageByPath(disabled,'fixture_item.dds').props.alpha==cfg.disabledIconAlpha)
end
for _,width in ipairs({340,620}) do
    local layout=row{width=width,available=false,icon=''}
    local badge=assert(marker(layout))
    within(layout,badge)
    assert(right(text(layout,'x99'))+cfg.markerGap<=badge.props.position.x)
end

local resultSpec={icon='fixture_result.dds',title='Healing potion',subtitle='Known effects only',rows={
    {label='Healing',value='20',icon='fixture_effect.dds',color=customColor},
    {label='Duration',value='30'}, {label='Weight',value='0.2'},
    {label='Value',value='50'}, {label='Quality',value='Standard'}, {label='Count',value='4'},
}}
for _,available in ipairs({true,false}) do
    local layout=picker.resultCard(resultSpec,{width=650,height=80,available=available})
    local expectedColor=available and picker.selectedTextColor or picker.disabledTextColor
    assert(text(layout,'Healing potion').props.textColor==expectedColor)
    local doc=find(layout,function(node)return node.name=='detail' end)
    assert(doc.props.textColor==expectedColor and doc.props.text:find('Known effects only',1,true)
        and doc.props.text:find('Healing: 20',1,true))
    assert(imageByPath(layout,'fixture_result.dds').props.alpha==(available and 1 or cfg.disabledIconAlpha))
    local badge=assert(marker(layout))
    within(layout,badge)
    for _,child in ipairs(layout.content) do
        if child.type==ui.TYPE.Text then
            assert(right(child)+cfg.markerGap<=badge.props.position.x,
                'result effect/metadata columns overlap the availability badge')
        end
    end
    assert(not layout.events and find(layout,function(node)return node.name=='detailScrollbar' end))
end
local unknownResult=picker.resultCard(resultSpec,{width=650,height=80})
assert(marker(unknownResult)==nil)
local doc=find(unknownResult,function(node)return node.name=='detail' end)
assert(doc.props.text:find('Healing: 20',1,true) and not unknownResult.events)


-- Dimming is configurable; changing it must not change selection/availability.
local savedAlpha=cfg.disabledIconAlpha
cfg.disabledIconAlpha=0.25
assert(imageByPath(row{available=false,selected=true},'fixture_item.dds').props.alpha==0.25)
cfg.disabledIconAlpha=savedAlpha

-- Exercise the actual alchemy result-panel and build-layout closures. The
-- analysis fixture varies hidden matches while their known preview stays equal:
-- an unknown mixture may be attempted, so a badge cannot reveal its hidden match.
local handle=assert(io.open('scripts/Requiem/alchemy_mvp_player.lua','r'))
local source=handle:read('*a');handle:close()
local layoutBody=assert(source:match('(local function layoutMetrics.-)\nrebuild=function'))
local selectedBody=assert(source:match('(local function selectedIngredientsPanel.-)\nlocal function previewResultTier'))
local loadLayout=assert(loadstring(selectedBody..'\n'..layoutBody..'\nreturn buildLayout'))
local function simpleText(value,width,height)
    return {type=ui.TYPE.Text,props={text=value,size=vector2(width or 100,height or 20)}}
end
local function flex(children,width,height)
    return {type=ui.TYPE.Flex,props={size=vector2(width,height)},content=children}
end
local laboratory={mortar={}}
local perk={canBrew=true}
local analysis={known={},eligible={}}
local attempts=0
local env={
    windows=require('scripts.Requiem.crafting_window_pair').new('Alchemy',function()end,function()return true end),
    ui=ui,util=modules['openmw.util'],itemPicker=picker,async=modules['openmw.async'],
    cfg=require('scripts.Requiem.balance_config').alchemyMvp,
    potionCatalog={visual=function() return {icon='fixture_result.dds'} end},
    previewResultTier=function() return 'standard' end,
    previewPotionName=function() return 'Unknown potion' end,
    resultTooltipSpec=function() return {title='Unknown potion',rows={}} end,
    mixtureAnalysis=function() return analysis end,
    inventoryRows=function() return {} end,
    ingredientName=function(id)return id end,ingredientIcon=function()return nil end,
    data={ingredients={}},
    knownEffectFilters=function() return {{key='all',name='All'}} end,
    filterInventoryRows=function(rows) return rows end,
    ingredientRow=function() error('fixture has no ingredient rows') end,
    skillValue=function() return 25 end,
    alchemyPerkStatus=function() return perk end,
    laboratoryState=function() return laboratory,{overall='standard',mortar='standard',retort='standard',alembic='standard',calcinator='standard'} end,
    quality={index=function() return 1 end},tierLabel=function(tier) return tier end,
    txt=simpleText,fixedFlex=flex,
    button=function(label,onClick,width,height)
        return {type=ui.TYPE.Text,props={text=label,size=vector2(width,height)},events={mouseClick=onClick}}
    end,
    apparatusSelector=function() return {type=ui.TYPE.Container,props={size=vector2(320,52)}} end,
    requestCraft=function() attempts=attempts+1 end,
    destroyUi=function() end,rebuild=function() end,
    L=function(key) return key end,cleanDisplayText=tostring,
    selectedIngredients={'a','b'},pending=false,
    effectFilterKey='all',scrollOffset=0,VISIBLE_ROWS=4,
    INGREDIENT_ROW_WIDTH=820,SCROLLBAR_WIDTH=22,MAX_INGREDIENTS=4,
}
setmetatable(env,{__index=_G});setfenv(loadLayout,env)
local buildLayout=loadLayout()
    for _,hiddenMatch in ipairs({false,true}) do
        analysis={known={},eligible=hiddenMatch and {{key='restoreHealth'},{key='damageHealth'}} or {}}
        for _,gate in ipairs({'allowed','single','mortar','perk','pending'}) do
            env.selectedIngredients=gate=='single' and {'a'} or {'a','b'}
            laboratory.mortar=gate~='mortar' and {} or nil
            perk.canBrew=gate~='perk'
            env.pending=gate=='pending'
            local layout=buildLayout()
            local expected=gate=='allowed'
            assert(marker(find(layout,function(node)return node.name=='alchemyResult' end)).props.resource.path==(expected and availablePath or unavailablePath),
                'alchemy availability leaks hidden matches or ignores attempt gates')
            assert(not find(layout,function(node)return node.name=='potionEffect1' end),'hidden properties leaked through bottle artwork')
            assert(text(layout,'Unknown potion'), 'hidden matching effects changed preview identity')
            local craftButton=assert(ui.findActionHint('AlchemyMvpBrew'))
            local before=attempts
            craftButton.events.mouseClick()
            assert(attempts==before+(expected and 1 or 0),
                'alchemy availability differs from its actual attempt button')
        end
    end
-- Four ingredients can expose eight shared effects plus weight/value. The
-- expanded result card must show all ten lines directly when space permits,
-- retaining a bounded scrolling viewport on compact layers.
local fullRows={}
for index=1,10 do fullRows[index]={label='Known '..index,value=tostring(index)} end
env.resultTooltipSpec=function()return {title='Known mixture',rows=fullRows}end
env.selectedIngredients={'a','b','c','d'};env.pending=false;laboratory.mortar={};perk.canBrew=true
for _,size in ipairs({{800,600},{960,540},{1024,768},{1600,900}})do
    ui.screenSize=function()return vector2(size[1],size[2])end
    local layout=buildLayout()
    assert(layout.props.size.y<=size[2]-32,'Full selected/result panels exceeded the logical viewport')
    local panel=find(layout,function(node)return node.name=='alchemyResult' end)
    local card=panel.content[1].content[2]
    assert(card.props.size.y>=80 and card.props.size.y<=260)
    local document=find(card,function(node)return node.name=='detail' end)
    assert(document.props.text:find('Known 10: 10',1,true))
    local scrollbar=find(card,function(node)return node.name=='detailScrollbar' end)
    if size[2]>=900 then
        assert(card.props.size.y>=200 and not scrollbar,'A regular laboratory must show ten known result facts without scrolling')
    else
        assert(scrollbar,'Compact results must retain access to the remaining known facts')
    end
    for _,child in ipairs(card.content)do
        if child.props and child.props.position and child.props.size then
            assert(child.props.position.y+child.props.size.y<=card.props.size.y,
                'A known effect or metadata row escaped the fixed result card')
        end
    end
end
report('PASS: actual shared availability/selection/icon/spacing and unavailable click/hover; result previews keep their facts visible and scrollable; unified alchemy layout keeps unknown mixed-effect secrecy and attempt-button gates')
