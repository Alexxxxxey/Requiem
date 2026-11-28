---@omw-context player
-- The spell book, active effects and actual inventory objects belong to OpenMW.
-- Only personal marks and list visibility are saved by this window.
local core = require('openmw.core')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local details = require('scripts.Requiem.magic_window_extender_integration').interface
local card = require('scripts.Requiem.spell_buying_description')
local spells = require('scripts.Requiem.spell_presentation')
local catalog = require('scripts.Requiem.spell_catalog')
local tableFields = require('scripts.Requiem.loadout_columns')
local effectText = require('scripts.Requiem.inventory_enchantment_presentation').effectText
local activeEffects = require('scripts.Requiem.magic_active_effects')
local scrolls = require('scripts.Requiem.channel_scroll_rules')
local chargedItems = require('scripts.Requiem.channel_item_profiles')
local potionIcon = require('scripts.Requiem.potion_icon')
local viewFactory = require('scripts.Requiem.loadout_window_view')
local hostFactory = require('scripts.Requiem.loadout_window_host')
local L = core.l10n('RequiemMagic')
local R = core.l10n('Requiem')
local T = core.l10n('RequiemLoadout')
local pinned, hidden

local function copyMarks(source, includeItems)
    local result = {spells={}, powers={}}
    if includeItems then result.magicItems = {} end
    for kind, group in pairs(result) do
        for id, marked in pairs(source and source[kind] or {}) do
            if type(id) == 'string' and marked == true then group[id] = true end
        end
    end
    return result
end
pinned, hidden = copyMarks(nil,true), copyMarks()

