---@omw-context player
local core = require('openmw.core')
local animation = require('openmw.animation')
local input = require('openmw.input')
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local self = require('openmw.self')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')
local picker = require('scripts.Requiem.item_picker_ui')
local carried = require('scripts.Requiem.carried_item')
local policy = require('scripts.Requiem.chest_rules')
local L = core.l10n('RequiemChest')
local key = 'RequiemChest'
local candidate, chest, reach, pending, host, containerIndex
local exchangeMode, profit, closeRequested = 'Container', nil, false
local tabHeldOnOpen
local permissionReleased
local serial, request = 0, 0
local view
local advertised, meshChecks, inspectedCell, nextScan = {}, {}, nil, 0
local directAllowed=false
local previousWindows, underlyingMode, underlyingWindows = {}, nil, nil

local function valid(target, mode)
    return target and target:isValid() and target ~= self.object and policy.canInspect(target, mode)
        and target.enabled and self.cell and target.cell and self.cell:isInSameSpace(target)
end

local function canOpen()
    return not I.InventoryExtender and not I.UI.getMode()
        and I.UI.getWindowsForMode('Interface').Inventory
        and not types.Actor.isDead(self) and not types.NPC.isWerewolf(self)
end

local function staticMesh(object)
    local record = types.Container.record(object)
    if record.isOrganic or (record.mwscript and record.mwscript ~= '') then return false end
    if animation.hasAnimation(object) then return not animation.hasGroup(object, 'containeropen') end
    -- Its mesh may not have loaded yet. Try again on a subsequent scan.
end

