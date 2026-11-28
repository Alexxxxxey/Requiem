---@omw-context player
-- Read the current character's inventory and magic marks. Exact inventory object
-- IDs are intentional: another copy of the same record never inherits a key.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local Actor = types.Actor
local M = {}
-- Current stack ID -> extender's original pinned instance ID. Only a proven
-- native restack from a submitted removal can create this relationship.
local restacks, pending = {}, {}

local function call(fn, ...)
    if type(fn) ~= 'function' then return nil, false end
    local ok, value = pcall(fn, ...)
    return ok and value or nil, ok
end

local function instance(kind, item)
    return kind and kind.objectIsInstance and kind.objectIsInstance(item) == true
end

local function category(item, record)
    if instance(types.Weapon, item) then return 'weapons' end
    if instance(types.Armor, item) or instance(types.Clothing, item) then return 'apparel' end
    if instance(types.Potion, item) or instance(types.Ingredient, item)
        or (instance(types.Book, item) and record.isScroll) then return 'consumables' end
    return 'other'
end

local function adapters()
    local inventory, magic = I.RequiemInventoryWindow, I.RequiemMagicWindow
    local marks, inventoryOK = call(inventory and inventory.getPinned)
    local pinned, magicOK = call(magic and magic.getPinned)
    return marks or {}, pinned or {},
        {inventory=inventoryOK and marks~=nil,magic=magicOK and pinned~=nil}, magic
end

local potionIcon=require('scripts.Requiem.potion_icon')
local spellIcon=require('scripts.Requiem.magic_icons').spell

local function stackCounts(recordId)
    local counts = {}
    for _, item in ipairs(Actor.inventory(self):findAll(recordId)) do
        counts[item.id] = item.count
    end
    return counts
end

local function watchUnequip(entry, slot, replacement)
    local item = entry.item
    local before = stackCounts(item.recordId)
    for id in pairs(before) do
        if id ~= item.id and before[item.id] then
            -- UseItem may miss the current finalized event batch, then takes
            -- another synchronized phase for native equip. An explicit removal
            -- is already submitted. Include the current PLAYER update in both.
            pending[#pending + 1] = {item = item, recordId = item.recordId, before = before,
                sourceId = entry.id:sub(6), slot = slot, replacement = replacement,
                updatesLeft = replacement and 3 or 2}
            return
        end
    end
end

local function watchDisplacedFavorites(entries, replacement)
    local wornSlots = {}
    for slot, object in pairs(Actor.getEquipment(self)) do wornSlots[object.id] = slot end
    for _, entry in ipairs(entries) do
        if entry.equipped then
            local slot = wornSlots[entry.item.id]
            if slot ~= nil then watchUnequip(entry, slot, replacement) end
        end
    end
end

local function mergedInto(check, id, after)
    -- Native restack zeros the worn instance in the same container and adds
    -- its entire count to one existing stack. Reject drops, newly created
    -- copies, other disappearances and any competing inventory changes.
    if after[id] then return nil end
    local target
    for other, count in pairs(check.before) do
        if other ~= id and after[other] ~= count then
            if target or after[other] ~= count + check.before[id] then return nil end
            target = other
        end
    end
    for other in pairs(after) do
        if not check.before[other] then return nil end
    end
    return target
end

local function finishRestack(check, id, update)
    if not check.item:isValid() or check.item.parentContainer ~= self.object then return true end
    if check.item.count > 0 then
        if update then check.updatesLeft = check.updatesLeft - 1 end
        return check.updatesLeft <= 0 or not Actor.hasEquipped(self, check.item)
    end
    if check.replacement then
        local equipped = Actor.getEquipment(self, check.slot)
        if not equipped or equipped.id ~= check.replacement then return true end
    end
    local target = mergedInto(check, id, stackCounts(check.recordId))
    restacks[id] = nil
    if target and not restacks[target] then
        local favorites, pinned = adapters()
        if not favorites[target] and not (pinned.magicItems and pinned.magicItems[target]) then
            restacks[target] = check.sourceId
        end
    end
    return true
end

