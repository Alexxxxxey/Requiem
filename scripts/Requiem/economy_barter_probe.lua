---@omw-context player
-- Morrowind Requiem v0.96z75c MERCHANT PURCHASE OWNERSHIP + REQUIEM BARTER
--
-- Built on the proven v0.92m/v0.92k Inventory Extender barter binding.
--
-- Layer 1 (v0.92m): merchant's starting offer
--   * Mercantile retired.
--   * Haggling gates Speechcraft price scaling.
--   * Personality and Luck are not read here.
--   * current Disposition is a relationship modifier.
--   * no equipment condition multiplier.
--   * BUY = Value * factor; SELL = Value / factor.
--
-- Layer 2 (v0.93a): VFS haggle bridge + final counteroffer + Speechcraft trade XP + timed commerce inventory ledger
--   * currentMerchantOffer is the deterministic merchant baseline.
--   * +/- may change currentBalance without being overwritten each frame.
--   * Offer is intercepted BEFORE IE's vanilla haggle roll.
--   * deterministic outcomes: accept / counter / reject / rude / insult.
--   * rude/insult can permanently reduce base disposition.
--   * insult locks manual haggling for this merchant for game-time hours.
--   * merchant irritation/lock state is save-specific and survives reopening UI.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local ui = require('openmw.ui')
local async = require('openmw.async')
local balance = require('scripts.Requiem.balance_config')
local haggleMath = require('scripts.Requiem.economy_haggling')
local pureBonuses = require('scripts.Requiem.pure_bonuses')
local socialActors = require('scripts.Requiem.social_actor_rules')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local spellBuyingRules = require('scripts.Requiem.spell_buying_rules')
local daedraEquipment = require('scripts.Requiem.daedra_equipment_rules')
local guildFences = require('scripts.Requiem.guild_fence_rules')

local Actor = types.Actor
local NPC = types.NPC
local Creature = types.Creature
local Weapon = types.Weapon
local Armor = types.Armor
local Clothing = types.Clothing
local cfg = balance.economy or {}
local tradeCfg = cfg.trade or {}
local restockCfg = cfg.restock or {}
local merchantPerkCfg = ((((balance.perks or {}).speechcraft or {}).merchant or {}))
local investmentCfg = merchantPerkCfg.investment or {}
local SECONDS_PER_DAY = 24 * 60 * 60

local PREFIX = '[Requiem:EconomyTrade] '
local HAGGLE_PREFIX = '[Requiem:EconomyHaggle] '
local BACKEND_PREFIX = '[Requiem:EconomyBackend] '

local function ieL10n(...) return core.l10n('InventoryExtender')(...) end
local rqL10n = core.l10n('Requiem')
local STR_OFFER = core.getGMST('sBarterDialog8')

local hookedControls = setmetatable({}, { __mode = 'k' })
local hookedOfferLayouts = setmetatable({}, { __mode = 'k' }) -- legacy v0.92o UI hook; no longer invoked
local lastBackendSignature = nil
local lastUiSignature = nil
local lastPricingSignature = nil
local printedReady = false
local merchantMemory = {}
local pendingTradeXp = nil
local pendingFencedStolen = nil
local pendingMerchantInventory = nil
local investmentRequestKey = nil
local goldTouchSessionKey = nil
local merchantGoldStatus = {}
local investmentPerkBridgeState = nil
local investmentTopicKnown = false
local ownedContext, ownedReceipt, ownedAwaitingFunds

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function hasEntries(t)
    return type(t) == 'table' and next(t) ~= nil
end

local function tr(key, args, fallback)
    local ok, value = pcall(rqL10n, key, args)
    if ok and value and tostring(value) ~= '' then return tostring(value) end
    return fallback or key
end

local function message(key, args, fallback)
    pcall(ui.showMessage, tr(key, args, fallback))
end

local function playerSpeechcraft()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, 'speechcraft')
        if ok and value ~= nil then return clamp(number(value, 0.0), 0.0, 100.0) end
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.speechcraft
    if type(getter) == 'function' then
        local ok, stat = pcall(getter, self)
        if ok and stat then
            return clamp(number(stat.modified, number(stat.base, 0.0)), 0.0, 100.0)
        end
    end
    return 0.0
end

local function speechcraftPerks()
    local out = { haggling = false, silverTongue = false, merchant = false, fencing = false }
    local perks = I.RequiemPerks
    if not perks then return out end
    if type(perks.getSpeechcraftStatus) == 'function' then
        local ok, value = pcall(perks.getSpeechcraftStatus)
        if ok and type(value) == 'table' then
            out.haggling = value.haggling == true
            out.silverTongue = value.silverTongue == true
            out.merchant = value.merchant == true
            out.fencing = value.fencing == true
            return out
        end
    end
    if type(perks.hasPerk) == 'function' then
        local ids = {
            haggling = 'requiem.speechcraft.haggling',
            silverTongue = 'requiem.speechcraft.silver_tongue',
            merchant = 'requiem.speechcraft.merchant',
            fencing = 'requiem.speechcraft.fencing',
        }
        for key, id in pairs(ids) do
            local ok, value = pcall(perks.hasPerk, id)
            if ok then out[key] = value == true end
        end
    end
    return out
end

local function hasHaggling()
    return speechcraftPerks().haggling == true
end

local function oppositeSexMerchant(merchant)
    return socialActors.oppositeSex(NPC, self, merchant)
end

local function dispositionTo(merchant)
    if not merchant or not NPC.objectIsInstance(merchant) then
        return number(tradeCfg.dispositionNeutral, 50.0)
    end
    local ok, value = pcall(NPC.getDisposition, merchant, self)
    if not ok then return number(tradeCfg.dispositionNeutral, 50.0) end
    return clamp(number(value, 50.0), 0.0, 100.0)
end


local function fortifyBarterPercent()
    local maxPct = math.max(0.0, number(tradeCfg.fortifyBarterMaxPercent, 50.0))
    return clamp(number(pureBonuses.effectMagnitude(self, 'barter'), 0.0), 0.0, maxPct)
end

local function tradeFactor(merchant)
    local minFactor = math.max(0.01, number(tradeCfg.minFactor, 1.50))
    local maxFactor = math.max(minFactor, number(tradeCfg.maxFactor, 2.50))
    local speech = playerSpeechcraft()
    local perks = speechcraftPerks()
    local haggling = perks.haggling == true
    local barterMagic = fortifyBarterPercent()

    local factor = maxFactor
    if haggling then
        local skillMin = number(tradeCfg.speechcraftMin, 0.0)
        local skillMax = math.max(skillMin + 1.0, number(tradeCfg.speechcraftMax, 100.0))
        local t = clamp((speech - skillMin) / (skillMax - skillMin), 0.0, 1.0)
        factor = maxFactor - (maxFactor - minFactor) * t
    end

    local disposition = dispositionTo(merchant)
    local neutral = clamp(number(tradeCfg.dispositionNeutral, 50.0), 1.0, 99.0)
    local dispNorm = haggleMath.dispositionNorm(disposition, neutral)
    local maxAdj = clamp(number(tradeCfg.dispositionMaxAdjustment, 0.10), 0.0, 0.90)
    factor = factor * (1.0 - dispNorm * maxAdj)

    -- Creature merchants remain 1:1 and ignore humanoid social perks.
    if merchant and Creature.objectIsInstance(merchant) then
        factor = 1.0
        perks = { haggling = false, silverTongue = false, merchant = false, fencing = false }
        haggling = false
        barterMagic = 0.0
    end

    return math.max(0.01, factor), speech, haggling, disposition, perks,
        oppositeSexMerchant(merchant), barterMagic
end

local function baseValue(item, count)
    count = math.max(0, math.floor(number(count, 0)))
    if not item or count <= 0 then return 0 end
    local ok, record = pcall(function() return item.type.record(item) end)
    if not ok or not record then return 0 end
    -- Deliberately no condition/health/uses multiplier in Requiem trade.
    local unitValue = math.max(0, number(record.value, 0.0))
    if (Weapon and Weapon.objectIsInstance(item)) or (Armor and Armor.objectIsInstance(item))
        or (Clothing and Clothing.objectIsInstance(item)) then
        unitValue = math.max(0, number(equipmentStats.getRequiemValue(item), unitValue))
    end
    return unitValue * count
end

local function priceFor(base, factor, buying, perks, oppositeSex, barterMagic)
    if base <= 0 then return 0 end
    perks = type(perks) == 'table' and perks or {}
    local minimum = math.max(0, math.floor(number(tradeCfg.minimumTransactionPrice, 1)))
    local raw = buying and (base * factor) or (base / factor)

    barterMagic = clamp(number(barterMagic, 0.0), 0.0, math.max(0.0, number(tradeCfg.fortifyBarterMaxPercent, 50.0)))
    if barterMagic > 0.0 then
        local fraction = barterMagic / 100.0
        if buying then
            raw = raw * math.max(0.0, 1.0 - fraction)
        else
            raw = raw * (1.0 + fraction)
        end
    end

    local speechCfg = ((balance.perks or {}).speechcraft or {})
    if oppositeSex and perks.silverTongue == true then
        local silverCfg = speechCfg.silverTongue or {}
        if buying then
            raw = raw * math.max(0.01, number(silverCfg.oppositeSexBuyMultiplier, 0.90))
        else
            raw = raw * math.max(0.01, number(silverCfg.oppositeSexSellMultiplier, 1.10))
        end
    end
    if not buying and perks.merchant == true then
        raw = raw * math.max(0.01, number((speechCfg.merchant or {}).sellMultiplier, 1.15))
    end

    -- Skyrim/Requiem-style anti-arbitrage caps: even extreme stacked barter
    -- magic cannot make a merchant sell below 105% of base or buy above 100%.
    if buying then
        raw = math.max(raw, base * math.max(0.0, number(tradeCfg.fortifyBarterBuyFloorMultiplier, 1.05)))
    else
        raw = math.min(raw, base * math.max(0.0, number(tradeCfg.fortifyBarterSellCeilingMultiplier, 1.00)))
    end

    return math.max(minimum, math.floor(raw + 1e-7))
