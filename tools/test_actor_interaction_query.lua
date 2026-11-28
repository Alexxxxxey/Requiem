-- Actual lightweight branch of the existing actor inspector. No debug snapshot
-- work, AI mutation or assumption that the Combat target must be the player.
local inventoryReads,responses=0,{}
local player={player=true,sendEvent=function(_,name,data)responses[#responses+1]={name=name,data=data}end}
local actor={object={id='actor'},type={}}
local targets={}
package.loaded['openmw.self']=actor
package.loaded['openmw.core']={magic={}}
package.loaded['openmw.interfaces']={AI={getTargets=function(kind)assert(kind=='Combat');return targets end}}
package.loaded['openmw.types']={
 Actor={EQUIPMENT_SLOT={},inventory=function()inventoryReads=inventoryReads+1 end},
 NPC={objectIsInstance=function()return false end},
 Creature={TYPE={},record=function()return {}end},
 Player={objectIsInstance=function(o)return o.player==true end},
}
local inspector=dofile('scripts/Requiem/actor_inspector.lua')
local query=inspector.eventHandlers.RequiemActorInspectRequest
query(nil);query({});assert(#responses==0)
query{requester={},interactionOnly=true};assert(#responses==0)
local function ask(expected)
 query{requester=player,interactionOnly=true,requestId=17}
 local reply=responses[#responses]
 assert(reply.name=='RequiemActorInteractionState' and reply.data.actor==actor.object and reply.data.requestId==17)
 assert(reply.data.inCombat==expected)
 assert(inventoryReads==0,'hover query collected the developer snapshot')
end
ask(false)
targets={player};ask(true)
targets={{id='another NPC'}};ask(true)
targets={};ask(false)
package.loaded['openmw.interfaces'].AI.getTargets=function()error('API unavailable')end;ask(nil)
local ai=package.loaded['openmw.interfaces'].AI
local function aimedAt(target,expected)
 ai.getActiveTarget=function(kind)assert(kind=='Combat');return target end
 query{requester=player,combatTargetOnly=true,requestId=31}
 local reply=responses[#responses]
 assert(reply.name=='RequiemActorCombatTargetState' and reply.data.attacking==expected)
 assert(reply.data.actor==actor.object and reply.data.requestId==31 and inventoryReads==0)
end
aimedAt(player,true);aimedAt({id='third party'},false);aimedAt(nil,false)
query{requester=player}
assert(inventoryReads==1 and responses[#responses].name=='RequiemActorInspectResponse','full developer query changed')
print('PASS actual actor query: peaceful/combat with player/third party, unknown state, echoed identity, lightweight read-only path and existing debug snapshot')
