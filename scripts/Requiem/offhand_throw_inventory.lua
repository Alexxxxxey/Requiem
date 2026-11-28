-- Inventory Extender adapter for the existing PLAYER offhand throw owner.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local Actor,Weapon=types.Actor,types.Weapon
local SLOT=Actor.EQUIPMENT_SLOT
local selected,elapsed,installed=nil,0,false
local previousMode,contextSent=nil,false
local revision,pendingClear=0,nil
local M={}
local function valid(item)
    local ok,result=pcall(function()
        return item and item:isValid() and item.count>0 and item.parentContainer==self.object
            and Weapon.objectIsInstance(item) and Weapon.record(item).type==Weapon.TYPE.MarksmanThrown
    end)
    return ok and result==true
end
local function refresh()
    if I.InventoryExtender and type(I.InventoryExtender.update)=='function' then I.InventoryExtender.update() end
end
local function install()
    local ie=I.InventoryExtender
    if installed or not ie or type(ie.registerRowUseHandler)~='function'
        or type(ie.registerEquippedOverride)~='function' then return end
    ie.registerRowUseHandler('RequiemOffhandThrow',function(row,ctx,windowType)
        -- Trade/container rows retain IE's native transfer and pickpocket rules.
        if cfg.enabled and windowType=='Inventory' and I.UI and I.UI.getMode()=='Interface'
            and row and not row.isBartered and valid(row.item) then
            core.sendGlobalEvent('RequiemOffhandThrowSelect',{actor=self.object,item=row.item})
            return false
        end
    end)
    ie.registerEquippedOverride('RequiemOffhandThrow',function(item,actor)
        -- IE's own Inventory passes the Self wrapper, whereas event/ownership
        -- APIs pass its LObject. Cross-usertype equality is not guaranteed.
        if cfg.enabled and (actor==self or actor==self.object)
            and item==selected and valid(item) then return true end
    end)
    installed=true
end
function M.getSelected()
    return cfg.enabled and valid(selected) and not Actor.getEquipment(self,SLOT.Ammunition) and selected or nil
end
function M.update(dt)
    install()
    local mode=I.UI and I.UI.getMode()
    if not contextSent or mode~=previousMode then
        contextSent=true;previousMode=mode
        core.sendGlobalEvent('RequiemOffhandThrowInventoryContext',{actor=self.object,mode=mode})
    end
    if pendingClear and Actor.getEquipment(self,SLOT.Ammunition)~=pendingClear.ammo then
        core.sendGlobalEvent('RequiemOffhandThrowInventoryContext',{actor=self.object,mode=mode,
            selectionRevision=pendingClear.revision,ammoCleared=true})
        pendingClear=nil
    end
    elapsed=elapsed+(dt or 0)
    if dt~=0 and elapsed<cfg.selectionPollSeconds then return end
    elapsed=0
    if selected and (not valid(selected) or (not pendingClear and Actor.getEquipment(self,SLOT.Ammunition))) then
        core.sendGlobalEvent('RequiemOffhandThrowSelect',
            {actor=self.object,item=nil,expectedItem=selected,revision=revision})
        selected=nil;refresh()
    end
end
function M.reset()
    selected=nil;pendingClear=nil;revision=0;elapsed=0;contextSent=false;previousMode=nil
    refresh()
end
M.eventHandlers={RequiemOffhandThrowSelection=function(data)
    if type(data)~='table' then return end
    if data.reset then revision=0 end
    if type(data.revision)~='number' or data.revision<revision then return end
    revision=data.revision;pendingClear=nil
    local item=type(data)=='table' and data.item or nil
    selected=valid(item) and item or nil
    if selected and data.clearAmmo==true then
        local equipment=Actor.getEquipment(self)
        if equipment[SLOT.Ammunition] and equipment[SLOT.Ammunition]==data.ammo then
            pendingClear={revision=revision,ammo=data.ammo}
            equipment[SLOT.Ammunition]=nil
            Actor.setEquipment(self,equipment)
        end
    end
    refresh()
end}
install()
return M
