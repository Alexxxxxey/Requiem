---@omw-context local
-- Physical hit observation and native ranged release on PLAYER/NPC/CREATURE.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local storage = require('openmw.storage')
local ui = self.type == types.Player and require('openmw.ui') or nil
local rules = require('scripts.Requiem.weapon_poison_rules')
local Actor, SLOT = types.Actor, types.Actor.EQUIPMENT_SLOT
local reservation, restoring, replacement, inventoryDirty
local L=core.l10n('Requiem')
local function valid(o) return o and o:isValid() end
local function chargeReduction()
    local status=I.RequiemPerks and I.RequiemPerks.getEnchantingStatus
        and I.RequiemPerks.getEnchantingStatus() or {}
    return status.fundamentals==true and status.weaponChargeCostReduction or 0
end
local function arm(data)
    reservation={ammoId=data.ammoId,weapon=data.weapon,sourceAmmo=data.sourceAmmo,
        paid=false,phase='inventory'}
    -- Snapshot before the queued equip: a point-blank hit can arrive before
    -- the next equip/release acknowledgement from this actor.
    core.sendGlobalEvent('RequiemPoisonAmmoEnchanting',
        {actor=self.object,ammoId=data.ammoId,reduction=chargeReduction()})
end
local function finish(data)
    if reservation and reservation.ammoId==data.ammoId then reservation=nil end
    restoring={ammoId=data.ammoId,originalAmmoId=data.originalAmmoId}
