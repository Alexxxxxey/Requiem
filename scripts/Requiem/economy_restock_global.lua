-- Morrowind Requiem v0.94e merchant stock + barter-gold authority.
-- Replaces Morrowind's instant restocking stacks with explicit delayed base stock.
-- Player-sold goods are handled separately as timed buyback stock by economy_barter_probe.lua.
-- v0.94e fixes native Dialogue investment eligibility for OpenMW read-only service maps.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')
local equipmentDatabase = require('scripts.Requiem.equipment_database')
local ingredientDatabase = require('scripts.Requiem.ingredient_database')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local guildFences = require('scripts.Requiem.guild_fence_rules')

local Activation = I.Activation
local Actor = types.Actor
local Item = types.Item
local NPC = types.NPC
local Creature = types.Creature
local Player = types.Player
local Weapon = types.Weapon
local Armor = types.Armor

local cfg = ((balance.economy or {}).restock or {})
local merchantPerkCfg = ((((balance.perks or {}).speechcraft or {}).merchant or {}))
local investmentCfg = merchantPerkCfg.investment or {}
local investmentTopicCfg = investmentCfg.topic or {}
local investmentEligibilityCfg = investmentCfg.eligibility or {}
local TAG = '[Requiem:Restock] '
local STATE_VERSION = 3
local investmentPerkOwned = false
local DAY = 24 * 60 * 60
local HOUR = 60 * 60

local state = nil

local function number(v, fallback)
    local n = tonumber(v)
    if n == nil then return fallback or 0 end
    return n
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function now()
    return number(world.getGameTime(), 0)
end

local function makeDefaultState()
    return { version = STATE_VERSION, merchants = {} }
end

local function ensureState()
    if type(state) ~= 'table' then state = makeDefaultState() end
    if type(state.merchants) ~= 'table' then state.merchants = {} end
    state.version = STATE_VERSION
end

local function merchantKey(actor)
    if not actor then return nil end
    local id = lower(actor.recordId)
    if id == '' then return nil end
    return id
end

local function isMerchantActor(actor)
    if not actor or not actor:isValid() then return false end
    if actor.type ~= NPC and actor.type ~= Creature then return false end
    if Actor.isDead(actor) then return false end

    local ok, record = pcall(function()
        if actor.type == NPC then return NPC.record(actor) end
        return Creature.record(actor)
    end)
    return guildFences.profile(actor)~=nil
        or (ok and record and record.servicesOffered ~= nil and record.servicesOffered.Barter == true)
end

local entryFor

local function listHasToken(value, tokens)
    value = lower(value)
    if value == '' or type(tokens) ~= 'table' then return false, nil end
    for _, token in ipairs(tokens) do
        token = lower(token)
        if token ~= '' and string.find(value, token, 1, true) then return true, token end
    end
    return false, nil
end

local function serviceEnabled(services, name)
    if services == nil then return false end
    local ok, value = pcall(function() return services[tostring(name)] end)
    return ok and value == true
end

local function hasAnyService(services, names)
    if services == nil or type(names) ~= 'table' then return false end
    for _, name in ipairs(names) do
        if serviceEnabled(services, name) then return true end
    end
    return false
end

local function isInvestableMerchant(actor)
    if investmentCfg.enabled ~= true then return false, 'disabled' end
    if not actor or not actor:isValid() or actor.type ~= NPC or Actor.isDead(actor) then
        return false, 'not-living-npc'
    end
    local ok, record = pcall(NPC.record, actor)
    if not ok or not record or not serviceEnabled(record.servicesOffered, 'Barter') then
        return false, 'no-barter'
    end

    local key = merchantKey(actor) or ''
    local forcedExcluded = investmentEligibilityCfg.forcedExcluded or {}
    if forcedExcluded[key] == true then return false, 'forced-excluded' end
    local forcedEligible = investmentEligibilityCfg.forcedEligible or {}
    if forcedEligible[key] == true then return true, 'forced-eligible' end

    local classId = lower(record.class)
    local excluded, excludedToken = listHasToken(classId, investmentEligibilityCfg.excludedClassTokens)
    if excluded then return false, 'class-excluded:' .. tostring(excludedToken) end

    local classEligible, classToken = listHasToken(classId, investmentEligibilityCfg.eligibleClassTokens)
    local strongGoods = hasAnyService(record.servicesOffered, investmentEligibilityCfg.strongGoodsServices)
    if classEligible then
        local requiresStrong, _ = listHasToken(classToken, investmentEligibilityCfg.requireStrongGoodsForClassTokens)
        if requiresStrong and not strongGoods then return false, 'class-requires-goods:' .. tostring(classToken) end
        return true, 'class:' .. tostring(classToken)
    end
    if strongGoods then return true, 'goods-shop' end
    return false, 'not-investable-shop'
end

local function investmentTopicGlobalId()
    local id = tostring(investmentTopicCfg.availabilityGlobal or 'req_invest_available')
    return id ~= '' and id or 'req_invest_available'
end

