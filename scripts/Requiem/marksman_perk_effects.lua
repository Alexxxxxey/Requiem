---@omw-context player npc
-- Morrowind Requiem v0.96z43
-- Actor-local Marksman perk resolver and Ranger movement gate.
--
-- Player: perk ownership comes from the owned I.RequiemPerks registry.
-- NPC: no perks are granted here. The default state is intentionally empty;
--      a future NPC-profile system may send RequiemMarksmanSetActorPerks with
--      boolean perk flags. All numeric effects are still resolved here from
--      balance_config so player/NPC formulas cannot drift apart.
--
-- Eagle Eye and Marksman's Focus remain player-control/UI effects only.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local rangedClass = require('scripts.Requiem.marksman_weapon_class')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local Weapon = types.Weapon

local elapsed = 0.0
local bridgeElapsed = 0.0
local lastSignature = nil
local lastMoveSignature = nil
local npcPerks = {}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function actorLabel()
    if self.type == Player then return 'PLAYER' end
    local name = '?'
    pcall(function()
        local rec = NPC.record(self)
        name = rec and (rec.name or rec.id) or name
    end)
    return 'NPC:' .. tostring(name)
end

local function getMarksmanSkill()
    if self.type == Player then
        local leveling = I.RequiemLeveling
        if leveling and type(leveling.getSkillBase) == 'function' then
            local ok, value = pcall(leveling.getSkillBase, 'marksman')
            if ok and tonumber(value) then return math.max(0.0, tonumber(value)) end
        end
    end
    if NPC.objectIsInstance(self) then
        local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.marksman
        if getter then
            local ok, stat = pcall(getter, self)
            if ok and stat then
                return math.max(0.0, number(stat.modified, number(stat.base, 0.0)))
            end
        end
    end
    return 0.0
end

local PERK_KEYS = {
    'rangedCombatTraining',
    'ranger',
    'preciseAim',
    'piercingShot',
    'penetratingShot',
    'quickShot',
    'rapidReload',
    'powerShot',
    'staggeringThrow',
    'stunningPrecision',
}

local function sanitizeNpcPerks(data)
    local out = {}
    if type(data) ~= 'table' then return out end
    for _, key in ipairs(PERK_KEYS) do out[key] = data[key] == true end
    return out
end

local function rawPlayerStatus()
    if self.type ~= Player then return nil end
    local perks = I.RequiemPerks
    if not perks or type(perks.getMarksmanStatus) ~= 'function' then return nil end
    local ok, value = pcall(perks.getMarksmanStatus)
    if not ok or type(value) ~= 'table' then return nil end
    return value
end

local function thrownStaggerMultiplier(enabled)
    if not enabled then return 1.0 end
    local cfg = (((balance.perks or {}).marksman or {}).staggeringThrow or {})
    return math.max(0.0, number(cfg.staggerForceMultiplier, 1.0))
end

