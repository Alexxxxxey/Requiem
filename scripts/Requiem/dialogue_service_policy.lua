-- Admission rules for existing native services. Transactions and lesson state
-- remain owned by native Training and RequiemLeveling respectively.
-- UiModeChanged is asynchronous: this gate cannot veto a purchase already
-- dispatched in the same native input batch as opening the window.
local M = {}

function M.new(interfaces, notify, getReadout)
    local trainingAdmitted = false
    local spellWindowsDisabled = false
    local readout
    local policy = {}

    local function hideReadout()
        if readout then readout.hide() end
    end

    local function hasTraining(UI)
        for _, mode in ipairs(UI.modes) do
            if mode == 'Training' then return true end
        end
        return false
    end

    local function disableSpellCreation(UI)
        if spellWindowsDisabled then return end
        local windows = UI.getWindowsForMode('SpellCreation')
        -- Discover window IDs through the public API: the mode name is not
        -- the native window ID. Both replacement callbacks are mandatory.
        local function hidden() end
        for _, window in pairs(windows) do
            UI.registerWindow(window, hidden, hidden)
        end
        spellWindowsDisabled = true
    end

    function policy.update()
        local UI = interfaces.UI
        if not UI then policy.reset(); return end
        disableSpellCreation(UI)
        if not hasTraining(UI) then trainingAdmitted = false end
        local current = UI.getMode()
        if current ~= 'Training' then hideReadout() end
        if current == 'SpellCreation' then
            UI.removeMode('SpellCreation')
            notify('SpellCreationUnavailable')
            return
        end
        if current ~= 'Training' then return end

        local leveling = interfaces.RequiemLeveling
        local status = leveling and leveling.getTrainingStatus and leveling.getTrainingStatus()
        if not trainingAdmitted then
            if not status or status.remaining <= 0 then
                UI.removeMode('Training')
                hideReadout()
                if status then
                    notify('TrainingLimitReached', { limit = tostring(status.limit) })
                else
                    notify('TrainingUnavailable')
                end
                return
            end
            trainingAdmitted = true
        end
        -- Native purchase hides its controls and runs time-progress before
        -- removing Training. Never cancel this admitted session at zero: that
        -- would interrupt the fifth paid lesson. A foreign overlay also keeps
        -- this admission until Training actually leaves the mode stack.
        if not readout then readout = getReadout() end
        readout.update(status)
    end

    function policy.reset()
        trainingAdmitted = false
        hideReadout()
    end

    return policy
end

return M
