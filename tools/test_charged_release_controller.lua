-- Actual ordinary-Use controller + selected source + GLOBAL charge ledger.
-- Executors are dispatch boundaries here; their real teleport/heal owners have
-- separate tests. Native ItemData writes are denied outside GLOBAL.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local items=require('scripts.Requiem.channel_item_profiles')
local boundItems=require('scripts.Requiem.bound_armor_item_rules')
local conjurationDuration=require('scripts.Requiem.conjuration_duration')
-- Display-marker recognition lazily reads this real data catalogue. Load it
-- before the unrelated carried-staff authority is narrowed to a fixture stub.
require('scripts.Requiem.enchantment_catalog')
local definitions={}
for _,def in ipairs(items.all())do if def.castType=='release'then definitions[#definitions+1]=def end end
assert(#definitions==17)
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/casting_controller_player.lua')
local selected,selectedSpell,physical,paused,menu,dead,immobile,stance=nil,nil,false,false,nil,false,false,1
local phase,elapsed,duration='none',0,0
local globals,locals,charge,enchantments={},{},{},{}
local mode='player'
local dispatched,failed,magic,noise=0,false,0,0
local maelstrom=false
local markers={}
local cell={id='cell'}
local player={id='player',cell=cell,isValid=function()return true end}
function player:sendEvent(name,data)locals[#locals+1]={name=name,data=data}end
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},EQUIPMENT_SLOT={CarriedRight=1},
    isDead=function()return dead end,canMove=function()return not immobile end,getStance=function()return stance end,
    getSelectedSpell=function()return selectedSpell end,getSelectedEnchantedItem=function()return selected end,
    getEquipment=function()return nil end,activeEffects=function()return{getEffect=function()return{magnitude=0}end}end}
local types={Actor=Actor,Player={objectIsInstance=function(o)return o==player end},
    Armor={TYPE={Helmet=0,Boots=5},objectIsInstance=function(o)return o.armor==true end,record=function(o)
        local p=items.byRecord(o.recordId);return{type=p.sourceType,enchant=p.enchantmentId}end},
    Clothing={objectIsInstance=function(o)return o.clothing==true end,record=function(o)
        local p=items.byRecord(o.recordId);return{type=p.sourceClothingType,enchant=p.enchantmentId}end},
    Book={objectIsInstance=function()return false end},Item={itemData=function(o)return o.data end}}
local core={isWorldPaused=function()return paused end,getSimulationTime=function()return 0 end,l10n=function()return function(k)return k end end,
    magic={RANGE={Self=0,Target=2},ENCHANTMENT_TYPE={CastOnUse=1},enchantments={records=enchantments},spells={records={}}},
    sendGlobalEvent=function(name,data)globals[#globals+1]={name=name,data=data}end}
for _,p in ipairs(definitions)do
    if p.boundArmorBonus then
        for _,upgraded in ipairs({false,true})do local marker=boundItems.markerId(p,25,upgraded);core.magic.spells.records[marker]={id=marker}end
    end
end
Actor.activeSpells=function()
    if failed then return nil end -- preflight failure remains refundable
    return{add=function(_,options)
        assert(options.effects[1]==0 and #options.effects==1 and options.stackable)
        assert(options.ignoreResistances and options.ignoreSpellAbsorption and options.ignoreReflect)
        local p=assert(items.byRecord(selected.recordId));local expected=boundItems.markerId(p,25,maelstrom)
        assert(options.id==expected,'item source/bonus or fixed school skill lost')
        markers[#markers+1]=options.id;dispatched=dispatched+1
    end}
end
local self={object=player,cell=cell,controls={},ATTACK_TYPE={NoAttack=0,Any=1}}
local I={RequiemPerks={isActive=function(id)return id=='requiem.conjuration.mystic_maelstrom'and maelstrom end},UI={getMode=function()return menu end},RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    RequiemChannelAnimation={isActive=function()return phase~='none'end,getPhase=function()return phase end}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
package.loaded['openmw.self']=self;package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function()end};package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_profiles']={forItem=function()return nil end}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
package.loaded['scripts.Requiem.enchanting_rules']={rechargeInfo=function(o)
    local p=items.forItem(o);if not p then return nil end
    return{currentCharge=charge[o]==nil and p.maxCharge or charge[o],maxCharge=p.maxCharge,
        enchantment=enchantments[p.enchantmentId]}
end}
local function object(def,current)
    local o={recordId=def.recordId,count=1,clothing=def.sourceKind~='armor',armor=def.sourceKind=='armor',parentContainer=player,isValid=function(o)return not o.invalid end}
    charge[o]=current
    o.data=setmetatable({},{__index=function()return charge[o]end,__newindex=function(_,key,value)
        assert(mode=='global'and key=='enchantmentCharge','PLAYER attempted ItemData write');charge[o]=value end})
    enchantments[def.enchantmentId]={type=1,cost=def.chargeCost,charge=def.maxCharge,
        effects={{id=def.markerEffectId,range=def.markerRange=='target'and 2 or 0,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
    return o
end
local selector,payer
local function runtime()
    selector=dofile('scripts/Requiem/channel_scroll_player.lua');I.RequiemChannelScrolls=selector.interface
    payer=dofile('scripts/Requiem/staff_test_global.lua')
end
runtime()
local function release(id,empowered,castSource)
    assert(empowered==false and castSource.kind=='enchantedItem')
    if failed then return false end
    if not I.RequiemChannelScrolls.consumeRelease(castSource,id)then return false end
    dispatched=dispatched+1;return true
end
I.RequiemMysticismTeleport={release=release}
I.RequiemRestorationHealing={releaseItem=function(id,src)return release(id,false,src)end}
I.RequiemTargetedSpells={release=function(id,empowered,costToken,src)
    assert(costToken==nil,'charged Knock reserved Magicka')
    return release(id,empowered,src)
end}
local env,handlers={},{}
env=setmetatable({conjurationDuration=conjurationDuration,NPC={stats={skills={conjuration=function()error('item read real school skill')end}}},profiles=profiles,I=I,Actor=Actor,self=self,core=core,cfg=balance.magicCasting,
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    lower=function(v)return tostring(v or ''):lower()end,number=function(v,d)return tonumber(v)or d end,
    selectedSpellId=function()return selectedSpell end,spellStance=function()return stance==1 end,
    selectedStaffEnchantment=function()return false end,empoweredForReady=function()error('item empowerment')end,
    requiemDebugEnabled=function()return false end,setCastMode=function(v)env.currentCastMode=v end,
    startCastingVfx=function()end,stopCastingVfx=function()end,stopPreparedAudio=function()end,
    startPreparationAnimation=function(t)phase='prepare';elapsed=0;duration=t;return true end,
    preparationAnimationReady=function()return phase=='hold'end,
    stopPreparationAnimation=function(_,resume)phase=resume and 'release'or'none';return true end,
    startPreparedWindupSound=function()end,stopPreparedWindupSound=function()end,
    playPreparedReleaseSound=function()end,setRitualMovementLocked=function()end,
    reserveDirectMagicCost=function()magic=magic+1;error('item Magicka reservation')end,
    commitDirectMagicCost=function()magic=magic+1;error('item Magicka payment')end,
    refundReservedMagicCost=function()magic=magic+1;error('item Magicka refund')end,
    osscApiReady=function()return true end,triggerOssc=function()error('native item fallback')end,
    ui=package.loaded['openmw.ui'],L=function(k)return k end,
    reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={},
    async={callback=function(_,fn)return fn end},input={bindAction=function(k,fn)handlers[k]=fn end},
    readRequiemQuickCast=function()return false end,nativeOsscQuickCastPressed=function()return false end,
    nativePulsePhase=0,pendingContexts={},rawQuickCast=false,lastRawQuickCast=false,
    rawReadyCast=false,lastRawReadyCast=false,currentCastMode='none',
},{__index=_G})
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
    local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    local fn=assert(loadstring(body..'\nreturn '..first));setfenv(fn,env);env[first]=fn()
end
for _,pair in ipairs({{'actionValue','readRequiemQuickCast'},
    {'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
    {'setChannel','startPreparationAnimation'},{'profileUsesDirectExecutor','profileMaterializesInHeldPose'},
    {'executeProfiledRelease','requestScrollRelease'},{'requestScrollRelease','scrollReleaseAllowed'},
    {'scrollReleaseAllowed','enqueueContext'},{'beginChannelPreparation','updateChannelPreparation'},
    {'updateChannelPreparation','resetPressState'},{'resetPressState','beginPress'},
    {'beginPress','updateHeld'},{'updateHeld','endPress'},{'endPress','resetReadyState'},
    {'resetReadyState','beginReadyPress'},{'beginReadyPress','updateReadyHeld'},
    {'updateReadyHeld','endReadyPress'},{'endReadyPress','finishReadyRelease'},
    {'finishReadyRelease','updateScrollRelease'},{'updateScrollRelease','applyNativePulse'},
    {'applyNativePulse','expireContexts'},{'resetInput','parseCastingState'},
    {'bindReadyAction','setCastMode'},{'onFrame','onUpdate'}})do install(pair[1],pair[2])end
I.RequiemCastingController={interrupt=env.resetInput}
assert(env.bindReadyAction())
local function global()
    local event=table.remove(globals,1);assert(event)
    mode='global';assert(payer.eventHandlers[event.name],event.name)(event.data);mode='player'
end
local function deliver()
    local event=table.remove(locals,1);assert(event)
    assert(selector.eventHandlers[event.name],event.name)(event.data)
end
local function drain()
    while #globals>0 or #locals>0 do
        while #globals>0 do global()end
        while #locals>0 do deliver()end
    end
end
local function frame(dt)
    if phase=='prepare'then elapsed=elapsed+dt;if elapsed>=duration then phase='hold'end end
    assert(handlers.Use(nil,physical)==false,'owned selected item entered native Use')
    env.onFrame(dt)
end
local function start(def,current)
    selected=object(def,current);selectedSpell=nil;physical=true;stance=1;dead=false;immobile=false;paused=false;menu=nil
    frame(0);assert(env.readyScrollSource and env.readyProfile)
    return selected
end
local function finish()
    physical=false;env.resetInput('test-reset');drain();phase='none'
end
local function value(o,def)return charge[o]==nil and def.maxCharge or charge[o]end
local function released(def)
    frame(profiles.prepareTime(profiles.get(def.spellId),false));assert(env.readyPrepared)
    assert(#globals==0,'preparation spent charge')
    physical=false;frame(0);assert(phase=='release'and#globals==0,'button-up skipped animation release')
    phase='recovery';frame(0);assert(#globals==1 and env.pendingScrollRelease)
end
local function reload()
    local localSave,globalSave=selector.engineHandlers.onSave(),payer.engineHandlers.onSave()
    globals={};locals={};runtime();payer.engineHandlers.onLoad(globalSave);selector.engineHandlers.onLoad(localSave)
    env.resetInput('load');drain();phase='none';physical=false
    assert(next(payer.engineHandlers.onSave().ledger)==nil,'orphaned paid receipt')
    assert(next(selector.engineHandlers.onSave().dispositions)==nil,'unacknowledged disposition')
end
for index,def in ipairs(definitions)do
    maelstrom=index%2==0 -- cover base and fixed-skill Maelstrom item lifetime aliases
    assert(def.maxCharge/def.chargeCost==5)
    local prior=dispatched
    local o=start(def);frame(.01);finish();assert(value(o,def)==def.maxCharge and dispatched==prior)
    o=start(def);released(def);assert(value(o,def)==def.maxCharge and dispatched==prior)
    global();assert(value(o,def)==def.maxCharge-def.chargeCost and dispatched==prior)
    deliver();assert(dispatched==prior+1,'Paid did not dispatch exactly once')
    -- Save while Finalize is queued: charge stays spent, no orphaned receipt.
    reload();assert(value(o,def)==def.maxCharge-def.chargeCost and dispatched==prior+1)
    -- A refused executor has not consumed the receipt and refunds one debit.
    o=start(def);released(def);failed=true;drain();failed=false;finish()
    assert(value(o,def)==def.maxCharge and dispatched==prior+1)
    -- Pay before cancellation and before any Paid callback is refundable.
    o=start(def);released(def);global();finish();assert(value(o,def)==def.maxCharge)
    -- Source change to another identical copy cannot redirect old payment.
    o=start(def);released(def);global();selected=object(def);deliver();finish()
    assert(value(o,def)==def.maxCharge and dispatched==prior+1)
    -- Pending receipt load cancels safely; no resumed hold or duplicate cast.
    o=start(def);released(def);global();reload();assert(value(o,def)==def.maxCharge)
    -- A menu before its asynchronous Paid reply is a pre-dispatch cancellation.
    for _,pausedMenu in ipairs({true,false})do
        o=start(def);released(def);global();paused=pausedMenu;menu=pausedMenu and nil or 'Inventory'
        deliver();env.onFrame(0);drain()
        assert(dispatched==prior+1 and value(o,def)==def.maxCharge)
        paused=false;menu=nil;finish()
    end
    -- Prepared ownership ends on loss of life/movement/stance/cell/selection.
    for _,reason in ipairs({'dead','immobile','stance','cell','selection'})do
        o=start(def);frame(.01)
        if reason=='dead'then dead=true elseif reason=='immobile'then immobile=true
        elseif reason=='stance'then stance=2 elseif reason=='cell'then self.cell={id='elsewhere'}
        else selected=object(def)end
        env.onFrame(.01);finish();self.cell=cell
        assert(value(o,def)==def.maxCharge and dispatched==prior+1)
    end
    -- Empty source never dispatches or consumes the physical item.
    o=start(def,def.chargeCost-1);released(def);drain();finish()
    assert(value(o,def)==def.chargeCost-1 and o.count==1 and dispatched==prior+1)
    -- Paid active source is a one-shot authority, never a channel time credit.
    o=start(def);released(def);global()
    local token=env.readyScrollSource
    assert(I.RequiemChannelScrolls.consumePaidTime(token)==0)
    deliver();drain();assert(not I.RequiemChannelScrolls.consumeRelease(token,def.spellId))
    finish();assert(dispatched==prior+2 and value(o,def)==def.maxCharge-def.chargeCost)
end
-- Every original helmet must keep its own source traits for both ordinary
-- and Mystic Maelstrom releases, even with the source carried but not worn.
for _,def in ipairs(definitions)do
    if def.boundArmorBonus then
        for _,upgraded in ipairs({false,true})do
            maelstrom=upgraded
            local count=dispatched
            local o=start(def);released(def);drain();finish()
            assert(dispatched==count+1 and value(o,def)==def.maxCharge-def.chargeCost)
        end
    end
end
assert(#markers==28 and magic==0 and noise==0)
report('PASS: all17 charged releases including7 Helmet0 Bound Armor sources with base/scaled bonus lifetime aliases and fixed skill25, plus Ring8 Knock/Adusamsi/Mark/Recall use actual Use/preparation/READY/button-up/animation marker, GLOBAL-only exact charge once,5uses, no Magicka/empowerment/native fallback, executor failure/source-change/empty/cancel/menu/interrupt refunds and current-save spent/pending disposition cleanup; one-shot cannot authorize channel time or replay')
