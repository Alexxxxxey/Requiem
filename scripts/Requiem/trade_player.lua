---@omw-context player
local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local rules = require('scripts.Requiem.trade_rules')
local sounds = require('scripts.Requiem.inventory_sounds')
local carriedItem = require('scripts.Requiem.carried_item')
local catalog = require('scripts.Requiem.inventory_catalog')
local L = core.l10n('RequiemTrade')
local loadout = core.l10n('RequiemLoadout')
local Actor = types.Actor
local merchant, session, serial, pending = nil, 0, 0, nil
local awaitingFunds
local stock, buying, selling = {}, {}, {}
local offerOrder = 0
local registered, maskedTarget, reopen, loaded, recovering = false, nil, false, false, false
local tradeVisible=false
local view

local function cancelFunds()
    local choice=awaitingFunds
    if not choice then return end
    awaitingFunds=nil
    if pending==choice.token then pending=nil end
    I.RequiemEconomyTrade.resolveOwnedFunds(choice.token,false)
end

local function active()
    return tradeVisible and merchant~=nil and I.UI.getMode()=='Barter' and rules.merchant(self,merchant,nearby)
end
local function close()
    if I.UI.getMode()~='Barter' then return end
    -- removeMode alone keeps its last window filter. Release it in the same
    -- batch so the next native activation can show the player's inventory.
    -- Cleanup must also release the mask when guild access was revoked while
    -- this menu was open. Permission is rechecked for offers, not UI teardown.
    if rules.valid(maskedTarget) then I.UI.addMode('Barter',{target=maskedTarget}) end
    I.UI.removeMode('Barter')
end
local function reset()
    cancelFunds()
    if merchant and not pending then
        core.sendGlobalEvent('RequiemTradeClose',{player=self.object,session=session})
    end
    if view then view.hide() end
    tradeVisible=false
    merchant,maskedTarget,stock,buying,selling,loaded,reopen=nil,nil,{},{},{},false,false
    if I.RequiemEconomyTrade then I.RequiemEconomyTrade.closeOwned() end
