-- Focused mocked-engine prototype tests; not native gameplay confirmation.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.staffTest
-- Keep this controller fixture scoped to the three casting prototypes.
cfg.originalStaffGrants.enabled=false
cfg.blankStaffGrants.enabled=false
cfg.filledSoulGemGrants.enabled=false
for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do profile.testGrantCount=nil end
assert(cfg.spellId=='requiem_fireball')
local sent,created,grants={},0,0
local player={id='player',isValid=function()return true end,
    sendEvent=function(_,key,data)sent[key]=data end}
local types={Player={objectIsInstance=function(o)return o==player end},
    Actor={inventory=function()return {} end},Weapon={
        record=function(id)assert(id==cfg.templateId);return {id=id} end,
        createRecordDraft=function(data)
            assert((data.enchant==cfg.enchantmentId or data.enchant==cfg.stream.enchantmentId or data.enchant==cfg.healing.enchantmentId) and data.mwscript=='' and data.isMagical)
            assert(data.chopMaxDamage==nil and data.slashMaxDamage==nil and data.thrustMaxDamage==nil,
                'melee damage must be inherited from the ordinary staff template')
            return data
        end}}
local core={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)assert(name=='RequiemBowEnchantTestRequest' and data.actor==player)end,
    magic={enchantments={records={[cfg.enchantmentId]={charge=cfg.maxCharge,cost=cfg.chargeCost},[cfg.stream.enchantmentId]={charge=cfg.stream.maxCharge,cost=cfg.stream.chargeCost},[cfg.healing.enchantmentId]={charge=cfg.healing.maxCharge,cost=cfg.healing.chargeCost}}}}}
types.Item={itemData=function(item)item.data=item.data or {};return item.data end}
package.loaded['openmw.core']=core
package.loaded['openmw.types']=types
package.loaded['openmw.world']={createRecord=function(draft)
    created=created+1;return {id=({'generated-staff','stream-staff','healing-staff'})[created]}
end,createObject=function(id,count)
    assert((id=='generated-staff' or id=='stream-staff' or id=='healing-staff') and count==1)
    local capacity=({['generated-staff']=cfg.maxCharge,['stream-staff']=cfg.stream.maxCharge,
        ['healing-staff']=cfg.healing.maxCharge})[id]
    return {moveInto=function(object)assert(object.data.enchantmentCharge==capacity);grants=grants+1 end}
end}
local global=dofile('scripts/Requiem/staff_test_global.lua')
local request=global.eventHandlers.RequiemStaffTestRequest
request({actor={isValid=function()return true end}});assert(created==0)
request({actor=player});request({actor=player})
assert(created==3 and grants==0,'Normal startup/load registration must never issue inventory')
request({actor=player,grant=true})
assert(created==3 and grants==3 and sent.RequiemStaffTestRecord.records.fireball=='generated-staff' and sent.RequiemStaffTestRecord.records.firesparks=='stream-staff')
assert(sent.RequiemStaffTestRecord.records.magnus==cfg.magnus.recordId, 'original Magnus registered without cloning when roster grants are disabled')
local saved=global.engineHandlers.onSave()
global.engineHandlers.onLoad(saved);request({actor=player})
assert(created==3 and grants==3,'load must not duplicate record or grant')

local now,paused,held,menu,dead,knocked,hitRecovery,paralyzed=0,false,false,nil,false,false,false,false
local equipped={recordId='generated-staff',isValid=function()return true end}
local original=equipped
local streamStaff={recordId='stream-staff',isValid=function()return true end}
types.Weapon.objectIsInstance=function()return true end
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
    BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Weapon.record=function(item)return {enchant=item==streamStaff and cfg.stream.enchantmentId or cfg.enchantmentId}end
local assigned,customHeld,meleeHeld=nil,false,false
local common=require('scripts.Requiem.guard_common')
local allowedControls=true
local mode='none'
local stance=1
local animTime,playing,missing,blocked=0,false,false,false
local nativeSpeed,nativeStop=1,nil
local launched,noise,plays=0,0,{}
local phaseKeys={['thrust start']=0,['thrust max attack']=0.3,['thrust min hit']=0.5,
    ['thrust small follow start']=1,['thrust small follow stop']=1.5}
