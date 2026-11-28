-- Real selected-item owner -> GLOBAL charge ledger -> release ray -> GLOBAL
-- paid proof -> canonical Knock -> result. Engine handles/events are modeled;
-- no payment/claim/Knock implementation is replaced by a test double.
local balance=require('scripts.Requiem.balance_config')
local itemProfiles=require('scripts.Requiem.channel_item_profiles')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local security=require('scripts.Requiem.security_rules')
local definitions={assert(itemProfiles.byRecord('hawkshaw ring')),assert(itemProfiles.byRecord("ondusi's key"))}
local function near(a,b,message)assert(math.abs(a-b)<1e-7,(message or '')..tostring(a)..' ~= '..tostring(b))end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,entry in pairs(value)do out[key]=entry end;return out
end
local context,now='player',0
local globals,locals,rays,messages,casts,results,finalizes={},{},{},{},{},{},{}
local selected,selectedSpell,held,released=nil,nil,false,false
local paused,menu,dead,canMove,stance=false,nil,false,true,1
local rayThrow,immediate,rayHit=false,false,nil
local xp,noise,unlocks,impacts=0,0,0,0
local magicka={current=0,base=0,modifier=0}
local cell={id='test-cell'}
function cell:isInSameSpace(target)return target and target.cell and target.cell.id==self.id end
local player={id='player',cell=cell,kind='player'}
function player:isValid()return not self.invalid end
function player:sendEvent(name,data)locals[#locals+1]={name=name,data=data}end
local self={object=player,cell=cell,position=nil}
local records,enchantments,charges={},{},{}
local vector
vector=setmetatable({x=0,y=0,z=0,normalize=function(value)return value end},
    {__add=function()return vector end,__sub=function()return vector end,
        __mul=function()return vector end})
self.position=vector;player.position=vector
local Actor={STANCE={Spell=1,Weapon=2,Nothing=0},EQUIPMENT_SLOT={CarriedRight=1},
    objectIsInstance=function(value)return value==player end,
    isDead=function()return dead end,canMove=function()return canMove end,
    getStance=function()return stance end,getEquipment=function()return nil end,
    getSelectedSpell=function()return selectedSpell end,getSelectedEnchantedItem=function()return selected end,
    activeEffects=function()return{getEffect=function()return{magnitude=0}end}end,
    activeSpells=function()error('item Knock executed a native payload')end,
    stats={dynamic={magicka=function()error('item Knock read Magicka')end}}}
local function noInstance()return false end
local types={Actor=Actor,Player={objectIsInstance=function(value)return value==player end},
    NPC={objectIsInstance=noInstance,stats={skills={alteration=function()error('item Knock read Alteration')end}}},
    Clothing={TYPE={Amulet=9,Ring=8},objectIsInstance=function(value)return value and value.clothing==true end,
        record=function(value)return records[type(value)=='string'and value or value.recordId]end},
    Weapon={TYPE={Arrow=12,Bolt=13,MarksmanThrown=11,BluntTwoWide=5},objectIsInstance=noInstance},
    Armor={objectIsInstance=noInstance},Book={objectIsInstance=noInstance},
    Miscellaneous={objectIsInstance=noInstance},Creature={objectIsInstance=noInstance},
    Item={itemData=function(value)return value.data end},
    Door={objectIsInstance=function(value)return value.kind=='door'end},
    Container={objectIsInstance=function(value)return value.kind=='container'end},
    Static={record=function(id)return{model=id..'.nif'}end},
    Lockable={isLocked=function(value)return value.locked end,getLockLevel=function(value)return value.level end,
        getKeyRecord=function(value)return value.key end,
        unlock=function(value)
            assert(context=='global','LOCAL must not unlock a world object')
            value.locked=false;unlocks=unlocks+1
        end}}
local I={UI={getMode=function()return menu end},
    RequiemSpellNoise={emitCast=function(id,empowered)
        assert(id=='requiem_alt_knock_1'and empowered==false);noise=noise+1
    end},SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}}
