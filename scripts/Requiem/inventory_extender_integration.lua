-- Morrowind Requiem v0.96z81dg
-- Inventory Extender player-facing integration.
--
-- Keeps Inventory Extender's own UI/theme intact while replacing two values
-- that vanilla/OpenMW cannot know about:
--   * the encumbrance bar's physical-current / effective-maximum weight
--   * refresh triggers for current-player Requiem weapon damage display
--
-- Weapon tooltip and Damage-cell math live in combat.lua so there is only one
-- source of truth for normalized combat damage.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local magicIcons=require('scripts.Requiem.magic_icons')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local armorWeightModel = require('scripts.Requiem.armor_weight')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local balance = require('scripts.Requiem.balance_config')
local channelScrollRules = require('scripts.Requiem.channel_scroll_rules')
local upgradeCache = require('scripts.Requiem.smithing_upgrade_cache')
local ingredientDb = require('scripts.Requiem.ingredient_database')
local consumableDb = require('scripts.Requiem.consumable_database')
local foodEffectsData = require('scripts.Requiem.food_effects_data')
local racial = require('scripts.Requiem.racial_traits')
local craftingRecipes = require('scripts.Requiem.crafting_recipe_data')
local smithingCommon = require('scripts.Requiem.smithing_perk_common')
local smithingUpgradeRules = require('scripts.Requiem.smithing_upgrade_rules')
local daedraEquipment = require('scripts.Requiem.daedra_equipment_rules')
local guildFences = require('scripts.Requiem.guild_fence_rules')
local equipmentCompatibility = require('scripts.Requiem.equipment_compatibility_rules')
local enchantmentPresentation = require('scripts.Requiem.inventory_enchantment_presentation')

local l10n = core.l10n('Requiem')
local temperCfg = (((balance.perks or {}).smithing or {}).tempering or {})
local foodCfg = balance.cooking or {}
local equipmentDebugCfg = balance.developerEquipmentTooltip or {}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local craftRecipeByResult = {}
for _, recipe in ipairs(craftingRecipes.smithing or {}) do
    local id = lower(recipe.result)
    if id ~= '' then craftRecipeByResult[id] = recipe end
end

local Actor = types.Actor
local Item = types.Item

local UPDATE_INTERVAL = 0.10
local EPSILON = 0.01

local accumulatedDt = 0.0
local wrappedUpdateFns = setmetatable({}, { __mode = 'k' })
local lastInfoBar = nil
local lastWeightSignature = nil
local lastTableSignature = nil
local integrationLogPrinted = false
local tooltipIntegrationRegistered = false
local ingredientCategoriesRegistered = false
local commerceBarterFilterInstalled = setmetatable({}, { __mode = 'k' })
local commerceTradeBarterFilterInstalled = setmetatable({}, { __mode = 'k' })
local lastCommercePerkSignature = nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function round1(value)
    return math.floor(number(value, 0.0) * 10.0 + 0.5) / 10.0
end

local function round2(value)
    return math.floor(number(value, 0.0) * 100.0 + 0.5) / 100.0
end

local function formatWeight(value)
    value = round1(value)
    if math.abs(value - math.floor(value + 0.5)) < 0.001 then
        return tostring(math.floor(value + 0.5))
    end
    return string.format('%.1f', value)
end

local function getRawPhysicalInventoryWeight()
    local inventory = Actor.inventory(self)
    if not inventory then
        return 0.0
    end

    local total = 0.0
    for _, item in ipairs(inventory:getAll()) do
        if Item.isCarriable(item) then
            local okRecord, record = pcall(item.type.record, item)
            if okRecord and record then
                total = total
                    + math.max(0.0, number(record.weight, 0.0))
                    * math.max(0.0, number(item.count, 1.0))
            end
        end
    end
    return total
end

local function getEffectiveInventoryWeight()
    local rawPhysicalWeight = getRawPhysicalInventoryWeight()
    local armorTotals = armorWeightModel.getInventoryTotals(self)
    local armorCorrection = number(armorTotals.totalCorrection, 0.0)
    return math.max(0.0, rawPhysicalWeight - armorCorrection),
        rawPhysicalWeight, armorCorrection
end

local function getEffectivePhysicalCapacity(effectiveWeight)
    local nativeCapacity = number(Actor.getCapacity(self), 0.0)
    local effectiveEncumbrance = number(Actor.getEncumbrance(self), effectiveWeight)

    -- v0.62b: RequiemDerivedAttributes is the authoritative source of the
    -- player carry cap. Do NOT reconstruct the cap from Feather/Encumbrance:
    -- OpenMW clamps encumbrance at zero, so a +50 Feather-style correction on
    -- a character carrying only 25 weight would falsely display +25 capacity.
    local derivedApi = I.RequiemDerivedAttributes
    if derivedApi and derivedApi.getBreakdown then
        local ok, breakdown = pcall(derivedApi.getBreakdown)
        local strength = ok and breakdown and breakdown.strength or nil
        local target = strength and tonumber(strength.carryCapacity) or nil
        if target ~= nil then
            return math.max(0.0, target), nativeCapacity, effectiveEncumbrance
        end
    end

    -- Compatibility fallback for the very first frames before the derived
    -- interface is available. This is only a fallback; it is not authoritative.
    return math.max(
        0.0,
        effectiveWeight + nativeCapacity - effectiveEncumbrance
    ), nativeCapacity, effectiveEncumbrance
end

local function asLayout(value)
    if not value then
        return nil
    end
    return value.layout or value
end

local function findNamed(content, name)
    if not content then
        return nil
    end
    for _, child in ipairs(content) do
        local layout = asLayout(child)
        if layout and layout.name == name then
            return layout, child
        end
    end
    return nil
end

local function patchEncumbranceLayout(layout)
    layout = asLayout(layout)
    if not layout or layout.name ~= 'encumbrance' then
        return layout
    end

    local effectiveWeight = getEffectiveInventoryWeight()
    local effectiveCapacity =
        getEffectivePhysicalCapacity(effectiveWeight)

    local bar = findNamed(layout.content, 'value')
    if not bar or not bar.content then
        return layout
    end

    local percentage = 1.0
    if effectiveCapacity > 0.0001 then
        percentage = math.max(
            0.0,
            math.min(effectiveWeight / effectiveCapacity, 1.0)
        )
    end

    local fill = asLayout(bar.content[1])
    if fill and fill.props then
        fill.props.relativeSize = util.vector2(percentage, 1)
    end

    local text = asLayout(bar.content[2])
    if text and text.props then
        text.props.text =
            formatWeight(effectiveWeight)
            .. ' / '
            .. formatWeight(effectiveCapacity)
    end

    return layout
end

local function wrapEncumbranceUpdater(infoBar)
    if not infoBar or not infoBar.layout or not infoBar.layout.content then
        return false
    end

    local found = false

    for _, child in ipairs(infoBar.layout.content) do
        local layout = asLayout(child)
        if layout and layout.name == 'encumbrance' then
            found = true
            layout.userData = layout.userData or {}

            local currentUpdate = layout.userData.update
            if currentUpdate
                and not wrappedUpdateFns[currentUpdate]
            then
                local originalUpdate = currentUpdate

                local wrapper = function(currentLayout, ctx)
                    local updated = originalUpdate(currentLayout, ctx)
                    return patchEncumbranceLayout(updated)
                end

                wrappedUpdateFns[wrapper] = true
                layout.userData.update = wrapper

                -- Re-run all info-bar producers once so the current visible bar
                -- is patched immediately instead of waiting for the next IE UI
                -- update.
                if infoBar.layout.userData
                    and infoBar.layout.userData.updateAll
                then
                    infoBar.layout.userData.updateAll()
                end
            else
                patchEncumbranceLayout(layout)
            end
        end
    end

    return found
end

local function protectedTemperedDisplayName(item)
    if not item then return nil end
    local entry = upgradeCache.entry(item)
    local tierIndex = tonumber(entry and entry.tier) or 0
    if tierIndex <= 0 or not (entry.preserveRecordId == true or entry.artifact == true) then return nil end
    local tier = (temperCfg.tiers or {})[tierIndex]
    if not tier or not tier.shortNameKey then return nil end
    local okRec, rec = pcall(item.type.record, item)
    if not okRec or not rec then return nil end
    return tostring(rec.name or item.recordId or '?') .. ' [' .. l10n(tier.shortNameKey) .. ']'
end

local function patchInventoryRowTemperingName(row)
    if not row or not row.item then return row end
    local name = protectedTemperedDisplayName(row.item)
    if not name then return row end
    -- Inventory Extender's Name column is backed by row.Name. Keep a few
    -- common derived fields in sync when present for filtering/sorting.
    row.Name = name
    if row.Name_Lower ~= nil then row.Name_Lower = string.lower(name) end
    if row.SearchName ~= nil then row.SearchName = name end
    return row
end

local isInventoryExtenderEquipped

local function rowCount(row)
    if not row then return 1 end
    if row.getCount then
        local ok, value = pcall(row.getCount)
        if ok then return math.max(1, number(value, 1)) end
    end
    if row.item and row.item.count then
        return math.max(1, number(row.item.count, 1))
    end
    return 1
end

local function resolvedRowWeight(row, total)
    if not row or not row.item then
        return nil, false
    end

    local count = rowCount(row)

    if types.Weapon.objectIsInstance(row.item)
        or (types.Clothing and types.Clothing.objectIsInstance(row.item))
        or require('scripts.Requiem.clothing_categories').forId(row.item.recordId) == 'Headwear' then
        local raw = math.max(0.0, number(equipmentStats.getLogicalWeight(row.item), 0.0))
        return round2(total and raw * count or raw), true
    end

    if types.Armor.objectIsInstance(row.item) then
        local raw = math.max(0.0, number(equipmentStats.getLogicalWeight(row.item), 0.0))
        local first = raw
        if isInventoryExtenderEquipped and isInventoryExtenderEquipped(row.item) then
            local b = armorWeightModel.getItemBreakdown(self, row.item, false)
            first = math.max(0.0, number(b.effectiveWeight, raw))
        elseif armorWeightModel.isEquipped(self, row.item) then
            -- createData() can be called before Inventory Extender exposes its
            -- context. Preserve the already-stable Requiem equipped predicate.
            local b = armorWeightModel.getItemBreakdown(self, row.item, false)
            first = math.max(0.0, number(b.effectiveWeight, raw))
        end
        return round2(total and first + raw * math.max(0, count - 1) or first), true
    end

    return nil, false
