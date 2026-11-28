---@omw-context player
-- Morrowind Requiem v0.96z81o — unified Enchanting menu with hard fixed-size views:
-- Enchant / Recharge / Learn Enchantment with explained selection gates.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local magicIcons=require('scripts.Requiem.magic_icons')
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local itemPicker = require('scripts.Requiem.item_picker_ui')
local uiStyle = require('scripts.Requiem.ui_style')
local catalog = require('scripts.Requiem.enchantment_catalog')
local staffs = require('scripts.Requiem.staff_enchanting')
local activeItems = require('scripts.Requiem.active_item_enchanting')
local rules = require('scripts.Requiem.enchanting_rules')
local balance = require('scripts.Requiem.balance_config')
local servicePricing = require('scripts.Requiem.service_pricing')
local service = require('scripts.Requiem.enchanting_service')
local common = require('scripts.Requiem.guard_common')
local gameplayInput = require('scripts.Requiem.gameplay_input')

local Actor, Item = types.Actor, types.Item
local Weapon, Armor, Clothing, Book = types.Weapon, types.Armor, types.Clothing, types.Book
local L = core.l10n('Requiem')
local TAG = '[Requiem:Enchanting]'
local UI_LAYER = 'Windows'
local visibleRows = 5
local DISENCHANT_EFFECT_ROWS = 4
local SCROLLBAR_WIDTH = 22
local cfg = balance.enchantingMvp or {}

local known = {}
local craftedStaffProfiles={}
local craftedItemProfiles={}
local craftedApparelEntries={}
local staffProfilesReady=false
local staffRequestAt=0
local function receiveStaffProfiles(data)
    craftedStaffProfiles,craftedItemProfiles,craftedApparelEntries={},{},{}
    for id,entry in pairs(data and data.entries or {}) do
        craftedStaffProfiles[id]=staffs.profile(entry)
    end
    for id,entry in pairs(data and data.itemEntries or {})do
        craftedItemProfiles[id]=activeItems.profile(entry)
    end
    for id,entry in pairs(data and data.apparelEntries or {})do craftedApparelEntries[id]=entry end
    for key in pairs(staffs.entries) do
        known[key]=catalog.isLearnable(key) and data and data.known and data.known[key]==true or nil
    end
    staffProfilesReady=true