end
local function requestStock()
    session=session+1
    offerOrder=0
    local containers,loose={},{}
    for _,object in ipairs(nearby.containers) do
        if rules.ownedSource(object,merchant) then containers[#containers+1]=object end
    end
    for _,object in ipairs(nearby.items) do
        if rules.ownedSource(object,merchant) then loose[#loose+1]=object end
    end
    core.sendGlobalEvent('RequiemTradeOpen',{player=self.object,merchant=merchant,
        session=session,containers=containers,loose=loose})
end
local function quote(adjust)
    if not active() or pending or not loaded then return nil end
    return I.RequiemEconomyTrade.quoteOwned(buying,selling,adjust)
end
local function visible(item,buy)
    if not buy then return carriedItem.visible(item) end
    return rules.valid(item) and item.count>0
        and (item.parentContainer==merchant or rules.ownedSource(item.parentContainer or item,merchant))
        and not (I.RequiemPotionNormalization and I.RequiemPotionNormalization.isPendingItem(item))
end
local function protected(item)
    return (I.RequiemBoundWeapons and I.RequiemBoundWeapons.isBoundWeapon(item))
        or (I.RequiemBoundArmor and I.RequiemBoundArmor.isBoundArmorItem(item))
        or (I.RequiemBoundShield and I.RequiemBoundShield.isBoundShieldItem(item))
end
local function hasBasket() return next(buying)~=nil or next(selling)~=nil end
local function allowance(item,buy,perks,stolen)
    if protected(item) then return 0 end
    local acquired=buy and perks.merchant and I.RequiemEconomyTrade.getMerchantAcquiredCount(merchant,item.recordId) or 0
    if not rules.allowed(item,merchant,buy,perks,stolen,acquired,self) then return 0 end
    if buy and not rules.normalGoods(item,merchant) then
        -- Timed buyback is a budget for the record across all merchant sources.
        for id,entry in pairs(buying) do
            if id~=item.id and rules.valid(entry.item) and entry.item.recordId==item.recordId then
                acquired=acquired-entry.count
            end
        end
        return math.max(0,math.min(item.count,acquired))
    end
    return item.count
end
local function prune(perks,stolen)
    local changed=false
    for _,bag in ipairs({buying,selling}) do
        for key,entry in pairs(bag) do
            if not visible(entry.item,bag==buying) or allowance(entry.item,bag==buying,perks,stolen)<entry.count then
                bag[key]=nil
                changed=true
            end
        end
    end
    if changed then quote();ui.showMessage(L('Changed')) end
    return changed
end
local function offerText()
    if awaitingFunds then return L('Confirming') end
    if pending then return L('Settling') end
    if not hasBasket() then return L('EmptyOffer') end
    local amount=quote() or 0
    return L(amount<0 and 'Pay' or 'Receive',{amount=math.abs(amount)})
end
local function rows(pane)
    if not active() or not loaded or not I.RequiemTheft then return {} end
    local account=I.RequiemEconomyTrade
    local perks=account.getOwnedPerks()
    local stolen=I.RequiemTheft.getStolenItems()
    if not pending then prune(perks,stolen) end
    local buy=pane=='buy'
    local result={}
    local function append(item,fromMerchant,count,entry,incoming)
        local direction=fromMerchant and 'buy' or 'sell'
        local offerCount=incoming and count or nil
        local subtitle=incoming and L('InBasket',{count=count}) or nil
        result[#result+1]={id=(incoming and 'offer.' or '')..direction..'.'..item.id,
            item=item,buy=fromMerchant,count=count,expected=item.count,session=session,entry=entry,
            offerCount=offerCount,offerOrder=incoming and entry.order or nil,subtitle=subtitle,
            detail=function()
                if not rules.valid(item) then return L('Changed') end
                local terms=L('Price',{price=account.quoteItem(merchant,item,1,fromMerchant)})
                if incoming then terms=terms..'\n'..subtitle end
                return terms..'\n'..catalog.detail(item)
            end}
    end
    local incoming=buy and selling or buying
    for _,entry in pairs(incoming) do
        if visible(entry.item,not buy) then append(entry.item,not buy,entry.count,entry,true) end
    end
    local outgoing=buy and buying or selling
    for _,item in ipairs(buy and stock or Actor.inventory(self):getAll()) do
        if visible(item,buy) then
            local maximum=allowance(item,buy,perks,stolen)
            local entry=outgoing[item.id]
            local remainder=maximum-(entry and entry.count or 0)
            if remainder>0 then append(item,buy,remainder,entry,false) end
        end
    end
    return result
end
local function changeLine(row,n)
    if pending or not active() or row.session~=session or not I.RequiemTheft or not visible(row.item,row.buy)
        or row.item.count~=row.expected or not rules.quantity(n) or n>row.count then return end
    local bag=row.buy and buying or selling
    local entry=bag[row.item.id]
    if entry~=row.entry then return end
    local count=(entry and entry.count or 0)+(row.offerCount and -n or n)
    local order=entry and entry.order
    if not row.offerCount then
        local maximum=allowance(row.item,row.buy,I.RequiemEconomyTrade.getOwnedPerks(),I.RequiemTheft.getStolenItems())
        if count>maximum then return end
        offerOrder=offerOrder+1
        order=offerOrder
    end
    bag[row.item.id]=count>0 and {item=row.item,count=count,order=order} or nil
    quote()
    sounds.play(row.item.recordId)
end
local function dispatch(data,balance,expectedGold)
    core.sendGlobalEvent('RequiemTradeCommit',{session=session,token=pending,player=self.object,
        merchant=merchant,buying=data.buying,selling=data.selling,balance=balance,perks=data.perks,
        confiscateOnly=data.confiscateOnly,expectedMerchantGold=expectedGold})
end
local function submit()
    if pending or not active() or not I.RequiemTheft or not hasBasket() then return end
    if prune(I.RequiemEconomyTrade.getOwnedPerks(),I.RequiemTheft.getStolenItems()) then return end
    local amount=quote() or 0
    if -amount>Actor.inventory(self):countOf('gold_001') then ui.showMessage(L('FundsPlayer'));return end
    serial=serial+1
    local data=I.RequiemEconomyTrade.submitOwned(serial)
    if not data then return end
    pending=serial
    if data.needsFundsConsent then
        local choice={token=pending,session=session,merchant=merchant,gold=Actor.getBarterGold(merchant)}
        awaitingFunds=choice
        local opened=view.confirm({title=L('FundsTitle'),
            message=L('FundsQuestion',{amount=data.balance,gold=choice.gold}),
            cancelLabel=L('CancelSale'),confirmLabel=L('SellForGold',{gold=choice.gold})},function()
            if awaitingFunds~=choice then return end
            if not active() or session~=choice.session or merchant~=choice.merchant then
                cancelFunds();ui.showMessage(L('Changed'));return
            end
            if Actor.getBarterGold(merchant)~=choice.gold then
                cancelFunds();ui.showMessage(L('FundsChanged'));return
            end
            if not I.RequiemEconomyTrade.resolveOwnedFunds(choice.token,true) then cancelFunds();return end
            awaitingFunds=nil
            dispatch(data,choice.gold,choice.gold)
        end,function() if awaitingFunds==choice then cancelFunds() end end)
        if not opened then cancelFunds() end
        return
    end
    dispatch(data,data.confiscateOnly and 0 or data.balance)
end
local function offerActions()
    local enabled=not pending and loaded and hasBasket()
    local result={{label=L('Offer'),width=2.4,enabled=enabled,run=submit}}
    if not I.RequiemEconomyTrade.canHaggleOwned() then return result end
    for _,n in ipairs({-1,1,-10,10}) do
        result[#result+1]={label=(n>0 and '+' or '')..n,enabled=enabled,run=function() quote(n) end}
    end
    result[#result+1]={label=L('Maximum'),width=1.25,enabled=enabled,run=function()
        local current=quote();if current then quote(Actor.getBarterGold(merchant)-current) end
    end}
    return result
end
local function actions(row)
    if not row or pending or not loaded or not rules.valid(row.item) then return {} end
    local label=row.offerCount and 'Return' or (row.buy and 'Buy' or 'Sell')
    return {{label=L(label),enabled=true,quantity=row.count,run=function(n) changeLine(row,n) end}}
end
view=require('scripts.Requiem.loadout_window_view').new{name='RequiemTrade',title=L('Trade'),
    panes={{id='sell',label=loadout('PlayerInventory')},{id='buy',label=function()
        return rules.valid(merchant) and merchant.type.record(merchant).name or L('MerchantInventory')
    end}},initialPane='buy',
    rows=rows,actions=actions,close=close,active=active,offerActions=offerActions,offerStatus=offerText,status=function()
        if not active() then return '' end
        return L('MerchantGold',{gold=Actor.getBarterGold(merchant)})
    end}
local function showTrade(target)
    target=target or merchant
    if not rules.merchant(self,target,nearby) then
        if rules.valid(target) and rules.shopClosed(target,nearby) then
            ui.showMessage(core.l10n('Requiem')(target.recordId=='arrille' and 'SeydaShopClosed' or 'TownShopClosed'))
        end
        if require('scripts.Requiem.guild_fence_rules').profile(target) then ui.showMessage(L('GuildReferralRequired'))end
        close();return
    end
    if not rules.same(merchant,target) then
        reset();merchant=target
        if not I.RequiemEconomyTrade.beginOwned(target) then merchant=nil;close();return end
        requestStock()
    end
    tradeVisible=true
    if not rules.same(maskedTarget,target) or I.UI.isWindowVisible('Inventory') then
        -- Reapply the current top mode with only Trade visible. OpenMW updates
        -- the existing Barter entry and calls show again with the same target.
        maskedTarget=target
        I.UI.addMode('Barter',{target=target,windows={'Trade'}})
    end
    if not view.isOpen() then view.show() end
end
local function hideTrade()
    tradeVisible=false
    if I.UI.getMode()=='Barter' then return end
    maskedTarget=nil
    if not merchant then return end
    for _,mode in ipairs(I.UI.modes) do
        if mode=='Barter' then
            if view.isOpen() then view.hide() end
            return
        end
    end
    reset()
end
local function register()
    if registered or not I.UI or I.InventoryExtender then return end
    I.UI.registerWindow('Trade',showTrade,hideTrade)
    registered=true
end
local function frame(dt)
    if not registered then
        register()
        if not registered then return end
    end
    if recovering then
        recovering=false
        core.sendGlobalEvent('RequiemTradeRecover',{player=self.object,token=pending})
    end
    if I.UI.getMode()~='Barter' then
        if merchant then hideTrade() end
        return
    end
    -- OpenMW calls hide just before show on a same-mode mask refresh. Keep
    -- the live selection unless Trade actually remained hidden afterwards.
    if not tradeVisible then
        maskedTarget=nil
        if view.isOpen() then view.hide() end
        return
    end
    if merchant and not active() then close();reset();return end
    if reopen and active() and not pending then
        reopen=false;loaded=false;stock={};buying={};selling={}
        if I.RequiemEconomyTrade.beginOwned(merchant) then requestStock() else close();return end
    end
    view.onFrame(dt)
end
return {
    engineHandlers={onInit=register,onFrame=frame,onKeyPress=view.onKeyPress,onMouseWheel=view.onMouseWheel,
        onSave=function()
            local receipt=pending
            if awaitingFunds then receipt=nil end
            return {serial=serial,pending=receipt}
        end,
        onLoad=function(data)
            awaitingFunds=nil
            reset();serial=data and data.serial or 0;pending=data and data.pending;recovering=pending~=nil
            register()
        end,onInactive=reset},
    eventHandlers={
        RequiemTradeStock=function(data)
            if merchant and rules.same(data.merchant,merchant) and data.session==session then
                stock=data.items;loaded=true;if view.isOpen() then view.refresh() end
            end
        end,
        RequiemTradeResult=function(data)
            if awaitingFunds or not pending or data.token~=pending then return end
            pending=nil
            if not data.ok then ui.showMessage(L(data.reason or 'Changed'))
            elseif active() then sounds.play('gold_001') end
            if active() and (data.ok or data.reason=='Property') then close()
            elseif merchant then reopen=true end
        end,
    },
}
