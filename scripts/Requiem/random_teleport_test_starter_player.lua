---@omw-context player
-- Morrowind Requiem v0.96z81fk
-- Dedicated startup fixture for Random Teleport testing only.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.randomTeleport or {}
local test = cfg.testBootstrap or {}
local Actor = types.Actor
local TAG = '[Requiem:RandomTeleportStarter]'

local function setup()
    if cfg.enabled == false or test.enabled ~= true or test.grantAndSelectSpell ~= true then return end

    local spellId = tostring(cfg.spellId or 'requiem_random_teleport')
    local record = core.magic.spells.records[spellId]
    if not record then
        if requiemDebugEnabled() then print(TAG .. ' FAILED | missing spell record ' .. spellId) end
        return
    end

    local spells = Actor.spells(self)
    if spells and not spells[spellId] then
        pcall(spells.add, spells, spellId)
    end
    pcall(Actor.setSelectedSpell, self, record)

    if test.restoreMagickaOnSetup == true then
        local stat = Actor.stats.dynamic.magicka(self)
        if stat then
            local maximum = math.max(0.0, (tonumber(stat.base) or 0.0) + (tonumber(stat.modifier) or 0.0))
            if maximum > 0.0 then stat.current = maximum end
        end
    end

    if requiemDebugEnabled() then print(TAG .. ' READY | v0.96z81fk | granted+selected=' .. spellId .. ' | old Reflect/Ward starter disabled') end
end

return {
    engineHandlers = {
        onInit = setup,
        onLoad = setup,
    },
}
