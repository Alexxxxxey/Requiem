-- Morrowind Requiem v0.38
-- Sleep-gated modal level-up reward UI for OpenMW 0.51.
--
-- Uses the public I.RequiemLeveling interface. The UI only keeps a local
-- draft until the player presses Confirm; permanent stats are mutated only by
-- the leveling core's spend methods.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor

local DEBUG_LOGGING = true

local LEVEL_UP_MODE = 'Interface'
local LEVEL_UP_LAYER = 'Windows'
local UI_OPEN_DELAY_FRAMES = 15
local UI_MODE_DELAY_FRAMES = 2
local RESOURCE_POINTS_PER_CHOICE = balance.leveling.resourcePointsPerInvestment
local ATTRIBUTE_POINTS_PER_LEVEL = balance.leveling.attributePointsPerLevel
local MAX_ATTRIBUTE_INCREASE_PER_LEVEL = balance.leveling.maxAttributeIncreasePerLevel

local l10n = core.l10n('Requiem')

local ATTRIBUTES = {
    { id = 'strength',     l10n = 'AttributeStrength' },
    { id = 'intelligence', l10n = 'AttributeIntelligence' },
    { id = 'willpower',    l10n = 'AttributeWillpower' },
    { id = 'agility',      l10n = 'AttributeAgility' },
    { id = 'speed',        l10n = 'AttributeSpeed' },
    { id = 'endurance',    l10n = 'AttributeEndurance' },
    { id = 'personality',  l10n = 'AttributePersonality' },
    { id = 'luck',         l10n = 'AttributeLuck' },
}

local RESOURCES = {
    {
        id = 'health',
        l10n = 'ResourceHealth',
        stateKey = 'maxHealthBase',
    },
    {
        id = 'magicka',
        l10n = 'ResourceMagicka',
        stateKey = 'maxMagickaBase',
    },
    {
        id = 'fatigue',
        l10n = 'ResourceFatigue',
        stateKey = 'maxFatigueBase',
    },
}

local element = nil
local openedState = nil
local draftAttributes = {}
local draftResources = {
    health = 0,
    magicka = 0,
    fatigue = 0,
}
local framesSinceStart = 0
local rebuilding = false
local fatalUiError = false
local pendingModeActivationFrames = nil

-- Native sleep/rest level-up interception.
local nativeLevelUpWindow = nil
local nativeLevelUpWindowKey = nil
local nativeLevelUpRequested = false
local nativeLevelUpRegistrationOk = false
local nativeInterceptCooldownFrames = 0

-- Performance: outside an actual level-up window/request, the fallback UI
-- detector does not need to clone the full leveling state every frame.
local idleLevelUpPollElapsed = 0.0
local IDLE_LEVELUP_POLL_SECONDS = 0.20

local function levelingInterface()
    return I.RequiemLeveling
end

local function getLevelingState()
    local interface = levelingInterface()
    if not interface or not interface.getState then
        return nil
    end
    return interface.getState()
end


local function containsLevelWord(value)
    if value == nil then
        return false
    end
    return tostring(value):lower():find('level', 1, true) ~= nil
end

local function discoverNativeLevelUpWindow()
    if not I.UI or type(I.UI.WINDOW) ~= 'table' then
        return nil, nil
    end

    local bestKey = nil
    local bestValue = nil

    for key, value in pairs(I.UI.WINDOW) do
        if containsLevelWord(key) or containsLevelWord(value) then
            -- Prefer an explicit "up" match when multiple future windows
            -- contain the word "level".
            local text =
                (tostring(key) .. ' ' .. tostring(value)):lower()
            if bestValue == nil or text:find('up', 1, true) then
                bestKey = key
                bestValue = value
                if text:find('up', 1, true) then
                    break
                end
            end
        end
    end

    return bestKey, bestValue
end