end

local function quoteSpellPurchase(merchant, spellId)
    local meta=spellBuyingRules.publicSpell(spellId)
    local record=meta and core.magic.spells.records[spellId]
    if not meta or not record then return nil end
    local base=spellBuyingRules.basePrice(meta)
    local factor,_,_,_,perks,oppositeSex,barterMagic=tradeFactor(merchant)
    return priceFor(base,factor,true,perks,oppositeSex,barterMagic)
end

local function entrySignature(prefix, data)
    local item = data and data.item
    local id = item and tostring(item.recordId or '') or ''
    return prefix .. ':' .. id .. ':' .. tostring(math.max(0, math.floor(number(data and data.count, 0))))
end

local function basketSignature(state)
    local parts = {}
    for _, data in pairs(type(state.buying) == 'table' and state.buying or {}) do
        parts[#parts + 1] = entrySignature('B', data)
    end
    for _, data in pairs(type(state.selling) == 'table' and state.selling or {}) do
        parts[#parts + 1] = entrySignature('S', data)
    end
    table.sort(parts)
    return table.concat(parts, ',')
end

local function computeOffer(state, merchant)
    if type(state) ~= 'table' then return nil end
    local factor, speech, haggling, disposition, perks, oppositeSex, barterMagic = tradeFactor(merchant)
    local offer, buyBase, sellBase, buyCost, sellGain = 0, 0, 0, 0, 0

    for _, data in pairs(type(state.buying) == 'table' and state.buying or {}) do
        local base = baseValue(data.item, data.count)
        local price = priceFor(base, factor, true, perks, oppositeSex, barterMagic)
        buyBase = buyBase + base
        buyCost = buyCost + price
        offer = offer - price
    end

    for _, data in pairs(type(state.selling) == 'table' and state.selling or {}) do
        local base = baseValue(data.item, data.count)
        local price = priceFor(base, factor, false, perks, oppositeSex, barterMagic)
        sellBase = sellBase + base
        sellGain = sellGain + price
        offer = offer + price
    end

    if not hasEntries(state.buying) and not hasEntries(state.selling) then offer = 0 end

    local basket = basketSignature(state)
    local pricingKey = table.concat({
        basket, string.format('%.6f', factor), string.format('%.1f', speech), tostring(haggling),
        string.format('%.0f', disposition), tostring(buyCost), tostring(sellGain), tostring(offer),
        tostring(perks.silverTongue), tostring(perks.merchant), tostring(perks.fencing), tostring(oppositeSex),
        string.format('%.2f', barterMagic),
    }, '|')

    local logSignature = pricingKey
    if cfg.debugLogging ~= false and logSignature ~= lastPricingSignature then
        lastPricingSignature = logSignature
        if requiemDebugEnabled() then print(PREFIX .. string.format(
            'PRICE|factor=%.4f|speechcraft=%.1f|haggling=%s|silverTongue=%s|merchantPerk=%s|fencing=%s|oppositeSex=%s|barterMagic=%.1f%%|disposition=%.0f|buyBase=%d|buyCost=%d|sellBase=%d|sellGain=%d|offer=%d|personality=IGNORED|luck=IGNORED|mercantile=RETIRED',
            factor, speech, tostring(haggling), tostring(perks.silverTongue), tostring(perks.merchant),
            tostring(perks.fencing), tostring(oppositeSex), barterMagic, disposition,
            math.floor(buyBase), buyCost, math.floor(sellBase), sellGain, offer
        )) end
    end

    return offer, {
        factor = factor,
        speechcraft = speech,
        haggling = haggling,
        perks = perks,
        oppositeSex = oppositeSex,
        barterMagic = barterMagic,
        disposition = disposition,
        buyBase = buyBase,
        sellBase = sellBase,
        buyCost = buyCost,
        sellGain = sellGain,
        basket = basket,
        pricingKey = pricingKey,
    }
end

local function copyTradeXpDetails(details)
    if type(details) ~= 'table' then return nil end
    return {
        buyBase = number(details.buyBase, 0.0),
        sellBase = number(details.sellBase, 0.0),
        basket = tostring(details.basket or ''),
    }
end

local function queueTradeXp(details, result, kind)
    if type(details) ~= 'table' or tostring(details.basket or '') == '' then return end
    local xpCfg = tradeCfg.xp or {}
    local grossBase = math.max(0.0, number(details.buyBase, 0.0) + number(details.sellBase, 0.0))
    local valuePerXp = math.max(1.0, number(xpCfg.valuePerXp, 500.0))
    local baseXp = math.min(math.max(0.0, number(xpCfg.maxBaseXp, 1.0)), grossBase / valuePerXp)
    local bonus = 0.0

    if kind == 'counter_accept' then
        bonus = math.max(0.0, number(xpCfg.counterAcceptedBonus, 0.50))
    elseif result and number(result.advantage, 0.0) > 0.0 then
        local minBonus = math.max(0.0, number(xpCfg.manualBonusMin, 0.25))
        local maxBonus = math.max(minBonus, number(xpCfg.manualBonusMax, 0.50))
        local limit = math.max(1e-6, number(result.limit, 0.0))
        local closeness = clamp(number(result.overreach, 0.0) / limit, 0.0, 1.0)
        bonus = minBonus + (maxBonus - minBonus) * closeness
    end

    local rawXp = baseXp + bonus
    if rawXp <= 0.0 then return end
    pendingTradeXp = {
        rawXp = rawXp,
        baseXp = baseXp,
        bonusXp = bonus,
        grossBase = grossBase,
        basket = tostring(details.basket or ''),
        kind = tostring(kind or 'standard'),
    }
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. string.format(
            'XP_PENDING|kind=%s|grossBase=%.0f|baseRaw=%.3f|bonusRaw=%.3f|rawTotal=%.3f|basket=%s',
            pendingTradeXp.kind, grossBase, baseXp, bonus, rawXp, pendingTradeXp.basket
        )) end
    end
end

local function finalizeTradeXp()
    local pending = pendingTradeXp
    pendingTradeXp = nil
    if type(pending) ~= 'table' then return end
    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.addSkillUseXp) ~= 'function' then
        if requiemDebugEnabled() then print(PREFIX .. 'XP_FINALIZE_FAIL|reason=RequiemLeveling.addSkillUseXp unavailable') end
        return
    end
    local ok, success, awarded, category, multiplier = pcall(
        leveling.addSkillUseXp, 'speechcraft', pending.rawXp, 'trade-' .. tostring(pending.kind)
    )
    if requiemDebugEnabled() then print(PREFIX .. string.format(
        'XP_FINALIZED|ok=%s|success=%s|kind=%s|grossBase=%.0f|raw=%.3f|awarded=%s|category=%s|learning=%s',
        tostring(ok), tostring(success), tostring(pending.kind), number(pending.grossBase, 0.0),
        number(pending.rawXp, 0.0), tostring(awarded), tostring(category), tostring(multiplier)
    )) end
end

local function getContext()
    if ownedContext then return ownedContext end
    local ie = I.InventoryExtender
    if not ie or type(ie.getContext) ~= 'function' then return nil end
    local ok, ctx = pcall(ie.getContext)
    if ok and type(ctx) == 'table' then return ctx end
    return nil
end

local function stolenLedgerTotal(ctx, recordId)
    if not ctx or not ctx.stolenItems or not recordId then return 0 end
    local victims = ctx.stolenItems[recordId]
    if type(victims) ~= 'table' then return 0 end
    local total = 0
    for _, count in pairs(victims) do
        total = total + math.max(0, math.floor(number(count, 0)))
    end
    return total
end

