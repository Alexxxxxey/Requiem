-- Both Requiem owners with deferred native equipment and the real sheath gate.
local function fixture()
    local h = {time=0, items={}, uses={}, events={}, requests={}, draws=0, stance=1}
    local player = {id='player'}
    player.object = player
    local W = {TYPE={LongBladeOneHand=1, MarksmanBow=2, Arrow=3, Bolt=4}}
    W.record=function(item) return {type=item.kind} end
    W.objectIsInstance=function(item) return item ~= nil and item.kind ~= nil end
    local A = {STANCE={Nothing=0, Weapon=1, Spell=2}, EQUIPMENT_SLOT={CarriedRight=1}}
    function h.item(id, record, kind, count)
        local item = {id=id, recordId=record, kind=kind, count=count or 1, parentContainer=player,
            isValid=function() return true end}
        h.items[#h.items+1] = item
        return item
    end
    h.a=h.item('a','iron sword',1)
    h.b=h.item('b','devil longbow',2)
    h.c=h.item('c','iron sword',1)
    h.held=h.a
    function A.inventory()
        return {findAll=function(_,record)
            local items = {}
            for _, item in ipairs(h.items) do
                if item.recordId==record and item.count>0 and item.parentContainer==player then items[#items+1]=item end
            end
            return items
        end}
    end
    function A.getEquipment(_,slot)
        if slot then return h.held end
        return {[1]=h.held,[2]=h.ammo}
    end
    function A.setEquipment(_,eq)
        assert(eq[2]==h.ammo,'restore overwrote another slot')
        h.restore=eq[1]
    end
    A.getStance=function() return h.stance end
    function A.setStance(_,value)
        if value==1 then h.draws=h.draws+1 end
        h.stance=value
    end
    local interfaces={
        ItemUsage={addHandlerForType=function(_,cb) h.use=cb end},
        AnimationController={addPlayBlendedAnimationHandler=function(cb) h.play=cb end,
            addAnimationEndedHandler=function(cb) h.ended=cb end,
            addTextKeyHandler=function(_,cb) h.key=cb end},
    }
    function player:sendEvent(name,data) h.requests[#h.requests+1]=data end
    package.loaded['openmw.types']={Actor=A,Weapon=W,Player={objectIsInstance=function(a) return a==player end}}
    package.loaded['openmw.interfaces']=interfaces
    package.loaded['openmw.self']=player
    package.loaded['openmw.core']={
        getSimulationTime=function() return h.time end,
        sendGlobalEvent=function(name,data) h.events[#h.events+1]={name,data} end,
    }
    package.loaded['openmw.animation']={
        getSpeed=function() return 1 end,
        getTextKeyTime=function(_,key) return key:match('unequip start$') and 1 or 2 end,
        getCurrentTime=function(_,group) return group==h.group and h.stamp end,
        isPlaying=function(_,group) return group==h.group and h.stamp~=nil end,
    }
    package.loaded['scripts.Requiem.equipment_stacks']=nil
    package.loaded['scripts.Requiem.security_tool_holster']=nil
    h.global=dofile('scripts/Requiem/weapon_swap_global.lua')
    h.localOwner=dofile('scripts/Requiem/weapon_swap_sheath.lua')
    h.localOwner.engineHandlers.onInit()
    function h.click(item)
        return h.use(item,player,{force=false})
    end
    function h.receive()
        for _,data in ipairs(h.requests) do h.localOwner.eventHandlers.RequiemWeaponSwapRequest(data) end
        h.requests={}
    end
    function h.flush()
        for _,event in ipairs(h.events) do
            local name,data=unpack(event)
            local cb=h.global.eventHandlers[name]
            if cb(data)~=false and name=='UseItem' then
                if h.use(data.object,player,{force=data.force})~=false and not h.veto then
                    assert(h.stance==0,'native equip occurred while drawn')
                    h.uses[#h.uses+1]=data.object
                    h.held=data.object
                end
            end
        end
        h.events={}
    end
    function h.tick(dt)
        h.time=h.time+dt
        h.localOwner.engineHandlers.onUpdate(dt)
        if h.restore then h.held,h.restore=h.restore,nil end
    end
    function h.startClip(group)
        h.group,h.stamp=group,1
        h.play(group,{startKey='unequip start',stopKey='unequip stop'})
        h.tick(.01)
    end
    function h.stopClip()
        h.key(h.group,'unequip stop')
        h.stamp=nil
        h.tick(.01)
    end
    function h.saveLoad()
        local global, owner=h.global.engineHandlers,h.localOwner.engineHandlers
        local gs,ls=global.onSave(),owner.onSave()
        global.onLoad(gs); owner.onLoad(ls)
    end
    return h
end

-- A paused inventory or several simulation frames in Nothing stance do not
-- complete the old clip. Keep the latest choice, including an identical record.
do
    local h=fixture()
    assert(h.click(h.a)==nil)
    assert(h.click(h.item('arrow','arrows',3))==nil)
    assert(h.click(h.b)==false)
    h.receive()
    assert(h.stance==0 and h.held==h.a)
    h.tick(0); h.tick(.7)
    assert(#h.events==0 and #h.uses==0)
    h.startClip('weapononehand')
    h.stamp=1.6; h.tick(.8)
    assert(h.click(h.c)==false)
    h.receive(); h.saveLoad()
    h.key('bowandarrow','unequip stop'); h.tick(.2)
    assert(#h.events==0 and h.held==h.a)
    h.stopClip(); h.flush()
    assert(#h.uses==1 and h.held==h.c and h.draws==0)
    h.tick(.01); assert(h.draws==1 and h.stance==1)
    h.tick(.01); h.flush()
    h.stance=0
    assert(h.click(h.b)==nil,'a sheathed selection must retain native behavior')
end

-- Even a long holster keeps its original weapon while its clock advances.
-- Losing an arm lane halfway through cannot authorize equip on its own.
do
    local h=fixture()
    h.click(h.b); h.receive(); h.startClip('weapononehand')
    for i=1,10 do
        h.stamp=1+i*.08; h.tick(.6)
        assert(h.held==h.a and #h.events==0)
    end
    h.stamp=nil; h.ended('weapononehand',{stopKey='unequip stop',completion=.8})
    h.tick(.1); assert(#h.events==0)
    h.ended('weapononehand',{stopKey='unequip stop',completion=1})
    h.tick(.01); h.flush(); h.tick(.01)
    assert(h.held==h.b and h.draws==1)
end

-- Retarget after the old stop key but before delivery of the queued UseItem.
do
    local h=fixture()
    h.click(h.b); h.receive(); h.startClip('weapononehand'); h.stopClip()
    assert(h.click(h.c)==false)
    h.flush(); assert(#h.uses==0,'stale queued equip beat the newer selection')
    h.receive(); h.tick(.01); h.flush(); h.tick(.01)
    assert(h.held==h.c and #h.uses==1 and h.draws==1)
end

-- Direct slot change (script/native quick key). Restoring the sword merges the
-- exact selected bow into its stack. OpenMW splits one out again on final equip.
do
    local h=fixture()
    local stack=h.item('stack','devil longbow',2,3)
    h.held=h.b; h.ammo='iron arrows'
    h.tick(.01)
    assert(h.held==h.a and h.stance==1,'restore must settle before asking for the old clip')
    h.b.count,stack.count=0,4
    h.tick(.01); h.startClip('weapononehand')
    h.stamp=1.9; h.tick(.7)
    assert(h.held==h.a and #h.events==0)
    h.stopClip(); h.flush()
    assert(h.uses[1]==stack,'stale handle was submitted instead of the proven survivor')
    stack.count=3
    h.held=h.item('split','devil longbow',2)
    h.tick(.01)
    assert(h.draws==1,'new instance split from the selected stack was not drawn')
end

-- A shortcut can change stance and slot in one write. Observe the already
-- running holster without drawing the old weapon again to restart it.
do
    local h=fixture()
    h.held,h.stance=h.b,0
    h.tick(.01); h.tick(.01)
    h.startClip('weapononehand'); h.stamp=1.5; h.tick(.6)
    assert(h.held==h.a and h.draws==0 and #h.uses==0)
    h.stopClip(); h.flush(); h.tick(.01)
    assert(h.held==h.b and h.draws==1)
end

-- No copy substitution when a selection leaves the inventory, or the native
-- ItemUsage handler rejects it. A denied use also cannot start an equip loop.
for _,denied in ipairs({'removed','veto'}) do
    local h=fixture()
    h.item('lookalike','devil longbow',2)
    h.click(h.b); h.receive(); h.startClip('weapononehand')
    if denied=='removed' then h.b.parentContainer=nil else h.veto=true end
    h.stopClip(); h.flush()
    for _=1,50 do h.tick(.1); h.flush() end
    assert(h.held==h.a and #h.uses==0 and not h.localOwner.engineHandlers.onSave())
    h.stance=0
    assert(h.click(h.c)==nil,'global request remained stuck after abort')
end
print('PASS weapon swap: native use, stow clock and stop key, retarget, exact copies, direct equip, restack/split, veto, load')
