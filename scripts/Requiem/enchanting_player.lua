---@omw-context player
-- Morrowind Requiem v0.96z81o — unified Enchanting menu with hard fixed-size views:
-- Enchant / Recharge / Learn Enchantment with mutually filtered selectors.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local itemPicker = require('scripts.Requiem.item_picker_ui')
local uiStyle = require('scripts.Requiem.ui_style')
local catalog = require('scripts.Requiem.enchantment_catalog')
local itemOverrides = require('scripts.Requiem.enchanting_item_overrides')
local rules = require('scripts.Requiem.enchanting_rules')
local balance = require('scripts.Requiem.balance_config')
local servicePricing = require('scripts.Requiem.service_pricing')
local common = require('scripts.Requiem.guard_common')

local Actor, Item = types.Actor, types.Item
local Weapon, Armor, Clothing, Book = types.Weapon, types.Armor, types.Clothing, types.Book
local L = core.l10n('Requiem')
local TAG = '[Requiem:Enchanting]'
local UI_LAYER = 'Windows'
local VISIBLE_ROWS = 5
local SCROLLBAR_WIDTH = 22
local cfg = balance.enchantingMvp or {}

local known = {}
local element = nil
local ownsMode = false
local enchantKeyWasDown = false
local modeGuardUntil = 0
local view = 'main'
local section = 'item'
local scrollOffsets = {
    enchant={item=0,soul=0,effect=0},
    recharge={item=0,soul=0},
    disenchant={item=0},
}
local selectedEnchantItem = nil
local selectedEnchantSoul = nil
local selectedEnchantEffect = nil
local selectedEnchantEffect2 = nil
local selectedRechargeItem = nil
local selectedRechargeSoul = nil
local selectedDisenchantKey = nil
local preferredSoulGem = nil
local confirming = false
local pending = nil
local tokenSerial = 0
local observedWeaponKey = nil
local observedWeaponCharge = nil
local serviceMode = false
local serviceActor = nil

