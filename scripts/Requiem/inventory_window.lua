---@omw-context player
-- Personal inventory. Stock Container and Barter keep their own transfer contexts.
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local carriedItem = require('scripts.Requiem.carried_item')
local catalog = require('scripts.Requiem.inventory_catalog')
local bookReadRules = require('scripts.Requiem.book_read_rules')
local balance = require('scripts.Requiem.balance_config')
local offhand = balance.offhandThrowTest
local T = core.l10n('RequiemInventory')
local Actor = types.Actor
local pins = {}
local readBooks = {}
local preview = require('scripts.Requiem.inventory_preview')
local inspection = require('scripts.Requiem.item_inspection')
local host, view

local carried = carriedItem.visible

local function isThrown(item)
    return offhand.enabled and types.Weapon.objectIsInstance(item)
        and types.Weapon.record(item).type == types.Weapon.TYPE.MarksmanThrown
end

local function rows(tab)
    local result={}
    local state=catalog.playerState(pins)
    for _,item in ipairs(Actor.inventory(self):getAll()) do
        if carried(item) then
            local row=catalog.present({id=item.id,item=item,count=item.count,detail=function()
                return carried(item) and catalog.detail(item) or ''
            end},tab,state)
            if row then result[#result+1]=row end
        end
    end
    return result
end

local function tabAvailability()
    local available={}
    for _,item in ipairs(Actor.inventory(self):getAll()) do
        if carried(item) then
            available.all=true
            available[carriedItem.category(item)]=true
            if pins[catalog.pinId(item,pins)] then available.favorites=true end
        end
    end
    return available
end

local function equipment(item)
    return types.Armor.objectIsInstance(item) or types.Weapon.objectIsInstance(item)
        or types.Clothing.objectIsInstance(item) or types.Light.objectIsInstance(item)
        or require('scripts.Requiem.security_tools').kind(item) ~= nil
end

local function scroll(item)
    return bookReadRules.isMagicScroll(item)
end

-- These UseItem handlers take a native or blank Interface mode of their own.
-- Release our browser before dispatch so a later frame cannot close their UI.
local function opensItemWindow(item)
    if types.Apparatus.objectIsInstance(item) then
        local lab=I.RequiemAlchemyMvp
        if lab and lab.canOpen and balance.alchemyMvp.enabled and balance.alchemyMvp.replaceNativeAlchemyUse then
            return lab.canOpen()
        end
        return true
    end
    if types.Book.objectIsInstance(item) then return true end
    if types.Repair.objectIsInstance(item) then
        return require('scripts.Requiem.smithing_tools').isHammer(item.recordId)
    end
    return types.Miscellaneous.objectIsInstance(item)
        and require('scripts.Requiem.enchanting_rules').soulInfo(item) ~= nil
end

local function use(item)
    if not host.isOpen() or not carried(item) then return false end
    if isThrown(item) then
        core.sendGlobalEvent('RequiemOffhandThrowSelect', {actor=self.object, item=item})
    elseif equipment(item) then
        local favorites = I.RequiemFavorites
        if favorites and favorites.equipInventoryItem then return favorites.equipInventoryItem(item) end
        local owner = I.RequiemEquipmentCompatibility
        if not owner then return false end
        if Actor.hasEquipped(self,item) or (owner.isSelectedTool and owner.isSelectedTool(item)) then
            return owner.requestUnequip(item)
        end
        return owner.requestEquip(item)
    elseif scroll(item) then
        Actor.setSelectedEnchantedItem(self,item)
    else
        local consumption = I.RequiemConsumption
        if consumption then
            local used = consumption.requestUse(item)
            if used ~= nil then return used end
        end
        if opensItemWindow(item) then host.close() end
        core.sendGlobalEvent('UseItem', {object=item, actor=self.object})
    end
    return true
end

local function togglePin(item)
    if not host.isOpen() or not carried(item) then return false end
    local id = catalog.pinId(item,pins)
    pins[id] = not pins[id] or nil
    return true
end

local function dropMessage(key)
    require('openmw.ui').showMessage(T(key))
end

local function drop(row, amount)
    if not host.isOpen() or not row or not carried(row.item) or not self.cell or row.item.count~=row.count then return false end
    if self.controls.use ~= self.ATTACK_TYPE.NoAttack and Actor.getStance(self)==Actor.STANCE.Weapon
        and Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)==row.item then
        dropMessage('DropUnavailable');return false
    end
    local nearby = require('openmw.nearby')
    local v3 = require('openmw.util').vector3
    local yaw = self.rotation:getYaw()
    local origin = self.position + v3(0,0,32)
    local ahead = origin + v3(math.sin(yaw),math.cos(yaw),0)*48
    local terrain = {ignore=self,collisionType=nearby.COLLISION_TYPE.World + nearby.COLLISION_TYPE.HeightMap}
    local function floorAt(point)
        local hit = nearby.castRay(point,point-v3(0,0,128),terrain)
        if hit.hit and hit.hitNormal.z > 0.5 then return hit.hitPos end
    end
    local position
    if not nearby.castRay(origin,ahead,{ignore=self}).hit then position=floorAt(ahead) end
    position = position or floorAt(origin)
    if not position then dropMessage('DropNoGround');return false end
    core.sendGlobalEvent('RequiemInventoryDrop',{player=self.object,item=row.item,count=row.count,amount=amount,
        cellId=self.cell.id,position=position})
    return true