local tabs = {
    {id='all', label=L('All')}, {id='spells', label=L('Spells')},
    {id='powers', label=L('Powers')}, {id='magicItems', label=L('Items')},
    {id='favorites', label=L('Favorites')},
}
for _, school in ipairs({'alteration','conjuration','destruction','illusion','mysticism','restoration'}) do
    tabs[#tabs + 1] = {id=school, label=R('SpellSchool' .. school)}
end
tabs[#tabs + 1] = {id='hidden', label=L('Hidden')}
tabs[#tabs + 1] = {id='effects', label=L('Effects')}
for _,tab in ipairs(tabs) do tab.icon=tableFields.categoryIcon(tab.id) end

local mixedColumns=tableFields.columns('name','type','school','rank','cost')
local spellColumns=tableFields.columns('name','school','rank','cost')
local itemColumns=tableFields.columns('name','school','charge')
local powerColumns=tableFields.columns('name','school','status')
local effectColumns=tableFields.columns('name','remaining','source')
local byTab={spells=spellColumns,magicItems=itemColumns,powers=powerColumns,effects=effectColumns}

local function schoolText(effects, school)
    if school then return R('SpellSchool'..school) end
    local names,seen={},{}
    for _,param in ipairs(effects or {}) do
        local id=param.effect and param.effect.school
        if id and not seen[id] then
            seen[id]=true
            names[#names+1]=R('SpellSchool'..id)
        end
    end
    if #names>0 then return table.concat(names,', ') end
end

local function spellKind(record)
    if record.type == core.magic.SPELL_TYPE.Spell then return 'spells' end
    if record.type == core.magic.SPELL_TYPE.Power then return 'powers' end
end

local function matchesSchool(effects, school, tab)
    if school then return school == tab end
    for _, param in ipairs(effects or {}) do
        if param.effect and param.effect.school == tab then return true end
    end
    return false
end

local function included(kind, id, tab, effects, school)
    if hidden[kind][id] then return tab == 'hidden' end
    return tab == 'all' or tab == kind or (tab == 'favorites' and pinned[kind][id])
        or matchesSchool(effects, school, tab)
end

local function effectLines(effects)
    local lines = {}
    for _, param in ipairs(effects or {}) do
        local label = effectText(param, false)
        if label and label ~= '' then lines[#lines + 1] = label end
    end
    return lines
end

local function spellDetail(record,kind,meta)
    local detail=card.text({id=record.id,meta=meta},details,R)
    if detail=='' then
        local lines=effectLines(record.effects)
        if kind=='spells' then
            table.insert(lines,1,R('MagicWindowBaseCostLabel')..': '..tostring(record.cost))
        end
        detail=table.concat(lines,'\n')
    end
    if kind=='powers' then
        local ready=Actor.spells(self):canUsePower(record.id)
        local status=L(ready and 'PowerReady' or 'PowerSpent')
        detail=detail~='' and (status..'\n'..detail) or status
    end
    return detail
end

local function collectSpells(rows, tab)
    local selected = Actor.getSelectedSpell(self)
    for _, record in pairs(Actor.spells(self)) do
        local kind = spellKind(record)
        if kind then
            local id = record.id
            local meta = spells.get(id)
            if included(kind, id, tab, record.effects, meta and meta.school) then
                local icon,nativeSchool=card.effectIcon(record)
                local cells={school=schoolText(record.effects,meta and meta.school),type=L(kind=='spells' and 'Spells' or 'Powers')}
                local cellText={}
                if kind=='spells' then
                    local rank=meta and meta.rank
                    cells.rank=catalog.rankOrder[rank]
                    if cells.rank then cellText.rank=R(catalog.rankNameKeys[rank]) end
                    local cost,perSecond,combatCost=details.getListCost(record,meta)
                    cells.cost=cost
                    if cost~=nil then
                        local amount=tableFields.numberText(cost)
                        if combatCost and combatCost~=cost then amount=amount..'/'..tableFields.numberText(combatCost) end
                        cellText.cost=perSecond and T('PerSecond',{amount=amount}) or amount
                    end
                elseif tab=='powers' then
                    local ready=Actor.spells(self):canUsePower(id)
                    cells.status=ready and 1 or 0
                    cellText.status=T(ready and 'Ready' or 'Spent')
                end
                rows[#rows + 1] = {
                    id=kind .. ':' .. id, nativeId=id, kind=kind, name=record.name,
                    cells=cells, cellText=cellText,
                    icon=card.iconPath(icon,meta and meta.school or nativeSchool),
                    marked=pinned[kind][id] == true, equipped=selected and selected.id == id,
                    detail=function() return spellDetail(record,kind,meta) end,
                }
            end
        end
    end
end

local function collectItems(rows)
    local selected = Actor.getSelectedEnchantedItem(self)
    for _, item in ipairs(details.selectableItems()) do
        local record = item.type.record(item)
        local enchantment = core.magic.enchantments.records[record.enchant]
        local scroll = scrolls.byRecord(item.recordId)
        local profile = scroll or chargedItems.forItem(item)
        local id = item.id
        local name = record.name or item.recordId
        local cells={school=schoolText(enchantment.effects,profile and profile.school)}
        local cellText={}
        if profile and not scroll then
            local charge=chargedItems.descriptionParams(profile,item)
            if charge then
                cells.charge=charge.charge
                cellText.charge=tableFields.numberText(charge.charge)..' / '..tableFields.numberText(charge.maxCharge)
            end
        end
        rows[#rows + 1] = {
            id='magicItems:' .. id, nativeId=id, kind='magicItems',
            name=tableFields.stackName(name,item.count), sortName=name, icon=potionIcon.base(item,record),
            effectIcons=potionIcon.effects(item,record),
            cells=cells, cellText=cellText,
            marked=pinned.magicItems[id] == true, equipped=selected and selected.id == id,
            charge=function()
                if item:isValid() and item.count>0 and not scroll then
                    return require('scripts.Requiem.item_charge_presentation').forItem(item)
                end
            end,
            detail=function()
                if not item:isValid() or item.count < 1 then return '' end
                return details.getItemDescription(item) or table.concat(effectLines(enchantment.effects), '\n')
            end,
        }
    end
end

local function tabAvailability()
    local available={magicItems=#details.selectableItems()>0, effects=activeEffects.collect(nil)}
    for _,record in pairs(Actor.spells(self)) do
        local kind=spellKind(record)
        if kind then
            local meta=spells.get(record.id)
            for _,tab in ipairs(tabs) do
                if not available[tab.id] and included(kind,record.id,tab.id,record.effects,meta and meta.school) then
                    available[tab.id]=true
                end
            end
        end
    end
    return available
end

local function rows(tab)
    local result = {}
    if tab == 'effects' then activeEffects.collect(result)
    elseif tab == 'magicItems' then collectItems(result)
    else collectSpells(result, tab) end
    return result
end

-- A stale button must not select an unlearned spell or a different stack of
-- the same scroll. Re-resolve through the actor and the same eligibility rules.
local function current(row)
    if row.kind == 'magicItems' then
        for _, item in ipairs(details.selectableItems()) do
            if item.id == row.nativeId then return item end
        end
    else
        local record = Actor.spells(self)[row.nativeId]
        if record and spellKind(record) == row.kind then return record end
    end
end

local view, host
local function activate(row)
    if not row or row.kind == 'effects' or not host.isOpen() then return false end
    local target = current(row)
    if not target then return false end
    if row.kind == 'magicItems' then Actor.setSelectedEnchantedItem(self, target)
    else Actor.setSelectedSpell(self, target) end
    return true
end

local function toggle(row, groups)
    if not current(row) then return false end
    local group = groups[row.kind]
    group[row.nativeId] = not group[row.nativeId] or nil
    return true
end

local function actions(row)
    if not row or row.kind == 'effects' then return {} end
    local result = {
        {label=L('Select'), hintKey='E', run=function() return activate(row) end},
        {label=L(pinned[row.kind][row.nativeId] and 'Unmark' or 'Mark'), hintBinding='favorite', run=function() toggle(row, pinned) end},
    }
    if row.kind ~= 'magicItems' then
        result[#result+1] = {label=L(hidden[row.kind][row.nativeId] and 'Restore' or 'Hide'),hintKey='H',
            run=function() toggle(row, hidden) end}
    end
    return result
end

view = viewFactory.new({name='RequiemMagic', rememberTab=true, inventoryRows=true, title=L('Title'), tabs=tabs,
    tabAvailability=tabAvailability,
    columns=function(tab) return byTab[tab] or mixedColumns end,
    toggleFavorite=function(row)
        return row~=nil and row.kind~='effects' and host.isOpen() and toggle(row,pinned)
    end,
    rows=rows, actions=actions, activate=activate, close=function() host.close() end})
host = hostFactory.new('Magic', view)

local function load(data)
    host.reset()
    pinned = copyMarks(data and data.pinned,true)
    hidden = copyMarks(data and data.hidden)
end

return {
    interfaceName='RequiemMagicWindow',
    interface={version=1, open=host.open, close=host.close, isOpen=host.isOpen,
        getPinned=function() return copyMarks(pinned,true) end,
        getSpellFields=details.getSpellFields,
        getCustomSpell=function(id)
            local record=core.magic.spells.records[id]
            if record then return {name=record.name, effects=record.effects} end
        end},
    engineHandlers={onInit=load, onLoad=load, onInactive=host.reset,
        onSave=function() return {pinned=copyMarks(pinned,true), hidden=copyMarks(hidden)} end,
        onFrame=host.onFrame, onKeyPress=host.onKeyPress, onKeyRelease=host.onKeyRelease, onMouseWheel=host.onMouseWheel},
}
