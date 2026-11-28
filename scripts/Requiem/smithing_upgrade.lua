---@omw-context player
-- Morrowind Requiem v0.96z81i SMITHING COMPLETE: MATERIAL-GATED STACK-SAFE TEMPERING + FULL ARTIFACT AUDIT.
-- Ordinary tempered gear is converted to a generated record variant so
-- tempered and untempered copies cannot collapse into the same OpenMW stack.
-- Artifacts / scripted / explicitly protected items keep their recordId and
-- use the legacy per-instance ledger.
-- World mode: Ready Weapon while aiming at a station opens contextual smithing.
-- Portable mode: a configurable Requiem action opens all smithing services anywhere.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')
local contextUi = require('scripts.Requiem.context_ui')
local itemPicker = require('scripts.Requiem.item_picker_ui')

local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.smithing_upgrade_rules')
local upgradeCache = require('scripts.Requiem.smithing_upgrade_cache')
local smithingXp = require('scripts.Requiem.smithing_xp')
local smithingTools = require('scripts.Requiem.smithing_tools')
local common = require('scripts.Requiem.guard_common')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local craftingTooltips = require('scripts.Requiem.crafting_tooltips')
local craftingUi = require('scripts.Requiem.smithing_crafting_ui')
local servicePricing = require('scripts.Requiem.service_pricing')

local Actor, NPC, Weapon, Armor, Item = types.Actor, types.NPC, types.Weapon, types.Armor, types.Item
local cfg = (((balance.perks or {}).smithing or {}).tempering or {})
local l10n = core.l10n('Requiem')
local DEBUG = ((balance.perks or {}).debugLogging ~= false)

-- Protected per-instance entries only. Ordinary gear uses generated variants.
local ledger = {}
local element = nil
local scrollOffset = 0
local durabilityTimer = 0
local pendingCacheVerify = nil
local pendingUpgrade = false
local pendingProtectedUpgrade = nil
local protectedRequestSerial = 0
local modeFrames = nil
local ownsInterfaceMode = false
local VISIBLE_ROWS = 5
local layoutViewportWidth, layoutViewportHeight
local windows=require('scripts.Requiem.crafting_window_pair').new('SmithingTemper',function()return element end,function()
    return ownsInterfaceMode and itemPicker.keyboardAllowed('smithing-tempering')
end)
local UI_LAYER = 'Windows'

-- Unified smithing interaction state. The main Requiem script owns station
-- prompts/input so Requiem Crafting can remain a recipe provider only.
local currentView = 'temper'
local hubHints=require('scripts.Requiem.loadout_action_hints').newMenu(function()
    return currentView=='hub' and ownsInterfaceMode and itemPicker.keyboardAllowed('smithing-tempering')
end)
local hubWindow=require('scripts.Requiem.window_placement').new('SmithingHub',function()return element end,function()
    return currentView=='hub' and ownsInterfaceMode and itemPicker.keyboardAllowed('smithing-tempering')
end)
local selectedTemperKey = nil
local displayedTemperItems = {}
local selectedHammerId = nil
local toolUiGeneration, hoveredHammer = 0, nil
local hubSource = nil -- 'anvil', 'forge', 'portable', 'inventory-hammer', or 'npc-service'
local serviceMode = false
local serviceActor = nil
local activeStation = nil
local stationPrompt = nil
local stationScanTimer = 0
local stationRayPending = false
local stationRaySerial = 0
local stationMissTime = 0
local craftingMenuOpen = false
local contextControlsCaptured = false
local portablePressedLastFrame = false
local craftingXpAuthorityRegistered = false
local craftingXpPreviewRegistered = false
local CF_XP_MODIFIER_ID = 'requiem.smithing.xp.v064'
local CF_XP_PREVIEW_MODIFIER_ID = 'requiem.smithing.xp.preview.v065b'

local function copy(v)
    if type(v) ~= 'table' then return v end
    local out = {}; for k, x in pairs(v) do out[k] = copy(x) end; return out
end

local function countEntries(t)
    local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n
end

local function lower(v) return string.lower(tostring(v or '')) end

local function recipeProfessionName(recipe)
    if type(recipe) ~= 'table' then return '' end
    local value = recipe.profession or recipe.craftingProfession or recipe.professionName
    if type(value) == 'table' then value = value.name or value.id end
    return lower(value)
end

local function isRequiemSmithingRecipe(recipe)
    local profession = recipeProfessionName(recipe)
    return profession == 'requiem smithing' or profession == 'requiem smelting'
end

local function smithingLearningMultiplier()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillProgress) == 'function' then
        local okProgress, progress = pcall(leveling.getSkillProgress, 'armorer')
        if okProgress and type(progress) == 'table' then
            return math.max(0.0, tonumber(progress.learningMultiplier) or 1.0)
        end
    end
    return 1.0
end

local function smithingRecipeBreakdown(recipe, resultId)
    local recipeData = type(recipe) == 'table' and recipe.userData or nil
    local breakdown = smithingXp.breakdown(resultId or (type(recipe) == 'table' and recipe.id), 'crafting', {
        complexity = type(recipeData) == 'table' and recipeData.requiemSmithingComplexity or nil,
        material = type(recipeData) == 'table' and recipeData.requiemSmithingMaterial or nil,
    })
    -- Resource processing never grants Smithing XP, including the optional
    -- Crafting Framework preview/finalize paths.
    if recipeProfessionName(recipe) == 'requiem smelting' then breakdown.xp = 0 end
    return breakdown
end

local function registerCraftingXpPreview()
    local cf = I.CraftingFramework
    if not cf or type(cf.registerExpModifier) ~= 'function' then
        craftingXpPreviewRegistered = false
        if DEBUG then
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework exp-preview hook unavailable; built-in XP preview may be stale') end
        end
        return false
    end

    if type(cf.unregisterExpModifier) == 'function' then
        pcall(cf.unregisterExpModifier, CF_XP_PREVIEW_MODIFIER_ID)
    end

    local ok, err = pcall(cf.registerExpModifier, {
        id = CF_XP_PREVIEW_MODIFIER_ID,
        priority = 100000,
        global = true,
        func = function(recipe, ctx)
            if not isRequiemSmithingRecipe(recipe) then return end
            if type(ctx) ~= 'table' then return end

            local breakdown = smithingRecipeBreakdown(recipe)
            local finalXp = math.max(0.0, tonumber(breakdown.xp) or 0.0) * smithingLearningMultiplier()

            -- CF 5 uses this chain for the built-in XP preview and its skill
            -- breakdown tooltip. Set the exact Requiem award here. The later
            -- finalize authority still clears native CF awards and grants the
            -- same amount directly through RequiemLeveling, so there is no
            -- double progression.
            ctx.modified = { armorer = finalXp }
        end,
    })

    craftingXpPreviewRegistered = ok == true
    if DEBUG then
        if craftingXpPreviewRegistered then
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework built-in XP preview synchronized with Requiem final Smithing XP') end
        else
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework exp-preview hook registration FAILED | ' .. tostring(err)) end
        end
    end
    return craftingXpPreviewRegistered
end

