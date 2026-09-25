---@omw-context player
-- Morrowind Requiem v0.76a Evasion diagnostics + Meteoric Reflexes HP test hotfix.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local armorWeight = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local Player = types.Player
local elapsed = 0.0
local lastState = nil

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function status()
    local perks = I.RequiemPerks
    if not perks or type(perks.getEvasionStatus) ~= 'function' then return nil end
    local ok, value = pcall(perks.getEvasionStatus)
    return ok and type(value) == 'table' and value or nil
end

local function avoidancePercent()
    local combat = I.Combat
    if not combat or type(combat.getRequiemPhysicalAvoidance) ~= 'function' then return 0.0 end
    local ok, data = pcall(combat.getRequiemPhysicalAvoidance, self)
    if ok and type(data) == 'table' then return number(data.percent, 0.0) end
    return 0.0
end

local function perkNumber(method, fallback, ...)
    local perks = I.RequiemPerks
    if not perks or type(perks[method]) ~= 'function' then return fallback end
    local ok, value = pcall(perks[method], ...)
    if not ok then return fallback end
    return number(value, fallback)
end

local function stateLine()
    local st = status()
    if not st then return nil end
    local totals = armorWeight.getEquippedClassTotals(self)
    local light = totals.lightarmor or {}
    local fallMult = perkNumber('fallDamageMultiplier', 1.0)
    local powerDamageMult = perkNumber('powerAttackDamageMultiplier', 1.0)
    local powerCostMult = perkNumber('attackStaminaMultiplier', 1.0, 'onehanded', 'POWER')
    local runningMeleeMult = perkNumber('runningMeleeDamageMultiplier', 1.0)
    local speedBonus = perkNumber('evasionMovementSpeedBonusPercent', 0.0)
    return string.format(
        'A=%s D=%s F=%s AS=%s DX=%s VF=%s WW=%s MR=%s | qualified=%s restrictedBody=%d | Light pieces=%d weight %.1f->%.1f | fall x%.2f | PowerDmg x%.2f | PowerCost x%.2f | RunMelee x%.2f | Move +%.1f%% | Avoidance %.1f%%',
        tostring(st.agility == true), tostring(st.dodge == true), tostring(st.finesse == true), tostring(st.agileSpellcasting == true),
        tostring(st.dexterity == true), tostring(st.vexingFlanker == true), tostring(st.windWalker == true), tostring(st.meteoricReflexes == true),
        tostring(st.qualified == true), math.floor(number(st.restrictedBodyPieces, 0)),
        math.floor(number(light.count, 0)), number(light.rawWeight, 0.0), number(light.effectiveWeight, 0.0),
        fallMult, powerDamageMult, powerCostMult, runningMeleeMult, speedBonus, avoidancePercent()
    )
end

local function onUpdate(dt)
    if self.type ~= Player then return end
    elapsed = elapsed + math.max(0.0, number(dt, 0.0))
    if elapsed < 0.75 then return end
    elapsed = 0.0
    local line = stateLine()
    if line and line ~= lastState then
        lastState = line
        if requiemDebugEnabled() then print('[Requiem:EvasionPerks] STATE | ' .. line) end
    end
end

local function applyTestSetup()
    local cfg = ((((balance.perks or {}).evasion or {}).testBootstrap) or {})
    if cfg.enabled ~= true then return end
    local leveling = I.RequiemLeveling
    local target = math.max(0, math.floor(number(cfg.setEvasionSkill, 100)))
    local okResult, detail = false, 'RequiemLeveling unavailable'
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        local callOk, ok, result = pcall(leveling.debugSetSkillBase, 'evasion', target)
        okResult = callOk and ok == true
        detail = callOk and result or ok
    end
    local actual = leveling and type(leveling.getSkillBase) == 'function'
        and number(leveling.getSkillBase('evasion'), -1) or -1
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if fatigue then fatigue.current = number(fatigue.base or fatigue.modified, fatigue.current) end

    local healthSpellAdded, healthEffectApplied = false, false
    if cfg.grantMaxHealthTestSpell == true then
        local testId = tostring(cfg.maxHealthTestSpellId or '')
        local record = testId ~= '' and require('openmw.core').magic.spells.records[testId] or nil
        if record then
            local spellbook = Actor.spells(self)
            if spellbook then
                pcall(function() spellbook:add(record) end)
                healthSpellAdded = true
            end
            healthEffectApplied = pcall(function()
                Actor.activeSpells(self):add({ id = testId, effects = { 0 } })
            end)
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:EvasionPerks] TEST READY | Evasion target=%d actual=%.0f ok=%s result=%s | HP test spell added=%s active=%s (+10000 Max Health / 3600s) | main: Agility -> Finesse -> Dexterity -> Wind Walker -> Meteoric Reflexes; side: Dodge, Agile Spellcasting, Vexing Flanker | Meteoric also requires Dodge + Vexing Flanker | expected passive Avoidance 10%% with Dodge, 50%% total with Meteoric; active Dodge i-frames unchanged',
        target, actual, tostring(okResult), tostring(detail), tostring(healthSpellAdded), tostring(healthEffectApplied)
    )) end
end

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = { RequiemEvasionTestSetup = applyTestSetup },
}