end
local function transferStolenEntry(data)
    if self.type~=types.Player or not I.InventoryExtender then return end
    local ctx=I.InventoryExtender.getContext()
    local map=ctx and ctx.stolenItems
    if not map then return end
    -- Dedicated record is one unit. Repeated current-load notifications cannot
    -- move another victim count onto the same replacement.
    local existing=map[data.recordId]
    for _,count in pairs(existing or {}) do if count>0 then return end end
    local victims=map[data.sourceRecordId]
    if not victims then return end
    local keys={}
    for id,count in pairs(victims) do if count>0 then keys[#keys+1]=id end end
    table.sort(keys)
    local victim=keys[1]
    if not victim then return end
    victims[victim]=victims[victim]-1
    if victims[victim]<=0 then victims[victim]=nil end
    if next(victims)==nil then map[data.sourceRecordId]=nil end
    map[data.recordId]={[victim]=1}
end
local function restoreWeapon()
    local r=replacement
    if not r then return end
    local carrier=Actor.inventory(self):find(r.recordId)
    if not valid(carrier) or carrier.count<1 then return end
    transferStolenEntry(r)
    local equipment=Actor.getEquipment(self)
    local held=equipment[SLOT.CarriedRight]
    if held~=carrier and (held==nil or held==r.source) then
        equipment[SLOT.CarriedRight]=carrier
        Actor.setEquipment(self,equipment)
        return -- wait for actual native equipment before selection/ack
    end
    if held==carrier and r.selectedEnchanted then
        local selected=Actor.getSelectedEnchantedItem(self)
        if (selected==nil or selected==r.source) and Actor.getSelectedSpell(self)==nil then
            Actor.setSelectedEnchantedItem(self,carrier)
        end
    end
    core.sendGlobalEvent('RequiemPoisonWeaponReplacementDone',{actor=self.object,recordId=r.recordId})
    replacement=nil
    inventoryDirty=true
end
local function onUpdate()
    restoreWeapon()
    if inventoryDirty then
        -- IE may have cached the temporary carrier before the source was
        -- removed. Rebuild its data only after native equipment confirmation.
        if self.type==types.Player and I.InventoryExtender and I.InventoryExtender.update then
            I.InventoryExtender.update()
        end
        inventoryDirty=nil
    end
    if restoring then
        local equipment=Actor.getEquipment(self)
        local ammo=equipment[SLOT.Ammunition]
        if ammo and valid(ammo) and ammo.recordId~=restoring.ammoId
            and ammo.recordId~=restoring.originalAmmoId then
            restoring=nil -- Respect an explicit switch to another ammunition type.
        else
            local original=Actor.inventory(self):find(restoring.originalAmmoId)
            if valid(original) and original.count>0 then
                equipment[SLOT.Ammunition]=original
                Actor.setEquipment(self,equipment)
                restoring=nil
            end
        end
    end
    local r=reservation
    if not r or r.paid or r.phase=='ack' then return end
    local equipment=Actor.getEquipment(self)
    local function reject()
        r.phase='ack'
        core.sendGlobalEvent('RequiemPoisonAmmoAck',{actor=self.object,ammoId=r.ammoId,ok=false})
    end
    if not valid(r.weapon) or equipment[SLOT.CarriedRight]~=r.weapon then reject();return end
    local carrier=Actor.inventory(self):find(r.ammoId)
    if not valid(carrier) or carrier.count<1 then return end -- native move is deferred
    r.carrier=carrier
    if equipment[SLOT.Ammunition]==carrier then
        r.phase='ack'
        core.sendGlobalEvent('RequiemPoisonAmmoAck',
            {actor=self.object,ammoId=r.ammoId,carrier=carrier,ok=true,reduction=chargeReduction()})
        return
    end
    if r.phase=='equip' then return end -- wait for a later native equipment confirmation
    if equipment[SLOT.Ammunition]~=r.sourceAmmo and equipment[SLOT.Ammunition]~=nil then reject();return end
    equipment[SLOT.Ammunition]=carrier
    if not pcall(Actor.setEquipment,self,equipment) then reject();return end
    r.phase='equip'
end
-- The shared Combat handler calls this only after physical Avoidance. Keeping
-- one hit owner prevents reverse registration order from poisoning a miss.
local function observeHit(attack)
    if not rules.eligibleHit(attack) then return end
    core.sendGlobalEvent('RequiemPoisonHit',{
        actor=attack.attacker,target=self.object,weapon=attack.weapon,
        ammo=attack.ammo,hitPos=attack.hitPos,sourceType=string.lower(tostring(attack.sourceType)),
    })
end
if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('',function(_,text)
        -- Native arrows/bolts are released at this key, including shots into empty space.
        text=string.lower(tostring(text or ''))
        if reservation and text:match('shoot%s*:%s*release$') or reservation and text:match('shoot%s+release$') then
            core.sendGlobalEvent('RequiemPoisonAmmoRelease',{actor=self.object,ammoId=reservation.ammoId,reduction=chargeReduction()})
            -- The first shot can fall between native equip and next-frame Ack.
            -- Exact release plus depletion is also a native equip confirmation.
            if not reservation.paid and reservation.carrier
                and (not valid(reservation.carrier) or reservation.carrier.count==0) then
                reservation.phase='ack'
                core.sendGlobalEvent('RequiemPoisonAmmoAck',{actor=self.object,ammoId=reservation.ammoId,
                    carrier=reservation.carrier,released=true,ok=true,reduction=chargeReduction()})
            end
        end
    end)
end
return {
    interfaceName='RequiemWeaponPoisonHit',
    interface={observeHit=observeHit},
    engineHandlers={
        onUpdate=onUpdate,
        onSave=function() return {replacement=replacement,inventoryDirty=inventoryDirty} end,
        onLoad=function(data)
            replacement=data and data.replacement
            inventoryDirty=data and data.inventoryDirty
        end,
        onConsume=function(item)
            if self.type~=types.Player or not types.Potion.objectIsInstance(item) then return end
            local marker = storage.globalSection('RequiemPotionNormalization'):getCopy('markerId')
            if marker then
                local ok, soul = pcall(function() return types.Item.itemData(item).soul end)
                if ok and string.lower(tostring(soul or '')) == string.lower(marker) then return end -- Temporary normalization receipt owns this consumption.
            end
            local recordId=item.recordId
            if rules.bottle(types.Potion.records[recordId]) then
                -- Quick keys and scripted consumption bypass ItemUsage. The selectors
                -- are inert; the global authority coats or refunds the already-used bottle.
                core.sendGlobalEvent('RequiemPoisonConsumed',{actor=self.object,recordId=recordId})
                for _,spell in pairs(Actor.activeSpells(self)) do
                    if spell.id==recordId then Actor.activeSpells(self):remove(spell.activeSpellId) end
                end
            end
        end,
    },
    eventHandlers={
        RequiemPoisonWeaponReplaced=function(data) replacement=data end,
        RequiemPoisonInventoryChanged=function() inventoryDirty=true end,
        RequiemPoisonArmAmmo=arm,
        RequiemPoisonAmmoArmed=function(d) if reservation and reservation.ammoId==d.ammoId then reservation.paid=true end end,
        RequiemPoisonAmmoFinished=finish,
        RequiemPoisonRestoreAmmoReservation=function(d)
            reservation={ammoId=d.ammoId,weapon=d.weapon,sourceAmmo=d.sourceAmmo,carrier=d.carrier,
                paid=d.paid,phase=d.paid and 'armed' or 'inventory'}
        end,
        RequiemPoisonMessage=function(d) if self.type==types.Player then ui.showMessage(L(d.key)) end end,
        RequiemWeaponPoisonPayload=function(d)
            if Actor.stats.dynamic.health(self).current<=0 then return end
            local record=core.magic.spells.records[d.procId]
            if not record then return end
            local indices={}
            for i,_ in ipairs(record.effects) do indices[#indices+1]=i-1 end
            -- Each paid hit carries its own native dose and expiry, as with
            -- damaging animal venom; reusing the proc/caster never refreshes it.
            Actor.activeSpells(self):add({id=d.procId,effects=indices,caster=d.actor,
                stackable=true,ignoreResistances=false,ignoreSpellAbsorption=true,ignoreReflect=true})
        end,
    },
}