local function registerCraftingXpAuthority()
    local cf = I.CraftingFramework
    if not cf or type(cf.registerFinalizeCraftModifier) ~= 'function' then
        craftingXpAuthorityRegistered = false
        if DEBUG then
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework 5 finalize hook unavailable; crafting XP authority NOT armed') end
        end
        return false
    end

    if type(cf.unregisterFinalizeCraftModifier) == 'function' then
        pcall(cf.unregisterFinalizeCraftModifier, CF_XP_MODIFIER_ID)
    end

    local ok, err = pcall(cf.registerFinalizeCraftModifier, {
        id = CF_XP_MODIFIER_ID,
        priority = 10000,
        global = true,
        func = function(recipe, ctx)
            if not isRequiemSmithingRecipe(recipe) then return end
            if type(ctx) ~= 'table' or type(ctx.modified) ~= 'table' then return end

            local resultId = ctx.modified.resultId
                or (type(recipe) == 'table' and (recipe.resultId or recipe.result or recipe.id))
            local breakdown = smithingRecipeBreakdown(recipe, resultId)
            local rawXp = math.max(0.0, tonumber(breakdown.xp) or 0.0)

            -- v0.64c: Requiem owns Smithing progression end-to-end. Do NOT
            -- feed Armorer XP back through Crafting Framework / SkillProgression:
            -- CF represents its award as Armorer_Repair skill use, which Requiem
            -- intentionally suppresses together with vanilla repair-hammer XP.
            -- Award directly into RequiemLeveling once per finalized craft and
            -- clear CF's skill awards. v0.65 integrates the former standalone
            -- RequiemCrafting catalogue, so this is now the single Smithing XP authority.
            local awardedXp = 0.0
            local learning = smithingLearningMultiplier()
            local leveling = I.RequiemLeveling
            if rawXp > 0.0 and ctx.requiemSmithingXpAwarded ~= true
                and leveling and type(leveling.addSkillXp) == 'function'
            then
                awardedXp = rawXp * learning
                local okAward = pcall(leveling.addSkillXp, 'armorer', awardedXp)
                if okAward then
                    ctx.requiemSmithingXpAwarded = true
                else
                    awardedXp = 0.0
                end
            end

            ctx.modified.expBySkill = {}

            if DEBUG then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:SmithingXP] CRAFT DIRECT | profession=%s | result=%s | raw %.3f x learning %.2f => +%.3f | complexity=%s x%.2f | material=%s x%.2f',
                    recipeProfessionName(recipe), tostring(resultId or '?'), rawXp, learning, awardedXp,
                    tostring(breakdown.complexity), tonumber(breakdown.complexityFactor) or 1.0,
                    tostring(breakdown.material), tonumber(breakdown.materialMultiplier) or 1.0
                )) end
            end
        end,
    })

    craftingXpAuthorityRegistered = ok == true
    if DEBUG then
        if craftingXpAuthorityRegistered then
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework 5 finalize authority armed | direct RequiemLeveling award + native CF skill awards suppressed') end
        else
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] Crafting Framework finalize hook registration FAILED | ' .. tostring(err)) end
        end
    end
    return craftingXpAuthorityRegistered
end

local function syncCache(protectedToolToken)
    core.sendGlobalEvent('RequiemSmithingUpgradeLedger', { actor = self, entries = copy(ledger), protectedToolToken = protectedToolToken })
end

local function armorerBase()
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.armorer
    if not getter then return 0 end
    local ok, stat = pcall(getter, self)
    return ok and stat and math.max(0, tonumber(stat.base) or 0) or 0
end

local function bestTier(skill)
    local best = 0
    for i, tier in ipairs(cfg.tiers or {}) do
        if skill >= (tonumber(tier.skill) or 9999) then best = i end
    end
    return best
end

local function currentEntry(item)
    if not item then return nil end
    local localEntry = ledger[tostring(item.id)]
    if localEntry then return localEntry end
    return upgradeCache.entry(item)
end

local function hasPerk(id)
    local perks = I.RequiemPerks
    return perks and type(perks.isActive) == 'function' and perks.isActive(id) == true
end

local perkNameKeys = {
    ['requiem.smithing.basic'] = 'PerkSmithingBasicName',
    ['requiem.smithing.chitin'] = 'PerkSmithingChitinName',
    ['requiem.smithing.dreugh'] = 'PerkSmithingDreughName',
    ['requiem.smithing.bonemold'] = 'PerkSmithingBonemoldName',
    ['requiem.smithing.dwemer'] = 'PerkSmithingComplexMetalsName',
    ['requiem.smithing.orcish'] = 'PerkSmithingComplexMetalsName', -- legacy id
    ['requiem.smithing.glass'] = 'PerkSmithingGlassName',
    ['requiem.smithing.ebony'] = 'PerkSmithingEbonyName',
    ['requiem.smithing.daedric'] = 'PerkSmithingDaedricName',
    ['requiem.smithing.legendary'] = 'PerkSmithingLegendaryName',
}
local function perkName(id)
    local key = perkNameKeys[id]
    return key and l10n(key) or tostring(id)
end

local function missingPerk(rule)
    for _, id in ipairs(rule.requiredPerks or {}) do
        if not hasPerk(id) then return id end
    end
    return nil
end

local function entryQualitySuffix(entry)
    local tierIndex = tonumber(entry and entry.tier) or 0
    local tier = tierIndex > 0 and (cfg.tiers or {})[tierIndex] or nil
    if not tier or not tier.shortNameKey then return '' end
    return ' [' .. l10n(tier.shortNameKey) .. ']'
end

local function displayName(item, rec)
    local base = tostring((rec and rec.name) or item.recordId or '?')
    local entry = currentEntry(item)
    if entry and tonumber(entry.tier) and tonumber(entry.tier) > 0 then
        return base .. entryQualitySuffix(entry)
    end
    return base
end

local function temperKey(item)
    return tostring(item and (item.id or item.recordId) or '')
end


local function materialRequirements(rule)
    local costs = cfg.materialCosts or {}
    local src = costs[rule and (rule.temperMaterial or rule.material) or ''] or {}
    local out = {}
    for _, req in ipairs(src) do
        local count = math.max(0, math.floor(tonumber(req.count) or 0))
        if req.recordId and count > 0 then
            out[#out + 1] = {
                recordId = tostring(req.recordId),
                count = count,
                nameKey = req.nameKey,
            }
        end
    end
    return out
end

local function materialName(req)
    return req and req.nameKey and l10n(req.nameKey) or tostring(req and req.recordId or '?')
end

