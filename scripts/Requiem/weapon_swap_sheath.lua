-- Keep the drawn item equipped until its own native unequip section finishes.
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
local holster = require('scripts.Requiem.security_tool_holster')
local stacks = require('scripts.Requiem.equipment_stacks')
local log = require('scripts.Requiem.debug_log')
local cfg = require('scripts.Requiem.balance_config').combat.weaponSwapPresentation
local Actor, Weapon = types.Actor, types.Weapon
local right = Actor.EQUIPMENT_SLOT.CarriedRight
local stance = Actor.STANCE
local swap, previous, previousStance

local function carried(item)
    return item and item:isValid() and item.count > 0 and item.parentContainer == self.object
end

local function selection(item)
    if not carried(item) or not Weapon.objectIsInstance(item) then return nil end
    return {item=item, record=item.recordId, counts=stacks.counts(item.recordId)}
end

-- OpenMW can merge an instance back into a stack when a direct slot write is
-- rolled back. Only follow the exact count transfer inside the same inventory.
local function resolve(choice)
    if not choice then return nil end
    local item = choice.item
    if carried(item) then return item end
    if not item:isValid() or item.parentContainer ~= self.object or item.count ~= 0 then return nil end
    local survivor = stacks.mergedInto(choice.counts, item.id, stacks.counts(choice.record))
    if survivor then
        for _, stack in ipairs(Actor.inventory(self):findAll(choice.record)) do
            if stack.id == survivor then return stack end
        end
    end
end

-- Equipping one from a stack can produce a new, equipped instance.
local function equipped(choice, held)
    if not choice or not held then return false end
    if held == choice.item then return true end
    local item = choice.item
    return held.recordId == choice.record and not choice.counts[held.id] and held.count == 1
        and item:isValid() and item.parentContainer == self.object
        and choice.counts[item.id] and item.count == choice.counts[item.id] - 1
end

local function observe(held, current)
    if not previous or previous.item ~= held then previous = selection(held) end
    previousStance = current
end

local function finish()
    if swap and swap.ticket then core.sendGlobalEvent('RequiemWeaponSwapCancel', {ticket=swap.ticket}) end
    swap, previous = nil, nil
    observe(Actor.getEquipment(self,right), Actor.getStance(self))
end

local function phase(name)
    swap.phase, swap.elapsed, swap.retry = name, 0, 0
    if cfg.debug and log.enabled() then
        log.print('[Requiem:WeaponSwap]', name, swap.source.record, swap.target.record)
    end
end

local function stow(alreadyStowing)
    phase('stow')
    if Actor.getStance(self) == stance.Weapon then
        swap.holster = holster.begin(true)
    elseif alreadyStowing and not swap.holster then
        swap.holster = holster.begin(true,true)
    end
end

local function restore(source)
    local equipment = Actor.getEquipment(self)
    swap.restoringOver = equipment[right]
    equipment[right] = source
    Actor.setEquipment(self,equipment)
    swap.source = selection(source)
    phase('restore')
end

local function request(data)
    local target = selection(data.item)
    local held = Actor.getEquipment(self,right)
    if not cfg.enabled or not target or not held or held ~= data.source or not Weapon.objectIsInstance(held) then
        core.sendGlobalEvent('RequiemWeaponSwapCancel', {ticket=data.ticket})
        return
    end
    if swap and (swap.phase == 'stow' or swap.phase == 'restore') then
        swap.target, swap.ticket, swap.force = target, data.ticket, data.force
        return
    end
    local alreadyStowing = not swap and previousStance == stance.Weapon
    swap = {source=selection(held), target=target, ticket=data.ticket, force=data.force}
    stow(alreadyStowing)
end

local function isBinding(held, source)
    local bound = I.RequiemBoundWeapons
    return bound and bound.isEnchantmentReplacement and bound.isEnchantmentReplacement(held, source)
end

local function draw(held)
    swap.drawn = selection(held)
    Actor.setStance(self, stance.Weapon)
    phase('draw')
end

local function submit(held)
    local target = resolve(swap.target)
    if not target then finish(); return end
    swap.target = selection(target)
    if held ~= target then
        core.sendGlobalEvent('UseItem', {object=target, actor=self.object, force=swap.force,
            requiemSwapSource=held, requiemSwapTicket=swap.ticket})
    end
    phase('equip')
end

