---@omw-context player
-- Morrowind Requiem v0.96z20
-- Player-side Sneak/perk resolver + scene-aware lighting profile.
--
-- OpenMW 0.51 does not expose a final rendered "illumination on actor" value.
-- Requiem therefore builds one player-lighting profile from engine-visible
-- inputs: time/weather, nearby Light records, world occlusion, and equipped
-- carried lights. NPC observers consume this same shared value so every actor
-- agrees on how exposed the player is.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local clothingCategories = require('scripts.Requiem.clothing_categories')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local armorClass = require('scripts.Requiem.armor_class')
local armorWeight = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local Armor = types.Armor
local Light = types.Light
local spellLightId = balance.magic.alteration.spells.requiem_alt_light.orb.recordId
local NPC = types.NPC
local nativeGate = require('scripts.Requiem.native_sneak_gate').new(function()
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.sneak
    return getter and getter(self) or nil
end)
local lastNativeSignature = nil
local cfg = balance.stealthPrototype or {}
local perkCfg = ((balance.perks or {}).sneak or {})

local elapsed = 0.0
local lightingElapsed = 0.0
local lastSignature = nil
local cachedProfile = nil
local cachedLighting = nil
local lastLightingError = nil

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function clamp(v, low, high)
    if v < low then return low end
    if v > high then return high end
    return v
end

local function curve(points, x)
    if type(points) ~= 'table' or #points == 0 then return 1.0 end
    if #points == 1 then return number(points[1][2], 1.0) end
    x = number(x, 0.0)
    if x <= number(points[1][1], 0.0) then return number(points[1][2], 1.0) end
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        local x1, y1 = number(a[1], 0.0), number(a[2], 1.0)
        local x2, y2 = number(b[1], x1), number(b[2], y1)
        if x <= x2 then
            if math.abs(x2 - x1) < 0.0001 then return y2 end
            local t = (x - x1) / (x2 - x1)
            return y1 + (y2 - y1) * t
        end
    end
    return number(points[#points][2], 1.0)
end

local function perkActive(id)
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, id)
    return ok and value == true
end

local function baseSneak()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, 'sneak')
        if ok and value ~= nil then return math.max(0.0, number(value, 0.0)) end
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.sneak
    if not getter then return 0.0 end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then return 0.0 end
    return math.max(0.0, number(stat.base, 0.0))
end

-- v0.96z9: distinguish Requiem invisibility from OpenMW's native
-- magical-hidden state. The Requiem test spell intentionally renders with
-- Chameleon 74%, below OpenMW's >=75% magical-hidden threshold, so Combat AI
-- can still engage it after Requiem hearing confirmation.
local function requiemInvisibilityActive()
    local maintained = I.RequiemMaintainedSelfBuff
    if maintained and type(maintained.isConcealed) == 'function' then
        local ok, concealed = pcall(maintained.isConcealed)
        if ok and concealed == true then return true end
    end
    local testCfg = cfg.stealthSkillTestBootstrap or {}
    local spellId = tostring(testCfg.invisibilityTestSpellId or '')
    if spellId == '' then return false end
    local okSpells, spells = pcall(Actor.activeSpells, self)
    if not okSpells or not spells then return false end
    local okActive, active = pcall(function() return spells:isSpellActive(spellId) end)
    return okActive and active == true
end

local function nativeMagicalHiddenProfile()
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return false, 0.0, 0.0 end
    local invisId = (core.magic and core.magic.EFFECT_TYPE and core.magic.EFFECT_TYPE.Invisibility) or 'invisibility'
    local chamId = (core.magic and core.magic.EFFECT_TYPE and core.magic.EFFECT_TYPE.Chameleon) or 'chameleon'
    local invisMag, chamMag = 0.0, 0.0
    local okInvis, invis = pcall(function() return effects:getEffect(invisId) end)
    if okInvis and invis then invisMag = math.max(0.0, number(invis.magnitude, 0.0)) end
    local okCham, cham = pcall(function() return effects:getEffect(chamId) end)
    if okCham and cham then chamMag = math.max(0.0, number(cham.magnitude, 0.0)) end
    local threshold = math.max(0.0, number(cfg.engineMagicalHiddenChameleonThreshold, 75.0))
    return invisMag > 0.0 or chamMag >= threshold, invisMag, chamMag
end