local function nativeLevelUpShow()
    -- registerWindow callbacks run in the UI machinery. Do not create/destroy
    -- UI or remove modes from this callback; just queue work for onUpdate.
    nativeLevelUpRequested = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Native LevelUp window requested | Key: %s | Window: %s | Mode: %s',
            tostring(nativeLevelUpWindowKey),
            tostring(nativeLevelUpWindow),
            tostring(I.UI and I.UI.getMode and I.UI.getMode() or nil)
        )) end
    end
end

local function nativeLevelUpHide()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] Native LevelUp window hide callback.'
        ) end
    end
end

local function registerNativeLevelUpOverride()
    if not I.UI or not I.UI.registerWindow then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] registerWindow unavailable; using mode-detection fallback.'
        ) end
        return false
    end

    local key, window = discoverNativeLevelUpWindow()
    if window == nil then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] No LevelUp-like I.UI.WINDOW entry discovered; using mode-detection fallback.'
        ) end
        return false
    end

    local ok, err = pcall(
        I.UI.registerWindow,
        window,
        nativeLevelUpShow,
        nativeLevelUpHide
    )
    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Failed to register native LevelUp override for %s=%s: %s | using mode fallback.',
            tostring(key),
            tostring(window),
            tostring(err)
        )) end
        return false
    end

    nativeLevelUpWindowKey = key
    nativeLevelUpWindow = window
    nativeLevelUpRegistrationOk = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Registered native LevelUp override | Key: %s | Window: %s',
            tostring(key),
            tostring(window)
        )) end
    end

    return true
end

local function activeModeLooksLikeNativeLevelUp()
    if not I.UI or not I.UI.getMode then
        return false, nil
    end

    local mode = I.UI.getMode()
    if mode == nil or mode == LEVEL_UP_MODE then
        return false, mode
    end

    return containsLevelWord(mode), mode
end

local function interceptNativeSleepLevelUp(trigger)
    local state = getLevelingState()
    if not state then
        return false
    end

    if state.classProfileConfirmed ~= true then
        return false
    end

    local ready =
        state.levelReady == true
        or (
            (tonumber(state.levelXp) or 0.0)
            + 1e-9
            >= (tonumber(state.levelXpRequired) or math.huge)
        )

    if not ready then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SleepLevelUpUI] Native trigger ignored: Requiem Level is not ready | Trigger: %s',
                tostring(trigger)
            )) end
        end
        return false
    end

    local interface = levelingInterface()
    if not interface or not interface.commitReadyCharacterLevel then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] ERROR: commitReadyCharacterLevel interface is unavailable.'
        ) end
        return false
    end

    local nativeMode =
        I.UI and I.UI.getMode and I.UI.getMode() or nil

    local ok, committed = pcall(
        interface.commitReadyCharacterLevel
    )
    if not ok or not committed then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Native trigger reached but commit failed | Trigger: %s | Error/Result: %s',
            tostring(trigger),
            tostring(ok and committed or committed)
        )) end
        return false
    end

    -- The native LevelUp mode was only used as the sleep gate. Drop it before
    -- the already-tested Requiem Interface-mode reward UI opens.
    if nativeMode
        and nativeMode ~= LEVEL_UP_MODE
        and I.UI
        and I.UI.removeMode
    then
        pcall(I.UI.removeMode, nativeMode)
    end

    nativeInterceptCooldownFrames = 10

    if DEBUG_LOGGING then
        local after = getLevelingState()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Intercepted native sleep level-up | Trigger: %s | Removed mode: %s | Character Level: %d | Pending Attr: %d | Pending Resource: %d',
            tostring(trigger),
            tostring(nativeMode),
            after and math.floor(
                tonumber(after.characterLevel) or -1
            ) or -1,
            after and math.floor(
                tonumber(after.pendingAttributePoints) or -1
            ) or -1,
            after and math.floor(
                tonumber(after.pendingResourceChoices) or -1
            ) or -1
        )) end
    end

    return true
end

local function sumTableValues(tbl)
    local result = 0
    for _, value in pairs(tbl) do
        result = result + (tonumber(value) or 0)
    end
    return result
end

