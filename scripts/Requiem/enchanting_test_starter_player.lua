---@omw-context player
-- Morrowind Requiem v0.96z81m — unified enchanting test starter.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.enchantingMvp or {}).testBootstrap or {})
local Player = types.Player
local L = core.l10n('Requiem')
local TAG='[Requiem:EnchantingTest]'
local elapsed=0
local done=false

local function reset() elapsed=0; done=false end

local function onUpdate(dt)
    if done or cfg.enabled ~= true then return end
    if not Player.isCharGenFinished(self) then return end
    elapsed = elapsed + math.max(0, tonumber(dt) or 0)
    if elapsed < (tonumber(cfg.openDelaySeconds) or 1.8) then return end
    elapsed = 0
    local leveling = I.RequiemLeveling
    local targetSkill = math.max(0, math.floor(tonumber(cfg.setEnchantSkill) or 100))
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        local ok = pcall(leveling.debugSetSkillBase, 'enchant', targetSkill)
        if ok then if requiemDebugEnabled() then print(string.format('%s SKILL SEEDED | Enchant=%d', TAG, targetSkill)) end end
    end
    local perkTarget = math.max(0, math.floor(tonumber(cfg.ensurePerkPoints) or 4))
    pcall(self.sendEvent, self, 'RequiemEnsurePerkPoints', { target=perkTarget, source='Enchanting v0.96z81m test' })
    if requiemDebugEnabled() then print(string.format('%s PERK POINTS ENSURED | target=%d', TAG, perkTarget)) end

    local api = I.RequiemEnchanting
    if cfg.grantKnowledge ~= false and api and type(api.debugGrantKnowledge)=='function' then
        pcall(api.debugGrantKnowledge, {'fire_damage','shield','movement_speed'})
        if requiemDebugEnabled() then print(TAG..' KNOWLEDGE SEEDED | fire_damage,shield,movement_speed') end
    end
    if cfg.openUi ~= false and api and type(api.openMenu)=='function' then
        local ok, opened = pcall(api.openMenu, {source='test-starter'})
        if ok and opened then
            ui.showMessage(L('EnchantingTestReady'))
            if requiemDebugEnabled() then print(TAG..' UI OPENED | unified enchanting menu') end
            done=true
        end
    else
        done=true
    end
end

return { engineHandlers={onInit=reset,onLoad=reset,onUpdate=onUpdate} }
