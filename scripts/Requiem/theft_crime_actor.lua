---@omw-context npc creature
-- Single action-time reply, never a later observation window or native roll.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local evidence=require('scripts.Requiem.crime_visual_evidence')
local balance=require('scripts.Requiem.balance_config')
local M={}
local ownedCombat
function M.witness(data)
    if type(data)~='table' or not data.player or not types.Player.objectIsInstance(data.player) then return end
    local follow=I.AI and I.AI.getTargets('Follow')
    local ready=follow~=nil
    local eligible=types.NPC.objectIsInstance(self) and not types.Actor.isDead(self)
        and types.Actor.canMove(self) and not types.NPC.isWerewolf(self)
    local observer=I.RequiemStealthObserver
    local state=observer and observer.getAwarenessSnapshot()
    eligible=eligible and state~=nil and not state.controlled and not state.calmed
    local sight,available
    if eligible and data.observe then
        sight,available=observer.getWitnessVisualEvidence(data.player)
        ready=ready and (sight~=nil or available==true)
        eligible=eligible and sight~=nil
    end
    local guard=eligible and balance.propertyWatch.heardInvestigationClassIds[
        types.NPC.record(self).class:lower()]==true
    core.sendGlobalEvent('RequiemTheftWitness',{id=data.id,player=data.player,actor=self.object,
        follow=follow or {},ready=ready,candidate=eligible and data.observe and evidence.recognized(sight,true) or false,
        eligible=eligible,guard=guard,alarm=eligible and types.Actor.stats.ai.alarm(self).base or 0})
end
function M.react(data)
    if type(data)~='table' or not data.player or not types.Player.objectIsInstance(data.player)
        or not types.NPC.objectIsInstance(self) or types.Actor.isDead(self) or not types.Actor.canMove(self) then return end
    if data.reported and types.Player.getCrimeLevel(data.player)<=0 then return end
    local observer=I.RequiemStealthObserver
    local state=observer and observer.getAwarenessSnapshot()
    if not state or state.controlled or state.calmed or not I.AI then return end
    local combat,pursue=I.AI.getTargets('Combat'),I.AI.getTargets('Pursue')
    -- Do not replace an existing confrontation, including a native crime.
    if not combat or not pursue or next(combat) or next(pursue) or I.AI.isFleeing() then return end
    if data.guard then require('scripts.Requiem.crime_consequences').pursue(data.player)
    elseif data.victim then
        local alarm=types.Actor.stats.ai.alarm(self).base/100
        local fight=types.Actor.stats.ai.fight(self).base
        if fight+math.max(0,core.getGMST('fFightStealing')*data.value)*alarm>=100 then
            I.AI.startPackage{type='Combat',target=data.player,cancelOther=false}
            if types.Player.getCrimeLevel(data.player)>0 then ownedCombat={player=data.player} end
        end
    end
end
function M.update()
    if not ownedCombat then return end
    local player=ownedCombat.player
    if not player:isValid() then ownedCombat=nil;return end
    if types.Player.getCrimeLevel(player)>0 then return end
    ownedCombat=nil -- consume before removing only the confrontation we started
    I.AI.filterPackages(function(p)return not (p.type=='Combat' and p.target==player)end)
end
function M.save()return ownedCombat end
function M.load(data)ownedCombat=data end
return M