local function materialSummary(requirements)
    local parts = {}
    for _, req in ipairs(requirements or {}) do
        parts[#parts + 1] = materialName(req) .. ' x' .. tostring(req.count)
    end
    return table.concat(parts, ' + ')
end

local requiredHammerName
local hammerStateForTarget

local function firstMissingMaterial(requirements)
    local inv = Actor.inventory(self)
    if not inv then return requirements and requirements[1], 0 end
    for _, req in ipairs(requirements or {}) do
        local ok, have = pcall(function() return inv:countOf(req.recordId) end)
        have = ok and math.max(0, tonumber(have) or 0) or 0
        if have < req.count then return req, have end
    end
    return nil, nil
end

local playerGold, temperServiceValues

local function statusFor(item)
    local rule = rules.resolve(item)
    if not rule.upgradeable then
        return rule, nil, l10n(rule.reason == 'unknown_material' and 'SmithingTemperUnknownMaterial' or 'SmithingTemperUnavailable')
    end

    if rule.preserveRecordId and (tonumber(item.count) or 1) > 1 then
        return rule, nil, l10n('SmithingTemperStackedItem')
    end

    if not serviceMode then
        local missing = missingPerk(rule)
        if missing then
            return rule, nil, l10n('SmithingTemperMissingPerk') .. ': ' .. perkName(missing)
        end
    end
    local target = serviceMode and #(cfg.tiers or {}) or bestTier(armorerBase())
    if rule.maxTier then target = math.min(target, tonumber(rule.maxTier) or target) end
    local entry = currentEntry(item) or {}
    local cur = tonumber(entry.tier) or 0
    if target <= 0 then return rule, nil, l10n('SmithingTemperSkillTooLow') end
    local targetTier = (cfg.tiers or {})[target]
    local targetMultiplier = rules.improvementMultiplier(self, rule, targetTier, serviceMode)
    if not rules.canImprove(entry, target, targetMultiplier) then
        if not rule.preserveRecordId and cur > 0 and (tonumber(entry.displayVersion) or 0) < 2 then
            local currentTier = (cfg.tiers or {})[cur]
            return rule, cur, l10n('SmithingTemperRelabel', { quality = currentTier and l10n(currentTier.nameKey) or tostring(cur) }), false, {}
        end
        return rule, nil, l10n('SmithingTemperAlreadyBest')
    end

    local requirements = materialRequirements(rule)
    local missingMaterial, have = firstMissingMaterial(requirements)
    if missingMaterial then
        return rule, target, l10n('SmithingTemperNeedMaterial', {
            material = materialName(missingMaterial),
            have = tostring(math.floor(have or 0)),
            need = tostring(missingMaterial.count),
        }), true, requirements, false
    end

    local tier = (cfg.tiers or {})[target]
    return rule, target, l10n('SmithingTemperCanImproveMaterial', {
        quality = tier and l10n(tier.nameKey) or tostring(target),
        material = materialSummary(requirements),
    }), true, requirements, true
end

local function assessTemperDisplay(item)
    local rule, target, status, consumeMaterial, requirements, canApply = statusFor(item)
    requirements = requirements or (rule and rule.upgradeable and materialRequirements(rule)) or {}
    local tool, toolOk, toolReq = nil, true, nil
    if not serviceMode then
        local _hammers
        _hammers, tool, toolOk, toolReq = hammerStateForTarget(target)
        if rule and rule.upgradeable and target ~= nil and canApply ~= false and toolOk ~= true then
            status = l10n('SmithingToolRequired', { tool = requiredHammerName(toolReq) })
                .. ' • ' .. (tool and l10n('SmithingToolTooWeak') or l10n('SmithingToolActionBlocked'))
        end
    end
    local resultValue, serviceCost = 0, 0
    local goldOk = true
    if serviceMode and target ~= nil then
        resultValue, serviceCost = temperServiceValues(rule, target)
        goldOk = playerGold() >= serviceCost
        status = tostring(status or '') .. ' • ' .. l10n('NpcServiceResultValue',{value=tostring(resultValue)}) .. ' • ' .. l10n('NpcServiceCost',{cost=tostring(serviceCost)})
        if not goldOk then status = status .. ' • ' .. l10n('NpcServiceNotEnoughGold') end
    end
    local actionable = rule and rule.upgradeable and target ~= nil and canApply ~= false and toolOk == true and goldOk
    local showInList = rule and rule.upgradeable and status ~= l10n('SmithingTemperAlreadyBest')
    return {
        rule = rule,
        target = target,
        status = status,
        consumeMaterial = consumeMaterial,
        requirements = requirements,
        canApply = actionable,
        tool = tool,
        toolOk = toolOk,
        toolReq = toolReq,
        serviceCost = serviceCost,
        resultValue = resultValue,
        goldOk = goldOk,
        showInList = showInList,
    }
end

local function inventoryItems()
    local inv = Actor.inventory(self)
    local list = {}
    for _, t in ipairs({ Weapon, Armor }) do
        for _, item in ipairs(inv:getAll(t)) do
            local uiStatus = assessTemperDisplay(item)
            if uiStatus.showInList then
                local rec = uiStatus.rule and uiStatus.rule.record or nil
                if not rec then
                    local ok; ok, rec = pcall(t.record, item); if not ok then rec = nil end
                end
                list[#list + 1] = { item = item, rec = rec, name = displayName(item, rec), ui = uiStatus }
            end
        end
    end
    table.sort(list, function(a,b)
        if a.ui.canApply ~= b.ui.canApply then return a.ui.canApply == true end
        if string.lower(a.name) == string.lower(b.name) then
            return (tonumber((currentEntry(a.item) or {}).tier) or 0) < (tonumber((currentEntry(b.item) or {}).tier) or 0)
        end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return list
end

local function portableModeEnabled()
    local okSection, section = pcall(function()
        return storage.playerSection(common.smithingSettingsGroupKey)
    end)
    if not okSection or not section then return false end
    local ok, value = pcall(function()
        return section:get(common.smithingPortableModeSettingKey)
    end)
    return ok and value == true
end

local function destroyStationPrompt()
    if stationPrompt then stationPrompt:destroy(); stationPrompt = nil end
end

local function captureContextControls()
    if contextControlsCaptured then return end
    contextControlsCaptured = true
    if I.Controls and I.Controls.overrideCombatControls then
        pcall(I.Controls.overrideCombatControls, true)
    end
end

local function releaseContextControls()
    if not contextControlsCaptured then return end
    contextControlsCaptured = false
    if I.Controls and I.Controls.overrideCombatControls then
        pcall(I.Controls.overrideCombatControls, false)
    end
end

local function refreshContextControls()
    if portableModeEnabled() then
        releaseContextControls()
        return
    end
    if activeStation ~= nil or craftingMenuOpen then captureContextControls()
    else releaseContextControls() end
end

local function showStationPrompt(station)
    destroyStationPrompt()
    if not station then return end
    local key = station.kind == 'anvil' and 'SmithingHubAnvilPrompt' or 'SmithingHubForgePrompt'
    stationPrompt = ui.create({
        layer = 'HUD',
        type = ui.TYPE.Text,
        template = I.MWUI and I.MWUI.templates and I.MWUI.templates.textNormal or nil,
        props = {
            relativePosition = util.vector2(0.5, 0.72),
            anchor = util.vector2(0.5, 0.5),
            text = l10n(key),
            textSize = 18,
            textShadow = true,
        },
    })
end

local function setActiveStation(station)
    local oldKind = activeStation and activeStation.kind or nil
    local oldId = activeStation and activeStation.recordId or nil
    local newKind = station and station.kind or nil
    local newId = station and station.recordId or nil
    activeStation = station
    if oldKind ~= newKind or oldId ~= newId then showStationPrompt(station) end
    refreshContextControls()
end

local function matchPatternList(id, patterns)
    for _, pattern in ipairs(patterns or {}) do
        pattern = string.lower(tostring(pattern or ''))
        if pattern ~= '' and string.find(id, pattern, 1, true) then return pattern end
    end
    return nil
end

local function stationFromRayResult(result)
    local obj = result and result.hitObject
    if not obj then return nil end
    local okValid, valid = pcall(function() return obj:isValid() end)
    if not okValid or not valid then return nil end
    if not require('scripts.Requiem.world_focus').withinReach(result.hitPos or obj.position) then return nil end
    local okId, recordId = pcall(function() return obj.recordId end)
    if not okId then return nil end

    local id = string.lower(tostring(recordId or ''))
    local anvilPatterns = cfg.anvilRecordIdPatterns or { 'anvil' }
    local forgePatterns = cfg.forgeRecordIdPatterns or { 'forge' }
    local matched = matchPatternList(id, anvilPatterns)
    if matched then
        return { kind = 'anvil', recordId = id, object = obj, matched = matched }
    end
    matched = matchPatternList(id, forgePatterns)
    if matched then
        return { kind = 'forge', recordId = id, object = obj, matched = matched }
    end

    -- Backwards-compatible catch-all. If a custom station only exists in the old
    -- list, infer its role from the id and otherwise treat it as an anvil-style hub.
    matched = matchPatternList(id, cfg.stationRecordIdPatterns or {})
    if matched then
        local kind = string.find(id, 'forge', 1, true) and 'forge' or 'anvil'
        return { kind = kind, recordId = id, object = obj, matched = matched }
    end
    return nil
end

local function stationRayEndpoints()
    return require('scripts.Requiem.world_focus').rayEndpoints()
end

-- Synchronous rendering rays are legal from input callbacks in OpenMW 0.51.
-- This path makes the Ready Weapon action reliable even if the asynchronous HUD
-- scan has not completed yet. Never call this from onUpdate.
local function detectAimedStationFromInput()
    if cfg.requireForge == false then return { kind = 'anvil', recordId = '<requireForge=false>' } end
    local from, to = stationRayEndpoints()
    local result = nearby.castRenderingRay(from, to, { ignore = self.object })
    return stationFromRayResult(result)
end

local function applyStationScanResult(station, elapsed)
    if station then
        stationMissTime = 0
        setActiveStation(station)
        return
    end

    if activeStation then
        stationMissTime = stationMissTime + (elapsed or tonumber(cfg.stationScanInterval) or 0.05)
        if stationMissTime < (tonumber(cfg.stationGraceTime) or 0.35) then
            refreshContextControls()
            return
        end
    end
    stationMissTime = 0
    setActiveStation(nil)
end

local function scanStation(elapsed)
    if portableModeEnabled() then
        stationMissTime = 0
        setActiveStation(nil)
        return
    end
    if craftingMenuOpen or element then
        destroyStationPrompt()
        refreshContextControls()
        return
    end
    if stationRayPending then
        refreshContextControls()
        return
    end

    -- OpenMW 0.51 forbids castRenderingRay from onUpdate. Use the asynchronous
    -- rendering-ray API for crosshair HUD detection instead.
    local from, to = stationRayEndpoints()
    stationRayPending = true
    stationRaySerial = stationRaySerial + 1
    local requestSerial = stationRaySerial
    nearby.asyncCastRenderingRay(async:callback(function(result)
        if requestSerial ~= stationRaySerial then return end
        stationRayPending = false
        if portableModeEnabled() or craftingMenuOpen or element then
            if portableModeEnabled() then setActiveStation(nil) end
            return
        end
        applyStationScanResult(stationFromRayResult(result), elapsed)
    end), from, to, { ignore = self.object })
end

local function destroyUi()
    windows.finish()
    hubWindow.finish()
    hubHints.destroy()
    toolUiGeneration=toolUiGeneration+1;hoveredHammer=nil
    itemPicker.hideTooltip()
    itemPicker.unregisterKeyboardMenu('smithing-tempering')
    if element then element:destroy(); element = nil end
    displayedTemperItems={}
    if ownsInterfaceMode and I.UI and I.UI.removeMode then pcall(I.UI.removeMode, 'Interface') end
    ownsInterfaceMode = false
end

local function text(label, width, header, height, alignment)
    return {
        type=ui.TYPE.Text, template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={text=itemPicker.cleanDisplayText(label),autoSize=width==nil,
            size=width and util.vector2(width,height or 28) or nil,
            textSize=header and 18 or 14,textAlignH=alignment or ui.ALIGNMENT.Start,
            textAlignV=ui.ALIGNMENT.Center,textShadow=true,multiline=true,wordWrap=true},
    }
end

local function button(label, fn, width)
    return {
        type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
        props={text=itemPicker.cleanDisplayText(label),autoSize=false,size=util.vector2(width or 120,28),textSize=15,
            textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center},
        events={mouseClick=async:callback(function() if fn then fn() end;return false end)},
    }
end

local function logicalViewport()
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer=index and ui.layers[index]
    return layer and layer.size and layer.size.x>0 and layer.size.y>0 and layer.size or ui.screenSize()
end

local function layoutMetrics()
    local viewport=logicalViewport()
    local resultHeight=112+(serviceMode and 28 or 0)
    local base=26+36+122+resultHeight+28+5*4+24
    local available=windows.defaults(viewport,not serviceMode).availableHeight
    local cardHeight=itemPicker.readingHeight(available,base-80+68,80)
    base=base+cardHeight-80;resultHeight=resultHeight+cardHeight-80
    local m=windows.smithingMetrics(viewport,not serviceMode,base)
    m.resultHeight,m.resultCardHeight=resultHeight,cardHeight
    return m
end

local function windowShell(content,width,height,name)
    local shell=itemPicker.fixedWindow(content,width,height,{layer='Windows',fixed=true,gap=4,
        padding={left=12,right=12,top=10,bottom=10},arrange=ui.ALIGNMENT.Start})
    shell.name=name
    return shell
end

local rebuild

requiredHammerName = function(req)
    if not req then return '-' end
    local rec = itemPicker.recordInfo(req.recordId)
    return tostring(rec and rec.name or req.recordId or '?')
end

hammerStateForTarget = function(target)
    local hammers = smithingTools.inventoryHammers(self)
    local tool = smithingTools.select(hammers, selectedHammerId)
    if tool then selectedHammerId = tool.recordId end
    if not target then return hammers, tool, true, nil end
    local tier = (cfg.tiers or {})[target]
    local skill = tier and tonumber(tier.skill) or 0
    local ok, req = smithingTools.qualifies(tool, skill)
    return hammers, tool, ok, req
end

local function inventoryCount(recordId)
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    local ok, count = pcall(function() return inv:countOf(recordId) end)
    return ok and math.max(0, math.floor(tonumber(count) or 0)) or 0
end

playerGold = function()
    local inv = Actor.inventory(self)
    if not inv then return 0 end
    local ok, value = pcall(function() return inv:countOf('gold_001') end)
    return ok and math.max(0, math.floor(tonumber(value) or 0)) or 0
end

temperServiceValues = function(rule, target)
    local tier = target and (cfg.tiers or {})[target] or nil
    if not rule or not tier then return 0, 0 end
    local mult = rules.improvementMultiplier(self, rule, tier, serviceMode)
    local resultValue = servicePricing.smithingTemperValue(rule.record or rule.originalRecordId, mult)
    return resultValue, servicePricing.serviceCost(resultValue, 'smithing')
end

local function awardTemperingXp(value)
    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.addSkillXp) ~= 'function' then return 0.0 end
    local breakdown = smithingXp.breakdown(value, 'tempering')
    local rawXp = math.max(0.0, tonumber(breakdown.xp) or 0.0)
    if rawXp <= 0.0 then return 0.0 end
    local learning = 1.0
    if type(leveling.getSkillProgress) == 'function' then
        local okProgress, progress = pcall(leveling.getSkillProgress, 'armorer')
        if okProgress and type(progress) == 'table' then
            learning = math.max(0.0, tonumber(progress.learningMultiplier) or 1.0)
        end
    end
    local xp = rawXp * learning
    local ok = pcall(leveling.addSkillXp, 'armorer', xp)
    if DEBUG and ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SmithingXP] TEMPER | raw %.3f x learning %.2f => +%.3f | complexity=%s x%.2f | material=%s x%.2f | action x%.2f',
            rawXp, learning, xp,
            tostring(breakdown.complexity), tonumber(breakdown.complexityFactor) or 1.0,
            tostring(breakdown.material), tonumber(breakdown.materialMultiplier) or 1.0,
            tonumber(breakdown.actionMultiplier) or 1.0
        )) end
    end
    return ok and xp or 0.0