local function copyTable(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end

local function onSave()
    return { schema=2, known=copyTable(known) }
end

local function onLoad(data)
    enchantKeyWasDown=false
    modeGuardUntil=0
    observedWeaponKey=nil
    observedWeaponCharge=nil
    serviceMode=false
    serviceActor=nil
    known={}
    if type(data)=='table' and type(data.known)=='table' then
        for key,value in pairs(data.known) do
            if value==true and catalog.get(key) then known[tostring(key)]=true end
        end
    end
end

local function onInit()
    enchantKeyWasDown=false
    modeGuardUntil=0
    observedWeaponKey=nil
    observedWeaponCharge=nil
    serviceMode=false
    serviceActor=nil
    known={}
end

local function objKey(obj) return tostring(obj or '') end
local function fmt(v)
    v=tonumber(v) or 0
    if math.abs(v-math.floor(v+0.5))<0.01 then return tostring(math.floor(v+0.5)) end
    return string.format('%.1f',v)
end

local function enchantingPerkStatus()
    local perks = I.RequiemPerks
    if perks and type(perks.getEnchantingStatus) == 'function' then
        local ok, status = pcall(perks.getEnchantingStatus)
        if ok and type(status) == 'table' then return status end
    end
    return {
        fundamentals=false, experienced=false, expert=false, master=false,
        canEnchant=false, canRecharge=false, canDisenchant=false,
        maxSoulPower=0, maxEffects=1, skill=0, weaponChargeCostReduction=0,
    }
end

local function serviceEnchantingStatus()
    local ecfg = (((balance.perks or {}).enchanting) or {})
    return {
        fundamentals=true, experienced=true, expert=true, master=true,
        canEnchant=true, canRecharge=true, canDisenchant=false,
        maxSoulPower=tonumber((ecfg.master or {}).maxSoulPower) or 600,
        maxEffects=2, skill=100, weaponChargeCostReduction=0,
    }
end

local function activeEnchantingStatus()
    return serviceMode and serviceEnchantingStatus() or enchantingPerkStatus()
end

local function playerGold()
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    local ok, value = pcall(function() return inv:countOf('gold_001') end)
    return ok and math.max(0, math.floor(tonumber(value) or 0)) or 0
end

local function creationServiceValues(plan)
    local finalValue, enchantValue, baseValue = servicePricing.enchantingValue(plan)
    return finalValue, servicePricing.serviceCost(finalValue, 'enchanting'), enchantValue, baseValue
end

local function dualEffectMultiplier()
    return math.max(0.01, math.min(1.0,
        tonumber((((cfg.creation or {}).dualEffectPowerMultiplier))) or 0.60))
end

local function soulRequiredPerkName(power)
    local ecfg = (((balance.perks or {}).enchanting) or {})
    local defs = {
        { cap=tonumber((ecfg.fundamentals or {}).maxSoulPower) or 60, key='PerkEnchantingFundamentalsName' },
        { cap=tonumber((ecfg.experienced or {}).maxSoulPower) or 120, key='PerkEnchantingExperiencedName' },
        { cap=tonumber((ecfg.expert or {}).maxSoulPower) or 180, key='PerkEnchantingExpertName' },
        { cap=tonumber((ecfg.master or {}).maxSoulPower) or 600, key='PerkEnchantingMasterName' },
    }
    for _, def in ipairs(defs) do
        if (tonumber(power) or 0) <= def.cap + 1e-6 then return L(def.key) end
    end
    return L('PerkEnchantingMasterName')
end

local function showFundamentalsRequired()
    ui.showMessage(L('EnchantingRequiresFundamentals'))
end

local function selectedEffectKeys()
    local out={}
    if selectedEnchantEffect then out[#out+1]=selectedEnchantEffect end
    if selectedEnchantEffect2 and selectedEnchantEffect2~=selectedEnchantEffect then out[#out+1]=selectedEnchantEffect2 end
    return out
end

local function creationOptions(status)
    status = status or activeEnchantingStatus()
    return {
        maxSoulPower = tonumber(status.maxSoulPower) or 0,
        allowDual = status.master == true and (tonumber(status.maxEffects) or 1) >= 2,
        dualMultiplier = dualEffectMultiplier(),
    }
end

local function effectDisplayName(key)
    local def=catalog.get(key)
    return def and L(def.nameKey) or tostring(key or '?')
end

local function effectIcon(key)
    local rec=rules.effectRecord(key)
    return rec and rec.icon or nil
end

local function recordAndKind(item)
    return rules.recordAndKind(item)
end

local function enchantmentRecord(enchantId)
    enchantId=tostring(enchantId or '')
    if enchantId=='' then return nil end
    local ok,rec=pcall(function() return core.magic.enchantments.records[enchantId] end)
    return ok and rec or nil
end

local function text(label,width,header,height,align)
    return {
        type=ui.TYPE.Text,
        template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={
            text=tostring(label or ''),autoSize=width==nil,
            size=width and util.vector2(width,height or 28) or nil,
            textSize=header and 18 or 15,
            textAlignH=align or ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,
        },
    }
end

local function button(label,fn,width,height)
    return {
        type=ui.TYPE.Text,template=I.MWUI.templates.textHeader,
        props={text=tostring(label or ''),autoSize=false,size=util.vector2(width or 130,height or 30),textSize=15,
            textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center},
        events={mouseClick=async:callback(function() if fn then fn() end; return false end)},
    }
end

local function fixedFlex(content,width,height,horizontal,gap,align,arrange)
    return {
        type=ui.TYPE.Flex,
        props={autoSize=false,horizontal=horizontal==true,gap=gap or 0,size=util.vector2(width,height),
            align=align or ui.ALIGNMENT.Start,arrange=arrange or ui.ALIGNMENT.Start},
        content=ui.content(content),
    }
end

local rebuild

local function destroyUi()
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    if ownsMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode,'Interface') end
    ownsMode=false
    pending=nil
    confirming=false
end

local function windowLayout(content,width,height)
    return itemPicker.fixedWindow(content,width or 706,height or 700,{layer=UI_LAYER})
end

local function goMain()
    view='main'; section='item'; confirming=false; pending=nil; rebuild()
end

local function setView(nextView)
    view=nextView
    confirming=false
    pending=nil
    if nextView=='enchant' then
        section='item'
        if not selectedEnchantSoul and preferredSoulGem and preferredSoulGem:isValid() then
            local preferred=rules.soulInfo(preferredSoulGem)
            local status=enchantingPerkStatus()
            if preferred and status.canEnchant==true and preferred.power<=(tonumber(status.maxSoulPower) or 0)+1e-6 then
                selectedEnchantSoul=preferredSoulGem
            end
        end
    elseif nextView=='recharge' then
        section='item'
        if not selectedRechargeSoul and preferredSoulGem and preferredSoulGem:isValid() and rules.soulInfo(preferredSoulGem) then
            selectedRechargeSoul=preferredSoulGem
        end
    elseif nextView=='disenchant' then
        section='item'
    end
    rebuild()
end

local function sectionNav(order,labels)
    local index=1
    for i,k in ipairs(order) do if k==section then index=i; break end end
    local function step(delta)
        index=index+delta
        if index<1 then index=#order elseif index>#order then index=1 end
        section=order[index]
        rebuild()
    end
    return fixedFlex({
        button('<',function() step(-1) end,50,28),
        text(labels[section] or section,530,true,28,ui.ALIGNMENT.Center),
        button('>',function() step(1) end,50,28),
    },650,28,true,10,ui.ALIGNMENT.Center)
end

local function getOffset(v,s)
    return ((scrollOffsets[v] or {})[s]) or 0
end
local function setOffset(v,s,value,maxOffset)
    local nextOffset=math.max(0,math.min(math.floor(tonumber(value) or 0),math.max(0,tonumber(maxOffset) or 0)))
    scrollOffsets[v]=scrollOffsets[v] or {}
    if scrollOffsets[v][s]~=nextOffset then scrollOffsets[v][s]=nextOffset; rebuild() end
end

local function listBlock(rows,renderRow,v,s,emptyText)
    local maxOffset=math.max(0,#rows-VISIBLE_ROWS)
    local offset=math.max(0,math.min(getOffset(v,s),maxOffset))
    scrollOffsets[v][s]=offset
    local first=offset+1
    local last=math.min(#rows,first+VISIBLE_ROWS-1)
    local content={}
    if #rows==0 then
        content[#content+1]=text(emptyText or L('EnchantingNoCompatibleEntries'),620,false,70,ui.ALIGNMENT.Center)
    else
        for i=first,last do content[#content+1]=renderRow(rows[i]) end
    end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(620,244)},content=ui.content(content)}
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#rows,visibleRows=VISIBLE_ROWS,offset=offset,maxOffset=maxOffset,width=SCROLLBAR_WIDTH,height=244,
        onOffsetChanged=function(value) setOffset(v,s,value,maxOffset) end,
    }
    local range=#rows>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#rows)) or '0 / 0'
    -- Keep the list and its range counter in one vertical Flex.  Putting them
    -- as sibling children of a plain Container leaves both at (0, 0), so the
    -- counter's invisible hit-area overlaps the top of the first row and
    -- steals mouseMove events from its tooltip/click target.
    local body=fixedFlex({listRows,scrollbar},650,244,true,8,ui.ALIGNMENT.Start)
    local counter=fixedFlex({text(range,650,false,24,ui.ALIGNMENT.Center)},650,24,true,0,ui.ALIGNMENT.Center)
    return itemPicker.area({
        fixedFlex({body,counter},650,272,false,4,ui.ALIGNMENT.Start),
    },666,286,{padding={left=8,right=8,top=7,bottom=7}})
end

local function inventoryObjects()
    local inv=Actor.inventory(self)
    return inv and inv:getAll() or {}
end

local function soulRows()
    local out={}
    for _,item in ipairs(inventoryObjects()) do
        local info=rules.soulInfo(item)
        if info then out[#out+1]=info end
    end
    table.sort(out,function(a,b)
        if a.power~=b.power then return a.power<b.power end
        return string.lower(tostring(a.record.name or a.recordId))<string.lower(tostring(b.record.name or b.recordId))
    end)
    return out
end

local function enchantItemRows()
    local out={}
    for _,item in ipairs(inventoryObjects()) do
        local ok,_,rec,kind=rules.canEnchantItem(item)
        if ok
            and (not selectedEnchantEffect or rules.effectCompatible(selectedEnchantEffect,kind))
            and (not selectedEnchantEffect2 or rules.effectCompatible(selectedEnchantEffect2,kind))
        then
            out[#out+1]={item=item,record=rec,kind=kind,capacity=tonumber(rec.enchantCapacity) or 0}
        end
    end
    table.sort(out,function(a,b) return string.lower(tostring(a.record.name or a.item.recordId))<string.lower(tostring(b.record.name or b.item.recordId)) end)
    return out
end

local function effectRows()
    local selectedKind=nil
    if selectedEnchantItem and selectedEnchantItem:isValid() then
        local ok,_,_,kind=rules.canEnchantItem(selectedEnchantItem)
        if ok then selectedKind=kind end
    end
    local out={}
    if serviceMode then
        for key, def in pairs(catalog.entries or {}) do
            if catalog.isLearnable(key) then
                local rec=rules.effectRecord(key)
                if rec then
                    local compatible = not selectedKind or rules.effectCompatible(key,selectedKind)
                    out[#out+1]={key=key,def=def,record=rec,icon=rec.icon,compatible=compatible}
                end
            end
        end
    else
        for key,value in pairs(known) do
            if value==true and catalog.isLearnable(key) then
                local rec=rules.effectRecord(key)
                if rec then
                    local compatible = not selectedKind or rules.effectCompatible(key,selectedKind)
                    out[#out+1]={key=key,def=catalog.get(key),record=rec,icon=rec.icon,compatible=compatible}
                end
            end
        end
    end
    table.sort(out,function(a,b)
        if a.compatible~=b.compatible then return a.compatible==true end
        return string.lower(effectDisplayName(a.key))<string.lower(effectDisplayName(b.key))
    end)
    return out
end

local function rechargeItemRows()
    local out={}
    for _,item in ipairs(inventoryObjects()) do
        local info=rules.rechargeInfo(item)
        if info and info.missingCharge>0.001 then out[#out+1]=info end
    end
    table.sort(out,function(a,b) return string.lower(tostring(a.record.name or a.item.recordId))<string.lower(tostring(b.record.name or b.item.recordId)) end)
    return out
end

local function soulTooltip(info)
    return itemPicker.itemTooltipSpec(info.item,{rows={
        {label=L('EnchantingSoulContained'),value=info.soulName},
        {label=L('EnchantingSoulPower'),value=fmt(info.power)},
    },width=430})
end

local function effectTooltip(row)
    local apply={}
    if row.def.applyTo and row.def.applyTo.weapon then apply[#apply+1]=L('EnchantingCompatWeapons') end
    if row.def.applyTo and row.def.applyTo.armor then apply[#apply+1]=L('EnchantingCompatArmor') end
    if row.def.applyTo and row.def.applyTo.clothing then apply[#apply+1]=L('EnchantingCompatClothing') end
    return {title=effectDisplayName(row.key),icon=row.icon,rows={{label=L('EnchantingCompatibleWith'),value=table.concat(apply,', ')}},width=410}
end

local function sanitizeEnchantSelection()
    local status=activeEnchantingStatus()
    if status.master~=true or (tonumber(status.maxEffects) or 1)<2 then selectedEnchantEffect2=nil end
    if selectedEnchantEffect2==selectedEnchantEffect then selectedEnchantEffect2=nil end

    if selectedEnchantItem then
        local ok,_,_,kind=rules.canEnchantItem(selectedEnchantItem)
        if not ok then
            selectedEnchantItem=nil
        else
            if selectedEnchantEffect and not rules.effectCompatible(selectedEnchantEffect,kind) then selectedEnchantEffect=nil end
            if selectedEnchantEffect2 and not rules.effectCompatible(selectedEnchantEffect2,kind) then selectedEnchantEffect2=nil end
        end
    end
    if selectedEnchantSoul then
        local soul=selectedEnchantSoul:isValid() and rules.soulInfo(selectedEnchantSoul) or nil
        if not soul or soul.power>(tonumber(status.maxSoulPower) or 0)+1e-6 then selectedEnchantSoul=nil end
    end
    if not serviceMode then
        if selectedEnchantEffect and known[selectedEnchantEffect]~=true then selectedEnchantEffect=nil end
        if selectedEnchantEffect2 and known[selectedEnchantEffect2]~=true then selectedEnchantEffect2=nil end
    end
    if not selectedEnchantEffect and selectedEnchantEffect2 then
        selectedEnchantEffect=selectedEnchantEffect2
        selectedEnchantEffect2=nil
    end
end

local function resultName(plan)
    local names={}
    for _,effectPlan in ipairs(plan.effects or {}) do names[#names+1]=effectDisplayName(effectPlan.effectKey) end
    return L('EnchantingResultName',{item=tostring(plan.record.name or plan.itemRecordId),effect=table.concat(names,' + ')})
end

local function effectPlanDetail(effectPlan,trigger)
    local pieces={}
    if effectPlan.effectRecord.hasMagnitude==true then pieces[#pieces+1]=L('EnchantingMagnitude',{value=fmt(effectPlan.magnitude)}) end
    if effectPlan.effectRecord.hasDuration==true and effectPlan.duration>0 then pieces[#pieces+1]=L('EnchantingDuration',{value=fmt(effectPlan.duration)}) end
    pieces[#pieces+1]=trigger=='strike' and L('EnchantingTriggerStrike') or L('EnchantingTriggerConstant')
    return table.concat(pieces,' · ')
end

local function planDetail(plan)
    local pieces={}
    for _,effectPlan in ipairs(plan.effects or {}) do
        pieces[#pieces+1]=effectDisplayName(effectPlan.effectKey)..': '..effectPlanDetail(effectPlan,plan.trigger)
    end
    return table.concat(pieces,' | ')
end

local function requestCreate()
    if pending then return end
    sanitizeEnchantSelection()
    local status=activeEnchantingStatus()
    if status.canEnchant~=true then showFundamentalsRequired(); return end
    local options=creationOptions(status)
    local keys=selectedEffectKeys()
    local plan=rules.creationPlan(selectedEnchantItem,selectedEnchantSoul,keys,options)
    if not plan then return end
    local serviceCost = 0
    if serviceMode then
        local _resultValue
        _resultValue, serviceCost = creationServiceValues(plan)
        if playerGold() < serviceCost then ui.showMessage(L('NpcServiceNotEnoughGold')); return end
    end
    tokenSerial=tokenSerial+1
    pending={kind='create',token=tokenSerial,serviceMode=serviceMode,serviceCost=serviceCost}
    core.sendGlobalEvent('RequiemEnchantingCreate',{
        actor=self,item=selectedEnchantItem,soulGem=selectedEnchantSoul,effectKeys=keys,token=tokenSerial,
        hasFundamentals=true,maxSoulPower=options.maxSoulPower,allowDual=options.allowDual,dualMultiplier=options.dualMultiplier,
        serviceMode=serviceMode, serviceActor=serviceActor,
    })
    rebuild()
end

local function chooseEnchantEffect(key)
    key=tostring(key or '')
    if key=='' then return end
    local status=activeEnchantingStatus()
    if selectedEnchantEffect==key then
        selectedEnchantEffect=selectedEnchantEffect2
        selectedEnchantEffect2=nil
    elseif selectedEnchantEffect2==key then
        selectedEnchantEffect2=nil
    elseif not selectedEnchantEffect then
        selectedEnchantEffect=key
    elseif status.master==true and (tonumber(status.maxEffects) or 1)>=2 then
        selectedEnchantEffect2=key
    else
        selectedEnchantEffect=key
        selectedEnchantEffect2=nil
    end
    sanitizeEnchantSelection()
    rebuild()
end

local function creationReasonText(reason,status,soul)
    status=status or enchantingPerkStatus()
    if reason=='perk-required' then return L('EnchantingRequiresFundamentals') end
    if reason=='soul-too-strong' and soul then
        return L('EnchantingSoulTooStrong',{
            power=fmt(soul.power), cap=fmt(status.maxSoulPower),
            perk=soulRequiredPerkName(soul.power),
        })
    end
    if reason=='dual-effect-locked' then return L('EnchantingDualLocked') end
    return tostring(reason or '?')
end

local function buildEnchant()
    sanitizeEnchantSelection()
    local status=activeEnchantingStatus()
    if status.canEnchant~=true then
        local footer=fixedFlex({button(L('EnchantingBack'),goMain,110,30),text('',180,false,30),button(L('EnchantingClose'),destroyUi,110,30)},650,32,true,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)
        return windowLayout({
            text(L('EnchantingCreateTitle'),nil,true),
            text(L('EnchantingCreateSubtitle'),666,false),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),620,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingFundamentalsHint'),620,false,80,ui.ALIGNMENT.Center),
            },620,180,false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},666,220,{padding={left=8,right=8,top=10,bottom=10}}),
            footer,
        },706,700)
    end

    local labels={item=L('EnchantingSectionItem'),soul=L('EnchantingSectionSoul'),effect=L('EnchantingSectionEffect')}
    local nav=sectionNav({'item','soul','effect'},labels)
    local block
    if section=='item' then
        local rows=enchantItemRows()
        block=listBlock(rows,function(row)
            return itemPicker.itemRow {width=620,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.item.recordId),
                detail=L('EnchantingItemCapacity',{value=fmt(row.capacity)}),selected=objKey(row.item)==objKey(selectedEnchantItem),item=row.item,
                tooltipKey='enchant-item|'..objKey(row.item),tooltipSpec=function() return itemPicker.itemTooltipSpec(row.item,{rows={{label=L('EnchantingItemCapacityLabel'),value=fmt(row.capacity)}},width=430}) end,
                onClick=function()
                    if objKey(selectedEnchantItem)==objKey(row.item) then selectedEnchantItem=nil else selectedEnchantItem=row.item end
                    sanitizeEnchantSelection(); rebuild()
                end}
        end,'enchant','item',L('EnchantingNoBlankItems'))
    elseif section=='soul' then
        local rows=soulRows()
        table.sort(rows,function(a,b)
            local aAllowed=(tonumber(a.power) or 0)<=((tonumber(status.maxSoulPower) or 0)+1e-6)
            local bAllowed=(tonumber(b.power) or 0)<=((tonumber(status.maxSoulPower) or 0)+1e-6)
            if aAllowed~=bAllowed then return aAllowed end
            if a.power~=b.power then return a.power<b.power end
            return string.lower(tostring(a.record.name or a.recordId))<string.lower(tostring(b.record.name or b.recordId))
        end)
        block=listBlock(rows,function(row)
            local allowed=(tonumber(row.power) or 0)<=((tonumber(status.maxSoulPower) or 0)+1e-6)
            local detail=row.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(row.power)})
            if not allowed then
                detail=detail..' · '..L('EnchantingSoulLockedShort',{perk=soulRequiredPerkName(row.power)})
            end
            return itemPicker.itemRow {width=620,height=46,icon=row.record.icon,iconSize=38,
                title=tostring(row.record.name or row.recordId),detail=detail,
                disabled=not allowed,
                selected=allowed and objKey(row.item)==objKey(selectedEnchantSoul),item=row.item,tooltipKey='enchant-soul|'..objKey(row.item),tooltipSpec=function() return soulTooltip(row) end,
                onClick=function()
                    if not allowed then
                        ui.showMessage(L('EnchantingSoulTooStrong',{power=fmt(row.power),cap=fmt(status.maxSoulPower),perk=soulRequiredPerkName(row.power)}))
                        return
                    end
                    if objKey(selectedEnchantSoul)==objKey(row.item) then
                        selectedEnchantSoul=nil
                        if objKey(preferredSoulGem)==objKey(row.item) then preferredSoulGem=nil end
                    else
                        selectedEnchantSoul=row.item
                        preferredSoulGem=row.item
                    end
                    rebuild()
                end}
        end,'enchant','soul',L('EnchantingNoFilledSoulGems'))
    else
        local rows=effectRows()
        block=listBlock(rows,function(row)
            local kindText=''
            if row.compatible==false then
                kindText=L('EnchantingEffectIncompatible')
            elseif selectedEnchantItem then
                local _,_,_,k=rules.canEnchantItem(selectedEnchantItem)
                kindText=k=='weapon' and L('EnchantingTriggerStrike') or L('EnchantingTriggerConstant')
            end
            if row.key==selectedEnchantEffect then kindText=(kindText~='' and kindText..' · ' or '')..L('EnchantingEffectSlotOne') end
            if row.key==selectedEnchantEffect2 then kindText=(kindText~='' and kindText..' · ' or '')..L('EnchantingEffectSlotTwo') end
            return itemPicker.itemRow {width=620,height=46,icon=row.icon,iconSize=38,title=effectDisplayName(row.key),detail=kindText,
                disabled=row.compatible==false,
                selected=row.compatible~=false and (row.key==selectedEnchantEffect or row.key==selectedEnchantEffect2),tooltipKey='enchant-effect|'..row.key,tooltipSpec=function() return effectTooltip(row) end,
                onClick=function()
                    if row.compatible==false then ui.showMessage(L('EnchantingEffectIncompatible')); return end
                    chooseEnchantEffect(row.key)
                end}
        end,'enchant','effect',L('EnchantingNoKnownCompatibleEffects'))
    end

    local summary={text(L('EnchantingSelectionHeader'),650,true,22)}
    local itemRec=selectedEnchantItem and selectedEnchantItem:isValid() and select(1,recordAndKind(selectedEnchantItem)) or nil
    local soul=selectedEnchantSoul and rules.soulInfo(selectedEnchantSoul) or nil
    summary[#summary+1]=itemPicker.itemRow {width=650,height=38,icon=itemRec and itemRec.icon or nil,iconSize=30,
        title=L('EnchantingSummaryItem',{value=itemRec and tostring(itemRec.name or selectedEnchantItem.recordId) or L('EnchantingNotSelected')}),
        detail=itemRec and L('EnchantingItemCapacity',{value=fmt(itemRec.enchantCapacity)}) or '',selected=false}
    summary[#summary+1]=itemPicker.itemRow {width=650,height=38,icon=soul and soul.record.icon or nil,iconSize=30,
        title=L('EnchantingSummarySoul',{value=soul and tostring(soul.record.name or soul.recordId) or L('EnchantingNotSelected')}),
        detail=soul and (soul.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(soul.power)})) or '',selected=false}
    summary[#summary+1]=itemPicker.itemRow {width=650,height=38,icon=selectedEnchantEffect and effectIcon(selectedEnchantEffect) or nil,iconSize=30,
        title=L('EnchantingSummaryEffect',{value=selectedEnchantEffect and effectDisplayName(selectedEnchantEffect) or L('EnchantingNotSelected')}),selected=false}
    local secondTitle
    if status.master==true then
        secondTitle=L('EnchantingSummaryEffect2',{value=selectedEnchantEffect2 and effectDisplayName(selectedEnchantEffect2) or L('EnchantingNotSelected')})
    else
        secondTitle=L('EnchantingSummaryEffect2',{value=L('EnchantingSecondEffectRequiresMaster')})
    end
    summary[#summary+1]=itemPicker.itemRow {width=650,height=38,icon=selectedEnchantEffect2 and effectIcon(selectedEnchantEffect2) or nil,iconSize=30,
        title=secondTitle,
        detail=status.master==true and L('EnchantingDualRule',{percent=math.floor(dualEffectMultiplier()*100+0.5)}) or '',selected=false}

    local options=creationOptions(status)
    local keys=selectedEffectKeys()
    local plan,planReason=rules.creationPlan(selectedEnchantItem,selectedEnchantSoul,keys,options)
    if plan then
        summary[#summary+1]=text(L('EnchantingResultHeader'),650,true,22)
        local tooltipRows={}
        for _,effectPlan in ipairs(plan.effects or {}) do
            tooltipRows[#tooltipRows+1]={label=effectDisplayName(effectPlan.effectKey),value=effectPlanDetail(effectPlan,plan.trigger),icon=effectIcon(effectPlan.effectKey)}
        end
        tooltipRows[#tooltipRows+1]={label=L('EnchantingBudget'),value=fmt(plan.budget)}
        local resultSpec=itemPicker.itemTooltipSpec(plan.item,{title=resultName(plan),rows=tooltipRows,width=480})
        resultSpec.icon=plan.record.icon or resultSpec.icon
        summary[#summary+1]=itemPicker.resultCard(resultSpec,{width=650,height=54,leftWidth=300,detail=planDetail(plan)})
        if serviceMode then
            local finalValue, serviceCost = creationServiceValues(plan)
            summary[#summary+1]=text(L('NpcServiceResultValue',{value=tostring(finalValue)})..' · '..L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),650,false,24,ui.ALIGNMENT.Center)
        end
    elseif selectedEnchantItem and selectedEnchantSoul and #keys>0 then
        summary[#summary+1]=text(L('EnchantingPlanInvalid',{reason=creationReasonText(planReason,status,soul)}),650,false,28,ui.ALIGNMENT.Center)
    end
    local resultBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(summary)}},666,260,{padding={left=8,right=8,top=6,bottom=6},alpha=0.30})

    local footer=fixedFlex({
        button(L('EnchantingBack'),goMain,110,30),
        plan and button(pending and L('EnchantingPendingCreate') or L('EnchantingCreateButton'),pending and nil or requestCreate,180,30) or text('',180,false,30),
        button(L('EnchantingClose'),destroyUi,110,30),
    },650,32,true,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)

    return windowLayout({
        text(L('EnchantingCreateTitle'),nil,true),
        text(L('EnchantingCreateSubtitle'),666,false),
        nav,block,resultBlock,footer,
    },706,740)
end

local function sanitizeRechargeSelection()
    if selectedRechargeItem then
        local info=rules.rechargeInfo(selectedRechargeItem)
        if not info or info.missingCharge<=0.001 then selectedRechargeItem=nil end
    end
    if selectedRechargeSoul and (not selectedRechargeSoul:isValid() or not rules.soulInfo(selectedRechargeSoul)) then selectedRechargeSoul=nil end
end

local function requestRecharge()
    if pending then return end
    local status=activeEnchantingStatus()
    if status.canRecharge~=true then showFundamentalsRequired(); return end
    sanitizeRechargeSelection()
    local plan=rules.rechargePlan(selectedRechargeItem,selectedRechargeSoul)
    if not plan then return end
    local serviceCost = serviceMode and servicePricing.enchantingRechargeCost(plan) or 0
    if serviceMode and playerGold() < serviceCost then ui.showMessage(L('NpcServiceNotEnoughGold')); return end
    tokenSerial=tokenSerial+1
    pending={kind='recharge',token=tokenSerial,serviceMode=serviceMode,serviceCost=serviceCost}
    core.sendGlobalEvent('RequiemEnchantingRecharge',{
        actor=self,item=selectedRechargeItem,soulGem=selectedRechargeSoul,token=tokenSerial,hasFundamentals=true,
        serviceMode=serviceMode, serviceActor=serviceActor,
    })
    rebuild()
end

local function buildRecharge()
    sanitizeRechargeSelection()
    local status=activeEnchantingStatus()
    if status.canRecharge~=true then
        local footer=fixedFlex({button(L('EnchantingBack'),goMain,110,30),text('',180,false,30),button(L('EnchantingClose'),destroyUi,110,30)},650,32,true,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)
        return windowLayout({
            text(L('EnchantingRechargeTitle'),nil,true),
            text(L('EnchantingRechargeSubtitle'),666,false),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),620,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingRechargeFundamentalsHint'),620,false,80,ui.ALIGNMENT.Center),
            },620,180,false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},666,220,{padding={left=8,right=8,top=10,bottom=10}}),
            footer,
        },706,610)
    end
    local nav=sectionNav({'item','soul'},{item=L('EnchantingSectionRechargeItem'),soul=L('EnchantingSectionSoul')})
    local block
    if section=='item' then
        local rows=rechargeItemRows()
        block=listBlock(rows,function(row)
            return itemPicker.itemRow {width=620,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.item.recordId),
                detail=L('EnchantingChargeLine',{current=fmt(row.currentCharge),max=fmt(row.maxCharge)}),selected=objKey(row.item)==objKey(selectedRechargeItem),item=row.item,
                tooltipKey='recharge-item|'..objKey(row.item),tooltipSpec=function() return itemPicker.itemTooltipSpec(row.item,{rows={{label=L('EnchantingCharge'),value=fmt(row.currentCharge)..' / '..fmt(row.maxCharge)}},width=430}) end,
                onClick=function() selectedRechargeItem=row.item; rebuild() end}
        end,'recharge','item',L('EnchantingNoRechargeItems'))
    else
        local rows=soulRows()
        block=listBlock(rows,function(row)
            return itemPicker.itemRow {width=620,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.recordId),
                detail=row.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(row.power)}),selected=objKey(row.item)==objKey(selectedRechargeSoul),item=row.item,
                tooltipKey='recharge-soul|'..objKey(row.item),tooltipSpec=function() return soulTooltip(row) end,
                onClick=function() selectedRechargeSoul=row.item; preferredSoulGem=row.item; rebuild() end}
        end,'recharge','soul',L('EnchantingNoFilledSoulGems'))
    end

    local summary={text(L('EnchantingSelectionHeader'),650,true,22)}
    local info=selectedRechargeItem and rules.rechargeInfo(selectedRechargeItem) or nil
    local soul=selectedRechargeSoul and rules.soulInfo(selectedRechargeSoul) or nil
    summary[#summary+1]=itemPicker.itemRow {width=650,height=42,icon=info and info.record.icon or nil,iconSize=32,
        title=L('EnchantingSummaryItem',{value=info and tostring(info.record.name or info.item.recordId) or L('EnchantingNotSelected')}),
        detail=info and L('EnchantingChargeLine',{current=fmt(info.currentCharge),max=fmt(info.maxCharge)}) or '',selected=false}
    summary[#summary+1]=itemPicker.itemRow {width=650,height=42,icon=soul and soul.record.icon or nil,iconSize=32,
        title=L('EnchantingSummarySoul',{value=soul and tostring(soul.record.name or soul.recordId) or L('EnchantingNotSelected')}),
        detail=soul and (soul.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(soul.power)})) or '',selected=false}
    if serviceMode and info then
        local serviceCost=servicePricing.enchantingRechargeCost(info)
        summary[#summary+1]=text(L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),650,false,24,ui.ALIGNMENT.Center)
    end
    local plan=rules.rechargePlan(selectedRechargeItem,selectedRechargeSoul)
    if plan then
        summary[#summary+1]=text(L('EnchantingRechargeResult',{current=fmt(plan.currentCharge),result=fmt(plan.resultCharge),max=fmt(plan.maxCharge)}),650,true,30,ui.ALIGNMENT.Center)
    end
    local resultBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(summary)}},666,136,{padding={left=8,right=8,top=6,bottom=6}})
    local footer=fixedFlex({button(L('EnchantingBack'),goMain,110,30),plan and button(pending and L('EnchantingPendingRecharge') or L('EnchantingRechargeButton'),pending and nil or requestRecharge,180,30) or text('',180,false,30),button(L('EnchantingClose'),destroyUi,110,30)},650,32,true,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)
    return windowLayout({text(L('EnchantingRechargeTitle'),nil,true),text(L('EnchantingRechargeSubtitle'),666,false),nav,block,resultBlock,footer},706,610)
