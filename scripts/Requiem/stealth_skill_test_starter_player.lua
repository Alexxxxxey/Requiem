---@omw-context player
-- Morrowind Requiem v0.96z24 SNEAK TEST STARTER
-- Keeps the normal Sneak bootstrap and adds a deterministic movement-branch
-- self-test after Stealth I/II + Muffled Movement + Acrobatics + Shadowrunner
-- are owned. The test compares no-Heavy vs Heavy Armor and performs two real
-- 600-unit drops so the authoritative fall-damage hook is exercised too.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local impactModel = require('scripts.Requiem.impact_model')

local Actor = types.Actor
local Armor = types.Armor

local TAG = '[Requiem:SneakTestStarter]'
local MOVE_TAG = '[Requiem:SneakMovementTest]'
local elapsed = 0.0
local applied = false
local lastAttempt = -1000.0

local movementStage = 'waiting'
local movementTimer = 0.0
local movementSawAir = false
local previousCuirass = nil
local previousCuirassCaptured = false

local function config()
    return ((balance.stealthPrototype or {}).stealthSkillTestBootstrap or {})
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function reset()
    elapsed = 0.0
    applied = false
    lastAttempt = -1000.0
    movementStage = 'waiting'
    movementTimer = 0.0
    movementSawAir = false
    previousCuirass = nil
    previousCuirassCaptured = false
end

local function tryApply()
    local c = config()
    if c.enabled ~= true then
        if not applied then if requiemDebugEnabled() then print(TAG .. ' disabled in balance_config') end; applied = true end
        return
    end

    local leveling = I.RequiemLeveling
    local perks = I.RequiemPerks
    if not leveling or type(leveling.debugSetSkillBase) ~= 'function'
        or not perks or type(perks.getPerkPoints) ~= 'function'
        or type(perks.grantPerkPoints) ~= 'function'
    then return end

    local targetSkill = math.max(0, math.min(100, math.floor(number(c.sneak, 100))))
    local targetPoints = math.max(0, math.floor(number(c.perkPoints, 12)))
    local ok = leveling.debugSetSkillBase('sneak', targetSkill)
    if ok ~= true then return end

    local currentPoints = math.max(0, math.floor(number(perks.getPerkPoints(), 0)))
    if currentPoints < targetPoints then
        perks.grantPerkPoints(targetPoints - currentPoints, 'v0.96z24 Sneak movement-branch test starter')
    end

    local invisibilitySpellAdded = false
    local invisibilitySpellSelected = false
    if c.grantInvisibilityTestSpell == true then
        local testId = tostring(c.invisibilityTestSpellId or '')
        local record = testId ~= '' and core.magic.spells.records[testId] or nil
        if record then
            local spells = Actor.spells(self)
            if spells then
                local okAdd = pcall(function() spells:add(record) end)
                invisibilitySpellAdded = okAdd
            end
            if invisibilitySpellAdded and c.selectInvisibilityTestSpell == true then
                local okSet = pcall(Actor.setSelectedSpell, self, record)
                invisibilitySpellSelected = okSet
            end
        end
    end

    local muffleSpellAdded = false
    local muffleSpellSelected = false
    if c.grantMuffleSpell == true then
        local muffleId = tostring((((balance.stealthPrototype or {}).muffle or {}).spellId) or 'requiem_illusion_muffle')
        local record = muffleId ~= '' and core.magic.spells.records[muffleId] or nil
        if record then
            local spells = Actor.spells(self)
            if spells then
                local okAdd = pcall(function() spells:add(record) end)
                muffleSpellAdded = okAdd
            end
            if muffleSpellAdded and c.selectMuffleSpell == true then
                local okSet = pcall(Actor.setSelectedSpell, self, record)
                muffleSpellSelected = okSet
            end
        end
    end

    local finalSkill = number(leveling.getSkillBase and leveling.getSkillBase('sneak'), targetSkill)
    local finalPoints = math.max(0, math.floor(number(perks.getPerkPoints(), targetPoints)))
    if requiemDebugEnabled() then print(string.format(
        '%s READY|v0.96z24|Sneak=%.0f/%d|perkPoints=%d>=%d|movementAutoTest=%s|invisibilitySpell=%s|muffleSpell=%s',
        TAG, finalSkill, targetSkill, finalPoints, targetPoints,
        tostring(c.movementBranchAutoTest == true), tostring(invisibilitySpellAdded), tostring(muffleSpellAdded)
    )) end
    applied = true
