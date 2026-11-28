-- Shared eligibility and Health application for ordinary Restoration healing.
-- The Detection classifier is the project's authoritative living/undead/
-- daedra/construct category resolver, including active player vampirism.
local types=require('openmw.types')
local classifier=require('scripts.Requiem.detection_actor')
-- Ordinary eligibility/healing and an inactive Aura do not use Respite balance.
-- Each script sandbox materializes that existing value on its first Respite use.
local respiteRatio
local function staminaToHealingRatio()
    if respiteRatio==nil then
        respiteRatio=require('scripts.Requiem.balance_config').restorationPerks.respite.staminaToHealingRatio
    end
    return respiteRatio
end
local M={}

function M.category(actor)
    return classifier.classify(actor)
end

function M.canReceiveHealing(actor)
    return M.category(actor)=='living'
end

function M.restore(actor,amount)
    amount=math.max(0,tonumber(amount) or 0)
    if amount==0 or not M.canReceiveHealing(actor) then return 0 end
    local health=types.Actor.stats.dynamic.health(actor)
    if not health then return 0 end
    local current=math.max(0,tonumber(health.current) or 0)
    local maximum=math.max(0,(tonumber(health.base) or 0)+(tonumber(health.modifier) or 0))
    if current<=0 or current>=maximum then return 0 end
    local restored=math.min(amount,maximum-current)
    health.current=current+restored
    return restored
end

function M.restoreStamina(actor,amount)
    amount=math.max(0,tonumber(amount) or 0)
    if amount==0 or not M.canReceiveHealing(actor) then return 0 end
    local health=types.Actor.stats.dynamic.health(actor)
    if not health or (tonumber(health.current) or 0)<=0 then return 0 end
    local stamina=types.Actor.stats.dynamic.fatigue(actor)
    if not stamina then return 0 end
    local current=math.max(0,tonumber(stamina.current) or 0)
    local maximum=math.max(0,(tonumber(stamina.base) or 0)+(tonumber(stamina.modifier) or 0))
    local restored=math.min(amount,math.max(0,maximum-current))
    if restored>0 then stamina.current=current+restored end
    return restored
end

function M.apply(actor,finalHealingMagnitude,respiteEnabled)
    local amount=math.max(0,tonumber(finalHealingMagnitude) or 0)
    local health=M.restore(actor,amount)
    local stamina=respiteEnabled and M.restoreStamina(actor,amount*staminaToHealingRatio()) or 0
    return health,stamina
end

return M
