-- Morrowind Requiem v0.96z81gs
-- Shared spell-casting VFX for PLAYER and NPC local contexts.
--
-- Requiem direct/profiled casts do not ask the vanilla spellcaster to execute
-- the spell, so OpenMW never gets a chance to attach the ordinary casting VFX.
-- Recreate the presentation explicitly from the spell's MagicEffect record:
--   * VFX_Hands on the selected casting hand(s), with the effect's particle;
--   * the effect's normal castStatic as a one-shot actor VFX.
--
-- Spell stance shows both palm loops. Ordinary casts select one hand;
-- empowered preparation gathers a left-hand seed on one animated socket.
-- Controllers emit the non-looping body burst only at actual release, unless
-- the spell profile disables castBurst. Channels adopt the same hand particles;
-- their provider still owns activation/upkeep and deterministic cleanup.

local animation = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')

local M = {}

local cfg=((balance.magicCasting or{}).handParticles or{})
local idleSpellId
local activeProfile
local LEFT_ID = 'requiem_casting_vfx_left'
local RIGHT_ID = 'requiem_casting_vfx_right'
local CENTER_ID = 'requiem_casting_vfx_center'
local CAST_ID = 'requiem_casting_vfx_static'
local RELEASE_ID = 'requiem_casting_vfx_release'
local ARMOR_ID = 'requiem_mage_armor_actor_particles'
local coreIds={[LEFT_ID]=LEFT_ID..'_core',[RIGHT_ID]=RIGHT_ID..'_core',[CENTER_ID]=CENTER_ID..'_core'}

local activeHands = nil
local activeSpellId = nil
local activeEffectId = nil
local armorVfxId = nil

local function lower(v)
    return string.lower(tostring(v or ''))
end

-- SFP's generic text-key listener treats native spellcast equip/unequip
-- starts as casts. The public AnimationController veto stops that listener
-- before it sends CastStart; readying our spells is not a visual release.
function M.filterReadyMagicTextKey(group,key)
    if lower(group)~='spellcast' then return end
    key=lower(key)
    if key~='equip start' and key~='unequip start' then return end
    local ok,spell=pcall(types.Actor.getSelectedSpell,self)
    local profiles=(balance.magicCasting or {}).spells or {}
    if ok and spell and profiles[lower(spell.id)] then return false end
end

local function effectForSpell(spellId)
    spellId = tostring(spellId or '')
    if spellId == '' then return nil, nil end
    -- Direct custom marker records need an explicit presentation source.
    local profile = ((balance.magicCasting or {}).spells or {})[lower(spellId)]
    local visualId = profile and profile.vfxEffectId
    local visual = visualId and core.magic.effects.records[visualId]
    if visual then return visual, visualId end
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
    if coreIds[id] then pcall(animation.removeVfx,self,coreIds[id]) end
end

function M.stop(reason)
    remove(CENTER_ID)
    idleSpellId,activeProfile=nil,nil
    remove(LEFT_ID)
    remove(RIGHT_ID)
    remove(CAST_ID)
    local spellId, effectId = activeSpellId, activeEffectId
    activeSpellId, activeEffectId, activeHands = nil, nil, nil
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

-- activeSpells:add does not attach hit VFX. Follow the live effect rather
-- than cast input so expiry, dispel and restored saves use the same lifecycle.
-- Keep this separate from preparation VFX: stop() must not remove armor.
function M.clearMageArmor()
    remove(ARMOR_ID)
    -- Clean up the engine-managed IDs used by the previous implementation.
    local defs = (balance.pureBonuses or {}).effects or {}
    for _, key in ipairs({ 'mageArmor1', 'mageArmor2', 'mageArmor3', 'mageArmorScroll' }) do
        if defs[key] then remove(defs[key].id) end
    end
    armorVfxId = nil
end

function M.updateMageArmor()
    local defs = (balance.pureBonuses or {}).effects or {}
    local effectId
    for _, key in ipairs({ 'mageArmor3', 'mageArmor2', 'mageArmor1', 'mageArmorScroll' }) do
        if defs[key] and pure.effectMagnitude(self, key) > 0 then
            effectId = defs[key].id
            break
        end
    end
    if effectId ~= armorVfxId then M.clearMageArmor() end
    if not effectId then return end
    local effect = core.magic.effects.records[effectId]
    local visual = (balance.pureBonuses or {}).mageArmorVisual or {}
    local model = effect and (visual.model or resolveStaticModel(effect.hitStatic))
    if not model then return end
    local ok = pcall(animation.addVfx, self, model, {
        particleTextureOverride = tostring(effect.particle or ''),
        loop = true,
        -- A private ID avoids engine cleanup during spell replacement.
        -- Reassert on update: OpenMW deduplicates this ID while it exists,
        -- and reattaches it if the actor's animation/model was rebuilt.
        vfxId = ARMOR_ID,
    })
    if ok then armorVfxId = effectId end
end

-- Native transparent particles precede the opaque FP hand pass. A small
-- alpha-safe billboard writes depth at the palm core, retaining native trails.
local function maintainForeground(boneName,id,particle)
    local coreId=coreIds[id]
    if not coreId then return end
    local settings=cfg.foreground or{}
    local player=types.Player and types.Player.objectIsInstance and types.Player.objectIsInstance(self)
    if not player then return end
    local fp=false
    if settings.enabled then
        local camera=require('openmw.camera')
        fp=camera.getMode()==camera.MODE.FirstPerson
    end
    local name=lower(particle):gsub('\\','/'):match('([^/]+)%.%w+$')
    local texture=fp and require('scripts.Requiem.casting_core_textures')[name]
    if not texture then pcall(animation.removeVfx,self,coreId);return end
    pcall(animation.addVfx,self,boneName==cfg.centerBone and settings.centerModel or settings.handModel,{
        boneName=boneName,particleTextureOverride=texture,loop=true,vfxId=coreId,useAmbientLight=true})