local core={isWorldPaused=function()return paused end,getSimulationTime=function()return now end,
    l10n=function()return function(key)return key end end,
    magic={ENCHANTMENT_TYPE={CastOnUse=2,CastOnce=0,CastOnStrike=1,ConstantEffect=3},
        enchantments={records=enchantments},spells={records={}},effects={records={open={hitStatic='open-hit',particle='open.dds'}}}},
    sendGlobalEvent=function(name,data)
        globals[#globals+1]={name=name,data=data}
        if name=='RequiemTargetedSpellCast'then casts[#casts+1]=data end
    end}
package.loaded['openmw.self']=self;package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I;package.loaded['openmw.core']=core
package.loaded['openmw.util']={vector2=function()return{}end}
package.loaded['openmw.async']={callback=function(_,callback)return callback end}
package.loaded['openmw.camera']={getPosition=function()return vector end,viewportToWorldVector=function()return vector end}
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(callback,from,to,options)
    assert(from==vector and to==vector and options.ignore==player)
    if rayThrow then error('rendering API unavailable')end
    if immediate then callback(rayHit)else rays[#rays+1]=callback end
end}
package.loaded['openmw.ui']={showMessage=function(message)messages[#messages+1]=message end}
package.loaded['openmw.world']={vfx={spawn=function(model,position,options)
    assert(model=='open-hit.nif'and position==vector and options.loop==false);impacts=impacts+1
end}}
package.loaded['openmw.storage']={globalSection=function()return{get=function()return{}end,getCopy=function()return{}end}end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
-- These owners are unrelated to direct Knock. Reaching them is a regression.
local function forbidden()error('item Knock entered an unrelated/native executor')end
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end,emitBolt=forbidden,emitNova=forbidden}
package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
package.loaded['scripts.Requiem.area_targets']={}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
package.loaded['scripts.Requiem.projectile_delivery']={update=function()end,reset=function()end,launch=forbidden}
package.loaded['scripts.Requiem.restoration_healing']={}
package.loaded['scripts.Requiem.restoration_aura_state']={}
package.loaded['scripts.Requiem.illusion_crime_global']={update=function()end,save=function()return{}end,load=function()end}
package.loaded['scripts.Requiem.bow_enchantments']={source=function()end,meleeSource=function()end,
    isOwnedMeleeSelector=function()return false end}

local function item(def,current)
    records[def.recordId]={id=def.recordId,type=8,enchant=def.enchantmentId,mwscript=''}
    enchantments[def.enchantmentId]={type=2,cost=def.chargeCost,charge=def.maxCharge,
        effects={{id=def.markerEffectId,range=2,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
    local object={recordId=def.recordId,count=1,parentContainer=player,clothing=true}
    function object:isValid()return not self.invalid end
    function object:remove()error('charged ring was consumed')end
    charges[object]=current
    object.data=setmetatable({}, {__index=function(_,key)assert(key=='enchantmentCharge');return charges[object]end,
        __newindex=function(_,key,value)
            assert(context=='global'and key=='enchantmentCharge','PLAYER changed carried charge')
            charges[object]=value
        end})
    return object
end
local function value(object,def)return charges[object]==nil and def.maxCharge or charges[object]end
local function target(level,kind,key)
    return{level=level,kind=kind or'door',recordId='test-lock',key=key and{id=key},locked=true,cell=cell,
        trap='trap-spell',owner='owner',faction='faction',stolen=true,crime=17,script='quest-script',
        isValid=function(object)return not object.invalid end}
end
local selector,payer,client,server
local function runtime()
    selector=dofile('scripts/Requiem/channel_scroll_player.lua');I.RequiemChannelScrolls=selector.interface
    payer=dofile('scripts/Requiem/staff_test_global.lua')
    if payer.interfaceName then I[payer.interfaceName]=payer.interface end
    client=dofile('scripts/Requiem/targeted_spells_player.lua');I.RequiemTargetedSpells=client.interface
    server=dofile('scripts/Requiem/targeted_spells_global.lua')
end
runtime()
local function global(index)
    local event=assert(table.remove(globals,index or 1),'missing GLOBAL event')
    if event.name=='RequiemStaffTestFinalize'then finalizes[#finalizes+1]=event.data end
    local handler=payer.eventHandlers[event.name]or server.eventHandlers[event.name]
    assert(handler,event.name);context='global';handler(event.data);context='player'
    return event
end
local function localEvent(index)
    local event=assert(table.remove(locals,index or 1),'missing LOCAL reply')
    if event.name=='RequiemTargetedSpellResult'then results[#results+1]=event.data end
    local handler=selector.eventHandlers[event.name]or client.eventHandlers[event.name]
    assert(handler,event.name);handler(event.data);return event
end
local function drain()
    local steps=0
    while #globals>0 or #locals>0 do
        steps=steps+1;assert(steps<40,'event loop')
        while #globals>0 do global()end
        while #locals>0 do localEvent()end
    end
end
local activeSource,lastAccepted
local function start(def,current,existing)
    selected=existing or item(def,current);selectedSpell=nil;held=true;released=false
    stance=1;dead=false;canMove=true;paused=false;menu=nil;player.cell=cell;self.cell=cell
    activeSource=assert(selector.interface.begin(selected,function()return held end,function()return released end))
    assert(activeSource.kind=='enchantedItem'and selector.interface.isReleaseSource(activeSource))
    return selected
end
local function request(def,mode)
    released=true;held=false;assert(selector.interface.latchRelease(activeSource))
    lastAccepted=nil
    assert(selector.interface.requestActivation(activeSource,function(ok)
        if not ok then lastAccepted=false;return end
        if mode=='missing-executor'then lastAccepted=false
        else lastAccepted=client.interface.release(def.spellId,false,nil,activeSource)end
        if lastAccepted~=true then selector.interface.cancel(activeSource,'executor-rejected')end
    end))
end
local function hit(object,index)
    local callback=assert(table.remove(rays,index or 1),'missing ray')
    callback({hitObject=object,hitPos=object and vector or nil});drain()
end
local function finish()
    if activeSource then selector.interface.cancel(activeSource,'test-finish')end
    held=false;released=false;activeSource=nil;drain()
    assert(magicka.current==0 and xp==0,'item Knock changed Magicka or trained Alteration')
end
local function reload()
    local localSave,globalSave=selector.engineHandlers.onSave(),payer.engineHandlers.onSave()
    client.engineHandlers.onLoad();globals={};locals={}
    runtime();payer.engineHandlers.onLoad(globalSave);selector.engineHandlers.onLoad(localSave)
    server.engineHandlers.onLoad(nil);drain()
    held=false;released=false;activeSource=nil
end

for index,def in ipairs(definitions)do
    assert(def.sourceClothingType==8 and def.castType=='release'and def.school=='alteration')
    assert(def.spellId=='requiem_alt_knock_1'and def.knockMaxTier==index and def.effectiveSkill==25)
    assert(def.maxCharge==50*index and def.chargeCost==10*index and def.maxCharge/def.chargeCost==5)
    assert(not def.disenchantable and def.reason=='channel-item')
    for _,kind in ipairs({'door','container'})do
        for tier=1,5 do
            local object=start(def);local locked=target(tier*20,kind)
            request(def);assert(value(object,def)==def.maxCharge)
            global();near(value(object,def),def.maxCharge-def.chargeCost)
            assert(locked.locked and #rays==0,'debit must await LOCAL authorization')
            drain();assert(lastAccepted==true and locked.locked and #rays==1)
            hit(locked)
            local proof=assert(casts[#casts].castSource)
            assert(proof.kind=='enchantedItem'and proof.recordId==def.recordId and proof.item==object
                and proof.cellId==cell.id and proof.token==activeSource.token
                and type(proof.paymentToken)=='string'and proof.paymentToken~=proof.token
                and type(proof.paymentEpoch)=='number','release proof must name actual debit, not source token')
            assert(locked.locked==(tier>index)and results[#results].result==(tier<=index and'OPEN'or'TOO_STRONG'))
            assert(results[#results].maxTier==index and results[#results].tier==tier)
            assert(locked.trap=='trap-spell'and locked.owner=='owner'and locked.faction=='faction'
                and locked.stolen and locked.crime==17 and locked.script=='quest-script')
            near(value(object,def),def.maxCharge-def.chargeCost);assert(object.count==1)
            local old=casts[#casts];local count=unlocks
            context='global';server.eventHandlers.RequiemTargetedSpellCast(old);context='player';drain()
            assert(unlocks==count,'replayed launch unlocked twice');finish()
        end
    end
    -- Tier boundaries are shared Security values, never spell rank/skill or a
    -- native Open magnitude. Ordinary assigned keys/scripts are still valid.
    for _,level in ipairs({1,20,21,40,41,60,61,80,81,100,500})do
        local object=start(def);local locked=target(level,'container','ordinary-key')
        request(def);drain();hit(locked)
        assert(locked.locked==(security.lockTier(level,locked.recordId,'ordinary-key').tier>index))
        near(value(object,def),def.maxCharge-def.chargeCost);finish()
    end
    for _,reason in ipairs({'key-record','key-object','unlocked','invalid','wrong-type','other-cell','miss'})do
        local object=start(def);local locked=target(1)
        if reason=='key-record'then locked.key={id='KEY_NUNCIUS'}
        elseif reason=='key-object'then
            local list=balance.security.overhaul.specialLocks.keyOnlyRecordIds
            list[#list+1]=locked.recordId
        elseif reason=='unlocked'then locked.locked=false
        elseif reason=='invalid'then locked.invalid=true
        elseif reason=='wrong-type'then locked.kind='npc'
        elseif reason=='other-cell'then locked.cell={id='elsewhere'}
        elseif reason=='miss'then locked=nil end
        local count=unlocks;request(def);drain();hit(locked)
        assert(unlocks==count and lastAccepted==true,reason)
        if reason=='key-record'or reason=='key-object'then
            assert(results[#results].result=='KEY_ONLY'and locked.locked)
        elseif reason=='unlocked'then assert(results[#results].result=='UNLOCKED')
        else assert(results[#results].result=='INVALID_TARGET')end
        if reason=='key-object'then local list=balance.security.overhaul.specialLocks.keyOnlyRecordIds;list[#list]=nil end
        near(value(object,def),def.maxCharge-def.chargeCost);finish()
    end

    -- Missing executor/rendering support cancels before accepted transport and
    -- refunds only this packet. An early cancelled source never queues a ray.
    for _,reason in ipairs({'early','missing-executor','ray-throw'})do
        local object=start(def);local count=unlocks;local beforeNoise=noise
        if reason=='early'then finish()
        else
            rayThrow=reason=='ray-throw';request(def,reason);drain();rayThrow=false
            assert(lastAccepted==false and #rays==0);finish()
        end
        near(value(object,def),def.maxCharge);assert(unlocks==count and noise==beforeNoise)
    end
    local object=start(def,def.chargeCost-1);request(def);drain()
    assert(lastAccepted==false and #rays==0 and object.count==1)
    near(value(object,def),def.chargeCost-1);finish()

    -- Every pending Paid callback must still authenticate the exact physical
    -- selection and current preparation, even after the GLOBAL debit.
    for _,reason in ipairs({'selection','spell','owner','dead','immobile','stance','cell','menu','paused'})do
        object=start(def);request(def);global()
        near(value(object,def),def.maxCharge-def.chargeCost)
        if reason=='selection'then selected=item(def)
        elseif reason=='spell'then selectedSpell={id='native-open'}
        elseif reason=='owner'then object.parentContainer={}
        elseif reason=='dead'then dead=true
        elseif reason=='immobile'then canMove=false
        elseif reason=='stance'then stance=2
        elseif reason=='cell'then self.cell={id='elsewhere'};player.cell=self.cell
        elseif reason=='menu'then menu='Inventory'
        elseif reason=='paused'then paused=true end
        drain();assert(#rays==0,reason..' queued a stale ray')
        near(value(object,def),def.maxCharge);finish()
    end

    -- Accepted direct rays may answer synchronously or later. A normal miss is
    -- spent; current load invalidates outstanding aim/proofs without replay.
    object=start(def);local locked=target(1);immediate=true;rayHit={hitObject=locked,hitPos=vector}
    request(def);drain();immediate=false;rayHit=nil
    assert(lastAccepted==true and not locked.locked and #rays==0)
    near(value(object,def),def.maxCharge-def.chargeCost);finish()

    object=start(def);request(def);global();reload()
    near(value(object,def),def.maxCharge);assert(#rays==0,'load before Paid queued gameplay')
    object=start(def);request(def);drain();assert(#rays==1)
    local stale=table.remove(rays,1);locked=target(1);local count=unlocks
    reload();stale({hitObject=locked,hitPos=vector});drain()
    assert(locked.locked and unlocks==count)
    near(value(object,def),def.maxCharge-def.chargeCost)

    -- Event queues are not save data. A consumed source saved before its
    -- Finalize reaches GLOBAL remains spent, but cannot recreate launch power.
    object=start(def);request(def);global();localEvent()
    assert(lastAccepted==true and #rays==1 and #globals>=1)
    stale=table.remove(rays,1);locked=target(1);count=unlocks
    reload();stale({hitObject=locked,hitPos=vector});drain()
    assert(locked.locked and unlocks==count)
    near(value(object,def),def.maxCharge-def.chargeCost)

    -- Released authority is bounded even if rendering never returns. Timeout
    -- cannot convert a committed attempt into either a refund or a late unlock.
    object=start(def);request(def);drain();stale=table.remove(rays,1)
    now=now+balance.magicCasting.targeted.resultTimeout+1
    context='global';payer.engineHandlers.onUpdate(balance.magicCasting.targeted.resultTimeout+1);context='player'
    locked=target(1);count=unlocks;stale({hitObject=locked,hitPos=vector});drain()
    assert(locked.locked and unlocks==count)
    near(value(object,def),def.maxCharge-def.chargeCost);finish()
end

-- A forged field cannot consume another launch, and a legitimate failed hit
-- cannot be retried with a stronger numeric ceiling or a replayed Finalize.
for _,def in ipairs(definitions)do
    local object=start(def);request(def);drain()
    local callback=assert(table.remove(rays,1));local locked=target(21)
    callback({hitObject=locked,hitPos=vector})
    local event=assert(table.remove(globals,1));assert(event.name=='RequiemTargetedSpellCast')
    local packet=event.data;local proof=packet.castSource;local count=unlocks
    for _,field in ipairs({'kind','token','recordId','item','cellId','paymentToken','paymentEpoch','spellId'})do
        local forged=copy(packet);forged.castSource=copy(proof)
        if field=='kind'then forged.castSource.kind='scroll'
        elseif field=='token'then forged.castSource.token='forged'
        elseif field=='recordId'then forged.castSource.recordId='foreign-ring'
        elseif field=='item'then forged.castSource.item=item(def)
        elseif field=='cellId'then forged.castSource.cellId='elsewhere'
        elseif field=='paymentToken'then forged.castSource.paymentToken='9999999'
        elseif field=='paymentEpoch'then forged.castSource.paymentEpoch=proof.paymentEpoch+1
        else forged.spellId='requiem_alt_knock_2'end
        context='global';server.eventHandlers.RequiemTargetedSpellCast(forged);context='player'
        assert(unlocks==count and locked.locked,field..' forged launch')
    end
    packet.empowered=true;packet.knockMaxTier=5;packet.castSource.knockMaxTier=5
    context='global';server.eventHandlers.RequiemTargetedSpellCast(packet);context='player';drain()
    assert(locked.locked==(def.knockMaxTier==1)and results[#results].maxTier==def.knockMaxTier)
    local closedCount=unlocks
    context='global';payer.eventHandlers.RequiemStaffTestFinalize(finalizes[#finalizes]);context='player';drain()
    local other=target(1);local replay=copy(packet);replay.target=other
    context='global';server.eventHandlers.RequiemTargetedSpellCast(replay);context='player';drain()
    assert(other.locked and unlocks==closedCount,'finalize replay rearmed a consumed proof')
    near(value(object,def),def.maxCharge-def.chargeCost);finish()
end

for _,def in ipairs(definitions)do
    local object=item(def)
    for use=1,5 do
        start(def,nil,object);request(def);drain();hit(target(1));finish()
        near(value(object,def),def.maxCharge-def.chargeCost*use)
    end
    start(def,nil,object);request(def);drain()
    assert(lastAccepted==false and #rays==0 and object.count==1)
    near(value(object,def),0);finish()
end

local knock=require('scripts.Requiem.knock')
for rank=1,3 do
    local id='requiem_alt_knock_'..rank
    assert(knock.maxTier(id,false)==({1,3,5})[rank])
    assert(knock.maxTier(id,true)==({2,4,5})[rank])
end
local scrolls=require('scripts.Requiem.channel_scroll_rules')
for _,entry in ipairs({{'requiem_scroll_knock_apprentice',2},{'requiem_scroll_knock_expert',4},{'requiem_scroll_knock_master',5}})do
    local def=assert(scrolls.byRecord(entry[1]))
    assert(knock.maxTier(def.spellId,false,{kind='scroll',recordId=def.recordId})==entry[2])
end

-- Source authentication precedes any debit. Wearing the ring is never needed,
-- but an arbitrary clothing item/private link or numeric ceiling is powerless.
local def=definitions[1]
for _,reason in ipairs({'foreign-record','native-enchantment','wrong-type','wrong-cast','invalid','count','owner','selected-spell'})do
    selected=item(def);selectedSpell=nil;held=true;released=false
    local object=selected;local record=records[def.recordId];local enchant=enchantments[def.enchantmentId]
    if reason=='foreign-record'then object.recordId='foreign-ring'
    elseif reason=='native-enchantment'then record.enchant=def.sourceEnchantmentId
    elseif reason=='wrong-type'then record.type=9
    elseif reason=='wrong-cast'then enchant.type=3
    elseif reason=='invalid'then object.invalid=true
    elseif reason=='count'then object.count=0
    elseif reason=='owner'then object.parentContainer={}
    elseif reason=='selected-spell'then selectedSpell={id='spell'}end
    assert(not selector.interface.selected(),reason)
    assert(not selector.interface.begin(object,function()return true end,function()return true end),reason)
    near(value(object,def),def.maxCharge)
end
print('PASS: two exact selected Ring8 paid Knock ceilings, real GLOBAL-only payment/claim and direct release ray; all five tiers/boundaries Door/Container, KeyOnly and unchanged trap/owner/quest flags; no native Open/Magicka/Alteration XP, one-shot replay/source authentication, accepted miss spent, scheduling/cancel/source/menu/death refunds, immediate ray and current-load stale callback rejection')
