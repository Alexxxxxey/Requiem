---@omw-context global
-- Morrowind Requiem v0.96z24
-- One-hop nearby NPC alert relay. Recipients still perform their own hostility
-- check and can only adopt SUSPICIOUS/SEARCHING, never COMBAT.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local core = require('openmw.core')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local NPC = types.NPC
local Player = types.Player
local cfg = balance.stealthPrototype or {}
local EVENT_ALERT = 'Requiem_StealthGroupAlert'

local function valid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function factionOf(actor)
    if not actor or not NPC.objectIsInstance(actor) then return nil end
    local ok, rec = pcall(NPC.record, actor)
    if not ok or not rec then return nil end
    local faction = rec.primaryFaction
    if faction == nil or tostring(faction) == '' then return nil end
    return tostring(faction)
end

local function sameSpace(a, b)
    if not a or not b or not a.cell or not b.cell then return false end
    local ok, result = pcall(a.cell.isInSameSpace, a.cell, b)
    return ok and result == true
end

local function relay(data)
    if cfg.groupAlertEnabled == false or type(data) ~= 'table' then return end
    local source = data.source
    if not valid(source) or not NPC.objectIsInstance(source) then return end
    local radius = math.max(1.0, tonumber(cfg.groupAlertRadius) or 900.0)
    local sourceFaction = factionOf(source)
    local sent = 0

    for _, actor in ipairs(world.activeActors or {}) do
        if actor ~= source and valid(actor) and NPC.objectIsInstance(actor) and not Player.objectIsInstance(actor) and sameSpace(source, actor) then
            local distance = (actor.position - source.position):length()
            if distance <= radius then
                local targetFaction = factionOf(actor)
                local factionOk = true
                if sourceFaction then
                    factionOk = targetFaction == sourceFaction
                elseif cfg.groupAlertFactionlessOnlySameRecord == true then
                    factionOk = tostring(actor.recordId or '') == tostring(source.recordId or '')
                end
                if factionOk then
                    actor:sendEvent(EVENT_ALERT, {
                        sourceName = data.sourceName,
                        sourceRecordId = data.sourceRecordId,
                        x = data.x, y = data.y, z = data.z,
                        stateLevel = math.min(2, tonumber(data.stateLevel) or 1),
                        score = tonumber(data.score) or 16.0,
                    })
                    sent = sent + 1
                end
            end
        end
    end

    if cfg.debugLogging == true and sent > 0 then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatGroup] RELAY | source=%s [%s] radius=%.0f recipients=%d faction=%s',
            tostring(data.sourceName or source.recordId or '?'), tostring(source.recordId or ''), radius, sent, tostring(sourceFaction or 'none'))) end
    end
end

local pack=require('scripts.Requiem.predator_pack').new(core,world,types,balance,valid,sameSpace)

return {
    engineHandlers = {onLoad=pack.clear,onNewGame=pack.clear},
    eventHandlers = {
        Requiem_StealthGroupBroadcast = relay,
        Requiem_PredatorIntent = pack.intent,
    },
}
