---@omw-context player
-- Morrowind Requiem v0.96z81aa ALCHEMY UI — knowledge-safe preview + fixed outer window + scroll list
-- Shared item-picker layout: select ingredients -> tools -> result -> brew. No manual effect picker.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local potionIcon=require('scripts.Requiem.potion_icon')
local magicIcons=require('scripts.Requiem.magic_icons')
local async = require('openmw.async')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local balance = require('scripts.Requiem.balance_config')
local data = require('scripts.Requiem.alchemy_mvp_data')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local potionRules = require('scripts.Requiem.potion_balance_rules')
local quality = require('scripts.Requiem.alchemy_quality')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')

local Actor = types.Actor
local NPC = types.NPC
local Ingredient = types.Ingredient
local Apparatus = types.Apparatus
local Potion = types.Potion
local cfg = balance.alchemyMvp or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:AlchemyUI] '

local element = nil
local ownsMode = false
local selectedIngredients = {}
local mixingBottles = false
local choiceIndex
local choiceKeys={'AlchemyMixIngredients','AlchemyMixPotions'}
local choiceHints=require('scripts.Requiem.loadout_action_hints').newMenu(function()
    return choiceIndex~=nil and ownsMode and itemPicker.keyboardAllowed('alchemy')
end)
local apparatusId = nil
local selectedApparatusIds = { mortar=nil, retort=nil, alembic=nil, calcinator=nil }
local worldContextActivator,worldContextHitOffset
local worldApparatus = {} -- legal nearby world apparatus supplied by the contextual action
local scrollOffset = 0
local keyboardIngredientId = nil
local displayedIngredients = {}
local effectFilterIndex = 1
local effectFilterKey = 'all'
local uiGeneration = 0
local apparatusOffsets = {}
local toolPickerKind, toolElement, keyboardToolId
local toolVisibleRows = 5
local hoverTooltipKey
local inputPane, pointerOwner = 'ingredients', nil
local toolsSuspended = false
local layoutViewportWidth, layoutViewportHeight
local windows=require('scripts.Requiem.crafting_window_pair').new('Alchemy',function()return element end,function()
    return ownsMode and itemPicker.keyboardAllowed('alchemy')
end,function()return toolElement end)
local choiceWindow=require('scripts.Requiem.window_placement').new('AlchemyChoice',function()return element end,function()
    return choiceIndex~=nil and ownsMode and itemPicker.keyboardAllowed('alchemy')
end)
local pending = false
local tokenSerial = 0
local knowledge = {} -- save-local: knowledge[ingredientId][slot] = true
local KNOWLEDGE_SCHEMA = 1
local VISIBLE_ROWS = 4
local INGREDIENT_ROW_WIDTH = 820
local SCROLLBAR_WIDTH = 22
local MAX_INGREDIENTS = 4
local iconCache = {}
local selectionTexture = ui.texture({ path = 'textures/Requiem/white.png' })
local selectionColor = util.color.rgb(0.72, 0.62, 0.40)

local tierNameKeys = {
    bargain='AlchemyMvpTierBargain', cheap='AlchemyMvpTierCheap', standard='AlchemyMvpTierStandard',
    quality='AlchemyMvpTierQuality', exclusive='AlchemyMvpTierExclusive',
}
local apparatusTypes={
    {id='mortar',label='AlchemyUiMortar'},{id='retort',label='AlchemyUiRetort'},
    {id='alembic',label='AlchemyUiAlembic'},{id='calcinator',label='AlchemyUiCalcinator'},
}

local function lower(v) return string.lower(tostring(v or '')) end
local cleanDisplayText=itemPicker.cleanDisplayText

local function tierLabel(key) return L(tierNameKeys[key] or key) end
local function texture(path)
    path = tostring(path or '')
    if path == '' then return nil end
    if iconCache[path] then return iconCache[path] end
    local ok, res = pcall(ui.texture, { path = path })
    if not ok then return nil end
    iconCache[path] = res
    return res
end
local function skillValue()
    local ok, stat = pcall(NPC.stats.skills.alchemy, self)
    if not ok or not stat then return 0 end
    return math.max(0, tonumber(stat.modified) or tonumber(stat.base) or 0)
end
local function slotRequirement(slot) return tonumber((cfg.slotSkillRequirements or {})[tonumber(slot) or 1]) or 0 end
local function unlocked(e, skill) return e and skill >= slotRequirement(e.slot) end
local function effectKnown(recordId, effect)
    if not effect then return false end
    if cfg.allEffectsKnownForMvp == true then return true end
    local row = knowledge[lower(recordId)]
    return row ~= nil and row[tonumber(effect.slot) or 0] == true
end
local function learnSlot(recordId, slot)
    recordId = lower(recordId)
    slot = tonumber(slot) or 0
    if recordId == '' or slot < 1 or slot > 4 then return false end
    if not data.get(recordId) then return false end
    local row = knowledge[recordId]
    if not row then row = {}; knowledge[recordId] = row end
    if row[slot] == true then return false end
    row[slot] = true
    return true
end
local function copyKnowledge(src)
    local out = {}
    if type(src) ~= 'table' then return out end
    for id, slots in pairs(src) do
        if type(id) == 'string' and type(slots) == 'table' and data.get(id) then
            local dst = {}
            for i = 1, 4 do if slots[i] == true then dst[i] = true end end
            if next(dst) then out[lower(id)] = dst end
        end
    end
    return out
end
local function effectRecord(key)
    local def = effectCatalog.get(key)
    return def and core.magic.effects.records[def.magicEffectId] or nil
end
local function effectName(key)
    local def = effectCatalog.get(key)
    if def and def.nameKey then return L(def.nameKey) end
    local rec = effectRecord(key)
    if rec and rec.name and rec.name ~= '' then return rec.name end
    return tostring(key)
end
local function effectIcon(key)
    local rec = effectRecord(key)
    return texture(magicIcons.effect(rec))
end
local function knownIngredientEffects(recordId)
    recordId=lower(recordId)
    local row=data.get(recordId)
    local out={}
    -- Knowledge is independent from potion/poison crafting support. A player can
    -- discover poison Health damage, lingering Health damage or Paralysis on an ingredient even
    -- while those effects are intentionally excluded from the current potion MVP.
    for _,e in ipairs(row and row.effects or {}) do
        if effectCatalog.get(e.key) and effectKnown(recordId,e) then
            local rec=effectRecord(e.key)
            out[#out+1]={
                slot=tonumber(e.slot) or 0, key=e.key, name=effectName(e.key),
                icon=magicIcons.effect(rec), potency=tonumber(e.potency) or 0,
                craftSupported=effectCatalog.isSupported(e.key),
            }
        end
    end
    table.sort(out,function(a,b) return (a.slot or 0)<(b.slot or 0) end)
    return out
end
local function ingredientEffectSlots(recordId)
    recordId=lower(recordId)
    local row=data.get(recordId)
    local out={}
    -- Inventory Extender must always receive the canonical four Requiem slots.
    -- Do not remove poison/future effects from the knowledge UI just because the
    -- current brewing pass cannot craft them yet.
    for _,e in ipairs(row and row.effects or {}) do
        local def=effectCatalog.get(e.key)
        local known=effectKnown(recordId,e)
        local rec=known and def and effectRecord(e.key) or nil
        out[#out+1]={
            slot=tonumber(e.slot) or 0, known=known,
            key=known and e.key or nil, name=known and effectName(e.key) or nil,
            icon=known and magicIcons.effect(rec) or nil,
            potency=known and (tonumber(e.potency) or 0) or nil,
            craftSupported=def and effectCatalog.isSupported(e.key) or false,
        }
    end
    table.sort(out,function(a,b) return (a.slot or 0)<(b.slot or 0) end)
    return out
end
local function ingredientRecord(id)
    local ok, rec = pcall(Ingredient.record, id)
    if ok then return rec end
end
local function ingredientName(id)
    local rec = ingredientRecord(id)
    if rec and rec.name and rec.name ~= '' then return rec.name end
    local row = data.get(id)
    return row and row.fallbackName or tostring(id)
end
local function ingredientIcon(id)
    local rec = ingredientRecord(id)
    return texture(rec and rec.icon or nil)
end
local function apparatusRecord(id)
    local ok, rec = pcall(Apparatus.record, id)
    if ok then return rec end
end
local function apparatusInfo(id)
    id = lower(id)
    if id == '' then return nil end
    local rec = apparatusRecord(id)
    if not rec then return nil end
    return { id=id, record=rec, name=tostring(rec.name or id), icon=texture(rec.icon), quality=tonumber(rec.quality) }
