local stateModel=require('scripts.Requiem.impact_reaction_state')
local cfg=require('scripts.Requiem.balance_config').combat.impact
local playing={}
local function newState() return stateModel.new(cfg,function(group) return playing[group]==true end) end
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
assert(cfg.controlImmunitySeconds==0)
assert(require('scripts.Requiem.balance_config').destructionPerks.shock.cooldownSeconds==5)
local s=newState()
assert(s:canReact())
assert(not s:begin('NONE'))
assert(s:begin('STAGGER'))
assert(not s:canReact() and not s:begin('KNOCKDOWN'))
s:onAnimation('hitfx')
s:onAnimation('knockout')
assert(next(s:getState().groups)==nil)
s:onAnimation('hit2')
s:update(0.1,false) -- callback precedes the native animation start
assert(not s:canReact() and s:getState().kind=='STAGGER')
playing.hit2=true
s:update(1,false)
assert(s:getState().seenPlaying)
-- Additional hit callbacks do not forget the original still-playing group.
s:onAnimation('swimhit1')
s:update(9,false)
assert(s:getState().kind=='STAGGER')
playing.hit2=false
s:update(0.1,false)
assert(s:getState().kind==nil)
near(s:getState().immunityRemaining,0)
assert(s:canReact())
-- No physical reaction starts a lock just because a magic/alcohol
-- or natural exhaustion animation is observed.
s:onAnimation('knockout')
s:update(20,true)
assert(s:canReact())
-- Knockdown remains active until both the lease and full native recovery end.
assert(s:begin('KNOCKDOWN'))
s:onAnimation('swimknockout')
playing.swimknockout=true
s:update(.1,true)
s:update(1.5,false)
assert(s:getState().kind=='KNOCKDOWN')
s:update(40,false)
assert(s:getState().kind=='KNOCKDOWN')
playing.swimknockout=false
s:update(.1,false)
near(s:getState().immunityRemaining,0)
assert(s:canReact())
-- A recovered current save is immediately eligible for any physical source.
local saved=s:onSave()
local restored=newState();restored:onLoad(saved)
near(restored:getState().immunityRemaining,0)
assert(restored:canReact())
-- Current active reaction saves preserve observed groups and the remaining lease.
assert(restored:begin('KNOCKDOWN'))
restored:onAnimation('knockdown')
playing.knockdown=true
restored:update(.2,true)
local active=newState();active:onLoad(restored:onSave())
assert(not active:canReact())
active:update(2,false)
assert(active:getState().kind=='KNOCKDOWN')
playing.knockdown=false
active:update(.1,false)
near(active:getState().immunityRemaining,0)
assert(active:canReact())
assert(active:begin('STAGGER'),'recovered knockdown blocked the next stagger')
-- Missing native animation has a bounded start bridge, without extra immunity.
local missing=newState();assert(missing:begin('STAGGER'))
missing:update(cfg.nativeReactionStartGraceSeconds-.01,false)
assert(missing:getState().kind=='STAGGER')
missing:update(.01,false)
near(missing:getState().immunityRemaining,0)
assert(missing:canReact())
-- Native KO lease takes priority over an absent animation, even after grace.
local pending=newState();assert(pending:begin('KNOCKDOWN'))
pending:update(2,true)
assert(pending:getState().kind=='KNOCKDOWN')
pending:update(.1,false)
near(pending:getState().immunityRemaining,0)
assert(pending:canReact())
-- Snapshot tables cannot mutate the owner, including after onLoad.
saved.groups.knockout=true
assert(next(s:getState().groups)==nil)
local copy=active:getState();copy.kind=nil
assert(not active:canReact())
print('PASS physical reaction completion, immediate readmission after recovery, separate Shock5s config, native grace and current save/load')
