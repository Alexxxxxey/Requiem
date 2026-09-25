---@omw-context local
-- Morrowind Requiem v0.96z43
-- Weapon animation handling for both player and NPCs: ranged handling plus
-- generic racial weapon-speed support for NPC melee attacks.
-- Damage lives in combat.lua; this script owns SHOOT animation playback.
-- Actor-local Marksman perks additionally accelerate the specific bow-draw and
-- crossbow-reload phases without changing damage or Fatigue costs. NPCs have
-- no Marksman perks by default; future NPC profiles use the same interface.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')

local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')
local marksmanWeaponClass = require('scripts.Requiem.marksman_weapon_class')

local Actor = types.Actor
local Player = types.Player
local Weapon = types.Weapon
local cfg = (balance.combat or {}).rangedHandling or {}
local marksmanCfg = ((balance.perks or {}).marksman or {})

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function optionValue(options, camelName, lowerName, fallback)
    if type(options) ~= 'table' then return fallback end
    local value = options[camelName]
    if value == nil and lowerName then value = options[lowerName] end
    if value == nil then return fallback end
    return value
end

local function equippedWeapon()
    local okItem, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okItem or not item then return nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then return nil end
    return item, record
end

local function handlingMultiplier(item, record)
    local kind
    if record.type == Weapon.TYPE.MarksmanCrossbow then kind = 'crossbow'
    elseif record.type == Weapon.TYPE.MarksmanThrown then kind = 'thrown'
    else kind = 'bow' end
    local rangedClass = kind == 'thrown' and 'thrown'
        or (select(1, marksmanWeaponClass.classify(item or record)) or 'heavy')
    local byKind = (cfg.animationSpeedMultiplier or {})[kind] or {}
    local multiplier = math.max(0.05, number(byKind[rangedClass], byKind.default or 1.0))
    return multiplier, rangedClass, kind
end

local function marksmanStatus()
    local actorMarksman = I.RequiemMarksmanActor
    if not actorMarksman or type(actorMarksman.getStatus) ~= 'function' then return nil end
    local ok, value = pcall(actorMarksman.getStatus)
    if not ok or type(value) ~= 'table' then return nil end
    return value
end

local function perkPhaseMultiplier(kind, startKey, stopKey)
    local status = marksmanStatus()
    if not status then return 1.0, 'none' end

    if kind == 'bow' and status.quickShot == true then
        -- Quick Shot affects the actual draw only. Release/follow-through keeps
        -- the weapon-class handling speed so damage timing remains predictable.
        if startKey:find('shoot start', 1, true) and stopKey:find('shoot max attack', 1, true) then
            local mult = math.max(0.05, number((marksmanCfg.quickShot or {}).bowDrawSpeedMultiplier, 1.50))
            return mult, 'QuickShot'
        end
    elseif kind == 'crossbow' and status.rapidReload == true then
        -- OpenMW crossbow reload lives in the SHOOT follow animation segment.
        if startKey:find('shoot follow', 1, true) or stopKey:find('shoot follow', 1, true) then
            local mult = math.max(0.05, number((marksmanCfg.rapidReload or {}).crossbowReloadSpeedMultiplier, 1.50))
            return mult, 'RapidReload'
        end
    end

    return 1.0, 'none'
end

local function modifyAnimation(groupName, options)
    if cfg.enabled == false or type(options) ~= 'table' then return end

    local item, record = equippedWeapon()
    if not record then return end

    local startKey = lower(optionValue(options, 'startKey', 'startkey', ''))
    local stopKey = lower(optionValue(options, 'stopKey', 'stopkey', ''))
    local racialMultiplier = math.max(0.05,
        1.0 + math.max(0.0, number((pure.get(self) or {}).attackSpeedPercent, 0.0)) / 100.0)

    local isRanged = record.type == Weapon.TYPE.MarksmanBow
        or record.type == Weapon.TYPE.MarksmanCrossbow
        or record.type == Weapon.TYPE.MarksmanThrown

    if not isRanged then
        -- Player melee timing is owned by attack_tempo.lua. NPCs do not use
        -- that player-input state machine, so apply the racial weapon-speed
        -- multiplier directly to the three native melee attack phases here.
        if self.type == Player or math.abs(racialMultiplier - 1.0) <= 0.0001 then return end
        local meleePhase = startKey:find('attack', 1, true) or stopKey:find('attack', 1, true)
            or startKey:find(' hit', 1, true) or stopKey:find(' hit', 1, true)
            or startKey:find('follow start', 1, true) or stopKey:find('follow stop', 1, true)
        if not meleePhase then return end
        options.speed = math.max(0.05, number(options.speed, 1.0)) * racialMultiplier
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:RangedHandling] actor=%s | melee racial weapon speed | %s | group=%s | %s -> %s | racial x%.3f',
                tostring(self), tostring(record.name or record.id or '?'), tostring(groupName),
                tostring(startKey), tostring(stopKey), racialMultiplier
            )) end
        end
        return
    end

    if not startKey:find('shoot', 1, true) and not stopKey:find('shoot', 1, true) then
        return
    end

    local classMultiplier, rangedClass, kind = handlingMultiplier(item, record)
    local perkMultiplier, perkReason = perkPhaseMultiplier(kind, startKey, stopKey)
    local multiplier = classMultiplier * perkMultiplier * racialMultiplier
    options.speed = math.max(0.05, number(options.speed, 1.0)) * multiplier

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:RangedHandling] actor=%s | %s %s | %s | group=%s | %s -> %s | class x%.3f perk x%.3f (%s) racial x%.3f => playback x%.3f',
            tostring(self), tostring(rangedClass), tostring(kind), tostring(record.name or record.id or '?'),
            tostring(groupName), tostring(startKey), tostring(stopKey), classMultiplier,
            perkMultiplier, tostring(perkReason), racialMultiplier, multiplier
        )) end
    end
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(modifyAnimation)
end

return {}