end

local function captureEquipmentUse(item)
    local slots = {}
    local ok, equipment = pcall(Actor.getEquipment, self)
    if ok and type(equipment) == 'table' then
        for slot, equipped in pairs(equipment) do
            if equipped and tostring(equipped.id) == tostring(item.id) then
                slots[#slots + 1] = slot
            end
        end
    end
    local selected = false
    local okSelected, selectedItem = pcall(Actor.getSelectedEnchantedItem, self)
    if okSelected and selectedItem and tostring(selectedItem.id) == tostring(item.id) then selected = true end
    return slots, selected
end

local function applyProtectedUpgrade(item, rule, target, tier, mult, toolToken, result)
    local wasService=result and result.serviceMode==true
    ledger[tostring(item.id)] = {
        recordId = tostring(rule.originalRecordId or item.recordId),
        originalRecordId = tostring(rule.originalRecordId or item.recordId),
        tier = target,
        multiplier = mult,
        material = rule.material,
        artifact = rule.artifact == true,
        preserveRecordId = true,
        qualityNameKey = tier.nameKey,
        qualityShortNameKey = tier.shortNameKey,
        displayVersion = 2,
        protectedToolToken = toolToken,
    }
    syncCache(toolToken)
    ui.showMessage(l10n('SmithingTemperImproved', { item = displayName(item, rule.record), quality = l10n(tier.nameKey) })..(wasService and (' · '..l10n('NpcServicePaid',{cost=tostring(result.serviceCost or 0)})) or ''), {showInDialogue=false})
    if I.InventoryExtender and I.InventoryExtender.refresh then
        pcall(I.InventoryExtender.refresh)
    end
    if not wasService then awardTemperingXp(rule.originalRecordId or item.recordId) end
    if DEBUG then
        local kind = Weapon.objectIsInstance(item) and 'weapon' or (Armor.objectIsInstance(item) and 'armor' or '?')
        if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] UPGRADE PROTECTED | kind=%s | %s | object=%s | material=%s | tier=%d | x%.3f',
            kind, tostring(rule.originalRecordId or item.recordId), tostring(item.id), tostring(rule.material), target, mult)) end
        pendingCacheVerify = { remaining=0.10, item=item, objectKey=tostring(item.id), expected=mult }
    end
    if element then rebuild() end
end

local function requestProtectedUpgrade(item, rule, target, tier, mult, requirements, tool, toolReq)
    protectedRequestSerial = protectedRequestSerial + 1
    local token = protectedRequestSerial
    pendingUpgrade = true
    pendingProtectedUpgrade = {
        token = token,
        item = item,
        rule = rule,
        target = target,
        tier = tier,
        mult = mult,
    }
    core.sendGlobalEvent('RequiemSmithingConsumeProtectedMaterials', {
        actor = self,
        item = item,
        token = token,
        ingredients = copy(requirements or {}),
        toolRecordId = tool and tool.recordId or nil,
        toolItem = tool and tool.item or nil,
        requiredToolQuality = toolReq and toolReq.quality or 0,
        serviceMode = serviceMode, serviceActor = serviceActor, multiplier = mult, tier = target,
    })
end