local function setInvestmentTopicGlobal(player, value, merchant, reason, detail)
    if not player or not player:isValid() then return end
    local globals = world.mwscript.getGlobalVariables(player)
    if not globals then return end
    local id = investmentTopicGlobalId()
    local numeric = value and 1 or 0
    local ok, err = pcall(function() globals[id] = numeric end)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'INVEST_TOPIC|' .. (ok and 'SET' or 'ERROR')
            .. '|merchant=' .. tostring(merchant and merchant.recordId or '-')
            .. '|visible=' .. tostring(numeric)
            .. '|perk=' .. tostring(investmentPerkOwned)
            .. '|reason=' .. tostring(reason or '?')
            .. '|detail=' .. tostring(detail or '-')
            .. (ok and '' or '|error=' .. tostring(err))) end
    end
end

local function updateInvestmentTopicAvailability(player, merchant, reason)
    local eligible, detail = isInvestableMerchant(merchant)
    local visible = eligible and investmentPerkOwned == true
    if visible then
        local entry = entryFor(merchant, false)
        local gold = entry and entry.gold or nil
        visible = not (gold and math.max(0, math.floor(number(gold.investmentBonus, 0))) > 0)
        if not visible then detail = 'already-invested' end
    end
    setInvestmentTopicGlobal(player, visible, merchant, reason, detail)
    return visible, detail
end

local function resolveInventory(inventory)
    if not inventory then return nil end
    pcall(function()
        if not inventory:isResolved() then inventory:resolve() end
    end)
    return inventory
end