local function customEffectMagnitude(effectId)
    effectId = tostring(effectId or '')
    if effectId == '' then return 0.0 end
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return 0.0 end
    local okEffect, effect = pcall(function() return effects:getEffect(effectId) end)
    if not okEffect or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

local function equippedArmorProfile()
    local count = 0
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false, 0 end
    local includeShield = cfg.sneakHeavyArmorIncludesShield == true
    local rawWeight, weighed = 0.0, {}
    for _, item in pairs(equipment) do
        if item and clothingCategories.isArmor(item) then
            -- Hearing counts each worn piece once, including shields, independently
            -- of the heavy-armor restriction and effective encumbrance perks.
            if rawWeight ~= nil and not weighed[item] then
                weighed[item] = true
                local okWeight, weight = pcall(armorWeight.getRawWeight, item)
                rawWeight = okWeight and (rawWeight + weight) or nil
            end
            local isShield = false
            local okRec, rec = pcall(Armor.record, item)
            if okRec and rec then isShield = rec.type == Armor.TYPE.Shield end
            if includeShield or not isShield then
                local okSkill, skillId = pcall(armorClass.getSkillId, item)
                if okSkill and skillId == 'heavyarmor' then count = count + 1 end
            end
        end
    end
    return count > 0, count, rawWeight
end

-- Lighting -------------------------------------------------------------------

local function daynessFromHour(hour)
    hour = number(hour, 12.0) % 24.0
    local dawn = number(cfg.lightingDawnStartHour, 5.0)
    local day = number(cfg.lightingDayStartHour, 7.0)
    local dusk = number(cfg.lightingDuskStartHour, 19.0)
    local night = number(cfg.lightingNightStartHour, 21.0)
    if hour >= day and hour < dusk then return 1.0 end
    if hour >= night or hour < dawn then return 0.0 end
    if hour >= dawn and hour < day then
        return clamp((hour - dawn) / math.max(0.01, day - dawn), 0.0, 1.0)
    end
    return 1.0 - clamp((hour - dusk) / math.max(0.01, night - dusk), 0.0, 1.0)
end

local function gameHour()
    return (number(core.getGameTime(), 0.0) / 3600.0) % 24.0
end

local function weatherNumber(methodName, cell, fallback)
    local weather = core.weather
    if not weather or type(weather[methodName]) ~= 'function' or not cell then return fallback end
    local ok, value = pcall(weather[methodName], cell)
    if not ok or value == nil then return fallback end
    return number(value, fallback)
end

local function colorLuminance(color)
    if not color then return 1.0 end
    local ok, value = pcall(function()
        return number(color.r, 1.0) * 0.2126
            + number(color.g, 1.0) * 0.7152
            + number(color.b, 1.0) * 0.0722
    end)
    if not ok then return 1.0 end
    -- Very saturated lights are still perceptually bright enough to reveal a
    -- silhouette. Do not let a dark RGB tint zero the contribution entirely.
    return clamp(value, number(cfg.lightingMinimumColorLuminance, 0.30), 1.0)
end

local function clearLightRay(lightPos, targetPos)
    if cfg.lightingLocalLightOcclusionEnabled == false then return true end
    local delta = targetPos - lightPos
    local length = delta:length()
    local start = lightPos
    if length > 24.0 then
        start = lightPos + delta * (number(cfg.lightingRayStartOffset, 12.0) / length)
    end
    local collisionType = nearby.COLLISION_TYPE.World
        + nearby.COLLISION_TYPE.Door
        + nearby.COLLISION_TYPE.HeightMap
    local ok, result = pcall(nearby.castRay, start, targetPos, {
        ignore = self,
        collisionType = collisionType,
    })
    return ok and result and result.hit == false
end

local function equippedLightProfile()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false, 0.0, nil end
    local strongest = 0.0
    local recordId = nil
    for _, item in pairs(equipment) do
        if item and Light.objectIsInstance(item) then
            local okRec, rec = pcall(Light.record, item)
            -- OpenMW: isOffByDefault suppresses a placed light, but the
            -- same Light record still works while carried in inventory/equipped.
            if okRec and rec then
                local radius = math.max(0.0, number(rec.radius, 0.0))
                local strength = colorLuminance(rec.color) * clamp(radius / math.max(1.0, number(cfg.lightingCarriedLightReferenceRadius, 256.0)), 0.25, 1.50)
                if rec.isNegative == true then strength = -strength end
                if strength > strongest then
                    strongest = strength
                    recordId = rec.id
                end
            end
        end
    end
    return strongest > 0.0, strongest, recordId
