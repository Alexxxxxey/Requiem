-- Render the actual shared card and crafting result adapter with native UI
-- containers represented as tables. Payment math belongs to the existing
-- quote owners; these assertions check the visible resource and clipping.
local function v2(x,y)return {x=x,y=y}end
local function rgb(r,g,b)return {r=r,g=g,b=b}end
local function near(actual,expected)
    assert(math.abs(actual-expected)<1e-8,tostring(actual)..' ~= '..tostring(expected))
end
local ui={TYPE={Widget='Widget',Container='Container',Text='Text',Image='Image',Flex='Flex'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},
    texture=function(value)return value end,content=function(value)return value end}
local function textNode(name,text,x,y,width,height)
    return {name=name,props={text=text,position=v2(x or 0,y or 0),size=v2(width,height)}}
end
local typography={paragraph=function(opts)
    assert(opts.width>0 and opts.height>0)
    return textNode(opts.name,opts.text,opts.x,opts.y,opts.width,opts.height)
end,document=function(sections,opts)
    assert(opts.width>0 and opts.height>0)
    local lines={}
    for _,section in ipairs(sections)do lines[#lines+1]=section.text end
    return textNode(opts.name,table.concat(lines,'\n'),opts.x,opts.y,opts.width,opts.height)
end}
local modules={
    ['openmw.async']={callback=function(_,fn)return fn end},
    ['openmw.core']={l10n=function()return function(key)return key end end},
    ['openmw.interfaces']={MWUI={templates={textNormal={},textHeader={},box={}}}},
    ['openmw.self']={},['openmw.types']={},['openmw.ui']=ui,
    ['openmw.util']={vector2=v2,color={rgb=rgb,hex=function(value)
        return rgb(tonumber(value:sub(1,2),16)/255,tonumber(value:sub(3,4),16)/255,tonumber(value:sub(5,6),16)/255)
    end}},['openmw.input']={},
    ['scripts.Requiem.debug_log']={print=print,enabled=function()return false end},
    ['scripts.Requiem.balance_config']={},['scripts.Requiem.equipment_stats']={},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end},
    ['scripts.Requiem.gameplay_input']={},['scripts.Requiem.perk_text_layout']=typography,
}
for key,value in pairs(modules)do package.loaded[key]=value end
local picker=require('scripts.Requiem.item_picker_ui')
local card=require('scripts.Requiem.item_detail_card')
local function find(node,name)
    if node.name==name then return node end
    for _,child in ipairs(node.content or {})do
        local result=find(child,name)
        if result then return result end
    end
end
local function widget(root,name)return assert(find(root,name),name)end
local function bar(quote)return assert(card.chargeBar(quote,10,20,202,18))end
local full=bar{current=100,maximum=100,cost=0}
local fullFill=widget(full,'detailChargeFill').props
local frame=widget(full,'detailChargeFrame').props
near(frame.position.x,2);near(frame.position.y,2)
near(frame.size.x,198);near(frame.size.y,14)
near(frame.color.r,0x84/255);near(frame.color.g,0x74/255);near(frame.color.b,0x57/255)
near(fullFill.position.x,5);near(fullFill.position.y,5);near(fullFill.size.y,8)
assert(find(full,'detailChargeOuter') and find(full,'detailChargeTrack') and find(full,'detailChargeHighlight'),
    'Charge bars must use the complete shared HUD meter skin')
assert(full.name=='detailCharge')
local left,span=fullFill.position.x,fullFill.size.x
assert(span>0)
near(full.props.position.x,10);near(full.props.position.y,20)
near(full.props.size.x,202);near(full.props.size.y,18)
local partial=bar{current=40.5,maximum=100,cost=10.25,text='40 / 100'}
local fill=widget(partial,'detailChargeFill').props
local payment=widget(partial,'detailChargeCostPreview').props
near(fill.size.x,span*.405)
near(payment.position.x,left+span*.3025);near(payment.size.x,span*.1025)
near(payment.position.x+payment.size.x,fill.position.x+fill.size.x)
assert(fill.color.b>fill.color.r,'Available charge should be blue')
assert(payment.color.r>payment.color.b,'The next payment should be gold')
assert(widget(partial,'detailChargeText').props.text=='40 / 100')
local low=bar{current=3.25,maximum=100,cost=10}
local lowFill=widget(low,'detailChargeFill').props
local lowPayment=widget(low,'detailChargeCostPreview').props
near(lowPayment.position.x,left);near(lowPayment.size.x,lowFill.size.x)
assert(not find(bar{current=40,maximum=100},'detailChargeCostPreview'),'Unknown native payment must not be guessed')
assert(not find(bar{current=40,maximum=100,cost=0},'detailChargeCostPreview'))
local empty=bar{current=0,maximum=100,cost=10}
assert(widget(empty,'detailChargeText').props.text=='0 / 100')
assert(not find(empty,'detailChargeCostPreview'))
local emptyFill=find(empty,'detailChargeFill')
assert(not emptyFill or emptyFill.props.size.x==0)
for _,quote in ipairs({{current=0,maximum=0},{current=10,maximum=-1},{current=0/0,maximum=10}})do
    assert(card.chargeBar(quote,0,0,202,18)==nil,'An invalid/noncharged pool gained a bar')
end