local function attributeBase(attributeId)
    local getter = Actor.stats.attributes[attributeId]
    if not getter then
        return 0
    end
    return math.floor(tonumber(getter(self).base) or 0)
end

local function pendingAttributePoints()
    return math.max(
        0,
        math.floor(
            tonumber(openedState and openedState.pendingAttributePoints)
                or 0
        )
    )
end

local function pendingResourceChoices()
    return math.max(
        0,
        math.floor(
            tonumber(openedState and openedState.pendingResourceChoices)
                or 0
        )
    )
end

local function selectedAttributePoints()
    return sumTableValues(draftAttributes)
end

local function selectedResourceChoices()
    return sumTableValues(draftResources)
end

local function remainingAttributePoints()
    return math.max(
        0,
        pendingAttributePoints() - selectedAttributePoints()
    )
end

local function remainingResourceChoices()
    return math.max(
        0,
        pendingResourceChoices() - selectedResourceChoices()
    )
end

local function maxSelectedPerAttribute()
    local pending = pendingAttributePoints()
    if pending <= 0 then
        return 0
    end

    -- Pending rewards can contain several accumulated Character Levels.
    -- With 2 points/level and max +1 to one Attribute per level, an Attribute
    -- may therefore be selected at most once for each accumulated level.
    local levels = math.ceil(pending / ATTRIBUTE_POINTS_PER_LEVEL)
    return levels * MAX_ATTRIBUTE_INCREASE_PER_LEVEL
end

local function canConfirm()
    return remainingAttributePoints() == 0
        and remainingResourceChoices() == 0
end

local function destroyElement()
    if element then
        element:destroy()
        element = nil
    end
end

local function removeLevelUpMode()
    if I.UI and I.UI.removeMode then
        pcall(I.UI.removeMode, LEVEL_UP_MODE)
    end
end

local function closeLevelUpUi(showAppliedMessage)
    destroyElement()
    removeLevelUpMode()
    pendingModeActivationFrames = nil

    openedState = nil
    draftAttributes = {}
    draftResources = {
        health = 0,
        magicka = 0,
        fatigue = 0,
    }

    if showAppliedMessage then
        ui.showMessage(l10n('LevelUpApplied'))
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:LevelUpUI] Closed') end
    end
end

local function makeText(text, width, header)
    return {
        type = ui.TYPE.Text,
        template = header
            and I.MWUI.templates.textHeader
            or I.MWUI.templates.textNormal,
        props = {
            text = tostring(text),
            autoSize = width == nil,
            size = width and util.vector2(width, 26) or nil,
            textSize = header and 18 or 16,
            textAlignV = ui.ALIGNMENT.Center,
        },
    }
end

local function makeButton(label, onClick, width)
    return {
        type = ui.TYPE.Text,
        template = I.MWUI.templates.textHeader,
        props = {
            text = label,
            autoSize = false,
            size = util.vector2(width or 54, 28),
            textSize = 16,
            textAlignH = ui.ALIGNMENT.Center,
            textAlignV = ui.ALIGNMENT.Center,
        },
        events = {
            mouseClick = async:callback(function()
                if onClick then
                    onClick()
                end
                return false
            end),
        },
    }
end

local function makeRow(children, gap)
    return {
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            gap = gap or 6,
            arrange = ui.ALIGNMENT.Center,
        },
        content = ui.content(children),
    }
end

local rebuildUi

local function changeAttribute(attributeId, delta)
    if not openedState then
        return
    end

    local current = draftAttributes[attributeId] or 0

    if delta > 0 then
        if remainingAttributePoints() <= 0 then
            return
        end
        if current >= maxSelectedPerAttribute() then
            return
        end

        draftAttributes[attributeId] = current + 1
    elseif delta < 0 then
        if current <= 0 then
            return
        end
        draftAttributes[attributeId] = current - 1
    end

    rebuildUi()
end

