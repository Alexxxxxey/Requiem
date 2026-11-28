-- Reuse the actual owned-theft/witness/receipt model, including current saves.
REQUIEM_TEST_MUSEUM=function(f)
    local types,world,core,p=f.types,f.world,f.core,f.player
    local profiles=require('scripts.Requiem.museum_pickup_profiles')
    local sources=dofile('tools/fixtures/museum_pickup_scripts.lua')
    local inventory,actions={},{}
    local created,markerRecords=0,0
    local lastArtifact
    local failCreate,failInsert,failRemove=false,false,false
    local curator=f.object('torasa aram',types.NPC)
    local locals={pcthief=0}
    local localScript={recordId='museumscript',variables=locals}
    for _,kind in ipairs{'Weapon','Armor','Clothing'}do types[kind].records={}end
    types.Creature.records={rat={id='rat'}}
    types.Creature.createRecordDraft=function(row)return row end
    world.createRecord=function(draft)
        assert(draft.template==types.Creature.records.rat and not draft.isEssential and not draft.isRespawning)
        markerRecords=markerRecords+1
        local id='requiem-museum-marker:'..markerRecords
        types.Creature.records[id]={id=id};return {id=id}
    end
    core.getFormId=function(file,index)assert(file=='Tribunal.esm'and index==0x10f2);return 'museum-curator'end
    world.getObjectByFormId=function(id)assert(id=='museum-curator');return curator end
    world.mwscript.getLocalScript=function(actor)assert(actor==curator);return localScript end
    local originalInventory=types.Actor.inventory
    types.Actor.inventory=function(actor)
        local base=originalInventory(actor)
        base.findAll=function(_,id)
            local out={};for _,o in ipairs(inventory[id]or{})do if o.count>0 and o.parentContainer==p then out[#out+1]=o end end
            return out
        end
        return base
    end
    local function bagItem(id,kind,n)
        local o=f.object('incoming:'..created,types[kind]);o.recordId=id;o.count=n;o.data={};o.enabled=false
        function o:moveInto(actor)
            assert(actor==p)
            local n=self.count;local old=self.parentContainer
            if old==p then f.counts[id]=f.counts[id]-n end
            self.count=0
            actions[#actions+1]=function()
                if failInsert then return end
                self.count=n;self.parentContainer=p;self.enabled=true
                self.additions=(self.additions or 0)+1
                f.counts[id]=(f.counts[id]or 0)+n
                if not old then inventory[id]=inventory[id]or{};inventory[id][#inventory[id]+1]=self end
            end
        end
        function o:remove()
            if self.parentContainer==p then f.counts[id]=f.counts[id]-self.count end
            self.count=0
        end
        return o
    end
    local targets={}
    for id,plan in pairs(profiles.items)do
        core.mwscripts.records[plan.script]={text=assert(sources[plan.script])}
        types[plan.kind].records[plan.targetId]={id=plan.targetId};targets[plan.targetId]=plan
        locals[plan.variable]=2
    end
    world.createObject=function(id,n)
        assert(n==1 and targets[id],id)
        if failCreate then error('artifact factory unavailable')end
        created=created+1
        local plan=targets[id];lastArtifact=bagItem(id,plan.kind,n)
        lastArtifact.script=types[plan.kind].records[id].mwscript
        return lastArtifact
    end
    f.synchronized(function()
        local now=actions;actions={}
        for _,action in ipairs(now)do action()end
    end)
    local displays={}
    local function display(id)
        local plan=assert(profiles.items[id])
        local item=f.loose(id,types[plan.kind]);item.id='display:'..id..':'..(#displays+1);item.script=plan.script
        local remove=item.remove
        function item:remove(...)
            if failRemove then error('display removal unavailable')end
            return remove(self,...)
        end
        displays[#displays+1]=item
        return item,plan
    end
    -- Exercise the installed stock Activation dispatcher as well as our actual
    -- handler. Its standard MWScript/ActionTake action is a poison pill here.
    local activation=function(item)assert(f.handlers[item.type](item,p)==false)end
    local nativePath=os.getenv('REQUIEM_NATIVE_ACTIVATION')or'/Applications/OpenMW.app/Contents/Resources/resources/vfs/scripts/omw/activationhandlers.lua'
    local native=io.open(nativePath)
    if native then
        native:close()
        types.ESM4Book={};types.ESM4Door={}
        local host=setmetatable({},{__index=world})
        host.isWorldPaused=function()return false end
        host._runStandardActivationAction=function()error('native museum crime/Activate must not run')end
        local imports={['openmw.core']=core,['openmw.types']=types,['openmw.world']=host,
            ['openmw.async']={registerTimerCallback=function(_,fn)return fn end},
            ['openmw_aux.util']={callMultipleEventHandlers=function(groups,...)
                for _,handlers in pairs(groups)do for _,fn in ipairs(handlers)do if fn(...)==false then return true end end end
                return false
            end}}
        local chunk=assert(loadfile(nativePath));setfenv(chunk,setmetatable({require=function(id)return assert(imports[id],id)end},{__index=_G}))
        local stock=chunk()
        for _,kind in ipairs{'Weapon','Armor','Clothing'}do stock.interface.addHandlerForType(types[kind],f.handlers[types[kind]])end
        activation=function(item)stock.engineHandlers.onActivate(item,p)end
        print('PASS: installed stock Lua Activation dispatcher used; native museum Activate is a poison pill')
    end
    f.profile(true);f.seen(true)
    local total=0
    for id,plan in pairs(profiles.items)do
        total=total+1
        -- An existing legal artifact cannot acknowledge or pay for our lot.
        local old=bagItem(plan.targetId,plan.kind,4);old.parentContainer=p
        inventory[plan.targetId]={old};f.counts[plan.targetId]=4
        local before=f.counters();local item=display(id)
        activation(item);activation(item)
        assert(item.count==1 and locals[plan.variable]==2,'display removed before evidence/arrival')
        f.drain()
        assert(item.count==0 and locals[plan.variable]==3 and f.counts[plan.targetId]==5,id)
        assert(f.api.getStolenItems(p)[plan.targetId].owner==1 and not f.api.getStolenItems(p)[id],id)
        assert(f.counters().bounty==before.bounty+10 and f.counters().sounds==before.sounds+1)
        assert(old.count==4 and not old.data.soul,'preexisting legal artifact was consumed/marked')
        for _,o in ipairs(inventory[plan.targetId])do assert(not o.data.soul,'technical marker remained on a paid artifact')end
        -- Even an unseen removal sets the museum flag, but never a native fine.
        f.seen(false);locals[plan.variable]=2;item=display(id);activation(item);f.drain();f.seen(true)
        assert(item.count==0 and locals[plan.variable]==3 and f.counts[plan.targetId]==6)
        assert(f.counters().bounty==before.bounty+10 and f.api.getStolenItems(p)[plan.targetId].owner==2)
    end
    assert(total==33 and markerRecords==1)
    assert(locals.pcthief==0,'pickup applied Torasa\'s independent dialogue punishment')
    -- A legal exhibit still converts and updates its museum state, without
    -- manufacturing a claim or asking witnesses to identify a crime.
    local legalId='katana_goldbrand_unique_x';local legalPlan=profiles.items[legalId]
    local legal=display(legalId);legal.owner={};locals[legalPlan.variable]=2
    local legalBefore=f.counts[legalPlan.targetId];local fineBefore=f.counters().bounty
    activation(legal);f.drain()
    assert(legal.count==0 and locals[legalPlan.variable]==3 and f.counts[legalPlan.targetId]==legalBefore+1)
    assert(f.counters().bounty==fineBefore and f.api.getStolenItems(p)[legalPlan.targetId].owner==2)
    local id='ebony_bow_auriel_x';local plan=profiles.items[id]
    local function reset()locals[plan.variable]=2;return display(id)end
    local function deny(change,undo)
        local item=reset();local before=f.counters().bounty;local count=f.counts[plan.targetId]
        change(item);activation(item);f.drain();undo(item)
        assert(item.count==1 and locals[plan.variable]==2 and f.counters().bounty==before and f.counts[plan.targetId]==count)
    end
    deny(function()f.profile(false)end,function()f.profile(true)end)
    deny(function()failCreate=true end,function()failCreate=false end)
    deny(function()failInsert=true end,function()failInsert=false end)
    deny(function()failRemove=true end,function()failRemove=false end)
    local targetRecord=types[plan.kind].records[plan.targetId]
    deny(function()types[plan.kind].records[plan.targetId]=nil end,
        function()types[plan.kind].records[plan.targetId]=targetRecord end)
    deny(function()curator.invalid=true end,function()curator.invalid=nil end)
    deny(function()localScript.recordId='changed_quest' end,function()localScript.recordId='museumscript'end)
    targetRecord.mwscript='artifactQuest'
    local scripted=reset();local scriptedBefore=f.counts[plan.targetId]
    activation(scripted);f.drain()
    assert(scripted.count==0 and locals[plan.variable]==3 and f.counts[plan.targetId]==scriptedBefore+1)
    assert(lastArtifact.script=='artifactQuest'and lastArtifact.additions==1 and not lastArtifact.data.soul,
        'scripted target lost its script or received duplicate OnPCAdd insertion')
    targetRecord.mwscript=nil
    -- The real factory can enqueue before the display changes/gets disabled.
    local create=world.createObject
    -- A changed same-name script after authorization keeps the original
    -- display and cleans up only our distinct unpaid arrival.
    world.createObject=function(target,n)
        local o=create(target,n);local move=o.moveInto
        function o:moveInto(actor)
            move(self,actor);core.mwscripts.records[plan.script].text=sources[plan.script]..'\nActivate\n'
        end
        return o
    end
    local changed=reset();local changedBefore=f.counts[plan.targetId];local changedFine=f.counters().bounty
    activation(changed);f.drain()
    assert(changed.count==1 and locals[plan.variable]==2 and f.counts[plan.targetId]==changedBefore and f.counters().bounty==changedFine)
    core.mwscripts.records[plan.script].text=sources[plan.script]
    world.createObject=function(target,n)
        local o=create(target,n);local move=o.moveInto
        function o:moveInto(actor)move(self,actor);locals[plan.variable]=1 end
        return o
    end
    changed=reset();activation(changed);f.drain()
    assert(changed.count==1 and locals[plan.variable]==1 and f.counts[plan.targetId]==changedBefore
        and f.counters().bounty==changedFine,'replacement overwrote a newer museum quest state')
    world.createObject=function(target,n)
        local o=create(target,n);local move=o.moveInto
        function o:moveInto(actor)
            move(self,actor)
            for _,source in ipairs(displays)do if source.count==1 and source.recordId==id then source.enabled=false end end
        end
        return o
    end
    local item=reset();local before=f.counters().bounty;local count=f.counts[plan.targetId]
    activation(item);f.drain()
    assert(item.count==1 and locals[plan.variable]==2 and f.counts[plan.targetId]==count and f.counters().bounty==before)
    world.createObject=create
    -- Two separate copies of the same display cannot share an unpaid target
    -- lot. One conversion succeeds; the other remains available for retry.
    item=reset();local competing=display(id)
    activation(item);activation(competing);f.drain()
    assert(item.count==0 and competing.count==1 and f.counts[plan.targetId]==count+1 and f.counters().bounty==before+10)
    count=f.counts[plan.targetId];before=f.counters().bounty
    -- Current save between native insertion and receipt must finish exactly
    -- once. Uncommitted perception still cancels without creating a lot.
    item=reset();activation(item)
    local saved=f.global.engineHandlers.onSave();f.global.engineHandlers.onLoad(saved);f.drain()
    assert(item.count==1 and locals[plan.variable]==2 and f.counts[plan.targetId]==count)
    local loadAfterInsertion=true
    f.synchronized(function()
        local now=actions;actions={}
        for _,action in ipairs(now)do action()end
        if loadAfterInsertion and #now>0 then
            loadAfterInsertion=false
            local saved=f.global.engineHandlers.onSave();f.global.engineHandlers.onLoad(saved)
        end
    end)
    activation(item);f.drain()
    assert(item.count==0 and locals[plan.variable]==3 and f.counts[plan.targetId]==count+1 and f.counters().bounty==before+10)
    saved=f.global.engineHandlers.onSave();f.global.engineHandlers.onLoad(saved);f.drain()
    assert(f.counts[plan.targetId]==count+1 and f.counters().bounty==before+10)
    assert(markerRecords==1,'current save forgot the technical marker record')
    -- Successful removal may invalidate the exhibit handle. Its confirmed
    -- replacement receipt must still settle from the retained removal proof.
    item=reset();local remove=item.remove
    function item:remove(...)remove(self,...);self.invalid=true end
    count=f.counts[plan.targetId];before=f.counters().bounty
    activation(item);f.drain()
    assert(item.invalid and f.counts[plan.targetId]==count+1 and f.counters().bounty==before+10)
    assert(locals[plan.variable]==3 and not lastArtifact.data.soul)
    print('PASS:33 museum replacements through actual witness/pickup/receipt owners; legal/seen/unseen flags, preserved legal copies, competing targets, changed-source/failed/disabled rollback and current-save continuation; no native crime or dialogue punishment')
end
dofile('tools/test_owned_theft.lua')