end
local element = nil
local ownsMode = false
local enchantKeyWasDown = false
local modeGuardUntil = 0
local view = 'main'
local section = 'item'
local scrollOffsets = {
    enchant={item=0,soul=0,effect=0},
    recharge={item=0,soul=0},
    disenchant={item=0,effect=0},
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
local serviceProfile
local KEYBOARD_OWNER='enchanting'
local keyboardKeys={}
local keyboardList=nil

local function copyTable(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end

local function onSave()
    return { schema=2, known=copyTable(known) }
end

local function onLoad(data)
    craftedStaffProfiles,craftedItemProfiles,craftedApparelEntries={},{},{};staffProfilesReady=false;staffRequestAt=0
    enchantKeyWasDown=false
    modeGuardUntil=0
    observedWeaponKey=nil
    observedWeaponCharge=nil
    serviceMode=false
    serviceActor,serviceProfile=nil,nil
    known={}
    if type(data)=='table' and type(data.known)=='table' then
        for key,value in pairs(data.known) do
            if value==true and catalog.isLearnable(key) then known[tostring(key)]=true end
        end
    end
end

local function onInit()
    craftedStaffProfiles,craftedItemProfiles,craftedApparelEntries={},{},{};staffProfilesReady=false;staffRequestAt=0
    enchantKeyWasDown=false
    modeGuardUntil=0
    observedWeaponKey=nil
    observedWeaponCharge=nil
    serviceMode=false
    serviceActor,serviceProfile=nil,nil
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

local function activeEnchantingStatus()
    if serviceMode then return service.status(serviceProfile) end
    return enchantingPerkStatus()
end

local function activeKnowledge()
    return serviceMode and service.knownEffects(serviceProfile) or known
end

local function serviceRefusal(reason,profile)
    if reason=='service-unavailable' then return L('NpcEnchantingUnavailable') end
    if reason=='service-rank' or reason=='service-expelled' then
        if not profile then return L('NpcEnchantingUnavailable') end
        local faction=core.factions.records[profile.factionId]
        if reason=='service-expelled' then return L('NpcEnchantingExpelled',{faction=faction.name}) end
        return L('NpcEnchantingRankRequired',{faction=faction.name,rank=faction.ranks[profile.minimumFactionRank].name})
    end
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

-- Mirror the actual toggle/replace/second-slot action when checking a candidate.
local function effectKeysAfterClick(key,status)
    if selectedEnchantEffect==key then return selectedEnchantEffect2 and {selectedEnchantEffect2} or {} end
    if selectedEnchantEffect2==key then return {selectedEnchantEffect} end
    if selectedEnchantEffect and creationOptions(status).allowDual
        and not staffs.get(key) and not staffs.get(selectedEnchantEffect)
        and not activeItems.get(key) and not activeItems.get(selectedEnchantEffect) then
        return {selectedEnchantEffect,key}
    end
    return {key}
end

local function checkEnchantCandidate(row,item,soul,keys,status)
    row.available,row.reason,row.context=rules.selectionStatus(item,soul,keys,creationOptions(status))
    -- A selected row must always remain clickable to remove it.
    if row.selected then row.available=true end
    return row
end

local function effectDisplayName(key)
    local def=catalog.get(key)
    return def and L(def.nameKey) or tostring(key or '?')
end

local function effectIcon(key)
    local rec=rules.effectRecord(key)
    return magicIcons.effect(rec)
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
local window = require('scripts.Requiem.service_window').new('RequiemEnchanting',function() return element end,
    function() return element~=nil and itemPicker.keyboardAllowed(KEYBOARD_OWNER)==true end,function() rebuild() end)
local panelW,innerW,rowW,listH,extraH
local function measure(width,height,minH)
    local w,h=window.measure(width,height,506,minH)
    panelW,innerW,rowW=w-40,w-56,w-86
    extraH=h-height
    listH=244+extraH
    visibleRows=math.max(1,math.floor((listH+3)/49))
    return h
end

local function destroyUi()
    window.finish()
    itemPicker.unregisterKeyboardMenu(KEYBOARD_OWNER)
    keyboardKeys={};keyboardList=nil
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    if ownsMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode,'Interface') end
    ownsMode=false
    pending=nil
    confirming=false
end

local function windowLayout(content)
    local title=content[1]
    title.props.autoSize=false
    title.props.size=util.vector2(panelW,28)
    title.props.textAlignH=ui.ALIGNMENT.Center
    return window.build(content,{layer=UI_LAYER})
end

local function goMain()
    view='main'; section='item'; confirming=false; pending=nil; rebuild()
end

local function setMenuActions(primary)
    local actions={}
    if view~='main' then
        local cancel=view=='disenchant' and confirming
        actions[#actions+1]={id='enchantingBack',label=L(cancel and 'EnchantingCancel' or 'EnchantingBack'),
            key='Backspace',run=function()
                if view=='disenchant' and confirming then confirming=false;rebuild() else goMain() end
            end}
    end
    if primary then
        primary.id='enchantingPrimary';primary.key='E'
        actions[#actions+1]=primary
    end
    actions[#actions+1]={id='enchantingClose',label=L('EnchantingClose'),key='Escape',run=destroyUi}
    window.setActions(actions)
end

local function setView(nextView)
    view=nextView
    confirming=false
    pending=nil
    if nextView=='enchant' then
        section='item'
        if not selectedEnchantSoul and preferredSoulGem and preferredSoulGem:isValid() then
            local status=activeEnchantingStatus()
            if status.canEnchant==true and rules.selectionStatus(selectedEnchantItem,preferredSoulGem,selectedEffectKeys(),creationOptions(status)) then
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
    local tabs={}
    for _,id in ipairs(order) do tabs[#tabs+1]={id=id,label=labels[id] or id} end
    local presentedView=view
    return itemPicker.sectionTabs {
        name='enchantingSections',width=panelW,height=40,tabs=tabs,active=section,enabled=pending==nil,
        onSelect=function(id)
            if not element or pending or view~=presentedView or section==id then return end
            section=id
            rebuild()
        end,
    }
end

local function getOffset(v,s)
    return ((scrollOffsets[v] or {})[s]) or 0
end
local function setOffset(v,s,value,maxOffset)
    local nextOffset=math.max(0,math.min(math.floor(tonumber(value) or 0),math.max(0,tonumber(maxOffset) or 0)))
    scrollOffsets[v]=scrollOffsets[v] or {}
    if scrollOffsets[v][s]~=nextOffset then scrollOffsets[v][s]=nextOffset; rebuild() end
end

local function listBlock(rows,renderRow,v,s,emptyText,keyboard)
    local maxOffset=math.max(0,#rows-visibleRows)
    local offset=math.max(0,math.min(getOffset(v,s),maxOffset))
    if keyboard and keyboard.revealKey then
        for i,row in ipairs(rows) do
            if keyboard.key(row)==keyboard.revealKey then
                offset=math.max(i-visibleRows,math.min(offset,i-1))
                break
            end
        end
    end
    scrollOffsets[v][s]=offset
    local first=offset+1
    local last=math.min(#rows,first+visibleRows-1)
    local content={}
    if keyboard then
        keyboard.rows=rows;keyboard.view=v;keyboard.section=s
        keyboardList=keyboard
    end
    if #rows==0 then
        content[#content+1]=text(emptyText or L('EnchantingNoCompatibleEntries'),rowW,false,70,ui.ALIGNMENT.Center)
    else
        for i=first,last do
            rows[i].keyboardFocused=keyboard and keyboardKeys[v..'|'..s]==keyboard.key(rows[i]) or false
            content[#content+1]=renderRow(rows[i])
        end
    end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(rowW,listH)},content=ui.content(content)}
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#rows,visibleRows=visibleRows,offset=offset,maxOffset=maxOffset,width=SCROLLBAR_WIDTH,height=listH,
        onOffsetChanged=function(value) setOffset(v,s,value,maxOffset) end,
    }
    local range=#rows>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#rows)) or '0 / 0'
    -- Keep the list and its range counter in one vertical Flex.  Putting them
    -- as sibling children of a plain Container leaves both at (0, 0), so the
    -- counter's invisible hit-area overlaps the top of the first row and
    -- steals mouseMove events from its tooltip/click target.
    local body=fixedFlex({listRows,scrollbar},innerW,listH,true,8,ui.ALIGNMENT.Start)
    local counter=fixedFlex({text(range,innerW,false,24,ui.ALIGNMENT.Center)},innerW,24,true,0,ui.ALIGNMENT.Center)
    return itemPicker.area({
        fixedFlex({body,counter},innerW,listH+28,false,4,ui.ALIGNMENT.Start),
    },panelW,listH+42,{padding={left=8,right=8,top=7,bottom=7}})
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
        if ok then
            out[#out+1]={item=item,record=rec,kind=kind,capacity=rules.capacity(item,rec,kind)}
        end
    end
    table.sort(out,function(a,b) return string.lower(tostring(a.record.name or a.item.recordId))<string.lower(tostring(b.record.name or b.item.recordId)) end)
    return out
end

local function effectRows()
    local status=activeEnchantingStatus()
    local knowledge=activeKnowledge()
    local out={}
    for key,def in pairs(catalog.entries or {}) do
        if knowledge[key] and catalog.isLearnable(key) then
            local rec=rules.effectRecord(key)
            if rec then
                local row={key=key,def=def,record=rec,icon=magicIcons.effect(rec),
                    selected=key==selectedEnchantEffect or key==selectedEnchantEffect2}
                out[#out+1]=checkEnchantCandidate(row,selectedEnchantItem,selectedEnchantSoul,effectKeysAfterClick(key,status),status)
            end
        end
    end
    table.sort(out,function(a,b)
        if a.available~=b.available then return a.available==true end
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

local function selectionTooltip(spec,reason)
    if reason then
        spec.rows=spec.rows or {}
        spec.rows[#spec.rows+1]={label=L('EnchantingUnavailable'),value=reason}
    end
    return spec
end

local function soulTooltip(info,reason)
    return selectionTooltip(itemPicker.itemTooltipSpec(info.item,{rows={
        {label=L('EnchantingSoulContained'),value=info.soulName},
        {label=L('EnchantingSoulPower'),value=fmt(info.power)},
    },width=430}),reason)
end

local function compatibleTypeLabels(def)
    local apply={}
    local slots,clothingOnly=rules.compatibleApparelSlots(def and def.key)
    for _,slot in ipairs(slots) do
        apply[#apply+1]=L(clothingOnly and slot.clothingNameKey or slot.nameKey)
    end
    for _,entry in ipairs({{'weapon','EnchantingCompatWeapons'},{'staff','EnchantingCompatStaffs'}}) do
        if def and def.applyTo and def.applyTo[entry[1]] then apply[#apply+1]=L(entry[2]) end
    end
    return apply
end

local function compatibleTypeNames(def)
    return table.concat(compatibleTypeLabels(def),', ')
end

local function effectTooltip(row,reason)
    -- Item-picker tooltip rows are fixed-height single lines. One category per
    -- row keeps the expanded permissions readable in both languages.
    local rows={}
    for index,label in ipairs(compatibleTypeLabels(row.def)) do
        rows[#rows+1]={label=index==1 and L('EnchantingCompatibleWith') or '',value=label}
    end
    if staffs.get(row.key) or activeItems.get(row.key) then
        rows[#rows+1]={label=L('EnchantingStaffMinimumCapacity'),value=fmt(row.def.minimumCapacity)}
        rows[#rows+1]={label=L('EnchantingStaffMinimumSoul'),value=fmt(row.def.minimumSoulPower)}
        rows[#rows+1]={label=L(activeItems.get(row.key) and 'EnchantingTriggerActiveItem'or 'EnchantingTriggerStaff'),
            value=L(activeItems.get(row.key) and 'EnchantingActiveItemSingleEffect'or 'EnchantingStaffSingleEffect')}
    end
    return selectionTooltip({title=effectDisplayName(row.key),icon=row.icon,rows=rows,width=410},reason)
end

local function sanitizeEnchantSelection()
    local status=activeEnchantingStatus()
    if status.master~=true or (tonumber(status.maxEffects) or 1)<2 then selectedEnchantEffect2=nil end
    if selectedEnchantEffect2==selectedEnchantEffect then selectedEnchantEffect2=nil end

    if selectedEnchantItem then
        if not rules.canEnchantItem(selectedEnchantItem) then selectedEnchantItem=nil end
    end
    if selectedEnchantSoul then
        local soul=selectedEnchantSoul:isValid() and rules.soulInfo(selectedEnchantSoul) or nil
        if not soul or soul.power>(tonumber(status.maxSoulPower) or 0)+1e-6 then selectedEnchantSoul=nil end
    end
    local knowledge=activeKnowledge()
    if selectedEnchantEffect and not knowledge[selectedEnchantEffect] then selectedEnchantEffect=nil end
    if selectedEnchantEffect2 and not knowledge[selectedEnchantEffect2] then selectedEnchantEffect2=nil end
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
    if trigger=='use' then return L(activeItems.get(effectPlan.effectKey)and 'EnchantingTriggerActiveItem'or'EnchantingTriggerStaff')end
    local pieces={}
    if effectPlan.effectRecord.hasMagnitude==true then pieces[#pieces+1]=L('EnchantingMagnitude',{value=fmt(effectPlan.magnitude)}) end
    if effectPlan.effectRecord.hasDuration==true and effectPlan.duration>0 then pieces[#pieces+1]=L('EnchantingDuration',{value=fmt(effectPlan.duration)}) end
    pieces[#pieces+1]=trigger=='strike' and L('EnchantingTriggerStrike') or L('EnchantingTriggerConstant')
    return table.concat(pieces,' · ')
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

local function creationReasonText(reason,status,soul,context)
    status=status or activeEnchantingStatus()
    context=context or {}
    soul=context.soul or soul
    if reason=='perk-required' then return L('EnchantingRequiresFundamentals') end
    if reason=='pauldron-enchanting-forbidden' then return L('EnchantingPauldronsForbidden') end
    if reason=='soul-too-strong' and soul then
        if serviceMode then return L('NpcEnchantingSoulLimit',{cap=fmt(status.maxSoulPower)}) end
        return L('EnchantingSoulTooStrong',{
            power=fmt(soul.power), cap=fmt(status.maxSoulPower),
            perk=soulRequiredPerkName(soul.power),
        })
    end
    local def=catalog.get(context.effectKey or selectedEnchantEffect)
    if reason=='incompatible-effect' then
        return def and L('EnchantingEffectItemTypeRequired',{types=compatibleTypeNames(def)}) or L('EnchantingEffectIncompatible')
    end
    if reason=='incompatible-effects' then return L('EnchantingEffectsNoCommonItem') end
    if reason=='staff-single-effect' then return L('EnchantingStaffSingleEffect') end
    if reason=='active-item-single-effect'then return L('EnchantingActiveItemSingleEffect')end
    if (reason=='staff-capacity-too-low'or reason=='active-item-capacity-too-low') and def then
        return L('EnchantingSelectionCapacityTooLow',{actual=fmt(context.capacity or rules.capacity(selectedEnchantItem)),required=fmt(def.minimumCapacity)})
    end
    if (reason=='staff-soul-too-weak'or reason=='active-item-soul-too-weak') and def then
        return L('EnchantingSelectionSoulTooWeak',{actual=fmt(soul and soul.power),required=fmt(def.minimumSoulPower)})
    end
    if reason=='zero-soul-power' then return L('EnchantingSoulHasNoPower') end
    local refusal=serviceRefusal(reason,serviceProfile)
    if refusal then return refusal end
    if reason=='effect-not-known' then return L(serviceMode and 'NpcEnchantingUnknownEffect' or 'EnchantingStaffUnknownEffect') end
    if reason=='dual-effect-locked' then return L('EnchantingDualLocked') end
    return tostring(reason or '?')
end

local function acceptEnchantSelection(item,soul,keys)
    local status=activeEnchantingStatus()
    local ok,reason,context=rules.selectionStatus(item,soul,keys,creationOptions(status))
    if not ok then ui.showMessage(creationReasonText(reason,status,nil,context)) end
    return ok
end

local function chooseEnchantEffect(key)
    keyboardKeys['enchant|effect']=key
    local keys=effectKeysAfterClick(key,activeEnchantingStatus())
    local removing=key==selectedEnchantEffect or key==selectedEnchantEffect2
    if not removing and not acceptEnchantSelection(selectedEnchantItem,selectedEnchantSoul,keys) then return end
    selectedEnchantEffect,selectedEnchantEffect2=keys[1],keys[2]
    rebuild(key)
end

local function chooseEnchantItem(item,toggle)
    keyboardKeys['enchant|item']=objKey(item)
    if objKey(selectedEnchantItem)==objKey(item) then
        if toggle then selectedEnchantItem=nil end
    elseif acceptEnchantSelection(item,selectedEnchantSoul,selectedEffectKeys()) then
        selectedEnchantItem=item
    else rebuild();return end
    rebuild(objKey(item))
end

local function chooseEnchantSoul(item,toggle)
    keyboardKeys['enchant|soul']=objKey(item)
    if objKey(selectedEnchantSoul)==objKey(item) then
        if toggle then
            selectedEnchantSoul=nil
            if objKey(preferredSoulGem)==objKey(item) then preferredSoulGem=nil end
        end
    elseif acceptEnchantSelection(selectedEnchantItem,item,selectedEffectKeys()) then
        selectedEnchantSoul=item;preferredSoulGem=item
    else rebuild();return end
    rebuild(objKey(item))
end

local function chooseRechargeItem(item)
    keyboardKeys['recharge|item']=objKey(item)
    selectedRechargeItem=item;rebuild()
end

local function chooseRechargeSoul(item)
    keyboardKeys['recharge|soul']=objKey(item)
    selectedRechargeSoul=item;preferredSoulGem=item;rebuild()
end

local function objectRowKey(row)return objKey(row.item)end

local function candidateReason(row,status)
    if row.available then return nil end
    return creationReasonText(row.reason,status,nil,row.context)
end

local function buildEnchant(revealKey)
    sanitizeEnchantSelection()
    local status=activeEnchantingStatus()
    local resultExtra=serviceMode and 44 or 18
    setMenuActions(status.canEnchant and {label=L('EnchantingCreateButton'),enabled=false} or nil)
    local height=measure(706,status.canEnchant and 880+resultExtra or 700,status.canEnchant and 568+resultExtra or 504)
    if status.canEnchant~=true then
        return windowLayout({
            text(L('EnchantingCreateTitle'),nil,true),
            text(L('EnchantingCreateSubtitle'),panelW,false),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),rowW,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingFundamentalsHint'),rowW,false,80,ui.ALIGNMENT.Center),
            },rowW,math.max(105,180+extraH),false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},panelW,math.max(125,220+extraH),{padding={left=8,right=8,top=10,bottom=10},alpha=0}),
        })
    end

    local keys=selectedEffectKeys()
    local plan,planReason,planContext=rules.creationPlan(selectedEnchantItem,selectedEnchantSoul,keys,creationOptions(status))
    local showError=not plan and selectedEnchantItem and selectedEnchantSoul and #keys>0
    -- Padding, heading and two component rows. Reserve a price or error line
    -- only when it will be drawn. The shared result card scrolls long details.
    local summaryHeight=12+22+2*(2+38)
    if plan then
        summaryHeight=summaryHeight+2+22+2+(serviceMode and 26 or 0)
    elseif showError then
        summaryHeight=summaryHeight+2+28
    end
    -- Window padding, three gaps, title, subtitle, tabs and list footer.
    local available=height-(32+3*6+28+40+40+42)-summaryHeight
    local resultCardHeight=plan and math.max(160,math.min(240,math.floor(available/3))) or 0
    summaryHeight=summaryHeight+resultCardHeight
    listH=available-resultCardHeight
    visibleRows=math.max(1,math.floor((listH+3)/49))
    local labels={item=L('EnchantingSectionItem'),soul=L('EnchantingSectionSoul'),
        effect=L('EnchantingSectionEffect')}
    local nav=sectionNav({'item','soul','effect'},labels)
    local block
    if section=='item' then
        local rows=enchantItemRows()
        block=listBlock(rows,function(row)
            row.selected=objKey(row.item)==objKey(selectedEnchantItem)
            checkEnchantCandidate(row,row.item,selectedEnchantSoul,selectedEffectKeys(),status)
            local reason=candidateReason(row,status)
            return itemPicker.itemRow {width=rowW,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.item.recordId),
                detail=reason or L('EnchantingItemCapacity',{value=fmt(row.capacity)}),available=row.available,selected=row.selected,keyboardFocused=row.keyboardFocused,item=row.item,
                tooltipKey='enchant-item|'..objKey(row.item),tooltipSpec=function() return selectionTooltip(itemPicker.itemTooltipSpec(row.item,{rows={{label=L('EnchantingItemCapacityLabel'),value=fmt(row.capacity)}},width=430}),reason) end,
                onClick=function()chooseEnchantItem(row.item,true)end}
        end,'enchant','item',L('EnchantingNoBlankItems'),{revealKey=revealKey,key=objectRowKey,
            selectedKey=objKey(selectedEnchantItem),select=function(row)chooseEnchantItem(row.item,false)end})
    elseif section=='soul' then
        local rows=soulRows()
        for _,row in ipairs(rows) do
            row.selected=objKey(row.item)==objKey(selectedEnchantSoul)
            checkEnchantCandidate(row,selectedEnchantItem,row.item,selectedEffectKeys(),status)
        end
        table.sort(rows,function(a,b)
            if a.available~=b.available then return a.available end
            if a.power~=b.power then return a.power<b.power end
            return string.lower(tostring(a.record.name or a.recordId))<string.lower(tostring(b.record.name or b.recordId))
        end)
        block=listBlock(rows,function(row)
            local reason=candidateReason(row,status)
            local detail=row.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(row.power)})
            if reason then
                detail=not serviceMode and row.reason=='soul-too-strong'
                    and L('EnchantingSoulLockedShort',{perk=soulRequiredPerkName(row.power)}) or reason
            end
            return itemPicker.itemRow {width=rowW,height=46,icon=row.record.icon,iconSize=38,
                title=tostring(row.record.name or row.recordId),detail=detail,
                available=row.available,
                selected=row.selected,keyboardFocused=row.keyboardFocused,item=row.item,tooltipKey='enchant-soul|'..objKey(row.item),tooltipSpec=function() return soulTooltip(row,reason) end,
                onClick=function()chooseEnchantSoul(row.item,true)end}
        end,'enchant','soul',L('EnchantingNoFilledSoulGems'),{revealKey=revealKey,key=objectRowKey,
            selectedKey=objKey(selectedEnchantSoul),select=function(row)chooseEnchantSoul(row.item,false)end})
    else
        local rows=effectRows()
        block=listBlock(rows,function(row)
            local reason=candidateReason(row,status)
            local kindText=''
            if reason then
                kindText=reason
            elseif staffs.get(row.key) or activeItems.get(row.key)then
                kindText=L('EnchantingStaffRequirements',{capacity=fmt(row.def.minimumCapacity),soul=fmt(row.def.minimumSoulPower)})
            elseif selectedEnchantItem then
                local _,_,_,k=rules.canEnchantItem(selectedEnchantItem)
                kindText=k=='staff' and L('EnchantingTriggerStaff')
                    or (rules.effectTrigger(row.key,k)=='strike' and L('EnchantingTriggerStrike') or L('EnchantingTriggerConstant'))
            end
            if row.key==selectedEnchantEffect then kindText=(kindText~='' and kindText..' · ' or '')..L('EnchantingEffectSlotOne') end
            if row.key==selectedEnchantEffect2 then kindText=(kindText~='' and kindText..' · ' or '')..L('EnchantingEffectSlotTwo') end
            return itemPicker.itemRow {width=rowW,height=46,icon=row.icon,iconSize=38,title=effectDisplayName(row.key),detail=kindText,
                available=row.available,
                selected=row.selected,keyboardFocused=row.keyboardFocused,tooltipKey='enchant-effect|'..row.key,tooltipSpec=function() return effectTooltip(row,reason) end,
                onClick=function() chooseEnchantEffect(row.key) end}
        end,'enchant','effect',L('EnchantingNoKnownCompatibleEffects'),{revealKey=revealKey,key=function(row)return row.key end,
            selectedKey=selectedEnchantEffect,multiselect=true,select=function(row)chooseEnchantEffect(row.key)end})
    end

    local summary={text(L('EnchantingSelectionHeader'),innerW,true,22)}
    local itemRec,itemKind
    if selectedEnchantItem and selectedEnchantItem:isValid() then itemRec,itemKind=recordAndKind(selectedEnchantItem) end
    local soul=selectedEnchantSoul and rules.soulInfo(selectedEnchantSoul) or nil
    local componentW=math.floor((innerW-12)/2)
    local itemSummary=itemPicker.itemRow {width=componentW,height=38,icon=itemRec and itemRec.icon or nil,iconSize=30,
        title=L('EnchantingSummaryItem',{value=itemRec and tostring(itemRec.name or selectedEnchantItem.recordId) or L('EnchantingNotSelected')}),
        detail=itemRec and L('EnchantingItemCapacity',{value=fmt(rules.capacity(selectedEnchantItem))}) or '',selected=false}
    local soulSummary=itemPicker.itemRow {width=innerW-componentW-12,height=38,icon=soul and soul.record.icon or nil,iconSize=30,
        title=L('EnchantingSummarySoul',{value=soul and tostring(soul.record.name or soul.recordId) or L('EnchantingNotSelected')}),
        detail=soul and (soul.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(soul.power)})) or '',selected=false}
    local effectSummary=itemPicker.itemRow {width=componentW,height=38,icon=selectedEnchantEffect and effectIcon(selectedEnchantEffect) or nil,iconSize=30,
        title=L('EnchantingSummaryEffect',{value=selectedEnchantEffect and effectDisplayName(selectedEnchantEffect) or L('EnchantingNotSelected')}),selected=false}
    local secondTitle
    local activeSelected=activeItems.get(selectedEnchantEffect)
    local staffSelected=itemKind=='staff' or staffs.get(selectedEnchantEffect)or activeSelected
    if staffSelected then
        secondTitle=L(activeSelected and 'EnchantingActiveItemSingleEffect'or 'EnchantingStaffSingleEffect')
    elseif status.master==true then
        secondTitle=L('EnchantingSummaryEffect2',{value=selectedEnchantEffect2 and effectDisplayName(selectedEnchantEffect2) or L('EnchantingNotSelected')})
    else
        secondTitle=L('EnchantingSummaryEffect2',{value=L('EnchantingSecondEffectRequiresMaster')})
    end
    local secondSummary=itemPicker.itemRow {width=innerW-componentW-12,height=38,icon=selectedEnchantEffect2 and effectIcon(selectedEnchantEffect2) or nil,iconSize=30,
        title=secondTitle,
        detail=not staffSelected and status.master==true and L('EnchantingDualRule',{percent=math.floor(dualEffectMultiplier()*100+0.5)}) or '',selected=false}
    summary[#summary+1]=fixedFlex({itemSummary,soulSummary},innerW,38,true,12)
    summary[#summary+1]=fixedFlex({effectSummary,secondSummary},innerW,38,true,12)

    if plan then
        local finalValue,serviceCost=creationServiceValues(plan)
        local resultAvailable=pending==nil
        if serviceMode then
            resultAvailable=resultAvailable and playerGold()>=serviceCost
        end
        summary[#summary+1]=text(L('EnchantingResultHeader'),innerW,true,22)
        local tooltipRows={}
        for _,effectPlan in ipairs(plan.effects or {}) do
            tooltipRows[#tooltipRows+1]={label=effectDisplayName(effectPlan.effectKey),value=effectPlanDetail(effectPlan,plan.trigger),icon=effectIcon(effectPlan.effectKey)}
        end
        if plan.kind~='staff' then
            tooltipRows[#tooltipRows+1]={label=L('EnchantingBudget'),value=fmt(plan.budget)}
        end
        local resultSpec=itemPicker.itemTooltipSpec(plan.item,{title=resultName(plan),weaponSummary=true,resultValue=finalValue})
        resultSpec.charge=require('scripts.Requiem.item_charge_presentation').forPlan(plan,self)
        for _,row in ipairs(tooltipRows) do resultSpec.rows[#resultSpec.rows+1]=row end
        summary[#summary+1]=itemPicker.resultCard(resultSpec,{width=innerW,height=resultCardHeight,available=resultAvailable,
            update=function()if element then element:update() end end})
        if serviceMode then
            summary[#summary+1]=text(L('NpcServiceResultValue',{value=tostring(finalValue)})..' · '..L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),innerW,false,24,ui.ALIGNMENT.Center)
        end
    elseif showError then
        summary[#summary+1]=text(L('EnchantingPlanInvalid',{reason=creationReasonText(planReason,status,soul,planContext)}),innerW,false,28,ui.ALIGNMENT.Center)
    end
    local resultBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(summary)}},panelW,summaryHeight,{padding={left=8,right=8,top=6,bottom=6},alpha=0.30})

    setMenuActions({label=pending and L('EnchantingPendingCreate') or L('EnchantingCreateButton'),
        enabled=plan~=nil and pending==nil,run=requestCreate})

    local subtitle=text(L(section=='effect' and 'ItemPickerToggleHint' or 'EnchantingCreateSubtitle'),panelW,false,40)
    subtitle.props.multiline=true
    subtitle.props.wordWrap=true
    return windowLayout({
        text(L('EnchantingCreateTitle'),nil,true),
        subtitle,
        fixedFlex({nav,block},panelW,listH+82,false,0),resultBlock,
    })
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
    setMenuActions(status.canRecharge and {label=L('EnchantingRechargeButton'),enabled=false} or nil)
    measure(706,status.canRecharge and 622 or 610,status.canRecharge and 426 or 414)
    if status.canRecharge~=true then
        return windowLayout({
            text(L('EnchantingRechargeTitle'),nil,true),
            text(L('EnchantingRechargeSubtitle'),panelW,false),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),rowW,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingRechargeFundamentalsHint'),rowW,false,80,ui.ALIGNMENT.Center),
            },rowW,math.max(105,180+extraH),false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},panelW,math.max(125,220+extraH),{padding={left=8,right=8,top=10,bottom=10},alpha=0}),
        })
    end
    local nav=sectionNav({'item','soul'},{item=L('EnchantingSectionRechargeItem'),soul=L('EnchantingSectionSoul')})
    local block
    if section=='item' then
        local rows=rechargeItemRows()
        block=listBlock(rows,function(row)
            return itemPicker.itemRow {width=rowW,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.item.recordId),
                detail=L('EnchantingChargeLine',{current=fmt(row.currentCharge),max=fmt(row.maxCharge)}),available=true,selected=objKey(row.item)==objKey(selectedRechargeItem),keyboardFocused=row.keyboardFocused,item=row.item,
                tooltipKey='recharge-item|'..objKey(row.item),tooltipSpec=function() return itemPicker.itemTooltipSpec(row.item,{rows={{label=L('EnchantingCharge'),value=fmt(row.currentCharge)..' / '..fmt(row.maxCharge)}},width=430}) end,
                onClick=function()chooseRechargeItem(row.item)end}
        end,'recharge','item',L('EnchantingNoRechargeItems'),{key=objectRowKey,
            selectedKey=objKey(selectedRechargeItem),select=function(row)chooseRechargeItem(row.item)end})
    else
        local rows=soulRows()
        block=listBlock(rows,function(row)
            return itemPicker.itemRow {width=rowW,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.recordId),
                detail=row.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(row.power)}),available=true,selected=objKey(row.item)==objKey(selectedRechargeSoul),keyboardFocused=row.keyboardFocused,item=row.item,
                tooltipKey='recharge-soul|'..objKey(row.item),tooltipSpec=function() return soulTooltip(row) end,
                onClick=function()chooseRechargeSoul(row.item)end}
        end,'recharge','soul',L('EnchantingNoFilledSoulGems'),{key=objectRowKey,
            selectedKey=objKey(selectedRechargeSoul),select=function(row)chooseRechargeSoul(row.item)end})
    end

    local summary={text(L('EnchantingSelectionHeader'),innerW,true,22)}
    local info=selectedRechargeItem and rules.rechargeInfo(selectedRechargeItem) or nil
    local soul=selectedRechargeSoul and rules.soulInfo(selectedRechargeSoul) or nil
    summary[#summary+1]=itemPicker.itemRow {width=innerW,height=42,icon=info and info.record.icon or nil,iconSize=32,
        title=L('EnchantingSummaryItem',{value=info and tostring(info.record.name or info.item.recordId) or L('EnchantingNotSelected')}),
        detail=info and L('EnchantingChargeLine',{current=fmt(info.currentCharge),max=fmt(info.maxCharge)}) or '',selected=false}
    summary[#summary+1]=itemPicker.itemRow {width=innerW,height=42,icon=soul and soul.record.icon or nil,iconSize=32,
        title=L('EnchantingSummarySoul',{value=soul and tostring(soul.record.name or soul.recordId) or L('EnchantingNotSelected')}),
        detail=soul and (soul.soulName..' · '..L('EnchantingSoulPowerShort',{value=fmt(soul.power)})) or '',selected=false}
    local plan=rules.rechargePlan(selectedRechargeItem,selectedRechargeSoul)
    if serviceMode and plan then
        local serviceCost=servicePricing.enchantingRechargeCost(plan)
        summary[#summary+1]=text(L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),innerW,false,24,ui.ALIGNMENT.Center)
    end
    if plan then
        summary[#summary+1]=text(L('EnchantingRechargeResult',{current=fmt(plan.currentCharge),result=fmt(plan.resultCharge),max=fmt(plan.maxCharge)}),innerW,true,30,ui.ALIGNMENT.Center)
    end
    local resultBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(summary)}},panelW,136,{padding={left=8,right=8,top=6,bottom=6},alpha=0})
    setMenuActions({label=pending and L('EnchantingPendingRecharge') or L('EnchantingRechargeButton'),
        enabled=plan~=nil and pending==nil,run=requestRecharge})
    return windowLayout({text(L('EnchantingRechargeTitle'),nil,true),text(L('EnchantingRechargeSubtitle'),panelW,false),fixedFlex({nav,block},panelW,listH+82,false,0),resultBlock})
end

-- Disenchanting ----------------------------------------------------------------
local function analyseItem(item)
    return rules.disenchantPlan(item,known)
end

local function disenchantStatusKey(row)
    local r=row and row.reason or 'unsupported-effect'
    if r=='ok' then return 'EnchantingStatusCanLearn' end
    if r=='already-known' then return 'EnchantingStatusKnown' end
    if r=='unique-effect' then return 'EnchantingStatusUnique' end
    if r=='script-sensitive' or r=='unique-or-quest-id' or r=='item-blocked'
        or r=='artifact' or r=='quest-item' or r=='special-unique' then return 'EnchantingStatusSpecialItem' end
    if r=='ambiguous-multi-effect' then return 'EnchantingStatusAmbiguous' end
    if r=='removed-effect' or r=='nontransferable-effect' then return 'EnchantingStatusRemoved' end
    return 'EnchantingStatusUnsupported'
end
local function disenchantRows()
    local out={}
    for _,item in ipairs(inventoryObjects()) do
        local row=analyseItem(item)
        -- Filter the displayed status before selection, pagination and counters.
        -- Use its key, not the translated RU/EN label.
        if row and disenchantStatusKey(row)~='EnchantingStatusUnsupported' then out[#out+1]=row end
    end
    table.sort(out,function(a,b) if a.allowed~=b.allowed then return a.allowed end return string.lower(tostring(a.record.name or a.recordId))<string.lower(tostring(b.record.name or b.recordId)) end)
    return out
end
local function rowKey(row) return objKey(row and row.item) end
local function reasonText(row) return L(disenchantStatusKey(row)) end
local function tooltipForDisenchant(row)
    local rows={}
    for _,key in ipairs(row.teaches) do
        rows[#rows+1]={label=L('EnchantingTooltipResult'),value=effectDisplayName(key),icon=effectIcon(key)}
    end
    rows[#rows+1]={label=L('EnchantingTooltipStatus'),value=reasonText(row)}
    return itemPicker.itemTooltipSpec(row.item,{title=tostring(row.record.name or row.recordId),
        icon=row.record.icon,rows=rows,width=520})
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

local function disenchantSubtitle()
    local lines={}
    -- Separate bounded Text nodes also render reliably on the initial open;
    -- neither native wrapping nor a single-line item's title owns this copy.
    for line in tostring(L('EnchantingDisenchantSubtitle')):gmatch('[^\n]+') do
        lines[#lines+1]=text(line,panelW,false,24)
    end
    return fixedFlex(lines,panelW,48,false,0)
end

local function disenchantEffectPreview(row)
    if #row.teaches==0 then return {text(reasonText(row),innerW,false,44)} end
    local maxOffset=math.max(0,#row.teaches-DISENCHANT_EFFECT_ROWS)
    local offset=math.max(0,math.min(getOffset('disenchant','effect'),maxOffset))
    scrollOffsets.disenchant.effect=offset
    local effects={}
    for index=offset+1,math.min(#row.teaches,offset+DISENCHANT_EFFECT_ROWS) do
        local key=row.teaches[index]
        effects[#effects+1]=itemPicker.itemRow {width=rowW,height=30,icon=effectIcon(key),iconSize=22,
            title=effectDisplayName(key),available=row.allowed and pending==nil,selected=false,
            tooltipKey='disenchant-effect|'..rowKey(row)..'|'..key,
            tooltipSpec=function() return tooltipForDisenchant(row) end}
    end
    local body={fixedFlex(effects,rowW,126,false,2)}
    if maxOffset>0 then
        body[#body+1]=itemPicker.verticalScrollbar {totalRows=#row.teaches,
            visibleRows=DISENCHANT_EFFECT_ROWS,offset=offset,maxOffset=maxOffset,
            width=SCROLLBAR_WIDTH,height=126,
            onOffsetChanged=function(value) setOffset('disenchant','effect',value,maxOffset) end}
    end
    return {
        text(L('EnchantingPreviewLearn'),innerW,true,22),
        fixedFlex(body,innerW,126,true,8),
        text(row.allowed and L('EnchantingDestroyWarning') or reasonText(row),innerW,false,24),
    }
end

local function buildDisenchant()
    local status=activeEnchantingStatus()
    setMenuActions(status.canDisenchant and {label=L('EnchantingLearnButton'),enabled=false} or nil)
    measure(706,720,524)
    if status.canDisenchant~=true then
        return windowLayout({
            text(L('EnchantingDisenchantTitle'),nil,true),
            disenchantSubtitle(),
            itemPicker.area({fixedFlex({
                text(L('EnchantingRequiresFundamentals'),rowW,true,40,ui.ALIGNMENT.Center),
                text(L('EnchantingDisenchantFundamentalsHint'),rowW,false,80,ui.ALIGNMENT.Center),
            },rowW,math.max(105,180+extraH),false,12,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center)},panelW,math.max(125,220+extraH),{padding={left=8,right=8,top=10,bottom=10},alpha=0}),
        })
    end
    local rows=disenchantRows()
    local selected=nil
    for _,row in ipairs(rows) do if rowKey(row)==tostring(selectedDisenchantKey or '') then selected=row;break end end
    if not selected and rows[1] then
        selected=rows[1];selectedDisenchantKey=rowKey(selected);scrollOffsets.disenchant.effect=0
    end
    local function chooseSource(row)
        keyboardKeys['disenchant|item']=rowKey(row)
        if selectedDisenchantKey~=rowKey(row) then scrollOffsets.disenchant.effect=0 end
        selectedDisenchantKey=rowKey(row);confirming=false;rebuild()
    end
    local block=listBlock(rows,function(row)
        local count=tonumber(row.item.count) or 1
        return itemPicker.itemRow {width=rowW,height=46,icon=row.record.icon,iconSize=38,title=tostring(row.record.name or row.recordId),detail=reasonText(row),rightText=count>1 and ('x'..tostring(count)) or '',rightWidth=42,
            available=row.allowed and pending==nil,
            selected=rowKey(row)==tostring(selectedDisenchantKey or ''),keyboardFocused=row.keyboardFocused,item=row.item,tooltipKey='disenchant|'..rowKey(row),tooltipSpec=function() return tooltipForDisenchant(row) end,
            onClick=function()chooseSource(row)end}
    end,'disenchant','item',L('EnchantingNoItems'),{key=rowKey,
        selectedKey=tostring(selectedDisenchantKey or ''),select=chooseSource})

    local preview={}
    local actions={}
    if selected then
        preview=disenchantEffectPreview(selected)
        if pending then actions[#actions+1]=text(L('EnchantingPending'),innerW,false)
        elseif not selected.allowed then actions[#actions+1]=text(reasonText(selected),innerW,false) end
    else preview[#preview+1]=text(L('EnchantingNoItems'),innerW,false) end
    local previewBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start},content=ui.content(preview)}},panelW,200,{padding={left=8,right=8,top=7,bottom=7},alpha=0})
    local actionBlock=itemPicker.area({{type=ui.TYPE.Flex,props={horizontal=true,gap=10,arrange=ui.ALIGNMENT.End},content=ui.content(actions)}},panelW,46,{padding={left=8,right=8,top=7,bottom=7},alpha=0.0})
    local knownCount=0;for _ in pairs(known) do knownCount=knownCount+1 end
    setMenuActions({label=L(confirming and 'EnchantingConfirmDestroy' or 'EnchantingLearnButton'),
        enabled=selected~=nil and selected.allowed==true and pending==nil,run=function()
            if not selected or not selected.allowed or pending then return end
            if confirming then requestDisenchant(selected) else confirming=true;rebuild() end
        end})
    local countLine=text(L('EnchantingKnownCount',{count=knownCount}),innerW,false,30,ui.ALIGNMENT.Center)
    return windowLayout({text(L('EnchantingDisenchantTitle'),nil,true),disenchantSubtitle(),block,previewBlock,actionBlock,countLine})
end

local function buildMain()
    setMenuActions()
    measure(606,374,320)
    local actionHeight=math.min(64,46+math.floor(extraH/3))
    local status=activeEnchantingStatus()
    local function openAction(target)
        if status.fundamentals~=true then showFundamentalsRequired(); return end
        setView(target)
    end
    local actionRows={
        button(L('EnchantingActionEnchant'),function() openAction('enchant') end,panelW-46,actionHeight),
        button(L('EnchantingActionRecharge'),function() openAction('recharge') end,panelW-46,actionHeight),
    }
    if not serviceMode then actionRows[#actionRows+1]=button(L('EnchantingActionDisenchant'),function() openAction('disenchant') end,panelW-46,actionHeight) end
    local actions=itemPicker.area({
        fixedFlex(actionRows,panelW-26,160+extraH,false,10,ui.ALIGNMENT.Center,ui.ALIGNMENT.Center),
    },panelW,180+extraH,{padding={left=12,right=12,top=10,bottom=10}})
    local soulHint=text('',panelW,false,30,ui.ALIGNMENT.Center)
    if preferredSoulGem and preferredSoulGem:isValid() then
        local soul=rules.soulInfo(preferredSoulGem)
        if soul then soulHint=text(L('EnchantingOpenedWithSoul',{gem=tostring(soul.record.name or soul.recordId),soul=soul.soulName}),panelW,false,30,ui.ALIGNMENT.Center) end
    end
    local perkHint=nil
    if not serviceMode then
        if status.fundamentals==true then
            perkHint=text(L('EnchantingPerkStatus',{
                soul=fmt(status.maxSoulPower),
                reduction=fmt((tonumber(status.weaponChargeCostReduction) or 0)*100),
            }),panelW,false,30,ui.ALIGNMENT.Center)
        else
            perkHint=text(L('EnchantingRequiresFundamentals'),panelW,false,30,ui.ALIGNMENT.Center)
        end
    end
    local subtitle=L('EnchantingMenuSubtitle')
    if serviceMode then
        local rank=serviceProfile.rank
        local perk=L('PerkEnchanting'..rank:sub(1,1):upper()..rank:sub(2)..'Name')
        subtitle=L('NpcEnchantingArtisan',{perk=perk,soul=fmt(status.maxSoulPower),slots=status.maxEffects})
    end
    local content={text(L('EnchantingMenuTitle'),nil,true),text(subtitle,panelW,false,38,ui.ALIGNMENT.Center),soulHint}
    if perkHint then content[#content+1]=perkHint end
    content[#content+1]=actions
    return windowLayout(content)
end

local function buildLayout(revealKey)
    if view=='enchant' then return buildEnchant(revealKey) end
    if view=='recharge' then return buildRecharge() end
    if view=='disenchant' then return buildDisenchant() end
    return buildMain()
end

rebuild=function(revealKey)
    itemPicker.hideTooltip()
    keyboardList=nil
    if element then element.layout=buildLayout(revealKey);element:update()
    else
        local ok,created=pcall(function() return ui.create(buildLayout(),{noWarnUnused=true}) end)
        if ok then element=created else element=nil;if requiemDebugEnabled() then print(TAG..' UI CREATE FAILED | '..tostring(created)) end end
    end
    if element then itemPicker.registerKeyboardMenu(KEYBOARD_OWNER,function()return element~=nil end)end
end

local function openMenu(data)
    if cfg.enabled==false then return false end
    local profile
    if data and data.serviceMode then
        local reason,restricted
        profile,reason,restricted=service.profile(data.serviceActor,self)
        if not profile then ui.showMessage(serviceRefusal(reason,restricted));return false end
    end
    serviceProfile=profile
    serviceMode = data and data.serviceMode == true or false
    serviceActor = serviceMode and data and data.serviceActor or nil
    if data and data.soulGem and data.soulGem:isValid() and rules.soulInfo(data.soulGem) then preferredSoulGem=data.soulGem end
    view='main';section='item';confirming=false;pending=nil
    if element then rebuild();return true end
    if I.UI then
        if serviceMode and type(I.UI.addMode)=='function' then
            local ok=pcall(I.UI.addMode,'Interface',{windows={}});ownsMode=ok==true
        elseif type(I.UI.setMode)=='function' then
            local ok=pcall(function()
                -- Close registered inventory windows even when Interface is
                -- already active; changing only its window mask is insufficient.
                I.UI.setMode(nil)
                I.UI.setMode('Interface',{windows={}})
            end);ownsMode=ok==true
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
        selectedEnchantItem=nil;selectedEnchantSoul=nil;selectedEnchantEffect=nil;selectedEnchantEffect2=nil;preferredSoulGem=nil
    else
        ui.showMessage(L('EnchantingCreateFailed',{reason=creationReasonText(data.reason,activeEnchantingStatus(),selectedEnchantSoul and rules.soulInfo(selectedEnchantSoul))}))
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
        local reason=serviceRefusal(data.reason,serviceProfile) or tostring(data.reason or '?')
        ui.showMessage(L('EnchantingRechargeFailed',{reason=reason}))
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
    local costs=require('scripts.Requiem.weapon_charge_cost')
    local perkReduction=costs.localPerkReduction()
    if costs.reduction(self,perkReduction)<=0 then
        observedWeaponKey=nil;observedWeaponCharge=nil;return
    end
    local strikeRules=require('scripts.Requiem.bow_enchantments')
    local profiles=require('scripts.Requiem.staff_profiles')
    local previous=observedWeaponCharge or {}
    local current={}
    local function observe(item)
        if not item or not item:isValid() or not Weapon.objectIsInstance(item) then return end
        local key=objKey(item)
        if current[key]~=nil or strikeRules.source(item) or strikeRules.meleeSource(item)
            or profiles.forItem(item) then return end
        local info=rules.rechargeInfo(item)
        if not info then return end
        local value=tonumber(info.currentCharge) or 0
        current[key]=value
        if previous[key] and value<previous[key]-0.0001 then
            core.sendGlobalEvent('RequiemEnchantingWeaponChargeObserved',{
                actor=self,item=item,previousCharge=previous[key],currentCharge=value,
                perkReduction=perkReduction})
        end
    end
    local ok,item=pcall(Actor.getEquipment,self,Actor.EQUIPMENT_SLOT.CarriedRight)
    if ok then observe(item) end
    ok,item=pcall(Actor.getSelectedEnchantedItem,self)
    if ok then observe(item) end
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
    local maxOffset=math.max(0,#rows-visibleRows)
    local current=getOffset(view,offsetSection)
    local nextOffset=itemPicker.wheelOffset(current,maxOffset,vertical)
    if nextOffset~=current then setOffset(view,offsetSection,nextOffset,maxOffset) end
end

local function onKeyPress(event)
    if element and window.onKeyPress(event) then return true end
    if not element or pending or not itemPicker.keyboardAllowed(KEYBOARD_OWNER)then return false end
    local list=keyboardList
    if not list or #list.rows==0 then return false end
    local focusKey=keyboardKeys[list.view..'|'..list.section]
    local current,selected
    for index,row in ipairs(list.rows)do
        local key=list.key(row)
        if key==focusKey then current=index end
        if key==list.selectedKey then selected=index end
    end
    local direction=itemPicker.navigationDirection(event)
    if direction then
        local nextIndex,nextOffset=itemPicker.selectionStep(#list.rows,current or selected,direction,
            getOffset(list.view,list.section),visibleRows)
        if not nextIndex then return false end
        local row=list.rows[nextIndex]
        keyboardKeys[list.view..'|'..list.section]=list.key(row)
        scrollOffsets[list.view][list.section]=nextOffset
        -- Moving through a multi-effect list must not add/remove effects.
        -- Single-choice lists reuse their existing eligibility/preview path.
        if list.multiselect or nextIndex==(current or selected)then rebuild()
        else list.select(row)end
        return true
    end
    if list.multiselect and current and itemPicker.isSelectionConfirmKey(event)then
        list.select(list.rows[current]);return true
    end
    return false
end

local function onUpdate()
    if not staffProfilesReady and core.getSimulationTime()>=staffRequestAt then
        staffRequestAt=core.getSimulationTime()+balance.staffTest.recordRequestSeconds
        core.sendGlobalEvent('RequiemEnchantingStaffRequest',{actor=self})
    end
    applyWeaponChargeEfficiency()
    local keyDown=gameplayInput.booleanAction(common.enchantingActionKey)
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
    version=4,
    getCraftedStaffProfile=function(id) return craftedStaffProfiles[id] end,
    getCraftedItemProfile=function(id)return craftedItemProfiles[id]end,
    getCraftedApparelEntry=function(id)return craftedApparelEntries[id]end,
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
    engineHandlers={onFrame=window.onFrame,onInit=onInit,onLoad=onLoad,onSave=onSave,onUpdate=onUpdate,onMouseWheel=onMouseWheel,onKeyPress=onKeyPress,onInactive=destroyUi},
    eventHandlers={
        RequiemEnchantingStaffProfiles=function(data)
            receiveStaffProfiles(data)
            if element then rebuild() end
        end,
        RequiemEnchantingOpenMenu=openMenu,
        RequiemEnchantingDisenchantResult=onDisenchantResult,
        RequiemEnchantingCreateResult=onCreateResult,
        RequiemEnchantingRechargeResult=onRechargeResult,
    },
}
