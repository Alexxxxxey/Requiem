-- Observe the committed equipment slots, including direct hotkey writes.
-- The real shield keeps its inventory ownership; only a removed shield needs
-- a temporary model on the moving left-hand socket.
local self = require('openmw.self')
local types = require('openmw.types')
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local I = require('openmw.interfaces')
local favorites = require('scripts.Requiem.visible_favorites')
local speed = require('scripts.Requiem.balance_config').movement.shieldDrawSpeed
local melee = require('scripts.Requiem.weapon_specializations')
local Actor, slots = types.Actor, types.Actor.EQUIPMENT_SLOT
local transit = 'RequiemRemovedShield'
local previousLeft, previousModel, previousRight, previousStance
local initialized, visible, cell, action
local backRest = 'rqshieldbackrest'
local backSettled, backRestStarted
local refresh = 0

local function shieldModel(item)
    if item and types.Armor.objectIsInstance(item) then
        local record = types.Armor.record(item)
        if record.type == types.Armor.TYPE.Shield then return record.model end
    end
end

local function play(group, startPoint, rate)
    I.AnimationController.playBlendedAnimation(group,{blendMask=anim.BLEND_MASK.LeftArm,
        priority=anim.PRIORITY.Block+1, startPoint=startPoint or 0, speed=rate or 1,
        loops=0, autoDisable=true})
end

local function finish()
    if not action then return end
    if anim.isPlaying(self,action.group) then anim.cancel(self,action.group) end
    anim.removeVfx(self,transit)
    action = nil
    if anim.hasGroup(self,'rqshieldhandrest') then play('rqshieldhandrest') end
end

local function begin(phase, model, startPoint)
    local group = 'rqshieldonly'..phase..(self.controls.sneak and 'kneel' or '')
    if not anim.hasGroup(self,group) or not anim.hasBone(self,'RqShieldInTransit') then return end
    if anim.isPlaying(self,'rqshieldhandrest') then anim.cancel(self,'rqshieldhandrest') end
    if I.RequiemGuard and I.RequiemGuard.interruptForShieldTransfer then
        I.RequiemGuard.interruptForShieldTransfer()
    end
    play(group,startPoint,speed)
    if phase ~= 'take' then
        anim.addVfx(self,model,{boneName='RqShieldInTransit',loop=true,vfxId=transit,useAmbientLight=false})
    end
    action = {group=group,phase=phase,model=model}
end

local function reversePoint(model)
    if not action or action.model ~= model then return 0 end
    local group = action.group
    local stamp = anim.getCurrentTime(self,group)
    local start = anim.getTextKeyTime(self,group..': start')
    local stop = anim.getTextKeyTime(self,group..': stop')
    if not stamp or stamp < start or stop <= start then return 0 end
    return math.max(0,math.min(1,1-(stamp-start)/(stop-start)))
end

local function presentable(right)
    if not Actor.canMove(self) or not Actor.isOnGround(self) or Actor.isSwimming(self)
        or self.controls.jump or Actor.isDead(self) then return false end
    if I.RequiemMovement and I.RequiemMovement.isDodging() then return false end
    if not right then return true end
    if not types.Weapon.objectIsInstance(right) then return false end
    local kind = types.Weapon.record(right).type
    local profile = melee.forWeaponType(kind)
    return profile and profile.skill == 'onehanded' or kind == types.Weapon.TYPE.MarksmanThrown
end

-- An interrupted transfer can leave the stock back socket at its last sampled
-- transform. Stock idle has no keys for it. Hold the bind pose until the torso
-- actually samples it, even if a hit reaction wins the lane for several frames.
local function settleBack(eligible, changed)
    if changed then backSettled = false end
    if not eligible then backSettled = false end
    if eligible and backSettled then return end
    local movement = I.RequiemMovement
    if eligible and movement and movement.isWeaponTransferActive() then eligible = false end
    if backRestStarted then
        local sampled = anim.getActiveGroup(self,anim.BONE_GROUP.Torso) == backRest
            and (anim.getCurrentTime(self,backRest) or -1) > 0
        if not eligible or sampled then
            anim.cancel(self,backRest)
            backRestStarted, backSettled = false, eligible and sampled
        elseif not anim.isPlaying(self,backRest) then
            backRestStarted = false
        end
    end
    if eligible and not backSettled and not backRestStarted and anim.hasGroup(self,backRest) then
        I.AnimationController.playBlendedAnimation(backRest,{blendMask=anim.BLEND_MASK.Torso,
            priority={[anim.BONE_GROUP.Torso]=anim.PRIORITY.Movement},
            startPoint=.5,speed=0,loops=0,autoDisable=false})
        backRestStarted = true
    end
end

local function reset()
    -- The next active frame reconciles saved effects against the actual slots.
    initialized, visible, action, refresh = false, nil, nil, 0
    backSettled, backRestStarted = false, false
end

local function update(dt)
    if not anim.hasAnimation(self) then reset(); return end
    local third = camera.getMode() ~= camera.MODE.FirstPerson
    local right = Actor.getEquipment(self,slots.CarriedRight)
    local left = Actor.getEquipment(self,slots.CarriedLeft)
    local stance = Actor.getStance(self)
    local contextChanged = not initialized or visible ~= third or cell ~= self.cell
    local changed = previousRight ~= right or previousLeft ~= left
    local model = previousModel
    if changed or contextChanged then model = shieldModel(left) end
    local dirty = changed or contextChanged
    if contextChanged then
        finish()
        if anim.isPlaying(self,backRest) then anim.cancel(self,backRest) end
        backRestStarted = false
        favorites.clear()
        anim.removeVfx(self,transit)
        -- A current-version save may contain a partially sampled left attachment.
        for _,phase in ipairs({'take','stow','swap'}) do
            for _,suffix in ipairs({'','kneel'}) do
                local group = 'rqshieldonly'..phase..suffix
                if anim.isPlaying(self,group) then
                    anim.cancel(self,group)
                    if third then play('rqshieldhandrest') end
                end
            end
        end
    elseif action or previousLeft ~= left then
        local allowed = third and previousRight == right and previousStance == Actor.STANCE.Weapon
            and stance == previousStance and presentable(right)
        if not allowed then
            dirty = dirty or action ~= nil
            finish()
        elseif previousLeft ~= left then
            local phase = previousModel and (model and 'swap' or 'stow') or 'take'
            local movingModel = previousModel or model
            local point = reversePoint(movingModel)
            finish()
            local movement = I.RequiemMovement
            if movingModel and not (movement and movement.isWeaponTransferActive()) then
                begin(phase,movingModel,point)
            end
        elseif action and not anim.isPlaying(self,action.group) then
            local takeNext = action.phase == 'swap' and model
            finish()
            if takeNext then begin('take',model) end
            dirty = true
        end
    end
    settleBack(third and model and stance == Actor.STANCE.Nothing and not action
        and not Actor.isDead(self), contextChanged or changed or stance ~= previousStance)
    initialized, visible, cell = true, third, self.cell
    previousLeft, previousModel, previousRight, previousStance = left, model, right, stance
    if third then
        refresh = refresh-dt
        if refresh<=0 or dirty then
            favorites.scan()
            favorites.display(right,left,action~=nil)
            refresh = .4
        end
    end
end

return {
    interfaceName='RequiemShieldEquipment',
    interface={isTransferring=function() return action~=nil end},
    engineHandlers={onUpdate=update,onLoad=reset,onInit=reset,onInactive=reset},
    eventHandlers={UiModeChanged=function() refresh=0 end},
}
