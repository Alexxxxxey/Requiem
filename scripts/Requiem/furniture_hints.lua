---@omw-context player
-- Furniture keeps its native rebound actions and camera/control ownership.
-- This is only a non-picking presentation of those controls.
local core=require('openmw.core')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local L=core.l10n('Requiem')
local M={}

function M.new(kind,isReady)
    assert(kind=='bed' or kind=='chair')
    local surface,width,height
    local function destroy()
        if surface then surface.destroy();surface=nil end
        width,height=nil,nil
    end
    local function update()
        if not isReady() or I.UI.getMode() or not I.UI.isHudVisible() or core.isWorldPaused()then
            destroy();return
        end
        local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Notification')
        local layer=index and ui.layers[index]
        local size=layer and layer.size or ui.screenSize()
        if surface and width==size.x and height==size.y then return end
        if not surface then
            surface=require('scripts.Requiem.loadout_action_hints').new{layer='Notification',singleRow=true}
        end
        local rows={}
        rows[#rows+1]={id='furnitureSleep',keyLabel=L('FurnitureWaitControl'),
            label=L(kind=='bed' and 'FurnitureSleepAction' or 'FurnitureWaitAction'),width=320}
        rows[#rows+1]={id='furnitureStand',keyLabel=L('FurnitureStandControl'),label=L('FurnitureStandAction'),width=320}
        rows[#rows+1]={id='furnitureOrbit',keyLabel=false,label=L('FurnitureOrbitHint'),width=360}
        -- Native binding letters are not exposed by stock Lua. Use the control
        -- names, never guessed E/T keys. Do not install a parallel input route.
        surface.update(size,rows)
        width,height=size.x,size.y
    end
    return {update=update,destroy=destroy}
end

return M