end

local function addHand(boneName, vfxId, particle, handModel)
    if not handModel or tostring(handModel) == '' then return false end
    if animation.hasBone and not animation.hasBone(self,boneName) then return false end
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
    if ok then maintainForeground(boneName,vfxId,particle) end
    return ok == true
end

local function castBurstEnabled(spellId)
    local profile=((balance.magicCasting or {}).spells or {})[lower(spellId)]
    return not profile or profile.castBurst~=false
end

local function addCastStatic(staticId, particle, castModel, id)
    staticId = tostring(staticId or '')
    if staticId == '' or not castModel or tostring(castModel) == '' then return false end
    local options = {
        particleTextureOverride = tostring(particle or ''),
        loop = false,
        vfxId = id or CAST_ID,
        useAmbientLight = true,
    }
    local ok = pcall(animation.addVfx, self, tostring(castModel), options)
    return ok == true
end

-- The owned socket is animated by the same KF state as the hands, including
-- frozen READY and cosmetic holds. The particle system itself keeps running.
local function maintainActiveHands()
    local effect=effectForSpell(activeSpellId)
    if not effect then return end
    if activeHands=='both' then
        remove(LEFT_ID);remove(RIGHT_ID)
        return addHand(cfg.centerBone,CENTER_ID,effect.particle,cfg.centerModel)
    end
    remove(CENTER_ID)
    if activeHands=='left' then
        remove(RIGHT_ID)
        return addHand('Bip01 L Hand',LEFT_ID,effect.particle,cfg.handModel)
    end
    remove(LEFT_ID)
    return addHand('Bip01 R Hand',RIGHT_ID,effect.particle,cfg.handModel)
end

function M.start(spellId,mode,options)
    local fromIdle=idleSpellId==tostring(spellId)
    remove(CENTER_ID);if not fromIdle then remove(LEFT_ID);remove(RIGHT_ID)end
    remove(CAST_ID);remove(RELEASE_ID);idleSpellId=nil
    local effect,effectId=effectForSpell(spellId)
    if not effect then M.stop('missing-effect');return false,{spellId=tostring(spellId or''),reason='missing-effect'}end
    local particle=tostring(effect.particle or'');local castStatic=tostring(effect.castStatic or'')
    local handModel=cfg.handModel;local castModel=resolveStaticModel(castStatic)
    activeProfile=options and options.profile or((balance.magicCasting or{}).spells or{})[lower(spellId)]
    activeHands=require('scripts.Requiem.cast_animation').hands(mode,activeProfile)
    activeSpellId,activeEffectId=tostring(spellId),tostring(effectId or'')
    local preparing=options and options.preparing==true
    local left,right=false,false
    local centered=false
    if activeHands=='both' then
        remove(LEFT_ID);remove(RIGHT_ID)
        centered=addHand(cfg.centerBone,CENTER_ID,particle,cfg.centerModel)
    elseif activeHands=='left' then
        remove(RIGHT_ID);left=addHand('Bip01 L Hand',LEFT_ID,particle,handModel)
    else remove(LEFT_ID);right=addHand('Bip01 R Hand',RIGHT_ID,particle,handModel) end
    local cast=not preparing and castBurstEnabled(spellId)
        and addCastStatic(castStatic,particle,castModel,RELEASE_ID)
    return preparing or left or right or centered or cast,{spellId=activeSpellId,effectId=activeEffectId,
        particle=particle,castStatic=castStatic,handModel=handModel or'',castModel=castModel or'',
        left=left,right=right,center=centered,cast=cast}
end

-- A release burst belongs to the committed cast, not its preparation lease.
-- OpenMW expires this non-looping model; stopping the pose cannot erase the
-- burst in the same frame as the release marker.
function M.release(spellId)
    if not castBurstEnabled(spellId) then return false end
    local effect=effectForSpell(spellId)
    if not effect then return false end
    remove(RELEASE_ID)
    return addCastStatic(effect.castStatic,effect.particle,
        resolveStaticModel(effect.castStatic),RELEASE_ID)
end

-- Flight Animated 0.71 clears all actor VFX when changing its ring presentation.
-- Reassert only our idempotent hand IDs; do not replay the one-shot cast static
-- or remove another mod's effects. Mage Armor already has its own recovery path.
function M.maintainHands(spellId)
    if spellId then
        local effect,effectId=effectForSpell(spellId);if not effect then return end
        activeSpellId,activeEffectId=tostring(spellId),tostring(effectId)
        activeProfile=((balance.magicCasting or{}).spells or{})[lower(spellId)]
    end
    if not activeSpellId then return end
    local cast=require('scripts.Requiem.cast_animation')
    activeHands=cast.activeHands()or activeHands or cast.hands(nil,activeProfile)
    maintainActiveHands()
end

-- Called by the existing presentation owners, after input/lifecycle handling.
function M.update(dt,readiedSpellId)
    if activeSpellId then maintainActiveHands();return end
    local effect=cfg.readiedEnabled and readiedSpellId and effectForSpell(readiedSpellId)
    if not effect then
        if idleSpellId then remove(LEFT_ID);remove(RIGHT_ID);idleSpellId=nil end
        return
    end
    if idleSpellId~=tostring(readiedSpellId)then remove(LEFT_ID);remove(RIGHT_ID)end
    idleSpellId=tostring(readiedSpellId)
    addHand('Bip01 L Hand',LEFT_ID,effect.particle,cfg.handModel)
    addHand('Bip01 R Hand',RIGHT_ID,effect.particle,cfg.handModel)
end

function M.isActive()
    return activeSpellId ~= nil
end

return M