end

-- Disenchanting ----------------------------------------------------------------
local function analyseItem(item)
    local rec,kind=recordAndKind(item)
    if not rec then return nil end
    local enchantId=tostring(rec.enchant or '')
    if enchantId=='' then return nil end
    local enchant=enchantmentRecord(enchantId)
    if not enchant then return {item=item,record=rec,kind=kind,recordId=tostring(item.recordId or rec.id or ''),enchantId=enchantId,allowed=false,reason='missing-enchantment',teaches={},recognized={}} end
    local recordId=tostring(item.recordId or rec.id or '')
    local policy=itemOverrides.defaultPolicy(recordId,rec)
    local recognized,unique,seen={}, {}, {}
    local removed,unsupported=0,0
    for _,effect in ipairs(enchant.effects or {}) do
        local def,key,status=catalog.resolveEffect(effect)
        if def and key then
            if not seen[key] then
                seen[key]=true
                if def.policy=='learnable' then recognized[#recognized+1]=key elseif def.policy=='unique' then unique[#unique+1]=key end
            end
        elseif status=='removed' then removed=removed+1
        else
            unsupported=unsupported+1
            if cfg.debugLogging==true then local effectId='?'; pcall(function() effectId=tostring(effect.id or '?') end); if requiemDebugEnabled() then print(string.format('%s UNSUPPORTED EFFECT | record=%s | enchant=%s | effect=%s',TAG,recordId,enchantId,effectId)) end end
        end
    end
    local teaches={}
    if policy and policy.teaches then
        if type(policy.teaches)=='table' then for _,key in ipairs(policy.teaches) do if catalog.isLearnable(key) then teaches[#teaches+1]=key end end
        elseif catalog.isLearnable(policy.teaches) then teaches[1]=tostring(policy.teaches) end
    elseif #recognized==1 then teaches[1]=recognized[1] end
    local allowed,reason=true,'ok'
    if policy and policy.disenchantable==false then allowed=false;reason=policy.reason or 'item-blocked'
    elseif #unique>0 then allowed=false;reason='unique-effect'
    elseif #recognized==0 then allowed=false;reason=removed>0 and 'removed-effect' or 'unsupported-effect'
    elseif #recognized>1 and not (policy and policy.teaches) then allowed=false;reason='ambiguous-multi-effect'
    elseif #teaches==0 then allowed=false;reason='no-teach-rule' end
    local allKnown=#teaches>0
    for _,key in ipairs(teaches) do if known[key]~=true then allKnown=false;break end end
    if allowed and allKnown then allowed=false;reason='already-known' end
    return {item=item,record=rec,kind=kind,recordId=recordId,enchantId=enchantId,enchant=enchant,allowed=allowed,reason=reason,teaches=teaches,recognized=recognized,unique=unique,removed=removed,unsupported=unsupported}
end

local function disenchantRows()
    local out={}
    for _,item in ipairs(inventoryObjects()) do local row=analyseItem(item);if row then out[#out+1]=row end end
    table.sort(out,function(a,b) if a.allowed~=b.allowed then return a.allowed end return string.lower(tostring(a.record.name or a.recordId))<string.lower(tostring(b.record.name or b.recordId)) end)
    return out
end
local function rowKey(row) return objKey(row and row.item) end
local function reasonText(row)
    local r=row and row.reason or 'unsupported-effect'
    if r=='ok' then return L('EnchantingStatusCanLearn') end
    if r=='already-known' then return L('EnchantingStatusKnown') end
    if r=='unique-effect' then return L('EnchantingStatusUnique') end
    if r=='script-sensitive' or r=='unique-or-quest-id' or r=='item-blocked' then return L('EnchantingStatusSpecialItem') end
    if r=='ambiguous-multi-effect' then return L('EnchantingStatusAmbiguous') end
    if r=='removed-effect' then return L('EnchantingStatusRemoved') end
    return L('EnchantingStatusUnsupported')
end
local function learnedListText(keys) local names={};for _,key in ipairs(keys or {}) do names[#names+1]=effectDisplayName(key) end;return table.concat(names,', ') end
local function tooltipForDisenchant(row)
    return itemPicker.itemTooltipSpec(row.item,{title=tostring(row.record.name or row.recordId),icon=row.record.icon,rows={{label=L('EnchantingTooltipResult'),value=#row.teaches>0 and learnedListText(row.teaches) or reasonText(row)},{label=L('EnchantingTooltipStatus'),value=reasonText(row)}},width=430})
end
local function requestDisenchant(row)
    if pending or not row or not row.allowed or #row.teaches==0 then return end
    local status=activeEnchantingStatus()
    if status.canDisenchant~=true then showFundamentalsRequired(); return end
    tokenSerial=tokenSerial+1
    pending={kind='disenchant',token=tokenSerial,objectKey=rowKey(row),teaches=row.teaches}
    confirming=false
    core.sendGlobalEvent('RequiemEnchantingDisenchant',{
        actor=self,item=row.item,token=tokenSerial,recordId=row.recordId,enchantId=row.enchantId,teaches=row.teaches,
        hasFundamentals=true,
    })
    rebuild()
end

local function buildDisenchant()
    local status=activeEnchantingStatus()
    if status.canDisenchant~=true then
        local footer=fixedFlex({button(L('EnchantingBack'),goMain,110,30),text('',180,false,30),button(L('EnchantingClose'),destroyUi,110,30)},650,32,true,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)
        return windowLayout({
            text(L('EnchantingDisenchantTitle'),nil,true),
            text(L('EnchantingDisenchantSubtitle'),666,false),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),620,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingDisenchantFundamentalsHint'),620,false,80,ui.ALIGNMENT.Center),
            },620,180,false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},666,220,{padding={left=8,right=8,top=10,bottom=10}}),
            footer,
        },706,570)
    end
    local rows=disenchantRows()
    local selected=nil
    for _,row in ipairs(rows) do if rowKey(row)==tostring(selectedDisenchantKey or '') then selected=row;break end end
    if not selected and rows[1] then selected=rows[1];selectedDisenchantKey=rowKey(selected) end
    local block=listBlock(rows,function(row)
        local count=tonumber(row.item.count) or 1
        return itemPicker.itemRow {width=620,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.recordId),detail=reasonText(row),rightText=count>1 and ('x'..tostring(count)) or '',rightWidth=42,
            disabled=not row.allowed,
            selected=rowKey(row)==tostring(selectedDisenchantKey or ''),item=row.item,tooltipKey='disenchant|'..rowKey(row),tooltipSpec=function() return tooltipForDisenchant(row) end,
            onClick=function() selectedDisenchantKey=rowKey(row);confirming=false;rebuild() end}
    end,'disenchant','item',L('EnchantingNoItems'))

    local preview={}
    local actions={}
    if selected then
        local result=#selected.teaches>0 and learnedListText(selected.teaches) or reasonText(selected)
        preview[#preview+1]=itemPicker.itemRow {width=650,height=58,icon=(selected.teaches[1] and effectIcon(selected.teaches[1]) or nil),iconSize=38,title=L('EnchantingPreviewLearn')..': '..result,detail=selected.allowed and L('EnchantingDestroyWarning') or reasonText(selected),selected=false,tooltipKey='disenchant-preview|'..rowKey(selected),tooltipSpec=function() return tooltipForDisenchant(selected) end}
        if pending then actions[#actions+1]=text(L('EnchantingPending'),650,false)
        elseif selected.allowed then
            if confirming then actions[#actions+1]=button(L('EnchantingConfirmDestroy'),function() requestDisenchant(selected) end,170);actions[#actions+1]=button(L('EnchantingCancel'),function() confirming=false;rebuild() end,110)
            else actions[#actions+1]=button(L('EnchantingLearnButton'),function() confirming=true;rebuild() end,140) end
        else actions[#actions+1]=text(reasonText(selected),650,false) end
    else preview[#preview+1]=text(L('EnchantingNoItems'),650,false) end
    local previewBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,arrange=ui.ALIGNMENT.Start},content=ui.content(preview)}},666,76,{padding={left=8,right=8,top=7,bottom=7}})
    local actionBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=true,gap=10,arrange=ui.ALIGNMENT.End},content=ui.content(actions)}},666,46,{padding={left=8,right=8,top=7,bottom=7},alpha=0.0})
    local knownCount=0;for _ in pairs(known) do knownCount=knownCount+1 end
    local footer=fixedFlex({button(L('EnchantingBack'),goMain,110,30),text(L('EnchantingKnownCount',{count=knownCount}),300,false,30,ui.ALIGNMENT.Center),button(L('EnchantingClose'),destroyUi,110,30)},650,32,true,10,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)
    return windowLayout({text(L('EnchantingDisenchantTitle'),nil,true),text(L('EnchantingDisenchantSubtitle'),666,false),block,previewBlock,actionBlock,footer},706,570)
end

local function buildMain()
    local status=activeEnchantingStatus()
    local function openAction(target)
        if status.fundamentals~=true then showFundamentalsRequired(); return end
        setView(target)
    end
    local actionRows={
        button(L('EnchantingActionEnchant'),function() openAction('enchant') end,520,46),
        button(L('EnchantingActionRecharge'),function() openAction('recharge') end,520,46),
    }
    if not serviceMode then actionRows[#actionRows+1]=button(L('EnchantingActionDisenchant'),function() openAction('disenchant') end,520,46) end
    local actions=itemPicker.area({
        fixedFlex(actionRows,540,160,false,10,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center),
    },566,180,{padding={left=12,right=12,top=10,bottom=10}})
    local soulHint=text('',566,false,30,ui.ALIGNMENT.Center)
    if preferredSoulGem and preferredSoulGem:isValid() then
        local soul=rules.soulInfo(preferredSoulGem)
        if soul then soulHint=text(L('EnchantingOpenedWithSoul',{gem=tostring(soul.record.name or soul.recordId),soul=soul.soulName}),566,false,30,ui.ALIGNMENT.Center) end
    end
    local perkHint=nil
    if not serviceMode then
        if status.fundamentals==true then
            perkHint=text(L('EnchantingPerkStatus',{
                soul=fmt(status.maxSoulPower),
                reduction=fmt((tonumber(status.weaponChargeCostReduction) or 0)*100),
            }),566,false,30,ui.ALIGNMENT.Center)
        else
            perkHint=text(L('EnchantingRequiresFundamentals'),566,false,30,ui.ALIGNMENT.Center)
        end
    end
    local content={text(L('EnchantingMenuTitle'),nil,true),text(serviceMode and L('NpcEnchantingSubtitle') or L('EnchantingMenuSubtitle'),566,false,38,ui.ALIGNMENT.Center),soulHint}
    if perkHint then content[#content+1]=perkHint end
    content[#content+1]=actions
    content[#content+1]=button(L('EnchantingClose'),destroyUi,120,30)
    return windowLayout(content,606,374)
end

local function buildLayout()
    if view=='enchant' then return buildEnchant() end
    if view=='recharge' then return buildRecharge() end
    if view=='disenchant' then return buildDisenchant() end
    return buildMain()
end

rebuild=function()
    itemPicker.hideTooltip()
    if element then element.layout=buildLayout();element:update();return end
    local ok,created=pcall(function() return ui.create(buildLayout(),{noWarnUnused=true}) end)
    if ok then element=created else element=nil;if requiemDebugEnabled() then print(TAG..' UI CREATE FAILED | '..tostring(created)) end end
end

local function openMenu(data)
    if cfg.enabled==false then return false end
    serviceMode = data and data.serviceMode == true or false
    serviceActor = serviceMode and data and data.serviceActor or nil
    if data and data.soulGem and data.soulGem:isValid() and rules.soulInfo(data.soulGem) then preferredSoulGem=data.soulGem end
    view='main';section='item';confirming=false;pending=nil
    if element then rebuild();return true end
    if I.UI then
        if serviceMode and type(I.UI.addMode)=='function' then
            local ok=pcall(I.UI.addMode,'Interface',{windows={}});ownsMode=ok==true
        elseif type(I.UI.setMode)=='function' then
            local ok=pcall(I.UI.setMode,'Interface',{windows={}});ownsMode=ok==true
        elseif I.UI.getMode and I.UI.getMode()==nil and I.UI.addMode then
            local ok=pcall(I.UI.addMode,'Interface',{windows={}});ownsMode=ok==true
        end
    end
    -- I.UI.setMode is not guaranteed to be observable through getMode in the
    -- same frame. z81k could therefore create the window and immediately tear
    -- it down in onUpdate, making the hotkey appear to work only on press #2.
    modeGuardUntil=core.getRealTime()+0.20
    rebuild()
    if requiemDebugEnabled() then print(string.format('%s OPEN | v0.96z81cp | view=main | service=%s | source=%s | actor=%s | preferredSoul=%s',TAG,tostring(serviceMode),tostring(data and data.source or 'hotkey'),tostring(serviceActor),objKey(preferredSoulGem))) end
    return element~=nil
end

local function openDisenchant()
    local ok=openMenu({source='direct-disenchant'})
    if ok then view='disenchant';section='item';rebuild() end
    return ok
end

local function onDisenchantResult(data)
    data=data or {}
    if not pending or pending.kind~='disenchant' or tonumber(data.token)~=tonumber(pending.token) then return end
    if data.ok==true then
        local names={}
        for _,key in ipairs(data.teaches or pending.teaches or {}) do key=tostring(key);if catalog.isLearnable(key) then known[key]=true;names[#names+1]=effectDisplayName(key) end end
        ui.showMessage(L('EnchantingLearnSuccess',{effect=table.concat(names,', ')}));selectedDisenchantKey=nil
    else ui.showMessage(L('EnchantingTransactionFailed'));if requiemDebugEnabled() then print(string.format('%s DISENCHANT FAILED | reason=%s',TAG,tostring(data.reason))) end end
    pending=nil;confirming=false;if element then rebuild() end
end

local function onCreateResult(data)
    data=data or {}
    if not pending or pending.kind~='create' or tonumber(data.token)~=tonumber(pending.token) then return end
    if data.ok==true then
        ui.showMessage(L('EnchantingCreateSuccess',{item=tostring(data.resultName or data.resultRecordId or '?')})..((tonumber(data.serviceCost) or 0)>0 and (' · '..L('NpcServicePaid',{cost=tostring(data.serviceCost)})) or ''))
        selectedEnchantItem=nil;selectedEnchantSoul=nil;selectedEnchantEffect2=nil;preferredSoulGem=nil
    else
        ui.showMessage(L('EnchantingCreateFailed',{reason=tostring(data.reason or '?')}))
        if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | reason=%s',TAG,tostring(data.reason))) end
    end
    pending=nil;if element then rebuild() end
end

local function onRechargeResult(data)
    data=data or {}
    if not pending or pending.kind~='recharge' or tonumber(data.token)~=tonumber(pending.token) then return end
    if data.ok==true then
        ui.showMessage(L('EnchantingRechargeSuccess',{current=fmt(data.newCharge),max=fmt(data.maxCharge)})..((tonumber(data.serviceCost) or 0)>0 and (' · '..L('NpcServicePaid',{cost=tostring(data.serviceCost)})) or ''))
        selectedRechargeSoul=nil;preferredSoulGem=nil
    else
        ui.showMessage(L('EnchantingRechargeFailed',{reason=tostring(data.reason or '?')}))
        if requiemDebugEnabled() then print(string.format('%s RECHARGE FAILED | reason=%s',TAG,tostring(data.reason))) end
    end
    pending=nil;if element then rebuild() end
end

local function debugGrantKnowledge(keys)
    if ((cfg.testBootstrap or {}).enabled)~=true then return false end
    local changed=false
    for _,key in ipairs(keys or {}) do key=tostring(key);if catalog.isLearnable(key) and known[key]~=true then known[key]=true;changed=true end end
    if element and changed then rebuild() end
    return changed
end

local function applyWeaponChargeEfficiency()
    local status=enchantingPerkStatus()
    local reduction=math.max(0.0,math.min(0.95,tonumber(status.weaponChargeCostReduction) or 0.0))
    if status.fundamentals~=true or reduction<=0.000001 then
        observedWeaponKey=nil
        observedWeaponCharge=nil
        return
    end

    local okItem,item=pcall(Actor.getEquipment,self,Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okItem or not item or not item:isValid() then
        observedWeaponKey=nil;observedWeaponCharge=nil;return
    end
    local okWeapon,isWeapon=pcall(Weapon.objectIsInstance,item)
    if not okWeapon or not isWeapon then
        observedWeaponKey=nil;observedWeaponCharge=nil;return
    end
    local info=rules.rechargeInfo(item)
    if not info then
        observedWeaponKey=nil;observedWeaponCharge=nil;return
    end

    local key=objKey(item)
    local current=tonumber(info.currentCharge) or 0
    if observedWeaponKey~=key or observedWeaponCharge==nil then
        observedWeaponKey=key
        observedWeaponCharge=current
        return
    end

    if current < observedWeaponCharge-0.0001 then
        local spent=observedWeaponCharge-current
        local refund=spent*reduction
        local target=math.min(info.maxCharge,current+refund)
        if target>current+0.0001 then
            local okData,data=pcall(Item.itemData,item)
            if okData and data then
                local okSet=pcall(function() data.enchantmentCharge=target end)
                if okSet then
                    if cfg.debugLogging==true then
                        if requiemDebugEnabled() then print(string.format('%s CHARGE EFFICIENCY | skill=%.0f | reduction=%.1f%% | spent=%.2f | refund=%.2f | %.2f->%.2f',
                            TAG,tonumber(status.skill) or 0,reduction*100,spent,refund,current,target)) end
                    end
                    current=target
                end
            end
        end
    end
    observedWeaponKey=key
    observedWeaponCharge=current
end

local function onMouseWheel(vertical, _horizontal)
    if not element then return end
    local rows=nil
    if view=='enchant' then
        if section=='item' then rows=enchantItemRows()
        elseif section=='soul' then rows=soulRows()
        elseif section=='effect' then rows=effectRows() end
    elseif view=='recharge' then
        if section=='item' then rows=rechargeItemRows()
        elseif section=='soul' then rows=soulRows() end
    elseif view=='disenchant' then
        rows=disenchantRows()
    end
    if not rows then return end
    local offsetSection=(view=='disenchant') and 'item' or section
    local maxOffset=math.max(0,#rows-VISIBLE_ROWS)
    local current=getOffset(view,offsetSection)
    local nextOffset=itemPicker.wheelOffset(current,maxOffset,vertical)
    if nextOffset~=current then setOffset(view,offsetSection,nextOffset,maxOffset) end
end

local function onUpdate()
    applyWeaponChargeEfficiency()
    local keyDown=input.getBooleanActionValue(common.enchantingActionKey)==true
    if keyDown and not enchantKeyWasDown then
        if element then destroyUi() else openMenu({source='hotkey'}) end
    end
    enchantKeyWasDown=keyDown
    -- Our Lua window is hosted by the Interface mode. In NPC-service mode
    -- Dialogue remains immediately below it on the UI stack. Pressing Esc
    -- therefore changes the top mode from Interface back to Dialogue, not nil.
    -- Close the Lua window whenever its host mode is no longer the active one.
    if element and core.getRealTime()>=modeGuardUntil and I.UI and I.UI.getMode then
        local mode=I.UI.getMode()
        if ownsMode and mode~='Interface' then
            if requiemDebugEnabled() then print(string.format('%s CLOSE | host-mode-lost | current=%s | service=%s',TAG,tostring(mode),tostring(serviceMode))) end
            destroyUi()
        elseif not ownsMode and mode==nil then
            destroyUi()
        end
    end
end

local interface={
    version=3,
    open=openMenu,
    openMenu=openMenu,
    openService=function(data) data=data or {}; data.serviceMode=true; data.source=data.source or 'npc-service'; return openMenu(data) end,
    openDisenchant=openDisenchant,
    openEnchant=function() local ok=openMenu({source='direct-enchant'});if ok then view='enchant';section='item';rebuild() end;return ok end,
    openRecharge=function() local ok=openMenu({source='direct-recharge'});if ok then view='recharge';section='item';rebuild() end;return ok end,
    isKnown=function(key) return known[tostring(key or '')]==true end,
    getKnown=function() return copyTable(known) end,
    getCatalogue=function() return catalog.entries end,
    debugGrantKnowledge=debugGrantKnowledge,
}

if requiemDebugEnabled() then print('[Requiem:Enchanting] v0.96z81z PLAYER armed | mouseWheel=true | perk-gated enchanting | soul caps=60/120/180/600 | master dual=60%+60% | weapon charge efficiency') end

return {
    interfaceName='RequiemEnchanting',interface=interface,
    engineHandlers={onInit=onInit,onLoad=onLoad,onSave=onSave,onUpdate=onUpdate,onMouseWheel=onMouseWheel,onInactive=destroyUi},
    eventHandlers={
        RequiemEnchantingOpenMenu=openMenu,
        RequiemEnchantingDisenchantResult=onDisenchantResult,
        RequiemEnchantingCreateResult=onCreateResult,
        RequiemEnchantingRechargeResult=onRechargeResult,
    },
}
