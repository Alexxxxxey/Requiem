-- Exercise actual mining authority/pickup relay scripts with mocked OpenMW.
-- The separate native probe confirms the local/pre-pickup and global/post-pickup ABI.
local cfg=require('scripts.Requiem.balance_config').mining
local materials=require('scripts.Requiem.crafting_records').materials
local relayModule='scripts.Requiem.mining_reward_item'
local function vector(x)
    return setmetatable({x=x or 0,length=function(v)return math.abs(v.x)end},
        {__sub=function(a,b)return vector(a.x-b.x)end})
end
local function harness()
    local h={objects={},pickups={},handlers={},objectHandlers={},sequence=0,events={},order={},teleports={}}
    local cell={id='mining_notice_test'}
    local nextId=0
    local function inventory()
        local inv={items={}}
        function inv:resolve()self.resolved=true end
        function inv:getAll()
            local all,seen={},{}
            for _,item in ipairs(self.items)do
                if not seen[item.id] and not item.removed and item.count>0 and item.parentContainer then
                    all[#all+1]=item;seen[item.id]=true
                end
            end
            return all
        end
        function inv:countOf(id)
            local amount=0
            for _,item in ipairs(self:getAll())do if item.recordId==id then amount=amount+item.count end end
            return amount
        end
        return inv
    end
    h.records={
        [materials.rawEbony]={id=materials.rawEbony,name='Эбонит-сырец'},
        notice_gem={id='notice_gem',name='Аметист'},
        ordinary_ingredient={id='ordinary_ingredient',name='Обычный ингредиент'},
    }
    local types={Ingredient={records=h.records}}
    function types.Ingredient.record(item)
        return h.records[type(item)=='string' and item or item.recordId]
    end
    for key,kind in pairs({Container='container',Player='player',Weapon='weapon',NPC='npc'})do
        types[key]={objectIsInstance=function(object)return object.kind==kind end}
    end
    types.Container.inventory=function(object)return object.inv end
    types.Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
        getEquipment=function(object)return object.weapon end,
        getStance=function()return 1 end,isDead=function()return false end,
        inventory=function(object)return object.inv end}
    h.types=types
    package.loaded['openmw.types']=types
    package.loaded['openmw.core']={contentFiles={list={'Tamriel_Data.esm'}},
        isWorldPaused=function()return h.paused==true end,
        sendGlobalEvent=function(name,data)
            h.events[#h.events+1]={name=name,data=data};h.order[#h.order+1]='local-attempt'
        end}
    package.loaded['openmw.interfaces']={Activation={
        addHandlerForObject=function(object,handler)h.objectHandlers[object.id]=handler end,
        addHandlerForType=function(_,handler)h.handlers[#h.handlers+1]=handler end}}
    function h:observer(item)
        if item.observer then return item.observer end
        package.loaded['openmw.self']=setmetatable({object=item},{__index=item})
        package.loaded[relayModule]=nil
        local runtime=require(relayModule)
        assert(type(runtime.engineHandlers.onInit)=='function'
            and type(runtime.engineHandlers.onLoad)=='function'
            and runtime.engineHandlers.onSave==nil,'the common ingredient relay only signals lifecycle readiness')
        item.observer=runtime
        return runtime
    end
    function h:relay(item,actor)
        self:observer(item).engineHandlers.onActivated(actor)
    end
    function h:ready(item,handler)
        self:observer(item).engineHandlers[handler or 'onInit']()
    end
    function h:flushReady(handler)
        local teleports=self.teleports;self.teleports={}
        for _,item in ipairs(teleports)do
            if not item.removed then
                if item.snapshotCount then item.count=item.snapshotCount;item.snapshotCount=nil end
                self:ready(item,handler)
            end
        end
        self:dispatch()
    end
    function h:dispatch()
        local events=self.events;self.events={}
        for _,event in ipairs(events)do
            assert(event.name=='RequiemMiningPickup' or event.name=='RequiemMiningRewardReady')
            self.runtime.eventHandlers[event.name](event.data)
        end
    end
    function h:object(recordId,count,kind)
        nextId=nextId+1
        local object={id='notice_object_'..nextId,recordId=recordId,count=count or 1,
            kind=kind or 'ingredient',owner={},position=vector(10),cell=cell,type=types.Ingredient}
        function object:isValid()return not self.removed end
        function object:remove()self.removed=true end
        function object:moveInto(target)
            self.parentContainer=target;target.inv.items[#target.inv.items+1]=self
        end
        function object:teleport(newCell,position)
            self.cell=newCell;self.position=position;h.order[#h.order+1]='teleport'
            if self.kind=='ingredient' then
                if h.deferCountSnapshot then self.snapshotCount=self.count;self.count=0 end
                h.teleports[#h.teleports+1]=self
            end
        end
        function object:activateBy(actor)
            h.pickups[#h.pickups+1]={item=self,actor=actor}
            local receivedBefore=#h:received()
            h:relay(self,actor)
            assert(#h:received()==receivedBefore,'local attempt cannot claim a native pickup')
            if self.recordId==h.rejectPickupId then
                h.order[#h.order+1]='native-rejected'
            elseif self.recordId==h.deletePickupId then
                self.count=0;h.order[#h.order+1]='native-deleted-without-gain'
            elseif h.mergeInto and self.recordId==h.mergeInto.recordId then
                h.mergeInto.count=h.mergeInto.count+self.count
                self.count=0;self.parentContainer=nil;h.order[#h.order+1]='native-merged'
            elseif h.nativeClone then
                local clone=h:object(self.recordId,self.count)
                clone:moveInto(actor);self.count=0;self.parentContainer=nil
                h.order[#h.order+1]='native-cloned'
            else self:moveInto(actor);h.order[#h.order+1]='native-moved' end
            h:dispatch()
        end
        function object:setScale(scale)self.scale=scale end
        if object.kind=='container' then object.inv=inventory() end
        h.objects[#h.objects+1]=object
        return object
    end
    function h:actor(kind)
        return {id=kind,kind=kind,position=vector(0),cell=cell,owner={},inv=inventory(),
            messages={},isValid=function()return true end,
            getBoundingBox=function()return {center=vector(0)}end,
            sendEvent=function(actor,name,data)
                actor.messages[#actor.messages+1]={name=name,data=data}
                h.order[#h.order+1]='global-notice'
            end}
    end
    h.player=h:actor('player');h.npc=h:actor('npc')
    h.weapon={kind='weapon',recordId="miner's pick",isValid=function()return true end}
    h.player.weapon=h.weapon
    package.loaded['openmw.world']={createObject=function(id,count)
        return h:object(id,count,'ingredient')
    end}
    package.loaded['scripts.Requiem.mining_global']=nil
    h.runtime=require('scripts.Requiem.mining_global')
    function h:vein()
        local vein=self:object('rock_ebony_03',1,'container')
        vein.owner={recordId='mining_owner',factionId='hlaalu',factionRank=2}
        self.runtime.engineHandlers.onObjectActive(vein)
        return vein
    end
    function h:hit(vein)
        self.sequence=self.sequence+1
        self.runtime.eventHandlers.RequiemMiningHit{actor=self.player,target=vein,
            weapon=self.weapon,position=vector(10),sequence=self.sequence}
        if not self.delayReady then self:flushReady() end
    end
    function h:reload(skipObserverLoad)
        local saved=self.runtime.engineHandlers.onSave()
        self.runtime.engineHandlers.onLoad(saved);self.runtime.engineHandlers.onUpdate()
        if not skipObserverLoad then
            for _,item in ipairs(self.objects)do
                if item.observer and not item.removed then self:ready(item,'onLoad') end
            end
            self:dispatch()
        end
        return saved
    end
    function h:received()
        local results={}
        for _,message in ipairs(self.player.messages)do
            assert(message.name=='RequiemMiningNotice')
            assert(message.data.key~='MiningProgress','ordinary accepted hits must not report progress')
            if message.data.key=='MiningReceived' then results[#results+1]=message.data end
        end
        return results
    end
    return h
end

local savedBonuses=cfg.bonuses
cfg.bonuses={enabled=false,byMaterial=savedBonuses.byMaterial}
local ok,err=pcall(function()
    -- Ordinary hits are silent; receipt uses native record name and issued count.
    local h=harness();local vein=h:vein()
    h:ready(vein.inv:getAll()[1]);h:dispatch()
    assert(#h.pickups==0 and #h.player.messages==0,'an inaccessible vein marker cannot request a reward')
    h:hit(vein);assert(#h.player.messages==0 and #h.pickups==0)
    h:hit(vein)
    local raw=h.pickups[1].item
    local received=h:received()
    assert(#received==1 and received[1].values.name=='Эбонит-сырец' and received[1].values.count==1)
    assert(raw.parentContainer==h.player)
    assert(raw.owner.recordId==vein.owner.recordId and raw.owner.factionId==vein.owner.factionId)
    -- Repeated native event, current save/load, drop/re-pickup cannot replay.
    h:relay(raw,h.player);h:dispatch();assert(#h:received()==1)
    h:reload();assert(#h:received()==1,'loading cannot issue a receipt')
    raw.parentContainer=nil;raw:activateBy(h.player)
    assert(#h:received()==1,'a completed mining reward cannot report drop/re-pickup')

    -- Teleport is queued: same-update native snapshots can still report count0.
    -- Capture the intended quantity, wait for observer readiness, and save it.
    h=harness();vein=h:vein();h.deferCountSnapshot=true;h.delayReady=true
    h:hit(vein);h:hit(vein)
    local pending
    for _,entry in pairs(h.runtime.engineHandlers.onSave().rewardNotices)do pending=entry end
    assert(pending and pending.item.count==0 and pending.count==1 and pending.name=='Эбонит-сырец')
    assert(pending.awaitingPickup and #h.pickups==0 and #h:received()==0,
        'automatic pickup must wait until the native observer has initialized')
    h:reload(true);assert(#h.pickups==0 and #h:received()==0)
    h:flushReady('onLoad');raw=h.pickups[1].item;received=h:received()
    assert(#h.pickups==1 and #received==1 and received[1].values.count==1)
    h:ready(raw,'onInit');h:dispatch();h:reload()
    assert(#h.pickups==1 and #h:received()==1,'readiness signals never reissue completed rewards')

    -- Menu pause between committing a hit and observer readiness cannot pick up
    -- the reward. Resume drains the readiness request exactly once.
    h=harness();vein=h:vein();h.delayReady=true
    h:hit(vein);h:hit(vein)
    h.paused=true;h:flushReady()
    for _,entry in pairs(h.runtime.engineHandlers.onSave().rewardNotices)do pending=entry end
    raw=pending.item
    assert(pending.awaitingPickup and #h.pickups==0 and #h:received()==0)
    h:ready(raw);h:dispatch();h.runtime.engineHandlers.onUpdate()
    assert(#h.pickups==0 and #h:received()==0,'a paused update cannot perform native pickup')
    h.paused=false;h.runtime.engineHandlers.onUpdate()
    assert(#h.pickups==1 and #h:received()==1)
    h:ready(raw);h:dispatch();h.runtime.engineHandlers.onUpdate()
    assert(#h.pickups==1 and #h:received()==1,'duplicate Ready/update cannot replay after resume')

    -- Saving during that pause discards only the transient queue. Native item
    -- onLoad readiness reconstructs its saved awaiting request, then resume.
    h=harness();vein=h:vein();h.delayReady=true
    h:hit(vein);h:hit(vein)
    h.paused=true;h:flushReady();h:reload()
    assert(#h.pickups==0 and #h:received()==0)
    h.runtime.engineHandlers.onUpdate();assert(#h.pickups==0)
    h.paused=false;h.runtime.engineHandlers.onUpdate()
    assert(#h.pickups==1 and #h:received()==1)
    h:reload();h.runtime.engineHandlers.onUpdate()
    assert(#h.pickups==1 and #h:received()==1,'paused pending save/load resumes once')

    -- Normal native creation of an inventory clone clears the source reference.
    h=harness();vein=h:vein();h.nativeClone=true
    h:hit(vein);h:hit(vein)
    raw=h.pickups[1].item;received=h:received()
    assert(raw.count==0 and h.player.inv:countOf(materials.rawEbony)==1 and #received==1)
    assert(received[1].values.count==1)

    -- Merging consumes the new source, preserving captured issued quantity/name.
    h=harness();vein=h:vein()
    local existing=h:object(materials.rawEbony,37);existing:moveInto(h.player)
    h.mergeInto=existing
    h:hit(vein);h:hit(vein)
    raw=h.pickups[1].item;received=h:received()
    assert(raw.count==0 and existing.count==38 and #received==1)
    assert(received[1].values.name=='Эбонит-сырец' and received[1].values.count==1,
        'report the new unit, not the final merged stack')
    h:relay(raw,h.player);h:dispatch();assert(#h:received()==1)
    h:reload();h:relay(raw,h.player);h:dispatch();assert(#h:received()==1)
    local dropped=h:object(materials.rawEbony,1);existing.count=existing.count-1
    dropped:activateBy(h.player);assert(#h:received()==1)

    -- Rejected native pickup stays pending through save/load, without a receipt.
    h=harness();vein=h:vein();h.rejectPickupId=materials.rawEbony
    h:hit(vein);h:hit(vein)
    raw=h.pickups[1].item
    assert(raw.count==1 and not raw.parentContainer and #h:received()==0)
    h:reload();h:relay(raw,h.player);h:dispatch();assert(#h:received()==0)
    assert(#h.pickups==1,'onLoad readiness cannot automatically retry a rejected native pickup')
    h.rejectPickupId=nil;raw:activateBy(h.player)
    assert(#h:received()==1,'later successful pickup reports the saved pending mined reward')
    h:reload();raw.parentContainer=nil;raw:activateBy(h.player)
    assert(#h:received()==1)

    -- No receipt for another actor, an unrelated ID, or a normal ingredient.
    h=harness();vein=h:vein();h.rejectPickupId=materials.rawEbony
    h:hit(vein);h:hit(vein);raw=h.pickups[1].item
    raw:moveInto(h.npc)
    h.runtime.eventHandlers.RequiemMiningPickup{actor=h.npc,itemId=raw.id,beforeCount=0}
    h.runtime.eventHandlers.RequiemMiningPickup{actor=h.player,itemId='unregistered',beforeCount=0}
    h.runtime.eventHandlers.RequiemMiningRewardReady{itemId='unregistered'}
    assert(#h.player.messages==0 and #h.npc.messages==0)
    h:relay(raw,h.npc);assert(#h.events==0,'only Player activation reaches global receipt authority')
    local ordinary=h:object('ordinary_ingredient',2);ordinary:activateBy(h.player)
    assert(#h:received()==0)

    -- Source deletion alone is insufficient evidence of an inventory gain.
    h=harness();vein=h:vein();h.deletePickupId=materials.rawEbony
    h:hit(vein);h:hit(vein)
    assert(h.pickups[1].item.count==0 and h.player.inv:countOf(materials.rawEbony)==0)
    assert(#h:received()==0,'receipt must confirm the exact reward reached player inventory')

    -- A raw/gem payout produces distinct receipts with native names and counts.
    cfg.bonuses={enabled=true,byMaterial={rawEbony={chance=1,
        items={{id='notice_gem',weight=1,count=2}}}}}
    h=harness();vein=h:vein()
    h:hit(vein);h:hit(vein);received=h:received()
    assert(#h.pickups==2 and #received==2)
    assert(received[1].values.name=='Эбонит-сырец' and received[1].values.count==1)
    assert(received[2].values.name=='Аметист' and received[2].values.count==2)
    for hit=3,12 do h:hit(vein) end
    assert(#h:received()==12 and h.runtime.engineHandlers.onSave().states[vein.id].exhausted)
    local exhaustedNotices=0
    for _,message in ipairs(h.player.messages)do
        if message.data.key=='MiningExhausted' then exhaustedNotices=exhaustedNotices+1 end
    end
    assert(exhaustedNotices==1)
end)
cfg.bonuses=savedBonuses
assert(ok,err)
print('mining notices: PASS (actual scripts, mocked native pickup; exact rewards, no progress/replay)')
