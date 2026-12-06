-- Run actual Guard readiness with shared OpenMW boundary mocks.
local report=print
local balance=require('scripts.Requiem.balance_config')
local fixture=require('tools.guard_test_fixture')
local f=fixture('player')
assert(not f.api.isWardReady())
f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
f.ready();assert(f.api.getToolKind()=='weapon' and f.api.isWardReady())
local ringSource={provider='guardFixtureRing',object={id='ring'}}
assert(f.api.isWardReady(ringSource) and not f.api.isWardReady({provider='absent'}))
assert(not f.api.isWardReady('forged')
    and not f.api.isWardReady({provider='guardFixtureShield',object={id='unused-shield'}}))
-- Predicate reads immediately, before the normal Guard onUpdate catches up.
for _,change in ipairs({{'held',false},{'paused',true},{'menu','Inventory'},{'movable',false},
    {'dead',true},{'chargen',false},{'stance',2},{'knockout',true}}) do
    local key,value=change[1],change[2];local old=f[key];local plays=#f.plays
    f[key]=value;assert(not f.api.isWardReady(),key)
    assert(f.api.isReady() and #f.plays==plays,'observing Ward changed ordinary Guard')
    f[key]=old;assert(f.api.isWardReady(),key..' restored')
end
f.fatigue.current=0;assert(not f.api.isWardReady());f.fatigue.current=100
f.chargen=false;f.paperReady=true;assert(f.api.isWardReady(),'Ward still waited for full tutorial completion')
f.api.lowerGuard();f.ready();assert(f.api.isWardReady(),'ordinary Guard still waited for full tutorial completion')
f.chargen=true;f.paperReady=false
local sword=f.self.equipment[1]
f.self.equipment[1]=f.weapon('other-sword',f.W.LongBladeOneHand)
assert(not f.api.isWardReady());f.self.equipment[1]=sword;assert(f.api.isWardReady())
-- Physical lowering still owns animation and the state; the Ward does not.
f.held=false;f.guard.engineHandlers.onUpdate(0)
assert(f.api.getState()=='IDLE' and not f.api.isWardReady())
f.self.equipment[2]=f.shield('shield');f.ready()
assert(f.api.getToolKind()=='shield' and f.api.isWardReady())
local shieldSource={provider='guardFixtureShield',object=f.self.equipment[2]}
assert(f.api.isWardReady(shieldSource) and f.api.isWardReady(ringSource))
assert(not f.api.isWardReady({provider='guardFixtureShield',object=f.shield('same-record-other-instance')}))
f.self.equipment[2]=f.shield('other-shield');assert(not f.api.isWardReady())
f.guard.engineHandlers.onLoad();assert(f.api.getState()=='IDLE' and not f.api.isWardReady())
f.ready();f.guard.engineHandlers.onInactive();assert(f.api.getState()=='IDLE' and not f.api.isWardReady())
f.self.equipment[1]=f.weapon('greatsword',f.W.LongBladeTwoHand);f.ready()
assert(f.api.getToolKind()=='weapon' and f.api.isWardReady())
shieldSource.object=f.self.equipment[2]
assert(not f.api.isWardReady(shieldSource) and f.api.isWardReady(ringSource))
f.api.lowerGuard();f.self.equipment={};f.ready()
assert(f.api.getToolKind()=='handtohand' and f.api.isWardReady())
assert(not f.api.isWardReady(shieldSource) and f.api.isWardReady(ringSource))
f.api.lowerGuard();f.self.equipment[1]=f.weapon('bow',f.W.MarksmanBow)
assert(not f.api.raiseGuard() and not f.api.isWardReady())
f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand);f.missingAnimation=true
assert(not f.api.raiseGuard() and not f.api.isWardReady())
-- NPC observes its own actual Guard, never the player's input bridge.
local n=fixture('npc');n.self.equipment[1]=n.weapon('npc-sword',n.W.LongBladeOneHand)
local gearReads,targetReads=0,0
local gear=n.Actor.getEquipment
n.Actor.getEquipment=function(...) gearReads=gearReads+1;return gear(...) end
local attacker={id='other',position={x=0,y=200,z=0},isValid=function()return true end}
n.I.AI.getTargets=function()targetReads=targetReads+1;return{attacker}end
local threat=n.guard.eventHandlers[require('scripts.Requiem.guard_common').threatEvent]
threat({attacker=attacker,sourceType=1,maxDistance=150})
for frame=1,60 do n.guard.engineHandlers.onUpdate(.016) end
assert(gearReads==0 and targetReads==0 and n.api.getState()=='IDLE')
attacker.position.y=150
threat({attacker=attacker,sourceType=1,maxDistance=150})
assert(gearReads>0 and targetReads==1)
n.guard.engineHandlers.onLoad()
n.ready();n.held=false
assert(n.api.isWardReady())
n.fleeing=true;assert(not n.api.isWardReady());n.fleeing=false
balance.combat.guard.npcAi.enabled=false;assert(not n.api.isWardReady())
balance.combat.guard.npcAi.enabled=true;assert(n.api.isWardReady())
n.dead=true;assert(not n.api.isWardReady())
-- Native biped Creature records (Dremora/Golden Saint) get mechanics only.
local d=fixture('creature');d.self.recordId='dremora';d.self.equipment[1]=d.weapon('dremora-sword',d.W.LongBladeTwoHand)
d.guard.engineHandlers.onUpdate(0)
assert(d.api.getState()=='IDLE','creature received an automatic Guard decision')
d.ready();d.held=false
assert(d.api.getToolKind()=='weapon' and d.api.isWardReady(ringSource)
    and not d.api.isWardReady(shieldSource))
