---@omw-context load
-- Morrowind Requiem v0.96z80c
-- Canonical ordinary potion records. Reuses vanilla generic POTN IDs wherever
-- possible so world placements, merchants and leveled lists automatically use
-- the Requiem potion. Explicit special/quest overrides keep their identities;
-- other unique/quest potions and drinks remain outside the ordinary catalogue.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local catalog = require('scripts.Requiem.potion_catalog')
local quality = require('scripts.Requiem.alchemy_quality')
local replacements = require('scripts.Requiem.potion_replacements')
local potionRules = require('scripts.Requiem.potion_balance_rules')
local poisonPayload = require('scripts.Requiem.poison_payload_rules')
local compat = require('scripts.Requiem.consumable_compat')

local cfg = balance.alchemyMvp or {}
local L = core.l10n('Requiem')

local function registerBugMusk()
    local musk = cfg.telvanniBugMusk
    local source = musk and content.potions.records[musk.recordId]
    if not source or compat.skip(musk.recordId,'potion')then return end
    -- A custom effect inherits Charm's art, not its native gameplay. Its
    -- aggregate is only a live perfume marker read by the disposition owner.
    content.magicEffects.records[musk.effectId] = {
        template = content.magicEffects.records.charm,
        name = L('BugMuskEffectName'),
        description = L('BugMuskEffectDescription', {bonus=musk.dispositionBonus}),
        school = 'illusion', baseCost = 0, harmful = false,
        hasAttribute = false, hasSkill = false, hasMagnitude = true, hasDuration = true,
        isAppliedOnce = false, nonRecastable = false, casterLinked = false,
        unreflectable = true, onSelf = true, onTouch = false, onTarget = false,
        allowsSpellmaking = false, allowsEnchanting = false,
    }
    content.potions.records[musk.recordId] = {
        template = source,
        effects = {{id=musk.effectId, range=content.RANGE.Self,
            duration=musk.durationSeconds,
            magnitudeMin=musk.dispositionBonus, magnitudeMax=musk.dispositionBonus}},
    }
end

local function registerSkooma()
    local drug=cfg.skooma
    local source=content.potions.records[drug.recordId]
    if not source or compat.skip(drug.recordId,'potion')then return end
    content.magicEffects.records[drug.effectId]={template=content.magicEffects.records.fortifyfatigue,
        name=L('SkoomaEuphoriaName'),
        description=L('SkoomaEuphoriaDescription',require('scripts.Requiem.skooma_rules').descriptionParams()),
        school='restoration',baseCost=0,harmful=false,hasAttribute=false,hasSkill=false,
        hasMagnitude=true,hasDuration=true,isAppliedOnce=false,nonRecastable=false,casterLinked=false,
        unreflectable=true,onSelf=true,onTouch=false,onTarget=false,allowsSpellmaking=false,allowsEnchanting=false}
    content.potions.records[drug.recordId]=compat.apply(drug.recordId,'potion',source,{
        template=source,effects={{id=drug.effectId,range=content.RANGE.Self,
            duration=drug.euphoriaSeconds,magnitudeMin=1,magnitudeMax=1}}})
end

local function registerUniquePotions()
    for id,profile in pairs(cfg.uniquePotionOverrides)do
        local source=content.potions.records[id]
        if source and not compat.skip(id,'potion')then
            local effect=balance.pureBonuses.effects[profile.effectKey]
            content.potions.records[id]=compat.apply(id,'potion',source,{
                template=source,effects={{id=effect.id,range=content.RANGE.Self,
                    duration=profile.durationSeconds,
                    magnitudeMin=profile.magnitude,magnitudeMax=profile.magnitude}}})
        end
    end
end

