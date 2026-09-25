---@omw-context player
-- Morrowind Requiem v0.96z81aa ALCHEMY UI — knowledge-safe preview + fixed outer window + scroll list
-- Shared item-picker layout: select ingredients -> tools -> result -> brew. No manual effect picker.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local data = require('scripts.Requiem.alchemy_mvp_data')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local potionCatalog = require('scripts.Requiem.potion_catalog')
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
local apparatusId = nil
local selectedApparatusIds = { mortar=nil, retort=nil, alembic=nil, calcinator=nil }
local worldApparatus = {} -- legal nearby world apparatus supplied by the contextual action
local scrollOffset = 0
local effectFilterIndex = 1
local effectFilterKey = 'all'
local pending = false
local tokenSerial = 0
local knowledge = {} -- save-local: knowledge[ingredientId][slot] = true
local KNOWLEDGE_SCHEMA = 1
local VISIBLE_ROWS = 5
local INGREDIENT_ROW_WIDTH = 620
local SCROLLBAR_WIDTH = 22
local MAX_INGREDIENTS = 4
local iconCache = {}
local selectionTexture = ui.texture({ path = 'textures/Requiem/white.png' })
local selectionColor = util.color.rgb(0.72, 0.62, 0.40)
local selectedTextColor = itemPicker.selectedTextColor

local tierNameKeys = {
    bargain='AlchemyMvpTierBargain', cheap='AlchemyMvpTierCheap', standard='AlchemyMvpTierStandard',
    quality='AlchemyMvpTierQuality', exclusive='AlchemyMvpTierExclusive',
}

local function lower(v) return string.lower(tostring(v or '')) end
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
    local rec = effectRecord(key)
    if rec and rec.name and rec.name ~= '' then return rec.name end
    return tostring(key)
end
local function effectIcon(key)
    local rec = effectRecord(key)
    return texture(rec and rec.icon or nil)
