---@omw-context player
-- Optional native-trigger owner. Never patch a third-party UI or control camera/pause.
local async=require('openmw.async')
local core=require('openmw.core')
local input=require('openmw.input')
local storage=require('openmw.storage')
local types=require('openmw.types')
local self=require('openmw.self')
local ui=require('openmw.ui')
local I=require('openmw.interfaces')
local common=require('scripts.RequiemUI.common')
local menu=require('scripts.RequiemUI.navigation_menu')
local closer=require('scripts.RequiemUI.menu_closer')
local gameplayInput=require('scripts.Requiem.gameplay_input')
local chargenProgress=require('scripts.Requiem.chargen_progress')
local pollKeys=require('scripts.Requiem.poll_menu_keys')
local L=core.l10n('RequiemUI')
local settings=storage.playerSection(common.settingsGroupKey)
local ownsOverride, warned, initialized = false,false,false
local held={}
local pendingOpenFrames
local Player,Actor=types.Player,types.Actor
local directionNames={'UpArrow','DownArrow','LeftArrow','RightArrow','W','A','S','D'}
local keyNames={'Escape','Enter','NP_Enter'}
for _,name in ipairs(directionNames) do keyNames[#keyNames+1]=name end
local nativeChoices={Inventory=true,Magic=true,Map=true}
gameplayInput.registerMenu('RequiemUI_Navigation',menu.isOpen)
local function controlsAllowed()
    return Player.getControlSwitch(self,Player.CONTROL_SWITCH.Controls) ~= false
end
local function conflict()
    return core.contentFiles.has('UiModes.omwscripts') or core.contentFiles.has('UiModes.omwscripts.esp')
end
local function desired()
    return settings:get(common.hubEnabledSettingKey) ~= false and not conflict()
end
local function close() pendingOpenFrames=nil;menu.close() end
local function apply()
    local enabled=desired()
    if not enabled then
        close()
        if ownsOverride then I.Controls.overrideUiControls(false);ownsOverride=false end
    elseif not ownsOverride then
        I.Controls.overrideUiControls(true);ownsOverride=true
    end
    if settings:get(common.hubEnabledSettingKey) ~= false and conflict() and not warned then
        warned=true;ui.showMessage(L('NavigationUiModesConflict'))
    end
end
local function allowedWindows() return I.UI.getWindowsForMode('Interface') end
local function available(id)
    if not ownsOverride or not controlsAllowed() or Actor.isDead(self) then return false end
    if id=='Perks' then
        local owner=I.RequiemPerkMenu
        if not allowedWindows()[I.UI.WINDOW.Stats] or not owner or type(owner.show)~='function'
            or type(owner.canOpen)~='function' or type(owner.isAvailable)~='function' then return false end
        local ok,value=pcall(owner.isAvailable)
        return ok and value==true
    end
    if not nativeChoices[id] then return false end
    -- The public API returns a name -> name set. Normalize its truthy entry
    -- here; comparing it with boolean true rejects every native window.
    return not not allowedWindows()[I.UI.WINDOW[id]]
end
local function canOpen()
    if not ownsOverride or not controlsAllowed() or Actor.isDead(self) or not gameplayInput.menuAllowed() then return false end
    for _,id in ipairs({'Perks','Inventory','Magic','Map'}) do if available(id) then return true end end
    return false
end
local function show()
    pendingOpenFrames=nil
    if not canOpen() then return false end
    for _,name in ipairs(keyNames) do
        local code=input.KEY[name]
        if input.isKeyPressed(code) then held[code]=true end
    end
    return menu.show()
end
local function choose(id)
    if not menu.isOpen() or I.UI.getMode() ~= 'Interface' or not available(id) then return false end
    close()
    -- close removed only our focused Interface. Another owner can intervene;
    -- never clear that owner's stack to show the chosen destination.
    if I.UI.getMode() ~= nil then return false end
    if id=='Perks' then
        local owner=I.RequiemPerkMenu
        local ok,ready=pcall(owner.canOpen)
        if ok and ready==true then ok,ready=pcall(owner.show) end
        if not ok or ready~=true then
            -- Restore only our picker when the existing perk owner declined or
            -- cleaned up a failed open. Never replace a newly acquired mode.
            if I.UI.getMode()==nil then show() end
            return false
        end
    elseif id=='Inventory' or id=='Magic' then
        local owner = I['Requiem'..id..'Window']
        if owner and owner.open then
            if owner.open() ~= true then
                if I.UI.getMode()==nil then show() end
                return false
            end
        else
            I.UI.addMode('Interface',{windows={I.UI.WINDOW[id]}})
        end
    else I.UI.addMode('Interface',{windows={I.UI.WINDOW[id]}}) end
    return true
end
menu.configure{available=available,choose=choose,close=close}
local function inventory()
    if closer.closeCurrent() then pendingOpenFrames=nil;return end
    if not ownsOverride or not controlsAllowed() then return end
    if pendingOpenFrames then pendingOpenFrames=nil;return end
    if menu.isOpen() then close();return end
    local mode=I.UI.getMode()
    if mode==nil then
        if canOpen() then
            -- Allow one complete frame of input polling before acquiring
            -- Interface. A close-on-press mod (e.g. tabToClose) must observe
            -- the opening press while there is still no window to close.
            -- Keep the native Inventory trigger, including remapped keys.
            pendingOpenFrames=2
        end
    elseif mode=='Interface' or mode=='Container' then I.UI.removeMode(mode) end
end
local function journal()
    if not ownsOverride or not controlsAllowed() then return end
    pendingOpenFrames=nil
    local mode=I.UI.getMode()
    if mode=='Journal' then I.UI.removeMode('Journal')
    elseif gameplayInput.menuAllowed() and allowedWindows()[I.UI.WINDOW.Magic] then
        I.UI.addMode('Journal')
    end
end
local function quickKeys()
    if not ownsOverride or not controlsAllowed() then return end
    pendingOpenFrames=nil
    if I.UI.getMode()=='QuickKeysMenu' then I.UI.removeMode('QuickKeysMenu')
    elseif not gameplayInput.menuAllowed() then return
    elseif Player.isWerewolf(self) then ui.showMessage(core.getGMST('sWerewolfRefusal'))
    elseif chargenProgress.isGameplayReady() then
        I.UI.addMode('QuickKeysMenu')
    end
end
for id,fn in pairs({Inventory=inventory,Journal=journal,QuickKeysMenu=quickKeys}) do
    input.registerTriggerHandler(id,async:callback(fn))
end
settings:subscribe(async:callback(function(_,key)
    if key==nil or key==common.hubEnabledSettingKey then apply() end
end))
local function onKeyPress(event)
    if not event or not event.code or held[event.code] then return end
    held[event.code]=true
    if ownsOverride then menu.onKeyPress(event) end
end
local function reset()
    close();held={};closer.resetInput();initialized=true;apply()
end
return {
    interfaceName='RequiemUINavigation',
    interface={isEnabled=function() return ownsOverride end,show=show,close=close,isOpen=menu.isOpen,
        isMenuCloseEnabled=closer.isEnabled},
    engineHandlers={
        onInit=reset,onLoad=reset,
        onInactive=function()
            close();held={};closer.resetInput();initialized=false
            if ownsOverride then I.Controls.overrideUiControls(false);ownsOverride=false end
        end,
        onFrame=function()
            if not initialized then reset() end
            for code in pairs(held) do if not input.isKeyPressed(code) then held[code]=nil end end
            if closer.onFrame() then pendingOpenFrames=nil end
            if pendingOpenFrames then
                if not canOpen() then pendingOpenFrames=nil
                else
                    pendingOpenFrames=pendingOpenFrames-1
                    if pendingOpenFrames==0 then show() end
                end
            end
            if menu.isOpen() and (not controlsAllowed() or Actor.isDead(self)) then close() end
            menu.onFrame()
            if menu.isOpen() then pollKeys(keyNames,held,onKeyPress,menu.isOpen) end
        end,
        onKeyPress=onKeyPress,
        onKeyRelease=function(event) if event and event.code then held[event.code]=nil end end,
    },
    eventHandlers={UiModeChanged=function()
        if I.UI.getMode()~=nil then pendingOpenFrames=nil end
        menu.onModeChanged()
    end},
}
