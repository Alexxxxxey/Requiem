-- Morrowind Requiem v0.95b MASS SPEECHCRAFT + VANILLA PERSUASION ROLLBACK
-- Global half of the generated native INFO <-> Lua bridge.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.speechcraft or {}
local NPC = require('openmw.types').NPC
local TAG = '[Requiem:SpeechcraftGlobal]'
local GLOBALS = {
    persuade = 'req_soc_persuade',
    bribe = 'req_soc_bribe',
    intimidate = 'req_soc_intimidate',
}

local function publish(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local player = world.players[1]
    local globals = world.mwscript.getGlobalVariables(player)
    if not globals then
        if requiemDebugEnabled() then print(TAG .. ' OUTCOME FAILED | global-variable bridge unavailable') end
        return
    end
    for method, globalId in pairs(GLOBALS) do
        local value = (data[method] == true or tonumber(data[method]) == 1) and 1 or 0
        local ok, err = pcall(function() globals[globalId] = value end)
        if not ok then
            if requiemDebugEnabled() then print(string.format('%s OUTCOME FAILED | %s=%d | %s', TAG, globalId, value, tostring(err))) end
        end
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s OUTCOME | barrier=%s | persuade=%d bribe=%d intimidate=%d',
            TAG, tostring(data.barrierId or '?'),
            data.persuade and 1 or 0, data.bribe and 1 or 0, data.intimidate and 1 or 0
        )) end
    end
end

local function payBribe(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local player = world.players[1]
    if not player then return end
    local cost = math.max(0, math.floor(tonumber(data.cost) or 0))
    if cost <= 0 then return end
    local inv = require('openmw.types').Actor.inventory(player)
    if not inv or inv:countOf('gold_001') < cost then
        if requiemDebugEnabled() then print(string.format('%s BRIBE PAYMENT FAILED | barrier=%s cost=%d', TAG, tostring(data.barrierId), cost)) end
        return
    end
    local gold = inv:find('gold_001')
    if not gold then return end
    local ok, err = pcall(function() gold:remove(cost) end)
    if not ok then
        if requiemDebugEnabled() then print(string.format('%s BRIBE PAYMENT FAILED | barrier=%s cost=%d | %s', TAG, tostring(data.barrierId), cost, tostring(err))) end
        return
    end
    if requiemDebugEnabled() then print(string.format('%s BRIBE PAID | barrier=%s cost=%d', TAG, tostring(data.barrierId), cost)) end
end


local function restoreDisposition(data)
    if cfg.enabled ~= true or type(data) ~= 'table' then return end
    local player = world.players[1]
    local actor = data.actor
    if not player or not actor or not actor:isValid() or not NPC.objectIsInstance(actor) then return end
    local target = tonumber(data.baseDisposition)
    if target == nil then return end
    local before = NPC.getBaseDisposition(actor, player)
    local ok, err = pcall(NPC.setBaseDisposition, actor, player, target)
    if not ok then
        if requiemDebugEnabled() then print(string.format('%s VANILLA RESET FAILED | actor=%s | %s', TAG, tostring(actor.recordId), tostring(err))) end
        return
    end
    local after = NPC.getBaseDisposition(actor, player)
    if math.abs((tonumber(before) or 0) - target) > 0.001 or tostring(data.reason or ''):find('dialogue-close', 1, true) then
        if requiemDebugEnabled() then print(string.format(
            '%s VANILLA RESET | actor=%s | baseD %.1f -> %.1f (after %.1f) | reason=%s | record=%s info=%s',
            TAG, tostring(actor.recordId), tonumber(before) or 0, target, tonumber(after) or target,
            tostring(data.reason or 'immediate'), tostring(data.recordId or ''), tostring(data.infoId or '')
        )) end
    end
end

return {
    eventHandlers = {
        RequiemSpeechcraftOutcomes = publish,
        RequiemSpeechcraftPilotOutcomes = publish,
        RequiemSpeechcraftPayBribe = payBribe,
        RequiemSpeechcraftRestoreDisposition = restoreDisposition,
    },
}
