---@omw-context global
-- Supplement native physical crime only for an originally peaceful victim and
-- an actual guard omitted by OpenMW's shooter-centered alarm. Never replay a
-- hit or commitCrime. One encounter owns the assault; a lethal hit owns murder.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local reporters = require('scripts.Requiem.ranged_crime_reporters')
local cfg = require('scripts.Requiem.balance_config').combat.rangedCrime
local log = require('scripts.Requiem.debug_log')
local M = {}
local victims, pending, credits = {}, {}, 0

local function valid(obj) return obj and obj:isValid() end
local function number(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
local function trace(action, id, detail)
    if log.enabled() then log.print('[Requiem:RangedCrime] '..action..' | source='..id..' | '..detail) end
end
local function lawfulOpening(player)
    -- A known werewolf provokes native aggression even in human form. Without
    -- Bloodmoon's GLOB record OpenMW uses its built-in zero default.
    local wolf = world.mwscript.getGlobalVariables(player).pcknownwerewolf
    return wolf == nil or wolf == 0
end

-- The local final-damage hook sampled the bounty before native HitAction.
-- This event runs in the next event batch, after both native assault and
-- on-kill accounting. Do not defer that comparison to the witness callback.
local function impact(d)
    if type(d)~='table' or not valid(d.victim) or not types.NPC.objectIsInstance(d.victim)
        or types.Player.objectIsInstance(d.victim) or not valid(d.player) or d.player~=world.players[1]
        or not number(d.serial) or d.serial<1 or d.serial%1~=0 or not number(d.at)
        or not number(d.healthBefore) or d.healthBefore<1 or not number(d.damage) or d.damage<=0
        or not number(d.bountyBefore) or type(d.guards)~='table' then return end
    local key=tostring(d.victim.id)
    local v=victims[key]
    if v and d.serial<=v.serial then return end
    local opening=d.eligible==true and lawfulOpening(d.player)
    if not opening and not (v and v.open and d.fightingPlayer==true and lawfulOpening(d.player)) then
        if v then v.serial=d.serial; v.open=false end
        return
    end
    -- Some non-retaliating quest NPCs remain peaceful after every hit. Only
    -- re-arm a peaceful victim after a break, never in a continuous volley.
    if opening and (not v or not v.open or d.at-v.lastAt>=cfg.encounterQuietSeconds) then
        v={victim=d.victim, open=true, opening=d.serial}
        victims[key]=v
    end
    v.serial,v.lastAt=d.serial,d.at
    if v.batchAt~=d.at then
        v.batchAt,v.batchHealth,v.batchDamage,v.ambiguousDeath=d.at,d.healthBefore,0,false
    elseif v.batchHealth~=d.healthBefore then v.ambiguousDeath=true end
    v.batchDamage=v.batchDamage+d.damage
    v.ambiguousDeath=v.ambiguousDeath or d.ambiguousDeath==true
    local after=types.Player.getCrimeLevel(d.player)
    local stable=after==d.bountyBefore
    local hasCandidates=next(d.guards)~=nil
    -- Retain native opening ownership even if that hit had no remote guard:
    -- a witness of a later hit must not re-add an earlier native assault.
    local postA, postM
    if opening or hasCandidates then postA,postM=reporters.assess(world.activeActors,d.player,d.victim) end
    if opening and (not stable or d.nativeReporterPossible~=false or postA) then v.nativeAssault=true end
    local id=key..':'..d.serial
    local distance
    if log.enabled() and d.playerPosition and d.victimPosition then
        distance=(d.playerPosition-d.victimPosition):length()
    end
    if not hasCandidates then
        trace('NO-WITNESS',id,'victim='..tostring(d.victim.recordId)..' distance='..tostring(distance)
            ..' | no visible out-of-radius guard at impact')
        return
    end
    local dead=types.Actor.isDead(d.victim)
    local lethal=dead and not v.ambiguousDeath and v.batchHealth-v.batchDamage<1
    -- On a lethal opener an Alarm=100 victim can report assault, then die.
    -- The victim alone cannot report murder. Never credit assault twice.
    local assaultOnly=opening and d.nativeReporterPossible==true and
        after-d.bountyBefore==core.getGMST('iCrimeAttack')
    local req={sourceId=id,player=d.player,victim=d.victim}
    local p={req=req,key=key,opening=v.opening,guards={},received={},positive={},
        after=after,credits=credits,remaining=cfg.witnessReplySeconds,
        assault=stable and not v.nativeAssault and d.nativeReporterPossible==false and postA==false,
        murder=lethal and (stable or assaultOnly) and d.nativeMurderReporterPossible==false and postM==false,
        at=d.at}
    for _,guard in ipairs(d.guards) do
        if valid(guard) and types.NPC.objectIsInstance(guard) and guard~=d.victim
            and guard~=d.player and not p.guards[tostring(guard.id)] then
            local sent=pcall(guard.sendEvent,guard,'RequiemRangedCrimeGuardCheck',req)
            if sent then p.guards[tostring(guard.id)]=guard end
        end
    end
    if next(p.guards) then
        pending[id]=p
        trace('IMPACT',id,('victim=%s distance=%s guards=%d bounty=%s->%s allowedAssault=%s allowedMurder=%s lethal=%s'):format(
            tostring(d.victim.recordId),tostring(distance),#d.guards,d.bountyBefore,after,
            tostring(p.assault),tostring(p.murder),tostring(lethal)))
    end
end

function M.impact(d)
    local ok,err=pcall(impact,d)
    if not ok then trace('SKIP','impact',tostring(err)) end
end

-- Same-victim damage from another source in the same HitAction batch makes
-- kill attribution uncertain; never turn a later uncredited death into murder.
function M.conflict(d)
    if type(d)~='table' or not valid(d.victim) or not number(d.at) then return end
    local key=tostring(d.victim.id)
    local v=victims[key]
    if v and v.batchAt==d.at then v.ambiguousDeath=true end
    for _,p in pairs(pending) do
        if p.key==key and p.at==d.at then p.murder=false end
    end
end

function M.ended(d)
    if type(d)~='table' or not valid(d.victim) then return end
    local v=victims[tostring(d.victim.id)]
    -- A delayed end must not close a new encounter. Already witnessed
    -- in-flight impacts retain their own chance to settle.
    if v and v.serial==d.serial then v.open=false end
end

function M.witness(d)
    local p=type(d)=='table' and pending[d.sourceId]
    if not p or not valid(d.guard) or d.victim~=p.req.victim or d.player~=p.req.player then return end
    local k=tostring(d.guard.id)
    if p.guards[k]~=d.guard or p.received[k] then return end
    p.received[k]=true
    if d.candidate==true then p.positive[k]=d.guard end
    trace('WITNESS',d.sourceId,'guard='..k..' | eligible='..tostring(d.candidate==true))
end

local function finish(id,p)
    pending[id]=nil -- consume before any external side effect, including an error
    local v=victims[p.key]
    if not v or v.opening~=p.opening or not valid(v.victim) or not valid(p.req.player) then return end
    local guards={}
    for _,guard in pairs(p.positive) do
        if valid(guard) and not types.Actor.isDead(guard) then guards[#guards+1]=guard end
    end
    if #guards==0 then return end
    local bounty=types.Player.getCrimeLevel(p.req.player)
    -- Exclude intervening native crimes, payment or another mod's change.
    -- Our own other settlements are accounted for (e.g. two victims in a volley).
    local unchanged=bounty==p.after+(credits-p.credits)
    if not unchanged then
        if p.assault then v.nativeAssault=true end
        if p.murder then v.murderUncertain=true end
        trace('SKIP-FINE',id,'bounty changed during witness check; do not retry')
    end
    local assault=unchanged and p.assault and not v.nativeAssault and not v.assaultPaid
    local murder=unchanged and p.murder and not v.murderPaid and not v.murderUncertain and types.Actor.isDead(v.victim)
    local amount=0
    if assault then amount=amount+math.max(0,core.getGMST('iCrimeAttack')) end
    if murder then amount=amount+math.max(0,core.getGMST('iCrimeKilling')) end
    if assault then v.assaultPaid=true end
    if murder then v.murderPaid=true end
    if amount>0 then
        require('scripts.Requiem.crime_consequences').addBounty(p.req.player,amount)
        credits=credits+amount
    end
    trace('REPORT',id,('guards=%d assault=%s murder=%s bounty=%d->%d'):format(
        #guards,tostring(assault),tostring(murder),bounty,bounty+amount))
    if bounty+amount>0 then
        for _,guard in ipairs(guards) do
            pcall(guard.sendEvent,guard,'RequiemRangedCrimeGuardReact',p.req)
        end
    end
end

function M.update(dt)
    if not next(pending) or core.isWorldPaused() then return end
    for id,p in pairs(pending) do
        p.remaining=p.remaining-dt
        local complete=true
        for key in pairs(p.guards) do if not p.received[key] then complete=false;break end end
        if complete or p.remaining<=0 then
            local ok,err=pcall(finish,id,p)
            if not ok then trace('SKIP',id,tostring(err)) end
        end
    end
end

function M.save()
    return {victims=victims,pending=pending,credits=credits}
end
function M.load(s)
    victims=s and s.victims or {}; pending=s and s.pending or {}; credits=s and s.credits or 0
end
return M