local function resolveFromFlags(flags, skill, source)
    flags = flags or {}
    local cfg = ((balance.perks or {}).marksman or {})
    local trainingCfg = cfg.rangedCombatTraining or {}
    local preciseCfg = cfg.preciseAim or {}

    local root = flags.rangedCombatTraining == true
    local precise = root and flags.preciseAim == true

    local damageMult = 1.0
    if root then
        damageMult = damageMult * math.max(0.0, number(trainingCfg.damageMultiplier, 1.20))
        if precise then
            damageMult = damageMult * math.max(0.0, number(preciseCfg.damageMultiplier, 1.20))
        end
    end

    local fatigueReduction = 0.0
    if root then
        local perPoint = math.max(0.0, number(trainingCfg.fatigueReductionPerSkillPoint, 0.0040))
        local maximum = math.max(0.0, number(trainingCfg.maximumFatigueReduction, 0.40))
        fatigueReduction = math.min(maximum, math.max(0.0, skill) * perPoint)
    end

    local apMult = 0.0
    if root then
        if flags.penetratingShot == true then
            apMult = math.max(0.0, number((cfg.penetratingShot or {}).ammoArmorPenetrationMultiplier, 2.00))
        elseif flags.piercingShot == true then
            apMult = math.max(0.0, number((cfg.piercingShot or {}).ammoArmorPenetrationMultiplier, 1.50))
        else
            apMult = math.max(0.0, number(trainingCfg.ammoArmorPenetrationMultiplier, 1.00))
        end
    end

    return {
        version = 2,
        source = source or 'none',
        skill = skill,
        damageMultiplier = damageMult,
        rangedFatigueMultiplier = math.max(0.0, 1.0 - fatigueReduction),
        rangedFatigueReduction = fatigueReduction,
        ammoArmorPenetrationMultiplier = apMult,
        rangedCombatTraining = root,
        ranger = flags.ranger == true,
        eagleEye = false,
        marksmanFocus = false,
        preciseAim = precise,
        piercingShot = root and flags.piercingShot == true,
        penetratingShot = root and flags.penetratingShot == true,
        quickShot = flags.quickShot == true,
        rapidReload = flags.rapidReload == true,
        powerShot = flags.powerShot == true,
        staggeringThrow = flags.staggeringThrow == true,
        thrownStaggerForceMultiplier = thrownStaggerMultiplier(flags.staggeringThrow == true),
        stunningPrecision = flags.stunningPrecision == true,
    }
end

local function status()
    local skill = getMarksmanSkill()
    if self.type == Player then
        local raw = rawPlayerStatus()
        if raw then
            -- Keep RequiemPerks as ownership authority for the player, but
            -- expose the same actor-local contract consumed by NPC-capable code.
            return {
                version = 2,
                source = 'player-framework',
                skill = number(raw.skill, skill),
                damageMultiplier = math.max(0.0, number(raw.damageMultiplier, 1.0)),
                rangedFatigueMultiplier = math.max(0.0, number(raw.rangedFatigueMultiplier, 1.0)),
                rangedFatigueReduction = math.max(0.0, number(raw.rangedFatigueReduction, 0.0)),
                ammoArmorPenetrationMultiplier = math.max(0.0, number(raw.ammoArmorPenetrationMultiplier, 0.0)),
                rangedCombatTraining = raw.rangedCombatTraining == true,
                ranger = raw.ranger == true,
                eagleEye = raw.eagleEye == true,
                marksmanFocus = raw.marksmanFocus == true,
                preciseAim = raw.preciseAim == true,
                piercingShot = raw.piercingShot == true,
                penetratingShot = raw.penetratingShot == true,
                quickShot = raw.quickShot == true,
                rapidReload = raw.rapidReload == true,
                powerShot = raw.powerShot == true,
                staggeringThrow = raw.staggeringThrow == true,
                thrownStaggerForceMultiplier = thrownStaggerMultiplier(raw.staggeringThrow == true),
                stunningPrecision = raw.stunningPrecision == true,
            }
        end
        return resolveFromFlags({}, skill, 'player-framework-pending')
    end
    return resolveFromFlags(npcPerks, skill, 'npc-profile')
end

local function equippedRanged()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not Weapon.objectIsInstance(item) then return nil, nil end
    local okRec, rec = pcall(Weapon.record, item)
    if not okRec or not rec then return nil, nil end
    if rec.type ~= Weapon.TYPE.MarksmanBow and rec.type ~= Weapon.TYPE.MarksmanCrossbow then
        return item, rec
    end
    return item, rec
end

