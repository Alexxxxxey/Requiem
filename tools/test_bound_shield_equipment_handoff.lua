-- Real Bound LOCAL/GLOBAL lifecycle plus the shared equipment owner. Reuse the
-- current-save fixture's native event queue and deferred equipment boundary.
local report=print
local f=assert(io.open('tools/test_bound_scroll_save.lua'))
local source=f:read('*a');f:close()
local prefix=assert(source:match('^(.-)%-%- A Bound Shield can be cast'))
local harness=assert(loadstring(prefix..'\nreturn harness'))()
local function copy(value)
    local result={};for key,item in pairs(value)do result[key]=item end;return result
end

local function scenario(npc, itemSource, stage, retry, reload, changedAmmo, action)
    local h=harness('weapon',npc)
    local types=package.loaded['openmw.types']
    local Actor,Weapon,Armor=types.Actor,types.Weapon,types.Armor
    local actor=package.loaded['openmw.self']
    types.Player.objectIsInstance=function(obj)return obj.type==types.Player end
    Weapon.TYPE.MarksmanBow=9
    Weapon.TYPE.MarksmanCrossbow=10
    Weapon.objectIsInstance=function(obj)return obj and obj.weapon==true end
    Armor.objectIsInstance=function(obj)return obj and obj.shield==true end
    local original=h.equipment[h.slot.CarriedRight]
    original.weapon=true;original.parentContainer=actor
    if itemSource then
        original.recordId='demon longbow'
        h.records[original.recordId]={id=original.recordId,type=9,enchant='bound longbow_en'}
    end
    local previousAmmo=h.equipment[h.slot.Ammunition]
    previousAmmo.parentContainer=actor
    h.equipment[h.slot.CarriedLeft]=nil
    local unrelated=copy(h.equipment)
    unrelated[h.slot.CarriedRight]=nil;unrelated[h.slot.Ammunition]=nil
    local I=package.loaded['openmw.interfaces']
    package.loaded['openmw.core'].isWorldPaused=function()return false end
    package.loaded['scripts.Requiem.daedra_equipment_rules']={isCursed=function()return false end}
    package.loaded['scripts.Requiem.elemental_hit_delivery']={apply=function()error('unexpected curse damage')end}
    local nativeSet=Actor.setEquipment
    Actor.setEquipment=function(self,equipment)
        if h.failSet then h.failures=(h.failures or 0)+1;error('rejected deferred equipment request')end
        return nativeSet(self,equipment)
    end
    local owner
    local function loadOwner(saved)
        I.RequiemBoundWeapons=h.localApi.interface
        owner=dofile('scripts/Requiem/equipment_compatibility.lua')
        if saved then owner.engineHandlers.onLoad(saved)end
    end
    local function current()return h.localApi.engineHandlers.onSave().current end
    local function activeCount()
        local count=0;for _ in pairs(h.active)do count=count+1 end;return count
    end
    local function loadBoth()
        local saved=owner.engineHandlers.onSave()
        h.reload() -- engine applies pending equipment before saving
        loadOwner(saved)
    end
    h.initialize();loadOwner();owner.engineHandlers.onUpdate(.01)
    h.marker(itemSource and 'requiem_demon_longbow_binding' or nil)
    h.tick(.25);h.batch();h.batch()
    local bound=current()
    assert(bound and bound.item and bound.ammo)
    bound.item.weapon=true
    h.records[bound.item.recordId].type=9
    if itemSource then assert(bound.restoreEquipment[h.slot.CarriedRight]==original)end
    owner.engineHandlers.onUpdate(.01)
    if stage~='pending' then h.tick(.01)end
    if stage=='settled' then h.tick(.4);h.tick(.1)end
    if stage=='pending' then assert(current().equipRemaining)
    elseif stage=='guard' then assert(h.localApi.engineHandlers.onSave().weaponStanceGuard>0)
    else assert(h.localApi.engineHandlers.onSave().weaponStanceGuard==0)end

    -- The new shield is chosen while the native right/ammo slots still contain
    -- the bound instances. A failed submission must not cancel their lifecycle.
    local shield=h.object('chosen-shield');shield.shield=true
    h.equipment[h.slot.CarriedLeft]=shield
    local writes=h.equipmentWrites
    if retry then
        h.failSet=true;owner.engineHandlers.onUpdate(.01)
        assert(h.failures==1 and h.equipmentWrites==writes)
        assert(current() and not current().equipmentDisplaced and #h.active==1)
        assert(bound.item:isValid() and bound.ammo:isValid())
        h.failSet=false
        if reload then loadBoth()end
    end
    local chosenAmmo
    if changedAmmo then
        chosenAmmo=h.object('later-chosen-ammunition')
        h.equipment[h.slot.Ammunition]=chosenAmmo
    end
    local expectedAmmo=chosenAmmo or (itemSource and previousAmmo or nil)
    owner.engineHandlers.onUpdate(.01)
    assert(h.equipmentWrites==writes+1, 'displacement must compose one native equipment request')
    assert(current() and current().equipmentDisplaced, 'successful replacement did not stop the Bound guard')
    assert(h.pendingEquipment[h.slot.CarriedLeft]==shield and h.pendingEquipment[h.slot.CarriedRight]==nil)
    assert(h.pendingEquipment[h.slot.Ammunition]==expectedAmmo, 'owned ammo was not composed into the replacement')
    if action=='cancel' then
        h.equipment[h.slot.CarriedLeft]=nil
        h.localApi.engineHandlers.onUpdate(.01)
        owner.engineHandlers.onUpdate(.01)
        assert(current() and not current().equipmentDisplaced, 'cancelled shield choice locked the Bound lifecycle')
        assert(h.pendingEquipment[h.slot.CarriedRight]==bound.item
            and h.pendingEquipment[h.slot.Ammunition]==bound.ammo
            and h.pendingEquipment[h.slot.CarriedLeft]==nil, 'cancellation failed to supersede the pending removal')
        h.flushEquipment()
        if reload then loadBoth()end
        h.tick(.4);h.tick(.1);h.stance=0;h.tick(.1);h.assertCleanup(bound);h.batch()
        assert(current()==nil and #h.active==0, 'cancelled displacement disabled normal sheath cleanup')
        assert(h.equipment[h.slot.CarriedRight]==(itemSource and original or nil))
        assert(h.equipment[h.slot.Ammunition]==(itemSource and previousAmmo or nil))
        assert(h.equipment[h.slot.CarriedLeft]==nil)
        return
    elseif action=='expire' then h.active={}
    elseif action=='recast' then h.marker('requiem_conj_bound_heavy_crossbow','next-marker')end
    -- Another update before native apply must keep the same ammo projection,
    -- without a second write or the Bound retry restoring the old weapon.
    h.localApi.engineHandlers.onUpdate(.06)
    owner.engineHandlers.onUpdate(.01)
    assert(h.equipmentWrites==writes+1 and current().equipmentDisplaced)
    assert(h.pendingEquipment[h.slot.Ammunition]==expectedAmmo)
    if reload then
        loadBoth()
        assert(current() and current().equipmentDisplaced)
    else h.flushEquipment()end
    assert(h.equipment[h.slot.CarriedRight]==nil and h.equipment[h.slot.CarriedLeft]==shield)
    assert(h.equipment[h.slot.Ammunition]==expectedAmmo)
    h.tick(.1) -- actual native displacement confirms and ends this marker
    assert(current()==nil and activeCount()==(action=='recast' and 1 or 0), 'confirmed displacement retained the Bound lifecycle')
    h.assertCleanup(bound) -- real GLOBAL deletes only owned weapon/ammunition
    h.batch()
    if action=='recast' then
        h.tick(.25)
        assert(current() and current().pending and not current().restoreEquipment,
            'queued recast did not resume independently after displacement')
        assert(h.equipment[h.slot.CarriedRight]==nil and h.equipment[h.slot.CarriedLeft]==shield,
            'recast cleanup restored the original bow over the shield')
        h.active={};h.tick(.25)
        for _=1,4 do h.batch()end
        assert(current()==nil)
    end
    if reload then loadBoth()end
    for _=1,4 do
        h.tick(.1);owner.engineHandlers.onUpdate(.1);h.flushEquipment();h.batch()
        assert(current()==nil and #h.active==0, 'load replayed a displaced Bound cast')
        assert(h.equipment[h.slot.CarriedRight]==nil, 'cleanup restored the displaced 2H/source bow')
        assert(h.equipment[h.slot.CarriedLeft]==shield and shield:isValid())
        assert(h.equipment[h.slot.Ammunition]==expectedAmmo, 'cleanup overwrote unrelated/restored ammunition')
    end
    for slot,item in pairs(unrelated)do
        assert(h.equipment[slot]==item, 'displacement lost unrelated equipment')
    end
    assert(original:isValid() and previousAmmo:isValid() and #h.messages==0)
end

local count=0
for _,npc in ipairs({false,true})do
    for _,itemSource in ipairs({false,true})do
        for _,stage in ipairs({'pending','guard','settled'})do
            for _,retry in ipairs({false,true})do
                for _,reload in ipairs({false,true})do
                    scenario(npc,itemSource,stage,retry,reload,false);count=count+1
                end
            end
        end
        scenario(npc,itemSource,'guard',true,true,true);count=count+1
        for _,stage in ipairs({'pending','guard'})do
            scenario(npc,itemSource,stage,false,true,false,'cancel');count=count+1
        end
        for _,action in ipairs({'expire','recast'})do
            scenario(npc,itemSource,'guard',false,true,false,action);count=count+1
        end
    end
end
report('PASS: '..count..' actual Bound LOCAL/GLOBAL + equipment-owner shield handoffs; PLAYER/NPC, ordinary/Demon Bow, pending/guard/settled, failure/retry, deferred ammo composition, current save and unrelated gear')
