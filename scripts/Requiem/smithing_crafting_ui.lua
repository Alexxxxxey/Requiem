---@omw-context player
-- Morrowind Requiem v0.96z81cu — timed, accumulating in-window craft confirmation.
-- Uses Requiem recipe data and transaction authority; Crafting Framework is not
-- required for this window or for crafting execution.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.crafting_recipe_catalog')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local smithingCommon = require('scripts.Requiem.smithing_perk_common')
local smithingXp = require('scripts.Requiem.smithing_xp')
local smithingTools = require('scripts.Requiem.smithing_tools')
local uiStyle = require('scripts.Requiem.ui_style')
local servicePricing = require('scripts.Requiem.service_pricing')

local Actor, NPC = types.Actor, types.NPC
local L = core.l10n('Requiem')
local M = {}

local element = nil
local ownsInterfaceMode = false
local modeFrames = nil
local closeCallback = nil
local profession = 'smithing'
local scrollOffset = 0
local selectedKey = nil
local materialIndex = 1
local requestSerial = 0
local pendingRecipe = nil
local selectedHammerId = nil
local serviceMode = false
local serviceActor = nil
local craftNotice = nil
local craftNoticeTimer = 0
local craftNoticeSeriesKey = nil
local craftNoticeSeriesCount = 0
local craftNoticeSeriesPaid = 0
local VISIBLE_ROWS = 5

local smithingNoticeCfg = (((balance or {}).perks or {}).smithing or {}).craftNotifications or {}

local function successNoticeSeconds()
    return math.max(0.1, tonumber(smithingNoticeCfg.successSeconds) or 3.0)
end

local function failureNoticeSeconds()
    return math.max(0.1, tonumber(smithingNoticeCfg.failureSeconds) or 4.0)
end

local function resetCraftNoticeSeries()
    craftNoticeSeriesKey=nil
    craftNoticeSeriesCount=0
    craftNoticeSeriesPaid=0
end

local materialLabelKeys = {
    iron='EquipmentMaterialIron', steel='EquipmentMaterialSteel', silver='EquipmentMaterialSilver',
    netch='EquipmentMaterialNetch', leather='EquipmentMaterialLeather',
    bear='EquipmentMaterialBearPelt', wolf='EquipmentMaterialWolfPelt',
    snowbear='EquipmentMaterialSnowBearPelt', snowwolf='EquipmentMaterialSnowWolfPelt',
    chitin='EquipmentMaterialChitin', bonemold='EquipmentMaterialBonemold', bone='EquipmentMaterialBone',
    dwemer='EquipmentMaterialDwemer', orcish='EquipmentMaterialOrcish', adamantium='EquipmentMaterialAdamantium',
    glass='EquipmentMaterialGlass', dreugh='EquipmentMaterialDreugh', stalhrim='EquipmentMaterialStalhrim', ebony='EquipmentMaterialEbony',
    daedric='EquipmentMaterialDaedric',
}

local function text(label, width, header)
    return {
        type=ui.TYPE.Text, template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={ text=tostring(label or ''), autoSize=width==nil, size=width and util.vector2(width,28) or nil,
            textSize=header and 18 or 14, textAlignV=ui.ALIGNMENT.Center, textShadow=true },
    }
end

local function button(label, fn, width)
    return {
        type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
        props={ text=tostring(label or ''), autoSize=false, size=util.vector2(width or 120,28), textSize=15,
            textAlignH=ui.ALIGNMENT.Center, textAlignV=ui.ALIGNMENT.Center },
        events={ mouseClick=async:callback(function() if fn then fn() end; return false end) },
    }
end

local function lower(v) return string.lower(tostring(v or '')) end

local function armorerBase()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, 'armorer')
        if ok and value ~= nil then return math.max(0, tonumber(value) or 0) end
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.armorer
    if getter then
        local ok, stat = pcall(getter, self)
        if ok and stat then return math.max(0, tonumber(stat.base) or 0) end
    end
    return 0
end

local function learningMultiplier()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillProgress) == 'function' then
        local ok, progress = pcall(leveling.getSkillProgress, 'armorer')
        if ok and type(progress) == 'table' then return math.max(0, tonumber(progress.learningMultiplier) or 1) end
    end
    return 1
end

