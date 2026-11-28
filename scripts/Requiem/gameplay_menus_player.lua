---@omw-context player
-- Ordinary gameplay menus run in real time. System/chargen/time-skip modes
-- retain native pause ownership; never issue a blanket Unpause event.
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')

local modes = {
    'Interface', 'Container', 'Companion', 'Journal', 'Book', 'Scroll',
    'Dialogue', 'Barter', 'Alchemy', 'Enchanting', 'SpellBuying',
    'SpellCreation', 'MerchantRepair', 'Repair', 'Recharge', 'Training',
    'Travel', 'QuickKeysMenu', 'LevelUp',
}
-- UiModes is optional. Its existing public settings must agree with Requiem
-- so its initialization/settings callback cannot restore a conflicting pause.
local uiModes = storage.playerSection('SettingsUiModes')
local function apply()
    for _, key in ipairs({'inventoryDontPause', 'dialogsDontPause'}) do
        if uiModes:get(key) == false then uiModes:set(key, true) end
    end
    for _, mode in ipairs(modes) do I.UI.setPauseOnMode(mode, false) end
end
-- AiPursue opens Dialogue again on every new pursuit while the bounty is
-- outstanding. Hold the world only for the guard's actual arrest choices.
local arrestTag = 'RequiemGuardArrest'
local arrestActor
local arrestConfirmed = false

local function holdArrest(actor)
    if arrestActor == actor then return end
    if not arrestActor then core.sendGlobalEvent('Pause', arrestTag) end
    arrestActor, arrestConfirmed = actor, false
end

local function releaseArrest(resetTag)
    if arrestActor or resetTag then
        arrestActor, arrestConfirmed = nil, false
        core.sendGlobalEvent('Unpause', arrestTag)
    end
end

local function hasDialogue()
    for _, mode in ipairs(I.UI.modes) do
        if mode == 'Dialogue' then return true end
    end
    return false
end

local function isArrestChoice(data)
    local record = core.dialogue.greeting.records[data.recordId]
    for _, info in ipairs(record and record.infos or {}) do
        if info.id == data.infoId then
            local script = '\n' .. (info.resultScript or ''):lower()
            if info.filterActorClass ~= 'guard' or not script:find('[\r\n][ \t]*choice[%s,]') then
                return false
            end
            local condition = core.dialogue.CONDITION_TYPE
            for _, filter in ipairs(info.conditions) do
                if filter.type == condition.Alarmed or filter.type == condition.PcCrimeLevel then return true end
            end
            return false
        end
    end
    return false
end

-- OpenMW 0.51 dispatches this PLAYER engine hook after its UI interface has
-- updated the stack. The public DialogueResponse event arrives one event batch
-- later. Waiting until then to request Pause allows a second native greeting.
local function onModeEntry(_, actor)
    if arrestActor and not hasDialogue() then releaseArrest() end
    if I.UI.getMode() ~= 'Dialogue' or not actor then return end
    if actor:isValid() and types.NPC.objectIsInstance(actor)
        and types.NPC.record(actor).class == 'guard' and types.Player.getCrimeLevel(self) > 0 then
        holdArrest(actor)
    else
        releaseArrest()
    end
end

local function onResponse(data)
    if not arrestActor or data.type ~= 'greeting' or data.actor ~= arrestActor then return end
    if types.Player.getCrimeLevel(self) <= 0 or (not arrestConfirmed and not isArrestChoice(data)) then
        releaseArrest()
    else
        arrestConfirmed = true
    end
end

uiModes:subscribe(async:callback(function(_, key)
    if key == nil or key == 'inventoryDontPause' or key == 'dialogsDontPause' then apply() end
end))
apply()
return {
    engineHandlers={
        _onUiModeChanged=onModeEntry,
        onInit=apply,
        onLoad=function() releaseArrest(true); apply() end,
        onInactive=releaseArrest,
    },
    eventHandlers={DialogueResponse=onResponse},
}