end

local function patchInventoryRowWeight(row)
    if not row or not row.item then return row end
    local weight, handled = resolvedRowWeight(row, false)
    if not handled then return row end
    local totalWeight = resolvedRowWeight(row, true)
    row.Weight = weight
    row.Weight_Total = totalWeight
    return row
end

local function resolvedRowValue(row, total)
    if not row or not row.item then return nil, false end
    if not types.Weapon.objectIsInstance(row.item) and not types.Armor.objectIsInstance(row.item)
        and not (types.Clothing and types.Clothing.objectIsInstance(row.item)) then
        return nil, false
    end
    local value = math.max(0.0, number(equipmentStats.getRequiemValue(row.item), 0.0))
    local count = rowCount(row)
    return total and value * count or value, true
end

local function patchInventoryRowValue(row)
    if not row or not row.item then return row end
    local value, handled = resolvedRowValue(row, false)
    if not handled then return row end
    local totalValue = resolvedRowValue(row, true)
    -- Inventory Extender uses the same column-key convention as Weight.
    -- Harmless on themes/tables that omit these fields.
    row.Value = value
    row.Value_Total = totalValue
    return row
end

local function patchInventoryData(data)
    if type(data) ~= 'table' then
        return data
    end
    for _, row in ipairs(data) do
        patchInventoryRowTemperingName(row)
        patchInventoryRowWeight(row)
        patchInventoryRowValue(row)
    end
    return data
end


-- v0.93b Speechcraft commerce bridge for Inventory Extender.
-- Inventory-side: Merchant lets the player offer any legal category.
-- Trade-side: we preserve the merchant's normal stock filter and expose only
-- unsupported goods that are currently being sold by the player or were
-- previously acquired from the player while Merchant was active. This avoids
-- revealing the NPC's unrelated personal/quest inventory.
local function speechcraftCommerceStatus()
    local out = { merchant = false, fencing = false }
    local perks = I.RequiemPerks
    if not perks then return out end
    if type(perks.getSpeechcraftStatus) == 'function' then
        local ok, value = pcall(perks.getSpeechcraftStatus)
        if ok and type(value) == 'table' then
            out.merchant = value.merchant == true
            out.fencing = value.fencing == true
            return out
        end
    end
    if type(perks.hasPerk) == 'function' then
        local okM, m = pcall(perks.hasPerk, 'requiem.speechcraft.merchant')
        local okF, f = pcall(perks.hasPerk, 'requiem.speechcraft.fencing')
        if okM then out.merchant = m == true end
        if okF then out.fencing = f == true end
    end
    return out
end

local function hasStolenLedgerEntry(ctx, recordId)
    if not ctx or not ctx.stolenItems or not recordId then return false end
    local victims = ctx.stolenItems[recordId]
    if type(victims) ~= 'table' then return false end
    for _, count in pairs(victims) do
        if number(count, 0) > 0 then return true end
    end
    return false
end

local function ordinaryNpcMerchant(ctx)
    local merchant = ctx and ctx.windowArgs and ctx.windowArgs.Trade
    if merchant and types.NPC and types.NPC.objectIsInstance(merchant) then
        return merchant
    end
    return nil
end

local function merchantStructuralSellFilter(row, ctx)
    if not row or not row.item or row.isBartered then return nil end
    if not ordinaryNpcMerchant(ctx) then return nil end

    local ieHelpers = I.InventoryExtender and I.InventoryExtender.Helpers
    if ieHelpers and type(ieHelpers.isGold) == 'function' then
        local okGold, isGold = pcall(ieHelpers.isGold, row.item)
        if okGold and isGold then return false end
    end

    local record = row.itemRecord
    if not record then
        local okRec, rec = pcall(row.item.type.record, row.item)
        if okRec then record = rec end
    end
    if record and record.isKey then return false end

    local state = ctx and ctx.barterState
    if type(state) ~= 'table' then return false end
    local selling = type(state.selling) == 'table' and state.selling or {}
    local sold = selling[row.item.id] and number(selling[row.item.id].count, 0) or 0
    local available = 0
    if type(row.getCount) == 'function' then
        local okCount, value = pcall(row.getCount)
        if okCount then available = number(value, 0) end
    elseif row.item.count then
        available = number(row.item.count, 0)
    end
    return available > sold
end

local function rowRecordId(row)
    if not row or not row.item then return '' end
    local recordId = tostring(row.item.recordId or '')
    if recordId ~= '' then return recordId end
    local record = row.itemRecord
    if not record then
        local ok, rec = pcall(row.item.type.record, row.item)
        if ok then record = rec end
    end
    return record and tostring(record.id or '') or ''
end

local function merchantAcquiredCount(ctx, row)
    local api = I.RequiemEconomyTrade
    if not api or type(api.getMerchantAcquiredCount) ~= 'function' then return 0 end
    local merchant = ordinaryNpcMerchant(ctx)
    if not merchant then return 0 end
    local recordId = rowRecordId(row)
    if recordId == '' then return 0 end
    local ok, count = pcall(api.getMerchantAcquiredCount, merchant, recordId)
    if not ok then return 0 end
    return math.max(0, math.floor(number(count, 0)))
end

local function merchantTradeStructuralFilter(row, window)
    if not row or not row.item or not window then return nil end
    local ctx = window.ctx
    if not ordinaryNpcMerchant(ctx) then return nil end

    local ieHelpers = I.InventoryExtender and I.InventoryExtender.Helpers
    if ieHelpers and type(ieHelpers.isGold) == 'function' then
        local okGold, isGold = pcall(ieHelpers.isGold, row.item)
        if okGold and isGold then return false end
    end
    local record = row.itemRecord
    if not record then
        local okRec, rec = pcall(row.item.type.record, row.item)
        if okRec then record = rec end
    end
    if record and record.isKey then return false end

    -- Never let Merchant expose gear the NPC is actually wearing/wielding.
    if window.target and window.target.type and type(window.target.type.hasEquipped) == 'function' then
        local okEquipped, equipped = pcall(window.target.type.hasEquipped, window.target, row.item)
        if okEquipped and equipped then return false end
    end

    local state = ctx and ctx.barterState
    if type(state) ~= 'table' then return false end
    if row.isBartered then
        local selling = type(state.selling) == 'table' and state.selling or {}
        local entry = selling[row.item.id]
        return entry ~= nil and number(entry.count, 0) > 0
    end

    if merchantAcquiredCount(ctx, row) <= 0 then return nil end
    local buying = type(state.buying) == 'table' and state.buying or {}
    local buyingCount = buying[row.item.id] and number(buying[row.item.id].count, 0) or 0
    local available = 0
    if type(row.getCount) == 'function' then
        local okCount, value = pcall(row.getCount)
        if okCount then available = number(value, 0) end
    else
        available = number(row.item.count, 0)
    end
    return available > buyingCount
end

local function ensureCommerceBarterFilter(window)
    if not window or window.type ~= 'Inventory'
        or not window.itemTable or not window.itemTable.layout
        or not window.itemTable.layout.userData
        or type(window.itemTable.layout.userData.getState) ~= 'function'
        or type(window.itemTable.layout.userData.setFilter) ~= 'function'
    then
        return false
    end

    local okState, state = pcall(window.itemTable.layout.userData.getState)
    if not okState or type(state) ~= 'table' or type(state.filters) ~= 'table' then
        return false
    end
    local current = state.filters.barterFilter
    if type(current) ~= 'function' then return false end
    if commerceBarterFilterInstalled[current] then return true end

    local original = current
    local wrapper = function(row)
        -- Intrinsic no-sale applies before humanoid-only commerce perks and
        -- also to creature merchants. Bought rows remain removable normally.
        if I.UI.getMode() == 'Barter' and row and not row.isBartered
            and daedraEquipment.isCursed(row.item) then return false end
        local okOriginal, normal = pcall(original, row)
        normal = okOriginal and normal == true or false

        if I.UI.getMode() ~= 'Barter' or not row or row.isBartered then
            return normal
        end

        local ctx = window.ctx
        local merchant = ordinaryNpcMerchant(ctx)
        if not merchant then
            -- Creature merchants and unusual barter targets keep IE's native
            -- rules; Requiem's social commerce perks are humanoid-only.
            return normal
        end

        local perks = speechcraftCommerceStatus()
        local stolen = hasStolenLedgerEntry(ctx, row.item and row.item.recordId)
        local fence=guildFences.profile(merchant)~=nil
        if fence and not guildFences.authorized(self,merchant) then return false end

        -- Fencing is the permission gate for stolen goods. IE's stolen ledger is
        -- record-based, so mixed legitimate/stolen copies of one record follow
        -- the same conservative rule IE uses for its stolen badge.
        if stolen and not perks.fencing and not fence then
            return false
        end

        if perks.merchant or fence then
            -- Ignore only the merchant's servicesOffered category restriction.
            -- Gold, keys, empty rows, barter counts, bound-item handling, funds,
            -- and all finalization checks remain owned by Inventory Extender.
            local structural = merchantStructuralSellFilter(row, ctx)
            if structural ~= nil then return structural end
        end

        return normal
    end

    commerceBarterFilterInstalled[wrapper] = true
    window.itemTable.layout.userData.setFilter('barterFilter', wrapper)
    if window.itemTable.layout.userData.refresh then
        pcall(window.itemTable.layout.userData.refresh)
    end
    if requiemDebugEnabled() then print('[Requiem:CommerceIE] FILTER_INSTALLED|v0.93b|Merchant=any_legal_player_goods|Fencing=stolen_goods|original_owner_check=PRESERVED|cursed_no_sale=all_merchants') end
    return true
