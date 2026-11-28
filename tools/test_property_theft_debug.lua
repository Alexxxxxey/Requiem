local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local logs,hooks={},{}
local now=0
local player={type='Player',crime=0}
function player:isValid() return true end
local npc={type='NPC',crime=0};function npc:isValid() return true end
local function item(id)
    local o={id=id,recordId='misc_com_bottle_09',count=3,owner={recordId='ethes evos',factionId=''}}
    function o:isValid() return not self.invalid end
    return o
end
local types={Player={objectIsInstance=function(o) return o.type=='Player' end,getCrimeLevel=function(o) return o.crime end},
    NPC={stats={skills={sneak=function() return {base=100,modified=0} end}}}}
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book','Apparatus','Lockpick','Probe','Repair','Light'}) do types[name]={} end
package.loaded['openmw.types']=types
local events={}
package.loaded['openmw.core']={getSimulationTime=function() return now end,sendGlobalEvent=function(event,data) events[#events+1]={event,data} end}
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function(t,h) hooks[t]=h end},
    Crimes={commitCrime=function() error('diagnostics must never commit crime') end}}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return true end,print=function(t) logs[#logs+1]=t end}
local diag=require('scripts.Requiem.property_theft_debug')
diag.install();local count=0;for _ in pairs(hooks) do count=count+1 end;assert(count==12)
diag.install();local hook=hooks[types.Miscellaneous]
local o=item('a')
assert(hook(o,player)==nil,'normal activation must continue exactly once');assert(o.count==3 and o.owner.recordId=='ethes evos')
assert(logs[#logs]:find('ACTIVATE') and logs[#logs]:find('nativeSneak=0.0'))
-- Read-only correlation with real post-native onActivated contract.
package.loaded['openmw.self']={object=o,count=3}
local localScript=dofile('scripts/Requiem/property_theft_item.lua')
localScript.engineHandlers.onActivated(player);assert(#events==0,'ordinary activation/read is not a pickup')
package.loaded['openmw.self'].count=0;o.count=0;player.crime=9
localScript.engineHandlers.onActivated(player)
assert(#events==1 and events[1][1]=='RequiemPropertyPickupConfirm')
diag.confirm(events[1][2]);assert(logs[#logs]:find('PICKUP') and logs[#logs]:find('paired=true')
    and logs[#logs]:find('owner=ethes evos') and logs[#logs]:find('bountyBefore=0') and logs[#logs]:find('bountyAfter=9'))
local prior=#logs;o=item('b');o.parentContainer=player;hook(o,player);hook(item('c'),npc);assert(#logs==prior)
localScript.engineHandlers.onActivated(npc);assert(#events==1)
-- Wrong actor cannot consume matching pending evidence.
o=item('d');hook(o,player);o.count=0
diag.confirm({item=o,player=npc});assert(#logs==prior+1)
diag.confirm({item=o,player=player});assert(logs[#logs]:find('paired=true'))
-- Unpaired/expired book pickups are reported honestly, without guessed ownership.
o=item('e');hook(o,player);now=cfg.theftDebugPendingSeconds+.01;diag.update();o.count=0
diag.confirm({item=o,player=player});assert(logs[#logs]:find('paired=false') and logs[#logs]:find('owner=unavailable'))
o=item('f');hook(o,player);diag.reset();o.count=0;diag.confirm({item=o,player=player});assert(logs[#logs]:find('paired=false'))
cfg.theftDebugLogging=false;prior=#logs;hook(item('g'),player);diag.confirm({item=o,player=player});assert(#logs==prior)
print('PASS: theft diagnostics activation/pickup distinction, provenance/bounty, TTL/load/disable and no crime/transfer mutation')
