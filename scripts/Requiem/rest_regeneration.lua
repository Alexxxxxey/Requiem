-- Convert OpenMW 0.51's completed Wait/Rest hours to the same simulation
-- seconds and passive rates as standing still. The engine restores stats
-- before ticking active spells each hour (MWMechanics::Actors::rest).
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local knockout = require('scripts.Requiem.native_knockout')
local Actor = types.Actor
local HOUR = 3600
local resources = {'health', 'magicka', 'fatigue'}
local effectKeys = {stuntedmagicka='stuntedmagicka'}
for _, key in ipairs({'healthRegeneration', 'healthRegenerationPenalty', 'magickaRegeneration',
        'fatigueRegeneration', 'fatigueRegenerationPenalty'}) do
    effectKeys[balance.pureBonuses.effects[key].id] = key
end
for _, key in ipairs({'fatigueRegeneration', 'fatigueRegenerationPenalty'}) do
    for _, id in ipairs(require('scripts.Requiem.timed_self_buff').effectAliases(key)) do
        effectKeys[id] = key
    end
end

local function sleepFatiguePerHour(endurance)
    local load = Actor.getEncumbrance(self)
    local capacity = Actor.getCapacity(self)
    local fraction = load == 0 and 0 or (capacity > 0 and math.min(1, load / capacity) or 1)
    return HOUR * (core.getGMST('fFatigueReturnBase') + core.getGMST('fFatigueReturnMult') * (1 - fraction))
        * core.getGMST('fEndFatigueMult') * endurance
end