local function changeResource(resourceId, delta)
    if not openedState then
        return
    end

    local current = draftResources[resourceId] or 0

    if delta > 0 then
        if remainingResourceChoices() <= 0 then
            return
        end
        draftResources[resourceId] = current + 1
    elseif delta < 0 then
        if current <= 0 then
            return
        end
        draftResources[resourceId] = current - 1
    end

    rebuildUi()
end

local function resetDraft()
    draftAttributes = {}
    draftResources = {
        health = 0,
        magicka = 0,
        fatigue = 0,
    }
    rebuildUi()
end

local function confirmDraft()
    if rebuilding or not openedState or not canConfirm() then
        return
    end

    local interface = levelingInterface()
    if not interface then
        return
    end

    local expectedAttributes = selectedAttributePoints()
    local expectedResources = selectedResourceChoices()
    local spentAttributes = 0
    local spentResources = 0

    for _, attribute in ipairs(ATTRIBUTES) do
        local amount = math.max(
            0,
            math.floor(draftAttributes[attribute.id] or 0)
        )
        if amount > 0 then
            spentAttributes = spentAttributes
                + (
                    tonumber(
                        interface.spendAttributePoints(
                            attribute.id,
                            amount
                        )
                    )
                    or 0
                )
        end
    end

    for _, resource in ipairs(RESOURCES) do
        local amount = math.max(
            0,
            math.floor(draftResources[resource.id] or 0)
        )
        if amount > 0 then
            spentResources = spentResources
                + (
                    tonumber(
                        interface.spendResourceChoices(
                            resource.id,
                            amount
                        )
                    )
                    or 0
                )
        end
    end

    local after = getLevelingState()

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelUpUI] Confirm | Attributes %d / %d | Resources %d / %d | Pending after: %d / %d',
            spentAttributes,
            expectedAttributes,
            spentResources,
            expectedResources,
            after
                and math.floor(
                    tonumber(after.pendingAttributePoints) or 0
                )
                or -1,
            after
                and math.floor(
                    tonumber(after.pendingResourceChoices) or 0
                )
                or -1
        )) end
    end

    if after
        and (tonumber(after.pendingAttributePoints) or 0) <= 0
        and (tonumber(after.pendingResourceChoices) or 0) <= 0
    then
        closeLevelUpUi(true)
        return
    end

    -- If another script/stat change made part of the transaction impossible,
    -- keep the UI open with a fresh authoritative state instead of assuming
    -- that everything was spent.
    openedState = after
    draftAttributes = {}
    draftResources = {
        health = 0,
        magicka = 0,
        fatigue = 0,
    }
    rebuildUi()
end

