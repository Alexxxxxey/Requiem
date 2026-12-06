---@omw-context player
-- Morrowind Requiem — native post-action crafting notifications.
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
local displayedRecipes = {}
local materialIndex = 1
local requestSerial = 0
local pendingRecipe = nil
local selectedHammerId = nil
local toolUiGeneration, hoveredHammer = 0, nil
local serviceMode = false
local serviceActor = nil
local VISIBLE_ROWS = 5
local layoutViewportWidth, layoutViewportHeight
local function professionWindow(key)
    return require('scripts.Requiem.crafting_window_pair').new(key,function()return element end,function()
        return ownsInterfaceMode and itemPicker.keyboardAllowed('smithing-crafting')
    end)
end
local professionWindows={smithing=professionWindow('SmithingCraft'),smelting=professionWindow('Smelting')}
local windows=professionWindows.smithing

local materialLabelKeys = {
    copper='SmithingMaterialCopper', iron='EquipmentMaterialIron', steel='EquipmentMaterialSteel', silver='EquipmentMaterialSilver',
    netch='EquipmentMaterialNetch', leather='EquipmentMaterialLeather',
    bear='EquipmentMaterialBearPelt', wolf='EquipmentMaterialWolfPelt',
    snowbear='EquipmentMaterialSnowBearPelt', snowwolf='EquipmentMaterialSnowWolfPelt',
    chitin='EquipmentMaterialChitin', bonemold='EquipmentMaterialBonemold', bone='EquipmentMaterialBone',
    dwemer='EquipmentMaterialDwemer', orcish='EquipmentMaterialOrcish', adamantium='EquipmentMaterialAdamantium',
    glass='EquipmentMaterialGlass', dreugh='EquipmentMaterialDreugh', stalhrim='EquipmentMaterialStalhrim', ebony='EquipmentMaterialEbony',
    daedric='EquipmentMaterialDaedric',
}

local function text(label, width, header, height, alignment)
    return {
        type=ui.TYPE.Text, template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={text=itemPicker.cleanDisplayText(label),autoSize=width==nil,
            size=width and util.vector2(width,height or 28) or nil,
            textSize=header and 18 or 14,textAlignH=alignment or ui.ALIGNMENT.Start,
            textAlignV=ui.ALIGNMENT.Center,textShadow=true,multiline=true,wordWrap=true},
    }
end

local function button(label, fn, width)
    return {
        type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
        props={text=itemPicker.cleanDisplayText(label),autoSize=false,size=util.vector2(width or 120,28),textSize=15,
            textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center},
        events={mouseClick=async:callback(function() if fn then fn() end;return false end)},
    }
end

local function logicalViewport()
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer=index and ui.layers[index]
    return layer and layer.size and layer.size.x>0 and layer.size.y>0 and layer.size or ui.screenSize()
end

local function layoutMetrics()
    local viewport=logicalViewport()
    local ownTools=profession=='smithing' and not serviceMode
    local subtitleHeight=viewport.y<510 and 0 or (serviceMode and 28 or 36)
    local resultHeight=112+(serviceMode and 28 or 0)
    local base=26+subtitleHeight+40+122+resultHeight+28+6*4+24
    if subtitleHeight==0 then base=base-4 end
    local available=windows.defaults(viewport,ownTools).availableHeight
    local cardHeight=itemPicker.readingHeight(available,base-80+68,80)
    base=base+cardHeight-80;resultHeight=resultHeight+cardHeight-80
    local m=windows.smithingMetrics(viewport,ownTools,base)
    m.ownTools,m.subtitleHeight,m.resultHeight,m.resultCardHeight=ownTools,subtitleHeight,resultHeight,cardHeight
    return m
end

local function windowShell(content,width,height,name)
    local shell=itemPicker.fixedWindow(content,width,height,{layer='Windows',fixed=true,gap=4,
        padding={left=12,right=12,top=10,bottom=10},arrange=ui.ALIGNMENT.Start})
    shell.name=name
    return shell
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
    if not recipe or recipe.profession == 'smelting' then return end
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