player.controls={use=1};player.ATTACK_TYPE={NoAttack=0};player.cell={id='cell'};player.object=player
core.getSimulationTime=function()return now end
core.isWorldPaused=function()return paused end
local payQueue,paymentEvents={},{}
local autoPay=true
core.sendGlobalEvent=function(key,data)
    if key=='RequiemStaffTestRequest' then request(data);return end
    if key=='RequiemBowEnchantTestRequest' then assert(data.actor==player);return end
    assert(key=='RequiemStaffTestPay' or key=='RequiemStaffTestCancel' or key=='RequiemStaffTestFinalize',key)
    assert(type(data.cellId)=='string' and data.cell==nil,'payment events must be serializable')
    paymentEvents[#paymentEvents+1]={name=key,data=data}
    if key=='RequiemStaffTestPay' then payQueue[#payQueue+1]=data end
end
core.sound={playSound3d=function()end}
types.Actor.EQUIPMENT_SLOT={CarriedRight=1};types.Actor.STANCE={Weapon=1,Spell=2}
local selectedItem,selectedSpell
types.Actor.getSelectedEnchantedItem=function()return selectedItem end
types.Actor.getSelectedSpell=function()return selectedSpell end
types.Actor.getEquipment=function()return equipped end
types.Actor.getStance=function()return stance end
types.Actor.isDead=function()return dead end
types.Actor.canMove=function()return not knocked and not paralyzed end
types.Actor.activeEffects=function()return {getEffect=function()return {magnitude=paralyzed and 1 or 0}end}end
types.Player.CONTROL_SWITCH={Controls=1,Fighting=2}
types.Player.getControlSwitch=function()return allowedControls end
local animation={BONE_GROUP={RightArm=1,LeftArm=2,Torso=3},PRIORITY={Block=1},BLEND_MASK={UpperBody=1},
    cancel=function()playing=false end,
    setSpeed=function(_,group,speed)assert(group==cfg.animationGroup and speed==0);nativeSpeed=speed end,
    isPlaying=function(_,group)return (hitRecovery and group=='hit1') or (group==cfg.animationGroup and playing) end,
    getTextKeyTime=function(_,key)
        if missing then return -1 end
        return assert(phaseKeys[key:match(': (.*)')])
    end,
    getCurrentTime=function()return playing and animTime or -1 end}
local interfaces={UI={getMode=function()return menu end},
    RequiemCastingController={getMode=function()return mode end},
    AnimationController={playBlendedAnimation=function(group,options)
        assert(group==cfg.animationGroup and options.requiemStaffCast)
        assert(options.stopKey~='thrust hit','never play a native physical HIT')
        plays[#plays+1]=options
        -- Native Animation::play keeps an existing group, including its old
        -- stop key and frozen speed. A new segment requires removing it first.
        if playing then return end
        animTime=phaseKeys[options.startKey];playing=true
        nativeSpeed=options.speed;nativeStop=options.stopKey
    end},RequiemSpellNoise={emitCast=function(id,empowered)
        assert(id==cfg.spellId and not empowered);noise=noise+1
    end}}
package.loaded['openmw.self']=player
package.loaded['openmw.storage']={playerSection=function(name)
    assert(name=='OMWInputBindings');return {get=function(_,key)
        assert(key==common.staffCastBindingSettingKey);return assigned
    end}
end}
package.loaded['openmw.input']={getBooleanActionValue=function(key)
    if key=='Use' then return meleeHeld end
    assert(key==common.staffCastActionKey);return customHeld
end,isMouseButtonPressed=function(button)assert(button==2);return held end}
package.loaded['openmw.animation']=animation
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.ui']={showMessage=function()end}
interfaces.RequiemTargetedSpells={releaseStaffTest=function(weapon,recordId)
    assert(weapon==equipped and recordId=='generated-staff')
    if blocked then return false end
    launched=launched+1;noise=noise+1;return true
end}
local chargeEmpty=false
package.loaded['scripts.Requiem.staff_charge']={inspect=function()
    if chargeEmpty then return nil,'empty' end
    return {currentCharge=600,cost=60}
end,isStaff=function(item)return item==original or item==streamStaff end}
local script=dofile('scripts/Requiem/staff_test_player.lua')
local handlers=script.engineHandlers
local function flushPayments()
    local queue=payQueue;payQueue={}
    for _,data in ipairs(queue) do
        script.eventHandlers.RequiemStaffTestPaid({token=data.token,item=data.item,recordId=data.recordId,ok=true})
    end
end
local rawUpdate=handlers.onUpdate
handlers.onUpdate=function()rawUpdate();if autoPay then flushPayments() end end
local function register()script.eventHandlers.RequiemStaffTestRecord({records={fireball='generated-staff',firesparks='stream-staff'}})end
local function frame()player.controls.use=1;handlers.onFrame();end
local function press()held=false;frame();held=true;frame()end
local function ready()
    now=now+cfg.prepareSeconds;animTime=.3;handlers.onUpdate()
end
local function release()
    held=false;frame();animTime=.5;handlers.onUpdate()
    animTime=1.5;handlers.onUpdate();now=now+2
end
local function finish()ready();release()end
register()
-- Early release cancels even when animation reached READY ahead of the timer.
press();assert(plays[#plays].stopKey=='thrust max attack')
assert(math.abs(plays[#plays].speed-.3/cfg.prepareSeconds)<1e-9)
animTime=.3;now=now+cfg.prepareSeconds/2;held=false;frame()
assert(not playing and launched==0)
now=now+cfg.prepareSeconds*2;handlers.onUpdate();assert(launched==0)
press();assert(playing and player.controls.use==0 and launched==0)
ready();assert(launched==0,'preparation completion must never auto-fire')
-- READY can be held much longer than the old animation watchdog.
now=now+cfg.animationTimeoutSeconds*10;handlers.onUpdate();frame()
assert(playing and launched==0)
held=false;frame();assert(plays[#plays].startKey=='thrust max attack' and launched==0)
assert(animTime==phaseKeys['thrust max attack'])
assert(nativeSpeed>0 and nativeStop=='thrust min hit','release must replace frozen native state')
animTime=.5;handlers.onUpdate();assert(launched==1 and noise==1)
handlers.onUpdate();frame();assert(launched==1,'duplicate update must not repeat')
assert(nativeStop=='thrust small follow stop' and nativeSpeed>0,'recovery must replace release segment')
animTime=1.5;handlers.onUpdate();now=now+2;frame();assert(not playing)
press();finish();assert(launched==2)
-- Pause/menu, death, paralysis, knockdown, other spell, disabled controls and stance cancel before release.
for _,kind in ipairs({'pause','menu','death','paralysis','knockdown','hit','mode','controls','stance','cell'}) do
    press();assert(playing)
    if kind=='pause' then paused=true elseif kind=='menu' then menu='Inventory'
    elseif kind=='death' then dead=true elseif kind=='paralysis' then paralyzed=true
    elseif kind=='knockdown' then knocked=true elseif kind=='hit' then hitRecovery=true
    elseif kind=='mode' then mode='channel' elseif kind=='controls' then allowedControls=false
    elseif kind=='stance' then stance=0 else player.cell={id='changed-cell'} end
    animTime=.5;handlers.onUpdate();assert(not playing and launched==2,kind)
    paused=false;menu=nil;dead=false;paralyzed=false;knocked=false;hitRecovery=false
    mode='none';allowedControls=true;stance=1;now=now+2
end
-- Both the configurable action and the unassigned middle-button fallback are
-- discarded in text/console/live menus and cannot resume while still held.
for _,custom in ipairs({false,true}) do
    assigned=custom and {} or nil
    for _,uiMode in ipairs({'ChargenClassCreate','Console','Alchemy','RequiemPerks'}) do
        held=false;customHeld=false;frame()
        local before=#plays
        menu=uiMode;held=not custom;customHeld=custom;frame()
        assert(#plays==before and not playing,'staff started through '..uiMode)
        menu=nil;frame()
        assert(#plays==before and not playing,'staff deferred held '..uiMode..' input')
        held=false;customHeld=false;frame()
    end
end
assigned=nil
press();equipped={recordId='ordinary-staff',isValid=function()return true end};frame()
assert(not playing and player.controls.use==1,'ordinary weapons must retain attack input')
equipped=original;blocked=true;press();finish();assert(launched==2 and noise==2)
blocked=false;missing=true;press();assert(not playing);missing=false
press();ready();local localSave=handlers.onSave();handlers.onLoad(localSave);assert(not playing and localSave.records.fireball=='generated-staff')
register();frame();assert(not playing,'load while held must not replay')
held=false;frame();held=true;frame();finish();assert(launched==3)
press();now=now+cfg.animationTimeoutSeconds+1;handlers.onUpdate();assert(not playing and launched==3)
print('PASS: staff preparation, unlimited READY hold, button-up release, early cancel, interruption/load, grant and shared dispatch')

-- Default middle button is independent of ordinary melee, and remapping replaces it.
held=false;frame();meleeHeld=true;frame();assert(player.controls.use==1 and not playing)
held=true;frame();assert(not playing,'simultaneous melee has priority before staff preparation')
meleeHeld=false;held=false;frame()
playing=true;held=true;frame();assert(#plays>0)
assert(player.controls.use==1,'do not interrupt an existing physical swing')
playing=false;held=false;frame()
assigned={key=common.staffCastActionKey};held=true;frame()
assert(not playing,'middle default must stop when a custom binding exists')
customHeld=true;frame();assert(playing and player.controls.use==0)
ready();assert(launched==3)
customHeld=false;frame();animTime=.5;handlers.onUpdate();assert(launched==4)
animTime=1.5;handlers.onUpdate();now=now+2
assigned=nil;held=false;frame();press();finish();assert(launched==5)
print('PASS: ordinary melee, simultaneous input, active swing exclusion, middle default and live rebind/reset')
local actions,groups={},{}
package.loaded['openmw.input'].ACTION_TYPE={Boolean='boolean'}
package.loaded['openmw.input'].registerAction=function(def)actions[def.key]=def end
interfaces.Settings={registerPage=function()end,registerGroup=function(def)groups[def.key]=def end}
package.loaded['openmw.storage']={playerSection=function() return {get=function()return {} end} end}
dofile('scripts/Requiem/settings_menu.lua')
assert(actions[common.staffCastActionKey].defaultValue==false)
local found=false
for _,setting in ipairs(groups[common.castingSettingsGroupKey].settings) do
    if setting.key==common.staffCastBindingSettingKey then
        assert(setting.renderer=='inputBinding' and setting.argument.key==common.staffCastActionKey)
        found=true
    end
end
assert(found,'staff binding must be visible in casting settings')
print('PASS: actual settings action and inputBinding registration')

held=false;frame();chargeEmpty=true;press();assert(not playing)
chargeEmpty=false;held=false;frame();stance=2;selectedItem=original;frame()
assert(player.controls.use==0,'native selected staff use must not activate inert ENCH')
selectedSpell={id='ordinary-spell'};frame()
assert(player.controls.use==1,'ordinary selected spells must remain usable while carrying the staff')
selectedSpell=nil
selectedItem=nil;frame();assert(player.controls.use==1,'other selected magic input must remain unchanged')
print('PASS: empty charge preflight and native enchant selection guard')

-- A real engine reply is asynchronous: no projectile before payment, no second
-- debit on repeated release updates, no stale launch after interruption/load.
stance=1;selectedItem=nil;held=false;frame();autoPay=false
local beforeLaunch=launched
press();ready();held=false;frame();animTime=.5;handlers.onUpdate()
assert(launched==beforeLaunch and #payQueue==1)
handlers.onUpdate();assert(#payQueue==1,'release must request only one payment')
local queued=payQueue[1]
flushPayments();assert(launched==beforeLaunch+1)
script.eventHandlers.RequiemStaffTestPaid({token=queued.token,item=queued.item,recordId=queued.recordId,ok=true})
assert(launched==beforeLaunch+1,'duplicate paid reply must never launch twice')
local afterLaunchSave=handlers.onSave();handlers.onLoad(afterLaunchSave)
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestFinalize','saved launch must stay spent')
held=false;frame();now=now+2;press();ready();held=false;frame();animTime=.5;handlers.onUpdate()
assert(#payQueue==1)
local waitingSave=handlers.onSave();handlers.onLoad(waitingSave)
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel','saved waiting payment must refund')
flushPayments();assert(launched==beforeLaunch+1,'load must discard a late paid reply')
held=false;frame();now=now+2;press();ready();held=false;frame();animTime=.5;handlers.onUpdate()
menu='Inventory';frame();menu=nil
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel')
flushPayments();assert(launched==beforeLaunch+1,'interruption must discard a late paid reply')
held=false;frame();now=now+2;press();ready();held=false;frame();animTime=.5;handlers.onUpdate()
queued=table.remove(payQueue)
script.eventHandlers.RequiemStaffTestPaid({token=queued.token,item=queued.item,recordId=queued.recordId,ok=false,reason='empty'})
assert(launched==beforeLaunch+1 and not playing,'payment failure must stop the cast')
held=false;frame();now=now+2;press();ready();held=false;frame();animTime=.5;handlers.onUpdate()
blocked=true;flushPayments();blocked=false
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel','rejected projectile must refund')
print('PASS: async staff payment, duplicate/late replies, failed launch, interruption and current save/load decisions')

-- The channel staff shares input/payment ownership, but starts while held and
-- spends only acknowledged time. No repeated provider restart between ticks.
autoPay=true;equipped=streamStaff;held=false;frame();now=now+2
local providerSource,providerStarts,providerStops=nil,0,0
interfaces.RequiemStaffCasting=script.interface
interfaces.RequiemDetectChannel={setExternalActive=function(enabled,reason,id,options)
    assert(id==cfg.stream.spellId and options.castSource.kind=='staff')
    if enabled then
        assert(script.interface.isActiveSource(options.castSource,id))
        providerStarts=providerStarts+1;providerSource=options.castSource;return true
    end
    if providerSource and providerSource.token==options.castSource.token then
        local old=providerSource;providerSource=nil;providerStops=providerStops+1
        script.interface.onChannelStopped(old,reason)
    end
    return true
end}
local fireballsBefore=launched
press();assert(playing);ready()
assert(nativeStop=='thrust min hit','channel must release after preparation while still held')
animTime=.5;handlers.onUpdate()
assert(held and providerSource and providerStarts==1 and launched==fireballsBefore)
assert(nativeSpeed==0,'channel holds the staff pose, never native melee HIT')
local source=providerSource
assert(not script.interface.isActiveSource({kind='staff',token='foreign',recordId='stream-staff'}))
assert(script.interface.consumePaidTime(source)==cfg.stream.tickSeconds)
assert(script.interface.consumePaidTime(source)==0,'a paid tick cannot be consumed twice')
local seconds=cfg.stream.tickSeconds
for _=1,60 do
    now=now+cfg.stream.tickSeconds+.00001;handlers.onUpdate()
    assert(providerStarts==1 and providerSource==source,'payment must not restart the channel')
    seconds=seconds+script.interface.consumePaidTime(source)
end
assert(math.abs(seconds-61*cfg.stream.tickSeconds)<1e-8 and launched==fireballsBefore)
assert(playing,'channel survives the ordinary animation watchdog')
autoPay=false;now=now+cfg.stream.tickSeconds+.00001;handlers.onUpdate()
assert(#payQueue==1 and script.interface.consumePaidTime(source)==0,'unpaid time cannot emit')
local pendingToken=payQueue[1].token
held=false;frame()
assert(providerStops==1 and not script.interface.isActiveSource(source))
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel'
    and paymentEvents[#paymentEvents].data.token==pendingToken)
flushPayments();assert(providerStarts==1,'late paid reply must not restart released stream')
animTime=1.5;handlers.onUpdate();assert(not playing)
-- A paid credit not yet consumed is refundable and never grants a future tick.
held=false;frame();now=now+2;autoPay=true;press();ready();animTime=.5;handlers.onUpdate()
assert(providerStarts==2)
local creditSave=handlers.onSave()
handlers.onLoad(creditSave)
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel')
assert(script.interface.consumePaidTime(providerSource)==0,'load must discard unconsumed channel credit')
-- Simulate the provider's own load cleanup without touching old payment state.
script.interface.onChannelStopped(providerSource,'reset');providerSource=nil
held=false;frame();now=now+2;press();ready();animTime=.5;handlers.onUpdate()
assert(providerStarts==3)
script.interface.consumePaidTime(providerSource)
menu='Inventory';frame();menu=nil
assert(providerStops==2 and not playing,'menu must stop stream and restore melee')
held=false;frame();assert(player.controls.use==1)
print('PASS: streamed staff held start, per-tick paid credit, zero unpaid emission, no provider restarts, long hold, release/refund/load/menu cleanup')
-- Native registration restores the provider before staff input. It must release
-- the held pose without canceling an unrelated old in-memory payment receipt.
now=now+2;press();ready();animTime=.5;handlers.onUpdate()
local providerFirstSave=handlers.onSave()
local oldEventCount=#paymentEvents
assert(playing and providerSource)
script.interface.onChannelStopped(providerSource,'reset')
assert(not playing and #paymentEvents==oldEventCount,'provider-first reset must only clean its pose')
handlers.onLoad(providerFirstSave)
assert(paymentEvents[#paymentEvents].name=='RequiemStaffTestCancel','saved credit still needs authoritative refund')
print('PASS: provider-first current load cancels native staff pose before restoring receipt outcome')