end

local MOVEMENT_PERKS = {
    'requiem.sneak.stealth_1',
    'requiem.sneak.stealth_2',
    'requiem.sneak.muffled_movement',
    'requiem.sneak.acrobatics',
    'requiem.sneak.shadowrunner',
}

local function movementPerksReady()
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    for _, id in ipairs(MOVEMENT_PERKS) do
        local ok, active = pcall(perks.isActive, id)
        if not ok or active ~= true then return false end
    end
    return true
end

local function perkFallMultiplier()
    local perks = I.RequiemPerks
    if not perks or type(perks.fallDamageMultiplier) ~= 'function' then return -1.0 end
    local ok, value = pcall(perks.fallDamageMultiplier)
    if not ok then return -1.0 end
    return number(value, -1.0)
end

local function movementSnapshot(label)
    local stealth = I.RequiemStealth
    if not stealth or type(stealth.getSneakingProfile) ~= 'function' then
        if requiemDebugEnabled() then print(MOVE_TAG .. ' ' .. label .. ' | ERROR: RequiemStealth unavailable') end
        return
    end
    local ok, p = pcall(stealth.getSneakingProfile)
    if not ok or type(p) ~= 'table' then
        if requiemDebugEnabled() then print(MOVE_TAG .. ' ' .. label .. ' | ERROR: profile unavailable') end
        return
    end

    local special = impactModel.calculateSpecialKnockdown(self, self, 1.0)
    if requiemDebugEnabled() then print(string.format(
        '%s %s | heavy=%s/%d | eff=%.0f bonus=%.0f skillx=%.3f skillGate=%s det=%.3f | emit=%.3f displayNoise=%.3f | acroKDForce=%.2f impactKDForce=%.2f->%.2f threshold=%.2f succeeds=%s | fall=%.2f',
        MOVE_TAG, label,
        tostring(p.heavyArmorWorn == true), math.floor(number(p.heavyArmorPieces, 0)),
        number(p.effectiveSkill, 0.0), number(p.rankBonus, 0.0), number(p.skillDetectionMultiplier, 1.0),
        p.skillScalingBlockedByHeavyArmor and 'heavy' or 'active', number(p.visualDetectionMultiplier, 1.0),
        number(p.emittedNoiseMultiplier, 1.0), number(p.displayNoiseModifier, 1.0),
        number(p.acrobaticsKnockdownForceMultiplier, 1.0),
        number(special.forceBeforeAcrobatics, special.force), number(special.force, 0.0),
        number(special.threshold, 0.0), tostring(special.succeeds == true),
        perkFallMultiplier()
    )) end
end

local function findArmor(recordId)
    local inv = Actor.inventory(self)
    if not inv then return nil end
    local wanted = string.lower(tostring(recordId or 'iron_cuirass'))
    for _, item in ipairs(inv:getAll()) do
        local okArmor, isArmor = pcall(Armor.objectIsInstance, item)
        if okArmor and isArmor then
            local okRec, rec = pcall(Armor.record, item)
            if okRec and rec and string.lower(tostring(rec.id or '')) == wanted then
                return item
            end
        end
    end
    return nil
end

local function equipHeavyTestCuirass()
    local c = config()
    local item = findArmor(c.movementBranchHeavyArmorId or 'iron_cuirass')
    if not item then return false, 'not-found' end
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false, 'get-equipment-failed' end
    if not previousCuirassCaptured then
        previousCuirass = equipment[Actor.EQUIPMENT_SLOT.Cuirass]
        previousCuirassCaptured = true
    end
    equipment[Actor.EQUIPMENT_SLOT.Cuirass] = item
    local okSet, err = pcall(Actor.setEquipment, self, equipment)
    return okSet, okSet and 'ok' or tostring(err)