local function queueFencedStolenCleanup(state, merchant)
    pendingFencedStolen = nil
    -- The owned GLOBAL transaction consumes the live stolen count on commit.
    if ownedContext then return end
    if not merchant or not NPC.objectIsInstance(merchant) then return end
    local perks = speechcraftPerks()
    if perks.fencing ~= true and not guildFences.authorized(self,merchant) then return end
    local ctx = getContext()
    if not ctx or type(ctx.stolenItems) ~= 'table' or type(state) ~= 'table' then return end

    local soldByRecord = {}
    for _, entry in pairs(type(state.selling) == 'table' and state.selling or {}) do
        local item = entry and entry.item
        local recordId = item and tostring(item.recordId or '') or ''
        if recordId ~= '' then
            soldByRecord[recordId] = (soldByRecord[recordId] or 0)
                + math.max(0, math.floor(number(entry.count, 0)))
        end
    end

    local inventory = Actor.inventory(self)
    if not inventory then return end
    local cleanup = {}
    for recordId, soldCount in pairs(soldByRecord) do
        local stolenTotal = stolenLedgerTotal(ctx, recordId)
        if stolenTotal > 0 and soldCount > 0 then
            local totalBefore = math.max(0, math.floor(number(inventory:countOf(recordId), 0)))
            local legalBefore = math.max(0, totalBefore - stolenTotal)
            -- IE's stolen bookkeeping is record-based, not object-stack-based.
            -- Prefer conceptual legal copies first; only the sold amount beyond
            -- legal inventory is removed from the stolen ledger.
            local fencedCount = math.max(0, math.min(stolenTotal, soldCount - legalBefore))
            if fencedCount > 0 then cleanup[recordId] = fencedCount end
        end
    end

    if next(cleanup) then
        pendingFencedStolen = cleanup
        if cfg.debugLogging ~= false then
            local parts = {}
            for recordId, count in pairs(cleanup) do parts[#parts + 1] = recordId .. ':' .. tostring(count) end
            table.sort(parts)
            if requiemDebugEnabled() then print(PREFIX .. 'FENCING_PENDING|' .. table.concat(parts, ',')) end
        end
    end
end

local function finalizeFencedStolenCleanup()
    local cleanup = pendingFencedStolen
    pendingFencedStolen = nil
    if type(cleanup) ~= 'table' then return end
    local ctx = getContext()
    if not ctx or type(ctx.stolenItems) ~= 'table' then
        if requiemDebugEnabled() then print(PREFIX .. 'FENCING_CLEANUP_FAIL|reason=stolen-ledger-unavailable') end
        return
    end

    for recordId, amount in pairs(cleanup) do
        local victims = ctx.stolenItems[recordId]
        local remainingToClear = math.max(0, math.floor(number(amount, 0)))
        if type(victims) == 'table' and remainingToClear > 0 then
            local ids = {}
            for victimId in pairs(victims) do ids[#ids + 1] = victimId end
            table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
            for _, victimId in ipairs(ids) do
                if remainingToClear <= 0 then break end
                local count = math.max(0, math.floor(number(victims[victimId], 0)))
                local clear = math.min(count, remainingToClear)
                count = count - clear
                remainingToClear = remainingToClear - clear
                if count > 0 then victims[victimId] = count else victims[victimId] = nil end
            end
            if not next(victims) then ctx.stolenItems[recordId] = nil end
        end
        if requiemDebugEnabled() then print(PREFIX .. 'FENCING_CLEANUP|record=' .. tostring(recordId)
            .. '|soldStolen=' .. tostring(amount)
            .. '|ledgerRemaining=' .. tostring(stolenLedgerTotal(ctx, recordId))) end
    end
    if I.InventoryExtender and type(I.InventoryExtender.refresh) == 'function' then
        pcall(I.InventoryExtender.refresh)
    end
end

local function isBarterActive(ctx)
    if type(ctx) ~= 'table' then return false end
    if type(ctx.modeArgs) == 'table' and ctx.modeArgs.Barter ~= nil then return true end
    if type(ctx.windowArgs) == 'table' and ctx.windowArgs.Trade ~= nil then return true end
    return false
end

local function merchantFromContext(ctx)
    if type(ctx) ~= 'table' then return nil end
    if type(ctx.windowArgs) == 'table' and ctx.windowArgs.Trade then return ctx.windowArgs.Trade end
    if type(ctx.modeArgs) == 'table' and type(ctx.modeArgs.Barter) == 'table' then
        return ctx.modeArgs.Barter.target
    end
    return nil
end

-- Forward declarations: syncBaseOffer is defined before the merchant-memory helpers.
-- Without these locals Lua resolves the early calls as globals and the IE barter UI crashes.
local getMerchantMemory
local purgeExpiredAcquiredGoods

local function syncBaseOffer(state, merchant)
    if type(state) ~= 'table' then return nil end
    if merchant and NPC.objectIsInstance(merchant) and type(getMerchantMemory) == 'function' then
        local okMemory, memory = pcall(getMerchantMemory, merchant, false)
        if okMemory and memory and type(purgeExpiredAcquiredGoods) == 'function' then
            local okPurge, errPurge = pcall(purgeExpiredAcquiredGoods, merchant, memory)
            if not okPurge and cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(PREFIX .. 'BUYBACK_PURGE_FAIL_SAFE|merchant=' .. tostring(merchant.recordId)
                    .. '|error=' .. tostring(errPurge)) end
            end
        elseif not okMemory and cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(PREFIX .. 'MERCHANT_MEMORY_FAIL_SAFE|merchant=' .. tostring(merchant.recordId)
                .. '|error=' .. tostring(memory)) end
        end
    end
    local forced, details = computeOffer(state, merchant)
    if forced == nil then return nil end

    local previousKey = state._requiemPricingKey
    local resetBalance = previousKey == nil or previousKey ~= details.pricingKey
        or not hasEntries(state.buying) and not hasEntries(state.selling)

    local finalCounter = state._requiemFinalCounter
    if type(finalCounter) == 'table' and tostring(finalCounter.basket or '') ~= tostring(details.basket or '') then
        state._requiemFinalCounter = nil
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'FINAL_COUNTER_CLEARED|reason=basket_changed') end end
    end
    if tostring(details.basket or '') == '' then
        state._requiemFinalCounter = nil
    end
    if pendingTradeXp and tostring(pendingTradeXp.basket or '') ~= tostring(details.basket or '')
        and tostring(details.basket or '') ~= '' then
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(PREFIX .. 'XP_PENDING_CLEARED|reason=basket_changed_before_finalize') end end
        pendingTradeXp = nil
    end
    if pendingMerchantInventory and tostring(pendingMerchantInventory.basket or '') ~= tostring(details.basket or '')
        and tostring(details.basket or '') ~= '' then
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(PREFIX .. 'MERCHANT_STOCK_PENDING_CLEARED|reason=basket_changed_before_finalize') end end
        pendingMerchantInventory = nil
    end

    state.currentMerchantOffer = forced
    state._requiemMerchantOffer = forced
    state._requiemPricingKey = details.pricingKey
    state._requiemOfferDetails = {
        buyCost = details.buyCost,
        sellGain = details.sellGain,
    }

    local matchingFinalCounter = state._requiemFinalCounter
    if type(matchingFinalCounter) == 'table'
        and tostring(matchingFinalCounter.basket or '') == tostring(details.basket or '') then
        -- A merchant counteroffer is final and stays visible even if IE briefly
        -- changes disposition on the refused offer before Requiem compensates it.
        state.currentBalance = math.floor(number(matchingFinalCounter.counterOffer, forced))
    elseif resetBalance or state.currentBalance == nil then
        state.currentBalance = forced
    end

    local signature = table.concat({
        tostring(forced), tostring(state.currentBalance), tostring(resetBalance), details.pricingKey,
    }, '|')
    if cfg.debugLogging ~= false and signature ~= lastBackendSignature then
        lastBackendSignature = signature
        if requiemDebugEnabled() then print(BACKEND_PREFIX .. 'SYNC|merchantOffer=' .. tostring(forced)
            .. '|playerBalance=' .. tostring(state.currentBalance)
            .. '|reset=' .. tostring(resetBalance)) end
    end

    return forced, details
end

local function syncBackendFallback()
    if ownedReceipt or ownedContext then return end
    local ctx = getContext()
    if not ctx or not isBarterActive(ctx) then
        lastBackendSignature = nil
        if pendingTradeXp then
            if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(PREFIX .. 'XP_PENDING_CLEARED|reason=barter_closed_without_finalize') end end
            pendingTradeXp = nil
        end
        if pendingMerchantInventory then
            if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(PREFIX .. 'MERCHANT_STOCK_PENDING_CLEARED|reason=barter_closed_without_finalize') end end
            pendingMerchantInventory = nil
        end
        return
    end
    local state = ctx.barterState
    if type(state) ~= 'table' then return end
    syncBaseOffer(state, merchantFromContext(ctx))
end

local function childLayout(child)
    if type(child) == 'table' then return child end
    if type(child) == 'userdata' then
        local ok, layout = pcall(function() return child.layout end)
        if ok and type(layout) == 'table' then return layout end
    end
    return nil
end

local function findInLayout(layoutOrElement, matchFn)
    local layout = childLayout(layoutOrElement)
    if not layout then return nil end
    if matchFn(layout) then return layout end
    if type(layout.content) == 'table' then
        for _, child in pairs(layout.content) do
            local hit = findInLayout(child, matchFn)
            if hit then return hit end
        end
    end
    return nil
end

local function findBarterControls(tradeWindow)
    if not tradeWindow or not tradeWindow.infoBar then return nil end
    local infoLayout = tradeWindow.infoBar.layout
    if type(infoLayout) ~= 'table' or type(infoLayout.content) ~= 'table' then return nil end
    for _, child in ipairs(infoLayout.content) do
        local layout = childLayout(child)
        if layout and layout.name == 'barterControls' then return layout end
    end
    return nil
end

local function refreshInfoBar(tradeWindow)
    local updater = tradeWindow and tradeWindow.infoBar and tradeWindow.infoBar.layout
        and tradeWindow.infoBar.layout.userData and tradeWindow.infoBar.layout.userData.updateAll
    if type(updater) == 'function' then
        local ok, err = pcall(updater)
        if not ok then if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'UI_REFRESH_FAIL|' .. tostring(err)) end end
    end
end

local function setVisibleBalance(layout, state, merchant)
    if type(layout) ~= 'table' or type(state) ~= 'table' then return false, 'bad-args' end
    syncBaseOffer(state, merchant)

    local current = number(state.currentBalance, 0)
    local value = math.abs(current)
    local ok, err = pcall(function()
        if current < 0 then
            layout.content.totalBalanceLabel.props.text = ieL10n('UI_Barter_Spend')
        else
            layout.content.totalBalanceLabel.props.text = ieL10n('UI_Barter_Gain')
        end
        local box = layout.content and layout.content.totalBalanceBox
        local first = box and box.content and box.content[1]
        local innerContent = first and first.content
        local edit = innerContent and innerContent.totalBalanceEdit
        if not edit or not edit.props then error('totalBalanceEdit-not-found') end
        edit.props.text = tostring(value)
    end)
    if not ok then return false, tostring(err) end

    local signature = tostring(value) .. '|' .. tostring(state.currentBalance) .. '|' .. tostring(state.currentMerchantOffer)
    if signature ~= lastUiSignature then
        lastUiSignature = signature
        if requiemDebugEnabled() then print(PREFIX .. 'UI_TEXT|visible=' .. tostring(value)
            .. '|balance=' .. tostring(state.currentBalance)
            .. '|offer=' .. tostring(state.currentMerchantOffer)) end
    end
    return true, 'ok'
end

local function merchantKey(merchant)
    if not merchant then return nil end
    local id = tostring(merchant.recordId or '')
    if id == '' then return nil end
    return string.lower(id)
end

local function acquiredGoodsHasEntries(goods)
    return type(goods) == 'table' and next(goods) ~= nil
end

local function buybackDurationSeconds()
    return math.max(0.0, number(restockCfg.buybackDays, 3.0)) * SECONDS_PER_DAY
end

