---@omw-context local
-- Morrowind Requiem v0.96z81gp
-- Owner-safety guard, one-time local summon stats and an equipment bridge for
-- reviewed Daedra warriors. Ordinary creatures are inert until an explicit
-- owner/equipment event; only pending equipment gets a bounded confirmation.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local equipmentCfg = balance.creatures.humanoidEquipment

local Actor = types.Actor
local AI = I.AI

local owner = nil
local instanceId = nil
local bound = false
local guardAccum = 0.0
local followAccum = 0.0
local pendingEquipment = nil
local statsInitialized = false
local statsInitializationFailed = false
local statsFailurePending = false

local function valid(object)
    return object ~= nil and object.isValid and object:isValid()
end

local function sameObject(a, b)
    if not valid(a) or not valid(b) then return false end
    if a == b then return true end
    return a.id ~= nil and b.id ~= nil and a.id == b.id
end

local function neutralizeAggression()
    if not bound then return end
    for _, key in ipairs({ 'fight', 'alarm', 'flee', 'hello' }) do
        local fn = Actor.stats and Actor.stats.ai and Actor.stats.ai[key]
        if type(fn) == 'function' then
            pcall(function()
                local stat = fn(self)
                if stat then
                    stat.base = 0
                    stat.modifier = 0
                end
            end)
        end
    end
end

local function removeOwnerHostility()
    if not bound or not valid(owner) or not AI or not AI.filterPackages then return false end
    local removed = false
    pcall(AI.filterPackages, function(package)
        local packageType = tostring(package and package.type or '')
        if (packageType == 'Combat' or packageType == 'Pursue')
            and package and sameObject(package.target, owner) then
            removed = true
            return false
        end
        return true
    end)
    if removed then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SummonAI] OWNER HOSTILITY REMOVED | instance=%s | actor=%s | owner=%s',
            tostring(instanceId or '?'), tostring(self.id), tostring(owner.id)
        )) end
    end
    return removed
end

local function hasOwnerFollow()
    if not bound or not valid(owner) or not AI or not AI.forEachPackage then return false end
    local found = false
    pcall(AI.forEachPackage, function(package)
        if tostring(package and package.type or '') == 'Follow'
            and package and sameObject(package.target, owner) then
            found = true
        end
    end)
    return found
end

local function ensureOwnerFollow()
    if not bound or not valid(owner) or not AI or not AI.startPackage then return false end
    if hasOwnerFollow() then return true end
    local ok, err = pcall(AI.startPackage, {
        type = 'Follow',
        target = owner,
        isRepeat = true,
        cancelOther = false,
    })
    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SummonAI] FOLLOW FAILED | instance=%s | actor=%s | error=%s',
            tostring(instanceId or '?'), tostring(self.id), tostring(err)
        )) end
    end
    return ok
end

local function initializeStats(data)
    if statsInitializationFailed then return false end
    if statsInitialized or data==nil then return true end
    local ok,err=pcall(function()
        assert(type(data)=='table','invalid-initial-stats')
        local catalog=require('scripts.Requiem.spell_catalog')
        local meta=catalog.get(data.spellId)
        assert(meta and meta.implemented~=false and catalog.hasTag(meta,'summon'),'not-curated-summon')
        local tier=tostring(data.variantTier or '')
        local daedraCfg=(balance.creatures or {}).daedraBalance or {}
        local family=daedraCfg.enabled==true and daedraCfg.summonProfiles[meta.id]
        local approved=family and daedraCfg.families[family][tier~='' and tier or 'base']
        assert(not family or approved,'unapproved-daedra-tier:'..tier)
        local perkCfg=(balance.perks or {}).conjuration or {}
        local variant=(perkCfg.summonVariants or {})[tier]
        local dark=data.darkInfusion==true and catalog.hasTag(meta,'undead')
            and perkCfg.darkInfusion or nil
        local healthMultiplier=variant and math.max(1,tonumber(variant.healthMultiplier) or 1) or 1
        if dark then healthMultiplier=healthMultiplier*math.max(1,tonumber(dark.healthMultiplier) or 1) end

        -- Stat setters are local-self-only and delayed. Resolve every target
        -- from one native snapshot before scheduling any write, so layered
        -- undead multipliers do not read an earlier queued modifier.
        local plans={}
        local function multiplied(key,multiplier)
            multiplier=math.max(1,tonumber(multiplier) or 1)
            if multiplier<=1.0001 then return end
            local stat=assert(Actor.stats.dynamic[key](self),'missing-'..key)
            local modifier=tonumber(stat.modifier) or 0
            local maximum=math.max(1,(tonumber(stat.base) or 0)+modifier)
            local bonus=maximum*(multiplier-1)
            plans[#plans+1]={stat=stat,modifier=modifier+bonus,current=(tonumber(stat.current) or maximum)+bonus}
        end
        local level
        if approved then
            level=assert(Actor.stats.level(self),'missing-level')
            plans[#plans+1]={stat=assert(Actor.stats.dynamic.health(self),'missing-health'),
                base=approved.health,modifier=0,current=approved.health}
        else multiplied('health',healthMultiplier) end
        if variant then
            multiplied('magicka',variant.magickaMultiplier)
            multiplied('fatigue',variant.fatigueMultiplier)
        end
        -- Consume before setters. A duplicate bind or current save can never
        -- refill an actor or compound a partly scheduled initialization.
        statsInitialized=true
        if level then level.current=approved.level end
        for _,plan in ipairs(plans)do
            if plan.base~=nil then plan.stat.base=plan.base end
            plan.stat.modifier=plan.modifier
            plan.stat.current=plan.current
        end
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SummonAI] STATS INITIALIZED | instance=%s | actor=%s | spell=%s | family=%s tier=%s | level=%s health=%s | dynamicPlans=%d',
            tostring(instanceId),tostring(self.id),tostring(meta.id),tostring(family or '-'),
            tier~='' and tier or 'base',tostring(approved and approved.level or 'source'),
            tostring(approved and approved.health or 'legacy-multiplier'),#plans))end
    end)
    if not ok then
        statsInitializationFailed=true
        print('[Requiem:SummonAI] STATS FAILED | instance='..tostring(instanceId)
            ..' | actor='..tostring(self.id)..' | '..tostring(err))
        core.sendGlobalEvent('RequiemConjurationStatsFailed',{actor=self,instanceId=instanceId})
    end
    return ok