end
local function apparatusCapFor(info)
    return quality.apparatusCap(info and info.id or '', info and info.quality or nil)
end

local function validObject(object)
    if not object then return false end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

local function apparatusKind(id)
    id=lower(id)
    for _,kind in ipairs({'mortar','retort','alembic','calcinator'}) do
        if string.find(id,'_'..kind..'_',1,true) then return kind end
    end
    return nil
end

local function worldApparatusInfo(object)
    if not validObject(object) then return nil end
    local okApp,isApp=pcall(Apparatus.objectIsInstance,object)
    if not okApp or isApp~=true then return nil end
    local id=lower(object.recordId)
    local rec=apparatusRecord(id)
    if not rec then return nil end
    if object==worldContextActivator then
        local point=worldContextHitOffset and object.position+worldContextHitOffset or object.position
        if not require('scripts.Requiem.world_focus').withinReach(point) then return nil end
    else
        -- This is laboratory tool discovery, not the aimed interaction reach.
        local okDistance,distance=pcall(function() return (object.position-self.position):length() end)
        if not okDistance or distance>(tonumber(cfg.worldLaboratoryRadius) or 240.0) then return nil end
    end
    return {id=id,record=rec,name=tostring(rec.name or id),icon=texture(rec.icon),quality=tonumber(rec.quality),source='world',object=object}
end