local function buildLayout()
    local content = {}

    content[#content + 1] =
        makeText(l10n('LevelUpTitle'), nil, true)

    content[#content + 1] =
        makeText(
            l10n('LevelUpCharacterLevel')
                .. ': '
                .. tostring(
                    math.floor(
                        tonumber(openedState.characterLevel) or 1
                    )
                ),
            nil,
            false
        )

    if (
        tonumber(openedState.pendingAttributePoints) or 0
    ) > ATTRIBUTE_POINTS_PER_LEVEL
        or (
            tonumber(openedState.pendingResourceChoices) or 0
        ) > 1
    then
        content[#content + 1] =
            makeText(l10n('LevelUpAccumulatedRewards'), nil, false)
    end

    content[#content + 1] =
        makeText(
            l10n('LevelUpAttributes')
                .. ': '
                .. tostring(remainingAttributePoints())
                .. ' / '
                .. tostring(pendingAttributePoints())
                .. ' '
                .. l10n('LevelUpRemaining'),
            nil,
            true
        )

    for _, attribute in ipairs(ATTRIBUTES) do
        local selected = draftAttributes[attribute.id] or 0
        local base = attributeBase(attribute.id)
        local preview = base + selected

        local valueText = tostring(base)
        if selected > 0 then
            valueText =
                tostring(base) .. '  ->  ' .. tostring(preview)
        end

        content[#content + 1] = makeRow({
            makeText(l10n(attribute.l10n), 190, false),
            makeText(valueText, 120, false),
            makeButton(
                '[ - ]',
                function()
                    changeAttribute(attribute.id, -1)
                end,
                52
            ),
            makeButton(
                '[ + ]',
                function()
                    changeAttribute(attribute.id, 1)
                end,
                52
            ),
        })
    end

    content[#content + 1] =
        makeText(
            l10n('LevelUpResources')
                .. ': '
                .. tostring(remainingResourceChoices())
                .. ' / '
                .. tostring(pendingResourceChoices())
                .. ' '
                .. l10n('LevelUpRemaining'),
            nil,
            true
        )

    for _, resource in ipairs(RESOURCES) do
        local selected = draftResources[resource.id] or 0
        local base =
            tonumber(openedState[resource.stateKey]) or 0
        local preview =
            base + selected * RESOURCE_POINTS_PER_CHOICE

        local valueText = string.format('%.0f', base)
        if selected > 0 then
            valueText = string.format(
                '%.0f  ->  %.0f',
                base,
                preview
            )
        end

        content[#content + 1] = makeRow({
            makeText(l10n(resource.l10n), 190, false),
            makeText(valueText, 120, false),
            makeButton(
                '[ - ]',
                function()
                    changeResource(resource.id, -1)
                end,
                52
            ),
            makeButton(
                '[ + ]',
                function()
                    changeResource(resource.id, 1)
                end,
                52
            ),
        })
    end

    local confirmText
    if canConfirm() then
        confirmText = l10n('LevelUpConfirm')
    else
        confirmText = l10n('LevelUpConfirmIncomplete')
    end

    content[#content + 1] = makeRow({
        makeButton(
            l10n('LevelUpReset'),
            resetDraft,
            150
        ),
        makeButton(
            confirmText,
            confirmDraft,
            270
        ),
    }, 12)

    return {
        layer = LEVEL_UP_LAYER,
        type = ui.TYPE.Container,
        template = uiStyle.frameTemplate(true),
        props = {
            relativePosition = util.vector2(0.5, 0.5),
            anchor = util.vector2(0.5, 0.5),
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = I.MWUI.templates.padding,
                content = ui.content({
                    {
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = false,
                            gap = 4,
                            arrange = ui.ALIGNMENT.Center,
                        },
                        content = ui.content(content),
                    },
                }),
            },
        }),
    }
end

rebuildUi = function()
    if rebuilding or not openedState then
        return
    end

    rebuilding = true
    destroyElement()
    element = ui.create(buildLayout(), {
        noWarnUnused = true,
    })
    rebuilding = false
end

local function openLevelUpUi(state)
    if element or not state then
        return
    end

    openedState = state
    draftAttributes = {}
    draftResources = {
        health = 0,
        magicka = 0,
        fatigue = 0,
    }

    if not ui.layers
        or not ui.layers.indexOf
        or not ui.layers.indexOf(LEVEL_UP_LAYER)
    then
        error('required built-in UI layer "Windows" does not exist')
    end

    -- First request creation of the actual Lua UI element while gameplay is
    -- still in normal mode. ui.create is applied as a delayed UI action in
    -- OpenMW, so switching to Interface in the same call can leave the player
    -- locked behind a cursor if creation fails.
    rebuildUi()
    pendingModeActivationFrames = UI_MODE_DELAY_FRAMES

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelUpUI] Create requested on Windows layer | Character Level: %d | Pending Attr: %d | Pending Resource: %d | Mode activation in %d frame(s)',
            math.floor(tonumber(state.characterLevel) or 1),
            math.floor(
                tonumber(state.pendingAttributePoints) or 0
            ),
            math.floor(
                tonumber(state.pendingResourceChoices) or 0
            ),
            UI_MODE_DELAY_FRAMES
        )) end
    end
end

local function modeIsSafeForOpening()
    if not I.UI or not I.UI.getMode then
        return true
    end

    return I.UI.getMode() == nil
end

