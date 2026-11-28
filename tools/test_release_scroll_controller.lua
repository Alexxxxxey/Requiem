-- Actual controller branches + actual PLAYER/GLOBAL scroll receipts. Engine
-- input/animation/events are mocked; the separately tested executors consume
-- real receipts through one-shot spies. This is not native gameplay validation.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local rules=require('scripts.Requiem.channel_scroll_rules')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/casting_controller_player.lua')
local globalEvents,playerEvents,items={}, {}, {}
local selectedItem,selectedSpell=nil,nil
local stance,moving,frozen,shocked=1,true,false,false
local physicalQuick,physicalUse=false,false
local phase,animationElapsed,animationDuration='none',0,0
local resumeFails,animationFails,executorFails=false,false,false
local removals,refunds,dispatches,native,costCalls,statReads,empowerCalls=0,0,0,0,0,0,0
local allowOrdinaryCost=false
local calls,animations,messages={}, {}, {}
local player={id='player',isValid=function()return true end}
function player:sendEvent(name,data)playerEvents[#playerEvents+1]={name=name,data=data}end
local function item(def,count,expires)
    local o={id='scroll'..(#items+1),recordId=def.recordId,count=count or 1,
        parentContainer=player,owner={recordId='owner'},data={},expireOnRemoval=expires}
    function o:isValid()return not self.expired end
    function o:remove(n)
        assert(n==1 and selectedItem==self)
        self.count=self.count-n;removals=removals+1
        if self.count==0 then
            selectedItem=nil;stance=0
            if self.expireOnRemoval then self.expired=true end
        end
    end
    function o:moveInto(destination)assert(destination==items);self.parentContainer=player end
    items[#items+1]=o;return o
end
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},getStance=function()return stance end,
    canMove=function()return moving end,isDead=function()return not moving end,
    getSelectedSpell=function()return selectedSpell and {id=selectedSpell}end,
    getSelectedEnchantedItem=function()return selectedItem end,inventory=function()return items end,
    stats={dynamic={magicka=function()statReads=statReads+1;error('scroll accessed Magicka')end}}}
local core={isWorldPaused=function()return false end,l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end,
    magic={ENCHANTMENT_TYPE={CastOnce=0},enchantments={records={}}}}
for _,def in ipairs(rules.definitions())do core.magic.enchantments.records[def.enchantmentId]={type=0}end
local I={InventoryExtender={update=function()end},RequiemElementalControl={
    isFrozen=function()return frozen end,isShocked=function()return shocked end},
    RequiemChannelAnimation={isActive=function()return phase~='none'end,getPhase=function()return phase end}}
local function cost()
    costCalls=costCalls+1;assert(allowOrdinaryCost,'scroll entered a Magicka transaction')
end
I.RequiemMagicCostTransaction={reserveDirectCast=function()cost();return true,'magic-reservation',30 end,
    commitDirectReservation=function()cost();return true end,refundDirectReservation=function()cost();return true end,
    commitDirectCast=function()cost();return true end,prepareCast=function()cost();return true end}
local self={object=player,controls={},ATTACK_TYPE={NoAttack=0,Any=1}}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,Player={objectIsInstance=function(o)return o==player end},
    Book={objectIsInstance=function(o)return rules.byRecord(o.recordId)~=nil end,
        record=function(o)return {isScroll=true,enchant=assert(rules.byRecord(o.recordId)).enchantmentId}end},
    Item={itemData=function(o)return o.data end}}
