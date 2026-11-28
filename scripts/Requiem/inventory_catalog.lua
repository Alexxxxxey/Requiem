---@omw-context player
-- One set of categories, columns and item values for personal and exchange inventories.
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local carriedItem = require('scripts.Requiem.carried_item')
local poisonCache = require('scripts.Requiem.weapon_poison_cache')
local potionIcon = require('scripts.Requiem.potion_icon')
local tableFields = require('scripts.Requiem.loadout_columns')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local stolenStacks = require('scripts.Requiem.stolen_stacks')
local clothingCategories = require('scripts.Requiem.clothing_categories')
local T = core.l10n('RequiemInventory')
local Actor = types.Actor
local M = {}

local commonColumns = tableFields.columns('name','type','weight','value')
local weaponColumns = tableFields.columns('name','type','damage','weight','value')
local apparelColumns = tableFields.columns('name','type','armor','weight','value')

-- Armor and clothing assign different meanings to the same native type number.
local apparelTypes = {}
for _, kind in ipairs({types.Armor,types.Clothing}) do
    local names = {}
    for name, id in pairs(kind.TYPE) do
        names[id] = T('Type_'..name)
    end
    apparelTypes[kind] = names
end

local function typeName(item,record,kind)
    if kind=='weapons' then
        local ranged = require('scripts.Requiem.inventory_compact_stats').rangedTypeName(item,record)
        if ranged then return ranged end
        local profile = require('scripts.Requiem.directional_melee').profileKey(record)
        return profile and T('Type_'..profile) or T(kind)
    elseif kind=='apparel' then
        local category = item.type == types.Clothing and clothingCategories[item.recordId]
        if category then return T('Type_'..category) end
        return apparelTypes[item.type][record.type] or T(item.type==types.Armor and 'Armor' or 'Clothing')
    elseif kind=='potions' and item.recordId=='potion_t_bug_musk_01' then
        return T('Perfume')
    elseif kind=='books' and record.isScroll then
        return T('Scroll')
    elseif kind=='other' and record.isKey then
        return T('Key')
    elseif kind=='other' then
        for _,id in ipairs({'Apparatus','Repair','Lockpick','Probe','Light'}) do
            if item.type==types[id] then return T(id) end
        end
    end
    return T(kind)
end

local function cellsFor(item, record, kind, tab, wornByPlayer, count)
    local weight, value = record.weight, record.value
    if kind=='weapons' or kind=='apparel' then
        weight=equipmentStats.getLogicalWeight(item) or weight
        value=equipmentStats.getRequiemValue(item) or value
    end
    local stackWeight=weight and weight*count
    if wornByPlayer and types.Armor.objectIsInstance(item) then
        local effective=require('scripts.Requiem.armor_weight').getItemBreakdown(self,item,false).effectiveWeight
        if effective then
            -- Only the worn piece in a stack gets the armor perk's weight reduction.
            stackWeight=effective+(weight or 0)*(count-1)
            weight=effective
        end
    end
    local cells={type=typeName(item,record,kind),weight=weight,value=value,
        stackWeight=stackWeight,ratio=weight and weight>0 and value and value/weight or nil}
    local labels={weight=tableFields.numberText(weight),stackWeight=tableFields.numberText(cells.stackWeight),
        ratio=tableFields.numberText(cells.ratio)}
    if tab=='weapons' or tab=='apparel' then
        local combat=I.Combat
        if tab=='weapons' and combat and combat.getRequiemWeaponDisplayStats then
            local ok,stats=pcall(combat.getRequiemWeaponDisplayStats,item,self)
            if ok then cells.damage=require('scripts.Requiem.inventory_compact_stats').damageValue(stats) end
            labels.damage=cells.damage and string.format('%.0f',cells.damage)
        elseif types.Armor.objectIsInstance(item) and combat and combat.getRequiemArmorDisplayStats then
            local ok,stats=pcall(combat.getRequiemArmorDisplayStats,item,self)
            if ok and stats then cells.armor=stats.armorRating end
            labels.armor=tableFields.numberText(cells.armor)
        end
    end
    return cells,labels
end

function M.columns(tab)
    return tab=='weapons' and weaponColumns or tab=='apparel' and apparelColumns or commonColumns
end

