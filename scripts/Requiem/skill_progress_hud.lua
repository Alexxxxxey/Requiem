-- Compact Requiem skill-level notification + Character Level progress.
--
-- IMPORTANT:
-- - The notification appears ONLY when a skill's BASE level increases.
-- - The progress bar is Character LevelXP, NOT Skill XP.
-- - Display-only: no UI mode, pause, cursor, control capture, or stat mutation.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local skillModel = require('scripts.Requiem.skill_model')
local chargenProgress = require('scripts.Requiem.chargen_progress')
local meterStyle = require('scripts.Requiem.resource_meter')
local balance = require('scripts.Requiem.balance_config')

local DEBUG_LOGGING = true

local HUD_LAYER = 'Notification' -- Native non-picking layer; no input or UI mode owner.
local presentation = (balance.uiPresentation or {}).skillProgressHud or {}
local PANEL_WIDTH = tonumber(presentation.width) or 520
local PADDING = tonumber(presentation.padding) or 16
local GAP = tonumber(presentation.gap) or 4
local SKILL_TEXT_SIZE = tonumber(presentation.skillTextSize) or 22
local BAR_HEIGHT = tonumber(presentation.barHeight) or 18
local HUD_RELATIVE_Y = tonumber(presentation.relativeY) or 0.16
local GOLD = util.color.rgb(0.87, 0.74, 0.49)
local IVORY = util.color.rgb(0.88, 0.91, 0.97)

local DISPLAY_SECONDS = 3.00
local FADE_SECONDS = 0.50
-- Performance: skill level-up detection does not need frame-perfect polling.
-- 5 Hz keeps the notification effectively immediate while avoiding dozens of
-- interface calls and temporary tables every rendered frame.
local SKILL_SCAN_INTERVAL = 0.20

local l10n = core.l10n('Requiem')

local element = nil
local initialized = false
local skillBaseSnapshot = {}
local visibleUntil = 0.0
local skillScanElapsed = 0.0
local notification, viewportWidth, viewportHeight

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function levelingInterface()
    return I.RequiemLeveling
end

local function allSkillIds()
    return skillModel.activeIds()
end

local SKILL_IDS = allSkillIds()

local function getSkillBase(skillId)
    local interface = levelingInterface()
    if not interface or not interface.getSkillBase then
        return nil
    end

    -- IMPORTANT: getSkillProgress() builds a full progress table and, for
    -- virtual skills, can copy storage-backed tables.  This HUD only needs the
    -- integer/base level, so use the lightweight scalar interface instead.
    local ok, base = pcall(interface.getSkillBase, skillId)
    if not ok or base == nil then
        return nil
    end

    return tonumber(base)
end

local function getLevelState()
    local interface = levelingInterface()
    if not interface or not interface.getState then
        return nil
    end

    local ok, state = pcall(interface.getState)
    if not ok then
        return nil
    end

    return state
end

local function skillDisplayName(skillId)
    return skillModel.displayName(skillId, l10n)
end

local function destroyElement()
    if element then
        element:destroy()
        element = nil
    end
    notification, viewportWidth, viewportHeight = nil, nil, nil
end

local function viewport()
    local index = ui.layers and ui.layers.indexOf and ui.layers.indexOf(HUD_LAYER)
    local layer = index and ui.layers[index]
    local size = layer and layer.size
    if size and size.x > 0 and size.y > 0 then return size end
    return ui.screenSize()
end

local function makeText(name, text, x, y, width, height, size, color, align)
    return {
        name = name,
        type = ui.TYPE.Text,
        template = I.MWUI.templates.textNormal,
        props = {
            text = tostring(text),
            autoSize = false,
            position = util.vector2(x, y),
            size = util.vector2(width, height),
            textSize = size,
            textColor = color,
            textAlignH = align or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = true,
            multiline = true,
            wordWrap = true,
            propagateEvents = true,
        },
    }
end

local function buildLevelProgressBar(levelState, width, x, y)
    local levelXp = tonumber(levelState.levelXp) or 0.0
    local required = tonumber(levelState.levelXpRequired) or 1.0

    local normalized = 0.0
    if required > 0 then
        normalized = clamp(levelXp / required, 0.0, 1.0)
    end

    local fillWidth = math.floor(math.max(0,width-10) * normalized + 0.5)
    if normalized > 0 and fillWidth < 1 then
        fillWidth = 1
    end

    return {
        name = 'skillHudCharacterXpBar',
        type = ui.TYPE.Container,
        props = {
            position = util.vector2(x, y),
            size = util.vector2(width, BAR_HEIGHT),
            autoSize = false,
            propagateEvents = true,
        },
        content = ui.content(meterStyle.content{prefix='skillHudCharacterXp',
            width=width,height=BAR_HEIGHT,filled=fillWidth,color=GOLD,light=IVORY}),
    }
end