end

local function restoreCuirass()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false, 'get-equipment-failed' end
    equipment[Actor.EQUIPMENT_SLOT.Cuirass] = previousCuirass
    local okSet, err = pcall(Actor.setEquipment, self, equipment)
    return okSet, okSet and 'ok' or tostring(err)
end

local function refillHealth()
    local health = Actor.stats.dynamic.health(self)
    if not health then return end
    local maximum = math.max(0.0, number(health.base, 0.0) + number(health.modifier, 0.0))
    if maximum > 0.0 then health.current = maximum end
end

local function requestDrop()
    refillHealth()
    core.sendGlobalEvent('RequiemSneakMovementTestDrop', {
        height = math.max(0.0, number(config().movementBranchDropHeight, 600.0)),
    })
    movementSawAir = false
end

local function updateMovementTest(dt)
    local c = config()
    if c.movementBranchAutoTest ~= true or not applied or movementStage == 'done' then return end

    movementTimer = movementTimer + math.max(0.0, number(dt, 0.0))
    local settle = math.max(0.25, number(c.movementBranchSettleSeconds, 0.75))

    if movementStage == 'waiting' then
        if movementPerksReady() and Actor.isOnGround(self) then
            movementStage = 'light_wait'
            movementTimer = 0.0
            if requiemDebugEnabled() then print(MOVE_TAG .. ' ARMED | five movement Sneak perks detected; automatic light/heavy + fall test starting') end
        end
        return
    end

    if movementStage == 'light_wait' then
        if movementTimer < settle or not Actor.isOnGround(self) then return end
        movementSnapshot('LIGHT')
        requestDrop()
        movementStage = 'light_drop'
        movementTimer = 0.0
        return
    end

    if movementStage == 'light_drop' then
        local grounded = Actor.isOnGround(self)
        if not grounded then movementSawAir = true end
        if movementSawAir and grounded then
            local ok, detail = equipHeavyTestCuirass()
            if requiemDebugEnabled() then print(string.format('%s HEAVY EQUIP | ok=%s | %s', MOVE_TAG, tostring(ok), tostring(detail))) end
            if ok then
                movementStage = 'heavy_wait'
                movementTimer = 0.0
            end
        end
        return
    end

    if movementStage == 'heavy_wait' then
        if movementTimer < settle or not Actor.isOnGround(self) then return end
        movementSnapshot('HEAVY')
        requestDrop()
        movementStage = 'heavy_drop'
        movementTimer = 0.0
        return
    end

    if movementStage == 'heavy_drop' then
        local grounded = Actor.isOnGround(self)
        if not grounded then movementSawAir = true end
        if movementSawAir and grounded then
            local ok, detail = restoreCuirass()
            if requiemDebugEnabled() then print(string.format('%s RESTORE EQUIP | ok=%s | %s', MOVE_TAG, tostring(ok), tostring(detail))) end
            movementStage = 'restore_wait'
            movementTimer = 0.0
        end
        return
    end

    if movementStage == 'restore_wait' then
        if movementTimer < settle then return end
        movementSnapshot('RESTORED')
        if requiemDebugEnabled() then print(MOVE_TAG .. ' DONE | expect LIGHT: eff120 det~0.145 emit~0.383 acroKD0.50 fall0.75; HEAVY: eff100 det0.350 emit0.500 acroKD1.00 fall1.00') end
        movementStage = 'done'
    end
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    if not applied then
        elapsed = elapsed + dt
        local c = config()
        if elapsed >= math.max(0.0, number(c.firstDispatchDelay, 0.60)) and elapsed - lastAttempt >= 0.50 then
            lastAttempt = elapsed
            tryApply()
        end
    end
    updateMovementTest(dt)
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onUpdate = onUpdate,
    },
}