local function recipeListName(recipe)
    local name = recipeName(recipe)
    if recipe.flawlessInput then
        local input = recordInfo(recipe.flawlessInput)
        return name .. ' (' .. tostring(input and input.name or recipe.flawlessInput) .. ')'
    end
    return name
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
        local available = true
        if recipe.operation == 'gemGrinding' then
            local input = recipe.ingredients and recipe.ingredients[1]
            available = recordInfo(recipe.resultId) ~= nil and input ~= nil
                and recordInfo(input.recordId) ~= nil
        end
        if available and recipeUnlocked(recipe) then out[#out+1] = recipe end
    end
    table.sort(out, function(a,b)
        local am, bm = tostring(a.material or ''), tostring(b.material or '')
        if am ~= bm then return am < bm end
        return lower(recipeListName(a)) < lower(recipeListName(b))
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

local function recipeStatus(recipe)
    local skill = armorerBase()
    local processing = recipe.profession == 'smelting'
    local needSkill = processing and 0 or math.max(1, tonumber(recipe.skillRequirement) or 1)
    local enoughSkill = serviceMode or processing or skill >= needSkill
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
        detail = processing and L('SmithingProcessingRequirements')
            or L('SmithingCraftSkillLine', { have=tostring(math.floor(skill)), need=tostring(math.floor(needSkill)) })
    end
    return enoughSkill and enoughMaterials and enoughTool and enoughGold, enoughSkill, enoughMaterials, enoughTool, detail, tool, toolReq, serviceCost, resultValue, enoughGold
end

local function destroyElement()
    windows.finish()
    toolUiGeneration=toolUiGeneration+1;hoveredHammer=nil
    itemPicker.hideTooltip()
    itemPicker.unregisterKeyboardMenu('smithing-crafting')
    if element then element:destroy(); element=nil end
    displayedRecipes={}
    if ownsInterfaceMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode, 'Interface') end
    ownsInterfaceMode=false
    modeFrames=nil
end

function M.close()
    local cb = closeCallback
    closeCallback=nil
    destroyElement()
    if cb then pcall(cb) end
end

function M.saveState()
    -- Canonical recipes contain only plain data. Preserve an in-flight result
    -- receipt across a current save without keeping any transient window.
    return {requestSerial=requestSerial,pendingRecipe=pendingRecipe}
end

function M.loadState(saved)
    M.close()
    requestSerial=math.max(0,tonumber(saved and saved.requestSerial) or 0)
    pendingRecipe=type(saved)=='table' and saved.pendingRecipe or nil
    if pendingRecipe then profession=pendingRecipe.recipe.profession or 'smithing' end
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
        if serviceMode and playerGold() < (tonumber(serviceCost) or 0) then ui.showMessage(L('NpcServiceNotEnoughGold'),{showInDialogue=false}) end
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
        toolItem=tool and tool.item or nil,
        requiredToolQuality=toolReq and toolReq.quality or 0,
        serviceMode=serviceMode, serviceActor=serviceActor,
    })
    rebuild()
end

-- Companion tool choices remain live beside the main menu; there is no modal shield.
local function hammerList(hammers,requiredSkill,hasRequirement,requirement,metrics)
    local generation=toolUiGeneration
    local width=metrics.sideWidth-28
    local function active()
        return generation==toolUiGeneration and element~=nil and ownsInterfaceMode
            and not pendingRecipe and not serviceMode and profession=='smithing'
            and I.UI and I.UI.getMode and I.UI.getMode()=='Interface'
    end
    local rows={}
    for _,tool in ipairs(hammers) do
        local id=tool.recordId
        local available
        if hasRequirement then available=smithingTools.qualifies(tool,requiredSkill)==true end
        local condition=tostring(math.floor(tonumber(tool.condition) or 0))..'/'..tostring(math.floor(tonumber(tool.maxCondition) or 0))
        local row=itemPicker.itemRow {
            width=width,height=metrics.hammerHeight,icon=tool.record and tool.record.icon or nil,iconSize=math.min(44,metrics.hammerHeight-4),
            title=tostring((tool.record and tool.record.name) or id),wrapTitle=true,
            detail=L('ItemPickerCondition')..': '..condition,
            selected=id==selectedHammerId,available=available,
            onClick=function()
                if not active() then return end
                for _,current in ipairs(smithingTools.inventoryHammers(self)) do
                    if current.recordId==id then selectedHammerId=id;rebuild();return end
                end
            end,
        }
        row.name='smithingHammer.'..id
        row.events.mouseMove=async:callback(function(event)
            if active() then
                hoveredHammer=id
                local spec=itemPicker.itemTooltipSpec(tool.item) or {title=(tool.record and tool.record.name) or id}
                spec.width=500;spec.viewport=metrics.viewport
                spec.footer=hasRequirement and (L('SmithingToolRequired',{tool=requiredHammerName(requirement)})
                    ..' • '..L(available and 'SmithingToolSuitable' or 'SmithingToolTooWeak'))
                    or L('SmithingToolNoCurrentRequirement')
                itemPicker.showTooltip('smithing-hammer|'..id,event and event.position,spec)
            end
            return false
        end)
        row.events.focusLoss=async:callback(function()
            if generation==toolUiGeneration and hoveredHammer==id then hoveredHammer=nil;itemPicker.hideTooltip() end
            return false
        end)
        rows[#rows+1]=row
    end
    if #rows==0 then rows[1]=text(L('SmithingToolNone'),width,false) end
    local list={type=ui.TYPE.Flex,name='smithingHammerRows',
        props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(width,metrics.sideHeight-56)},content=ui.content(rows)}
    local title=text(L('SmithingToolHeader'),width,true,28)
    local panel=windowShell({title,list},
        metrics.sideWidth,metrics.sideHeight,'smithingHammerList')
    panel.events={
        mouseMove=async:callback(function()if active() then hoveredHammer='panel' end;return false end),
        focusLoss=async:callback(function()
            if generation==toolUiGeneration and hoveredHammer=='panel' then hoveredHammer=nil end
            return false
        end),
    }
    return panel,title
