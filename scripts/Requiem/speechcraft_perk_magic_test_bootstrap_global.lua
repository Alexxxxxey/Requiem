-- Morrowind Requiem v0.95b dedicated Speechcraft perk + magic test bootstrap.
-- Focused harness for Silver Tongue, Fortify Barter, Fortify Speech,
-- Moon-and-Star and gameplay retirement of native Persuasion.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:SpeechcraftTest] '
local pending = nil

local function number(v, fallback)
    local n = tonumber(v)
    if n == nil then return fallback or 0 end
    return n
end

local function ensureCount(inventory, recordId, target)
    target = math.max(0, math.floor(number(target, 0)))
    local current = math.max(0, math.floor(number(inventory:countOf(recordId), 0)))
    if current >= target then return true, 0 end
    local missing = target - current
    local ok, err = pcall(function() world.createObject(recordId, missing):moveInto(inventory) end)
    if not ok then return false, tostring(err) end
    return true, missing
end

local function onPlayerAdded(player)
    local cfg = (balance.speechcraft or {}).overhaulTest or {}
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    local goldAdded, moonAdded, moonDetail = 0, 0, 'disabled'
    if inv then
        local okGold, resultGold = ensureCount(inv, 'gold_001', number(cfg.gold, 5000))
        if okGold then goldAdded = number(resultGold, 0) end
        if cfg.grantMoonAndStar == true then
            local okMoon, resultMoon = ensureCount(inv, 'moon_and_star', 1)
            if okMoon then
                moonAdded = number(resultMoon, 0)
                moonDetail = 'ok'
            else
                moonDetail = tostring(resultMoon)
            end
        end
    end
    pending = { player = player, elapsed = 0.0, sent = false }
    local pure = balance.pureBonuses or {}
    local tests = pure.testSpells or {}
    local silver = ((((balance.perks or {}).speechcraft or {}).silverTongue) or {})
    local moon = (balance.speechcraft or {}).moonAndStar or {}
    if requiemDebugEnabled() then print(TAG .. 'READY|v0.95b|SpeechTarget=' .. tostring(math.floor(number(cfg.speechcraft, 25)))
        .. '|perkPoints>=' .. tostring(math.floor(number(cfg.perkPoints, 2)))
        .. '|goldTarget=' .. tostring(math.floor(number(cfg.gold, 5000))) .. '|goldAdded=' .. tostring(goldAdded)
        .. '|MoonAndStarAdded=' .. tostring(moonAdded) .. '|MoonAndStar=' .. tostring(moonDetail)
        .. '|SilverTongue=+' .. tostring(number(silver.dialogueCheckBonus, 15))
        .. '|MoonAndStarSpeech=+' .. tostring(number(moon.dialogueCheckBonus, 30))
        .. '|FortifyBarterTest=+' .. tostring(number((tests.barter or {}).magnitude, 20)) .. '%'
        .. '|FortifySpeechTest=+' .. tostring(number((tests.speechChecks or {}).magnitude, 20))
        .. '|TEST=buy Haggling + Silver Tongue; compare dialogue GATE before/after Silver/Moon/magic; cast barter spell and compare Trade; native Persuasion remains engine-owned in OpenMW 0.51 but any result must log VANILLA PERSUASION BLOCK and leave disposition unchanged') end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + number(dt, 0)
    if pending.sent or pending.elapsed < 0.60 then return end
    pending.sent = true
    local cfg = (balance.speechcraft or {}).overhaulTest or {}
    pending.player:sendEvent('RequiemSpeechcraftOverhaulTestSetup', {
        speechcraft = number(cfg.speechcraft, 25),
    })
    pending.player:sendEvent('RequiemEnsurePerkPoints', {
        target = math.max(0, math.floor(number(cfg.perkPoints, 2))),
        source = 'v0.95b Speechcraft perk + magic test bootstrap',
    })
    if requiemDebugEnabled() then print(TAG .. 'SETUP_DISPATCH|Speechcraft=' .. tostring(math.floor(number(cfg.speechcraft, 25)))
        .. '|perkPoints>=' .. tostring(math.floor(number(cfg.perkPoints, 2)))) end
    pending = nil
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
