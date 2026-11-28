---@omw-context player
-- Morrowind Requiem v0.96z81bh — Cooking UI in the same visual/interaction
-- language as Requiem's native Crafting menu.
--
-- Intentional differences from Smithing:
--   * no skill requirement;
--   * no perk/book requirement;
--   * no material-tab requirement;
--   * no hammer/tool selector;
--   * recipe availability depends only on owned ingredients.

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

local common = require('scripts.Requiem.guard_common')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local data = require('scripts.Requiem.cooking_data')
local foodEffectsData = require('scripts.Requiem.food_effects_data')
local balance = require('scripts.Requiem.balance_config')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local racial = require('scripts.Requiem.racial_traits')

local Actor = types.Actor
local L = core.l10n('Requiem')
local TAG = '[Requiem:Cooking] '
local visibleRows = 5
local foodCfg = balance.cooking or {}

local element = nil
local ownsMode = false
local modeFrames = nil
local keyWasDown = false
local source = 'hotkey'
local worldActivator = nil
local scrollOffset = 0
local selectedKey = nil
local displayedEntries = {}
local requestSerial = 0
local pendingRecipe = nil
local rebuild
local window = require('scripts.Requiem.service_window').new('RequiemCooking', function() return element end,
    function() return ownsMode and itemPicker.keyboardAllowed('cooking') end, function() rebuild() end)

local function lower(v) return string.lower(tostring(v or '')) end

local function text(label, width, header)
    return {
        type=ui.TYPE.Text,
        template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={
            text=tostring(label or ''), autoSize=width==nil,
            size=width and util.vector2(width,28) or nil,
            textSize=header and 18 or 14,
            textAlignV=ui.ALIGNMENT.Center,
            textShadow=true,
        },
    }
end

local function button(label, fn, width, disabled)
    return {
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textHeader,
        props={
            text=tostring(label or ''), autoSize=false,
            size=util.vector2(width or 120,28), textSize=15,
            textAlignH=ui.ALIGNMENT.Center, textAlignV=ui.ALIGNMENT.Center,
            textColor=disabled and itemPicker.disabledTextColor or nil,
        },
        events={mouseClick=async:callback(function()
            if not disabled and fn then fn() end
            return false
        end)},
    }
end

local function inventoryCount(recordId)
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    local ok, count = pcall(inv.countOf, inv, recordId)
    return ok and math.max(0, math.floor(tonumber(count) or 0)) or 0
end

local function recordInfo(recordId)
    local rec = itemPicker.recordInfo(recordId)
    return rec
end

local function recipeName(recipe)
    local rec = recordInfo(recipe and recipe.resultId)
    return tostring(rec and rec.name or (recipe and recipe.resultNameKey and L(recipe.resultNameKey)) or recipe and recipe.resultId or '?')
end

local function ingredientName(req)
    local rec = recordInfo(req and req.recordId)
    return tostring(rec and rec.name or req and req.recordId or '?')
end


local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0 end
    return value
end

local function foodDurationSeconds(row)
    local key = lower(row and row.duration or 'raw')
    if key == 'cooked' then return math.max(1, math.floor(number(foodCfg.cookedDurationSeconds, 600))) end
    if key == 'complex' then return math.max(1, math.floor(number(foodCfg.complexDishDurationSeconds, 1200))) end
    return math.max(1, math.floor(number(foodCfg.rawDurationSeconds, 300)))
end

local function foodMagickaBlocked()
    if foodCfg.stuntedMagickaBlocksFoodMagicka == false then return false end
    local effects = Actor.activeEffects(self)
    if not effects then return false end
    local ok, effect = pcall(effects.getEffect, effects, core.magic.EFFECT_TYPE.StuntedMagicka)
    return ok and effect ~= nil and (tonumber(effect.magnitude) or 0.0) > 0.0
end

local function effectIcon(effectId)
    local ok, rec = pcall(function() return core.magic.effects.records[effectId] end)
    if ok then return magicIcons.effect(rec) end
    return nil
end