end
local function knownIngredientEffects(recordId)
    recordId=lower(recordId)
    local row=data.get(recordId)
    local out={}
    -- Knowledge is independent from potion/poison crafting support. A player can
    -- discover Damage Health/Magicka/Fatigue or Paralysis on an ingredient even
    -- while those effects are intentionally excluded from the current potion MVP.
    for _,e in ipairs(row and row.effects or {}) do
        if effectCatalog.get(e.key) and effectKnown(recordId,e) then
            local rec=effectRecord(e.key)
            out[#out+1]={
                slot=tonumber(e.slot) or 0, key=e.key, name=effectName(e.key),
                icon=rec and rec.icon or nil, potency=tonumber(e.potency) or 0,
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
            icon=known and rec and rec.icon or nil,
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
    local okDistance,distance=pcall(function() return (object.position-self.position):length() end)
    if not okDistance or distance>(tonumber(cfg.worldLaboratoryRadius) or 240.0) then return nil end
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

local function availableApparatus(kind)
    local out, byId = {}, {}
    local inv=Actor.inventory(self)
    if inv then
        for id,rec in pairs(Apparatus.records) do
            local rid=lower((rec and rec.id) or id)
            if apparatusKind(rid)==kind then
                local count=0; pcall(function() count=tonumber(inv:countOf(rid)) or 0 end)
                if count>0 then
                    local info={id=rid,record=rec,name=tostring(rec.name or rid),icon=texture(rec.icon),quality=tonumber(rec and rec.quality) or 0,source='inventory'}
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

local function cycleApparatus(kind,delta)
    local current,list=selectedAvailableApparatus(kind)
    if #list==0 then return end
    local index=1
    if current then
        for i,info in ipairs(list) do if info.id==current.id then index=i; break end end
    end
    index=((index-1+(tonumber(delta) or 1)) % #list)+1
    selectedApparatusIds[kind]=list[index].id
    rebuild()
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
local function perkCap()
    local status=alchemyPerkStatus()
    return quality.key(quality.index(status.potionTierCapKey or status.tierCapKey or cfg.defaultPerkCap or 'bargain'))
end

local function inventoryRows()
    local inv = Actor.inventory(self)
    if not inv then return {} end
    local rows = {}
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
            if effectCatalog.isSupported(e.key) and effectKnown(r.recordId, e) and not seen[e.key] then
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
            if e.key == filterKey and effectKnown(r.recordId, e) then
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
    recordId=lower(recordId)
    for i,id in ipairs(selectedIngredients) do
        if id==recordId then return i end
    end
    return nil
end

local function mixtureAnalysis()
    local result={eligible={},known={},hiddenCount=0,ingredientTier='bargain',finalTier='bargain',previewTier=nil}
    if #selectedIngredients<2 then return result end
    local skill=skillValue()
    local groups={}
    for _,recordId in ipairs(selectedIngredients) do
        local row=data.get(recordId)
        for _,e in ipairs(row and row.effects or {}) do
            if effectCatalog.isSupported(e.key) and unlocked(e,skill) then
                local group=groups[e.key]
                if not group then group={key=e.key,entries={}}; groups[e.key]=group end
                group.entries[#group.entries+1]={recordId=recordId,effect=e,known=effectKnown(recordId,e)}
            end
        end
    end
    local ingredientIndex=nil
    local knownIngredientIndex=nil
    for key,group in pairs(groups) do
        if #group.entries>=2 then
            table.sort(group.entries,function(a,b)
                local ap,bp=tonumber(a.effect.potency) or 1,tonumber(b.effect.potency) or 1
                if ap~=bp then return ap>bp end
                return tostring(a.recordId)<tostring(b.recordId)
            end)
            group.name=effectName(key)
            group.icon=effectIcon(key)
            group.a=tonumber(group.entries[1].effect.potency) or 1
            group.b=tonumber(group.entries[2].effect.potency) or 1
            group.ingredientTier=data.qualityForPotencies(group.a,group.b)
            local knownCount=0
            for _,entry in ipairs(group.entries) do if entry.known then knownCount=knownCount+1 end end
            group.known=knownCount>=2
            result.eligible[#result.eligible+1]=group
            if group.known then
                result.known[#result.known+1]=group
                local knownIdx=quality.index(group.ingredientTier)
                knownIngredientIndex=knownIngredientIndex and math.min(knownIngredientIndex,knownIdx) or knownIdx
            end
            local idx=quality.index(group.ingredientTier)
            ingredientIndex=ingredientIndex and math.min(ingredientIndex,idx) or idx
        end
    end
    table.sort(result.eligible,function(a,b) return string.lower(a.name)<string.lower(b.name) end)
    table.sort(result.known,function(a,b) return string.lower(a.name)<string.lower(b.name) end)
    result.hiddenCount=#result.eligible-#result.known
    result.ingredientTier=quality.key(ingredientIndex or quality.index('bargain'))
    local _,caps=laboratoryState()
    result.perkTier=perkCap()
    result.mortarTier=caps.mortar
    result.retortTier=caps.retort
    result.alembicTier=caps.alembic
    result.calcinatorTier=caps.calcinator
    result.finalTier=quality.finalTier(result.ingredientTier,result.perkTier,caps.mortar,caps.retort,caps.alembic,caps.calcinator)
    -- Knowledge-safe preview: hidden common effects must not affect anything the
    -- player can infer before brewing.  The authoritative craft still uses
    -- finalTier above, but previewTier is computed only from already-known
    -- common effects.  If there are none, no result metadata is exposed.
    if knownIngredientIndex then
        local knownIngredientTier=quality.key(knownIngredientIndex)
        result.previewTier=quality.finalTier(knownIngredientTier,result.perkTier,caps.mortar,caps.retort,caps.alembic,caps.calcinator)
    end
    return result
end

local function mixtureEffectSummary(analysis)
    analysis=analysis or mixtureAnalysis()
    local names={}
    for _,group in ipairs(analysis.known or {}) do names[#names+1]=group.name end
    -- Never reveal whether unknown effects happen to match across ingredients.
    if #names==0 then return L('AlchemyUiUnknownEffect') end
    return table.concat(names,' + ')
end

local function destroyUi()
    itemPicker.hideTooltip()
    if element then element:destroy(); element=nil end
    selectedIngredients={}
    pending=false; scrollOffset=0; effectFilterIndex=1; effectFilterKey='all'
    apparatusId=nil; selectedApparatusIds={mortar=nil,retort=nil,alembic=nil,calcinator=nil}; worldApparatus={}
    if ownsMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode,'Interface') end
    ownsMode=false
end
local function txt(value,width,height,header,align,color)
    return { type=ui.TYPE.Text, template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={ text=tostring(value or ''), autoSize=width==nil, size=width and util.vector2(width,height or 24) or nil,
            textSize=header and 16 or 13, textColor=color, textAlignH=align or ui.ALIGNMENT.Start, textAlignV=ui.ALIGNMENT.Center, textShadow=true } }
end
local function button(label,fn,width,height)
    width,height=width or 120,height or 28
    return {
        type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
        props={ text=tostring(label or ''), autoSize=false, size=util.vector2(width,height), textSize=15,
            textAlignH=ui.ALIGNMENT.Center, textAlignV=ui.ALIGNMENT.Center },
        events={ mouseClick=async:callback(function() if fn then fn() end return false end) },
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
    id=lower(id)
    local index=selectedIndex(id)
    if index then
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
    if pending or #selectedIngredients<2 or perk.canBrew~=true then return end
    local tools=laboratoryState()
    pending=true; tokenSerial=tokenSerial+1
    local chosen={}
    for i,id in ipairs(selectedIngredients) do chosen[i]=id end
    core.sendGlobalEvent('RequiemAlchemyMvpCraft',{
        actor=self,token=tokenSerial,ingredients=chosen,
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
    if not info then return {title=title,rows={{label=L('AlchemyUiToolCap'),value=tierLabel(capKey)}}} end
    local subtitle=info.source=='world' and L('AlchemyUiNearbyTool',{tool=info.name}) or info.name
    return itemPicker.recordTooltipSpec(info.id,{
        title=info.name, subtitle=subtitle, icon=info.record and info.record.icon or nil, width=390,
        rows={{label=L('AlchemyUiToolCap'),value=tierLabel(capKey)}}
    })
end

local function apparatusCard(kind,title,info,capKey,isLimiter)
    local name=info and info.name or L('AlchemyUiNone')
    if info and info.source=='world' then name=L('AlchemyUiNearbyTool',{tool=name}) end
    return itemPicker.itemRow {
        width=257,height=48,icon=info and info.record and info.record.icon or nil,iconSize=34,
        title=title, detail=name, detailSize=11, selected=info~=nil,
        tooltipKey='alchemy-apparatus|'..kind..'|'..tostring(info and info.id or 'none'),
        tooltipSpec=function() return apparatusTooltipSpec(info,capKey,title) end,
    }
end

local function apparatusSelector(kind,title,info,capKey,isLimiter)
    return fixedFlex({
        button('<',function() cycleApparatus(kind,-1) end,24,28),
        apparatusCard(kind,title,info,capKey,isLimiter),
        button('>',function() cycleApparatus(kind,1) end,24,28),
    },319,48,true,4,ui.ALIGNMENT.Center)
end
local function ingredientTooltipSpec(r,skill)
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
    return itemPicker.itemRow {
        width=INGREDIENT_ROW_WIDTH,height=46,icon=r.icon,iconSize=38,
        title=r.name,
        detail=string.format('x%d · %s',r.count,tostring(r.row.source or '')),
        rightText=index and tostring(index) or '',rightWidth=30,selected=index~=nil,
        onClick=function() chooseIngredient(r.recordId) end,
        tooltipKey='alchemy|'..tostring(r.recordId),
        tooltipSpec=function() return ingredientTooltipSpec(r,skill) end,
    }
end

local function previewPotionName(analysis)
    analysis=analysis or mixtureAnalysis()
    if #selectedIngredients<2 then return L('AlchemyUiUnknownPotionName') end
    local known=analysis.known or {}
    -- A hidden shared effect is not UI knowledge.  A combination with only
    -- hidden matches must look exactly like one with no matching effect at all.
    if #known==0 then return L('AlchemyUiUnknownPotionName') end
    local previewTier=analysis.previewTier or analysis.finalTier
    if #known==1 then
        local potionId=potionCatalog.recordId(known[1].key,previewTier)
        local rec=potionId and Potion.records[potionId] or nil
        if rec and rec.name and rec.name~='' then return tostring(rec.name) end
    end
    local names={}
    for _,group in ipairs(known) do names[#names+1]=group.name end
    return L('AlchemyMvpPotionMultiName',{quality=tierLabel(previewTier),effects=table.concat(names,' + ')})
end

local function resultTooltipSpec(analysis)
    local rows={}
    local previewTier=analysis.previewTier
    for _, group in ipairs(analysis.known or {}) do
        rows[#rows+1]={label=group.name,value=resultEffectStrength(group,previewTier or analysis.finalTier),icon=group.icon}
    end

    -- Metadata must come only from a result the player can already infer.
    -- Using analysis.eligible here would leak that two unknown ingredient effects
    -- secretly match (weight/value would suddenly appear in the result card).
    local sourceGroup=(analysis.known or {})[1]
    local sourceId=sourceGroup and previewTier and potionCatalog.recordId(sourceGroup.key,previewTier) or nil
    if sourceId then
        return itemPicker.recordTooltipSpec(sourceId,{title=previewPotionName(analysis),rows=rows,width=440})
    end
    return {title=previewPotionName(analysis),rows=rows,width=440}
end

local function resultPanel()
    local analysis=mixtureAnalysis()
    local knownResult=#(analysis.known or {})>0
    local visual=potionCatalog.visual(knownResult and (analysis.previewTier or analysis.finalTier or 'bargain') or 'bargain')
    local title=previewPotionName(analysis)

    -- Result characteristics are always visible. Hover is reserved for source
    -- ingredients and apparatus, not for the finished potion preview.
    local resultSpec=resultTooltipSpec(analysis)
    resultSpec.title=title
    resultSpec.icon=(visual and visual.icon) or resultSpec.icon
    local content={
        txt(L('AlchemyUiResultHeader'),650,20,true),
        itemPicker.resultCard(resultSpec,{width=650,height=58,leftWidth=300}),
    }

    return itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(content)},
    },666,92,{padding={left=8,right=8,top=5,bottom=5},alpha=0.30})
end

local function setScrollOffset(value,maxOffset)
    local nextOffset=math.max(0,math.min(math.floor(tonumber(value) or 0),math.max(0,tonumber(maxOffset) or 0)))
    if nextOffset~=scrollOffset then scrollOffset=nextOffset; rebuild() end
end

local function ingredientScrollbar(totalRows,maxOffset)
    return itemPicker.verticalScrollbar {
        totalRows=totalRows, visibleRows=VISIBLE_ROWS, offset=scrollOffset, maxOffset=maxOffset,
        width=SCROLLBAR_WIDTH, height=244,
        onOffsetChanged=function(value) setScrollOffset(value,maxOffset) end,
    }
end

local function buildLayout()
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
    local maxOffset=math.max(0,#invRows-VISIBLE_ROWS)
    scrollOffset=math.max(0,math.min(scrollOffset,maxOffset))
    local skill=skillValue(); local perk=alchemyPerkStatus(); local tools,toolCaps=laboratoryState(); local appCap=toolCaps.overall
    local appCapIndex=quality.index(appCap)
    local function limitsApparatus(capKey) return quality.index(capKey)==appCapIndex end

    local rows={}
    local first=scrollOffset+1; local last=math.min(#invRows,first+VISIBLE_ROWS-1)
    for i=first,last do rows[#rows+1]=ingredientRow(invRows[i],skill) end
    if #invRows==0 then rows[#rows+1]=txt(L('AlchemyMvpNoIngredients'),INGREDIENT_ROW_WIDTH,70,false,ui.ALIGNMENT.Center) end
    local filterNav=fixedFlex({
        button('<',function()
            effectFilterIndex=effectFilterIndex-1
            if effectFilterIndex<1 then effectFilterIndex=#effectFilters end
            effectFilterKey=effectFilters[effectFilterIndex].key
            scrollOffset=0
            rebuild()
        end,50,28),
        txt(L('AlchemyUiEffectFilter',{effect=currentFilter and currentFilter.name or L('AlchemyUiFilterAll')}),360,28,true,ui.ALIGNMENT.Center),
        button('>',function()
            effectFilterIndex=effectFilterIndex+1
            if effectFilterIndex>#effectFilters then effectFilterIndex=1 end
            effectFilterKey=effectFilters[effectFilterIndex].key
            scrollOffset=0
            rebuild()
        end,50,28),
    },650,28,true,10,ui.ALIGNMENT.Center)
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,size=util.vector2(INGREDIENT_ROW_WIDTH,244),autoSize=false},content=ui.content(rows)}
    local listBlock=itemPicker.area({
        fixedFlex({
            fixedFlex({txt(L('AlchemyMvpIngredientsHeader'),430,22,true),txt(L('AlchemyUiSelectedCount',{count=#selectedIngredients,max=MAX_INGREDIENTS}),210,22,true,ui.ALIGNMENT.End)},650,22,true,8,ui.ALIGNMENT.Center),
            txt(L('AlchemyUiMultiSelectHint'),650,28,false),
            fixedFlex({listRows,ingredientScrollbar(#invRows,maxOffset)},650,244,true,8,ui.ALIGNMENT.Start),
            fixedFlex({
                button(L('AlchemyUiClear'),function() selectedIngredients={}; rebuild() end,150,27),
                txt(#invRows>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#invRows)) or '0 / 0',130,27,false,ui.ALIGNMENT.Center),
            },650,27,true,10,ui.ALIGNMENT.Center),
        },650,330,false,4),
    },666,344,{padding={left=8,right=8,top=6,bottom=6}})

    local apparatusPanel=itemPicker.area({
        fixedFlex({
            fixedFlex({txt(L('AlchemyUiLaboratory'),310,22,true),txt(L('AlchemyUiApparatusCap',{quality=tierLabel(appCap)}),332,22,true,ui.ALIGNMENT.End)},650,22,true,8,ui.ALIGNMENT.Center),
            fixedFlex({
                apparatusSelector('mortar',L('AlchemyUiMortar'),tools.mortar,toolCaps.mortar,limitsApparatus(toolCaps.mortar)),
                apparatusSelector('retort',L('AlchemyUiRetort'),tools.retort,toolCaps.retort,limitsApparatus(toolCaps.retort)),
            },650,52,true,12,ui.ALIGNMENT.Center),
            fixedFlex({
                apparatusSelector('alembic',L('AlchemyUiAlembic'),tools.alembic,toolCaps.alembic,limitsApparatus(toolCaps.alembic)),
                apparatusSelector('calcinator',L('AlchemyUiCalcinator'),tools.calcinator,toolCaps.calcinator,limitsApparatus(toolCaps.calcinator)),
            },650,52,true,12,ui.ALIGNMENT.Center),
        },650,132,false,3),
    },666,144,{padding={left=8,right=8,top=5,bottom=5}})

    local analysis=mixtureAnalysis()
    local canBrew=#selectedIngredients>=2 and tools.mortar~=nil and perk.canBrew==true
    local footerButtons=fixedFlex({
        button((pending or not canBrew) and '-' or L('AlchemyMvpBrew'),function() if canBrew then requestCraft() end end,260,32),
        button(L('AlchemyMvpClose'),destroyUi,180,32),
    },666,32,true,10,ui.ALIGNMENT.Center)

    local perkInfo
    if perk.canBrew==true then
        perkInfo=fixedFlex({
            txt(L('AlchemyUiSkill',{skill=math.floor(skill+0.5)}),250,18,true,ui.ALIGNMENT.End),
            txt(L('AlchemyUiPotionCap',{quality=tierLabel(perk.potionTierCapKey or perk.tierCapKey)}),250,18,false,ui.ALIGNMENT.End),
            txt(L('AlchemyUiPoisonCap',{quality=tierLabel(perk.poisonTierCapKey or 'bargain')}),250,18,false,ui.ALIGNMENT.End),
        },250,54,false,0)
    else
        perkInfo=fixedFlex({
            txt(L('AlchemyUiSkill',{skill=math.floor(skill+0.5)}),250,20,true,ui.ALIGNMENT.End),
            txt(L('AlchemyUiBrewingLocked'),250,32,false,ui.ALIGNMENT.End),
        },250,54,false,0)
    end
    local header=fixedFlex({
        fixedFlex({txt(L('AlchemyUiTitle'),404,25,true),txt(L('AlchemyUiSubtitleSimple'),404,18,false)},404,54,false,0),
        perkInfo,
    },666,54,true,12,ui.ALIGNMENT.Center)

    local content={header,filterNav,listBlock,apparatusPanel,resultPanel(),footerButtons}
    -- Fixed shell: selecting ingredients/results must never resize the laboratory.
    return itemPicker.fixedWindow(content,706,756,{layer='Windows'})
end

rebuild=function() itemPicker.hideTooltip(); if element then element.layout=buildLayout(); element:update() end end
local function openUi(dataIn)
    if cfg.enabled~=true then return end
    apparatusId=lower(dataIn and dataIn.apparatusId)
    selectedApparatusIds={mortar=nil,retort=nil,alembic=nil,calcinator=nil}
    worldApparatus=sanitizeWorldApparatus(dataIn and dataIn.nearbyApparatus or {})
    local preferredKind=apparatusKind(apparatusId)
    if preferredKind then selectedApparatusIds[preferredKind]=apparatusId end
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
    if I.UI then
        if type(I.UI.setMode) == 'function' then
            local okMode = pcall(I.UI.setMode, 'Interface', { windows={} })
            ownsMode = okMode == true
        elseif I.UI.getMode and I.UI.getMode()==nil and I.UI.addMode then
            local okMode = pcall(I.UI.addMode, 'Interface', { windows={} })
            ownsMode = okMode == true
        end
    end
    local ok,created=pcall(function() return ui.create(buildLayout(),{noWarnUnused=true}) end)
    if ok then element=created; if cfg.debugLogging~=false then local _,caps=laboratoryState(); if requiemDebugEnabled() then print(string.format('%sOPEN | preferredTool=%s | nearbyWorld=%d | caps mortar=%s retort=%s alembic=%s calcinator=%s apparatus=%s perk=%s',TAG,tostring(apparatusId),#worldApparatus,tostring(caps.mortar),tostring(caps.retort),tostring(caps.alembic),tostring(caps.calcinator),tostring(caps.overall),tostring(perkCap()))) end end
    else if requiemDebugEnabled() then print(TAG..'UI CREATE FAILED | '..tostring(created)) end end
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
        local names={}
        for _,key in ipairs(type(result.effectKeys)=='table' and result.effectKeys or {}) do names[#names+1]=effectName(key) end
        ui.showMessage(L('AlchemyMvpCraftSuccess',{quality=tierLabel(result.tierKey),effect=#names>0 and table.concat(names,' + ') or L('AlchemyUiUnknownEffect')}))
        if discovered>0 then ui.showMessage(L('AlchemyUiEffectsDiscoveredCount',{count=discovered})) end
        local inv=Actor.inventory(self)
        local kept={}
        for _,id in ipairs(selectedIngredients) do if (tonumber(inv:countOf(id)) or 0)>0 then kept[#kept+1]=id end end
        selectedIngredients=kept
    else
        ui.showMessage(L('AlchemyMvpCraftFailed',{reason=tostring(result.reason or '?')}))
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
    if not element then return end
    local invRows=filterInventoryRows(inventoryRows(),effectFilterKey or 'all')
    local maxOffset=math.max(0,#invRows-VISIBLE_ROWS)
    local nextOffset=itemPicker.wheelOffset(scrollOffset,maxOffset,vertical)
    if nextOffset~=scrollOffset then scrollOffset=nextOffset; rebuild() end
end
local function onUpdate() if element and I.UI and I.UI.getMode and I.UI.getMode()==nil then destroyUi() end end
if cfg.debugLogging~=false then if requiemDebugEnabled() then print(TAG..'READY | v0.96z81aa | knowledge-safe result preview + mouseWheel=true | tooltip lifecycle safe + canonical 4-slot IE knowledge + potion/poison support separated | knowledge interface v8') end end
return {
    interfaceName='RequiemAlchemyMvp',
    interface={
        version=8,
        open=openUi,
        getKnownIngredientEffects=function(recordId) return knownIngredientEffects(recordId) end,
        getIngredientEffectSlots=function(recordId) return ingredientEffectSlots(recordId) end,
        isIngredientEffectKnown=function(recordId,slot)
            local row=data.get(recordId)
            local effect=row and row.effects and row.effects[tonumber(slot) or 0] or nil
            return effectKnown(recordId,effect)
        end,
    },
    engineHandlers={onUpdate=onUpdate,onMouseWheel=onMouseWheel,onInactive=destroyUi,onLoad=onLoad,onSave=onSave},
    eventHandlers={
        RequiemAlchemyMvpOpen=openUi,
        RequiemAlchemyMvpCraftResult=onCraftResult,
        RequiemAlchemyMvpTestSetup=onTestSetup,
        RequiemAlchemyIngredientTasted=onIngredientTasted,
    },
}
