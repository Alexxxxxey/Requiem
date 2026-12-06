---@omw-context local
-- Morrowind Requiem v0.96z80c Guard core + PLAYER input bridge hotfix + deterministic NPC Guard AI.
--
-- Requiem owns Guard mechanics and animation resources, and exposes the
-- same-actor interface consumed by combat.lua. External block owners conflict.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local chargenProgress = require('scripts.Requiem.chargen_progress')
local anim = require('openmw.animation')
local nearby = require('openmw.nearby')
local balance = require('scripts.Requiem.balance_config')
local nativeKnockout = require('scripts.Requiem.native_knockout')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local common = require('scripts.Requiem.guard_common')
local wardActorRules = require('scripts.Requiem.ward_actor_rules')

local AI = I.AI

local Actor = types.Actor
local Armor = types.Armor
local NPC = types.NPC
local Player = types.Player
local Weapon = types.Weapon

local cfg = balance.combat.guard
local npcAiCfg = cfg.npcAi or {}
local DEBUG = cfg.debugLogging ~= false
local NPC_AI_DEBUG = DEBUG and npcAiCfg.debugLogging ~= false

local gameplayInput = nil
if self.type == Player then
    gameplayInput = require('scripts.Requiem.gameplay_input')
end

local STATE_IDLE = 'IDLE'
local STATE_RAISING = 'RAISING'
local STATE_READY = 'READY'

local state = STATE_IDLE
local activeTool = nil
local perfectWindowRemaining = 0.0
local recoveryRemaining = 0.0
local raisedPriority = nil
local raisedBlendMask = nil
local shieldMotion = nil
local shieldWeaponAside
local attackWasPressed, consumedAttack = false, false
local missingAnimationLogged = {}
local ngardeConflictLogged = false
local lastToolSignature = nil
local holdDebugRemaining = 0.0
local isWardReady
local canRestoreArmPose
local blockingItemClock, blockingItemSequence = 0.0, 0
local pendingItemTransfers, itemTransferOrder = {}, {}

-- v0.47 NPC Guard AI runtime. The AI only decides when to request the same
-- Guard used by the player; none of these fields alter Guard effectiveness.
local npcThreat = nil
local npcThreatMemoryRemaining = 0.0
local npcReactionRemaining = nil
local npcGuardHoldRemaining = 0.0
local npcVoluntaryCooldownRemaining = 0.0

-- Every active actor script can announce its own physical wind-up to nearby
-- actors. Receivers accept the signal only when their own Combat AI targets
-- the attacker, so this is deterministic threat routing rather than aggro.
local outgoingThreatCooldown = 0.0
local outgoingRangedCharging = false

local function clamp(value, low, high)
    value = tonumber(value) or 0.0
    return math.max(low, math.min(high, value))
end

local function dynamicMaximum(stat)
    if not stat then
        return 0.0
    end
    return math.max(
        0.0,
        (tonumber(stat.base) or 0.0) + (tonumber(stat.modifier) or 0.0)
    )
end

local function getFatigueStat()
    return Actor.stats.dynamic.fatigue(self)
end

local function getFatigueRatio()
    local fatigue = getFatigueStat()
    if not fatigue then
        return 1.0
    end
    local maximum = dynamicMaximum(fatigue)
    if maximum <= 0.0 then
        return 0.0
    end
    return clamp((tonumber(fatigue.current) or 0.0) / maximum, 0.0, 1.0)
end

local function getEndurance()
    local getter = Actor.stats and Actor.stats.attributes and Actor.stats.attributes.endurance
    if not getter then
        return 0.0
    end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then
        return 0.0
    end
    return math.max(0.0, tonumber(stat.modified) or tonumber(stat.base) or 0.0)
end

local function naturalFatigueRegenRate(fatigue)
    if cfg.holdFatigueNetOfNaturalRegen == false or not fatigue then
        return 0.0
    end

    local health = Actor.stats.dynamic.health(self)
    if health and (tonumber(health.current) or 0.0) <= 0.0 then
        return 0.0
    end

    -- Match attribute_effects.lua exactly: Fatigue regenerates as a percentage
    -- of the CURRENT maximum, while its base percent is derived from the
    -- frozen starting Fatigue for the player (Requiem-style StaminaRate).
    local regenCap = math.max(0.0, (tonumber(fatigue.base) or 0.0) + (tonumber(fatigue.modifier) or 0.0))
    local current = tonumber(fatigue.current) or 0.0
    if regenCap <= 0.0 or current >= regenCap - 0.0001 then
        return 0.0
    end

    local owner = I.RequiemDerivedAttributes
    if owner and owner.getFatigueRegeneration then
        return math.max(0.0, owner.getFatigueRegeneration().pointsPerSecond)
    end
    local regenCfg = balance.fatigueRegen or {}
    local basePercent = tonumber(regenCfg.npcFallbackPercentMaxFatiguePerSecond) or 0.80
    if self.type == Player and I.RequiemLeveling and I.RequiemLeveling.getResourceBreakdown then
        local ok, resources = pcall(I.RequiemLeveling.getResourceBreakdown)
        local startingFatigue = ok and resources and resources.fatigue and tonumber(resources.fatigue.startingBase) or nil
        if startingFatigue ~= nil then
            basePercent = (tonumber(regenCfg.basePercentConstant) or 0.70)
                + startingFatigue * (tonumber(regenCfg.percentPerStartingFatigue) or 0.001)
        end
    end

    local bonusPercent = 0.0
    if derived and derived.enduranceFatigueRegenBonusPercent then
        bonusPercent = tonumber(derived.enduranceFatigueRegenBonusPercent(getEndurance())) or 0.0
    end
    local pureBonuses = pure and pure.get and pure.get(self) or nil
    bonusPercent = bonusPercent + math.max(0.0, tonumber(pureBonuses and pureBonuses.fatigueRegenerationPercent) or 0.0)

    local finalPercent = math.max(0.0, basePercent) * (1.0 + bonusPercent / 100.0)
    return math.max(0.0, regenCap * finalPercent / 100.0)
end

local function getBlockSkill()
    if not NPC.objectIsInstance(self) then
        return 0.0
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.block
    if not getter then
        return 0.0
    end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then
        return 0.0
    end
    return math.max(0.0, tonumber(stat.modified) or 0.0)
end

local function getEquipment(slot)
    local ok, item = pcall(Actor.getEquipment, self, slot)
    if ok then
        return item
    end
    return nil
end

local TWO_HANDED = {
    [Weapon.TYPE.LongBladeTwoHand] = true,
    [Weapon.TYPE.BluntTwoClose] = true,
    [Weapon.TYPE.BluntTwoWide] = true,
    [Weapon.TYPE.SpearTwoWide] = true,
    [Weapon.TYPE.AxeTwoHand] = true,
    [Weapon.TYPE.MarksmanBow] = true,
    [Weapon.TYPE.MarksmanCrossbow] = true,
}

