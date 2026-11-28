---@omw-context player
-- The native dialogue service stays in charge of opening SpellBuying. Requiem
-- supplies only the window and Requiem-owned offer/transaction presentation.
local card=require('scripts.Requiem.spell_buying_description')
local async=require('openmw.async')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local self=require('openmw.self')
local types=require('openmw.types')
local ui=require('openmw.ui')
local util=require('openmw.util')
local rules=require('scripts.Requiem.spell_buying_rules')
local browser=require('scripts.Requiem.spell_picker_ui')
local picker=require('scripts.Requiem.item_picker_ui')
local debug=require('scripts.Requiem.debug_log')

local L=core.l10n('Requiem')
local Actor,NPC=types.Actor,types.NPC
local TAG='[Requiem:SpellBuying] '
local element,merchant,offers,selected,offset,pendingPurchase
local tabs,bySchool,school
local listFocused=true
local queuedShow,queuedHide=false,false
local dialogueMerchant=nil
local registered,registrationFailed=false,false
local serial=0
local visibleRows=1
local KEYBOARD_OWNER='spell-buying'

local function mode()
    local uiMode=I.UI and I.UI.MODE
    return uiMode and uiMode.SpellBuying or 'SpellBuying'
end

local function valid(object)
    return object and object.isValid and object:isValid()
end

local rebuild
local window=require('scripts.Requiem.service_window').new('RequiemSpellBuying',function()return element end,
    function()return picker.keyboardAllowed(KEYBOARD_OWNER)end,function() rebuild() end)
local function close()
    window.finish()
    picker.unregisterKeyboardMenu(KEYBOARD_OWNER)
    if element then element:destroy();element=nil end
    merchant,offers,selected,pendingPurchase=nil,nil,nil,nil
    offset=0
    tabs,bySchool,school=nil,nil,nil
    listFocused=true
end

local function name(entry)
    local magicWindow=I.MagicWindow
    local custom=magicWindow and magicWindow.Spells and magicWindow.Spells.getCustomSpell
        and magicWindow.Spells.getCustomSpell(entry.id)
    return tostring((custom and custom.name) or entry.record.name or entry.id)
end

local function quote(entry)
    local economy=I.RequiemEconomyTrade
    if not economy or type(economy.quoteSpellPurchase)~='function' then return nil end
    local ok,value=pcall(economy.quoteSpellPurchase,merchant,entry.id)
    if not ok then return nil end
    value=tonumber(value)
    return value and math.max(1,math.floor(value)) or nil
end

local function choose(index)
    if pendingPurchase then return end
    selected=index
    rebuild()
end

local function switchSchool(id)
    if pendingPurchase or not bySchool or not bySchool[id] then return end
    school,offers,selected,offset=id,bySchool[id],nil,0
    rebuild()
end

local function button(key,enabled,action,width)
    return {type=ui.TYPE.Text,template=I.MWUI.templates.textHeader,
        props={text=L(key),autoSize=false,size=util.vector2(width,40),textSize=16,wordWrap=true,
            textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
            textColor=not enabled and picker.disabledTextColor or nil},
        events={mouseClick=async:callback(function(event)
            if event and event.button and event.button~=1 then return false end
            if element and enabled then action() end
            return false
        end)}}
end

local function leave()
    if I.UI and I.UI.removeMode then I.UI.removeMode(mode()) end
    close()
end

local function buy()
    local entry=offers and offers[selected]
    if not entry or entry.known or pendingPurchase or not valid(merchant) then return end
    local price=quote(entry)
    if not price then return end
    local inv=Actor.inventory(self)
    if not inv or inv:countOf('gold_001')<price then
        ui.showMessage(L('SpellBuyingNotEnoughGold'))
        return
    end
    serial=serial+1
    pendingPurchase=serial
    core.sendGlobalEvent('RequiemSpellBuyingPurchase',{
        player=self.object,merchant=merchant,spellId=entry.id,price=price,token=serial})
    rebuild()
end

local function layout()
    window.setActions({{id='buy',label=L('SpellBuyingBuy'),key='E',enabled=false},
        {id='close',label=L('SpellBuyingClose'),key='Escape',run=leave}})
    local width,height=window.measure(1040,720,540,320)
    local bodyW=width-40
    local gold=Actor.inventory(self):countOf('gold_001')
    local entry=offers[selected]
    local price=entry and not entry.known and quote(entry) or nil
    local canBuy=price and gold>=price and not pendingPurchase
    window.setActions({{id='buy',label=L('SpellBuyingBuy'),key='E',enabled=canBuy~=nil and canBuy~=false,run=buy},
        {id='close',label=L('SpellBuyingClose'),key='Escape',run=leave}})
    local status=''
    if entry then
        if entry.known then status=L('SpellBuyingAlreadyKnown')
        elseif not price then status=L('SpellBuyingUnavailable')
        elseif gold<price then status=L('SpellBuyingNotEnoughGold')
        else status=L('SpellBuyingPrice',{price=price}) end
    end
    local list
    list,visibleRows,offset=browser.build{
        prefix='spellBuying',width=bodyW,height=height-150,tabs=tabs,activeSchool=school,
        offers=offers,selectedId=entry and entry.id,offset=offset,locked=pendingPurchase~=nil,
        emptyText=L('SpellBuyingEmpty'),onSchool=switchSchool,
        rowTerms=function(offer)
            if offer.known then return L('SpellBuyingKnown') end
            local cost=quote(offer)
            return cost and L('SpellBuyingPrice',{price=cost}) or L('SpellBuyingUnavailable')
        end,
        onSelect=function(id,index)
            if offers and offers[index] and offers[index].id==id then choose(index) end
        end,
        onOffset=function(value) offset=value;rebuild() end,
        onListFocus=function(focused) listFocused=focused end,
    }
    local buttonW=math.min(180,math.floor(bodyW*.27))
    local footer={type=ui.TYPE.Flex,props={horizontal=true,gap=6,size=util.vector2(bodyW,40)},
        content=ui.content({
            browser.text(status,0,0,bodyW,40,15,false,true),
        })}
    return window.build({
        browser.text(L('SpellBuyingTitle'),0,0,bodyW,32,22,true,true),
        browser.text(L('SpellBuyingGold',{gold=gold}),0,0,bodyW,24,15,false,true),
        list,footer,
    },{gap=6})
