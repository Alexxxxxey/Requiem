---@omw-context player
-- Shared favorite sources, owned window and character-specific optional hotkeys.
local core = require('openmw.core')
local input = require('openmw.input')
local storage = require('openmw.storage')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local ui = require('openmw.ui')
local animation = require('openmw.animation')
local chords = require('scripts.RequiemUI.favorites_bindings')
local catalog = require('scripts.RequiemUI.favorites_catalog')
local menu = require('scripts.RequiemUI.favorites_menu')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local pollKeys = require('scripts.Requiem.poll_menu_keys')
local chargenProgress = require('scripts.Requiem.chargen_progress')
local L = core.l10n('RequiemUI')
local bindings = chords.new()
local customBindings = storage.playerSection('OMWInputBindings')
local held, initialized, refreshTime = {}, false, 0
local changingWindow = false
local movementKeys = {'W','A','S','D'}
gameplayInput.registerMenu('RequiemUI_Favorites', menu.isOpen)

local reserved = {}
for _, name in ipairs({'W','A','S','D','E','Escape','Enter','NP_Enter','Tab','Grave','F1','F5','F8','F9','PrintScreen','Pause',
    'LeftShift','RightShift','LeftCtrl','RightCtrl','LeftAlt','RightAlt','LeftSuper','RightSuper'}) do
    local ok, code = pcall(function() return input.KEY[name] end)
    if ok and code then reserved[code] = true end
end
local function keyName(code)
    local ok, value = pcall(input.getKeyName, code)
    return ok and value and value ~= '' and value or tostring(code)
end
local function label(id)
    return chords.label(bindings.get(id), keyName) or L('FavoritesNoBinding')
end
local function conflict(chord)
    if not chord or reserved[chord.code] then return 'FavoritesReservedKey' end
    -- OpenMW's inputBinding renderer ignores modifiers. A stored K also
    -- responds to Ctrl+K, so both must be protected here.
    for _, binding in pairs(customBindings:asTable()) do
        if type(binding) == 'table' and binding.device == 'keyboard' and binding.button == chord.code then
            return 'FavoritesControlConflict', {key=keyName(chord.code)}
        end
    end
end
local function message(key, params) ui.showMessage(L(key, params)) end
local function gameModeAllowed()
    local mode = I.UI and I.UI.getMode()
    return mode == nil or (menu.isOpen() and mode == 'QuickKeysMenu')
end
local function blockedReason()
    if not I.UI or not gameModeAllowed() or core.isWorldPaused() then return 'FavoritesUnavailableNow' end
    local Actor, Player = types.Actor, types.Player
    if Actor.isDead(self) then return 'FavoritesUnavailableNow' end
    -- canMove is getMaxSpeed > 0, which also rejects overencumbered actors.
    -- Inventory selection/use must remain available at zero movement speed.
    -- Read the actual incapacitation owners instead of using movement as a proxy.
    local paralyze = Actor.activeEffects(self):getEffect('paralyze')
    if paralyze and (tonumber(paralyze.magnitude) or 0) > 0 then return 'FavoritesParalyzed' end
    local fatigue = Actor.stats.dynamic.fatigue(self)
    local knockout = I.Combat and I.Combat.requiemNativeKnockout
    if fatigue.current < 0 or fatigue.base == 0
        or (knockout and knockout.isActive()) then return 'FavoritesKnockedDown' end
    for _, group in ipairs({'knockdown','knockout','swimknockdown','swimknockout'}) do
        if animation.isPlaying(self, group) then return 'FavoritesKnockedDown' end
    end
    for _, name in ipairs({'Controls','Fighting','Magic'}) do
        local switch = Player.CONTROL_SWITCH[name]
        if switch and Player.getControlSwitch(self, switch) == false then return 'FavoritesControlsBlocked' end
    end
    -- Native mouseRelease reaches Lua before the input action is resampled;
    -- playercontrols also leaves controls.use unchanged while a menu is open.
    -- Those values guard gameplay hotkeys, not a click/confirmation in our UI.
    if not menu.isOpen() then
        if input.getBooleanActionValue('Use') then return 'FavoritesReleaseUse' end
        if self.controls.use and self.controls.use ~= self.ATTACK_TYPE.NoAttack then return 'FavoritesFinishAttack' end
    end
    if I.RequiemGuard and I.RequiemGuard.getState() ~= 'IDLE' then return 'FavoritesLowerGuard' end
    if I.RequiemCastingController and I.RequiemCastingController.getMode() ~= 'none'
        or I.RequiemStaffCasting and I.RequiemStaffCasting.isBusy()
        or I.OSSC and I.OSSC.isCasting and I.OSSC.isCasting()
        or I.RequiemChannelAnimation and I.RequiemChannelAnimation.isActive() then return 'FavoritesFinishCasting' end
end
local function activate(id)
    local reason = blockedReason()
    if reason then message(reason); return false end
    -- A favorite key is a selection, never an OSSC quick-cast request. The
    -- public short veto also covers reversed callback order for native slots.
    if I.OSSC and I.OSSC.cancelPendingQuickkey then
        local ok = pcall(I.OSSC.cancelPendingQuickkey)
        if not ok then message('FavoritesActionFailed'); return false end
    end
    -- Keep the native Favorites view and its selection/scroll while using
    -- entries. Public UseItem is queued; the normal refresh reads its eventual
    -- quantity/equipment result without predicting success or reopening UI.
    local ok, reason = catalog.activate(id)
    if not ok and reason ~= 'consumption' then
        message(reason == 'missing' and 'FavoritesMissing' or reason == 'unsupported'
            and 'FavoritesUnsupported' or 'FavoritesActionFailed')
    end
    return ok