local MELEE_ANIMATION = {
    [Weapon.TYPE.ShortBladeOneHand] = {
        group = 'requiemguardsupported',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.LongBladeOneHand] = {
        group = 'requiemguardsword',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.LongBladeTwoHand] = {
        group = 'requiemguardgreatsword',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.BluntOneHand] = {
        group = 'requiemguardsupported',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.BluntTwoClose] = {
        group = 'requiemguardaxe',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.BluntTwoWide] = {
        group = 'requiemguardpolearm',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.SpearTwoWide] = {
        group = 'requiemguardpolearm',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.AxeOneHand] = {
        group = 'requiemguardsupported',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
    [Weapon.TYPE.AxeTwoHand] = {
        group = 'requiemguardaxe',
        speed = 1.0,
        torso = false,
        vfxBone = 'Weapon Bone',
    },
}

local function animationMask(includeTorso, shieldOnly)
    if shieldOnly then
        return anim.BLEND_MASK.LeftArm
    end

    local mask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm
    if includeTorso then
        mask = mask + anim.BLEND_MASK.Torso
    end
    return mask
end

local function animationPriority(includeTorso, shieldOnly)
    local priority = {}
    priority[anim.BONE_GROUP.LeftArm] = anim.PRIORITY.Block
    if not shieldOnly then
        priority[anim.BONE_GROUP.RightArm] = anim.PRIORITY.Block
    end
    if includeTorso then
        priority[anim.BONE_GROUP.Torso] = anim.PRIORITY.Block
    end
    return priority
end

local function itemConditionData(item, record)
    -- v0.64: classic equipment durability is fully disabled.  Guard never
    -- treats an item as broken and never scales absorption by condition.
    if not record then return 1.0, 1.0, 1.0 end
    local maximum = math.max(1.0, tonumber(record.health) or 1.0)
    return 1.0, maximum, maximum
end

local function toolSignature(tool)
    if not tool then
        return 'none'
    end
    local itemId = tool.item and tostring(tool.item.id) or 'none'
    return string.format('%s:%s:%s', tool.kind, itemId, tostring(tool.weaponType or 'none'))
end

local function unarmedGuardGroup()
    if self.controls and self.controls.sneak and Actor.isOnGround(self) and not Actor.isSwimming(self)
        and anim.hasGroup(self, 'requiemguardunarmedcrouch') then
        return 'requiemguardunarmedcrouch'
    end
    -- Turns have no translation. Follow the actual lower-body gait for them too.
    local lane = anim.BONE_GROUP.LowerBody
    local gait = lane and anim.getActiveGroup and anim.hasAnimation(self) and anim.getActiveGroup(self, lane)
    if gait and gait:sub(-2) == 'hh' and (gait:match('^walk') or gait:match('^run') or gait:match('^turn')
            or gait:match('^requiemground') or gait:match('^requiemjog') or gait:match('^requiemsprint'))
        and anim.hasGroup(self, 'requiemguardunarmedstride') then
        return 'requiemguardunarmedstride'
    end
    return 'requiemguardunarmed'
end

local function selectGuardTool()
    if not wardActorRules.isEligible(self) then
        return nil
    end
    -- Spell/staff channels already own the arms. Equipment-powered reflection
    -- observes Guard itself and must remain compatible with ordinary blocking.
    local ward=I.RequiemReflectChannel
    if ward and type(ward.isActive)=='function' then
        local ok,active=pcall(ward.isActive)
        if not ok then return nil end
        if active then
            local provider=type(ward.getProvider)=='function' and ward.getProvider() or nil
            if not require('scripts.Requiem.ward_profiles').isBlockingProvider(provider) then return nil end
        end
    end

    local right = getEquipment(Actor.EQUIPMENT_SLOT.CarriedRight)
    local rightRecord = nil
    local weaponType = nil
    if right and Weapon.objectIsInstance(right) then
        local ok, record = pcall(Weapon.record, right)
        if ok and record then
            rightRecord = record
            weaponType = record.type
        end
    end

    local twoHanded = weaponType and TWO_HANDED[weaponType] == true
    local left = getEquipment(Actor.EQUIPMENT_SLOT.CarriedLeft)

    -- A real shield is preferred over a one-handed weapon.
    if not twoHanded and left and Armor.objectIsInstance(left) then
        local ok, record = pcall(Armor.record, left)
        if ok and record then
            local conditionRatio, condition, maxCondition = itemConditionData(left, record)
            if condition > 0.0 then
                return {
                    kind = 'shield',
                    armed = rightRecord ~= nil,
                    item = left,
                    record = record,
                    weight = math.max(0.0, tonumber(record.weight) or 0.0),
                    conditionRatio = conditionRatio,
                    condition = condition,
                    maxCondition = maxCondition,
                    animation = 'requiemguardshield',
                    animationSpeed = 1.0,
                    vfxBone = 'Shield Bone',
                    blendMask = animationMask(false, true),
                    priority = animationPriority(false, true),
                    arcDegrees = tonumber(cfg.frontArcDegrees.shield) or 160.0,
                }
            end
        end
    end

    if rightRecord and MELEE_ANIMATION[weaponType] then
        local animationCfg = MELEE_ANIMATION[weaponType]
        local conditionRatio, condition, maxCondition = itemConditionData(right, rightRecord)
        if condition > 0.0 then
            return {
                kind = 'weapon',
                item = right,
                record = rightRecord,
                weaponType = weaponType,
                weight = math.max(0.0, tonumber(rightRecord.weight) or 0.0),
                conditionRatio = conditionRatio,
                condition = condition,
                maxCondition = maxCondition,
                animation = animationCfg.group,
                animationSpeed = animationCfg.speed,
                vfxBone = animationCfg.vfxBone or 'Weapon Bone',
                blendMask = animationMask(animationCfg.torso, false),
                priority = animationPriority(animationCfg.torso, false),
                arcDegrees = tonumber(cfg.frontArcDegrees.weapon) or 140.0,
            }
        end
    end

    -- Bare-hand Guard exists, but initially only protects against another
    -- humanoid Hand-to-Hand attack. It never stops weapon hits.
    if not rightRecord then
        return {
            kind = 'handtohand',
            item = nil,
            record = nil,
            weight = 0.0,
            conditionRatio = 1.0,
            condition = 1.0,
            maxCondition = 1.0,
            -- Keep the group that owns the current raise through equipment refreshes.
            animation = activeTool and activeTool.kind == 'handtohand' and activeTool.animation or unarmedGuardGroup(),
            animationSpeed = 1.0,
            vfxBone = 'Bip01 L Hand',
            blendMask = animationMask(false, false),
            priority = animationPriority(false, false),
            arcDegrees = tonumber(cfg.frontArcDegrees.handtohand) or 120.0,
        }
    end

    return nil
end

local RANGED_WEAPON = {
    [Weapon.TYPE.MarksmanBow] = true,
    [Weapon.TYPE.MarksmanCrossbow] = true,
    [Weapon.TYPE.MarksmanThrown] = true,
}

local function objectIsValid(object)
    if not object then
        return false
    end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

-- These powers belong to the physical Guard owner. The exact private source
-- and real blocking tool are authenticated; merely carrying a hidden shield
-- while guarding with a two-handed weapon cannot activate either power.
local function blockingItemRecordMatches(recordId, profile)
    if recordId == profile.recordId then return true end
    for _, alias in ipairs(profile.recordIds or {}) do
        if recordId == alias then return true end
    end
    return false
end

local function blockingItemSource(key, tool)
    local itemCfg = balance.blockingItems
    local profile = itemCfg and itemCfg.profiles and itemCfg.profiles[key]
    if type(profile) ~= 'table' then return nil end
    tool = tool or selectGuardTool()
    if not tool or tool.kind ~= 'shield' or not objectIsValid(tool.item) then return nil end
    local item = tool.item
    local ok, matches = pcall(function()
        if (tonumber(item.count) or 0) < 1
            or item.parentContainer ~= self.object
            or not Armor.objectIsInstance(item) then return false end
        if not blockingItemRecordMatches(item.recordId, profile)
            and not blockingItemRecordMatches(require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item), profile)
        then return false end
        local record = Armor.record(item)
        if not record or record.type ~= Armor.TYPE.Shield
            or record.enchant ~= profile.enchantmentId then return false end
        local enchantment = core.magic.enchantments.records[record.enchant]
        return enchantment ~= nil and enchantment.type == core.magic.ENCHANTMENT_TYPE.ConstantEffect
    end)
    if not ok or matches ~= true then return nil end
    return {object=item, profile=profile}
end

local function blockingItemSameSpace(actor)
    if not objectIsValid(actor) or actor == self.object then return false end
    local ok, same = pcall(function()
        return Actor.objectIsInstance(actor) and self.cell ~= nil and self.cell:isInSameSpace(actor)
    end)
    return ok and same == true
end

local function pruneItemTransfers()
    if next(pendingItemTransfers) ~= nil then
        local source = blockingItemSource('bloodFeast')
        local ok, alive = pcall(function()
            local health = Actor.stats.dynamic.health(self)
            return not Actor.isDead(self) and health ~= nil and (tonumber(health.current) or 0) > 0
        end)
        if not source or not ok or not alive then
            pendingItemTransfers, itemTransferOrder = {}, {}
            return
        end
        for id, receipt in pairs(pendingItemTransfers) do
            if receipt.source ~= source.object or not blockingItemSameSpace(receipt.victim) then
                pendingItemTransfers[id] = nil
            end
        end
    end
    while #itemTransferOrder > 0 do
        local id = itemTransferOrder[1]
        local receipt = pendingItemTransfers[id]
        if receipt and receipt.expires >= blockingItemClock then break end
        pendingItemTransfers[id] = nil
        table.remove(itemTransferOrder, 1)
    end
end

local function applyBlockingItemContact(attack, result, source, paidFatigue)
    if not source or not result or result.guardBreak or (tonumber(paidFatigue) or 0) <= 0
        or result.absorption <= 0 or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or not blockingItemSameSpace(attack.attacker) then return end
    local ok, alive = pcall(function() return not Actor.isDead(attack.attacker) end)
    if not ok or not alive then return end
    local amount = tonumber(source.profile.lifeSteal)
    if not amount or amount <= 0 or amount ~= amount or amount == math.huge
        or type(source.profile.hitSpellId) ~= 'string' then return end
    blockingItemSequence = blockingItemSequence + 1
    local hitId = string.format('guard-item:%s:%d', tostring(self.object.id), blockingItemSequence)
    local itemCfg = balance.blockingItems
    -- Register before sending: a victim-local result may return immediately in
    -- model tests, and must never be accepted without its exact contact claim.
    pendingItemTransfers[hitId] = {victim=attack.attacker, spellId=source.profile.hitSpellId,
        source=source.object, expires=blockingItemClock + itemCfg.receiptTtl}
    itemTransferOrder[#itemTransferOrder + 1] = hitId
    while #itemTransferOrder > itemCfg.recentReceiptLimit do
        pendingItemTransfers[table.remove(itemTransferOrder, 1)] = nil
    end
    attack.attacker:sendEvent('RequiemElementalStreamHit', {
        attacker=self.object, hitId=hitId, spellId=source.profile.hitSpellId, damage=amount,
        resourceDamage=0, absorptionMagicka=0, hitPos=attack.attacker.position,
    })
end

local function acceptHealthTransfer(data)
    if type(data) ~= 'table' or type(data.hitId) ~= 'string' or data.reflected then return false end
    local amount = tonumber(data.amount)
    if not amount or amount ~= amount or amount <= 0 or amount == math.huge then return false end
    local receipt = pendingItemTransfers[data.hitId]
    if not receipt or receipt.victim ~= data.victim or receipt.spellId ~= data.spellId
        or receipt.expires < blockingItemClock or not blockingItemSameSpace(data.victim) then return false end
    local ok, alive = pcall(function()
        local health = Actor.stats.dynamic.health(self)
        return not Actor.isDead(self) and health ~= nil and (tonumber(health.current) or 0) > 0
    end)
    local source = blockingItemSource('bloodFeast')
    if not ok or not alive or not source or source.object ~= receipt.source then return false end
    -- A legitimate victim may have died from this contact. The common victim
    -- resolver reports only committed Health loss, including normal MR/Weakness.
    pendingItemTransfers[data.hitId] = nil
    return true
end

local function restoreBlockingResource(stat, rate, dt)
    if not stat or not rate or rate <= 0 or rate ~= rate or rate == math.huge then return end
    local current = tonumber(stat.current) or 0
    if current <= 0 then return end
    -- Fixed item restoration, independent of maximum resources and regeneration
    -- modifiers. Preserve overmaximum and never revive.
    stat.current = current + math.min(rate * dt, math.max(0, dynamicMaximum(stat) - current))
end

local function blockingResourceProfile(recordId)
    local profiles = balance.blockingItems and balance.blockingItems.profiles or {}
    for key, profile in pairs(profiles) do
        if blockingItemRecordMatches(recordId, profile) and (profile.healingPerSecond or profile.fatiguePerSecond) then
            return key
        end
    end
    return nil
end

local function restoreBlockingItemResources(dt)
    if dt <= 0 or not isWardReady() then return end
    local health = Actor.stats.dynamic.health(self)
    if not health or (tonumber(health.current) or 0) <= 0 then return end
    if not activeTool or activeTool.kind ~= 'shield' or not objectIsValid(activeTool.item) then return end
    local recordId = activeTool.item.recordId
    local key = blockingResourceProfile(recordId)
    -- Only current generated tempering variants can have a registered origin;
    -- ordinary shields must not copy the Smithing ledgers on every Guard frame.
    if not key and type(recordId) == 'string' and string.lower(recordId):sub(1, 10) == 'generated:' then
        local ok, original = pcall(function()
            return require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(activeTool.item)
        end)
        if not ok then return end
        key = blockingResourceProfile(original)
    end
    local source = key and blockingItemSource(key, activeTool)
    if not source then return end
    restoreBlockingResource(health, tonumber(source.profile.healingPerSecond), dt)
    -- The caller already charged hold cost and retired depleted Guard;
    -- a shield cannot recover a broken Guard or native knockout here.
    restoreBlockingResource(getFatigueStat(), tonumber(source.profile.fatiguePerSecond), dt)
end

local function distanceSquared(a, b)
    if not a or not b then
        return math.huge
    end
    local ok, value = pcall(function()
        local delta = a.position - b.position
        return delta.x * delta.x + delta.y * delta.y + delta.z * delta.z
    end)
    if not ok then
        return math.huge
    end
    return value
end

local function objectInSelfFrontArc(object, arcDegrees)
    if not object then
        return false
    end
    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (object.position - self.position)
        local planarSq = relative.x * relative.x + relative.y * relative.y
        if planarSq <= 0.000001 then
            return true
        end
        if relative.y <= 0.0 then
            return false
        end
        local halfArc = math.rad(clamp(arcDegrees, 0.0, 360.0) * 0.5)
        local cosHalf = math.cos(halfArc)
        return relative.y * relative.y >= cosHalf * cosHalf * planarSq
    end)
    return ok and result == true
