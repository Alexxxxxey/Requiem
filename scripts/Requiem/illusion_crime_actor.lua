---@omw-context player npc creature
-- Crime evidence is read-only; this bridge never changes AI, bounty or stats.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local log=require('scripts.Requiem.debug_log')
local evidence=require('scripts.Requiem.crime_visual_evidence')
local Actor=types.Actor
local M={}
local function targets(kind)
    if not I.AI or type(I.AI.getTargets)~='function' then return nil end
    return I.AI.getTargets(kind)
end
function M.eligibleVictim(attacker)
    if not types.NPC.objectIsInstance(self) or types.Player.objectIsInstance(self)
        or not types.Player.objectIsInstance(attacker) or Actor.isDead(self) then return false,'invalid-victim' end
    local combat,pursue=targets('Combat'),targets('Pursue')
    if not combat or not pursue then return false,'unavailable-ai' end
    if next(combat) then return false,'existing-combat' end
    if next(pursue) then return false,'existing-pursue' end
    if types.NPC.isWerewolf(self) then return false,'werewolf' end
    -- The native legality helper is private. Preserve its observable combat,
    -- arrest and werewolf exceptions, using the existing Requiem hostility
    -- threshold for idle aggression. Native distance/disposition biases are private.
    if Actor.stats.ai.fight(self).modified<balance.stealthPrototype.minimumHostileFight then
        return true,'peaceful'
    end
    return false,'hostile-fight'
end
function M.confirm(owner)
    core.sendGlobalEvent('RequiemIllusionCrimeConfirmed',{sourceId=owner.sourceId,
        player=owner.attacker,victim=self.object,spellId=owner.spellId,
        eligible=owner.crimeEligible==true})
end
local checks={}
local function follows()
    local current=targets('Follow')
    if not current then return nil end
    local snapshot={}
    for _,target in ipairs(current) do snapshot[#snapshot+1]=target end
    return snapshot
end
local function inspect(data,follow)
    local sight
    local ok,result=pcall(function()
        local candidate,potential=false,false
        if data.observe~=false and self.object~=data.player and self.object~=data.victim
            and types.NPC.objectIsInstance(self) and not Actor.isDead(self) and Actor.canMove(self) then
            local combat=targets('Combat')
            local fightingVictim=false
            for _,target in ipairs(combat or {}) do if target==data.victim then fightingVictim=true end end
            potential=combat~=nil and not fightingVictim
            if potential then
                local observer=I.RequiemStealthObserver
                sight=observer and observer.getWitnessVisualEvidence
                    and observer.getWitnessVisualEvidence(data.player)
            end
            candidate=potential and evidence.recognized(sight)
        end
        return {sourceId=data.sourceId,actor=self.object,player=data.player,victim=data.victim,
            candidate=candidate,follow=follow}
    end)
    return ok,result,sight
end
local function diagnostic(data,ok,result,sight,phase)
    if not log.enabled() or not types.NPC.objectIsInstance(self) then return end
    log.print('[Requiem:IllusionCrime] WITNESS | source='..data.sourceId
        ..' | phase='..phase..' | actor='..tostring(self.id)..' | record='..tostring(self.recordId)
        ..' | candidate='..tostring(ok and result and result.candidate==true)
        ..' | visual='..tostring(sight and sight.awarenessVisualContact==true)
        ..' | combatContact='..tostring(sight and sight.visualContact==true)
        ..' | score='..tostring(sight and sight.awarenessScore)
        ..' | profile='..tostring(sight and sight.playerProfileReady)
        ..' | age='..tostring(sight and sight.sampleAgeSeconds)
        ..' | fresh='..tostring(sight and sight.fresh)
        ..' | sneak='..tostring(sight and sight.sneaking)
        ..' | distance='..tostring(sight and sight.distance)
        ..' | front='..tostring(sight and sight.inFront)
        ..' | los='..tostring(sight and sight.lineOfSight)
        ..' | visualRate='..tostring(sight and sight.visualRate)
        ..' | openActionRate='..tostring(sight and sight.openActionVisualRate)
        ..' | error='..tostring(not ok and result or '-'))
end
function M.witness(data)
    if type(data)~='table' or type(data.sourceId)~='string' or not data.player
        or not data.victim or not types.Player.objectIsInstance(data.player) then return end
    -- GLOBAL captures the actor set. Follow membership is copied only once;
    -- later packages cannot turn a captured follower into an independent witness.
    if checks[data.sourceId] then return end
    local ok,follow=pcall(follows)
    if not ok or not follow then return end
    local inspected,result,sight=inspect(data,follow)
    diagnostic(data,inspected,result,sight,'initial')
    if not inspected or not result then return end
    core.sendGlobalEvent('RequiemIllusionCrimeWitness',result)
    if result.candidate or data.observe==false or self.object==data.player or self.object==data.victim
        or not types.NPC.objectIsInstance(self) or Actor.isDead(self) or not Actor.canMove(self) then return end
    local window=math.max(0,tonumber(balance.illusion.controlCrimeWitnessTimeoutSeconds) or 0)
    if type(data.remaining)=='number' then window=math.min(window,math.max(0,data.remaining)) end
    if window>0 then checks[data.sourceId]={data=data,follow=follow,remaining=window,pollElapsed=0} end
end
function M.update(dt)
    if core.isWorldPaused() then return end
    dt=math.max(0,tonumber(dt) or 0)
    local interval=math.max(0,tonumber(balance.stealthPrototype.pollSeconds) or 0)
    for sourceId,p in pairs(checks) do
        p.remaining=math.max(0,p.remaining-dt)
        p.pollElapsed=p.pollElapsed+dt
        if p.remaining<=0 then checks[sourceId]=nil
        elseif p.pollElapsed>=interval then
            p.pollElapsed=interval>0 and p.pollElapsed%interval or 0
            local ok,result,sight=inspect(p.data,p.follow)
            -- Only a negative-to-positive upgrade is sent or logged. A long
            -- frame never invents observations at past polling instants.
            if ok and result and result.candidate then
                checks[sourceId]=nil
                diagnostic(p.data,ok,result,sight,'observed')
                core.sendGlobalEvent('RequiemIllusionCrimeWitness',result)
            end
        end
    end
end
function M.reset()checks={}end
return M
