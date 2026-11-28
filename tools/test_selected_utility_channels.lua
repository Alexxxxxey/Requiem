-- Real selected owner, GLOBAL charge ledger, controller option bridge and
-- Detect/Telekinesis providers. Engine APIs are modeled; no payment/provider
-- authority is stubbed. This is not an OpenMW gameplay confirmation.
local report=print
local balance=require('scripts.Requiem.balance_config')
local items=require('scripts.Requiem.channel_item_profiles')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local definitions={assert(items.byRecord('detect_enchantment_ring')),assert(items.byRecord('ring of telekinesis_unique'))}
local function near(a,b,message)assert(math.abs(a-b)<1e-6,(message or '')..tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function compile(body,env)local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function V:normalize()return self*(1/self:length())end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
local context,now='player',0
local globals,locals,charges,records,enchantments={},{},{},{},{}
local selected,selectedSpell,held=nil,nil,false
local dead,moving,paused,mode,stance=false,true,false,nil,1
local animated,phase,failAnimation,failEffect=true,'hold',false,false
local rayMiss=false
local statReads,costReads,xp,noise=0,0,0,0
local magicka={current=0}
local cell={id='test-cell',hasWater=false}
local player={id='player',cell=cell,position=vec(0,0,0),rotation={getYaw=function()return 0 end}}
player.object=player
function player:isValid()return true end
function player:sendEvent(name,data)locals[#locals+1]={name=name,data=data}end
local self=player
local detect=balance.detectObjects.enchantment
local magnitudes={[detect.effectId]=7,[detect.channelEffectId]=0,telekinesis=9,levitate=5}
local effects={getEffect=function(_,id)return{magnitude=magnitudes[id]or 0}end,
    modify=function(_,amount,id)
        if failEffect and amount>0 then error('native effect unavailable')end
        magnitudes[id]=(magnitudes[id]or 0)+amount
    end}
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},EQUIPMENT_SLOT={CarriedRight=1},
    getSelectedSpell=function()return selectedSpell and{id=selectedSpell}end,
    getSelectedEnchantedItem=function()return selected end,getStance=function()return stance end,
    getEquipment=function()return nil end,isDead=function()return dead end,canMove=function()return moving end,
    activeEffects=function()return effects end,
    activeSpells=function()error('utility item launched a native payload')end,
    stats={dynamic={magicka=function()statReads=statReads+1;error('charged channel read Magicka')end}}}
local types={Actor=Actor,Player={objectIsInstance=function(o)return o==player end},
    NPC={objectIsInstance=function()return false end,stats={skills={mysticism=function()error('item skill read')end,
        alteration=function()error('item skill read')end}}},
    Clothing={TYPE={Ring=8,Amulet=9},objectIsInstance=function(o)return o and o.clothing==true end,
        record=function(o)return records[o.recordId]end},
    Weapon={TYPE={Arrow=12,Bolt=13,MarksmanThrown=11,BluntTwoWide=5},objectIsInstance=function(o)return o and o.portable==true end},
    Item={itemData=function(o)return o.data end}}
for _,kind in ipairs({'Armor','Miscellaneous','Creature','Book','Potion','Ingredient','Apparatus','Lockpick','Probe','Repair','Light'})do
    types[kind]={objectIsInstance=function()return false end}
