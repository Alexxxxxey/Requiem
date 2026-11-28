-- Actual controller branches, PLAYER/GLOBAL receipts and detection provider.
-- Only engine APIs/events are mocked; this is not native gameplay.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local rules=require('scripts.Requiem.channel_scroll_rules')
local definitions={}
for _,def in ipairs(rules.definitions()) do
    if def.detectionKind then
        assert(def.castType=='channel' and def.school=='mysticism')
        definitions[#definitions+1]=def
    end
end
assert(#definitions==11)
local legacy={life=balance.detectLife,key=balance.detectObjects.key,
    enchantment=balance.detectObjects.enchantment,container=balance.detectObjects.container}
local function detection(def) return assert(legacy[def.detectionKind] or balance.detection.spells[def.detectionKind]) end
local function effectId(def) return assert(detection(def).channelEffectId) end
local function providerName(def)
    local profile=assert(profiles.get(def.spellId))
    return profile.channelProvider and profile.channelProvider:gsub('^detect%-','') or def.spellId
end
local function read(path) local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local globalEvents,playerEvents={},{}
local selectedItem,selectedSpell=nil,nil
local baseEffects,nativeEffects={},{}
for _,def in ipairs(definitions) do
    local config=detection(def)
    assert(config.rangeFeet==150 and config.spellId==def.spellId)
    baseEffects[assert(config.effectId)]=7
    nativeEffects[config.effectId]=7
    nativeEffects[effectId(def)]=0
end
local animated,animationReady,stance,moving=true,true,true,true
local weaponDrawn,dead,failEffect,failAnimation,failPrepare=false,false,false,false,false
local refuseStart,refusePrepare=false,false
local removals,refunds,costCalls,statReads,skillReads,noise,xp=0,0,0,0,0,0,0
local magicka={current=0}
local items,routes={},{}
local player={id='player',isValid=function() return true end}
function player:sendEvent(name,data) playerEvents[#playerEvents+1]={name=name,data=data} end
local function item(count,definition)
    local def=assert(definition)
    local object={id='scroll'..tostring(#items+1),recordId=def.recordId,
        count=count,parentContainer=player,owner={},data={}}
    function object:isValid() return not self.expired end
    function object:remove(amount)
        assert(amount==1);self.count=self.count-amount;removals=removals+1
        if self.count==0 and selectedItem==self then
            selectedItem=nil;stance=false
            if self.expireOnRemoval then self.expired=true end
        end
    end
    function object:moveInto() self.parentContainer=player end
    items[#items+1]=object;return object
end
local effects={getEffect=function(_,id) return {magnitude=nativeEffects[id] or 0} end,
    modify=function(_,amount,id)
        if failEffect and amount>0 then error('native effect modification refused') end
        nativeEffects[id]=(nativeEffects[id] or 0)+amount
    end}
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},canMove=function() return moving end,
    isDead=function() return dead end,
    getStance=function() return weaponDrawn and 2 or (stance and 1 or 0) end,
    getSelectedSpell=function() return selectedSpell and {id=selectedSpell} end,
    getSelectedEnchantedItem=function() return selectedItem end,
    activeEffects=function() return effects end,inventory=function() return items end,
    spells=function() error('Scroll required learned spell') end,
    stats={dynamic={magicka=function() statReads=statReads+1;return magicka end}}}
local I={RequiemChannelAnimation={
        start=function() if failAnimation then return false end;animated=true;return true end,
        stop=function() animated=false end,isActive=function() return animated end,
        getPhase=function() return animated and 'hold' or 'none' end},
    RequiemSpellNoise={emitCast=function() noise=noise+1 end},
    RequiemMovement={refresh=function() end},InventoryExtender={update=function() end},
    RequiemActorPerks={isActive=function() return true end},
    SkillProgression={skillUsed=function() xp=xp+1 end}}
local self={object=player,position={z=0},cell={hasWater=false},controls={},ATTACK_TYPE={NoAttack=0}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,
    NPC={stats={skills={mysticism=function() skillReads=skillReads+1;error('Detection scroll read actual skill') end}}},
    Player={objectIsInstance=function(object) return object==player end},
    Book={objectIsInstance=function(object) return rules.byRecord(object.recordId)~=nil end,
        record=function(object) return {isScroll=true,enchant=assert(rules.byRecord(object.recordId)).enchantmentId} end},
    Item={itemData=function(object) return object.data end}}
local enchantments={}
for _,def in ipairs(definitions) do enchantments[def.enchantmentId]={type=0} end
package.loaded['openmw.core']={magic={ENCHANTMENT_TYPE={CastOnce=0},enchantments={records=enchantments}},
    isWorldPaused=function() return false end,l10n=function() return function(key) return key end end,
    sendGlobalEvent=function(name,data) globalEvents[#globalEvents+1]={name=name,data=data} end}
package.loaded['openmw.world']={createObject=function(recordId,count)
    refunds=refunds+count;return item(count,assert(rules.byRecord(recordId)))
end}
package.loaded['openmw.ui']={showMessage=function() end}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate) costCalls=costCalls+1;return rate end}
package.loaded['scripts.Requiem.stream_channel']={reset=function() end,start=function() return true end,
    update=function() end,stop=function() end,save=function() end,hit=function() end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function() end,stop=function() end,maintainHands=function() end}
local localScript,globalScript,provider
local function loadRuntime()
    localScript=dofile('scripts/Requiem/channel_scroll_player.lua')
    globalScript=dofile('scripts/Requiem/channel_scroll_global.lua')
    provider=dofile('scripts/Requiem/detect_channel_player.lua')
    I.RequiemChannelScrolls=localScript.interface
    I.RequiemDetectChannel=setmetatable({
        canStart=function(...)
            if refusePrepare then return false end
            return provider.interface.canStart(...)
        end,
        setExternalActive=function(value,reason,name,options)
            routes[#routes+1]={value=value,reason=reason,name=name,options=options}
            if value and refuseStart then return false end
            return provider.interface.setExternalActive(value,reason,name,options)
        end,
    },{__index=provider.interface})
end
loadRuntime()
local source=read('scripts/Requiem/casting_controller_player.lua')
local handlers,env={},nil
env=setmetatable({castVfx={release=function()end},profiles=profiles,I=I,Actor=Actor,self=self,cfg={},
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    selectedSpellId=function() return selectedSpell end,spellStance=function() return stance and not weaponDrawn end,
    selectedStaffEnchantment=function()return false end,
    lower=function(value) return tostring(value or ''):lower() end,
    number=function(value,fallback) return tonumber(value) or fallback end,
    empoweredForReady=function() return true,{enabled=true} end,requiemDebugEnabled=function() return false end,
    setCastMode=function(mode) env.currentCastMode=mode end,
    startCastingVfx=function() end,stopCastingVfx=function() end,stopPreparedAudio=function() end,
    startPreparationAnimation=function() if failPrepare then return false end;animated=true;return true end,
    preparationAnimationReady=function() return animationReady end,
    stopPreparationAnimation=function() animated=false;return true end,
    startPreparedWindupSound=function() end,setRitualMovementLocked=function() end,
    osscApiReady=function() return true end,ui=package.loaded['openmw.ui'],L=function(key) return key end,
    triggerOssc=function() error('Detection scroll entered native OSSC cast') end,
    reflectCfg={},telekinesisCfg={},detectLifeCfg=balance.detectLife,detectObjectsCfg=balance.detectObjects,
    async={callback=function(_,callback) return callback end},
    input={bindAction=function(key,callback) handlers[key]=callback end},
},{__index=_G})
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
    local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last))
    local fn=assert(loadstring(body..'\nreturn '..first));setfenv(fn,env);env[first]=fn()
end
for _,pair in ipairs({{'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
    {'setChannel','startPreparationAnimation'},{'beginChannelPreparation','updateChannelPreparation'},
    {'updateChannelPreparation','resetPressState'},{'resetPressState','beginPress'},{'beginPress','updateHeld'},
    {'updateHeld','endPress'},{'endPress','resetReadyState'},{'resetReadyState','beginReadyPress'},
    {'beginReadyPress','updateReadyHeld'},{'updateReadyHeld','endReadyPress'},{'endReadyPress','applyNativePulse'},
    {'bindReadyAction','setCastMode'}}) do install(pair[1],pair[2]) end
local stopped=assert(source:match('channelStopped = (function%b().-)%,\n        getMode'))
local loader=assert(loadstring('return '..stopped));setfenv(loader,env)
I.RequiemCastingController={channelStopped=loader(),interrupt=function() env.endReadyPress();env.endPress() end}
assert(env.bindReadyAction())
local function dispatchGlobal()
    local event=table.remove(globalEvents,1);assert(event)
    globalScript.eventHandlers[event.name](event.data);return event
end
local function dispatchPlayers()
    while #playerEvents>0 do
        local event=table.remove(playerEvents,1)
        localScript.eventHandlers[event.name](event.data)
    end
end
local function drain()
    while #globalEvents>0 or #playerEvents>0 do
        while #globalEvents>0 do dispatchGlobal() end
        dispatchPlayers()
    end
end
local function baseline()
    for id,magnitude in pairs(baseEffects) do near(nativeEffects[id],magnitude) end
    for _,def in ipairs(definitions) do near(nativeEffects[effectId(def)] or 0,0) end
end
local function select(def,count,expires)
    selectedSpell=nil;stance=true;weaponDrawn=false;moving=true;dead=false;animated=true;animationReady=true
    local stack=item(count,def);stack.expireOnRemoval=expires;selectedItem=stack;return stack
end
local function physicalUse()
    assert(handlers.Use(nil,true)==false,'Use failed to suppress native scroll cast')
end
local function begin(quick)
    if quick then env.rawQuickCast=true;env.beginPress()
    else physicalUse();env.beginReadyPress() end
    assert(env.currentCastMode=='preparing','PLAYER rejected physical held predicate')
end
local function update(quick,dt)
    if quick then env.updateHeld(dt) else env.updateReadyHeld(dt) end
    provider.engineHandlers.onUpdate(dt)
end
local function finish(quick)
    if quick then env.rawQuickCast=false;env.endPress()
    else handlers.Use(nil,false);env.endReadyPress() end
    drain();assert(not provider.interface.isActive());baseline()
end
local function duration(def)
    local value=profiles.prepareTime(profiles.get(def.spellId),false)
    near(value,.35);return value
end
local function readyForPayment(def,quick)
    update(quick,duration(def))
    assert(not provider.interface.isActive() and #globalEvents==1)
end
local function nativePayWithUseFrame()
    dispatchGlobal()
    physicalUse();assert(env.rawReadyCast,'Last-copy auto-clear lost physical hold')
    drain()
end
local function active(def)
    assert(provider.interface.isActive() and provider.interface.getProvider()==providerName(def))
    near(nativeEffects[effectId(def)],150)
    for _,other in ipairs(definitions) do
        if other~=def then near(nativeEffects[effectId(other)] or 0,0) end
    end
    for id,magnitude in pairs(baseEffects) do near(nativeEffects[id],magnitude) end
    assert(provider.interface.getMovementProfile()==nil)
    assert(magicka.current==0 and costCalls==0 and statReads==0 and skillReads==0 and xp==0)
end
local function reload()
    local savedGlobal=globalScript.engineHandlers.onSave()
    local savedLocal=localScript.engineHandlers.onSave()
    local savedProvider=provider.engineHandlers.onSave()
    loadRuntime();globalScript.engineHandlers.onLoad(savedGlobal)
    localScript.engineHandlers.onLoad(savedLocal);provider.engineHandlers.onLoad(savedProvider)
    env.resetReadyState();env.resetPressState();env.rawReadyCast=false;env.rawQuickCast=false
    env.currentCastMode='none';drain();baseline();assert(not provider.interface.isActive())
end

-- Unmapped vanilla CastOnce stays native; new owned selectors are intercepted.
selectedItem={recordId='unmapped-native-scroll',isValid=function() return true end}
assert(handlers.Use(nil,true)==true and not env.rawReadyCast)
selectedItem=nil
for index,def in ipairs(definitions) do
    local other=definitions[index==1 and 2 or 1]
    assert(profiles.quickCastEnabled(profiles.get(def.spellId)))
    assert(not profiles.empoweredDefinition(profiles.get(def.spellId)))
    local removed,refunded,emitted=removals,refunds,noise
    local stack=select(def,3)
    begin(false);update(false,duration(def)/2);finish(false)
    assert(stack.count==3 and removals==removed and refunds==refunded)
    begin(false);animationReady=false;update(false,duration(def)+1)
    assert(#globalEvents==0 and not provider.interface.isActive())
    animationReady=true;update(false,0);drain();active(def)
    for _=1,12 do physicalUse();update(false,.2);active(def) end
    finish(false)
    local startNoise=legacy[def.detectionKind] and 0 or 1
    assert(stack.count==2 and removals==removed+1 and refunds==refunded and noise==emitted+startNoise)

    -- Quick uses the same held provider and exact one-copy payment.
    stack=select(def,2);removed=removals
    begin(true);readyForPayment(def,true);update(true,1)
    assert(#globalEvents==1 and removals==removed)
    local paid=dispatchGlobal();globalScript.eventHandlers[paid.name](paid.data)
    drain();active(def);update(true,1);finish(true)
    assert(stack.count==1 and removals==removed+1)

    -- Both native count-zero handles and invalidated handles survive final
    -- payment clearing the selection and automatically lowering Spell stance.
    for _,expired in ipairs({false,true}) do
        stack=select(def,1,expired);removed=removals;refunded=refunds
        begin(false);readyForPayment(def,false);nativePayWithUseFrame();active(def)
        assert(selectedItem==nil and stack.count==0 and not stance)
        assert(stack:isValid()==not expired)
        for _=1,5 do physicalUse();update(false,.2);active(def) end
        finish(false);assert(removals==removed+1 and refunds==refunded)
    end

    -- Preparation eligibility/animation failures happen before payment.
    for _,failure in ipairs({'canStart','preparation-animation'}) do
        stack=select(def,2);removed=removals;refunded=refunds
        refusePrepare=failure=='canStart';failPrepare=failure=='preparation-animation'
        physicalUse();env.beginReadyPress()
        assert(env.currentCastMode=='none' and #globalEvents==0)
        refusePrepare=false;failPrepare=false;finish(false)
        assert(removals==removed and refunds==refunded)
    end

    -- Refusal after payment refunds exactly one copy and removes any owned
    -- effect/animation. Confirm failure must use the same short alias/options.
    for _,failure in ipairs({'provider','effect','animation','confirm'}) do
        stack=select(def,2);removed=removals;refunded=refunds;emitted=noise
        begin(false);readyForPayment(def,false)
        refuseStart=failure=='provider';failEffect=failure=='effect';failAnimation=failure=='animation'
        local confirm=I.RequiemChannelScrolls.confirmActivated
        if failure=='confirm' then I.RequiemChannelScrolls.confirmActivated=function() return false end end
        drain()
        I.RequiemChannelScrolls.confirmActivated=confirm
        refuseStart=false;failEffect=false;failAnimation=false;finish(false)
        assert(removals==removed+1 and refunds==refunded+1)
        if failure=='confirm' then
            local cleanup
            for _,route in ipairs(routes) do
                if route.reason=='scroll-confirm-failed' then cleanup=route end
            end
            assert(cleanup and cleanup.value==false and cleanup.name==providerName(def)
                and cleanup.options and cleanup.options.castSource.recordId==def.recordId)
        else assert(noise==emitted) end
    end

    -- Genuine source selection/stance/incapacitation cancel early, while
    -- activated selection/stance/incapacitation/death/disable remain spent.
    for _,reason in ipairs({'selection','stance','incapacitation'}) do
        stack=select(def,2);removed=removals
        begin(false);update(false,.1)
        if reason=='selection' then selectedItem=item(2,other)
        elseif reason=='stance' then stance=false;weaponDrawn=true else moving=false end
        update(false,.01)
        assert(not provider.interface.isActive() and env.readyScrollSource==nil
            and env.readyChannelProvider==nil and localScript.engineHandlers.onSave().context==nil)
        finish(false);assert(removals==removed)
    end
    for _,reason in ipairs({'selection','stance','incapacitation','death','disable','animation'}) do
        stack=select(def,1);removed=removals;refunded=refunds
        begin(false);readyForPayment(def,false);nativePayWithUseFrame();active(def)
        if reason=='selection' then selectedItem=item(2,other)
        elseif reason=='stance' then weaponDrawn=true
        elseif reason=='incapacitation' then moving=false
        elseif reason=='death' then dead=true
        elseif reason=='disable' then balance.magicCasting.enabled=false
        else animated=false end
        if reason=='death' or reason=='disable' or reason=='animation' then
            -- No controller frame/polling: the real provider's canonical-ID
            -- callback must immediately release even a legacy routed alias.
            provider.engineHandlers.onUpdate(.01)
        else update(false,.01) end
        assert(not provider.interface.isActive() and env.readyScrollSource==nil
            and env.readyChannelProvider==nil and env.currentCastMode=='none'
            and localScript.engineHandlers.onSave().context==nil,
            def.detectionKind..' did not immediately clear '..reason)
        assert(#globalEvents==1 and globalEvents[1].name=='RequiemChannelScrollFinalize')
        baseline();finish(false);balance.magicCasting.enabled=true
        assert(removals==removed+1 and refunds==refunded)
    end

    -- Cancel-before-Pay tombstones without debit; Pay-before-Cancel refunds.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);handlers.Use(nil,false);env.endReadyPress()
    local cancel=table.remove(globalEvents,2)
    assert(cancel and cancel.name=='RequiemChannelScrollCancel')
    globalScript.eventHandlers[cancel.name](cancel.data);drain();baseline()
    assert(removals==removed and refunds==refunded and stack.count==2)
    stack=select(def,2);begin(false);readyForPayment(def,false);finish(false)
    assert(removals==removed+1 and refunds==refunded+1)

    -- A late Paid callback for a released source cannot activate/cancel a
    -- newer preparation, including switching legacy/generic provider names.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);dispatchGlobal()
    local late=playerEvents;playerEvents={}
    handlers.Use(nil,false);env.endReadyPress()
    selectedItem=item(2,other);stance=true;begin(false)
    for _,event in ipairs(late) do localScript.eventHandlers[event.name](event.data) end
    drain();assert(not provider.interface.isActive() and env.currentCastMode=='preparing')
    update(false,.1);finish(false)
    assert(refunds==refunded+1 and removals==removed+1)

    -- Saved active receipts stay spent; load never recreates a held effect.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);drain();active(def);reload()
    assert(removals==removed+1 and refunds==refunded and stack.count==1)
    -- A save before the queued Finalize is processed follows the same result.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);dispatchGlobal();dispatchPlayers();active(def)
    assert(#globalEvents==1 and globalEvents[1].name=='RequiemChannelScrollFinalize')
    reload();assert(removals==removed+1 and refunds==refunded and stack.count==1)
    -- An unactivated saved paid receipt refunds once; stale queued Paid is inert.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);dispatchGlobal();reload()
    assert(removals==removed+1 and refunds==refunded+1 and stack.count==1)
    -- Preparation alone has neither debit nor refund across current load.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);update(false,.1);reload()
    assert(removals==removed and refunds==refunded and stack.count==2)
end
assert(costCalls==0 and statReads==0 and skillReads==0 and xp==0)
report('PASS: all11 detection scrolls actual controller/PLAYER/GLOBAL/provider; short aliases+generic;150ft/0Magicka/noXP/noempowerment; preparation, exact copy/last copy, refunds, confirm cleanup, interrupts, stale replies and current-load pending refund/active spent cleanup')
