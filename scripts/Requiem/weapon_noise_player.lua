---@omw-context player
-- Morrowind Requiem v0.96z20 WEAPON ACTION NOISE
-- Weapon attacks emit a short hearing pulse by weapon class. This does not alter
-- movement noise and is not suppressed by movement Muffle.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Weapon = types.Weapon
local cfg = (((balance.stealthPrototype or {}).weaponAttackNoise) or {})
local DEBUG = ((balance.stealthPrototype or {}).debugLogging == true)

local remaining = 0.0
local current = { multiplier = 0.0, weaponClass = '', recordId = '' }
local wasAttackActive = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function weaponRecord()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item then return nil end
    local okW, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okW or not isWeapon then return nil end
    local okR, record = pcall(Weapon.record, item)
    if okR then return record end
    return nil
end

local function classAndMultiplier(record)
    if not record then return 'unarmed', number(cfg.unarmed, 0.20) end
    local t = record.type
    if t == Weapon.TYPE.ShortBladeOneHand then return 'dagger', number(cfg.dagger, 0.12) end
    if t == Weapon.TYPE.LongBladeOneHand then return 'oneHandBlade', number(cfg.oneHandBlade, 0.90) end
    if t == Weapon.TYPE.AxeOneHand then return 'oneHandAxe', number(cfg.oneHandAxe, 1.00) end
    if t == Weapon.TYPE.BluntOneHand then return 'oneHandBlunt', number(cfg.oneHandBlunt, 1.05) end
    if t == Weapon.TYPE.LongBladeTwoHand then return 'twoHandBlade', number(cfg.twoHandBlade, 1.30) end
    if t == Weapon.TYPE.AxeTwoHand then return 'twoHandAxe', number(cfg.twoHandAxe, 1.35) end
    if t == Weapon.TYPE.BluntTwoClose then return 'twoHandBlunt', number(cfg.twoHandBlunt, 1.40) end
    if t == Weapon.TYPE.BluntTwoWide then return 'staff', number(cfg.staff, 0.80) end
    if t == Weapon.TYPE.SpearTwoWide then return 'spear', number(cfg.spear, 1.10) end
    if t == Weapon.TYPE.MarksmanBow then return 'bow', number(cfg.bow, 0.45) end
    if t == Weapon.TYPE.MarksmanCrossbow then return 'crossbow', number(cfg.crossbow, 1.20) end
    if t == Weapon.TYPE.MarksmanThrown then return 'thrown', number(cfg.thrown, 0.65) end
    return 'unknown', number(cfg.unknown, 0.90)
end

local function emit()
    if cfg.enabled == false then return end
    local record = weaponRecord()
    local weaponClass, mult = classAndMultiplier(record)
    remaining = math.max(0.05, number(cfg.pulseSeconds, 0.90))
    current = {
        multiplier = math.max(0.0, mult),
        weaponClass = weaponClass,
        recordId = record and tostring(record.id or '') or 'unarmed',
    }
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:WeaponNoise] ATTACK | id=%s class=%s | pulse=%.2fs x%.2f',
            tostring(current.recordId), tostring(current.weaponClass), remaining, current.multiplier
        )) end
    end
end

local function attackControlActive()
    if core.isWorldPaused() then return false end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then return false end
    if not self.controls then return false end
    return self.controls.use ~= self.ATTACK_TYPE.NoAttack
end

local function onFrame(_dt)
    local active = attackControlActive()
    -- Morrowind attacks commit on release. Requiem power attacks also force
    -- controls.use to NoAttack at the actual auto-release threshold, so this
    -- catches normal, power and auto-release attacks without waiting for the
    -- physical mouse button to be released.
    if wasAttackActive and not active and Actor.getStance(self) == Actor.STANCE.Weapon then
        emit()
    end
    wasAttackActive = active
end

local function onUpdate(dt)
    if remaining <= 0.0 then return end
    remaining = math.max(0.0, remaining - math.max(0.0, number(dt, 0.0)))
    if remaining <= 0.0 then
        current = { multiplier = 0.0, weaponClass = '', recordId = '' }
    end
end

local function reset()
    remaining = 0.0
    current = { multiplier = 0.0, weaponClass = '', recordId = '' }
    wasAttackActive = false
end

return {
    interfaceName = 'RequiemWeaponNoise',
    interface = {
        version = 1,
        getState = function()
            return {
                multiplier = number(current.multiplier, 0.0),
                weaponClass = tostring(current.weaponClass or ''),
                recordId = tostring(current.recordId or ''),
                remaining = remaining,
            }
        end,
    },
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onFrame = onFrame,
        onUpdate = onUpdate,
    },
}