local function normalizeAcquiredEntry(value, currentTime)
    currentTime = number(currentTime, core.getGameTime())
    if type(value) == 'number' then
        local count = math.max(0, math.floor(number(value, 0)))
        if count <= 0 then return nil end
        return { batches = { { count = count, expiresAt = currentTime + buybackDurationSeconds() } } }
    end
    if type(value) ~= 'table' then return nil end

    local batches = {}
    if type(value.batches) == 'table' then
        for _, batch in ipairs(value.batches) do
            local count = math.max(0, math.floor(number(batch and batch.count, 0)))
            local expiresAt = number(batch and batch.expiresAt, currentTime + buybackDurationSeconds())
            if count > 0 then batches[#batches + 1] = { count = count, expiresAt = expiresAt } end
        end
    elseif value.count ~= nil then
        local count = math.max(0, math.floor(number(value.count, 0)))
        if count > 0 then
            batches[1] = { count = count, expiresAt = number(value.expiresAt, currentTime + buybackDurationSeconds()) }
        end
    end
    if #batches == 0 then return nil end
    table.sort(batches, function(a, b) return number(a.expiresAt, 0) < number(b.expiresAt, 0) end)
    return { batches = batches }
end

local function normalizeAcquiredGoods(state, currentTime)
    if not state then return nil end
    if type(state.acquiredGoods) ~= 'table' then return nil end
    currentTime = number(currentTime, core.getGameTime())
    local out = {}
    for recordId, value in pairs(state.acquiredGoods) do
        local entry = normalizeAcquiredEntry(value, currentTime)
        if entry then out[recordId] = entry end
    end
    state.acquiredGoods = next(out) and out or nil
    return state.acquiredGoods
end

local function acquiredEntryCount(entry)
    local total = 0
    for _, batch in ipairs(type(entry) == 'table' and type(entry.batches) == 'table' and entry.batches or {}) do
        total = total + math.max(0, math.floor(number(batch.count, 0)))
    end
    return total
end

local function addAcquiredBatch(goods, recordId, count, expiresAt)
    count = math.max(0, math.floor(number(count, 0)))
    if count <= 0 then return end
    local entry = normalizeAcquiredEntry(goods[recordId], core.getGameTime()) or { batches = {} }
    entry.batches[#entry.batches + 1] = { count = count, expiresAt = number(expiresAt, core.getGameTime()) }
    table.sort(entry.batches, function(a, b) return number(a.expiresAt, 0) < number(b.expiresAt, 0) end)
    goods[recordId] = entry
end

local function consumeAcquiredBatches(goods, recordId, count)
    count = math.max(0, math.floor(number(count, 0)))
    if count <= 0 then return 0 end
    local entry = normalizeAcquiredEntry(goods[recordId], core.getGameTime())
    if not entry then goods[recordId] = nil; return 0 end
    local consumed = 0
    local remaining = count
    for _, batch in ipairs(entry.batches) do
        if remaining <= 0 then break end
        local have = math.max(0, math.floor(number(batch.count, 0)))
        local take = math.min(have, remaining)
        batch.count = have - take
        remaining = remaining - take
        consumed = consumed + take
    end
    local kept = {}
    for _, batch in ipairs(entry.batches) do
        if math.max(0, math.floor(number(batch.count, 0))) > 0 then kept[#kept + 1] = batch end
    end
    if #kept > 0 then entry.batches = kept; goods[recordId] = entry else goods[recordId] = nil end
    return consumed
end

purgeExpiredAcquiredGoods = function(merchant, state)
    if not state or type(state.acquiredGoods) ~= 'table' then return false end
    local currentTime = number(core.getGameTime(), 0.0)
    if state._nextBuybackExpiry and currentTime < number(state._nextBuybackExpiry, 0) then return false end

    local expired = {}
    local nextExpiry = nil
    local goods = normalizeAcquiredGoods(state, currentTime) or {}
    for recordId, entry in pairs(goods) do
        local kept = {}
        for _, batch in ipairs(entry.batches or {}) do
            local count = math.max(0, math.floor(number(batch.count, 0)))
            local expiresAt = number(batch.expiresAt, currentTime)
            if count > 0 and expiresAt <= currentTime then
                expired[recordId] = (expired[recordId] or 0) + count
            elseif count > 0 then
                kept[#kept + 1] = batch
                if not nextExpiry or expiresAt < nextExpiry then nextExpiry = expiresAt end
            end
        end
        if #kept > 0 then entry.batches = kept else goods[recordId] = nil end
    end
    state.acquiredGoods = next(goods) and goods or nil
    state._nextBuybackExpiry = nextExpiry

    if next(expired) then
        if merchant and merchant:isValid() then
            core.sendGlobalEvent('RequiemRestock_RemoveExpiredBuyback', { merchant = merchant, items = expired })
        end
        if cfg.debugLogging ~= false then
            local parts = {}
            for id, count in pairs(expired) do parts[#parts + 1] = id .. ':' .. tostring(count) end
            table.sort(parts)
            if requiemDebugEnabled() then print(PREFIX .. 'BUYBACK_EXPIRE_PENDING|merchant=' .. tostring(merchant and merchant.recordId or '?')
                .. '|expired=' .. table.concat(parts, ',')) end
        end
        if I.InventoryExtender and type(I.InventoryExtender.refresh) == 'function' then pcall(I.InventoryExtender.refresh) end
        return true
    end
    return false
end

getMerchantMemory = function(merchant, create)
    local key = merchantKey(merchant)
    if not key then return nil, nil end
    local state = merchantMemory[key]
    local created = false
    if not state and create then
        state = {}
        merchantMemory[key] = state
        created = true
    end
    if not state then return nil, key end

    local currentTime = number(core.getGameTime(), 0.0)
    if state.irritatedUntil and currentTime >= number(state.irritatedUntil, 0.0) then
        state.irritation = 0
        state.irritatedUntil = nil
    end
    if state.lockUntil and currentTime >= number(state.lockUntil, 0.0) then state.lockUntil = nil end
    normalizeAcquiredGoods(state, currentTime)
    local hasAcquiredGoods = acquiredGoodsHasEntries(state.acquiredGoods)
    local hasInvestment = math.max(0, math.floor(number(state.investmentBonus, 0))) > 0
    if not created and number(state.irritation, 0) <= 0 and not state.irritatedUntil and not state.lockUntil
        and not hasAcquiredGoods and not hasInvestment then
        merchantMemory[key] = nil
        return nil, key
    end
    return state, key
end

local function investmentCost()
    return math.max(0, math.floor(number(investmentCfg.cost, 500)))
end

local function investmentBonusConfigured()
    return math.max(0, math.floor(number(investmentCfg.goldBonus, 500)))
end

local function playerGoldCount()
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    return math.max(0, math.floor(number(inv:countOf('gold_001'), 0)))
end

local function investmentTopicName()
    local topicCfg = investmentCfg.topic or {}
    if core.contentFiles and type(core.contentFiles.has) == 'function' then
        if core.contentFiles.has('Requiem_RU.omwaddon') then return tostring(topicCfg.ru or 'Инвестиция') end
        if core.contentFiles.has('Requiem_EN.omwaddon') then return tostring(topicCfg.en or 'Investment') end
    end
    return tostring(topicCfg.en or 'Investment')
end

local function investmentConfirmInfoId()
    return string.lower(tostring(((investmentCfg.topic or {}).confirmInfoId) or 'rq94cinvok'))
end

local function ensureInvestmentTopicKnown()
    if investmentTopicKnown or investmentCfg.enabled ~= true then return end
    local topic = investmentTopicName()
    local playerType = types.Player
    local ok, err = pcall(playerType.addTopic, self, topic)
    if ok then investmentTopicKnown = true end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'INVEST_TOPIC_KNOWN|topic=' .. tostring(topic)
            .. '|ok=' .. tostring(ok) .. (ok and '' or '|error=' .. tostring(err))) end
    end
end

local function syncInvestmentPerkBridge()
    if investmentCfg.enabled ~= true then return end
    local owned = speechcraftPerks().merchant == true
    if investmentPerkBridgeState == owned then return end
    investmentPerkBridgeState = owned
    core.sendGlobalEvent('RequiemMerchantInvestmentPerkState', { owned = owned, player = self })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'INVEST_PERK_BRIDGE|owned=' .. tostring(owned)) end
    end
end

local function currentTradeMerchant()
    local ctx = getContext()
    if not ctx or not isBarterActive(ctx) then return nil, nil end
    return merchantFromContext(ctx), ctx
end

local function requestMerchantInvestment(merchant, source)
    if investmentCfg.enabled ~= true then return end
    if not merchant or not merchant:isValid() or not NPC.objectIsInstance(merchant) then
        message('EconomyMerchantInvestUnavailable', nil, 'You cannot invest in this merchant.')
        return
    end
    if speechcraftPerks().merchant ~= true then
        message('EconomyMerchantInvestUnavailable', nil, 'You need the Merchant perk to invest.')
        return
    end
    local key = merchantKey(merchant)
    if not key then return end
    local memory = merchantMemory[key]
    if memory and math.max(0, math.floor(number(memory.investmentBonus, 0))) > 0 then
        message('EconomyMerchantInvestAlready', nil, 'You have already invested in this merchant.')
        return
    end
    local cost = investmentCost()
    if playerGoldCount() < cost then
        -- Normally the native INFO branch catches this before Lua is invoked.
        message('EconomyMerchantInvestNoGold', { cost = cost }, 'You need ' .. tostring(cost) .. ' drakes to invest.')
        return
    end
    if investmentRequestKey == key then return end
    investmentRequestKey = key
    core.sendGlobalEvent('RequiemMerchantInvest_Request', { merchant = merchant, player = self })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'INVEST_REQUEST|merchant=' .. tostring(key) .. '|cost=' .. tostring(cost)
            .. '|source=' .. tostring(source or 'native-topic')) end
    end
end

local function onMerchantGoldStatus(data)
    if type(data) ~= 'table' then return end
    local key = string.lower(tostring(data.merchantId or ''))
    if key == '' then return end
    merchantGoldStatus[key] = {
        managed = data.managed == true,
        baseGold = number(data.baseGold, 0),
        investmentBonus = number(data.investmentBonus, 0),
        currentGold = number(data.currentGold, 0),
        targetGold = number(data.targetGold, 0),
        nextResetHours = number(data.nextResetHours, 0),
        investmentCost = number(data.investmentCost, investmentCost()),
        configuredInvestmentBonus = number(data.configuredInvestmentBonus, investmentBonusConfigured()),
    }

    if number(data.investmentBonus, 0) > 0 then
        local memory = merchantMemory[key]
        if not memory then memory = {}; merchantMemory[key] = memory end
        memory.investmentBonus = math.max(0, math.floor(number(data.investmentBonus, 0)))
    end

    if tostring(data.reason or '') == 'investment' then
        investmentRequestKey = nil
        local result = tostring(data.result or '')
        if result == 'success' then
            message('EconomyMerchantInvestSuccess', {
                cost = math.floor(number(data.investmentCost, investmentCost())),
                bonus = math.floor(number(data.investmentBonus, investmentBonusConfigured())),
            }, 'Investment completed.')
        elseif result == 'already' then
            message('EconomyMerchantInvestAlready', nil, 'You have already invested in this merchant.')
        elseif result == 'no_gold' then
            message('EconomyMerchantInvestNoGold', { cost = math.floor(number(data.investmentCost, investmentCost())) },
                'Not enough gold to invest.')
        elseif result == 'unavailable' then
            message('EconomyMerchantInvestUnavailable', nil, 'You cannot invest in this merchant.')
        elseif result ~= '' then
            message('EconomyMerchantInvestFailed', nil, 'The investment failed.')
        end
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(PREFIX .. 'INVEST_RESULT|merchant=' .. tostring(key) .. '|result=' .. tostring(result)
                .. '|base=' .. tostring(data.baseGold) .. '|investment=' .. tostring(data.investmentBonus)
                .. '|current=' .. tostring(data.currentGold) .. '|target=' .. tostring(data.targetGold)
                .. '|ui=NATIVE_TOPIC') end
        end
    elseif cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'GOLD_STATUS|merchant=' .. tostring(key)
            .. '|base=' .. tostring(data.baseGold) .. '|investment=' .. tostring(data.investmentBonus)
            .. '|current=' .. tostring(data.currentGold) .. '|target=' .. tostring(data.targetGold)
            .. '|resetHours=' .. string.format('%.2f', number(data.nextResetHours, 0))) end
    end
end

local function touchMerchantGold(merchant, source)
    if not merchant or not NPC.objectIsInstance(merchant) then return end
    local key = merchantKey(merchant)
    if not key or goldTouchSessionKey == key then return end
    goldTouchSessionKey = key
    merchantGoldStatus[key] = nil
    core.sendGlobalEvent('RequiemMerchantGold_Touch', { merchant = merchant, player = self })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'GOLD_TOUCH|merchant=' .. tostring(key) .. '|source=' .. tostring(source or '?')) end
    end
