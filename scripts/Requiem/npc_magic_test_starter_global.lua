-- Morrowind Requiem v0.96z81gq NPC MAGIC PARITY TEST FIXTURE
-- One-shot runtime-only fixture proving that an NPC can own an intentionally
-- flat perk list and cast through the same Requiem profiles/cost/conjuration
-- executor as the player.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local util = require('openmw.util')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local NPC = types.NPC
local cfg = (((balance.magicCasting or {}).npc or {}).testBootstrap or {})
local elapsed = 0.0
local spawned = false
local actor = nil
local configured = false
local spawnedAt = nil
local firstSent = false
local secondSent = false
local actorReadyAt = nil
local TAG = '[Requiem:NpcMagicTest]'

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function valid(obj)
    if not obj then return false end
    local ok, result = pcall(obj.isValid, obj)
    return ok and result == true
end

local function playerObject()
    return world.players and world.players[1] or nil
end

local function neutralize(testActor)
    for _, key in ipairs({ 'fight', 'alarm', 'flee', 'hello' }) do
        local fn = Actor.stats and Actor.stats.ai and Actor.stats.ai[key]
        if type(fn) == 'function' then
            pcall(function()
                local stat = fn(testActor)
                if stat then stat.base = 0; stat.modifier = 0 end
            end)
        end
    end
    pcall(function() testActor:sendEvent('RemoveAIPackages', 'Combat') end)
    pcall(function() testActor:sendEvent('RemoveAIPackages', 'Pursue') end)
end

local function configureActor(testActor)
    local spellId = tostring(cfg.spellId or 'requiem_conj_summon_scamp')
    pcall(function() Actor.spells(testActor):add(spellId) end)
    pcall(function()
        local skill = NPC.stats.skills.conjuration(testActor)
        if skill then skill.base = math.max(0.0, number(cfg.setConjurationSkill, 100)) end
    end)
    pcall(function()
        local magicka = Actor.stats.dynamic.magicka(testActor)
        if magicka then
            local target = math.max(1.0, number(cfg.setMagicka, 1500.0))
            magicka.base = target
            magicka.current = target
        end
    end)
    neutralize(testActor)
    testActor:sendEvent('RequiemNpcPerksSet', { replace = cfg.perks or {} })
    if requiemDebugEnabled() then print(string.format('%s CONFIG | actor=%s | record=%s | spell=%s | Conjuration=%d | Magicka=%.0f | perks=%d | prerequisiteValidation=false',
        TAG, tostring(testActor.id), tostring(testActor.recordId), spellId,
        math.floor(number(cfg.setConjurationSkill, 100)), number(cfg.setMagicka, 1500.0), #(cfg.perks or {}))) end
end

local function spawnFixture()
    local player = playerObject()
    if not valid(player) or not player.cell then return false end
    local recordId = tostring(cfg.npcRecordId or 'fargoth')
    local ok, created = pcall(world.createObject, recordId, 1)
    if not ok or not created then
        if requiemDebugEnabled() then print(string.format('%s SPAWN FAILED | record=%s | error=%s', TAG, recordId, tostring(created))) end
        return false
    end
    actor = created
    pcall(actor.setSaveState, actor, false)
    local offset = player.rotation * util.vector3(number(cfg.spawnOffsetX, 300.0), number(cfg.spawnOffsetY, 120.0), 0.0)
    local okTeleport, err = pcall(function()
        actor:teleport(player.cell, player.position + offset, { onGround = true })
    end)
    if not okTeleport then
        pcall(function() actor:remove() end)
        actor = nil
        if requiemDebugEnabled() then print(string.format('%s TELEPORT FAILED | record=%s | error=%s', TAG, recordId, tostring(err))) end
        return false
    end
    spawnedAt = elapsed
    if requiemDebugEnabled() then print(string.format('%s SPAWN | actor=%s | record=%s | local-script configure pending', TAG, tostring(actor.id), recordId)) end
    return true
end

local function sendCast(mode, label)
    if not valid(actor) then return false end
    local spellId = tostring(cfg.spellId or 'requiem_conj_summon_scamp')
    local ok, err = pcall(function()
        actor:sendEvent('RequiemNpcMagicCastRequest', {
            spellId = spellId,
            mode = mode,
            source = 'debug-fixture-' .. tostring(label),
        })
    end)
    if requiemDebugEnabled() then print(string.format('%s REQUEST | actor=%s | spell=%s | mode=%s | ok=%s%s', TAG,
        tostring(actor.id), spellId, tostring(mode), tostring(ok), ok and '' or (' | error=' .. tostring(err)))) end
    return ok
end

return {
    engineHandlers = {
        onUpdate = function(dt)
            if cfg.enabled ~= true then return end
            elapsed = elapsed + math.max(0.0, number(dt, 0.0))
            if not spawned then
                if elapsed >= 0.60 then spawned = spawnFixture() end
                return
            end
            if not valid(actor) then return end
            if not configured then
                if spawnedAt and elapsed - spawnedAt >= 0.20 then
                    configureActor(actor)
                    configured = true
                    actorReadyAt = elapsed
                    if requiemDebugEnabled() then print(string.format('%s READY | actor=%s | first=quick@+%.2fs | second=empowered@+%.2fs', TAG,
                        tostring(actor.id), number(cfg.firstCastDelaySeconds, 1.25), number(cfg.secondCastDelaySeconds, 3.25))) end
                end
                return
            end
            if not actorReadyAt then return end
            local since = elapsed - actorReadyAt
            if not firstSent and since >= number(cfg.firstCastDelaySeconds, 1.25) then
                firstSent = true
                sendCast('quick', 'quick')
            end
            if not secondSent and since >= number(cfg.secondCastDelaySeconds, 3.25) then
                secondSent = true
                sendCast('empowered', 'empowered')
            end
        end,
    },
}
