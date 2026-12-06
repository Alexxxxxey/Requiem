---@omw-context player
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local I = require('openmw.interfaces')
local Actor = types.Actor
local slots = Actor.EQUIPMENT_SLOT
local vfs = require('openmw.vfs')
local grips = require('scripts.Requiem.consumable_grips')
local consumables = require('scripts.Requiem.consumable_database')
local food = require('scripts.Requiem.food_effects_data')
local poison = require('scripts.Requiem.weapon_poison_rules')
local hands = require('scripts.Requiem.casting_hands')
local holster = require('scripts.Requiem.security_tool_holster')
local ingredients = require('scripts.Requiem.ingredient_database')
local musk = require('scripts.Requiem.balance_config').alchemyMvp.telvanniBugMusk.recordId
local propId = 'RequiemDrinkFlask'
local pending, active, restoreAfterLoad
-- Only open a copy of the exact native bottle it was built from. A mesh
-- replacer at the same path must also replace the model in the hand.
local bottleCache = {}
local function bottleModel(path, grip)
    if bottleCache[path] then return bottleCache[path] end
    local model = path
    local file = vfs.open(path)
    if file then
        local data
        if file:seek('end') == grip.size then
            file:seek('set',0)
            data = file:read('*a')
        end
        file:close()
        if data then
            local a,b = 1,0
            for i=1,#data do
                a = (a+data:byte(i)) % 65521
                b = (b+a) % 65521
            end
            if b*65536+a == grip.checksum then model = grip.open end
        end
    end
    bottleCache[path] = model
    return model
end

-- Both UI entry points call this owner synchronously, before UseItem is queued.
-- The reservation covers two input callbacks delivered in the same frame.
local requested, remainingUntil
local function familyOf(item)
    local id = item.recordId
    if types.Ingredient.objectIsInstance(item) then
        if ingredients.isFood(id) then return 'rqeat', types.Ingredient.records[id] end
        if ingredients.isAlchemyIngredient(id) then return 'rqtaste', types.Ingredient.records[id] end
    elseif types.Potion.objectIsInstance(item) then
        local record = types.Potion.records[id]
        if not record or poison.bottle(record) then return end
        if consumables.isSkooma(id) then return 'skooma', record end
        if id == musk then return 'rqperfume', record end
        if consumables.isBeverage(id) then return 'rqbeverage', record end
        if food.get(id) then return 'rqeat', record end
        return 'rqdrink', record
    end
end

local function externalGesture()
    return I.PotionAnim and I.PotionAnim.isAnimating and I.PotionAnim.isAnimating()
end

local function busy()
    return requested or pending or active or externalGesture()
        or (remainingUntil and core.getSimulationTime() < remainingUntil)
end

local function requestUse(item)
    local family, record = familyOf(item)
    if not family then return nil end -- let the UI dispatch ordinary item use
    if busy() then return false end
    if family == 'skooma' or not record or not record.model or record.model == '' then return nil end
    requested = {id=item.recordId, frames=0}
    core.sendGlobalEvent('UseItem', {object=item, actor=self.object})
    return true
end

local function duration(group)
    if not anim.hasAnimation(self) or not anim.hasGroup(self,group) then return 0 end
    local first = anim.getTextKeyTime(self,group..': start')
    local last = anim.getTextKeyTime(self,group..': stop')
    return first and last and math.max(0,last-first) or 0
end

local function present(id, family, record)
    if requested and requested.id == id then requested = nil end
    if pending or active or not record or not record.model or record.model == '' then return end
    if family == 'rqperfume' then core.sound.stopSound3d('drink',self) end
    local key = record.model:lower():gsub('\\','/'):gsub('^meshes/', '')
    if family == 'rqbeverage' and key == 'm/beerbarrel.nif' then family = 'rqtankard' end
    local grip = grips[key]
    local path = 'meshes/'..key
    -- Keep only stable values. The last copy can disappear during the use action.
    remainingUntil = core.getSimulationTime() + duration(family..'right')
    pending = {family=family, socket=grip and grip.bone or 'RqDrink',
        model=grip and grip.open and bottleModel(path,grip) or path}
end

local function consumed(item)
    local family, record = familyOf(item)
    if not family or family == 'skooma' then return end
    local normalization = I.RequiemPotionNormalization
    if types.Potion.objectIsInstance(item) and normalization and normalization.isPendingItem(item) then return end
    present(item.recordId,family,record)
end

local function restoreWeapon(weapon)
    if weapon and weapon:isValid() and not Actor.isDead(self)
        and Actor.getStance(self) == Actor.STANCE.Nothing
        and Actor.getEquipment(self,slots.CarriedRight) == weapon then
        Actor.setStance(self,Actor.STANCE.Weapon)
    end
end

local function finish()
    local state = active
    active = nil
    if state.stow and state.stow.tool and anim.hasAnimation(self) then holster.release(state.stow) end
    if state.group and anim.hasAnimation(self) then
        anim.removeVfx(self,propId)
        if anim.isPlaying(self,state.group) then anim.cancel(self,state.group) end
    end
    restoreWeapon(state.stowed)
end