end

local function syncMerchantGoldFallback()
    local tradeMerchant = currentTradeMerchant()
    if tradeMerchant and NPC.objectIsInstance(tradeMerchant) then
        touchMerchantGold(tradeMerchant, 'barter-fallback')
    else
        goldTouchSessionKey = nil
    end
end

local function onDialogueResponseForInvestment(e)
    if type(e) ~= 'table' or e.type ~= 'topic' or not e.actor or not NPC.objectIsInstance(e.actor) then return end
    local infoId = string.lower(tostring(e.infoId or ''))
    if infoId == investmentConfirmInfoId() then
        requestMerchantInvestment(e.actor, 'native-dialogue-topic')
    end
end

local function merchantMemoryStatus(merchant)
    local state = getMerchantMemory(merchant, false)
    local currentTime = number(core.getGameTime(), 0.0)
    if not state then return 0, false, 0.0 end
    local locked = state.lockUntil ~= nil and number(state.lockUntil, 0.0) > currentTime
    local hours = locked and math.max(0.0, (number(state.lockUntil, currentTime) - currentTime) / 3600.0) or 0.0
    return math.max(0, math.floor(number(state.irritation, 0))), locked, hours
end

local function addRecordCount(target, recordId, count)
    recordId = tostring(recordId or '')
    count = math.max(0, math.floor(number(count, 0)))
    if recordId == '' or count <= 0 then return end
    target[recordId] = (target[recordId] or 0) + count
end

local function queueMerchantInventoryUpdate(state, merchant)
    pendingMerchantInventory = nil
    if type(state) ~= 'table' or not merchant or not NPC.objectIsInstance(merchant) then return end
    local key = merchantKey(merchant)
    if not key then return end

    local sold, bought = {}, {}
    for _, entry in pairs(type(state.selling) == 'table' and state.selling or {}) do
        local item = entry and entry.item
        if item then addRecordCount(sold, item.recordId, entry.count) end
    end
    for _, entry in pairs(type(state.buying) == 'table' and state.buying or {}) do
        local item = entry and entry.item
        if item then addRecordCount(bought, item.recordId, entry.count) end
    end
    if not next(sold) and not next(bought) then return end

    pendingMerchantInventory = {
        merchant = merchant,
        merchantKey = key,
        basket = basketSignature(state),
        sold = sold,
        bought = bought,
    }
    if cfg.debugLogging ~= false then
        local parts = {}
        for recordId, count in pairs(sold) do parts[#parts + 1] = 'S:' .. recordId .. ':' .. tostring(count) end
        for recordId, count in pairs(bought) do parts[#parts + 1] = 'B:' .. recordId .. ':' .. tostring(count) end
        table.sort(parts)
        if requiemDebugEnabled() then print(PREFIX .. 'MERCHANT_STOCK_PENDING|merchant=' .. key .. '|basket=' .. table.concat(parts, ',')) end
    end
end

local function finalizedAcquiredSummary(state)
    local parts = {}
    for recordId, entry in pairs(type(state and state.acquiredGoods) == 'table' and state.acquiredGoods or {}) do
        local count = acquiredEntryCount(entry)
        if count > 0 then parts[#parts + 1] = recordId .. ':' .. tostring(count) end
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ',') or '-'
end

local function finalizeMerchantInventoryUpdate()
    local pending = pendingMerchantInventory
    pendingMerchantInventory = nil
    if type(pending) ~= 'table' or not pending.merchantKey then return end

    local key = tostring(pending.merchantKey)
    local state = merchantMemory[key]
    if not state then state = {}; merchantMemory[key] = state end
    local currentTime = number(core.getGameTime(), 0.0)
    normalizeAcquiredGoods(state, currentTime)
    state.acquiredGoods = type(state.acquiredGoods) == 'table' and state.acquiredGoods or {}
    local goods = state.acquiredGoods
    local boughtBase = {}

    -- Buy back player-sold copies first; only the remainder depletes the merchant's
    -- Requiem base restock pool. This keeps Base Stock and Buyback Stock separate
    -- even though OpenMW physically merges identical stacks.
    for recordId, count in pairs(type(pending.bought) == 'table' and pending.bought or {}) do
        local fromBuyback = consumeAcquiredBatches(goods, recordId, count)
        local baseCount = math.max(0, math.floor(number(count, 0)) - fromBuyback)
        if baseCount > 0 then boughtBase[recordId] = baseCount end
    end

    local expiry = currentTime + buybackDurationSeconds()
    for recordId, count in pairs(type(pending.sold) == 'table' and pending.sold or {}) do
        addAcquiredBatch(goods, recordId, count, expiry)
    end

    if not next(goods) then state.acquiredGoods = nil end
    state._nextBuybackExpiry = nil -- recompute lazily on the next barter frame
    purgeExpiredAcquiredGoods(pending.merchant, state)

    if pending.merchant and pending.merchant:isValid() then
        core.sendGlobalEvent('RequiemRestock_TransactionFinalized', {
            merchant = pending.merchant,
            boughtBase = boughtBase,
        })
        -- OpenMW deliberately clears ownership when an item enters an inventory.
        -- Requiem restores ownership after a successful sale so merchandise the
        -- merchant bought from the player becomes that merchant's property.
        if type(pending.sold) == 'table' and next(pending.sold) ~= nil then
            core.sendGlobalEvent('RequiemMerchantPurchase_AssignOwnership', {
                merchant = pending.merchant,
                sold = pending.sold,
                basket = pending.basket,
            })
        end
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'MERCHANT_STOCK_FINALIZED|merchant=' .. key
            .. '|buyback=' .. finalizedAcquiredSummary(state)
            .. '|expiresDays=' .. tostring(number(restockCfg.buybackDays, 3.0))) end
    end
    if I.InventoryExtender and type(I.InventoryExtender.refresh) == 'function' then pcall(I.InventoryExtender.refresh) end
end

local function merchantAcquiredCount(merchant, recordId)
    recordId = tostring(recordId or '')
    if recordId == '' then return 0 end
    local state = getMerchantMemory(merchant, false)
    if not state then return 0 end
    purgeExpiredAcquiredGoods(merchant, state)
    if type(state.acquiredGoods) ~= 'table' then return 0 end
    return acquiredEntryCount(normalizeAcquiredEntry(state.acquiredGoods[recordId], core.getGameTime()))
end

local function applyConsequence(merchant, result)
    if not merchant or not NPC.objectIsInstance(merchant) then return end
    local state, key = getMerchantMemory(merchant, true)
    if not state or not key then return end

    local now = number(core.getGameTime(), 0.0)
    local irritationAdd = math.max(0, math.floor(number(result.irritationAdd, 0)))
    local maxIrritation = math.max(0, math.floor(number(tradeCfg.maxIrritation, 5)))
    state.irritation = clamp(number(state.irritation, 0) + irritationAdd, 0, maxIrritation)

    if irritationAdd > 0 then
        local duration = math.max(0.0, number(tradeCfg.irritationDurationHours, 24.0)) * 3600.0
        state.irritatedUntil = math.max(number(state.irritatedUntil, 0.0), now + duration)
    end
    if number(result.lockHours, 0.0) > 0 then
        state.lockUntil = math.max(number(state.lockUntil, 0.0), now + number(result.lockHours, 0.0) * 3600.0)
    end

    local penalty = math.max(0, math.floor(number(result.dispositionPenalty, 0)))
    if penalty > 0 then
        core.sendGlobalEvent('RequiemEconomyModifyDisposition', {
            merchant = merchant,
            player = self,
            amount = -penalty,
            reason = result.outcome,
        })
    end

    if requiemDebugEnabled() then print(HAGGLE_PREFIX .. string.format(
        'MEMORY|merchant=%s|irritation=%d|irritatedHours=%.1f|lockedHours=%.1f|dispositionPenalty=%d',
        key, math.floor(number(state.irritation, 0)),
        state.irritatedUntil and math.max(0.0, (number(state.irritatedUntil, now) - now) / 3600.0) or 0.0,
        state.lockUntil and math.max(0.0, (number(state.lockUntil, now) - now) / 3600.0) or 0.0,
        penalty
    )) end
end

local function logHaggle(merchant, result, speech, disposition, haggling, irritation, locked)
    if cfg.debugLogging == false then return end
    if requiemDebugEnabled() then print(HAGGLE_PREFIX .. string.format(
        'OFFER|merchant=%s|merchantOffer=%d|playerOffer=%d|advantage=%d|scale=%.1f|overreach=%.2f%%|limit=%.2f%%|speechcraft=%.1f|disposition=%.0f|haggling=%s|irritation=%d|locked=%s|outcome=%s|counter=%d|dispPenalty=%d',
        tostring(merchant and merchant.recordId or '-'), result.merchantOffer, result.playerOffer,
        result.advantage, result.dealScale, result.overreach * 100.0, result.limit * 100.0,
        speech, disposition, tostring(haggling), irritation, tostring(locked), tostring(result.outcome),
        result.counterOffer or result.merchantOffer, result.dispositionPenalty or 0
    )) end
end


local function getTradeWindow()
    local ie = I.InventoryExtender
    if not ie or type(ie.getWindow) ~= 'function' then return nil end
    local ok, tradeWindow = pcall(ie.getWindow, 'Trade')
    if ok then return tradeWindow end
    return nil
end

local function refreshCurrentTradeWindow()
    local tradeWindow = getTradeWindow()
    if tradeWindow then refreshInfoBar(tradeWindow) end
end

local function neutralizeIEFailDisposition(merchant, reason)
    if ownedContext then return end
    if not merchant or not NPC.objectIsInstance(merchant) then return end
    local failDelta = number(core.getGMST('iBarterFailDisposition'), 0)
    if failDelta == 0 then return end
    core.sendGlobalEvent('RequiemEconomyModifyDisposition', {
        merchant = merchant,
        player = self,
        amount = -failDelta,
        reason = 'neutralize_ie_fail:' .. tostring(reason or '-'),
    })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'IE_FAIL_DISPOSITION_COMPENSATE|delta=' .. tostring(-failDelta)
            .. '|reason=' .. tostring(reason or '-')) end
    end
