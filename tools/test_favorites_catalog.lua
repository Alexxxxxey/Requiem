-- Actual read-only extender API shapes + live exact-instance selection paths.
package.path='optional/requiem_ui/?.lua;'..package.path
local events, spellSelections, itemSelections, unequips = {}, {}, {}, {}
local reads = {inventory = 0, magic = 0, known = 0}
local self = {object = {id = 'player'}}
local I = {}
local selectedSpell, selectedItem
local equipped, known, inventory = {}, {}, {}
local slots = {}
local records = {}
local constants = {Spell = 0, Ability = 1, Power = 5}
local enchantTypes = {CastOnce = 1, CastOnUse = 2, CastOnStrike = 0, ConstantEffect = 3}
local enchantments = {scroll_ench = {type = 1}, usable_ench = {type = 2}, hit_ench = {type = 0}, constant_ench = {type = 3}}
local types = {Actor = {}, Item = {isCarriable = function(item) return item.carriable ~= false end}}
for _, name in ipairs({'Weapon', 'Armor', 'Clothing', 'Light', 'Potion', 'Ingredient', 'Book', 'Miscellaneous', 'Lockpick', 'Probe'}) do
    local itemType = {}
    itemType.objectIsInstance = function(item) return item.type == itemType end
    itemType.record = function(item) return item.record end
    types[name] = itemType
end
local function item(id, recordId, itemType, enchant, count)
    return {id = id, recordId = recordId, type = types[itemType], count = count or 1, parentContainer = self.object,
        record = {name = recordId, icon = 'icons/' .. recordId .. '.dds', enchant = enchant,
            isScroll = itemType == 'Book' and enchant ~= nil},
        valid = true, isValid = function(o) return o.valid end}
end
local sword = item('sword-instance-1', 'iron_sword', 'Weapon', 'hit_ench')
local otherSword = item('sword-instance-2', 'iron_sword', 'Weapon', 'hit_ench')
local potion = item('potion-instance', 'health', 'Potion', nil, 3)
local scroll = item('scroll-instance', 'scroll', 'Book', 'scroll_ench', 2)
local ring = item('ring-instance', 'magic_ring', 'Clothing', 'usable_ench')
local staff = item('staff-instance', 'requiem_staff', 'Weapon', 'usable_ench')
local foreign = item('foreign-instance', 'foreign_weapon', 'Weapon', 'usable_ench')
local armor = item('armor-instance', 'iron_cuirass', 'Armor')
local shirt = item('shirt-instance', 'common_shirt_01', 'Clothing')
local robe = item('robe-instance', 'enchanted_robe', 'Clothing', 'constant_ench')
local ingredient = item('ingredient-instance', 'ingred_wickwheat_01', 'Ingredient', nil, 3)
local food = item('food-instance', 'ingred_bread_01', 'Ingredient', nil, 4)
local alcohol = item('alcohol-instance', 'potion_comberry_wine_01', 'Potion', nil, 2)
local book = item('book-instance', 'plain_book', 'Book')
local zero = item('empty-stack', 'empty', 'Potion'); zero.count = 0
local invalid = item('invalid-item', 'invalid', 'Potion'); invalid.valid = false
inventory = {sword, otherSword, potion, scroll, ring, staff, foreign, armor, shirt, robe, ingredient, food, alcohol, book, zero, invalid}
local ctx = {favoriteItems = {[sword.id] = true, [potion.id] = true, [scroll.id] = true,
    [staff.id] = true, [foreign.id] = true, [armor.id] = true, [ingredient.id] = true,
    [food.id] = true, [alcohol.id] = true, [shirt.id] = true, [robe.id] = true,
    [book.id] = true, [zero.id] = true, [invalid.id] = true, ['lost-item'] = true}, favoriteRevision = 4}
local pinned = {spells = {fire = true, forgotten = true, passive = true, power = true},
    powers = {power = true, fire = true, passive = true},
    magicItems = {[scroll.id] = true, [ring.id] = true, ['lost-magic-item'] = true}}