function M.finishRestacks(dt)
    for i = #pending, 1, -1 do
        local check = pending[i]
        local ok, done = pcall(finishRestack, check, check.item.id, dt ~= nil)
        if not ok or done then table.remove(pending, i) end
    end
end

function M.clearPendingRestacks() pending = {} end

function M.saveRestacks()
    M.finishRestacks()
    if next(restacks) then
        local saved = {}
        for id, source in pairs(restacks) do saved[id] = source end
        return saved
    end
end

function M.loadRestacks(saved)
    restacks, pending = {}, {}
    if type(saved) ~= 'table' then return end
    for id, source in pairs(saved) do
        if type(id) == 'string' and type(source) == 'string' and id ~= source then restacks[id] = source end
    end
end

local function collect()
    M.finishRestacks()
    local favorites, pinned, sources, magic = adapters()
    local magicItems = pinned.magicItems or {}
    local function marked(id) return favorites[id] == true or magicItems[id] == true end
    local result = {entries = {}, sources = sources}
    local health = {inventory = false, spells = false}
    local selectedSpell = call(Actor.getSelectedSpell, self)
    local selectedItem = call(Actor.getSelectedEnchantedItem, self)
    local inventory = call(Actor.inventory, self)
    if inventory then
        local all, ok = call(inventory.getAll, inventory)
        health.inventory = ok and all ~= nil
        if health.inventory then
            local seen = next(restacks) and {}
            for _, item in ipairs(all) do
                -- Inventory entries can disappear between UI pulses. A failed
                -- read drops only that stale entry, never the rest of the list.
                local okItem, entry = pcall(function()
                    if not item:isValid() or item.count < 1 then return nil end
                    local id = item.id
                    if seen then seen[id] = true end
                    if marked(id) then
                        -- A direct pin on the survivor takes ownership, so a
                        -- later explicit unpin cannot resurrect the old row.
                        restacks[id] = nil
                    else
                        id = restacks[id]
                        if not id then return nil end
                        if not marked(id) then
                            if sources.inventory and sources.magic then restacks[item.id] = nil end
                            return nil
                        end
                    end
                    local record = item.type.record(item)
                    if not record or not types.Item.isCarriable(item) then return nil end
                    local owner = I.RequiemEquipmentCompatibility
                    local equipped = Actor.hasEquipped(self, item) == true
                        or (owner and owner.isSelectedTool and owner.isSelectedTool(item)) == true
                    return {id = 'item:' .. id, kind = 'item',
                        name = record.name or item.recordId, icon = potionIcon.base(item,record), effectIcons=potionIcon.effects(item,record),
                        count = item.count, category = category(item, record),
                        selected = selectedItem ~= nil and selectedItem.id == item.id,
                        equipped = equipped, item = item}
                end)
                if okItem and entry then result.entries[#result.entries + 1] = entry end
            end
            if seen then
                for id in pairs(restacks) do
                    if not seen[id] then restacks[id] = nil end
                end
            end
        end
    end
    local known, knownOK = call(Actor.spells, self)
    health.spells = knownOK and known ~= nil
    if health.spells and sources.magic then
        -- Iterate the actual spellbook, not MWE's cached list. Passive abilities,
        -- deleted spells and stale pins never become selectable castables.
        for _, spell in pairs(known) do
            local okSpell, entry = pcall(function()
                local kind, pins
                if spell.type == core.magic.SPELL_TYPE.Spell then
                    kind, pins = 'spell', pinned.spells
                elseif spell.type == core.magic.SPELL_TYPE.Power then
                    kind, pins = 'power', pinned.powers
                end
                if not kind or not pins or pins[spell.id] ~= true then return nil end
                local override = call(magic and magic.getCustomSpell, spell.id)
                return {id = 'spell:' .. spell.id, kind = kind, spellId = spell.id,
                    name = override and override.name or spell.name or spell.id,
                    icon = spellIcon(override,spell.id) or spellIcon(spell), category = 'magic',
                    selected = selectedSpell ~= nil and selectedSpell.id == spell.id,
                    equipped = false}
            end)
            if okSpell and entry then result.entries[#result.entries + 1] = entry end
        end
    end
    table.sort(result.entries, function(a, b)
        local an, bn = string.lower(a.name), string.lower(b.name)
        if an == bn then return a.id < b.id end
        return an < bn
    end)
    return result, health
end

function M.snapshot()
    local ok, result = pcall(collect)
    if ok then return result end
    return {entries = {}, sources = {inventory = false, magic = false}}
end

local function activateItem(entry, entries)
    local item = entry.item
    local equipment = instance(types.Weapon, item) or instance(types.Armor, item)
        or instance(types.Clothing, item) or instance(types.Light, item)
    local tool = require('scripts.Requiem.security_tools').kind(item) ~= nil
    equipment = equipment or tool
    if equipment then
        -- The existing owner coordinates native UseItem with exact removal,
        -- avoiding a stale full-map write when equip and unequip share a batch.
        local owner = I.RequiemEquipmentCompatibility
        local action = owner and owner[entry.equipped and 'requestUnequip' or 'requestEquip']
        if type(action) ~= 'function' then return false, 'unsupported' end
        if entry.equipped then
            if action(item, not tool and function() watchUnequip(entry) end or nil) ~= true then return false, 'failed' end
        else
            if action(item) ~= true then return false, 'failed' end
            -- The public request queues native UseItem. Inspect its eventual
            -- result only if this particular replacement actually wins the slot.
            if not tool then pcall(watchDisplacedFavorites, entries, item.id) end
        end
        return true
    end
    local record = item.type.record(item)
    local enchantment = record.enchant and core.magic.enchantments.records[record.enchant]
    local castTypes = core.magic.ENCHANTMENT_TYPE
    local selectEnchantment = enchantment and (enchantment.type == castTypes.CastOnce
        or enchantment.type == castTypes.CastOnUse)
    if selectEnchantment then
        if type(Actor.setSelectedEnchantedItem) ~= 'function' then return false, 'unsupported' end
        Actor.setSelectedEnchantedItem(self, item)
    else
        -- Preserve public item-use hooks for Requiem potions, poison, food,
        -- equipment and books. Do not reproduce any of their gameplay here.
        core.sendGlobalEvent('UseItem', {object = item, actor = self.object})
    end
    return true
end

function M.sourceItemId(itemId)
    M.finishRestacks()
    return restacks[itemId] or itemId
end

function M.equipInventoryItem(item)
    if not item or not item:isValid() or item.parentContainer ~= self.object or item.count < 1 then return false end
    local snapshot = M.snapshot()
    local id = 'item:' .. M.sourceItemId(item.id)
    local owner = I.RequiemEquipmentCompatibility
    local equipped = Actor.hasEquipped(self,item)
        or (owner and owner.isSelectedTool and owner.isSelectedTool(item)) == true
    return activateItem({id=id,kind='item',item=item,equipped=equipped},snapshot.entries)
end

function M.activate(entryId)
    if type(entryId) ~= 'string' then return false, 'missing' end
    local collected, snapshot, health = pcall(collect)
    if not collected then return false, 'unavailable' end
    local itemId = entryId:sub(1, 5) == 'item:'
    local spellId = entryId:sub(1, 6) == 'spell:'
    if not itemId and not spellId then return false, 'missing' end
    if itemId and (not health.inventory or not (snapshot.sources.inventory or snapshot.sources.magic))
        or spellId and (not health.spells or not snapshot.sources.magic) then
        return false, 'unavailable'
    end
    for _, entry in ipairs(snapshot.entries) do
        if entry.id == entryId then
            local ok, success, reason = pcall(function()
                if entry.kind == 'item' then return activateItem(entry, snapshot.entries) end
                if type(Actor.setSelectedSpell) ~= 'function' then return false, 'unsupported' end
                local record = core.magic.spells.records[entry.spellId]
                if not record then return false, 'missing' end
                -- Selection only: existing Requiem preparation/Quick/channel
                -- handling remains the sole authority for an eventual cast.
                Actor.setSelectedSpell(self, record)
                return true
            end)
            if not ok then return false, 'failed' end
            return success, reason
        end
    end
    return false, 'missing'
end

return M
