-- Owned small-animal bites use physical surface distance and the existing
-- Predator executor/runner lease. Physics is modeled; native timing is separate.
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local rotation={};rotation.__index=rotation
local function rot(yaw)return setmetatable({yaw=yaw or 0},rotation)end
function rotation:inverse()return rot(-self.yaw)end
function rotation.__mul(a,b)
    return v(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,
        math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)
end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function fixture(reach,actualRunner,recordId)
    local s={now=0,playing={},played={},packets={},paths={},log={},actual=v(0,100),
        owned=false,positionReads=0,canReadPosition=false}
    local cell={}
    cell.isInSameSpace=function(_,actor)return actor.cell==cell end
    s.self={recordId=recordId or 'rat_diseased',position=v(0,0),rotation=rot(),cell=cell,fatigue={current=100}}
    s.self.object=s.self
    if actualRunner then
        s.self.controls={};s.self.ATTACK_TYPE={NoAttack=0,Any=1};s.self.ai=true
        function s.self:enableAI(enabled)self.ai=enabled end
    end
    function s.self:getBoundingBox()
        local scale=s.bodyScale or 1
        return{center=self.position+v(0,0,20*scale),halfSize=v((s.visualWidth or 20)*scale,(s.visualWidth or 20)*scale,20*scale)}
    end
    s.target={cell=cell,isValid=function()return not s.invalid end}
    setmetatable(s.target,{__index=function(_,key)
        if key=='position' then
            s.positionReads=s.positionReads+1
            assert(s.canReadPosition,'only actual Hit may read live target position')
            return s.actual
        end
    end})
    function s.target:sendEvent(event,data)
        assert(event=='Requiem_PredatorAttackContact');s.packets[#s.packets+1]=data
    end
    local active={type='Combat',target=s.target}
    local types={Actor={isDead=function(a)return a.dead==true end,
        canMove=function()return not s.immobile end,isSwimming=function()return s.swimming end,
        EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return s.weapon end,
        getCapacity=function()return 100 end,getEncumbrance=function()return 25 end,
        getPathfindingAgentBounds=function()return{halfExtents=v(10,10,20)}end,
        stats={dynamic={fatigue=function(a)return a.fatigue end}}}}
    local keys,ends,plays={},{},{}
    local I={Combat={isRequiemCreatureAttackReady=function()return not s.cooling end},
        AI={getActivePackage=function()return s.foreignPackage or active end,isFleeing=function()return false end},
        AnimationController={addTextKeyHandler=function(_,fn)keys[#keys+1]=fn end,
            addAnimationEndedHandler=function(fn)ends[#ends+1]=fn end,
            addPlayBlendedAnimationHandler=function(fn)plays[#plays+1]=fn end,
            playBlendedAnimation=function(group,options)
                if s.playError then error('native animation unavailable')end
                for _,fn in ipairs(plays)do fn(group,options)end
                s.played[#s.played+1]={group=group,options=options};s.playing[group]=true
            end}}
    package.loaded['openmw.animation']={PRIORITY={Weapon=7},BLEND_MASK={All=15},
        isPlaying=function(_,group)return s.playing[group]==true end,
        hasGroup=function()return not s.missingGroup end,
        getTextKeyTime=function()return .4 end,cancel=function(_,group)s.playing[group]=nil end}
    local function intersect(from,to,center,half)
        local minimum,maximum=0,1
        for _,axis in ipairs({'x','y','z'})do
            local delta=to[axis]-from[axis]
            if math.abs(delta)<1e-9 then
                if from[axis]<center[axis]-half[axis] or from[axis]>center[axis]+half[axis]then return end
            else
                local a=(center[axis]-half[axis]-from[axis])/delta
                local b=(center[axis]+half[axis]-from[axis])/delta
                minimum=math.max(minimum,math.min(a,b));maximum=math.min(maximum,math.max(a,b))
                if minimum>maximum then return end
            end
        end
        return minimum,from+(to-from)*minimum
    end
    local nearby={castRay=function(from,to,options)
        if s.rayError then error('physics unavailable')end
        if s.wall then return{hit=true,hitObject={},hitPos=from+(to-from)*.5}end
        local best,point,object
        local scale=s.bodyScale or 1
        for _,body in ipairs({{s.self,s.self.position+v(0,0,20*scale),v(20*scale,20*scale,20*scale)},
            {s.target,s.actual+v(0,0,90),v(20,s.targetHalfDepth or 20,90)}})do
            if body[1]~=options.ignore then
                local distance,at=intersect(from,to,body[2],body[3])
                if distance and(not best or distance<best)then best=distance;point=at;object=body[1]end
            end
        end
        return{hit=object~=nil,hitObject=object,hitPos=point}
    end}
    if actualRunner then
        nearby.NAVIGATOR_FLAGS={Walk=1,UsePathgrid=8,OpenDoor=4}
        nearby.FIND_PATH_STATUS={Success=0}
        nearby.findPath=function(from,to)
            s.paths[#s.paths+1]=to
            return 0,{from,to}
        end
    end
    local runner={hold=function(_,point)
        if s.otherOwner then return false end
        s.owned=true;s.noAttack=true;s.facing=point;return true
    end,update=function(goal)
        s.paths[#s.paths+1]=goal
        if s.blockPath then s.owned=false;return false end
        s.owned=true;s.noAttack=true;return true
    end,isOwned=function()return s.owned end,
        recover=function()s.owned=false end,
        release=function()s.owned=false;s.releases=(s.releases or 0)+1 end}
    if actualRunner then
        runner=require('scripts.Requiem.property_watch_run').new(s.self,nearby,types,{vector3=v},I,{
            runEnabled=true,openDoors=false,runHoldOnArrival=true,
            travelRetargetDistance=100,runPathRefreshSeconds=.8,runPathPointDistance=4,
            runPathDestinationTolerance=4,runProgressDistance=5,runStuckSeconds=.7,
            runRetrySeconds=1,runTurnDegreesPerSecond=360,runMoveAngleDegrees=25,
        },function(message)s.log[#s.log+1]=message end,nil,function()return s.otherOwner==true end)
    end
    s.cfg={enabled=true,recordId='rat_diseased',contactGeometry='surfaceGap',
        contactHeightFractions={.35,.65},reach=reach or 32,startGap=(reach or 32)*.75,
        navigation={runPathDestinationTolerance=4},
        maxVerticalDistance=128,startArcDegrees=12,contactArcDegrees=30,
        acquireSettleSeconds=.10,acquireTimeoutSeconds=1.5,
        animationTimeoutSeconds=5,playbackStartGraceSeconds=.15,
        normalVariants={'normal1','normal2','normal3'}}
    for i,name in ipairs(s.cfg.normalVariants)do
        s.cfg[name]={group='attack'..i,attackType=i-1,damage=10,speed=1,
            fatigueCost=0,recoverySeconds=.2}
    end
    if recordId then s.cfg=assert(require('scripts.Requiem.creature_attack_profiles').resolve(recordId),recordId) end
    s.action=require('scripts.Requiem.predator_attacks').new(s.self,nearby,types,{vector3=v},I,
        {getSimulationTime=function()return s.now end,
            getGMST=function(name)return name=='fFatigueAttackBase' and 5 or 4 end},
        s.cfg,(not s.cfg.nativeAI or s.cfg.nativeApproachGap or s.cfg.nativeFlightApproach) and runner or nil,function()return s.otherOwner==true end,
        function(message)s.log[#s.log+1]=message end)
    assert(s.action)
    function s.tick(dt,point,allow)
        s.now=s.now+dt
        return s.action.update({target=s.target,point=point or v(0,100)},dt,allow~=false,true)
    end
    function s.start()
        local count=#s.played
        for _=1,10 do s.tick(.05);if #s.played>count then return end end
        error('bite never started: '..table.concat(s.log,';'))
    end
    function s.key(key,group)
        s.canReadPosition=true
        for _,fn in ipairs(keys)do fn(group or s.played[#s.played].group,key)end
        s.canReadPosition=false
    end
    function s.nativePlay(group,options)
        options=options or {}
        s.canReadPosition=true
        for _,fn in ipairs(plays)do if fn(group,options)==false then break end end
        s.canReadPosition=false
        if not options.skip then s.playing[group]=true;s.speed=options.speed or 1 end
        return not options.skip
    end
    function s.attachCadence()
        -- Integrate the real cooldown owner with the real stand-off executor.
        -- Only native physics/animation playback and module context are mocked.
        types.Creature={objectIsInstance=function(a)return a==s.self end}
        types.Actor.objectIsInstance=function(a)return a==s.self or a==s.target end
        function s.self:isValid()return true end
        package.loaded['openmw.types']=types
        package.loaded['openmw.core']={getSimulationTime=function()return s.now end,isWorldPaused=function()return false end}
        package.loaded['openmw.interfaces']=I
        local animation=package.loaded['openmw.animation']
        animation.getTextKeyTime=function(_,key)
            if key:match(': start$') then return 0 elseif key:match(': hit$') then return .6 else return 1.1 end
        end
        animation.getCurrentTime=function()return s.cursor or 0 end
        animation.getSpeed=function()return s.speed or 1 end
        animation.setSpeed=function(_,_,speed)s.speed=speed end
        local owner=assert(loadfile('scripts/Requiem/animal_combat.lua'))().new(s.self,function()error('unexpected charge')end)
        I.Combat.isRequiemCreatureAttackReady=owner.isNativeAttackReady
        I.RequiemStealthObserver={admitNativeAttack=s.action.admitNativeAttack}
        owner.update(.01)
        return owner
    end
    function s.stop()
        local group=s.played[#s.played].group;s.key('stop');s.playing[group]=nil
        for _,fn in ipairs(ends)do fn(group,{completion=1})end
    end
    function s.close()s.self.position=v(0,100-40-s.cfg.startGap)end
    function s.move(dt)
        local controls=s.self.controls
        assert(actualRunner and controls)
        s.self.position=s.self.position+s.self.rotation*v(0,(controls.movement or 0)*200*dt)
    end
    return s
end

-- Native Netch selection/aggro stays native. Only a rejected swing borrows a
-- short physical flying leg toward copied evidence; actual Hit is a fresh ray.
for _,id in ipairs({'netch_bull','netch_bull_ranched','netch_bull_ilgn',
    'netch_betty','netch_betty_ranched','netch_betty_ilgn'})do
    for n=1,3 do
        local s=fixture(nil,false,id)
        s.self.scale=1
        s.self.position=v(0,0,200);s.actual=v(0,300,0)
        local group='attack'..n
        assert(not s.nativePlay(group),'high distant Netch started a swing')
        s.action.update(.01);assert(s.owned and #s.paths==1)
        near(s.paths[1].z,16)
        near(s.paths[1].y,300-s.cfg.nativeFlightApproach.stopDistance)
        local reads=s.positionReads
        s.actual=v(1000,1000,0);s.action.update(.01)
        assert(s.positionReads==reads and s.paths[2].y==s.paths[1].y,'correction followed an unseen live target')
        s.now=2;s.action.update(.01);assert(not s.owned,'bounded flight correction did not release native AI')
        s.self.position=v(0,0,16);s.actual=v(0,100,0)
        assert(s.nativePlay(group));s.key('hit',group);s.key('hit',group)
        assert(#s.packets==1 and s.packets[1].variant=='normal'..n,'wrong native group or duplicate contact')
        near(s.packets[1].rayOrigin.z,16+s.cfg.contactHeight)
        near((s.packets[1].hitPos-s.packets[1].rayOrigin):length(),80-s.cfg.contactForward)
        assert(s.nativePlay(group));s.actual=v(0,s.cfg.contactForward+s.cfg.reach+20.01,0);s.key('hit',group)
        assert(#s.packets==1,'late retreat was hit from old range')
        s.actual=v(0,100,0);assert(s.nativePlay(group));s.self.position=v(0,0,s.cfg.nativeFlightApproach.maxRootHeight+1);s.key('hit',group)
        assert(#s.packets==1,'height was checked only at START')
        s.self.position=v(0,0,16);assert(s.nativePlay(group));s.wall=true;s.key('hit',group)
        assert(#s.packets==1,'new obstruction failed to stop Hit')
        s.wall=false;assert(s.nativePlay(group));s.actual=v(0,-100,0);s.key('hit',group)
        assert(#s.packets==1,'rear target was hit by a forward tentacle ray')
        s.actual=v(0,100,0);assert(s.nativePlay(group));s.action.recover(s.action.save());s.key('hit',group)
        assert(#s.packets==1,'load replayed a Netch contact')
    end
end
for _,id in ipairs({'netch_bull','netch_betty'})do
    for _,scale in ipairs({.5,2})do
        local s=fixture(nil,false,id);s.self.scale=scale;s.self.position=v(0,0,16)
        s.self.rotation=setmetatable({},{__mul=function(_,point)
            return v(point.x,point.y*.5,-point.y*math.sqrt(.75))
        end})
        s.actual=v(0,s.cfg.contactForward*scale+80,0)
        assert(s.nativePlay('attack2'));s.key('hit','attack2')
        assert(#s.packets==1,'native body pitch redirected the low tentacle contact')
        near(s.packets[1].rayOrigin.z,16+s.cfg.contactHeight*scale)
        near(s.packets[1].rayOrigin.y,s.cfg.contactForward*scale)
    end
end
for _,reason in ipairs({'wall','rayError','foreign','reaction','inactive','load','package'})do
    local s=fixture(nil,false,'netch_bull');s.self.scale=1
    s.self.position=v(0,0,200);s.actual=v(0,300,0)
    if reason=='wall' then s.wall=true
    elseif reason=='rayError' then s.rayError=true
    elseif reason=='foreign' then s.otherOwner=true
    elseif reason=='reaction' then s.playing.hit1=true end
    assert(not s.nativePlay('attack1'));s.action.update(.01)
    if reason=='inactive' then s.action.inactive()
    elseif reason=='load' then s.action.recover(s.action.save())
    elseif reason=='package' then s.foreignPackage={type='Follow',target=s.target};s.action.update(.01)end
    assert(not s.owned and #s.packets==0,'Netch flight bypassed '..reason)
end
print('PASS Netch: six exact sources, copied bounded flight correction, all native Hit groups, late distance/height/wall/rear rejection, ownership and current-load cancellation')

-- Native Combat remains the owner. A short corrective step is available
-- only to a Scrib whose actual native attack was requested too far away.
for _,case in ipairs({{'mudcrab',16},{'scrib',32}}) do
    local id,reach=unpack(case)
    local scrib=id=='scrib'
    local s=fixture(nil,true,id)
    s.actual=v(0,40+reach+10)
    if scrib then
        assert(not s.nativePlay('attack1') and not s.playing.attack1)
        s.key('hit','attack1');assert(#s.packets==0)
        for _=1,30 do
            s.now=s.now+.016;s.action.update(.016)
            s.move(.016)
        end
        assert(s.self.position.y>0 and s.self.ai and not s.action.isOwned())
    else assert(not s.action.update and #s.paths==0) end
    s.self.position=v(0,0) -- exact, integer boundary for the following probes
    local start=40+(scrib and 16 or reach)
    s.actual=v(0,start);assert(s.nativePlay('attack2'))
    s.actual=v(0,s.self.position.y+40+reach)
    s.key('hit','attack2');s.key('hit','attack2');assert(#s.packets==1)
    s.actual=v(0,start);assert(s.nativePlay('attack1'))
    s.actual=v(0,s.self.position.y+40+reach+.01)
    s.key('hit','attack1');assert(#s.packets==1,'late dodge')
    s.actual=v(0,start);s.wall=true
    assert(s.nativePlay('attack3')==not scrib);s.key('hit','attack3');assert(#s.packets==1)
    s.wall=false;s.nativePlay('attack1');local saved=s.action.save()
    s.action.recover(saved);s.key('hit','attack1');assert(#s.packets==1)
    s.nativePlay('attack2');s.key('hit','attack2')
    assert(#s.packets==2 and s.packets[2].serial>s.packets[1].serial)
end

for _,interrupt in ipairs({'wall','timeout','load','inactive','package','reaction'}) do
    local s=fixture(nil,true,'scrib')
    s.actual=v(0,105)
    assert(not s.nativePlay('attack1'))
    s.action.update(.01);assert(s.action.isOwned())
    if interrupt=='load' then s.action.recover(s.action.save())
    elseif interrupt=='inactive' then s.action.inactive()
    else
        if interrupt=='wall' then s.wall=true
        elseif interrupt=='timeout' then s.now=s.now+s.cfg.closeStepSeconds
        elseif interrupt=='package' then s.foreignPackage={type='Follow',target=s.target}
        else s.playing.hit1=true end
        s.action.update(.01)
    end
    assert(not s.action.isOwned() and s.self.ai and #s.packets==0,interrupt)
end

-- Larger native animals share the same physical Hit, but have independent
-- start and contact gaps. An admitted windup is never a guaranteed hit.
for _,id in ipairs({'alit','kagouti','alit_blighted','kagouti_hrk',
 'shalk','shalk_diseased','shalk_blighted','shalk_diseased_hram',
 'kwama worker','kwama worker entrance','kwama worker diseased','kwama worker blighted',
 'kwama warrior','kwama warrior blighted','kwama warrior shurdan'}) do
 local s=fixture(nil,true,id)
 local cfg=s.cfg
 s.actual=v(0,40+cfg.nativeStartGap+.01)
 assert(not s.nativePlay('attack1'),'started outside authored gap')
 s.actual=v(0,40+cfg.nativeStartGap)
 assert(s.nativePlay('attack1'))
 s.actual=v(0,40+cfg.reach);s.key('hit','attack1')
 assert(#s.packets==1 and s.packets[1].surfaceGap<=cfg.reach)
 s.key('hit','attack1');assert(#s.packets==1)
 s.actual=v(0,40+cfg.nativeStartGap);assert(s.nativePlay('attack3'))
 s.actual=v(0,40+cfg.reach+.01);s.key('hit','attack3')
 assert(#s.packets==1,'retreat after start still hit')
 s.actual=v(0,40+cfg.nativeStartGap);assert(s.nativePlay('attack2'))
 s.wall=true;s.key('hit','attack2');assert(#s.packets==1,'late wall did not block')
 s.wall=false;s.actual=v(0,40+cfg.nativeStartGap);assert(s.nativePlay('attack1'))
 s.actual=v(0,-70);s.key('hit','attack1');assert(#s.packets==1,'hit behind attacker')
 s.actual=v(0,40+cfg.nativeStartGap);assert(s.nativePlay('attack2'))
 s.actual=v(0,300) -- Moving out and back before Hit is a fresh contact.
 s.actual=v(0,40+cfg.reach);s.key('hit','attack2');assert(#s.packets==2)
 s.playing={}
 s.actual=v(0,300)
 assert(s.nativePlay('attack1',{startKey='equip start',stopKey='equip stop'}))
 s.key('hit','attack1');assert(#s.packets==2,'stance switch created a receipt')
 s.playing={}
 s.actual=v(0,40+cfg.nativeStartGap);assert(s.nativePlay('attack3'))
 local saved=s.action.save();s.action.recover(saved)
 s.key('hit','attack3');assert(#s.packets==2,'load replayed an interrupted hit')
end

-- Long-armed warriors must stop before native AI's shorter approach distance.
-- Lease existing movement and request a native attack; never play a second clip
-- or deliver damage from the request itself.
for _,id in ipairs({'kwama warrior','kwama warrior blighted','kwama warrior shurdan'}) do
    local s=fixture(nil,true,id)
    local function update()
        s.canReadPosition=true;s.action.update(.01);s.canReadPosition=false
    end
    s.actual=v(0,40+s.cfg.nativeStartGap+.01);update()
    assert(not s.action.isOwned() and #s.played==0 and #s.packets==0)
    s.actual=v(0,40+s.cfg.nativeStartGap);update()
    assert(s.action.isOwned() and not s.self.ai and s.self.controls.movement==0)
    assert(s.self.controls.use==s.self.ATTACK_TYPE.Any)
    assert(#s.played==0 and #s.packets==0 and s.self.fatigue.current==100)
    assert(s.nativePlay('attack2') and s.action.isOwned(),'START released stand-off')
    local reads=s.positionReads
    s.actual=v(0,400);s.action.update(.01)
    assert(s.positionReads==reads and s.self.controls.use==s.self.ATTACK_TYPE.NoAttack)
    s.actual=v(0,40+s.cfg.reach);s.key('hit','attack2');s.key('hit','attack2')
    assert(#s.packets==1 and s.packets[1].surfaceGap==s.cfg.reach)
    s.key('stop','attack2');s.playing={};s.actual=v(0,400);update()
    assert(not s.action.isOwned() and s.self.ai,'target retreat did not resume native pursuit')
    for _,which in ipairs({'wall','rear','reaction','foreign-owner','foreign-package','dead','swimming','load','inactive'}) do
        local q=fixture(nil,true,id);q.actual=v(0,40+q.cfg.nativeStartGap)
        q.canReadPosition=true;q.action.update(.01);assert(q.action.isOwned())
        if which=='load' then q.action.recover(q.action.save())
        elseif which=='inactive' then q.action.inactive()
        else
            if which=='wall' then q.wall=true
            elseif which=='rear' then q.actual=v(0,-100)
            elseif which=='reaction' then q.playing.hit1=true
            elseif which=='foreign-owner' then q.otherOwner=true;q.self.controls.use=37
            elseif which=='foreign-package' then q.foreignPackage={type='Follow',target=q.target}
            elseif which=='dead' then q.target.dead=true
            else q.swimming=true end
            q.action.update(.01)
        end
        assert(not q.action.isOwned() and #q.packets==0,id..':'..which)
        if which=='foreign-owner' then
            assert(not q.self.ai and q.self.controls.use==37,'foreign handoff was overwritten')
        else assert(q.self.ai and q.self.controls.use==q.self.ATTACK_TYPE.NoAttack) end
    end
end

-- Regression: between recovery STOP and the next allowed START, the native
-- attack input stays released whichever owner updates last. Cooldown is read
-- from animal_combat, including a current-save reload; no second timer exists.
for _,id in ipairs({'kwama warrior','kwama warrior blighted','kwama warrior shurdan'}) do
    for _,cadenceFirst in ipairs({true,false}) do
        local s=fixture(nil,true,id);local cadence=s.attachCadence()
        s.actual=v(0,40+s.cfg.nativeStartGap)
        local function frame(t)
            s.now=t;s.canReadPosition=true
            if cadenceFirst then cadence.update(.01) end
            s.action.update(.01)
            if not cadenceFirst then cadence.update(.01) end
            s.canReadPosition=false
        end
        frame(0);assert(s.self.controls.use==s.self.ATTACK_TYPE.Any)
        assert(s.nativePlay('attack1'));assert(not cadence.isNativeAttackReady())
        s.now=.6;s.cursor=.6;s.key('hit','attack1')
        assert(#s.packets==1)
        s.key('stop','attack1');s.playing={}
        for tick=110,129 do
            frame(tick/100)
            assert(s.self.controls.use==s.self.ATTACK_TYPE.NoAttack,'cooldown emitted native attack input')
            assert(s.action.isOwned() and not s.self.ai and s.self.controls.movement==0)
            if tick==120 then
                local saved=cadence.save();cadence.load(saved)
                assert(not cadence.isNativeAttackReady(),'load bypassed shared cooldown')
            end
        end
        frame(1.3);assert(cadence.isNativeAttackReady() and s.self.controls.use==s.self.ATTACK_TYPE.Any)
        assert(s.nativePlay('attack2'));assert(not cadence.isNativeAttackReady())
        assert(#s.packets==1,'input or cooldown manufactured a hit')
        -- Even if cooldown expires first (slow animation), playback must finish.
        frame(2.7);assert(not cadence.isNativeAttackReady())
        assert(s.self.controls.use==s.self.ATTACK_TYPE.NoAttack)
        s.key('stop','attack2');s.playing={};frame(2.8)
        assert(cadence.isNativeAttackReady())
        s.action.inactive();assert(not s.action.isOwned())
    end
end

-- Smaller native bodies reduce center-to-center reach automatically. The
-- admitted surface gap and independent fresh-Hit boundary are unchanged.
for _,case in ipairs({{'alit',.85},{'kagouti',.75}}) do
    local s=fixture(nil,true,case[1]);s.bodyScale=case[2]
    local bodies=20+20*s.bodyScale
    s.actual=v(0,bodies+s.cfg.nativeStartGap-.001)
    assert(s.nativePlay('attack1'),'scaled stationary bite refused')
    s.key('hit','attack1');assert(#s.packets==1)
    near(s.packets[1].surfaceGap,s.cfg.nativeStartGap-.001)
    s.actual=v(0,bodies+s.cfg.nativeStartGap+.01)
    assert(not s.nativePlay('attack2'),'scaled body retained the old center reach')
    s.actual=v(0,bodies+s.cfg.nativeStartGap-.001);assert(s.nativePlay('attack2'))
    s.actual=v(0,bodies+s.cfg.reach+.01);s.key('hit','attack2')
    assert(#s.packets==1,'late retreat hit a smaller body with stale geometry')
end

-- Species recovery reuses the real navigator and starts only after a committed
-- Hit notification. It never reads the target transform to steer its arc.
local function recoveryFixture(id,power,group)
    local s=fixture(nil,true,id)
    s.actual=v(0,40+s.cfg.nativeStartGap)
    s.action.observe({target=s.target,point=s.actual})
    group=group or 'attack1'
    assert(s.nativePlay(group))
    s.key('hit',group)
    s.action.beginRecovery(group,s.target,power,2)
    s.action.update(.01)
    return s
end
for _,id in ipairs({'alit','alit_diseased','alit_blighted'}) do
    local s=recoveryFixture(id,false)
    assert(s.action.isOwned() and not s.self.ai and s.self.controls.movement==0)
    local reads=s.positionReads
    s.now=.2;s.action.update(.2)
    assert(#s.paths==1 and math.abs(s.paths[1].x)>0,'short side goal absent')
    near((s.paths[1]-s.actual):length(),(s.self.position-s.actual):length())
    local goal=s.paths[1]
    assert(s.action.keepTurnLeg(),'own turn cannot finish frozen leg')
    assert(not s.nativePlay('attack2'),'recovery allowed an overlapping swing')
    for _=1,7 do
        s.now=s.now+.05
        s.self.rotation=rot(s.self.rotation.yaw-(s.self.controls.yawChange or 0))
        s.move(.05)
        s.action.observe({target=s.target,point=s.actual})
        s.action.update(.05)
        assert(s.self.controls.sideMovement==0,'animal strafed instead of turning and running')
    end
    assert(math.abs(s.self.position.x)>0,'actual navigator made no sideways progress')
    assert(s.positionReads==reads,'tactic read live target position')
    s.now=1.01;s.action.update(.01)
    assert(s.self.ai and not s.action.isOwned(),'arc did not release before next attack')
    assert(goal==s.paths[1],'arc replaced its endpoint')
end
for _,interrupt in ipairs({'lost-sight','stale','retreat','wall','reaction','package','load','inactive','owner','swim','death'}) do
    local s=recoveryFixture('alit',false)
    if interrupt=='lost-sight' then s.action.observe(nil)
    elseif interrupt=='load' then
        s.action.recover(s.action.save());s.key('hit','attack1');assert(#s.packets==1)
    elseif interrupt=='inactive' then s.action.inactive()
    else
        s.now=.2
        if interrupt=='stale' then s.now=.51
        elseif interrupt=='retreat' then s.action.observe({target=s.target,point=v(0,400)})
        elseif interrupt=='wall' then s.wall=true
        elseif interrupt=='reaction' then s.playing.hit1=true
        elseif interrupt=='package' then s.foreignPackage={type='Follow',target=s.target}
        elseif interrupt=='owner' then s.otherOwner=true
        elseif interrupt=='swim' then s.swimming=true
        elseif interrupt=='death' then s.self.dead=true end
        s.action.update(.01)
    end
    assert(not s.action.isOwned(),interrupt..' retained recovery controls')
    if interrupt~='owner' then assert(s.self.ai,interrupt..' left AI disabled') end
end
for _,id in ipairs({'kagouti','kagouti_diseased','kagouti_blighted','kagouti_mating','kagouti_hrk'}) do
    local s=recoveryFixture(id,false)
    assert(not s.action.isOwned() and s.self.ai and #s.paths==0,'normal hit braced')
    for _,group in ipairs({'attack1','attack3'}) do -- running and standing power
        s=recoveryFixture(id,true,group)
        assert(s.action.isOwned() and s.self.controls.movement==0 and #s.paths==0)
        s.now=.4;s.action.observe({target=s.target,point=s.actual});s.action.update(.4)
        assert(s.action.isOwned(),'heavy recovery ended early')
        s.now=.66;s.action.update(.26)
        assert(s.self.ai and not s.action.isOwned() and #s.paths==0,'Kagouti failed to resume native pursuit')
    end
end
do
    local s=recoveryFixture('alit',false)
    local saved=s.action.save();assert(saved.recoverySide==-1)
    s.action.recover(saved)
    assert(s.self.ai and not s.action.isOwned())
    s.action.observe({target=s.target,point=s.actual})
    s.action.beginRecovery('attack1',s.target,false,2)
    assert(s.action.save().recoverySide==1,'current save lost alternating side')
    s.now=.2;s.action.update(.2)
    assert(s.paths[1].x<0,'second approach reused the first side')
end
do
    local s=recoveryFixture('kagouti',false)
    s.action.beginRecovery('attack1',s.target,true,.1)
    s.action.update(.01);assert(s.action.isOwned())
    s.now=.11;s.action.update(.1)
    assert(s.self.ai and not s.action.isOwned(),'recovery exceeded remaining attack interval')
    s.now=1;s.action.beginRecovery('attack1',s.target,true,2);s.action.update(.01)
    assert(not s.action.isOwned(),'stale sight admitted new recovery')
end

local s=fixture();s.tick(.05)
assert(#s.played==0 and s.owned and s.noAttack,'outside authored surface range only approaches under NoAttack')
near(s.paths[1].y,36)
assert(s.positionReads==0,'approach never reads live target transform')
s.close();s.start();assert(s.played[1].group=='attack1' and s.action.isActive())
near(s.played[1].options.speed,1)
s.key('hit');s.key('attack1: hit')
assert(#s.packets==1 and s.packets[1].surfaceGap==24 and s.positionReads==1)
assert(s.packets[1].sourceSurface and s.packets[1].targetSurface)
s.stop();s.tick(.25);s.start();assert(s.played[2].group=='attack2','second ordinary clip, not a power bite')
s.stop();s.tick(.25);s.start();assert(s.played[3].group=='attack3')
s.stop();s.tick(.25);s.start();assert(s.played[4].group=='attack1','deterministic normal cycle wraps')
assert(s.self.fatigue.current==100 and not s.releases,'approach/attacks/recovery share the lease')

-- Perception is sampled; its copied point can be behind a running body. Use
-- the real exclusive navigator, not a navigation stub: missing contact must
-- still produce forward controls on the frames between observation updates.
s=fixture(32,true)
local copied=v(0,100)
for frame=1,40 do
    s.actual=v(0,160+frame*15.6)
    if frame%4==0 then copied=s.actual-v(0,60) end -- .2s observations, retained sampling lag.
    assert(s.tick(.05,copied))
    assert((s.self.controls.movement or 0)>0,'moving sampled target must keep owned pursuit between polls')
    assert(s.self.controls.use==0 and not s.self.ai,'pursuit never enables a native128 bite')
    assert(#s.played==0 and #s.packets==0,'navigation alone is not evidence of physical bite contact')
    s.move(.05)
end
assert(#s.paths>1 and s.self.position.y>300 and s.positionReads==0,
    'actual runner advances and retargets without reading a hidden live position')
copied=v(s.actual.x,s.actual.y,s.actual.z) -- A final fresh sight after the target stops.
for _=1,100 do
    s.tick(.05,copied)
    if #s.played>0 then break end
    s.move(.05)
end
assert(#s.played==1 and s.positionReads==0,'stationary target can be reached and a physically admitted bite starts')
s.key('hit');assert(#s.packets==1 and s.packets[1].surfaceGap<=32 and s.positionReads==1)

s=fixture(32,true);s.actual=v(0,200);s.wall=true
s.tick(.05,v(0,100))
assert(#s.paths==1 and s.self.controls.movement==0 and not s.self.ai and #s.played==0,
    'missing body witness may request a route, but actual navigator wall rays keep it stopped under NoAttack')

-- A laterally moving victim can overlap an endpoint/edge ray without blocking
-- the clear route before its body. Exact contact-target handling remains in
-- the real navigator; no actor collision or reach logic is copied into this test.
s=fixture(32,true);s.actual=v(30,200)
s.tick(.05,v(0,200))
assert((s.self.controls.movement or 0)>0 and s.positionReads==0 and #s.played==0,
    'live victim beside the copied endpoint must not veto the whole clear approach')
s=fixture(32,true)
copied=v(0,600)
for frame=1,40 do
    s.actual=copied+v(35*math.cos(frame*.15),35*math.sin(frame*.15))
    assert(s.tick(.05,copied))
    assert((s.self.controls.movement or 0)>0,
        'victim moving around the copied endpoint must not freeze the clear initial route')
    assert(s.self.controls.use==0 and not s.self.ai and #s.played==0 and #s.packets==0)
    s.move(.05)
end
assert(s.self.position.y>300 and s.positionReads==0,
    'endpoint overlap and crossing between polls preserve actual forward travel without hidden coordinates')
s=fixture(32,true);s.actual=v(30,200);s.wall=true
s.tick(.05,v(0,200))
assert(s.self.controls.movement==0 and not s.self.ai and #s.played==0,
    'contact-target exception never authorizes crossing a world obstacle')

-- A target on a higher slope may require navigation while still outside bite
-- height. A valid copied route is not a contact and must not freeze pursuit.
s=fixture(32,true);s.actual=v(30,600,200)
s.tick(.05,v(0,600,200))
assert((s.self.controls.movement or 0)>0 and #s.played==0 and s.positionReads==0,
    'vertical bite admission must not reject an otherwise valid uphill route')
s.move(.05)
s.actual=v(0,600)
copied=v(0,600)
for _=1,100 do
    s.tick(.05,copied)
    if #s.played>0 then break end
    s.move(.05)
end
assert(#s.played==1 and s.positionReads==0,'return to admissible height permits a genuinely close bite')
s.key('hit');assert(#s.packets==1 and s.packets[1].surfaceGap<=32)

-- The desired surface gap and the navigator's arrival tolerance must not
-- leave a stationary victim between "already arrived" and "not close enough".
-- This is the user's native screenshot gap, measured by its two physical rays.
s=fixture(32,true)
s.self.position=v(0,100-40-24.191725114211)
local lastClip,clipAge,delivered=0,0,false
for _=1,200 do
    s.tick(.05)
    if #s.played>lastClip then lastClip=#s.played;clipAge=0;delivered=false end
    if lastClip>0 and s.playing[s.played[lastClip].group] then
        clipAge=clipAge+.05
        if clipAge>=.4 and not delivered then s.key('hit');delivered=true end
        if clipAge>=.8 then s.stop() end
    end
end
assert(#s.packets>=5 and #s.played>=5,
    'stationary surface gap24.191725 must sustain real owned bites instead of an arrival deadband')
near(s.self.position.y,100-40-24.191725114211)
for _,packet in ipairs(s.packets)do near(packet.surfaceGap,24.191725114211)end

for _,reach in ipairs({32,48})do
    local preferred=reach*.75
    local arrival=4
    s=fixture(reach,true);s.self.position=v(0,100-40-preferred-arrival)
    s.start();s.key('hit')
    assert(#s.packets==1,'exact navigation arrival edge must permit acquisition')
    near(s.packets[1].surfaceGap,preferred+arrival)

    s=fixture(reach,true);s.self.position=v(0,100-40-preferred-arrival-.01)
    s.tick(.005)
    assert(#s.played==0 and (s.self.controls.movement or 0)>0,
        'just beyond arrival edge still approaches the preferred gap')
    near(s.paths[1].y,100-40-preferred)
    for _=1,80 do
        s.move(.005);s.tick(.005)
        if #s.played>0 then break end
    end
    assert(#s.played==1,'just beyond arrival edge must close and acquire without moving the victim')
    s.key('hit');assert(#s.packets==1 and s.packets[1].surfaceGap<=reach)

    -- Even an invalidly huge configured tolerance must not turn arrival into
    -- attack reach. No displacement is supplied, so this victim stays outside.
    s=fixture(reach,true);s.cfg.navigation.runPathDestinationTolerance=1000
    s.self.position=v(0,100-40-reach-.01)
    for _=1,20 do s.tick(.01)end
    assert(#s.played==0 and #s.packets==0 and s.positionReads==0,
        'arrival allowance is clamped by actual bite reach')
end

-- A target may move while the animation travels. Contact uses its actual
-- physical surface at Hit, consumes misses and never follows hidden movement.
s=fixture();s.close();s.start();s.actual=v(0,140);s.key('hit')
assert(#s.packets==0,'retreat outside32 misses at the actual animation contact')
s.actual=v(0,100);s.key('hit');assert(#s.packets==0,'miss cannot replay')
s=fixture();s.close();s.start();s.actual=v(80,40);s.key('hit')
assert(#s.packets==0,'sidestep outside committed forward arc misses')
s=fixture();s.close();s.start();s.wall=true;s.key('hit');assert(#s.packets==0,'first world collider blocks bite')
s=fixture();s.close();s.start();s.actual=v(0,100,200);s.key('hit')
assert(#s.packets==0,'another vertical level cannot take a bite')

-- Exactly authored reach is allowed; render/nav extents never extend it.
for _,reach in ipairs({32,48})do
    s=fixture(reach);s.close();s.start()
    s.actual=v(0,s.self.position.y+40+reach);s.key('hit')
    assert(#s.packets==1);near(s.packets[1].surfaceGap,reach)
    s=fixture(reach);s.close();s.start();s.visualWidth=1000
    s.actual=v(0,s.self.position.y+40+reach+.01);s.key('hit')
    assert(#s.packets==0,'enlarged render bounds must not grant extra bite reach')
end

for _,failure in ipairs({'missingGroup','wall','rayError','blockPath','playError'})do
    s=fixture();if failure~='blockPath'then s.close()end;s[failure]=true
    for _=1,10 do s.tick(.05)end
    assert(s.owned and s.noAttack and not s.releases,'failure stays fail-closed: '..failure)
    assert(#s.played==0,failure)
end
s=fixture();s.close();s.start();s.otherOwner=true;s.tick(.05);s.key('hit')
assert(#s.packets==0 and not s.action.isActive(),'foreign controller wins and cancels contact')
s=fixture();s.close();s.start();local saved=s.action.save();s.action.recover(saved);s.key('hit')
assert(#s.packets==0 and not s.action.isActive(),'load does not replay in-flight Hit')
assert(s.action.save().serial==saved.serial and s.action.save().normalCount==saved.normalCount)
s=fixture();s.close();s.start();s.stop();s.tick(.25);saved=s.action.save()
local restored=fixture();restored.close();restored.action.recover(saved);restored.start()
assert(restored.played[1].group=='attack2','current save preserves deterministic cycle')

-- The normal owned route retains the native base/encumbrance Fatigue cost,
-- including the native ability to attack with insufficient current Fatigue.
s=fixture();s.cfg.nativeFatigue=true;s.close();s.start();near(s.self.fatigue.current,94)
s=fixture();s.cfg.nativeFatigue=true;s.self.fatigue.current=2;s.close();s.start()
near(s.self.fatigue.current,-4)

-- Foreign AI keeps its own controls/animation. Since native reach128 is
-- suppressed upstream, only the existing physical Hit event supplies damage.
s=fixture();s.otherOwner=true;s.close();s.nativePlay('attack2');s.key('hit','attack2')
assert(#s.packets==1 and s.packets[1].variant=='normal2' and not s.owned and #s.played==0)
s.key('hit','attack2');assert(#s.packets==1,'native duplicate Hit is consumed')
s.key('stop','attack2');s.nativePlay('attack3');s.actual=v(0,160);s.key('hit','attack3')
assert(#s.packets==1,'foreign native attack still respects strict surface reach')
s=fixture();s.close();s.weapon={};s.nativePlay('attack1');s.key('hit','attack1')
assert(#s.packets==0,'equipped weapon is outside natural-bite transport')
s=fixture();s.close();s.nativePlay('attack1');s.action.cancel('foreign-owner');s.key('hit','attack1')
assert(#s.packets==1,'cancelling owned planning does not discard a foreign native Hit')
s=fixture();s.close();s.nativePlay('attack1');s.action.recover({});s.key('hit','attack1')
assert(#s.packets==0,'load does not adopt an unowned in-flight native animation')
s=fixture();s.swimming=true;s.otherOwner=true;s.close();s.nativePlay('swimattack3');s.key('hit','swimattack3')
assert(#s.packets==1 and s.packets[1].variant=='normal3' and not s.owned and #s.played==0,
    'native swimming attack retains its own AI and shares the exact normal-slot surface contact')
s=fixture();s.otherOwner=true;s.close();s.nativePlay('attack1')
s.nativePlay('walkforward');s.nativePlay('idle');s.key('hit','attack1')
assert(#s.packets==1 and s.packets[1].variant=='normal1',
    'interleaved lower-body locomotion/idle must not discard the live native attack')
s=fixture();s.otherOwner=true;s.close();s.nativePlay('attack1');s.playing.attack1=nil
s.nativePlay('hit1');s.key('hit','attack1')
assert(#s.packets==0,'a genuinely interrupted original attack cannot deliver a stale Hit')
s=fixture();s.otherOwner=true;s.close();s.nativePlay('attack1');s.nativePlay('attack2')
s.key('hit','attack1');assert(#s.packets==0,'new native attack replaces the previous group receipt')
s.key('hit','attack2');assert(#s.packets==1 and s.packets[1].variant=='normal2')
print('PASS: small animal owned bites, physical surface range32/48, copied approach, actual Hit, lifecycle')