end

local function outgoingAttackProfile()
    local right = getEquipment(Actor.EQUIPMENT_SLOT.CarriedRight)
    if right and Weapon.objectIsInstance(right) then
        local ok, record = pcall(Weapon.record, right)
        if ok and record then
            if RANGED_WEAPON[record.type] then
                return I.Combat.ATTACK_SOURCE_TYPES.Ranged, math.max(0.1, tonumber(record.reach) or 1.0), false
            end
            return I.Combat.ATTACK_SOURCE_TYPES.Melee, math.max(0.1, tonumber(record.reach) or 1.0), false
        end
    end
    -- Bare-hand humanoids are the only attacks eligible for bare-hand Guard.
    return I.Combat.ATTACK_SOURCE_TYPES.Melee, 1.0, wardActorRules.isEligible(self)
end

local function addUniqueTarget(list, seen, target)
    if not objectIsValid(target) or target.id == self.id or seen[target.id] then
        return
    end
    seen[target.id] = true
    list[#list + 1] = target
end

local function outgoingThreatTargets()
    local targets = {}
    local seen = {}

    -- Do not depend on OMWMusicCombatTargetsChanged here. In heavily modded
    -- setups that event can legitimately report an empty player-side list even
    -- while an NPC has an active Combat package. Nearby broadcast is robust for
    -- player->NPC and NPC->NPC; the receiver validates combat ownership.
    for _, target in ipairs(nearby.actors) do
        if target.type == NPC then
            addUniqueTarget(targets, seen, target)
        end
    end
    return targets
end

local function sendOutgoingThreat(sourceType, reach, humanoidHandToHand, phase)
    local targets = outgoingThreatTargets()
    if #targets == 0 then
        return
    end

    local maxDistance = nil
    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        local combatDistance = tonumber(core.getGMST('fCombatDistance')) or 128.0
        maxDistance = math.max(
            0.0,
            reach * combatDistance * (tonumber(npcAiCfg.meleeThreatReachMultiplier) or 1.35)
        )
    end

    local outgoingArc = tonumber(npcAiCfg.outgoingThreatArcDegrees) or 120.0
    for _, target in ipairs(targets) do
        if objectInSelfFrontArc(target, outgoingArc) then
            target:sendEvent(common.threatEvent, {
                attacker = self,
                sourceType = sourceType,
                maxDistance = maxDistance,
                humanoidHandToHand = humanoidHandToHand == true,
                phase = phase,
            })
        end
    end
end

local function updateOutgoingThreats(dt)
    if npcAiCfg.enabled == false or core.isWorldPaused() then
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
        return
    end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon or not self.controls then
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
        return
    end

    outgoingThreatCooldown = math.max(0.0, outgoingThreatCooldown - dt)
    local attacking = self.controls.use ~= self.ATTACK_TYPE.NoAttack
    if not attacking and not outgoingRangedCharging then return end
    local sourceType, reach, humanoidHandToHand = outgoingAttackProfile()

    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        if attacking then
            outgoingRangedCharging = true
            -- Shields can read the obvious ranged draw/aim and establish a
            -- sustained Guard. Weapon defenders ignore this phase because
            -- their ranged defence is Perfect-only.
            if outgoingThreatCooldown <= 0.0 then
                sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'aim')
                outgoingThreatCooldown = tonumber(npcAiCfg.threatRefreshSeconds) or 0.15
            end
        elseif outgoingRangedCharging then
            -- Weapon defenders get their timing cue only on projectile release.
            sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'release')
            outgoingRangedCharging = false
            outgoingThreatCooldown = 0.0
        end
        return
    end

    outgoingRangedCharging = false
    if attacking and outgoingThreatCooldown <= 0.0 then
        sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'windup')
        outgoingThreatCooldown = tonumber(npcAiCfg.threatRefreshSeconds) or 0.15
    end
end

local function weightFactor(tool, exponent, minFactor, maxFactor)
    if not tool or tool.kind == 'handtohand' then
        return 1.0
    end

    local reference = tonumber(cfg.referenceWeight[tool.kind]) or 10.0
    if reference <= 0.0 or tool.weight <= 0.0 then
        return 1.0
    end

    return clamp((tool.weight / reference) ^ exponent, minFactor, maxFactor)
end

local function guardWeightFactor(tool)
    return weightFactor(
        tool,
        tonumber(cfg.absorptionWeightExponent) or 0.15,
        tonumber(cfg.absorptionWeightFactorMin) or 0.85,
        tonumber(cfg.absorptionWeightFactorMax) or 1.15
    )
end


local function baseAbsorption(tool, _blockSkill)
    local entry = cfg.absorption[tool.kind]
    if not entry then
        return 0.0
    end

    local value = tonumber(entry.base) or 0.0
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.guardAbsorptionMultiplier) == 'function' then
            local ok, mult = pcall(perks.guardAbsorptionMultiplier, tool.kind)
            if ok then value = value * math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return clamp(value, 0.0, tonumber(entry.cap) or 1.0)
end

local function plannedAbsorption(tool, blockSkill, fatigueRatio)
    -- Hands can stop only humanoid unarmed melee (checked before either hit
    -- branch). A payable block stops that hit completely even when tired;
    -- insufficient contact Fatigue still uses the shared GuardBreak path.
    if tool.kind == 'handtohand' then
        return baseAbsorption(tool, blockSkill)
    end
    local fatigueFactor = (tonumber(cfg.fatigueAbsorptionFloor) or 0.60)
        + (1.0 - (tonumber(cfg.fatigueAbsorptionFloor) or 0.60)) * fatigueRatio
    local entry = cfg.absorption[tool.kind]
    local cap = entry and tonumber(entry.cap) or 1.0
    -- Alchemical Fortify Block is an explicit Guard-effect hook, not raw Block
    -- skill. Magnitude is additive percentage points to ordinary Guard
    -- absorption. Perfect Parry remains timing/perk-owned.
    local magicBonus = 0.0
    if pure and type(pure.effectMagnitude) == 'function' then
        magicBonus = math.max(0.0, tonumber(pure.effectMagnitude(self, 'block')) or 0.0) / 100.0
    end
    return clamp(
        baseAbsorption(tool, blockSkill)
            * fatigueFactor
            * guardWeightFactor(tool)
            + magicBonus,
        0.0,
        cap
    )
end

local function perfectWindowSeconds(tool, _blockSkill, fatigueRatio)
    local baseWindow = tonumber(cfg.perfectWindowBaseSeconds) or 0.10
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.guardPerfectWindowMultiplier) == 'function' then
            local ok, mult = pcall(perks.guardPerfectWindowMultiplier, tool.kind)
            if ok then baseWindow = baseWindow * math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    local fatigueFactor = (tonumber(cfg.perfectWindowFatigueFloor) or 0.65)
        + (1.0 - (tonumber(cfg.perfectWindowFatigueFloor) or 0.65)) * fatigueRatio
    local toolFactor = tonumber(cfg.perfectWindowToolFactor[tool.kind]) or 1.0
    return clamp(
        baseWindow * fatigueFactor * toolFactor,
        0.0,
        tonumber(cfg.perfectWindowCapSeconds) or 0.25
    )
end

local function perkGuardFatigueMultiplier()
    if self.type ~= Player then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.guardFatigueMultiplier) ~= 'function' then
        return 1.0
    end
    local ok, mult = pcall(perks.guardFatigueMultiplier)
    if not ok then return 1.0 end
    return math.max(0.0, tonumber(mult) or 1.0)
end

local function racialGuardFatigueMultiplier()
    local reduction = math.max(0.0, math.min(100.0, tonumber((pure.get(self) or {}).staminaCostReductionPercent) or 0.0))
    return 1.0 - reduction / 100.0
end

local function intoxicationGuardFatigueMultiplier()
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0 end
    return math.max(1.0, tonumber(state.attackBlockStaminaCostMultiplier) or 1.0)
end

local function contactFatigueCost(tool, absorbedLoad, _blockSkill)
    local baseCost = tonumber(cfg.baseContactFatigueCost[tool.kind]) or 0.0
    return math.max(
        0.0,
        (baseCost
            + math.max(0.0, absorbedLoad)
                * (tonumber(cfg.contactFatiguePerAbsorbedRaw) or 0.30))
            * perkGuardFatigueMultiplier()
            * racialGuardFatigueMultiplier()
            * intoxicationGuardFatigueMultiplier()
    )
end

local function holdFatiguePerSecond(tool, _blockSkill)
    return math.max(
        0.0,
        (tonumber(cfg.holdFatiguePerSecond[tool.kind]) or 0.0)
            * perkGuardFatigueMultiplier()
            * racialGuardFatigueMultiplier()
            * intoxicationGuardFatigueMultiplier()
    )
end


local function perkValue(name, fallback)
    local perks = I.RequiemPerks
    if perks and type(perks[name]) == 'function' then
        local ok, value = pcall(perks[name])
        if ok and tonumber(value) ~= nil then return tonumber(value) end
    end
    return fallback
