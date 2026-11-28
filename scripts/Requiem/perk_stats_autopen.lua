---@omw-context player
-- One owner for the configured action and explicit navigation-menu opening.
local I=require('openmw.interfaces')
local types=require('openmw.types')
local self=require('openmw.self')
local balance=require('scripts.Requiem.balance_config')
local common=require('scripts.Requiem.guard_common')
local gameplayInput=require('scripts.Requiem.gameplay_input')
local menu=require('scripts.Requiem.perk_constellation_preview')
gameplayInput.registerMenu('RequiemPerks',menu.isOpen)
local enabled=(((balance.perks or {}).perkMenuHotkey or {}).enabled~=false)
local wasPressed=false
local function chargenReady()
    local leveling=I.RequiemLeveling
    if not leveling or type(leveling.getState)~='function' then return false end
    local ok,state=pcall(leveling.getState)
    return ok and type(state)=='table' and state.classProfileConfirmed==true
end
local function isAvailable()
    if not menu.isEnabled() or not chargenReady() then return false end
    if types.Player and types.Player.isCharGenFinished then
        local ok,finished=pcall(types.Player.isCharGenFinished,self)
        if not ok then return false end
        if not finished then
            -- Native Stats unlocks before the papers. The starting perk menu
            -- follows Inventory so it opens alongside the tutorial equipment.
            if not I.UI or type(I.UI.getWindowsForMode)~='function' or not I.UI.WINDOW then return false end
            local permitted,windows=pcall(I.UI.getWindowsForMode,'Interface')
            return permitted and windows and not not windows[I.UI.WINDOW.Inventory] or false
        end
    end
    return true
end
local function canOpen()
    return isAvailable() and not menu.isOpen() and I.UI and I.UI.getMode
        and I.UI.getMode()==nil or false
end
local function show(options)
    -- Explicit navigation must not toggle an already open window or replace a
    -- foreign mode. The dedicated action below is also gameplay-only.
    if not canOpen() then return false end
    return menu.show(options)
end
local function onUpdate()
    if not enabled then return end
    local pressed=gameplayInput.booleanAction(common.perkMenuActionKey)
    if pressed and not wasPressed and chargenReady() then menu.show() end
    wasPressed=pressed
end
return {
    interfaceName='RequiemPerkMenu',
    interface={isAvailable=isAvailable,canOpen=canOpen,show=show,isOpen=menu.isOpen},
    eventHandlers={RequiemOpenPerkPreview=function()menu.show()end},
    engineHandlers={onUpdate=onUpdate,onFrame=menu.onFrame,onKeyPress=menu.onKeyPress,onKeyRelease=menu.onKeyRelease,
        onMouseWheel=menu.onMouseWheel,onLoad=menu.close,onInactive=menu.close},
}
