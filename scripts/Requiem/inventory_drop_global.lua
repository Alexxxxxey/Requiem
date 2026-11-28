---@omw-context global
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local trade = require('scripts.Requiem.trade_rules')
local boundWeapons = require('scripts.Requiem.bound_weapon_records')
local boundEquipment = require('scripts.Requiem.bound_equipment')

local function failure(player, key)
    player:sendEvent('RequiemInventoryDropFailed',key)
end

local function drop(data)
    local player = world.players[1]
    if not player or type(data) ~= 'table' or data.player ~= player then return end
    local item = data.item
    if not item or not item:isValid() or item.parentContainer ~= player or item.count ~= data.count
        or not trade.quantity(data.amount) or data.amount > item.count
        or item.recordId=='werewolfrobe' or not types.Item.isCarriable(item)
        or not player.cell or player.cell.id ~= data.cellId
        or types.Actor.isDead(player) or types.NPC.isWerewolf(player)
        or not types.Player.getControlSwitch(player,types.Player.CONTROL_SWITCH.Controls)
        or I.RequiemPotionNormalization.isPending(item) then return failure(player,'DropUnavailable') end
    if trade.boundRecord(item.recordId) or types.Weapon.objectIsInstance(item) and boundWeapons.get(item.recordId)
        or types.Armor.objectIsInstance(item) and boundEquipment.armorState(item) then
        return failure(player,'DropBound')
    end
    if not data.position or not ((data.position-player.position):length() <= 112) then
        return failure(player,'DropNoGround')
    end
    local record, previousDrop = item.type.record(item), nil
    if record.mwscript and record.mwscript ~= '' then
        local script = world.mwscript.getLocalScript(item)
        if not script then return failure(player,'DropUnsupported') end
        previousDrop = script.variables.onpcdrop
    end
    -- The unloaded inventory mesh is measured at its starting transform. Place
    -- the centre of its bottom face on the player's verified floor contact.
    local box = item:getBoundingBox()
    local offset = box.center - item.startingPosition - util.vector3(0,0,box.halfSize.z)
    if box.halfSize.x < 0 or box.halfSize.y < 0 or box.halfSize.z < 0 then
        return failure(player,'DropUnsupported')
    end
    local portion = item
    if item.count > data.amount then
        local ok, fragment = pcall(item.split,item,data.amount)
        if not ok then return failure(player,'DropUnavailable') end
        portion = fragment
    end
    local variables
    local ok,reason = pcall(function()
        if previousDrop ~= nil then
            -- No MWScript tick runs between this write and the queued teleport.
            -- Flag only the outgoing instance, just as the native drop does.
            local script = world.mwscript.getLocalScript(portion)
            if not script or script.variables.onpcdrop == nil then return 'DropUnsupported' end
            variables = script.variables
            variables.onpcdrop = 1
        end
        portion:teleport(player.cell,data.position-offset,{rotation=item.startingRotation})
    end)
    if not ok or reason then
        if variables then variables.onpcdrop=previousDrop end
        if portion ~= item then portion:moveInto(player) end
        failure(player,ok and reason or 'DropUnavailable')
    end
end

return {eventHandlers={RequiemInventoryDrop=drop}}