end
local function refundFatigue(amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    if amount <= 0.0 then return 0.0 end
    local fatigue = getFatigueStat()
    if not fatigue then return 0.0 end
    if nativeKnockout.isActive() then
        local before = nativeKnockout.virtualCurrent()
        if before == nil then return 0.0 end
        local after = math.min(dynamicMaximum(fatigue), before + amount)
        if not nativeKnockout.setVirtualCurrent(after) then return 0.0 end
        return math.max(0.0, after - before)
    end
    local before = tonumber(fatigue.current) or 0.0
    fatigue.current = math.min(dynamicMaximum(fatigue), before + amount)
    return math.max(0.0, (tonumber(fatigue.current) or before) - before)
end
local function cancelShieldMotion()
    local motion = shieldMotion
    shieldMotion = nil
    if motion and type(anim.cancel) == 'function' then
        pcall(anim.cancel, self, motion.group)
    end
end

local function nativeMovementPose(group)
    return group == '' or group:match('^idle') or group:match('^walk')
        or group:match('^run') or group:match('^turn') or group:match('^sneak')
        or group:match('^swim') or group:match('^jump') or group:match('^land')
end

local function updateShieldWeaponAside(tool)
    if self.type ~= Player then return end
    local wanted = tool and tool.kind == 'shield' and tool.armed and Actor.getStance(self) == Actor.STANCE.Weapon
    if wanted then
        local camera = require('openmw.camera')
        wanted = camera.getMode() == camera.MODE.FirstPerson
    end
    if shieldWeaponAside then
        if wanted and shieldWeaponAside.owns() then return end
        shieldWeaponAside.cancel()
        shieldWeaponAside = nil
    end
    if wanted then
        local right = anim.getActiveGroup(self, anim.BONE_GROUP.RightArm) or ''
        if nativeMovementPose(right) then
            shieldWeaponAside = require('scripts.Requiem.cast_animation').holdRightArm(true)
        end
    end
end

local function lowerGuard(reason, applyRecovery, skipLowerAnimation)
    if state == STATE_IDLE then
        return
    end

    local group = activeTool and activeTool.animation
    if activeTool and activeTool.kind == 'handtohand' then
        -- The legs can change stance while the hands are raised or still lifting.
        group = unarmedGuardGroup()
    end
    local lowerGroup = group and (group .. 'lower')
    local startPoint = 0
    if state == STATE_RAISING and activeTool and type(anim.getCompletion) == 'function' then
        local ok, completion = pcall(anim.getCompletion, self, activeTool.animation)
        if ok and tonumber(completion) then startPoint = 1 - clamp(completion, 0, 1) end
    end
    cancelShieldMotion()
    updateShieldWeaponAside(nil)
    if not skipLowerAnimation and raisedPriority and raisedBlendMask and anim.hasAnimation(self) and lowerGroup
        and anim.hasGroup(self, lowerGroup)
    then
        pcall(I.AnimationController.playBlendedAnimation, lowerGroup, {
            startKey = 'start',
            stopKey = 'stop',
            startPoint = startPoint,
            priority = raisedPriority,
            autoDisable = true,
            blendMask = raisedBlendMask,
        })
    end
    if activeTool and type(anim.cancel) == 'function' then
        pcall(anim.cancel, self, activeTool.animation)
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] %s -> IDLE | %s',
            state,
            tostring(reason or 'lower')
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] LOWER | Actor %s | State %s | Reason %s',
            tostring(self),
            state,
            tostring(reason or 'lower')
        )) end
    end

    state = STATE_IDLE
    activeTool = nil
    lastToolSignature = nil
    perfectWindowRemaining = 0.0
    holdDebugRemaining = 0.0
    raisedPriority = nil
    raisedBlendMask = nil

    if self.type == NPC then
        npcThreat = nil
        npcThreatMemoryRemaining = 0.0
        npcReactionRemaining = nil
        npcGuardHoldRemaining = 0.0
        if not applyRecovery then
            npcVoluntaryCooldownRemaining = math.max(
                npcVoluntaryCooldownRemaining,
                tonumber(npcAiCfg.voluntaryLowerCooldownSeconds) or 0.15
            )
        end
    end

    if applyRecovery then
        recoveryRemaining = math.max(
            recoveryRemaining,
            tonumber(cfg.guardBreakRecoverySeconds) or 0.75
        )
    end
end

local function restoreHeldGuard()
    cancelShieldMotion()
    if state ~= STATE_READY or not activeTool then return false end
    if not isWardReady or not isWardReady() then
        lowerGuard('shield motion interrupted', false)
        return false
    end
    if type(anim.getActiveGroup) == 'function' and not canRestoreArmPose() then return false end
    -- Re-enter the exact terminal pose without raising again or reopening
    -- Perfect. The bash/recoil ends in this same pose on every shipped rig.
    local ok = pcall(I.AnimationController.playBlendedAnimation, activeTool.animation, {
        startKey = 'start', stopKey = 'stop', startPoint = 1, speed = 0,
        priority = activeTool.priority, blendMask = activeTool.blendMask,
        autoDisable = false,
    })
    if not ok then lowerGuard('could not restore shield pose', false) end
    return ok
end

canRestoreArmPose = function()
    if not activeTool or type(anim.getActiveGroup) ~= 'function' then return false end
    local lanes = {anim.BONE_GROUP.LeftArm}
    if activeTool.kind ~= 'shield' then lanes[#lanes+1] = anim.BONE_GROUP.RightArm end
    for _,lane in ipairs(lanes) do
        local ok, group = pcall(anim.getActiveGroup, self, lane)
        if not ok then return false end
        group = string.lower(tostring(group or ''))
        -- Rebind after a rebuilt FP/TP skeleton or a native idle/movement.
        -- Other authored spells/reactions retain their own presentation lease.
        local heldTorch = lane == anim.BONE_GROUP.LeftArm and group == 'torch' and activeTool.kind ~= 'shield'
        if not heldTorch and not group:match('^requiemguard') and not nativeMovementPose(group) then
            local movement = I.RequiemMovement
            local canCoverGait = activeTool.kind == 'shield'
                or activeTool.kind == 'weapon' and not TWO_HANDED[activeTool.weaponType]
            if not (canCoverGait and movement and movement.isCarryGaitGroup
                and movement.isCarryGaitGroup(group)) then return false end
        end
    end
    return true
end

local function playShieldMotion(kind, group, speed)
    if kind=='bash' and require('scripts.Requiem.physical_attack_gate').dodging(I.RequiemMovement) then return false end
    if state ~= STATE_READY or not activeTool or activeTool.kind ~= 'shield'
        or (shieldMotion and (kind ~= 'bash' or shieldMotion.kind ~= 'hit'))
        or not isWardReady or not isWardReady()
    then return false end
    group = string.lower(group or (kind == 'hit' and 'requiemguardshieldhit' or 'requiemguardshieldbash'))
    speed = math.max(0.01, tonumber(speed) or 1)
    if not anim.hasGroup(self, group) then return false end
    local ok = pcall(I.AnimationController.playBlendedAnimation, group, {
        startKey = 'start', stopKey = 'stop', speed = speed, autoDisable = false,
        priority = activeTool.priority, blendMask = activeTool.blendMask,
    })
    if not ok then return false end
    if type(anim.isPlaying) == 'function' and not anim.isPlaying(self, group) then return false end
    -- A deliberate bash can take over a short defensive recoil, while another
    -- bash and incoming recoil cannot restart the existing offensive gesture.
    cancelShieldMotion()
    local timing = cfg.animation
    local duration = kind == 'bash' and timing.shieldBashSeconds or timing.shieldHitSeconds
    local startTime, stopTime
    if type(anim.getTextKeyTime) == 'function' then
        startTime = anim.getTextKeyTime(self, group .. ': start')
        stopTime = anim.getTextKeyTime(self, group .. ': stop')
    end
    shieldMotion = {kind=kind, group=group, speed=speed, progress=0,
        startTime=startTime, stopTime=stopTime,
        remaining=duration/speed + timing.motionGraceSeconds}
    -- Presentation only. No Hit, damage, payment, XP or Impact is emitted.
    return true
end

local function updateShieldMotion(dt)
    if not shieldMotion or core.isWorldPaused() then return end
    local motion = shieldMotion
    if motion.kind=='bash' and require('scripts.Requiem.physical_attack_gate').dodging(I.RequiemMovement) then
        restoreHeldGuard()
        return
    end
    motion.remaining = motion.remaining - dt
    if motion.remaining <= 0 then restoreHeldGuard(); return end
    if type(anim.isPlaying) ~= 'function' then return end
    if motion.startTime and motion.stopTime and motion.stopTime > motion.startTime
        and type(anim.getCurrentTime) == 'function'
    then
        local time = anim.getCurrentTime(self, motion.group)
        if time and time >= motion.startTime then
            motion.progress = clamp((time-motion.startTime)/(motion.stopTime-motion.startTime),0,1)
        end
    end
    if motion.progress >= 1 then restoreHeldGuard(); return end
    if not anim.isPlaying(self, motion.group) and canRestoreArmPose() then
        -- Changing viewpoint rebuilds the animation object. Continue the
        -- existing movement, keeping its progress and original safety deadline.
        local ok = pcall(I.AnimationController.playBlendedAnimation, motion.group, {
            startKey='start', stopKey='stop', startPoint=motion.progress,
            speed=motion.speed, autoDisable=false,
            priority=activeTool.priority, blendMask=activeTool.blendMask,
        })
        if not ok then restoreHeldGuard() end
    end
end

local function updateHeldPose()
    if state ~= STATE_READY or not activeTool or shieldMotion or core.isWorldPaused()
        or not canRestoreArmPose() then return end
    -- A finished non-auto-disabling clip still owns its frozen arm pose.
    -- Check the actual lanes instead of replaying that terminal clip every tick.
    local lanes = {anim.BONE_GROUP.LeftArm}
    if activeTool.kind ~= 'shield' then lanes[#lanes+1] = anim.BONE_GROUP.RightArm end
    for _,lane in ipairs(lanes) do
        local owner = string.lower(tostring(anim.getActiveGroup(self,lane) or ''))
        local heldTorch = lane == anim.BONE_GROUP.LeftArm and owner == 'torch' and activeTool.kind ~= 'shield'
        local gaitShield = activeTool.kind=='shield' and owner:match('^requiemguardshieldpose')
        if not heldTorch and not gaitShield and owner ~= activeTool.animation then
            restoreHeldGuard()
            return
        end
    end
end

local function guardRaiseAnimationSpeed(tool)
    local speed = tonumber(tool and tool.animationSpeed) or 1.0
    if self.type ~= NPC then
        return speed
    end

    -- v0.63e: NPC Block skill no longer grants hidden reaction/animation speed.
    -- Future NPC combat profiles/perk effects may provide an explicit multiplier.
    local multiplier = tonumber(npcAiCfg.raiseAnimationSpeedMultiplierAtBlock0) or 1.0
    return speed * math.max(0.01, multiplier)
end

-- Humanoid creatures can use the existing public Guard mechanics without
-- enrolling them in the NPC threat/reaction AI. Their caller owns the decision
-- to raise/lower; physical incapacitation still invalidates the stance.
local function creatureGuardAvailable()
    if core.isWorldPaused() or Actor.isDead(self) or not Actor.canMove(self)
        or Actor.getStance(self) ~= Actor.STANCE.Weapon or nativeKnockout.isActive()
    then return false end
    local fatigue = getFatigueStat()
    return fatigue ~= nil and (tonumber(fatigue.current) or 0) > 0
end

local function raiseGuard()
    if state ~= STATE_IDLE or recoveryRemaining > 0.0 then
        return false
    end
    if wardActorRules.isHumanoidCreature(self) and not creatureGuardAvailable() then return false end

    local tool = selectGuardTool()
    if not tool then
        return false
    end
    local movement = I.RequiemMovement
    if I.RequiemShieldEquipment and I.RequiemShieldEquipment.isTransferring() then return false end
    if tool.kind == 'shield' and movement and movement.isShieldTransferActive
        and movement.isShieldTransferActive() then return false end

    local group = string.lower(tool.animation)
    if not anim.hasGroup(self, group) then
        if DEBUG and not missingAnimationLogged[group] then
            missingAnimationLogged[group] = true
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Guard] Missing own animation group "%s". Install Requiem animations and enable Use Additional Animation Sources.',
                tool.animation
            )) end
        end
        return false
    end

    local raiseAnimationSpeed = guardRaiseAnimationSpeed(tool)
    local ok, err = pcall(I.AnimationController.playBlendedAnimation, tool.animation, {
        startKey = 'start',
        stopKey = 'stop',
        priority = tool.priority,
        autoDisable = false,
        blendMask = tool.blendMask,
        speed = raiseAnimationSpeed,
    })
    if not ok then
        if DEBUG and self.type == Player then
            if requiemDebugEnabled() then print('[Requiem:Guard] Could not start guard animation: ' .. tostring(err)) end
        end
        return false
    end
    if type(anim.isPlaying) == 'function' and not anim.isPlaying(self, group) then return false end

    state = STATE_RAISING
    activeTool = tool
    updateShieldWeaponAside(tool)
    lastToolSignature = toolSignature(tool)
    raisedPriority = tool.priority
    raisedBlendMask = tool.blendMask
    perfectWindowRemaining = 0.0
    holdDebugRemaining = 0.0

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] IDLE -> RAISING | %s | animation %s',
            tool.kind,
            tool.animation
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] RAISE | Actor %s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | animation %s speed x%.2f',
            tostring(self),
            tool.kind,
            getBlockSkill(),
            getFatigueRatio() * 100.0,
            tool.animation,
            raiseAnimationSpeed
        )) end
    end
    return true
