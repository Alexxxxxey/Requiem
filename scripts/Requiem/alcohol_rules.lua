local cfg = require('scripts.Requiem.balance_config').alcohol
local rules = {}

function rules.severeThreshold(baseEndurance)
    return cfg.severeThresholdBase + math.max(0, baseEndurance)
end

function rules.maxLevel(threshold)
    return threshold * cfg.maxLevelToSevereRatio
end

function rules.stage(level, threshold)
    if level >= threshold then return 'severe' end
    if level >= threshold * cfg.stages.strong.severeThresholdFraction then return 'strong' end
    if level >= threshold * cfg.stages.drunk.severeThresholdFraction then return 'drunk' end
    if level >= cfg.stages.light.minLevel then return 'light' end
    return 'sober'
end

function rules.roundTimer(seconds)
    local step = cfg.activeEffectTimerStepSeconds
    return math.ceil(seconds / step) * step
end

rules.maxTimerSeconds = rules.roundTimer(
    rules.maxLevel(rules.severeThreshold(cfg.timerRecordMaxBaseEndurance)) / cfg.decayPerSecond)

function rules.timerId(stage, seconds)
    return string.format('rq_itx_%s_%04d', stage, seconds)
end

return rules