local function getMerchantInventories(actor)
    local inventories = {}
    local primary = resolveInventory(Actor.inventory(actor))
    if primary then inventories[#inventories + 1] = primary end

    if actor.cell then
        local ok, containers = pcall(function() return actor.cell:getAll(types.Container) end)
        if ok and containers then
            for _, container in ipairs(containers) do
                local owner = container.owner and container.owner.recordId or nil
                if owner and owner == actor.recordId then
                    local inv = resolveInventory(types.Container.inventory(container))
                    if inv then inventories[#inventories + 1] = inv end
                end
            end
        end
    end
    return inventories, primary
end

local function objectIs(kind, item)
    if not kind or type(kind.objectIsInstance) ~= 'function' then return false end
    local ok, result = pcall(kind.objectIsInstance, item)
    return ok and result == true
end

local function recordFor(kind, item)
    if not kind or type(kind.record) ~= 'function' then return nil end
    local ok, rec = pcall(kind.record, item)
    if ok then return rec end
    return nil
end

local function itemRecordAndClass(item)
    if objectIs(types.Weapon, item) then return recordFor(types.Weapon, item), 'weapon' end
    if objectIs(types.Armor, item) then return recordFor(types.Armor, item), 'armor' end
    if objectIs(types.Clothing, item) then return recordFor(types.Clothing, item), 'clothing' end
    if objectIs(types.Ingredient, item) then return recordFor(types.Ingredient, item), 'ingredient' end
    if objectIs(types.Potion, item) then return recordFor(types.Potion, item), 'potion' end
    if objectIs(types.Book, item) then return recordFor(types.Book, item), 'book' end
    if objectIs(types.Repair, item) then return recordFor(types.Repair, item), 'repair' end
    if objectIs(types.Lockpick, item) then return recordFor(types.Lockpick, item), 'lockpick' end
    if objectIs(types.Probe, item) then return recordFor(types.Probe, item), 'probe' end
    if objectIs(types.Apparatus, item) then return recordFor(types.Apparatus, item), 'apparatus' end
    if objectIs(types.Light, item) then return recordFor(types.Light, item), 'light' end
    if objectIs(types.Miscellaneous, item) then return recordFor(types.Miscellaneous, item), 'misc' end
    return nil, 'other'
end

local RECORD_TYPES = {
    { kind = types.Weapon, cls = 'weapon' },
    { kind = types.Armor, cls = 'armor' },
    { kind = types.Clothing, cls = 'clothing' },
    { kind = types.Ingredient, cls = 'ingredient' },
    { kind = types.Potion, cls = 'potion' },
    { kind = types.Book, cls = 'book' },
    { kind = types.Repair, cls = 'repair' },
    { kind = types.Lockpick, cls = 'lockpick' },
    { kind = types.Probe, cls = 'probe' },
    { kind = types.Apparatus, cls = 'apparatus' },
    { kind = types.Light, cls = 'light' },
    { kind = types.Miscellaneous, cls = 'misc' },
}

local function recordById(recordId)
    local id = tostring(recordId or '')
    if id == '' then return nil, 'other' end
    for _, row in ipairs(RECORD_TYPES) do
        local ok, record = pcall(function()
            local records = row.kind and row.kind.records
            return records and (records[id] or records[lower(id)]) or nil
        end)
        if ok and record then return record, row.cls end
    end
    return nil, 'other'
end

local function configMapValue(map, recordId)
    if type(map) ~= 'table' then return nil end
    return map[recordId] or map[lower(recordId)]
end

local function delayForTier(tier)
    if tier == 'mass' then return math.max(0, number(cfg.massGoodsDays, 3)) end
    if tier == 'rare' then return math.max(0, number(cfg.rareGoodsDays, 14)) end
    return math.max(0, number(cfg.equipmentDays or cfg.defaultDays, 7))
end

local function recordEnchantmentId(record)
    if not record then return '' end
    for _, field in ipairs({ 'enchant', 'enchantment', 'enchantId' }) do
        local ok, value = pcall(function() return record[field] end)
        if ok and value ~= nil then
            if type(value) == 'string' and value ~= '' then return value end
            if type(value) ~= 'string' and tostring(value) ~= '' and tostring(value) ~= 'nil' then
                return tostring(value)
            end
        end
    end
    return ''
end

local function isArtifactRecord(recordId)
    local items = equipmentDatabase and equipmentDatabase.items or nil
    local row = type(items) == 'table' and items[lower(recordId)] or nil
    return type(row) == 'table' and row.artifact == true
end

local function uniqueIdSafetyMatch(recordId)
    if cfg.uniqueIdSafetyNet == false then return false end
    local id = lower(recordId)
    return id:find('_unique', 1, true) ~= nil
        or id:find('[unique]', 1, true) ~= nil
        or id:match('[_ ]unique$') ~= nil
end

local function classifyRecord(recordId, record, cls)
    recordId = tostring(recordId or '')
    if not record then record, cls = recordById(recordId) end
    cls = cls or 'other'
    local value = record and number(record.value, 0) or 0
    if cls == 'weapon' or cls == 'armor' or cls == 'clothing' then
        local okRq, rqValue = pcall(equipmentStats.getRequiemValue, recordId)
        if okRq and rqValue ~= nil then value = math.max(0, number(rqValue, value)) end
    end

    local override = configMapValue(cfg.tierOverrides, recordId)
    if override == 'finite' then
        return 'finite', 0, value, cls, 'explicit-finite'
    elseif override == 'mass' or override == 'equipment' or override == 'rare' then
        return override, delayForTier(override), value, cls, 'explicit-' .. override
    end

    if configMapValue(cfg.neverRestockRecordIds, recordId) == true then
        return 'finite', 0, value, cls, 'explicit-never-restock'
    end
    if isArtifactRecord(recordId) then
        return 'finite', 0, value, cls, 'artifact-database'
    end
    if uniqueIdSafetyMatch(recordId) then
        return 'finite', 0, value, cls, 'unique-id-safety-net'
    end

    local enchanted = recordEnchantmentId(record) ~= ''

    if cls == 'ingredient' then
        local category = ingredientDatabase and ingredientDatabase.category(recordId) or nil
        if category == 'food' then
            return 'mass', delayForTier('mass'), value, cls, 'food'
        end
        if category == 'gemstone' then
            return 'rare', delayForTier('rare'), value, cls, 'gemstone'
        end
        if category == 'smithingResource' or category == 'craftingResource' then
            local threshold = math.max(0, number(cfg.valuableResourceRareValueThreshold, 200))
            if threshold > 0 and value >= threshold then
                return 'rare', delayForTier('rare'), value, cls, 'valuable-resource'
            end
            return 'mass', delayForTier('mass'), value, cls, 'common-resource'
        end
        local threshold = math.max(0, number(cfg.ingredientRareValueThreshold, 250))
        if threshold > 0 and value >= threshold then
            return 'rare', delayForTier('rare'), value, cls, 'rare-ingredient-value'
        end
        return 'mass', delayForTier('mass'), value, cls, 'ordinary-ingredient'
    end

    if cls == 'potion' then
        local rareAt = math.max(0, number(cfg.potionRareValueThreshold, 500))
        local equipmentAt = math.max(0, number(cfg.potionEquipmentValueThreshold, 100))
        if rareAt > 0 and value >= rareAt then
            return 'rare', delayForTier('rare'), value, cls, 'high-value-potion'
        end
        if equipmentAt > 0 and value >= equipmentAt then
            return 'equipment', delayForTier('equipment'), value, cls, 'specialized-potion'
        end
        return 'mass', delayForTier('mass'), value, cls, 'common-potion'
    end

    if cls == 'repair' or cls == 'light' then
        return 'mass', delayForTier('mass'), value, cls, cls
    end

    if cls == 'lockpick' or cls == 'probe' then
        return 'equipment', delayForTier('equipment'), value, cls, cls
    end

    if cls == 'weapon' then
        local weaponType = record and record.type or nil
        local WT = Weapon and Weapon.TYPE or {}
        local ammo = weaponType == WT.Arrow or weaponType == WT.Bolt
            or (WT.MarksmanThrown ~= nil and weaponType == WT.MarksmanThrown)
        if ammo and not enchanted then
            return 'mass', delayForTier('mass'), value, 'ammo', 'ordinary-ammunition'
        end
        if enchanted and cfg.enchantedEquipmentIsRare ~= false then
            return 'rare', delayForTier('rare'), value, cls, ammo and 'enchanted-ammunition' or 'enchanted-weapon'
        end
        local threshold = math.max(0, number(cfg.equipmentRareValueThreshold, 2000))
        if threshold > 0 and value >= threshold then
            return 'rare', delayForTier('rare'), value, cls, 'high-tier-weapon-value'
        end
        return 'equipment', delayForTier('equipment'), value, cls, 'ordinary-weapon'
    end

    if cls == 'armor' or cls == 'clothing' then
        if enchanted and cfg.enchantedEquipmentIsRare ~= false then
            return 'rare', delayForTier('rare'), value, cls, 'enchanted-' .. cls
        end
        local threshold = math.max(0, number(cfg.equipmentRareValueThreshold, 2000))
        if threshold > 0 and value >= threshold then
            return 'rare', delayForTier('rare'), value, cls, 'high-tier-' .. cls .. '-value'
        end
        return 'equipment', delayForTier('equipment'), value, cls, 'ordinary-' .. cls
    end

    if cls == 'apparatus' then
        local threshold = math.max(0, number(cfg.apparatusRareValueThreshold, 500))
        if threshold > 0 and value >= threshold then
            return 'rare', delayForTier('rare'), value, cls, 'high-tier-apparatus'
        end
        return 'equipment', delayForTier('equipment'), value, cls, 'ordinary-apparatus'
    end

    if cls == 'book' then
        if record and record.isScroll == true then
            local rareAt = math.max(0, number(cfg.scrollRareValueThreshold, 500))
            local equipmentAt = math.max(0, number(cfg.scrollEquipmentValueThreshold, 100))
            if rareAt > 0 and value >= rareAt then
                return 'rare', delayForTier('rare'), value, 'scroll', 'high-value-scroll'
            end
            if equipmentAt > 0 and value >= equipmentAt then
                return 'equipment', delayForTier('equipment'), value, 'scroll', 'specialized-scroll'
            end
            return 'mass', delayForTier('mass'), value, 'scroll', 'common-scroll'
        end
        return 'equipment', delayForTier('equipment'), value, cls, 'book'
    end

    if cls == 'misc' then
        local threshold = math.max(0, number(cfg.miscRareValueThreshold, 500))
        if threshold > 0 and value >= threshold then
            return 'rare', delayForTier('rare'), value, cls, 'valuable-misc'
        end
        return 'equipment', delayForTier('equipment'), value, cls, 'ordinary-misc'
    end

    return 'equipment', math.max(0, number(cfg.defaultDays, 7)), value, cls, 'default'
end

local function classifyRestockItem(item)
    local record, cls = itemRecordAndClass(item)
    return classifyRecord(item and item.recordId or '', record, cls)
end

entryFor = function(actor, create)
    ensureState()
    local key = merchantKey(actor)
    if not key then return nil, nil end
    local entry = state.merchants[key]
    if not entry and create then
        entry = { recordId = actor.recordId, captured = false, baseRestock = {} }
        state.merchants[key] = entry
    end
    if entry then
        entry.recordId = actor.recordId
        if type(entry.baseRestock) ~= 'table' then entry.baseRestock = {} end
    end
    return entry, key
end

local function goldManaged(actor)
    return cfg.manageMerchantGold == true and actor and actor:isValid() and actor.type == NPC
end

local function investmentCost()
    return math.max(0, math.floor(number(investmentCfg.cost, 500)))
end

local function investmentBonusConfigured()
    return math.max(0, math.floor(number(investmentCfg.goldBonus, 500)))
end

local function goldResetSeconds()
    return math.max(0, number(cfg.goldResetHours, 24.0)) * HOUR
end

local function baseBarterGold(actor)
    if not goldManaged(actor) then return 0 end
    local ok, record = pcall(NPC.record, actor)
    if not ok or not record then return 0 end
    local fence=guildFences.profile(actor)
    return math.max(0, math.floor(number(fence and fence.gold or record.baseGold, 0)))
end

local function readBarterGold(actor)
    local ok, value = pcall(Actor.getBarterGold, actor)
    if not ok then return nil end
    return math.max(0, math.floor(number(value, 0)))
end

local function writeBarterGold(actor, amount)
    amount = math.max(0, math.floor(number(amount, 0)))
    local ok, err = pcall(Actor.setBarterGold, actor, amount)
    return ok, err
end

local function goldTarget(gold)
    return math.max(0, math.floor(number(gold and gold.baseGold, 0)))
        + math.max(0, math.floor(number(gold and gold.investmentBonus, 0)))
end

local function ensureGoldState(actor, entry)
    if not goldManaged(actor) or type(entry) ~= 'table' then return nil end
    local currentTime = now()
    local base = baseBarterGold(actor)
    local actual = readBarterGold(actor)
    if actual == nil then return nil end

    local created = type(entry.gold) ~= 'table'
    if created then
        entry.gold = {
            baseGold = base,
            investmentBonus = 0,
            currentGold = actual,
            nextResetAt = (not guildFences.profile(actor) and actual ~= base and goldResetSeconds() > 0)
                and (currentTime + goldResetSeconds()) or nil,
        }
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'GOLD_CAPTURE|merchant=' .. tostring(actor.recordId)
                .. '|base=' .. tostring(base) .. '|current=' .. tostring(actual)
                .. '|nextResetHours=' .. tostring(entry.gold.nextResetAt and cfg.goldResetHours or 0)) end
        end
    else
        local gold = entry.gold
        gold.baseGold = base
        gold.investmentBonus = math.max(0, math.floor(number(gold.investmentBonus, 0)))
        gold.currentGold = math.max(0, math.floor(number(gold.currentGold, actual)))
        if gold.nextResetAt ~= nil then gold.nextResetAt = number(gold.nextResetAt, nil) end
    end
    return entry.gold
end

local function applyGoldAuthority(actor, entry, reason)
    local gold = ensureGoldState(actor, entry)
    if not gold then return nil end
    local currentTime = now()
    local target = goldTarget(gold)
    local actual = readBarterGold(actor)
    if actual == nil then return gold end

    if gold.nextResetAt and currentTime >= number(gold.nextResetAt, currentTime + 1) then
        local ok, err = writeBarterGold(actor, target)
        if ok then
            gold.currentGold = target
            gold.nextResetAt = nil
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(TAG .. 'GOLD_RESET|merchant=' .. tostring(actor.recordId)
                    .. '|target=' .. tostring(target) .. '|base=' .. tostring(gold.baseGold)
                    .. '|investment=' .. tostring(gold.investmentBonus)
                    .. '|reason=' .. tostring(reason or '?')) end
            end
        elseif cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'GOLD_ERROR|merchant=' .. tostring(actor.recordId) .. '|op=reset|error=' .. tostring(err)) end
        end
        return gold
    end

    local expected
    if gold.nextResetAt then expected = math.max(0, math.floor(number(gold.currentGold, actual)))
    else expected = target end

    if actual ~= expected then
        local ok, err = writeBarterGold(actor, expected)
        if ok then
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(TAG .. 'GOLD_ENFORCE|merchant=' .. tostring(actor.recordId)
                    .. '|actual=' .. tostring(actual) .. '|expected=' .. tostring(expected)
                    .. '|target=' .. tostring(target) .. '|reason=' .. tostring(reason or '?')) end
            end
        elseif cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'GOLD_ERROR|merchant=' .. tostring(actor.recordId) .. '|op=enforce|error=' .. tostring(err)) end
        end
    end
    gold.currentGold = expected
    return gold
