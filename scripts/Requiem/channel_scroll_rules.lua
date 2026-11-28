-- Approved scroll catalog shared by LOAD, payment, providers and tooltips.
local balance = require('scripts.Requiem.balance_config')
local replacements = require('scripts.Requiem.scroll_replacements')
local M = {}

-- Retained native travel BOOKs are not owned cast profiles. Their visual
-- identity is shared by LOAD and the ordinary artwork builder only.
M.nativeMovementEffects = {
    sc_divineintervention='divineintervention', sc_almsiviintervention='almsiviintervention',
    sc_mark='mark', sc_leaguestep='recall',
}

local function canonicalDefinitions()
    local cfg = balance.channelScrolls or {}
    local definitions = {}
    for _, key in ipairs(cfg.catalog or {}) do
        local def = cfg[key]
        assert(type(def) == 'table' and def.recordId and def.spellId,
            '[Requiem:ChannelScroll] invalid catalog entry '..tostring(key))
        definitions[#definitions + 1] = def
    end
    return definitions
end

local function enabledDefinitions(definitions)
    if (balance.channelScrolls or {}).enabled ~= true then return {} end
    local enabled = {}
    for _, def in ipairs(definitions) do
        if def.school ~= 'illusion' or (balance.illusion or {}).enabled == true then
            enabled[#enabled + 1] = def
        end
    end
    return enabled
end

-- Canonical new scrolls only: test starter and spell lookup keep their existing
-- catalog. Original BOOK aliases are inventory identities, never extra spells.
function M.definitions()
    return enabledDefinitions(canonicalDefinitions())
end

-- Numeric inputs and current-save cleanup need declared identities even when
-- a feature is off. This ungated list grants no casting/payment authority.
function M.declaredDefinitions()
    local definitions = canonicalDefinitions()
    for _, def in ipairs(replacements.aliasDefinitions(balance.channelScrolls or {})) do
        definitions[#definitions + 1] = def
    end
    return definitions
end

-- LOAD, record presentation and exact-copy runtime lookup include originals.
function M.recordDefinitions()
    local definitions = M.definitions()
    local cfg = balance.channelScrolls or {}
    if (cfg.originalReplacements or {}).enabled == true then
        for _, def in ipairs(enabledDefinitions(replacements.aliasDefinitions(cfg))) do
            definitions[#definitions + 1] = def
        end
    end
    return definitions
end

local function normalized(value) return string.lower(tostring(value or '')) end

function M.declaredByRecord(recordId)
    local id = normalized(recordId)
    for _, def in ipairs(canonicalDefinitions()) do
        if normalized(def.recordId) == id then return def end
    end
    return replacements.aliasByRecord(balance.channelScrolls or {}, id)
end

function M.byRecord(recordId)
    local cfg = balance.channelScrolls or {}
    if cfg.enabled ~= true then return end
    local def = M.declaredByRecord(recordId)
    if not def or (def.originalRecordId and (cfg.originalReplacements or {}).enabled ~= true)
        or (def.school == 'illusion' and (balance.illusion or {}).enabled ~= true) then return end
    return def
end

function M.bySpell(spellId)
    local id = normalized(spellId)
    for _, def in ipairs(M.definitions()) do
        if normalized(def.spellId) == id then return def end
    end
end

-- Exact central Restoration mapping shared by controller and Touch delivery.
-- This is configuration metadata; owners still authenticate/spend receipts.
local function restorationConfig(def, target)
    if target ~= 'self' and target ~= 'touch' then return end
    local kind = def.restorationKind
    local healing = balance.restorationHealing or {}
    local disease = balance.restorationDiseaseCure or {}
    if kind == 'cureCommon' or kind == 'cureBlight' then
        local cfg = disease[kind == 'cureCommon' and 'common' or 'blight']
        return cfg, cfg and cfg[target == 'self' and 'selfId' or 'touchId']
    elseif kind == 'curePoison' then
        local cfg = balance.restorationPoisonCure
        return cfg, cfg and cfg[target == 'self' and 'selfId' or 'touchId']
    elseif kind == 'panacea' and target == 'touch' then
        local cfg=balance.restorationPanacea
        return cfg,cfg and cfg.spellId
    elseif kind == 'healSelf2' and target == 'self' then
        local cfg = healing.healSelf2
        return cfg, cfg and cfg.spellId
    elseif kind == 'healingAura1' then
        local cfg = healing.healingAura1
        return cfg, cfg and cfg[target == 'self' and 'spellId' or 'touchSpellId']
    end
end

function M.restorationDefinition(spellId, castSource, target)
    if type(castSource) ~= 'table' or castSource.kind ~= 'scroll' then return end
    local def = M.byRecord(castSource.recordId)
    if not def or def.recordId ~= castSource.recordId or def.spellId ~= spellId
        or def.castType ~= 'release' or def.school ~= 'restoration'
        or def.restorationTarget ~= target then return end
    local cfg, expected = restorationConfig(def, target)
    if cfg and expected == spellId then return def end
end

function M.daedraDefinition(spellId,castSource)
    if type(castSource)~='table' or castSource.kind~='scroll' then return end
    local def=M.byRecord(castSource.recordId)
    local canonical=balance.channelScrolls.commandDaedra
    if def and def.recordId==castSource.recordId and def.spellId==spellId
        and def.castType=='release' and def.school=='conjuration'
        and def.conjurationKind=='commandDaedra' and canonical and canonical.spellId==spellId then return def end
end

-- Exact approved Illusion source mapping. This validates metadata only;
-- the existing receipt owner must still authorize and spend the cast.
local illusionTargets = {
    courage='touch', charm='touch', calm='target', fear='target', frenzy='target',
    sound='target', blind='target', sleep='target', silence='target', invisibility='self',
}
function M.illusionDefinition(spellId, castSource, target, allowDisabled)
    if type(castSource) ~= 'table' or castSource.kind ~= 'scroll' then return end
    local def = M.byRecord(castSource.recordId)
    if not def and allowDisabled == true then
        -- Cleanup metadata only: feature-off loads still remove their exact
        -- saved delta. This does not authorize a new cast or receipt.
        def = M.declaredByRecord(castSource.recordId)
    end
    if not def or def.recordId ~= castSource.recordId or def.spellId ~= spellId
        or def.castType ~= 'release' or def.school ~= 'illusion'
        or illusionTargets[def.illusionKind] ~= def.illusionTarget
        or (target ~= nil and target ~= def.illusionTarget) then return end
    local cfg = balance.illusion or {}
    if cfg.enabled ~= true and allowDisabled ~= true then return end
    if def.illusionKind == 'invisibility' then
        local spell = (cfg.spells or {})[spellId]
        if spellId ~= 'requiem_illusion_invisibility' or not spell or spell.concealment ~= true
            or def.lifetimeEffectId ~= spellId..'_selector'
            or def.lifetimeSpellId ~= def.recordId..'_lifetime'
            or type(def.durationSeconds) ~= 'number' or def.durationSeconds ~= def.durationSeconds
            or def.durationSeconds <= 0 or def.durationSeconds >= math.huge then return end
        return def
    end
    local spell = (cfg.controls or {})[spellId]
    if not spell or spell.kind ~= def.illusionKind or spell.impactArea == true
        or spell.radiusFeet ~= nil then return end
    local delivery = spell.delivery == 'projectile' and 'target' or 'touch'
    if delivery ~= def.illusionTarget then return end
    return def
end

-- Call after the provider/executor authenticates its cast source. Read the
-- actor's school skill lazily, only for an ordinary spell. A scroll's effect
-- scaling must never read or track that actor stat.
local function fixedSkill()
    local skill = (balance.channelScrolls or {}).effectiveSkill
    assert(type(skill) == 'number' and skill == skill and skill >= 0 and skill < math.huge,
        '[Requiem:ChannelScroll] invalid effective skill')
    return skill
end

function M.skillValue(spellId, castSource, readOrdinarySkill)
    if castSource == nil then
        assert(type(readOrdinarySkill) == 'function', 'ordinary spell skill reader required')
        return readOrdinarySkill()
    end
    -- Resolve declared identities even while the feature is being disabled:
    -- an already-owned effect remains fixed until its authority cleans it up.
    -- This helper supplies a numeric input, never casting/payment authority.
    local def = type(castSource) == 'table' and castSource.kind == 'scroll'
        and M.declaredByRecord(castSource.recordId)
    if def and normalized(spellId) == normalized(def.spellId) then
        return fixedSkill()
    end
    if type(castSource)=='table' and castSource.kind=='enchantedItem' then
        local item=require('scripts.Requiem.channel_item_profiles').declaredByRecord(castSource.recordId)
        if item and item.recordId==castSource.recordId and item.spellId==spellId then
            local skill=item.effectiveSkill
            assert(type(skill)=='number' and skill==skill and skill>=0 and skill<math.huge,
                '[Requiem:ChannelItem] invalid effective skill')
            return skill
        end
    end
    error('[Requiem:ChannelScroll] invalid skill source')
end

function M.descriptionParams(def)
    local params = {skill = fixedSkill()}
    if def and def.school == 'conjuration' and def.conjurationKind=='commandDaedra' then
        local cfg=balance.perks.conjuration.daedraControl
        params.baseDuration,params.power=cfg.commandDurationSeconds,cfg.commandPower
    elseif def and def.school == 'conjuration' then
        local spell = (((balance.magic or {}).conjuration or {}).spells or {})[def.spellId]
        local duration = spell and spell.duration
        assert(type(duration) == 'number' and duration == duration
            and duration > 0 and duration < math.huge,
            '[Requiem:ChannelScroll] invalid Conjuration base duration')
        params.baseDuration = duration
    end
    if def and def.school == 'destruction' and def.destructionKind == 'cloak' then
        local duration = (balance.destructionCloaks or {}).duration
        assert(type(duration) == 'number' and duration == duration
            and duration > 0 and duration < math.huge,
            '[Requiem:ChannelScroll] invalid Destruction cloak duration')
        params.baseDuration = duration
    end
    if def and def.school == 'mysticism' and def.detectionKind then
        local kind = def.detectionKind
        local provider = (((balance.detection or {}).spells or {})[kind])
            or (kind == 'life' and balance.detectLife)
            or ((balance.detectObjects or {})[kind])
        local range = provider and provider.rangeFeet
        assert(provider and provider.spellId == def.spellId
            and type(range) == 'number' and range == range and range > 0 and range < math.huge,
            '[Requiem:ChannelScroll] invalid Detection range/source')
        params.rangeFeet = range
    end
    if def and def.school == 'restoration' then
        local cfg, expected = restorationConfig(def, def.restorationTarget)
        assert(cfg and expected == def.spellId,
            '[Requiem:ChannelScroll] invalid Restoration source')
        if def.restorationKind == 'healSelf2' then
            local amount = cfg.restoreHealth
            assert(type(amount) == 'number' and amount == amount and amount > 0 and amount < math.huge,
                '[Requiem:ChannelScroll] invalid Restoration healing amount')
            params.restoreHealth = amount
        elseif def.restorationKind == 'healingAura1' then
            local rate, duration = cfg.healthPerSecond, cfg.durationSeconds
            assert(type(rate) == 'number' and rate == rate and rate > 0 and rate < math.huge
                and type(duration) == 'number' and duration == duration and duration > 0 and duration < math.huge,
                '[Requiem:ChannelScroll] invalid Restoration Aura values')
            params.healthPerSecond, params.baseDuration = rate, duration
        end
    end
    if def and def.school == 'illusion' then
        assert(M.illusionDefinition(def.spellId, {kind='scroll',recordId=def.recordId}),
            '[Requiem:ChannelScroll] invalid Illusion source')
        local cfg = balance.illusion
        local spell = def.illusionKind == 'invisibility' and cfg.spells[def.spellId]
            or cfg.controls[def.spellId]
        local power = def.illusionKind == 'invisibility' and spell.normalMagnitude or spell.basePower
        local duration = def.durationSeconds or spell.durationSeconds
        assert(type(power) == 'number' and power == power and power > 0 and power < math.huge
            and type(duration) == 'number' and duration == duration and duration > 0 and duration < math.huge,
            '[Requiem:ChannelScroll] invalid Illusion power/duration')
        params.basePower, params.baseDuration = power, duration
    end
    if def and (def.armorRating ~= nil or def.armorDuration ~= nil) then
        assert(type(def.armorRating) == 'number' and def.armorRating == def.armorRating
            and def.armorRating >= 0 and def.armorRating < math.huge,
            '[Requiem:ChannelScroll] invalid armor rating')
        assert(type(def.armorDuration) == 'number' and def.armorDuration == def.armorDuration
            and def.armorDuration > 0 and def.armorDuration < math.huge,
            '[Requiem:ChannelScroll] invalid armor duration')
        params.armorRating = def.armorRating
        params.armorDuration = def.armorDuration
    end
    return params
end

return M