end

local guardInputWasPressed = false

local function rawGuardActionPressed()
    if gameplayInput and not gameplayInput.allowed() then return false, 'UI_BLOCKED' end
    -- v0.90a: Boolean Actions are refreshed immediately before PLAYER onFrame.
    -- Prefer the player input bridge (same proven path as Sprint/Dodge) so this
    -- actor-local onUpdate never depends on action-refresh ordering.
    local bridge = I.RequiemSprintInput
    if bridge and type(bridge.isGuardPressed) == 'function' then
        local ok, value = pcall(bridge.isGuardPressed)
        if ok then return value == true, 'PLAYER_BRIDGE' end
    end

    -- Compatibility fallback for unusual script orders / older bridge builds.
    if gameplayInput then
        local ok, value = pcall(gameplayInput.booleanAction, common.guardActionKey)
        if ok then return value == true, 'DIRECT_FALLBACK' end
    end
    return false, 'NONE'
end

local function guardActionRequested()
    if self.type ~= Player then
        return false
    end

    local pressed, source = rawGuardActionPressed()
    if pressed ~= guardInputWasPressed then
        guardInputWasPressed = pressed
        if DEBUG then
            local encumbrance, capacity = 0.0, 0.0
            pcall(function() encumbrance = number(Actor.getEncumbrance(self), 0.0) end)
            pcall(function() capacity = number(Actor.getCapacity(self), 0.0) end)
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:GuardInput] %s | source=%s | stance=%s | canMove=%s | paused=%s | encumbrance=%.1f capacity=%.1f overloaded=%s',
                pressed and 'PRESSED' or 'RELEASED',
                tostring(source),
                tostring(Actor.getStance(self)),
                tostring(Actor.canMove(self)),
                tostring(core.isWorldPaused()),
                encumbrance, capacity, tostring(capacity > 0.0 and encumbrance > capacity)
            )) end
        end
    end

    if not pressed then return false end
    if not chargenProgress.isGameplayReady() or core.isWorldPaused() then
        return false
    end
    if not Actor.canMove(self) then
        return false
    end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then
        return false
    end
    return true
end

local function inGuardArc(point, tool)
    local delta = point - self.position
    local x, y = delta.x, delta.y
    local forward
    if tool.kind == 'shield' and self.type == Player then
        local camera = require('openmw.camera')
        local mode = camera.getMode()
        if mode == camera.MODE.FirstPerson or mode == camera.MODE.ThirdPerson then
            -- The reticle defines the horizontal sector even when looking up
            -- or down. Orbiting a preview camera does not turn the shield.
            local yaw = camera.getYaw() + camera.getExtraYaw()
            forward = math.sin(yaw)*x + math.cos(yaw)*y
        end
    end
    if forward == nil then
        local relative = self.rotation:inverse() * delta
        x, y = relative.x, relative.y
        forward = y
    end
    local distanceSq = x*x + y*y
    if distanceSq <= 0.000001 then return true end
    local cosine = math.cos(math.rad(clamp(tool.arcDegrees, 0, 180)*.5))
    return forward > 0 and forward >= cosine*math.sqrt(distanceSq)
end

local function attackerInFront(attacker, tool)
    if not attacker then return false end
    local ok, result = pcall(function() return inGuardArc(attacker.position, tool) end)
    return ok and result == true
end

local function threatSourceName(sourceType)
    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        return 'RANGED'
    end
    return 'MELEE'
end

local function npcHardCanGuard(tool)
    if not tool or self.type ~= NPC or npcAiCfg.enabled == false or core.isWorldPaused() then
        return false
    end
    local okDead, dead = pcall(Actor.isDead, self)
    if okDead and dead then
        return false
    end
    if AI and AI.isFleeing then
        local okFlee, fleeing = pcall(AI.isFleeing)
        if okFlee and fleeing then
            return false
        end
    end
    if not Actor.canMove(self) or Actor.getStance(self) ~= Actor.STANCE.Weapon then
        return false
    end
    return true
end

local function npcCanStartGuard(tool)
    if not npcHardCanGuard(tool) then
        return false
    end
    return getFatigueRatio() >= (tonumber(npcAiCfg.minimumFatigueRatioToRaise) or 0.08)
end

local function npcReactionSeconds()
    -- v0.63e: Block skill is not an implicit AI reaction bonus.
    local reaction = tonumber(npcAiCfg.reactionSecondsAtBlock0) or 0.42
    reaction = reaction
        + (1.0 - getFatigueRatio())
            * (tonumber(npcAiCfg.reactionFatiguePenaltyAtZero) or 0.10)
    return math.max(0.0, reaction)
end

local function npcIsFightingAttacker(attacker)
    if not AI or not objectIsValid(attacker) then
        return false
    end

    -- Prefer the complete Combat target list because another AI mod may
    -- briefly rotate/restart the active package. Any current Combat package
    -- targeting this attacker is enough to establish that the threat belongs
    -- to this NPC; nearby civilians therefore ignore the broadcast.
    if AI.getTargets then
        local ok, targets = pcall(AI.getTargets, 'Combat')
        if ok and type(targets) == 'table' then
            for _, target in pairs(targets) do
                if objectIsValid(target) and target.id == attacker.id then
                    return true
                end
            end
        end
    end

    if AI.getActiveTarget then
        local ok, target = pcall(AI.getActiveTarget, 'Combat')
        if ok and objectIsValid(target) and target.id == attacker.id then
            return true
        end
    end

    if AI.getActivePackage then
        local ok, package = pcall(AI.getActivePackage)
        if ok and package and string.lower(tostring(package.type or '')) == 'combat'
            and objectIsValid(package.target) and package.target.id == attacker.id
        then
            return true
        end
    end
    return false
end

local function threatInRange(attacker, maxDistance)
    return not maxDistance or maxDistance <= 0 or distanceSquared(self, attacker) <= maxDistance * maxDistance
end

local function npcThreatEligible(threat, tool)
    if not threat or not tool or not objectIsValid(threat.attacker) then
        return false
    end
    if threat.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        and threat.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return false
    end
    if tool.kind == 'handtohand' then
        if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            or threat.humanoidHandToHand ~= true
        then
            return false
        end
    end
    if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and tool.kind == 'weapon'
        and threat.phase ~= 'release'
    then
        return false
    end
    return attackerInFront(threat.attacker, tool)
end

local function onGuardThreat(data)
    if self.type ~= NPC or npcAiCfg.enabled == false or type(data) ~= 'table' then
        return
    end
    local attacker = data.attacker
    local maxDistance = tonumber(data.maxDistance)
    if not objectIsValid(attacker) or not threatInRange(attacker, maxDistance) then
        return
    end
    if not npcIsFightingAttacker(attacker) then
        return
    end

    local tool = selectGuardTool()
    local threat = {
        attacker = attacker,
        sourceType = data.sourceType,
        maxDistance = maxDistance,
        humanoidHandToHand = data.humanoidHandToHand == true,
        phase = tostring(data.phase or ''),
    }
    if not npcThreatEligible(threat, tool) then
        return
    end
    if not npcHardCanGuard(tool) then
        return
    end

    local newThreat = not npcThreat
        or not objectIsValid(npcThreat.attacker)
        or npcThreat.attacker.id ~= attacker.id
        or npcThreat.sourceType ~= threat.sourceType

    npcThreat = threat
    npcThreatMemoryRemaining = tonumber(npcAiCfg.threatMemorySeconds) or 0.70

    if state == STATE_READY then
        if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool and activeTool.kind == 'weapon'
        then
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                perfectWindowRemaining
                    + (tonumber(npcAiCfg.rangedWeaponPerfectGraceSeconds) or 0.05)
            )
        else
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
            )
        end
    elseif state == STATE_IDLE and (newThreat or npcReactionRemaining == nil) then
        npcReactionRemaining = npcReactionSeconds()
    end

    if NPC_AI_DEBUG and newThreat then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] THREAT | Actor %s | From %s | Source %s%s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | Reaction %.3fs',
            tostring(self),
            tostring(attacker),
            threatSourceName(threat.sourceType),
            threat.phase ~= '' and ('/' .. string.upper(threat.phase)) or '',
            tool and tool.kind or 'none',
            getBlockSkill(),
            getFatigueRatio() * 100.0,
            tonumber(npcReactionRemaining) or 0.0
        )) end
    end
end

local function updateNpcGuardAi(dt)
    if self.type ~= NPC or npcAiCfg.enabled == false then
        return
    end

    npcVoluntaryCooldownRemaining = math.max(0.0, npcVoluntaryCooldownRemaining - dt)
    if npcThreatMemoryRemaining > 0.0 then
        npcThreatMemoryRemaining = math.max(0.0, npcThreatMemoryRemaining - dt)
    end

    if state ~= STATE_IDLE then
        if not npcHardCanGuard(activeTool) then
            lowerGuard('AI can no longer guard', false)
            return
        end
        if state == STATE_READY then
            npcGuardHoldRemaining = math.max(0.0, npcGuardHoldRemaining - dt)
            if npcGuardHoldRemaining <= 0.0 then
                lowerGuard('AI threat timeout', false)
            end
        end
        return
    end

    if not npcThreat or npcThreatMemoryRemaining <= 0.0 then
        npcThreat = nil
        npcReactionRemaining = nil
        return
    end

    local tool = selectGuardTool()
    if not threatInRange(npcThreat.attacker, npcThreat.maxDistance) or not npcThreatEligible(npcThreat, tool) then
        npcThreat = nil
        npcThreatMemoryRemaining = 0.0
        npcReactionRemaining = nil
        return
    end
    if not npcCanStartGuard(tool) then
        return
    end

    if npcReactionRemaining == nil then
        npcReactionRemaining = npcReactionSeconds()
    else
        npcReactionRemaining = math.max(0.0, npcReactionRemaining - dt)
    end
    if npcReactionRemaining > 0.0 or npcVoluntaryCooldownRemaining > 0.0 then
        return
    end

    -- Do not cancel an NPC's own committed attack just to begin Guard. The
    -- reaction stays pending while the threat remains fresh and can start as
    -- soon as vanilla AI releases its attack control.
    if self.controls and self.controls.use ~= self.ATTACK_TYPE.NoAttack then
        return
    end

    if raiseGuard() then
        if npcThreat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool and activeTool.kind == 'weapon'
        then
            -- READY/text-key establishes the precise Perfect-window hold.
            npcGuardHoldRemaining = 0.0
        else
            npcGuardHoldRemaining = tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
        end
        npcReactionRemaining = nil
    else
        -- Missing animation/equipment should not cause a raise attempt every
        -- frame. A later fresh threat can try again.
        npcVoluntaryCooldownRemaining = math.max(
            npcVoluntaryCooldownRemaining,
            tonumber(npcAiCfg.voluntaryLowerCooldownSeconds) or 0.15
        )
    end
