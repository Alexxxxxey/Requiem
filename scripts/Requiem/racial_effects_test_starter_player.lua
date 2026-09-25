---@omw-context player
-- Morrowind Requiem v0.96z81al racial-effects startup test helper.
-- No console preparation: waits for chargen, verifies the live race package,
-- and selects Khajiit's Night Eye automatically when applicable.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local racial = require('scripts.Requiem.racial_traits')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local cfg = (racial.config().testBootstrap or {})
local l10n = core.l10n('Requiem')
local elapsed, done = 0.0, false

local function currentRace()
    local ok, rec = pcall(NPC.record, self)
    return ok and rec and racial.normalizeRace(rec.race) or ''
end

local function verify()
    if cfg.enabled ~= true or not Player.isCharGenFinished(self) then return false end
    local race = currentRace()
    local profile = racial.profile(race)
    if not profile then return false end
    local spellbook = Actor.spells(self)
    if not spellbook then return false end

    local present = {}
    for _, def in ipairs(profile.spells or {}) do
        present[#present + 1] = def.id .. '=' .. tostring(spellbook[def.id] ~= nil)
    end

    local selected = 'none'
    if race == 'khajiit' and cfg.selectKhajiitNightEye == true then
        local record = core.magic.spells.records.req_race_khajiit_nighteye
        if record and spellbook.req_race_khajiit_nighteye ~= nil then
            pcall(Actor.setSelectedSpell, self, record)
            selected = record.id
        end
    end
    if requiemDebugEnabled() then print(string.format('[Requiem:RacialTest] READY | race=%s | %s | selected=%s', race, table.concat(present, ','), selected)) end
    if cfg.showReadyMessage == true then ui.showMessage(l10n('RacialTestReadyMessage', { race = race })) end
    return true
end

local function reset() elapsed, done = 0.0, false end
local function onUpdate(dt)
    if done or cfg.enabled ~= true then return end
    elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if elapsed < 0.75 then return end
    elapsed = 0.0
    done = verify()
end
return { engineHandlers = { onInit=reset, onLoad=reset, onUpdate=onUpdate } }
