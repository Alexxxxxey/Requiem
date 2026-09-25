---@omw-context player
-- Morrowind Requiem v0.96z81db SMITHING ARMOR POLICY TEST STARTER
-- Dedicated player-start bootstrap for fast smithing/crafting tests.
-- Raises only Armorer/Smithing and tops up the free Requiem perk-point pool.
-- It grants no smithing perks directly. A paired GLOBAL starter gives physical
-- recipe-book copies and a Dreugh test set, but does not mark books as read.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local core = require('openmw.core')
local ui = require('openmw.ui')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:SmithingTestStarter]'
local elapsed = 0.0
local applied = false
local lastAttempt = -1000.0

local function cfg()
    return ((((balance or {}).crafting or {}).debug or {}).smithingTestBootstrap or {})
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

local function reset()
    elapsed = 0.0
    applied = false
    lastAttempt = -1000.0
end

local function tryApply()
    local c = cfg()
    if c.enabled ~= true then
        if not applied then
            if requiemDebugEnabled() then print(TAG .. ' disabled in balance_config') end
            applied = true
        end
        return
    end

    local leveling = I.RequiemLeveling
    local perks = I.RequiemPerks
    if not leveling or type(leveling.debugSetSkillBase) ~= 'function'
        or not perks or type(perks.getPerkPoints) ~= 'function'
        or type(perks.grantPerkPoints) ~= 'function'
    then
        return
    end

    local armorerTarget = math.max(0, math.min(100, math.floor(number(c.armorer, 100))))
    local perkTarget = math.max(0, math.floor(number(c.perkPoints, 50)))

    local skillOk, skillResult = leveling.debugSetSkillBase('armorer', armorerTarget)
    if not skillOk then
        -- Fresh-game chargen may not have initialized Requiem progression yet.
        -- Keep retrying until the character is ready instead of mutating vanilla
        -- skill state behind the leveling system's back.
        return
    end

    local available = math.max(0, math.floor(number(perks.getPerkPoints(), 0)))
    local missing = math.max(0, perkTarget - available)
    if missing > 0 then
        perks.grantPerkPoints(missing, 'v0.96z81db smithing armor policy test starter')
    end

    local finalSkill = number(leveling.getSkillBase and leveling.getSkillBase('armorer'), armorerTarget)
    local finalPoints = math.max(0, math.floor(number(perks.getPerkPoints(), perkTarget)))
    if requiemDebugEnabled() then print(string.format(
        '%s READY|v0.96z81db|Armorer=%.0f/%d|perkPoints=%d>=%d|booksGranted=physical-copies-only|booksRequiredForPerks=false|status=%s',
        TAG,
        finalSkill,
        armorerTarget,
        finalPoints,
        perkTarget,
        (finalSkill >= armorerTarget and finalPoints >= perkTarget) and 'OK' or 'BAD_SETUP'
    )) end
    core.sendGlobalEvent('RequiemSmithingTreeV2TestGrant', { actor = self })
    pcall(ui.showMessage, '[Requiem TEST] Кузнечное дело 100, 20 очков перков. Выданы книги рецептов, тестовые комплекты и материалы; книги для новых рецептов нужно прочитать вручную.')
    applied = true
end

local function onUpdate(dt)
    if applied then return end
    elapsed = elapsed + number(dt, 0.0)
    local c = cfg()
    local firstDelay = math.max(0.0, number(c.firstDispatchDelay, 0.50))
    if elapsed < firstDelay then return end

    -- Retry at most twice per second while a fresh character is still in chargen.
    if elapsed - lastAttempt < 0.50 then return end
    lastAttempt = elapsed
    tryApply()
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onUpdate = onUpdate,
    },
}
