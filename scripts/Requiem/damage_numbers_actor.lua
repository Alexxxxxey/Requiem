---@omw-context local
-- TEST-only actual Health-change sampler for NPCs and creatures. Sample the
-- stat after OpenMW applies damage or healing; requested amounts are not final.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local print = require('scripts.Requiem.debug_log').print
local cfg = require('scripts.Requiem.balance_config_damage_numbers')
if not cfg or cfg.enabled ~= true then return {} end
local samplerFactory=require('scripts.Requiem.health_number_sampler')

local diagnostics = 0
local sampler

local function sample()
    local stat = types.Actor.stats.dynamic.health(self)
    if not stat then return nil, nil end
    return tonumber(stat.current), (tonumber(stat.base) or 0) + (tonumber(stat.modifier) or 0)
end

local function reset()
    local health,maximum=sample()
    sampler.reset(health,maximum)
end

sampler=samplerFactory.new(cfg,function(kind,amount)
    if cfg.debugLogging and diagnostics < 3 then
        diagnostics = diagnostics + 1
        print(string.format('[Requiem:DamageNumbers] ACTOR_SEND | target=%s | kind=%s | amount=%.2f',
            tostring(self.object.recordId),kind,amount))
    end
    core.sendGlobalEvent('RequiemDamageNumber', {target=self.object,kind=kind,amount=amount})
end)

local function onUpdate(dt)
    if not types.Actor.isInActorsProcessingRange(self) and not types.Actor.isDead(self) then
        reset()
        return
    end
    local health, maximum = sample()
    if health == nil then return end
    sampler.update(health,maximum,dt,types.Actor.isDead(self))
end

return {engineHandlers={onInit=reset,onLoad=reset,onUpdate=onUpdate}}