end
menu.configure({
    snapshot=catalog.snapshot,
    bindingLabel=label,
    activate=activate,
    assign=function(id, event)
        local chord = chords.chord(event)
        local reason, params = conflict(chord)
        -- Clearing the highlighted row's own assignment is safe even when
        -- another mod has since claimed that key.
        if reason and bindings.find(event) ~= id then return false, reason, params end
        for _, entry in ipairs(catalog.snapshot().entries) do
            if entry.id == id then return bindings.assign(id, event) end
        end
        return false, 'FavoritesMissing'
    end,
    unbind=function(id) bindings.clear(id) end,
})

local function resetInput()
    held = {}
    for _, chord in pairs(bindings.save()) do
        if input.isKeyPressed(chord.code) then held[chord.code] = true end
    end
    initialized, refreshTime = true, 0
end
local function entryAllowed()
    return not types.Actor.isDead(self)
        and types.Player.getControlSwitch(self, types.Player.CONTROL_SWITCH.Controls) ~= false
        and not types.Player.isWerewolf(self) and chargenProgress.isGameplayReady()
end
local function requestOpen()
    if not entryAllowed() or not gameplayInput.menuAllowed() or menu.isOpen() then return false end
    I.UI.addMode('QuickKeysMenu')
    return true
end
local function showNative()
    -- The public replacement callback runs after the native trigger selected
    -- QuickKeysMenu, preserving its actual keyboard/controller remapping.
    -- Refuse a foreign underlying menu; never drop another owner's stack.
    if I.UI.getMode() ~= 'QuickKeysMenu' then return end
    if not menu.isOpen() then
        changingWindow = true
        resetInput()
        -- Any ordinary key can assign a row or be the remapped native opener.
        for _, code in pairs(input.KEY) do
            if input.isKeyPressed(code) then held[code] = true end
        end
    end
    -- UI invokes show before its deferred Unpause when returning from Console.
    -- Entry requests and actual selection retain their independent pause gates.
    if #I.UI.modes > 1 or not entryAllowed() then
        I.UI.removeMode('QuickKeysMenu');return
    end
    if not menu.show() and I.UI.getMode() == 'QuickKeysMenu' then I.UI.removeMode('QuickKeysMenu') end
end
-- QuickKeys is the window ID; QuickKeysMenu is its native mode. Register once
-- per attached host, independently of the optional navigation-picker setting.
I.UI.registerWindow(I.UI.WINDOW.QuickKeys, showNative, function()
    if menu.isOpen() then changingWindow = true end
    menu.hide()
end)
local function onKeyPress(event)
    if not initialized then resetInput() end
    if not event or not event.code or held[event.code] then return end
    held[event.code] = true
    -- OpenMW may deliver the raw opener/closer after the native window action,
    -- even if SDL already received its release in the same input batch.
    if changingWindow then return end
    if menu.isOpen() then menu.onKeyPress(event); return end
    if not gameplayInput.allowed() then return end
    local id = bindings.find(event)
    if not id then return end
    local reason, params = conflict(bindings.get(id))
    if reason then message(reason, params); return end
    activate(id)
end
local function onFrame(dt)
    if not initialized then resetInput() end
    for code in pairs(held) do if not input.isKeyPressed(code) then held[code] = nil end end
    -- GUI text entry can consume key events while physical bindings stay down.
    -- Discard those presses even if the menu closes before Lua sees an event.
    if not gameplayInput.allowed() then
        for _, chord in pairs(bindings.save()) do
            if input.isKeyPressed(chord.code) then held[chord.code] = true end
        end
    end
    if menu.isOpen() then pollKeys(movementKeys, held, onKeyPress, menu.isOpen) end
    changingWindow = false
    menu.onFrame(dt)
    if menu.isOpen() then
        refreshTime = refreshTime + math.max(0, tonumber(dt) or 0)
        if refreshTime >= .5 then refreshTime = 0; menu.refresh() end
    else refreshTime = 0 end
end
local function load(data)
    menu.close()
    changingWindow = false
    bindings.load(type(data) == 'table' and data.bindings or nil, reserved)
    catalog.loadRestacks(type(data) == 'table' and data.restacks or nil)
    resetInput()
end
return {
    interfaceName='RequiemFavorites',
    interface={show=requestOpen, close=menu.close, isOpen=menu.isOpen,
        sourceItemId=catalog.sourceItemId,equipInventoryItem=catalog.equipInventoryItem},
    eventHandlers={RequiemOpenFavorites=requestOpen},
    engineHandlers={
        onInit=function() load(nil) end,
        onLoad=load,
        onSave=function() return {bindings=bindings.save(), restacks=catalog.saveRestacks()} end,
        onInactive=function()
            menu.close()
            catalog.clearPendingRestacks()
            held={}; initialized=false
        end,
        onUpdate=catalog.finishRestacks,
        onFrame=onFrame,
        onKeyPress=onKeyPress,
        onKeyRelease=function(event)
            if event and event.code then held[event.code] = nil end
        end,
        onMouseWheel=menu.onMouseWheel,
    },
}