end

local function rejectBridgeOffer(merchant, state, merchantOffer, result, lockedHours, details)
    -- Inventory Extender will interpret accepted=false as a refused offer and
    -- will not finalize the barter. It also applies its generic fail-disposition
    -- delta, which Requiem neutralizes because our deterministic consequences
    -- are handled separately.
    neutralizeIEFailDisposition(merchant, result.outcome)
    state.currentMerchantOffer = merchantOffer

    if result.outcome == 'counter' then
        state._requiemFinalCounter = {
            basket = tostring(details and details.basket or ''),
            merchantOffer = merchantOffer,
            counterOffer = result.counterOffer,
            details = copyTradeXpDetails(details),
        }
        state.currentBalance = result.counterOffer
        refreshCurrentTradeWindow()
        message('EconomyHaggleCounter', { value = math.abs(result.counterOffer) },
            'Counteroffer: ' .. tostring(math.abs(result.counterOffer)))
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'FINAL_COUNTER_SET|merchantOffer=' .. tostring(merchantOffer)
                .. '|counterOffer=' .. tostring(result.counterOffer)
                .. '|basket=' .. tostring(details and details.basket or '-')) end
        end
    elseif result.outcome == 'requires_perk' then
        -- Keep the player's attempted price visible after refusing it.
        -- Otherwise a second click would silently accept merchantOffer and
        -- look like the perk gate had been bypassed.
        state.currentBalance = result.playerOffer
        refreshCurrentTradeWindow()
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'BLOCK_KEEP_OFFER|reason=requires_perk|playerOffer='
                .. tostring(result.playerOffer) .. '|merchantOffer=' .. tostring(merchantOffer)) end
        end
        message('EconomyHaggleRequiresPerk', nil, 'You need the Haggling perk to negotiate the price.')
    elseif result.outcome == 'locked' then
        state.currentBalance = merchantOffer
        refreshCurrentTradeWindow()
        message('EconomyHaggleLocked', { hours = math.max(1, math.ceil(lockedHours or 0)) },
            'The merchant will not haggle with you right now.')
    elseif result.outcome == 'rude' then
        applyConsequence(merchant, result)
        state.currentBalance = merchantOffer
        refreshCurrentTradeWindow()
        message('EconomyHaggleRude', { penalty = result.dispositionPenalty },
            'The merchant is annoyed by your offer.')
    elseif result.outcome == 'insult' then
        applyConsequence(merchant, result)
        state.currentBalance = merchantOffer
        refreshCurrentTradeWindow()
        message('EconomyHaggleInsult', {
            penalty = result.dispositionPenalty,
            hours = math.max(1, math.ceil(result.lockHours or 0)),
        }, 'The merchant is insulted and refuses further haggling for now.')
    else
        -- Keep the manually entered balance on an ordinary rejection so the
        -- player can immediately adjust it and try again.
        refreshCurrentTradeWindow()
        message('EconomyHaggleReject', nil, 'The merchant refuses your offer.')
    end

    return true, false, 0
end

-- Public bridge called from Requiem's VFS override of
-- scripts/InventoryExtender/util/barter.lua. Return shape:
--   handled, accepted, skillGain
-- handled=false tells the compatibility module to use Inventory Extender's
-- original haggle implementation as a fallback.
local function merchantOwnedSaleEntry(state, merchant)
    if type(state) ~= 'table' or not merchant or not NPC.objectIsInstance(merchant) then return nil end
    local merchantId = string.lower(tostring(merchant.recordId or ''))
    if merchantId == '' then return nil end
    for _, entry in pairs(type(state.selling) == 'table' and state.selling or {}) do
        local item = entry and entry.item
        if item and item.isValid and item:isValid() then
            local ok, ownerId = pcall(function() return item.owner and item.owner.recordId end)
            ownerId = ok and string.lower(tostring(ownerId or '')) or ''
            if ownerId ~= '' and ownerId == merchantId then
                return entry
            end
        end
    end
    return nil
end

local function rejectOwnPropertySale(state, merchant, entry)
    state._requiemFinalCounter = nil
    local offer = math.floor(number(state.currentMerchantOffer, state.currentBalance or 0))
    state.currentBalance = offer
    refreshCurrentTradeWindow()
    message('EconomyMerchantRecognizesProperty', nil,
        'The merchant recognizes their own property and accuses you of theft.')

    local item = entry and entry.item
    local count = math.max(1, math.floor(number(entry and entry.count, 1)))
    local recognitionKey = tostring(merchant.recordId or '-') .. '|' .. basketSignature(state)
    if state._requiemRecognizedPropertyKey ~= recognitionKey then
        state._requiemRecognizedPropertyKey = recognitionKey
        core.sendGlobalEvent('RequiemMerchantRecognizesStolenProperty', {
            player = self,
            merchant = merchant,
            value = math.max(1, math.floor(baseValue(item, count))),
            recordId = tostring(item and item.recordId or ''),
            count = count,
        })
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(PREFIX .. 'OWN_PROPERTY_REJECTED|merchant=' .. tostring(merchant.recordId or '-')
            .. '|record=' .. tostring(item and item.recordId or '-')
            .. '|count=' .. tostring(count)
            .. '|accusation=true') end
    end
    return true, false, 0
end

local function cursedSaleEntry(state)
    for _, entry in pairs(type(state.selling) == 'table' and state.selling or {}) do
        if type(entry) == 'table' and number(entry.count, 0) > 0
            and daedraEquipment.isCursed(entry.item) then
            return entry
        end
    end
    return nil
end

local function rejectCursedSale(state, merchant)
    state._requiemFinalCounter = nil
    pendingTradeXp, pendingFencedStolen, pendingMerchantInventory = nil, nil, nil
    neutralizeIEFailDisposition(merchant, 'cursed_no_sale')
    message('EconomyCursedEquipmentNoSale', nil, 'Cursed Daedric equipment cannot be sold.')
    return true, false, 0
end