local function buildSnapshot()
    local s = status()
    local item, rec = equippedRanged()
    local class, recordId, classReason = nil, '-', '-'
    if rec and (rec.type == Weapon.TYPE.MarksmanBow or rec.type == Weapon.TYPE.MarksmanCrossbow) then
        class, recordId, classReason = rangedClass.classify(item or rec)
    end
    local snapshot = {
        version = 2,
        source = s.source,
        skill = number(s.skill, 0.0),
        damageMultiplier = math.max(0.0, number(s.damageMultiplier, 1.0)),
        rangedFatigueMultiplier = math.max(0.0, number(s.rangedFatigueMultiplier, 1.0)),
        rangedFatigueReduction = math.max(0.0, number(s.rangedFatigueReduction, 0.0)),
        ammoArmorPenetrationMultiplier = math.max(0.0, number(s.ammoArmorPenetrationMultiplier, 0.0)),
        rangedCombatTraining = s.rangedCombatTraining == true,
        ranger = s.ranger == true,
        eagleEye = self.type == Player and s.eagleEye == true,
        marksmanFocus = self.type == Player and s.marksmanFocus == true,
        preciseAim = s.preciseAim == true,
        piercingShot = s.piercingShot == true,
        penetratingShot = s.penetratingShot == true,
        quickShot = s.quickShot == true,
        rapidReload = s.rapidReload == true,
        powerShot = s.powerShot == true,
        staggeringThrow = s.staggeringThrow == true,
        thrownStaggerForceMultiplier = math.max(0.0, number(s.thrownStaggerForceMultiplier, 1.0)),
        stunningPrecision = s.stunningPrecision == true,
        equippedClass = class,
        equippedRecordId = recordId,
        equippedClassReason = classReason,
    }
    local signature = string.format(
        '%s skill=%.0f dmg=%.4f fatigue=x%.3f apx=%.2f RCT=%s Ranger=%s Quick=%s Reload=%s Power=%s Throw=%s/x%.3f Precise=%s Pierce=%s Pen=%s Stun=%s class=%s/%s',
        tostring(snapshot.source), snapshot.skill, snapshot.damageMultiplier, snapshot.rangedFatigueMultiplier,
        snapshot.ammoArmorPenetrationMultiplier,
        tostring(snapshot.rangedCombatTraining), tostring(snapshot.ranger),
        tostring(snapshot.quickShot), tostring(snapshot.rapidReload), tostring(snapshot.powerShot),
        tostring(snapshot.staggeringThrow), snapshot.thrownStaggerForceMultiplier,
        tostring(snapshot.preciseAim), tostring(snapshot.piercingShot), tostring(snapshot.penetratingShot),
        tostring(snapshot.stunningPrecision), tostring(snapshot.equippedClass or '-'), tostring(snapshot.equippedRecordId or '-'))
    return snapshot, signature
end

local function publish(force)
    local snapshot, signature = buildSnapshot()
    if force ~= true and signature == lastSignature then return end
    lastSignature = signature
    core.sendGlobalEvent('RequiemMarksmanActorOffenseUpdate', {
        version = 2,
        actor = self,
        status = snapshot,
    })
    if self.type == Player then
        if requiemDebugEnabled() then print('[Requiem:MarksmanBridge] PUBLISH | actor=PLAYER | ' .. signature) end
    elseif force == true or snapshot.rangedCombatTraining or snapshot.ranger or snapshot.quickShot
        or snapshot.rapidReload or snapshot.powerShot or snapshot.staggeringThrow or snapshot.preciseAim
        or snapshot.piercingShot or snapshot.penetratingShot or snapshot.stunningPrecision
    then
        if requiemDebugEnabled() then print('[Requiem:MarksmanBridgeNPC] PUBLISH | actor=' .. actorLabel() .. ' | ' .. signature) end
    end
end

