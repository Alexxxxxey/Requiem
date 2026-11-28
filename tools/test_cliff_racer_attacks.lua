-- The real shared executor/resolver/receiver, with public animation and physics
-- boundaries modeled. Native flying movement/poses require a separate game check.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.creature_attack_profiles')
local contacts=require('scripts.Requiem.predator_attack_contact')
local function clone(t)
    if type(t)~='table' then return t end
    local r={};for k,value in pairs(t)do r[k]=clone(value)end;return r
end
local b=clone(balance)
-- Isolate the contact contract from the tactic's independently tuned speeds.
b.creatures.cliffRacers={enabled=true,profilesByRecordId={['cliff racer']='ordinary',
    ['cliff racer_diseased']='ordinary',['cliff racer_blighted']='blighted'},
    profiles={ordinary={attacksEnabled=true},blighted={attacksEnabled=true}},
    attacks={enabled=true,contactGeometry='flightRay',nativeDiseaseContact=true,
        nativeFatigue=true,normalVariants={'swoop'},reach=140,contactHeight=0,
        rayAnglesDegrees={0,-10,10},contactTtl=.5,receiverRangeTolerance=100,
        animationTimeoutSeconds=5,playbackStartGraceSeconds=.15,
        swoop={group='attack2',attackType=0,speed=1,recoverySeconds=.2,fatigueCost=0}}}
for _,entry in ipairs({{'cliff racer',40},{'cliff racer_diseased',40},{'cliff racer_blighted',58}})do
    local cfg=assert(profiles.resolve(entry[1],b))
    assert(cfg.recordId==entry[1] and cfg.contactGeometry=='flightRay' and cfg.swoop.damage==entry[2])
    assert(cfg.swoop~=b.creatures.cliffRacers.attacks.swoop,'damage must not mutate central animation config')
end
assert(profiles.resolve('oaab_cliff_racer',b)==nil and profiles.resolve('cliff racer_dead',b)==nil)
local disabled=clone(b);disabled.creatures.cliffRacers.enabled=false
assert(profiles.resolve('cliff racer',disabled)==nil)
disabled=clone(b);disabled.creatures.cliffRacers.attacks.enabled=false
assert(profiles.resolve('cliff racer',disabled)==nil)
local changed=clone(b);changed.creatures.animalBalance.families.cliffRacer.damage=60
assert(profiles.resolve('cliff racer_blighted',changed).swoop.damage==87)
assert(profiles.resolve('cliff racer_blighted',b).swoop.damage==58,'override caches cannot leak')
for _,id in ipairs({'cliff racer','cliff racer_diseased','cliff racer_blighted'})do
    local cfg=assert(profiles.resolve(id),'actual central flight config is required')
    assert(cfg.contactGeometry=='flightRay' and cfg.normalVariants[1]=='swoop')
    assert(cfg.swoop.damage==profiles.resolve(id,b).swoop.damage)
end

local vec={};vec.__index=vec
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vec)end
function vec.__add(a,c)return v(a.x+c.x,a.y+c.y,a.z+c.z)end
function vec.__sub(a,c)return v(a.x-c.x,a.y-c.y,a.z-c.z)end
function vec.__mul(a,c)if type(a)=='number'then return c*a end;return v(a.x*c,a.y*c,a.z*c)end
function vec:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local rot={};rot.__index=rot
local function rotation(pitch)return setmetatable({pitch=pitch or 0},rot)end
function rot.__mul(a,c)
    return v(c.x,math.cos(a.pitch)*c.y-math.sin(a.pitch)*c.z,
        math.sin(a.pitch)*c.y+math.cos(a.pitch)*c.z)