end

local function recordGoldTransaction(actor, entry)
    local gold = ensureGoldState(actor, entry)
    if not gold then return nil end
    local actual = readBarterGold(actor)
    if actual == nil then return gold end
    local target = goldTarget(gold)
    gold.currentGold = actual
    if actual ~= target and goldResetSeconds() > 0 then
        gold.nextResetAt = now() + goldResetSeconds()
    else
        gold.nextResetAt = nil
    end
    if cfg.debugLogging ~= false then
        local hours = gold.nextResetAt and math.max(0, (gold.nextResetAt - now()) / HOUR) or 0
        if requiemDebugEnabled() then print(TAG .. 'GOLD_TRANSACTION|merchant=' .. tostring(actor.recordId)
            .. '|current=' .. tostring(actual) .. '|target=' .. tostring(target)
            .. '|resetInHours=' .. string.format('%.2f', hours)) end
    end
    return gold
end

local function sendGoldStatus(player, merchant, gold, reason, result)
    if not player or not player:isValid() then return end
    local currentTime = now()
    local target = gold and goldTarget(gold) or 0
    player:sendEvent('RequiemMerchantGold_Status', {
        merchantId = tostring(merchant and merchant.recordId or ''),
        managed = gold ~= nil,
        baseGold = gold and math.max(0, math.floor(number(gold.baseGold, 0))) or 0,
        investmentBonus = gold and math.max(0, math.floor(number(gold.investmentBonus, 0))) or 0,
        currentGold = gold and math.max(0, math.floor(number(gold.currentGold, target))) or 0,
        targetGold = target,
        nextResetHours = gold and gold.nextResetAt and math.max(0, (number(gold.nextResetAt, currentTime) - currentTime) / HOUR) or 0,
        investmentCost = investmentCost(),
        configuredInvestmentBonus = investmentBonusConfigured(),
        reason = tostring(reason or ''),
        result = result,
    })
