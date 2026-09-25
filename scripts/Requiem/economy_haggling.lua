-- Morrowind Requiem v0.92n deterministic manual haggling math.
-- Pure Lua module: no OpenMW API dependencies, so the negotiation model can be
-- validated outside the game.

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function roundInt(value)
    if value >= 0 then return math.floor(value + 0.5) end
    return math.ceil(value - 0.5)
end

function M.dispositionNorm(disposition, neutral)
    disposition = clamp(number(disposition, 50.0), 0.0, 100.0)
    neutral = clamp(number(neutral, 50.0), 1.0, 99.0)
    if disposition >= neutral then
        return (disposition - neutral) / math.max(1.0, 100.0 - neutral)
    end
    return (disposition - neutral) / math.max(1.0, neutral)
end

function M.concessionLimit(speechcraft, disposition, irritation, cfg)
    cfg = cfg or {}
    speechcraft = clamp(number(speechcraft, 0.0), 0.0, 100.0)
    irritation = math.max(0.0, number(irritation, 0.0))

    local skillMax = clamp(number(cfg.manualMaxConcession, 0.10), 0.0, 0.50)
    local dispMax = clamp(number(cfg.manualDispositionConcession, 0.025), 0.0, 0.25)
    local irritationPenalty = clamp(number(cfg.irritationConcessionPenalty, 0.01), 0.0, 0.25)
    local absoluteMax = clamp(number(cfg.manualAbsoluteMaxConcession, 0.125), 0.0, 0.75)

    local dispNorm = M.dispositionNorm(disposition, cfg.dispositionNeutral)
    local limit = (speechcraft / 100.0) * skillMax + dispNorm * dispMax - irritation * irritationPenalty
    return clamp(limit, 0.0, absoluteMax)
end

function M.dealScale(merchantOffer, details, cfg)
    cfg = cfg or {}
    details = details or {}
    local gross = math.max(0.0, number(details.buyCost, 0.0) + number(details.sellGain, 0.0))
    local mixedFloor = clamp(number(cfg.mixedDealScaleFloor, 0.25), 0.0, 1.0)
    return math.max(1.0, math.abs(number(merchantOffer, 0.0)), gross * mixedFloor)
end

-- A higher numeric balance always favors the player in Inventory Extender:
-- buying: -800 -> -760 means the player pays less;
-- selling: +300 -> +330 means the player receives more.
function M.evaluate(merchantOffer, playerOffer, details, speechcraft, disposition, haggling, locked, irritation, cfg)
    cfg = cfg or {}
    merchantOffer = roundInt(number(merchantOffer, 0.0))
    playerOffer = roundInt(number(playerOffer, merchantOffer))

    local advantage = playerOffer - merchantOffer
    local scale = M.dealScale(merchantOffer, details, cfg)
    local overreach = advantage > 0 and (advantage / scale) or 0.0
    local limit = haggling and M.concessionLimit(speechcraft, disposition, irritation, cfg) or 0.0

    local result = {
        merchantOffer = merchantOffer,
        playerOffer = playerOffer,
        advantage = advantage,
        dealScale = scale,
        overreach = overreach,
        limit = limit,
        counterOffer = merchantOffer,
        dispositionPenalty = 0,
        irritationAdd = 0,
        lockHours = 0,
    }

    -- Equal or worse-for-player terms are always acceptable.
    if advantage <= 0 then
        result.outcome = 'accept'
        return result
    end

    if locked then
        result.outcome = 'locked'
        return result
    end

    if not haggling then
        result.outcome = 'requires_perk'
        return result
    end

    if overreach <= limit + 1e-9 then
        result.outcome = 'accept'
        return result
    end

    local counterMargin = clamp(number(cfg.counterMargin, 0.02), 0.0, 0.50)
    local rejectMargin = math.max(counterMargin, clamp(number(cfg.rejectMargin, 0.06), 0.0, 0.75))
    local rudeMargin = math.max(rejectMargin, clamp(number(cfg.rudeMargin, 0.12), 0.0, 1.00))

    local concessionGold = math.max(0, math.floor(scale * limit + 1e-7))
    result.counterOffer = merchantOffer + concessionGold

    if overreach <= limit + counterMargin + 1e-9 then
        result.outcome = 'counter'
        return result
    end

    if overreach <= limit + rejectMargin + 1e-9 then
        result.outcome = 'reject'
        return result
    end

    if overreach <= limit + rudeMargin + 1e-9 then
        result.outcome = 'rude'
        result.dispositionPenalty = math.max(0, math.floor(number(cfg.rudeDispositionPenalty, 5) + 0.5))
        result.irritationAdd = math.max(0, math.floor(number(cfg.rudeIrritationAdd, 1) + 0.5))
        return result
    end

    result.outcome = 'insult'
    result.dispositionPenalty = math.max(0, math.floor(number(cfg.insultDispositionPenalty, 12) + 0.5))
    result.irritationAdd = math.max(0, math.floor(number(cfg.insultIrritationAdd, 3) + 0.5))
    result.lockHours = math.max(0.0, number(cfg.insultLockHours, 24.0))
    return result
end

return M