local function awardXp(recipe)
    if not recipe then return end
    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.addSkillXp) ~= 'function' then return end
    local breakdown = smithingXp.breakdown(recipe.resultId, 'crafting', {
        complexity=recipe.complexity == 'normal' and 'ordinary' or recipe.complexity,
        material=recipe.material,
    })
    local raw = math.max(0, tonumber(breakdown.xp) or 0)
    if raw <= 0 then return end
    local xp = raw * learningMultiplier()
    if pcall(leveling.addSkillXp, 'armorer', xp) then
        if requiemDebugEnabled() then print(string.format('[Requiem:SmithingXP] NATIVE CRAFT | result=%s | +%.3f', tostring(recipe.resultId), xp)) end
    end
end

local function perkForRecipe(recipe)
    local group = recipe and smithingCommon.byKey[tostring(recipe.perkKey or '')] or nil
    return group and group.perkId or nil
end

local function recipeUnlocked(recipe)
    -- Paid NPC service currently ignores the PLAYER's books/perks. Later NPC
    -- capability profiles will replace this unconditional service-mode access.
    if serviceMode then return true end
    if recipe.profession == 'smelting' then return true end

    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function'
        or type(perks.hasSmithingKnowledge) ~= 'function'
    then
        return false
    end

    local knowledge = tostring(recipe.knowledge or '')
    if knowledge == '' or perks.hasSmithingKnowledge(knowledge) ~= true then
        return false
    end

    local perkId = perkForRecipe(recipe)
    if not perkId then return false end
    local ok, active = pcall(perks.isActive, perkId)
    return ok and active == true
end

local function recordInfo(recordId)
    local rec, kind = itemPicker.recordInfo(recordId)
    return rec, kind
end

local function recipeName(recipe)
    local rec = recordInfo(recipe.resultId)
    return tostring(rec and rec.name or recipe.resultId or '?')
end

local function materialName(key)
    if key == '__none__' then return L('SmithingCraftNoMaterial') end
    local lkey = materialLabelKeys[key]
    return lkey and L(lkey) or tostring(key or '?')
end