end

local function dropAction(row)
    if not row then return end
    return {label=T('Drop'),hintKey='R',quantity=row.count,run=function(n) return drop(row,n) end}
end

local function actions(row)
    if not row or not carried(row.item) then return {} end
    local item = row.item
    local label = 'Use'
    if isThrown(item) then label = row.equipped and 'RemoveOffhand' or 'Offhand'
    elseif equipment(item) then label = row.equipped and 'Unequip' or 'Equip'
    elseif scroll(item) then label = 'Select' end
    return {
        {label=T(label), hintKey='E', run=function() return use(item) end},
        {label=T(row.marked and 'Unpin' or 'Pin'), hintBinding='favorite', run=function() return togglePin(item) end},
        dropAction(row),
    }
end

view = require('scripts.Requiem.loadout_window_view').new({
    name='RequiemInventory', rememberTab=true, characterPreview=true, inventoryRows=true, title=T('Title'), tabs=catalog.tabs, rows=rows, actions=actions,
    activate=function(row) return row~=nil and use(row.item) end,
    tabAvailability=tabAvailability, dropAction=dropAction,
    columns=catalog.columns,
    toggleFavorite=function(row) return row and togglePin(row.item) end,
    close=function() return host.close() end,
    footer=catalog.footer,
})
host = require('scripts.Requiem.loadout_window_host').new('Inventory', view, preview)

local function copyMarks(source)
    local result = {}
    for id, marked in pairs(source or {}) do
        if type(id)=='string' and marked==true then result[id]=true end
    end
    return result
end

local function onUiModeChanged(data)
    if data.newMode ~= 'Book' and data.newMode ~= 'Scroll' then return end
    local book = data.arg
    if book and book:isValid() and types.Book.objectIsInstance(book) and not bookReadRules.isMagicScroll(book) then
        readBooks[book.recordId] = true
    end
end

return {
    interfaceName='RequiemInventoryWindow',
    interface={version=3,
        beginInspection=inspection.open, endInspection=inspection.close,
        updateInspection=inspection.update,
        open=host.open, close=host.close, isOpen=host.isOpen,
        getPinned=function() return copyMarks(pins) end,
        isBookRead=function(recordId) return readBooks[recordId]==true end},
    eventHandlers={RequiemInspectionFailed=inspection.failed, RequiemInventoryDropFailed=dropMessage, UiModeChanged=onUiModeChanged},
    engineHandlers={
        onFrame=host.onFrame, onMouseWheel=host.onMouseWheel, onKeyPress=host.onKeyPress, onKeyRelease=host.onKeyRelease,
        onInit=function() host.reset(); pins={}; readBooks={} end,
        onLoad=function(data)
            inspection.close()
            host.reset()
            preview.close(data and data.camera)
            pins=copyMarks(data and data.pins)
            readBooks=copyMarks(data and data.readBooks)
        end,
        onSave=function() return {pins=copyMarks(pins),readBooks=copyMarks(readBooks),camera=preview.savedCamera()} end,
        onInactive=function() inspection.close();host.reset() end,
    },
}