end

local function removeGoldFromPlayer(player, amount)
    amount = math.max(0, math.floor(number(amount, 0)))
    if amount <= 0 then return true end
    local inv = Actor.inventory(player)
    if not inv or math.max(0, math.floor(number(inv:countOf('gold_001'), 0))) < amount then return false end
    local remaining = amount
    local removed = 0
    local stacks = {}
    for _, item in ipairs(inv:findAll('gold_001')) do stacks[#stacks + 1] = item end
    for _, item in ipairs(stacks) do
        if remaining <= 0 then break end
        if item and item:isValid() then
            local take = math.min(remaining, math.max(0, math.floor(number(item.count, 0))))
            if take > 0 then
                local ok = pcall(function() item:remove(take) end)
                if ok then remaining = remaining - take; removed = removed + take end
            end
        end
    end
    if remaining <= 0 then return true end
    if removed > 0 then pcall(function() world.createObject('gold_001', removed):moveInto(inv) end) end
    return false
end

local function onGoldTouch(data)
    if type(data) ~= 'table' then return end
    local merchant = data.merchant
    local player = data.player
    if not merchant or not merchant:isValid() or not isMerchantActor(merchant) then return end
    local entry = entryFor(merchant, true)
    local gold = nil
    if goldManaged(merchant) then gold = applyGoldAuthority(merchant, entry, 'barter-open') end
    sendGoldStatus(player, merchant, gold, 'touch')
end

local function onInvestmentRequest(data)
    if type(data) ~= 'table' then return end
    local merchant = data.merchant
    local player = data.player
    local investable, investableReason = isInvestableMerchant(merchant)
    if not merchant or not merchant:isValid() or not isMerchantActor(merchant) or not goldManaged(merchant)
        or investmentCfg.enabled ~= true or investmentPerkOwned ~= true or not investable then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'INVEST_DENY|merchant=' .. tostring(merchant and merchant.recordId or '-')
                .. '|perk=' .. tostring(investmentPerkOwned) .. '|reason=' .. tostring(investableReason)) end
        end
        sendGoldStatus(player, merchant, nil, 'investment', 'unavailable')
        return
    end

    local entry = entryFor(merchant, true)
    local gold = applyGoldAuthority(merchant, entry, 'investment-precheck')
    if not gold then
        sendGoldStatus(player, merchant, nil, 'investment', 'unavailable')
        return
    end
    if math.max(0, math.floor(number(gold.investmentBonus, 0))) > 0 then
        sendGoldStatus(player, merchant, gold, 'investment', 'already')
        return
    end

    local cost = investmentCost()
    local bonus = investmentBonusConfigured()
    if cost <= 0 or bonus <= 0 then
        sendGoldStatus(player, merchant, gold, 'investment', 'unavailable')
        return
    end
    if not player or not player:isValid() or not removeGoldFromPlayer(player, cost) then
        sendGoldStatus(player, merchant, gold, 'investment', 'no_gold')
        return
    end

    local before = readBarterGold(merchant) or math.max(0, math.floor(number(gold.currentGold, goldTarget(gold))))
    gold.investmentBonus = bonus
    local after = before + bonus
    local ok, err = writeBarterGold(merchant, after)
    if not ok then
        pcall(function() world.createObject('gold_001', cost):moveInto(Actor.inventory(player)) end)
        gold.investmentBonus = 0
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'INVEST_ERROR|merchant=' .. tostring(merchant.recordId) .. '|error=' .. tostring(err)) end
        end
        sendGoldStatus(player, merchant, gold, 'investment', 'failed')
        return
    end

    gold.currentGold = after
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'INVEST|merchant=' .. tostring(merchant.recordId)
            .. '|cost=' .. tostring(cost) .. '|bonus=' .. tostring(bonus)
            .. '|base=' .. tostring(gold.baseGold) .. '|current=' .. tostring(after)
            .. '|target=' .. tostring(goldTarget(gold))) end
    end
    setInvestmentTopicGlobal(player, false, merchant, 'investment-success', 'already-invested')
    sendGoldStatus(player, merchant, gold, 'investment', 'success')
