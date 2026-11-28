-- Victim-side adapter into the existing Combat owner. No Health writes and no
-- second native attack. Short saved receipts consume each contact before rolls.
local M={}
local receipts={}
local function finite(value)
    return type(value)=='number' and value==value and value>-math.huge and value<math.huge
end
local function finitePoint(point)
    local ok,x,y,z=pcall(function()return point.x,point.y,point.z end)
    return ok and finite(x) and finite(y) and finite(z)
end
local function cfg(balance,recordId)
    return require('scripts.Requiem.creature_attack_profiles').resolve(recordId,balance)
end
local function defaultTtl(balance)
    local creatures=balance.creatures
    local predator=creatures and creatures.predatorTactics
    return predator and predator.attacks and predator.attacks.contactTtl
end
function M.save(victim,core,balance)
    local now=core.getSimulationTime()
    local current=receipts[tostring(victim.id)] or {}
    for id,item in pairs(current) do
        local ttl=item.ttl or defaultTtl(balance)
        if not finite(ttl) or now-item.time>ttl then current[id]=nil end
    end
    receipts[tostring(victim.id)]=current
    local result={}
    for id,item in pairs(current) do result[id]={serial=item.serial,time=item.time,ttl=item.ttl} end
    return result
end
function M.load(victim,data)
    local restored={}
    for id,item in pairs(type(data)=='table' and data or {}) do
        if type(id)=='string' and type(item)=='table' and finite(item.serial)
            and item.serial>=1 and item.serial%1==0 and finite(item.time)
            and (item.ttl==nil or finite(item.ttl) and item.ttl>=0) then
            restored[id]={serial=item.serial,time=item.time,ttl=item.ttl}
        end
    end
    receipts[tostring(victim.id)]=restored
end

local diseaseContact=require('scripts.Requiem.disease_contact')
function M.receive(victim,data,I,types,core,balance)
    if type(data)~='table' then return false end
    local attacker=data.attacker
    if not attacker or not attacker:isValid() or not types.Creature.objectIsInstance(attacker) then return false end
    local config=cfg(balance,attacker.recordId)
    if not config or not config.enabled or config.stationary
        or config.attacksEnabled==false and data.nativeObserved~=true then return false end
    local def=type(data.variant)=='string' and ((config.normalVariants or {})[data.variant] or config[data.variant])
    local now=core.getSimulationTime()
    if not def or type(def)~='table' or not def.group or attacker.recordId:lower()~=config.recordId
        or types.Actor.isDead(attacker) or types.Actor.isDead(victim)
        or not victim.cell or not attacker.cell or not victim.cell:isInSameSpace(attacker)
        or not finite(data.serial) or data.serial<1 or data.serial%1~=0
        or not finite(data.time) or data.time>now or now-data.time>config.contactTtl
        or not data.hitPos then return false end
    if config.contactGeometry=='surfaceGap' then
        -- The trusted actor-local owner measured this gap with opposing physics
        -- rays at Hit. Center distance or rendering boxes cannot replace it.
        if not finite(data.surfaceGap) or data.surfaceGap<0 or data.surfaceGap>config.reach then return false end
    elseif config.contactGeometry=='flightRay' then
        -- The actor-local owner has already intersected this exact victim at
        -- Hit. Validate its bounded physical ray witness, not the victim's
        -- feet/root position or either actor's later delivery-frame position.
        -- Rechecking those would reject valid low-reach flying contacts purely
        -- because of body height or movement between the two local events.
        if not finitePoint(data.rayOrigin) or not finitePoint(data.hitPos)
            or (data.hitPos-data.rayOrigin):length()>config.reach then return false end
    else
        local delta=victim.position-attacker.position
        if delta:length()>config.reach+config.receiverRangeTolerance then return false end
    end
    local current=M.save(victim,core,balance)
    local id=tostring(attacker.id)
    if current[id] and data.serial<=current[id].serial then return false end
    current[id]={serial=data.serial,time=data.time,ttl=config.contactTtl}
    receipts[tostring(victim.id)]=current
    if config.nativeDiseaseContact then diseaseContact(victim,attacker,types,core) end
    local modes=balance.combat.attackModes
    I.Combat.onHit({attacker=attacker,successful=true,requiemOwnedCreature=true,sourceType=I.Combat.ATTACK_SOURCE_TYPES.Melee,
        requiemCreatureAttackGroup=def.group,
        type=def.attackType,strength=def.power and modes.powerSyntheticStrength or modes.normalSyntheticStrength,
        damage={health=def.damage},hitPos=data.hitPos})
    return true
end
return M