end

local function isHumanoidH2HAttack(attack)
    if not attack
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or attack.weapon ~= nil
        or not attack.attacker
    then
        return false
    end
    return wardActorRules.isEligible(attack.attacker)
end

local function damageComponents(attack)
    if not attack or type(attack.damage) ~= 'table' then
        return 0.0, 0.0
    end
    return math.max(0.0, tonumber(attack.damage.health) or 0.0),
        math.max(0.0, tonumber(attack.damage.fatigue) or 0.0)
end

local function spendFatigue(amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    local fatigue = getFatigueStat()
    if not fatigue then
        return 0.0, 0.0
    end
    if nativeKnockout.isActive() and (tonumber(fatigue.current) or 0.0) < 0.0 then
        return 0.0, 0.0
    end
    local before = math.max(0.0, tonumber(fatigue.current) or 0.0)
    local paid = math.min(before, amount)
    if nativeKnockout.isActive() then
        local current = nativeKnockout.virtualCurrent()
        if current == nil or not nativeKnockout.setVirtualCurrent(current - paid) then return 0.0, before end
    else fatigue.current = before - paid end
    return paid, before
end

local function sendAttackerFatigue(attacker, amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    if amount <= 0.0 or not attacker then
        return
    end
    attacker:sendEvent(common.attackerFatigueEvent, { amount = amount })
end

local function applyDurabilityLoss(_tool, _amount)
    -- v0.64: no-op by design. Requiem has no classic equipment wear/repair loop.
end

local function awardBlockXp(absorbedHealth, absorbedFatigue, perfect)
    if self.type ~= Player
        or not I.SkillProgression
        or not I.SkillProgression.skillUsed
        or not I.SkillProgression.SKILL_USE_TYPES
        or not I.SkillProgression.SKILL_USE_TYPES.Block_Success
    then
        return 0.0
    end

    local health = Actor.stats.dynamic.health(self)
    local fatigue = getFatigueStat()
    local maxHealth = dynamicMaximum(health)
    local maxFatigue = dynamicMaximum(fatigue)

    local threat = 0.0
    if maxHealth > 0.0 then
        threat = threat + math.max(0.0, absorbedHealth) / maxHealth
    end
    if maxFatigue > 0.0 then
        threat = threat
            + (tonumber(cfg.blockXpFatigueThreatWeight) or 0.50)
                * math.max(0.0, absorbedFatigue) / maxFatigue
    end

    local scale = clamp(
        (tonumber(cfg.blockXpBaseScale) or 0.25)
            + threat * (tonumber(cfg.blockXpThreatMultiplier) or 4.0),
        tonumber(cfg.blockXpScaleMin) or 0.25,
        tonumber(cfg.blockXpScaleMax) or 2.0
    )
    if perfect then
        scale = scale * (tonumber(cfg.perfectBlockXpMultiplier) or 1.25)
    end

    local ok = pcall(I.SkillProgression.skillUsed, 'block', {
        useType = I.SkillProgression.SKILL_USE_TYPES.Block_Success,
        scale = scale,
        requiemGuard = true,
        requiemGuardPerfect = perfect == true,
        requiemGuardThreat = threat,
    })
    if not ok then
        return 0.0
    end
    return scale
end

local function feedbackOutcomeKey(outcome)
    outcome = string.upper(tostring(outcome or 'BLOCK'))
    if outcome == 'PERFECT' then
        return 'perfect'
    elseif outcome == 'GUARD_BREAK' then
        return 'guardBreak'
    end
    return 'block'
end

local function playGuardVisualFeedback(tool, outcome, contact)
    local visual = cfg.visualFeedback or {}
    if visual.enabled == false or not tool or contact == false then
        return false, false
    end

    local outcomeKey = feedbackOutcomeKey(outcome)
    local shieldReactionPlayed = false
    if tool.kind == 'shield' then
        local speeds = visual.shieldHitAnimationSpeed
        local speed = type(speeds) == 'table' and tonumber(speeds[outcomeKey]) or tonumber(speeds)
        shieldReactionPlayed = playShieldMotion('hit', visual.shieldHitAnimation, speed)
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardVFX] %s | Tool %s | ShieldReaction %s',
            string.upper(tostring(outcome or 'BLOCK')),
            tool.kind,
            shieldReactionPlayed and 'YES' or 'NO'
        )) end
    end
    return false, shieldReactionPlayed
end

local function playGuardSoundFeedback(tool, outcome)
    local audio = cfg.audioFeedback or {}
    if audio.enabled == false or not tool or not core.sound or not core.sound.playSoundFile3d then
        return false
    end

    local outcomeKey = feedbackOutcomeKey(outcome)
    local outcomeMap = audio[outcomeKey]
    if outcomeMap == false then
        if DEBUG and self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:GuardSFX] %s | Tool %s | SILENT',
                string.upper(tostring(outcome or 'BLOCK')),
                tool.kind
            )) end
        end
        return false
    end
    outcomeMap = outcomeMap or audio.block or {}
    local profile = 'light'
    if tool.kind == 'handtohand' then
        profile = 'handtohand'
    elseif (tonumber(tool.weight) or 0.0) >= (tonumber(audio.heavyToolWeight) or 15.0) then
        profile = 'heavy'
    end

    local data = outcomeMap[profile] or outcomeMap.light
    if type(data) ~= 'table' or not data.file then
        return false
    end

    local ok = pcall(core.sound.playSoundFile3d, data.file, self, {
        volume = math.max(0.0, tonumber(data.volume) or 1.0),
        pitch = math.max(0.01, tonumber(data.pitch) or 1.0),
        loop = false,
    })

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardSFX] %s | Tool %s | Profile %s | Sound %s | %s',
            string.upper(tostring(outcome or 'BLOCK')),
            tool.kind,
            profile,
            tostring(data.file),
            ok and 'YES' or 'NO'
        )) end
    end
    return ok == true
end

local function playGuardFeedback(tool, outcome, contact)
    playGuardVisualFeedback(tool, outcome, contact)
    playGuardSoundFeedback(tool, outcome)
end

local function logGuardResult(label, attack, tool, data)
    if not DEBUG then
        return
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Guard] %s | Source %s | Defender %s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | Incoming H %.2f F %.2f | Absorb %.1f%% => H %.2f F %.2f | Defender FP cost %.2f | Attacker FP %.2f | Durability %.2f | XP x%.2f%s',
        label,
        attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged and 'RANGED' or 'MELEE',
        tostring(self),
        tool.kind,
        data.blockSkill,
        data.fatigueRatio * 100.0,
        data.incomingHealth,
        data.incomingFatigue,
        data.absorption * 100.0,
        data.remainingHealth,
        data.remainingFatigue,
        data.defenderFatigueCost,
        data.attackerFatigueCost,
        data.durabilityLoss,
        data.xpScale,
        data.guardBreak and ' | GUARD BREAK' or ''
    )) end
end

local function logRangedGuardResult(label, tool, data)
    if not DEBUG or self.type ~= Player or not data then
        return
    end
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:GuardRanged] %s | Tool %s | Incoming H %.2f F %.2f | Absorb %.1f%% | Defender FP %.2f | Attacker recoil %.2f',
        label,
        tool and tool.kind or 'none',
        tonumber(data.incomingHealth) or 0.0,
        tonumber(data.incomingFatigue) or 0.0,
        (tonumber(data.absorption) or 0.0) * 100.0,
        tonumber(data.defenderFatigueCost) or 0.0,
        tonumber(data.attackerFatigueCost) or 0.0
    )) end
end