end

local function localLightContribution(targetPos)
    if cfg.lightingLocalLightsEnabled == false then return 0.0, 0, 0.0 end
    local scanRadius = math.max(1.0, number(cfg.lightingLocalLightScanRadius, 1800.0))
    local strengthScale = math.max(0.0, number(cfg.lightingLocalLightStrength, 0.65))
    local radiusScale = math.max(0.05, number(cfg.lightingLocalLightRadiusMultiplier, 1.0))
    local falloffPower = math.max(0.25, number(cfg.lightingLocalLightFalloffPower, 1.35))
    local contribution = 0.0
    local strongest = 0.0
    local count = 0

    for _, item in pairs(nearby.items or {}) do
        if item and item ~= self and Light.objectIsInstance(item) then
            local okValid, valid = pcall(item.isValid, item)
            if okValid and valid == true then
                local okRec, rec = pcall(Light.record, item)
                -- The spell used to illuminate the actor outside this placed-light sampler.
                if okRec and rec and rec.id ~= spellLightId
                    and not (rec.isOffByDefault == true and cfg.lightingCountOffByDefaultLights ~= true)
                    and (cfg.lightingRequireDynamicLocalLight == false or rec.isDynamic == true)
                then
                    local radius = math.max(0.0, number(rec.radius, 0.0)) * radiusScale
                    if radius > 0.0 and radius <= scanRadius * 4.0 then
                        local delta = targetPos - item.position
                        local distance = delta:length()
                        if distance <= math.min(radius, scanRadius) and clearLightRay(item.position, targetPos) then
                            local proximity = clamp(1.0 - distance / math.max(1.0, radius), 0.0, 1.0)
                            local amount = strengthScale * (proximity ^ falloffPower) * colorLuminance(rec.color)
                            if rec.isNegative == true then amount = -amount end
                            contribution = contribution + amount
                            count = count + 1
                            if amount > strongest then strongest = amount end
                        end
                    end
                end
            end
        end
    end

    local cap = math.max(0.0, number(cfg.lightingLocalLightMaxContribution, 0.80))
    return clamp(contribution, -cap, cap), count, strongest
end

local function buildLightingProfile()
    local cell = self.cell
    local hour = gameHour()
    local dayness = daynessFromHour(hour)
    local hasSky = cell and (cell.isExterior == true or cell.hasSky == true)
    local ambient
    local sunPercentage = 0.0
    local sunVisibility = 0.0
    local source = hasSky and 'sky' or 'interior'

    if hasSky then
        sunPercentage = clamp(weatherNumber('getCurrentSunPercentage', cell, dayness), 0.0, 1.0)
        sunVisibility = clamp(weatherNumber('getCurrentSunVisibility', cell, 1.0), 0.0, 1.0)
        local nightAmbient = clamp(number(cfg.lightingExteriorNightAmbient, 0.30), 0.0, 1.5)
        local dayAmbient = clamp(number(cfg.lightingExteriorDayAmbient, 0.78), 0.0, 1.5)
        local weatherDarkening = clamp(number(cfg.lightingWeatherDarkeningStrength, 0.35), 0.0, 1.0)
        local weatherMultiplier = 1.0 - dayness * weatherDarkening * (1.0 - sunVisibility)
        ambient = (nightAmbient + (dayAmbient - nightAmbient) * dayness) * weatherMultiplier
        ambient = ambient + math.max(0.0, number(cfg.lightingDirectSunContribution, 0.22)) * sunPercentage * sunVisibility
    else
        ambient = math.max(0.0, number(cfg.lightingInteriorAmbient, 0.30))
    end

    local targetPos = self.position + util.vector3(0, 0, number(cfg.playerAimSecondaryHeight, 75.0))
    local localContribution, localCount, strongestLocal = localLightContribution(targetPos)
    local carried, carriedStrength, carriedRecord = equippedLightProfile()
    local final = ambient + localContribution
    if carried then
        final = math.max(final, number(cfg.lightingCarriedLightVisibilityFloor, 0.92))
    end
    final = clamp(
        final,
        math.max(0.0, number(cfg.lightingMinimumVisibility, 0.18)),
        math.max(0.1, number(cfg.lightingMaximumVisibility, 1.10))
    )

    return {
        version = 1,
        visibilityMultiplier = final,
        ambient = ambient,
        localLightContribution = localContribution,
        localLightCount = localCount,
        strongestLocalLight = strongestLocal,
        carriedLight = carried,
        carriedLightStrength = carriedStrength,
        carriedLightRecordId = carriedRecord,
        hour = hour,
        dayness = dayness,
        sunPercentage = sunPercentage,
        sunVisibility = sunVisibility,
        source = source,
    }
