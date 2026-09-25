---@omw-context player
-- Morrowind Requiem v0.96z81co
-- Startup dispatcher/notice for the paid NPC craft-service test build.
-- Inventory setup is performed by the paired GLOBAL starter and is idempotent.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local self = require('openmw.self')
local ui = require('openmw.ui')

local shown = false
local TAG = '[Requiem:NpcCraftServiceTest]'

local function dispatch()
    core.sendGlobalEvent('RequiemNpcCraftServiceTestGrant', { actor=self })
end

local function announce()
    if shown then return end
    shown = true
    dispatch()
    ui.showMessage('[Requiem TEST] Выданы золото, кузнечные материалы, предметы для улучшения, пустые предметы, камни душ и тестовое зачарованное оружие.')
    if requiemDebugEnabled() then print(TAG .. ' READY | v0.96z81co | full inventory fixture requested | player crafting perks/tools intentionally untouched') end
end

local function reset()
    shown = false
    async:newUnsavableSimulationTimer(0.80, announce)
end

return { engineHandlers = { onInit = reset, onLoad = reset } }