local function enforceRangerMovement()
    local controls = self.controls
    if not controls then return end
    local cfg = (((balance.perks or {}).marksman or {}).movement or {})
    if cfg.restrictWhileAttacking == false then return end

    local attacking = Actor.getStance(self) == Actor.STANCE.Weapon
        and controls.use ~= self.ATTACK_TYPE.NoAttack
    if not attacking then
        if lastMoveSignature ~= nil and self.type == Player then
            if requiemDebugEnabled() then print('[Requiem:MarksmanRanger] RELEASE | ranged attack movement gate inactive') end
        end
        lastMoveSignature = nil
        return
    end

    -- Avoid an equipment lookup every NPC frame while the actor is merely in
    -- weapon stance but is not actually executing a ranged attack.
    local item, rec = equippedRanged()
    local isRanged = rec and (rec.type == Weapon.TYPE.MarksmanBow or rec.type == Weapon.TYPE.MarksmanCrossbow)
    if not isRanged then
        lastMoveSignature = nil
        return
    end

    local s = status()
    local class, recordId, reason = rangedClass.classify(item or rec)
    local unrestricted = class == 'light' and s.ranger == true
    if not unrestricted then controls.run = false end

    local sig = string.format('%s/%s/ranger=%s/restricted=%s', tostring(recordId), tostring(class), tostring(s.ranger == true), tostring(not unrestricted))
    if sig ~= lastMoveSignature then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MarksmanRanger] %s | actor=%s id=%s class=%s reason=%s ranger=%s | run=%s',
            unrestricted and 'FREE' or 'WALK-GATE', actorLabel(), tostring(recordId), tostring(class), tostring(reason),
            tostring(s.ranger == true), tostring(controls.run == true))) end
        lastMoveSignature = sig
    end
end

local function onUpdate(dt)
    local delta = math.max(0.0, number(dt, 0.0))
    elapsed = elapsed + delta
    bridgeElapsed = bridgeElapsed + delta

    -- onUpdate is supported by both Player and NPC local scripts in OpenMW 0.51.
    -- Use one path for Ranger movement parity; NPC scripts do not support onFrame.
    enforceRangerMovement()

    -- Player perk ownership can change through the perk UI, so poll its bridge.
    -- NPC profile changes publish immediately from RequiemMarksmanSetActorPerks
    -- and therefore need no perpetual cross-object polling.
    if self.type == Player and bridgeElapsed >= 0.10 then
        bridgeElapsed = 0.0
        publish(false)
    end
    if self.type == Player and elapsed >= 0.75 then
        elapsed = 0.0
        local s = status()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Marksman] STATE | skill=%.0f damage=x%.3f fatigue=x%.3f (-%.1f%%) ammoAP=x%.2f | RCT=%s Ranger=%s Eagle=%s Focus=%s Quick=%s Reload=%s Power=%s Throw=%s/x%.3f Precise=%s Piercing=%s Penetrating=%s Stunning=%s',
            number(s.skill, 0.0), number(s.damageMultiplier, 1.0), number(s.rangedFatigueMultiplier, 1.0),
            number(s.rangedFatigueReduction, 0.0) * 100.0, number(s.ammoArmorPenetrationMultiplier, 0.0), tostring(s.rangedCombatTraining == true),
            tostring(s.ranger == true), tostring(s.eagleEye == true), tostring(s.marksmanFocus == true), tostring(s.quickShot == true), tostring(s.rapidReload == true), tostring(s.powerShot == true),
            tostring(s.staggeringThrow == true), number(s.thrownStaggerForceMultiplier, 1.0),
            tostring(s.preciseAim == true), tostring(s.piercingShot == true), tostring(s.penetratingShot == true), tostring(s.stunningPrecision == true))) end
    end
end

local function reset()
    elapsed = 0.0
    bridgeElapsed = 0.0
    lastSignature = nil
    lastMoveSignature = nil
    publish(true)
end

local function setActorPerks(data)
    if self.type == Player then
        -- Player ownership remains exclusively under RequiemPerks.
        return
    end
    if type(data) == 'table' and data.clear == true then
        npcPerks = {}
    else
        npcPerks = sanitizeNpcPerks(data)
    end
    lastSignature = nil
    publish(true)
end

local function onLoad(data)
    npcPerks = self.type ~= Player and sanitizeNpcPerks(type(data) == 'table' and data.npcPerks) or {}
    reset()
end

return {
    interfaceName = 'RequiemMarksmanActor',
    interface = {
        getStatus = status,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = function() return { npcPerks = sanitizeNpcPerks(npcPerks) } end,
        onLoad = onLoad,
        onActive = function() publish(true) end,
    },
    eventHandlers = {
        RequiemMarksmanSetActorPerks = setActorPerks,
    },
}
