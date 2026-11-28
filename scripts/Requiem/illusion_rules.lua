-- Shared maintained Illusion power and upkeep preview, used by gameplay/UI.
local types=require('openmw.types')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local M={}
local function number(value,fallback)
    value=tonumber(value)
    if not value or value~=value or value==math.huge or value==-math.huge then return fallback or 0 end
    return value
end
function M.definition(id)
    return balance.illusion.enabled and balance.illusion.spells[id] or nil
end
function M.power(id,empowered)
    local def=M.definition(id)
    return def and math.max(0,math.floor(number(empowered and def.canEmpower~=false and def.empoweredMagnitude
        or def.normalMagnitude)+.5)) or nil
end
function M.baseSkill(actor)
    if actor and actor.type and actor.type==types.Creature then return types.Creature.record(actor).magicSkill end
    local ok,stat=pcall(function()return types.NPC.stats.skills.illusion(actor)end)
    return ok and stat and math.max(0,number(stat.base)) or 0
end
local function owns(check,id)
    if type(check)=='boolean' then return check end
    if type(check)~='function' then
        local api=I.RequiemActorPerks or I.RequiemPerks
        check=api and api.isActive
    end
    if type(check)~='function' then return false end
    local ok,value=pcall(check,id)
    return ok and value==true
end
function M.preview(actor,id,empowered,hasPerk)
    local def=M.definition(id)
    if not def then return nil end
    local available=def.canEmpower~=false and owns(hasPerk,def.requiredEmpowerPerk)
    local familyAvailable=def.familyPerkKey
        and owns(hasPerk,'requiem.illusion.'..def.familyPerkKey)
    local familyMultiplier=1
    if familyAvailable then
        local cfg=balance.perks.illusion[def.familyPerkKey] or {}
        local cap=math.max(1,number(cfg.scalingSkillCap,100))
        local skill=math.min(cap,M.baseSkill(actor))
        familyMultiplier=math.max(0,1-number(cfg.upkeepReductionAtSkill100)*skill/cap)
    end
    local rate=number(def.baseUpkeepPerSecond)
        *(empowered and def.canEmpower~=false and number(def.empoweredUpkeepMultiplier,1) or 1)
    -- Shared definition/base-skill math is also used by GLOBAL hit and Ward
    -- routing. Cost rules require openmw.self and belong only to this local
    -- maintained-upkeep preview; never load them while importing the module.
    local costs=require('scripts.Requiem.magic_cost_rules')
    local commonRate=costs.getChannelCost(id,rate)
    return {magnitude=M.power(id,empowered),
        upkeep=commonRate and commonRate*familyMultiplier or nil,
        familyMultiplier=familyMultiplier,empoweredAvailable=available}
end
return M