local function categoryEffect(category, duration, contribution)
    category = lower(category)
    if category == 'meat' then
        local magnitude = math.floor(number(foodCfg.meatCarryWeightBonus, 15) + 0.5)
        local textValue = contribution and L('CookingContributionMeat',{magnitude=tostring(magnitude)})
            or L('FoodTooltipMeat',{magnitude=tostring(magnitude),duration=tostring(duration)})
        return textValue, effectIcon((((balance.pureBonuses or {}).effects or {}).carryWeight or {}).id or 'requiem_carry_weight')
    elseif category == 'insect' then
        if foodMagickaBlocked() then
            local textValue = contribution and L('CookingContributionInsectAtronach') or L('FoodTooltipInsectAtronach')
            return textValue, effectIcon('stuntedmagicka') or effectIcon('restoremagicka')
        end
        local magnitude = number(foodCfg.insectMagickaRegenPerSecond, 1)
        local textValue = contribution and L('CookingContributionInsect',{magnitude=tostring(magnitude)})
            or L('FoodTooltipInsect',{magnitude=tostring(magnitude),duration=tostring(duration)})
        return textValue, effectIcon('restoremagicka')
    elseif category == 'flour' then
        local magnitude = number(foodCfg.flourStaminaRegenPerSecond, 1)
        local textValue = contribution and L('CookingContributionFlour',{magnitude=tostring(magnitude)})
            or L('FoodTooltipFlour',{magnitude=tostring(magnitude),duration=tostring(duration)})
        return textValue, effectIcon('restorefatigue')
    elseif category == 'vegan' then
        local magnitude = math.floor(number(foodCfg.veganDiseaseResistancePercent, 40) + 0.5)
        local textValue = contribution and L('CookingContributionVegan',{magnitude=tostring(magnitude)})
            or L('FoodTooltipVegan',{magnitude=tostring(magnitude),duration=tostring(duration)})
        return textValue, effectIcon('resistcommondisease')
    elseif category == 'sweets' then
        local magicka = math.floor(number(foodCfg.sweetsMagickaRestore, 50) + 0.5)
        local stamina = math.floor(number(foodCfg.sweetsStaminaRestore, 50) + 0.5)
        if foodMagickaBlocked() then
            local textValue = contribution and L('CookingContributionSweetsAtronach',{stamina=tostring(stamina)})
                or L('FoodTooltipSweetsAtronach',{stamina=tostring(stamina)})
            return textValue, effectIcon('restorefatigue')
        end
        local textValue = contribution and L('CookingContributionSweets',{magicka=tostring(magicka),stamina=tostring(stamina)})
            or L('FoodTooltipSweets',{magicka=tostring(magicka),stamina=tostring(stamina)})
        return textValue, effectIcon('restoremagicka')
    end
    return tostring(category), nil
end