local function availableRecipes()
    local src = profession == 'smelting' and catalog.smelting or catalog.smithing
    local out = {}
    for _, recipe in ipairs(src or {}) do
        if recipeUnlocked(recipe) then out[#out+1] = recipe end
    end
    table.sort(out, function(a,b)
        local am, bm = tostring(a.material or ''), tostring(b.material or '')
        if am ~= bm then return am < bm end
        return lower(recipeName(a)) < lower(recipeName(b))
    end)
    return out
end

local function materialsFor(recipes)
    if profession == 'smelting' then return { 'smelting' } end
    local seen, out = {}, {}
    for _, recipe in ipairs(recipes or {}) do
        local key = tostring(recipe.material or '')
        if key ~= '' and not seen[key] then seen[key]=true; out[#out+1]=key end
    end
    table.sort(out, function(a,b) return lower(materialName(a)) < lower(materialName(b)) end)
    if #out == 0 then out[1] = '__none__' end
    return out
end

local function inventoryCount(recordId)
    local inv = Actor.inventory(self)
    local ok, count = pcall(function() return inv:countOf(recordId) end)
    return ok and math.max(0, math.floor(tonumber(count) or 0)) or 0
end

local function playerGold()
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    local ok, value = pcall(function() return inv:countOf('gold_001') end)
    return ok and math.max(0, math.floor(tonumber(value) or 0)) or 0
end

local function recipeServiceValues(recipe)
    local resultValue = servicePricing.smithingCraftValue(recipe and recipe.resultId, recipe and recipe.resultCount or 1)
    return resultValue, servicePricing.serviceCost(resultValue, 'smithing')
end

local rebuild

local function ingredientName(req)
    local rec = recordInfo(req.recordId)
    return tostring(rec and rec.name or req.recordId or '?')
end

local function requiredHammerName(req)
    if not req then return '-' end
    local rec = recordInfo(req.recordId)
    return tostring(rec and rec.name or req.recordId or '?')
end

local function hammerState(requiredSkill)
    local hammers = smithingTools.inventoryHammers(self)
    local selected = smithingTools.select(hammers, selectedHammerId)
    if selected then selectedHammerId = selected.recordId end
    local ok, req = smithingTools.qualifies(selected, requiredSkill)
    return hammers, selected, ok, req
end

local function cycleHammer(delta)
    local hammers = smithingTools.inventoryHammers(self)
    local selected = smithingTools.cycle(hammers, selectedHammerId, delta)
    selectedHammerId = selected and selected.recordId or nil
    rebuild()
end

local function recipeStatus(recipe)
    local skill = armorerBase()
    local needSkill = math.max(1, tonumber(recipe.skillRequirement) or 1)
    local enoughSkill = serviceMode or skill >= needSkill
    local enoughMaterials = true
    for _, req in ipairs(recipe.ingredients or {}) do
        if inventoryCount(req.recordId) < (tonumber(req.count) or 0) then enoughMaterials = false; break end
    end
    local enoughTool, tool, toolReq = true, nil, nil
    if profession == 'smithing' and not serviceMode then
        local _hammers
        _hammers, tool, enoughTool, toolReq = hammerState(needSkill)
    end
    local detail
    local enoughGold = true
    local resultValue, serviceCost = 0, 0
    if serviceMode then
        resultValue, serviceCost = recipeServiceValues(recipe)
        enoughGold = playerGold() >= serviceCost
        detail = L('NpcServiceResultValue',{value=tostring(resultValue)}) .. ' • ' .. L('NpcServiceCost',{cost=tostring(serviceCost)})
        if not enoughGold then detail = detail .. ' • ' .. L('NpcServiceNotEnoughGold') end
    else
        detail = L('SmithingCraftSkillLine', { have=tostring(math.floor(skill)), need=tostring(math.floor(needSkill)) })
    end
    return enoughSkill and enoughMaterials and enoughTool and enoughGold, enoughSkill, enoughMaterials, enoughTool, detail, tool, toolReq, serviceCost, resultValue, enoughGold
end

local function destroyElement()
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    if ownsInterfaceMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode, 'Interface') end
    ownsInterfaceMode=false
    modeFrames=nil
end

function M.close()
    local cb = closeCallback
    closeCallback=nil
    pendingRecipe=nil
    destroyElement()
    if cb then pcall(cb) end
end

local function selectFirst(filtered, first)
    local found = nil
    for _, r in ipairs(filtered) do if r.key == selectedKey then found=r; break end end
    if not found and filtered[first] then selectedKey=filtered[first].key; found=filtered[first] end
    return found
end

local function requestCraft(recipe)
    if pendingRecipe then return end
    local canCraft, _, _, _, _, tool, toolReq, serviceCost, resultValue = recipeStatus(recipe)
    if not canCraft then
        if serviceMode and playerGold() < (tonumber(serviceCost) or 0) then ui.showMessage(L('NpcServiceNotEnoughGold')) end
        return
    end
    requestSerial=requestSerial+1
    pendingRecipe={ token=requestSerial, recipe=recipe, serviceMode=serviceMode, serviceCost=serviceCost, resultValue=resultValue }
    local ingredients={}
    for _, req in ipairs(recipe.ingredients or {}) do
        ingredients[#ingredients+1]={ recordId=req.recordId, count=req.count }
    end
    core.sendGlobalEvent('RequiemSmithingCraftRequest', {
        actor=self, token=requestSerial, resultId=recipe.resultId, resultCount=recipe.resultCount or 1,
        ingredients=ingredients, profession=recipe.profession, material=recipe.material, complexity=recipe.complexity,
        toolRecordId=tool and tool.recordId or nil,
        requiredToolQuality=toolReq and toolReq.quality or 0,
        serviceMode=serviceMode, serviceActor=serviceActor,
    })
    rebuild()
end

local function buildLayout()
    local all = availableRecipes()
    local materials = materialsFor(all)
    if materialIndex < 1 then materialIndex=1 end
    if materialIndex > #materials then materialIndex=#materials end
    local currentMaterial=materials[materialIndex]

    local filtered={}
    for _, recipe in ipairs(all) do
        if profession == 'smelting' or recipe.material == currentMaterial then
            local canCraft, skillOk, matsOk, toolOk, detail, tool, toolReq = recipeStatus(recipe)
            local status = detail
            if serviceMode then
                status = detail .. ' • ' .. (matsOk and L('SmithingCraftMaterialsReady') or L('SmithingCraftMaterialsMissing'))
            elseif canCraft then
                status = detail .. ' • ' .. L('SmithingCraftMaterialsReady')
            elseif not skillOk then
                status = detail
            elseif not matsOk then
                status = detail .. ' • ' .. L('SmithingCraftMaterialsMissing')
            elseif profession == 'smithing' and not toolOk then
                status = L('SmithingToolRequired', { tool=requiredHammerName(toolReq) })
                    .. ' • ' .. (tool and L('SmithingToolTooWeak') or L('SmithingToolActionBlocked'))
            end
            filtered[#filtered+1]={
                key=recipe.key,
                recipe=recipe,
                canCraft=canCraft,
                status=status,
            }
        end
    end
    table.sort(filtered, function(a,b)
        if a.canCraft ~= b.canCraft then return a.canCraft == true end
        return lower(recipeName(a.recipe)) < lower(recipeName(b.recipe))
    end)
    local maxOffset=math.max(0,#filtered-VISIBLE_ROWS)
    scrollOffset=math.max(0,math.min(scrollOffset,maxOffset))
    local first=scrollOffset+1
    local last=math.min(#filtered, first+VISIBLE_ROWS-1)
    local selected=selectFirst(filtered, first)

    local rows={}
    for i=first,last do
        local entry=filtered[i]
        local recipe=entry.recipe
        local rec=recordInfo(recipe.resultId)
        local disabledColor = entry.canCraft and nil or itemPicker.disabledTextColor
        rows[#rows+1]=itemPicker.itemRow {
            width=620,height=50,icon=rec and rec.icon or nil,iconSize=42,
            title=recipeName(recipe), detail=entry.status,
            rightText=(recipe.resultCount or 1)>1 and ('x'..tostring(recipe.resultCount)) or '', rightWidth=44,
            titleColor=disabledColor, detailColor=disabledColor, rightTextColor=disabledColor,
            selected=entry.key==selectedKey,
            tooltipKey='craft-result-list|'..entry.key,
            tooltipSpec=itemPicker.recordTooltipSpec(recipe.resultId, { subtitle=L('SmithingCraftResult') }),
            onClick=function() selectedKey=entry.key; rebuild() end,
        }
    end
    if #filtered==0 then rows[#rows+1]=text(L('SmithingCraftNoRecipes'),620,false) end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(620,264)},content=ui.content(rows)}
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#filtered,visibleRows=VISIBLE_ROWS,offset=scrollOffset,maxOffset=maxOffset,width=22,height=264,
        onOffsetChanged=function(value) scrollOffset=value; selectedKey=nil; rebuild() end,
    }
    local listBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(650,264)},content=ui.content({listRows,scrollbar})},
    },666,279,{padding={left=8,right=8,top=7,bottom=7}})

    local materialNav
    if profession == 'smelting' then
        materialNav={type=ui.TYPE.Flex,props={horizontal=true,arrange=ui.ALIGNMENT.Center},content=ui.content({text(L('SmithingSmeltTitle'),260,true)})}
    elseif currentMaterial == '__none__' then
        materialNav={type=ui.TYPE.Flex,props={horizontal=true,arrange=ui.ALIGNMENT.Center},content=ui.content({
            text(L('SmithingCraftMaterial')..': '..materialName(currentMaterial),380,true),
        })}
    else
        materialNav={type=ui.TYPE.Flex,props={horizontal=true,gap=10,arrange=ui.ALIGNMENT.Center},content=ui.content({
            button('<',function() materialIndex=materialIndex-1;if materialIndex<1 then materialIndex=#materials end;scrollOffset=0;selectedKey=nil;rebuild() end,50),
            text(L('SmithingCraftMaterial')..': '..materialName(currentMaterial),260,true),
            button('>',function() materialIndex=materialIndex+1;if materialIndex>#materials then materialIndex=1 end;scrollOffset=0;selectedKey=nil;rebuild() end,50),
        })}
    end

    local ingredientRows={}
    if selected then
        for _, req in ipairs((selected.recipe and selected.recipe.ingredients) or {}) do
            local rec=recordInfo(req.recordId)
            local have=inventoryCount(req.recordId)
            local need=math.max(0,math.floor(tonumber(req.count) or 0))
            ingredientRows[#ingredientRows+1]=itemPicker.itemRow {
                width=320,height=42,icon=rec and rec.icon or nil,iconSize=34,
                title=ingredientName(req), detail=L('SmithingCraftIngredientCount',{have=tostring(have),need=tostring(need)}),
                selected=false, rightText=have>=need and '✓' or '!', rightWidth=28,
                tooltipKey='craft-ingredient|'..tostring(req.recordId),
                tooltipSpec=itemPicker.recordTooltipSpec(req.recordId),
            }
        end
    end
    local ingredientBody
    if #ingredientRows==0 then
        ingredientBody=text('-',650,false)
    else
        local columns={}
        for index,row in ipairs(ingredientRows) do
            local columnIndex=math.floor((index-1)/2)+1
            columns[columnIndex]=columns[columnIndex] or {}
            columns[columnIndex][#columns[columnIndex]+1]=row
        end
        local columnWidgets={}
        for _,rowsForColumn in ipairs(columns) do
            columnWidgets[#columnWidgets+1]={
                type=ui.TYPE.Flex,
                props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(320,86)},
                content=ui.content(rowsForColumn),
            }
        end
        ingredientBody={type=ui.TYPE.Flex,props={horizontal=true,gap=6,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(650,86)},content=ui.content(columnWidgets)}
    end
    -- Reserve exactly two ingredient slots vertically; additional ingredients
    -- continue to the right so the rest of the window never shifts.
    local ingredientHeight = 130
    local ingredientsBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start},content=ui.content({
            text(L('SmithingCraftIngredients'),650,true),
            ingredientBody,
        })},
    },666,ingredientHeight,{padding={left=8,right=8,top=5,bottom=5}})

    local toolBlock = nil
    if profession == 'smithing' and not serviceMode then
        local needSkill = selected and math.max(1, tonumber((selected.recipe and selected.recipe.skillRequirement) or 1) or 1) or 1
        local hammers, tool, toolOk, toolReq = hammerState(needSkill)
        local reqName = requiredHammerName(toolReq)
        local toolRow
        if tool then
            local toolName = tostring((tool.record and tool.record.name) or tool.recordId)
            local detail = L('SmithingToolRequired', { tool=reqName }) .. ' • ' .. (toolOk and L('SmithingToolSuitable') or L('SmithingToolTooWeak'))
            toolRow = itemPicker.itemRow {
                width=530,height=48,icon=tool.record and tool.record.icon or nil,iconSize=40,
                title=toolName,detail=detail,rightText=(tonumber(tool.count) or 1)>1 and ('x'..tostring(tool.count)) or '',rightWidth=34,
                selected=true,item=tool.item,tooltipKey='smithing-hammer|'..tool.recordId,
            }
        else
            toolRow = itemPicker.itemRow {
                width=530,height=48,title=L('SmithingToolNone'),
                detail=L('SmithingToolRequired', { tool=reqName }), selected=false,
            }
        end
        local selector = {type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Center},content=ui.content({
            button('<',function() cycleHammer(-1) end,48), toolRow, button('>',function() cycleHammer(1) end,48),
        })}
        toolBlock=itemPicker.area({
            {type=ui.TYPE.Flex,props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start},content=ui.content({
                text(L('SmithingToolHeader'),650,true), selector,
            })},
        },666,92,{padding={left=8,right=8,top=5,bottom=5}})
    end

    local resultContent={}
    local craftButton=nil
    resultContent[#resultContent+1]=text(L('SmithingCraftResult'),650,true,20)
    if selected then
        local recipe = selected.recipe
        local canCraft=selected.canCraft
        local resultCount=math.max(1,math.floor(tonumber(recipe.resultCount) or 1))
        local resultTitle=recipeName(recipe)
        if resultCount > 1 then resultTitle=resultTitle..' ×'..tostring(resultCount) end
        local resultSpec=itemPicker.recordTooltipSpec(recipe.resultId,{title=resultTitle})
        resultContent[#resultContent+1]=itemPicker.resultCard(resultSpec,{
            width=650,height=58,
        })
        if serviceMode then
            local resultValue, serviceCost=recipeServiceValues(recipe)
            resultContent[#resultContent+1]=text(L('NpcServiceResultValue',{value=tostring(resultValue)})..' · '..L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),650,false)
        end
        craftButton=button(canCraft and not pendingRecipe and L('SmithingCraftButton') or '-',function() requestCraft(recipe) end,140)
    else
        resultContent[#resultContent+1]=text(L('SmithingCraftNoRecipes'),650,false,58,ui.ALIGNMENT.Center)
        craftButton=button('-',nil,140)
    end
    local resultBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(resultContent)},
    },666,serviceMode and 120 or 92,{padding={left=8,right=8,top=6,bottom=6},alpha=0.30})
    local noticeText = craftNotice or ' '
    local noticeBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,arrange=ui.ALIGNMENT.Center},content=ui.content({
            text(noticeText,650,craftNotice~=nil),
        })},
    },666,42,{padding={left=8,right=8,top=6,bottom=6},alpha=craftNotice and 0.30 or 0.0})

    local actionBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,arrange=ui.ALIGNMENT.End},content=ui.content({craftButton})},
    },666,42,{padding={left=8,right=8,top=7,bottom=7},alpha=0.0})

    local footer={type=ui.TYPE.Flex,props={horizontal=true,gap=10,arrange=ui.ALIGNMENT.Center},content=ui.content({
        text(#filtered>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#filtered)) or '0 / 0',130,false),
        button(L('SmithingTemperClose'),M.close,120),
    })}

    local title=profession=='smelting' and L('SmithingSmeltTitle') or L('SmithingCraftTitle')
    local subtitle=serviceMode and L('NpcSmithingSubtitle') or (profession=='smelting' and L('SmithingSmeltSubtitle') or L('SmithingCraftSubtitle'))
    local content={
        text(title,nil,true), text(subtitle,nil,false), text(L('ItemPickerHoverHint'),nil,false),
        materialNav,listBlock,ingredientsBlock,
    }
    if toolBlock then content[#content+1]=toolBlock end
    content[#content+1]=resultBlock
    content[#content+1]=noticeBlock
    content[#content+1]=actionBlock
    content[#content+1]=footer
    local windowHeight = (profession=='smelting' and 868 or 962) + (serviceMode and 28 or 0)
    return itemPicker.fixedWindow(content,706,windowHeight,{layer='Windows'})
end

rebuild=function()
    itemPicker.hideTooltip()
    if element then
        -- Keep the root UI element alive while the scrollbar thumb is being
        -- dragged. Destroy/recreate here loses mouse capture after the first
        -- offset change, so a drag advances only one row. Alchemy already uses
        -- this live-layout update path and supports continuous thumb dragging.
        element.layout=buildLayout()
        element:update()
    else
        element=ui.create(buildLayout(),{noWarnUnused=true})
    end
end

function M.open(kind, onClose, opts)
    M.close()
    opts=opts or {}
    serviceMode=opts.serviceMode==true
    serviceActor=serviceMode and opts.serviceActor or nil
    profession = ((kind == 'Requiem Smelting') or (kind == 'smelting')) and 'smelting' or 'smithing'
    closeCallback=onClose
    scrollOffset=0;selectedKey=nil;materialIndex=1;pendingRecipe=nil;selectedHammerId=nil
    craftNotice=nil;craftNoticeTimer=0;resetCraftNoticeSeries()
    rebuild()
    modeFrames=2
    if requiemDebugEnabled() then print(string.format('[Requiem:NativeCrafting] OPEN | profession=%s | service=%s | actor=%s',profession,tostring(serviceMode),tostring(serviceActor))) end
end

function M.isOpen() return element ~= nil end

function M.onMouseWheel(vertical, _horizontal)
    if not element then return false end
    local all=availableRecipes()
    local materials=materialsFor(all)
    if materialIndex < 1 then materialIndex=1 end
    if materialIndex > #materials then materialIndex=#materials end
    local currentMaterial=materials[materialIndex]
    local filtered={}
    for _,recipe in ipairs(all) do
        if profession=='smelting' or recipe.material==currentMaterial then filtered[#filtered+1]=recipe end
    end
    local maxOffset=math.max(0,#filtered-VISIBLE_ROWS)
    local nextOffset=itemPicker.wheelOffset(scrollOffset,maxOffset,vertical)
    if nextOffset~=scrollOffset then
        scrollOffset=nextOffset
        selectedKey=nil
        rebuild()
    end
    return true
end

function M.update(_dt)
    local dt = math.max(0, tonumber(_dt) or 0)
    if craftNotice and craftNoticeTimer > 0 then
        craftNoticeTimer = craftNoticeTimer - dt
        if craftNoticeTimer <= 0 then
            craftNotice=nil
            craftNoticeTimer=0
            resetCraftNoticeSeries()
            if element then rebuild() end
        end
    end
    if modeFrames then
        modeFrames=modeFrames-1
        if modeFrames<=0 then
            modeFrames=nil
            if element and I.UI and I.UI.addMode then ownsInterfaceMode=pcall(I.UI.addMode,'Interface',{windows={}}) end
        end
    end
    -- In NPC-service mode Dialogue stays below our Interface host. Esc pops
    -- Interface and exposes Dialogue, so waiting for getMode()==nil leaves the
    -- crafting window orphaned on screen. Any loss of the Interface host closes it.
    if element and ownsInterfaceMode and I.UI and I.UI.getMode then
        local mode=I.UI.getMode()
        if mode~='Interface' then
            if requiemDebugEnabled() then print(string.format('[Requiem:NativeCrafting] CLOSE | host-mode-lost | current=%s | service=%s',tostring(mode),tostring(serviceMode))) end
            M.close()
        end
    end
end

function M.onCraftResult(data)
    local pending=pendingRecipe
    if not pending or tonumber(data and data.token)~=tonumber(pending.token) then return end
    pendingRecipe=nil
    if data and data.ok==true then
        if not pending.serviceMode then awardXp(pending.recipe) end

        local perCraftCount=math.max(1,math.floor(tonumber(pending.recipe.resultCount) or 1))
        local paid=math.max(0,math.floor(tonumber(data.serviceCost) or 0))
        local seriesKey=table.concat({
            tostring(profession),
            tostring(pending.recipe.key or pending.recipe.resultId or '?'),
            pending.serviceMode and 'service' or 'self',
        },'|')

        if craftNoticeSeriesKey==seriesKey and craftNotice~=nil and craftNoticeTimer>0 then
            craftNoticeSeriesCount=craftNoticeSeriesCount+perCraftCount
            craftNoticeSeriesPaid=craftNoticeSeriesPaid+paid
        else
            craftNoticeSeriesKey=seriesKey
            craftNoticeSeriesCount=perCraftCount
            craftNoticeSeriesPaid=paid
        end

        local message=L('SmithingCraftCreated',{
            item=recipeName(pending.recipe),
            count=tostring(craftNoticeSeriesCount),
        })
        if craftNoticeSeriesPaid>0 then
            message=message..' · '..L('NpcServicePaid',{cost=tostring(craftNoticeSeriesPaid)})
        end
        craftNotice=L('SmithingCraftNoticeSuccess')..': '..message
        craftNoticeTimer=successNoticeSeconds()

        -- While the Requiem crafting window is visible, the in-window notice is
        -- authoritative. Avoid queueing native messages that only become visible
        -- after the player closes the NPC service window.
        if not element then ui.showMessage(message) end
    else
        local reason=tostring(data and data.reason or 'unknown')
        local message
        if reason=='not-enough-gold' then
            message=L('NpcServiceNotEnoughGold')
        elseif reason=='missing_tool' or reason=='tool_too_weak' then
            message=L('SmithingToolActionBlocked')
        else
            message=L('SmithingCraftTransactionFailed')
        end
        resetCraftNoticeSeries()
        craftNotice=L('SmithingCraftNoticeFailure')..': '..message
        craftNoticeTimer=failureNoticeSeconds()
        if not element then ui.showMessage(message) end
        if requiemDebugEnabled() then print('[Requiem:NativeCrafting] FAILED | '..reason) end
    end
    if element then rebuild() end
end

if requiemDebugEnabled() then print('[Requiem:NativeCrafting] READY | v0.96z81cu | timed accumulating craft confirmation + no delayed native service-message queue + craft/smelt actionable-first sorting + gray blocked rows + fixed material layout + selectable hammer technical gate') end
return M