-- Build the rate changes before the native skip expires the effects. This also
-- covers several completed hours delivered together in one rendering frame.
local function ratePhases(sleeping)
    local changes, flat = {}, {health=0, magicka=0, fatigue=0}
    local stuntedUntil = 0
    local combat = I.RequiemResourceRegen.getBreakdown()
    local drugOwner=I.RequiemPotionPriority
    local drug=drugOwner and drugOwner.getSkoomaState and drugOwner.getSkoomaState()
    local drugPenalty=drug and drug.penaltyPercent or 0
    for _,change in ipairs(require('scripts.Requiem.skooma_rules').transitions(drug))do
        changes[#changes+1]={at=change.at,drugPenalty=change.lethargy and drug.lethargyPenaltyPercent or 0}
    end
    if combat.combatHoldRemaining > 0 and not combat.threatCombat and not combat.engineCombat then
        changes[#changes + 1] = {at=combat.combatHoldRemaining, multiplier=combat.outOfCombatMultiplier}
    end
    for _, spell in pairs(Actor.activeSpells(self)) do
        for _, effect in ipairs(spell.effects) do
            local id = effect.id
            local key = effectKeys[id]
            local amount = effect.magnitudeThisFrame or 0
            local left = effect.durationLeft
            if id == 'stuntedmagicka' then
                stuntedUntil = math.max(stuntedUntil, left or math.huge)
                amount = 1
            elseif id == 'fortifyattribute' or id == 'drainattribute' or id == 'absorbattribute' then
                key = effect.affectedAttribute
                if key ~= 'endurance' and key ~= 'intelligence' and key ~= 'willpower' then key = nil end
                if id ~= 'fortifyattribute' then amount = -amount end
            elseif id == 'restorehealth' or id == 'restoremagicka' or id == 'restorefatigue' then
                key = id:sub(8)
                flat[key] = flat[key] + amount
            end
            if key and left then
                changes[#changes + 1] = {at=math.max(0, left), key=key, amount=amount}
            end
        end
    end
    table.sort(changes, function(a, b) return a.at < b.at end)
    local expired, phases = {}, {}
    local multiplier
    local function addPhase(at)
        local endurance = math.max(0, Actor.stats.attributes.endurance(self).modified - (expired.endurance or 0))
        local intelligence = math.max(0, Actor.stats.attributes.intelligence(self).modified - (expired.intelligence or 0))
        local hp = I.RequiemHealthRegen.getBreakdown(expired)
        local context={resting=true,skoomaPenaltyPercent=drugPenalty}
        local mp = I.RequiemMagickaRegen.getBreakdown(expired, multiplier, context)
        phases[#phases + 1] = {at=at, percent={
            health=hp.finalPercentPerSecond, magicka=mp.finalPercentPerSecond,
            fatigue=I.RequiemDerivedAttributes.getFatigueRegeneration(expired, multiplier,context).finalPercentPerSecond,
        }, flat={health=flat.health, magicka=flat.magicka, fatigue=flat.fatigue}, native={
            health=sleeping and 0.1 * endurance or 0,
            magicka=sleeping and core.getGMST('fRestMagicMult') * intelligence or 0,
            fatigue=sleepFatiguePerHour(endurance),
        }}
    end
    addPhase(0)
    for i, change in ipairs(changes) do
        local key = change.key
        if change.drugPenalty~=nil then drugPenalty=change.drugPenalty
        elseif change.multiplier then multiplier = change.multiplier
        elseif flat[key] then flat[key] = math.max(0, flat[key] - change.amount)
        else expired[key] = (expired[key] or 0) + change.amount end
        if not changes[i+1] or changes[i+1].at ~= change.at then addPhase(change.at) end
    end
    return phases, stuntedUntil
end

local function cappedGain(current, amount, maximum)
    return current + math.min(math.max(0, maximum - current), amount)
end

local function capture(state)
    for _, id in ipairs(resources) do
        local stat = Actor.stats.dynamic[id](self)
        state[id] = {raw=stat.current, base=stat.base, maximum=math.max(0, stat.base + stat.modifier)}
    end
    state.offset = knockout.isActive() and knockout.snapshot().offset or 0
end

local M = {}

function M.begin(target)
    if not self.cell or Actor.isDead(self) then return nil end
    local sleeping = target ~= nil or (not self.cell:hasTag('NoSleep') and not types.NPC.isWerewolf(self))
    local phases, stuntedUntil = ratePhases(sleeping)
    local state = {phases=phases, phase=1, elapsed=0, stuntedUntil=stuntedUntil,
        gameTime=core.getGameTime(), simTime=core.getSimulationTime()}
    capture(state)
    return state
end

function M.advance(state)
    local gameTime, simTime = core.getGameTime(), core.getSimulationTime()
    local scale = core.getGameTimeScale()
    local skipped = gameTime - state.gameTime - (simTime - state.simTime) * scale
    state.gameTime, state.simTime = gameTime, simTime
    local hours = math.floor(skipped / HOUR + 0.5) -- native steps are whole hours
    if hours <= 0 or Actor.isDead(self) then return end
    local secondsPerHour = HOUR / (scale > 0 and scale or 1)
    local native, desired = {}, {}
    for _, id in ipairs(resources) do native[id], desired[id] = state[id].raw, state[id].raw end
    desired.fatigue = desired.fatigue + state.offset
    for _ = 1, hours do
        local stop = state.elapsed + secondsPerHour
        while state.phases[state.phase+1] and state.phases[state.phase+1].at <= state.elapsed do
            state.phase = state.phase + 1
        end
        local rates = state.phases[state.phase].native
        -- Native sleep can restore Magicka for the part of the hour after a
        -- temporary Stunted Magicka expires. Waiting only restores Fatigue.
        local available = math.max(0, stop - math.max(state.elapsed, state.stuntedUntil)) / secondsPerHour
        native.health = cappedGain(native.health, rates.health, state.health.maximum)
        native.magicka = cappedGain(native.magicka, rates.magicka * available, state.magicka.maximum)
        if native.fatigue < state.fatigue.base then
            native.fatigue = cappedGain(native.fatigue, rates.fatigue, state.fatigue.maximum)
        end
        while state.elapsed < stop do
            local phase = state.phases[state.phase]
            local following = state.phases[state.phase+1]
            local finish = math.min(stop, following and following.at or stop)
            local dt = finish - state.elapsed
            for _, id in ipairs(resources) do
                local maximum = state[id].maximum
                local flat = phase.flat[id] * dt
                native[id] = cappedGain(native[id], flat, maximum)
                desired[id] = cappedGain(desired[id], flat + maximum * phase.percent[id] / 100 * dt, maximum)
            end
            state.elapsed = finish
            if following and finish == following.at then state.phase = state.phase + 1 end
        end
    end
    for _, id in ipairs(resources) do
        local stat = Actor.stats.dynamic[id](self)
        -- Replace just the modeled gain. Carry through other observed changes
        -- (e.g. poison or loss of Fortify Health) and respect the live cap.
        local residual = stat.current - native[id]
        local result = desired[id] + residual
        if desired[id] > state[id].raw + (id == 'fatigue' and state.offset or 0) then
            result = math.min(result, math.max(stat.current, stat.base + stat.modifier))
        end
        if id == 'fatigue' and knockout.isActive() then knockout.setVirtualCurrent(result)
        elseif result ~= stat.current then stat.current = result end
    end
    capture(state)
    return hours * secondsPerHour
end

return M