end

local function bindOwner(data)
    data = type(data) == 'table' and data or {}
    local candidate = data.owner
    if not valid(candidate) then
        if requiemDebugEnabled() then print(string.format('[Requiem:SummonAI] BIND FAILED | actor=%s | invalid-owner', tostring(self.id))) end
        return
    end

    owner = candidate
    instanceId = tostring(data.instanceId or '')
    bound = true
    guardAccum = 0.0
    followAccum = 0.0

    if not initializeStats(data.initialStats) then return end
    neutralizeAggression()
    removeOwnerHostility()
    ensureOwnerFollow()

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:SummonAI] OWNER BOUND | instance=%s | actor=%s | owner=%s',
        tostring(instanceId or '?'), tostring(self.id), tostring(owner.id)
    )) end
end

local function requestEquipment()
    local data=pendingEquipment
    if not data then return end
    local equipment=Actor.getEquipment(self)
    equipment[Actor.EQUIPMENT_SLOT.CarriedRight]=data.weapon
    equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=valid(data.shield) and data.shield or nil
    local ok,err=pcall(Actor.setEquipment,self,equipment)
    if not ok then
        print('[Requiem:DaedraEquipment] EQUIP FAILED | actor='..tostring(self.id)..' | '..tostring(err))
    end
    data.retry=equipmentCfg.equipRetrySeconds
end

local function equipmentReady(data)
    if type(data)~='table' or not valid(data.weapon) then return end
    pendingEquipment={weapon=data.weapon,shield=data.shield,
        remaining=equipmentCfg.equipTimeoutSeconds,retry=0}
    requestEquipment()
end

local function updateEquipment(dt)
    local data=pendingEquipment
    if not data then return end
    if core.isWorldPaused and core.isWorldPaused() then return end
    if not valid(data.weapon) or data.shield and not valid(data.shield) or Actor.isDead(self) then
        pendingEquipment=nil;return
    end
    local equipment=Actor.getEquipment(self)
    if sameObject(equipment[Actor.EQUIPMENT_SLOT.CarriedRight],data.weapon)
        and (not data.shield and equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]==nil
            or sameObject(equipment[Actor.EQUIPMENT_SLOT.CarriedLeft],data.shield)) then
        pendingEquipment=nil;return
    end
    data.remaining=data.remaining-dt
    data.retry=data.retry-dt
    if data.remaining<=0 then
        pendingEquipment=nil
        print('[Requiem:DaedraEquipment] EQUIP TIMEOUT | actor='..tostring(self.id))
    elseif data.retry<=0 then requestEquipment() end
end

local function onUpdate(dt)
    dt = math.max(0.0, tonumber(dt) or 0.0)
    if statsFailurePending then
        statsFailurePending=false
        core.sendGlobalEvent('RequiemConjurationStatsFailed',{actor=self,instanceId=instanceId})
    end
    if statsInitializationFailed then return end
    updateEquipment(dt)
    if not bound then return end
    if not valid(owner) then
        bound = false
        owner = nil
        return
    end

    guardAccum = guardAccum + dt
    followAccum = followAccum + dt

    -- Run after the ordinary actor/stealth scripts. This selectively removes
    -- only Combat/Pursue packages whose target is the summoner; combat against
    -- real enemies remains untouched.
    if guardAccum >= 0.05 then
        guardAccum = 0.0
        neutralizeAggression()
        removeOwnerHostility()
    end

    -- Combat packages may temporarily sit above Follow. If another system has
    -- removed Follow altogether, restore it without cancelling enemy combat.
    if followAccum >= 0.50 then
        followAccum = 0.0
        ensureOwnerFollow()
    end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = function()return {pendingEquipment=pendingEquipment,statsInitialized=statsInitialized,
            statsInitializationFailed=statsInitializationFailed,
            owner=owner,instanceId=instanceId,bound=bound,guardAccum=guardAccum,followAccum=followAccum}end,
        onLoad = function(data)
            data=type(data)=='table' and data or {}
            pendingEquipment=data.pendingEquipment
            statsInitialized=data.statsInitialized==true
            statsInitializationFailed=data.statsInitializationFailed==true
            statsFailurePending=statsInitializationFailed
            owner,instanceId,bound=data.owner,data.instanceId,data.bound==true
            guardAccum,followAccum=tonumber(data.guardAccum) or 0,tonumber(data.followAccum) or 0
        end,
    },
    eventHandlers = {
        RequiemConjurationBindOwner = bindOwner,
        RequiemDaedraEquipmentReady = equipmentReady,
    },
}
