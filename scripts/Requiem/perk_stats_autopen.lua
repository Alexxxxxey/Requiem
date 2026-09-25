---@omw-context player
-- Morrowind Requiem v0.96z81gt
-- Dedicated configurable perk-menu hotkey for ErnPerkFramework 0.13.7.1.
--
-- This replaces the old v0.68d Inventory/Stats auto-open behavior. The normal
-- Inventory action is intentionally ignored: the perk page opens only on the
-- Requiem action registered in Settings -> Morrowind Requiem -> Interface.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local input = require('openmw.input')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local common = require('scripts.Requiem.guard_common')

local cfg = ((balance.perks or {}).perkMenuHotkey or {})
local DEBUG = cfg.debugLogging ~= false
local ENABLED = cfg.enabled ~= false

local AR = I.RequiemLeveling
local wasPressed = false

local bridgeDiscovered = false
local bridgeOpen = nil
local bridgeLabel = nil

local function log(msg)
    if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkMenuHotkey] ' .. tostring(msg)) end end
end

local function chargenReady()
    if not AR or type(AR.getState) ~= 'function' then return false end
    local ok, state = pcall(AR.getState)
    return ok and type(state) == 'table' and state.classProfileConfirmed == true
end

local function safePairsKeys(t)
    local out = {}
    if type(t) ~= 'table' then return out end
    for k in pairs(t) do out[#out + 1] = tostring(k) end
    table.sort(out)
    return out
end

local function scoreOpenName(name)
    local lower = string.lower(tostring(name))
    local score = 0
    if lower == 'openperkmenu' or lower == 'openperkpage' then score = score + 200 end
    if lower == 'showperkmenu' or lower == 'showperkpage' then score = score + 190 end
    if string.find(lower, 'open', 1, true) then score = score + 70 end
    if string.find(lower, 'show', 1, true) then score = score + 55 end
    if string.find(lower, 'perk', 1, true) then score = score + 45 end
    if string.find(lower, 'menu', 1, true) then score = score + 40 end
    if string.find(lower, 'page', 1, true) then score = score + 25 end
    if string.find(lower, 'constellation', 1, true) then score = score + 20 end
    if string.find(lower, 'close', 1, true) then score = score - 250 end
    if string.find(lower, 'refund', 1, true) then score = score - 250 end
    if string.find(lower, 'respec', 1, true) then score = score - 250 end
    if string.find(lower, 'reload', 1, true) then score = score - 250 end
    if string.find(lower, 'remove', 1, true) then score = score - 250 end
    return score
end

local function discoverPublicOpen()
    local fw = I.ErnPerkFramework
    if not fw then return nil end
    local exact = {
        'openPerkMenu', 'showPerkMenu', 'openPerkPage', 'showPerkPage',
        'openConstellationMenu', 'showConstellationMenu', 'openMenu', 'showMenu',
    }
    for _, name in ipairs(exact) do
        local okIndex, fn = pcall(function() return fw[name] end)
        if okIndex and type(fn) == 'function' then
            return function()
                local ok, err = pcall(fn)
                if ok then return true end
                return false, err
            end, 'ErnPerkFramework.' .. name
        end
    end
    return nil
end

local function requireFrameworkModule(moduleName)
    local ok, module = pcall(require, moduleName)
    if not ok then
        log('module probe failed | ' .. moduleName .. ' | ' .. tostring(module))
        return nil
    end
    if type(module) ~= 'table' then
        log('module probe returned ' .. type(module) .. ' | ' .. moduleName)
        return nil
    end
    return module
end

local function makeEventBridge(eventName)
    return function()
        if not self or type(self.sendEvent) ~= 'function' then
            return false, 'self.sendEvent unavailable'
        end
        local ok, err = pcall(self.sendEvent, self, eventName, {
            source = 'RequiemPerkMenuHotkey',
            command = 'luaperks menu',
        })
        if ok then return true end
        local okNil, errNil = pcall(self.sendEvent, self, eventName)
        if okNil then return true end
        return false, tostring(err) .. ' | nil=' .. tostring(errNil)
    end
end

local function makeConsoleBridge(handler, moduleName)
    return function()
        local attempts = {
            { '', 'luaperks menu', nil },
            { nil, 'luaperks menu', nil },
            { 'player', 'luaperks menu', nil },
        }
        local errors = {}
        for _, args in ipairs(attempts) do
            local ok, result = pcall(handler, args[1], args[2], args[3])
            if ok then return true end
            errors[#errors + 1] = tostring(result)
        end
        return false, table.concat(errors, ' | ')
    end, moduleName .. '.engineHandlers.onConsoleCommand'
end

local function inspectModuleForBridge(moduleName)
    local module = requireFrameworkModule(moduleName)
    if not module then return nil end

    local eventHandlers = module.eventHandlers
    local engineHandlers = module.engineHandlers
    log('module probe | ' .. moduleName
        .. ' | top={' .. table.concat(safePairsKeys(module), ',') .. '}'
        .. ' | events={' .. table.concat(safePairsKeys(eventHandlers), ',') .. '}'
        .. ' | engine={' .. table.concat(safePairsKeys(engineHandlers), ',') .. '}')

    local bestEvent = nil
    local bestScore = -9999
    if type(eventHandlers) == 'table' then
        for eventName, fn in pairs(eventHandlers) do
            if type(fn) == 'function' then
                local score = scoreOpenName(eventName)
                if score > bestScore then
                    bestScore = score
                    bestEvent = tostring(eventName)
                end
            end
        end
    end

    if bestEvent and bestScore >= 90 then
        return makeEventBridge(bestEvent), 'localEvent:' .. bestEvent
    end

    if type(engineHandlers) == 'table' and type(engineHandlers.onConsoleCommand) == 'function' then
        return makeConsoleBridge(engineHandlers.onConsoleCommand, moduleName)
    end

    return nil
end

local function discoverModuleBridge()
    local open, label = inspectModuleForBridge('scripts.ernperkframework.perkpage')
    if open then return open, label end
    return inspectModuleForBridge('scripts.ernperkframework.player')
end

local function discoverBridge()
    if bridgeDiscovered then return bridgeOpen, bridgeLabel end
    bridgeDiscovered = true

    local publicOpen, publicLabel = discoverPublicOpen()
    if publicOpen then
        bridgeOpen, bridgeLabel = publicOpen, publicLabel
        log('bridge discovered | ' .. bridgeLabel)
        return bridgeOpen, bridgeLabel
    end

    local moduleOpen, moduleLabel = discoverModuleBridge()
    if moduleOpen then
        bridgeOpen, bridgeLabel = moduleOpen, moduleLabel
        log('bridge discovered | ' .. bridgeLabel)
        return bridgeOpen, bridgeLabel
    end

    log('NO OPEN BRIDGE discovered for ErnPerkFramework 0.13.7.1')
    return nil, nil
end

local function requestPerkMenu()
    local openFn, label = discoverBridge()
    if not openFn then return false end
    local ok, err = openFn()
    if ok then
        log('OPEN REQUEST | source=dedicated-hotkey | via=' .. tostring(label))
        return true
    end
    log('OPEN FAILED | via=' .. tostring(label) .. ' | ' .. tostring(err))
    return false
end

local function onUpdate()
    if not ENABLED then return end

    local pressed = input.getBooleanActionValue(common.perkMenuActionKey) == true
    if pressed and not wasPressed and chargenReady() then
        requestPerkMenu()
    end
    wasPressed = pressed
end

if DEBUG then
    log('v0.96z81gt armed | dedicated action=' .. tostring(common.perkMenuActionKey)
        .. ' | Inventory auto-open=DISABLED')
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