local function play(side)
    local right = side == 'right'
    local group = active.family..side
    local bone = active.socket..(right and 'R' or 'L')
    if not anim.hasGroup(self,group) or not anim.hasBone(self,bone) then finish(); return end
    remainingUntil = core.getSimulationTime() + duration(group)
    active.group, active.bone = group, bone
    active.lane = right and anim.BONE_GROUP.RightArm or anim.BONE_GROUP.LeftArm
    active.first = camera.getMode() == camera.MODE.FirstPerson
    active.stance = Actor.getStance(self)
    active.left = Actor.getEquipment(self,slots.CarriedLeft)
    active.right = Actor.getEquipment(self,slots.CarriedRight)
    active.showAt = anim.getTextKeyTime(self,group..(active.family=='rqdrink' and ': bottle' or ': show'))
    active.hideAt = anim.getTextKeyTime(self,group..': stow')
    I.AnimationController.playBlendedAnimation(group,{
        blendMask=right and anim.BLEND_MASK.RightArm or anim.BLEND_MASK.LeftArm,
        priority={[active.lane]=anim.PRIORITY.Block}, loops=0, autoDisable=true,
    })
end

local function begin()
    active = pending
    active.cell = self.cell
    pending = nil
    local stance = Actor.getStance(self)
    local hand, occupied = 'right', false
    if stance == Actor.STANCE.Weapon then
        hand, occupied = hands.resolve(self)
        -- Picks and probes in a readied right hand are also real held models.
        if hand == 'right' and not occupied then
            local item = Actor.getEquipment(self,slots.CarriedRight)
            if item and not types.Weapon.objectIsInstance(item) then occupied = true end
        end
    end
    if not occupied then play(hand); return end
    local weapon = Actor.getEquipment(self,slots.CarriedRight)
    -- Sheathing a bound weapon dismisses the binding. A cosmetic may never do that.
    if I.RequiemBoundWeapons and I.RequiemBoundWeapons.isBoundWeapon(weapon) then finish(); return end
    active.stowed = weapon
    if types.Weapon.objectIsInstance(weapon) then
        active.stow = holster.begin(true)
    else
        active.stow = holster.beginToolStow()
    end
    if not active.stow or active.stow.failed then finish(); return end
end

-- The native clock can already be gone on the update after its final key.
I.AnimationController.addAnimationEndedHandler(function(group,info)
    if active and active.group == group and info.stopKey == 'stop' and info.completion >= 1 then
        remainingUntil = nil
    end
    local gate = active and active.stow
    if gate and group == gate.group and info.stopKey == 'unequip stop' and info.completion >= 1 then
        gate.completed = true
    end
end)

local function update(dt)
    -- An earlier use handler may reject the request without a consumption
    -- receipt. Allow native dispatch and its local callback to cross frames.
    if requested and dt > 0 then
        requested.frames = requested.frames + 1
        if requested.frames > 4 then requested = nil end
    end
    if restoreAfterLoad then
        if not anim.hasAnimation(self) then return end
        anim.removeVfx(self,propId)
        for _,family in ipairs({'rqdrink','rqeat','rqbeverage','rqtankard','rqperfume','rqtaste'}) do
            for _,side in ipairs({'right','left'}) do
                local group = family..side
                if anim.isPlaying(self,group) then anim.cancel(self,group) end
            end
        end
        if restoreAfterLoad.toolStow then holster.release({group='pickprobe',owned=true}) end
        restoreWeapon(restoreAfterLoad.weapon)
        restoreAfterLoad = nil
    end
    if not active and not pending then return end
    -- An installed Consuming Animated may already own this use.
    if externalGesture() or not anim.hasAnimation(self)
        or Actor.isDead(self) or not Actor.canMove(self)
        or self.controls.use ~= self.ATTACK_TYPE.NoAttack then
        pending = nil
        if active then finish() end
        return
    end
    if not active then begin(); return end
    if active.cell ~= self.cell then pending=nil; finish(); return end
    if active.stow then
        if Actor.getEquipment(self,slots.CarriedRight) ~= active.stowed or Actor.getStance(self) ~= Actor.STANCE.Nothing then
            finish(); return
        end
        local movement = I.RequiemMovement
        if movement and movement.isWeaponTransferActive() then return end
        if not active.stow.completed and holster.waiting(active.stow) then return end
        if active.stow.failed then finish(); return end
        if active.stow.tool then holster.release(active.stow) end
        active.stow = nil
        play('right')
        return
    end
    if active.stance ~= Actor.getStance(self) or active.left ~= Actor.getEquipment(self,slots.CarriedLeft)
        or active.right ~= Actor.getEquipment(self,slots.CarriedRight)
        or active.first ~= (camera.getMode() == camera.MODE.FirstPerson)
        or not anim.isPlaying(self,active.group) or anim.getActiveGroup(self,active.lane) ~= active.group then
        finish(); return
    end
    local t = anim.getCurrentTime(self,active.group)
    local model
    if t >= active.showAt and t < active.hideAt then
        model = active.model
    end
    if model ~= active.visibleModel then
        if active.visibleModel then anim.removeVfx(self,propId) end
        if model then anim.addVfx(self,model,{boneName=active.bone,vfxId=propId,loop=true,useAmbientLight=false}) end
        active.visibleModel = model
    end
end

return {
    interfaceName='RequiemConsumption',
    interface={requestUse=requestUse},
    eventHandlers={
        -- Alchemy removes the sample itself and already sends a successful
        -- tasting receipt with the record ID, including for the last unit.
        RequiemAlchemyIngredientTasted=function(data)
            present(data.recordId,'rqtaste',types.Ingredient.records[data.recordId])
        end,
    },
    engineHandlers={
        onConsume=consumed, onUpdate=update,
        onSave=function()
            local state = restoreAfterLoad or {weapon=active and active.stowed,
                toolStow=active and active.stow and active.stow.tool and active.stow.owned}
            state.remaining = remainingUntil and math.max(0,remainingUntil-core.getSimulationTime())
            return state
        end,
        onLoad=function(data)
            active=nil; pending=nil; requested=nil
            restoreAfterLoad=data or {}
            remainingUntil=data and data.remaining and core.getSimulationTime()+data.remaining
        end,
    },
}