end

local function convertLiveRestocking(actor, entry)
    local inventories = getMerchantInventories(actor)
    local found = {}
    local convert = {}

    for _, inventory in ipairs(inventories) do
        for _, item in ipairs(inventory:getAll()) do
            local count = math.max(0, math.floor(number(item.count, 0)))
            local okRestock, restocking = pcall(Item.isRestocking, item)
            if count > 0 and okRestock and restocking == true then
                local recordId = tostring(item.recordId or '')
                if recordId ~= '' then
                    local info = found[recordId]
                    if not info then
                        local tier, delayDays, value, cls, reason = classifyRestockItem(item)
                        info = {
                            count = 0,
                            tier = tier,
                            delayDays = delayDays,
                            value = value,
                            class = cls,
                            reason = reason,
                        }
                        found[recordId] = info
                    end
                    info.count = info.count + count
                    convert[#convert + 1] = { object = item, inventory = inventory, recordId = recordId, count = count }
                end
            end
        end
    end

    for _, row in ipairs(convert) do
        if row.object and row.object:isValid() then row.object:remove() end
        if row.count > 0 then world.createObject(row.recordId, row.count):moveInto(row.inventory) end
    end

    local addedKinds = 0
    local finiteKinds = 0
    for recordId, info in pairs(found) do
        if info.tier == 'finite' then
            -- Convert native negative/restocking stack to an ordinary finite stack,
            -- but never register it in Requiem Base Stock.
            entry.baseRestock[recordId] = nil
            finiteKinds = finiteKinds + 1
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(TAG .. 'FINITE|merchant=' .. tostring(actor.recordId)
                    .. '|record=' .. tostring(recordId) .. '|count=' .. tostring(info.count)
                    .. '|class=' .. tostring(info.class) .. '|reason=' .. tostring(info.reason)) end
            end
        else
            local current = entry.baseRestock[recordId]
            if not current then
                current = {
                    target = info.count,
                    current = info.count,
                    tier = info.tier,
                    delayDays = info.delayDays,
                    value = info.value,
                    class = info.class,
                    reason = info.reason,
                    nextRestockAt = nil,
                }
                entry.baseRestock[recordId] = current
                addedKinds = addedKinds + 1
            else
                local oldTarget = math.max(0, math.floor(number(current.target, 0)))
                if info.count > oldTarget then
                    local delta = info.count - oldTarget
                    current.target = info.count
                    current.current = math.min(info.count, math.max(0, math.floor(number(current.current, oldTarget))) + delta)
                end
                current.tier = info.tier or current.tier
                current.delayDays = info.delayDays or current.delayDays
                current.value = info.value or current.value
                current.class = info.class or current.class
                current.reason = info.reason or current.reason
            end
        end
    end

    if not entry.captured then entry.captured = true end
    return found, addedKinds, finiteKinds
end

local function formatBaseline(entry)
    local parts = {}
    for recordId, item in pairs(entry.baseRestock or {}) do
        parts[#parts + 1] = string.format('%s:%d/%d:%s:%.1fd', recordId,
            math.floor(number(item.current, item.target)), math.floor(number(item.target, 0)),
            tostring(item.tier or '?'), number(item.delayDays, 0))
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ',') or '-'
end

