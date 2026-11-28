-- Current-version Bound gear persistence using the real local/global modules.
-- OpenMW saves all queued local/global event batches and applies delayed
-- equipment changes before saving. Model those engine guarantees explicitly.
local report = print
local function copy(value)
    if type(value) ~= 'table' or value.__object then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end
local pieces = {
    helm='Helmet', cuirass='Cuirass', greaves='Greaves', boots='Boots',
    leftPauldron='LeftPauldron', rightPauldron='RightPauldron',
    leftGauntlet='LeftGauntlet', rightGauntlet='RightGauntlet',
}
local definitions = {
    weapon={ file='bound_weapons', prefix='RequiemBoundWeapon',
        spell='requiem_conj_bound_heavy_bow', nextSpell='requiem_conj_bound_heavy_crossbow' },
    armor={ file='bound_armor', prefix='RequiemBoundArmor', spell='requiem_conj_bound_armor' },
    shield={ file='bound_shield', prefix='RequiemBoundShield', spell='requiem_conj_bound_shield' },
}

local function harness(kind, npc)
    local def = definitions[kind]
    local h = { events={}, equipment={}, pendingEquipment=nil, active={}, messages={}, time=10,
        objects={}, records={}, created=0, equipmentWrites=0, stanceWrites=0,
        perks=true, markerRemovals=0, stance=1 }
    local SLOT = { CarriedRight=1, Ammunition=2, CarriedLeft=3, Helmet=4,
        Cuirass=5, Greaves=6, Boots=7, LeftPauldron=8, RightPauldron=9,
        LeftGauntlet=10, RightGauntlet=11, Robe=12 }
    h.slot = SLOT
    local function object(id, count)
        local obj = { __object=true, id=id, recordId=id, count=count or 1, valid=true }
        function obj:isValid() return self.valid end
        function obj:moveInto(inv) self.inventory=inv end
        function obj:remove(n)
            self.count = math.max(0, self.count-(n or self.count))
            if self.count == 0 then
                self.valid=false
                for slot, equipped in pairs(h.equipment) do
                    if equipped == self then h.equipment[slot]=nil end
                end
            end
        end
        return obj
    end
    h.object = object
    h.previous = {}
    for key, slot in pairs(SLOT) do
        h.previous[slot]=object('previous-'..key)
        h.equipment[slot]=h.previous[slot]
    end
    h.oldEquipment = copy(h.equipment)
    local inv
    inv = { getAll=function()
        local result={}
        for _, obj in ipairs(h.objects) do
            if obj.valid and obj.count>0 and obj.inventory==inv then result[#result+1]=obj end
        end
        return result
    end }
    local Player, NPC = {}, {}
    local actor = object(npc and 'npc' or 'player')
    actor.type = npc and NPC or Player
    function actor:sendEvent(name, data) h.events[#h.events+1]={destination='local',name=name,data=data} end
    local activeMeta = { __index={ remove=function(_, id)
        for index, marker in pairs(h.active) do
            if marker.activeSpellId == id then h.active[index]=nil; h.markerRemovals=h.markerRemovals+1 end
        end
    end } }
    local Actor = {
        EQUIPMENT_SLOT=SLOT, STANCE={ Weapon=1 },
        inventory=function() return inv end,
        activeSpells=function() return setmetatable(h.active, activeMeta) end,
        getEquipment=function(_, slot)
            if slot then return h.equipment[slot] end
            return copy(h.equipment)
        end,
        setEquipment=function(_, equipment)
            h.equipmentWrites=h.equipmentWrites+1
            h.pendingEquipment=copy(equipment)
        end,
        hasEquipped=function(_, item)
            if h.staleEquipped==item then return true end
            for _, equipped in pairs(h.equipment) do if equipped == item then return true end end
            return false
        end,
        getStance=function() return h.stance end,
        setStance=function(_, stance) h.stanceWrites=h.stanceWrites+1;h.stance=stance end,
    }
    local function record(id)
        if type(id) == 'table' then id=id.recordId end
        return h.records[id] or { id=id, type=1, enchant='' }
    end
    local function draft(data) return copy(data) end
    package.loaded['openmw.types'] = {
        Actor=Actor, Player=Player, NPC=NPC, Item={itemData=function() return {} end},
        Weapon={ records=setmetatable({}, {__index=function(_,id) return record(id) end}),
            record=record, createRecordDraft=draft, objectIsInstance=function() return true end,
            TYPE={ ShortBladeOneHand=1, LongBladeOneHand=2, AxeOneHand=3, BluntOneHand=4 } },
        Armor={ record=record, createRecordDraft=draft },
        Clothing={ TYPE={Robe=4}, record=record,
            objectIsInstance=function(item) return item and item.clothing==true end },
    }
    package.loaded['openmw.self'] = actor
    local storageSections={}
    package.loaded['openmw.storage']={globalSection=function(name)
        storageSections[name]=storageSections[name] or {}
        local data=storageSections[name]
        return {get=function(_,key)return data[key]end,getCopy=function(_,key)return copy(data[key])end,
            set=function(_,key,value)data[key]=copy(value)end}
    end}
    package.loaded['openmw.interfaces'] = { RequiemPerks={isActive=function() return h.perks end} }
    package.loaded['openmw.ui'] = { showMessage=function(message) h.messages[#h.messages+1]=message end }
    local enchantments = { records={}, createRecordDraft=draft }
    package.loaded['openmw.core'] = {
        getSimulationTime=function() return h.time end,
        l10n=function() return function(key) return key end end,
        magic={ RANGE={Self=0,Touch=1}, ENCHANTMENT_TYPE={CastOnStrike=1,ConstantEffect=2,CastOnUse=3},
            enchantments=enchantments },
        sendGlobalEvent=function(name,data)
            h.events[#h.events+1]={destination='global',name=name,data=data}
        end,
    }
    package.loaded['openmw.world'] = {
        createRecord=function(data)
            local id='runtime-record-'..tostring(h.recordSerial or 0)
            h.recordSerial=(h.recordSerial or 0)+1
            local value=copy(data);value.id=id;h.records[id]=value
            enchantments.records[id]=value
            return value
        end,
        createObject=function(id,count)
            h.created=h.created+1
            local obj=object('object-'..h.created,count);obj.recordId=id
            h.objects[#h.objects+1]=obj
            return obj
        end,
    }
    package.loaded['scripts.Requiem.debug_log'] = { print=function() end, enabled=function() return false end }
    local function loadModules()
        package.loaded['scripts.Requiem.equipment_compatibility_rules']=nil
        h.localApi=dofile('scripts/Requiem/'..def.file..'.lua')
        h.globalApi=dofile('scripts/Requiem/'..def.file..'_global.lua')
    end
    loadModules()
    function h.flushEquipment()
        if h.pendingEquipment then
            if not h.blockEquipment then h.equipment=h.pendingEquipment end
            h.pendingEquipment=nil
        end
    end
    function h.batch()
        local pending=h.events;h.events={}
        for _, event in ipairs(pending) do
            local api=event.destination == 'global' and h.globalApi or h.localApi
            local handler=api.eventHandlers[event.name]
            if handler then handler(event.data) end
        end
        h.flushEquipment()
    end
    function h.tick(dt)
        h.time=h.time+dt
        h.localApi.engineHandlers.onUpdate(dt)
        h.flushEquipment()
    end
    function h.reload()
        -- Native applyDelayedActions runs before save; references and native
        -- ActiveSpells/events survive, Lua closures are replaced.
        h.flushEquipment()
        local saved=copy(h.localApi.engineHandlers.onSave())
        local globalSaved=copy(h.globalApi.engineHandlers.onSave())
        local queue=copy(h.events)
        local queuedCount=#queue
        local before={created=h.created,writes=h.equipmentWrites,draws=h.stanceWrites,
            records=h.recordSerial,removals=h.markerRemovals}
        loadModules()
        h.events=queue
        h.globalApi.engineHandlers.onLoad(globalSaved)
        h.localApi.engineHandlers.onLoad(saved)
        assert(h.created==before.created and h.equipmentWrites==before.writes
            and h.stanceWrites==before.draws and h.recordSerial==before.records
            and h.markerRemovals==before.removals, 'onLoad must only restore state')
        assert(#h.events==queuedCount, 'onLoad added events')
        return saved
    end
    function h.marker(spell, id)
        local marker={id=spell or def.spell,activeSpellId=id or 'native-marker',remainingTime=37}
        h.active[#h.active+1]=marker
        return marker
    end
    function h.initialize()
        h.localApi.engineHandlers.onInit()
        h.batch() -- purge -> queued Purged
        h.batch() -- Purged -> initialized, no marker yet
        assert(h.localApi.engineHandlers.onSave().initialized)
    end
    function h.start()
        h.initialize();h.marker();h.tick(.25)
        assert(h.localApi.engineHandlers.onSave().current.pending)
        h.batch() -- actual GLOBAL create -> queued Created
        h.batch() -- actual local Created -> deferred equipment
        h.tick(.01) -- weapon confirmation; armor/shield settling retained
        h.tick(.4) -- finish weapon guard / armor/shield grace
        h.tick(.11)
        return h.localApi.engineHandlers.onSave().current
    end
    function h.assertCleanup(current)
        h.batch() -- actual GLOBAL cleanup removes owned objects
        if kind=='armor' then
            for _, obj in pairs(current.items) do assert(not obj:isValid(), 'armor leaked') end
        else
            assert(not current.item:isValid(), kind..' leaked')
            if current.ammo then assert(not current.ammo:isValid(), 'bound ammo leaked') end
        end
        assert(not h.localApi.engineHandlers.onSave().current)
    end
    return h,def
end

-- A Bound Shield can be cast with an empty right hand or any weapon type.
-- Its normal marker/equipment lifecycle remains responsible for the shield;
-- the shared equipment owner reconciles two-handed conflicts after creation.
for _, weaponType in ipairs({false,1,2,5,9,12}) do
    local h=harness('shield')
    if weaponType then
        local weapon=h.object('right-weapon-'..weaponType)
        h.records[weapon.recordId]={id=weapon.recordId,type=weaponType}
        h.equipment[h.slot.CarriedRight]=weapon
    else
        h.equipment[h.slot.CarriedRight]=nil
    end
    local right=h.equipment[h.slot.CarriedRight]
    assert(h.localApi.interface.canCast(true), 'Bound Shield still rejects the right-hand equipment')
    assert(#h.messages==0, 'Bound Shield showed an equipment prohibition')
    local current=h.start()
    assert(h.equipment[h.slot.CarriedLeft]==current.item and current.item:isValid())
    assert(h.equipment[h.slot.CarriedRight]==right, 'Bound Shield modified unrelated equipment before reconciliation')
    h.active={};h.tick(.3);h.assertCleanup(current)
    assert(h.equipment[h.slot.CarriedLeft]==h.oldEquipment[h.slot.CarriedLeft])
    assert(h.equipment[h.slot.CarriedRight]==right and #h.messages==0)
end

for _, kind in ipairs({'weapon','armor','shield'}) do
    -- A save before initial Purged reply resumes the native queue, not a new purge.
    local h,def=harness(kind)
    h.localApi.engineHandlers.onInit()
    h.reload();h.tick(.3)
    assert(not h.localApi.engineHandlers.onSave().initialized and #h.events==1)
    h.batch();h.reload();h.batch()
    assert(h.localApi.engineHandlers.onSave().initialized and #h.events==0)

    -- Both pending boundaries preserve the same request/token and finish once.
    for _, beforeCreated in ipairs({false,true}) do
        h,def=harness(kind);h.initialize()
        local marker=h.marker();h.tick(.25)
        local initial=h.localApi.engineHandlers.onSave()
        if beforeCreated then h.batch() end
        local created=h.created
        h.perks=false
        local saved=h.reload()
        assert(saved.current.pending and saved.current.token==initial.current.token)
        assert(saved.serial==initial.serial and saved.seen[marker.activeSpellId])
        h.tick(.25)
        assert(h.created==created and #h.events==1, 'pending request was replayed')
        if not beforeCreated then h.batch() end
        h.batch();h.tick(.01)
        local state=h.localApi.engineHandlers.onSave()
        assert(state.current and not state.current.pending)
        assert(h.created==(kind=='armor' and 8 or kind=='weapon' and 2 or 1))
        assert(marker.remainingTime==37 and h.markerRemovals==0)
        if kind=='weapon' then
            assert(state.current.traits.mysticMaelstrom and state.current.traits.mysticDisruption)
            assert(state.current.ammo and h.equipment[h.slot.Ammunition]==state.current.ammo)
        else
            assert(state.current.mysticMaelstrom and state.current.mysticBanishment)
        end
    end

    -- Equipped refs, frozen traits, previous slots and timers survive current load.
    h,def=harness(kind)
    local current=h.start()
    if kind=='weapon' then current.ammo.count=current.ammo.count-7 end
    h.tick(.045)
    h.active[1].remainingTime=9.5
    h.perks=false
    local created=h.created
    local saved=h.reload()
    local restored=h.localApi.engineHandlers.onSave()
    assert(saved.serial==restored.serial and saved.scanElapsed==restored.scanElapsed)
    assert(saved.current.token==restored.current.token and restored.seen['native-marker'])
    if kind=='weapon' then
        assert(restored.weaponStanceGuard==saved.weaponStanceGuard
            and restored.lifecycleElapsed==saved.lifecycleElapsed)
        assert(restored.current.item==current.item and restored.current.ammo==current.ammo)
        assert(h.localApi.interface.isBoundWeapon(current.item))
        assert(h.localApi.interface.getTraitsForItem(current.item).mysticDisruption)
    else
        assert(restored.equipmentCheckElapsed==saved.equipmentCheckElapsed
            and restored.current.equippedAt==saved.current.equippedAt)
        if kind=='armor' then
            assert(h.localApi.interface.isBoundArmorItem(current.items.helm))
            assert(restored.current.previous.helm==h.oldEquipment[h.slot.Helmet])
        else
            assert(h.localApi.interface.isBoundShieldItem(current.item))
            assert(restored.current.previous==h.oldEquipment[h.slot.CarriedLeft])
        end
    end
    h.tick(.3)
    assert(h.created==created and h.active[1].remainingTime==9.5 and #h.events==0)
    h.active={};h.tick(.3)
    h.assertCleanup(current)
    assert(h.equipment[h.slot.CarriedRight]==h.oldEquipment[h.slot.CarriedRight] or kind=='weapon')
    if kind=='armor' then
        for _, slotName in pairs(pieces) do assert(h.equipment[h.slot[slotName]]==h.oldEquipment[h.slot[slotName]]) end
    else
        assert(h.equipment[h.slot.CarriedLeft]==h.oldEquipment[h.slot.CarriedLeft])
    end

    -- Expiry while a Created reply is still queued removes its late owned refs.
    h,def=harness(kind);h.initialize();h.marker();h.tick(.25);h.batch();h.reload()
    h.active={};h.tick(.3);h.batch();h.batch()
    for _, obj in ipairs(h.objects) do assert(not obj:isValid(), 'late reply leaked an item') end
    assert(not h.localApi.engineHandlers.onSave().current)
end

-- Mid-equipment confirmation keeps the existing timeout and correct bow ammo.
local h=harness('weapon');h.initialize();h.marker();h.tick(.25);h.batch();h.batch()
local before=h.localApi.engineHandlers.onSave()
local saved=h.reload()
assert(saved.current.equipRemaining==before.current.equipRemaining
    and saved.current.equipRetry==before.current.equipRetry)
h.tick(.01)
assert(not h.localApi.engineHandlers.onSave().current.equipRemaining and h.stanceWrites==1)
h.tick(.1);saved=h.reload()
assert(saved.weaponStanceGuard>0 and saved.weaponStanceGuard<.35)
assert(h.localApi.engineHandlers.onSave().weaponStanceGuard==saved.weaponStanceGuard)

-- Failed equip after a save gets only the remaining confirmation budget.
h=harness('weapon');h.initialize();h.marker();h.tick(.25);h.batch()
h.blockEquipment=true;h.batch();h.tick(.35)
local failed=h.localApi.engineHandlers.onSave().current
saved=h.reload()
assert(saved.current.equipRemaining<.7 and saved.current.equipRemaining>0)
for _=1,14 do h.tick(.05) end
h.assertCleanup(failed)
assert(h.stanceWrites==0 and h.markerRemovals==1)

-- Recasting from bow to crossbow after reload cleans only owned refs and keeps
-- serial monotonic; the new ammunition and unrelated shield slots survive.
h=harness('weapon');local bow=h.start();h.reload()
h.marker('requiem_conj_bound_heavy_crossbow','next-marker');h.tick(.25)
local crossbowPending=h.localApi.engineHandlers.onSave()
assert(crossbowPending.serial==2 and crossbowPending.current.token~=bow.token)
assert(h.active[1]==nil and h.equipment[h.slot.CarriedLeft]==h.oldEquipment[h.slot.CarriedLeft])
h.batch();h.batch();h.tick(.01)
local crossbow=h.localApi.engineHandlers.onSave().current
assert(not bow.item:isValid() and not bow.ammo:isValid())
assert(crossbow.ammo:isValid() and h.equipment[h.slot.Ammunition]==crossbow.ammo)
h.tick(.4);h.tick(.1);h.stance=0;h.tick(.1);h.assertCleanup(crossbow)

-- Armor replacement must preserve the user's chosen slot while restoring the
-- other previous pieces; shield replacement must never overwrite the choice.
for _, kind in ipairs({'armor','shield'}) do
    h=harness(kind);local current=h.start();h.reload()
    local slot=kind=='armor' and h.slot.Helmet or h.slot.CarriedLeft
    local chosen=h.object('player-chosen-'..kind)
    h.equipment[slot]=chosen;h.tick(.3);h.assertCleanup(current)
    assert(h.equipment[slot]==chosen and h.markerRemovals==1)
    assert(h.equipment[h.slot.CarriedRight]==h.oldEquipment[h.slot.CarriedRight])
    if kind=='armor' then
        for key, slotName in pairs(pieces) do
            if key~='helm' then assert(h.equipment[h.slot[slotName]]==h.oldEquipment[h.slot[slotName]]) end
        end
    end
end

-- A new full-set cast replaces a worn robe in its single equipment write.
-- The robe remains in inventory; expiry restores previous armor, not the robe.
h=harness('armor')
local robe=h.object('worn-robe');robe.clothing=true
h.records[robe.recordId]={id=robe.recordId,type=4}
h.equipment[h.slot.Robe]=robe
local boundSet=h.start()
assert(h.equipment[h.slot.Robe]==nil and robe:isValid(), 'Bound Armor must replace the robe')
h.active={};h.tick(.3);h.assertCleanup(boundSet)
assert(h.equipment[h.slot.Robe]==nil and robe:isValid(), 'expiry must not re-equip a displaced robe')
for _,slotName in pairs(pieces)do
    assert(h.equipment[h.slot[slotName]]==h.oldEquipment[h.slot[slotName]])
end

-- Robe equip ends the whole bound set without restoring forbidden armor.
-- Model a lagging native hasEquipped result for one removed piece, and retain
-- exactly the same behavior across a current-version save/load.
for _,reload in ipairs({false,true})do
    h=harness('armor');boundSet=h.start()
    robe=h.object('chosen-robe');robe.clothing=true
    h.records[robe.recordId]={id=robe.recordId,type=4}
    h.equipment[h.slot.Robe]=robe
    for _,slotName in ipairs({'Cuirass','Greaves','LeftPauldron','RightPauldron'})do
        h.equipment[h.slot[slotName]]=nil
    end
    h.staleEquipped=boundSet.items.cuirass
    if reload then h.reload()end
    h.tick(.3);h.assertCleanup(boundSet)
    assert(h.markerRemovals==1 and h.equipment[h.slot.Robe]==robe and robe:isValid())
    for key,slotName in pairs(pieces)do
        local incompatible=key=='cuirass' or key=='greaves' or key=='leftPauldron' or key=='rightPauldron'
        if incompatible then
            assert(h.equipment[h.slot[slotName]]==nil, 'cleanup restored armor under the chosen robe: '..key)
        else assert(h.equipment[h.slot[slotName]]==h.oldEquipment[h.slot[slotName]])end
    end
end

-- Ordinary NPC weapon lifecycle uses the same current save/load contract.
h=harness('weapon',true);local npcWeapon=h.start();h.reload();h.tick(.1)
assert(h.localApi.interface.isBoundWeapon(npcWeapon.item))
h.active={};h.tick(.25);h.assertCleanup(npcWeapon)
report('PASS: current Bound weapon/armor/shield save/load; pending saved queues; refs, traits, timers, ammo, previous slots; expiry, recast, replacement, robe conflict and NPC cleanup')