end

local function ensureCommerceTradeBarterFilter(window)
    if not window or window.type ~= 'Trade'
        or not window.itemTable or not window.itemTable.layout
        or not window.itemTable.layout.userData
        or type(window.itemTable.layout.userData.getState) ~= 'function'
        or type(window.itemTable.layout.userData.setFilter) ~= 'function'
    then
        return false
    end

    local okState, state = pcall(window.itemTable.layout.userData.getState)
    if not okState or type(state) ~= 'table' or type(state.filters) ~= 'table' then
        return false
    end
    local current = state.filters.barterFilter
    if type(current) ~= 'function' then return false end
    if commerceTradeBarterFilterInstalled[current] then return true end

    local original = current
    local wrapper = function(row)
        local okOriginal, normal = pcall(original, row)
        normal = okOriginal and normal == true or false
        if normal then return true end

        if I.UI.getMode() ~= 'Barter' or not row then return false end
        local ctx = window.ctx
        local merchant = ordinaryNpcMerchant(ctx)
        if not merchant then return false end
        local perks = speechcraftCommerceStatus()
        if not perks.merchant then return false end

        local structural = merchantTradeStructuralFilter(row, window)
        if structural ~= nil then return structural end
        return false
    end

    commerceTradeBarterFilterInstalled[wrapper] = true
    window.itemTable.layout.userData.setFilter('barterFilter', wrapper)
    if window.itemTable.layout.userData.refresh then
        pcall(window.itemTable.layout.userData.refresh)
    end
    if requiemDebugEnabled() then print('[Requiem:CommerceIE] TRADE_FILTER_INSTALLED|v0.93b|Merchant=current_or_player_sold_goods_only|equipped=PRESERVED_HIDDEN|personal_hidden_stock=PRESERVED') end
    return true
end

local function refreshCommerceFilterForPerkChange(window, tradeWindow)
    local status = speechcraftCommerceStatus()
    local signature = tostring(status.merchant) .. '|' .. tostring(status.fencing)
    if signature == lastCommercePerkSignature then return end
    lastCommercePerkSignature = signature
    for _, w in ipairs({ window, tradeWindow }) do
        if w and w.itemTable and w.itemTable.layout
            and w.itemTable.layout.userData and w.itemTable.layout.userData.refresh then
            pcall(w.itemTable.layout.userData.refresh)
        end
    end
    if requiemDebugEnabled() then print('[Requiem:CommerceIE] PERKS|merchant=' .. tostring(status.merchant)
        .. '|fencing=' .. tostring(status.fencing)) end
end

isInventoryExtenderEquipped = function(item)
    if not item or not I.InventoryExtender then
        return false
    end

    local ctx = I.InventoryExtender.getContext
        and I.InventoryExtender.getContext() or nil
    local overrides = ctx and ctx.overrides and ctx.overrides.equipped or nil

    if I.InventoryExtender.Helpers
        and I.InventoryExtender.Helpers.isItemEquipped
    then
        local ok, equipped = pcall(
            I.InventoryExtender.Helpers.isItemEquipped,
            item,
            self,
            overrides
        )
        if ok then
            return equipped == true
        end
    end

    return armorWeightModel.isEquipped(self, item)
end

local function cellWeightValue(row, total)
    if not row then
        return 0.0, false
    end

    local value, handled = resolvedRowWeight(row, total)
    if handled then
        return value, true
    end

    local fallback = total and row.Weight_Total or row.Weight
    return number(fallback, 0.0), false
end

local function formatCellWeight(value)
    value = round2(value)
    if math.abs(value) < 0.005 then
        return '0'
    end
    if math.abs(value - math.floor(value + 0.5)) < 0.001 then
        return tostring(math.floor(value + 0.5))
    end
    if math.abs(value * 10.0 - math.floor(value * 10.0 + 0.5)) < 0.001 then
        return string.format('%.1f', value)
    end
    return string.format('%.2f', value)
end

local function replaceWeightNumber(text, value)
    if type(text) ~= 'string' then
        return text
    end

    local formatted = formatCellWeight(value)
    local prefix, suffix = text:match('^(.-:%s*)[^%s%(]+(.*)$')
    if prefix then
        return prefix .. formatted .. (suffix or '')
    end

    -- Fallback for unusual localization/theme strings: replace the first
    -- numeric token while preserving all surrounding text.
    local replaced, count = text:gsub('%d+[.,]%d+', formatted, 1)
    if count > 0 then
        return replaced
    end
    replaced, count = text:gsub('%d+', formatted, 1)
    if count > 0 then
        return replaced
    end
    return text
end

local function patchTemperedTooltipName(item, layout)
    local display = protectedTemperedDisplayName(item)
    if not display or not layout then return layout end
    local okRec, rec = pcall(item.type.record, item)
    local baseName = okRec and rec and tostring(rec.name or '') or ''
    if baseName == '' then return layout end

    local replaced = false
    local function walk(node)
        if replaced or not node then return end
        local current = asLayout(node)
        if not current then return end
        if current.props and current.props.text == baseName then
            current.props.text = display
            replaced = true
            return
        end
        if current.content then
            for _, child in ipairs(current.content) do
                walk(child)
                if replaced then return end
            end
        end
    end
    walk(layout)
    return layout
end

local MATERIAL_KEYS = {
    basic = 'EquipmentMaterialBasic',
    iron = 'EquipmentMaterialIron',
    netch = 'EquipmentMaterialNetch',
    leather = 'EquipmentMaterialLeather',
    bear = 'EquipmentMaterialBearPelt',
    wolf = 'EquipmentMaterialWolfPelt',
    snowbear = 'EquipmentMaterialSnowBearPelt',
    snowwolf = 'EquipmentMaterialSnowWolfPelt',
    chitin = 'EquipmentMaterialChitin',
    dreugh = 'EquipmentMaterialDreugh',
    bonemold = 'EquipmentMaterialBonemold',
    bone = 'EquipmentMaterialBone',
    silver = 'EquipmentMaterialSilver',
    steel = 'EquipmentMaterialSteel',
    dwemer = 'EquipmentMaterialDwemer',
    nordic = 'EquipmentMaterialNordic',
    orcish = 'EquipmentMaterialOrcish',
    adamantium = 'EquipmentMaterialAdamantium',
    glass = 'EquipmentMaterialGlass',
    stalhrim = 'EquipmentMaterialStalhrim',
    ebony = 'EquipmentMaterialEbony',
    daedric = 'EquipmentMaterialDaedric',
    bound = 'EquipmentMaterialBound',
}

local CLASS_KEYS = {
    lightarmor = 'EquipmentClassLight',
    mediumarmor = 'EquipmentClassMedium',
    heavyarmor = 'EquipmentClassHeavy',
}

local function localizedMaterial(material)
    local key = MATERIAL_KEYS[tostring(material or 'basic')]
    if key then return l10n(key) end
    return tostring(material or 'basic')
end

local function localizedArmorClass(skillId)
    local key = CLASS_KEYS[tostring(skillId or '')]
    return key and l10n(key) or tostring(skillId or '?')
end

local function appendTooltipTextLine(inner, name, text, reference)
    if findNamed(inner, name) then return end
    local line = {
        name = name,
        template = reference and reference.template
            or (I.InventoryExtender and I.InventoryExtender.Templates
                and I.InventoryExtender.Templates.BASE
                and I.InventoryExtender.Templates.BASE.textNormal),
        props = { text = text },
    }
    if inner.add then
        inner:add(line)
    else
        table.insert(inner, line)
    end
end

local function appendTooltipIconLine(inner, name, text, iconPath)
    if findNamed(inner, name) then return end
    local base = I.InventoryExtender and I.InventoryExtender.Templates and I.InventoryExtender.Templates.BASE
    local children = {}
    if type(iconPath) == 'string' and iconPath ~= '' then
        local okIcon, icon = pcall(ui.texture, { path = iconPath })
        if okIcon and icon then
            children[#children + 1] = {
                type = ui.TYPE.Image,
                props = { size = util.vector2(20, 20), resource = icon, propagateEvents = true },
            }
        end
    end
    children[#children + 1] = {
        type = ui.TYPE.Text,
        template = (base and base.textNormal) or I.MWUI.templates.textNormal,
        props = { text = tostring(text or ''), textAlignV = ui.ALIGNMENT.Center, propagateEvents = true },
    }
    local line = {
        name = name,
        type = ui.TYPE.Flex,
        props = { horizontal = true, gap = 6, align = ui.ALIGNMENT.Center },
        content = ui.content(children),
    }
    if inner.add then inner:add(line) else table.insert(inner, line) end
end

local function tooltipInner(layout)
    local okInner, inner = pcall(function()
        return layout.content.padding.content.tooltip.content
    end)
    if not okInner then return nil end
    return inner
end

local function resolvedTooltipWeight(item)
    if not item then return nil end
    if types.Weapon.objectIsInstance(item)
        or (types.Clothing and types.Clothing.objectIsInstance(item))
        or require('scripts.Requiem.clothing_categories').forId(item.recordId) == 'Headwear' then
        return math.max(0.0, number(equipmentStats.getLogicalWeight(item), 0.0))
    end
    if types.Armor.objectIsInstance(item) then
        local raw = math.max(0.0, number(equipmentStats.getLogicalWeight(item), 0.0))
        if isInventoryExtenderEquipped(item) then
            local b = armorWeightModel.getItemBreakdown(self, item, false)
            return math.max(0.0, number(b.effectiveWeight, raw))
        end
        return raw
    end
    return nil
end

