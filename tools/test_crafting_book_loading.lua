-- World-book recognition must stay light. Recipe consumers retain the complete
-- ordinary knowledge API, including real read events and current save/load.
local function copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for key, child in pairs(value) do out[key] = copy(child) end
    return out
end

local function equal(a, b)
    if a == b then return end
    assert(type(a) == type(b), 'public graph value type changed')
    if type(a) ~= 'table' then
        error('public graph value changed: ' .. tostring(a) .. '/' .. tostring(b))
    end
    local countA, countB = 0, 0
    for key, value in pairs(a) do
        countA = countA + 1
        equal(value, b[key])
    end
    for _ in pairs(b) do countB = countB + 1 end
    assert(countA == countB, 'public graph key count changed')
end

local function ordinary(value)
    if type(value) ~= 'table' then return end
    assert(getmetatable(value) == nil, 'public knowledge graph acquired a proxy')
    for key, child in pairs(value) do
        assert(rawget(value, key) == child, 'ordinary raw access changed')
        ordinary(child)
    end
end

-- Independent module caches model attached OpenMW script environments. Only
-- native APIs and unrelated presentation/armor dependencies are replaced.
local function sandbox(self, blocked)
    local loaded, loading = {}, {}
    local fixture = {events={}, messages={}, recipeCalls={}, created={}, inventory={}, handlers={}}
    local slots = setmetatable({}, {__index=function(t, key)
        local count = 0
        for _ in pairs(t) do count = count + 1 end
        t[key] = count + 1
        return count + 1
    end})
    local Actor = {
        EQUIPMENT_SLOT=slots,
        spells=function() return {add=function() end, remove=function() end} end,
        inventory=function()
            return {countOf=function(_, id) return fixture.inventory[id] or 0 end}
        end,
    }
    local Book = {objectIsInstance=function(book)return book and book.kind=='book'end,record=function(book)
        if book.recordError then error('fixture missing native record') end
        return {name=book.name or ''}
    end}
    local types = {Actor=Actor, Book=Book, Armor={}, NPC={}}
    local interfaces = {
        ItemUsage={addHandlerForType=function(kind, callback)
            assert(kind == Book)
            fixture.handlers.useBook = callback
        end},
        CraftingFramework={
            discoverRecipe=function(id, password)
                fixture.recipeCalls[#fixture.recipeCalls + 1] = {'discover', id, password}
            end,
            forgetRecipe=function(id, password)
                fixture.recipeCalls[#fixture.recipeCalls + 1] = {'forget', id, password}
            end,
        },
    }
    local native = {
        ['openmw.types']=types,
        ['openmw.self']=self or {recordId='ordinary_book'},
        ['openmw.interfaces']=interfaces,
        ['openmw.core']={
            l10n=function() return function(key) return key end end,
            sendGlobalEvent=function(name, data)
                fixture.events[#fixture.events + 1] = {name=name, data=data}
            end,
        },
        ['openmw.ui']={showMessage=function(message)
            fixture.messages[#fixture.messages + 1] = message
        end},
        ['openmw.world']={createObject=function(id, count)
            fixture.created[#fixture.created + 1] = {id, count}
            return {moveInto=function()
                fixture.inventory[id] = (fixture.inventory[id] or 0) + count
            end}
        end},
        ['scripts.Requiem.debug_log']={print=function() end, enabled=function() return false end},
        ['scripts.Requiem.perk_tree_ui']={withTree=function(perk)return perk end},
        ['scripts.Requiem.armor_weight']={},
    }
    local env = setmetatable({}, {__index=_G})
    env._G = env
    env.print = function() end
    env.require = function(name)
        if loaded[name] ~= nil then return loaded[name] end
        if blocked and blocked[name] then error('HEAVY_IMPORT_TRAP ' .. name) end
        if native[name] then return native[name] end
        assert(not loading[name], 'recursive initialization: ' .. name)
        loading[name] = true
        local chunk = assert(loadfile(name:gsub('%.', '/') .. '.lua'))
        setfenv(chunk, env)
        local value = chunk(name)
        loaded[name], loading[name] = value, nil
        return value
    end
    fixture.require, fixture.loaded = env.require, loaded
    return fixture
end

local blocked = {
    ['scripts.Requiem.balance_config']=true,
    ['scripts.Requiem.crafting_balance']=true,
    ['scripts.Requiem.crafting_recipe_data']=true,
    ['scripts.Requiem.equipment_set_manifest']=true,
}
for _, id in ipairs({'ordinary_book', 'RQ_book_smithing_basic_01', 'req_book_ebony_smithing'}) do
    local scope = sandbox({recordId=id}, blocked)
    local listener = scope.require('scripts.Requiem.smithing_book_listener')
    assert(not listener.engineHandlers,'Activation/pickup cannot teach crafting knowledge')
    listener.eventHandlers.RequiemSmithingBookOpened(nil)
    local events = {}
    local actor = {sendEvent=function(_, name, data) events[#events + 1] = {name, data} end}
    listener.eventHandlers.RequiemSmithingBookOpened({actor=actor})
    assert(#events == (id == 'ordinary_book' and 0 or 1))
    if events[1] then
        assert(events[1][1] == 'RequiemSmithingBookRead')
        assert(events[1][2].recordId == id and events[1][2].source == 'reading-window')
    end
    for name in pairs(blocked) do assert(not scope.loaded[name]) end
end

local light = sandbox(nil, blocked)
local index = light.require('scripts.Requiem.crafting_book_index')
local records = light.require('scripts.Requiem.crafting_records')
assert(index.identifyBook(nil) == nil and index.identifyBook(false) == nil)
for knowledge, def in pairs(index.definitions) do
    assert(index.identifyBook({recordId=def.book}) == knowledge)
    assert(index.identifyBook({recordId=string.upper(def.book)}) == knowledge)
    assert(index.bookToKnowledge[string.lower(def.book)] == knowledge)
end
local cases = {
    {id='ordinary_book', name='Master Smithing Book'},
    {id='RQ_book_smithing_custom', name='Snow Bear Armor', expected='snow_bear_armor'},
    {id='req_book_custom', name='двемерская металлургия', expected='dwemer_metallurgy'},
    {id='smith_custom', name='Snow Wolf Armor', expected='snow_wolf_armor'},
    {id='craftbook_custom', name='Glass Smithing', expected='glass_smithing'},
    {id='RQ_book_custom', recordError=true},
    {id='RQ_book_custom', name='Unknown'},
}
for _, book in ipairs(cases) do
    assert(index.identifyBook({recordId=book.id, name=book.name, recordError=book.recordError}) == book.expected)
end
for _, key in ipairs({'basic_smithing', 'chitin_crafting', 'bonemold_crafting', 'dwemer_metallurgy',
    'orcish_smithing', 'adamantium_smithing', 'glass_smithing', 'ebony_smithing', 'daedric_smithing'}) do
    assert(index.identifyBook({recordId='req_book_' .. key}) == key)
end
for name in pairs(blocked) do assert(not light.loaded[name]) end

-- Metadata readers still receive complete eager tables with their old raw API.
local full = sandbox()
local bookIndex = full.require('scripts.Requiem.crafting_book_index')
local headers = copy(bookIndex.definitions)
local definitions = bookIndex.definitions
local knowledge = full.require('scripts.Requiem.crafting_knowledge')
assert(getmetatable(knowledge) == nil and rawget(knowledge, 'definitions') == definitions)
assert(knowledge.bookToKnowledge == bookIndex.bookToKnowledge)
assert(knowledge.identifyBook == bookIndex.identifyBook)
assert(full.require('scripts.Requiem.crafting_knowledge') == knowledge)
local rootFields = 0
for _ in next, knowledge do rootFields = rootFields + 1 end
assert(rootFields == 3, 'complete knowledge public API changed')
ordinary(knowledge)
local recipes = full.loaded['scripts.Requiem.crafting_recipe_data']
assert(recipes, 'complete knowledge must eagerly initialize recipes')

-- Cross-check the whole public graph against its canonical book and recipe
-- sources, including unmatched recipes, duplicate entries and original order.
local byResult, sourceOrder, expectedCounts = {}, {}, {}
for order, recipe in ipairs(recipes.smithing) do
    if headers[recipe.knowledge] then
        assert(not byResult[recipe.result], 'canonical recipe result is ambiguous')
        byResult[recipe.result], sourceOrder[recipe.result] = recipe, order
        expectedCounts[recipe.knowledge] = (expectedCounts[recipe.knowledge] or 0) + 1
    end
end
local seen = {}
for key, header in pairs(headers) do
    local def = definitions[key]
    local actualHeader = copy(def)
    actualHeader.recipes, actualHeader.recipeIds = nil, nil
    equal(header, actualHeader)
    assert(#def.recipes == #def.recipeIds and #def.recipes == (expectedCounts[key] or 0))
    local previousOrder = 0
    for position, rule in ipairs(def.recipes) do
        local source = assert(byResult[rule.id], 'recipe missing from canonical source')
        assert(not seen[rule.id], 'duplicate recipe in public graph')
        seen[rule.id] = true
        assert(source.knowledge == key and source.perkKey == rule.perkKey)
        assert(def.recipeIds[position] == rule.id and sourceOrder[rule.id] > previousOrder)
        previousOrder = sourceOrder[rule.id]
    end
end
for id in pairs(byResult) do assert(seen[id], 'canonical recipe missing from public graph') end
local publicSnapshot = copy(definitions)

-- Real recipe-gate consumer keeps knowledge and technical capability independent.
local gate = full.require('scripts.Requiem.smithing_recipe_gate')
local counts, total = gate.counts()
local sum = 0
for key, count in pairs(counts) do
    assert(count == #definitions[key].recipes)
    sum = sum + count
end
assert(sum == total and total > 0)
local learned, perks = {}, {}
for key in pairs(definitions) do learned[key] = true end
for _, recipe in ipairs(recipes.smithing) do perks[recipe.perkKey] = true end
for _, inputs in ipairs({{perks, {}}, {{}, learned}}) do
    full.recipeCalls = {}
    assert(gate.syncAll(inputs[1], inputs[2]) == total)
    assert(#full.recipeCalls == total * 2)
    for _, call in ipairs(full.recipeCalls) do assert(call[1] == 'forget') end
end
full.recipeCalls = {}
assert(gate.syncAll(perks, learned) == total)
assert(#full.recipeCalls == total * 2)
for _, call in ipairs(full.recipeCalls) do
    assert(call[1] == 'discover')
    local id = call[2]:gsub('^!', '')
    assert(call[3] == definitions[byResult[id].knowledge].hiddenPassword)
end
equal(definitions, publicSnapshot)

-- Real GLOBAL callback keeps book use non-consuming and recipe metadata cold.
local globalBlocked = {
    ['scripts.Requiem.crafting_recipe_data']=true,
    ['scripts.Requiem.crafting_balance']=true,
    ['scripts.Requiem.equipment_set_manifest']=true,
}
local global = sandbox(nil, globalBlocked)
local usage = global.require('scripts.Requiem.smithing_book_usage_global')
local readEvents = {}
local player = {
    isValid=function() return true end,
    sendEvent=function(_, name, data) readEvents[#readEvents + 1] = {name, data} end,
}
usage.engineHandlers.onPlayerAdded(player)
assert(#global.created==0,'Ordinary player addition must not issue test books')
usage.eventHandlers.RequiemDeveloperTestGrant({actor={isValid=function()return true end}})
assert(#global.created==0,'Test books must belong to the actual current player')
usage.eventHandlers.RequiemDeveloperTestGrant({actor=player})
local expectedBooks={}
for _,id in pairs(records.books)do expectedBooks[string.lower(id)]=true end
assert(#global.created==16,'temporary starter must supply all sixteen canonical recipe books')
for _,grant in ipairs(global.created)do
    assert(expectedBooks[grant[1]] and grant[2]==1,'starter must grant one physical copy of each canonical book')
    expectedBooks[grant[1]]=nil
end
assert(next(expectedBooks)==nil and #readEvents==0 and #global.recipeCalls==0,
    'Giving books must not auto-read them or unlock any recipe')
assert(global.handlers.useBook({recordId=records.books.basicSmithing}, player) == nil)
assert(#readEvents == 1 and readEvents[1][1] == 'RequiemSmithingBookRead')
assert(readEvents[1][2].source == 'inventory-use')
assert(global.handlers.useBook({recordId='ordinary_book'}, player) == nil and #readEvents == 1)
for name in pairs(globalBlocked) do assert(not global.loaded[name]) end

-- Unchanged full perk owner consumes both callbacks and saves current knowledge.
local ownerScope = sandbox({recordId='player', id='player', sendEvent=function() end})
local owner = ownerScope.require('scripts.Requiem.perk_framework_integration')
assert(not owner.interface.hasSmithingKnowledge('basic_smithing'))
local actor = {sendEvent=function(_, name, data)
    assert(name == 'RequiemSmithingBookRead')
    owner.eventHandlers[name](data)
end}
local localBook = sandbox({recordId=records.books.basicSmithing})
local listener = localBook.require('scripts.Requiem.smithing_book_listener')
local relayScope=sandbox({object=actor})
local relay=relayScope.require('scripts.Requiem.theft_player')
local notifications=0
local bookTarget={kind='book',isValid=function()return true end,sendEvent=function(_,name,data)
    assert(name=='RequiemSmithingBookOpened');notifications=notifications+1
    listener.eventHandlers[name](data)
end}
relay.eventHandlers.UiModeChanged{newMode='Interface',arg=bookTarget}
assert(notifications==0 and not owner.interface.hasSmithingKnowledge('basic_smithing'))
relay.eventHandlers.UiModeChanged{newMode='Book',arg=bookTarget}
relay.eventHandlers.UiModeChanged{newMode='Book',arg=bookTarget}
assert(notifications==2)
assert(owner.interface.hasSmithingKnowledge('basic_smithing') and #ownerScope.messages == 1)
global.handlers.useBook({recordId=records.books.glassSmithing}, actor)
global.handlers.useBook({recordId=records.books.glassSmithing}, actor)
assert(owner.interface.hasSmithingKnowledge('glass_smithing') and #ownerScope.messages == 2)
for _, call in ipairs(ownerScope.recipeCalls) do assert(call[1] == 'forget') end
local map = owner.interface.getSmithingKnowledge()
map.basic_smithing = false
assert(owner.interface.hasSmithingKnowledge('basic_smithing'), 'knowledge getter must return a copy')
local saved = owner.engineHandlers.onSave()
local otherSave = owner.engineHandlers.onSave()
otherSave.requiemPerkState.smithingKnowledge.basic_smithing = false
assert(owner.interface.hasSmithingKnowledge('basic_smithing'), 'save must return a copy')
saved.requiemPerkState.starterUnlocked = true
saved.requiemPerkState.migrationGrantApplied = true
saved.requiemPerkState.funding['requiem.smithing.basic'] = 'requiem'
local restored = sandbox({recordId='player', id='player', sendEvent=function() end})
local loaded = restored.require('scripts.Requiem.perk_framework_integration')
loaded.engineHandlers.onLoad(saved)
assert(loaded.interface.hasSmithingKnowledge('basic_smithing'))
assert(loaded.interface.hasSmithingKnowledge('glass_smithing'))
assert(loaded.interface.isActive('requiem.smithing.basic'))
local discoveries = 0
for _, call in ipairs(restored.recipeCalls) do
    if call[1] == 'discover' then discoveries = discoveries + 1 end
end
assert(discoveries > 0, 'current load did not restore known recipes with owned capability')
loaded.engineHandlers.onUpdate(0.6)
equal(loaded.interface.getSmithingKnowledge(), saved.requiemPerkState.smithingKnowledge)
local afterLoad = loaded.engineHandlers.onSave()
equal(afterLoad.requiemPerkState.smithingKnowledge, saved.requiemPerkState.smithingKnowledge)
loaded.eventHandlers.RequiemSmithingBookRead({knowledge='basic_smithing', source='inventory-use'})
assert(#restored.messages == 0, 'current load must not relearn or announce an already known book')

print('PASS crafting book loading: bounded light imports; complete ordinary knowledge graph; actual world/inventory callbacks, recipe gates and perk-owner current save/load')