local function futureTemperPreview(item,rule,target)
    if not item or not rule or not target then return nil end
    local tier=(cfg.tiers or {})[target]
    if not tier then return nil end
    local futureMult=rules.improvementMultiplier(self,rule,tier,serviceMode)
    local currentMult=tonumber((currentEntry(item) or {}).multiplier) or 1.0
    if currentMult<=0 then currentMult=1.0 end
    local ratio=futureMult/currentMult
    local baseName=tostring((rule.record and rule.record.name) or item.recordId or '?')
    local futureName=baseName
    if tier.shortNameKey then futureName=futureName..' ['..l10n(tier.shortNameKey)..']' end
    local value
    if not rule.preserveRecordId then value=servicePricing.smithingTemperValue(rule.record or rule.originalRecordId,futureMult) end
    local spec=itemPicker.itemTooltipSpec(item,{weaponSummary=true,title=futureName,
        damageMultiplier=ratio,armorMultiplier=ratio,resultValue=value,width=420})
    if Armor.objectIsInstance(item) then
        spec.rows[#spec.rows+1]={label=l10n('ItemPickerQuality'),value=l10n(tier.nameKey)}
    end
    if rule.record and rule.record.enchant and rule.record.enchant~='' then
        local lines={}
        require('scripts.Requiem.inventory_window_details').enchantmentLines(item,rule.record,lines)
        for _,line in ipairs(lines) do spec.rows[#spec.rows+1]={label=line} end
    end
    return {name=futureName,icon=spec.icon,multiplier=futureMult,ratio=ratio,tooltip=spec}
end

local function improve(item)
    if pendingUpgrade then return end
    local rule, target, _status, consumeMaterial, requirements, canApply = statusFor(item)
    if not rule.upgradeable or not target or canApply == false then return end
    local tier = (cfg.tiers or {})[target]
    if not tier then return end
    local tool, toolOk, toolReq = nil, true, nil
    if not serviceMode then
        local _hammers
        _hammers, tool, toolOk, toolReq = hammerStateForTarget(target)
        if not toolOk then
            ui.showMessage(l10n('SmithingToolActionBlocked'), {showInDialogue=false})
            return
        end
    else
        local _resultValue, serviceCost = temperServiceValues(rule, target)
        if playerGold() < serviceCost then ui.showMessage(l10n('NpcServiceNotEnoughGold'), {showInDialogue=false}); return end
    end
    local mult = rules.improvementMultiplier(self, rule, tier, serviceMode)
    requirements = consumeMaterial == false and {} or (requirements or materialRequirements(rule))

    if rule.preserveRecordId then
        requestProtectedUpgrade(item, rule, target, tier, mult, requirements, tool, toolReq)
        return
    end

    local equippedSlots, selectedEnchanted = captureEquipmentUse(item)
    pendingUpgrade = true
    core.sendGlobalEvent('RequiemSmithingApplyVariant', {
        actor = self,
        item = item,
        originalRecordId = tostring(rule.originalRecordId or item.recordId),
        oldObjectKey = tostring(item.id),
        tier = target,
        multiplier = mult,
        material = rule.material,
        artifact = rule.artifact == true,
        ingredients = copy(requirements),
        toolRecordId = tool and tool.recordId or nil,
        toolItem = tool and tool.item or nil,
        requiredToolQuality = toolReq and toolReq.quality or 0,
        equippedSlots = equippedSlots,
        selectedEnchanted = selectedEnchanted,
        qualityNameKey = tier.nameKey,
        qualityShortNameKey = tier.shortNameKey,
        displayName = displayName(item, rule.record),
        serviceMode = serviceMode, serviceActor = serviceActor,
    })
end

-- Companion tool choices remain live beside the main menu; there is no modal shield.
local function hammerList(hammers,requiredSkill,hasRequirement,requirement,metrics)
    local generation=toolUiGeneration
    local width=metrics.sideWidth-28
    local function active()
        return generation==toolUiGeneration and element~=nil and ownsInterfaceMode
            and not pendingUpgrade and not serviceMode and currentView=='temper'
            and I.UI and I.UI.getMode and I.UI.getMode()=='Interface'
    end
    local rows={}
    for _,tool in ipairs(hammers) do
        local id=tool.recordId
        local available
        if hasRequirement then available=smithingTools.qualifies(tool,requiredSkill)==true end
        local condition=tostring(math.floor(tonumber(tool.condition) or 0))..'/'..tostring(math.floor(tonumber(tool.maxCondition) or 0))
        local row=itemPicker.itemRow {
            width=width,height=metrics.hammerHeight,icon=tool.record and tool.record.icon or nil,iconSize=math.min(44,metrics.hammerHeight-4),
            title=tostring((tool.record and tool.record.name) or id),wrapTitle=true,
            detail=l10n('ItemPickerCondition')..': '..condition,
            selected=id==selectedHammerId,available=available,
            onClick=function()
                if not active() then return end
                for _,current in ipairs(smithingTools.inventoryHammers(self)) do
                    if current.recordId==id then selectedHammerId=id;rebuild();return end
                end
            end,
        }
        row.name='temperHammer.'..id
        row.events.mouseMove=async:callback(function(event)
            if active() then
                hoveredHammer=id
                local spec=itemPicker.itemTooltipSpec(tool.item) or {title=(tool.record and tool.record.name) or id}
                spec.width=500;spec.viewport=metrics.viewport
                spec.footer=hasRequirement and (l10n('SmithingToolRequired',{tool=requiredHammerName(requirement)})
                    ..' • '..l10n(available and 'SmithingToolSuitable' or 'SmithingToolTooWeak'))
                    or l10n('SmithingToolNoCurrentRequirement')
                itemPicker.showTooltip('temper-hammer|'..id,event and event.position,spec)
            end
            return false
        end)
        row.events.focusLoss=async:callback(function()
            if generation==toolUiGeneration and hoveredHammer==id then hoveredHammer=nil;itemPicker.hideTooltip() end
            return false
        end)
        rows[#rows+1]=row
    end
    if #rows==0 then rows[1]=text(l10n('SmithingToolNone'),width,false) end
    local list={type=ui.TYPE.Flex,name='temperHammerRows',
        props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start,autoSize=false,size=util.vector2(width,metrics.sideHeight-56)},content=ui.content(rows)}
    local title=text(l10n('SmithingToolHeader'),width,true,28)
    local panel=windowShell({title,list},
        metrics.sideWidth,metrics.sideHeight,'temperHammerList')
    panel.events={
        mouseMove=async:callback(function()if active() then hoveredHammer='panel' end;return false end),
        focusLoss=async:callback(function()
            if generation==toolUiGeneration and hoveredHammer=='panel' then hoveredHammer=nil end
            return false
        end),
    }
    return panel,title
end

local function buildTemperLayout()
    windows.setActions({{id='improve',label=l10n('SmithingTemperImproveButton'),key='E',enabled=false},
        {id='close',label=l10n('SmithingTemperClose'),key='Escape',run=destroyUi}})
    local metrics=layoutMetrics()
    local width,innerWidth=metrics.bodyWidth,metrics.innerWidth
    local rowWidth=innerWidth-30
    VISIBLE_ROWS=metrics.visibleRows
    layoutViewportWidth,layoutViewportHeight=metrics.viewport.x,metrics.viewport.y
    local generation=toolUiGeneration
    local function active()
        return generation==toolUiGeneration and element~=nil and ownsInterfaceMode and not pendingUpgrade
            and currentView=='temper' and I.UI and I.UI.getMode and I.UI.getMode()=='Interface'
    end
    local items = inventoryItems()
    displayedTemperItems=items
    local maxOffset = math.max(0, #items - VISIBLE_ROWS)
    scrollOffset = math.max(0, math.min(scrollOffset, maxOffset))

    local first = scrollOffset + 1
    local last = math.min(#items, first + VISIBLE_ROWS - 1)
    local selectedRow = nil
    for _, row in ipairs(items) do
        if temperKey(row.item) == tostring(selectedTemperKey or '') then selectedRow = row; break end
    end
    if not selectedRow and items[first] then
        selectedRow = items[first]
        selectedTemperKey = temperKey(selectedRow.item)
    end

    local rows={}
    for i=first,last do
        local row=items[i]
        local count=tonumber(row.item.count) or 1
        rows[#rows+1]=itemPicker.itemRow {
            width=rowWidth,height=58,icon=row.rec and row.rec.icon or nil,iconSize=42,
            title=row.name,detail=row.ui and row.ui.status or '',wrapTitle=true,wrapDetail=true,
            rightText=count>1 and ('x'..tostring(count)) or '',rightWidth=32,
            available=row.ui~=nil and row.ui.canApply==true and not pendingUpgrade,
            selected=temperKey(row.item)==tostring(selectedTemperKey or ''),
            tooltipSpec=function()if active() then hoveredHammer=nil;return itemPicker.itemTooltipSpec(row.item,{weaponSummary=true,title=row.name}) end end,
            tooltipKey='temper-current|'..temperKey(row.item),
            onClick=function()if active() then selectedTemperKey=temperKey(row.item);rebuild() end end,
        }
    end
    if #items==0 then rows[1]=text(l10n('SmithingTemperNoItems'),rowWidth,false) end
    local listRows={type=ui.TYPE.Flex,props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Start,autoSize=false,
        size=util.vector2(rowWidth,metrics.listHeight)},content=ui.content(rows)}
    local scrollbar=itemPicker.verticalScrollbar {
        totalRows=#items,visibleRows=VISIBLE_ROWS,offset=scrollOffset,maxOffset=maxOffset,width=22,height=metrics.listHeight,
        onPointerFocus=function(focused)if focused and active() then hoveredHammer=nil end end,
        onOffsetChanged=function(value)if active() then scrollOffset=value;selectedTemperKey=nil;rebuild() end end,
    }
    local listBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Start,autoSize=false,
            size=util.vector2(innerWidth,metrics.listHeight)},content=ui.content({listRows,scrollbar})},
    },width,metrics.listHeight+10,{padding={left=8,right=8,top=5,bottom=5}})
    listBlock.name='temperItemList'

    local uiStatus=selectedRow and (selectedRow.ui or assessTemperDisplay(selectedRow.item)) or {}
    local rule,target,status=uiStatus.rule,uiStatus.target,uiStatus.status
    local canApply=uiStatus.canApply
    local materialRows={}
    for _,req in ipairs(uiStatus.requirements or {}) do
        local rec=itemPicker.recordInfo(req.recordId)
        local have=inventoryCount(req.recordId)
        local need=math.max(0,math.floor(tonumber(req.count) or 0))
        materialRows[#materialRows+1]=itemPicker.itemRow {
            width=innerWidth,height=44,icon=rec and rec.icon or nil,iconSize=32,
            title=materialName(req),detail=l10n('SmithingCraftIngredientCount',{have=tostring(have),need=tostring(need)}),
            available=have>=need,tooltipKey='temper-material|'..tostring(req.recordId),
            tooltipSpec=function()if active() then hoveredHammer=nil;return itemPicker.recordTooltipSpec(req.recordId,{weaponSummary=true}) end end,
        }
    end
    if #materialRows==0 then materialRows[1]=text('-',innerWidth,false) end
    local materialsBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content({
            text(l10n('SmithingTemperMaterialsHeader'),innerWidth,true,20),
            {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start,
                autoSize=false,size=util.vector2(innerWidth,90)},content=ui.content(materialRows)},
        })},
    },width,122,{padding={left=8,right=8,top=5,bottom=5}})

    local previewContent={text(l10n('SmithingTemperPreviewHeader'),innerWidth,true,20)}
    local preview=selectedRow and target and futureTemperPreview(selectedRow.item,rule,target) or nil
    if preview then
        local spec=preview.tooltip or {title=preview.name,icon=preview.icon,rows={}}
        spec.title=preview.name;spec.icon=preview.icon or (selectedRow.rec and selectedRow.rec.icon) or spec.icon
        local row=itemPicker.resultCard(spec,{
            width=innerWidth,height=metrics.resultCardHeight,update=function()if element then element:update() end end,
            available=canApply==true and not pendingUpgrade,
        })
        row.name='temperResultPreview';previewContent[#previewContent+1]=row
        if serviceMode then
            local resultValue,serviceCost=temperServiceValues(rule,target)
            previewContent[#previewContent+1]=text(l10n('NpcServiceResultValue',{value=tostring(resultValue)})..' · '..l10n('NpcServiceCost',{cost=tostring(serviceCost)})..' · '..l10n('NpcServiceGoldHave',{have=tostring(playerGold())}),innerWidth,false,26)
        end
    else
        previewContent[#previewContent+1]=text(selectedRow and (l10n('SmithingTemperPreviewUnavailable')..' '..tostring(status or ''))
            or l10n('SmithingTemperNoItems'),innerWidth,false,44)
    end
    local previewBlock=itemPicker.area({
        {type=ui.TYPE.Flex,props={horizontal=false,gap=2,arrange=ui.ALIGNMENT.Start},content=ui.content(previewContent)},
    },width,metrics.resultHeight,{padding={left=8,right=8,top=5,bottom=5},alpha=0.30})
    local footer={type=ui.TYPE.Flex,props={horizontal=true,gap=8,align=ui.ALIGNMENT.Center,arrange=ui.ALIGNMENT.Center,
        autoSize=false,size=util.vector2(width,28)},content=ui.content({
        text(#items>0 and (tostring(first)..'–'..tostring(last)..' / '..tostring(#items)) or '0 / 0',80,false),
    })}
    windows.setActions({{id='improve',label=l10n('SmithingTemperImproveButton'),key='E',enabled=not not(target and canApply and not pendingUpgrade),
        run=function()if active()and selectedRow and target and canApply then improve(selectedRow.item)end end},
        {id='close',label=l10n('SmithingTemperClose'),key='Escape',run=destroyUi}})
    local content={
        text(serviceMode and l10n('NpcSmithingTitle') or l10n('SmithingTemperTitle'),width,true,26,ui.ALIGNMENT.Center),
        text(serviceMode and l10n('NpcSmithingSubtitle') or l10n('SmithingTemperSubtitle'),width,false,36,ui.ALIGNMENT.Center),
        listBlock,materialsBlock,previewBlock,footer,
    }
    local main=windowShell(content,metrics.mainWidth,metrics.height,'temperMainWindow')
    main.events={mouseMove=async:callback(function()
        if active() and hoveredHammer then hoveredHammer=nil;itemPicker.hideTooltip() end
        return false
    end)}
    local tools,toolsTitle
    if not serviceMode then
        local hammers,_,_,toolReq=hammerStateForTarget(target)
        local tier=target and (cfg.tiers or {})[target]
        tools,toolsTitle=hammerList(hammers,tier and tonumber(tier.skill) or 0,target~=nil,toolReq,metrics)
    end
    return windows.smithingWindows(main,content[1],tools,toolsTitle,metrics,rebuild,'temperWindows')
end

local openCraftingProfession
local openTempering

local function buildHubLayout()
    local choices = {}
    local allActions = hubSource == 'portable' or hubSource == 'inventory-hammer' or hubSource == 'npc-service'
    if hubSource == 'anvil' or allActions then
        choices[#choices + 1] = { label=l10n('SmithingHubCraftButton'), onClick=function() openCraftingProfession('Requiem Smithing') end }
    end
    if hubSource == 'anvil' or allActions then
        choices[#choices + 1] = { label=l10n('SmithingHubTemperButton'), onClick=function() openTempering(hubSource) end }
    end
    if hubSource == 'forge' or allActions then
        choices[#choices + 1] = { label=l10n('SmithingHubSmeltButton'), onClick=function() openCraftingProfession('Requiem Smelting') end }
    end

    -- choicePanel has a compact single-line heading. The long service/station
    -- explanations were clipped around their centre in the narrow hub; the
    -- action rows already describe what can be done here.
    local title = l10n(serviceMode and 'NpcSmithingTitle' or 'SmithingHubTitle')
    local screen=logicalViewport()
    layoutViewportWidth,layoutViewportHeight=screen.x,screen.y
    local inset=hubHints.update(screen,{{id='close',label=l10n('SmithingTemperClose'),key='Escape',run=destroyUi}})
    return contextUi.choicePanel(title,choices,{width=310,layer=UI_LAYER,window=hubWindow,screen=screen,resize=rebuild,bottomInset=inset})
end

local function buildLayout()
    if currentView == 'hub' then return buildHubLayout() end
    return buildTemperLayout()
end

rebuild = function()
    toolUiGeneration=toolUiGeneration+1
    itemPicker.hideTooltip()
    if element then
        -- Match the alchemy window lifecycle: updating the existing root keeps
        -- scrollbar mouse capture alive across offset changes. Recreating the
        -- whole window here made a held thumb stop after exactly one row.
        element.layout = buildLayout()
        element:update()
    else
        element = ui.create(buildLayout(), { noWarnUnused = true })
        modeFrames = 2
    end
    itemPicker.registerKeyboardMenu('smithing-tempering',function() return element~=nil end)
end

local function canOpenCustomUi()
    if element or craftingMenuOpen then return false end
    if I.UI and I.UI.getMode and I.UI.getMode() ~= nil then return false end
    return true
end

local function openHub(source)
    if source == 'inventory-hammer' then
        if element or craftingMenuOpen then return end
        -- ItemUsage arrives with inventory open. Close it now; rebuild acquires
        -- the empty Interface host through the existing deferred menu lifecycle.
        if not I.UI or not I.UI.setMode or not pcall(I.UI.setMode, nil) then return end
    elseif not canOpenCustomUi() then return end
    serviceMode=false
    serviceActor=nil
    currentView = 'hub'
    hubSource = source or 'portable'
    scrollOffset = 0
    destroyStationPrompt()
    rebuild()
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('[Requiem:SmithingHub] OPEN | source=%s', tostring(hubSource))) end
    end
end

local function openServiceHub(data)
    if element or craftingMenuOpen then return false end
    serviceMode=true
    serviceActor=type(data)=='table' and data.serviceActor or nil
    currentView='hub'
    hubSource='npc-service'
    scrollOffset=0
    selectedTemperKey=nil
    selectedHammerId=nil
    destroyStationPrompt()
    rebuild()
    if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:SmithingHub] NPC SERVICE OPEN | actor=%s',tostring(serviceActor))) end end
    return true
end

openTempering = function(source)
    if craftingMenuOpen then return end
    if not element and I.UI and I.UI.getMode and I.UI.getMode() ~= nil then return end
    hubWindow.finish()
    hubHints.destroy()
    currentView = 'temper'
    hubSource = source or hubSource
    scrollOffset = 0
    rebuild()
    if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] Menu requested | source=%s', tostring(hubSource or 'direct'))) end end
end

openCraftingProfession = function(profession)
    if craftingMenuOpen then return end
    craftingMenuOpen = true
    destroyStationPrompt()
    destroyUi()
    refreshContextControls()
    craftingUi.open(profession, function()
        craftingMenuOpen = false
        setActiveStation(nil)
        destroyStationPrompt()
        releaseContextControls()
    end, { serviceMode=serviceMode, serviceActor=serviceActor })
    if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:SmithingHub] NATIVE CRAFTING OPEN | %s', tostring(profession))) end end
end

local function tryOpen()
    if portableModeEnabled() then
        openHub('portable')
        return
    end
    local station = activeStation
    if not station then
        ui.showMessage(l10n('SmithingTemperNeedForge'), {showInDialogue=false})
        return
    end
    openHub(station.kind)
end

-- v0.96z80r: ToggleWeapon/F contextual station handling moved to the shared
-- Requiem context-actions player script so anvils, containers and alchemy tools
-- use one prompt/input owner.

local function restoreDurability()
    -- v0.55a: ItemData.condition is writable from GLOBAL or an item self
    -- script, but not from this PLAYER script for arbitrary inventory items.
    -- The actual durability suppression now lives in smithing_upgrade_global.lua.
    -- Keep this no-op so older onUpdate flow remains save/architecture neutral.
    return
end

local function restoreVariantUse(data)
    local newItem = data and data.newItem
    if not newItem then return end
    local okValid, valid = pcall(function() return newItem:isValid() end)
    if not okValid or not valid then return end

    local slots = data.equippedSlots or {}
    if #slots > 0 then
        local ok, equipment = pcall(Actor.getEquipment, self)
        if ok and type(equipment) == 'table' then
            for _, slot in ipairs(slots) do equipment[slot] = newItem end
            pcall(Actor.setEquipment, self, equipment)
        end
    end
    if data.selectedEnchanted == true then pcall(Actor.setSelectedEnchantedItem, self, newItem) end
end

local function onProtectedMaterialsResult(data)
    local pending = pendingProtectedUpgrade
    if not pending or tonumber(data and data.token) ~= tonumber(pending.token) then return end
    pendingProtectedUpgrade = nil
    pendingUpgrade = false
    if data and data.ok == true then
        local okValid, valid = pcall(function() return pending.item:isValid() end)
        if okValid and valid then
            selectedTemperKey = nil
            applyProtectedUpgrade(pending.item, pending.rule, pending.target, pending.tier, data.multiplier, pending.token, data)
            return
        end
    end
    local reason=tostring(data and data.reason or 'unknown')
    if reason=='not-enough-gold' then
        ui.showMessage(l10n('NpcServiceNotEnoughGold'), {showInDialogue=false})
    elseif reason=='missing_tool' or reason=='tool_too_weak' then
        ui.showMessage(l10n('SmithingToolActionBlocked'), {showInDialogue=false})
    else
        ui.showMessage(l10n('SmithingTemperMaterialTransactionFailed'), {showInDialogue=false})
    end
    if DEBUG then
        if requiemDebugEnabled() then print('[Requiem:Tempering] PROTECTED MATERIAL TRANSACTION FAILED | ' .. reason) end
    end
    if element then rebuild() end
end

local function onVariantApplied(data)
    pendingUpgrade = false
    selectedTemperKey = nil
    local newItem = data and data.newItem
    restoreVariantUse(data or {})
    local quality = data and data.qualityNameKey and l10n(data.qualityNameKey) or tostring(data and data.tier or '?')
    ui.showMessage(l10n('SmithingTemperImproved', { item = tostring(data and data.displayName or data and data.originalRecordId or '?'), quality = quality })..((tonumber(data and data.serviceCost) or 0)>0 and (' · '..l10n('NpcServicePaid',{cost=tostring(data.serviceCost)})) or ''), {showInDialogue=false})
    if not (data and data.serviceMode==true) then awardTemperingXp(data and (data.originalRecordId or data.generatedRecordId)) end
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] UPGRADE STACK-SAFE | kind=%s | original=%s | generated=%s | object=%s | material=%s | tier=%d | x%.3f',
            tostring(data and data.equipmentType or '?'), tostring(data and data.originalRecordId), tostring(data and data.generatedRecordId), tostring(newItem and newItem.id),
            tostring(data and data.material), tonumber(data and data.tier) or 0, tonumber(data and data.multiplier) or 1.0)) end
        if newItem then
            pendingCacheVerify = { remaining=0.10, item=newItem, objectKey=tostring(newItem.id), expected=tonumber(data.multiplier) or 1.0 }
        end
    end
    if element then rebuild() end