-- Animation is a local API. Advertise concrete references in the current
-- space for the GLOBAL activation handler, never infer eligibility from a
-- name/model substring. Unknown or freshly loaded references stay native.
local function updateCandidates()
    local menu = I.UI.getMode()
    if menu and not directAllowed and not next(advertised) then return end
    local now = core.getRealTime()
    if not menu and inspectedCell == self.cell and now < nextScan then return end
    if inspectedCell ~= self.cell then meshChecks = {} end
    local allowed = not menu and canOpen()
    inspectedCell, nextScan = self.cell, menu and 0 or now + .25
    local byId, objects, nearbyChecks = {}, {}, {}
    local changed = allowed ~= directAllowed
    directAllowed=allowed
    if allowed then
        for _, object in ipairs(nearby.containers) do
            local id = object.id
            local static = meshChecks[id]
            if static == nil and valid(object) then static = staticMesh(object) end
            nearbyChecks[id] = static
            if static then
                objects[#objects+1] = object
                byId[id] = true
                if not advertised[id] then changed = true end
            end
        end
    end
    if allowed then meshChecks = nearbyChecks end
    if not changed then
        for id in pairs(advertised) do if not byId[id] then changed=true;break end end
    end
    if changed then
        advertised = byId
        core.sendGlobalEvent('RequiemChestCandidates', {player=self.object, chests=objects, directAllowed=allowed})
    end
end

local function snapshotWindows(mode)
    local windows = {}
    for _, window in pairs(I.UI.getWindowsForMode(mode)) do
        if I.UI.isWindowVisible(window) then windows[#windows+1] = window end
    end
    return windows
end

local function ownsOverlay()
    local modes = I.UI.modes
    if not chest or modes[containerIndex] ~= exchangeMode then return false end
    if host == exchangeMode then return #modes == containerIndex end
    return #modes == containerIndex + 1 and modes[containerIndex + 1] == host
end

local function accessible()
    return valid(chest,exchangeMode) and (self.position-chest.position):length() <= reach
        and policy.isAccessible(chest,exchangeMode)
end

local function focused()
    return ownsOverlay() and accessible() and picker.keyboardAllowed(key)
end

local function stop()
    if chest then core.sendGlobalEvent('RequiemChestClosed', {player=self.object, session=serial}) end
    view.hide()
    picker.unregisterKeyboardMenu(key)
    chest, reach, pending, host, containerIndex = nil, nil, nil, nil, nil
    tabHeldOnOpen = nil
    permissionReleased, profit, closeRequested = nil, nil, false
end

local function leave()
    local target, lowerMode, lower = chest, underlyingMode, underlyingWindows
    underlyingWindows = nil
    if host ~= exchangeMode and ownsOverlay() then I.UI.removeMode(host) end
    if host == exchangeMode then
        -- Enabling an already-hidden current Container does not show its
        -- widget. Enter it with the normal widgets once for stock close.
        if I.UI.getMode() == exchangeMode then I.UI.removeMode(exchangeMode) end
        if I.UI.getMode() ~= lowerMode then stop(); return end
    elseif I.UI.getMode() ~= exchangeMode then stop(); return end
    stop()
    if valid(target,exchangeMode) then
        -- Restore the widgets before closing in the same update so OpenMW
        -- releases its temporary container model and plays any closing animation.
        I.UI.addMode(exchangeMode, {target=target})
    end
    I.UI.removeMode(exchangeMode)
    if lower and I.UI.getMode() == lowerMode then I.UI.addMode(lowerMode, {windows=lower}) end
end

local function close()
    if not ownsOverlay() then return end
    if exchangeMode=='Companion' then
        if pending or profit==nil then closeRequested=true; return end
        closeRequested=false
        if profit and profit<0 then
            view.confirm({title=L('CompanionTitle'),message=core.getGMST('sCompanionWarningMessage'),
                confirmLabel=core.getGMST('sCompanionWarningButtonOne'),cancelLabel=core.getGMST('sCompanionWarningButtonTwo')},
                function()
                    leave()
                    if I.UI.getMode()=='Dialogue' then I.UI.removeMode('Dialogue') end
                end)
            return
        end
    end
    leave()
end

local function permissionKnown()
    return exchangeMode=='Companion' or not policy.needsTheftPermission(chest) or permissionReleased ~= nil
end

local function rows(pane)
    local result = {}
    if not valid(chest,exchangeMode) then return result end
    local mine = pane == 'player'
    -- Wait for GLOBAL's quest permission only on containers that use one.
    if not mine and not permissionKnown() then return result end
    local theftRisk = not mine and exchangeMode~='Companion' and policy.takingIsTheft(self, chest, permissionReleased)
    local inventory = mine and types.Actor.inventory(self) or policy.inventory(chest)
    for _, item in ipairs(inventory:getAll()) do
        if item:isValid() and item.count > 0 and item.recordId ~= 'werewolfrobe' and types.Item.isCarriable(item)
            and (not mine or carried.visible(item)) then
            result[#result+1] = {item=item, id=item.id, count=item.count, theftRisk=theftRisk, detail=function()
                if not valid(chest,exchangeMode) or not item:isValid() then return '' end
                return require('scripts.Requiem.inventory_catalog').detail(item)
            end}
        end
    end
    return result
end

local function send(action, row, count, theftRisk)
    if not focused() or pending then return end
    request = request + 1
    pending = request
    core.sendGlobalEvent('RequiemChestTransfer', {player=self.object, chest=chest, session=serial,
        request=request, action=action, item=row and row.item, expected=row and row.count, count=count,
        theftRisk=theftRisk})
end

local function actions(row, pane)
    if not valid(chest,exchangeMode) or not row or not row.item:isValid() then return {} end
    local put = pane == 'player'
    local action = put and 'put' or 'take'
    return {{label=L(put and 'Put' or row.theftRisk and 'Steal' or 'Take'), enabled=not pending, quantity=row.count,
        run=function(count) send(action, row, count, row.theftRisk) end}}
end

view = require('scripts.Requiem.loadout_window_view').new{
    name=key, title=function() return L(exchangeMode=='Companion' and 'CompanionTitle' or valid(chest,exchangeMode) and policy.isCorpse(chest) and 'CorpseTitle' or 'Title') end,
    status=function()
        if exchangeMode~='Companion' or not valid(chest,exchangeMode) then return '' end
        local weight=L('CompanionLoad',{used=math.ceil(types.Actor.getEncumbrance(chest)),
            capacity=math.floor(types.Actor.getCapacity(chest))})
        return profit and weight..'   '..core.getGMST('sProfitValue')..' '..profit or weight
    end,
    initialPane='chest',
    panes={{id='player', label=core.l10n('RequiemLoadout')('PlayerInventory')},
        {id='chest', label=function() return valid(chest,exchangeMode) and I.RequiemActorIdentity.name(chest) or L('Title') end}},
    active=focused, close=close, rows=rows, actions=actions,
    offerActions=function()
        local known = valid(chest,exchangeMode) and permissionKnown()
        local ready = not pending and known
        local theftRisk = known and exchangeMode~='Companion' and policy.takingIsTheft(self, chest, permissionReleased)
        return {{label=L(theftRisk and 'StealAll' or 'TakeAll'), enabled=ready,
            run=function() send('all', nil, nil, theftRisk) end}}
    end,
}

local function show()
    local ok, err = pcall(view.show)
    if not ok then
        print('[Requiem:Chest] '..tostring(err))
        leave()
        return
    end
    picker.registerKeyboardMenu(key, view.isOpen, host)
    tabHeldOnOpen = host == 'Alchemy' and input.isKeyPressed(input.KEY.Tab)
end

local function filterDirectHost(target, mode)
    mode=mode or exchangeMode
    -- OpenMW applies Container's window visibility when it becomes the top
    -- mode. Merely changing the filter on an already visible one can leave
    -- its original widget on screen. Both actions run before the next render.
    I.UI.removeMode(mode)
    I.UI.addMode(mode, {target=target or chest, windows={}})
end

local function begin(target)
    -- OpenMW promotes an existing mode instead of stacking a duplicate.
    -- Use a free host so an Interface below this container stays in place.
    local modes = I.UI.modes
    local occupied = {}
    for _, mode in ipairs(modes) do occupied[mode] = true end
    host = exchangeMode
    -- Alchemy also accepts a targetless push with every widget suppressed.
    -- This keeps keyboard transfers available over Inventory + Favorites.
    for _, mode in ipairs({'Interface', 'QuickKeysMenu', 'Alchemy'}) do
        if not occupied[mode] then host = mode; break end
    end
    containerIndex = #modes
    underlyingMode = modes[containerIndex-1]
    underlyingWindows = previousWindows[underlyingMode]
    chest, reach = target, policy.reach(self, target)
    serial = serial + 1
    core.sendGlobalEvent('RequiemChestOpened', {player=self.object, chest=chest, session=serial,
        directHost=host == exchangeMode})
    if host == exchangeMode then
        -- All overlay modes belong to lower menus. Filter the two panels of
        -- the actual Container and keep its stack and target in place.
        filterDirectHost()
    else
        local wasHidden = not I.UI.isWindowVisible(exchangeMode)
        I.UI.addMode(host, {windows={}})
        if wasHidden then
            -- setPtr focuses the native Close button even in a hidden window.
            -- Uncover and cover the same Container before rendering: MyGUI
            -- releases the button on hide, and the loot model stays on the stack.
            I.UI.removeMode(host)
            I.UI.addMode(host, {windows={}})
        end
    end
    show()
end

local function frame(dt)
    updateCandidates()
    local top = I.UI.getMode()
    if not chest and (top == 'Interface' or top == 'QuickKeysMenu' or top == 'Alchemy') then
        previousWindows[top] = snapshotWindows(top)
    end
    -- Several target notifications may arrive before one frame. Only bind
    -- their last target, after the genuine mode also reached the theft observer.
    if candidate then
        local target = candidate
        candidate = nil
        if top == 'Container' or top == 'Companion' then
            if host == exchangeMode and chest == target then
                -- Our filter also announces this target. Retain any pending
                -- transfer. Reapply only if an external open showed the panels.
                if view.isOpen() and (I.UI.isWindowVisible(exchangeMode) or I.UI.isWindowVisible('Inventory')) then
                    filterDirectHost()
                end
            else
                if chest then stop() end
                if valid(target,top) and (top=='Companion' or not I.InventoryExtender) then
                    exchangeMode=top
                    begin(target)
                end
            end
        end
    end
    if not chest then return end
    local modes = I.UI.modes
    if ownsOverlay() then
        if not accessible() then leave();return end
        if not view.isOpen() then
            if host == exchangeMode then filterDirectHost() end
            show()
        end
        if closeRequested and not pending and profit~=nil then close() end
        if view.isOpen() then view.onFrame(dt) end
    elseif #modes == containerIndex and modes[containerIndex] == exchangeMode then
        -- Escape may pop the invisible host before our key callback.
        if exchangeMode=='Companion' and (pending or profit==nil or profit and profit<0) then
            I.UI.addMode(host,{windows={}})
            close()
        else leave() end
    elseif modes[containerIndex] == exchangeMode and (host == exchangeMode or modes[containerIndex + 1] == host) then
        if view.isOpen() then view.hide();picker.unregisterKeyboardMenu(key) end
    else
        if host == exchangeMode and #modes == containerIndex - 1 and I.UI.getMode() == underlyingMode and valid(chest,exchangeMode) then
            -- Escape already removed the directly hosted Container while its
            -- panels were hidden. Allow the model to run its stock onClose.
            leave()
            return
        elseif #modes == 0 then
            -- A foreign setMode(nil) dropped both our host and Container but
            -- left the host's hidden windows in effect. Clear that filter in
            -- one UI update, without reopening or rebinding any game object.
            I.UI.addMode('Interface')
            I.UI.removeMode('Interface')
        end
        stop()
    end
end

local function reset()
    stop()
    if directAllowed or next(advertised) then
        core.sendGlobalEvent('RequiemChestCandidates', {player=self.object, chests={}})
    end
    directAllowed=false
    candidate, previousWindows, underlyingMode, underlyingWindows = nil, {}, nil, nil
    advertised, meshChecks, inspectedCell, nextScan = {}, {}, nil, 0
end

return {
    engineHandlers={onFrame=frame,
        _onUiModeChanged=function(_,target)
            -- Scripted opens and death-animation admission still belong to OpenMW.
            -- Mask their admitted target at mode entry, before the public notification.
            if not chest and target and I.UI.getMode()=='Container'
                and not I.InventoryExtender and valid(target) and policy.isCorpse(target)
                and (I.UI.isWindowVisible('Container') or I.UI.isWindowVisible('Inventory')) then
                filterDirectHost(target,'Container')
            end
        end, onKeyPress=function(e) if focused() then view.onKeyPress(e) end end,
        onKeyRelease=function(e)
            -- MyGUI consumes Tab-down for focus traversal in the blank Alchemy
            -- host. Close on release only if the normal Inventory action didn't.
            if e.code == input.KEY.Tab and host == 'Alchemy' then
                if not tabHeldOnOpen and focused() then close() end
                tabHeldOnOpen = false
            end
        end,
        onMouseWheel=function(d) if focused() then view.onMouseWheel(d) end end,
        onLoad=reset, onInactive=reset},
    eventHandlers={
        RequiemCompanionAccount=function(data)
            if exchangeMode=='Companion' and chest and data.chest==chest and data.session==serial then
                profit=data.profit
                if view.isOpen() then view.refresh() end
            end
        end,
        RequiemChestPermission=function(data)
            if chest and data.chest == chest and data.session == serial then
                permissionReleased = data.released
                if view.isOpen() then view.refresh() end
            end
        end,
        RequiemChestActivate=function(data)
            local target = data.chest
            if not canOpen() or not valid(target) or (self.position-target.position):length()>data.reach then return end
            if policy.simpleCorpse(target) then
                require('scripts.Requiem.disease_contact')(self,target,types,core)
                I.UI.addMode('Container', {target=target, windows={}})
            elseif types.Container.objectIsInstance(target) and policy.simpleOpening(target) and staticMesh(target) then
                -- setPtr constructs the normal ContainerItemModel even with
                -- the widgets hidden. It owns temporary levelled resolution.
                I.UI.addMode('Container', {target=target, windows={}})
            end
        end,
        UiModeChanged=function(d)
            -- When Escape uncovers a previously hidden QuickKeys host, its
            -- registered Favorites callback can pop it before this event is
            -- delivered. Restore only that observed host and its hidden mask.
            if host == 'Container' and d.oldMode == 'Container' and d.newMode == 'QuickKeysMenu'
                and underlyingMode == d.newMode and underlyingWindows and #underlyingWindows == 0
                and #I.UI.modes == containerIndex - 2 then
                I.UI.addMode(underlyingMode, {windows=underlyingWindows})
            end
            if d.newMode == 'Container' or d.newMode == 'Companion' then
                if d.arg then candidate = d.arg
                elseif host == exchangeMode and not candidate then candidate = chest end
            else
                candidate = nil
            end
        end,
        RequiemChestResult=function(d)
            if not chest or d.session ~= serial or d.request ~= pending then return end
            pending = nil
            if d.reason ~= 'Done' then ui.showMessage(L(d.reason))
            else
                require('scripts.Requiem.inventory_sounds').play(d.soundItem, d.action=='put')
                if d.action == 'all' and focused() then close() end
            end
            if view.isOpen() then view.refresh() end
        end,
    },
}
