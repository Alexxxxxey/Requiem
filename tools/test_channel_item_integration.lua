-- Maintained Use controller, selected-item owner, GLOBAL native charge receipts
-- and native-effect provider together. Engine APIs/events are mocked; this is
-- not an in-game claim. Only GLOBAL can write carried ItemData in this model.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local itemProfiles=require('scripts.Requiem.channel_item_profiles')
local definitions={assert(itemProfiles.byRecord('amulet of levitating')),
    assert(itemProfiles.byRecord('amulet of water walking'))}
for _,id in ipairs({'boots_apostle_unique','boots_apostle_unique_x','dwemer_boots of flying'})do
    definitions[#definitions+1]=assert(itemProfiles.byRecord(id))
end
local craftedProfiles={}
for _,key in ipairs({'item_levitation','item_waterwalking'})do
    local entry={kind='active-item',recordId='Generated:'..key,enchantmentId='Generated:'..key..'-en',
        baseId='plain amulet',sourceKind='clothing',sourceType=9,effectKey=key,charge=600}
    local profile=assert(require('scripts.Requiem.active_item_enchanting').profile(entry))
    craftedProfiles[entry.recordId]=profile;definitions[#definitions+1]=profile
end
local function read(path)local file=assert(io.open(path));local body=file:read('*a');file:close();return body end
local function near(actual,expected,message)
    assert(math.abs(actual-expected)<1e-7,(message or '')..tostring(actual)..' ~= '..tostring(expected))
end
local globalEvents,playerEvents={},{}
local selectedItem,selectedSpell=nil,nil
local nativeEffects={levitate=5,waterwalking=7,waterbreathing=9,silence=0,sound=0}
local baselineEffects={levitate=5,waterwalking=7,waterbreathing=9}
local animated,animationReady,stance,moving=true,true,1,true
local paused,dead,failEffect,failAnimation=false,false,false,false
local menuMode=nil
local context='player'
local casterSkill,skillReads,statReads,costCalls,xp,noise=175,0,0,0,0,0
local magicka={current=0}
local items,chargeValues,records,enchantments={},{},{},{}
local cell={id='test-cell',hasWater=false}
local player={id='player',cell=cell,isValid=function()return true end}
function player:sendEvent(name,data)playerEvents[#playerEvents+1]={name=name,data=data}end
for _,def in ipairs(definitions)do
    assert(def.effectiveSkill==25,'item skill25 must be explicit profile policy')
    assert(def.chargeInterval>0 and def.chargeCost>0 and def.maxCharge>=def.chargeCost)
    records[def.recordId]={id=def.recordId,type=def.sourceType or def.sourceClothingType,enchant=def.enchantmentId}
    enchantments[def.enchantmentId]={type=1,cost=def.chargeCost,charge=def.maxCharge,
        effects={{id=def.markerEffectId,range=0,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
end
local function item(def,charge)
    local object={id='amulet-'..tostring(#items+1),recordId=def.recordId,
        count=1,parentContainer=player,clothing=def.sourceKind~='armor',armor=def.sourceKind=='armor',owner={}}
    function object:isValid()return not self.invalid end
    function object:remove()error('a charged amulet must never be consumed')end
    chargeValues[object]=charge
    object.data=setmetatable({}, {
        __index=function(_,key)assert(key=='enchantmentCharge');return chargeValues[object]end,
        __newindex=function(_,key,value)
            assert(key=='enchantmentCharge' and context=='global',
                'only GLOBAL may write the carried amulet native charge')
            assert(not object.failChargeWrite,'native carried ItemData write temporarily refused')
            chargeValues[object]=value
        end,
    })
    items[#items+1]=object
    return object
end
local effects={getEffect=function(_,id)return {magnitude=nativeEffects[id] or 0}end,
    modify=function(_,amount,id)
        if failEffect and amount>0 then error('native effect modification refused')end
        nativeEffects[id]=(nativeEffects[id] or 0)+amount
    end}
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},EQUIPMENT_SLOT={CarriedRight=1},
    canMove=function()return moving end,isDead=function()return dead end,getStance=function()return stance end,
    getEquipment=function()return nil end,
    getSelectedSpell=function()return selectedSpell and {id=selectedSpell}end,
    getSelectedEnchantedItem=function()return selectedItem end,
    activeEffects=function()return effects end,inventory=function()return items end,
    stats={dynamic={magicka=function()statReads=statReads+1;return magicka end}}}
local I={RequiemChannelAnimation={start=function()
        if failAnimation then return false end;animated=true;return true
    end,stop=function()animated=false end,isActive=function()return animated end,
        getPhase=function()return animated and 'hold' or 'none' end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},RequiemMovement={refresh=function()end},
    InventoryExtender={update=function()end},SkillProgression={skillUsed=function()xp=xp+1 end},
    UI={getMode=function()return menuMode end}}
I.RequiemEnchanting={getCraftedItemProfile=function(id)return craftedProfiles[id]end}
local self={object=player,position={z=0},cell=cell,controls={},ATTACK_TYPE={NoAttack=0}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,
    NPC={stats={skills={alteration=function()skillReads=skillReads+1;return {base=casterSkill}end}}},
    Player={objectIsInstance=function(object)return object==player end},
    Clothing={TYPE={Amulet=9},objectIsInstance=function(object)return object.clothing==true end,
        record=function(object)return records[object.recordId]end},
    Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
        BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
        MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
        objectIsInstance=function()return false end},
    Armor={TYPE={Boots=5},objectIsInstance=function(object)return object.armor==true end,
        record=function(object)return records[object.recordId]end},
    Book={objectIsInstance=function()return false end},
    Item={itemData=function(object)return object.data end}}
package.loaded['openmw.core']={magic={RANGE={Self=0,Target=2},ENCHANTMENT_TYPE={CastOnce=0,CastWhenUsed=1,
        WhenUsed=1,CastOnUse=1,ConstantEffect=3,CastOnStrike=2},enchantments={records=enchantments}},
    isWorldPaused=function()return paused end,l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end}
package.loaded['openmw.world']={}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.storage']={globalSection=function()
    return {get=function()return {}end,getCopy=function()return {}end}
end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)costCalls=costCalls+1;return rate end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,start=function()return true end,
    update=function()end,stop=function()end,save=function()end,hit=function()end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
-- Deliberately enormous weapon bonus: selected clothing cannot use this quote.
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 99 end}
local localScript,globalScript,provider
local function loadRuntime()
    localScript=dofile('scripts/Requiem/channel_scroll_player.lua')
    globalScript=dofile('scripts/Requiem/staff_test_global.lua')
    provider=dofile('scripts/Requiem/detect_channel_player.lua')
    I.RequiemChannelScrolls=localScript.interface
    I.RequiemDetectChannel=provider.interface
end
loadRuntime()
local source=read('scripts/Requiem/casting_controller_player.lua')
local handlers,env={},nil
env=setmetatable({castVfx={release=function()end},profiles=profiles,I=I,Actor=Actor,self=self,cfg={},core=package.loaded['openmw.core'],
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    selectedStaffEnchantment=function()return false end,
    selectedSpellId=function()return selectedSpell end,spellStance=function()return stance==1 end,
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
    triggerOssc=function()error('amulet entered native OSSC cast')end,
    reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={},
    async={callback=function(_,callback)return callback end},
    input={bindAction=function(key,callback)handlers[key]=callback end},
    updateScrollRelease=function()end,readRequiemQuickCast=function()return false end,
    nativeOsscQuickCastPressed=function()return false end,applyNativePulse=function()end,
},{__index=_G})
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
    local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    local fn=assert(loadstring(body..'\nreturn '..first));setfenv(fn,env);env[first]=fn()
end
for _,pair in ipairs({{'actionValue','readRequiemQuickCast'},{'selectedStaffEnchantment','spellStance'},
    {'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
    {'setChannel','startPreparationAnimation'},{'beginChannelPreparation','updateChannelPreparation'},
    {'updateChannelPreparation','resetPressState'},{'resetPressState','beginPress'},{'beginPress','updateHeld'},
    {'updateHeld','endPress'},{'endPress','resetReadyState'},{'resetReadyState','beginReadyPress'},
    {'beginReadyPress','updateReadyHeld'},{'updateReadyHeld','endReadyPress'},{'endReadyPress','applyNativePulse'},
    {'bindReadyAction','setCastMode'},{'resetInput','parseCastingState'},{'onFrame','onUpdate'}})do install(pair[1],pair[2])end
local stopped=assert(source:match('channelStopped = (function%b().-)%,\n        getMode'))
local loader=assert(loadstring('return '..stopped));setfenv(loader,env)
I.RequiemCastingController={channelStopped=loader(),interrupt=function()env.endReadyPress();env.endPress()end}
assert(env.bindReadyAction())
local function dispatchGlobal(index)
    local event=table.remove(globalEvents,index or 1);assert(event,'missing GLOBAL event')
    context='global';globalScript.eventHandlers[event.name](event.data);context='player'
    return event
end
local function dispatchPlayer(index)
    local event=table.remove(playerEvents,index or 1);assert(event,'missing PLAYER event')
    localScript.eventHandlers[event.name](event.data)
    return event
end
local function drain()
    local steps=0
    while #globalEvents>0 or #playerEvents>0 do
        steps=steps+1;assert(steps<30,'receipt delivery loop')
        while #globalEvents>0 do dispatchGlobal()end
        while #playerEvents>0 do dispatchPlayer()end
    end
end
local function baseline()
    for id,magnitude in pairs(baselineEffects)do near(nativeEffects[id],magnitude,id)end
end
local function value(object,def)return chargeValues[object]==nil and def.maxCharge or chargeValues[object]end
local function select(def,charge)
    selectedSpell=nil;stance=1;moving=true;dead=false;animated=true;animationReady=true
    self.cell=cell;player.cell=cell;cell.hasWater=false;self.position.z=0
    selectedItem=item(def,charge)
    return selectedItem
end
local function duration(def)return profiles.prepareTime(profiles.get(def.spellId),false)end
local function physicalUse(value)
    assert(handlers.Use(nil,value~=false)==false,'selected amulet must own ordinary Use')
end
local function begin()
    physicalUse();env.beginReadyPress()
    assert(env.currentCastMode=='preparing','Use must start the existing preparation owner')
end
local function update(dt)
    env.updateReadyHeld(dt)
    localScript.engineHandlers.onUpdate(dt)
    provider.engineHandlers.onUpdate(dt)
end
local function finish()
    physicalUse(false);env.endReadyPress();drain()
    assert(not provider.interface.isActive());baseline()
end
local function ready(def)
    update(duration(def))
    assert(not provider.interface.isActive() and #globalEvents==1,'prepared effect awaits GLOBAL payment')
end
local function active(def)
    assert(provider.interface.isActive(),def.recordId)
    local effect=profiles.get(def.spellId).channel.effectId
    for id,magnitude in pairs(baselineEffects)do near(nativeEffects[id],magnitude+(id==effect and 1 or 0),id)end
    if effect=='levitate' then near(provider.interface.getMovementProfile().multiplier,.6)
    else assert(provider.interface.getMovementProfile()==nil)end
end
local function reload()
    local savedGlobal=globalScript.engineHandlers.onSave()
    local savedLocal=localScript.engineHandlers.onSave()
    local savedProvider=provider.engineHandlers.onSave()
    globalEvents,playerEvents={},{}
    loadRuntime();globalScript.engineHandlers.onLoad(savedGlobal)
    localScript.engineHandlers.onLoad(savedLocal);provider.engineHandlers.onLoad(savedProvider)
    env.resetReadyState();env.resetPressState();env.rawReadyCast=false;env.rawQuickCast=false
    env.currentCastMode='none';drain();baseline();assert(not provider.interface.isActive())
    return savedLocal,savedGlobal
end

for _,def in ipairs(definitions)do
    local object=select(def)
    local selection=assert(localScript.interface.selected())
    assert(selection.item==object and selection.kind=='enchantedItem' and selection.spellId==def.spellId)
    assert(not pcall(function()object.data.enchantmentCharge=0 end),'PLAYER write must be denied')
    -- Preparing/holding early is free; visual readiness is required as well.
    begin();update(duration(def)/2);finish();near(value(object,def),def.maxCharge)
    begin();animationReady=false;update(duration(def)+1)
    assert(#globalEvents==0 and not provider.interface.isActive());near(value(object,def),def.maxCharge)
    animationReady=true;update(0);assert(#globalEvents==1)
    local request=dispatchGlobal()
    assert(request.name=='RequiemStaffTestPay' and request.data.sourceKind=='enchantedItem')
    near(value(object,def),def.maxCharge-def.chargeCost)
    assert(not provider.interface.isActive(),'GLOBAL debit without PLAYER acknowledgement cannot apply effect')
    globalScript.eventHandlers[request.name](request.data) -- replay is harmless and does not debit twice
    near(value(object,def),def.maxCharge-def.chargeCost)
    drain();active(def)
    local heldSource=assert(env.readyScrollSource)
    assert(heldSource.kind=='enchantedItem' and not pcall(function()heldSource.token='forged'end),
        'the provider source must be immutable and distinct from scrolls')
    for _,forged in ipairs({{kind='scroll',token=heldSource.token,recordId=heldSource.recordId},
        {kind='enchantedItem',token='forged',recordId=heldSource.recordId},
        {kind='enchantedItem',token=heldSource.token,recordId='foreign'}})do
        assert(not provider.interface.setExternalActive(true,'channel-prepared',def.spellId,{castSource=forged}))
        active(def)
    end
    assert(not provider.interface.setExternalActive(true,'channel-prepared','requiem_alt_water_breathing',
        {castSource=heldSource}),'a paid source cannot authorize a different provider')
    active(def)
    local sourceApi=I.RequiemChannelScrolls
    for _,method in ipairs({'getProfile','isActiveSource'})do
        local original=sourceApi[method]
        sourceApi[method]=function()error('source owner temporarily unavailable')end
        local ok,result=pcall(provider.interface.setExternalActive,true,'channel-prepared',def.spellId,{castSource=heldSource})
        sourceApi[method]=original
        assert(ok and result==false,'source authentication must fail closed if '..method..' throws')
        active(def)
    end
    -- Source-specific fixed power does not consult the actor skill at any point.
    local skillBefore=skillReads
    for _,skill in ipairs({0,25,100,175})do casterSkill=skill;active(def)end
    assert(skillReads==skillBefore)
    -- Delayed replies over two real frames stay inside existing paid credit.
    local total,frames=0,0
    for _,fps in ipairs({30,60,144})do
        for _=1,fps do
            physicalUse();update(1/fps);total=total+1/fps;frames=frames+1
            if frames%2==0 then drain()end
            active(def)
        end
    end
    drain();assert(value(object,def)<def.maxCharge-def.chargeCost and object.count==1)
    finish();assert(object.count==1)
    -- No exhausted-scroll selection exception for durable charged items.
    for _,interrupt in ipairs({'same-record-copy','nil-selection','spell','nothing-stance','weapon-stance','dead','immobile','animation'})do
        object=select(def);begin();ready(def);drain();active(def)
        if interrupt=='same-record-copy' then selectedItem=item(def)
        elseif interrupt=='nil-selection' then selectedItem=nil
        elseif interrupt=='spell' then selectedSpell=def.spellId
        elseif interrupt=='nothing-stance' then stance=0
        elseif interrupt=='weapon-stance' then stance=2
        elseif interrupt=='dead' then dead=true
        elseif interrupt=='immobile' then moving=false
        else animated=false end
        update(.01);assert(not provider.interface.isActive(),interrupt);baseline();finish()
    end
    -- Release pending before GLOBAL delivery and after debit both cancel the
    -- exact unactivated packet. A late reply cannot start a subsequent hold.
    object=select(def);begin();ready(def)
    physicalUse(false);env.endReadyPress()
    local cancel=table.remove(globalEvents,2)
    assert(cancel and cancel.name=='RequiemStaffTestCancel')
    context='global';globalScript.eventHandlers[cancel.name](cancel.data);context='player'
    drain();near(value(object,def),def.maxCharge);baseline()
    object=select(def);begin();ready(def);finish();near(value(object,def),def.maxCharge)
    object=select(def);begin();ready(def);dispatchGlobal()
    near(value(object,def),def.maxCharge-def.chargeCost)
    local late=playerEvents;playerEvents={}
    physicalUse(false);env.endReadyPress();drain();near(value(object,def),def.maxCharge)
    begin()
    for _,event in ipairs(late)do localScript.eventHandlers[event.name](event.data)end
    assert(not provider.interface.isActive() and env.currentCastMode=='preparing');finish()
    -- Rejecting provider application/animation refunds the initial packet and
    -- leaves unrelated native effects and the item itself untouched.
    for _,failure in ipairs({'effect','animation'})do
        object=select(def);begin();ready(def)
        failEffect=failure=='effect';failAnimation=failure=='animation';drain()
        failEffect=false;failAnimation=false;finish();near(value(object,def),def.maxCharge)
    end
    -- Exact one-packet charge grants bounded held time, never unlimited native
    -- flight/walking after the next GLOBAL reservation reports empty.
    object=select(def,def.chargeCost);begin();ready(def);drain();active(def)
    near(value(object,def),0)
    for _=1,20 do update(.05);drain();if not provider.interface.isActive() then break end end
    assert(not provider.interface.isActive(),'empty native charge must stop held effect');baseline();finish()
    -- Current-version load cancels pending credit and removes owned effects;
    -- activated packets are spent, unconfirmed packets are refundable.
    object=select(def);begin();ready(def);drain();active(def)
    local spent=value(object,def);reload();near(value(object,def),spent)
    object=select(def);begin();ready(def);dispatchGlobal();reload();near(value(object,def),def.maxCharge)
    -- A save can drop queued LOCAL->GLOBAL Finalize after the provider has
    -- already used its paid credit. Load must replay its spent disposition,
    -- rather than retain a refund-capable outstanding ledger forever.
    object=select(def);begin();ready(def);dispatchGlobal();dispatchPlayer();active(def)
    assert(#globalEvents>0,'initial confirmation must queue a terminal disposition')
    spent=value(object,def);reload();near(value(object,def),spent)
    assert(next(globalScript.engineHandlers.onSave().ledger)==nil,
        'save before initial Finalize delivery must close the spent GLOBAL receipt')
    assert(next(localScript.engineHandlers.onSave().dispositions)==nil,'acknowledged initial journal must be empty')
    object=select(def);begin();ready(def);drain();active(def)
    update(.01);dispatchGlobal();dispatchPlayer();provider.engineHandlers.onUpdate(.01)
    assert(#globalEvents>0,'transferring a running credit must queue finalization')
    spent=value(object,def);reload();near(value(object,def),spent)
    assert(next(globalScript.engineHandlers.onSave().ledger)==nil,
        'save before running Finalize delivery must close the spent GLOBAL receipt')
    assert(next(localScript.engineHandlers.onSave().dispositions)==nil,'acknowledged running journal must be empty')
    -- Cancel is also a disposition that can be queued after its held context
    -- disappears. Both sides retain enough information for a current load.
    for _,paidFirst in ipairs({false,true})do
        object=select(def);begin();ready(def)
        local delayedPay=globalEvents[1]
        if paidFirst then dispatchGlobal()end
        physicalUse(false);env.endReadyPress()
        assert(env.readyScrollSource==nil and next(localScript.engineHandlers.onSave().dispositions)~=nil)
        reload();near(value(object,def),def.maxCharge)
        assert(next(globalScript.engineHandlers.onSave().ledger)==nil)
        assert(next(localScript.engineHandlers.onSave().dispositions)==nil)
        -- A truly delayed pre-save Pay cannot bypass the restored tombstone.
        context='global';globalScript.eventHandlers[delayedPay.name](delayedPay.data);context='player'
        drain();near(value(object,def),def.maxCharge)
    end
    -- A failed authoritative refund must retain both the paid GLOBAL receipt
    -- and its detached LOCAL cancellation journal until retry after load.
    object=select(def);begin();ready(def);dispatchGlobal()
    object.failChargeWrite=true;physicalUse(false);env.endReadyPress();drain()
    near(value(object,def),def.maxCharge-def.chargeCost)
    assert(next(globalScript.engineHandlers.onSave().ledger)~=nil)
    assert(next(localScript.engineHandlers.onSave().dispositions)~=nil)
    object.failChargeWrite=false;reload();near(value(object,def),def.maxCharge)
    assert(next(globalScript.engineHandlers.onSave().ledger)==nil)
    assert(next(localScript.engineHandlers.onSave().dispositions)==nil)
    -- Selected-item channels use only normal prepared Use, never Quick.
    object=select(def);env.rawQuickCast=true;env.beginPress()
    assert(env.pressKind=='blocked' and #globalEvents==0)
    env.updateHeld(5);env.rawQuickCast=false;env.endPress();drain();near(value(object,def),def.maxCharge)
    -- Inert owned native selectors must never become a fallback cast simply
    -- because runtime authority is unavailable or a feature is disabled.
    for _,unavailable in ipairs({'owner','registry','items-disabled','casting-disabled'})do
        object=select(def)
        local authority=I.RequiemChannelScrolls
        local getSelection=authority.selected
        if unavailable=='owner' then I.RequiemChannelScrolls=nil
        elseif unavailable=='registry' then authority.selected=function()return nil end
        elseif unavailable=='items-disabled' then balance.channelItems.enabled=false
        else env.cfg.enabled=false end
        assert(handlers.Use(nil,true)==false and not env.rawReadyCast,
            'owned item selector must fail closed when '..unavailable)
        env.onFrame(.01)
        assert(env.readyScrollSource==nil and not provider.interface.isActive())
        env.rawQuickCast=true;env.beginPress();assert(env.pressKind=='blocked')
        env.rawQuickCast=false;env.endPress();near(value(object,def),def.maxCharge)
        I.RequiemChannelScrolls=authority;authority.selected=getSelection
        balance.channelItems.enabled=true;env.cfg.enabled=nil
        physicalUse(false);env.onFrame(.01)
    end
    -- Silence/Sound retain the existing enchanted-item casting rule.
    nativeEffects.silence=100;nativeEffects.sound=100
    begin();ready(def);drain();active(def);finish()
    nativeEffects.silence=0;nativeEffects.sound=0
    -- Menu cancellation must be independent of pause style and engine handler
    -- order. In particular, a Paid delivered before either update is rejected
    -- and refundable, rather than briefly applying/finalizing its effect.
    for _,menu in ipairs({'paused','unpaused-ui'})do
        local function openMenu()
            paused=menu=='paused';menuMode=menu=='unpaused-ui' and 'Inventory' or nil
        end
        local function closeMenu()paused=false;menuMode=nil end
        for _,phase in ipairs({'preparing','pending','active'})do
            object=select(def);begin()
            if phase~='preparing' then ready(def);dispatchGlobal()end
            if phase=='active' then drain();active(def)end
            openMenu()
            if phase=='pending' then
                dispatchPlayer()
                assert(not provider.interface.isActive(),'Paid after menu open cannot activate a channel')
            end
            env.onFrame(.01);provider.engineHandlers.onUpdate(.01);drain()
            assert(not provider.interface.isActive() and env.readyScrollSource==nil and env.currentCastMode=='none')
            baseline()
            near(value(object,def),def.maxCharge-(phase=='active' and def.chargeCost or 0))
            closeMenu()
            -- The original physical hold cannot automatically resume casting
            -- when the menu closes; observing button-up permits a fresh cast.
            physicalUse();env.onFrame(.01)
            assert(env.readyScrollSource==nil and env.currentCastMode=='none','menu close must await a new physical press')
            physicalUse(false);env.onFrame(.01)
            begin();update(duration(def)/2);finish()
        end
        -- Provider-first handler ordering also tears down native effect and
        -- refunds its next untransferred packet without replacing the owner.
        object=select(def);begin();ready(def);drain();active(def)
        update(.01);dispatchGlobal();near(value(object,def),def.maxCharge-2*def.chargeCost)
        openMenu();provider.engineHandlers.onUpdate(.01);env.onFrame(.01);drain();baseline()
        near(value(object,def),def.maxCharge-def.chargeCost)
        assert(not provider.interface.isActive() and env.readyScrollSource==nil)
        closeMenu();physicalUse(false);env.onFrame(.01)
    end
    -- Old callbacks have no authority to stop another exact held source.
    object=select(def);begin();ready(def);drain();active(def)
    heldSource=env.readyScrollSource;finish()
    local other=definitions[def==definitions[1] and 2 or 1]
    select(other);begin();ready(other);drain();active(other)
    assert(not provider.interface.setExternalActive(false,'stale-release',def.spellId,{castSource=heldSource}))
    active(other);finish()
end
assert(statReads==0 and costCalls==0 and skillReads==0 and xp==0,
    'charged items must use native charge and explicit fixed power, never Magicka, actor-school skill or spell XP')
-- Water Walking retains its existing inclusive feet-depth256 rule at every
-- stage. The amulet does not introduce a second native swimming/pose policy.
local walking=definitions[2]
local object=select(walking)
cell.hasWater=true;cell.waterLevel=0;self.position.z=-257
physicalUse();env.beginReadyPress()
assert(env.currentCastMode=='none' and #globalEvents==0 and not provider.interface.isActive())
finish();near(value(object,walking),walking.maxCharge)
object=select(walking);cell.hasWater=true;cell.waterLevel=0;self.position.z=-256
begin();update(duration(walking)/2);self.position.z=-257;update(.01)
assert(not provider.interface.isActive() and #globalEvents==0);finish();near(value(object,walking),walking.maxCharge)
object=select(walking);cell.hasWater=true;cell.waterLevel=0;self.position.z=-256
begin();ready(walking);dispatchGlobal();self.position.z=-257;drain();finish();near(value(object,walking),walking.maxCharge)
object=select(walking);cell.hasWater=true;cell.waterLevel=0;self.position.z=-256
begin();ready(walking);drain();active(walking)
self.position.z=-257;update(.01);assert(not provider.interface.isActive());finish()
report('PASS: selected CLOT and three declared ARMO boots use ordinary Spell-stance Use/preparation and GLOBAL-only exact-item native-charge packets; authenticated immutable exact source fails closed; paid refill at30/60/144FPS with delayed replies; explicit skill25 ignores actor skill; no weapon discounts, Magicka, spell XP, Quick or item consumption; release/switch/stance/depletion/interruption, rejected/late activation refunds, paused/unpaused menu order and held-release gate, stale stops, water-depth gates, unrelated native effects and current-save receipt cleanup')