end

local function buildLayout()
    windows.setActions({{id='craft',label=L('SmithingCraftButton'),key='E',enabled=false},
        {id='close',label=L('SmithingTemperClose'),key='Escape',run=M.close}})
    local metrics=layoutMetrics()
    local width,innerWidth=metrics.bodyWidth,metrics.innerWidth
    local rowWidth=innerWidth-30
    VISIBLE_ROWS=metrics.visibleRows
    layoutViewportWidth,layoutViewportHeight=metrics.viewport.x,metrics.viewport.y
    local generation=toolUiGeneration
    local function active()
        return generation==toolUiGeneration and element~=nil and ownsInterfaceMode and not pendingRecipe
            and I.UI and I.UI.getMode and I.UI.getMode()=='Interface'
    end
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
        return lower(recipeListName(a.recipe)) < lower(recipeListName(b.recipe))
    end)
    displayedRecipes=filtered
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
        rows[#rows+1]=itemPicker.itemRow {
            width=rowWidth,height=58,icon=rec and rec.icon or nil,iconSize=42,
            title=recipeListName(recipe),detail=entry.status,wrapTitle=true,wrapDetail=true,
            rightText=(recipe.resultCount or 1)>1 and ('x'..tostring(recipe.resultCount)) or '',rightWidth=32,
            available=entry.canCraft and pendingRecipe==nil,selected=entry.key==selectedKey,
            tooltipKey='craft-result-list|'..entry.key,
            tooltipSpec=function() if active() then hoveredHammer=nil;return itemPicker.recordTooltipSpec(recipe.resultId,{weaponSummary=true,subtitle=L('SmithingCraftResult')}) end end,
            onClick=function()if active() then selectedKey=entry.key;rebuild() end end,
        }
    end
    if #filtered==0 then rows[1]=text(L('SmithingCraftNoRecipes'),rowWidth,false) end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,
        size=util.vector2(rowWidth,metrics.listHeight)},content=ui.content(rows)}
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#filtered,visibleRows=VISIBLE_ROWS,offset=scrollOffset,maxOffset=maxOffset,width=22,height=metrics.listHeight,
        onPointerFocus=function(focused)if focused and active() then hoveredHammer=nil end end,
        onOffsetChanged=function(value)if active() then scrollOffset=value;selectedKey=nil;rebuild() end end,
    }
    local listBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Start,autoSize=false,
            size=util.vector2(innerWidth,metrics.listHeight)},content=ui.content({listRows,scrollbar})},
    },width,metrics.listHeight+10,{padding={left=8,right=8,top=5,bottom=5}})
    listBlock.name='smithingRecipeList'
    local tabs={}
    for _,material in ipairs(materials) do tabs[#tabs+1]={id=material,label=materialName(material)} end
    local materialNav=profession=='smelting' and text(L('SmithingSmeltTitle'),width,true,40,ui.ALIGNMENT.Center)
        or itemPicker.sectionTabs {name='smithingMaterialTabs',tabs=tabs,active=currentMaterial,width=width,height=40,
            enabled=not pendingRecipe,onSelect=function(id)
                if not active() then return end
                for index,material in ipairs(materials) do
                    if material==id then materialIndex=index;scrollOffset=0;selectedKey=nil;rebuild();return end
                end
            end}

    local ingredientWidth=(innerWidth-6)/2
    local columns={{},{}}
    if selected then
        for index,req in ipairs(selected.recipe.ingredients or {}) do
            local rec=recordInfo(req.recordId)
            local have=inventoryCount(req.recordId)
            local need=math.max(0,math.floor(tonumber(req.count) or 0))
            local column=columns[math.floor((index-1)/2)+1]
            column[#column+1]=itemPicker.itemRow {
                width=ingredientWidth,height=44,icon=rec and rec.icon or nil,iconSize=32,
                title=ingredientName(req),detail=L('SmithingCraftIngredientCount',{have=tostring(have),need=tostring(need)}),
                available=have>=need,tooltipKey='craft-ingredient|'..tostring(req.recordId),
                tooltipSpec=function()if active() then hoveredHammer=nil;return itemPicker.recordTooltipSpec(req.recordId,{weaponSummary=true}) end end,
            }
        end
    end
    local ingredientColumns={}
    for _,column in ipairs(columns) do
        ingredientColumns[#ingredientColumns+1]={type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start,
            autoSize=false,size=util.vector2(ingredientWidth,90)},content=ui.content(column)}
    end
    local ingredientsBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content({
            text(L('SmithingCraftIngredients'),innerWidth,true,20),
            {type=ui.TYPE.Flex,props={horizontal=true,gap=6,arrange=ui.ALIGNMENT.Start,
                autoSize=false,size=util.vector2(innerWidth,90)},content=ui.content(ingredientColumns)},
        })},
    },width,122,{padding={left=8,right=8,top=5,bottom=5}})

    local resultContent={text(L('SmithingCraftResult'),innerWidth,true,20)}
    if selected then
        local recipe=selected.recipe
        local resultCount=math.max(1,math.floor(tonumber(recipe.resultCount) or 1))
        local title=recipeName(recipe)..(resultCount>1 and (' ×'..tostring(resultCount)) or '')
        local spec=itemPicker.recordTooltipSpec(recipe.resultId,{title=title,weaponSummary=true})
        local row=itemPicker.resultCard(spec,{
            width=innerWidth,height=metrics.resultCardHeight,update=function()if element then element:update() end end,
            available=selected.canCraft and not pendingRecipe,
        })
        row.name='smithingResultPreview';resultContent[#resultContent+1]=row
        if serviceMode then
            local resultValue,serviceCost=recipeServiceValues(recipe)
            resultContent[#resultContent+1]=text(L('NpcServiceResultValue',{value=tostring(resultValue)})..' · '..L('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..L('NpcServiceGoldHave',{have=tostring(playerGold())}),innerWidth,false,26)
        end
        windows.setActions({{id='craft',label=L('SmithingCraftButton'),key='E',enabled=selected.canCraft and not pendingRecipe,
            run=function()if active()then requestCraft(recipe)end end},
            {id='close',label=L('SmithingTemperClose'),key='Escape',run=M.close}})
    else
        resultContent[#resultContent+1]=text(L('SmithingCraftNoRecipes'),innerWidth,false,44)
    end
    local resultBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(resultContent)},
    },width,metrics.resultHeight,{padding={left=8,right=8,top=5,bottom=5},alpha=0.30})
    local footer={type=ui.TYPE.Flex,props={horizontal=true,gap=8,align=ui.ALIGNMENT.Center,arrange=ui.ALIGNMENT.Center,
        autoSize=false,size=util.vector2(width,28)},content=ui.content({
        text(#filtered>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#filtered)) or '0 / 0',80,false),
    })}
    local title=profession=='smelting' and L('SmithingSmeltTitle') or L('SmithingCraftTitle')
    local subtitle=serviceMode and L('NpcSmithingSubtitle') or (profession=='smelting' and L('SmithingSmeltSubtitle') or L('SmithingCraftSubtitle'))
    local content={text(title,width,true,26,ui.ALIGNMENT.Center),materialNav,listBlock,ingredientsBlock,resultBlock,footer}
    if metrics.subtitleHeight>0 then table.insert(content,2,text(subtitle,width,false,metrics.subtitleHeight,ui.ALIGNMENT.Center)) end
    local main=windowShell(content,metrics.mainWidth,metrics.height,'smithingMainWindow')
    main.events={mouseMove=async:callback(function()
        if active() and hoveredHammer then hoveredHammer=nil;itemPicker.hideTooltip() end
        return false
    end)}
    local tools,toolsTitle
    if metrics.ownTools then
        local needSkill=selected and math.max(1,tonumber(selected.recipe.skillRequirement) or 1) or 1
        local hammers,_,_,toolReq=hammerState(needSkill)
        tools,toolsTitle=hammerList(hammers,needSkill,selected~=nil,toolReq,metrics)
    end
    return windows.smithingWindows(main,content[1],tools,toolsTitle,metrics,rebuild,'smithingWindows')
end

rebuild=function()
    toolUiGeneration=toolUiGeneration+1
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
    itemPicker.registerKeyboardMenu('smithing-crafting',function() return element~=nil end)
end

function M.open(kind, onClose, opts)
    M.close()
    opts=opts or {}
    serviceMode=opts.serviceMode==true
    serviceActor=serviceMode and opts.serviceActor or nil
    profession = ((kind == 'Requiem Smelting') or (kind == 'smelting')) and 'smelting' or 'smithing'
    windows=professionWindows[profession]
    closeCallback=onClose
    scrollOffset=0;selectedKey=nil;materialIndex=1;selectedHammerId=nil
    rebuild()
    modeFrames=2
    if requiemDebugEnabled() then print(string.format('[Requiem:NativeCrafting] OPEN | profession=%s | service=%s | actor=%s',profession,tostring(serviceMode),tostring(serviceActor))) end
end

function M.isOpen() return element ~= nil end

function M.onKeyPress(key)
    if windows.onKeyPress and windows.onKeyPress(key) then return true end
    if not element or pendingRecipe or not ownsInterfaceMode then return false end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return false end
    if not itemPicker.keyboardAllowed('smithing-crafting') then return false end
    local direction=itemPicker.navigationDirection(key)
    if not direction then return false end
    if hoveredHammer then
        local hammers=smithingTools.inventoryHammers(self)
        local selectedIndex=1
        for index,tool in ipairs(hammers) do if tool.recordId==selectedHammerId then selectedIndex=index;break end end
        local tool=hammers[math.max(1,math.min(#hammers,selectedIndex+direction))]
        if tool and tool.recordId~=selectedHammerId then selectedHammerId=tool.recordId;rebuild() end
        return true
    end
    local selectedIndex=nil
    for index,entry in ipairs(displayedRecipes) do
        if entry.key==selectedKey then selectedIndex=index; break end
    end
    local nextIndex,nextOffset=itemPicker.selectionStep(#displayedRecipes,selectedIndex,direction,scrollOffset,VISIBLE_ROWS)
    local entry=nextIndex and displayedRecipes[nextIndex] or nil
    if entry and (entry.key~=selectedKey or nextOffset~=scrollOffset) then
        selectedKey=entry.key
        scrollOffset=nextOffset
        rebuild()
    end
    return true
end

function M.onMouseWheel(vertical, _horizontal)
    if not element or pendingRecipe or not ownsInterfaceMode then return false end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return false end
    if hoveredHammer then return true end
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
    M.onFrame()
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

function M.onFrame()
    windows.onFrame()
    if not element then return end
    if ownsInterfaceMode and I.UI and I.UI.getMode and I.UI.getMode()~='Interface' then
        M.close();return
    end
    local viewport=logicalViewport()
    if viewport.x~=layoutViewportWidth or viewport.y~=layoutViewportHeight then rebuild() end
end

function M.onCraftResult(data)
    local pending=pendingRecipe
    if not pending or tonumber(data and data.token)~=tonumber(pending.token) then return end
    pendingRecipe=nil
    if data and data.ok==true then
        if not pending.serviceMode then awardXp(pending.recipe) end

        local perCraftCount=math.max(1,math.floor(tonumber(pending.recipe.resultCount) or 1))
        local paid=math.max(0,math.floor(tonumber(data.serviceCost) or 0))
        local message=L('SmithingCraftCreated',{
            item=recipeName(pending.recipe),
            count=tostring(perCraftCount),
        })
        if paid>0 then
            message=message..' · '..L('NpcServicePaid',{cost=tostring(paid)})
        end
        -- NPC services retain Dialogue underneath Interface. Explicitly route
        -- the result to the native on-screen notification, not that dialogue.
        ui.showMessage(message,{showInDialogue=false})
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
        ui.showMessage(message,{showInDialogue=false})
        if requiemDebugEnabled() then print('[Requiem:NativeCrafting] FAILED | '..reason) end
    end
    if element then rebuild() end
end

if requiemDebugEnabled() then print('[Requiem:NativeCrafting] READY | native post-action notifications + visible result details + material tabs + right-side hammer selector') end
return M