end

local function fallbackLightingProfile(err)
    local cell = self.cell
    local hour = gameHour()
    local dayness = daynessFromHour(hour)
    local hasSky = cell and (cell.isExterior == true or cell.hasSky == true)
    local final
    if hasSky then
        local night = math.max(0.0, number(cfg.nightVisibilityMultiplier, 0.45))
        final = night + (1.0 - night) * dayness
    else
        final = math.max(0.0, number(cfg.interiorVisibilityMultiplier, 0.70))
    end
    return {
        version = 1,
        visibilityMultiplier = final,
        ambient = final,
        localLightContribution = 0.0,
        localLightCount = 0,
        strongestLocalLight = 0.0,
        carriedLight = false,
        carriedLightStrength = 0.0,
        carriedLightRecordId = nil,
        hour = hour, dayness = dayness, sunPercentage = 0.0, sunVisibility = 0.0,
        source = hasSky and 'fallback-sky' or 'fallback-interior',
        error = tostring(err or ''),
    }
end

local function safeBuildLightingProfile()
    if cfg.lightingEnabled == false then return fallbackLightingProfile('disabled') end
    local ok, profile = pcall(buildLightingProfile)
    if ok and type(profile) == 'table' then
        lastLightingError = nil
        return profile
    end
    local err = tostring(profile)
    if cfg.debugLogging == true and err ~= lastLightingError then
        lastLightingError = err
        if requiemDebugEnabled() then print('[Requiem:StealthLighting] FALLBACK | ' .. err) end
    end
    return fallbackLightingProfile(err)
end

local function refreshLighting(force)
    if force == true or cachedLighting == nil then
        cachedLighting = safeBuildLightingProfile()
    end
end


local function resolvedNoiseMovementMode()
    local moving = false
    local sprinting = false
    local movement = I.RequiemMovement
    if movement and type(movement.isMoving) == 'function' then
        local ok, value = pcall(movement.isMoving)
        if ok then moving = value == true end
    elseif self.controls then
        local forward = math.abs(number(self.controls.movement, 0.0))
        local side = math.abs(number(self.controls.sideMovement, 0.0))
        moving = math.max(forward, side) > 0.05
    end
    if not moving then return 'still' end

    if movement and type(movement.isSprinting) == 'function' then
        local ok, value = pcall(movement.isSprinting)
        if ok then sprinting = value == true end
    end
    if sprinting then return 'sprint' end
    if self.controls and self.controls.run == true then return 'run' end
    return 'walk'
end