local function sanitizeWorldApparatus(list)
    local out={}
    local seen={}
    if type(list)~='table' then return out end
    for _,object in ipairs(list) do
        local info=worldApparatusInfo(object)
        if info and not seen[object] then
            seen[object]=true
            out[#out+1]=object
        end
    end
    return out
end

local rebuild
local function hideTools()
    windows.side.finish()
    itemPicker.hideTooltip();hoverTooltipKey=nil
    if toolElement then toolElement:destroy();toolElement=nil end
end

local function callbackCurrent(generation)
    return generation==uiGeneration and element~=nil and ownsMode and I.UI and I.UI.getMode
        and I.UI.getMode()=='Interface'
end
local function pointerFocus(pane,key,generation,focused)
    if focused then
        if not callbackCurrent(generation) then return end
        inputPane=pane;pointerOwner={key=key,generation=generation}
    elseif pointerOwner and pointerOwner.key==key and pointerOwner.generation==generation then
        -- A redraw may deliver the old row's leave after invalidating its click.
        -- Release that row's focus, but never a newer row's focus or tooltip.
        inputPane='ingredients';pointerOwner=nil
    end
end

local function availableApparatus(kind)
    local out, byId = {}, {}
    local inv=Actor.inventory(self)
    if inv then
        for id,rec in pairs(Apparatus.records) do
            local rid=lower((rec and rec.id) or id)
            if apparatusKind(rid)==kind then
                local count=0; pcall(function() count=tonumber(inv:countOf(rid)) or 0 end)
                if count>0 then
                    local info={id=rid,record=rec,name=tostring(rec.name or rid),icon=texture(rec.icon),quality=tonumber(rec and rec.quality) or 0,count=math.floor(count),source='inventory'}
                    byId[rid]=info; out[#out+1]=info
                end
            end
        end
    end
    for _,object in ipairs(worldApparatus or {}) do
        local info=worldApparatusInfo(object)
        if info and apparatusKind(info.id)==kind and not byId[info.id] then
            byId[info.id]=info; out[#out+1]=info
        end
    end
    table.sort(out,function(a,b)
        local aq,bq=tonumber(a.quality) or 0,tonumber(b.quality) or 0
        if math.abs(aq-bq)>0.0001 then return aq<bq end
        return lower(a.name)<lower(b.name)
    end)
    return out
end

local function selectedAvailableApparatus(kind)
    local list=availableApparatus(kind)
    if #list==0 then selectedApparatusIds[kind]=nil; return nil,list end
    local wanted=lower(selectedApparatusIds[kind])
    if wanted~='' then
        for _,info in ipairs(list) do
            if info.id==wanted then return info,list end
        end
    end
    -- Default to the strongest available apparatus, matching the old automatic behaviour.
    local info=list[#list]
    selectedApparatusIds[kind]=info.id
    return info,list
end

local function laboratoryState()
    local tools={}
    for _,kind in ipairs({'mortar','retort','alembic','calcinator'}) do
        tools[kind]=selectedAvailableApparatus(kind)
    end
    local caps={
        mortar=apparatusCapFor(tools.mortar),
        retort=apparatusCapFor(tools.retort),
        alembic=apparatusCapFor(tools.alembic),
        calcinator=apparatusCapFor(tools.calcinator),
    }
    caps.overall=quality.finalTier(caps.mortar,caps.retort,caps.alembic,caps.calcinator)
    return tools,caps
end
local function alchemyPerkStatus()
    local perks = I.RequiemPerks
    if perks and type(perks.getAlchemyStatus) == 'function' then
        local ok, status = pcall(perks.getAlchemyStatus)
        if ok and type(status) == 'table' then return status end
    end
    return { canBrew=false, fundamentals=false, rank=0, tierCapKey=cfg.defaultPerkCap or 'bargain', potionTierCapKey=cfg.defaultPerkCap or 'bargain', poisonTierCapKey=cfg.defaultPerkCap or 'bargain' }
end
local function canOpen()
    return cfg.enabled==true and alchemyPerkStatus().canBrew==true
end
local function perkCap(kind)
    local status=alchemyPerkStatus()
    return quality.key(quality.index(kind == 'poison' and status.poisonTierCapKey or status.potionTierCapKey or status.tierCapKey or cfg.defaultPerkCap or 'bargain'))
end

local function inventoryRows()
    local inv = Actor.inventory(self)
    if not inv then return {} end
    local rows = {}
    if mixingBottles then
        local byId={}
        for _,item in ipairs(inv:getAll(Potion)) do
            local id=item.recordId
            if byId[id] then
                byId[id].count=byId[id].count+item.count
            else
                local bottle=potionRules.bottle(id,Potion.records)
                if bottle then
                    local rec=Potion.records[id]
                    local slots={}
                    for _,key in ipairs(bottle.keys) do slots[#slots+1]={key=key} end
                    local row={recordId=id,name=rec.name,count=item.count,icon=texture(rec.icon),item=item,
                        effectIcons=potionIcon.forEffects(rec.effects),row={source=tierLabel(bottle.tier),effects=slots}}
                    rows[#rows+1]=row
                    byId[id]=row
                end
            end
        end
    else
        for recordId, row in pairs(data.ingredients or {}) do
            local count = 0
            local ok = pcall(function() count = tonumber(inv:countOf(recordId)) or 0 end)
            if ok and count > 0 then
                local firstItem=nil
                local okItems, items=pcall(function() return inv:findAll(recordId) end)
                if okItems and items then
                    for _,candidate in ipairs(items) do firstItem=candidate; break end
                end
                rows[#rows+1] = { recordId=recordId, name=ingredientName(recordId), count=math.floor(count), row=row, icon=ingredientIcon(recordId), item=firstItem }
            end
        end
    end
    table.sort(rows, function(a,b)
        local an, bn = string.lower(a.name), string.lower(b.name)
        if an == bn then return a.recordId < b.recordId end
        return an < bn
    end)
    return rows
end


local function knownEffectFilters(rows)
    local seen, keys = {}, {}
    for _, r in ipairs(rows or {}) do
        for _, e in ipairs(r.row and r.row.effects or {}) do
            if effectCatalog.isSupported(e.key) and (mixingBottles or effectKnown(r.recordId, e)) and not seen[e.key] then
                seen[e.key] = true
                keys[#keys+1] = e.key
            end
        end
    end
    table.sort(keys, function(a,b) return lower(effectName(a)) < lower(effectName(b)) end)
    local out = { { key='all', name=L('AlchemyUiFilterAll') } }
    for _, key in ipairs(keys) do out[#out+1] = { key=key, name=effectName(key) } end
    return out
end

local function filterInventoryRows(rows, filterKey)
    if filterKey == nil or filterKey == '' or filterKey == 'all' then return rows end
    local out = {}
    for _, r in ipairs(rows or {}) do
        for _, e in ipairs(r.row and r.row.effects or {}) do
            if e.key == filterKey and (mixingBottles or effectKnown(r.recordId, e)) then
                out[#out+1] = r
                break
            end
        end
    end
    return out
end

local function numberText(v)
    v = tonumber(v) or 0
    if math.abs(v - math.floor(v + 0.5)) < 0.01 then return tostring(math.floor(v + 0.5)) end
    return string.format('%.1f', v)
end

local function potionEffectFor(group, tierKey)
    if not group then return nil end
    local potionId = potionCatalog.recordId(group.key, tierKey)
    if not potionId then return nil end
    local rec = Potion.records[potionId]
    if not rec then return nil end
    return rec.effects and rec.effects[1] or nil
end

local function resultEffectStrength(group, tierKey)
    local effect = potionEffectFor(group, tierKey)
    local def = effectCatalog.get(group and group.key)
    if not effect then return L('AlchemyUiUnknownEffect') end
    local duration = math.max(0, tonumber(effect.duration) or 0)
    if def and def.noMagnitude == true then
        if duration > 0 then
            return L('AlchemyUiEffectDurationShort', { seconds=numberText(duration) })
        end
        return L('AlchemyUiInstant')
    end
    local minv = tonumber(effect.magnitudeMin) or 0
    local maxv = tonumber(effect.magnitudeMax)
    if maxv == nil then maxv = minv end
    local magnitude = numberText(minv)
    if math.abs(maxv-minv) > 0.01 then magnitude = magnitude .. '-' .. numberText(maxv) end
    if duration > 0 then
        return L('AlchemyUiEffectStrengthDuration', { value=magnitude, seconds=numberText(duration) })
    end
    return L('AlchemyUiEffectStrengthShort', { value=magnitude })
end

local function selectedIndex(recordId)
    for i,id in ipairs(selectedIngredients) do
        if id==recordId then return i end
    end
    return nil
end

local function mixtureAnalysis()
    local result={known={}}
    if #selectedIngredients<2 then return result end
    local _,caps=laboratoryState()
    if mixingBottles then
        local groups,tier=potionRules.bottleRecipe(potionRules.bottle(selectedIngredients[1],Potion.records),
            potionRules.bottle(selectedIngredients[2],Potion.records))
        if not groups then result.reason=tier;return result end
        result.known=groups
        result.previewTier=tier
        local cap=quality.min(perkCap(effectCatalog.resultKind(groups)),caps.overall)
        if not potionCatalog.isFixedResult(groups) and quality.index(tier)>quality.index(cap) then result.reason='AlchemyMixCap' end
    else
        -- Only known matches enter the preview, so the cap cannot disclose an unknown slot.
        result.known=potionRules.ingredientGroups(selectedIngredients,skillValue(),effectKnown)
        local tier=quality.min(perkCap(effectCatalog.resultKind(result.known)),caps.overall)
        for _,group in ipairs(result.known) do tier=quality.min(tier,group.ingredientTier) end
        result.previewTier=potionCatalog.resultTier(result.known,tier)
    end
    for _,group in ipairs(result.known) do group.name=effectName(group.key);group.icon=effectIcon(group.key) end
    return result
end

local function destroyUi()
    choiceHints.destroy()
    choiceWindow.finish();choiceIndex=nil
    windows.finish()
    uiGeneration=uiGeneration+1
    toolPickerKind=nil;keyboardToolId=nil;hideTools()
    inputPane='ingredients';pointerOwner=nil;toolsSuspended=false
    itemPicker.unregisterKeyboardMenu('alchemy')
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    selectedIngredients={}
    mixingBottles=false
    pending=false; scrollOffset=0; effectFilterIndex=1; effectFilterKey='all'
    keyboardIngredientId=nil;displayedIngredients={}
    apparatusId=nil; selectedApparatusIds={mortar=nil,retort=nil,alembic=nil,calcinator=nil}; worldApparatus={}
    worldContextActivator,worldContextHitOffset=nil,nil
    apparatusOffsets={}
    if ownsMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode,'Interface') end
    ownsMode=false
end
local function txt(value,width,height,header,align,color)
    return { type=ui.TYPE.Text, template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={ text=cleanDisplayText(value), autoSize=width==nil, size=width and util.vector2(width,height or 24) or nil,
            textSize=header and 16 or 13, textColor=color, textAlignH=align or ui.ALIGNMENT.Start, textAlignV=ui.ALIGNMENT.Center,
            multiline=true,wordWrap=true,textShadow=true } }
end
local function button(label,fn,width,height)
    width,height=width or 120,height or 28
    local generation=uiGeneration
    return {
        type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
        props={ text=cleanDisplayText(label), autoSize=false, size=util.vector2(width,height), textSize=15,
            textAlignH=ui.ALIGNMENT.Center, textAlignV=ui.ALIGNMENT.Center },
        events={
            mouseMove=async:callback(function()pointerFocus('ingredients','main-button',generation,true);return false end),
            mouseClick=async:callback(function()
                if fn and callbackCurrent(generation) then inputPane='ingredients';fn() end
                return false
            end),
        },
    }
end
local function alchemyPanelTemplate(thick)
    if uiStyle.isReimagined() then
        return uiStyle.flatPanelTemplate { alpha=0.0, padding=0 }
    end
    return uiStyle.frameTemplate(thick)
end
local function framed(content,width,height,thick)
    return {type=ui.TYPE.Container,template=alchemyPanelTemplate(thick),
        props={size=util.vector2(width,height),propagateEvents=false},content=ui.content(content)}
end
local function fixedFlex(content,width,height,horizontal,gap,align,arrange)
    return {type=ui.TYPE.Flex,props={autoSize=false,horizontal=horizontal==true,gap=gap or 0,size=util.vector2(width,height),
        align=align or ui.ALIGNMENT.Start,arrange=arrange or ui.ALIGNMENT.Start},content=ui.content(content)}
end
local function fixedFrame(content,width,height,thick,gap)
    -- MWUI box templates are LuaContainer templates; never attach them directly to LuaFlex.
    local innerW=math.max(1,width-8)
    local innerH=math.max(1,height-6)
    return {type=ui.TYPE.Container,template=alchemyPanelTemplate(thick),
        props={size=util.vector2(width,height),propagateEvents=false},
        content=ui.content({fixedFlex(content,innerW,innerH,false,gap or 0)})}
end
-- Selection/highlight frame with invariant geometry.
--
-- Important OpenMW UI quirk: changing MWUI box templates OR conditionally adding
-- overlay widgets can change calculated child extents even when the parent has an
-- explicit size. Therefore every slot always has exactly the same widget tree:
--   1) one ordinary MWUI box on the ROOT container;
--   2) the inner fixed-size content;
--   3) four fixed-position selection strips.
-- Selection only changes strip alpha. No widgets are added/removed and the root
-- template never changes, so neighbouring rows cannot move.
local function selectionSlot(inner,width,height,selected,onClick,insetX,insetY)
    return itemPicker.selectionSlot(inner,width,height,selected,onClick,insetX,insetY)
end

local function iconBadge(resource,label,size)
    return itemPicker.iconBadge(resource,label,size)
end

-- Small effect icons are too small for MWUI.box: its decorative frame loses the
-- vertical sides at 28x28. Use a geometry-invariant flat 1 px frame instead.
-- All four strips are always present, so these badges cannot affect row layout.
local function effectBadge(resource,label,size)
    size=size or 28
    local borderAlpha=uiStyle.effectBorderAlpha()
    local children={}
    if resource then
        children[#children+1]={
            type=ui.TYPE.Image,
            props={
                position=util.vector2(2,2),
                size=util.vector2(math.max(1,size-4),math.max(1,size-4)),
                resource=resource,
                propagateEvents=true,
            },
        }
    end
    local function border(x,y,w,h)
        return {
            type=ui.TYPE.Image,
            props={
                position=util.vector2(x,y),
                size=util.vector2(w,h),
                resource=selectionTexture,
                color=selectionColor,
                alpha=borderAlpha,
                propagateEvents=true,
            },
        }
    end
    children[#children+1]=border(0,0,size,1)
    children[#children+1]=border(0,size-1,size,1)
    children[#children+1]=border(0,0,1,size)
    children[#children+1]=border(size-1,0,1,size)
    children[#children+1]={
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textHeader,
        props={
            position=util.vector2(1,size-15),size=util.vector2(size-2,14),autoSize=false,
            text=tostring(label or ''),textSize=10,textAlignH=ui.ALIGNMENT.End,
            textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true,
        },
    }
    return {
        type=ui.TYPE.Container,
        props={size=util.vector2(size,size),propagateEvents=false},
        content=ui.content(children),
    }
end

local function chooseIngredient(id)
    if not callbackCurrent(uiGeneration) or pending then return end
    local index=selectedIndex(id)
    if mixingBottles then
        if #selectedIngredients==2 then return end
        local needed=index and 2 or 1
        if Actor.inventory(self):countOf(id)<needed then return end
        selectedIngredients[#selectedIngredients+1]=id
    elseif index then
        table.remove(selectedIngredients,index)
    elseif #selectedIngredients<MAX_INGREDIENTS then
        selectedIngredients[#selectedIngredients+1]=id
    else
        ui.showMessage(L('AlchemyUiMaxIngredients',{max=MAX_INGREDIENTS}))
    end
    rebuild()
end
local function requestCraft()
    local perk=alchemyPerkStatus()
    if not callbackCurrent(uiGeneration) or pending or #selectedIngredients<2 or perk.canBrew~=true then return end
    local tools=laboratoryState()
    pending=true; tokenSerial=tokenSerial+1
    local chosen={}
    for i,id in ipairs(selectedIngredients) do chosen[i]=id end
    core.sendGlobalEvent('RequiemAlchemyMvpCraft',{
        actor=self,token=tokenSerial,[mixingBottles and 'bottles' or 'ingredients']=chosen,
        apparatusId=tools.mortar and tools.mortar.id or '',
        toolIds={
            retort=tools.retort and tools.retort.id or '',
            alembic=tools.alembic and tools.alembic.id or '',
            calcinator=tools.calcinator and tools.calcinator.id or '',
        },
        worldTools={
            mortar=tools.mortar and tools.mortar.source=='world' and tools.mortar.object or nil,
            retort=tools.retort and tools.retort.source=='world' and tools.retort.object or nil,
            alembic=tools.alembic and tools.alembic.source=='world' and tools.alembic.object or nil,
            calcinator=tools.calcinator and tools.calcinator.source=='world' and tools.calcinator.object or nil,
        },
    })
    rebuild()
end
local function apparatusTooltipSpec(info,capKey,title)
    if not info then return {title=title,rows={{label=L('AlchemyUiToolCap',{quality=tierLabel(capKey)})}}} end
    local subtitle=info.source=='world' and L('AlchemyUiNearbyTool',{tool=info.name}) or info.name
    return itemPicker.recordTooltipSpec(info.id,{
        title=info.name, subtitle=subtitle, icon=info.record and info.record.icon or nil, width=390,
        rows={{label=L('AlchemyUiToolCap',{quality=tierLabel(capKey)})}}
    })
end

local function toolTooltip(row,kind,title,info,generation,viewport)
    local key='alchemy-apparatus|'..kind..'|'..tostring(info and info.id or 'none')
    row.events=row.events or {}
    row.events.mouseMove=async:callback(function(event)
        if not callbackCurrent(generation) or pending then return false end
        pointerFocus('tools',key,generation,true)
        hoverTooltipKey=key
        local spec=apparatusTooltipSpec(info,apparatusCapFor(info),title)
        spec.viewport=viewport
        itemPicker.showTooltip(key,event and event.position,spec)
        return false
    end)
    row.events.focusLoss=async:callback(function()
        pointerFocus('tools',key,generation,false)
        if generation==uiGeneration and hoverTooltipKey==key then itemPicker.hideTooltip();hoverTooltipKey=nil end
        return false
    end)
end


local function chooseTool(id)
    if not toolPickerKind or not callbackCurrent(uiGeneration) or pending then return end
    -- Inventory and nearby objects may have changed since the row was rendered.
    for _,info in ipairs(availableApparatus(toolPickerKind)) do
        if info.id==id then
            inputPane='tools'
            selectedApparatusIds[toolPickerKind]=id;keyboardToolId=id
            rebuild();return
        end
    end
    rebuild()
end

local function toolPickerLayout(metrics)
    local viewport=metrics.viewport
    local kind=toolPickerKind
    local generation=uiGeneration
    local width=metrics.sideWidth
    local bodyWidth,innerWidth=width-40,width-56
    toolVisibleRows=math.max(1,math.floor((metrics.sideHeight-186)/76))
    local listHeight=math.max(1,metrics.sideHeight-190)
    local current,list=selectedAvailableApparatus(kind)
    local cursorPresent=false
    for _,info in ipairs(list) do if info.id==keyboardToolId then cursorPresent=true;break end end
    if not cursorPresent then keyboardToolId=current and current.id or nil end
    local offset=apparatusOffsets[kind]
    if offset==nil then
        offset=0
        for i,info in ipairs(list) do if info.id==keyboardToolId then offset=math.max(0,i-toolVisibleRows);break end end
    end
    local maxOffset=math.max(0,#list-toolVisibleRows)
    offset=math.max(0,math.min(offset,maxOffset));apparatusOffsets[kind]=offset
    local function currentCallback()
        return callbackCurrent(generation) and toolPickerKind==kind and not pending
    end
    local function setOffset(value)
        if not currentCallback() then return end
        local nextOffset=math.max(0,math.min(math.floor(tonumber(value) or 0),maxOffset))
        if nextOffset~=apparatusOffsets[kind] then apparatusOffsets[kind]=nextOffset;rebuild() end
    end
    local tabs={}
    for _,entry in ipairs(apparatusTypes) do tabs[#tabs+1]={id=entry.id,label=L(entry.label)} end
    local compactTitles=bodyWidth<300
    local nav=itemPicker.sectionTabs{name='alchemyToolType',tabs=tabs,active=kind,width=bodyWidth,height=40,
        activeWidth=math.floor(bodyWidth*.375),gap=4,labelPadding=1,
        textSize=compactTitles and 15 or nil,neighborTextSize=compactTitles and 12 or nil,
        onSelect=function(id)
            if not currentCallback() then return end
            inputPane='tools'
            toolPickerKind=id;keyboardToolId=nil;rebuild()
        end}
    for _,tab in ipairs(nav.content) do
        tab.events.mouseMove=async:callback(function()
            if currentCallback() then
                itemPicker.hideTooltip();hoverTooltipKey=nil
                pointerFocus('tools','tool-tabs',generation,true)
            end
            return false
        end)
        tab.events.focusLoss=async:callback(function()pointerFocus('tools','tool-tabs',generation,false);return false end)
    end
    local rows={}
    for i=offset+1,math.min(#list,offset+toolVisibleRows) do
        local info=list[i]
        local detail=L('AlchemyUiToolCap',{quality=tierLabel(apparatusCapFor(info))})
        if info.source=='world' then detail=L('AlchemyUiNearbyTool',{tool=detail}) end
        local row=itemPicker.itemRow{
            width=innerWidth-30,height=72,iconSize=44,icon=info.record and info.record.icon,
            wrapTitle=true,wrapDetail=true,
            title=cleanDisplayText(info.name),detail=detail,
            rightWidth=0,
            selected=current and current.id==info.id,keyboardFocused=keyboardToolId==info.id,
            onClick=function()if currentCallback() then chooseTool(info.id) end end,
        }
        row.name='alchemyToolChoice.'..info.id
        toolTooltip(row,kind,info.name,info,generation,viewport)
        rows[#rows+1]=row
    end
    if #rows==0 then rows[1]=txt(L('AlchemyUiNone'),innerWidth-30,72,false,ui.ALIGNMENT.Center) end
    local scrollbar=itemPicker.verticalScrollbar{totalRows=#list,visibleRows=toolVisibleRows,offset=offset,
        maxOffset=maxOffset,width=22,height=listHeight,onOffsetChanged=setOffset,
        onPointerFocus=function(focused)
            if currentCallback() then
                if focused then itemPicker.hideTooltip();hoverTooltipKey=nil end
                pointerFocus('tools','tool-scroll',generation,focused)
            end
        end}
    local listArea=itemPicker.area({fixedFlex({fixedFlex(rows,innerWidth-30,listHeight,false,4),scrollbar},
        innerWidth,listHeight,true,8)},bodyWidth,listHeight+12,{padding={left=8,right=8,top=6,bottom=6}})
    listArea.name='alchemyToolList'
    local _,caps=laboratoryState()
    local title=txt(L('AlchemyUiLaboratory'),bodyWidth,24,true,ui.ALIGNMENT.Center)
    local window=itemPicker.fixedWindow({
        title,
        fixedFlex({nav,listArea},bodyWidth,listHeight+52,false,0),
        txt(L('AlchemyUiApparatusCap',{quality=tierLabel(caps.overall)}),bodyWidth,24,false,ui.ALIGNMENT.Center),
        txt(L('AlchemyUiToolsHint'),bodyWidth,40,false,ui.ALIGNMENT.Center),
    },width,metrics.sideHeight,{layer='Windows',fixed=true})
    window.name='alchemyToolWindow'
    return windows.attachSide(window,title,metrics,rebuild)
end

local function ingredientTooltipSpec(r,skill)
    if mixingBottles and r.item then return itemPicker.itemTooltipSpec(r.item,{title=r.name,icon=r.icon,effectIcons=r.effectIcons,width=430}) end
    local extra={
        {label=L('AlchemyUiIngredientCount'),value=tostring(r.count)},
    }
    for _,e in ipairs(r.row.effects or {}) do
        local known=effectKnown(r.recordId,e)
        if not known then
            extra[#extra+1]={label=L('AlchemyUiUnknownEffect'),value=''}
        else
            local detail=L('AlchemyUiEffectPotency',{value=tostring(e.potency)})
            if not unlocked(e,skill) then
                detail=detail..' · '..L('AlchemyUiEffectRequiresSkill',{skill=tostring(slotRequirement(e.slot))})
            end
            extra[#extra+1]={label=effectName(e.key),value=detail,icon=effectIcon(e.key)}
        end
    end
    if r.item then
        return itemPicker.itemTooltipSpec(r.item,{title=r.name,icon=r.icon,rows=extra,width=430})
    end
    local rec=ingredientRecord(r.recordId)
    local rows={}
    if rec and rec.weight~=nil then rows[#rows+1]={label=L('requiemWeight'),value=tostring(rec.weight)} end
    if rec and rec.value~=nil then rows[#rows+1]={label=L('ItemPickerValue'),value=tostring(rec.value)} end
    for _,row in ipairs(extra) do rows[#rows+1]=row end
    return {title=r.name,icon=r.icon,rows=rows,width=430}
end

local function ingredientRow(r,skill)
    local index=selectedIndex(r.recordId)
    local generation=uiGeneration
    local tooltipKey='alchemy|'..tostring(r.recordId)
    local row=itemPicker.itemRow {
        width=INGREDIENT_ROW_WIDTH,height=42,icon=r.icon,iconSize=34,effectIcons=r.effectIcons,
        title=r.name,
        detail=string.format('x%d · %s',r.count,tostring(r.row.source or '')),
        rightText=index and tostring(index) or '',rightWidth=30,selected=index~=nil,
        keyboardFocused=r.recordId==keyboardIngredientId,
        onClick=function()if callbackCurrent(generation) then inputPane='ingredients';keyboardIngredientId=r.recordId;chooseIngredient(r.recordId) end end,
        tooltipKey=tooltipKey,
        tooltipSpec=function()
            if callbackCurrent(generation) then
                pointerFocus('ingredients',tooltipKey,generation,true)
                hoverTooltipKey=tooltipKey;return ingredientTooltipSpec(r,skill)
            end
        end,
    }
    row.events.focusLoss=async:callback(function()
        pointerFocus('ingredients',tooltipKey,generation,false)
        if callbackCurrent(generation) and hoverTooltipKey==tooltipKey then itemPicker.hideTooltip();hoverTooltipKey=nil end
        return false
    end)
    return row
end

local function selectedIngredientsPanel(allRows,skill,metrics)
    local byId={}
    for _,row in ipairs(allRows) do byId[row.recordId]=row end
    local width=mixingBottles and metrics.innerWidth or (metrics.innerWidth-6)/2
    local generation=uiGeneration
    local columns=mixingBottles and {{}} or {{},{}}
    for index,id in ipairs(selectedIngredients) do
        local r=byId[id] or {recordId=id,name=ingredientName(id),icon=ingredientIcon(id),count=0,row=data.ingredients[id] or {}}
        local key='alchemy-selected|'..id
        local row=itemPicker.itemRow {
            width=width,height=44,icon=r.icon,iconSize=32,effectIcons=r.effectIcons,title=r.name,
            detail=L('SmithingCraftIngredientCount',{have=tostring(r.count),need='1'}),
            available=r.count>0 and not pending,
            onClick=function()
                if not callbackCurrent(generation) or pending then return end
                inputPane='ingredients';keyboardIngredientId=id;table.remove(selectedIngredients,index);rebuild()
            end,
            tooltipKey=key,tooltipSpec=function()
                if callbackCurrent(generation) then
                    pointerFocus('ingredients',key,generation,true)
                    hoverTooltipKey=key;return ingredientTooltipSpec(r,skill)
                end
            end,
        }
        row.name='alchemySelectedIngredient.'..id..(mixingBottles and tostring(index) or '')
        row.events.focusLoss=async:callback(function()
            pointerFocus('ingredients',key,generation,false)
            if callbackCurrent(generation) and hoverTooltipKey==key then itemPicker.hideTooltip();hoverTooltipKey=nil end
            return false
        end)
        local column=columns[math.floor((index-1)/2)+1]
        column[#column+1]=row
    end
    local body
    if #selectedIngredients==0 then
        body=txt(L(mixingBottles and 'AlchemyMixHint' or 'AlchemyUiMultiSelectHint'),metrics.innerWidth,90,false,ui.ALIGNMENT.Center)
    else
        local content={}
        for _,column in ipairs(columns) do content[#content+1]=fixedFlex(column,width,90,false,2) end
        body=fixedFlex(content,metrics.innerWidth,90,true,6)
    end
    local panel=itemPicker.area({fixedFlex({
        fixedFlex({txt(L(mixingBottles and 'AlchemyMixSelected' or 'AlchemyUiSelectedIngredientsHeader'),metrics.innerWidth-88,20,true),
            txt('',80,20,false),
        },metrics.innerWidth,20,true,8),body,
    },metrics.innerWidth,112,false,2)},metrics.bodyWidth,metrics.selectedHeight,
        {padding={left=8,right=8,top=5,bottom=5}})
    panel.name='alchemySelectedIngredients'
    return panel
end

local function previewResultTier(analysis)
    return potionCatalog.resultTier(analysis.known or {},analysis.previewTier or 'bargain')
end

local function previewSourceGroup(groups)
    -- A mixed recipe uses its scalable effect's appearance. Inspect known groups
    -- only: a hidden scalable match must not change a visible cure preview.
    for _,group in ipairs(groups or {}) do
        if not potionCatalog.isFixed(group.key) then return group end
    end
    return (groups or {})[1]
end

local function previewPotionName(analysis)
    analysis=analysis or mixtureAnalysis()
    if #selectedIngredients<2 then return L('AlchemyUiUnknownPotionName') end
    local known=analysis.known or {}
    -- A hidden shared effect is not UI knowledge.  A combination with only
    -- hidden matches must look exactly like one with no matching effect at all.
    if #known==0 then return L('AlchemyUiUnknownPotionName') end
    local previewTier=previewResultTier(analysis)
    local names={}
    for _,group in ipairs(known) do names[#names+1]=group.name end
    if potionCatalog.isFixedResult(known) then
        if #known==1 then return L('AlchemyMvpFixedPotionName',{effect=known[1].name}) end
        return L('AlchemyMvpFixedPotionMultiName',{effects=table.concat(names,' + ')})
    end
    if #known==1 then
        local potionId=potionCatalog.recordId(known[1].key,previewTier)
        local rec=potionId and Potion.records[potionId] or nil
        if rec and rec.name and rec.name~='' then return tostring(rec.name) end
    end
    return L(effectCatalog.resultKind(known) == 'poison' and 'AlchemyPoisonMultiName' or 'AlchemyMvpPotionMultiName',{quality=tierLabel(previewTier),effects=table.concat(names,' + ')})
end

local function resultTooltipSpec(analysis)
    local rows={}
    local previewTier=previewResultTier(analysis)
    for _, group in ipairs(analysis.known or {}) do
        rows[#rows+1]={label=group.name,value=resultEffectStrength(group,previewTier),icon=group.icon}
    end

    -- Metadata must come only from a result the player can already infer.
    -- Using analysis.eligible here would leak that two unknown ingredient effects
    -- secretly match (weight/value would suddenly appear in the result card).
    local sourceGroup=previewSourceGroup(analysis.known)
    local sourceId=sourceGroup and potionCatalog.recordId(sourceGroup.key,previewTier) or nil
    if sourceId then
        local spec=itemPicker.recordTooltipSpec(sourceId,{title=previewPotionName(analysis),rows=rows,width=440})
        local keys={}
        for _,group in ipairs(analysis.known or {}) do keys[#keys+1]=group.key end
        local value=potionRules.mixtureValue(keys,previewTier)
        for _,row in ipairs(spec.rows or {}) do
            if row.label==L('ItemPickerValue') then row.value=tostring(value) end
        end
        return spec
    end
    return {title=previewPotionName(analysis),rows=rows,width=440}
end

local function layoutMetrics()
    local viewport=windows.viewport()
    local placement=windows.defaults(viewport,true)
    local minWidth=math.min(placement.mainWidth,454)
    local width,requestedHeight=windows.main.size(viewport,placement.mainWidth,placement.availableHeight,minWidth,1)
    local narrow=width<600
    local compact=requestedHeight<650
    local short=viewport.y<=500 or (viewport.y<=550 and width<530)
    local minimumListHeight=short and 42 or 76
    local singleLineMeta=compact and width>=530
    local metrics={viewport=viewport,width=width,bodyWidth=width-40,innerWidth=width-56,
        ingredientRows=5,navHeight=40,footerHeight=compact and 28 or 32,sectionGap=compact and 2 or 6,
        hintHeight=compact and 0 or (narrow and 40 or 28),resultHeight=112,
        ingredientChromeHeight=compact and 35 or 39,selectedHeight=122,
        resultCardHeight=80,headerHeight=narrow and (singleLineMeta and 50 or 72) or 80,
        showSubtitle=not narrow,
        metaHeight=narrow and not singleLineMeta and 44 or 22,sideWidth=placement.sideWidth,mainX=placement.mainX,
        sideX=placement.sideX,availableHeight=placement.availableHeight,
        defaultX=placement.defaultX,defaultMainWidth=placement.defaultMainWidth,mainWidth=width}
    metrics.verticalPadding=short and 2 or 14
    local function height()
        return metrics.headerHeight+metrics.navHeight+metrics.ingredientChromeHeight+metrics.hintHeight+math.max(minimumListHeight,45*metrics.ingredientRows-3)+3
            +metrics.selectedHeight+metrics.resultHeight+metrics.footerHeight+4*metrics.sectionGap+4+2*metrics.verticalPadding
    end
    local fixedHeight=height()-math.max(minimumListHeight,45*metrics.ingredientRows-3)-metrics.resultCardHeight
    metrics.resultCardHeight=itemPicker.readingHeight(metrics.availableHeight,fixedHeight+minimumListHeight,80)
    metrics.resultHeight=metrics.resultCardHeight+32
    while height()>metrics.availableHeight and metrics.ingredientRows>1 do metrics.ingredientRows=metrics.ingredientRows-1 end
    local chrome=height()-math.max(minimumListHeight,45*metrics.ingredientRows-3)
    metrics.width,metrics.height=windows.main.size(viewport,placement.mainWidth,height(),minWidth,chrome+minimumListHeight)
    metrics.ingredientListHeight=math.max(1,metrics.height-chrome)
    metrics.ingredientRows=math.max(1,math.floor((metrics.ingredientListHeight+3)/45))
    local toolRows=math.min(5,math.max(1,math.floor((placement.availableHeight-186)/76)))
    metrics.sideWidth,metrics.sideHeight=windows.side.size(viewport,placement.sideWidth,186+76*toolRows,230,262)
    metrics.ingredientPanelHeight=metrics.ingredientChromeHeight+metrics.hintHeight+metrics.ingredientListHeight+3
    return metrics
end

local function resultPanel(canBrew,metrics,analysis)
    local knownResult=#(analysis.known or {})>0
    local visual=potionCatalog.visual(knownResult and previewResultTier(analysis) or 'bargain')
    local title=analysis.reason and L(analysis.reason) or previewPotionName(analysis)

    -- Result characteristics are always visible. Hover is reserved for source
    -- ingredients and apparatus, not for the finished potion preview.
    local resultSpec=resultTooltipSpec(analysis)
    resultSpec.title=title
    resultSpec.icon=(visual and visual.icon) or resultSpec.icon
    if knownResult then
        local effects={}
        for _,group in ipairs(analysis.known) do
            effects[#effects+1]=potionEffectFor(group,analysis.previewTier)
        end
        resultSpec.effectIcons=potionIcon.forEffects(effects)
    end
    local content={
        txt(L('AlchemyUiResultHeader'),metrics.innerWidth,20,true),
        itemPicker.resultCard(resultSpec,{width=metrics.innerWidth,height=metrics.resultCardHeight,
            update=function()if element then element:update() end end,available=canBrew}),
    }

    local panel=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(content)},
    },metrics.bodyWidth,metrics.resultHeight,{padding={left=8,right=8,top=5,bottom=5},alpha=0.30})
    panel.name='alchemyResult'
    return panel
end

local function setScrollOffset(value,maxOffset)
    local nextOffset=math.max(0,math.min(math.floor(tonumber(value) or 0),math.max(0,tonumber(maxOffset) or 0)))
    if nextOffset~=scrollOffset then scrollOffset=nextOffset; rebuild() end
end

local function ingredientScrollbar(totalRows,maxOffset,height)
    local generation=uiGeneration
    return itemPicker.verticalScrollbar {
        totalRows=totalRows, visibleRows=VISIBLE_ROWS, offset=scrollOffset, maxOffset=maxOffset,
        width=SCROLLBAR_WIDTH, height=height,
        onOffsetChanged=function(value)if callbackCurrent(generation) and not pending then setScrollOffset(value,maxOffset) end end,
        onPointerFocus=function(focused)pointerFocus('ingredients','ingredient-scroll',generation,focused)end,
    }
end

local function buildLayout()
    windows.setActions({{id='brew',label=L(mixingBottles and 'AlchemyMixAction' or 'AlchemyMvpBrew'),key='E',enabled=false},
        {id='clear',label=L('AlchemyUiClear'),key='R',enabled=false},
        {id='close',label=L('AlchemyMvpClose'),key='Escape',run=destroyUi}})
    local metrics=layoutMetrics()
    local width,innerWidth=metrics.bodyWidth,metrics.innerWidth
    VISIBLE_ROWS=metrics.ingredientRows
    INGREDIENT_ROW_WIDTH=innerWidth-SCROLLBAR_WIDTH-8
    layoutViewportWidth,layoutViewportHeight=metrics.viewport.x,metrics.viewport.y
    local allInvRows=inventoryRows()
    local effectFilters=knownEffectFilters(allInvRows)
    effectFilterIndex=1
    for i, filter in ipairs(effectFilters) do
        if filter.key==effectFilterKey then effectFilterIndex=i; break end
    end
    if effectFilterIndex<1 or effectFilterIndex>#effectFilters then effectFilterIndex=1 end
    local currentFilter=effectFilters[effectFilterIndex] or effectFilters[1]
    effectFilterKey=currentFilter and currentFilter.key or 'all'
    local invRows=filterInventoryRows(allInvRows,currentFilter and currentFilter.key or 'all')
    displayedIngredients=invRows
    local cursorPresent=false
    for _,row in ipairs(invRows) do
        if row.recordId==keyboardIngredientId then cursorPresent=true;break end
    end
    if not cursorPresent then keyboardIngredientId=nil end
    local maxOffset=math.max(0,#invRows-VISIBLE_ROWS)
    scrollOffset=math.max(0,math.min(scrollOffset,maxOffset))
    local skill=skillValue(); local perk=alchemyPerkStatus(); local tools=laboratoryState()
    local rows={}
    local first=scrollOffset+1; local last=math.min(#invRows,first+VISIBLE_ROWS-1)
    for i=first,last do rows[#rows+1]=ingredientRow(invRows[i],skill) end
    if #invRows==0 then rows[#rows+1]=txt(L(mixingBottles and 'AlchemyMixEmpty' or 'AlchemyMvpNoIngredients'),INGREDIENT_ROW_WIDTH,math.min(70,metrics.ingredientListHeight),false,ui.ALIGNMENT.Center) end
    local tabs={}
    for _,filter in ipairs(effectFilters) do tabs[#tabs+1]={id=filter.key,label=cleanDisplayText(filter.name)} end
    local generation=uiGeneration
    local filterNav=itemPicker.sectionTabs{name='alchemyEffect',tabs=tabs,active=effectFilterKey,width=width,height=metrics.navHeight,
        enabled=not pending,onSelect=function(key)
            if not callbackCurrent(generation) or pending then return end
            inputPane='ingredients'
            effectFilterKey=key
            scrollOffset=0;keyboardIngredientId=nil
            rebuild()
        end}
    for _,tab in ipairs(filterNav.content) do
        tab.events.mouseMove=async:callback(function()pointerFocus('ingredients','effect-tabs',generation,true);return false end)
        tab.events.focusLoss=async:callback(function()pointerFocus('ingredients','effect-tabs',generation,false);return false end)
    end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,size=util.vector2(INGREDIENT_ROW_WIDTH,metrics.ingredientListHeight),autoSize=false},content=ui.content(rows)}
    local listContent={
        fixedFlex({
            txt(L(mixingBottles and 'AlchemyMixPotions' or 'AlchemyMvpIngredientsHeader'),innerWidth*.58,22,true),
            txt(L('AlchemyUiSelectedCount',{count=#selectedIngredients,max=mixingBottles and 2 or MAX_INGREDIENTS}),
                innerWidth*.42-8,22,true,ui.ALIGNMENT.End),
        },innerWidth,22,true,8,ui.ALIGNMENT.Center),
    }
    if metrics.hintHeight>0 then listContent[#listContent+1]=txt(L(mixingBottles and 'AlchemyMixHint' or 'AlchemyUiMultiSelectHint'),innerWidth,metrics.hintHeight,false) end
    listContent[#listContent+1]=fixedFlex({listRows,ingredientScrollbar(#invRows,maxOffset,metrics.ingredientListHeight)},innerWidth,metrics.ingredientListHeight,true,8,ui.ALIGNMENT.Start)
    local listBlock=itemPicker.area({
        fixedFlex(listContent,innerWidth,metrics.ingredientPanelHeight-12,false,4),
    },width,metrics.ingredientPanelHeight,{padding={left=8,right=8,top=6,bottom=6}})


    -- Availability reflects permission to attempt brewing, including unknown
    -- mixtures. Matching hidden effects must never influence this presentation.
    local analysis=mixtureAnalysis()
    local canBrew=not analysis.reason and #selectedIngredients>=2 and tools.mortar~=nil and perk.canBrew==true and not pending
    windows.setActions({{id='brew',label=L(mixingBottles and 'AlchemyMixAction' or 'AlchemyMvpBrew'),key='E',enabled=canBrew,run=requestCraft},
        {id='clear',label=L('AlchemyUiClear'),key='R',enabled=not pending and #selectedIngredients>0,
            run=function()selectedIngredients={};rebuild()end},
        {id='close',label=L('AlchemyMvpClose'),key='Escape',run=destroyUi}})
    local footerButtons=fixedFlex({},width,1,true,10,ui.ALIGNMENT.Center)
    footerButtons.name='alchemyFooter'

    local perkText=L('AlchemyUiSkill',{skill=math.floor(skill+0.5)})
    if perk.canBrew==true then
        perkText=perkText..' · '..L('AlchemyUiPotionCap',{quality=tierLabel(perk.potionTierCapKey or perk.tierCapKey)})
            ..' · '..L('AlchemyUiPoisonCap',{quality=tierLabel(perk.poisonTierCapKey or 'bargain')})
    else perkText=perkText..' · '..L('AlchemyUiBrewingLocked') end
    local headerRows={txt(L('AlchemyUiTitle'),width,26,true,ui.ALIGNMENT.Center)}
    if metrics.showSubtitle then
        headerRows[#headerRows+1]=txt(L(mixingBottles and 'AlchemyMixSubtitle' or 'AlchemyUiSubtitleSimple',{max=cfg.maxPotionEffects}),width,28,false,ui.ALIGNMENT.Center)
    end
    headerRows[#headerRows+1]=txt(perkText,width,metrics.metaHeight,false,ui.ALIGNMENT.Center)
    local header=fixedFlex(headerRows,width,metrics.headerHeight,false,2)

    local ingredientsSection=fixedFlex({filterNav,listBlock},width,metrics.navHeight+metrics.ingredientPanelHeight,false,0)
    ingredientsSection.name='alchemyIngredientChoices'
    local content={header,ingredientsSection,selectedIngredientsPanel(allInvRows,skill,metrics),resultPanel(canBrew,metrics,analysis),footerButtons}
    -- Fixed shell: selecting ingredients/results must never resize the laboratory.
    local window=itemPicker.fixedWindow(content,metrics.width,metrics.height,{layer='Windows',fixed=true,gap=metrics.sectionGap,
        padding={left=18,right=18,top=metrics.verticalPadding,bottom=metrics.verticalPadding}})
    window.name='alchemyLaboratory'
    return windows.attachMain(window,headerRows[1],metrics,rebuild)
end

local function createToolWindow()
    local ok,created=pcall(function()return ui.create(toolPickerLayout(layoutMetrics()),{noWarnUnused=true})end)
    if ok then toolElement=created
    elseif requiemDebugEnabled() then print(TAG..'TOOL UI CREATE FAILED | '..tostring(created)) end
end

local function selectMode(index)
    if not choiceIndex then return end
    if not choiceKeys[index] or not canOpen() then destroyUi();return end
    choiceHints.destroy()
    choiceWindow.finish()
    choiceIndex=nil
    mixingBottles=index==2
    rebuild()
end

local function choiceLayout()
    local generation=uiGeneration
    local choices={}
    for i,key in ipairs(choiceKeys) do
        choices[i]={label=L(key),selected=i==choiceIndex,onClick=function()
            if callbackCurrent(generation) and itemPicker.keyboardAllowed('alchemy') then selectMode(i) end
        end}
    end
    local screen=windows.viewport()
    layoutViewportWidth,layoutViewportHeight=screen.x,screen.y
    local inset=choiceHints.update(screen,{
        {id='select',label=L(choiceKeys[choiceIndex] or choiceKeys[1]),key='E',run=function()selectMode(choiceIndex)end},
        {id='close',label=L('AlchemyMvpClose'),key='Escape',run=destroyUi}})
    local layout=require('scripts.Requiem.context_ui').choicePanel(L('AlchemyUiTitle'),choices,
        {width=340,window=choiceWindow,screen=screen,resize=rebuild,bottomInset=inset})
    layout.name='alchemyModeChoice'
    return layout
end

rebuild=function()
    uiGeneration=uiGeneration+1
    itemPicker.hideTooltip();hoverTooltipKey=nil
    if element then
        element.layout=choiceIndex and choiceLayout() or buildLayout();element:update()
        itemPicker.registerKeyboardMenu('alchemy',function()return element~=nil end)
        if not choiceIndex and not toolsSuspended and I.UI and I.UI.getMode()=='Interface' then
            if toolElement then toolElement.layout=toolPickerLayout(layoutMetrics());toolElement:update()
            else createToolWindow() end
        end
    end
end
local function openUi(dataIn)
    if cfg.enabled~=true then return end
    if not canOpen() then ui.showMessage(L('AlchemyUiBrewingLocked'));return end
    apparatusId=lower(dataIn and dataIn.apparatusId)
    selectedApparatusIds={mortar=nil,retort=nil,alembic=nil,calcinator=nil}
    apparatusOffsets={};toolPickerKind='mortar';keyboardToolId=nil;hideTools()
    inputPane='ingredients';pointerOwner=nil;toolsSuspended=false
    worldContextActivator=dataIn and dataIn.worldActivator
    worldContextHitOffset=dataIn and dataIn.worldActivatorHitOffset
    worldApparatus=sanitizeWorldApparatus(dataIn and dataIn.nearbyApparatus or {})
    local preferredKind=apparatusKind(apparatusId)
    if preferredKind then selectedApparatusIds[preferredKind]=apparatusId;toolPickerKind=preferredKind end
    if dataIn and dataIn.worldActivator and validObject(dataIn.worldActivator) then
        local found=false
        for _,object in ipairs(worldApparatus) do if object==dataIn.worldActivator then found=true; break end end
        if not found then
            local info=worldApparatusInfo(dataIn.worldActivator)
            if info then worldApparatus[#worldApparatus+1]=dataIn.worldActivator end
        end
    end
    if element then rebuild(); return end
    -- Inventory apparatus use arrives while the built-in Interface mode is open.
    -- Replace that mode with an empty Interface host so the inventory closes
    -- before our laboratory window appears.  World-context opens use the same
    -- path, keeping one predictable lifecycle.
    -- addMode updates OpenMW's Lua mode stack immediately. setMode left it
    -- empty until engine acknowledgement, so onFrame tore down the new lab.
    choiceIndex=1
    if I.UI.getMode()=='Interface' then I.UI.removeMode('Interface') end
    I.UI.addMode('Interface',{windows={}})
    ownsMode=true
    local ok,created=pcall(function() return ui.create(choiceLayout(),{noWarnUnused=true}) end)
    if ok then
        element=created
        itemPicker.registerKeyboardMenu('alchemy',function()return element~=nil end)
    else
        destroyUi()
        if requiemDebugEnabled() then print(TAG..'UI CREATE FAILED | '..tostring(created)) end
    end
end
local function onCraftResult(result)
    if not result or tonumber(result.token)~=tokenSerial then return end
    pending=false
    if result.ok==true then
        local discovered=0
        for _,entry in ipairs(type(result.discovery)=='table' and result.discovery or {}) do
            if learnSlot(entry.recordId,entry.slot) then
                discovered=discovered+1
                if cfg.debugLogging~=false then
                    if requiemDebugEnabled() then print(string.format('%sDISCOVER BREW | ingredient=%s | slot=%s | effect=%s',TAG,tostring(entry.recordId),tostring(entry.slot),tostring(entry.effectKey))) end
                end
            end
        end
        local names,groups={},{}
        for _,key in ipairs(type(result.effectKeys)=='table' and result.effectKeys or {}) do
            names[#names+1]=effectName(key)
            groups[#groups+1]={key=key}
        end
        local successKey=potionCatalog.isFixedResult(groups) and 'AlchemyMvpFixedCraftSuccess' or 'AlchemyMvpCraftSuccess'
        ui.showMessage(L(successKey,{quality=tierLabel(result.tierKey),effect=#names>0 and table.concat(names,' + ') or L('AlchemyUiUnknownEffect')}))
        if discovered>0 then ui.showMessage(L('AlchemyUiEffectsDiscoveredCount',{count=discovered})) end
        local inv=Actor.inventory(self)
        local kept={}
        for _,id in ipairs(selectedIngredients) do if (tonumber(inv:countOf(id)) or 0)>0 then kept[#kept+1]=id end end
        selectedIngredients=mixingBottles and {} or kept
    else
        ui.showMessage(L('AlchemyMvpCraftFailed',{reason=tostring(result.reason or '?'):match('^AlchemyMix') and L(result.reason) or tostring(result.reason or '?')}))
    end
    if element then rebuild() end
end
local function onIngredientTasted(dataIn)
    local recordId=lower(dataIn and dataIn.recordId)
    local row=data.get(recordId)
    local first=row and row.effects and row.effects[1] or nil
    if not first then return end
    local learned=learnSlot(recordId,1)
    if learned then
        ui.showMessage(L('AlchemyUiEffectDiscovered',{ingredient=ingredientName(recordId),effect=effectName(first.key)}))
        if cfg.debugLogging~=false then
            if requiemDebugEnabled() then print(string.format('%sDISCOVER | ingredient=%s | slot=1 | effect=%s',TAG,recordId,tostring(first.key))) end
        end
    end
    if element then rebuild() end
end
local function onLoad(savedData)
    if element or toolElement then destroyUi() end
    knowledge={}
    if type(savedData)=='table' and tonumber(savedData.schema)==KNOWLEDGE_SCHEMA then
        knowledge=copyKnowledge(savedData.knowledge)
    end
    if cfg.debugLogging~=false then
        local ingredients=0; local effects=0
        for _,slots in pairs(knowledge) do ingredients=ingredients+1; for i=1,4 do if slots[i] then effects=effects+1 end end end
        if requiemDebugEnabled() then print(string.format('%sKNOWLEDGE LOAD | ingredients=%d | effects=%d',TAG,ingredients,effects)) end
    end
end
local function onSave()
    return {schema=KNOWLEDGE_SCHEMA,knowledge=copyKnowledge(knowledge)}
end

local function onTestSetup(dataIn)
    local target=math.max(0,math.floor(tonumber(dataIn and dataIn.skill) or 100)); local set=false
    local leveling=I.RequiemLeveling
    if leveling and type(leveling.debugSetSkillBase)=='function' then local ok,res=pcall(leveling.debugSetSkillBase,'alchemy',target); set=ok and res==true end
    if not set then pcall(function() NPC.stats.skills.alchemy(self).base=target end) end
    ui.showMessage(L('AlchemyMvpTestReady',{skill=target}))
end
local function onMouseWheel(vertical, _horizontal)
    if not element or choiceIndex or pending or not ownsMode or not I.UI or I.UI.getMode()~='Interface' then return end
    if not itemPicker.keyboardAllowed('alchemy') then return end
    if inputPane=='tools' and toolElement then
        local maxOffset=math.max(0,#availableApparatus(toolPickerKind)-toolVisibleRows)
        local offset=apparatusOffsets[toolPickerKind] or 0
        local nextOffset=itemPicker.wheelOffset(offset,maxOffset,vertical)
        if nextOffset~=offset then apparatusOffsets[toolPickerKind]=nextOffset;rebuild() end
        return
    end
    local invRows=filterInventoryRows(inventoryRows(),effectFilterKey or 'all')
    local maxOffset=math.max(0,#invRows-VISIBLE_ROWS)
    local nextOffset=itemPicker.wheelOffset(scrollOffset,maxOffset,vertical)
    if nextOffset~=scrollOffset then scrollOffset=nextOffset; rebuild() end
end
local function onKeyPress(key)
    if choiceHints.onKeyPress(key)then return true end
    if windows.onKeyPress and windows.onKeyPress(key) then return true end
    if not element or pending or not ownsMode then return false end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return false end
    if not itemPicker.keyboardAllowed('alchemy') then return false end
    if key.code==input.KEY.Escape then destroyUi();return true end
    local direction=itemPicker.navigationDirection(key)
    if choiceIndex then
        if direction then
            choiceIndex=itemPicker.selectionStep(#choiceKeys,choiceIndex,direction,0,#choiceKeys)
            rebuild()
        elseif itemPicker.isSelectionConfirmKey(key) then selectMode(choiceIndex)
        else return false end
        return true
    end
    if inputPane=='tools' and toolElement then
        if not direction then
            if itemPicker.isSelectionConfirmKey(key) and keyboardToolId then chooseTool(keyboardToolId) end
            return true
        end
        local list=availableApparatus(toolPickerKind)
        local index
        for i,info in ipairs(list) do if info.id==keyboardToolId then index=i;break end end
        local nextIndex,nextOffset=itemPicker.selectionStep(#list,index,direction,apparatusOffsets[toolPickerKind] or 0,toolVisibleRows)
        local info=nextIndex and list[nextIndex]
        if info and (info.id~=keyboardToolId or nextOffset~=apparatusOffsets[toolPickerKind]) then
            keyboardToolId=info.id;apparatusOffsets[toolPickerKind]=nextOffset;rebuild()
        end
        return true
    end
    if not direction then
        if not itemPicker.isSelectionConfirmKey(key) then return false end
        for _,row in ipairs(displayedIngredients) do
            if row.recordId==keyboardIngredientId then
                -- Enter uses the same bounded multi-selection as a row click.
                chooseIngredient(row.recordId)
                break
            end
        end
        return true
    end
    local cursorIndex=nil
    for index,row in ipairs(displayedIngredients) do
        if row.recordId==keyboardIngredientId then cursorIndex=index;break end
    end
    local nextIndex,nextOffset=itemPicker.selectionStep(#displayedIngredients,cursorIndex,direction,scrollOffset,VISIBLE_ROWS)
    local row=nextIndex and displayedIngredients[nextIndex] or nil
    if row and (row.recordId~=keyboardIngredientId or nextOffset~=scrollOffset) then
        -- Moving the cursor never adds/removes ingredients or attempts a brew.
        keyboardIngredientId=row.recordId
        scrollOffset=nextOffset
        rebuild()
    end
    return true
end
local function onFrame()
    choiceHints.onFrame()
    windows.onFrame()
    if not element or not I.UI or not I.UI.getMode then return end
    local mode=I.UI.getMode()
    if mode==nil then destroyUi()
    elseif mode~='Interface' then
        if not toolsSuspended then
            windows.main.finish()
            toolsSuspended=true;uiGeneration=uiGeneration+1
            hideTools();inputPane='ingredients';pointerOwner=nil
        end
    elseif mode=='Interface' then
        local viewport=windows.viewport()
        if toolsSuspended then toolsSuspended=false;rebuild()
        elseif viewport.x~=layoutViewportWidth or viewport.y~=layoutViewportHeight then rebuild() end
    end
end
if cfg.debugLogging~=false then if requiemDebugEnabled() then print(TAG..'READY | unified brewing + effect tabs + tabbed apparatus picker | knowledge-safe result preview + mouseWheel=true | canonical 4-slot IE knowledge | knowledge interface v8') end end
return {
    interfaceName='RequiemAlchemyMvp',
    interface={
        version=9,
        canOpen=canOpen,
        open=openUi,
        getKnownIngredientEffects=function(recordId) return knownIngredientEffects(recordId) end,
        getIngredientEffectSlots=function(recordId) return ingredientEffectSlots(recordId) end,
        isIngredientEffectKnown=function(recordId,slot)
            local row=data.get(recordId)
            local effect=row and row.effects and row.effects[tonumber(slot) or 0] or nil
            return effectKnown(recordId,effect)
        end,
    },
    engineHandlers={onFrame=onFrame,onMouseWheel=onMouseWheel,onKeyPress=onKeyPress,onInactive=destroyUi,onLoad=onLoad,onSave=onSave},
    eventHandlers={
        RequiemAlchemyMvpOpen=openUi,
        RequiemAlchemyMvpCraftResult=onCraftResult,
        RequiemAlchemyMvpTestSetup=onTestSetup,
        RequiemAlchemyIngredientTasted=onIngredientTasted,
    },
}