end

rebuild=function()
    if not element then return end
    element.layout=layout()
    element:update()
end

local function open(target)
    close()
    if not valid(target) or not NPC.objectIsInstance(target) then
        debug.print(TAG..'OPEN_FAILED | missing merchant')
        return
    end
    merchant=target
    offers=rules.available(core.magic.spells.records,core.magic.SPELL_TYPE.Spell,
        Actor.spells(merchant),Actor.spells(self),merchant.recordId:lower())
    bySchool={all=offers}
    tabs={}
    for _,offer in ipairs(offers) do
        offer.name=name(offer)
        offer.icon=card.effectIcon(offer.record)
        local id=offer.meta.school
        if not bySchool[id] then
            bySchool[id]={}
            tabs[#tabs+1]={id=id,label=L('SpellSchool'..id)}
        end
        table.insert(bySchool[id],offer)
    end
    if #tabs>1 then
        table.insert(tabs,1,{id='all',label=core.l10n('RequiemLoadout')('All')})
    end
    school=tabs[1] and tabs[1].id or 'all'
    offers=bySchool[school]
    element=ui.create(layout())
    picker.registerKeyboardMenu(KEYBOARD_OWNER,function()return element~=nil end,mode())
    debug.print(TAG..'OPEN | merchant='..tostring(merchant.recordId)..' | offers='..#offers)
end

local function discoverWindow()
    local windows=I.UI and I.UI.WINDOW
    if not windows then return nil end
    for key,value in pairs(windows) do
        if tostring(key):lower():find('spellbuy',1,true)
            or tostring(value):lower():find('spellbuy',1,true) then
            return type(value)=='string' and value or key
        end
    end
    return nil
end

local function frame()
    window.onFrame()
    if not registered and not registrationFailed and I.UI and I.UI.registerWindow then
        local window=discoverWindow()
        if window then
            local ok,err=pcall(I.UI.registerWindow,window,
                function(arg) queuedShow=arg or dialogueMerchant or true;queuedHide=false end,
                function() queuedHide=true;queuedShow=false end)
            if ok then registered=true;debug.print(TAG..'WINDOW_REGISTERED | '..tostring(window))
            else registrationFailed=true;debug.print(TAG..'WINDOW_REGISTER_FAILED | '..tostring(err)) end
        end
    end
    if queuedHide then queuedHide=false;close() end
    if queuedShow~=false then
        local target=queuedShow
        queuedShow=false
        if target==true then target=dialogueMerchant end
        if I.UI and I.UI.getMode and I.UI.getMode()==mode() then open(target) end
    end
    if element and (not valid(merchant) or (I.UI and I.UI.getMode and I.UI.getMode()~=mode())) then
        close()
    end
end

local function result(data)
    if not pendingPurchase or type(data)~='table' or data.token~=pendingPurchase then return end
    pendingPurchase=nil
    if data.success then
        local boughtName=data.spellId
        for _,entry in ipairs(offers or {}) do
            if entry.id==data.spellId then entry.known=true;boughtName=name(entry) end
        end
        ui.showMessage(L('SpellBuyingBought',{spell=boughtName,price=data.price}))
    else
        local key=({gold='SpellBuyingNotEnoughGold',known='SpellBuyingAlreadyKnown',
            merchant='SpellBuyingUnavailable',unavailable='SpellBuyingUnavailable',
            price='SpellBuyingUnavailable',grant='SpellBuyingUnavailable'})[data.reason]
        ui.showMessage(L(key or 'SpellBuyingUnavailable'))
    end
    rebuild()
end

local function reset()
    queuedShow,queuedHide=false,false
    dialogueMerchant=nil
    close()
end

local function onUiModeChanged(data)
    if type(data)~='table' then return end
    if data.newMode=='Dialogue' and valid(data.arg) then dialogueMerchant=data.arg end
    if data.newMode==mode() and queuedShow==false then
        queuedShow=data.arg or dialogueMerchant or true
    end
end

local function onMouseWheel(vertical)
    if not element or pendingPurchase or not listFocused or not picker.keyboardAllowed(KEYBOARD_OWNER) then return end
    local maxOffset=math.max(0,#(offers or {})-visibleRows)
    local nextOffset=picker.wheelOffset(offset,maxOffset,vertical)
    if nextOffset~=offset then offset=nextOffset;rebuild() end
end

local function onKeyPress(event)
    if window.onKeyPress and window.onKeyPress(event)then return true end
    if not element or pendingPurchase or not picker.keyboardAllowed(KEYBOARD_OWNER)then return false end
    local direction=picker.navigationDirection(event)
    if not direction then return false end
    local index,nextOffset=picker.selectionStep(#(offers or {}),selected,direction,offset,visibleRows)
    if not index then return false end
    offset=nextOffset
    choose(index)
    return true
end

return {engineHandlers={onFrame=frame,onMouseWheel=onMouseWheel,onKeyPress=onKeyPress,onLoad=reset,onInit=reset,onInactive=reset},
    eventHandlers={RequiemSpellBuyingResult=result,UiModeChanged=onUiModeChanged}}