local function onUpdate(_dt)
    local dt = math.max(0.0, tonumber(_dt) or 0.0)
    framesSinceStart = framesSinceStart + 1

    if nativeInterceptCooldownFrames > 0 then
        nativeInterceptCooldownFrames =
            nativeInterceptCooldownFrames - 1
    end

    if fatalUiError then
        return
    end

    local activeUiPath = nativeLevelUpRequested == true
        or element ~= nil
        or pendingModeActivationFrames ~= nil
    if activeUiPath then
        idleLevelUpPollElapsed = 0.0
    else
        idleLevelUpPollElapsed = idleLevelUpPollElapsed + dt
        if idleLevelUpPollElapsed < IDLE_LEVELUP_POLL_SECONDS then
            return
        end
        idleLevelUpPollElapsed = 0.0
    end

    -- Primary path: our registered replacement's show callback tells us that
    -- OpenMW requested the native LevelUp window after rest/sleep.
    if nativeLevelUpRequested then
        nativeLevelUpRequested = false
        interceptNativeSleepLevelUp('registerWindow')
    elseif nativeInterceptCooldownFrames <= 0 then
        -- Fallback path for UI replacers/load-order combinations where the
        -- native window registration was not available or got overridden.
        local looksLikeLevelUp, nativeMode =
            activeModeLooksLikeNativeLevelUp()
        if looksLikeLevelUp then
            local state = getLevelingState()
            if state and state.levelReady then
                interceptNativeSleepLevelUp(
                    'mode:' .. tostring(nativeMode)
                )
            end
        end
    end

    if pendingModeActivationFrames ~= nil then
        pendingModeActivationFrames =
            pendingModeActivationFrames - 1

        if pendingModeActivationFrames <= 0 then
            pendingModeActivationFrames = nil

            if not element or not element.layout then
                fatalUiError = true
                if requiemDebugEnabled() then print(
                    '[Requiem:LevelUpUIError] UI element did not survive delayed creation; Interface mode was not opened.'
                ) end
                destroyElement()
                return
            end

            local okMode, modeErr = pcall(function()
                if I.UI and I.UI.addMode then
                    I.UI.addMode(LEVEL_UP_MODE, {
                        windows = {},
                    })
                end
            end)

            if not okMode then
                fatalUiError = true
                destroyElement()
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:LevelUpUIError] Failed to activate Interface mode after creating UI: %s',
                    tostring(modeErr)
                )) end
                return
            end

            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(
                    '[Requiem:LevelUpUI] Opened | Windows-layer UI element created before Interface mode activation.'
                ) end
            end
        end
    end

    local state = getLevelingState()
    if not state then
        return
    end

    if state.classProfileConfirmed ~= true then
        if element then
            closeLevelUpUi(false)
        end
        return
    end

    local hasPending =
        (tonumber(state.pendingAttributePoints) or 0) > 0
        or (tonumber(state.pendingResourceChoices) or 0) > 0

    if not hasPending then
        if element then
            closeLevelUpUi(false)
        end
        return
    end

    -- If Esc or another UI script removed our custom mode, destroy the old
    -- element. As long as rewards are still pending it will reopen once the
    -- game returns to normal gameplay, so rewards cannot silently disappear.
    if element
        and pendingModeActivationFrames == nil
        and I.UI
        and I.UI.getMode
        and I.UI.getMode() ~= LEVEL_UP_MODE
    then
        destroyElement()
        openedState = nil
    end

    if element then
        return
    end

    if framesSinceStart < UI_OPEN_DELAY_FRAMES then
        return
    end

    if not modeIsSafeForOpening() then
        return
    end

    local ok, err = pcall(openLevelUpUi, state)
    if not ok then
        fatalUiError = true
        pendingModeActivationFrames = nil

        destroyElement()

        if I.UI
            and I.UI.getMode
            and I.UI.getMode() == LEVEL_UP_MODE
        then
            pcall(I.UI.removeMode, LEVEL_UP_MODE)
        end

        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelUpUIError] UI disabled for this session after failed open: %s',
            tostring(err)
        )) end
    end
end

registerNativeLevelUpOverride()

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