local tierNameKeys = {
    bargain = 'AlchemyMvpTierBargain',
    cheap = 'AlchemyMvpTierCheap',
    standard = 'AlchemyMvpTierStandard',
    quality = 'AlchemyMvpTierQuality',
    exclusive = 'AlchemyMvpTierExclusive',
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function profileValue(effectKey, field, index, fallback)
    local p = potionRules.profile(effectKey) or {}
    local list = p[field] or {}
    return number(list[index], fallback)
end

local function tierWeight(tierKey, fallback)
    return number((cfg.tierWeights or {})[tierKey], fallback)
end

local function effectDisplayName(effectId, effectKey)
    local rec = content.magicEffects.records[effectId]
    if rec and rec.name and rec.name ~= '' then return rec.name end
    return tostring(effectKey)
end

local function makeEffect(def, tierIndex, effectKey)
    local duration = math.max(0, math.floor(profileValue(effectKey, 'durations', tierIndex, 60)))
    local magnitude = math.max(0, profileValue(effectKey, 'magnitudes', tierIndex, 0))
    local effect = {
        id = def.bottleEffectId or def.magicEffectId,
        range = content.RANGE.Self,
        duration = duration,
    }
    if def.noMagnitude ~= true then
        effect.magnitudeMin = magnitude
        effect.magnitudeMax = magnitude
    end
    return effect
end

local function onContentFilesLoaded()
    registerBugMusk()
    registerSkooma()
    registerUniquePotions()
    if cfg.enabled ~= true then
        if requiemDebugEnabled() then print('[Requiem:PotionCatalog] disabled') end
        return
    end

    local reused, created, total = 0, 0, 0
    local failures = 0

    for effectKey, _ in pairs(catalog.lines or {}) do
        local def = effects.get(effectKey)
        if not def or def.supported ~= true then
            if requiemDebugEnabled() then print(string.format('[Requiem:PotionCatalog] SKIP | effect=%s | reason=unsupported-or-missing', tostring(effectKey))) end
        else
            for _, tierKey in ipairs(catalog.tiers(effectKey)) do
                local tierIndex = quality.index(tierKey)
                local recordId = catalog.recordId(effectKey, tierKey)
                local visual = catalog.visual(tierKey)
                if not recordId or not visual then
                    failures = failures + 1
                    if requiemDebugEnabled() then print(string.format('[Requiem:PotionCatalog] ERROR | effect=%s | tier=%s | missing id/visual',
                        tostring(effectKey), tostring(tierKey))) end
                elseif compat.skip(recordId,'potion')then
                    -- A winning deletion or incompatible source remains owned by its provider.
                else
                    local existed = content.potions.records[recordId] ~= nil
                    local ok, err = pcall(function()
                        content.potions.records[recordId] = compat.apply(recordId,'potion',content.potions.records[recordId],{
                            name = L(catalog.isFixed(effectKey) and 'AlchemyMvpFixedPotionName'
                                or (def.profile == 'poison' and 'AlchemyPoisonBottleName' or 'AlchemyMvpPotionName'), {
                                quality = L(tierNameKeys[tierKey]),
                                effect = def.nameKey and L(def.nameKey) or effectDisplayName(def.magicEffectId, effectKey),
                            }),
                            model = visual.model,
                            icon = visual.icon,
                            weight = tierWeight(tierKey, 0.75),
                            value = assert(potionRules.value(effectKey, tierKey), 'missing authored potion price'),
                            isAutocalc = false,
                            effects = { makeEffect(def, tierIndex, effectKey) },
                        })
                        if effects.isPoison(effectKey) then
                            -- A drinkable mixture carries inert selectors until
                            -- the existing consumption owner splits its effects.
                            -- Apply this active counterpart once, with native
                            -- Poison resistance and the shared paralysis witness.
                            local payload = makeEffect(def, tierIndex, effectKey)
                            payload.id = def.magicEffectId
                            content.potions.records[catalog.drinkPayloadRecordId(effectKey, tierKey)] = {
                                template = content.potions.records[recordId],
                                mwscript = '', -- Private payload must not duplicate the bottle's quest script.
                                effects = poisonPayload.withParalysisWitness({payload}),
                            }
                        end
                    end)
                    if ok then
                        total = total + 1
                        if existed then reused = reused + 1 else created = created + 1 end
                    else
                        failures = failures + 1
                        if requiemDebugEnabled() then print(string.format('[Requiem:PotionCatalog] REGISTER FAILED | %s/%s/%s | %s',
                            tostring(effectKey), tostring(tierKey), tostring(recordId), tostring(err))) end
                    end
                end
            end
        end
    end

    -- World/container/merchant placements retain their source IDs. Copy the
    -- canonical native template only for present, approved ordinary records.
    -- Template inheritance also copies the native effect list safely.
    local aliases, absent, scripted = 0, 0, 0
    if (cfg.normalization or {}).enabled == true then
        for sourceId, _ in pairs(replacements.aliases) do
            local source = content.potions.records[sourceId]
            if not source then
                absent = absent + 1 -- Optional content must never be created here.
            elseif compat.skip(sourceId,'potion') or source.mwscript and source.mwscript ~= '' then
                scripted = scripted + 1
            else
                local targetId = replacements.targetId(sourceId)
                local target = targetId and content.potions.records[targetId]
                if not target then
                    failures = failures + 1
                    if requiemDebugEnabled() then print('[Requiem:PotionCatalog] ALIAS TARGET MISSING | '..sourceId..' -> '..tostring(targetId)) end
                elseif target.mwscript and target.mwscript~=''then
                    scripted=scripted+1
                else
                    local ok, err = pcall(function()
                        content.potions.records[sourceId] = compat.alias(sourceId,source,target)
                    end)
                    if ok then aliases = aliases + 1
                    else
                        failures = failures + 1
                        if requiemDebugEnabled() then print('[Requiem:PotionCatalog] ALIAS FAILED | '..sourceId..' | '..tostring(err)) end
                    end
                end
            end
        end
    end
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:PotionCatalog] ALIASES | replaced=%d | absent=%d | scripted=%d | protected=true',
        aliases, absent, scripted
    )) end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:PotionCatalog] v0.96z80c READY | positiveLines=30 | poisonLines=3 | records=%d | reused=%d | created=%d | models=5 | failures=%d | otherUniqueQuestDrinksUntouched=true',
        total, reused, created, failures
    )) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