local function reclassifyEntry(entry, merchantRecordId)
    if type(entry) ~= 'table' or type(entry.baseRestock) ~= 'table' then return 0, 0 end
    local changed = 0
    local madeFinite = 0
    local remove = {}
    for recordId, item in pairs(entry.baseRestock) do
        local record, cls = recordById(recordId)
        -- Do not overwrite a classification captured from a live GameObject if a
        -- particular OpenMW record store is unavailable in this script context.
        if record then
            local tier, delayDays, value, resolvedCls, reason = classifyRecord(recordId, record, cls)
            if tier == 'finite' then
                remove[#remove + 1] = recordId
                madeFinite = madeFinite + 1
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'MIGRATE_FINITE|merchant=' .. tostring(merchantRecordId)
                        .. '|record=' .. tostring(recordId) .. '|reason=' .. tostring(reason)) end
                end
            else
                if item.tier ~= tier or number(item.delayDays, -1) ~= number(delayDays, -1)
                    or item.class ~= resolvedCls or item.reason ~= reason then
                    item.tier = tier
                    item.delayDays = delayDays
                    item.value = value
                    item.class = resolvedCls
                    item.reason = reason
                    changed = changed + 1
                end
            end
        end
    end
    for _, recordId in ipairs(remove) do entry.baseRestock[recordId] = nil end
    return changed, madeFinite
end

local function runDueRestocks(actor, entry)
    if cfg.enabled ~= true then return 0 end
    local currentTime = now()
    local _, primary = getMerchantInventories(actor)
    if not primary then return 0 end
    local totalAdded = 0

    for recordId, item in pairs(entry.baseRestock or {}) do
        local target = math.max(0, math.floor(number(item.target, 0)))
        local current = math.max(0, math.min(target, math.floor(number(item.current, target))))
        item.current = current
        local due = number(item.nextRestockAt, 0)
        if current < target and due > 0 and currentTime >= due then
            local missing = target - current
            if missing > 0 then
                world.createObject(recordId, missing):moveInto(primary)
                item.current = target
                item.nextRestockAt = nil
                totalAdded = totalAdded + missing
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'REFILL|merchant=' .. tostring(actor.recordId)
                        .. '|record=' .. recordId .. '|added=' .. tostring(missing)
                        .. '|target=' .. tostring(target) .. '|tier=' .. tostring(item.tier)
                        .. '|delayDays=' .. tostring(item.delayDays)) end
                end
            end
        end
    end
    return totalAdded
end

local function processMerchant(actor, reason)
    if cfg.enabled ~= true or not isMerchantActor(actor) then return end
    local entry, key = entryFor(actor, true)
    if not entry then return end

    local found, addedKinds, finiteKinds = convertLiveRestocking(actor, entry)
    local reclassified, migratedFinite = reclassifyEntry(entry, actor.recordId)
    local added = runDueRestocks(actor, entry)
    applyGoldAuthority(actor, entry, reason)

    if cfg.debugLogging ~= false and (addedKinds > 0 or finiteKinds > 0 or reclassified > 0
        or migratedFinite > 0 or entry._logged ~= true) then
        entry._logged = true
        local liveKinds = 0
        for _ in pairs(found or {}) do liveKinds = liveKinds + 1 end
        if requiemDebugEnabled() then print(TAG .. 'CAPTURE|merchant=' .. tostring(actor.recordId) .. '|key=' .. tostring(key)
            .. '|reason=' .. tostring(reason or '?') .. '|liveKinds=' .. tostring(liveKinds)
            .. '|trackedAdded=' .. tostring(addedKinds) .. '|finite=' .. tostring(finiteKinds + migratedFinite)
            .. '|reclassified=' .. tostring(reclassified)
            .. '|baseline=' .. formatBaseline(entry)) end
    elseif cfg.debugLogging ~= false and added > 0 then
        if requiemDebugEnabled() then print(TAG .. 'PROCESS|merchant=' .. tostring(actor.recordId) .. '|reason=' .. tostring(reason or '?')
            .. '|refilled=' .. tostring(added)) end
    end
end

local function onMerchantActivated(merchant, activator)
    if not activator or activator.type ~= Player then return end
    local ok, err = pcall(function()
        processMerchant(merchant, 'activation')
        updateInvestmentTopicAvailability(activator, merchant, 'activation')
    end)
    if not ok then
        setInvestmentTopicGlobal(activator, false, merchant, 'activation-error', tostring(err))
        if requiemDebugEnabled() then print(TAG .. 'ERROR|activation|' .. tostring(err)) end
    end
end