end

local function onVariantFailed(data)
    pendingUpgrade = false
    local reason = tostring(data and data.reason or 'unknown')
    if reason == 'not-enough-gold' then
        ui.showMessage(l10n('NpcServiceNotEnoughGold'), {showInDialogue=false})
    elseif reason == 'missing_material' then
        ui.showMessage(l10n('SmithingTemperMaterialTransactionFailed'), {showInDialogue=false})
    elseif reason == 'missing_tool' or reason == 'tool_too_weak' then
        ui.showMessage(l10n('SmithingToolActionBlocked'), {showInDialogue=false})
    else
        ui.showMessage(l10n('SmithingTemperVariantFailed'), {showInDialogue=false})
    end
    if DEBUG then if requiemDebugEnabled() then print('[Requiem:Tempering] STACK-SAFE UPGRADE FAILED | ' .. tostring(data and data.reason or 'unknown')) end end
    if element then rebuild() end
end

local function onUpdate(dt)
    local delta = tonumber(dt) or 0
    craftingUi.update(delta)
    craftingTooltips.register()

    -- v0.96z80r: world-station hover/input is owned by context_actions_player.lua.
    -- Keep the legacy detector helpers only for compatibility/debug; do not run them here.

    durabilityTimer = durabilityTimer - delta
    if pendingCacheVerify then
        pendingCacheVerify.remaining = pendingCacheVerify.remaining - delta
        if pendingCacheVerify.remaining <= 0 then
            local observed = tonumber(upgradeCache.multiplier(pendingCacheVerify.item)) or 1.0
            if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] CACHE VERIFY | object=%s | expected=x%.3f | observed=x%.3f',
                pendingCacheVerify.objectKey, pendingCacheVerify.expected, observed)) end
            pendingCacheVerify = nil
        end
    end
    if durabilityTimer <= 0 then durabilityTimer = tonumber(cfg.durabilityRefreshSeconds) or 0.5; restoreDurability() end
    if modeFrames then
        modeFrames = modeFrames - 1
        if modeFrames <= 0 then
            modeFrames=nil
            if element and element.layout and I.UI and I.UI.addMode then
                local ok = pcall(I.UI.addMode, 'Interface', { windows = {} })
                ownsInterfaceMode = ok
            end
        end
    end
    -- Service smithing keeps Dialogue under our Interface mode. Esc reveals
    -- Dialogue instead of nil, so close the custom hub/tempering window whenever
    -- Interface is no longer the active host.
    if element and ownsInterfaceMode and I.UI and I.UI.getMode then
        local mode=I.UI.getMode()
        if mode~='Interface' then
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:SmithingHub] CLOSE | host-mode-lost | current=%s | service=%s',tostring(mode),tostring(serviceMode))) end end
            destroyUi()
        end
    end
