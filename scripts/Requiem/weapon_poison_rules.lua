-- Shared poison bottle identification and target payload conversion.
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local M = {}
function M.applicationCharges(baseSkill, hasPerk, cfg)
    local base = math.max(1, math.floor(tonumber(cfg.chargesPerApplication) or 1))
    if not hasPerk then return base end
    local perk = cfg.poisonPractical or {}
    local step, perStep = tonumber(perk.skillStep), tonumber(perk.chargesPerStep)
    if not step or step <= 0 or not perStep then return base end
    local skill = math.max(0, tonumber(baseSkill) or 0)
    return math.max(base, math.floor(skill / step) * math.max(0, math.floor(perStep)))
end
function M.bottle(record)
    if not record or not record.effects or #record.effects == 0 then return nil end
    local payload, keys = {}, {}
    for _, effect in ipairs(record.effects) do
        local key, def
        for candidate, row in pairs(effects.effects) do
            if row.bottleEffectId == effect.id then key, def = candidate, row; break end
        end
        -- Only all-poison Requiem selectors qualify. Ordinary/quest potions are untouched.
        if not def then return nil end
        keys[#keys + 1] = key
        payload[#payload + 1] = {
            id = def.magicEffectId, range = 0, area = 0,
            duration = tonumber(effect.duration) or 0,
            magnitudeMin = def.noMagnitude and 0 or tonumber(effect.magnitudeMin) or 0,
            magnitudeMax = def.noMagnitude and 0 or tonumber(effect.magnitudeMax) or 0,
        }
    end
    return { effects = payload, keys = keys, name = record.name }
end

-- Operates on a fresh bottle payload, never on an existing saved coating.
function M.empower(bottle, percent)
    local multiplier = 1 + math.max(0, tonumber(percent) or 0) / 100
    for index, effect in ipairs(bottle.effects) do
        local def = effects.effects[bottle.keys[index]]
        if def and def.noMagnitude then
            effect.duration = math.floor(effect.duration * multiplier + 0.5)
        else
            effect.magnitudeMin = math.floor(effect.magnitudeMin * multiplier + 0.5)
            effect.magnitudeMax = math.floor(effect.magnitudeMax * multiplier + 0.5)
        end
    end
    return bottle
end
function M.canCoatType(kind, W)
    return kind ~= W.Arrow and kind ~= W.Bolt and kind ~= W.MarksmanThrown
end
function M.isLauncher(kind, W)
    return kind == W.MarksmanBow or kind == W.MarksmanCrossbow
end
function M.matchesAmmo(weaponKind, ammoKind, W)
    return weaponKind == W.MarksmanBow and ammoKind == W.Arrow
        or weaponKind == W.MarksmanCrossbow and ammoKind == W.Bolt
end
function M.eligibleHit(attack)
    return attack and attack.successful == true and attack.attacker
        and (string.lower(tostring(attack.sourceType)) == 'melee' or string.lower(tostring(attack.sourceType)) == 'ranged')
end
function M.spend(coating)
    if not coating or (tonumber(coating.charges) or 0) <= 0 then return false end
    coating.charges = coating.charges - 1
    return true
end
return M
