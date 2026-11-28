-- Actual controller branches, PLAYER/GLOBAL receipts and maintained provider
-- together. Only engine APIs/events are mocked; this is not native gameplay.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local rules=require('scripts.Requiem.channel_scroll_rules')
local definitions={}
for _,def in ipairs(rules.definitions())do
    if def.castType=='channel' and not def.detectionKind then definitions[#definitions+1]=def end
end
assert(#definitions==3) -- release scrolls use their prepared executor integration
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local globalEvents,playerEvents={},{}
local selectedItem,selectedSpell=nil,nil
local baseEffects={levitate=5,waterwalking=7,waterbreathing=9}
local nativeEffects={levitate=5,waterwalking=7,waterbreathing=9}
local animated,animationReady,stance,moving=true,true,true,true
local weaponDrawn,failEffect,failAnimation=false,false,false
local removals,refunds,costCalls,statReads,noise=0,0,0,0,0
local casterSkill,skillReads=100,0
local magicka={current=0}
local items={}
local player={id='player',isValid=function()return true end}
function player:sendEvent(name,data)playerEvents[#playerEvents+1]={name=name,data=data}end
local function item(count,definition)
    local def=assert(definition)
    local object={id='scroll'..tostring(#items+1),recordId=def.recordId,
        count=count,parentContainer=player,owner={},data={}}
    -- isValid checks the registry handle, not quantity. Native count-zero
    -- inventory refs can remain valid until their container is unloaded.
    function object:isValid()return not self.expired end
    function object:remove(amount)
        assert(amount==1);self.count=self.count-amount;removals=removals+1
        if self.count==0 and selectedItem==self then
            selectedItem=nil
            -- MechanicsManager::update with no selected item/spell lowers
            -- native Spell stance before the cross-context Paid callback.
            stance=false
            if self.expireOnRemoval then self.expired=true end
        end
    end
    function object:moveInto()self.parentContainer=player end
    items[#items+1]=object;return object
end
local effects={getEffect=function(_,id)return {magnitude=nativeEffects[id] or 0}end,
    modify=function(_,amount,id)
        if failEffect and amount>0 then error('native effect modification refused')end
        nativeEffects[id]=(nativeEffects[id] or 0)+amount
    end}
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},canMove=function()return moving end,isDead=function()return false end,
    getStance=function()return weaponDrawn and 2 or (stance and 1 or 0) end,
    getSelectedSpell=function()return selectedSpell and {id=selectedSpell} end,
    getSelectedEnchantedItem=function()return selectedItem end,
    activeEffects=function()return effects end,inventory=function()return items end,
    stats={dynamic={magicka=function()statReads=statReads+1;return magicka end}}}
local I={RequiemChannelAnimation={start=function()if failAnimation then return false end;animated=true;return true end,
        stop=function()animated=false end,isActive=function()return animated end,
        getPhase=function()return animated and 'hold' or 'none' end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},RequiemMovement={refresh=function()end},
    InventoryExtender={update=function()end}}
local self={object=player,position={z=0},cell={hasWater=false},controls={},ATTACK_TYPE={NoAttack=0}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,
    NPC={stats={skills={alteration=function()
        skillReads=skillReads+1;return {base=casterSkill}
    end}}},
    Player={objectIsInstance=function(object)return object==player end},
    Book={objectIsInstance=function(object)return rules.byRecord(object.recordId)~=nil end,
        record=function(object)return {isScroll=true,enchant=assert(rules.byRecord(object.recordId)).enchantmentId}end},
    Item={itemData=function(object)return object.data end}}
local enchantments={}
for _,def in ipairs(definitions)do enchantments[def.enchantmentId]={type=0}end
package.loaded['openmw.core']={magic={ENCHANTMENT_TYPE={CastOnce=0},enchantments={records=enchantments}},
    isWorldPaused=function()return false end,l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end}
package.loaded['openmw.world']={createObject=function(recordId,count)
    refunds=refunds+count;return item(count,assert(rules.byRecord(recordId)))
end}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)costCalls=costCalls+1;return rate end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,start=function()return true end,
    update=function()end,stop=function()end,save=function()end,hit=function()end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
local localScript,globalScript,provider
local function loadRuntime()
    localScript=dofile('scripts/Requiem/channel_scroll_player.lua')
    globalScript=dofile('scripts/Requiem/channel_scroll_global.lua')
    provider=dofile('scripts/Requiem/detect_channel_player.lua')
    I.RequiemChannelScrolls=localScript.interface
    I.RequiemDetectChannel=provider.interface
end
loadRuntime()
local source=read('scripts/Requiem/casting_controller_player.lua')
local handlers,env={},nil
env=setmetatable({castVfx={release=function()end},profiles=profiles,I=I,Actor=Actor,self=self,cfg={},
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    selectedStaffEnchantment=function()return false end,
    selectedSpellId=function()return selectedSpell end,spellStance=function()return stance and not weaponDrawn end,
    lower=function(value)return tostring(value or ''):lower()end,
    number=function(value,fallback)return tonumber(value) or fallback end,
    empoweredForReady=function()return false end,requiemDebugEnabled=function()return false end,
    setCastMode=function(mode)env.currentCastMode=mode end,
    startCastingVfx=function()end,stopCastingVfx=function()end,stopPreparedAudio=function()end,
    startPreparationAnimation=function()animated=true;return true end,
    preparationAnimationReady=function()return animationReady end,
    stopPreparationAnimation=function()animated=false;return true end,
    startPreparedWindupSound=function()end,setRitualMovementLocked=function()end,
    osscApiReady=function()return true end,ui=package.loaded['openmw.ui'],L=function(key)return key end,
    triggerOssc=function()error('scroll entered native OSSC cast')end,
    reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={},
    async={callback=function(_,callback)return callback end},
    input={bindAction=function(key,callback)handlers[key]=callback end},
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
    {'bindReadyAction','setCastMode'}})do install(pair[1],pair[2])end
local stopped=assert(source:match('channelStopped = (function%b().-)%,\n        getMode'))
local loader=assert(loadstring('return '..stopped));setfenv(loader,env)
I.RequiemCastingController={channelStopped=loader(),interrupt=function()env.endReadyPress();env.endPress()end}
assert(env.bindReadyAction())
local function dispatchGlobal()
    local event=table.remove(globalEvents,1);assert(event)
    globalScript.eventHandlers[event.name](event.data)
    return event
end
local function drain()
    while #globalEvents>0 or #playerEvents>0 do
        while #globalEvents>0 do dispatchGlobal()end
        while #playerEvents>0 do
            local event=table.remove(playerEvents,1)
            localScript.eventHandlers[event.name](event.data)
        end
    end
end
local function baseline()
    for id,magnitude in pairs(baseEffects)do near(nativeEffects[id],magnitude)end
end
local function dry()
    self.cell.hasWater=false;self.cell.waterLevel=0;self.position.z=0
end
local function depth(value)
    self.cell.hasWater=true;self.cell.waterLevel=0;self.position.z=-value
end
local function select(def,count,expires)
    selectedSpell=nil;stance=true;weaponDrawn=false;moving=true;animated=true;animationReady=true
    local stack=item(count,def);stack.expireOnRemoval=expires;selectedItem=stack;return stack
end
local function physicalUse()
    assert(handlers.Use(nil,true)==false, debug.traceback('Use did not intercept'))
end
local function nativePayWithUseFrame()
    dispatchGlobal()
    -- The Use callback runs while last-copy payment has lowered native stance
    -- and Paid is waiting. It must preserve its physically held source.
    physicalUse();assert(env.rawReadyCast,'pending native auto-clear must preserve physical hold')
    drain()
end
local function begin(quick)
    if quick then env.rawQuickCast=true;env.beginPress()
    else physicalUse();env.beginReadyPress()end
    assert(env.currentCastMode=='preparing','real PLAYER begin must accept the physical held predicate')
end
local function update(quick,dt)
    if quick then env.updateHeld(dt)else env.updateReadyHeld(dt)end
    provider.engineHandlers.onUpdate(dt)
end
local function finish(quick)
    if quick then env.rawQuickCast=false;env.endPress()
    else handlers.Use(nil,false);env.endReadyPress()end
    drain();assert(not provider.interface.isActive());baseline()
end
local function duration(def)return profiles.prepareTime(profiles.get(def.spellId),false)end
local function readyForPayment(def,quick)
    update(quick,duration(def))
    assert(not provider.interface.isActive() and #globalEvents==1)
end
local function effectId(def)return assert(profiles.get(def.spellId)).channel.effectId end
local function active(def)
    assert(provider.interface.isActive())
    for id,magnitude in pairs(baseEffects)do near(nativeEffects[id],magnitude+(id==effectId(def) and 1 or 0))end
    local movement=provider.interface.getMovementProfile()
    if def==balance.channelScrolls.levitation then near(movement.multiplier,.6)
    else assert(movement==nil) end
end
local function fixedPowerWhileHeld(def)
    local readsBefore=skillReads
    for _,value in ipairs({0,25,100,175})do
        casterSkill=value
        provider.engineHandlers.onUpdate(.01)
        active(def)
    end
    assert(skillReads==readsBefore,'paid held scroll power must never query caster skill')
end

for _,def in ipairs(definitions)do
    dry()
    local beforeRemovals,beforeRefunds,beforeNoise=removals,refunds,noise
    local stack=select(def,3)
    -- Short holding cancels before payment. Animation readiness gates all
    -- profiles even when the inherited timer has already elapsed.
    begin(false);update(false,duration(def)/2);finish(false)
    assert(stack.count==3 and removals==beforeRemovals)
    begin(false);animationReady=false;update(false,duration(def)+1)
    assert(#globalEvents==0 and not provider.interface.isActive() and stack.count==3)
    animationReady=true;update(false,0);assert(#globalEvents==1);drain();active(def)
    fixedPowerWhileHeld(def);finish(false)
    assert(stack.count==2 and removals==beforeRemovals+1)
    -- One debit per uninterrupted hold, including a pending paid handshake and
    -- valid-zero native refs on the last stack item.
    for index=2,3 do
        begin(false);readyForPayment(def,false)
        update(false,1);assert(#globalEvents==1 and removals==beforeRemovals+index-1)
        if index==3 then nativePayWithUseFrame()
        else
            local paidEvent=dispatchGlobal()
            globalScript.eventHandlers[paidEvent.name](paidEvent.data) -- duplicate delivery
            drain()
        end
        active(def)
        for _=1,10 do physicalUse();update(false,.2)end
        assert(stack.count==3-index and removals==beforeRemovals+index)
        if index==3 then assert(selectedItem==nil and stack:isValid() and stack.count==0 and not stance)end
        finish(false)
    end
    assert(noise==beforeNoise+3 and refunds==beforeRefunds)
    -- An invalidated last-copy handle uses the same authenticated exception.
    stack=select(def,1,true);begin(false);readyForPayment(def,false);nativePayWithUseFrame()
    active(def);assert(not stack:isValid());update(false,.2);finish(false)
    -- Genuine stance/weapon changes still interrupt preparing and active
    -- sources, including valid-zero exhausted refs.
    stack=select(def,2);local removed=removals
    begin(false);update(false,.1);stance=false;weaponDrawn=true
    physicalUse();update(false,.1);finish(false);assert(removals==removed)
    stack=select(def,1);begin(false);readyForPayment(def,false);nativePayWithUseFrame();active(def)
    weaponDrawn=true;update(false,.1);finish(false);assert(removals==removed+1)
    -- Selecting another approved scroll is a real source switch, both before
    -- payment and after activation. It may not carry an old paid token over.
    local other=definitions[def==definitions[1] and 2 or 1]
    stack=select(def,2);removed=removals
    begin(false);update(false,duration(def)/2);selectedItem=item(2,other)
    update(false,.01);finish(false);assert(removals==removed)
    stack=select(def,2);begin(false);readyForPayment(def,false);drain();active(def)
    selectedItem=item(2,other);update(false,.01);finish(false);assert(removals==removed+1)
    -- A Cancel delivered before queued Pay tombstones the token without debit.
    -- A Pay delivered first is refunded once; a late reply does not cancel
    -- the newer controller owner, including an owner of a different scroll.
    stack=select(def,2);removed=removals;local refunded=refunds
    begin(false);readyForPayment(def,false)
    handlers.Use(nil,false);env.endReadyPress()
    local earlyCancel=table.remove(globalEvents,2)
    assert(earlyCancel and earlyCancel.name=='RequiemChannelScrollCancel')
    globalScript.eventHandlers[earlyCancel.name](earlyCancel.data);drain()
    assert(removals==removed and refunds==refunded and stack.count==2);baseline()
    stack=select(def,2)
    begin(false);readyForPayment(def,false);finish(false)
    assert(removals==removed+1 and refunds==refunded+1) -- queued Pay then Cancel
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);dispatchGlobal();assert(stack.count==1)
    local late=playerEvents;playerEvents={}
    handlers.Use(nil,false);env.endReadyPress()
    selectedItem=item(2,other);begin(false)
    for _,event in ipairs(late)do localScript.eventHandlers[event.name](event.data)end
    drain();assert(not provider.interface.isActive() and env.currentCastMode=='preparing')
    update(false,duration(other)/2);finish(false)
    assert(refunds==refunded+1 and removals==removed+1)
    -- Exact provider failure before confirmation refunds the consumed copy,
    -- leaves every unrelated native contribution and emits no cast noise.
    stack=select(def,2);removed=removals;refunded=refunds;local emitted=noise
    begin(false);readyForPayment(def,false);failEffect=true;drain();failEffect=false;finish(false)
    assert(removals==removed+1 and refunds==refunded+1 and noise==emitted)
    stack=select(def,2);removed=removals;refunded=refunds;emitted=noise
    begin(false);readyForPayment(def,false);failAnimation=true;drain();failAnimation=false;finish(false)
    assert(removals==removed+1 and refunds==refunded+1 and noise==emitted)
    -- Quick permissions inherit each ordinary spell profile. Levitation is
    -- still permitted; water scrolls remain Ready-only without any payment.
    stack=select(def,2);removed=removals
    if profiles.quickCastEnabled(profiles.get(def.spellId))then
        begin(true);readyForPayment(def,true);drain();active(def);finish(true)
        assert(removals==removed+1)
    else
        env.rawQuickCast=true;env.beginPress();assert(env.pressKind=='blocked' and #globalEvents==0)
        update(true,3);finish(true);assert(removals==removed and stack.count==2)
    end
    -- Current-version fresh VM reload removes only the owned effect and
    -- finalizes activated payment; no held source, refund or repeat debit.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);drain();active(def)
    local savedGlobal=globalScript.engineHandlers.onSave()
    local savedLocal=localScript.engineHandlers.onSave()
    local savedProvider=provider.engineHandlers.onSave()
    loadRuntime();globalScript.engineHandlers.onLoad(savedGlobal)
    localScript.engineHandlers.onLoad(savedLocal);provider.engineHandlers.onLoad(savedProvider)
    env.resetReadyState();env.resetPressState();env.rawReadyCast=false;env.rawQuickCast=false
    env.currentCastMode='none';drain();baseline();assert(not provider.interface.isActive())
    assert(removals==removed+1 and refunds==refunded and stack.count==1)
    -- An unconfirmed paid receipt at save/load refunds instead of starting a
    -- held effect. Late queued Paid is inert in the fresh player context.
    stack=select(def,2);removed=removals;refunded=refunds
    begin(false);readyForPayment(def,false);dispatchGlobal()
    savedGlobal=globalScript.engineHandlers.onSave()
    savedLocal=localScript.engineHandlers.onSave()
    savedProvider=provider.engineHandlers.onSave()
    loadRuntime();globalScript.engineHandlers.onLoad(savedGlobal)
    localScript.engineHandlers.onLoad(savedLocal);provider.engineHandlers.onLoad(savedProvider)
    env.resetReadyState();env.resetPressState();env.rawReadyCast=false;env.rawQuickCast=false
    env.currentCastMode='none';drain();baseline();assert(not provider.interface.isActive())
    assert(removals==removed+1 and refunds==refunded+1 and stack.count==1)
end
assert(costCalls==0 and statReads==0,'every approved scroll must bypass all Magicka paths')
assert(skillReads==0,'every approved held scroll must ignore the caster\'s Alteration')

local walking=balance.channelScrolls.waterWalking
local breathing=balance.channelScrolls.waterBreathing
-- Water Walking uses the existing inclusive feet-depth boundary. It is
-- checked before preparation, during preparation, between Pay/Paid, and held.
local stack=select(walking,2);depth(257)
local removed,refunded=removals,refunds
physicalUse();env.beginReadyPress();assert(env.currentCastMode=='none' and #globalEvents==0);finish(false)
assert(removals==removed)
stack=select(walking,2);depth(256);begin(false);update(false,duration(walking)/2)
depth(257);update(false,.01);finish(false);assert(removals==removed)
stack=select(walking,2);depth(256);begin(false);readyForPayment(walking,false)
local emitted=noise
dispatchGlobal();assert(removals==removed+1);depth(257);drain();baseline();finish(false)
assert(refunds==refunded+1 and noise==emitted,'deep-water Paid must refund without effect/noise')
stack=select(walking,1);depth(256);begin(false);readyForPayment(walking,false);nativePayWithUseFrame();active(walking)
removed=removals;refunded=refunds;depth(257);update(false,.01);finish(false)
assert(removals==removed and refunds==refunded,'activated environment stop is spent')
-- Water Breathing has no feet-depth gate and uses its inherited 2s preparation.
assert(duration(breathing)==2)
stack=select(breathing,1);depth(2000);begin(false);update(false,1.99)
assert(#globalEvents==0 and stack.count==1);update(false,.01);nativePayWithUseFrame();active(breathing)
update(false,5);finish(false)
assert(costCalls==0 and statReads==0)

-- Ordinary water spells retain stance and Magicka gates/upkeep. No scroll
-- receipt may be fabricated or borrowed to evade their original permissions.
for _,def in ipairs({walking,breathing})do
    dry();selectedItem=nil;selectedSpell=def.spellId;stance=false;weaponDrawn=false
    assert(handlers.Use(nil,true)==true);env.beginReadyPress();assert(env.currentCastMode=='none');finish(false)
    assert(not provider.interface.setExternalActive(true,'channel-prepared',def.spellId))
    baseline();stance=true;magicka.current=0
    assert(not provider.interface.setExternalActive(true,'channel-prepared',def.spellId))
    baseline();magicka.current=100;local paidCalls,reads=costCalls,statReads
    assert(provider.interface.setExternalActive(true,'channel-prepared',def.spellId));active(def)
    provider.engineHandlers.onUpdate(.5)
    assert(costCalls>paidCalls and statReads>reads and magicka.current<100)
    stance=false;provider.engineHandlers.onUpdate(.01);assert(not provider.interface.isActive());baseline()
    selectedSpell=nil
end
report('PASS: actual controller + PLAYER/GLOBAL + provider for all 3 scrolls: fixed skill25 power at Alteration0/25/100/175 and changes while held without actor-skill reads, preparation/animation gates, one debit/activation, async/stale/cancel/refund/rejection, valid-zero and invalid last-item handles with native stance lowering, real selection/weapon interrupts, inherited Quick permissions, water depth through activation/hold, deep Water Breathing, duplicate receipt rejection, current-save pending refund/active fresh VM cleanup, zero Magicka bypass and preserved ordinary spell gates/upkeep')
