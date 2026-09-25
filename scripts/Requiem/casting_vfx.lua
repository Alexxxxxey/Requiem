-- Morrowind Requiem v0.96z81gs
-- Shared spell-casting VFX for PLAYER and NPC local contexts.
--
-- Requiem direct/profiled casts do not ask the vanilla spellcaster to execute
-- the spell, so OpenMW never gets a chance to attach the ordinary casting VFX.
-- Recreate the presentation explicitly from the spell's MagicEffect record:
--   * VFX_Hands on both hands, using the effect's particle texture;
--   * the effect's normal castStatic as a one-shot actor VFX.
--
-- Gameplay timing remains owned by the casting controllers.  Hand particles are
-- intentionally looped for the whole PREPARING/READY interval and are removed
-- deterministically on release/cancel/reset.

local animation = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')

local M = {}

local HAND_STATIC = 'VFX_Hands'
local LEFT_ID = 'requiem_casting_vfx_left'
local RIGHT_ID = 'requiem_casting_vfx_right'
local CAST_ID = 'requiem_casting_vfx_static'

local activeSpellId = nil
local activeEffectId = nil

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function effectForSpell(spellId)
    spellId = tostring(spellId or '')
    if spellId == '' then return nil, nil end
    local spell = core.magic.spells.records[spellId] or core.magic.spells.records[lower(spellId)]
    if not spell or not spell.effects then return nil, nil end

    local fallbackEffect, fallbackId = nil, nil
    for _, entry in ipairs(spell.effects) do
        local effectId = entry and (entry.id or entry.effectId)
        local effect = effectId and (core.magic.effects.records[effectId] or core.magic.effects.records[lower(effectId)]) or nil
        if effect then
            if not fallbackEffect then fallbackEffect, fallbackId = effect, tostring(effectId) end
            if tostring(effect.particle or '') ~= '' or tostring(effect.castStatic or '') ~= '' then
                return effect, tostring(effectId)
            end
        end
    end
    return fallbackEffect, fallbackId
end

local function remove(id)
    pcall(animation.removeVfx, self, id)
end

function M.stop(reason)
    remove(LEFT_ID)
    remove(RIGHT_ID)
    remove(CAST_ID)
    local spellId, effectId = activeSpellId, activeEffectId
    activeSpellId, activeEffectId = nil, nil
    return spellId ~= nil, spellId, effectId, reason
end

local function resolveStaticModel(staticId)
    staticId = tostring(staticId or '')
    if staticId == '' then return nil end
    local ok, record = pcall(types.Static.record, staticId)
    if not ok or not record or not record.model or tostring(record.model) == '' then
        return nil
    end
    return tostring(record.model)
end

local function addHand(boneName, vfxId, particle, handModel)
    if not handModel or tostring(handModel) == '' then return false end
    local options = {
        boneName = boneName,
        particleTextureOverride = tostring(particle or ''),
        -- Direct Requiem casts can have a much longer preparation than the
        -- vanilla particle lifetime. Loop explicitly and remove on release.
        loop = true,
        vfxId = vfxId,
        useAmbientLight = true,
    }
    local ok = pcall(animation.addVfx, self, tostring(handModel), options)
    return ok == true
end

local function addCastStatic(staticId, particle, castModel)
    staticId = tostring(staticId or '')
    if staticId == '' or not castModel or tostring(castModel) == '' then return false end
    local options = {
        particleTextureOverride = tostring(particle or ''),
        loop = false,
        vfxId = CAST_ID,
        useAmbientLight = true,
    }
    local ok = pcall(animation.addVfx, self, tostring(castModel), options)
    return ok == true
end

function M.start(spellId)
    M.stop('replace')
    local effect, effectId = effectForSpell(spellId)
    if not effect then
        return false, {
            spellId = tostring(spellId or ''),
            effectId = nil,
            particle = '',
            castStatic = '',
            left = false,
            right = false,
            cast = false,
            reason = 'missing-effect',
        }
    end

    local particle = tostring(effect.particle or '')
    local castStatic = tostring(effect.castStatic or '')
    -- animation.addVfx expects a model path, NOT a STAT record id.  Passing
    -- VFX_Hands / VFX_ConjureCast directly makes OpenMW try to load resources
    -- literally named "vfx_hands" / "vfx_conjurecast" and it substitutes
    -- marker_error (the huge white diamonds the user observed).
    local handModel = resolveStaticModel(HAND_STATIC)
    local castModel = resolveStaticModel(castStatic)
    local left = addHand('Bip01 L Hand', LEFT_ID, particle, handModel)
    local right = addHand('Bip01 R Hand', RIGHT_ID, particle, handModel)
    local cast = addCastStatic(castStatic, particle, castModel)

    activeSpellId = tostring(spellId or '')
    activeEffectId = tostring(effectId or '')

    return left or right or cast, {
        spellId = activeSpellId,
        effectId = activeEffectId,
        particle = particle,
        castStatic = castStatic,
        handModel = handModel or '',
        castModel = castModel or '',
        left = left,
        right = right,
        cast = cast,
    }
end

function M.isActive()
    return activeSpellId ~= nil
end

return M