local function buildProfile(assumeSneaking)
    local sneaking = assumeSneaking
    if sneaking == nil then sneaking = self.controls and self.controls.sneak == true end

    local skill = baseSneak()
    local requiemInvisible = requiemInvisibilityActive()
    local nativeHidden, nativeInvisibilityMagnitude, nativeChameleonMagnitude = nativeMagicalHiddenProfile()
    local invisible = requiemInvisible or nativeHidden
    local invisibilityMagnitude = requiemInvisible and 1.0 or nativeInvisibilityMagnitude
    local invisibilitySource = requiemInvisible and (nativeHidden and 'requiem+native' or 'requiem')
        or (nativeHidden and 'native' or 'none')
    local invisibilityCombatCompatible = requiemInvisible and not nativeHidden
    local heavy, heavyPieces, wornArmorWeight = equippedArmorProfile()
    local stealth1 = perkActive('requiem.sneak.stealth_1')
    local stealth2 = perkActive('requiem.sneak.stealth_2')
    local muffled = perkActive('requiem.sneak.muffled_movement')
    local acrobatics = perkActive('requiem.sneak.acrobatics')
    local shadowrunner = perkActive('requiem.sneak.shadowrunner')
    local deftStrike = perkActive('requiem.sneak.deft_strike')
    local anatomicalLore = perkActive('requiem.sneak.anatomical_lore')
    local advancedAnatomicalLore = perkActive('requiem.sneak.advanced_anatomical_lore')

    local rankBonus = 0.0
    if not heavy then
        if acrobatics then
            rankBonus = rankBonus + number((perkCfg.acrobatics or {}).effectiveSkillBonus, 10.0)
        end
        if shadowrunner then
            rankBonus = rankBonus + number((perkCfg.shadowrunner or {}).effectiveSkillBonus, 10.0)
        end
    end

    local effective = math.max(0.0, skill + rankBonus)
    -- v0.96z17 root mastery gate: raw Sneak skill has no detection benefit at
    -- all until Stealth I is owned. Stealth II improves the explicit per-point
    -- coefficient instead of granting a hidden lump of effective skill.
    local skillMultiplier = 1.0
    local skillReductionPerPoint = 0.0
    -- v0.96z20: Requiem-style Heavy Armor rule. Owning Stealth I still
    -- removes the unperked x3 crouch penalty in Heavy Armor, but Heavy Armor
    -- suppresses all positive Sneak-skill scaling from Stealth I/II. This
    -- mirrors the rest of the movement branch, whose bonuses are also disabled
    -- by Heavy Armor.
    local skillScalingBlockedByHeavyArmor = heavy and (stealth1 or stealth2)
    if not skillScalingBlockedByHeavyArmor then
        if stealth2 then
            skillReductionPerPoint = math.max(0.0, number((perkCfg.stealth2 or {}).detectionReductionPerSkillPoint, 0.0045))
        elseif stealth1 then
            skillReductionPerPoint = math.max(0.0, number((perkCfg.stealth1 or {}).detectionReductionPerSkillPoint, 0.0036))
        end
    end
    if skillReductionPerPoint > 0.0 then
        skillMultiplier = math.max(0.10, 1.0 - effective * skillReductionPerPoint)
    end
    local unperkedPenalty = 1.0
    if sneaking and not (stealth1 or stealth2) then
        unperkedPenalty = math.max(1.0, number(cfg.sneakUnperkedDetectionPenaltyMultiplier, 3.0))
    end

    local stanceMultiplier = sneaking and math.max(0.0, number(cfg.sneakStanceDetectionMultiplier, 0.35)) or 1.0
    local detectionMultiplier = sneaking and (stanceMultiplier * skillMultiplier * unperkedPenalty) or 1.0
    if sneaking and shadowrunner and not heavy then
        detectionMultiplier = detectionMultiplier * math.max(0.0, number((perkCfg.shadowrunner or {}).visualDetectionMultiplier, 0.90))
    end

    -- Worn visual concealment shares this one observer profile. It neither
    -- mutates Sneak/mastery/armor gates nor changes hearing or native hidden AI.
    local visualDef=balance.pureBonuses.effects.visualDetectionReduction
    local visualReduction=math.min(100.0,customEffectMagnitude(visualDef.id))
    local itemVisualMultiplier=1.0-visualReduction/100.0
    detectionMultiplier=detectionMultiplier*itemVisualMultiplier

    local emittedNoiseMultiplier = 1.0
    local displayNoiseModifier = 1.0
    local muffleCfg = cfg.muffle or {}
    local muffleMagicRawPercent = math.max(0.0, customEffectMagnitude(muffleCfg.effectId or 'requiem_muffle'))

    -- v0.96z81an: Khajiit Feline Grace uses the same Muffle MagicEffect as
    -- spells with no footwear condition. Khajiit cannot equip boots in the
    -- first place, so an additional Heavy Boots gate is redundant.
    local khajiitRacialCfg = ((balance.racialTraits or {}).khajiit or {})
    local racialMuffleConfigured = math.max(0.0, math.min(100.0,
        number(khajiitRacialCfg.mufflePercent, 0.0)))
    local racialMuffleOwned = 0.0
    if racialMuffleConfigured > 0.0 then
        local okBook, spellbook = pcall(Actor.spells, self)
        if okBook and spellbook and spellbook.req_race_khajiit_grace ~= nil then
            racialMuffleOwned = math.min(racialMuffleConfigured, muffleMagicRawPercent)
        end
    end
    local nonRacialMuffle = math.max(0.0, muffleMagicRawPercent - racialMuffleOwned)
    local racialMuffleApplied = racialMuffleOwned
    local muffleMagicActivePercent = math.max(0.0, math.min(100.0, nonRacialMuffle + racialMuffleApplied))

    -- v0.96z15: crouching itself is quieter, independently of walk/run mode.
    -- This gives the accepted model: sneak-walk 25%, sneak-run 50% before
    -- equipment/perks/Muffle. Magical Muffle and Sneak noise perks remain
    -- Sneak-only aids; their ACTIVE strength is also published separately for
    -- the Character Sheet's stable (mode-independent) noise modifier display.
    local sneakNoiseMultiplier = sneaking and math.max(0.0, number(cfg.sneakMovementNoiseMultiplier, 0.50)) or 1.0
    emittedNoiseMultiplier = emittedNoiseMultiplier * sneakNoiseMultiplier

    local muffleMagicPercent = sneaking and muffleMagicActivePercent or 0.0
    local perkNoiseMultiplier = 1.0
    if muffled and not heavy then
        perkNoiseMultiplier = perkNoiseMultiplier * math.max(0.0, number((perkCfg.muffledMovement or {}).movementNoiseMultiplier, 0.85))
    end
    if shadowrunner and not heavy then
        perkNoiseMultiplier = perkNoiseMultiplier * math.max(0.0, number((perkCfg.shadowrunner or {}).movementNoiseMultiplier, 0.90))
    end

    displayNoiseModifier = displayNoiseModifier * perkNoiseMultiplier
    displayNoiseModifier = displayNoiseModifier * math.max(0.0, 1.0 - muffleMagicActivePercent / 100.0)

    if sneaking then
        emittedNoiseMultiplier = emittedNoiseMultiplier * perkNoiseMultiplier
    end
    emittedNoiseMultiplier = emittedNoiseMultiplier * math.max(0.0, 1.0 - muffleMagicPercent / 100.0)

    -- Alcohol affects coordination/noise directly rather than draining Agility.
    local alcoholNoiseMultiplier = 1.0
    local alcohol = I.RequiemAlcohol
    if alcohol and type(alcohol.getState) == 'function' then
        local okAlcohol, alcoholState = pcall(alcohol.getState)
        if okAlcohol and type(alcoholState) == 'table' then
            alcoholNoiseMultiplier = math.max(1.0, number(alcoholState.noiseMultiplier, 1.0))
        end
    end
    emittedNoiseMultiplier = emittedNoiseMultiplier * alcoholNoiseMultiplier
    displayNoiseModifier = displayNoiseModifier * alcoholNoiseMultiplier

    local spellNoiseMultiplier = 0.0
    local spellNoiseSpellId = ''
    local spellNoiseSchool = ''
    local spellNoise = I.RequiemSpellNoise
    if spellNoise and type(spellNoise.getState) == 'function' then
        local ok, state = pcall(spellNoise.getState)
        if ok and type(state) == 'table' then
            spellNoiseMultiplier = math.max(0.0, number(state.multiplier, 0.0))
            spellNoiseSpellId = tostring(state.spellId or '')
            spellNoiseSchool = tostring(state.school or '')
        end
    end

    local acrobaticsKnockdownForceMultiplier = 1.0
    if acrobatics and not heavy then
        acrobaticsKnockdownForceMultiplier = math.max(0.0, math.min(1.0,
            number((perkCfg.acrobatics or {}).specialKnockdownForceMultiplier, 0.50)))
    end

    local weaponNoiseMultiplier = 0.0
    local weaponNoiseClass = ''
    local weaponNoiseRecordId = ''
    local weaponNoise = I.RequiemWeaponNoise
    if weaponNoise and type(weaponNoise.getState) == 'function' then
        local ok, state = pcall(weaponNoise.getState)
        if ok and type(state) == 'table' then
            weaponNoiseMultiplier = math.max(0.0, number(state.multiplier, 0.0))
            weaponNoiseClass = tostring(state.weaponClass or '')
            weaponNoiseRecordId = tostring(state.recordId or '')
        end
    end

    refreshLighting(false)
    local lighting = cachedLighting or safeBuildLightingProfile()

    return {
        version = 1,
        sneaking = sneaking == true,
        sneakMastery = stealth1 or stealth2,
        baseSkill = skill,
        effectiveSkill = effective,
        rankBonus = rankBonus,
        stanceDetectionMultiplier = stanceMultiplier,
        skillDetectionMultiplier = skillMultiplier,
        unperkedPenaltyMultiplier = unperkedPenalty,
        visualDetectionMultiplier = detectionMultiplier,
        visualDetectionReductionPercent = visualReduction,
        itemVisualDetectionMultiplier = itemVisualMultiplier,
        invisibilityActive = invisible == true,
        invisibilityMagnitude = invisibilityMagnitude,
        invisibilitySource = invisibilitySource,
        invisibilityCombatCompatible = invisibilityCombatCompatible,
        nativeMagicalHidden = nativeHidden,
        nativeInvisibilityMagnitude = nativeInvisibilityMagnitude,
        nativeChameleonMagnitude = nativeChameleonMagnitude,
        -- Hearing uses movement mode x Sneak stance x armor x Sneak-only
        -- perks/Muffle. The display modifier intentionally excludes movement
        -- mode and Sneak stance so the Character Sheet number stays stable.
        hearingDetectionMultiplier = 1.0,
        emittedNoiseMultiplier = emittedNoiseMultiplier,
        displayNoiseModifier = displayNoiseModifier,
        sneakNoiseMultiplier = sneakNoiseMultiplier,
        muffleMagicPercent = muffleMagicPercent,
        muffleMagicActivePercent = muffleMagicActivePercent,
        muffleMagicMultiplier = math.max(0.0, 1.0 - muffleMagicPercent / 100.0),
        racialNoiseReductionPercent = racialMuffleApplied,
        racialNoiseMultiplier = math.max(0.0, 1.0 - racialMuffleApplied / 100.0),
        spellNoiseMultiplier = spellNoiseMultiplier,
        spellNoiseSpellId = spellNoiseSpellId,
        spellNoiseSchool = spellNoiseSchool,
        weaponNoiseMultiplier = weaponNoiseMultiplier,
        weaponNoiseClass = weaponNoiseClass,
        weaponNoiseRecordId = weaponNoiseRecordId,
        acrobaticsKnockdownForceMultiplier = acrobaticsKnockdownForceMultiplier,
        skillReductionPerPoint = skillReductionPerPoint,
        skillScalingBlockedByHeavyArmor = skillScalingBlockedByHeavyArmor == true,
        -- Resolved from player-local controls. Numeric actor speed is diagnostic only.
        movementNoiseMode = resolvedNoiseMovementMode(),
        heavyArmorWorn = heavy == true,
        heavyArmorPieces = heavyPieces,
        wornArmorWeight = wornArmorWeight,
        lightingVisibilityMultiplier = number(lighting.visibilityMultiplier, 1.0),
        lighting = lighting,
        perks = {
            stealth1 = stealth1,
            stealth2 = stealth2,
            muffledMovement = muffled,
            acrobatics = acrobatics,
            shadowrunner = shadowrunner,
            deftStrike = deftStrike,
            anatomicalLore = anatomicalLore,
            advancedAnatomicalLore = advancedAnatomicalLore,
        },
    }