local function applyToAttack(attack)
    if attack and attack.requiemGuardProcessed then
        return attack.requiemGuardResult
    end
    if attack then
        attack.requiemGuardProcessed = true
    end

    if state ~= STATE_READY or not activeTool or not attack or not attack.successful then
        return nil
    end
    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return nil
    end

    local freshTool = selectGuardTool()
    if not freshTool or toolSignature(freshTool) ~= lastToolSignature then
        lowerGuard('equipment changed', false)
        return nil
    end
    activeTool = freshTool

    if not attackerInFront(attack.attacker, activeTool) then
        return nil
    end

    local incomingHealth, incomingFatigue = damageComponents(attack)
    local incomingLoad = incomingHealth + incomingFatigue
    if incomingLoad <= 0.0 then
        return nil
    end
    local blockingItem = isWardReady() and blockingItemSource('bloodFeast', activeTool) or nil

    local humanoidH2H = isHumanoidH2HAttack(attack)
    if activeTool.kind == 'handtohand' and not humanoidH2H then
        return nil
    end

    local perfectCandidate = perfectWindowRemaining > 0.0

    -- A weapon can only stop projectiles with a Perfect Parry. Shields may
    -- normally block ranged attacks. Bare hands never block ranged attacks.
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        if activeTool.kind == 'handtohand' then
            return nil
        end
        if activeTool.kind == 'weapon' and not perfectCandidate then
            return nil
        end
    end

    local blockSkill = getBlockSkill()
    local fatigueRatio = getFatigueRatio()
    local fatigue = getFatigueStat()
    local currentFatigue = fatigue and math.max(0.0, tonumber(fatigue.current) or 0.0) or 0.0

    -- Perfect Parry: pure timing, but still requires enough Fatigue to absorb
    -- the complete incoming RAW load. If resources are insufficient, it falls
    -- through into an ordinary Guard calculation.
    if perfectCandidate then
        local perfectAbsorption = clamp(perkValue('guardPerfectAbsorption', tonumber(cfg.perfectBaseAbsorption) or 0.75), 0.0, 1.0)
        if activeTool.kind == 'handtohand' then
            -- Successful timing must not weaken a full ordinary fist block.
            perfectAbsorption = math.max(perfectAbsorption, plannedAbsorption(activeTool, blockSkill, fatigueRatio))
        end
        local absorbedLoad = incomingLoad * perfectAbsorption
        local fullCost = contactFatigueCost(activeTool, absorbedLoad, blockSkill)
            * math.max(0.0, perkValue('guardPerfectFatigueCostMultiplier', tonumber(cfg.perfectBaseFatigueCostMultiplier) or 0.75))
        if currentFatigue + 0.0001 >= fullCost then
            perfectWindowRemaining = 0.0
            local paid = select(1, spendFatigue(fullCost))
            local remainingHealth = incomingHealth * (1.0 - perfectAbsorption)
            local remainingFatigue = incomingFatigue * (1.0 - perfectAbsorption)

            if attack.damage then
                if type(attack.damage.health) == 'number' then attack.damage.health = remainingHealth end
                if type(attack.damage.fatigue) == 'number' then attack.damage.fatigue = remainingFatigue end
            end

            local durabilityLoss = 0.0
            applyDurabilityLoss(activeTool, durabilityLoss)

            local attackerFatigue = 0.0
            if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
                attackerFatigue = incomingLoad * math.max(0.0, perkValue('guardPerfectAttackerFatiguePerIncomingRaw', tonumber(cfg.perfectBaseAttackerFatiguePerIncomingRaw) or 0.15))
                sendAttackerFatigue(attack.attacker, attackerFatigue)
            end

            local xpScale = awardBlockXp(incomingHealth, incomingFatigue, true)
            local result = {
                outcome = 'PERFECT',
                absorption = perfectAbsorption,
                incomingHealth = incomingHealth,
                incomingFatigue = incomingFatigue,
                remainingHealth = remainingHealth,
                remainingFatigue = remainingFatigue,
                defenderFatigueCost = paid,
                attackerFatigueCost = attackerFatigue,
                durabilityLoss = durabilityLoss,
                blockSkill = blockSkill,
                fatigueRatio = fatigueRatio,
                xpScale = xpScale,
                guardBreak = false,
            }
            attack.requiemGuardResult = result
            applyBlockingItemContact(attack, result, blockingItem, paid)
            playGuardFeedback(activeTool, 'PERFECT')
            logGuardResult('PERFECT', attack, activeTool, result)
            if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
                logRangedGuardResult('PERFECT', activeTool, result)
            end

            if fatigue and (tonumber(fatigue.current) or 0.0) <= 0.0 then
                lowerGuard('fatigue depleted', true)
            end
            return result
        end
    end

    -- Weapon Guard does not passively stop arrows/bolts/thrown weapons.
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and activeTool.kind ~= 'shield'
    then
        return nil
    end

    local absorption = plannedAbsorption(activeTool, blockSkill, fatigueRatio)
    if absorption <= 0.0 then
        return nil
    end

    local plannedAbsorbedHealth = incomingHealth * absorption
    local plannedAbsorbedFatigue = incomingFatigue * absorption
    local plannedAbsorbedLoad = plannedAbsorbedHealth + plannedAbsorbedFatigue
    local requiredFatigue = contactFatigueCost(activeTool, plannedAbsorbedLoad, blockSkill)

    local guardBreak = false
    local actualAbsorption = absorption
    local paid = 0.0

    if requiredFatigue > currentFatigue + 0.0001 then
        guardBreak = true
        local paymentRatio = 0.0
        if requiredFatigue > 0.0 then
            paymentRatio = clamp(currentFatigue / requiredFatigue, 0.0, 1.0)
        end
        local overloadFactor = (tonumber(cfg.overloadAbsorptionFloor) or 0.35)
            + (1.0 - (tonumber(cfg.overloadAbsorptionFloor) or 0.35)) * paymentRatio
        actualAbsorption = absorption * overloadFactor
        paid = select(1, spendFatigue(currentFatigue))
    else
        paid = select(1, spendFatigue(requiredFatigue))
    end

    local absorbedHealth = incomingHealth * actualAbsorption
    local absorbedFatigue = incomingFatigue * actualAbsorption
    local absorbedLoad = absorbedHealth + absorbedFatigue
    local remainingHealth = incomingHealth - absorbedHealth
    local remainingFatigue = incomingFatigue - absorbedFatigue

    if attack.damage then
        if type(attack.damage.health) == 'number' then
            attack.damage.health = remainingHealth
        end
        if type(attack.damage.fatigue) == 'number' then
            attack.damage.fatigue = remainingFatigue
        end
    end

    local refundFraction = math.max(0.0, perkValue('guardContactFatigueRefundFraction', 0.0))
    local refundedFatigue = (not guardBreak) and refundFatigue(paid * refundFraction) or 0.0

    local durabilityLoss = 0.0
    applyDurabilityLoss(activeTool, durabilityLoss)

    local attackerFatigue = 0.0
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        attackerFatigue = absorbedLoad
            * (tonumber(cfg.normalAttackerFatiguePerAbsorbedRaw) or 0.10)
        sendAttackerFatigue(attack.attacker, attackerFatigue)
    end

    local xpScale = awardBlockXp(absorbedHealth, absorbedFatigue, false)
    local result = {
        outcome = 'BLOCK',
        absorption = actualAbsorption,
        incomingHealth = incomingHealth,
        incomingFatigue = incomingFatigue,
        remainingHealth = remainingHealth,
        remainingFatigue = remainingFatigue,
        defenderFatigueCost = math.max(0.0, paid - refundedFatigue),
        fatigueRefund = refundedFatigue,
        attackerFatigueCost = attackerFatigue,
        durabilityLoss = durabilityLoss,
        blockSkill = blockSkill,
        fatigueRatio = fatigueRatio,
        xpScale = xpScale,
        guardBreak = guardBreak,
    }
    attack.requiemGuardResult = result
    applyBlockingItemContact(attack, result, blockingItem, paid)
    playGuardFeedback(activeTool, guardBreak and 'GUARD_BREAK' or 'BLOCK')
    logGuardResult('BLOCK', attack, activeTool, result)
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        logRangedGuardResult(guardBreak and 'GUARD_BREAK' or 'BLOCK', activeTool, result)
    end

    if guardBreak and DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardBreak] Defender %s | Tool %s | Required FP %.2f | Available FP %.2f | Actual absorption %.1f%% | Recovery %.2fs',
            tostring(self),
            activeTool.kind,
            requiredFatigue,
            currentFatigue,
            actualAbsorption * 100.0,
            tonumber(cfg.guardBreakRecoverySeconds) or 0.75
        )) end
    end

    if guardBreak or (fatigue and (tonumber(fatigue.current) or 0.0) <= 0.0) then
        lowerGuard(guardBreak and 'guard break' or 'fatigue depleted', true)
    end

    return result
end

local function onTextKey(groupName, key)
    if shieldMotion and string.lower(tostring(groupName or '')) == shieldMotion.group
        and string.lower(tostring(key or '')) == 'stop'
    then
        restoreHeldGuard()
        return
    end
    if state ~= STATE_RAISING or not activeTool then
        return
    end

    if string.lower(tostring(groupName or '')) ~= string.lower(activeTool.animation) then
        return
    end

    if string.lower(tostring(key or '')) ~= 'stop' then
        return
    end

    state = STATE_READY
    perfectWindowRemaining = perfectWindowSeconds(
        activeTool,
        getBlockSkill(),
        getFatigueRatio()
    )

    if self.type == NPC then
        if npcThreat
            and npcThreat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool.kind == 'weapon'
        then
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                perfectWindowRemaining
                    + (tonumber(npcAiCfg.rangedWeaponPerfectGraceSeconds) or 0.05)
            )
        else
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
            )
        end
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] RAISING -> READY | %s | Perfect window %.3fs',
            activeTool.kind,
            perfectWindowRemaining
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] READY | Actor %s | Tool %s | Perfect window %.3fs | Hold %.3fs',
            tostring(self),
            activeTool.kind,
            perfectWindowRemaining,
            npcGuardHoldRemaining
        )) end
    end
end

local function onAttackerFatigue(data)
    if type(data) ~= 'table' then
        return
    end
    local amount = math.max(0.0, tonumber(data.amount) or 0.0)
    if amount <= 0.0 then
        return
    end

    local fatigue = getFatigueStat()
    if fatigue then
        if nativeKnockout.isActive() then
            local current = nativeKnockout.virtualCurrent()
            if current ~= nil then nativeKnockout.setVirtualCurrent(current - amount) end
        else fatigue.current = (tonumber(fatigue.current) or 0.0) - amount end
    end
end

local function canRunWhileGuarding()
    local perks = I.RequiemPerks
    if self.type ~= Player or not perks or type(perks.canRunWhileGuarding) ~= 'function' then return false end
    local ok, allowed = pcall(perks.canRunWhileGuarding)
    return ok and allowed == true
end

local function onUpdate(dt)
    dt = math.max(0.0, tonumber(dt) or 0.0)
    if not core.isWorldPaused() then blockingItemClock = blockingItemClock + dt end
    pruneItemTransfers()
    updateShieldMotion(dt)

    if recoveryRemaining > 0.0 then
        recoveryRemaining = math.max(0.0, recoveryRemaining - dt)
    end
    if perfectWindowRemaining > 0.0 then
        perfectWindowRemaining = math.max(0.0, perfectWindowRemaining - dt)
    end

    if self.type == Player and I.NGardePlayer and not ngardeConflictLogged then
        ngardeConflictLogged = true
        if requiemDebugEnabled() then print('[Requiem:Guard] WARNING: N\'Garde gameplay scripts are active. Disable ngarde.omwscripts and its data directory; Requiem owns Guard animations.') end
    end

    if state ~= STATE_IDLE then
        local freshTool = selectGuardTool()
        if not freshTool or toolSignature(freshTool) ~= lastToolSignature then
            lowerGuard('equipment changed/broken', false)
        else
            activeTool = freshTool
        end
    end
    if state ~= STATE_IDLE and wardActorRules.isHumanoidCreature(self)
        and not creatureGuardAvailable()
    then lowerGuard('creature can no longer guard', false) end

    -- Player input remains the only direct manual Guard request.
    if self.type == Player then
        local requested = guardActionRequested()
        if requested then
            if state == STATE_IDLE then
                local controls = self.controls
                if controls and controls.use == self.ATTACK_TYPE.NoAttack then
                    raiseGuard()
                end
            end
        elseif state ~= STATE_IDLE then
            lowerGuard('key released', false)
        end
    end

    -- Announce physical wind-ups only while this actor is free to attack. This
    -- makes player, NPC and creature attacks visible to the deterministic NPC
    -- decision layer without changing attack damage/accuracy itself.
    if state == STATE_IDLE then
        updateOutgoingThreats(dt)
    else
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
    end

    -- NPCs consume the same Guard request path after a deterministic reaction
    -- delay. No separate NPC absorption or Perfect formula exists.
    updateNpcGuardAi(dt)

    -- While Guard is up, prevent the standard controller from starting an
    -- overlapping attack. We stop overriding as soon as Guard lowers; vanilla
    -- AI then resumes control on the next update.
    if state ~= STATE_IDLE and self.controls
        and wardActorRules.isEligible(self)
    then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        if not canRunWhileGuarding() then self.controls.run = false end
    end

    if state == STATE_READY and activeTool then
        local fatigue = getFatigueStat()
        if fatigue then
            local current = tonumber(fatigue.current) or 0.0
            if current <= 0.0 then
                lowerGuard('fatigue depleted', true)
                return
            end

            local holdRate = holdFatiguePerSecond(activeTool, getBlockSkill())
            local regenCompensationRate = naturalFatigueRegenRate(fatigue)
            local totalDrain = (holdRate + regenCompensationRate) * dt
            if nativeKnockout.isActive() then
                local virtual = nativeKnockout.virtualCurrent()
                if virtual ~= nil then nativeKnockout.setVirtualCurrent(math.max(0.0, virtual - totalDrain)) end
            else fatigue.current = math.max(0.0, current - totalDrain) end

            if DEBUG and self.type == Player then
                holdDebugRemaining = holdDebugRemaining - dt
                if holdDebugRemaining <= 0.0 then
                    holdDebugRemaining = tonumber(cfg.holdDebugIntervalSeconds) or 1.0
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:GuardHold] Tool %s | BlockDiag %.1f | Hold net %.2f FP/s | Regen compensated %.2f FP/s | Applied drain %.2f FP/s | Fatigue %.2f/%.2f',
                        activeTool.kind,
                        getBlockSkill(),
                        holdRate,
                        regenCompensationRate,
                        holdRate + regenCompensationRate,
                        tonumber(fatigue.current) or 0.0,
                        dynamicMaximum(fatigue)
                    )) end
                end
            end

            if fatigue.current <= 0.0 then
                playGuardFeedback(activeTool, 'GUARD_BREAK', false)
                if DEBUG then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:GuardBreak] Defender %s | Tool %s | HOLD depletion | Recovery %.2fs',
                        tostring(self),
                        activeTool.kind,
                        tonumber(cfg.guardBreakRecoverySeconds) or 0.75
                    )) end
                end
                lowerGuard('hold fatigue depleted', true)
            end
        end
    end
    restoreBlockingItemResources(dt)
    updateHeldPose()
    if activeTool then updateShieldWeaponAside(activeTool) end