end
local pulls,releases={},{}
local target={id='world-item',recordId='world-item',portable=true,cell=cell,position=vec(0,500,0)}
function target:isValid()return not self.invalid end
function target:sendEvent(name,data)
    assert(data.culprit==player)
    if name=='RequiemTelekinesisPull'then pulls[#pulls+1]=data
    else assert(name=='RequiemTelekinesisRelease');releases[#releases+1]=data end
end
local I={UI={getMode=function()return mode end},InventoryExtender={update=function()end},
    RequiemChannelAnimation={start=function()if failAnimation then return false end;animated=true;return true end,
        stop=function()animated=false end,isActive=function()return animated end,getPhase=function()return phase end},
    RequiemSpellNoise={emitCast=function(_,empowered)assert(not empowered);noise=noise+1 end},
    RequiemMovement={refresh=function()end},SkillProgression={skillUsed=function()xp=xp+1 end}}
local core={isWorldPaused=function()return paused end,getSimulationTime=function()return now end,
    l10n=function()return function(key)return key end end,
    magic={ENCHANTMENT_TYPE={CastOnUse=2,CastOnce=0,ConstantEffect=3,CastOnStrike=1},enchantments={records=enchantments}},
    sendGlobalEvent=function(name,data)globals[#globals+1]={name=name,data=data}end}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function()end};package.loaded['openmw.world']={}
package.loaded['openmw.util']={vector3=vec,vector2=function(x,y)return{x=x,y=y}end}
package.loaded['openmw.camera']={getViewTransform=function()return{inverse=function()
    return setmetatable({},{__mul=function(_,point)return vec(0,-point.z,60)end})
end}end}
package.loaded['openmw.nearby']={castRenderingRay=function(from,to,options)
    assert(options.ignore==player);near((to-from):length(),balance.telekinesis.maxGrabDistance)
    return rayMiss and{hit=false}or{hit=true,hitObject=target,hitPos=target.position}
end,castRay=function()return{hit=false}end}
package.loaded['openmw.storage']={globalSection=function()return{get=function()return{}end,getCopy=function()return{}end}end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function()costReads=costReads+1;error('charged channel read spell cost')end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,save=function()return{}end,hit=function()end,
    start=function()error('utility entered damage stream')end,update=function()error('utility ticked damage stream')end,stop=function()end}
package.loaded['scripts.Requiem.bow_enchantments']={source=function()end,meleeSource=function()end,isOwnedMeleeSelector=function()return false end}

local selector,payer,provider,env
local controller=read('scripts/Requiem/casting_controller_player.lua')
local function install(first,last)
    local body=assert(controller:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    env[first]=compile(body..'\nreturn '..first,env)
end
env=setmetatable({castVfx={release=function()end},profiles=profiles,I=I,self=self,Actor=Actor,cfg=balance.magicCasting,core=core,
    castingStatus=require('scripts.Requiem.casting_status_rules'),
    lower=function(v)return tostring(v or ''):lower()end,
    reflectCfg={},telekinesisCfg=balance.telekinesis,detectLifeCfg=balance.detectLife,detectObjectsCfg=balance.detectObjects,
    setCastMode=function(v)env.currentCastMode=v end,setRitualMovementLocked=function()end,
    stopPreparedAudio=function()end,resetPressState=function()end,requiemDebugEnabled=function()return false end,
    ui=package.loaded['openmw.ui'],L=function(key)return key end,
},{__index=_G})
for _,pair in ipairs({{'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
    {'setChannel','startPreparationAnimation'},{'resetReadyState','beginReadyPress'}})do install(pair[1],pair[2])end
local stopped=assert(controller:match('channelStopped = (function%b().-)%,\n        getMode'))
I.RequiemCastingController={channelStopped=compile('return '..stopped,env),
    interrupt=function()env.resetReadyState()end}
local function runtime(def)
    selector=dofile('scripts/Requiem/channel_scroll_player.lua');I.RequiemChannelScrolls=selector.interface
    payer=dofile('scripts/Requiem/staff_test_global.lua');I[payer.interfaceName]=payer.interface
    provider=dofile(def.spellId==balance.telekinesis.spellId and'scripts/Requiem/telekinesis_player.lua'
        or'scripts/Requiem/detect_channel_player.lua')
    I[provider.interfaceName]=provider.interface
end
local function object(def,current)
    records[def.recordId]={id=def.recordId,type=8,enchant=def.enchantmentId,mwscript=''}
    enchantments[def.enchantmentId]={type=2,cost=def.chargeCost,charge=def.maxCharge,effects={{id=def.markerEffectId}}}
    local item={recordId=def.recordId,clothing=true,count=1,parentContainer=player}
    function item:isValid()return not self.invalid end
    function item:remove()error('charged ring consumed')end
    charges[item]=current
    item.data=setmetatable({},{__index=function(_,key)assert(key=='enchantmentCharge');return charges[item]end,
        __newindex=function(_,key,value)assert(context=='global'and key=='enchantmentCharge');charges[item]=value end})
    return item
end
local function global()
    local event=assert(table.remove(globals,1));context='global'
    assert(payer.eventHandlers[event.name],event.name)(event.data);context='player';return event
end
local function localEvent()
    local event=assert(table.remove(locals,1));assert(selector.eventHandlers[event.name],event.name)(event.data);return event
end
local function drain()
    local count=0
    while #globals>0 or #locals>0 do
        count=count+1;assert(count<30,'receipt event loop')
        while #globals>0 do global()end;while #locals>0 do localEvent()end
    end
end
local function value(item,def)return charges[item]==nil and def.maxCharge or charges[item]end
local function baseline()
    near(magnitudes[detect.effectId],7);near(magnitudes[detect.channelEffectId],0)
    near(magnitudes.telekinesis,9);near(magnitudes.levitate,5)
end
local source
local function start(def,current)
    held=true;dead=false;moving=true;paused=false;mode=nil;stance=1;animated=true;phase='hold'
    self.cell=cell;target.cell=cell;target.invalid=false;rayMiss=false;selectedSpell=nil
    selected=object(def,current)
    source=assert(selector.interface.begin(selected,function()return held end))
    env.readyScrollSource=source;env.readyChannelProvider=env.channelSpellProvider(def.spellId)
    return selected
end
local function ready(def)
    return env.setChannel(true,'channel-prepared',env.channelSpellProvider(def.spellId),{castSource=source})
end
local function tick(def,dt)
    now=now+dt
    if def.spellId==balance.telekinesis.spellId then provider.engineHandlers.onFrame(dt)
    else provider.engineHandlers.onUpdate(dt)end
end
local function finish(def)
    held=false
    env.setChannel(false,'button-up',env.channelSpellProvider(def.spellId),{castSource=source})
    env.resetReadyState();drain();assert(not provider.interface.isActive());baseline()
end
local function active(def)
    assert(provider.interface.isActive())
    if def.spellId~=balance.telekinesis.spellId then
        near(magnitudes[detect.channelEffectId],detect.rangeFeet);near(magnitudes[detect.effectId],7)
    end
    assert(statReads==0 and costReads==0 and xp==0 and magicka.current==0)
end
local function reload(def)
    local paid,saved=payer.engineHandlers.onSave(),selector.engineHandlers.onSave()
    local effect=provider.engineHandlers.onSave and provider.engineHandlers.onSave()or nil
    provider.engineHandlers.onLoad(effect)
    globals={};locals={};runtime(def);payer.engineHandlers.onLoad(paid);selector.engineHandlers.onLoad(saved)
    provider.engineHandlers.onLoad(effect);env.resetReadyState();drain();baseline()
    assert(not provider.interface.isActive())
end

for index,def in ipairs(definitions)do
    assert(def.castType=='channel'and def.sourceClothingType==8 and def.effectiveSkill==25)
    assert(def.maxCharge==({250,300})[index]and def.chargePerSecond==({4,10})[index]
        and def.chargeInterval==.5 and def.chargeCost==({2,5})[index])
    runtime(def)
    local item=start(def);assert(#globals==0 and not provider.interface.isActive())
    assert(ready(def));assert(#globals==1 and not provider.interface.isActive())
    global();near(value(item,def),def.maxCharge-def.chargeCost);assert(not provider.interface.isActive())
    drain();active(def);finish(def)
    if index==2 then
        item=start(def);assert(ready(def));drain();active(def)
        phase='windup';local before=#pulls;local paid=value(item,def)
        tick(def,.25);drain();assert(#pulls==before and not provider.interface.isEngaged())
        near(value(item,def),paid,'waiting for HOLD consumed more charge')
        phase='hold';tick(def,.05);drain();assert(#pulls==before+1 and provider.interface.isEngaged())
        -- The physics fallback is still the same owner and cannot borrow a
        -- source after its physical selected copy has changed.
        selected=object(def)
        provider.eventHandlers.RequiemTelekinesisPhysicsMissing({target=target,token=pulls[#pulls].token})
        drain();assert(not provider.interface.isActive());finish(def)
    end
    -- Two packets authorize exactly one second at any tested frame rate.
    for _,fps in ipairs({30,60,144})do
        item=start(def,2*def.chargeCost);assert(ready(def));drain();active(def)
        local seconds=0;local pullBefore=#pulls
        for _=1,3*fps do
            tick(def,1/fps);drain()
            if provider.interface.isActive()then seconds=seconds+1/fps else break end
        end
        assert(seconds>.95 and seconds<1.001,'unpaid/unbounded lifetime '..seconds..' index='..index..' fps='..fps)
        near(value(item,def),0);assert(not provider.interface.isActive());baseline()
        if index==2 then
            local paidSeconds=0;for n=pullBefore+1,#pulls do paidSeconds=paidSeconds+pulls[n].dt end
            near(paidSeconds,seconds);assert(#releases>0)
        end
        finish(def)
    end
    -- Forged/cross-provider starts and stale stops cannot borrow a live source.
    item=start(def);assert(ready(def));drain();active(def)
    local providerName=index==1 and'enchantment'or'telekinesis'
    for _,bad in ipairs({{kind='scroll',token=source.token,recordId=source.recordId},
        {kind='staff',token=source.token,recordId=source.recordId},
        {kind='enchantedItem',token='forged',recordId=source.recordId},
        {kind='enchantedItem',token=source.token,recordId='foreign'}})do
        assert(not provider.interface.setExternalActive(true,'forged',providerName,{castSource=bad}))
        assert(not provider.interface.setExternalActive(false,'stale',providerName,{castSource=bad}))
        active(def)
    end
    finish(def)
    -- Pending/paid-before-start cancellation refunds; active ownership stops
    -- promptly and preserves independent native effects in every lifecycle.
    for _,stage in ipairs({'pending','paid'})do
        item=start(def);assert(ready(def));if stage=='paid'then global()end
        finish(def);near(value(item,def),def.maxCharge)
    end
    for _,failure in ipairs({'selection','spell','owner','cell','death','movement','stance','animation','paused','menu','inactive','load'})do
        item=start(def);assert(ready(def));drain();active(def)
        if failure=='selection'then selected=object(def)
        elseif failure=='spell'then selectedSpell=def.spellId
        elseif failure=='owner'then item.parentContainer={}
        elseif failure=='cell'then self.cell={id='elsewhere'}
        elseif failure=='death'then dead=true
        elseif failure=='movement'then moving=false
        elseif failure=='stance'then stance=2
        elseif failure=='animation'then animated=false
        elseif failure=='paused'then paused=true
        elseif failure=='menu'then mode='Inventory'
        elseif failure=='inactive'then provider.engineHandlers.onInactive()
        else reload(def)end
        if failure~='load'then tick(def,.01);drain()end
        assert(not provider.interface.isActive(),failure);baseline();finish(def)
    end
    for _,failure in ipairs({'animation','target'})do
        if failure~='target'or index==2 then
            item=start(def);assert(ready(def));failAnimation=failure=='animation';rayMiss=failure=='target'
            drain();failAnimation=false;rayMiss=false
            assert(not provider.interface.isActive());near(value(item,def),def.maxCharge);finish(def)
        end
    end
    item=start(def);assert(ready(def));global();reload(def);near(value(item,def),def.maxCharge)
    item=start(def);assert(ready(def));drain();active(def);local spent=value(item,def)
    reload(def);near(value(item,def),spent)
end
assert(statReads==0 and costReads==0 and xp==0)
report('PASS: actual selected DetectEnchantment/Telekinesis controller options, immutable exact source, GLOBAL-only native packet charge and existing providers at zero Magicka; fixed Detect range/independent effects and paid physics HOLD, 30/60/144FPS bounded paid seconds/depletion, forged/stale source guards, pending refunds/start failures and release/selection/owner/cell/death/stance/menu/animation/inactive/current-load cleanup without XP/native utility payload')
