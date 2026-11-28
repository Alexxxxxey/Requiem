-- Actual attack executor + shared navigation lease + victim Combat adapter.
-- Physics/animation callbacks are modeled; native appearance remains a game check.
local b=require('scripts.Requiem.balance_config')
local report=print
local function copy(t) if type(t)~='table' then return t end;local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r end
local vec={};vec.__index=vec
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vec)end
function vec.__add(a,c)return v(a.x+c.x,a.y+c.y,a.z+c.z)end
function vec.__sub(a,c)return v(a.x-c.x,a.y-c.y,a.z-c.z)end
function vec.__mul(a,c)if type(a)=='number'then return c*a end;return v(a.x*c,a.y*c,a.z*c)end
function vec:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local rot={};rot.__index=rot
local function rotation(y)return setmetatable({yaw=y},rot)end
function rot:inverse()return rotation(-self.yaw)end
function rot.__mul(a,c)return v(math.cos(a.yaw)*c.x-math.sin(a.yaw)*c.y,math.sin(a.yaw)*c.x+math.cos(a.yaw)*c.y,c.z)end
local function near(a,c)assert(math.abs(a-c)<1e-7,tostring(a)..' ~= '..tostring(c))end
local contacts=require('scripts.Requiem.predator_attack_contact')
local instance=0
local function scenario()
    instance=instance+1
    local s={now=0,owner=false,played={},packets={},hits={},playing={},paths={},rays=0,groupReads=0,aiTransitions={}}
    local cell={isExterior=true};cell.isInSameSpace=function(_,object)
        assert(object~=cell and object and object.cell,'Cell:isInSameSpace expects a GameObject, never another Cell')
        return object.cell==cell or (cell.isExterior and object.cell.isExterior==true)
    end
    s.a={id='hound-'..instance,recordId='nix-hound',position=v(0,-150),rotation=rotation(0),
        cell=cell,controls={},ai=true,ATTACK_TYPE={NoAttack=0},fatigue={current=200}}
    s.a.object=s.a
    function s.a:isValid()return not self.invalid end
    function s.a:enableAI(value)
        if self.ai~=value then s.aiTransitions[#s.aiTransitions+1]=value end
        self.ai=value
    end
    -- Reading hidden target transforms from the executor is an error. Only the
    -- modeled physical world and the victim-local adapter have its transform.
    s.target={id='target-'..instance,isValid=function()return true end}
    setmetatable(s.target,{__index=function(_,key)
        if key=='position' or key=='rotation'then error('hidden target '..key)end
    end})
    s.victim={id=s.target.id,position=v(0,0),cell=cell}
    function s.target:sendEvent(event,data)
        assert(event=='Requiem_PredatorAttackContact');s.packets[#s.packets+1]=data
    end
    local types={Actor={isDead=function(a)return a.dead==true end,canMove=function(a)return not a.immobile and not a.dead end,
        isSwimming=function(a)return a.swimming==true end,getPathfindingAgentBounds=function()return{halfExtents=v(15,15,20)}end,
        stats={dynamic={fatigue=function(a)return a.fatigue end}},EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()end},
        Player={},NPC={},Creature={objectIsInstance=function(a)return a==s.a end},Weapon={}}
    s.types=types
    s.a.type=types.Creature
    s.active={type='Combat',target=s.target}
    s.I={AI={getActivePackage=function()return s.active end,isFleeing=function()return s.fleeing end},
        Combat={ATTACK_SOURCE_TYPES={Melee='melee'},onHit=function(attack)s.hits[#s.hits+1]=attack end}}
    local keyHandlers,endHandlers,playHandlers={},{},{}
    s.anim={PRIORITY={Weapon=7},BLEND_MASK={All=15},
        isPlaying=function(_,group)return s.playing[group]==true end,
        hasGroup=function()s.groupReads=s.groupReads+1;return not s.missingGroup end,
        getTextKeyTime=function()return .4 end,
        cancel=function(_,group)s.playing[group]=nil end}
    s.I.AnimationController={addTextKeyHandler=function(_,fn)keyHandlers[#keyHandlers+1]=fn end,
        addAnimationEndedHandler=function(fn)endHandlers[#endHandlers+1]=fn end,
        addPlayBlendedAnimationHandler=function(fn)playHandlers[#playHandlers+1]=fn end,
        playBlendedAnimation=function(group,options)
            for i=#playHandlers,1,-1 do playHandlers[i](group,options)end
            s.played[#s.played+1]={group=group,options=options}
            s.playing[group]=true
        end}
    function s.key(key,group)for _,fn in ipairs(keyHandlers)do fn(group or s.played[#s.played].group,key)end end
    function s.stop()
        local group=s.played[#s.played].group;s.key('stop',group);s.playing[group]=nil
        for _,fn in ipairs(endHandlers)do fn(group,{completion=1})end
    end
    function s.foreign(group,skip)
        for i=#playHandlers,1,-1 do playHandlers[i](group,{skip=skip})end
        if not skip then s.playing[group]=true end
    end
    s.core={getSimulationTime=function()return s.now end,sendGlobalEvent=function()end}
    s.nearby={NAVIGATOR_FLAGS={Walk=1,UsePathgrid=8,OpenDoor=4},FIND_PATH_STATUS={Success=1},
        COLLISION_TYPE={World=1,HeightMap=2,Door=4},findPath=function(from,to)
            s.paths[#s.paths+1]=to;return 1,{from,to}
        end,castRay=function(from,to,options)
            assert(not options.radius and options.ignore==s.a)
            if options.collisionType then return{hit=true,hitPos=v(from.x,from.y,0)}end
            -- Navigation probes use the footprint's height; contact probes use
            -- the authored mouth height and must stop on the first collider.
            if from.z~=b.creatures.predatorTactics.attacks.contactHeight then return{hit=s.blockPath==true}end
            s.rays=s.rays+1
            if s.wall then return{hit=true,hitObject={},hitPos=from}end
            local delta=to-from;local target=s.victim.position+v(0,0,from.z)
            local rel=target-from;local along=(rel.x*delta.x+rel.y*delta.y)/(delta:length()^2)
            local point=from+delta*along
            if along>=0 and along<=1 and (target-point):length()<18 then
                return{hit=true,hitObject=s.target,hitPos=point}
            end
            return{hit=false}
        end}
    package.loaded['openmw.animation']=s.anim
    package.loaded['openmw.self']=s.a;package.loaded['openmw.types']=types
    package.loaded['openmw.interfaces']=s.I
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    package.loaded['scripts.Requiem.pure_bonuses']={get=function()return{attackSlowMultiplier=s.slow or 1}end}
    package.loaded['scripts.Requiem.marksman_weapon_class']={}
    -- The actual existing animation adapter composes ×1.20 and physical slow.
    dofile('scripts/Requiem/ranged_handling.lua')
    s.cfg=copy(b.creatures.predatorTactics)
    s.runner=require('scripts.Requiem.property_watch_run').new(s.a,s.nearby,types,{vector3=v},s.I,s.cfg,nil,nil,function()return s.owner end)
    s.action=require('scripts.Requiem.predator_attacks').new(s.a,s.nearby,types,{vector3=v},s.I,s.core,
        s.cfg.attacks,s.runner,function()return s.owner end)
    assert(s.action and s.groupReads==0,'do not query not-yet-initialized actor animations during script load')
    function s.advance(dt)
        if s.autoMove then
            s.a.position=s.a.position+s.a.rotation*v(0,(s.a.controls.movement or 0)*(s.moveSpeed or 182)*dt)
        end
        s.now=s.now+dt
    end
    function s.tick(dt,point,allow,frontal)
        s.advance(dt)
        return s.action.update({target=s.target,point=point or v(0,0),velocity=s.observedVelocity},dt,
            allow==nil and true or allow,frontal~=false)
    end
    function s.start()
        local count=#s.played
        for _=1,8 do s.tick(.05);if #s.played>count then return end end
        error('attack never started')
    end
    function s.drain()
        for _,packet in ipairs(s.packets)do contacts.receive(s.victim,packet,s.I,types,s.core,b)end
        s.packets={}
    end
    contacts.load(s.victim,nil)
    return s
end

local s=scenario();s.start()
assert(s.played[1].group=='attack1' and not s.a.ai and s.a.controls.use==0)
near(s.played[1].options.speed,1.2);near(s.a.fatigue.current,195)
s.key('hit');s.key('Hit');s.key('attack1: hit');assert(#s.packets==1,'one contact despite repeated hit callbacks')
local packet=s.packets[1];s.drain();assert(#s.hits==1 and s.hits[1].damage.health==55)
assert(s.hits[1].sourceType=='melee' and s.hits[1].strength==b.combat.attackModes.normalSyntheticStrength)
assert(not contacts.receive(s.victim,packet,s.I,s.types,s.core,b),'no duplicate defense roll/damage')
local savedContacts=contacts.save(s.victim,s.core,b);contacts.load(s.victim,savedContacts)
assert(not contacts.receive(s.victim,packet,s.I,s.types,s.core,b),'current-load receipt consumes a previously delivered hit')
s.stop();assert(not s.a.ai,'recovery retains the exact same lease')
s.tick(.25);s.start();assert(s.played[#s.played].group=='attack1')
s.key('hit');s.stop();s.tick(.25);s.start()
assert(s.played[#s.played].group=='attack2','two ordinary bites select a deliberate power bite')
near(s.played[#s.played].options.speed,.65*1.2);s.key('hit');s.drain()
assert(s.hits[#s.hits].damage.health==85 and s.hits[#s.hits].strength==b.combat.attackModes.powerSyntheticStrength)
local savedPower=s.action.save();assert(savedPower.powerRemaining>0)
s.stop();s.tick(.6);s.start();assert(s.played[#s.played].group=='attack1','power cooldown prevents repeated heavy bites')
local restored=scenario();restored.action.recover(savedPower)
near(restored.action.save().powerRemaining,savedPower.powerRemaining)
restored.now=restored.now+1
near(restored.action.save().powerRemaining,savedPower.powerRemaining-1)

-- Geometry miss consumes the opportunity; later target return cannot replay it.
s=scenario();s.start();s.victim.position=v(500,0);s.key('hit');assert(#s.packets==0)
s.victim.position=v(0,0);s.key('hit');assert(#s.packets==0)
s=scenario();s.start();s.wall=true;s.key('hit');assert(#s.packets==0,'wall blocks every forward contact ray')
s=scenario();s.start();s.victim.position=v(0,500);s.key('hit');assert(#s.packets==0,'out of reach')

-- Measured forward displacement earns a run attack; run input alone never does.
s=scenario();s.a.position=v(0,-320);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
for _=1,15 do
    s.tick(.05)
    if not s.a.ai and #s.played==0 then assert(s.a.controls.movement>0,'running acquisition preserves forward approach')end
    if #s.played>0 then break end
end
assert(s.played[#s.played].group=='attack3' and s.a.controls.movement>0 and s.a.controls.sideMovement==0)
local goal=s.paths[#s.paths];near(goal.y,-s.cfg.attacks.runningStopDistance)
s.tick(.05,v(80,0));near(s.paths[#s.paths].x,goal.x)
s.tick(.05);s.key('hit');s.drain();assert(s.hits[1].damage.health==75)
s=scenario();s.a.position=v(0,-280);s.a.controls.run=true
for _=1,8 do s.tick(.1)end;assert(#s.played==0,'holding run while stationary is not momentum')
s=scenario();s.a.controls.run=true;s.start()
assert(s.played[1].group=='attack1','a stationary close actor cannot acquire the running bonus')

-- Earned forward travel can select the running bite inside normal start range.
s=scenario();s.a.position=v(0,-300);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
for _=1,8 do s.tick(.05,nil,false)end
s.start();assert(s.played[1].group=='attack3','melee range must not discard an earned running bite')

-- Do not commit a charge that copied target velocity already puts out of reach.
s=scenario();s.a.position=v(0,-320);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
for _=1,4 do s.tick(.05,nil,false)end
s.observedVelocity=v(0,500)
for _=1,3 do s.tick(.05)end
assert(#s.played==0,'forecast rejects a futile running windup while the target recedes')

-- A flank's running-only permission never sneaks in a stationary normal bite.
s=scenario()
for _=1,8 do s.tick(.05,nil,'running')end
assert(#s.played==0,'side routing grants only an earned running attack before approach')
s=scenario();s.a.position=v(0,-320);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
for _=1,10 do s.tick(.05,nil,'running');if #s.played>0 then break end end
assert(s.played[1] and s.played[1].group=='attack3','flank permission accepts actual running momentum')
s=scenario();s.a.position=v(0,-320);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1;s.a.fatigue.current=10
for _=1,10 do s.tick(.05,nil,'running')end
assert(#s.played==0,'running-only flank permission cannot downgrade to a stationary normal bite')

-- A real sidestep after commitment changes physical contact, never the frozen goal.
s=scenario();s.a.position=v(0,-320);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
s.start();assert(s.played[1].group=='attack3')
local frozenRun=s.paths[#s.paths]
s.victim.position=v(160,0);s.tick(.05,v(160,0));s.key('hit')
near(s.paths[#s.paths].x,frozenRun.x);near(s.paths[#s.paths].y,frozenRun.y)
assert(#s.packets==0,'committed charge remains dodgeable')
s.victim.position=v(0,0);s.key('hit');assert(#s.packets==0,'a running miss cannot replay contact')

-- Range is revalidated before animation/cost, after the native-AI settle.
s=scenario();s.tick(.05);s.tick(.1,v(0,500))
assert(#s.played==0 and s.a.fatigue.current==200,'no stationary bite starts after the target left start range')

-- An already queued native bite settles before an owned clip can begin.
s=scenario();s.tick(.05);s.playing.attack3=true
for _=1,5 do s.tick(.05)end;assert(#s.played==0 and not s.a.ai)
s.playing.attack3=nil;s.start();assert(#s.played==1)
s.foreign('attack2');s.key('hit','attack1');assert(#s.packets==0 and s.a.ai,'foreign native action cancels our pending hit')
s=scenario();s.start();s.foreign('hit1',true);s.key('hit')
assert(#s.packets==1 and not s.a.ai,'suppressed NONE reaction does not interrupt an attack')
s=scenario();s.start();s.playing.attack1=nil;s.tick(.05);s.key('hit');s.stop()
assert(#s.packets==1 and not s.a.ai,'queued hit/stop delivery survives one missing-playback update')
s=scenario();s.start();s.playing.attack1=nil;s.tick(.05);s.tick(.2)
assert(s.a.ai and #s.packets==0,'missing playback without callbacks releases the lease')

-- Lost evidence/control/death/reactions, current save and unsupported variants.
for _,reason in ipairs({'lost','other','dead','reaction'})do
    s=scenario();s.start()
    if reason=='lost'then s.action.cancel('lost-sight');s.runner.release()
    elseif reason=='other'then s.owner=true;s.a.controls.movement=.4;s.a.controls.use=17;s.a.ai=false;s.tick(.1)
    elseif reason=='dead'then s.a.dead=true;s.tick(.1)
    else s.foreign('hit1')end
    s.key('hit','attack1');assert(#s.packets==0,reason)
    if reason=='other'then assert(s.a.controls.movement==.4 and s.a.controls.use==17 and not s.a.ai)
    else assert(s.a.ai)end
end
s=scenario();s.start();s.key('hit');local saved=s.action.save();local count=#s.packets
s.action.recover(saved);s.runner.recover(true);s.runner.release();s.key('hit','attack1')
assert(#s.packets==count and s.a.ai and not s.playing.attack1,'load aborts our in-flight clip without hit replay')
assert(s.action.save().serial==saved.serial)
s=scenario();s.slow=.85;s.start();near(s.played[1].options.speed,1.2*.85)
s=scenario();s.a.recordId='nix-hound blighted'
assert(not require('scripts.Requiem.predator_attacks').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
    s.cfg.attacks,s.runner,function()return false end),'blighted disease route stays native in this prototype')

-- Invalid, stale, wrong-variant and out-of-range events cannot enter Combat.
s=scenario();s.start();s.key('hit');packet=s.packets[1]
for _,change in ipairs({{time=-10},{time=0/0},{serial=0},{variant='invalid'},{attacker={isValid=function()return false end}}})do
    local candidate={};for k,value in pairs(packet)do candidate[k]=value end
    for k,value in pairs(change)do candidate[k]=value end
    assert(not contacts.receive(s.victim,candidate,s.I,s.types,s.core,b))
end
s.victim.position=v(0,1000);assert(not contacts.receive(s.victim,packet,s.I,s.types,s.core,b))
s.victim.position=v(0,0);s.a.cell={isExterior=false}
assert(not contacts.receive(s.victim,packet,s.I,s.types,s.core,b),'interior in another space cannot resolve contact')
s.a.cell={isExterior=true}
assert(contacts.receive(s.victim,packet,s.I,s.types,s.core,b),'adjacent exterior cells still share world space')

-- Actual parent tactic: a completed bite transfers the same lease to a flank;
-- pack front pressure keeps selecting attacks and current-load restores AI.
for _,frontal in ipairs({false,true})do
    s=scenario()
    local tactic=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
        s.cfg,function()return s.owner end)
    local function tick(dt)
        s.now=s.now+dt;tactic.observe({target=s.target,point=v(0,0),facing=0});tactic.update(dt)
    end
    tick(.05)
    if frontal then tactic.slot({target=s.target,slot=1,count=3,angleDegrees=0,expiresAt=100})end
    for _=1,5 do tick(.05)end
    assert(#s.played==1 and not s.a.ai and tactic.isOwned())
    s.key('hit');s.stop();tick(.25)
    assert(tactic.isOwned() and not s.a.ai,'no native-AI gap after recovery')
    if frontal then
        for _=1,5 do tick(.05)end
        assert(#s.played==2,'frontal hound keeps controlled bite pressure')
        local saved=tactic.save();assert(saved.attacks.serial>=2)
        tactic.recover(saved);assert(s.a.ai and not tactic.isOwned())
    else assert(#s.paths>0,'solo bite yields to the existing flank path')end
    tactic.observe(nil);tactic.update(.1);assert(s.a.ai and not tactic.isOwned())
end
-- Retreat during acquisition returns to owned pursuit; it must not toggle AI
-- every ~0.2s or replay an animation/Fatigue cost that never committed.
s=scenario()
local retreatTactic=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
    s.cfg,function()return s.owner end)
local function retreatTick(point)
    s.advance(.05);retreatTactic.observe({target=s.target,point=point,facing=0});retreatTactic.update(.05)
end
for _=1,5 do
    retreatTick(v(0,0));retreatTick(v(0,100))
    assert(retreatTactic.isOwned() and not s.a.ai and s.a.controls.movement>0,
        'aborted bite resumes forward pursuit under the same lease')
    assert(#s.aiTransitions==1 and s.aiTransitions[1]==false,'retreat cannot release/reacquire native AI')
end
assert(#s.played==0 and s.a.fatigue.current==200,'aborted acquisitions cost no Fatigue and play no clip')
retreatTactic.observe(nil);assert(s.a.ai and not retreatTactic.isOwned(),'real sight loss still releases pursuit')

-- The same handoff applies to a running plan that becomes unreachable before
-- its clip starts. The frontal slot gives it a straight measured approach.
s=scenario();s.a.position=v(0,-420);s.autoMove=true;s.moveSpeed=300;s.a.controls.movement=1
local runRetreat=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
    s.cfg,function()return s.owner end)
local function runRetreatTick(point)
    s.advance(.05);runRetreat.observe({target=s.target,point=point,facing=0});runRetreat.update(.05)
end
runRetreatTick(v(0,0));runRetreat.slot({target=s.target,slot=1,count=3,angleDegrees=0,expiresAt=100})
while -s.a.position.y>s.cfg.attacks.runningStartDistance do runRetreatTick(v(0,0))end
assert(#s.played==0,'running clip is still settling')
runRetreatTick(v(0,1000))
assert(runRetreat.isOwned() and #s.aiTransitions==1 and s.a.controls.movement>0,
    'unreachable running plan returns to the same owned forward approach')
assert(#s.played==0 and s.a.fatigue.current==200)
runRetreat.recover(runRetreat.save());assert(s.a.ai and not runRetreat.isOwned(),'load releases an aborted approach')

-- At collision distance recovery must keep controlled pressure instead of
-- requesting an ineligible flank and toggling native AI between every bite.
s=scenario();s.a.position=v(0,-100)
local closeTactic=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
    s.cfg,function()return s.owner end)
local function closeTick(dt)
    s.now=s.now+dt;closeTactic.observe({target=s.target,point=v(0,0),facing=0});closeTactic.update(dt)
end
for _=1,6 do closeTick(.05)end
for _=1,2 do
    s.key('hit');s.stop();closeTick(.25)
    assert(closeTactic.isOwned() and not s.a.ai and #s.paths==0,'point-blank recovery never backs out or releases AI')
    for _=1,4 do closeTick(.05)end
end
assert(#s.played==3 and s.played[3].group=='attack2','close pressure retains deliberate normal/normal/power selection')
closeTactic.release()

-- Actual parent + navigation + displacement: side arc closes into a charge
-- without returning to native AI or requiring a completed circle first.
s=scenario();s.a.position=v(0,650);s.a.rotation=rotation(math.pi);s.autoMove=true;s.moveSpeed=167.25
local messages={}
local sideTactic=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,
    s.cfg,function()return s.owner end,function(message)messages[#messages+1]=message end)
for _=1,160 do
    local point=s.paths[#s.paths]
    if point then
        local delta=point-s.a.position
        if delta:length()>0 then s.a.rotation=rotation(math.atan2(-delta.x,delta.y))end
    end
    s.advance(.05);sideTactic.observe({target=s.target,point=v(0,0),facing=0});sideTactic.update(.05)
    if #s.played>0 then break end
end
assert(s.played[1] and s.played[1].group=='attack3','a real forward side approach selects running attack')
assert(table.concat(messages,'\n'):find('ATTACK_APPROACH | from=flank',1,true),'side route turns inward toward the bite')
assert(#s.aiTransitions==1 and s.aiTransitions[1]==false,'flank, approach and charge share one uninterrupted lease')
assert(s.a.controls.sideMovement==0,'side entry never requests lateral locomotion')
assert(not sideTactic.keepTurnLeg(),'a committed attack cannot borrow frozen-leg movement permission')
for _=1,7 do
    s.advance(.05);sideTactic.observe({target=s.target,point=v(0,0),facing=0});sideTactic.update(.05)
end
s.key('hit');s.drain();assert(s.hits[1] and s.hits[1].damage.health==75,'side charge reaches a real contact with fixed running damage')
sideTactic.observe(nil);assert(s.a.ai and not sideTactic.isOwned(),'lost sight cancels side-entry charge')
report('PASS: actual owned normal/power/run selection, measured momentum/frozen path, one hit-key contact, misses/walls, tempo/slow, shared Combat/receipts, native arbitration, parent flank/front handoff and current-save cancellation')
