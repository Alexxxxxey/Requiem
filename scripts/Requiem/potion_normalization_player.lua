---@omw-context player
-- Real-time requests also cover paused inventory/menu acquisition and load.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local storage = require('openmw.storage')
local cfg = require('scripts.Requiem.balance_config').alchemyMvp.normalization
local section = storage.globalSection('RequiemPotionNormalization')
local receipts, seen, inventoryDirty, nextScan = {}, {}, false, 0
local function marked(item)
    local markerId=section:get('markerId')
    return markerId and item and item:isValid() and types.Potion.objectIsInstance(item)
        and string.lower(tostring(types.Item.itemData(item).soul or ''))==string.lower(markerId)
end
local function transferStolen(receipt)
    local ctx=I.InventoryExtender and I.InventoryExtender.getContext()
    local map=ctx and ctx.stolenItems
    local victims=map and map[receipt.sourceRecordId]
    if not victims then return end
    local destination=map[receipt.targetRecordId] or {}
    local remaining=receipt.count
    local keys={}
    for id,count in pairs(victims) do if count>0 then keys[#keys+1]=id end end
    table.sort(keys)
    for _,victim in ipairs(keys) do
        local count=math.min(remaining,victims[victim])
        if count>0 then
            destination[victim]=(destination[victim] or 0)+count
            victims[victim]=victims[victim]-count
            remaining=remaining-count
            if victims[victim]<=0 then victims[victim]=nil end
        end
        if remaining==0 then break end
    end
    if next(victims)==nil then map[receipt.sourceRecordId]=nil end
    if next(destination) then map[receipt.targetRecordId]=destination end
end
local function update()
    for _,receipt in ipairs(receipts) do
        if not seen[receipt.serial] then transferStolen(receipt);seen[receipt.serial]=true end
    end
    receipts={}
    if inventoryDirty then
        if I.InventoryExtender and I.InventoryExtender.update then I.InventoryExtender.update() end
        inventoryDirty=false
    end
    if cfg.enabled==true and core.getRealTime()>=nextScan then
        nextScan=core.getRealTime()+cfg.scanIntervalSeconds
        core.sendGlobalEvent('RequiemNormalizePotionsScan',{actor=self.object})
    end
end
if I.InventoryExtender then
    if I.InventoryExtender.registerCellContentModifier then
        I.InventoryExtender.registerCellContentModifier('RequiemPotionNormalization',function(cell,row)
            if marked(row and row.item) then
                -- Public IE modifiers hide provisional icons/text while the
                -- original alias still owns the usable quantity.
                return {type=ui.TYPE.Widget,props={visible=false},content=ui.content{}}
            end
        end)
    end
    if I.InventoryExtender.registerRowUseHandler then
        I.InventoryExtender.registerRowUseHandler('RequiemPotionNormalization',function(row)
            if marked(row and row.item) then return false end
        end)
    end
    if I.InventoryExtender.registerRowPickupHandler then
        I.InventoryExtender.registerRowPickupHandler('RequiemPotionNormalization',function(row)
            if marked(row and row.item) then return false end
        end)
    end
end
return {
    interfaceName='RequiemPotionNormalization',
    interface={isPendingItem=marked},
    engineHandlers={
        onFrame=update,
        onConsume=function(item)
            if marked(item) then core.sendGlobalEvent('RequiemNormalizationCarrierConsumed',
                {item=item,itemId=tostring(item.id),targetRecordId=item.recordId,
                    markerId=section:get('markerId'),remaining=item.count}) end
        end,
        onSave=function() return {receipts=receipts,seen=seen,inventoryDirty=inventoryDirty} end,
        onLoad=function(s)
            s=s or {};receipts=s.receipts or {};seen=s.seen or {};inventoryDirty=s.inventoryDirty==true
            nextScan=0
        end,
    },
    eventHandlers={
        RequiemNormalizedPotions=function(d)
            if d and not seen[d.serial] then receipts[#receipts+1]=d;inventoryDirty=true end
        end,
        RequiemNormalizationInventoryChanged=function() inventoryDirty=true end,
    },
}