local function onTransactionFinalized(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local merchant = data.merchant
    if not merchant or not merchant:isValid() or not isMerchantActor(merchant) then return end

    local ok, err = pcall(function()
        local entry = entryFor(merchant, true)
        -- Capture OpenMW's post-barter gold before processMerchant enforces our
        -- expected value; this becomes the authoritative currentGold until reset.
        recordGoldTransaction(merchant, entry)
        processMerchant(merchant, 'transaction')
        local boughtBase = type(data.boughtBase) == 'table' and data.boughtBase or {}
        local currentTime = now()

        for recordId, rawCount in pairs(boughtBase) do
            local count = math.max(0, math.floor(number(rawCount, 0)))
            local item = entry.baseRestock and entry.baseRestock[recordId] or nil
            if item and count > 0 then
                local target = math.max(0, math.floor(number(item.target, 0)))
                local before = math.max(0, math.min(target, math.floor(number(item.current, target))))
                local after = math.max(0, before - count)
                item.current = after
                if after < target and not item.nextRestockAt then
                    item.nextRestockAt = currentTime + math.max(0, number(item.delayDays, cfg.defaultDays or 7)) * DAY
                end
                if cfg.debugLogging ~= false then
                    local remainingDays = item.nextRestockAt and math.max(0, (item.nextRestockAt - currentTime) / DAY) or 0
                    if requiemDebugEnabled() then print(TAG .. 'DEPLETED|merchant=' .. tostring(merchant.recordId)
                        .. '|record=' .. tostring(recordId) .. '|boughtBase=' .. tostring(count)
                        .. '|baseCurrent=' .. tostring(after) .. '/' .. tostring(target)
                        .. '|tier=' .. tostring(item.tier) .. '|restockInDays=' .. string.format('%.2f', remainingDays)) end
                end
            end
        end
    end)
    if not ok then if requiemDebugEnabled() then print(TAG .. 'ERROR|transaction|' .. tostring(err)) end end
end

local function removeItemCount(inventories, recordId, countToRemove)
    countToRemove = math.max(0, math.floor(number(countToRemove, 0)))
    local removed = 0
    for _, inventory in ipairs(inventories) do
        if countToRemove <= 0 then break end
        local stacks = {}
        for _, stack in ipairs(inventory:findAll(recordId)) do stacks[#stacks + 1] = stack end
        for _, stack in ipairs(stacks) do
            if countToRemove <= 0 then break end
            if stack:isValid() then
                local take = math.min(math.max(0, math.floor(number(stack.count, 0))), countToRemove)
                if take > 0 then
                    stack:remove(take)
                    removed = removed + take
                    countToRemove = countToRemove - take
                end
            end
        end
    end
    return removed
end

local function onRemoveExpiredBuyback(data)
    if type(data) ~= 'table' then return end
    local merchant = data.merchant
    if not merchant or not merchant:isValid() or not isMerchantActor(merchant) then return end
    local items = type(data.items) == 'table' and data.items or {}
    local ok, err = pcall(function()
        local inventories = getMerchantInventories(merchant)
        for recordId, rawCount in pairs(items) do
            local count = math.max(0, math.floor(number(rawCount, 0)))
            if count > 0 then
                local removed = removeItemCount(inventories, recordId, count)
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'BUYBACK_EXPIRED|merchant=' .. tostring(merchant.recordId)
                        .. '|record=' .. tostring(recordId) .. '|requested=' .. tostring(count)
                        .. '|removed=' .. tostring(removed)) end
                end
            end
        end
    end)
    if not ok then if requiemDebugEnabled() then print(TAG .. 'ERROR|buyback-expire|' .. tostring(err)) end end
end

local function statusFor(recordId)
    ensureState()
    local entry = state.merchants[lower(recordId)]
    if not entry then return nil end
    return entry
end

local function classificationFor(recordId)
    local record, cls = recordById(recordId)
    local tier, delayDays, value, resolvedCls, reason = classifyRecord(recordId, record, cls)
    return {
        recordId = tostring(recordId or ''),
        found = record ~= nil,
        tier = tier,
        delayDays = delayDays,
        value = value,
        class = resolvedCls,
        reason = reason,
    }
end

local function onInvestmentPerkState(data)
    local owned = type(data) == 'table' and data.owned == true
    investmentPerkOwned = owned
    if not owned then
        local player = type(data) == 'table' and data.player or world.players[1]
        if player then setInvestmentTopicGlobal(player, false, nil, 'perk-state', 'merchant-perk-off') end
    end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'INVEST_PERK_STATE|owned=' .. tostring(owned)) end
    end
end

local function onInit()
    investmentPerkOwned = false
    ensureState()
    if requiemDebugEnabled() then print(TAG .. 'READY|v0.94e|classifier=TYPE_FIRST|value=SECONDARY|artifacts=FINITE|nativeRestock=STATIC_CONVERSION|mass=3d|equipment=7d|rare=14d|buyback=3d|gold=REQUIEM_24H|investment=500->+500|investmentUi=NATIVE_TOPIC|creatureGold=NATIVE') end
end

local function onLoad(data)
    investmentPerkOwned = false
    if type(data) == 'table' and type(data.merchants) == 'table' then state = data else state = makeDefaultState() end
    ensureState()
    if requiemDebugEnabled() then print(TAG .. 'LOAD|trackedMerchants=' .. tostring((function()
        local n = 0; for _ in pairs(state.merchants) do n = n + 1 end; return n
    end)())) end
end

local function onSave()
    ensureState()
    -- Runtime-only diagnostic marker; do not persist it as meaningful state.
    for _, entry in pairs(state.merchants) do entry._logged = nil end
    return state
end

if Activation and type(Activation.addHandlerForType) == 'function' then
    Activation.addHandlerForType(NPC, onMerchantActivated)
    Activation.addHandlerForType(Creature, onMerchantActivated)
end

return {
    interfaceName = 'RequiemRestock',
    interface = {
        version = 4,
        getMerchantState = statusFor,
        classifyRecord = classificationFor,
        isInvestableMerchant = isInvestableMerchant,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
    },
    eventHandlers = {
        RequiemRestock_TransactionFinalized = onTransactionFinalized,
        RequiemRestock_RemoveExpiredBuyback = onRemoveExpiredBuyback,
        RequiemMerchantGold_Touch = onGoldTouch,
        RequiemMerchantInvest_Request = onInvestmentRequest,
        RequiemMerchantInvestmentPerkState = onInvestmentPerkState,
    },
}