end

local function onFrame()
    hubHints.onFrame()
    windows.onFrame()
    if craftingUi.onFrame then craftingUi.onFrame() end
    if element and ownsInterfaceMode and I.UI and I.UI.getMode and I.UI.getMode()~='Interface' then destroyUi() end
    if element then
        local viewport=logicalViewport()
        if viewport.x~=layoutViewportWidth or viewport.y~=layoutViewportHeight then rebuild() end
    end
    local pressed = gameplayInput.booleanAction(common.smithingActionKey)
    if portableModeEnabled() and pressed and not portablePressedLastFrame then
        openHub('portable')
    end
    portablePressedLastFrame = pressed
end

local function onMouseWheel(vertical, horizontal)
    if craftingUi.isOpen and craftingUi.isOpen() then
        craftingUi.onMouseWheel(vertical,horizontal)
        return
    end
    if not element or currentView~='temper' or pendingUpgrade or not ownsInterfaceMode then return end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return end
    if hoveredHammer then return end
    local items=inventoryItems()
    local maxOffset=math.max(0,#items-VISIBLE_ROWS)
    local nextOffset=itemPicker.wheelOffset(scrollOffset,maxOffset,vertical)
    if nextOffset~=scrollOffset then
        scrollOffset=nextOffset
        selectedTemperKey=nil
        rebuild()
    end
end

local function onKeyPress(key)
    if hubHints.onKeyPress(key)then return true end
    if windows.onKeyPress and windows.onKeyPress(key)then return true end
    if craftingUi.isOpen and craftingUi.isOpen() then
        return craftingUi.onKeyPress(key)
    end
    if not element or currentView~='temper' or pendingUpgrade or not ownsInterfaceMode then return end
    if not (I.UI and I.UI.getMode) or I.UI.getMode()~='Interface' then return end
    if not itemPicker.keyboardAllowed('smithing-tempering') then return end
    local direction=itemPicker.navigationDirection(key)
    if not direction then return end
    if hoveredHammer then
        local hammers=smithingTools.inventoryHammers(self)
        local selectedIndex=1
        for index,tool in ipairs(hammers) do if tool.recordId==selectedHammerId then selectedIndex=index;break end end
        local tool=hammers[math.max(1,math.min(#hammers,selectedIndex+direction))]
        if tool and tool.recordId~=selectedHammerId then selectedHammerId=tool.recordId;rebuild() end
        return true
    end
    local selectedIndex=nil
    for index,row in ipairs(displayedTemperItems) do
        if temperKey(row.item)==tostring(selectedTemperKey or '') then selectedIndex=index; break end
    end
    local nextIndex,nextOffset=itemPicker.selectionStep(#displayedTemperItems,selectedIndex,direction,scrollOffset,VISIBLE_ROWS)
    local row=nextIndex and displayedTemperItems[nextIndex] or nil
    if row and (temperKey(row.item)~=tostring(selectedTemperKey or '') or nextOffset~=scrollOffset) then
        selectedTemperKey=temperKey(row.item)
        scrollOffset=nextOffset
        rebuild()
    end
end

local function resetInteractionState()
    stationScanTimer = 0
    stationRayPending = false
    stationRaySerial = stationRaySerial + 1
    stationMissTime = 0
    activeStation = nil
    craftingMenuOpen = false
    portablePressedLastFrame = false
    destroyStationPrompt()
    releaseContextControls()
end

local function onInit()
    craftingUi.loadState(nil)
    destroyUi()
    protectedRequestSerial=0
    ledger = {}; pendingCacheVerify = nil; pendingUpgrade = false; pendingProtectedUpgrade = nil; syncCache(); durabilityTimer = 0
    serviceMode=false; serviceActor=nil
    resetInteractionState()
    registerCraftingXpPreview()
    registerCraftingXpAuthority()
    craftingTooltips.register()
    if DEBUG then if requiemDebugEnabled() then print('[Requiem:Tempering] v0.96z81ac armed | mouseWheel=true | actionable temper rows first + gray blocked rows + native crafting + material rows + selectable hammer technical gate | material-gated stack-safe tempering | durability disabled') end end
end

local function onLoad(saved)
    craftingUi.loadState(type(saved)=='table' and saved.crafting or nil)
    destroyUi()
    ledger = type(saved) == 'table' and type(saved.ledger) == 'table' and copy(saved.ledger) or {}
    protectedRequestSerial=math.max(0,tonumber(saved and saved.protectedRequestSerial) or 0)
    pendingProtectedUpgrade=nil
    local pending=type(saved)=='table' and saved.pendingProtectedUpgrade
    if type(pending)=='table' and pending.item then
        local ok,valid=pcall(function()return pending.item:isValid() end)
        local tier=(cfg.tiers or {})[pending.target]
        if ok and valid and tier then
            pendingProtectedUpgrade={token=pending.token,item=pending.item,target=pending.target,mult=pending.mult,
                rule=rules.resolve(pending.item),tier=tier}
            protectedRequestSerial=math.max(protectedRequestSerial,tonumber(pending.token) or 0)
        end
    end
    pendingCacheVerify=nil;pendingUpgrade=pendingProtectedUpgrade~=nil;syncCache();durabilityTimer=0
    serviceMode=false; serviceActor=nil
    resetInteractionState()
    registerCraftingXpPreview()
    registerCraftingXpAuthority()
    craftingTooltips.register()
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] Loaded protected/legacy ledger | entries=%d', countEntries(ledger))) end
        if countEntries(ledger) > 0 then
            if requiemDebugEnabled() then print('[Requiem:Tempering] NOTE | protected per-instance entries retained; old generated variants can migrate to short quality labels when selected in v0.53b') end
        end
    end
end

local function onSave()
    local pending=pendingProtectedUpgrade
    -- Save identities and plain request values, never native record handles
    -- from a resolved rule. Re-resolve the unchanged item on current-version load.
    return {ledger=copy(ledger),protectedRequestSerial=protectedRequestSerial,crafting=craftingUi.saveState(),
        pendingProtectedUpgrade=pending and {token=pending.token,item=pending.item,target=pending.target,mult=pending.mult} or nil}
end
local function onRepairDisabled() ui.showMessage(l10n('SmithingRepairDisabled'), {showInDialogue=false}) end

local function onCraftingWindowClosed()
    craftingMenuOpen = false
    setActiveStation(nil)
    destroyStationPrompt()
    releaseContextControls()
end

local function onInactive()
    craftingUi.close()
    destroyUi()
    resetInteractionState()
end

return {
    interfaceName = 'RequiemSmithingUpgrade',
    interface = {
        version = 2,
        getEntry = function(item) return copy(currentEntry(item)) end,
        getMultiplier = function(item) return tonumber((currentEntry(item) or {}).multiplier) or 1.0 end,
        resolve = rules.resolve,
        openMenu = tryOpen,
        openTempering = function() openTempering(portableModeEnabled() and 'portable' or nil) end,
        openHub = openHub,
        openServiceHub = openServiceHub,
        isPortableMode = portableModeEnabled,
    },
    engineHandlers = {
        onInit=onInit,
        onLoad=onLoad,
        onSave=onSave,
        onUpdate=onUpdate,
        onFrame=onFrame,
        onMouseWheel=onMouseWheel,
        onKeyPress=onKeyPress,
        onInactive=onInactive,
    },
    eventHandlers = {
        RequiemSmithingOpenMenu = function() openHub('inventory-hammer') end,
        RequiemRepairDisabled = onRepairDisabled,
        RequiemSmithingVariantApplied = onVariantApplied,
        RequiemSmithingVariantFailed = onVariantFailed,
        RequiemSmithingProtectedMaterialsResult = onProtectedMaterialsResult,
        RequiemSmithingCraftResult = craftingUi.onCraftResult,
        CraftingFramework_windowClosed = onCraftingWindowClosed,
    },
}