local function resolveIEHaggle(merchant, playerOfferArg, merchantOfferArg)
    local ctx = getContext()
    local state = ctx and ctx.barterState
    if type(state) ~= 'table' or not merchant
        or (not hasEntries(state.buying) and not hasEntries(state.selling)) then
        return false, nil, nil
    end
    if guildFences.profile(merchant) and not guildFences.authorized(self,merchant) then
        ui.showMessage(core.l10n('RequiemTrade')('GuildReferralRequired'))
        return true,false,0
    end

    -- Revalidate the actual basket before every acceptance route, including
    -- cached final counters and creature merchants. UI filters are advisory.
    if cursedSaleEntry(state) then return rejectCursedSale(state, merchant) end

    local ownProperty = merchantOwnedSaleEntry(state, merchant)
    if ownProperty then
        return rejectOwnPropertySale(state, merchant, ownProperty)
    end

    local authoritativeOffer, details = syncBaseOffer(state, merchant)
    if authoritativeOffer == nil then return false, nil, nil end

    -- The function arguments are captured by IE before this bridge runs. Use
    -- playerOfferArg as the exact +/- offer the player clicked Offer with.
    local playerOffer = math.floor(number(playerOfferArg, state.currentBalance or authoritativeOffer))
    local merchantOffer = math.floor(number(authoritativeOffer, merchantOfferArg or 0))

    local finalCounter = state._requiemFinalCounter
    if type(finalCounter) == 'table' and tostring(finalCounter.basket or '') == tostring(details and details.basket or '') then
        local counterOffer = math.floor(number(finalCounter.counterOffer, merchantOffer))
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'FINAL_COUNTER_CALL|playerOffer=' .. tostring(playerOffer)
                .. '|counterOffer=' .. tostring(counterOffer)
                .. '|basket=' .. tostring(finalCounter.basket)) end
        end
        if playerOffer == counterOffer then
            state.currentMerchantOffer = counterOffer
            state.currentBalance = counterOffer
            queueTradeXp(finalCounter.details or details, nil, 'counter_accept')
            queueFencedStolenCleanup(state, merchant)
            queueMerchantInventoryUpdate(state, merchant)
            state._requiemFinalCounter = nil
            if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'FINAL_COUNTER_ACCEPTED|offer=' .. tostring(counterOffer)) end end
            return true, true, 0
        end
        neutralizeIEFailDisposition(merchant, 'final_counter')
        state.currentMerchantOffer = math.floor(number(finalCounter.merchantOffer, merchantOffer))
        state.currentBalance = counterOffer
        refreshCurrentTradeWindow()
        message('EconomyHaggleFinalCounter', { value = math.abs(counterOffer) },
            'That was the merchant\'s final offer: ' .. tostring(math.abs(counterOffer)))
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'FINAL_COUNTER_BLOCK|attempt=' .. tostring(playerOffer)
                .. '|required=' .. tostring(counterOffer)) end
        end
        return true, false, 0
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(HAGGLE_PREFIX .. string.format(
            'CALL|bridge=VFS|merchant=%s|argMerchantOffer=%s|authoritativeMerchantOffer=%d|playerOffer=%d|basket=%s',
            tostring(merchant.recordId or '-'), tostring(merchantOfferArg), merchantOffer, playerOffer,
            tostring(details and details.basket or '-'))) end
    end

    if not NPC.objectIsInstance(merchant) then
        if playerOffer > merchantOffer then
            state.currentMerchantOffer = merchantOffer
            state.currentBalance = merchantOffer
            refreshCurrentTradeWindow()
            message('EconomyHaggleCreatureNoNegotiation', nil, 'This merchant will not haggle.')
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'OFFER|merchant=' .. tostring(merchant.recordId)
                .. '|merchantOffer=' .. tostring(merchantOffer) .. '|playerOffer=' .. tostring(playerOffer)
                .. '|outcome=CREATURE_NO_HAGGLE') end
            return true, false, 0
        end
        state.currentMerchantOffer = playerOffer
        state.currentBalance = playerOffer
        return true, true, 0
    end

    local speech = playerSpeechcraft()
    local haggling = hasHaggling()
    local disposition = dispositionTo(merchant)
    local irritation, locked, lockedHours = merchantMemoryStatus(merchant)
    local result = haggleMath.evaluate(
        merchantOffer, playerOffer, details, speech, disposition, haggling, locked, irritation, tradeCfg
    )
    logHaggle(merchant, result, speech, disposition, haggling, irritation, locked)

    if result.outcome == 'accept' then
        -- We return accepted=true directly. The vanilla random
        -- Mercantile/Personality/Luck haggle formula never runs. XP is only
        -- committed by IE_BarterFinalized after inventory/gold checks succeed.
        state.currentMerchantOffer = playerOffer
        state.currentBalance = playerOffer
        queueTradeXp(details, result, result.advantage > 0 and 'manual_accept' or 'standard')
        queueFencedStolenCleanup(state, merchant)
        queueMerchantInventoryUpdate(state, merchant)
        return true, true, 0
    end

    return rejectBridgeOffer(merchant, state, merchantOffer, result, lockedHours, details)
end

local function handleNegotiation(tradeWindow, offerLayout, originalMouseRelease, e)
    -- This handler is installed on Inventory Extender's actual interactive
    -- node created by specialTemplates.interactive({ onClick = ... }).
    -- Do not depend on a parent button's userData.pressed state: IE's
    -- interactive template does not expose that state on the outer layout.
    if e and e.button ~= nil and e.button ~= 1 then
        return originalMouseRelease(e)
    end

    local ctx = tradeWindow.ctx
    local state = ctx and ctx.barterState
    local merchant = merchantFromContext(ctx)
    if type(state) ~= 'table' or not merchant then
        return originalMouseRelease(e)
    end

    -- Let IE own its normal no-items/funds/stolen checks. We only need a
    -- negotiation decision when the basket exists.
    if not hasEntries(state.buying) and not hasEntries(state.selling) then
        return originalMouseRelease(e)
    end

    if cursedSaleEntry(state) then
        rejectCursedSale(state)
        return true
    end

    local merchantOffer, details = syncBaseOffer(state, merchant)
    if merchantOffer == nil then return originalMouseRelease(e) end
    local playerOffer = math.floor(number(state.currentBalance, merchantOffer))

    if not NPC.objectIsInstance(merchant) then
        if playerOffer > merchantOffer then
            state.currentBalance = merchantOffer
            state.currentMerchantOffer = merchantOffer
            refreshInfoBar(tradeWindow)
            message('EconomyHaggleCreatureNoNegotiation', nil, 'This merchant will not haggle.')
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'OFFER|merchant=' .. tostring(merchant.recordId) .. '|outcome=CREATURE_NO_HAGGLE') end
            return true
        end
        state.currentMerchantOffer = playerOffer
        return originalMouseRelease(e)
    end

    local speech = playerSpeechcraft()
    local haggling = hasHaggling()
    local disposition = dispositionTo(merchant)
    local irritation, locked, lockedHours = merchantMemoryStatus(merchant)
    local result = haggleMath.evaluate(
        merchantOffer, playerOffer, details, speech, disposition, haggling, locked, irritation, tradeCfg
    )
    logHaggle(merchant, result, speech, disposition, haggling, irritation, locked)

    if result.outcome == 'accept' then
        -- Bypass IE/vanilla random haggle: tell its original handler that this
        -- deterministic player offer is the agreed merchant offer. IE still owns
        -- money checks, stolen-item checks, inventory transfer and barter close.
        state.currentMerchantOffer = playerOffer
        return originalMouseRelease(e)
    end

    if result.outcome == 'counter' then
        state.currentMerchantOffer = merchantOffer
        state.currentBalance = result.counterOffer
        refreshInfoBar(tradeWindow)
        message('EconomyHaggleCounter', { value = math.abs(result.counterOffer) },
            'Counteroffer: ' .. tostring(math.abs(result.counterOffer)))
        return true
    end

    if result.outcome == 'reject' then
        state.currentMerchantOffer = merchantOffer
        refreshInfoBar(tradeWindow)
        message('EconomyHaggleReject', nil, 'The merchant refuses your offer.')
        return true
    end

    if result.outcome == 'requires_perk' then
        state.currentMerchantOffer = merchantOffer
        -- Same sticky-offer rule as the VFS bridge path.
        state.currentBalance = playerOffer
        refreshInfoBar(tradeWindow)
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'BLOCK_KEEP_OFFER|reason=requires_perk|playerOffer='
                .. tostring(playerOffer) .. '|merchantOffer=' .. tostring(merchantOffer)) end
        end
        message('EconomyHaggleRequiresPerk', nil, 'You need the Haggling perk to negotiate the price.')
        return true
    end

    if result.outcome == 'locked' then
        state.currentMerchantOffer = merchantOffer
        state.currentBalance = merchantOffer
        refreshInfoBar(tradeWindow)
        message('EconomyHaggleLocked', { hours = math.max(1, math.ceil(lockedHours)) },
            'The merchant will not haggle with you right now.')
        return true
    end

    if result.outcome == 'rude' then
        applyConsequence(merchant, result)
        state.currentMerchantOffer = merchantOffer
        state.currentBalance = merchantOffer
        refreshInfoBar(tradeWindow)
        message('EconomyHaggleRude', { penalty = result.dispositionPenalty },
            'The merchant is annoyed by your offer.')
        return true
    end

    if result.outcome == 'insult' then
        applyConsequence(merchant, result)
        state.currentMerchantOffer = merchantOffer
        state.currentBalance = merchantOffer
        refreshInfoBar(tradeWindow)
        message('EconomyHaggleInsult', {
            penalty = result.dispositionPenalty,
            hours = math.max(1, math.ceil(result.lockHours or 0)),
        }, 'The merchant is insulted and refuses further haggling for now.')
        return true
    end

    state.currentMerchantOffer = merchantOffer
    state.currentBalance = merchantOffer
    refreshInfoBar(tradeWindow)
    if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'UNKNOWN_OUTCOME|' .. tostring(result.outcome)) end
    return true
end

local function layoutContainsOfferText(layout)
    return findInLayout(layout, function(node)
        return node.props and tostring(node.props.text or '') == tostring(STR_OFFER or '')
    end) ~= nil
end

local function findOfferInteractiveLayout(layoutOrElement)
    local layout = childLayout(layoutOrElement)
    if not layout then return nil end

    -- specialTemplates.interactive places mouseRelease on an inner node, while
    -- baseTemplates.button (with the visible "Offer" text) is nested below it.
    if layout.events and type(layout.events.mouseRelease) == 'function'
        and layoutContainsOfferText(layout) then
        return layout
    end

    if type(layout.content) == 'table' then
        for _, child in pairs(layout.content) do
            local hit = findOfferInteractiveLayout(child)
            if hit then return hit end
        end
    end
    return nil
end

local function hookOfferButton(controls, tradeWindow)
    local offerLayout = findOfferInteractiveLayout(controls)
    if not offerLayout then return false end
    if hookedOfferLayouts[offerLayout] then return true end

    offerLayout.userData = offerLayout.userData or {}
    if offerLayout.userData.__requiemManualHaggleV092o then
        hookedOfferLayouts[offerLayout] = true
        return true
    end

    local originalMouseRelease = offerLayout.events and offerLayout.events.mouseRelease
    if type(originalMouseRelease) ~= 'function' then return false end

    offerLayout.events.mouseRelease = async:callback(function(e)
        return handleNegotiation(tradeWindow, offerLayout, originalMouseRelease, e)
    end)
    offerLayout.userData.__requiemManualHaggleV092o = true
    hookedOfferLayouts[offerLayout] = true
    if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'HOOKED|button=Offer|node=interactive-mouseRelease|mode=deterministic|vanillaRandom=BYPAST_ON_ACCEPT') end
    return true
