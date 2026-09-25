---@omw-context load
-- Morrowind Requiem v0.96z80c
-- Canonical ordinary potion records. Reuses vanilla generic POTN IDs wherever
-- possible so world placements, merchants and leveled lists automatically use
-- the Requiem potion. Unique/quest potions and drinks are intentionally untouched.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local catalog = require('scripts.Requiem.potion_catalog')

local cfg = balance.alchemyMvp or {}
local L = core.l10n('Requiem')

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

local function profileValue(profile, field, index, fallback)
    local p = (cfg.profiles or {})[profile] or {}
    local list = p[field] or {}
    return number(list[index], fallback)
end

local function tierValue(tierKey, fallback)
    return number((cfg.tierValues or {})[tierKey], fallback)
end

local function tierWeight(tierKey, fallback)
    return number((cfg.tierWeights or {})[tierKey], fallback)
end

local function effectDisplayName(effectId, effectKey)
    local rec = content.magicEffects.records[effectId]
    if rec and rec.name and rec.name ~= '' then return rec.name end
    return tostring(effectKey)
end

local function makeEffect(def, tierIndex)
    local duration = math.max(0, math.floor(profileValue(def.profile, 'durations', tierIndex, 60)))
    local magnitude = math.max(0, profileValue(def.profile, 'magnitudes', tierIndex, 0))
    local effect = {
        id = def.magicEffectId,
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
            for tierIndex, tierKey in ipairs(catalog.tierOrder or {}) do
                local recordId = catalog.recordId(effectKey, tierKey)
                local visual = catalog.visual(tierKey)
                if not recordId or not visual then
                    failures = failures + 1
                    if requiemDebugEnabled() then print(string.format('[Requiem:PotionCatalog] ERROR | effect=%s | tier=%s | missing id/visual',
                        tostring(effectKey), tostring(tierKey))) end
                else
                    local existed = content.potions.records[recordId] ~= nil
                    local ok, err = pcall(function()
                        content.potions.records[recordId] = {
                            name = L('AlchemyMvpPotionName', {
                                quality = L(tierNameKeys[tierKey]),
                                effect = effectDisplayName(def.magicEffectId, effectKey),
                            }),
                            model = visual.model,
                            icon = visual.icon,
                            weight = tierWeight(tierKey, 0.75),
                            value = tierValue(tierKey, 35),
                            isAutocalc = false,
                            effects = { makeEffect(def, tierIndex) },
                        }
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

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:PotionCatalog] v0.96z80c READY | positiveLines=30 | records=%d | reused=%d | created=%d | models=5 | failures=%d | uniqueQuestDrinksUntouched=true',
        total, reused, created, failures
    )) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