end

local function signature(p)
    local lighting = p.lighting or {}
    return string.format(
        'sneak=%s invis=%s(%.1f/%s safe=%s) skill=%.0f eff=%.0f bonus=%.0f det=%.3f stance=%.3f skillx=%.3f skillPer=%.3f%% skillGate=%s penalty=%.2f emit=%.3f sneakNoise=%.2f displayNoise=%.3f muffleMagic=%.0f%%(active=%.0f%%) spellNoise=%.2f(%s/%s) weaponNoise=%.2f(%s/%s) acroKDForce=%.2f moveMode=%s heavy=%s/%d armorWeight=%.17g light=%.3f(%s amb=%.2f local=%.2f/%d carried=%s) perks=%s%s%s%s%s%s%s%s',
        tostring(p.sneaking), tostring(p.invisibilityActive == true), number(p.invisibilityMagnitude, 0.0),
        tostring(p.invisibilitySource or 'none'), tostring(p.invisibilityCombatCompatible == true),
        p.baseSkill, p.effectiveSkill, p.rankBonus,
        p.visualDetectionMultiplier, p.stanceDetectionMultiplier, p.skillDetectionMultiplier, number(p.skillReductionPerPoint, 0.0) * 100.0, p.skillScalingBlockedByHeavyArmor and 'heavy' or 'active', p.unperkedPenaltyMultiplier,
        p.emittedNoiseMultiplier, number(p.sneakNoiseMultiplier, 1.0), number(p.displayNoiseModifier, 1.0), number(p.muffleMagicPercent, 0.0), number(p.muffleMagicActivePercent, 0.0), number(p.spellNoiseMultiplier, 0.0), tostring(p.spellNoiseSpellId or '-'), tostring(p.spellNoiseSchool or '-'), number(p.weaponNoiseMultiplier, 0.0), tostring(p.weaponNoiseClass or '-'), tostring(p.weaponNoiseRecordId or '-'), number(p.acrobaticsKnockdownForceMultiplier, 1.0), tostring(p.movementNoiseMode or 'still'), tostring(p.heavyArmorWorn), p.heavyArmorPieces, number(p.wornArmorWeight, -1),
        number(p.lightingVisibilityMultiplier, 1.0), tostring(lighting.source or '?'),
        number(lighting.ambient, 0.0), number(lighting.localLightContribution, 0.0),
        math.floor(number(lighting.localLightCount, 0.0)), tostring(lighting.carriedLight == true),
        p.perks.stealth1 and 'S1' or '-', p.perks.stealth2 and 'S2' or '-', p.perks.muffledMovement and 'M' or '-',
        p.perks.acrobatics and 'A' or '-', p.perks.shadowrunner and 'R' or '-',
        p.perks.deftStrike and 'D' or '-', p.perks.anatomicalLore and 'N' or '-', p.perks.advancedAnatomicalLore and 'X' or '-'
    )