-- The inventory owner can pass its local pins. Other windows take one
-- read-only snapshot through the interface for the entire pair of tables.
function M.playerState(pins)
    local inventory=I.RequiemInventoryWindow
    local worn={}
    for _,item in pairs(Actor.getEquipment(self)) do worn[item.id]=true end
    local offhand=I.RequiemOffhandThrowTest
    local secondary=offhand and offhand.getSelected()
    local tools={}
    local owner=I.RequiemEquipmentCompatibility
    if owner and owner.getSelectedTool then
        for _,kind in ipairs({'lockpick','probe'}) do
            local item=owner.getSelectedTool(kind)
            if item then tools[kind]=string.lower(item.recordId) end
        end
    end
    local theft = I.RequiemTheft
    local stolen = theft and stolenStacks.carriedCounts(Actor.inventory(self), theft.getStolenItems()) or {}
    return {pins=pins or (inventory and inventory.getPinned()) or {},worn=worn,secondary=secondary and secondary.id,
        stolen=stolen,isBookRead=inventory and inventory.isBookRead,tools=tools}
end

function M.pinId(item, pins)
    if pins[item.id] then return item.id end
    local favorites=I.RequiemFavorites
    local original=favorites and favorites.sourceItemId and favorites.sourceItemId(item.id)
    return original and pins[original] and original or item.id
end

function M.detail(item)
    if not item or not item:isValid() then return '' end
    return require('scripts.Requiem.inventory_window_details').describe(item,carriedItem.category(item))
end

-- Owners decide which items are visible and retain their IDs, availability,
-- actions and descriptions. A merchant may offer only part of a larger stack.
function M.present(row, tab, state)
    local item=row.item
    if not item or not item:isValid() or item.count<1 then return nil end
    local projected = (row.offerCount or 0) > 0
    local mine=item.parentContainer==self.object and not projected
    local marked=mine and state.pins[M.pinId(item,state.pins)]==true
    local kind=carriedItem.category(item)
    row.category,row.marked=kind,marked
    if tab~='all' and tab~=kind and not (tab=='favorites' and marked) then return nil end
    local record=item.type.record(item)
    if kind=='weapons' then
        state.coatings=state.coatings or poisonCache.snapshot()
        row.poisoned=poisonCache.entry(item,state.coatings)~=nil
    end
    row.bookRead=kind=='books' and state.isBookRead and state.isBookRead(item.recordId)
    local name=carriedItem.name(item,record)
    local count=row.count or item.count
    local stolen = state.stolen[item.id] or 0
    if projected then
        -- An offered sale moves the legal copies of its stack first.
        stolen = math.max(0, stolen - (item.count - count))
        row.equipped = false
    end
    row.stolenCount = math.min(stolen, count)
    local worn=mine and state.worn[item.id]
    row.cells,row.cellText=cellsFor(item,record,kind,tab,worn,count)
    row.name,row.sortName=tableFields.stackName(name,count),name
    row.icon=potionIcon.base(item,record)
    row.effectIcons=potionIcon.effects(item,record)
    row.charge=function() return require('scripts.Requiem.item_charge_presentation').forItem(item) end
    if mine then
        local tools=require('scripts.Requiem.security_tools')
        local tool=tools.kind(item)
        row.equipped=worn or item.id==state.secondary
            or (tool and state.tools and state.tools[tool]==string.lower(item.recordId)
                and tools.condition(item)>0) == true
    end
    if not row.detail then row.detail=function() return M.detail(item) end end
    return row
end

M.tabs = {}
for _, id in ipairs({'all','weapons','apparel','potions','food','ingredients','books','other','favorites'}) do
    M.tabs[#M.tabs+1] = {id=id, label=T(id), icon=tableFields.categoryIcon(id)}
end

function M.footer()
    local combat = I.Combat
    local rating
    if combat and combat.getRequiemDefenseDisplayStats then
        local ok, defense = pcall(combat.getRequiemDefenseDisplayStats, self)
        if ok and defense then rating = defense.armorRating end
    end
    local provider = I.RequiemInventoryPresentation
    local carry = provider and provider.getCarry()
    local gold = Actor.inventory(self):countOf('gold_001')
    return {
        {id='armor', label=T('FooterArmor'), value=rating and string.format('%.1f', rating) or '—'},
        {id='gold', label=T('FooterGold'), value=tostring(gold)},
        {id='weight', label=T('FooterWeight'), value=carry and string.format('%.1f / %.1f', carry.current, carry.maximum) or '—'},
    }
end

return M
