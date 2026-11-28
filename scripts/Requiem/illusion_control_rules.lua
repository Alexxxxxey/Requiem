-- Shared control eligibility and frozen power; no native defense roll.
local types=require('openmw.types')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local classification=require('scripts.Requiem.detection_actor')
local maintained=require('scripts.Requiem.illusion_rules')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local M={}
local function number(v,fallback)
    v=tonumber(v)
    if not v or v~=v or v==math.huge or v==-math.huge then return fallback or 0 end
    return v
end
function M.definition(id)
    return balance.illusion.enabled and balance.illusion.controls[id] or nil
end
function M.eligible(target,caster,def)
    if not target then return false,'invalid-target' end
    local ref=target.object or target
    if ref.isValid and not ref:isValid() then return false,'invalid-target' end
    if not types.Actor.objectIsInstance(target) then return false,'not-actor' end
    if target==caster or ref==(caster and (caster.object or caster)) then return false,'self-target' end
    if types.Player.objectIsInstance(target) and (not caster or types.Player.objectIsInstance(caster)) then return false,'self-target' end
    if def and def.excludesPlayer and types.Player.objectIsInstance(target) then return false,'ineligible-category' end
    if def and def.npcOnly and not types.NPC.objectIsInstance(target) then return false,'ineligible-category' end
    if types.Actor.isDead(target) then return false,'dead-target' end
    if classification.classify(target)~='living' then return false,'ineligible-category' end
    return true
end
M.eligibility=M.eligible
function M.isCrimeControl(def)
    return def~=nil and (def.kind=='fear' or def.kind=='frenzy' or def.kind=='sleep' or def.kind=='nightmare' or def.kind=='silence' or def.kind=='sound' or def.kind=='blind')
end
function M.maxDuration(def)
    if type(def)=='string' then def=M.definition(def) end
    return def and math.max(0,number(def.maxDurationSeconds or def.durationSeconds)) or 0
end
function M.ownerSlot(def)return def and def.slot or 'control'end
function M.targetLevel(target)
    local ok,stat=pcall(types.Actor.stats.level,target)
    return ok and stat and math.max(1,number(stat.current or stat.base,1)) or 1
end
local function owns(check,id)
    if type(check)=='boolean' then return check end
    if type(check)~='function' then
        local api=I.RequiemActorPerks or I.RequiemPerks
        check=api and api.isActive
    end
    if type(check)~='function' then return false end
    local ok,result=pcall(check,id)
    return ok and result==true
end
function M.preview(caster,id,empowered,check,castSource)
    local def=M.definition(id)
    if not def then return nil end
    local fromScroll=castSource~=nil
    if fromScroll and (type(scrollRules.illusionDefinition)~='function'
        or not scrollRules.illusionDefinition(id,castSource)) then return nil end
    local available=owns(check,def.requiredEmpowerPerk)
    local multiplier=1
    if available and def.fixedPower~=true then
        local family=balance.perks.illusion[def.familyPerkKey]
        local cap=math.max(1,number(family.scalingSkillCap,100))
        local bonus=def.durationScaling and family.durationBonusAtSkill100 or nil
        local skill=fromScroll and scrollRules.skillValue(id,castSource) or maintained.baseSkill(caster)
        multiplier=1+math.min(cap,skill)/cap*number(bonus,family.powerBonusAtSkill100)
    end
    local empoweredActive=not fromScroll and empowered and available
    local powerMultiplier=def.durationScaling and 1 or multiplier
    local durationMultiplier=def.durationScaling and multiplier or 1
    return {power=number(def.basePower)*powerMultiplier*(empoweredActive
            and not def.durationScaling and number(def.empoweredPowerMultiplier,1) or 1),
        familyMultiplier=multiplier,empoweredAvailable=not fromScroll and available,
        familyPerkAvailable=available,
        durationSeconds=math.min(M.maxDuration(def),number(def.durationSeconds)*durationMultiplier
            *(empoweredActive and def.durationScaling and number(def.empoweredDurationMultiplier,1) or 1)),
        xpPerSecond=fromScroll and 0 or number(def.xpPerSecond),
        wardPower=number(def.wardPower)*(empoweredActive and number(def.empoweredCostMultiplier,1) or 1)}
end
function M.effectivePower(target,power)
    local effects=types.Actor.activeEffects(target)
    local resistance=effects and effects:getEffect('resistmagicka')
    local weakness=effects and effects:getEffect('weaknesstomagicka')
    -- Same additive weakness/resistance semantics as owned elemental hits.
    -- Willpower's MR contribution is already in the aggregate; never add it again.
    local reduction=math.min(100,number(resistance and resistance.magnitude)
        -number(weakness and weakness.magnitude))
    return math.max(0,number(power)*(1-reduction/100))
end
return M
