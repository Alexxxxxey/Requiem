-- Exercise the actual saved victim ledger and local snapshot. Stolen counts
-- describe indistinguishable copies of a record, not proof about every stack.
local types={Player={objectIsInstance=function(p)return p.isPlayer end},Actor={}}
types.Actor.inventory=function(p)return {countOf=function(_,id)return p.stock[id] or 0 end}end
local I={Activation={addHandlerForType=function()end}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']=types
package.loaded['openmw.world']={}
package.loaded['openmw.core']={}
local p={id='p',isPlayer=true,stock={sword=5},isValid=function()return true end}
package.loaded['openmw.self']={object=p}
local localOwner=dofile('scripts/Requiem/theft_player.lua')
function p:sendEvent(name,data) localOwner.eventHandlers[name](data) end
local global=dofile('scripts/Requiem/theft_global.lua')
local ledger=global.interface
ledger.record(p,'SWORD','Vera',2)
ledger.record(p,'sword','Alf',1)
ledger.record(p,'CARRIER','Vera',1)
local checked=0
I.RequiemContainerTheftObserver={beforeReplacement=function(player)
    assert(player==p)
    checked=checked+1
end}
assert(ledger.beforeReplacement(p,'sword')==5 and checked==1)
assert(localOwner.interface.getStolenCount('Sword')==3)
assert(ledger.transfer(p,'sword','carrier',2,5)==0,'Three untouched swords still account for all three claims')
p.stock.sword=3
assert(ledger.transfer(p,'sword','carrier',4,3)==0 and ledger.transfer(p,'sword','SWORD',2,3)==0)
assert(ledger.transfer(p,'sword','carrier',2,3)==2)
local claims=ledger.getStolenItems(p)
assert(claims.sword.vera==1 and not claims.sword.alf and claims.carrier.alf==1 and claims.carrier.vera==2)
assert(localOwner.interface.getStolenCount('CARRIER')==3)
local saved=global.engineHandlers.onSave()
global=dofile('scripts/Requiem/theft_global.lua')
global.engineHandlers.onLoad(saved)
ledger=global.interface
assert(ledger.transfer(p,'sword','carrier',1,1)==1)
assert(not ledger.getStolenItems(p).sword and ledger.getStolenItems(p).carrier.vera==3)
assert(ledger.transfer(p,'sword','carrier',1,1)==0 and localOwner.interface.getStolenCount('sword')==0)
local npc={isValid=p.isValid}
assert(ledger.beforeReplacement(npc,'carrier')==nil and ledger.transfer(npc,'carrier','sword',1,1)==0)
print('PASS: Requiem stolen counts, source snapshots, per-victim replacement merge, legal copies, current save and local item details')