end

local function onFrame()
    if self.type ~= Player then return end
    -- Native player controls write Run on the input frame, after onUpdate.
    if state ~= STATE_IDLE and self.controls and self.controls.run and not canRunWhileGuarding() then
        self.controls.run = false
    end
    local pressed = gameplayInput.booleanAction('Use')
    local rising = pressed and not attackWasPressed
    attackWasPressed = pressed
    if not pressed then consumedAttack = false end
    if pressed and state ~= STATE_IDLE then consumedAttack = true end
    if rising and state == STATE_READY and activeTool and activeTool.kind == 'shield' then
        playShieldMotion('bash')
    end
    -- Consume this physical press through release, including an early release
    -- of Guard. It must not turn into a queued sword attack after lowering.
    if self.controls and (state ~= STATE_IDLE or consumedAttack) then
        self.controls.use = self.ATTACK_TYPE.NoAttack
    end
end

if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('', onTextKey)
end

-- Item-powered Wards observe the existing Guard without owning its input,
-- animation, Fatigue or physical protection. Read the live qualifications here:
-- READY alone can be stale until the next Guard update after an equipment,
-- stance or input change.
isWardReady = function(source)
    if state ~= STATE_READY or not activeTool or core.isWorldPaused() then return false end
    local okDead, dead = pcall(Actor.isDead, self)
    if not okDead or dead or not Actor.canMove(self)
        or Actor.getStance(self) ~= Actor.STANCE.Weapon or nativeKnockout.isActive()
    then return false end
    local fatigue = getFatigueStat()
    if not fatigue or (tonumber(fatigue.current) or 0) <= 0 then return false end
    local freshTool = selectGuardTool()
    if not freshTool or toolSignature(freshTool) ~= lastToolSignature then return false end
    if source ~= nil then
        if type(source) ~= 'table' then return false end
        local profile = require('scripts.Requiem.blocking_ward_sources').profile(source.provider)
        if not profile then return false end
        -- A carried shield may be hidden while a two-handed weapon supplies
        -- the real Guard. Its enchantment requires that exact shield's block;
        -- ring sources remain usable with any supported Guard tool.
        if profile.sourceType == 'shield'
            and (freshTool.kind ~= 'shield' or freshTool.item ~= source.object)
        then return false end
    end
    if self.type == Player then
        if not chargenProgress.isGameplayReady() or not rawGuardActionPressed() then return false end
        if I.UI and type(I.UI.getMode) == 'function' then
            local ok, mode = pcall(I.UI.getMode)
            if not ok or mode ~= nil then return false end
        end
        return true
    end
    if self.type == NPC then return npcHardCanGuard(freshTool) end
    return wardActorRules.isHumanoidCreature(self)
end

return {
    interfaceName = 'RequiemGuard',
    interface = {
        applyToAttack = applyToAttack,
        raiseGuard = raiseGuard,
        interruptForShieldTransfer = function()
            lowerGuard('shield transfer', false, true)
            -- A released button can leave its lowering clip playing in IDLE.
            if anim.isPlaying(self,'requiemguardshieldlower') then anim.cancel(self,'requiemguardshieldlower') end
        end,
        lowerGuard = function(reason)
            lowerGuard(reason or 'external', false)
        end,
        playShieldBash = function() return playShieldMotion('bash') end,
        -- Visual sample for the moving third-person shoulder. Gameplay and
        -- text keys continue on the original raise, recoil and bash clocks.
        getGroundShieldPose = function()
            local stage, progress
            if state == STATE_IDLE then
                if not anim.isPlaying(self,'requiemguardshieldlower') then return nil end
                stage,progress = 'lift',1-(anim.getCompletion(self,'requiemguardshieldlower') or 0)
            elseif not activeTool or activeTool.kind~='shield' then
                return nil
            elseif shieldMotion then
                if shieldMotion.group~='requiemguardshield'..shieldMotion.kind then return nil end
                stage,progress = shieldMotion.kind,shieldMotion.progress
            elseif state == STATE_RAISING then
                stage,progress = 'lift',anim.getCompletion(self,activeTool.animation)
            else
                return 'lift16'
            end
            return stage..math.floor(clamp(progress or 0,0,1)*16+.5)
        end,
        getShieldMotion = function() return shieldMotion and shieldMotion.kind or nil end,
        getState = function()
            return state
        end,
        isReady = function()
            return state == STATE_READY
        end,
        isWardReady = isWardReady,
        acceptHealthTransfer = acceptHealthTransfer,
        getPerfectWindowRemaining = function()
            return perfectWindowRemaining
        end,
        getToolKind = function() return activeTool and activeTool.kind or nil end,
        canRunWhileGuarding = canRunWhileGuarding,
        canSprintWhileGuarding = function()
            if self.type ~= Player or not activeTool or activeTool.kind~='shield' then return false end
            local perks=I.RequiemPerks; if not perks or type(perks.canSprintWhileGuarding)~='function' then return false end
            local ok,v=pcall(perks.canSprintWhileGuarding); return ok and v==true
        end,
        -- v0.88a: temporary OpenMW 0.51 Elemental Protection behavior.
        -- While a shield Guard is fully raised, expose the perk's existing
        -- multiplicative Fire/Frost/Shock damage-taken multiplier. Direction and
        -- projectile/AoE distinction are intentionally not checked in 0.51.
        elementalProtectionDamageTakenMultiplier = function()
            if state ~= STATE_READY or not activeTool or activeTool.kind ~= 'shield' then return 1.0 end
            local perks=I.RequiemPerks
            if not perks or type(perks.elementalProtectionDamageTakenMultiplier)~='function' then return 1.0 end
            local ok,v=pcall(perks.elementalProtectionDamageTakenMultiplier)
            if not ok then return 1.0 end
            return clamp(tonumber(v) or 1.0,0.0,1.0)
        end,
        -- Kept as a future directional hook for a projectile-aware magic API.
        elementalDamageTakenMultiplierForHitPos = function(hitPos)
            if state ~= STATE_READY or not activeTool or activeTool.kind ~= 'shield' or not hitPos then return 1.0 end
            local perks=I.RequiemPerks
            if not perks or type(perks.elementalProtectionDamageTakenMultiplier)~='function' then return 1.0 end
            local ok, covered = pcall(inGuardArc, hitPos, activeTool)
            if not ok or not covered then return 1.0 end
            local ok,v=pcall(perks.elementalProtectionDamageTakenMultiplier)
            if not ok then return 1.0 end
            return clamp(tonumber(v) or 1.0,0.0,1.0)
        end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onFrame = self.type == Player and onFrame or nil,
        onSave = function()
            -- Victim-owned hit dedup survives current-save reloads. Keep the
            -- source sequence monotonic too, while never restoring an in-flight
            -- credit or a stale Guard pose.
            return {blockingItemSequence=blockingItemSequence}
        end,
        onLoad = function(saved)
            cancelShieldMotion()
            updateShieldWeaponAside(nil)
            attackWasPressed, consumedAttack = true, true
            local sequence = type(saved) == 'table' and tonumber(saved.blockingItemSequence) or nil
            if sequence and sequence == sequence and sequence >= 0
                and sequence < math.huge and sequence == math.floor(sequence) then
                blockingItemSequence = math.max(blockingItemSequence, sequence)
            end
            pendingItemTransfers, itemTransferOrder = {}, {}
            state = STATE_IDLE
            activeTool = nil
            perfectWindowRemaining = 0.0
            recoveryRemaining = 0.0
            raisedPriority = nil
            raisedBlendMask = nil
            lastToolSignature = nil
            holdDebugRemaining = 0.0
            npcThreat = nil
            npcThreatMemoryRemaining = 0.0
            npcReactionRemaining = nil
            npcGuardHoldRemaining = 0.0
            npcVoluntaryCooldownRemaining = 0.0
            outgoingThreatCooldown = 0.0
            outgoingRangedCharging = false
            guardInputWasPressed = false
        end,
        onInactive = function()
            cancelShieldMotion()
            updateShieldWeaponAside(nil)
            attackWasPressed, consumedAttack = true, true
            pendingItemTransfers, itemTransferOrder = {}, {}
            -- An inactive actor receives no updates; never resume later in a
            -- stale READY/RAISING state from an old combat cell.
            state = STATE_IDLE
            activeTool = nil
            perfectWindowRemaining = 0.0
            raisedPriority = nil
            raisedBlendMask = nil
            lastToolSignature = nil
            npcThreat = nil
            npcThreatMemoryRemaining = 0.0
            npcReactionRemaining = nil
            npcGuardHoldRemaining = 0.0
            outgoingThreatCooldown = 0.0
            outgoingRangedCharging = false
            guardInputWasPressed = false
        end,
    },
    eventHandlers = {
        [common.attackerFatigueEvent] = onAttackerFatigue,
        [common.threatEvent] = onGuardThreat,
    },
}