local function advance(dt, held, current)
    swap.elapsed = swap.elapsed + dt
    if current == stance.Spell or not held or not Weapon.objectIsInstance(held) then finish(); return end
    if swap.elapsed >= cfg.maxPhaseSeconds then
        if swap.phase == 'equip' and current == stance.Nothing and held == swap.source.item then
            Actor.setStance(self, stance.Weapon)
        end
        finish()
        return
    end

    if swap.phase == 'restore' then
        if equipped(swap.source, held) then
            swap.source = selection(held)
            stow(true)
        elseif held ~= swap.restoringOver then
            -- A later direct write won the slot before the restore was observed.
            local source = resolve(swap.source)
            if not source or isBinding(held, swap.source.item) then finish(); return end
            swap.target = selection(held)
            restore(source)
        end
        return
    end

    if swap.phase == 'stow' then
        if held ~= swap.source.item then
            if isBinding(held, swap.source.item) then finish(); return end
            -- A hotkey or script wrote the slot without going through ItemUsage.
            -- Keep the newer selection and restore the old model until detach.
            local source = resolve(swap.source)
            if not source then finish(); return end
            swap.target = selection(held)
            restore(source)
            return
        end
        if current == stance.Weapon then
            swap.retry = swap.retry + dt
            if swap.retry >= cfg.drawRetryInterval then
                swap.holster = holster.begin(true)
                swap.retry = 0
            end
            return
        end
        local gate = swap.holster
        if gate and not gate.completed and holster.waiting(gate) then
            if gate.progressAt == core.getSimulationTime() then swap.elapsed = 0 end
            return
        end
        if swap.holster and swap.holster.failed then finish(); return end
        submit(held)
        return
    end

    if swap.phase == 'equip' then
        if equipped(swap.target, held) then
            if swap.elapsed < cfg.transitionDelay then return end
            draw(held)
        elseif held ~= swap.source.item then
            -- A new direct choice landed after stow, before our draw request.
            if isBinding(held,swap.source.item) then finish() else draw(held) end
        elseif not carried(swap.target.item) then finish() end
        return
    end

    if held ~= swap.drawn.item then
        local source = resolve(swap.drawn)
        if current == stance.Weapon and source and not isBinding(held,swap.drawn.item) then
            swap = {target=selection(held)}
            restore(source)
        elseif current == stance.Nothing then draw(held)
        else finish() end
        return
    end
    if current == stance.Weapon then finish(); return end
    swap.retry = swap.retry + dt
    if swap.retry >= cfg.drawRetryInterval then
        Actor.setStance(self, stance.Weapon)
        swap.retry = 0
    end
end

local function update(dt)
    local held, current = Actor.getEquipment(self,right), Actor.getStance(self)
    if not cfg.enabled then
        if swap then finish() end
        observe(held,current)
    elseif swap then
        if dt > 0 then advance(dt,held,current) end
    elseif previous and held and held ~= previous.item and previousStance == stance.Weapon
        and current ~= stance.Spell and Weapon.objectIsInstance(held) and not isBinding(held,previous.item) then
        local source = resolve(previous)
        if source and source ~= held then
            swap = {target=selection(held)}
            restore(source)
        else observe(held,current) end
    else observe(held,current) end
end

-- Multiply only native equipment transfers. The movement and bow owners set
-- their own playback rates and synchronize the authored poses to these keys.
I.AnimationController.addPlayBlendedAnimationHandler(function(group, options)
    if swap and not options.skip and (options.startKey == 'unequip start' or options.startKey == 'equip start') then
        options.speed = (options.speed or 1) * cfg.animationSpeed
        local gate = swap.holster
        if swap.phase == 'stow' and gate and options.startKey == 'unequip start' and options.stopKey == 'unequip stop' then
            gate.group = group
            gate.first = anim.getTextKeyTime(self, group..': unequip start')
            gate.last = anim.getTextKeyTime(self, group..': unequip stop')
        end
    end
end)

local function completeHolster(group)
    local gate = swap and swap.holster
    if gate and swap.phase == 'stow' and gate.group == group then gate.completed = true end
end

I.AnimationController.addTextKeyHandler('', function(group, key)
    if key == 'unequip stop' then completeHolster(group) end
end)

I.AnimationController.addAnimationEndedHandler(function(group, info)
    if info.stopKey == 'unequip stop' and info.completion >= 1 then completeHolster(group) end
end)

return {
    interfaceName='RequiemWeaponSwap',
    interface={
        boundWeaponReleased=function(item, group)
            if swap and swap.phase == 'stow' and swap.source.item == item then completeHolster(group) end
        end,
        isPending=function(id) return swap ~= nil and swap.target.item.id == id end,
        confirmsReplacement=function(id, held)
            return swap ~= nil and swap.target.item.id == id and equipped(swap.target, held)
        end,
        isSwitchingFrom=function(item) return swap ~= nil and swap.phase ~= 'draw' and swap.source.item == item end,
    },
    engineHandlers={
        onInit=finish, onUpdate=update,
        onSave=function() return swap end,
        onLoad=function(data)
            swap, previous = data, nil
            -- A restored actor can already be unarmed without replaying the
            -- rest of the saved native clip. Allow its timed settle in that case.
            if swap and swap.holster then swap.holster.allowTimedSettle = true end
            observe(Actor.getEquipment(self,right),Actor.getStance(self))
        end,
    },
    eventHandlers={RequiemWeaponSwapRequest=request},
}
