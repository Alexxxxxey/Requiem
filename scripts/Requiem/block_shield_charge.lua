---@omw-context player
-- Morrowind Requiem v0.88
-- Unstoppable Charge: sprint with READY shield Guard and collide with a target.
-- Victim uses the shared physical-mass + Impact Resistance charge resolver.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local chargenProgress = require('scripts.Requiem.chargen_progress')
local balance = require('scripts.Requiem.balance_config')
local impactModel = require('scripts.Requiem.impact_model')

local Actor = types.Actor
local cfg = (((balance.perks or {}).block or {}).unstoppableCharge or {})
local TAG = '[Requiem:ShieldCharge]'

local momentum = 0.0
local lockout = 0.0
local targetCooldowns = {}

local function number(v, d) v=tonumber(v); if v==nil then return d or 0 end; return v end
local function valid(o) if not o then return false end local ok,v=pcall(o.isValid,o); return ok and v==true end

local function perkActive()
    local perks=I.RequiemPerks
    if not perks or type(perks.isActive)~='function' then return false end
    local ok,v=pcall(perks.isActive,'requiem.block.unstoppable_charge')
    return ok and v==true
end
local function guardReady()
    local g=I.RequiemGuard
    return g and type(g.isReady)=='function' and g.isReady()==true
        and type(g.getToolKind)=='function' and g.getToolKind()=='shield'
end
local function sprinting()
    local m=I.RequiemMovement
    return m and type(m.isSprinting)=='function' and m.isSprinting()==true
end
local function forwardInput()
    local c=self.controls; if not c then return false end
    return number(c.movement,0)>=number(cfg.minimumForwardInput,0.60)
       and math.abs(number(c.sideMovement,0))<=number(cfg.maximumSideInput,0.85)
end
local function canCharge()
    if cfg.enabled==false or core.isWorldPaused() then return false end
    if not chargenProgress.isGameplayReady() or not perkActive() or not guardReady() then return false end
    if not Actor.canMove(self) or Actor.isSwimming(self) or not Actor.isOnGround(self) then return false end
    if not impactModel.chargeMass(self).hasShield then return false end
    return sprinting() and forwardInput()
end
local function inFront(target)
    local ok,result=pcall(function()
        local r=self.rotation:inverse()*(target.position-self.position)
        local planar=r.x*r.x+r.y*r.y
        if planar<=0.000001 then return true end
        if r.y<=0 then return false end
        local half=math.rad(math.max(0,math.min(180,number(cfg.frontArcDegrees,70)))*0.5)
        return r.y*r.y>=math.cos(half)^2*planar
    end)
    return ok and result==true
end
local function los(target)
    local eye=util.vector3(0,0,45)
    local ok,res=pcall(nearby.castRay,self.position+eye,target.position+eye,{ignore=self})
    if not ok or type(res)~='table' or res.hit~=true then return true end
    return res.hitObject==target
end
local function eligible(target)
    if not valid(target) or target==self.object or not Actor.objectIsInstance(target) or Actor.isDead(target) then return false end
    if number(targetCooldowns[tostring(target)],0)>0 then return false end
    local d=target.position-self.position
    local max=math.max(1,number(cfg.contactDistance,96))
    if d.x*d.x+d.y*d.y+d.z*d.z>max*max then return false end
    return inFront(target) and los(target)
end
local function nearestTarget()
    local best,bestSq=nil,math.huge
    for _,a in ipairs(nearby.actors) do
        if eligible(a) then
            local d=a.position-self.position; local sq=d.x*d.x+d.y*d.y+d.z*d.z
            if sq<bestSq then best,bestSq=a,sq end
        end
    end
    return best
end
local function spendImpactFatigue()
    local f=Actor.stats.dynamic.fatigue(self); if not f then return false end
    local cost=math.max(0,number(cfg.impactFatigueCost,15))
    local cur=math.max(0,number(f.current,0)); if cur+0.0001<cost then return false end
    f.current=cur-cost; return true
end
local function onUpdate(dt)
    dt=math.max(0,number(dt,0))
    lockout=math.max(0,lockout-dt)
    for k,v in pairs(targetCooldowns) do local n=v-dt; if n<=0 then targetCooldowns[k]=nil else targetCooldowns[k]=n end end
    if not canCharge() then momentum=0; return end
    momentum=momentum+dt
    if lockout>0 or momentum<number(cfg.minimumMomentumSeconds,0.35) then return end
    local target=nearestTarget(); if not target then return end
    if not spendImpactFatigue() then momentum=0; return end
    target:sendEvent('RequiemShieldChargeImpact',{attacker=self.object,sourceType='shieldCharge',fatigueDamage=math.max(0,number(cfg.targetFatigueDamage,12))})
    targetCooldowns[tostring(target)]=math.max(0,number(cfg.targetCooldownSeconds,1.0))
    lockout=math.max(0,number(cfg.postImpactLockoutSeconds,0.30)); momentum=0
    if cfg.debugLogging~=false then if requiemDebugEnabled() then print(string.format('%s IMPACT | target=%s',TAG,tostring(target))) end end
end

return { engineHandlers={onUpdate=onUpdate,onLoad=function() momentum=0;lockout=0;targetCooldowns={} end,onInactive=function() momentum=0;lockout=0;targetCooldowns={} end} }