local function effectRowsFor(recordId, fallbackCategories)
    local row = foodEffectsData.get(recordId)
    local categories = row and row.categories or fallbackCategories
    if type(categories) ~= 'table' or #categories == 0 then return {} end
    local duration = row and foodDurationSeconds(row) or nil
    local contribution = row == nil
    local rows = {}
    for _, category in ipairs(categories) do
        local line, icon = categoryEffect(category, duration, contribution)
        rows[#rows+1] = {label=line, icon=icon}
    end
    return rows
end


local function rawMeatSafeForCurrentRace()
    if not types.NPC.objectIsInstance(self) then return false end
    local ok, record = pcall(types.NPC.record, self)
    if not ok or not record then return false end
    local race = racial.normalizeRace(record.race)
    return ((((foodCfg.foodPoisoning or {}).immuneRaces) or {})[race] == true)
end

local function effectSummaryFor(recordId, fallbackCategories)
    local row = foodEffectsData.get(recordId)
    local categories = row and row.categories or fallbackCategories
    if type(categories) ~= 'table' or #categories == 0 then return '' end
    local parts = {}
    local rawMeat = false
    for _, category in ipairs(categories) do
        category = lower(category)
        if row and category == 'meat' and lower(row.duration or 'raw') == 'raw' then rawMeat = true end
        local line = categoryEffect(category, nil, true)
        parts[#parts+1] = tostring(line or '')
    end
    if rawMeat and ((foodCfg.foodPoisoning or {}).rawMeatEnabled ~= false) then
        parts[#parts+1] = rawMeatSafeForCurrentRace()
            and L('CookingContributionRawMeatSafeForRace')
            or L('CookingContributionRawMeatPoisonRisk')
    end
    return table.concat(parts, ' • ')
end

local function recipeRecordsAvailable(recipe)
    if not recipe or not recordInfo(recipe.resultId) then return false end
    for _, req in ipairs(recipe.ingredients or {}) do
        if not recordInfo(req.recordId) then return false end
    end
    return true
end

local function recipeCanCraft(recipe)
    for _, req in ipairs((recipe and recipe.ingredients) or {}) do
        local need = math.max(0, math.floor(tonumber(req.count) or 0))
        if inventoryCount(req.recordId) < need then return false end
    end
    return pendingRecipe == nil
end

local function availableEntries()
    local out = {}
    for _, recipe in ipairs(data.recipes or {}) do
        if recipeRecordsAvailable(recipe) then
            out[#out+1] = { recipe=recipe, canCraft=recipeCanCraft(recipe) }
        end
    end
    table.sort(out, function(a,b)
        if a.canCraft ~= b.canCraft then return a.canCraft == true end
        return lower(recipeName(a.recipe)) < lower(recipeName(b.recipe))
    end)
    return out
end

local function selectFirst(entries, first)
    local selected = nil
    for _, entry in ipairs(entries or {}) do
        if entry.recipe and entry.recipe.key == selectedKey then selected=entry; break end
    end
    if not selected and entries[first] then
        selectedKey=entries[first].recipe.key
        selected=entries[first]
    end
    return selected
end

local function requestCraft(recipe)
    if pendingRecipe or not recipeCanCraft(recipe) then return end
    requestSerial=requestSerial+1
    pendingRecipe={token=requestSerial,recipe=recipe}
    core.sendGlobalEvent('RequiemCookingCraft', {
        actor=self,
        token=requestSerial,
        recipeKey=recipe.key,
    })
    rebuild()
end

local function destroyUi()
    window.finish()
    itemPicker.unregisterKeyboardMenu('cooking')
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    if ownsMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode,'Interface') end
    ownsMode=false
    modeFrames=nil
    worldActivator=nil
    pendingRecipe=nil
end

local function buildLayout()
    window.setActions({{id='cook',label=L('CookingCook'),key='E',enabled=false},
        {id='close',label=L('CookingClose'),key='Escape',run=destroyUi}})
    local width,height=window.measure(706,944,490,548)
    local panelW=width-40
    local innerW=panelW-16
    local rowW=innerW-30
    local listH=264+(height-760)
    local resultCardHeight=itemPicker.readingHeight(listH+76,53,76)
    listH=listH-(resultCardHeight-76)
    visibleRows=math.max(1,math.floor((listH+3)/53))
    local entries=availableEntries()
    displayedEntries=entries
    local maxOffset=math.max(0,#entries-visibleRows)
    scrollOffset=math.max(0,math.min(scrollOffset,maxOffset))
    local first=scrollOffset+1
    local last=math.min(#entries,first+visibleRows-1)
    local selected=selectFirst(entries,first)

    local rows={}
    for index=first,last do
        local entry=entries[index]
        local recipe=entry.recipe
        local rec=recordInfo(recipe.resultId)
        local missing=0
        for _,req in ipairs(recipe.ingredients or {}) do
            if inventoryCount(req.recordId) < math.max(0,math.floor(tonumber(req.count) or 0)) then missing=missing+1 end
        end
        local detail=entry.canCraft and L('CookingReady') or L('CookingMissingIngredientsCount',{count=tostring(missing)})
        local listTooltip=itemPicker.recordTooltipSpec(recipe.resultId,{rows=effectRowsFor(recipe.resultId)})
        rows[#rows+1]=itemPicker.itemRow {
            width=rowW,height=50,icon=rec and rec.icon or nil,iconSize=42,
            title=recipeName(recipe),detail=detail,
            rightText=(recipe.resultCount or 1)>1 and ('x'..tostring(recipe.resultCount)) or '',rightWidth=44,
            available=entry.canCraft,
            selected=recipe.key==selectedKey,
            tooltipKey='cooking-result-list|'..tostring(recipe.key),
            tooltipSpec=listTooltip,
            onClick=function() selectedKey=recipe.key; rebuild() end,
        }
    end
    if #entries==0 then rows[#rows+1]=text(L('CookingNoRecipes'),rowW,false) end

    local listRows={
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(rowW,listH)},
        content=ui.content(rows),
    }
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#entries,visibleRows=visibleRows,offset=scrollOffset,maxOffset=maxOffset,width=22,height=listH,
        onOffsetChanged=function(value) scrollOffset=value;selectedKey=nil;rebuild() end,
    }
    local listBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(innerW,listH)},content=ui.content({listRows,scrollbar})},
    },panelW,listH+15,{padding={left=8,right=8,top=7,bottom=7}})

    local ingredientRows={}
    if selected then
        for _,req in ipairs(selected.recipe.ingredients or {}) do
            local rec=recordInfo(req.recordId)
            local have=inventoryCount(req.recordId)
            local need=math.max(0,math.floor(tonumber(req.count) or 0))
            local countText=L('CookingIngredientCount',{have=tostring(have),need=tostring(need)})
            local effectText=effectSummaryFor(req.recordId, req.nutrients)
            local detail=countText
            if effectText ~= '' then detail = detail .. '  •  ' .. effectText end
            ingredientRows[#ingredientRows+1]=itemPicker.itemRow {
                width=innerW,height=50,icon=rec and rec.icon or nil,iconSize=40,
                title=ingredientName(req), detail=detail,
                selected=false,available=have>=need,
                detailSize=11,
                tooltipKey='cooking-ingredient|'..tostring(req.recordId),
                tooltipSpec=itemPicker.recordTooltipSpec(req.recordId),
            }
        end
    end

    local ingredientBody
    if #ingredientRows==0 then
        ingredientBody=text('-',innerW,false)
    else
        ingredientBody={
            type=ui.TYPE.Flex,
            props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(innerW,104)},
            content=ui.content(ingredientRows),
        }
    end

    local ingredientsBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start},content=ui.content({
            text(L('CookingIngredients'),innerW,true),ingredientBody,
        })},
    },panelW,148,{padding={left=8,right=8,top=5,bottom=5}})

    local resultContent={text(L('CookingResult'),innerW,true)}
    if selected then
        local recipe=selected.recipe
        local resultCount=math.max(1,math.floor(tonumber(recipe.resultCount) or 1))
        local title=recipeName(recipe)
        if resultCount>1 then title=title..' ×'..tostring(resultCount) end
        local resultSpec=itemPicker.recordTooltipSpec(recipe.resultId,{title=title,rows=effectRowsFor(recipe.resultId)})
        resultContent[#resultContent+1]=itemPicker.resultCard(
            resultSpec,
            {width=innerW,height=resultCardHeight,update=function()if element then element:update() end end,available=selected.canCraft}
        )
        local canCraft=selected.canCraft and pendingRecipe==nil
        window.setActions({{id='cook',label=L('CookingCook'),key='E',enabled=canCraft,run=function()requestCraft(recipe)end},
            {id='close',label=L('CookingClose'),key='Escape',run=destroyUi}})
    else
        resultContent[#resultContent+1]=text(L('CookingNoRecipes'),innerW,false)
    end
    local resultBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(resultContent)},
    },panelW,110+resultCardHeight-76,{padding={left=8,right=8,top=6,bottom=6},alpha=0.30})

    local footer={
        type=ui.TYPE.Flex,
        props={horizontal=true,gap=10,arrange=ui.ALIGNMENT.Center},
        content=ui.content({
            text(#entries>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#entries)) or '0 / 0',130,false),
        }),
    }

    local title=text(L('CookingTitle'),panelW,true)
    title.props.textAlignH=ui.ALIGNMENT.Center
    return window.build({
        title,
        text(L('CookingSubtitleFunctional'),nil,false),
        text(L('ItemPickerHoverHint'),nil,false),
        listBlock,
        ingredientsBlock,
        resultBlock,
        footer,
    },{layer='Windows'})
end

rebuild=function()
    itemPicker.hideTooltip()
    if element then
        element.layout=buildLayout()
        element:update()
    else
        element=ui.create(buildLayout(),{noWarnUnused=true})
    end
    itemPicker.registerKeyboardMenu('cooking',function()return element~=nil end)
end

local function openMenu(args)
    args=args or {}
    source=tostring(args.source or 'hotkey')
    worldActivator=args.worldActivator
    if element then rebuild(); return true end
    scrollOffset=0;selectedKey=nil;pendingRecipe=nil
    rebuild()
    if args.replaceMode == true and I.UI and I.UI.setMode then
        local ok = pcall(I.UI.setMode, 'Interface', {windows={}})
        if ok then
            ownsMode = true
            modeFrames = nil
        else
            modeFrames = 2
        end
    else
        modeFrames=2
    end
    if requiemDebugEnabled() then print(string.format('%sOPEN | source=%s | worldActivator=%s | recipes=%d',
        TAG,source,tostring(worldActivator and worldActivator.recordId or 'none'),#(data.recipes or {}))) end
    return element~=nil
end

local function onCraftResult(result)
    local pending=pendingRecipe
    if not pending or tonumber(result and result.token)~=tonumber(pending.token) then return end
    pendingRecipe=nil
    if result and result.ok==true then
        ui.showMessage(L('CookingCrafted',{item=recipeName(pending.recipe)}))
    else
        local reason=tostring(result and result.reason or 'unknown')
        if reason=='ingredient_missing' then ui.showMessage(L('CookingMissingIngredient'))
        else ui.showMessage(L('CookingFailed',{reason=reason})) end
        if requiemDebugEnabled() then print(TAG..'CRAFT FAILED | '..reason) end
    end
    if element then rebuild() end
end

local function onMouseWheel(vertical,_horizontal)
    if not element then return false end
    local entries=availableEntries()
    local maxOffset=math.max(0,#entries-visibleRows)
    local nextOffset=itemPicker.wheelOffset(scrollOffset,maxOffset,vertical)
    if nextOffset~=scrollOffset then
        scrollOffset=nextOffset;selectedKey=nil;rebuild()
    end
    return true
end

local function onKeyPress(key)
    if window.onKeyPress and window.onKeyPress(key) then return true end
    if not element or pendingRecipe or not ownsMode then return false end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return false end
    if not itemPicker.keyboardAllowed('cooking') then return false end
    local direction=itemPicker.navigationDirection(key)
    if not direction then return false end
    local selectedIndex=nil
    for index,entry in ipairs(displayedEntries) do
        if entry.recipe.key==selectedKey then selectedIndex=index;break end
    end
    local nextIndex,nextOffset=itemPicker.selectionStep(#displayedEntries,selectedIndex,direction,scrollOffset,visibleRows)
    local entry=nextIndex and displayedEntries[nextIndex] or nil
    if entry and (entry.recipe.key~=selectedKey or nextOffset~=scrollOffset) then
        selectedKey=entry.recipe.key
        scrollOffset=nextOffset
        rebuild()
    end
    return true
end

local function onUpdate()
    local down=gameplayInput.booleanAction(common.cookingActionKey)
    if down and not keyWasDown then
        if element then destroyUi() else openMenu({source='hotkey'}) end
    end
    keyWasDown=down

    if modeFrames then
        modeFrames=modeFrames-1
        if modeFrames<=0 then
            modeFrames=nil
            if element and I.UI and I.UI.addMode then ownsMode=pcall(I.UI.addMode,'Interface',{windows={}}) end
        end
    end
    if element and ownsMode and I.UI and I.UI.getMode and I.UI.getMode()==nil then destroyUi() end
end

local interface={
    version=3,
    open=openMenu,
    openMenu=openMenu,
    close=destroyUi,
    isOpen=function() return element~=nil end,
}

if requiemDebugEnabled() then print(TAG..'v0.96z81bm PLAYER armed | Crafting-style menu | ingredient-only requirements | no skill/perk/tool gates | dialogue redirect ready') end

return {
    interfaceName='RequiemCooking',interface=interface,
    engineHandlers={onUpdate=onUpdate,onFrame=window.onFrame,onMouseWheel=onMouseWheel,onKeyPress=onKeyPress,onInactive=destroyUi},
    eventHandlers={RequiemCookingOpenMenu=openMenu,RequiemCookingCraftResult=onCraftResult},
}