end

local function publish(force)
    cachedProfile = buildProfile(nil)
    local gate = nativeGate.sync(cfg.nativeSneakPerkGateEnabled ~= false
        and (not cachedProfile.sneakMastery or cachedProfile.skillScalingBlockedByHeavyArmor))
    if gate then
        cachedProfile.nativeSneakSkill = gate.native
        local nativeSig = string.format('blocked=%s|base=%.1f|source=%.1f|native=%.1f|owned=%.1f',
            tostring(gate.blocked), cachedProfile.baseSkill, gate.source, gate.native, gate.owned)
        if nativeSig ~= lastNativeSignature then
            lastNativeSignature = nativeSig
            if cfg.debugLogging == true and requiemDebugEnabled() then
                print('[Requiem:StealthProfile] NATIVE_SNEAK_GATE | ' .. nativeSig)
            end
        end
    end
    local sig = signature(cachedProfile)
    if force ~= true and sig == lastSignature then return end
    lastSignature = sig
    core.sendGlobalEvent('RequiemPlayerStealthProfileUpdate', cachedProfile)
    if cfg.debugLogging == true then if requiemDebugEnabled() then print('[Requiem:StealthProfile] PUBLISH | ' .. sig) end end
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    lightingElapsed = lightingElapsed + dt
    if lightingElapsed >= math.max(0.05, number(cfg.lightingRefreshSeconds, 0.25)) then
        lightingElapsed = 0.0
        cachedLighting = safeBuildLightingProfile()
    end

    elapsed = elapsed + dt
    if elapsed < math.max(0.05, number(cfg.stealthProfileRefreshSeconds, 0.10)) then return end
    elapsed = 0.0
    publish(false)
end

local function reset()
    elapsed = 0.0
    lightingElapsed = 0.0
    lastSignature = nil
    cachedProfile = nil
    lastLightingError = nil
    cachedLighting = safeBuildLightingProfile()
end

return {
    interfaceName = 'RequiemStealth',
    interface = {
        version = 3,
        getSourceSneak = nativeGate.source,
        getProfile = function()
            cachedProfile = buildProfile(nil)
            return cachedProfile
        end,
        getSneakingProfile = function()
            return buildProfile(true)
        end,
        getLightingProfile = function()
            refreshLighting(false)
            return cachedLighting
        end,
        -- Source changes publish before attacks/activation, independent of the
        -- ordinary perception cadence. No extra concealment state is cached.
        refresh = function() publish(true) end,
    },
    engineHandlers = {
        onInit = function() reset(); publish(true) end,
        onSave = nativeGate.save,
        onLoad = function(data) nativeGate.load(data); lastNativeSignature=nil; reset(); publish(true) end,
        onUpdate = onUpdate,
    },
}
