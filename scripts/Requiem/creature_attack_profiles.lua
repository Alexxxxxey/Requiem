-- One exact-source resolver shared by the existing executor and Combat receiver.
-- No actor state, copied numeric balance table, inference or generated-ID fallback.
local balance=require('scripts.Requiem.balance_config')
local M={}
local caches=setmetatable({},{__mode='k'})
function M.resolve(recordId,override)
    local config=override or balance
    local creatures=config.creatures or {}
    local id=string.lower(tostring(recordId or ''))
    local predator=creatures.predatorTactics
    local hound=predator and predator.attacks
    if hound and hound.enabled==true and id==hound.recordId then return hound end
    local flying=creatures.cliffRacers
    local flightName=flying and flying.enabled==true and (flying.profilesByRecordId or {})[id]
    local flightProfile=flightName and flying.profiles and flying.profiles[flightName]
    if flightProfile and flying.attacks and flying.attacks.enabled==true then
        local cache=caches[config]
        if not cache then cache={};caches[config]=cache end
        if cache[id] then return cache[id] end
        local _,stats=require('scripts.Requiem.creature_balance_rules').animalProfile(id,config)
        if not stats then return end
        local result={}
        for key,value in pairs(flying.attacks) do result[key]=value end
        result.recordId=id;result.attacksEnabled=flightProfile.attacksEnabled
        for _,key in ipairs(result.normalVariants or {}) do
            local def={}
            for field,value in pairs(flying.attacks[key]) do def[field]=value end
            def.damage=stats.damage;result[key]=def
        end
        cache[id]=result
        return result
    end
    local small=creatures.smallAnimals
    if not small or small.enabled~=true or not small.bites or small.bites.enabled~=true then return end
    local name=(small.profilesByRecordId or {})[id]
    local profile=name and small.profiles[name]
    if not profile or not profile.biteReach then return end
    local cache=caches[config]
    if not cache then cache={};caches[config]=cache end
    if cache[id] then return cache[id] end
    local _,stats=require('scripts.Requiem.creature_balance_rules').animalProfile(id,config)
    if not stats then return end
    local result={}
    for key,value in pairs(small.bites) do result[key]=value end
    result.recordId=id;result.attacksEnabled=profile.attacksEnabled
    result.nativeApproachGap=profile.nativeApproachGap
    result.nativeStartGap=profile.nativeStartGap
    result.nativeStandOff=profile.nativeStandOff
    result.closeStepSeconds=profile.closeStepSeconds
    result.recoveryTactic=profile.recoveryTactic
    result.nativeAI=profile.nativeAI
    for _,key in ipairs({'contactGeometry','contactHeight','contactForward','scaleContactHeight','horizontalContact','rayAnglesDegrees',
        'nativeFlightApproach','navigation'}) do
        if profile[key]~=nil then result[key]=profile[key] end
    end
    -- OpenMW self.scale is reference scale; native CREA XSCL is separate.
    if result.scaleContactHeight then
        result.contactHeight=result.contactHeight*(profile.nativeScale or 1)
        result.contactForward=(result.contactForward or 0)*(profile.nativeScale or 1)
    end
    result.stationary=profile.behavior=='stationary'
    result.reach=profile.biteReach
    if not profile.nativeAI then result.startGap=result.reach*small.bites.startGapMultiplier end
    for _,key in ipairs(result.normalVariants) do
        local def={}
        for field,value in pairs(small.bites[key]) do def[field]=value end
        def.damage=stats.damage;result[key]=def
    end
    cache[id]=result
    return result
end
-- Native success must be suppressed before native disease/block/shield side
-- effects. The shared Hit-key executor supplies the sole permitted contact.
function M.ownsNativeContact(actor,types,override)
    if not actor or not types.Creature or not types.Creature.objectIsInstance
        or not types.Creature.objectIsInstance(actor) then return false end
    local config=M.resolve(actor.recordId,override)
    if not config or (config.contactGeometry~='surfaceGap' and config.contactGeometry~='flightRay') then return false end
    local Actor=types.Actor
    local slot=Actor.EQUIPMENT_SLOT and Actor.EQUIPMENT_SLOT.CarriedRight
    if slot and Actor.getEquipment and Actor.getEquipment(actor,slot) then return false end
    return true
end
return M