package.loaded['openmw.ui']={showMessage=function(k)messages[#messages+1]=k end}
package.loaded['openmw.world']={createObject=function(id,count)
    refunds=refunds+count;return item(assert(rules.byRecord(id)),count)
end}
local localScript,globalScript
local function runtime()
    localScript=dofile('scripts/Requiem/channel_scroll_player.lua')
    globalScript=dofile('scripts/Requiem/channel_scroll_global.lua')
    I.RequiemChannelScrolls=localScript.interface;I.RequiemScrollPayments=globalScript.interface
end
runtime()
local function execute(id,empowered,castSource)
    if castSource then
        assert(empowered==false,'scroll must use normal power despite owned empowerment perk')
        if executorFails then return false end
        if not I.RequiemChannelScrolls.consumeRelease(castSource,id) then return false end
    end
    dispatches=dispatches+1;calls[#calls+1]={id=id,empowered=empowered,source=castSource}
    return true
end
local jumpApi={canRelease=function()return true end,release=execute}
local burdenApi={release=function(id,empowered,costToken,castSource)
    if castSource then assert(costToken==nil)end
    return execute(id,empowered,castSource)
end}
I.RequiemJumpCharge=jumpApi;I.RequiemTargetedSpells=burdenApi
local env,handlers={},{}
env=setmetatable({profiles=profiles,I=I,Actor=Actor,self=self,core=core,cfg=balance.magicCasting,
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    lower=function(v)return tostring(v or ''):lower()end,number=function(v,d)return tonumber(v)or d end,
    selectedSpellId=function()return selectedSpell end,spellStance=function()return stance==1 end,
    selectedStaffEnchantment=function()return false end,
    empoweredForReady=function(profile)
        empowerCalls=empowerCalls+1;return true,profiles.empoweredDefinition(profile)
    end,requiemDebugEnabled=function()return false end,
    setCastMode=function(mode)env.currentCastMode=mode end,
    startCastingVfx=function()end,stopCastingVfx=function()end,stopPreparedAudio=function()end,
    startPreparationAnimation=function(duration,profile,mode,id)
        animations[#animations+1]={duration=duration,mode=mode,id=id}
        animationElapsed=0;animationDuration=duration;phase=animationFails and 'none' or 'prepare'
        return not animationFails
    end,preparationAnimationReady=function()return phase=='hold'end,
    stopPreparationAnimation=function(_,release)
        if release and resumeFails then return false end
        phase=release and 'release' or 'none';return true
    end,startPreparedWindupSound=function()end,stopPreparedWindupSound=function()end,
    playPreparedReleaseSound=function()end,setRitualMovementLocked=function()end,
    osscApiReady=function()return true end,triggerOssc=function()native=native+1;error('native scroll cast')end,
    ui=package.loaded['openmw.ui'],L=function(k)return k end,
    reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={},
    async={callback=function(_,fn)return fn end},input={bindAction=function(k,fn)handlers[k]=fn end},
    readRequiemQuickCast=function()return physicalQuick end,nativeOsscQuickCastPressed=function()return false end,
    nativePulsePhase=0,pendingContexts={},contextSerial=0,currentCastMode='none',
    rawQuickCast=false,lastRawQuickCast=false,rawReadyCast=false,lastRawReadyCast=false,
    castVfx={release=function()end,clearMageArmor=function()end},
},{__index=_G})
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
    local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    local loader=assert(loadstring(body..'\nreturn '..first));setfenv(loader,env);env[first]=loader()
end
for _,pair in ipairs({{'actionValue','readRequiemQuickCast'},
    {'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
    {'setChannel','startPreparationAnimation'},{'profileUsesDirectExecutor','profileMaterializesInHeldPose'},
    {'reserveDirectMagicCost','commitReservedMagicCost'},{'commitReservedMagicCost','refundReservedMagicCost'},
    {'refundReservedMagicCost','prepareMagicCost'},{'prepareMagicCost','commitDirectMagicCost'},
    {'commitDirectMagicCost','executeProfiledRelease'},{'executeProfiledRelease','requestScrollRelease'},
    {'requestScrollRelease','scrollReleaseAllowed'},{'scrollReleaseAllowed','enqueueContext'},
    {'beginChannelPreparation','updateChannelPreparation'},{'updateChannelPreparation','resetPressState'},
    {'resetPressState','beginPress'},{'beginPress','updateHeld'},{'updateHeld','finishQuickRelease'},{'finishQuickRelease','endPress'},
    {'endPress','resetReadyState'},{'resetReadyState','beginReadyPress'},
    {'beginReadyPress','updateReadyHeld'},{'updateReadyHeld','endReadyPress'},
    {'endReadyPress','finishReadyRelease'},{'finishReadyRelease','updateScrollRelease'},
    {'updateScrollRelease','applyNativePulse'},{'applyNativePulse','expireContexts'},
    {'resetInput','parseCastingState'},{'bindReadyAction','setCastMode'},
    {'onFrame','onUpdate'},{'onSave','onLoad'}})do install(pair[1],pair[2])end
local loadBody=assert(source:match('(local function onLoad%b().-)\nreturn {'))
local loader=assert(loadstring(loadBody..'\nreturn onLoad'));setfenv(loader,env);env.onLoad=loader()
I.RequiemCastingController={interrupt=env.resetInput}
assert(env.bindReadyAction())
local function global(index)
    local e=table.remove(globalEvents,index or 1);assert(e,'missing GLOBAL event')
    assert(globalScript.eventHandlers[e.name],e.name)(e.data);return e
end
local function playerDelivery()
    local e=table.remove(playerEvents,1);assert(e,'missing PLAYER event')
    assert(localScript.eventHandlers[e.name],e.name)(e.data);return e
end
local function drain()
    while #globalEvents>0 or #playerEvents>0 do
        while #globalEvents>0 do global()end
        while #playerEvents>0 do playerDelivery()end
    end
end
local function count(id)local n=0;for _,o in ipairs(items)do if o.recordId==id then n=n+o.count end end;return n end
local function frame(dt)
    if phase=='prepare' then
        animationElapsed=animationElapsed+dt
        if animationElapsed>=animationDuration then phase='hold'end
    end
    if physicalUse or env.rawReadyCast then
        local owned=env.readyScrollSource or env.pendingScrollRelease
        local result=handlers.Use(nil,physicalUse)
        if (env.cfg.enabled~=false and stance==1) or owned then assert(result==false)end
    end
    env.onFrame(dt)
end
local function reset()
    env.resetInput('test-reset');physicalQuick=false;physicalUse=false
    drain();phase='none';stance=1;moving=true;frozen=false;shocked=false
    env.cfg.enabled=true;executorFails=false;resumeFails=false;animationFails=false
    I.RequiemJumpCharge=jumpApi;I.RequiemTargetedSpells=burdenApi
    assert(not localScript.engineHandlers.onSave().context and not env.pendingScrollRelease)
end
local function select(def,n,expires)
    reset();selectedSpell=nil;selectedItem=item(def,n,expires);return selectedItem
end
local function begin(quick)
    if quick then physicalQuick=true else physicalUse=true end
    frame(0)
    assert(env.currentCastMode==(quick and 'preparing' or 'ready-preparing'))
end
local function prepared(quick)
    local halfDuration=animationDuration/2
    frame(halfDuration);assert(env.currentCastMode==(quick and 'preparing' or 'ready-preparing'))
    frame(halfDuration);assert(env.currentCastMode=='ready')
    assert(#globalEvents==0,'reaching READY never automatically spends/releases')
end
local function release(quick)
    if quick then physicalQuick=false else physicalUse=false;assert(handlers.Use(nil,false)==false)end
    frame(0)
    assert((quick and env.quickReleasePending or env.readyReleasePending) and phase=='release' and #globalEvents==0,
        'both routes must resume before payment')
    frame(.1);assert(#globalEvents==0,'payment must wait for animation release marker')
    phase='recovery';frame(0)
    assert(env.pendingScrollRelease and #globalEvents==1)
end
local function payAndComplete()
    drain();frame(0)
    assert(not env.pendingScrollRelease and env.currentCastMode=='none')
end

local releaseDefinitions={}
for _,def in ipairs(rules.definitions())do
    if def.castType=='release' and not def.armorSpellId and def.school~='conjuration'
        and def.school~='destruction' and def.school~='restoration'
        and def.school~='illusion' then releaseDefinitions[#releaseDefinitions+1]=def end
end
assert(#releaseDefinitions==6)
assert(balance.channelScrolls.knockAdept==nil and rules.byRecord('requiem_scroll_knock_adept')==nil)
for _,def in ipairs(releaseDefinitions)do
    assert(profiles.prepareTime(profiles.get(def.spellId),false)>0)
    for _,quick in ipairs({false,true})do
        -- Physical hold, inherited preparation and Ready's release marker precede
        -- exact payment. Scrolls skip both reservation and empowerment lookup.
        local stack=select(def,3);local removed,cast,empower=removals,dispatches,empowerCalls
        begin(quick);frame(.1)
        if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end
        frame(0);drain();assert(stack.count==3 and removals==removed and dispatches==cast)
        reset();selectedItem=stack;begin(quick);prepared(quick);release(quick)
        for _=1,5 do frame(.2)end
        assert(removals==removed and dispatches==cast and #globalEvents==1)
        assert(handlers.Use(nil,true)==false,'pending receipt must suppress native Use')
        physicalUse=false;handlers.Use(nil,false)
        env.beginPress();env.beginReadyPress();assert(#globalEvents==1,'pending owner prevents second preparation')
        payAndComplete();assert(stack.count==2 and removals==removed+1 and dispatches==cast+1)
        assert(calls[#calls].id==def.spellId and calls[#calls].empowered==false and empowerCalls==empower)
        assert(calls[#calls].source.recordId==def.recordId,'shared profiles must retain exact scroll identity')
        assert(costCalls==0 and statReads==0 and native==0)

        -- Registry-valid count zero and invalid native refs both support the
        -- last-copy auto-clear/Nothing stance across Pay -> Paid dispatch.
        for _,expires in ipairs({false,true})do
            stack=select(def,1,expires);cast=dispatches
            begin(quick);prepared(quick);release(quick);global()
            assert(stack.count==0 and selectedItem==nil and stance==0 and stack:isValid()==not expires)
            assert(handlers.Use(nil,true)==false)
            physicalUse=false;handlers.Use(nil,false);frame(.1)
            assert(env.pendingScrollRelease and dispatches==cast)
            payAndComplete();assert(dispatches==cast+1)
        end

        -- Rejected executor paths remain refundable and never enter native
        -- casting: missing interface, explicit refusal, bad animation/resume.
        for _,failure in ipairs({'missing','refused','animation'})do
            stack=select(def,2);cast=dispatches;local refunded=refunds
            if failure=='animation' then
                animationFails=true
                if quick then physicalQuick=true else physicalUse=true end
                frame(0);reset();assert(stack.count==2 and dispatches==cast and refunds==refunded)
            else
                begin(quick);prepared(quick);release(quick)
                if failure=='missing' then
                    if def.spellId==balance.channelScrolls.jump.spellId then I.RequiemJumpCharge=nil else I.RequiemTargetedSpells=nil end
                else executorFails=true end
                payAndComplete();assert(stack.count==1 and refunds==refunded+1 and dispatches==cast)
            end
        end
        if not quick then
            stack=select(def,2);begin(false);prepared(false);resumeFails=true
            physicalUse=false;handlers.Use(nil,false);frame(0);drain()
            assert(not env.pendingScrollRelease and not env.readyProfile and stack.count==2)

            -- Weapon stance never qualifies for the automatic exhausted-item
            -- Nothing exception. Lost release animation before its marker also
            -- cancels without paying, even though READY was already reached.
            for _,when in ipairs({'preparing','pending'})do
                stack=select(def,1);cast=dispatches;local refunded=refunds
                begin(false)
                if when=='pending' then prepared(false);release(false);global()else frame(.1)end
                stance=2;frame(0);drain();frame(0)
                assert(dispatches==cast and not localScript.engineHandlers.onSave().context)
                assert(refunds==refunded+(when=='pending'and 1 or 0))
            end
            stack=select(def,1);begin(false);prepared(false)
            physicalUse=false;handlers.Use(nil,false);frame(0)
            assert(env.readyReleasePending and #globalEvents==0)
            phase='none';frame(0);drain()
            assert(not env.readyProfile and not env.pendingScrollRelease and stack.count==1)
        end

        -- Genuine selection/stance/mobility/control changes cannot carry a
        -- prepared or paid owner to a different source; late Paid is inert.
        for _,when in ipairs({'preparing','pending'})do
            for _,interrupt in ipairs({'selection','immobile','frozen','shocked','reset','disabled'})do
                stack=select(def,2);cast=dispatches;local refunded=refunds;removed=removals
                begin(quick)
                if when=='pending' then prepared(quick);release(quick);global()else frame(.1)end
                if interrupt=='selection' then selectedItem=item(balance.channelScrolls.levitation,1)
                elseif interrupt=='immobile' then moving=false
                elseif interrupt=='frozen' then frozen=true
                elseif interrupt=='shocked' then shocked=true
                elseif interrupt=='disabled' then env.cfg.enabled=false
                else
                    env.resetInput('external-control');physicalQuick=false;physicalUse=false
                end
                frame(0);drain();frame(0)
                assert(dispatches==cast and not localScript.engineHandlers.onSave().context,
                    def.recordId..' '..tostring(quick)..' '..when..' '..interrupt..' retained source')
                assert(removals==removed+(when=='pending'and 1 or 0))
                assert(refunds==refunded+(when=='pending'and 1 or 0))
                reset()
            end
        end

        -- Payment canceled before Pay, and old acknowledgment after a fresh
        -- owner begins, preserve both quantities and the new preparation.
        stack=select(def,2);cast=dispatches;removed=removals;local refunded=refunds
        begin(quick);prepared(quick);release(quick);env.resetInput('before-global')
        global(2);drain();assert(removals==removed and refunds==refunded and dispatches==cast)
        stack=select(def,2);begin(quick);prepared(quick);release(quick);global()
        local late=playerEvents;playerEvents={};env.resetInput('before-ack');drain()
        local other=def==balance.channelScrolls.jump and balance.channelScrolls.burden or balance.channelScrolls.jump
        if def==balance.channelScrolls.knockApprentice then other=balance.channelScrolls.knockExpert
        elseif def==balance.channelScrolls.knockExpert then other=balance.channelScrolls.knockApprentice end
        selectedItem=item(other,2);stance=1;physicalQuick=false;physicalUse=false;frame(0)
        begin(quick)
        for _,event in ipairs(late)do localScript.eventHandlers[event.name](event.data)end
        assert(dispatches==cast and env.currentCastMode==(quick and 'preparing' or 'ready-preparing'))
        reset()

        -- Fresh current-version PLAYER/controller state never restores input.
        -- Pre-dispatch paid state refunds; completed dispatch stays spent.
        for _,when in ipairs({'preparing','pending','dispatched'})do
            stack=select(def,2);cast=dispatches;refunded=refunds
            begin(quick)
            if when~='preparing' then prepared(quick);release(quick);global()end
            if when=='dispatched' then drain()end
            local savedLocal=localScript.engineHandlers.onSave()
            local savedGlobal=globalScript.engineHandlers.onSave()
            local savedController=env.onSave()
            env.resetInput('load');globalEvents={};playerEvents={}
            runtime();globalScript.engineHandlers.onLoad(savedGlobal);localScript.engineHandlers.onLoad(savedLocal)
            env.onLoad(savedController);drain()
            assert(not env.readyProfile and not env.pressKind and not env.pendingScrollRelease)
            assert(not localScript.engineHandlers.onSave().context)
            assert(dispatches==cast+(when=='dispatched'and 1 or 0))
            assert(refunds==refunded+(when=='pending'and 1 or 0))
            assert(not env.rawQuickCast and not env.rawReadyCast)
            reset()
        end
    end
end
assert(costCalls==0 and statReads==0 and native==0)
report('PASS: all six release scrolls through actual Quick/Ready controller + PLAYER/GLOBAL receipts; exact record identity with shared Jump profiles and Apprentice/Expert source isolation; inherited preparation/Ready marker timing, zero Magicka/no reservations/no empowerment, early cancel, pending owner/native suppression, last-copy auto-clear, unavailable dispatch refunds, source/control/reset/load cleanup and stale callback isolation')

-- Ordinary learned Jump/Burden keep preparation reservations and empowerment;
-- an unrelated native scroll still retains native Use ownership.
for _,def in ipairs({balance.channelScrolls.jump,balance.channelScrolls.burden})do
    for _,quick in ipairs({false,true})do
        reset();selectedItem=nil;selectedSpell=def.spellId;allowOrdinaryCost=true
        local beforeCost,beforeCast=costCalls,dispatches
        if quick then physicalQuick=true else physicalUse=true end
        frame(0);assert(costCalls==beforeCost+1)
        frame(.30)
        if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end
        frame(0)
        assert(dispatches==beforeCast,'ordinary Quick also waits for its stroke')
        phase='recovery';frame(0)
        assert(costCalls==beforeCost+2 and dispatches==beforeCast+1 and calls[#calls].source==nil)
        assert(calls[#calls].empowered==not quick)
        allowOrdinaryCost=false
    end
end
reset();selectedSpell=nil;selectedItem={recordId='vanilla_scroll',isValid=function()return true end}
assert(handlers.Use(nil,true)==true and not env.rawReadyCast)
report('PASS: ordinary learned release reservation/empowerment routes and unrelated native Use ownership preserved')
