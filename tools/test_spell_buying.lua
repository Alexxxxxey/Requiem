-- LuaJIT model test: explicit merchant inventory, purchase validation and
-- reuse of MWE's public spell tooltip in the service window.
local catalog=require('scripts.Requiem.spell_catalog')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.spell_buying_rules')
local stock=require('scripts.Requiem.spell_merchant_stock').arrille
assert(stock[1]=='requiem_firesparks' and stock[2]=='requiem_icewind')

local records={}
for _,id in ipairs(stock) do records[id]={id=id,name=id,cost=0,type='Spell'} end
records.vanilla_fireball={id='vanilla_fireball',name='Fireball',cost=10,type='Spell'}
records.requiem_fireball={id='requiem_fireball',name='Fireball',cost=20,type='Spell'}
records[stock[1]].effects={{effect={icon='magic/fire.dds'}}}
local merchantSpells={{id='vanilla_fireball'},{id=stock[1]},
    {id=stock[2]}}
local known=rules.merchantKnown(merchantSpells)
assert(rules.canOffer(stock[1],records,'Spell',known))
assert(not rules.canOffer('requiem_fireball',records,'Spell',known))
assert(not rules.canOffer('vanilla_fireball',records,'Spell',known))
local offers=rules.available(records,'Spell',merchantSpells,
    {[stock[1]]={id=stock[1]}})
