-- Native statuses and quest permissions shared by PLAYER/NPC cast providers.
-- Item casting keeps its payment/identity authority and Silence exemption;
-- an active quest's magic prohibition also covers scrolls and enchantments.
local types=require('openmw.types')
local I=require('openmw.interfaces')
local duels=require('scripts.Requiem.quest_duel_rules')
local M={}
local function itemSource(source)
    return type(source)=='table' and (source.kind=='scroll' or source.kind=='enchantedItem')
end
function M.isSilenced(actor)
    local ok,effect=pcall(function()
        return types.Actor.activeEffects(actor):getEffect('silence')
    end)
    return ok and effect~=nil and (tonumber(effect.magnitude) or 0)>0
end
function M.blocksSpell(actor,castSource)
    if M.blocksMagic(actor) then return true end
    if itemSource(castSource) then return false end
    return M.isSilenced(actor)
end
-- Quest rules apply to every magical source, unlike Silence's item exception.
-- Keep polling/previews pure; only a real player intent reports a violation.
function M.blocksMagic(actor)
    if not duels.permission(actor,'magic') then return true end
    local control=I.RequiemIllusionControl
    return actor and actor.type and actor.type==types.Player and control~=nil
        and control.isControlled~=nil and control.isControlled() or false
end
function M.magicAttempt(actor)
    if duels.permission(actor,'magic') then return not M.blocksMagic(actor) end
    duels.reportViolation(actor,'magic')
    return false
end
function M.castTimeMultiplier(actor,castSource)
    if itemSource(castSource) then return 1 end
    local function magnitude(value)
        value=tonumber(value)
        if not value or value~=value or value==math.huge or value==-math.huge then return 0 end
        return math.max(0,value)
    end
    local ok,effect=pcall(function()
        return types.Actor.activeEffects(actor):getEffect('sound')
    end)
    local native=ok and effect and magnitude(effect.magnitude) or 0
    local owned=0
    local control=I.RequiemIllusionControl
    if control and type(control.getSoundPenalty)=='function' then
        local success,value=pcall(control.getSoundPenalty)
        if success then owned=magnitude(value) end
    end
    -- Foreign native Sound and our inert owned marker describe one impairment;
    -- freeze the stronger value in the preparation owner, never stack both.
    local penaltyId=require('scripts.Requiem.balance_config').pureBonuses.effects.spellPreparationPenalty.id
    local okPenalty,penalty=pcall(function()
        return types.Actor.activeEffects(actor):getEffect(penaltyId)
    end)
    local itemPenalty=okPenalty and penalty and magnitude(penalty.magnitude) or 0
    -- The worn drawback is independent of hostile Sound. Both affect only
    -- ordinary preparation; authenticated item/scroll sources returned above.
    return 1+(math.max(native,owned)+itemPenalty)/100
end
return M
