-- Morrowind Requiem v0.38
-- Morrowind-style skill-level notification + Character Level progress.
--
-- IMPORTANT:
-- - The notification appears ONLY when a skill's BASE level increases.
-- - The progress bar is Character LevelXP, NOT Skill XP.
-- - Display-only: no UI mode, pause, cursor, control capture, or stat mutation.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local skillModel = require('scripts.Requiem.skill_model')

local DEBUG_LOGGING = true

local HUD_LAYER = 'HUD'
local WHITE_TEXTURE_PATH = 'textures/Requiem/white.png'

local PANEL_WIDTH = 470
local PANEL_HEIGHT = 100
local CONTENT_WIDTH = 430
local BAR_WIDTH = 430
local BAR_HEIGHT = 10

-- Lower-center notification, clear of the crosshair and most HUD widgets.
local HUD_RELATIVE_Y = 0.78

local DISPLAY_SECONDS = 3.00
local FADE_SECONDS = 0.50
-- Performance: skill level-up detection does not need frame-perfect polling.
-- 5 Hz keeps the notification effectively immediate while avoiding dozens of
-- interface calls and temporary tables every rendered frame.
local SKILL_SCAN_INTERVAL = 0.20

local l10n = core.l10n('Requiem')
local whiteTexture = ui.texture({
    path = WHITE_TEXTURE_PATH,
})

local element = nil
local initialized = false
local skillBaseSnapshot = {}
local visibleUntil = 0.0
local skillScanElapsed = 0.0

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
end

local function makeText(text, template, width, height, align)
    return {
        type = ui.TYPE.Text,
        template = template,
        props = {
            text = tostring(text),
            autoSize = false,
            size = util.vector2(width, height),
            textAlignH = align or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = true,
        },
    }
end

local function buildLevelProgressBar(levelState)
    local levelXp = tonumber(levelState.levelXp) or 0.0
    local required = tonumber(levelState.levelXpRequired) or 1.0

    local normalized = 0.0
    if required > 0 then
        normalized = clamp(levelXp / required, 0.0, 1.0)
    end

    local fillWidth = math.floor(BAR_WIDTH * normalized + 0.5)
    if normalized > 0 and fillWidth < 1 then
        fillWidth = 1
    end

    return {
        type = ui.TYPE.Container,
        props = {
            size = util.vector2(BAR_WIDTH, BAR_HEIGHT),
        },
        content = ui.content({
            {
                type = ui.TYPE.Image,
                props = {
                    position = util.vector2(0, 0),
                    size = util.vector2(BAR_WIDTH, BAR_HEIGHT),
                    resource = whiteTexture,
                    -- Dark brown-black track; the Morrowind box/border around
                    -- the whole notification supplies the strong visual frame.
                    color = util.color.rgb(0.08, 0.065, 0.045),
                    alpha = 0.92,
                },
            },
            {
                type = ui.TYPE.Image,
                props = {
                    position = util.vector2(0, 0),
                    size = util.vector2(fillWidth, BAR_HEIGHT),
                    resource = whiteTexture,
                    -- Muted parchment/gold fill, close to MWUI sand text.
                    color = util.color.rgb(0.72, 0.62, 0.40),
                    alpha = 0.95,
                },
            },
            {
                type = ui.TYPE.Container,
                template = I.MWUI.templates.box,
                props = {
                    position = util.vector2(0, 0),
                    size = util.vector2(BAR_WIDTH, BAR_HEIGHT),
                },
            },
        }),
    }
end

local function buildLayout(skillId, skillBase, levelState, alpha)
    local level = math.floor(
        (tonumber(levelState.characterLevel) or 1) + 0.00001
    )
    local levelXp = tonumber(levelState.levelXp) or 0.0
    local required = tonumber(levelState.levelXpRequired) or 0.0

    local title = string.format(
        l10n('SkillHudSkillIncreased'),
        skillDisplayName(skillId),
        skillBase
    )

    local progressText = string.format(
        l10n('SkillHudLevelProgress'),
        levelXp,
        required
    )

    local levelText = string.format(
        l10n('SkillHudCharacterLevel'),
        level
    )

    return {
        layer = HUD_LAYER,
        type = ui.TYPE.Container,
        template = I.MWUI.templates.boxSolidThick,
        props = {
            relativePosition = util.vector2(0.5, HUD_RELATIVE_Y),
            anchor = util.vector2(0.5, 0.5),
            size = util.vector2(PANEL_WIDTH, PANEL_HEIGHT),
            alpha = alpha,
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = I.MWUI.templates.padding,
                props = {
                    size = util.vector2(PANEL_WIDTH, PANEL_HEIGHT),
                },
                content = ui.content({
                    {
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = false,
                            gap = 4,
                            size = util.vector2(CONTENT_WIDTH, 78),
                        },
                        content = ui.content({
                            makeText(
                                title,
                                I.MWUI.templates.textHeader,
                                CONTENT_WIDTH,
                                24,
                                ui.ALIGNMENT.Center
                            ),
                            {
                                type = ui.TYPE.Flex,
                                props = {
                                    horizontal = true,
                                    size = util.vector2(CONTENT_WIDTH, 20),
                                },
                                content = ui.content({
                                    makeText(
                                        progressText,
                                        I.MWUI.templates.textNormal,
                                        CONTENT_WIDTH - 110,
                                        20,
                                        ui.ALIGNMENT.Start
                                    ),
                                    makeText(
                                        levelText,
                                        I.MWUI.templates.textNormal,
                                        110,
                                        20,
                                        ui.ALIGNMENT.End
                                    ),
                                }),
                            },
                            buildLevelProgressBar(levelState),
                        }),
                    },
                }),
            },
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
    element = ui.create(
        buildLayout(skillId, skillBase, levelState, 1.0),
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

local function isCharGenFinished()
    if not types.Player or not types.Player.isCharGenFinished then
        return true
    end
    local ok, finished = pcall(types.Player.isCharGenFinished, self)
    return ok and finished == true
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

local function onUpdate(dt)
    -- The fade is the only part that benefits from frame-rate updates, and only
    -- while the short notification widget actually exists.
    if element then
        updateFade()
    end

    skillScanElapsed = skillScanElapsed + math.max(0.0, tonumber(dt) or 0.0)
    if skillScanElapsed < SKILL_SCAN_INTERVAL then
        return
    end
    skillScanElapsed = 0.0

    -- Race/class chargen rewrites skill bases in large jumps. Those are starting
    -- stats, not skill level-ups, so never show the gameplay notification here.
    -- Keep snapshots synchronized so there is no delayed popup after chargen.
    if not isCharGenFinished() then
        destroyElement()
        syncSnapshotsSilently()
        return
    end

    if not initialized then
        initializeSnapshots()
        return
    end

    detectSkillLevelUps()
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