local detail=table.concat({'Effect first line',string.rep('Effect description\n',30),'Effect final line'},'\n')
for _,height in ipairs({54,80,140})do
    local children={}
    local steps=card.append(children,{title='Enchanted',icon='fixture/item.dds',detail=detail,
        charge={current=50,maximum=100,cost=10}},5,7,300,height,24,{update=function()end})
    local root={content=children}
    local track=widget(root,'detailCharge').props
    local title=widget(root,'selection').props
    local viewport=widget(root,'detailViewport').props
    near(track.position.y+track.size.y,7+height)
    assert(track.position.x>=5 and track.position.x+track.size.x<=305)
    near(track.position.x,title.position.x)
    assert(track.size.x<=260,'Charge bar expanded beyond a normal item title')
    assert(title.position.y+title.size.y<=viewport.position.y)
    assert(viewport.position.y+viewport.size.y<=track.position.y,'Scrollable effects overlap the charge bar')
    assert(widget(root,'detail').props.text==detail,'Reserving charge space truncated the effect text')
    assert(steps>0 and widget(root,'detail').props.autoSize)
    if viewport.size.y>=24 then
        local scrollbar=widget(root,'detailScrollbar')
        local finalScroll
        local function seek(node)
            for _,child in ipairs(node.content or {})do
                if child.events and child.events.mouseClick then finalScroll=child.events.mouseClick end
                seek(child)
            end
        end
        seek(scrollbar)
        assert(finalScroll,'Long effects lost their scroll control')
        finalScroll()
        assert(widget(root,'detail').props.anchor.y>0,'Scrollbar cannot advance the effects')
    end
end
for _,title in ipairs({'Short name',string.rep('Long enchanted name ',5)})do
    local children={}
    card.append(children,{title=title,icon='fixture/item.dds',detail=detail,
        charge={current=50,maximum=100,cost=10}},0,0,700,180,24,{})
    local root={content=children}
    local track=widget(root,'detailCharge').props
    near(track.size.x,260)
    near(track.position.x,widget(root,'selection').props.position.x)
end
local ordinary={}
card.append(ordinary,{title='Plain',detail='No charge',charge={current=0,maximum=0}},0,0,300,80,24,{})
assert(not find({content=ordinary},'detailCharge'))
near(widget({content=ordinary},'detailViewport').props.size.y,56)

-- Enchanting uses the same resultCard adapter as other crafting disciplines.
local quote={current=100,maximum=100,cost=15}
local result=picker.resultCard({title='Created item',icon='fixture/result.dds',charge=quote,
    rows={{label='Weight',value='5'},{label='Effect',value=detail}}},{width=360,height=80,update=function()end})
assert(widget(result,'detailChargeText').props.text=='100 / 100')
assert(widget(result,'detail').props.text:find('Effect final line',1,true))
local resultBar=widget(result,'detailCharge').props
local resultDoc=widget(result,'detailViewport').props
assert(resultDoc.position.y+resultDoc.size.y<=resultBar.position.y)
assert(resultBar.position.y+resultBar.size.y<=result.props.size.y)
local sample={'Type: Crushing weapon, One-handed','Damage: 90','Value: 15000','Weight: 12.5',
    'Charge cost on hit: 12','Stagger power +50%. Power attacks may knock down for 1.5 s.',
    'Enchantment: on strike','Knockdown with power attacks','Improved stagger'}
for _,width in ipairs({650,900})do
    local facts={}
    for _,line in ipairs(sample)do facts[#facts+1]={value=line}end
    local expanded=picker.resultCard({title='Splitter',icon='fixture/item.dds',charge=quote,rows=facts},
        {width=width,height=232,update=function()end})
    assert(not find(expanded,'detailScrollbar'),'An ordinary nine-line enchanted item must fit without scrolling')
    assert(widget(expanded,'detail').props.text:find('Improved stagger',1,true))
    assert(widget(expanded,'detailViewport').props.size.y>=180)
end
local ownedBalance=dofile('scripts/Requiem/balance_config.lua')
local guard
for _,profile in ipairs(ownedBalance.enchantingMvp.gauntletPassives.profiles)do
    if profile.recordId=='wraithguard'then guard=profile end
end
assert(guard and #guard.effects==7,'The layout reference must use the current Wraithguard profile')
local effectNames={shield='Щит',resistmagicka='Сопротивление магии',resistblightdisease='Сопротивление моровым болезням',
    resistfire='Сопротивление огню',resistfrost='Сопротивление холоду',resistshock='Сопротивление электричеству',resistpoison='Сопротивление ядам'}
local guardRows={{label='Вес',value='15'},{label='Стоимость',value='100000'},{label='Броня',value='100'}}
for _,effect in ipairs(guard.effects)do
    guardRows[#guardRows+1]={label=assert(effectNames[effect.id]),value=tostring(effect.magnitude)..'%'}
end
local summaries=assert(loadfile('scripts/Requiem/item_passive_summaries.lua'))
setfenv(summaries,setmetatable({require=function(name)
    assert(name=='scripts.Requiem.balance_config');return ownedBalance
end},{__index=_G}))
local localeFile=assert(io.open('l10n/Requiem/ru.yaml'));local localeSource=localeFile:read('*a');localeFile:close()
for _,extra in ipairs(summaries().extras(guard.enchantmentId))do
    guardRows[#guardRows+1]={value=assert(localeSource:match('\n'..extra.nameKey..': "([^\n]*)"'))}
end
assert(#guardRows==11,'Include Wraithguard reflection as well as its seven constant effects and metadata')
local guardCard=picker.resultCard({title='Призрачный Страж',icon='fixture/item.dds',rows=guardRows},
    {width=650,height=232,update=function()end})
assert(not find(guardCard,'detailScrollbar') and not find(guardCard,'detailCharge'),
    'Wraithguard and all seven constant effects must fit in the reduced inventory reading area')
assert(widget(guardCard,'detail').props.text:find('Сопротивление ядам',1,true))
assert(widget(guardCard,'detail').props.text:find('При блокировании: отражение магических снарядов',1,true))
print('PASS shared charge cards: blue current/max, clamped gold next payment, fractional/depleted/unknown pools, compact scroll bounds and crafting result forwarding')
