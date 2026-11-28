-- Actual Bound GLOBAL/local owners with native deferred moves and restacking.
-- ContainerStore skips equipped stacks, preserves identity on a new stack,
-- and leaves a zero-count source handle when moveInto merges into an old one.
local report=print
local file=assert(io.open('tools/test_bound_scroll_save.lua'))
local source=file:read('*a');file:close()
local prefix=assert(source:match('^(.-)%-%- A Bound Shield can be cast'))
local harness=assert(loadstring(prefix..'\nreturn harness'))()

local function scenario(spell, npc, pickupTime, reload)
    local h=harness('weapon',npc)
    local Actor=package.loaded['openmw.types'].Actor
    local actor=package.loaded['openmw.self']
    local world=package.loaded['openmw.world']
    local moves,merges={},0
    local inv={getAll=function()
        local result={}
        for _,item in ipairs(h.objects)do
            if item:isValid() and item.count>0 and item.parentContainer==actor then
                result[#result+1]=item
            end
        end
        return result
    end}
    Actor.inventory=function(who)assert(who==actor);return inv end
    local function carried(id,count)
        local item=h.object(id,count);item.parentContainer=actor
        h.objects[#h.objects+1]=item
        return item
    end
    local ordinary=carried('ordinary-arrows',19)
    local foreign=carried('foreign-bound-looking-ammo',7)
    local create=world.createObject
    world.createObject=function(id,count)
        local item=create(id,count)
        function item:moveInto(destination)
            assert(destination==inv)
            moves[#moves+1]={item=self,count=self.count}
            self.count=0 -- Native removal changes count before the delayed move.
        end
        return item
    end
    local batch=h.batch
    h.batch=function()
        batch()
        for _,move in ipairs(moves)do
            local destination
            for _,item in ipairs(inv:getAll())do
                if item.recordId==move.item.recordId and not Actor.hasEquipped(actor,item) then
                    destination=item;break
                end
            end
            if destination then
                destination.count=destination.count+move.count
                merges=merges+1
                -- isValid may remain true for a deleted native reference.
            else
                move.item.count=move.count;move.item.parentContainer=actor
            end
        end
        moves={}
    end
    local function cast(id)
        h.marker(spell,id);h.tick(.25);h.batch();h.batch();h.tick(.01);h.tick(.4);h.tick(.11)
        local current=assert(h.localApi.engineHandlers.onSave().current)
        assert(current.item and current.item.count==1 and current.item.parentContainer==actor)
        assert(current.ammo and current.ammo.count==50 and current.ammo.parentContainer==actor,
            'recast lost its fresh 50-round stack after recovered bound ammunition')
        assert(h.equipment[h.slot.CarriedRight]==current.item and h.equipment[h.slot.Ammunition]==current.ammo)
        return current
    end
    h.initialize()
    local first=cast('first')
    local ammoId=first.ammo.recordId
    local recordsBefore=h.recordSerial
    first.ammo.count=pickupTime=='exhausted' and 0 or 49 -- Fire one or all shots.
    local recovered
    if pickupTime~='expired' then
        -- Pickup cannot merge into the still-equipped original stack.
        recovered=carried('recovered-projectile',1);recovered.recordId=ammoId
    end
    local otherActor=h.object('other-actor')
    local otherAmmo=carried('other-actor-ammo',6)
    otherAmmo.recordId=ammoId;otherAmmo.parentContainer=otherActor
    if reload then h.reload() end
    if pickupTime~='recast' then
        h.active={};h.tick(.25);h.batch();h.batch()
        if not recovered then
            recovered=carried('late-recovered-projectile',1);recovered.recordId=ammoId
        end
        if reload then h.reload() end
    end
    assert(recovered.count==1,'fixture lost the recovered projectile before recast')
    local second=cast('second')
    assert(recovered.count==0,'previous summon ammunition survived replacement')
    assert(second.ammo.recordId==ammoId and h.recordSerial==recordsBefore,
        'fix must reuse the record cache, not create one record per summon')
    assert(merges==0,'fresh bound ammunition merged with an earlier summon')
    assert(ordinary.count==19 and foreign.count==7 and otherAmmo.count==6,
        'replacement removed unrelated ammunition or another actor\'s inventory')
    -- Old exact-instance cleanup must never remove the new grant.
    h.globalApi.eventHandlers.RequiemBoundWeaponCleanup({actor=actor,
        token=first.token,item=first.item,ammo=first.ammo})
    assert(second.item.count==1 and second.ammo.count==50)
    h.reload()
    assert(h.localApi.engineHandlers.onSave().current.ammo==second.ammo)
    assert(second.ammo.count==50,'current load changed ammunition')
    h.active={};h.tick(.25);h.assertCleanup(second)
end

for _,spell in ipairs({'requiem_conj_bound_heavy_bow','requiem_conj_bound_heavy_crossbow',
        'requiem_demon_longbow_binding'})do
    for _,npc in ipairs({false,true})do
        for _,timing in ipairs({'active','expired','exhausted','recast'})do
            for _,reload in ipairs({false,true})do scenario(spell,npc,timing,reload)end
        end
    end
end
report('PASS Bound ammo pickup: bow/crossbow/item marker, PLAYER/NPC, active/expired/exhausted/recast pickup, deferred native moves, fixed grant/equip/cleanup, record reuse, current saves and unrelated ammo isolation')
