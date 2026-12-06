local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local AnimationController = require('openmw.interfaces').AnimationController
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local maintainHealth = require('scripts.rqperf.health')

local stages = {'warmup', 'idle', 'normal', 'crowdWarmup', 'crowd', 'crowdSwing', 'done'}
local marks = {0, 6, 14, 22, 25, 33, 41}
local start, stage = nil, 0
local samples, hits, overBudget = {}, 0, 0
local equipped = false

AnimationController.addTextKeyHandler('', function(group, key)
    if group == 'weapononehand' and
        (key:match('chop hit$') or key:match('slash hit$') or key:match('thrust hit$')) then
        hits = hits + 1
    end
end)

input.bindAction('Use', async:callback(function(_, previous)
    if stages[stage] == 'normal' or stages[stage] == 'crowdSwing' then
        return (core.getRealTime() - start - marks[stage]) % 1 < 0.17
    end
    return previous
end), {})

local function report()
    local count = #samples
    if count == 0 then return end
    table.sort(samples)
    local total = 0
    for _, seconds in ipairs(samples) do total = total + seconds end
    local function quantile(p) return samples[math.ceil(count * p)] * 1000 end
    print(string.format('RQFRAME summary %s n=%d avgfps=%.1f p50ms=%.3f p95ms=%.3f p99ms=%.3f maxms=%.3f total=%.2f hits=%d over=%d',
        stages[stage], count, count / total, quantile(.50), quantile(.95), quantile(.99), quantile(1),
        total, hits, overBudget))
end

local function onFrame()
    if core.isWorldPaused() or not self.cell then return end
    if not self.cell.isExterior then
        print('RQFRAME invalid expected an exterior save')
        core.quit()
        return
    end
    local now = core.getRealTime()
    if not start then
        start = now
        core.sendGlobalEvent('RqPerf', 'equip')
    end
    local elapsed = now - start
    maintainHealth(self)
    if not equipped and elapsed > 1 then
        local sword = Actor.inventory(self):find('iron longsword')
        if sword then
            local slots = Actor.getEquipment(self)
            slots[Actor.EQUIPMENT_SLOT.CarriedRight] = sword
            slots[Actor.EQUIPMENT_SLOT.CarriedLeft] = nil
            Actor.setEquipment(self, slots)
            Actor.setStance(self, Actor.STANCE.Weapon)
            equipped = true
        end
    end

    local nextStage = 1
    for index = 2, #marks do
        if elapsed >= marks[index] then nextStage = index end
    end
    if nextStage ~= stage then
        report()
        stage, samples, hits, overBudget = nextStage, {}, 0, 0
        print(string.format('RQFRAME phase %s time=%.4f cell=%s actors=%d camera=%s stance=%s',
            stages[stage], now, tostring(self.cell.name), #nearby.actors, tostring(camera.getMode()),
            tostring(Actor.getStance(self))))
        if stages[stage] == 'crowdWarmup' then core.sendGlobalEvent('RqPerf', 'foes') end
        if stages[stage] == 'done' then core.quit() end
    else
        local duration = core.getRealFrameDuration()
        samples[#samples + 1] = duration
        if duration > 1 / 60 then overBudget = overBudget + 1 end
    end
end

return {engineHandlers={onFrame=onFrame}}