local function patchEquipmentTooltipWeight(item, layout)
    local resolvedWeight = resolvedTooltipWeight(item)
    if resolvedWeight == nil then return layout end

    local inner = tooltipInner(layout)
    if not inner then return layout end

    -- Normal tooltip mode: Inventory Extender creates a named `weight` line.
    local weightLine = findNamed(inner, 'weight')
    if weightLine and weightLine.props then
        weightLine.props.text = replaceWeightNumber(
            weightLine.props.text,
            resolvedWeight
        )
        return layout
    end

    -- Condensed mode stores value + weight in the shared `weightValue` row.
    local weightValue = findNamed(inner, 'weightValue')
    if weightValue and weightValue.content then
        local lastImageIndex = nil
        for index, child in ipairs(weightValue.content) do
            local childLayout = asLayout(child)
            if childLayout and childLayout.type == ui.TYPE.Image then
                lastImageIndex = index
            end
        end
        if lastImageIndex then
            local weightText = asLayout(weightValue.content[lastImageIndex + 1])
            if weightText and weightText.props then
                weightText.props.text = ' ' .. formatCellWeight(resolvedWeight)
            end
        end
    end
    return layout
end

local function resolvedTooltipValue(item)
    if not item then return nil end
    if types.Weapon.objectIsInstance(item) or types.Armor.objectIsInstance(item)
        or (types.Clothing and types.Clothing.objectIsInstance(item)) then
        return math.max(0.0, number(equipmentStats.getRequiemValue(item), 0.0))
    end
    return nil
end

local function patchEquipmentTooltipValue(item, layout)
    local resolvedValue = resolvedTooltipValue(item)
    if resolvedValue == nil then return layout end

    local inner = tooltipInner(layout)
    if not inner then return layout end

    local valueLine = findNamed(inner, 'value')
    if valueLine and valueLine.props then
        valueLine.props.text = replaceWeightNumber(valueLine.props.text, resolvedValue)
        return layout
    end

    -- Condensed Inventory Extender mode stores Value then Weight in one row.
    local weightValue = findNamed(inner, 'weightValue')
    if weightValue and weightValue.content then
        for index, child in ipairs(weightValue.content) do
            local childLayout = asLayout(child)
            if childLayout and childLayout.type == ui.TYPE.Image then
                local valueText = asLayout(weightValue.content[index + 1])
                if valueText and valueText.props then
                    valueText.props.text = ' ' .. tostring(math.floor(resolvedValue + 0.5))
                    break
                end
            end
        end
    end
    return layout
end

local function smithingPerkDisplayName(perkId)
    perkId = tostring(perkId or '')
    if perkId == '' then return l10n('EquipmentDebugNotApplicable') end

    local group = smithingCommon.byPerkId and smithingCommon.byPerkId[perkId] or nil
    local nameKey = group and group.nameKey or nil
    if perkId == 'requiem.smithing.legendary' then
        nameKey = 'PerkSmithingLegendaryName'
    end

    local name = nameKey and tostring(l10n(nameKey)) or perkId
    if equipmentDebugCfg.showPerkIds == true and name ~= perkId then
        return name .. ' [' .. perkId .. ']'
    end
    return name
end

