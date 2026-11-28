package.path='./?.lua;'..package.path
local paused,mastery=false,false
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
package.loaded['openmw.interfaces']={RequiemPerks={isActive=function()return mastery end}}
local rules=require('scripts.Requiem.spatial_teleport_rules')
local s=require('scripts.Requiem.spatial_teleport_player')
local g,h=s.interface,s.engineHandlers
assert(rules.aimedRange()==5600 and rules.dodgeMultiplier()==1)
local aimed=g.acquire();assert(aimed and not g.acquire())
g.complete(aimed,false);assert(g.canUse())
local random=g.acquire();g.complete(random,true)
assert(not g.canUse() and g.getRemaining()==3)
g.complete(random,false);assert(not g.canUse())
mastery=true
assert(rules.aimedRange()==40000 and rules.dodgeMultiplier()==2)
assert(g.getRemaining()==3) -- Buying the perk cannot reset an active cooldown.
paused=true;h.onUpdate(10);assert(g.getRemaining()==3)
paused=false;h.onUpdate(2.9);assert(not g.canUse())
local saved=h.onSave();h.onInit();h.onLoad(saved);assert(not g.canUse())
h.onUpdate(.11);assert(g.canUse())
local dodge=g.acquire();g.complete(dodge,true);assert(g.getRemaining()==.6)
h.onUpdate(.59);assert(not g.canUse());h.onUpdate(.02);assert(g.canUse())
local pending=g.acquire();saved=h.onSave();h.onLoad(saved)
assert(not g.canUse() and g.getRemaining()==.6)
g.complete(pending,false);assert(not g.canUse())
h.onUpdate(.6);assert(g.canUse())
print('Spatial cooldown/range/perk rules: PASS')