local effect = {effect = {icon = 'icons/fire.dds'}}
records.fire = {id = 'fire', type = constants.Spell, name = 'Fire', effects = {effect}}
records.power = {id = 'power', type = constants.Power, name = 'Power', effects = {effect}}
records.passive = {id = 'passive', type = constants.Ability, name = 'Ability', effects = {effect}}
records.forgotten = {id = 'forgotten', type = constants.Spell, name = 'Forgotten', effects = {effect}}
known = {records.fire, records.power, records.passive}
I.RequiemInventoryWindow = {getPinned = function() reads.inventory = reads.inventory + 1; return ctx.favoriteItems end}
I.RequiemEquipmentCompatibility = {requestUnequip = function(object)
    assert(equipped[object.id], 'catalog requested removal of an unequipped item')
    unequips[#unequips + 1] = object
    return true
end, requestEquip = function(object)
    assert(not equipped[object.id], 'catalog equipped an already-worn item')
    events[#events + 1] = {name='UseItem', data={object=object, actor=self.object}}
    return true
end}
I.RequiemMagicWindow = {getPinned = function() reads.magic = reads.magic + 1; return pinned end,
    getCustomSpell = function(id)
        if id == 'fire' then return {name = 'Localized fire', effects = {{effect = {icon = 'icons/override.dds'}}}} end
    end}
types.Actor.inventory = function() return {getAll = function() return inventory end,
    findAll = function(_, recordId)
        local matches = {}
        for _, object in ipairs(inventory) do
            if object.recordId == recordId and object.valid and object.count > 0 then matches[#matches + 1] = object end
        end
        return matches
    end} end
types.Actor.spells = function() reads.known = reads.known + 1; return known end
types.Actor.hasEquipped = function(_, object) return equipped[object.id] == true end
types.Actor.getEquipment = function(_, slot)
    if slot ~= nil then return slots[slot] end
    return slots
end
types.Actor.getSelectedSpell = function() return selectedSpell end
types.Actor.getSelectedEnchantedItem = function() return selectedItem end
types.Actor.setSelectedSpell = function(actor, record)
    assert(actor == self and record ~= nil)
    spellSelections[#spellSelections + 1] = record
    selectedSpell, selectedItem = record, nil
end
types.Actor.setSelectedEnchantedItem = function(actor, object)
    assert(actor == self)
    itemSelections[#itemSelections + 1] = object
    selectedSpell, selectedItem = nil, object
end
package.loaded['openmw.core'] = {magic = {SPELL_TYPE = constants, ENCHANTMENT_TYPE = enchantTypes,
    spells = {records = records}, enchantments = {records = enchantments}},
    sendGlobalEvent = function(name, data) events[#events + 1] = {name = name, data = data} end}
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.self'] = self
package.loaded['openmw.types'] = types
local catalog = require('scripts.RequiemUI.favorites_catalog')
local function snapshot()
    local value = catalog.snapshot()
    local byId = {}
    for _, entry in ipairs(value.entries) do
        assert(not byId[entry.id], 'duplicate exact entry')
        byId[entry.id] = entry
    end
    return byId, value
end
local function denied(id, reason)
    local ok, actual = catalog.activate(id)
    assert(ok == false and actual == reason, tostring(id) .. ': ' .. tostring(actual))
end

local byId, value = snapshot()
assert(value.sources.inventory and value.sources.magic and #value.entries == 15)
assert(not byId['item:' .. otherSword.id] and not byId['spell:forgotten'] and not byId['spell:passive'])
assert(not byId['item:empty-stack'] and not byId['item:invalid-item'])
assert(byId['spell:fire'].kind == 'spell' and byId['spell:power'].kind == 'power')
assert(byId['spell:fire'].name == 'Localized fire' and byId['spell:fire'].icon == 'icons/override.dds')
assert(byId['item:' .. sword.id].category == 'weapons' and byId['item:' .. armor.id].category == 'apparel')
assert(byId['item:' .. potion.id].category == 'consumables' and byId['item:' .. scroll.id].category == 'consumables')
assert(byId['item:' .. ingredient.id].category == 'consumables' and byId['item:' .. book.id].category == 'other')
assert(byId['item:' .. food.id].category == 'consumables' and byId['item:' .. alcohol.id].category == 'consumables')
assert(byId['item:' .. potion.id].count == 3 and byId['item:' .. ring.id].item == ring)
do
    local art=require('scripts.Requiem.magic_icon_catalog')
    local recordId,icon=scroll.recordId,scroll.record.icon
    scroll.recordId='requiem_scroll_fireball';scroll.record.icon=art.scrolls[scroll.recordId]
    local entries=snapshot()
    local entry=assert(entries['item:'..scroll.id])
    assert(entry.icon=='icons/requiem/scroll_base.png' and entry.effectIcons[1]==art.scrollGlyphs[scroll.recordId])
    assert(entry.effectIcons.reservedSlots==1)
    scroll.recordId,scroll.record.icon=recordId,icon
end

-- Normal item use always passes through native ItemUsage; no direct inventory
-- mutation, equipment replacement, consumption, casting or charge transaction.
assert(catalog.activate('item:' .. sword.id))
assert(#events == 1 and events[1].name == 'UseItem')
assert(events[1].data.object == sword and events[1].data.actor == self.object)
equipped[sword.id] = true
assert(catalog.activate('item:' .. sword.id) and #events == 1 and unequips[1] == sword,
    'equipped weapon must request exact-instance removal through the shared owner')
assert(catalog.activate('item:' .. potion.id) and #events == 2 and potion.count == 3)

-- Scrolls stay selection-only. Physical wearables, including CastOnUse clothing
-- and weapons/staves, equip via UseItem and remove via the existing owner.
assert(catalog.activate('item:' .. scroll.id) and #itemSelections == 1 and selectedItem == scroll)
assert(scroll.count == 2 and #events == 2)
local candle = item('candle-instance', 'light_com_candle_01', 'Light')
inventory[#inventory+1] = candle
ctx.favoriteItems[candle.id] = true
for _,object in ipairs({ring, foreign, staff, armor, shirt, robe, candle}) do
    local queued, removed, magicSelections = #events, #unequips, #itemSelections
    assert(catalog.activate('item:' .. object.id))
    assert(#events == queued + 1 and events[#events].name == 'UseItem'
        and events[#events].data.object == object and events[#events].data.actor == self.object,
        'wearable must retain native ItemUsage equip for ' .. object.recordId)
    assert(#unequips == removed and #itemSelections == magicSelections and selectedItem == scroll,
        'wearable equip selected/cast its enchantment or requested removal')
    equipped[object.id] = true
    assert(catalog.activate('item:' .. object.id))
    assert(#events == queued + 1 and #unequips == removed + 1 and unequips[#unequips] == object,
        'second activation must request exact equipped item removal: ' .. object.recordId)
    assert(#itemSelections == magicSelections and object.count == 1,
        'wearable removal must not select magic or consume the item')
    equipped[object.id] = nil -- native acknowledgement is asynchronous
end
assert(catalog.activate('spell:fire') and selectedSpell == records.fire and #spellSelections == 1)
assert(catalog.activate('spell:power') and selectedSpell == records.power and #spellSelections == 2)
byId = snapshot()
assert(byId['spell:power'].selected and not byId['item:' .. staff.id].equipped)

-- Requiem food (INGR), alcohol (ALCH), alchemy tasting and ordinary armor all
-- dispatch one exact-object UseItem request. Native consumption/ItemUsage keep
-- authority over effects, quantity and equipment; Favorites never selects a
-- consumable as an enchanted item or spends a second copy itself.
for _, object in ipairs({potion, food, alcohol, ingredient, armor}) do
    local queued, magicSelections, spellCount, count = #events, #itemSelections, #spellSelections, object.count
    assert(catalog.activate('item:' .. object.id))
    assert(#events == queued + 1 and events[#events].name == 'UseItem')
    assert(events[#events].data.object == object and events[#events].data.actor == self.object)
    assert(#itemSelections == magicSelections and #spellSelections == spellCount and object.count == count,
        'favorite activation must preserve downstream item-use authority for ' .. object.recordId)
end
local beforeBusy=#events
I.RequiemConsumption={requestUse=function(object) assert(object==food); return false end}
denied('item:'..food.id,'consumption')
assert(#events==beforeBusy)
I.RequiemConsumption=nil
equipped[armor.id] = true
local queued = #events
local removed = #unequips
assert(catalog.activate('item:' .. armor.id) and #events == queued and #unequips == removed + 1
    and unequips[#unequips] == armor, 'equipped armor must request removal')
local equipmentOwner=I.RequiemEquipmentCompatibility
I.RequiemEquipmentCompatibility=nil
denied('item:' .. armor.id, 'unsupported')
I.RequiemEquipmentCompatibility={requestEquip=function()error('unequip fell back to equip')end}
denied('item:' .. armor.id, 'unsupported')
I.RequiemEquipmentCompatibility={requestUnequip=function()return false end}
denied('item:' .. armor.id, 'failed')
I.RequiemEquipmentCompatibility=equipmentOwner

-- Neither cached rows nor record-ID lookups can select a removed/unknown copy.
inventory = {otherSword, potion, scroll, ring, staff, foreign}
denied('item:' .. sword.id, 'missing')
denied('item:' .. otherSword.id, 'missing')
known = {records.power, records.passive}
denied('spell:fire', 'missing')
pinned.powers.power = nil
denied('spell:power', 'missing')
ctx.favoriteItems[potion.id] = nil
denied('item:' .. potion.id, 'missing')
denied('record:iron_sword', 'missing')
denied(nil, 'missing')

-- Sources can independently disappear/reappear; absence never creates an
-- internal favorites list or mutates either character window's saved marks.
local ie, magic = I.RequiemInventoryWindow, I.RequiemMagicWindow
I.RequiemInventoryWindow = nil
byId, value = snapshot()
assert(not value.sources.inventory and value.sources.magic and byId['item:' .. ring.id])
assert(not byId['item:' .. staff.id])
I.RequiemMagicWindow = nil
byId, value = snapshot()
assert(#value.entries == 0 and not value.sources.magic)
denied('item:' .. ring.id, 'unavailable')
denied('spell:power', 'unavailable')
I.RequiemInventoryWindow = ie
I.RequiemMagicWindow = {getPinned = function() error('not initialized') end}
_, value = snapshot()
assert(value.sources.inventory and not value.sources.magic)
denied('spell:power', 'unavailable')
local inventoryAPI = types.Actor.inventory
types.Actor.inventory = function() error('inventory unavailable') end
denied('item:' .. staff.id, 'unavailable')
types.Actor.inventory = inventoryAPI

-- Public action failure is reported and never silently selects another object.
local select = types.Actor.setSelectedEnchantedItem
types.Actor.setSelectedEnchantedItem = nil
denied('item:' .. scroll.id, 'unsupported')
types.Actor.setSelectedEnchantedItem = function() error('native action failed') end
denied('item:' .. scroll.id, 'failed')
types.Actor.setSelectedEnchantedItem = select
assert(ctx.favoriteRevision == 4 and ctx.favoriteItems[sword.id] == true)
assert(pinned.magicItems[scroll.id] and pinned.spells.fire and reads.inventory > 10 and reads.known > 10)
-- A failed native list/foreign interface cannot break the menu or leak an
-- exception from activate's public result contract.
types.Actor.inventory = function() return {getAll = function() return 42 end} end
_, value = snapshot()
assert(#value.entries == 0 and not value.sources.inventory and not value.sources.magic)
denied('item:' .. staff.id, 'unavailable')
types.Actor.inventory = inventoryAPI

-- Native equip retains the original stack ID on the worn unit. Unequip can
-- zero it and add its count to an existing stack. Observe only this submitted
-- write; another identical object is never enough to infer the relationship.
local submitted
I.RequiemMagicWindow = magic
equipmentOwner.requestUnequip = function(_, callback) submitted = callback; return true end
local function requestRestack(worn, sourceId)
    equipped[worn.id] = true
    assert(catalog.activate('item:' .. sourceId))
    assert(submitted, 'a removal must sample the inventory when its owner submits it')
    submitted()
    submitted = nil
    catalog.finishRestacks(0) -- owner may run before Favorites in the same update
end
local function mergeStack(worn, target)
    equipped[worn.id] = nil
    target.count = target.count + worn.count
    worn.count = 0
end
local worn = item('worn shirt', 'common_shirt', 'Clothing')
local stack = item('backpack shirts', 'common_shirt', 'Clothing', nil, 2)
local decoy = item('damaged shirt', 'common_shirt', 'Clothing')
local sourceId = 'item:' .. worn.id
ctx.favoriteItems[worn.id] = true
inventory = {worn, stack, decoy}
requestRestack(worn, worn.id)
mergeStack(worn, stack)
local saved = assert(catalog.saveRestacks(), 'saving immediately after native merge lost its identity')
catalog.loadRestacks(saved)
byId = snapshot()
assert(byId[sourceId].item == stack and byId[sourceId].count == 3 and not byId[sourceId].equipped)
assert(not byId['item:' .. stack.id] and not byId['item:' .. decoy.id])
assert(catalog.activate(sourceId) and events[#events].data.object == stack, 'old binding must target merged stack')
local newStack = item('split shirts', 'common_shirt', 'Clothing', nil, 2)
inventory[#inventory + 1] = newStack
stack.count = 1
requestRestack(stack, worn.id)
mergeStack(stack, newStack)
catalog.finishRestacks(0)
byId = snapshot()
assert(byId[sourceId].item == newStack and byId[sourceId].count == 3, 'second equip cycle lost source pin or binding')

local ieSource = I.RequiemInventoryWindow
I.RequiemInventoryWindow = nil
assert(not snapshot()[sourceId], 'alias must never act as an independent favorite')
I.RequiemInventoryWindow = ieSource
assert(snapshot()[sourceId].item == newStack)
ctx.favoriteItems[newStack.id] = true
byId = snapshot()
assert(byId['item:' .. newStack.id].item == newStack and not byId[sourceId] and not catalog.saveRestacks(),
    'an explicit pin on a survivor must supersede the alias')
ctx.favoriteItems[newStack.id] = nil
assert(not snapshot()[sourceId], 'unpinning the survivor resurrected its old pin')

-- Unpinned/replaced sources, simultaneous changes, dropped objects and
-- late inventory coincidences cannot transfer a key to a different copy.
local function uncertain(change, before)
    catalog.loadRestacks(nil)
    worn.count, stack.count, decoy.count = 1, 2, 1
    worn.parentContainer = self.object
    inventory = {worn, stack, decoy}
    requestRestack(worn, worn.id)
    if before then before() end
    mergeStack(worn, stack)
    change()
    assert(not snapshot()[sourceId] and not catalog.saveRestacks(), 'ambiguous restack reassigned a favorite')
end
uncertain(function() decoy.count = decoy.count + 1 end)
uncertain(function() stack.count = 2 end)
uncertain(function() worn.count = 1; worn.parentContainer = nil; table.remove(inventory, 1) end)
uncertain(function() inventory[#inventory + 1] = item('new shirts', 'common_shirt', 'Clothing') end)
uncertain(function() end, function() catalog.finishRestacks(0) end)
uncertain(function() end, catalog.clearPendingRestacks)
catalog.loadRestacks(saved)
worn.count, stack.count, decoy.count = 0, 0, 1
inventory = {decoy}
assert(not snapshot()[sourceId] and not catalog.saveRestacks(), 'a missing survivor must be forgotten')

-- Equipping B may remove A without an explicit requestUnequip(A). The native
-- UseItem is queued across updates. Only B actually taking A's slot authorizes
-- carrying a pin over the matching count change, including an magic-only pin.
local newShirt = item('warded shirt', 'warded_shirt', 'Clothing')
ctx.favoriteItems[newShirt.id], ctx.favoriteItems[worn.id] = true, nil
pinned.magicItems[worn.id] = true
local function displace(replacement, unchangedUpdates, alsoEquip)
    catalog.loadRestacks(nil)
    worn.count, stack.count, decoy.count = 1, 2, 1
    worn.parentContainer = self.object
    inventory, slots = {worn, stack, decoy, newShirt}, {shirt = worn}
    equipped[worn.id], equipped[newShirt.id] = true, false
    assert(catalog.activate('item:' .. newShirt.id))
    if alsoEquip then
        inventory[#inventory + 1] = alsoEquip
        equipped[alsoEquip.id] = false
        assert(catalog.activate('item:' .. alsoEquip.id))
    end
    for _ = 1, unchangedUpdates do catalog.finishRestacks(0) end
    mergeStack(worn, stack)
    slots.shirt = replacement
    catalog.finishRestacks(0)
end
displace(newShirt, 2, sword)
byId = snapshot()
assert(byId[sourceId].item == stack and not byId[sourceId].equipped,
    'auto-removed pinned gear must survive when its replacement wins the slot')
pinned.magicItems[worn.id] = nil
assert(not snapshot()[sourceId] and not catalog.saveRestacks(), 'removed source pin survived through its alias')
pinned.magicItems[worn.id] = true
displace(decoy, 1)
assert(not snapshot()[sourceId], 'a different replacement must not authorize this merge')
-- A pending weapon holster may last many UI updates before the submitted
-- replacement takes the hand. Its exact replacement still authorizes the merge.
I.RequiemWeaponSwap={isPending=function(id) return id==newShirt.id end,
    confirmsReplacement=function() return false end}
displace(newShirt, 75)
assert(snapshot()[sourceId].item==stack,'pending holster expired the favorite restack watch')
I.RequiemWeaponSwap=nil
displace(newShirt, 3)
assert(not snapshot()[sourceId], 'an unrelated later slot change matched an expired request')
pinned.magicItems[stack.id] = true
displace(newShirt, 1)
pinned.magicItems[stack.id] = nil
assert(not snapshot()[sourceId], 'merge onto a directly pinned recipient must not create a hidden second row')
print('favorites catalog: PASS (live Requiem window adapters, exact instances and observed restacks, selection-only magic, public item use)')

do
    local pick=item('fav-pick','fav_pick','Lockpick')
    local probe=item('fav-probe','fav_probe','Probe')
    local toolSlots={}
    inventory={pick,probe,sword}
    ctx.favoriteItems={[pick.id]=true,[probe.id]=true,[sword.id]=true}
    I.RequiemEquipmentCompatibility={
        isSelectedTool=function(o)return toolSlots[o.type]==o end,
        requestEquip=function(o)toolSlots[o.type]=o;return true end,
        requestUnequip=function(o,callback)
            assert(callback==nil,'virtual unequip started native restack observation')
            toolSlots[o.type]=nil;return true
        end}
    local before=#events
    assert(catalog.activate('item:'..pick.id) and catalog.equipInventoryItem(probe))
    local rows=snapshot()
    assert(rows['item:'..pick.id].equipped and rows['item:'..probe.id].equipped and #events==before)
    assert(catalog.activate('item:'..pick.id))
    rows=snapshot()
    assert(not rows['item:'..pick.id].equipped and rows['item:'..probe.id].equipped)
    assert(catalog.equipInventoryItem(probe) and not snapshot()['item:'..probe.id].equipped)
end
print('PASS: Favorites and its inventory bridge toggle independent picks/probes without native equipment or restack observers')