local function smithingPerkListDisplay(perkIds)
    local out = {}
    local seen = {}
    for _, perkId in ipairs(perkIds or {}) do
        perkId = tostring(perkId or '')
        if perkId ~= '' and not seen[perkId] then
            seen[perkId] = true
            out[#out + 1] = smithingPerkDisplayName(perkId)
        end
    end
    if #out == 0 then return l10n('EquipmentDebugNotApplicable') end
    return table.concat(out, ' + ')
end

local function equipmentCraftDebug(item, stats)
    local id = lower((stats and stats.recordId) or equipmentStats.recordId(item))
    local recipe = craftRecipeByResult[id]
    if not recipe then
        return false, l10n('EquipmentDebugNotApplicable')
    end

    local group = smithingCommon.byKey and smithingCommon.byKey[tostring(recipe.perkKey or '')] or nil
    local perkId = group and group.perkId or nil
    return true, perkId and smithingPerkDisplayName(perkId) or l10n('EquipmentDebugUnknown')
end

local function equipmentUpgradeDebug(item)
    local ok, rule = pcall(smithingUpgradeRules.resolve, item)
    if not ok or type(rule) ~= 'table' then
        return nil, l10n('EquipmentDebugUnknown')
    end
    if rule.upgradeable ~= true then
        return false, l10n('EquipmentDebugNotApplicable')
    end
    return true, smithingPerkListDisplay(rule.requiredPerks)
end

local function debugBooleanText(value)
    if value == true then return l10n('EquipmentDebugYes') end
    if value == false then return l10n('EquipmentDebugNo') end
    return l10n('EquipmentDebugUnknown')
end

local function patchEquipmentSmithingDebug(item, layout)
    if equipmentDebugCfg.enabled ~= true then return layout end

    local isWeapon = types.Weapon.objectIsInstance(item)
    local isArmor = require('scripts.Requiem.clothing_categories').isArmor(item)
    if not isWeapon and not isArmor then return layout end

    local inner = tooltipInner(layout)
    if not inner then return layout end
    local reference = findNamed(inner, 'requiemEquipmentSource')
        or findNamed(inner, 'requiemEquipmentMaterial')
        or findNamed(inner, 'weight')
        or findNamed(inner, 'weightValue')

    local stats = isWeapon and equipmentStats.getWeaponStats(item)
        or equipmentStats.getArmorStats(item)
    if not stats then return layout end

    local craftable, craftPerk = equipmentCraftDebug(item, stats)
    local upgradeable, upgradePerks = equipmentUpgradeDebug(item)

    appendTooltipTextLine(
        inner,
        'requiemEquipmentDebugCraftable',
        l10n('EquipmentDebugCraftableLabel') .. ': ' .. debugBooleanText(craftable),
        reference
    )
    appendTooltipTextLine(
        inner,
        'requiemEquipmentDebugCraftPerk',
        l10n('EquipmentDebugCraftPerkLabel') .. ': ' .. tostring(craftPerk),
        reference
    )
    appendTooltipTextLine(
        inner,
        'requiemEquipmentDebugUpgradeable',
        l10n('EquipmentDebugUpgradeableLabel') .. ': ' .. debugBooleanText(upgradeable),
        reference
    )
    appendTooltipTextLine(
        inner,
        'requiemEquipmentDebugUpgradePerk',
        l10n('EquipmentDebugUpgradePerkLabel') .. ': ' .. tostring(upgradePerks),
        reference
    )

    return layout
end

local function patchEquipmentTooltipMetadata(item, layout)
    if equipmentDebugCfg.enabled ~= true then
        local inner = tooltipInner(layout)
        if inner then
            local rows = {}
            for _, child in ipairs(inner) do
                local row = asLayout(child)
                local name = row and row.name or ''
                if name ~= 'requiemEquipmentMaterial' and name ~= 'requiemEquipmentSource'
                    and name ~= 'requiemEquipmentRangedClass' and name ~= 'requiemEquipmentClass'
                    and name ~= 'requiemEquipmentFallback'
                    and not tostring(name):match('^requiemEquipmentDebug') then
                    rows[#rows + 1] = child
                end
            end
            layout.content.padding.content.tooltip.content = ui.content(rows)
        end
    end
    if equipmentCompatibility.robeReplacesArmor() and equipmentCompatibility.isRobe(item) then
        local inner = tooltipInner(layout)
        if inner then
            local reference = findNamed(inner, 'weight') or findNamed(inner, 'weightValue')
            appendTooltipTextLine(inner, 'requiemRobeArmorSlots', l10n('RobeReplacesBodyArmor'), reference)
        end
        return layout
    end
    local isWeapon = types.Weapon.objectIsInstance(item)
    local isArmor = require('scripts.Requiem.clothing_categories').isArmor(item)
    if not isWeapon and not isArmor then return layout end

    local inner = tooltipInner(layout)
    if not inner then return layout end
    local reference = findNamed(inner, 'weight') or findNamed(inner, 'weightValue')

    local stats = isWeapon and equipmentStats.getWeaponStats(item)
        or equipmentStats.getArmorStats(item)
    if not stats then return layout end

    if equipmentDebugCfg.enabled == true then
        appendTooltipTextLine(
            inner,
            'requiemEquipmentMaterial',
            l10n('EquipmentMaterialLabel') .. ': ' .. localizedMaterial(stats.material),
            reference
        )
        if stats.source then
            appendTooltipTextLine(
                inner,
                'requiemEquipmentSource',
                l10n('EquipmentSourceLabel') .. ': ' .. tostring(stats.source),
                reference
            )
        end
    end

    if equipmentDebugCfg.enabled == true and isWeapon
        and (stats.rangedClass == 'light' or stats.rangedClass == 'heavy') then
        appendTooltipTextLine(
            inner,
            'requiemEquipmentRangedClass',
            l10n('EquipmentRangedClassLabel') .. ': '
                .. l10n(stats.rangedClass == 'light' and 'EquipmentRangedClassLight' or 'EquipmentRangedClassHeavy'),
            reference
        )
    end

    if isArmor then
        local skillId = stats.armorSkillOverride
        if not skillId and I.Combat and I.Combat.getArmorSkill then
            local ok, value = pcall(I.Combat.getArmorSkill, item)
            if ok then skillId = value end
        end
        -- IE already shows the Combat-provided class in `type` or `weight`.
        if equipmentDebugCfg.enabled == true then
            appendTooltipTextLine(
                inner,
                'requiemEquipmentClass',
                l10n('EquipmentArmorClassLabel') .. ': ' .. localizedArmorClass(skillId),
                reference
            )
        end

        if I.Combat and I.Combat.getRequiemArmorDisplayStats then
            local ok, display = pcall(I.Combat.getRequiemArmorDisplayStats, item, self)
            if ok and display and tonumber(display.armorRating) then
                local rating = round1(display.armorRating)
                local nativeLine = findNamed(inner, 'armor')
                    or findNamed(inner, 'armorRating')
                    or findNamed(inner, 'armorValue')
                if nativeLine and nativeLine.props then
                    nativeLine.props.text = replaceWeightNumber(nativeLine.props.text, rating)
                else
                    appendTooltipTextLine(
                        inner,
                        'requiemEquipmentArmorRating',
                        l10n('EquipmentArmorRatingLabel') .. ': ' .. formatWeight(rating),
                        reference
                    )
                end
            end
        end
    end

    if equipmentDebugCfg.enabled == true and not stats.known then
        appendTooltipTextLine(
            inner,
            'requiemEquipmentFallback',
            l10n('EquipmentDatabaseLabel') .. ': ' .. l10n('EquipmentDatabaseFallback'),
            reference
        )
    end

    return layout
end

local function makeTooltipIconLine(name, text, iconPath)
    local base = I.InventoryExtender and I.InventoryExtender.Templates and I.InventoryExtender.Templates.BASE
    local children = {}
    if type(iconPath) == 'string' and iconPath ~= '' then
        local okIcon, icon = pcall(ui.texture, { path = iconPath })
        if okIcon and icon then
            children[#children + 1] = {
                type = ui.TYPE.Image,
                props = { size = util.vector2(20, 20), resource = icon, propagateEvents = true },
            }
        end
    end
    children[#children + 1] = {
        type = ui.TYPE.Text,
        template = (base and base.textNormal) or I.MWUI.templates.textNormal,
        props = { text = tostring(text or ''), textAlignV = ui.ALIGNMENT.Center, propagateEvents = true },
    }
    return {
        name = name,
        type = ui.TYPE.Flex,
        props = { horizontal = true, gap = 6, align = ui.ALIGNMENT.Center },
        content = ui.content(children),
    }
end

local FOOD_RAW_COLOR = util.color.rgb(0.8, 0.3, 0.3)
local FOOD_HUNGER_COLOR = util.color.rgb(0.9, 0.7, 0.4)

local function makeTooltipTextLine(name, text, color)
    local base = I.InventoryExtender and I.InventoryExtender.Templates and I.InventoryExtender.Templates.BASE
    return {
        name = name,
        type = ui.TYPE.Text,
        template = (base and base.textNormal) or I.MWUI.templates.textNormal,
        props = { text = tostring(text or ''), textColor = color, propagateEvents = true },
    }
end

local function layoutText(layout)
    layout = asLayout(layout)
    if not layout then return '' end
    local out = {}
    if layout.props and layout.props.text ~= nil then
        out[#out + 1] = tostring(layout.props.text)
    end
    if layout.content then
        for _, child in ipairs(layout.content) do
            local text = layoutText(child)
            if text ~= '' then out[#out + 1] = text end
        end
    end
    return table.concat(out, ' ')
end

local function vanillaIngredientEffectNames(item)
    local names = {}
    local okRecord, record = pcall(item.type.record, item)
    if not okRecord or not record or not record.effects then return names end
    local okIter = pcall(function()
        for _, entry in ipairs(record.effects) do
            local effectId = nil
            pcall(function() effectId = entry.id end)
            if effectId == nil then pcall(function() effectId = entry.effectId end) end
            if effectId == nil then pcall(function() effectId = entry.effect.id end) end
            if effectId ~= nil then
                local okMagic, magic = pcall(function() return core.magic.effects.records[effectId] end)
                local name = okMagic and magic and magic.name or nil
                if type(name) == 'string' and name ~= '' then
                    names[#names + 1] = string.lower(name)
                end
            end
        end
    end)
    if not okIter then return {} end
    return names
end

local function isVanillaIngredientEffectLayout(child, vanillaNames)
    local layout = asLayout(child)
    if not layout then return false end
    local name = string.lower(tostring(layout.name or ''))
    -- Inventory Extender versions have used both a single effects container and
    -- numbered/named effect rows. For an ingredient tooltip, any pre-existing
    -- row whose layout name explicitly identifies it as an effect is native IE
    -- alchemy information and must be replaced by Requiem knowledge.
    if name ~= '' and string.find(name, 'effect', 1, true) then return true end

    local text = string.lower(layoutText(layout))
    if text == '' then return false end
    for _, effectName in ipairs(vanillaNames or {}) do
        if effectName ~= '' and string.find(text, effectName, 1, true) then
            return true
        end
    end
    return false
end

local function foodDurationSeconds(row)
    local key = string.lower(tostring(row and row.duration or 'raw'))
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

local function foodEffectIcon(effectId)
    local ok, rec = pcall(function() return core.magic.effects.records[effectId] end)
    if ok then return magicIcons.effect(rec) end
    return nil
end

local function foodTooltipLine(category, duration)
    local pure = ((balance.pureBonuses or {}).effects or {})
    if category == 'meat' then
        local effectId = pure.carryWeight and pure.carryWeight.id or 'requiem_carry_weight'
        return l10n('FoodTooltipMeat', {
            magnitude=tostring(math.floor(number(foodCfg.meatCarryWeightBonus,15)+0.5)),
            duration=tostring(duration),
        }), foodEffectIcon(effectId)
    elseif category == 'insect' then
        if foodMagickaBlocked() then
            return l10n('FoodTooltipInsectAtronach'), foodEffectIcon('stuntedmagicka') or foodEffectIcon('restoremagicka')
        end
        return l10n('FoodTooltipInsect', {
            magnitude=tostring(number(foodCfg.insectMagickaRegenPerSecond,1)),
            duration=tostring(duration),
        }), foodEffectIcon('restoremagicka')
    elseif category == 'flour' then
        return l10n('FoodTooltipFlour', {
            magnitude=tostring(number(foodCfg.flourStaminaRegenPerSecond,1)),
            duration=tostring(duration),
        }), foodEffectIcon('restorefatigue')
    elseif category == 'vegan' then
        return l10n('FoodTooltipVegan', {
            magnitude=tostring(math.floor(number(foodCfg.veganDiseaseResistancePercent,40)+0.5)),
            duration=tostring(duration),
        }), foodEffectIcon('resistcommondisease')
    elseif category == 'sweets' then
        if foodMagickaBlocked() then
            return l10n('FoodTooltipSweetsAtronach', {
                stamina=tostring(math.floor(number(foodCfg.sweetsStaminaRestore,50)+0.5)),
            }), foodEffectIcon('restorefatigue')
        end
        return l10n('FoodTooltipSweets', {
            magicka=tostring(math.floor(number(foodCfg.sweetsMagickaRestore,50)+0.5)),
            stamina=tostring(math.floor(number(foodCfg.sweetsStaminaRestore,50)+0.5)),
        }), foodEffectIcon('restoremagicka')
    end
    return tostring(category), nil
end


local function rawMeatSafeForCurrentRace()
    if not types.NPC.objectIsInstance(self) then return false end
    local ok, record = pcall(types.NPC.record, self)
    if not ok or not record then return false end
    local race = racial.normalizeRace(record.race)
    return (((foodCfg.foodPoisoning or {}).immuneRaces or {})[race] == true)
end

local function sunsDuskCompatActive()
    local compat = I.RequiemSunsDuskCompat
    if not compat or type(compat.isActive) ~= 'function' then return false end
    local ok, yes = pcall(compat.isActive)
    return ok and yes == true
end

local function sunsDuskHungerRestore(recordId)
    if not sunsDuskCompatActive() then return nil end
    local compat = I.RequiemSunsDuskCompat
    if not compat or type(compat.getHungerRestore) ~= 'function' then return nil end
    local ok, value = pcall(compat.getHungerRestore, recordId)
    if not ok then return nil end
    return tonumber(value)
end

local function isSunsDuskPureHungerRow(child)
    if not sunsDuskCompatActive() then return false end
    local text = string.lower((layoutText(child) or ''):gsub('^%s+', ''):gsub('%s+$', ''))
    return text ~= ''
        and string.find(text, 'restores ', 1, true) == 1
        and string.find(text, ' hunger', 1, true) ~= nil
        and string.find(text, ' thirst', 1, true) == nil
        and string.find(text, ' tiredness', 1, true) == nil
end

local function isSunsDuskFoodTooltipRow(child)
    if not sunsDuskCompatActive() then return false end
    local text = string.lower((layoutText(child) or ''):gsub('^%s+', ''):gsub('%s+$', ''))
    if text == '' then return false end
    -- Hunger is the one Sun's Dusk food line we intentionally keep. It stays
    -- in the mod's own shared bottom section below its horizontal separator.
    if isSunsDuskPureHungerRow(child) then return false end
    if string.find(text, 'restores ', 1, true) == 1
        and (string.find(text, ' thirst', 1, true) or string.find(text, ' tiredness', 1, true)) then
        return true
    end
    if text == 'cooked meal' then return true end
    if string.find(text, 'raw meat', 1, true)
        or string.find(text, 'green pact safe', 1, true)
        or text == 'toxic' or text == 'corprus' then
        return true
    end
    if string.find(text, 'can be used as ', 1, true) == 1 and string.find(text, ' for cooking.', 1, true) then
        return true
    end
    if string.find(text, 'provides ', 1, true) == 1 and string.find(text, ' warmth.', 1, true) then
        return true
    end
    if string.find(text, 'cools by ', 1, true) == 1 then return true end
    return false
end

local function stripSunsDuskSectionFromNonFoodIngredient(item, layout)
    if not sunsDuskCompatActive()
        or not item
        or not types.Ingredient.objectIsInstance(item)
        or ingredientDb.isFood(item.recordId)
    then
        return layout
    end
    local inner = tooltipInner(layout)
    if not inner then return layout end

    local markerIndex = nil
    for index, child in ipairs(inner) do
        local childLayout = asLayout(child)
        if childLayout and childLayout.name == 'SunsDusk_IE_Tooltip' then
            markerIndex = index
            break
        end
    end
    if not markerIndex then return layout end

    -- Sun's Dusk adds exactly: spacing, horizontal line, spacing, shared marker,
    -- then its survival text. Remove that complete section for INGR records that
    -- Requiem does not classify as Food. This also cleans an already-built
    -- tooltip in the frame where the compatibility database was sanitized.
    local cutFrom = math.max(1, markerIndex - 3)
    local rebuilt = ui.content({})
    for index, child in ipairs(inner) do
        if index < cutFrom then rebuilt:add(child) end
    end
    layout.content.padding.content.tooltip.content = rebuilt
    return layout
end

local function patchFoodTooltip(item, layout)
    if not item or not types.Ingredient.objectIsInstance(item) or not ingredientDb.isFood(item.recordId) then return layout end
    local inner = tooltipInner(layout)
    if not inner then return layout end

    local row = foodEffectsData.get(item.recordId)
    local vanillaNames = vanillaIngredientEffectNames(item)
    local rebuilt = ui.content({})
    local inserted = false
    local rawMeat = false
    if row and type(row.categories) == 'table' then
        for _, category in ipairs(row.categories) do
            if string.lower(tostring(category or '')) == 'meat'
                and string.lower(tostring(row.duration or 'raw')) == 'raw' then
                rawMeat = true
                break
            end
        end
    end

    local function addFoodRows()
        if row and type(row.categories) == 'table' and #row.categories > 0 then
            local duration = foodDurationSeconds(row)
            for index, category in ipairs(row.categories) do
                category = string.lower(tostring(category or ''))
                local line, icon = foodTooltipLine(category, duration)
                rebuilt:add(makeTooltipIconLine('requiemFoodEffect'..tostring(index), line, icon))
            end
            if rawMeat
                and not sunsDuskCompatActive()
                and ((foodCfg.foodPoisoning or {}).rawMeatEnabled ~= false) then
                rebuilt:add(makeTooltipTextLine('requiemRawMeatFlag', l10n('FoodTooltipRawMeatLabel'), FOOD_RAW_COLOR))
            end
        else
            rebuilt:add(makeTooltipIconLine('requiemFoodEffectNone', l10n('FoodTooltipNoNutrient'), nil))
        end
    end

    for _, child in ipairs(inner) do
        local childLayout = asLayout(child)
        local childName = childLayout and childLayout.name or nil
        if not isSunsDuskFoodTooltipRow(child) and not isVanillaIngredientEffectLayout(child, vanillaNames) then
            if not inserted and (childName == 'weight' or childName == 'weightValue' or childName == 'value') then
                addFoodRows()
                inserted = true
            end
            rebuilt:add(child)
        end
    end
    if not inserted then addFoodRows() end

    if rawMeat
        and sunsDuskCompatActive()
        and ((foodCfg.foodPoisoning or {}).rawMeatEnabled ~= false) then
        -- With Sun's Dusk compatibility active, keep the Requiem-owned Raw Meat
        -- flag in the shared survival footer. Sun's Dusk's Hunger row is kept
        -- there as well, so both sit below the horizontal separator.
        rebuilt:add(makeTooltipTextLine('requiemRawMeatFlag', l10n('FoodTooltipRawMeatLabel'), FOOD_RAW_COLOR))
    end

    layout.content.padding.content.tooltip.content = rebuilt
    return layout
end

local function patchIngredientTooltipKnowledge(item, layout)
    if not item or not types.Ingredient.objectIsInstance(item) then return layout end
    -- Food shares the engine INGR type only for compatibility/use routing.
    -- Its tooltip is authoritative in patchFoodTooltip() and must never be
    -- rebuilt as an alchemy-knowledge tooltip afterwards. Doing so removes
    -- our Requiem food rows because both native and custom rows contain
    -- effect-like layout names.
    if ingredientDb.isFood(item.recordId) then return layout end
    local alchemy = I.RequiemAlchemyMvp
    if not alchemy then return layout end

    local effects=nil
    if type(alchemy.getIngredientEffectSlots)=='function' then
        local okSlots,slots=pcall(alchemy.getIngredientEffectSlots,item.recordId)
        if okSlots and type(slots)=='table' then effects=slots end
    end
    if effects==nil and type(alchemy.getKnownIngredientEffects)=='function' then
        local okEffects,known=pcall(alchemy.getKnownIngredientEffects,item.recordId)
        if okEffects and type(known)=='table' then effects=known end
    end
    if type(effects)~='table' then return layout end

    local inner = tooltipInner(layout)
    if not inner then return layout end

    -- Native effects remain on INGR records so eating still reaches ItemUsage.
    -- We suppress only IE's visual rendering and replace it with Requiem's four
    -- save-local knowledge slots.
    local vanillaNames = vanillaIngredientEffectNames(item)
    local rebuilt = ui.content({})
    local inserted = false

    local function addKnowledgeRows()
        for index,effect in ipairs(effects) do
            local known=(effect.known~=false) and (effect.name~=nil or effect.key~=nil)
            rebuilt:add(makeTooltipIconLine(
                'requiemIngredientEffect'..tostring(index),
                known and tostring(effect.name or effect.key) or l10n('AlchemyUiUnknownEffect'),
                known and effect.icon or nil
            ))
        end
    end

    for _, child in ipairs(inner) do
        local childLayout = asLayout(child)
        local childName = childLayout and childLayout.name or nil
        if not isVanillaIngredientEffectLayout(child, vanillaNames) then
            if not inserted and (childName == 'weight' or childName == 'weightValue' or childName == 'value') then
                addKnowledgeRows()
                inserted = true
            end
            rebuilt:add(child)
        end
    end
    if not inserted then addKnowledgeRows() end
    layout.content.padding.content.tooltip.content = rebuilt
    return layout
end

local function patchEquipmentEnchantmentDescriptions(item, layout, charged, params)
    local inner = tooltipInner(layout)
    local options = {}
    if charged and params then
        local cost = charged.castType == 'channel' and params.rate or params.cost
        options.chargeQuote = { current=params.charge, maximum=params.maxCharge, cost=cost }
        if charged.castType == 'channel' then
            local display = require('scripts.Requiem.inventory_charge_preview').formatCharge
            options.chargeQuote.text = display(params.charge)..' / '..display(params.maxCharge)
                ..' · '..l10n('StaffChannelChargeShort', {cost=display(cost)})
        end
    end
    if inner and item and types.Weapon.objectIsInstance(item)
        and not findNamed(inner, 'requiemStaffDescription')
        and not findNamed(inner, 'requiemMeleeDescription')
        and not findNamed(inner, 'requiemChannelScroll') then
        -- Resolve the real source again here: this finalizer can run after the
        -- charge adapter, while the native held selector has an empty ENCH.
        local bows = require('scripts.Requiem.bow_enchantments')
        local _, enchantment, melee = bows.meleeProfile(item)
        if enchantment and melee and melee.generic and melee.payloadEnchantmentId then
            options.effects = enchantment.effects
            options.onHit = true
        elseif bows.source(item) then
            options.onHit = true
        end
    end
    return enchantmentPresentation.modify(item, layout, options)
end

local function patchWeaponPoisonTooltip(item, layout)
    if not types.Weapon.objectIsInstance(item) then return layout end
    local cache = require('scripts.Requiem.weapon_poison_cache')
    local entry = cache.entry(item)
    local inner = tooltipInner(layout)
    if not inner then return layout end
    -- Modifier layouts can be reused: remove a stale poison row after the last charge.
    local rebuilt = {}
    local afterSpeed, beforeEnchantCapacity
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        if not row or row.name ~= 'requiemWeaponPoison' then
            rebuilt[#rebuilt+1]=child
            if row and row.name == 'speed' then afterSpeed = #rebuilt + 1 end
            if row and row.name == 'enchantCapacity' then beforeEnchantCapacity = #rebuilt end
        end
    end
    if entry then
        local poisonRow = {}
        appendTooltipIconLine(poisonRow, 'requiemWeaponPoison', l10n('AlchemyPoisonWeaponTooltip', {
            effects = cache.effectNames(entry,l10n), charges = entry.charges,
        }), nil)
        table.insert(rebuilt, afterSpeed or beforeEnchantCapacity or #rebuilt + 1, poisonRow[1])
    end
    layout.content.padding.content.tooltip.content = ui.content(rebuilt)
    return layout
end

local function patchBlockingReflectionTooltip(item, layout)
    local sources = require('scripts.Requiem.blocking_ward_sources')
    local _, profile = sources.forItem(item)
    local inner = tooltipInner(layout)
    if not inner then return layout end
    if not profile then
        local rebuilt = {}
        for _, child in ipairs(inner) do
            local row = asLayout(child)
            if not row or row.name ~= 'requiemBlockingReflection' then rebuilt[#rebuilt+1] = child end
        end
        layout.content.padding.content.tooltip.content = ui.content(rebuilt)
        return layout
    end
    local description = l10n(profile.descriptionKey, {
        power=profile.ward.maxPower, recharge=profile.ward.chargePerSecond,
    })
    local existing = findNamed(inner, 'requiemBlockingReflection')
    if existing then existing.props.text = description
    else
        local paragraph = {
            name='requiemBlockingReflection',
            template=I.InventoryExtender.Templates.BASE.textParagraph,
            props={text=description, size=util.vector2(320, 0), autoSize=true},
        }
        if inner.add then inner:add(paragraph) else table.insert(inner, paragraph) end
    end
    return layout
end

local function ensureArmorTooltipIntegration()
    if tooltipIntegrationRegistered
        or not I.InventoryExtender
        or not I.InventoryExtender.registerTooltipModifier
    then
        return tooltipIntegrationRegistered
    end

    I.InventoryExtender.registerTooltipModifier(
        'Requiem.EquipmentStats',
        function(item, layout)
            local ok, result = pcall(function()
                local patched = patchTemperedTooltipName(item, layout)
                patched = patchEquipmentTooltipWeight(item, patched)
                patched = patchEquipmentTooltipValue(item, patched)
                patched = patchEquipmentTooltipMetadata(item, patched)
                patched = patchWeaponPoisonTooltip(item, patched)
                patched = patchBlockingReflectionTooltip(item, patched)
                local scroll = item and channelScrollRules.byRecord(item.recordId)
                local items = require('scripts.Requiem.channel_item_profiles')
                local charged = not scroll and items.forItem(item)
                local params = charged and items.descriptionParams(charged, item)
                if scroll or (charged and params) then
                    local inner = tooltipInner(patched)
                    if inner then
                        local description = charged
                            and l10n(charged.descriptionKey,params)
                            or l10n(scroll.descriptionKey, channelScrollRules.descriptionParams(scroll))
                        local conj = I.RequiemConjuration
                        if scroll and conj and type(conj.getDurationPreview) == 'function' then
                            local ok, preview = pcall(conj.getDurationPreview, scroll.spellId,
                                {kind='scroll', recordId=scroll.recordId})
                            if ok and preview then
                                description = description .. '\n' .. l10n('MagicWindowSummonDurationLabel')
                                    .. ': ' .. l10n('MagicWindowSecondsShort',
                                        {seconds=math.floor(preview.normalDuration + 0.5)})
                            end
                        end
                        local existing = findNamed(inner, 'requiemChannelScroll')
                        if existing then existing.props.text = description
                        else
                            -- Match IE's bounded, multiline lore paragraphs.
                            local paragraph = {
                                name = 'requiemChannelScroll',
                                template = I.InventoryExtender.Templates.BASE.textParagraph,
                                props = {
                                    text = description,
                                    size = util.vector2(320, 0),
                                    autoSize = true,
                                },
                            }
                            if inner.add then
                                inner:add(paragraph)
                            else
                                table.insert(inner, paragraph)
                            end
                        end
                    end
                end
                patched = patchEquipmentSmithingDebug(item, patched)
                patched = stripSunsDuskSectionFromNonFoodIngredient(item, patched)
                patched = patchFoodTooltip(item, patched)
                patched = patchIngredientTooltipKnowledge(item, patched)
                return patchEquipmentEnchantmentDescriptions(item, patched, charged, params)
            end)
            if not ok then
                if requiemDebugEnabled() then print('[Requiem:InventoryExtender:TooltipError] ' .. tostring(result)) end
                return layout
            end
            return result or layout
        end
    )

    tooltipIntegrationRegistered = true
    return true
end

local function makeWeightRenderer(columnId, total)
    return function(row, width, height)
        local value, effective = cellWeightValue(row, total)
        local text = formatCellWeight(value)
        return {
            name = columnId,
            template = I.InventoryExtender.Templates.BASE.textNormal,
            props = {
                text = text,
                size = util.vector2(width, height),
                textAlignH = ui.ALIGNMENT.End,
                textAlignV = ui.ALIGNMENT.Center,
                autoSize = false,
            },
            userData = {
                colorable = true,
                requiemEffectiveArmorWeight = effective,
                requiemWeightText = text,
            },
        }
    end
end

local function weightComparator(total)
    return function(a, b, sortDir)
        local av = cellWeightValue(a, total)
        local bv = cellWeightValue(b, total)
        if av == bv then
            return false
        end
        if sortDir == 'asc' then
            return av < bv
        end
        return av > bv
    end
end

local function ensureWeightColumnRenderers(window)
    if not window
        or window.type ~= 'Inventory'
        or not window.itemTable
        or not window.itemTable.layout
        or not window.itemTable.layout.userData
        or not window.itemTable.layout.userData.getState
    then
        return false
    end

    local okState, state = pcall(window.itemTable.layout.userData.getState)
    if not okState or type(state) ~= 'table' or type(state.columns) ~= 'table' then
        return false
    end

    -- Inventory Extender swaps column profile tables when the user changes
    -- categories. Patch the currently active Weight columns every time a new
    -- profile appears instead of remembering only the ItemTable state object.
    local found = false
    local changed = false
    for _, column in ipairs(state.columns) do
        if column.id == 'Weight' then
            found = true
            if column.requiemEffectiveWeightRenderer ~= true then
                column.renderer = makeWeightRenderer('Weight', false)
                column.comparator = weightComparator(false)
                column.requiemEffectiveWeightRenderer = true
                changed = true
            end
        elseif column.id == 'Weight_Total' then
            found = true
            if column.requiemEffectiveWeightRenderer ~= true then
                column.renderer = makeWeightRenderer('Weight_Total', true)
                column.comparator = weightComparator(true)
                column.requiemEffectiveWeightRenderer = true
                changed = true
            end
        end
    end

    if not found then
        return false
    end

    if changed then
        if window.itemTable.layout.userData.redrawColumns then
            pcall(window.itemTable.layout.userData.redrawColumns)
        elseif window.itemTable.layout.userData.refresh then
            pcall(window.itemTable.layout.userData.refresh)
        end
    end
    return true
end

local wrappedInventoryCreateData = setmetatable({}, { __mode = 'k' })
local function rebuildInventoryTable(window)
    if not window
        or not window.itemTable
        or not window.itemTable.layout
        or not window.itemTable.layout.userData
        or not window.itemTable.layout.userData.updateData
        or type(window.createData) ~= 'function'
    then
        return false
    end

    local okData, data = pcall(window.createData, window)
    if not okData or type(data) ~= 'table' then
        return false
    end
    return pcall(window.itemTable.layout.userData.updateData, data)
end

local function ensureInventoryDataIntegration(window)
    if not window or window.type ~= 'Inventory' or type(window.createData) ~= 'function' then
        return false
    end

    local current = window.createData
    if wrappedInventoryCreateData[current] then
        return true
    end

    local original = current
    local wrapper = function(windowSelf, ...)
        local data = original(windowSelf, ...)
        if windowSelf and windowSelf.type == 'Inventory' then
            patchInventoryData(data)
        end
        return data
    end
    wrappedInventoryCreateData[wrapper] = true
    window.createData = wrapper

    -- The window normally exists before this script registers. Rebuild once so
    -- the currently visible table switches to effective equipped-armor weight.
    rebuildInventoryTable(window)
    return true
end

local function getInventoryWindow()
    if not I.InventoryExtender
        or not I.InventoryExtender.getWindow
    then
        return nil
    end

    local ok, window = pcall(
        I.InventoryExtender.getWindow,
        'Inventory'
    )
    if not ok then
        return nil
    end
    return window
end

local function getTradeWindow()
    if not I.InventoryExtender or not I.InventoryExtender.getWindow then return nil end
    local ok, window = pcall(I.InventoryExtender.getWindow, 'Trade')
    if not ok then return nil end
    return window
end

local function ensureInfoBarIntegration()
    local window = getInventoryWindow()
    if not window or not window.infoBar then
        return nil
    end

    local infoBar = window.infoBar
    lastInfoBar = infoBar

    if not wrapEncumbranceUpdater(infoBar) then
        -- Inventory Extender initially adds an empty producer layout and turns
        -- it into the named `encumbrance` layout on updateAll(). Ask it to
        -- materialize its producers once, then try again.
        if infoBar.layout
            and infoBar.layout.userData
            and infoBar.layout.userData.updateAll
        then
            pcall(infoBar.layout.userData.updateAll)
            wrapEncumbranceUpdater(infoBar)
        end
    end

    return infoBar
end

local function getAttributeValue(id)
    local getter = Actor.stats.attributes[id]
    if not getter then
        return 0.0
    end
    local stat = getter(self)
    return number(stat and stat.modified, 0.0)
end

local function getEquippedAmmoId()
    local ok, ammo = pcall(
        Actor.getEquipment,
        self,
        Actor.EQUIPMENT_SLOT.Ammunition
    )
    if not ok or not ammo then
        return ''
    end
    return tostring(ammo.id or '')
end

local function getEquippedArmorSignature()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then
        return ''
    end

    local ids = {}
    local seen = {}
    for _, item in pairs(equipment) do
        if item and not seen[item] and types.Armor.objectIsInstance(item) then
            seen[item] = true
            ids[#ids + 1] = tostring(item.id or item.recordId or '')
        end
    end
    table.sort(ids)
    return table.concat(ids, ',')
end

local function getTemperingDisplaySignature()
    local inv = Actor.inventory(self)
    if not inv then return '' end
    local parts = {}
    for _, kind in ipairs({ types.Weapon, types.Armor }) do
        for _, item in ipairs(inv:getAll(kind)) do
            local entry = upgradeCache.entry(item)
            if entry and (entry.preserveRecordId == true or entry.artifact == true) then
                parts[#parts + 1] = tostring(item.id or item.recordId or '') .. ':' .. tostring(tonumber(entry.tier) or 0)
            end
        end
    end
    table.sort(parts)
    return table.concat(parts, ',')
end

local function buildTableSignature()
    local armorTotals = armorWeightModel.getEquippedTotals(self)
    local marksmanDamageMultiplier = 1.0
    local perks = I.RequiemPerks
    if perks and type(perks.getMarksmanStatus) == 'function' then
        local ok, status = pcall(perks.getMarksmanStatus)
        if ok and type(status) == 'table' then
            marksmanDamageMultiplier = math.max(0.0, number(status.damageMultiplier, 1.0))
        end
    end
    local function skill(id)
        local leveling = I.RequiemLeveling
        if leveling and type(leveling.getSkillBase) == 'function' then
            local ok, value = pcall(leveling.getSkillBase, id)
            if ok and value ~= nil then return number(value, 0.0) end
        end
        local getter = types.NPC.stats.skills[id]
        local stat = getter and getter(self) or nil
        return number(stat and stat.modified, 0.0)
    end
    return string.format(
        '%.3f|%.3f|%s|%s|%s|%.3f|%.3f|%.3f|%.3f|%.3f|marksmanDmg=%.4f',
        getAttributeValue('strength'),
        getAttributeValue('agility'),
        getEquippedAmmoId(),
        getEquippedArmorSignature(),
        getTemperingDisplaySignature(),
        number(armorTotals.rawWeight, 0.0),
        number(armorTotals.effectiveWeight, 0.0),
        skill('evasion'),
        skill('armor'),
        skill('armorer'),
        marksmanDamageMultiplier
    )
end

local function buildWeightSignature()
    local effectiveWeight, rawPhysicalWeight, armorReduction =
        getEffectiveInventoryWeight()
    local effectiveCapacity, nativeCapacity, effectiveEncumbrance =
        getEffectivePhysicalCapacity(effectiveWeight)

    return string.format(
        '%.3f|%.3f|%.3f|%.3f|%.3f|%.3f',
        effectiveWeight,
        rawPhysicalWeight,
        armorReduction,
        effectiveCapacity,
        nativeCapacity,
        effectiveEncumbrance
    )
end

local function refreshInventoryTableIfNeeded(window)
    local signature = buildTableSignature()
    if signature == lastTableSignature then
        return
    end

    lastTableSignature = signature
    if rebuildInventoryTable(window) then
        return
    end
    if I.InventoryExtender and I.InventoryExtender.refresh then
        pcall(I.InventoryExtender.refresh)
    end
end

local function refreshWeightBarIfNeeded(infoBar)
    if not infoBar
        or not infoBar.layout
        or not infoBar.layout.userData
        or not infoBar.layout.userData.updateAll
    then
        return
    end

    local signature = buildWeightSignature()
    if signature == lastWeightSignature then
        return
    end

    lastWeightSignature = signature
    pcall(infoBar.layout.userData.updateAll)
end

local function cloneCategoryVisual(source)
    if type(source) ~= 'table' then
        return {}
    end
    return {
        icon = source.icon,
        iconPackRelativePath = source.iconPackRelativePath,
    }
end

local function ensureIngredientCategoryIntegration()
    if ingredientCategoriesRegistered then
        return true
    end
    if not I.InventoryExtender
        or not I.InventoryExtender.registerCategory
        or not I.InventoryExtender.getCategory
    then
        return false
    end

    local ingredientVisual = cloneCategoryVisual(I.InventoryExtender.getCategory('Ingredient'))
    local potionVisual = cloneCategoryVisual(I.InventoryExtender.getCategory('Potion'))
    local miscVisual = cloneCategoryVisual(I.InventoryExtender.getCategory('Misc'))

    -- Skyrim-like player-facing grouping:
    --   Food        = explicit Requiem food INGR + explicit alcoholic beverages
    --   Potions     = ordinary potions + Skooma (alcohol is routed away)
    --   Ingredients = genuine alchemy ingredients only
    --   Misc        = vanilla Misc + gemstones + smithing/general crafting resources
    --
    -- Engine record types stay untouched for compatibility.  Internal DBs keep
    -- the precise categories for later gameplay logic.
    local oldPotion = I.InventoryExtender.getCategory('Potion')
    local oldPotionFilter = oldPotion and oldPotion.filter

    -- Skyrim keeps Skooma in Potions, while ordinary alcoholic drinks are Food.
    -- Preserve Inventory Extender's original Potion predicate and only subtract
    -- the explicit alcohol catalog.
    I.InventoryExtender.registerCategory({
        key = 'Potion',
        name = oldPotion and oldPotion.name or 'Potions',
        icon = oldPotion and oldPotion.icon or potionVisual.icon,
        iconPackRelativePath = oldPotion and oldPotion.iconPackRelativePath or potionVisual.iconPackRelativePath,
        filter = function(item)
            if consumableDb.isBeverage(item.recordId) then
                return false
            end
            if type(oldPotionFilter) == 'function' then
                local ok, result = pcall(oldPotionFilter, item)
                if ok then return not not result end
            end
            return false
        end,
        defaultSelected = oldPotion and oldPotion.defaultSelected,
    })


    I.InventoryExtender.registerCategory({
        key = 'RequiemFood',
        name = l10n('InventoryCategoryFood'),
        icon = potionVisual.icon or ingredientVisual.icon,
        iconPackRelativePath = potionVisual.iconPackRelativePath or ingredientVisual.iconPackRelativePath,
        filter = function(item)
            if types.Ingredient.objectIsInstance(item) and ingredientDb.isFood(item.recordId) then
                return true
            end
            return consumableDb.isBeverage(item.recordId)
        end,
        defaultSelected = false,
    })

    -- Replace IE's broad Ingredient filter with the compatibility-safe Requiem
    -- view: food, gemstones and curated resources keep their INGR engine type
    -- but are routed away from the Ingredients tab.
    local oldIngredient = I.InventoryExtender.getCategory('Ingredient')
    I.InventoryExtender.registerCategory({
        key = 'Ingredient',
        name = oldIngredient and oldIngredient.name or 'Ingredients',
        icon = oldIngredient and oldIngredient.icon or ingredientVisual.icon,
        iconPackRelativePath = oldIngredient and oldIngredient.iconPackRelativePath or ingredientVisual.iconPackRelativePath,
        filter = function(item)
            return types.Ingredient.objectIsInstance(item) and not ingredientDb.isNonAlchemy(item.recordId)
        end,
        defaultSelected = oldIngredient and oldIngredient.defaultSelected,
    })

    -- Extend the existing Misc category instead of creating resource-specific tabs.
    local oldMisc = I.InventoryExtender.getCategory('Misc')
    local oldMiscFilter = oldMisc and oldMisc.filter
    I.InventoryExtender.registerCategory({
        key = 'Misc',
        name = oldMisc and oldMisc.name or 'Misc',
        icon = oldMisc and oldMisc.icon or miscVisual.icon,
        iconPackRelativePath = oldMisc and oldMisc.iconPackRelativePath or miscVisual.iconPackRelativePath,
        filter = function(item)
            if types.Ingredient.objectIsInstance(item) and ingredientDb.isMiscRouted(item.recordId) then
                return true
            end
            if type(oldMiscFilter) == 'function' then
                local ok, result = pcall(oldMiscFilter, item)
                if ok then return not not result end
            end
            return false
        end,
        defaultSelected = oldMisc and oldMisc.defaultSelected,
    })

    ingredientCategoriesRegistered = true
    if I.InventoryExtender.refresh then
        pcall(I.InventoryExtender.refresh)
    end
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:InventoryExtender] v0.60b Skyrim-like categories registered | FoodINGR=%d | ExplicitAlcohol=%d | RuntimeBeverageAudit=%d | SkoomaToPotions=%d | GemstonesToMisc=%d | SmithingResourcesToMisc=%d | CraftingResourcesToMisc=%d',
        tonumber((((ingredientDb.classificationCatalog or {}).counts or {}).food)) or 0,
        tonumber((((consumableDb.catalog or {}).counts or {}).alcohol)) or 0,
        (function()
            local audit = consumableDb.auditSnapshot()
            local counts = audit and audit.counts or {}
            return (tonumber(counts.tdDrinks) or 0) + (tonumber(counts.oaabRouted) or 0)
        end)(),
        tonumber((((consumableDb.catalog or {}).counts or {}).skooma)) or 0,
        tonumber((((ingredientDb.classificationCatalog or {}).counts or {}).gemstone)) or 0,
        tonumber((((ingredientDb.classificationCatalog or {}).counts or {}).smithingResource)) or 0,
        tonumber((((ingredientDb.classificationCatalog or {}).counts or {}).craftingResource)) or 0
    )) end
    return true
end

local function onUpdate(dt)
    accumulatedDt = accumulatedDt + number(dt, 0.0)
    if accumulatedDt < UPDATE_INTERVAL then
        return
    end
    accumulatedDt = 0.0

    if not I.InventoryExtender then
        return
    end

    ensureIngredientCategoryIntegration()
    ensureArmorTooltipIntegration()

    local window = getInventoryWindow()
    local tradeWindow = getTradeWindow()
    ensureInventoryDataIntegration(window)
    ensureWeightColumnRenderers(window)
    ensureCommerceBarterFilter(window)
    ensureCommerceTradeBarterFilter(tradeWindow)
    refreshCommerceFilterForPerkChange(window, tradeWindow)
    local infoBar = ensureInfoBarIntegration()
    refreshInventoryTableIfNeeded(window)
    refreshWeightBarIfNeeded(infoBar)

    if not integrationLogPrinted and infoBar then
        integrationLogPrinted = true
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:InventoryExtender] v0.96z81dg UI active | canonical four Requiem ingredient knowledge slots incl. future poison effects | IE API version: %s',
            tostring(I.InventoryExtender.VERSION or 'unknown')
        )) end
    end
end

-- Both inventory presentations use the same Requiem numbers and food text.
-- These readers do not require an installed window plugin.
local function foodLines(recordId)
    local row = foodEffectsData.get(recordId)
    local result = {}
    for _, category in ipairs(row and row.categories or {}) do
        local line = foodTooltipLine(category, foodDurationSeconds(row))
        result[#result + 1] = line
        if category == 'meat' and (row.duration or 'raw') == 'raw'
            and (foodCfg.foodPoisoning or {}).rawMeatEnabled ~= false then
            result[#result + 1] = l10n('FoodTooltipRawMeatLabel')
        end
    end
    if #result == 0 then result[1] = l10n('FoodTooltipNoNutrient') end
    return result
end

return {
    interfaceName = 'RequiemInventoryPresentation',
    interface = {
        getTemperedName = protectedTemperedDisplayName,
        getFoodLines = foodLines,
        getCarry = function()
            local current = getEffectiveInventoryWeight()
            local maximum = getEffectivePhysicalCapacity(current)
            return {current=current, maximum=maximum}
        end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
