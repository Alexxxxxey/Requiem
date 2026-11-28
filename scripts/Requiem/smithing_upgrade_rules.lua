-- Morrowind Requiem v0.96z81db
-- Smithing rule resolver backed by the canonical equipment database.

local types = require('openmw.types')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local upgradeCache = require('scripts.Requiem.smithing_upgrade_cache')

local M = {}

-- Material -> smithing branch is gameplay policy, not record detection.
M.materials = {
    basic = { perkId = 'requiem.smithing.basic' },
    iron = { perkId = 'requiem.smithing.basic' },
    steel = { perkId = 'requiem.smithing.basic' },
    nordic = { perkId = 'requiem.smithing.basic' }, -- provisional until the full set audit
    silver = { perkId = 'requiem.smithing.basic' },
    netch = { perkId = 'requiem.smithing.basic' },
    leather = { perkId = 'requiem.smithing.basic' },
    bear = { perkId = 'requiem.smithing.basic' },
    wolf = { perkId = 'requiem.smithing.basic' },
    snowbear = { perkId = 'requiem.smithing.basic' },
    snowwolf = { perkId = 'requiem.smithing.basic' },

    chitin = { perkId = 'requiem.smithing.chitin' },
    dreugh = { perkId = 'requiem.smithing.dreugh' },
    glass = { perkId = 'requiem.smithing.glass' },

    bonemold = { perkId = 'requiem.smithing.bonemold' },
    bone = { perkId = 'requiem.smithing.bonemold' },
    -- v0.96z81cq: Dwemer, Orcish and Adamantium share the Complex Metals node.
    dwemer = { perkId = 'requiem.smithing.dwemer' },
    orcish = { perkId = 'requiem.smithing.dwemer' },
    adamantium = { perkId = 'requiem.smithing.dwemer' },
    ebony = { perkId = 'requiem.smithing.ebony' },
    stalhrim = { perkId = 'requiem.smithing.ebony' },
    daedric = { perkId = 'requiem.smithing.daedric' },
}

local function lower(v) return string.lower(tostring(v or '')) end

local function getRecord(item)
    if not item then return nil end
    local ok, rec
    if types.Weapon.objectIsInstance(item) then
        ok, rec = pcall(types.Weapon.record, item)
    elseif types.Armor.objectIsInstance(item) then
        ok, rec = pcall(types.Armor.record, item)
    end
    if ok then return rec end
    return nil
end

local function getOriginalRecord(item, originalRecordId)
    if not item or not originalRecordId then return nil end
    local ok, rec
    if types.Weapon.objectIsInstance(item) then
        ok, rec = pcall(types.Weapon.record, originalRecordId)
    elseif types.Armor.objectIsInstance(item) then
        ok, rec = pcall(types.Armor.record, originalRecordId)
    end
    if ok then return rec end
    return nil
end

-- v0.96z81db: tempering policy is static-only; classification audit state is explicit.
-- Exact-model matching is performed by the development export/classification pass,
-- then written into equipment_static_classification.lua. Gameplay never inspects
-- a weapon model to infer material or tempering rules.

function M.detectMaterial(item)
    return equipmentStats.materialKey(item)
end

-- Quality/eligibility remain unchanged. The worn bonus amplifies only the
-- improvement made by personal work and is persisted in the normal ledger.
function M.improvementMultiplier(actor, rule, tier, serviceMode)
    local fixed = tonumber(rule and rule.fixedMultiplier)
    if fixed then return fixed end
    local ordinary = math.max(1.0, tonumber(tier and tier.multiplier) or 1.0)
    if serviceMode then return ordinary end
    local bonus = require('scripts.Requiem.pure_bonuses').effectMagnitude(actor, 'smithingImprovement')
    return 1.0 + (ordinary - 1.0) * (1.0 + math.max(0.0, tonumber(bonus) or 0.0) / 100.0)
end

function M.canImprove(entry, target, multiplier)
    entry = entry or {}
    return target >= (tonumber(entry.tier) or 0)
        and multiplier > math.max(1.0, tonumber(entry.multiplier) or 1.0) + 0.000000001
end

function M.resolve(item)
    local runtimeRec = getRecord(item)
    if not runtimeRec then return { upgradeable = false, reason = 'not_equipment' } end
    if types.Weapon.objectIsInstance(item) and equipmentStats.isTemperingExcludedWeapon(item) then
        return { upgradeable = false, reason = 'ammo' }
    end

    local originalRecordId = lower(upgradeCache.originalRecordId(item) or item.recordId)
    local originalRec = getOriginalRecord(item, originalRecordId) or runtimeRec
    local explicit = equipmentStats.getEntry(originalRecordId)
    local artifact = explicit and explicit.artifact == true or false

    -- Explicit static policy is the only gameplay authority. Same-model checks
    -- are intentionally absent here; the development exporter writes accepted
    -- classifications into equipment_static_classification.lua instead.
    if explicit and explicit.upgradeable == false then
        return { upgradeable = false, reason = 'explicit_deny', explicit = true, originalRecordId = originalRecordId }
    end

    if not artifact and (not explicit or explicit.supported ~= true) then
        return {
            upgradeable = false,
            reason = 'not_supported',
            explicit = explicit ~= nil,
            originalRecordId = originalRecordId,
        }
    end

    local policy = explicit
    local material = policy and policy.material or equipmentStats.materialKey(originalRec)
    local temperMaterial = policy and policy.temperMaterial or material
    local materialRule = material and M.materials[material] or nil
    local materialPerk = policy and policy.materialPerk or (materialRule and materialRule.perkId)

    -- This should only happen for a malformed explicit DB material key. A truly
    -- unknown future record gets the Basic fallback instead.
    if not materialPerk then
        return {
            upgradeable = false,
            reason = 'unknown_material',
            material = material,
            explicit = explicit ~= nil,
            originalRecordId = originalRecordId,
        }
    end

    local required = { materialPerk }
    if policy and policy.artifact == true then
        required[#required + 1] = 'requiem.smithing.legendary'
    end
    for _, perkId in ipairs((policy and policy.requiredPerks) or {}) do
        local duplicate = false
        for _, existing in ipairs(required) do if existing == perkId then duplicate = true break end end
        if not duplicate then required[#required + 1] = perkId end
    end

    local mwscript = originalRec and tostring(originalRec.mwscript or '') or ''
    local preserveRecordId = (policy and (policy.artifact == true or policy.preserveRecordId == true)) or mwscript ~= ''

    return {
        upgradeable = true,
        record = originalRec,
        runtimeRecord = runtimeRec,
        recordId = originalRecordId,
        originalRecordId = originalRecordId,
        material = material,
        temperMaterial = temperMaterial,
        materialPerk = materialPerk,
        artifact = artifact,
        preserveRecordId = preserveRecordId == true,
        requiredPerks = required,
        maxTier = policy and policy.maxTier or nil,
        fixedMultiplier = policy and policy.multiplier or nil,
        explicit = explicit ~= nil,
        inheritedFromRecordId = policy and policy.modelMatchBase or nil,
    }
end

return M