assert(#offers==2)
local byId={}
for _,entry in ipairs(offers) do byId[entry.id]=entry end
assert(byId[stock[1]].known and not byId[stock[2]].known)
assert(rules.basePrice(catalog.get(stock[1]))==120)

local messages={}
local gold={count=500,remove=function(self,n) self.count=self.count-n end}
local inv={countOf=function() return gold.count end,findAll=function() return {gold} end}
local player={kind='player',recordId='player',spellbook={},inventory=inv,
    isValid=function() return true end,
    sendEvent=function(_,event,data) messages[#messages+1]={event=event,data=data} end}
local merchant={kind='npc',recordId='arrille',spellbook={},barter=0,
    isValid=function() return true end}
for _,spell in ipairs(merchantSpells) do merchant.spellbook[spell.id]=spell end
local world={players={player},activeActors={merchant},createObject=function(_,n)
    return {moveInto=function() gold.count=gold.count+n end}
end}
local actor={spells=function(obj)
    return setmetatable(obj.spellbook,{__index=function(t,id) return rawget(t,id) end,
        __newindex=function(t,id,v) rawset(t,id,v) end})
end,inventory=function(obj) return obj.inventory end,
    isDead=function() return false end,
    getBarterGold=function(obj) return obj.barter end,
    setBarterGold=function(obj,value) obj.barter=value end}
function actor.spells(obj)
    local list=obj.spellbook
    if not list.add then
        list.add=function(_,id) list[id]=records[id] or {id=id,type='Spell'} end
    end
    return list
end
package.loaded['openmw.core']={magic={spells={records=records},SPELL_TYPE={Spell='Spell'}},
    getGMST=function() return 5 end}
package.loaded['openmw.world']=world
package.loaded['openmw.types']={Actor=actor,NPC={objectIsInstance=function(obj)
    return obj.kind=='npc' end,record=function(obj) return {servicesOffered={Spells=obj.service~=false}} end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
local service=require('scripts.Requiem.spell_buying_global')
local activate=service.engineHandlers.onObjectActive
activate(merchant)
local outsider={recordId='custom scholar',kind='npc',spellbook={vanilla_fireball=records.vanilla_fireball}}
records.vanilla_fireball.effects={{effect={school='destruction'}}}
activate(outsider)
assert(outsider.spellbook.requiem_firesparks)
local empty={recordId='new healer',kind='npc',spellbook={}}
activate(empty)
assert(empty.spellbook.requiem_rest_heal_self_1)
local ordinary={recordId='arrille',kind='npc',service=false,spellbook={}}
activate(ordinary)
assert(not next(ordinary.spellbook))
activate(player)
assert(not next(player.spellbook))
-- Knowing an off-list spell must not let a named merchant sell it.
merchant.spellbook.requiem_fireball=records.requiem_fireball
for _,id in ipairs(stock) do assert(merchant.spellbook[id]) end
local buy=service.eventHandlers.RequiemSpellBuyingPurchase
local id=stock[1]
buy({player=player,merchant=merchant,spellId='requiem_fireball',price=200,token=1})
assert(messages[#messages].data.reason=='unavailable' and gold.count==500)
buy({player=player,merchant=merchant,spellId='vanilla_fireball',price=200,token=2})
assert(messages[#messages].data.reason=='unavailable' and gold.count==500)
buy({player=player,merchant=merchant,spellId=id,price=99,token=3})
assert(messages[#messages].data.reason=='price' and gold.count==500)
buy({player=player,merchant=merchant,spellId=id,price=200,token=4})
assert(messages[#messages].data.success and player.spellbook[id]
    and gold.count==300 and merchant.barter==200)
buy({player=player,merchant=merchant,spellId=id,price=200,token=5})
assert(messages[#messages].data.reason=='known' and gold.count==300)

-- The window reads current Requiem tooltip text from MWE, but lays it out
-- inside its own bounded panel rather than nesting MWE's tooltip card.
local built,registeredWindow,lastElement,sent=0,nil,nil,nil
local longDescription=('длинное описание заклинания '):rep(45)
local ui={TYPE={Text=1,Flex=2,Container=3,Image=4,Widget=5,TextEdit=6},ALIGNMENT={Center=1,Start=2},
    content=function(v) return v end,create=function(layout)
        lastElement={layout=layout,update=function()end,destroy=function()end}
        return lastElement
    end,showMessage=function()end}
local function vector2(x,y)return {x=x,y=y}end
local uiInterface={WINDOW={SpellBuying='SpellBuying'},MODE={SpellBuying='SpellBuying'},
    registerWindow=function(window,show,hide)registeredWindow={window,show,hide}end,
    getMode=function()return 'SpellBuying'end,removeMode=function()end}
package.loaded['openmw.interfaces']={UI=uiInterface,
    MWUI={templates={textHeader={},textNormal={},textParagraph={}}},
    MagicWindow={TooltipBuilders={SPELL=function(spellId)
        built=built+1
        assert(records[spellId])
        return {layer='Notification',content={{name='requiemSpellInfo',content={
            {name='requiemSchool',props={text='MWE_MARKER: Изменение'}},
            {name='requiemRank',props={text='Ранг: Новичок'}},
            {name='requiemDescription',props={text=longDescription}},
        }}}}
    end}},
    RequiemEconomyTrade={quoteSpellPurchase=function()return 200 end}}
package.loaded['openmw.self']=setmetatable({object=player},{__index=player})
package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=vector2}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['scripts.Requiem.item_picker_ui']={
    registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,keyboardAllowed=function()return true end,
    texture=function(path)return path end,selectionAreaAlpha=function()return .12 end,
    sectionTabs=function(opts)
        local children={}
        for _,tab in ipairs(opts.tabs) do
            children[#children+1]={name=opts.name..'.'..tab.id,events={mouseClick=function()
                if opts.enabled then opts.onSelect(tab.id) end
            end}}
        end
        return {name=opts.name,props={},content=children}
    end,
    disabledTextColor='gray',selectedTextColor='white',
    selectionSlot=function(inner,w,h,selected,onClick)
        return {props={size=vector2(w,h),selected=selected},events={mouseClick=onClick},content={inner}}
    end,
    verticalScrollbar=function(opts)return {name='scrollbar',props={},opts=opts} end,
    fixedWindow=dofile('tools/fixtures/floating_window_ui.lua'),
    wheelOffset=function(offset)return offset end}
package.loaded['scripts.Requiem.ui_style']={flatPanelTemplate=function()return {}end}
package.loaded['openmw.core'].l10n=function()return function(key)return key end end
package.loaded['openmw.core'].sendGlobalEvent=function(event,data)sent={event=event,data=data}end
local window=require('scripts.Requiem.spell_buying_player')
window.engineHandlers.onFrame()
assert(registeredWindow and registeredWindow[1]=='SpellBuying')
registeredWindow[2](merchant)
window.engineHandlers.onFrame()
assert(built==0)
local function findText(node,text)
    if type(node)~='table' then return nil end
    if node.props and type(node.props.text)=='string' and node.props.text:find(text,1,true)
        then return node end
    for _,child in pairs(node.content or {}) do
        local found=findText(child,text)
        if found then return found end
    end
    if node==lastElement.layout then return ui.findActionHint(text)end
end
local function findNamed(node,name)
    if type(node)~='table' then return nil end
    if node.name==name then return node end
    for _,child in pairs(node.content or {}) do
        local found=findNamed(child,name)
        if found then return found end
    end
end
local detail=findNamed(lastElement.layout,'spellBuyingDescription')
local listArea=assert(findNamed(lastElement.layout,'spellBuyingList'))
assert(not findNamed(listArea,'scrollbar'),'Short shop lists should use the available row width')
local function get(name)return assert(findNamed(lastElement.layout,name),name)end
local function icon(node)return node.content[1].props.resource end
local function row(id)return get('spellBuyingChoice.'..id)end
local spellArt=require('scripts.Requiem.magic_icon_catalog').spells
assert(icon(row(stock[1]).content[1])==spellArt[stock[1]])
assert(icon(row(stock[2]).content[1])==spellArt[stock[2]])
get('spellBuyingTabs.1.restoration').events.mouseClick()
assert(not findNamed(lastElement.layout,'spellBuyingChoice.'..stock[1]))
assert(findNamed(lastElement.layout,'spellBuyingChoice.requiem_rest_heal_self_1') and sent==nil)
get('spellBuyingTabs.1.all').events.mouseClick()
assert(not findText(listArea,'SpellBuyingGold') and not findText(listArea,'SpellBuyingBuy')
    and not findNamed(listArea,'spellBuyingDescription'),'spell list surface includes unrelated controls/details')
assert(not detail and not findNamed(lastElement.layout,'detailIcon'))
assert(get('spellBuyingName').props.text=='SpellBuyingSelect')
assert(not findNamed(lastElement.layout,'requiemSpellInfo'))
assert(not lastElement.layout.layer)
assert(findText(lastElement.layout,'SpellBuyingBuy').props.textColor=='gray')
findText(lastElement.layout,'SpellBuyingBuy').events.mouseClick()
assert(sent==nil)
local knownRow=row(stock[1])
knownRow.events.mouseClick()
assert(built>0 and get('detailIcon').props.resource==spellArt[stock[1]])
detail=assert(findNamed(lastElement.layout,'spellBuyingDescription'))
assert(detail.props.text:find('MWE_MARKER',1,true))
assert(detail.props.text:find('\n',1,true))
local description=require('scripts.Requiem.spell_buying_description')
local function localize(key)return key end
local entry={id=stock[1],meta=catalog.get(stock[1])}
for _,magicWindow in ipairs({{}, {TooltipBuilders={SPELL=function()error('missing builder data')end}},
    {TooltipBuilders={SPELL=function()return {name='foreign',props={text='unrelated native details'}}end}}})do
    local fields=description.fields(entry,magicWindow,localize)
    assert(#fields==3 and fields[1].text:find('SpellSchool'..entry.meta.school,1,true)
        and fields[2].text:find('MagicRankNovice',1,true) and fields[3].text==entry.meta.descriptionKey,
        'Shared descriptions retain canonical school/rank/prose when MWE fails or has no Requiem block')
end
local shared=description.fields(entry,package.loaded['openmw.interfaces'].MagicWindow,localize)
assert(#shared==3 and shared[1].text=='MWE_MARKER: Изменение' and shared[3].text==longDescription)
assert(description.fields(nil,nil,localize)[1].text=='SpellBuyingSelect')
assert(detail.type==ui.TYPE.TextEdit and detail.props.readOnly and detail.props.multiline and detail.props.wordWrap)
assert(detail.props.text:sub(-#longDescription)==longDescription,'The complete original description must be scrollable')
local knownBuy=assert(findText(lastElement.layout,'SpellBuyingBuy'))
knownBuy.events.mouseClick()
assert(sent==nil)
gold.count=50
row(stock[2]).events.mouseClick()
assert(get('detailIcon').props.resource==spellArt[stock[2]])
assert(findText(lastElement.layout,'SpellBuyingNotEnoughGold'))
findText(lastElement.layout,'SpellBuyingBuy').events.mouseClick()
assert(sent==nil,'Insufficient gold allowed purchase')
gold.count=300
row(stock[2]).events.mouseClick()
local buyButton=assert(findText(lastElement.layout,'SpellBuyingBuy'))
buyButton.events.mouseClick({button=3});assert(sent==nil)
buyButton.events.mouseClick()
assert(sent and sent.event=='RequiemSpellBuyingPurchase'
    and sent.data.spellId==stock[2] and sent.data.price==200)
local purchase=sent
get('spellBuyingTabs.1.restoration').events.mouseClick()
row(stock[1]).events.mouseClick()
assert(findText(get('spellBuyingName'),stock[2]))
findText(lastElement.layout,'SpellBuyingBuy').events.mouseClick()
assert(sent==purchase,'Pending selection or payment dispatched another purchase')
window.eventHandlers.RequiemSpellBuyingResult{token=sent.data.token,spellId=stock[2],price=200,success=true}
assert(findText(row(stock[2]),'SpellBuyingKnown') and findText(lastElement.layout,'SpellBuyingAlreadyKnown'))
assert(findText(lastElement.layout,'SpellBuyingBuy').props.textColor=='gray')
-- Reopen at a small logical size, first with a single school and then an empty book.
local originalScreen=ui.screenSize
ui.screenSize=function()return vector2(640,480)end
local guest={recordId='shop fixture',kind='npc',spellbook={[stock[1]]=records[stock[1]]},isValid=merchant.isValid}
registeredWindow[2](guest);window.engineHandlers.onFrame()
assert(get('spellBuyingTabs.1.destruction') and not findNamed(lastElement.layout,'spellBuyingTabs.1.all'))
local caption=row(stock[1]).content[1]
local label,terms=caption.content[2].props,caption.content[3].props
assert(label.size.x>0 and label.position.x+label.size.x<=terms.position.x
    and terms.position.x+terms.size.x<=caption.props.size.x and terms.text=='SpellBuyingKnown')
assert(not findNamed(get('spellBuyingList'),'scrollbar'))
guest.spellbook={}
registeredWindow[2](guest);window.engineHandlers.onFrame()
assert(findText(get('spellBuyingList'),'SpellBuyingEmpty') and not findNamed(lastElement.layout,'spellBuyingTabs.1'))
assert(findText(lastElement.layout,'SpellBuyingBuy').props.textColor=='gray')
ui.screenSize=originalScreen
print('PASS: merchant stock and purchase, school filtering, real/fallback icons in rows and preview, full scrollable prose and payment states')
return {window=window,merchant=merchant,records=records,ui=ui,interfaces=package.loaded['openmw.interfaces'],
    element=function()return lastElement end,sent=function()return sent end,
    clearSent=function()sent=nil end,findText=findText,findNamed=findNamed}