end
local function near(a,c)assert(math.abs(a-c)<1e-6,tostring(a)..' ~= '..tostring(c))end
local sequence=0
local function fixture(recordId,configuredBalance)
    configuredBalance=configuredBalance or b
    sequence=sequence+1
    local s={now=10,owned=true,packets={},hits={},played={},playing={},rays={},actual=v(0,0,70),
        movementWrites=0,fatigue={current=100},diseases={},effects={}}
    local cell={};function cell:isInSameSpace(actor)return actor.cell==self end
    s.self={id='flying-source-'..sequence,recordId=recordId or 'cliff racer',cell=cell,
        position=v(0,-80,70),rotation=rotation(),fatigue=s.fatigue,kind='creature'}
    s.self.object=s.self
    function s.self:isValid()return not s.invalidSource end
    s.target={id='flying-target-'..sequence,cell=cell,isValid=function()return not s.invalidTarget end}
    setmetatable(s.target,{__index=function(_,key)
        if key=='position' or key=='rotation' then error('executor read hidden live target '..key)end
    end})
    function s.target:sendEvent(event,data)
        assert(event=='Requiem_PredatorAttackContact');s.packets[#s.packets+1]=data
    end
    s.victim={id=s.target.id,position=s.actual,cell=cell}
    local active={type='Combat',target=s.target}
    local spells={}
    function spells:add(id)s.diseases[#s.diseases+1]=id;self[id]=true end
    s.types={Creature={objectIsInstance=function(actor)return actor.kind=='creature'end},
        NPC={},
        Player={objectIsInstance=function()return false end},
        Actor={isDead=function(actor)return actor.dead==true end,
            canMove=function()return not s.immobile end,isSwimming=function()return s.swimming end,
            EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return s.weapon end,
            getCapacity=function()return 100 end,getEncumbrance=function()return 25 end,
            stats={dynamic={fatigue=function()return s.fatigue end}},
            spells=function(actor)return actor==s.self and (s.carriers or {}) or spells end,
            activeEffects=function()return{getEffect=function()return{magnitude=0}end}end}}
    s.I={AI={getActivePackage=function()return s.foreignPackage or active end,
        isFleeing=function()return s.fleeing end},
        Combat={ATTACK_SOURCE_TYPES={Melee='melee'},onHit=function(hit)s.hits[#s.hits+1]=hit end}}
    local keys,ends,plays={},{},{}
    s.I.AnimationController={addTextKeyHandler=function(_,fn)keys[#keys+1]=fn end,
        addAnimationEndedHandler=function(fn)ends[#ends+1]=fn end,
        addPlayBlendedAnimationHandler=function(fn)plays[#plays+1]=fn end,
        playBlendedAnimation=function(group,options)
            if s.playError then error('missing native animation')end
            for _,fn in ipairs(plays)do fn(group,options)end
            s.played[#s.played+1]={group=group,options=options};s.playing[group]=true
        end}
    package.loaded['openmw.animation']={PRIORITY={Weapon=7},BLEND_MASK={All=15},
        hasGroup=function()return not s.missingGroup end,getTextKeyTime=function(_,key)
            if s.missingKey then return nil end
            return key:find(': hit',1,true) and (s.keyHit or 1.1) or (s.keyStart or 0)
        end,
        getCurrentTime=function()return s.trackTime end,getSpeed=function()return s.playSpeed end,
        isPlaying=function(_,group)return s.playing[group]==true end,
        cancel=function(_,group)s.playing[group]=nil;s.cancels=(s.cancels or 0)+1 end}
    local function sphere(from,to,center,radius)
        local d=to-from;local rel=from-center
        local length=d:length()^2;local dot=rel.x*d.x+rel.y*d.y+rel.z*d.z
        local discriminant=dot*dot-length*(rel:length()^2-radius*radius)
        if discriminant<0 then return end
        local t=(-dot-math.sqrt(discriminant))/length
        if t>=0 and t<=1 then return t,from+d*t end
    end
    s.nearby={castRay=function(from,to,options)
        assert(options.ignore==s.self)
        s.rays[#s.rays+1]={from=from,to=to}
        if s.rayError then error('physics unavailable')end
        if s.wall then return{hit=true,hitObject={},hitPos=(from+to)*.5}end
        local _,point=sphere(from,to,s.actual,20)
        return{hit=point~=nil,hitObject=point and s.target,hitPos=point}
    end}
    s.runner={isOwned=function()return s.owned end,
        hold=function()error('flight attack must not stop flight')end,
        update=function()error('flight attack must not steer flight')end,
        release=function()error('flight attack must not release parent navigation')end}
    s.core={getSimulationTime=function()return s.now end,
        getGMST=function(name)
            if name=='fFatigueAttackBase' then return 5 end
            if name=='fFatigueAttackMult' then return 4 end
            assert(name=='fDiseaseXferChance');return 100
        end,magic={EFFECT_TYPE={},SPELL_TYPE={Disease='disease',Blight='blight',Ability='ability'}}}
    s.core.magic.EFFECT_TYPE={ResistCommonDisease='resistcommon',WeaknessToCommonDisease='weakcommon'}
    s.cfg=assert(profiles.resolve(s.self.recordId,configuredBalance))
    s.action=assert(require('scripts.Requiem.predator_attacks').new(s.self,s.nearby,s.types,{vector3=v},
        s.I,s.core,s.cfg,s.runner,function()return s.otherOwner==true end))
    function s.context()return{target=s.target,point=v(0,0,70),fresh=not s.stale,moving=s.moving==true}end
    function s.strike()return s.action.strike(s.context())end
    function s.tick(dt)s.now=s.now+dt;return s.action.updateFlight(s.context(),dt)end
    function s.key(key,group)for _,fn in ipairs(keys)do fn(group or 'attack2',key)end end
    function s.foreign(group)
        for _,fn in ipairs(plays)do fn(group,{})end;s.playing[group]=true
    end
    function s.finish(completion)
        s.playing.attack2=nil
        for _,fn in ipairs(ends)do fn('attack2',{completion=completion or 1})end
    end
    function s.receive(packet)
        s.victim.position=s.actual
        return contacts.receive(s.victim,packet or s.packets[#s.packets],s.I,s.types,s.core,configuredBalance)
    end
    contacts.load(s.victim,nil)
    return s
end

-- Public animation clocks use absolute KF track time, not elapsed group time.
-- Respect the active speed and fail closed on native nil/missing keys.
local clock=fixture();clock.keyStart=6.7;clock.keyHit=7.5
near(clock.action.flightPlan().secondsToHit,.8)
assert(clock.strike());clock.trackTime=7.1;clock.playSpeed=2
near(clock.action.status().secondsToHit,.2)
clock.playSpeed=0;assert(clock.action.status().secondsToHit==nil,'paused animation invented a remaining Hit time')
clock=fixture();clock.missingKey=true
assert(clock.action.flightPlan()==nil and not clock.strike() and #clock.played==0,
    'nil native Hit key must not start an unplanned animation')

-- Moving bites preserve the complete visible clip/keys and derive speed from
-- the desired windup. They do not seek past the intro or change shared config.
local fast=fixture(nil,balance);fast.keyStart=6.733333588;fast.keyHit=7.533333302;fast.moving=true
local movingPlan=assert(fast.action.flightPlan(fast.context()))
near(movingPlan.secondsToHit,balance.creatures.cliffRacers.attacks.swoop.movingWindupSeconds)
near(movingPlan.speed,(fast.keyHit-fast.keyStart)/movingPlan.secondsToHit)
assert(fast.strike())
local options=fast.played[1].options
near(options.speed,movingPlan.speed)
assert(options.startKey=='start' and options.stopKey=='stop' and options.blendMask==15 and options.startPoint==nil,
    'moving bite skipped visible keys or lost full-body controllers')
near(profiles.resolve('cliff racer').swoop.speed,balance.creatures.cliffRacers.attacks.swoop.speed)
fast.tick(.05);near(fast.action.status().secondsToHit,movingPlan.secondsToHit-.05)
local savedFast=fast.action.save();fast.action.recover(savedFast);fast.key('hit')
assert(#fast.packets==0 and not fast.action.isActive(),'current load replayed an accelerated bite')

-- Extra stationary acquisition uses the exact same short ray geometry but is
-- read-only. No attack serial, playback, payment or contact is created here.
local probe=fixture(nil,balance)
assert(probe.action.canFlightContact(probe.context()))
assert(#probe.packets==0 and #probe.played==0 and probe.fatigue.current==100 and probe.action.save().serial==0)
probe.stale=true;local rayCount=#probe.rays
assert(not probe.action.canFlightContact(probe.context()) and #probe.rays==rayCount)
probe.stale=false;probe.wall=true
assert(not probe.action.canFlightContact(probe.context()) and #probe.packets==0)

-- Exercise the actual central close-contact tuning, not only the isolated
-- executor profile above. Physical rays must reach the body surface; neither
-- the receipt's old center tolerance nor later body/root movement grants range.
for _,recordId in ipairs({'cliff racer','cliff racer_diseased','cliff racer_blighted'})do
    local actual=fixture(recordId,balance)
    actual.self.position=v(0,-actual.cfg.reach-20+1,70)
    assert(actual.strike());actual.key('hit')
    assert(#actual.packets==1 and actual.packets[1].rayOrigin)
    near((actual.packets[1].hitPos-actual.packets[1].rayOrigin):length(),actual.cfg.reach-1)
    -- Receipt delivery follows the actor-local Hit. Feet far below the witnessed
    -- contact and a moved source cannot retrospectively turn it into a miss.
    actual.self.position=v(1000,1000,1000)
    actual.victim.position=v(0,0,-1000)
    assert(contacts.receive(actual.victim,actual.packets[1],actual.I,actual.types,actual.core,balance)
        and #actual.hits==1,'valid physical flight witness was replaced by a later root-distance test')
    actual=fixture(recordId,balance)
    actual.self.position=v(0,-actual.cfg.reach-20-1,70)
    assert(actual.strike());actual.key('hit')
    assert(#actual.packets==0 and actual.action.status().hit,'outside ray range acquired a contact')
end
for _,reason in ipairs({'missing-origin','nan-origin','far-origin','far-hit','nan-hit'})do
    local actual=fixture(nil,balance)
    assert(actual.strike());actual.key('hit');assert(#actual.packets==1)
    local packet=actual.packets[1]
    if reason=='missing-origin'then packet.rayOrigin=nil
    elseif reason=='nan-origin'then packet.rayOrigin=v(0/0,0,0)
    elseif reason=='far-origin'then packet.rayOrigin=v(0,-1000,70)
    elseif reason=='far-hit'then packet.hitPos=v(0,1000,70)
    else packet.hitPos=v(0,0,0/0)end
    assert(not actual.receive(packet) and #actual.hits==0,reason..' bypassed the bounded flight witness')
end

local s=fixture();assert(s.strike() and s.action.isActive())
assert(not s.strike(),'one pass cannot begin a second animation')
near(s.fatigue.current,94)
assert(s.played[1].group=='attack2' and s.played[1].options.speed==1)
s.foreign('fly');assert(s.action.isActive(),'ordinary locomotion must not interrupt the strike')
s.key('hit');s.key('attack2: hit')
assert(#s.packets==1 and s.action.status().hit and s.action.status().connected)
assert(s.receive() and #s.hits==1 and s.hits[1].damage.health==40)
assert(s.hits[1].requiemOwnedCreature and s.hits[1].strength==b.combat.attackModes.normalSyntheticStrength)
assert(not s.receive(),'duplicate contact must not enter Combat twice')
local receipt=contacts.save(s.victim,s.core,b);contacts.load(s.victim,receipt)
assert(not s.receive(),'current-save receipt must survive receiver reload')
s.key('stop');s.finish();assert(s.tick(.25)==false)
assert(s.action.status().finished and s.action.status().connected,'parent can observe the completed pass outcome')
s=fixture();assert(not s.tick(.05) and #s.played==0,'flight updates cannot automatically launch a new pass')
s.missingGroup=true;assert(not s.strike() and s.owned,'missing animation leaves parent flight authority intact')
s=fixture();s.playError=true;assert(not s.strike() and not s.action.isActive() and s.owned)

for _,reason in ipairs({'range','wall','different-space','physics'})do
    s=fixture();assert(s.strike())
    if reason=='range'then s.actual=v(0,300,70)
    elseif reason=='wall'then s.wall=true
    elseif reason=='different-space'then s.target.cell={}
    else s.rayError=true end
    s.key('hit');assert(#s.packets==0 and s.action.status().hit and not s.action.status().connected,reason)
    s.actual=v(0,0,70);s.wall=false;s.rayError=false;s.target.cell=s.self.cell;s.key('hit')
    assert(#s.packets==0,'a failed Hit cannot be retried during that pass')
end
s=fixture();s.self.rotation=rotation(math.rad(20));s.actual=v(0,0,99)
assert(s.strike());s.key('hit')
assert(#s.packets==1 and s.rays[1].to.z>s.rays[1].from.z,'flight contact must preserve pitch in the physical ray')

for _,reason in ipairs({'lease','stale','target','dead','immobile','flee','foreign-owner','foreign-target'})do
    s=fixture()
    if reason=='lease'then s.owned=false
    elseif reason=='stale'then s.stale=true
    elseif reason=='target'then s.invalidTarget=true
    elseif reason=='dead'then s.self.dead=true
    elseif reason=='immobile'then s.immobile=true
    elseif reason=='flee'then s.fleeing=true
    elseif reason=='foreign-owner'then s.otherOwner=true
    else s.foreignPackage={type='Combat',target={}}end
    assert(not s.strike() and #s.played==0,reason..' must not acquire an attack')
end
for _,reason in ipairs({'lost-lease','stale','interrupted','foreign-spell','lost-playback'})do
    s=fixture();assert(s.strike())
    if reason=='lost-lease'then s.owned=false;s.tick(.05)
    elseif reason=='stale'then s.stale=true;s.tick(.05)
    elseif reason=='interrupted'then s.finish(.5)
    elseif reason=='foreign-spell'then s.foreign('spellcast')
    else s.playing.attack2=nil;s.tick(.05);s.tick(.2)end
    s.key('hit');assert(not s.action.isActive() and #s.packets==0,reason..' emitted a late contact')
end
s=fixture();assert(s.strike());local saved=s.action.save();s.action.recover(saved)
s.key('hit');assert(#s.packets==0 and not s.action.isActive(),'current load aborts in-flight contact')
assert(s.strike() and s.action.status().serial==saved.serial+1,'serials survive without replaying a clip')
s.key('hit');assert(#s.packets==1)

-- Native/foreign attacks retain their own control and observed animation. Their
-- suppressed native contact is replaced once at its actual Hit, including all
-- native attack groups, without changing the new foreign animation's playback.
for _,group in ipairs({'attack1','attack2','attack3'})do
    s=fixture('cliff racer_diseased');s.owned=false
    s.carriers={{id='carrier',name='Carrier',type='disease',effects={}}}
    s.foreign(group);s.key('hit',group);s.key('hit',group)
    assert(#s.packets==1 and s.packets[1].nativeObserved and s.receive())
    assert(#s.hits==1 and #s.diseases==1 and s.diseases[1]=='carrier')
    assert(not s.receive() and #s.diseases==1,'receipt prevents duplicate infection')
    assert(profiles.ownsNativeContact(s.self,s.types,b),'native success must be suppressed before engine disease/block/shield effects')
    s.weapon={};assert(not profiles.ownsNativeContact(s.self,s.types,b),'equipped foreign weapons retain native contact authority')
end
s=fixture();assert(s.strike());s.foreign('attack2');s.key('hit')
assert(#s.packets==1 and s.packets[1].nativeObserved and s.playing.attack2,
    'same-group foreign animation wins and cannot be cancelled with the old owned playback')
s=fixture('cliff racer_blighted');assert(s.strike());s.key('hit');assert(s.receive() and s.hits[1].damage.health==58)

-- The existing real accuracy consumer must apply its early native-success
-- suppression to all three resolved sources. Merely rejecting a later Lua
-- native Hit would still permit native diseases/block/shield side effects.
for _,id in ipairs({'cliff racer','cliff racer_diseased','cliff racer_blighted'})do
    s=fixture(id)
    s.types.Actor.isInActorsProcessingRange=function()return true end
    s.types.Actor.activeEffects=function()return{modify=function(_,delta,effect)
        s.effects[effect]=(s.effects[effect] or 0)+delta
    end}end
    local modules={['openmw.self']=s.self,['openmw.types']=s.types,['openmw.interfaces']={},
        ['openmw.core']={magic={EFFECT_TYPE={FortifyAttack='attack',Sanctuary='sanctuary'}}},
        ['scripts.Requiem.balance_config']=balance,['scripts.Requiem.creature_attack_profiles']=profiles,
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}}
    local chunk=assert(loadfile('scripts/Requiem/combat_accuracy.lua'))
    setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}))
    local api=chunk();api.engineHandlers.onUpdate(.016)
    near(s.effects.attack,-balance.combat.meleeContact.nativeMissPenalty)
    api.engineHandlers.onUpdate(.016)
    near(s.effects.attack,-balance.combat.meleeContact.nativeMissPenalty)
end
print('Cliff Racer attacks: PASS (shared owned animation, pitched Hit fan, once-only receipt/Combat/disease, no flight writes, current load and native suppression)')