local function buildLayout(skillId, skillBase, levelState, alpha, screen)
    local barWidth = meterStyle.width(screen.x)
    local width = math.max(1, math.min(math.max(PANEL_WIDTH,barWidth+PADDING*2),screen.x-PADDING*2))
    local contentWidth = math.max(1, width - PADDING * 2)
    barWidth=math.min(barWidth,contentWidth)
    local skillHeight = SKILL_TEXT_SIZE + 6
    local skillY = PADDING
    local barY = skillY + skillHeight + GAP
    local height = barY + BAR_HEIGHT + PADDING
    local centerY = clamp(screen.y * HUD_RELATIVE_Y, height / 2 + PADDING, screen.y - height / 2 - PADDING)

    local title = string.format(
        l10n('SkillHudSkillIncreased'),
        skillDisplayName(skillId),
        skillBase
    )

    return {
        name = 'requiemSkillProgressHud',
        layer = HUD_LAYER,
        type = ui.TYPE.Widget,
        props = {
            position = util.vector2(screen.x / 2, centerY),
            anchor = util.vector2(0.5, 0.5),
            size = util.vector2(width, height),
            autoSize = false,
            alpha = alpha,
            propagateEvents = true,
        },
        content = ui.content({
            makeText('skillHudSkill', title, PADDING, skillY, contentWidth, skillHeight,
                SKILL_TEXT_SIZE, GOLD, ui.ALIGNMENT.Center),
            buildLevelProgressBar(levelState, barWidth, (width-barWidth)/2, barY),
        }),
    }
end

local function showSkillLevelUp(skillId, skillBase)
    local levelState = getLevelState()
    if not levelState then
        return
    end

    visibleUntil = core.getRealTime() + DISPLAY_SECONDS

    destroyElement()
    local screen = viewport()
    notification = { skillId = skillId, skillBase = skillBase, levelState = levelState }
    viewportWidth, viewportHeight = screen.x, screen.y
    element = ui.create(
        buildLayout(skillId, skillBase, levelState, 1.0, screen),
        { noWarnUnused = true }
    )

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelProgressHUD] SkillLevelUp: %s -> %d | Character Level: %d | LevelXP %.2f / %.2f (%.1f%%)',
            skillDisplayName(skillId),
            skillBase,
            math.floor(
                (tonumber(levelState.characterLevel) or 1) + 0.00001
            ),
            tonumber(levelState.levelXp) or 0.0,
            tonumber(levelState.levelXpRequired) or 0.0,
            (
                (tonumber(levelState.levelXpRequired) or 0.0) > 0
                and (
                    (tonumber(levelState.levelXp) or 0.0)
                    / (tonumber(levelState.levelXpRequired) or 1.0)
                    * 100.0
                )
                or 0.0
            )
        )) end
    end
end

local function syncSnapshotsSilently()
    for _, skillId in ipairs(SKILL_IDS) do
        local base = getSkillBase(skillId)
        if base ~= nil then
            skillBaseSnapshot[skillId] = base
        end
    end
    initialized = true
end

local function initializeSnapshots()
    skillBaseSnapshot = {}

    for _, skillId in ipairs(SKILL_IDS) do
        local base = getSkillBase(skillId)
        if base ~= nil then
            skillBaseSnapshot[skillId] = base
        end
    end

    initialized = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelProgressHUD] Initialized | Skills tracked: %d',
            #SKILL_IDS
        )) end
    end
end

local function detectSkillLevelUps()
    local selectedSkillId = nil
    local selectedBase = nil
    local largestIncrease = 0.0

    for _, skillId in ipairs(SKILL_IDS) do
        local base = getSkillBase(skillId)
        if base ~= nil then
            local oldBase = skillBaseSnapshot[skillId]

            if oldBase ~= nil and base > oldBase then
                local increase = base - oldBase
                if increase > largestIncrease then
                    selectedSkillId = skillId
                    selectedBase = math.floor(base + 0.00001)
                    largestIncrease = increase
                end
            end

            skillBaseSnapshot[skillId] = base
        end
    end

    -- Crucially: partial skill progress does NOTHING here.
    -- Only a real Base skill increase produces the notification.
    if selectedSkillId then
        showSkillLevelUp(selectedSkillId, selectedBase)
    end
end

local function updateFade()
    if not element then
        return
    end

    local remaining = visibleUntil - core.getRealTime()

    if remaining <= 0 then
        destroyElement()
        return
    end

    if remaining >= FADE_SECONDS then
        return
    end

    local alpha = clamp(remaining / FADE_SECONDS, 0.0, 1.0)
    if element and element.layout then
        element.layout.props.alpha = alpha
        element:update()
    end
end

local function onFrame()
    -- UI-only work remains safe while Console/MainMenu pauses gameplay. The
    -- original real-time deadline still expires; no skill scans run here.
    updateFade()
    if not element or not notification then return end
    local screen = viewport()
    if screen.x == viewportWidth and screen.y == viewportHeight then return end
    viewportWidth, viewportHeight = screen.x, screen.y
    element.layout = buildLayout(notification.skillId, notification.skillBase,
        notification.levelState, element.layout.props.alpha, screen)
    element:update()
end

local function onUpdate(dt)
    skillScanElapsed = skillScanElapsed + math.max(0.0, tonumber(dt) or 0.0)
    if skillScanElapsed < SKILL_SCAN_INTERVAL then
        return
    end
    skillScanElapsed = 0.0

    -- Race/class chargen rewrites skill bases in large jumps. Those are starting
    -- stats, not skill level-ups, so never show the gameplay notification here.
    -- The committed paper-stage profile becomes the first gameplay baseline.
    if not chargenProgress.isGameplayReady() then
        destroyElement()
        syncSnapshotsSilently()
        initialized = false -- The committed profile must become the new baseline.
        return
    end

    if not initialized then
        initializeSnapshots()
        return
    end

    detectSkillLevelUps()
end

local function reset()
    destroyElement()
    initialized = false
    skillBaseSnapshot = {}
    visibleUntil, skillScanElapsed = 0, 0
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onFrame = onFrame,
        onLoad = reset,
        onInactive = reset,
    },
}
