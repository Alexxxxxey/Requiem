-- Real probe presenter + shared native sheath gate, with deferred engine writes.
-- Also execute the actual lock entry/frame/capture closures against the gate.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function extract(source,first,last,result,env)
    local a=assert(source:find(first,1,true),first);local b=assert(source:find(last,a+#first,true),last)
    local fn=assert(loadstring(source:sub(a,b-1)..'\nreturn '..result))
    setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local function harness()
    local h={time=0,equipment={},stance=1,pending={},log={},playing={},mode=nil,health=100,
        bone=true,hasGroup=true,failVfx=false,failSet=false,failPlay=false,keys=true,speed=1}
    local p={object={},cell={},controls={use=1},ATTACK_TYPE={NoAttack=0}}
    local vec={};vec.__index={length=function()return 0 end};vec.__sub=function(a)return a end
    p.position=setmetatable({},vec)
    h.player=p
    local function log(name,value)h.log[#h.log+1]={name=name,value=value,time=h.time}end
    local function item(id,kind,weaponType)
        return {id=id,kind=kind,recordId=id,count=1,parentContainer=p.object,
            record={id=id,model=id..'.nif',type=weaponType},isValid=function(o)return not o.deleted end}
    end
    local Weapon={TYPE={ShortBladeOneHand=1,LongBladeOneHand=2,BluntOneHand=3,AxeOneHand=4,
        LongBladeTwoHand=5,BluntTwoClose=6,BluntTwoWide=7,SpearTwoWide=8,AxeTwoHand=9,
        MarksmanBow=10,MarksmanCrossbow=11,MarksmanThrown=12},
        objectIsInstance=function(o)return o and o.kind=='weapon'end,record=function(o)return o.record end}
    h.weapon=item('sword','weapon',1);h.probe=item('probe','probe');h.shield=item('shield','armor')
    h.equipment={right=h.weapon,left=h.shield}
    local Actor={EQUIPMENT_SLOT={CarriedRight='right'},STANCE={Nothing=0,Weapon=1},
        getEquipment=function(_,slot)if slot then return h.equipment[slot] end;return h.equipment end,
        getStance=function()return h.stance end,isDead=function()return h.health<=0 end,
        stats={dynamic={health=function()return {current=h.health}end}}}
    function Actor.setEquipment(_,gear)
        if h.failSet then error('deferred equip refused')end
        local copy={};for k,v in pairs(gear)do copy[k]=v end
        h.pending[#h.pending+1]=function()h.equipment=copy;log('equipment',copy.right)end
    end
    function Actor.setStance(_,stance)
        h.pending[#h.pending+1]=function()
            if h.stance==1 and stance==0 and h.equipment.right and h.equipment.right.kind=='weapon'then
                h.sheathAt=h.time;log('sheath',h.equipment.right)
            end
            if h.stance==1 and stance==0 and h.equipment.right and h.equipment.right.kind=='probe' then
                h.nativeToolAt=h.time;h.playing.pickprobe=true
            end
            h.stance=stance;log('stance',stance)
        end
    end
    local animation={PRIORITY={Block=8},BLEND_MASK={UpperBody=15,RightArm=4},
        hasBone=function()return h.bone end,hasGroup=function()return h.hasGroup end,
        getSpeed=function()return h.speed end}
    function animation.getTextKeyTime(_,key)
        if not h.keys then return nil end
        if key=='pickprobe: start'then return 4 end
        if key=='pickprobe: stop'then return 4.72 end
        return key:match(': unequip start$') and 2 or key:match(': unequip stop$') and 2.4 or nil
    end
    function animation.isPlaying(_,group)
        if group=='pickprobe'then
            if h.stowAt then return true end
            if h.nativeToolAt then return (h.time-h.nativeToolAt)*h.speed<.4 end
            return h.playing[group]==true
        end
        return h.sheathAt~=nil and (h.time-h.sheathAt)*h.speed<.4
    end
    function animation.getCurrentTime(_,group)
        if group=='pickprobe'then
            local stow=h.stowAt or h.nativeToolAt
            if stow then return 2+math.min(.4,(h.time-stow)*h.speed) end
            return h.playing[group] and 4.1
        end
        return h.sheathAt and 2+(h.time-h.sheathAt)*h.speed or 1
    end
    function animation.addVfx(_,model,opts)
        if h.failVfx then error('missing model')end
        assert(opts.loop and opts.vfxId=='requiem_probe_inspection' and opts.useAmbientLight==false)
        h.vfx={model=model,bone=opts.boneName};log('vfx',model)
    end
    function animation.removeVfx()h.vfx=nil;log('remove')end
    function animation.cancel(_,group)
        h.playing[group]=false
        if group=='pickprobe'then h.stowAt,h.nativeToolAt=nil,nil end
        log('cancel',group)
    end
    function animation.playBlended(_,group,opts)
        assert(group=='pickprobe' and opts.loops==0 and opts.priority==8)
        if opts.startKey=='unequip start'then
            assert(opts.stopKey=='unequip stop' and not opts.autoDisable and opts.blendMask==4)
            assert((h.vfx and not h.equipment.right) or h.equipment.right==h.probe,
                'tool disappeared before its put-away clip')
            h.stowAt=h.time
        else
            assert(opts.autoDisable and opts.startKey=='start' and opts.stopKey=='stop' and opts.blendMask==15)
            h.stowAt,h.nativeToolAt=nil,nil
        end
        if h.failPlay then error('play rejected')end
        h.playing[group]=true;log('play',opts.startKey)
    end
    local core={getRealTime=function()return h.time end,isWorldPaused=function()return h.paused==true end,
        getGMST=function()return 192 end}
    local I={UI={MODE={Interface='Interface'},getMode=function()return h.mode end,
        addMode=function(mode)h.mode=mode end}}
    package.loaded['openmw.animation']=animation;package.loaded['openmw.core']=core
    package.loaded['openmw.self']=p;package.loaded['openmw.interfaces']=I
    package.loaded['openmw.types']={Actor=Actor,Weapon=Weapon,Probe={record=function(o)return o.record end}}
    package.loaded['scripts.Requiem.balance_config']=balance
    h.holster=dofile('scripts/Requiem/security_tool_holster.lua')
    package.loaded['scripts.Requiem.security_tool_holster']=h.holster
    h.view=dofile('scripts/Requiem/probe_inspection_view.lua')
    local source=read('scripts/Requiem/security_hidden_traps_player.lua')
    local env={self=p,animation=animation,I=I,cfg={debugLogging=false},pcall=pcall}
    h.play=extract(source,'local function cancelInspectionAnimation(', 'local function aimedLockable(',
        'playInspectionAnimation',env)
    function h.apply()
        local pending=h.pending;h.pending={}
        for _,fn in ipairs(pending)do fn()end
    end
    function h.step(dt)h.apply();h.time=h.time+(dt or .01);return h.view.update()end
    function h.start()
        assert(h.view.start(h.probe,{},h.play));assert(not h.vfx)
        h.view.update();h.apply()
    end
    function h.show()
        h.start()
        assert(h.equipment.right==h.weapon and not h.vfx,'weapon removed before native sheath')
        h.step(.2);assert(h.equipment.right==h.weapon and not h.vfx)
        h.step(.21);h.step();h.step()
        assert(h.vfx and h.vfx.model=='probe.nif' and h.equipment.right==nil)
        assert(h.equipment.left==h.shield,'inspection displaced the shield')
    end
    function h.drain()
        h.step(.2);h.step(.21);h.step();h.step();h.apply()
    end
    function h.complete()
        h.playing.pickprobe=false;h.step()
        assert(h.vfx and not h.equipment.right,'weapon returned at the start of probe stow')
        h.step(.2);assert(h.vfx and not h.equipment.right,'weapon returned during probe stow')
        h.step(.21);h.step();h.apply()
    end
    h.Actor,h.I,h.core,h.animation=Actor,I,core,animation
    return h
end

do
    local h=harness();h.show()
    assert(h.vfx.bone=='Weapon Bone')
    h.complete()
    assert(not h.vfx and h.equipment.right==h.weapon and h.stance==1 and not h.view.save())
    local sheath,clear,shown
    for i,e in ipairs(h.log)do
        if e.name=='sheath'and not sheath then sheath=i end
        if e.name=='equipment'and e.value==nil and not clear then clear=i end
        if e.name=='vfx'then shown=i end
    end
    assert(sheath<clear and clear<shown,'incorrect sheath/hand clear/probe order')
end
do
    local h=harness();h.bone=false;h.stance=0
    h.start();h.probe.deleted=true -- GLOBAL may consume the last actual copy now.
    h.step();assert(h.vfx and h.vfx.bone=='Bip01 R Hand')
    h.complete()
    assert(h.equipment.right==h.weapon and h.stance==0 and not h.vfx)
end
for _,interruption in ipairs({'menu','pause','cell','death'})do
    local h=harness();h.show()
    if interruption=='menu'then h.mode='Inventory'elseif interruption=='pause'then h.paused=true
    elseif interruption=='cell'then h.player.cell={}else h.health=0 end
    h.step();h.drain()
    assert(not h.vfx and h.equipment.right==h.weapon and h.stance==1,interruption)
end
do
    local h=harness();h.view.start(h.probe,{},h.play);h.view.finish();h.apply()
    assert(h.equipment.right==h.weapon and h.stance==1 and not h.view.update())
    h.start();h.view.finish();h.apply();assert(h.stance==1 and h.equipment.right==h.weapon)
    h=harness();h.stance=0;h.start() -- cancel an unapplied/just-applied clear
    h.view.finish();h.step();h.apply()
    assert(h.equipment.right==h.weapon and h.stance==0)
end
do
    local h=harness();h.show();local saved=h.view.save()
    assert(saved.previous==h.weapon and saved.stance==1)
    h.view.load(saved);h.step();h.apply()
    assert(not h.vfx and h.equipment.right==h.weapon and h.stance==1 and not h.view.save())
    h=harness();h.show();local replacement={}
    h.equipment.right=replacement;h.step();h.apply()
    assert(h.equipment.right==replacement and not h.vfx,'cleanup overwrote a new hand choice')
end
do
    local h=harness();h.show();h.weapon.deleted=true
    assert(h.view.save().stance==0,'a dismissed opening weapon would restore raised fists')
    h.complete()
    assert(not h.vfx and h.equipment.right==nil and h.stance==0)
end
for _,failure in ipairs({'failVfx','failPlay','failSet'})do
    local h=harness();h.stance=0;h[failure]=true
    h.start();h.step();h.step();h.apply()
    assert(not h.vfx and h.equipment.right==h.weapon and h.stance==0,failure)
end
do
    local h=harness();h.failSet=true;h.start()
    h.step(.2);h.step(.21);h.step();h.apply()
    assert(h.equipment.right==h.weapon and h.stance==1,'failed hand clear lost the drawn stance')
end
do
    local h=harness();h.show()
    h.time=h.time+2;h.step();h.drain()
    assert(not h.vfx and h.equipment.right==h.weapon,'unending clip leaked the borrowed hand')
end

-- Actual inspection consumer: detection retains the visible probe gesture,
-- then automatically requests disarm at the original reachable surface. Cancel
-- stale/remote callbacks and recover if no lockpick session accepts the hand.
for _,outcome in ipairs({'accepted','remote','removed','no-pick'})do
    local h=harness();local requested,wear=0,0
    local target={position=400,isValid=function()return outcome~='removed'end}
    h.core.sendGlobalEvent=function()end
    local env={inspectionView=h.view,playInspectionAnimation=h.play,cfg={debugLogging=false},
        hiddenTrapIds={},probeInfo=function(o)return o.record,20,20,'Probe'end,
        consumeInspectionUse=function(o)assert(o==h.probe);wear=wear+1;return true end,
        objectId=function()return 'target'end,lower=function(v)return v or ''end,
        getTrap=function()return 'trap'end,trapId=function(v)return v end,
        trapTierData=function()return 1,{},10 end,securityPerkStatus=function()return {}end,
        rules={toolTier=function()return 1 end,securityPerkTier=function()return 1 end,
            requiredPerkTier=function()return 1 end,tierNameKey=function()return 'Novice'end},
        markDetected=function()end,core=h.core,ui={showMessage=function()end},
        localized=function()return 'Novice'end,L=function()return 'Detected'end,
        number=function(n,f)return tonumber(n)or f end,
        requestLockpickDisarm=function(o,id)assert(o==target and id=='trap');requested=requested+1 end,
        cancelInspectionAnimation=function()error('successful detection hid the probe before use')end,
        require=function(name)
            if name=='scripts.Requiem.world_focus'then return {withinReach=function(point)
                assert(point==180,'delayed disarm lost its admitted hit offset');return outcome~='remote'
            end}end
            return require(name)
        end}
    local inspect=extract(read('scripts/Requiem/security_hidden_traps_player.lua'),
        'local function inspect(', 'local function syncTrapState(', 'inspect',env)
    inspect(target,h.probe,-220);assert(wear==1 and requested==0)
    h.view.update();h.apply();h.step(.2);h.step(.21);h.step();h.step()
    assert(h.vfx and requested==0,'minigame replaced the probe before its gesture')
    h.playing.pickprobe=false;h.step()
    assert(h.vfx and requested==0,'probe stow was skipped before automatic disarm')
    h.drain()
    if outcome=='accepted'then
        assert(requested==1 and not h.vfx)
        local snapshot=h.view.handoff()
        assert(snapshot.previous==h.weapon and snapshot.stance==1)
        local pick={};h.equipment.right=pick;h.step();assert(h.equipment.right==pick)
    else
        assert(requested==(outcome=='no-pick'and 1 or 0))
        if outcome=='no-pick'then h.time=h.time+2;h.step()end
        h.step();h.apply()
        assert(h.equipment.right==h.weapon and h.stance==1 and not h.vfx,outcome)
    end
end

-- Every native weapon family requests Nothing while retaining its hand item.
for _,kind in ipairs({1,2,3,4,5,6,7,8,9,10,11,12})do
    local h=harness();h.weapon.record.type=kind
    local ticket=assert(h.holster.begin());h.apply()
    assert(h.equipment.right==h.weapon and h.holster.waiting(ticket))
    h.time=.2;assert(h.holster.waiting(ticket))
    h.time=.41;assert(not h.holster.waiting(ticket) and not ticket.failed)
end
do
    local h=harness();h.keys=false;local ticket=h.holster.begin();h.apply()
    assert(h.holster.waiting(ticket));h.time=.5;assert(not h.holster.waiting(ticket))
    h=harness();local ticket=h.holster.begin();h.time=4
    assert(not h.holster.waiting(ticket) and ticket.failed,'unapplied stance change did not time out')
    h=harness();h.speed=.5;local ticket=h.holster.begin();h.apply();h.time=.41
    assert(h.holster.waiting(ticket));h.time=.81;assert(not h.holster.waiting(ticket))
end

-- Actual lock owner: preserve the probe's opening weapon across handoff, wait
-- before pick equip, and keep the plate/insertion unpublished during sheath.
do
    local h=harness();h.show()
    local env={I={RequiemHiddenTraps={prepareLockpickPresentation=h.view.handoff}},cfg={debugLogging=false},
        currentRightHand=function()return h.equipment.right end,currentStance=function()return h.stance end}
    local src=read('scripts/Requiem/security_lockpicking_player.lua')
    local capture=extract(src,'local function captureMinigameEquipment(', 'local function animatedToolView(',
        'captureMinigameEquipment',env)
    capture()
    assert(env.preMinigameRight==h.weapon and env.preMinigameStance==1 and h.vfx)
    h.drain();assert(not h.vfx and not h.view.busy())
    local pick={};h.equipment.right=pick;h.step();h.apply()
    assert(h.equipment.right==pick,'probe cleanup ran after transferring the hand to lockpicking')
end
local function lockEntry(h)
    local equipped,guarded,published=0,0,0
    local env={self=h.player,Actor=h.Actor,I=h.I,core=h.core,cfg={debugLogging=false},
        mini=balance.security.overhaul.minigame,
        lockView={begin=function()end,update=function()return true end,waitingForDraw=function()return false end},
        captureMinigameEquipment=function()end,equipMinigamePick=function()
            assert(h.time>=.4);equipped=equipped+1
        end,number=function(n,default)return tonumber(n)or default end,
        screenSize=function()return {x=1920,y=1080}end,util={vector2=function()return {}end},
        makeOverlay=function()return true end,controlsHelpActive=false,
        controlHints={update=function()end},lockWindow={},updateMinigameEquipmentRestore=function()end,
        updatePlayerPickSwap=function()end,maintainMinigamePickGuard=function()guarded=guarded+1 end,
        forceCancelMinigame=function()error('unexpected cancellation')end,
        captureSceneAnchor=function()published=published+1 end,playPickMovementSound=function()end,
        publishInitialScene=function()end}
    local src=read('scripts/Requiem/security_lockpicking_player.lua')
    local start=extract(src,'local function startMinigame(', 'local function offerMinigame(', 'startMinigame',env)
    local frame=extract(src,'local function onFrame()', 'local function probePostClose(', 'onFrame',env)
    local scene=extract(src,'local function updateSceneEntry(', 'local function onUpdate()', 'updateSceneEntry',env)
    return env,start,frame,scene,function()return equipped,guarded,published end
end
do
    local h=harness()
    local env,start,frame,scene,counts=lockEntry(h)
    start({token=1,pickObject={}});h.apply()
    assert(env.session.entryHolster and counts()==0)
    frame();scene(1);assert(counts()==0)
    h.time=.2;frame();scene(1);assert(counts()==0)
    h.time=.41;frame();scene(1)
    local equipped,guarded,published=counts()
    assert(equipped==1 and guarded==1 and published==1 and not env.session.entryHolster)
end
do
    local h=harness();h.show()
    local env,start,frame,scene,counts=lockEntry(h)
    env.I.RequiemHiddenTraps={prepareLockpickPresentation=h.view.handoff,
        isProbePresentationPending=h.view.busy}
    env.currentRightHand=function()return h.equipment.right end
    env.currentStance=function()return h.stance end
    env.captureMinigameEquipment=extract(read('scripts/Requiem/security_lockpicking_player.lua'),
        'local function captureMinigameEquipment(', 'local function animatedToolView(',
        'captureMinigameEquipment',env)
    start({token=2,pickObject={}});h.apply()
    assert(env.session.entryProbePending and h.vfx)
    frame();scene(1);assert(counts()==0)
    h.step(.2);frame();scene(1)
    assert(counts()==0 and h.vfx,'lockpick took over during the probe put-away motion')
    h.step(.21);frame();scene(1)
    local equipped,guarded,published=counts()
    assert(equipped==1 and guarded==1 and published==1 and not h.vfx and not h.view.busy())
    assert(env.preMinigameRight==h.weapon and env.preMinigameStance==1)
    for _,entry in ipairs(h.log)do
        assert(not(entry.name=='equipment'and entry.value==h.weapon),
            'probe handoff redrew the original weapon before the pick')
    end
end

local function lockRestore(h)
    local env={self=h.player,Actor=h.Actor,core=h.core,cfg={debugLogging=false},
        mini=balance.security.overhaul.minigame,preMinigameRight=h.weapon,preMinigameStance=1,
        minigameEquipmentCaptured=true,number=function(n,f)return tonumber(n)or f end,
        clearPlayerPickSwap=function()end,stopLockpickLoop=function()end,
        setStance=function(s)h.Actor.setStance(h.player,s)end,currentStance=function()return h.stance end}
    env.finishMinigameEquipmentRestore=function()env.minigameEquipmentRestore=nil end
    local src=read('scripts/Requiem/security_lockpicking_player.lua')
    env.setRightHand=extract(src,'local function setRightHand(', 'local function captureMinigameEquipment(',
        'setRightHand',env)
    local restore=extract(src,'local function restoreMinigameEquipment(', 'local function aimedLockedObject(',
        '{begin=restoreMinigameEquipment,update=updateMinigameEquipmentRestore}',env)
    return env,restore
end
for _,lostAt in ipairs({'entry','swap','timeout'})do
    local h=harness();h.equipment.right=h.probe
    local env,restore=lockRestore(h)
    if lostAt=='entry'then h.weapon.deleted=true end
    restore.begin('test');h.apply()
    h.time=.45;restore.update(h.time)
    if lostAt=='timeout'then h.weapon.deleted=true;h.time=4;restore.update(h.time);h.apply()
    else
        if lostAt=='swap'then h.weapon.deleted=true end
        restore.update(h.time);h.apply();h.time=.55;restore.update(h.time);h.apply()
    end
    assert(h.equipment.right==nil and h.stance==0,'lock restore raised fists after a lost weapon: '..lostAt)
end
-- Nothing stance is immediate. Keep the old tool through its full motion,
-- including a slowed clip which outlasts the former3s restoration watchdog.
for _,speed in ipairs({1,.05})do
    local h=harness();h.equipment.right=h.probe;h.speed=speed
    local env,restore=lockRestore(h)
    restore.begin('normal');h.apply()
    assert(h.stance==0 and h.equipment.right==h.probe)
    local duration=.4/speed
    for _,fraction in ipairs({0,.2,.5,.8,.99})do
        h.time=duration*fraction;restore.update(h.time);h.apply()
        assert(h.equipment.right==h.probe and env.minigameEquipmentRestore,
            'weapon replaced a native pick before its unequip stop key')
    end
    h.time=duration+.01;restore.update(h.time);h.apply()
    assert(h.equipment.right==h.probe,'finishing the clip also skipped equipment submission')
    restore.update(h.time);h.apply()
    assert(h.equipment.right==h.weapon and h.stance==0)
    h.time=h.time+.1;restore.update(h.time);h.apply();restore.update(h.time)
    assert(h.stance==1 and not env.minigameEquipmentRestore)
end
do
    local h=harness();h.show();h.playing.pickprobe=false;h.step();h.step(.2)
    assert(h.vfx and h.view.busy())
    local saved=h.view.save();h.view.load(saved);h.step();h.apply()
    assert(not h.vfx and not h.playing.pickprobe and h.equipment.right==h.weapon and h.stance==1,
        'current load retained a put-away clip over the restored weapon')
end
report('PASS: real probe model/gesture after native weapon sheath, exact saved hand/stance restoration, last-copy wear, cancellation/failures/handoff; shared gate across12 weapon families, complete native/visual tool stow (including 8s slowed clips), actual lock entry/scene/handoff/restore ordering')