local attack={successful=true,sourceType=1,attacker=d.self,weapon=d.self.equipment[1],damage={health=10,fatigue=0}}
local result=assert(d.api.applyToAttack(attack))
assert(result.blockSkill==0 and result.xpScale==0 and attack.damage.health<10 and d.fatigue.current<100)
local paidFatigue=d.fatigue.current
assert(d.api.applyToAttack(attack)==result and d.fatigue.current==paidFatigue)
d.self.controls.use=1;d.self.controls.run=true;d.guard.engineHandlers.onUpdate(0)
assert(d.self.controls.use==0 and d.self.controls.run==false and d.api.isWardReady())
balance.combat.guard.npcAi.enabled=false
assert(d.api.isWardReady(),'mechanical Creature Guard depended on NPC combat AI')
balance.combat.guard.npcAi.enabled=true
-- An ordinary spell/staff Ward owns the arms and suppresses physical Guard;
-- equipment reflection keeps the physical block and therefore remains exempt.
local provider='ward'
d.I.RequiemReflectChannel={isActive=function()return true end,getProvider=function()return provider end}
assert(not d.api.isWardReady())
d.guard.engineHandlers.onUpdate(0)
assert(d.api.getState()=='IDLE' and not d.api.raiseGuard())
provider='guardFixtureRing';d.ready();assert(d.api.isWardReady())
d.I.RequiemReflectChannel=nil
for _,change in ipairs({{'dead',true},{'movable',false},{'stance',2},{'knockout',true}}) do
    local key,value=change[1],change[2];local old=d[key]
    d[key]=value;assert(not d.api.isWardReady());d.guard.engineHandlers.onUpdate(0)
    assert(d.api.getState()=='IDLE' and not d.api.raiseGuard(),key)
    d[key]=old;d.ready()
end
d.guard.engineHandlers.onLoad();assert(d.api.getState()=='IDLE' and not d.api.isWardReady())
d.self.recordId='golden saint';d.self.equipment[1]=d.weapon('saint-sword',d.W.LongBladeOneHand)
d.self.equipment[2]=d.shield('saint-shield');d.ready()
local saintSource={provider='guardFixtureShield',object=d.self.equipment[2]}
assert(d.api.isWardReady(saintSource))
d.self.equipment[2]=d.shield('replacement-shield');assert(not d.api.isWardReady(saintSource))
d.guard.engineHandlers.onInactive();assert(d.api.getState()=='IDLE' and not d.api.isWardReady())
d.self.equipment={};d.ready();assert(d.api.getToolKind()=='handtohand' and d.api.isWardReady())
d.api.lowerGuard();d.self.recordId='nix-hound';d.biped=false
d.self.equipment[1]=d.weapon('forged-equipped-sword',d.W.LongBladeOneHand)
assert(not d.api.raiseGuard() and not d.api.isWardReady(),'non-biped animal could Guard')
report('actual Guard READY, immediate invalidations, physical isolation and NPC/native-biped Creature mechanics passed')