end

local function hookLiveBarterControls()
    local ie = I.InventoryExtender
    if not ie or type(ie.getWindow) ~= 'function' then return false end
    local okTrade, tradeWindow = pcall(ie.getWindow, 'Trade')
    if not okTrade or not tradeWindow or not tradeWindow.infoBar then return false end
    local controls = findBarterControls(tradeWindow)
    if not controls then return false end

    controls.userData = controls.userData or {}
    if not hookedControls[controls] and not controls.userData.__requiemBarterControlsV092p then
        local originalUpdate = controls.userData.update
        controls.userData.update = function(layout)
            local result = layout
            if type(originalUpdate) == 'function' then
                local ok, updated = pcall(originalUpdate, layout)
                if ok and updated ~= nil then result = updated
                elseif not ok then if requiemDebugEnabled() then print(PREFIX .. 'ORIGINAL_UPDATE_ERROR|' .. tostring(updated)) end end
            end
            local ctx = tradeWindow.ctx
            local state = ctx and ctx.barterState
            local merchant = merchantFromContext(ctx)
            local okSet, detail = setVisibleBalance(result, state, merchant)
            if not okSet then if requiemDebugEnabled() then print(PREFIX .. 'UI_WRITE_FAIL|' .. tostring(detail)) end end
            return result
        end
        controls.userData.__requiemBarterControlsV092p = true
        hookedControls[controls] = true
        if requiemDebugEnabled() then print(PREFIX .. 'HOOKED|window=Trade|node=barterControls|pricing=v0.92m|manualHaggle=v0.94e-native-investment-topic') end

        refreshInfoBar(tradeWindow)
    else
        hookedControls[controls] = true
    end

    -- v0.92r: Offer authority is provided by the VFS barter.lua bridge.
    -- Do not hook UI mouseRelease; that path is intentionally retired.
    return true
end

local function ready()
    if printedReady then return end
    if not I.InventoryExtender then return end
    printedReady = true
    if requiemDebugEnabled() then print(PREFIX .. 'READY|v0.95a|base=v0.94e|Speechcraft perks + Fortify Barter|native Dialogue investment topic + investable merchant filter|delayed restock + timed buyback + Merchant/Fencing|final counteroffer + Speechcraft trade XP|Personality=NO_DIRECT_PRICE|Luck=NONE|Mercantile=RETIRED|condition=NONE') end
end

local function testSetup(data)
    local value = type(data) == 'table' and data.speechcraft or nil
    local leveling = I.RequiemLeveling
    if value ~= nil and leveling and type(leveling.debugSetSkillBase) == 'function' then
        local ok, result, detail = pcall(leveling.debugSetSkillBase, 'speechcraft', value)
        if requiemDebugEnabled() then print(PREFIX .. 'TEST_SKILL|requested=' .. tostring(value) .. '|ok=' .. tostring(ok)
            .. '|result=' .. tostring(result) .. '|detail=' .. tostring(detail)) end
    end
end

local function beginOwned(merchant)
    if ownedReceipt or not merchant then return false end
    ownedContext = {windowArgs={Trade=merchant},barterState={buying={},selling={}}}
    touchMerchantGold(merchant, 'owned-trade')
    return true
end

local function canHaggleOwned()
    local merchant = ownedContext and ownedContext.windowArgs.Trade
    if not merchant or not merchant:isValid() or not NPC.objectIsInstance(merchant) or not hasHaggling() then
        return false
    end
    local _, locked = merchantMemoryStatus(merchant)
    return not locked
end

-- Keep the editable basket and final counter inside this script: values
-- crossing OpenMW interfaces are read-only to the receiving caller.
local function quoteOwned(buying, selling, adjust)
    if not ownedContext or ownedReceipt then return nil end
    local state = ownedContext.barterState
    state.buying, state.selling = buying, selling
    local baseline = syncBaseOffer(state, ownedContext.windowArgs.Trade)
    if adjust and canHaggleOwned() then
        state.currentBalance = state.currentBalance + adjust
    end
    return state.currentBalance, baseline
end

local function submitOwned(token)
    if not ownedContext or ownedReceipt then return nil end
    local state, merchant = ownedContext.barterState, ownedContext.windowArgs.Trade
    -- The buyback timer keeps running while a live menu is open. Snapshot
    -- the current allowance for the GLOBAL recheck before dispatch.
    local buying={}
    for key,entry in pairs(state.buying) do
        if not entry.item:isValid() then return nil end
        buying[key]={item=entry.item,count=entry.count,buyback=merchantAcquiredCount(merchant,entry.item.recordId)}
    end
    local theft=I.RequiemTheft and I.RequiemTheft.getStolenItems()
    local confiscateOnly=false
    for _,entry in pairs(state.selling) do
        if not entry.item:isValid() then return nil end
        local victims=theft and theft[entry.item.recordId]
        if victims and (victims[merchant.recordId] or 0)>0 then confiscateOnly=true end
    end
    if not confiscateOnly then
        local handled, accepted = resolveIEHaggle(merchant, state.currentBalance, state.currentMerchantOffer)
        if not handled or not accepted then return nil end
    end
    ownedReceipt = token
    ownedAwaitingFunds = not confiscateOnly and state.currentBalance > Actor.getBarterGold(merchant)
    return {token=token, player=self.object, merchant=merchant, buying=buying,
        selling=state.selling, balance=state.currentBalance, perks=speechcraftPerks(), confiscateOnly=confiscateOnly,
        needsFundsConsent=ownedAwaitingFunds}
end

local function resolveOwnedFunds(token,accepted)
    if ownedReceipt~=token or not ownedAwaitingFunds then return false end
    ownedAwaitingFunds=nil
    if not accepted then
        ownedReceipt,pendingTradeXp,pendingFencedStolen,pendingMerchantInventory=nil,nil,nil,nil
    end
    return true
end

local function finishOwned(result)
    if not ownedReceipt or ownedAwaitingFunds or result.token ~= ownedReceipt then return end
    if result.ok then
        finalizeTradeXp()
        finalizeMerchantInventoryUpdate()
    end
    ownedReceipt, ownedContext, pendingTradeXp, pendingMerchantInventory, ownedAwaitingFunds = nil, nil, nil, nil, nil
end

local function onSave()
    -- A question that has not dispatched a transaction is transient. Loading
    -- must never accept it or recover it as an already submitted exchange.
    local receipt=ownedReceipt
    if ownedAwaitingFunds then receipt=nil end
    return { merchantMemory=merchantMemory, ownedReceipt=receipt,
        tradeXp=receipt and pendingTradeXp, stock=receipt and pendingMerchantInventory }
end

local function onLoad(data)
    ownedAwaitingFunds=nil
    ownedContext = nil
    ownedReceipt = data and data.ownedReceipt
    pendingTradeXp = ownedReceipt and data.tradeXp
    pendingFencedStolen = nil
    pendingMerchantInventory = ownedReceipt and data.stock
    investmentRequestKey = nil
    goldTouchSessionKey = nil
    merchantGoldStatus = {}
    investmentPerkBridgeState = nil
    investmentTopicKnown = false
    merchantMemory = (type(data) == 'table' and type(data.merchantMemory) == 'table') and data.merchantMemory or {}
    if requiemDebugEnabled() then print(HAGGLE_PREFIX .. 'LOAD|merchantMemoryEntries=' .. tostring((function()
        local n = 0
        for _ in pairs(merchantMemory) do n = n + 1 end
        return n
    end)())) end
end

local function onInit()
    ownedContext, ownedReceipt, ownedAwaitingFunds = nil, nil, nil
    pendingTradeXp = nil
    pendingFencedStolen = nil
    pendingMerchantInventory = nil
    investmentRequestKey = nil
    goldTouchSessionKey = nil
    merchantGoldStatus = {}
    investmentPerkBridgeState = nil
    investmentTopicKnown = false
    merchantMemory = {}
end

return {
    interfaceName = 'RequiemEconomyTrade',
    interface = {
        version = 10,
        beginOwned = beginOwned,
        canHaggleOwned = canHaggleOwned,
        quoteOwned = quoteOwned,
        submitOwned = submitOwned,
        resolveOwnedFunds = resolveOwnedFunds,
        quoteItem = function(merchant,item,count,buying)
            local factor,_,_,_,perks,opposite,barter = tradeFactor(merchant)
            return priceFor(baseValue(item,count),factor,buying,perks,opposite,barter)
        end,
        getOwnedPerks = speechcraftPerks,
        closeOwned = function()
            if ownedAwaitingFunds then resolveOwnedFunds(ownedReceipt,false) end
            if not ownedReceipt then ownedContext=nil end
        end,
        resolveHaggle = resolveIEHaggle,
        getMerchantAcquiredCount = merchantAcquiredCount,
        quoteSpellPurchase = quoteSpellPurchase,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = function()
            ready()
            ensureInvestmentTopicKnown()
            syncInvestmentPerkBridge()
            syncBackendFallback()
            hookLiveBarterControls()
            syncMerchantGoldFallback()
        end,
    },
    eventHandlers = {
        RequiemTradeResult = finishOwned,
        RequiemEconomyTradeTestSetup = testSetup,
        RequiemMerchantGold_Status = onMerchantGoldStatus,
        DialogueResponse = onDialogueResponseForInvestment,
        -- Inventory Extender emits this only after the barter actually
        -- finalizes. Its own Mercantile_Success event is suppressed by the
        -- retired Mercantile->Speechcraft skill mapping; Requiem awards XP here.
        IE_BarterFinalized = function()
            finalizeTradeXp()
            finalizeFencedStolenCleanup()
            finalizeMerchantInventoryUpdate()
        end,
    },
}
