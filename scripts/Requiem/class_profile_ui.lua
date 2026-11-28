-- Native chargen bridge and debug-start dispatcher.
-- Debug startup silently confirms the seeded profile through the shared owner.
-- New games are owned by chargen_post_editor.lua (native class at Socucius,
-- then post-chargen Requiem class + Birthsign). The old chargen interception
-- code remains inert for backwards compatibility with older save/events.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local balance = require('scripts.Requiem.balance_config')
local skillModel = require('scripts.Requiem.skill_model')

local DEBUG_LOGGING = false
local CHARGEN_UI = (((balance or {}).uiPresentation or {}).chargen or {})
local CHARGEN_SECTION_ALPHA = tonumber(CHARGEN_UI.sectionAlpha) or 0.18
local CHARGEN_SELECTED_ALPHA = tonumber(CHARGEN_UI.selectedAlpha) or 0.15
local CLASS_MAJOR_COUNT = balance.chargen.class.majorSkillCount or 3
local CLASS_MINOR_COUNT = balance.chargen.class.minorSkillCount or 3
local CLASS_FAVORED_COUNT = balance.chargen.class.favoredAttributeCount or 2

local CHARGEN_HOST_MODE = 'MainMenu'
local MIGRATION_HOST_MODE = 'Interface'
local PROFILE_LAYER = 'RequiemChargen'
local PREVIEW_LAYER = 'RequiemChargenSummary'
local PROFILE_OPEN_DELAY_SECONDS = math.max(0.0,
    tonumber(balance.chargen.profileOpenDelaySeconds) or 1.0)

local l10n = core.l10n('Requiem')

local rebuildUi

local element = nil
local draftMajor = {}
local draftMinor = {}
local draftSkillOrder = {}
local draftFavored = {}
local draftSpecialization = nil
local activeClassPage = 'specialization'
local initialMajor = {}
local initialMinor = {}
local initialSkillOrder = {}
local initialFavored = {}
local initialSpecialization = nil
local lockedClassName = nil
local safeGameplayElapsed = 0.0
local pendingModeActivationFrames = nil
local pendingNativeSwitchTimeout = nil
local nativeModeSwitchPending = false
local rebuilding = false
local fatalUiError = false
local bridgeOpenRequested = false
local dismissingNativeClass = false
local ownsProfileMode = false
local activeProfileMode = nil
local previousHudVisible = nil
local activeProfileLayer = PROFILE_LAYER
local profileLayerInsertRequested = false
local profileLayerInsertFrames = 0
local profileLayerReadyLogged = false
local nativeOpenPending = false
local pendingNativeOpenFrames = 0
local nativeInterfaceSwitchIssued = false
local nativeMenuOpen = false

-- Performance: when the chargen/profile UI is completely dormant, there is
-- no reason to rebuild a full RequiemLeveling state snapshot every frame.
-- Event-driven/open UI paths still run every frame; idle legacy-migration
-- polling is intentionally slow.
local idleProfilePollElapsed = 0.0
local IDLE_PROFILE_POLL_SECONDS = 0.50

-- Native MessageBox wizard companion. This panel is deliberately read-only:
-- native MyGUI MessageBox keeps all mouse input, while Lua only mirrors the
-- current configured Major/Minor profile in an original-class-menu-like summary.
local previewElement = nil
local pendingPreviewData = nil
local previewLayerInsertRequested = false
local previewLayerInsertFrames = 0
local previewLayerReadyLogged = false

-- Native chargen Class window interception.
local nativeClassWindow = nil
local nativeClassWindowKey = nil
local nativeClassRequested = false
local nativeClassRegistrationOk = false
local nativeClassMode = nil
local openedFromNativeClass = false
local applyStartingStatsOnConfirm = false

local SPECIALIZATIONS = {
    { id = 'combat', l10n = 'ClassProfileCombat' },
    { id = 'magic', l10n = 'ClassProfileMagic' },
    { id = 'stealth', l10n = 'ClassProfileStealth' },
}

local ATTRIBUTES = {
    { id = 'strength',     l10n = 'AttributeStrength' },
    { id = 'intelligence', l10n = 'AttributeIntelligence' },
    { id = 'willpower',    l10n = 'AttributeWillpower' },
    { id = 'agility',      l10n = 'AttributeAgility' },
    { id = 'speed',        l10n = 'AttributeSpeed' },
    { id = 'endurance',    l10n = 'AttributeEndurance' },
    { id = 'personality',  l10n = 'AttributePersonality' },
}

local function levelingInterface()
    return I.RequiemLeveling
end

local function getState()
    local interface = levelingInterface()
    if not interface or not interface.getState then
        return nil
    end
    return interface.getState()
end

local function copySet(source)
    local result = {}
    for key, value in pairs(source or {}) do
        if value then
            result[key] = true
        end
    end
    return result
end

local function arrayToSet(array)
    local result = {}
    for _, value in ipairs(array or {}) do
        result[value] = true
    end
    return result
end

local function setToArray(set)
    local result = {}
    for id, selected in pairs(set or {}) do
        if selected then
            result[#result + 1] = id
        end
    end
    table.sort(result)
    return result
end

local function copyArray(source)
    local result = {}
    for i, value in ipairs(source or {}) do result[i] = value end
    return result
end

local function skillOrderFromArrays(major, minor)
    local out, seen = {}, {}
    local function append(source, limit)
        local added = 0
        for _, id in ipairs(source or {}) do
            if added >= limit then break end
            if id and not seen[id] then
                seen[id] = true
                out[#out + 1] = id
                added = added + 1
            end
        end
    end
    append(major, CLASS_MAJOR_COUNT)
    append(minor, CLASS_MINOR_COUNT)
    return out
end

local function removeSkillFromOrder(skillId)
    for index, id in ipairs(draftSkillOrder or {}) do
        if id == skillId then
            table.remove(draftSkillOrder, index)
            return
        end
    end
end

local function ensureSkillInOrder(skillId)
    for _, id in ipairs(draftSkillOrder or {}) do
        if id == skillId then return end
    end
    draftSkillOrder[#draftSkillOrder + 1] = skillId
end

local function normalizeSkillState()
    local normalized, seen = {}, {}
    local function accept(id)
        if not id or seen[id] then return end
        if draftMajor[id] ~= true and draftMinor[id] ~= true then return end
        seen[id] = true
        normalized[#normalized + 1] = id
    end
    for _, id in ipairs(draftSkillOrder or {}) do accept(id) end

    -- Saved games from earlier builds may have role sets but no complete order.
    -- Append those deterministically without changing their Major/Minor role.
    local extras = {}
    for id, selected in pairs(draftMajor or {}) do if selected and not seen[id] then extras[#extras + 1] = id end end
    for id, selected in pairs(draftMinor or {}) do if selected and not seen[id] then extras[#extras + 1] = id end end
    table.sort(extras)
    for _, id in ipairs(extras) do accept(id) end

    -- Never allow the same skill to occupy both categories.
    for id, selected in pairs(draftMajor or {}) do
        if selected and draftMinor[id] then draftMinor[id] = nil end
    end

    -- Enforce configured limits without reclassifying any surviving choice.
    local majorSeen, minorSeen = 0, 0
    local final = {}
    for _, id in ipairs(normalized) do
        if draftMajor[id] then
            if majorSeen < CLASS_MAJOR_COUNT then
                majorSeen = majorSeen + 1
                final[#final + 1] = id
            else
                draftMajor[id] = nil
            end
        elseif draftMinor[id] then
            if minorSeen < CLASS_MINOR_COUNT then
                minorSeen = minorSeen + 1
                final[#final + 1] = id
            else
                draftMinor[id] = nil
            end
        end
    end
    draftSkillOrder = final
end

local function selectedSkillArrays()
    normalizeSkillState()
    local major, minor = {}, {}
    for _, id in ipairs(draftSkillOrder or {}) do
        if draftMajor[id] then major[#major + 1] = id
        elseif draftMinor[id] then minor[#minor + 1] = id end
    end
    return major, minor
end

local function countSet(set)
    local count = 0
    for _, selected in pairs(set or {}) do
        if selected then
            count = count + 1
        end
    end
    return count
end

local function toggleSkill(skillId)
    local isMajor = draftMajor[skillId] == true
    local isMinor = draftMinor[skillId] == true
    local majorCount = countSet(draftMajor)
    local minorCount = countSet(draftMinor)

    if isMinor then
        -- Minor is always deselected on a repeated click.
        draftMinor[skillId] = nil
        removeSkillFromOrder(skillId)
    elseif isMajor then
        if minorCount < CLASS_MINOR_COUNT then
            -- A repeated click on a Major demotes this exact skill to Minor.
            -- No other selected skill changes role.
            draftMajor[skillId] = nil
            draftMinor[skillId] = true
            ensureSkillInOrder(skillId)
        else
            -- No free Minor slot: repeated Major click simply deselects it.
            draftMajor[skillId] = nil
            removeSkillFromOrder(skillId)
        end
    else
        if majorCount < CLASS_MAJOR_COUNT then
            draftMajor[skillId] = true
            draftMinor[skillId] = nil
            ensureSkillInOrder(skillId)
        elseif minorCount < CLASS_MINOR_COUNT then
            draftMinor[skillId] = true
            draftMajor[skillId] = nil
            ensureSkillInOrder(skillId)
        else
            return
        end
    end

    normalizeSkillState()
    rebuildUi()
end

local function containsClassWord(value)
    if value == nil then
        return false
    end
    return tostring(value):lower():find('class', 1, true) ~= nil
end

local function scoreClassCandidate(key, value)
    local k = tostring(key):lower()
    local v = tostring(value):lower()
    local joined = k .. ' ' .. v

    if k == 'class' or v == 'class' then
        return 100
    end

    if joined:find('class', 1, true) then
        if joined:find('create', 1, true)
            or joined:find('generate', 1, true)
            or joined:find('description', 1, true)
            or joined:find('skill', 1, true)
            or joined:find('attribute', 1, true)
            or joined:find('special', 1, true)
        then
            return 10
        end
        return 50
    end

    return 0
end

local function discoverNativeClassWindow()
    if not I.UI or type(I.UI.WINDOW) ~= 'table' then
        return nil, nil
    end

    local bestKey = nil
    local bestValue = nil
    local bestScore = 0

    for key, value in pairs(I.UI.WINDOW) do
        local score = scoreClassCandidate(key, value)
        if score > bestScore then
            bestKey = key
            bestValue = value
            bestScore = score
        end
    end

    return bestKey, bestValue
end

local function discoverNativeClassMode()
    if I.UI and I.UI.getMode then
        local current = I.UI.getMode()
        if containsClassWord(current) then
            return current
        end
    end

    if not I.UI or type(I.UI.MODE) ~= 'table' then
        return nil
    end

    local best = nil
    local bestScore = 0
    for key, value in pairs(I.UI.MODE) do
        local score = scoreClassCandidate(key, value)
        if score > bestScore then
            best = value
            bestScore = score
        end
    end
    return best
end

local function getCurrentMode()
    if not I.UI or not I.UI.getMode then
        return nil
    end
    return I.UI.getMode()
end

local function modeContainsWindow(mode, windowName)
    if mode == nil or windowName == nil or not I.UI or not I.UI.getWindowsForMode then
        return false
    end

    local ok, windows = pcall(I.UI.getWindowsForMode, mode)
    if not ok or type(windows) ~= 'table' then
        return false
    end

    for key, value in pairs(windows) do
        if key == windowName or value == windowName then
            return true
        end
    end
    return false
end

local function nativeClassModeIsActuallyActive()
    local current = getCurrentMode()
    if current == nil then
        return false
    end

    -- Do not trust the registerWindow callback by itself. During startup a
    -- built-in window can be refreshed before its chargen step is actually
    -- active. The current mode must explicitly contain the Class window.
    if modeContainsWindow(current, nativeClassWindow) then
        nativeClassMode = current
        return true
    end

    return false
end

local function isCharGenFinished()
    if not types.Player or not types.Player.isCharGenFinished then
        return false
    end
    local ok, finished = pcall(types.Player.isCharGenFinished, self)
    return ok and finished == true
end

local function nativeClassShow()
    nativeClassRequested = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Native Class window requested | Key: %s | Window: %s | Current mode: %s',
            tostring(nativeClassWindowKey),
            tostring(nativeClassWindow),
            tostring(getCurrentMode())
        )) end
    end
end

local function nativeClassHide()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:ChargenUI] Native Class window hide callback.') end
    end
end

local function registerNativeClassOverride()
    if not I.UI or not I.UI.registerWindow then
        if requiemDebugEnabled() then print('[Requiem:ChargenUI] registerWindow unavailable; native Class window cannot be replaced.') end
        return false
    end

    local key, window = discoverNativeClassWindow()
    if window == nil then
        if requiemDebugEnabled() then print('[Requiem:ChargenUI] No Class-like I.UI.WINDOW entry discovered; migration UI fallback remains available.') end
        return false
    end

    local ok, err = pcall(
        I.UI.registerWindow,
        window,
        nativeClassShow,
        nativeClassHide
    )
    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Failed to register native Class override for %s=%s: %s',
            tostring(key),
            tostring(window),
            tostring(err)
        )) end
        return false
    end

    nativeClassWindowKey = key
    nativeClassWindow = window
    nativeClassRegistrationOk = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Registered native Class override | Key: %s | Window: %s',
            tostring(key),
            tostring(window)
        )) end
    end

    return true
end

local function destroyPreviewElement()
    if previewElement then
        previewElement:destroy()
        previewElement = nil
    end
end

local function ensurePreviewLayer()
    if not ui.layers or not ui.layers.indexOf or not ui.layers.insertAfter then
        return false
    end

    if ui.layers.indexOf(PREVIEW_LAYER) then
        previewLayerInsertRequested = false
        previewLayerInsertFrames = 0
        if not previewLayerReadyLogged and DEBUG_LOGGING then
            previewLayerReadyLogged = true
            if requiemDebugEnabled() then print('[Requiem:ChargenSummary] Read-only layer ready above Modal: ' .. PREVIEW_LAYER) end
        end
        return true
    end

    if not ui.layers.indexOf('Modal') then
        return false
    end

    if previewLayerInsertRequested then
        previewLayerInsertFrames = previewLayerInsertFrames + 1
        if previewLayerInsertFrames < 30 then
            return false
        end
        previewLayerInsertRequested = false
        previewLayerInsertFrames = 0
    end

    -- Important: non-interactive. It is drawn just above Modal so the live
    -- summary stays visible beside the native MessageBox, but it never enters
    -- mouse hit-testing and therefore cannot steal focus.
    ui.layers.insertAfter('Modal', PREVIEW_LAYER, { interactive = false })
    previewLayerInsertRequested = true
    previewLayerInsertFrames = 0
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:ChargenSummary] Requested read-only layer immediately above Modal') end
    end
    return false
end

local ATTRIBUTE_L10N = {
    strength = 'AttributeStrength',
    intelligence = 'AttributeIntelligence',
    willpower = 'AttributeWillpower',
    agility = 'AttributeAgility',
    speed = 'AttributeSpeed',
    endurance = 'AttributeEndurance',
    personality = 'AttributePersonality',
}

local SPECIALIZATION_L10N = {
    combat = 'ClassProfileCombat',
    magic = 'ClassProfileMagic',
    stealth = 'ClassProfileStealth',
}

local skillNameCache = nil

local function buildSkillNameCache()
    if skillNameCache then
        return
    end
    skillNameCache = {}
    for _, def in ipairs(skillModel.activeDefinitions(l10n)) do
        skillNameCache[def.id] = def.name or def.id
    end
end

local function localizedAttribute(id)
    if not id or id == '' then
        return '-'
    end
    local key = ATTRIBUTE_L10N[id]
    return key and l10n(key) or tostring(id)
end

local function localizedSpecialization(id)
    if not id or id == '' then
        return '-'
    end
    local key = SPECIALIZATION_L10N[id]
    return key and l10n(key) or tostring(id)
end

local function localizedSkill(id)
    if not id or id == '' then
        return '-'
    end
    buildSkillNameCache()
    return skillNameCache[id] or tostring(id)
end

local function previewStage(state)
    state = tonumber(state)
    if state == 200 then
        return l10n('ClassProfileStageEditor')
    elseif state == 210 then
        return l10n('ClassProfileStageSpecialization')
    elseif state == 220 or state == 221 then
        return l10n('ClassProfileStageFavoredAttribute')
    elseif state == 230 or (state and state >= 240 and state <= 242) then
        return string.format(l10n('ClassProfileStageMajor'), 1)
    elseif state == 231 or (state and state >= 243 and state <= 245) then
        return string.format(l10n('ClassProfileStageMajor'), 2)
    elseif state == 232 or (state and state >= 246 and state <= 248) then
        return string.format(l10n('ClassProfileStageMajor'), 3)
    elseif state == 233 or (state and state >= 249 and state <= 251) then
        return string.format(l10n('ClassProfileStageMinor'), 1)
    elseif state == 234 or (state and state >= 252 and state <= 254) then
        return string.format(l10n('ClassProfileStageMinor'), 2)
    elseif state == 235 or (state and state >= 255 and state <= 257) then
        return string.format(l10n('ClassProfileStageMinor'), 3)
    end
    return l10n('ClassProfileStageCreation')
end

local function previewTextLine(text, header)
    return {
        type = ui.TYPE.Text,
        template = header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props = {
            text = tostring(text),
            autoSize = true,
            textSize = header and 17 or 15,
        },
    }
end

local function previewSection(title, values)
    local content = { previewTextLine(title, true) }
    for i, value in ipairs(values or {}) do
        content[#content + 1] = previewTextLine(string.format('  %d. %s', i, value), false)
    end
    return {
        type = ui.TYPE.Flex,
        props = { horizontal = false, gap = 1, arrange = ui.ALIGNMENT.Start },
        content = ui.content(content),
    }
end

local function editorValue(value, placeholder)
    if value and value ~= '' and value ~= '-' then
        return value
    end
    return placeholder
end

local function previewEditorRow(value, placeholder, filled)
    return {
        type = ui.TYPE.Container,
        template = I.MWUI.templates.boxSolid,
        props = {
            size = util.vector2(310, 28),
        },
        content = ui.content({
            {
                type = ui.TYPE.Text,
                template = filled and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
                props = {
                    text = editorValue(value, placeholder),
                    autoSize = false,
                    size = util.vector2(290, 24),
                    position = util.vector2(10, 2),
                    textSize = filled and 15 or 14,
                    textAlignH = ui.ALIGNMENT.Center,
                    textAlignV = ui.ALIGNMENT.Center,
                },
            },
        }),
    }
end

local function buildEditorMirrorLayout(data)
    local screen = ui.screenSize()
    local width = 330
    local height = 374

    -- Keep the mirror immediately beside the native MessageBox on ordinary
    -- widescreen resolutions. On narrow windows fall back to the left edge so
    -- it never leaves the screen. The layer is non-interactive, so all clicks
    -- still go to the native MWScript buttons underneath/beside it.
    local rightX = math.floor(screen.x * 0.5 + 260)
    local x
    if rightX + width <= screen.x - 20 then
        x = rightX
    else
        x = 20
    end
    local y = math.max(20, math.floor(screen.y * 0.5 - height * 0.5))

    local favored = data.favoredAttributes or {}
    local major = data.majorSkills or {}
    local minor = data.minorSkills or {}

    local spec = localizedSpecialization(data.specialization)
    local attr1 = localizedAttribute(favored[1])
    local attr2 = localizedAttribute(favored[2])
    local m1 = localizedSkill(major[1])
    local m2 = localizedSkill(major[2])
    local m3 = localizedSkill(major[3])
    local n1 = localizedSkill(minor[1])
    local n2 = localizedSkill(minor[2])
    local n3 = localizedSkill(minor[3])

    return {
        layer = PREVIEW_LAYER,
        type = ui.TYPE.Container,
        props = {
            position = util.vector2(x, y),
            size = util.vector2(width, height),
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = uiStyle.frameTemplate(true),
                props = { size = util.vector2(width, height) },
                content = ui.content({
                    {
                        type = ui.TYPE.Container,
                        template = I.MWUI.templates.padding,
                        content = ui.content({
                            {
                                type = ui.TYPE.Flex,
                                props = { horizontal = false, gap = 5, arrange = ui.ALIGNMENT.Start },
                                content = ui.content({
                                    previewTextLine(l10n('ClassProfileCurrentSelection'), true),
                                    previewEditorRow(spec, l10n('ClassProfileSpecialization'), data.specialization ~= nil and data.specialization ~= ''),
                                    previewEditorRow(attr1, string.format(l10n('ClassProfileAttributeSlot'), 1), favored[1] ~= nil and favored[1] ~= ''),
                                    previewEditorRow(attr2, string.format(l10n('ClassProfileAttributeSlot'), 2), favored[2] ~= nil and favored[2] ~= ''),
                                    previewEditorRow(m1, 'Major 1', major[1] ~= nil and major[1] ~= ''),
                                    previewEditorRow(m2, 'Major 2', major[2] ~= nil and major[2] ~= ''),
                                    previewEditorRow(m3, 'Major 3', major[3] ~= nil and major[3] ~= ''),
                                    previewEditorRow(n1, 'Minor 1', minor[1] ~= nil and minor[1] ~= ''),
                                    previewEditorRow(n2, 'Minor 2', minor[2] ~= nil and minor[2] ~= ''),
                                    previewEditorRow(n3, 'Minor 3', minor[3] ~= nil and minor[3] ~= ''),
                                }),
                            },
                        }),
                    },
                }),
            },
        }),
    }
end

local function buildPreviewLayout(data)
    -- In the central editor, replace the old grouped summary with a compact
    -- mirror of the nine editable rows. Selected values become the visible row
    -- captions immediately after each choice; only empty slots keep labels such
    -- as "Major 1" / "Minor 2". During a sub-menu we keep the richer grouped
    -- summary so the rest of the current profile stays visible while choosing.
    if tonumber(data.state) == 200 then
        return buildEditorMirrorLayout(data)
    end

    local screen = ui.screenSize()
    local width = 430
    local x = 28
    local y = math.max(28, math.floor(screen.y * 0.10))

    local favored = data.favoredAttributes or {}
    local major = data.majorSkills or {}
    local minor = data.minorSkills or {}

    return {
        layer = PREVIEW_LAYER,
        type = ui.TYPE.Container,
        props = {
            position = util.vector2(x, y),
            size = util.vector2(width, 440),
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = uiStyle.frameTemplate(true),
                props = { size = util.vector2(width, 440) },
                content = ui.content({
                    {
                        type = ui.TYPE.Container,
                        template = I.MWUI.templates.padding,
                        content = ui.content({
                            {
                                type = ui.TYPE.Flex,
                                props = { horizontal = false, gap = 7, arrange = ui.ALIGNMENT.Start },
                                content = ui.content({
                                    previewTextLine(l10n('ClassProfileCurrentClassSelection'), true),
                                    previewTextLine(previewStage(data.state), false),
                                    previewTextLine(l10n('ClassProfileSpecialization') .. ': ' .. localizedSpecialization(data.specialization), false),
                                    previewSection(l10n('ClassProfileFavoredAttributesShort'), {
                                        localizedAttribute(favored[1]),
                                        localizedAttribute(favored[2]),
                                    }),
                                    previewSection(l10n('ClassProfileMajorSkills'), {
                                        localizedSkill(major[1]),
                                        localizedSkill(major[2]),
                                        localizedSkill(major[3]),
                                    }),
                                    previewSection(l10n('ClassProfileMinorSkills'), {
                                        localizedSkill(minor[1]),
                                        localizedSkill(minor[2]),
                                        localizedSkill(minor[3]),
                                    }),
                                }),
                            },
                        }),
                    },
                }),
            },
        }),
    }
end

local function rebuildPreview()
    if not pendingPreviewData or pendingPreviewData.active ~= true then
        destroyPreviewElement()
        return
    end
    if not ensurePreviewLayer() then
        return
    end
    destroyPreviewElement()
    previewElement = ui.create(buildPreviewLayout(pendingPreviewData), { noWarnUnused = true })
end

local function destroyElement()
    if element then
        element:destroy()
        element = nil
    end
end

local function removeOwnProfileMode()
    if not I.UI then
        return
    end

    if ownsProfileMode and activeProfileMode and I.UI.removeMode then
        pcall(I.UI.removeMode, activeProfileMode)
    end
    ownsProfileMode = false
    activeProfileMode = nil

    if previousHudVisible ~= nil and I.UI.setHudVisibility then
        pcall(I.UI.setHudVisibility, previousHudVisible)
    end
    previousHudVisible = nil
end

local function activateMigrationProfileMode()
    if not I.UI or not I.UI.setMode then
        return false, 'I.UI.setMode is unavailable'
    end

    if previousHudVisible == nil and I.UI.isHudVisible then
        local okHud, visible = pcall(I.UI.isHudVisible)
        if okHud then
            previousHudVisible = visible == true
        end
    end

    local ok, err = pcall(function()
        -- Existing-save migration runs after chargen, where normal Interface
        -- mode is valid and provides the expected cursor/input behavior.
        I.UI.setMode(MIGRATION_HOST_MODE)
        if I.UI.setHudVisibility then
            I.UI.setHudVisibility(false)
        end
    end)
    if not ok then
        return false, err
    end

    ownsProfileMode = true
    activeProfileMode = MIGRATION_HOST_MODE
    return true
end

local function sendMenuEvent(eventName, data)
    if not types.Player or not types.Player.sendMenuEvent then
        return false, 'types.Player.sendMenuEvent is unavailable'
    end
    local ok, err = pcall(types.Player.sendMenuEvent, self, eventName, data or {})
    if not ok then
        return false, err
    end
    return true
end

local function closeNativeMenuUi(reason, releaseBridge)
    if nativeMenuOpen then
        local okMenu, menuErr = sendMenuEvent('Requiem_CloseChargenMenu', {
            reason = reason or 'player-controller',
        })
        if not okMenu then
            if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Failed to send MENU close event: ' .. tostring(menuErr)) end
        end
    end

    nativeMenuOpen = false
    openedFromNativeClass = false
    applyStartingStatsOnConfirm = false
    nativeOpenPending = false
    nativeInterfaceSwitchIssued = false
    pendingNativeOpenFrames = 0

    removeOwnProfileMode()

    if releaseBridge then
        core.sendGlobalEvent('Requiem_ChargenClassProfileConfirmed', {})
    end
end

local function closeProfileUi()
    local wasNative = openedFromNativeClass
    local modeToClose = getCurrentMode()

    destroyElement()
    pendingModeActivationFrames = nil
    pendingNativeOpenFrames = 0
    pendingNativeSwitchTimeout = nil
    nativeModeSwitchPending = false
    nativeInterfaceSwitchIssued = false
    bridgeOpenRequested = false
    nativeOpenPending = false
    safeGameplayElapsed = 0.0

    if wasNative then
        -- The addon is holding CharGenClassNPC at state 11. Release it while
        -- our cursor-host mode is still active; the MWScript resumes only after
        -- we remove that mode below and MenuMode becomes false again.
        core.sendGlobalEvent('Requiem_ChargenClassProfileConfirmed', {})
    end

    removeOwnProfileMode()

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Closed | Chargen flow: %s | Closed cursor host: %s',
            tostring(wasNative), tostring(modeToClose)
        )) end
    end

    openedFromNativeClass = false
    applyStartingStatsOnConfirm = false
    nativeClassMode = nil
end

local function makeText(text, width, header, height, alignH)
    return {
        type = ui.TYPE.Text,
        template = header
            and I.MWUI.templates.textHeader
            or I.MWUI.templates.textNormal,
        props = {
            text = tostring(text),
            autoSize = width == nil,
            size = width and util.vector2(width, height or 26) or nil,
            textSize = header and 18 or 15,
            textAlignH = alignH or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = true,
        },
    }
end

local function flatPanel(content, width, height, opts)
    opts = opts or {}
    return {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate {
            alpha = opts.alpha == nil and CHARGEN_SECTION_ALPHA or opts.alpha,
            padding = opts.padding or { left=8, right=8, top=6, bottom=6 },
        },
        props = {
            autoSize = false,
            size = util.vector2(width, height),
            propagateEvents = false,
        },
        content = ui.content(content or {}),
    }
end

local function makeButton(label, onClick, width, height, selected)
    local buttonLabel = tostring(label)
    local w, h = width or 72, height or 28
    local titleColor = selected and itemPicker.selectedTextColor or nil
    local children = {
        {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textHeader,
            props = {
                position = util.vector2(0, 0),
                size = util.vector2(w, h),
                autoSize = false,
                text = buttonLabel,
                textColor = titleColor,
                textSize = 15,
                textAlignH = ui.ALIGNMENT.Center,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                propagateEvents = true,
            },
        },
    }
    if selected then children[#children + 1] = itemPicker.selectionAccent(true, h) end
    return {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate {
            alpha = selected and CHARGEN_SELECTED_ALPHA or 0.0,
            padding = 0,
        },
        props = {
            autoSize = false,
            size = util.vector2(w, h),
            propagateEvents = false,
        },
        events = {
            mousePress = async:callback(function(event)
                if DEBUG_LOGGING then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ChargenUIInput] Press | Button: %s | Mouse: %s',
                        buttonLabel, tostring(event and event.button)
                    )) end
                end
                return false
            end),
            mouseClick = async:callback(function()
                if DEBUG_LOGGING then
                    if requiemDebugEnabled() then print('[Requiem:ChargenUIInput] Click | Button: ' .. buttonLabel) end
                end
                if onClick then onClick() end
                return false
            end),
        },
        content = ui.content(children),
    }
end

local function makeRow(children, gap, centered)
    return {
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            gap = gap or 6,
            arrange = centered == false
                and ui.ALIGNMENT.Start
                or ui.ALIGNMENT.Center,
        },
        content = ui.content(children),
    }
end

local function canConfirm()
    return countSet(draftMajor) == CLASS_MAJOR_COUNT
        and countSet(draftMinor) == CLASS_MINOR_COUNT
        and countSet(draftFavored) == CLASS_FAVORED_COUNT
        and (
            draftSpecialization == 'combat'
            or draftSpecialization == 'magic'
            or draftSpecialization == 'stealth'
        )
end

local function selectFavored(attributeId)
    if draftFavored[attributeId] then
        draftFavored[attributeId] = nil
    else
        if countSet(draftFavored) >= CLASS_FAVORED_COUNT then
            return
        end
        draftFavored[attributeId] = true
    end
    rebuildUi()
end

local function selectSpecialization(specialization)
    draftSpecialization = specialization
    rebuildUi()
end

local function resetDraft()
    draftSkillOrder = copyArray(initialSkillOrder)
    draftMajor = copySet(initialMajor)
    draftMinor = copySet(initialMinor)
    normalizeSkillState()
    draftFavored = copySet(initialFavored)
    draftSpecialization = initialSpecialization
    activeClassPage = 'specialization'
    rebuildUi()
end

local function skillGroups()
    local groups = {
        combat = {},
        magic = {},
        stealth = {},
    }

    for _, def in ipairs(skillModel.activeDefinitions(l10n)) do
        local specialization = def.specialization
        if groups[specialization] then
            groups[specialization][#groups[specialization] + 1] = {
                id = def.id,
                name = def.name or def.id,
            }
        end
    end

    for _, specialization in ipairs(SPECIALIZATIONS) do
        local group = groups[specialization.id]
        table.sort(group, function(a, b)
            return tostring(a.name) < tostring(b.name)
        end)
    end

    return groups
end

local CLASS_SKILL_COLUMN_WIDTH = 266
local CLASS_SELECTION_BODY_HEIGHT = 350
local CLASS_PAGE_WIDTH = 900
local CLASS_PAGE_ORDER = { 'specialization', 'favored', 'skills' }

local function makeSkillRow(skill)
    local skillId = skill.id
    local majorSelected = draftMajor[skillId] == true
    local minorSelected = draftMinor[skillId] == true
    local selected = majorSelected or minorSelected
    local role = majorSelected and l10n('ClassProfileMajorShort')
        or (minorSelected and l10n('ClassProfileMinorShort') or '')

    return makeRow({
        makeButton(skill.name, function() toggleSkill(skillId) end, 194, 26, selected),
        makeText(role, 48, false, 26, ui.ALIGNMENT.Center),
    }, 3, false)
end

local function makeSkillColumn(specialization, skills)
    local content = {
        makeText(l10n(specialization.l10n), CLASS_SKILL_COLUMN_WIDTH-16, true, 28, ui.ALIGNMENT.Center),
    }

    for _, skill in ipairs(skills) do
        content[#content + 1] = makeSkillRow(skill)
    end

    return flatPanel({
        {
            type = ui.TYPE.Flex,
            props = {
                horizontal = false,
                gap = 2,
                arrange = ui.ALIGNMENT.Start,
            },
            content = ui.content(content),
        },
    }, CLASS_SKILL_COLUMN_WIDTH, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=8,right=8,top=5,bottom=5} })
end

local function setClassPage(page)
    activeClassPage = page
    rebuildUi()
end

local function classPageLabel(page)
    if page == 'favored' then return l10n('ChargenFavoredSidebarTitle') end
    if page == 'skills' then return l10n('ClassProfileSkillsTab') end
    return l10n('ClassProfileSpecialization')
end

local function makeClassPageNav(width)
    local index = 1
    for i, page in ipairs(CLASS_PAGE_ORDER) do
        if page == activeClassPage then index = i; break end
    end
    local function step(delta)
        index = index + delta
        if index < 1 then index = #CLASS_PAGE_ORDER end
        if index > #CLASS_PAGE_ORDER then index = 1 end
        setClassPage(CLASS_PAGE_ORDER[index])
    end
    local labelWidth = math.max(320, (width or CLASS_PAGE_WIDTH) - 140)
    return makeRow({
        makeButton('<', function() step(-1) end, 50, 30),
        makeText(classPageLabel(activeClassPage), labelWidth, true, 30, ui.ALIGNMENT.Center),
        makeButton('>', function() step(1) end, 50, 30),
    }, 10)
end

local function makeSpecializationPage(width)
    local rows = {
        makeText(l10n('ClassProfileSpecialization'), width-30, true, 28, ui.ALIGNMENT.Center),
        makeText(l10n('ClassProfileSpecializationHint'), width-40, false, 24, ui.ALIGNMENT.Center),
    }
    for _, specialization in ipairs(SPECIALIZATIONS) do
        local specId = specialization.id
        rows[#rows + 1] = makeButton(
            l10n(specialization.l10n),
            function() selectSpecialization(specId) end,
            420, 42, draftSpecialization == specId
        )
    end
    return flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=8,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content(rows),
    }}, width, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=12,right=12,top=12,bottom=12} })
end

local function makeFavoredPage(width)
    local left, right = {}, {}
    for index, attribute in ipairs(ATTRIBUTES) do
        local button = makeButton(
            l10n(attribute.l10n),
            function() selectFavored(attribute.id) end,
            300, 36, draftFavored[attribute.id] == true
        )
        if index <= 4 then left[#left + 1] = button else right[#right + 1] = button end
    end
    local function column(items)
        return {
            type=ui.TYPE.Flex,
            props={horizontal=false,gap=6,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
            content=ui.content(items),
        }
    end
    return flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=8,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            makeText(l10n('ChargenFavoredSidebarTitle'), width-30, true, 28, ui.ALIGNMENT.Center),
            makeText(string.format(l10n('ChargenFavoredSidebarHint'), CLASS_FAVORED_COUNT, balance.chargen.favoredAttributeBonus), width-40, false, 24, ui.ALIGNMENT.Center),
            makeRow({ column(left), column(right) }, 18),
        }),
    }}, width, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=12,right=12,top=12,bottom=12} })
end

local function makeSkillsPage(width, groups)
    return flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=5,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            makeText(l10n('ClassProfileSkillHint'), width-40, false, 28, ui.ALIGNMENT.Center),
            makeRow({
                makeSkillColumn(SPECIALIZATIONS[1], groups.combat),
                makeSkillColumn(SPECIALIZATIONS[2], groups.magic),
                makeSkillColumn(SPECIALIZATIONS[3], groups.stealth),
            }, 8),
        }),
    }}, width, CLASS_SELECTION_BODY_HEIGHT + 42, { alpha=0.0, padding={left=4,right=4,top=0,bottom=0} })
end

local function confirmDraft()
    if rebuilding or not canConfirm() then
        return
    end

    local interface = levelingInterface()
    if not interface or not interface.setClassProfile then
        return
    end

    local major, minor = selectedSkillArrays()
    local favored = setToArray(draftFavored)

    local ok, err = interface.setClassProfile(
        major,
        minor,
        draftSpecialization,
        favored,
        applyStartingStatsOnConfirm,
        lockedClassName
    )

    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUIError] Failed to save profile: %s',
            tostring(err)
        )) end
        return
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Confirmed | Major: %s | Minor: %s | Favored: %s | Specialization: %s | Applied starting stats: %s',
            table.concat(major, ', '),
            table.concat(minor, ', '),
            table.concat(favored, ', '),
            tostring(draftSpecialization),
            tostring(applyStartingStatsOnConfirm)
        )) end
    end

    -- OpenMW's debug/bypass new-game path skips the normal post-chargen editor
    -- (and therefore never reaches chargen_post_editor.lua's Birthsign-complete
    -- starter-perk grant). The legacy profile UI is the chargen owner in that
    -- path, so grant through the same idempotent RequiemPerks interface here.
    -- Existing-save migration is safe too: grantStartingPerkPoints() returns 0
    -- once starterUnlocked has already been persisted/migrated.
    if not openedFromNativeClass then
        local starterGranted = 0
        local perks = I.RequiemPerks
        if perks and type(perks.grantStartingPerkPoints) == 'function' then
            local grantOk, granted = pcall(perks.grantStartingPerkPoints)
            if grantOk then
                starterGranted = tonumber(granted) or 0
            else
                if requiemDebugEnabled() then print('[Requiem:ChargenUI:WARN] Debug/bypass starter perk grant failed: ' .. tostring(granted)) end
            end
        end
        if DEBUG_LOGGING then
            local available = perks and type(perks.getPerkPoints) == 'function'
                and tonumber(perks.getPerkPoints()) or 0
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Perks] DEBUG/BYPASS STARTER GRANT | +%d | available %d',
                starterGranted, available
            )) end
        end
        if starterGranted > 0 then
            ui.showMessage(l10n('ChargenCompleteWithPerks', { count = starterGranted }))
        else
            ui.showMessage(l10n('ClassProfileApplied'))
        end
    end
    closeProfileUi()
end

local BACKDROP_TEXTURE = ui.texture { path = 'textures/Requiem/white.png' }

local lastLegacyLayoutDiagnostic = nil

local function profileViewportSize()
    -- In OpenMW debug/bypass new-game mode the legacy migration editor is the
    -- class UI that gets shown. macOS Retina can expose a backing-pixel
    -- screenSize while the active Lua UI layer uses a different coordinate
    -- space, so prefer the actual layer size when available.
    if ui.layers and ui.layers.indexOf then
        local index = ui.layers.indexOf(activeProfileLayer)
        local layer = index and ui.layers[index] or nil
        if layer and layer.size and layer.size.x > 0 and layer.size.y > 0 then
            return layer.size
        end
    end
    return ui.screenSize()
end

local function buildLayout()
    local groups = skillGroups()
    local rawScreen = ui.screenSize()
    local screen = profileViewportSize()
    local panelWidth = math.min(tonumber(CHARGEN_UI.classWidth) or 1120, screen.x - 40)
    local panelHeight = math.min(tonumber(CHARGEN_UI.classHeight) or 820, screen.y - 40)
    local innerWidth = panelWidth - 36
    local pageWidth = math.min(CLASS_PAGE_WIDTH, innerWidth - 20)

    local status = string.format(
        l10n('ClassProfileCounts'),
        countSet(draftMajor), CLASS_MAJOR_COUNT,
        countSet(draftMinor), CLASS_MINOR_COUNT,
        countSet(draftFavored), CLASS_FAVORED_COUNT
    )

    local confirmLabel = canConfirm()
        and l10n('ClassProfileConfirm')
        or string.format(l10n('ClassProfileConfirmIncomplete'), CLASS_MAJOR_COUNT, CLASS_MINOR_COUNT, CLASS_FAVORED_COUNT)

    local pageContent
    if activeClassPage == 'favored' then
        pageContent = makeFavoredPage(pageWidth)
    elseif activeClassPage == 'skills' then
        pageContent = makeSkillsPage(pageWidth, groups)
    else
        activeClassPage = 'specialization'
        pageContent = makeSpecializationPage(pageWidth)
    end

    local classNameBlock = flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=1,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            makeText(l10n('ChargenNativeClassName'), innerWidth-30, true, 20, ui.ALIGNMENT.Center),
            makeText(tostring(lockedClassName or l10n('ChargenDefaultClassName')), math.min(620, innerWidth-60), true, 26, ui.ALIGNMENT.Center),
            makeText(l10n('ChargenNativeClassNameHint'), innerWidth-50, false, 20, ui.ALIGNMENT.Center),
        }),
    }}, innerWidth, 76)

    local editorBlock = flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=6,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            makeClassPageNav(pageWidth),
            makeText(status, innerWidth-30, true, 24, ui.ALIGNMENT.Center),
            pageContent,
        }),
    }}, innerWidth, 470)

    local footer = makeRow({
        makeButton(l10n('ClassProfileReset'), resetDraft, 190, 34),
        makeButton(confirmLabel, confirmDraft, 380, 34),
    }, 12)

    local panelContent = {
        makeText(l10n('ClassProfileTitle'), innerWidth, true, 30, ui.ALIGNMENT.Center),
        makeText(string.format(l10n('ClassProfileDescription'), CLASS_MAJOR_COUNT, CLASS_MINOR_COUNT, CLASS_FAVORED_COUNT), innerWidth, false, 30, ui.ALIGNMENT.Center),
        classNameBlock,
        editorBlock,
        footer,
    }

    local panel = {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
        props = {
            relativePosition = util.vector2(0.5, 0.5),
            anchor = util.vector2(0.5, 0.5),
            autoSize = false,
            size = util.vector2(panelWidth, panelHeight),
            propagateEvents = false,
        },
        content = ui.content({{
            type = ui.TYPE.Container,
            template = uiStyle.flatPanelTemplate { alpha=0.0, padding={left=16,right=16,top=12,bottom=12} },
            props={autoSize=false,size=util.vector2(panelWidth-4,panelHeight-4),propagateEvents=false},
            content=ui.content({{
                type=ui.TYPE.Flex,
                props={autoSize=false,size=util.vector2(panelWidth-36,panelHeight-28),horizontal=false,gap=6,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
                content=ui.content(panelContent),
            }}),
        }}),
    }

    local diagnostic = string.format('%.0fx%.0f|%.0fx%.0f|%s|arrows',
        rawScreen.x, rawScreen.y, screen.x, screen.y, tostring(activeProfileLayer))
    if diagnostic ~= lastLegacyLayoutDiagnostic then
        lastLegacyLayoutDiagnostic = diagnostic
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LegacyClassLayout] screen %.0fx%.0f | layer %.0fx%.0f | host=Widget | panel=arrow-paged-centered | layerName=%s',
            rawScreen.x, rawScreen.y, screen.x, screen.y, tostring(activeProfileLayer)
        )) end
    end

    return {
        layer = activeProfileLayer,
        type = ui.TYPE.Widget,
        props = {
            size = screen,
            propagateEvents = false,
        },
        events = {
            mousePress = async:callback(function() return false end),
            mouseRelease = async:callback(function() return false end),
            mouseClick = async:callback(function() return false end),
        },
        content = ui.content({
            {
                type = ui.TYPE.Image,
                props = {
                    size = screen,
                    resource = BACKDROP_TEXTURE,
                    color = util.color.rgb(0.035, 0.035, 0.035),
                    alpha = 1.0,
                },
                events = {
                    mousePress = async:callback(function(event)
                        if DEBUG_LOGGING then
                            if requiemDebugEnabled() then print(string.format(
                                '[Requiem:ChargenUIInput] Backdrop Press | Mouse: %s | Pos: %s',
                                tostring(event and event.button), tostring(event and event.position)
                            )) end
                        end
                        return false
                    end),
                },
            },
            panel,
        }),
    }
end

rebuildUi = function()
    if rebuilding then
        return
    end

    rebuilding = true
    destroyElement()
    element = ui.create(buildLayout(), {
        noWarnUnused = true,
    })
    rebuilding = false
end

local function chooseSeedProfile(state)
    if state and state.classProfileConfirmed == true then
        return state
    end

    local interface = levelingInterface()
    local profile = nil

    if interface and interface.getEngineClassProfile then
        local ok, result = pcall(interface.getEngineClassProfile)
        if ok and type(result) == 'table' then
            profile = result
        end
    end

    if type(profile) ~= 'table'
        or type(profile.majorSkills) ~= 'table'
        or #profile.majorSkills ~= CLASS_MAJOR_COUNT
        or type(profile.minorSkills) ~= 'table'
        or #profile.minorSkills ~= CLASS_MINOR_COUNT
        or type(profile.favoredAttributes) ~= 'table'
        or #profile.favoredAttributes ~= CLASS_FAVORED_COUNT
    then
        profile = state
    end

    return profile
end

local function openProfileUi(state, fromNativeClass)
    if element or not state then
        return
    end

    local profile = chooseSeedProfile(state)
    lockedClassName = tostring((profile and profile.className) or (state and state.className) or '')
    if lockedClassName == '' then lockedClassName = l10n('ChargenDefaultClassName') end

    openedFromNativeClass = fromNativeClass == true
    if openedFromNativeClass then
        -- v0.96z81ax: native class supplies only its immutable name. The
        -- Requiem choices deliberately start blank on a new character.
        initialMajor = {}
        initialMinor = {}
        initialSkillOrder = {}
        initialFavored = {}
        initialSpecialization = nil
    else
        -- Existing-save migration/editor keeps the current Requiem profile as
        -- its opening state so merely opening it never discards old choices.
        initialMajor = arrayToSet(profile.majorSkills)
        initialMinor = arrayToSet(profile.minorSkills)
        initialSkillOrder = skillOrderFromArrays(profile.majorSkills, profile.minorSkills)
        initialFavored = arrayToSet(profile.favoredAttributes)
        initialSpecialization = profile.specialization
        if initialSpecialization ~= 'combat'
            and initialSpecialization ~= 'magic'
            and initialSpecialization ~= 'stealth'
        then
            initialSpecialization = nil
        end
    end

    draftSkillOrder = copyArray(initialSkillOrder)
    draftMajor = copySet(initialMajor)
    draftMinor = copySet(initialMinor)
    normalizeSkillState()
    draftFavored = copySet(initialFavored)
    draftSpecialization = initialSpecialization

    applyStartingStatsOnConfirm = false

    if openedFromNativeClass then
        -- At this point native ChargenClass must already be gone. Keeping its
        -- WindowModal alive visually worked, but MyGUI kept modal mouse
        -- capture and prevented Lua widgets above it from receiving clicks.
        -- MainMenu is now the only cursor/focus host.
        if getCurrentMode() ~= CHARGEN_HOST_MODE then
            error('MainMenu cursor host is not active')
        end
        ownsProfileMode = true
        activeProfileMode = CHARGEN_HOST_MODE
    else
        local okMode, modeErr = activateMigrationProfileMode()
        if not okMode then
            error('failed to activate Interface migration mode: ' .. tostring(modeErr))
        end
    end

    if ui.layers and ui.layers.indexOf then
        if ui.layers.indexOf(PROFILE_LAYER) then
            activeProfileLayer = PROFILE_LAYER
        elseif openedFromNativeClass then
            error('Requiem chargen layer is not ready; refusing to draw on native Windows layer')
        else
            activeProfileLayer = 'Windows'
        end
    end

    rebuildUi()

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenUI] Create | Native host: %s | Screen: %.0fx%.0f | Mode: %s | Layer: %s | Seed Major: %s | Seed Minor: %s | Seed Favored: %s | Seed Specialization: %s',
            tostring(openedFromNativeClass),
            ui.screenSize().x, ui.screenSize().y,
            tostring(getCurrentMode()), tostring(activeProfileLayer),
            table.concat(setToArray(initialMajor), ', '),
            table.concat(setToArray(initialMinor), ', '),
            table.concat(setToArray(initialFavored), ', '),
            tostring(initialSpecialization)
        )) end
    end
end

local function modeIsSafeForMigration()
    if not I.UI or not I.UI.getMode then
        return true
    end
    return I.UI.getMode() == nil
end

local function applyStartingStatsAfterBirth()
    local state = getState()
    if not state or state.classProfileConfirmed ~= true then
        return
    end
    local interface = levelingInterface()
    if not interface or not interface.applyStoredStartingStats then
        if requiemDebugEnabled() then print('[Requiem:ChargenUIError] applyStoredStartingStats interface is unavailable') end
        return
    end
    local ok, err = interface.applyStoredStartingStats()
    if not ok then
        if requiemDebugEnabled() then print(string.format('[Requiem:ChargenUIError] Failed post-Birth starting stats: %s', tostring(err))) end
    elseif DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:ChargenUI] Re-applied Requiem starting stats after Birthsign') end
    end
end

local function dumpLayers(prefix)
    if not DEBUG_LOGGING or not ui.layers then
        return
    end
    local names = {}
    for i, layer in ipairs(ui.layers) do
        names[#names + 1] = string.format('%d:%s', i, tostring(layer.name))
    end
    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenUI] %s layers = %s', tostring(prefix), table.concat(names, ' | '))) end
end

local function ensureTopLayer()
    if not ui.layers or not ui.layers.indexOf or not ui.layers.insertAfter then
        return false
    end

    if ui.layers.indexOf(PROFILE_LAYER) then
        local profileIndex = ui.layers.indexOf(PROFILE_LAYER)
        local blockerIndex = ui.layers.indexOf('InputBlocker')
        local pointerIndex = ui.layers.indexOf('Pointer')
        if not blockerIndex or not pointerIndex
            or profileIndex <= blockerIndex
            or profileIndex >= pointerIndex
        then
            if not profileLayerReadyLogged then
                profileLayerReadyLogged = true
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ChargenUIError] Invalid input layer order | InputBlocker: %s | Requiem: %s | Pointer: %s',
                    tostring(blockerIndex), tostring(profileIndex), tostring(pointerIndex)
                )) end
                dumpLayers('invalid layer order')
            end
            return false
        end

        activeProfileLayer = PROFILE_LAYER
        profileLayerInsertRequested = false
        profileLayerInsertFrames = 0
        if not profileLayerReadyLogged then
            profileLayerReadyLogged = true
            if requiemDebugEnabled() then print('[Requiem:ChargenUI] Dedicated layer ready above InputBlocker and below Pointer: ' .. PROFILE_LAYER) end
            dumpLayers('ready')
        end
        return true
    end

    -- Keep one dedicated interactive layer immediately below Pointer. v0.20l
    -- proved this ordering is valid; v0.20t keeps it unchanged while moving the
    -- actual chargen Element from PLAYER context to MENU context.
    if not ui.layers.indexOf('InputBlocker') or not ui.layers.indexOf('Pointer') then
        return false
    end

    if profileLayerInsertRequested then
        profileLayerInsertFrames = profileLayerInsertFrames + 1
        -- A successful insertion should be visible on the next frame. Retry
        -- conservatively if another mod reordered layers in the same frame.
        if profileLayerInsertFrames < 30 then
            return false
        end
        profileLayerInsertRequested = false
        profileLayerInsertFrames = 0
    end

    -- Insert immediately before Pointer: this is the highest interactive slot
    -- available while still leaving the engine cursor rendered on top.
    ui.layers.insertBefore('Pointer', PROFILE_LAYER, { interactive = true })
    profileLayerInsertRequested = true
    profileLayerInsertFrames = 0
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:ChargenUI] Requested dedicated interactive layer immediately before Pointer') end
        dumpLayers('before insert')
    end
    return false
end

local function onUpdate(_dt)
    local dt = math.max(0.0, tonumber(_dt) or 0.0)

    if pendingPreviewData and pendingPreviewData.active == true and not previewElement then
        rebuildPreview()
    end

    if fatalUiError then
        return
    end

    local activeUiPath = nativeOpenPending == true
        or nativeMenuOpen == true
        or element ~= nil
        or previewElement ~= nil
        or pendingPreviewData ~= nil
        or pendingModeActivationFrames ~= nil
        or nativeModeSwitchPending == true

    -- Count safe gameplay time every update, independently of the expensive
    -- state-snapshot poll below. Counting polls as frames caused a ~45 s delay.
    -- Observe intervening menus even when they open and close between polls.
    if not activeUiPath and isCharGenFinished() and modeIsSafeForMigration() then
        safeGameplayElapsed = safeGameplayElapsed + dt
    else
        safeGameplayElapsed = 0.0
    end

    if activeUiPath then
        idleProfilePollElapsed = 0.0
    else
        idleProfilePollElapsed = idleProfilePollElapsed + dt
        if idleProfilePollElapsed < IDLE_PROFILE_POLL_SECONDS then
            return
        end
        idleProfilePollElapsed = 0.0
    end

    local state = getState()
    if not state then
        return
    end

    if nativeOpenPending and not element then
        pendingNativeOpenFrames = pendingNativeOpenFrames + 1
        if pendingNativeOpenFrames > 240 then
            fatalUiError = true
            nativeOpenPending = false
            core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
            if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Failed to switch ChargenClass to MainMenu cursor host; released vanilla chargen instead of soft-locking') end
            return
        end

        if not ensureTopLayer() then
            return
        end

        local currentMode = getCurrentMode()

        if not nativeInterfaceSwitchIssued then
            if not containsClassWord(currentMode) then
                return
            end

            if previousHudVisible == nil and I.UI and I.UI.isHudVisible then
                local okHud, visible = pcall(I.UI.isHudVisible)
                if okHud then
                    previousHudVisible = visible == true
                end
            end

            local okMode, modeErr = pcall(function()
                -- v0.20k: OpenMW 0.51 rejects Interface while character creation
                -- is unfinished, but MainMenu is a valid GUI mode during chargen
                -- (and is not a WindowModal). Use it only as a cursor/input host;
                -- the opaque Requiem layer above Modal hides it completely.
                I.UI.setMode(CHARGEN_HOST_MODE)
                if I.UI.setHudVisibility then
                    I.UI.setHudVisibility(false)
                end
            end)
            if not okMode then
                fatalUiError = true
                nativeOpenPending = false
                core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
                if requiemDebugEnabled() then print(string.format('[Requiem:ChargenUIError] Failed ChargenClass -> MainMenu switch: %s', tostring(modeErr))) end
                return
            end

            nativeInterfaceSwitchIssued = true
            ownsProfileMode = true
            activeProfileMode = CHARGEN_HOST_MODE
            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print('[Requiem:ChargenUI] Requested ChargenClass -> MainMenu cursor-host switch; addon remains held at state 11') end
            end
            return
        end

        if currentMode ~= CHARGEN_HOST_MODE then
            return
        end

        -- MainMenu is now active and the native WindowModal is gone. v0.20l
        -- proved that a PLAYER-created Lua element renders here but receives no
        -- mouse events. OpenMW keeps MENU and game/player Lua UI in separate
        -- containers, so the actual interactive selector is now created by the
        -- MENU script. The PLAYER script remains the controller/data owner.
        local profile = chooseSeedProfile(state)
        local payload = {
            majorSkills = setToArray(arrayToSet(profile.majorSkills)),
            minorSkills = setToArray(arrayToSet(profile.minorSkills)),
            favoredAttributes = setToArray(arrayToSet(profile.favoredAttributes)),
            specialization = profile.specialization,
        }
        if payload.specialization ~= 'combat'
            and payload.specialization ~= 'magic'
            and payload.specialization ~= 'stealth'
        then
            payload.specialization = 'combat'
        end

        local okMenu, menuErr = sendMenuEvent('Requiem_OpenChargenMenu', payload)
        if not okMenu then
            fatalUiError = true
            nativeOpenPending = false
            nativeInterfaceSwitchIssued = false
            removeOwnProfileMode()
            core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
            if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Failed to open MENU-context chargen UI: ' .. tostring(menuErr)) end
            return
        end

        nativeOpenPending = false
        nativeInterfaceSwitchIssued = false
        nativeMenuOpen = true
        openedFromNativeClass = true
        applyStartingStatsOnConfirm = false
        activeProfileLayer = PROFILE_LAYER

        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ChargenUI] MENU open requested | Mode: %s | Chargen layer: MainMenu | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                tostring(currentMode),
                table.concat(payload.majorSkills, ', '),
                table.concat(payload.minorSkills, ', '),
                table.concat(payload.favoredAttributes, ', '),
                tostring(payload.specialization)
            )) end
        end
        return
    end

    if nativeMenuOpen then
        -- MENU script owns the clickable widget. Keep MainMenu alive until the
        -- MENU -> GLOBAL -> PLAYER submit handshake finishes. If another mod or
        -- Escape closes it first, release the addon hold instead of soft-locking.
        if getCurrentMode() ~= CHARGEN_HOST_MODE then
            if requiemDebugEnabled() then print('[Requiem:ChargenUIError] MainMenu cursor host closed before profile submit; aborting class replacement') end
            closeNativeMenuUi('host-closed', false)
            core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
        end
        return
    end

    if element then
        local expectedMode = openedFromNativeClass and CHARGEN_HOST_MODE or MIGRATION_HOST_MODE
        if I.UI and I.UI.getMode and I.UI.getMode() ~= expectedMode then
            local okMode, modeErr
            if openedFromNativeClass then
                okMode, modeErr = pcall(function()
                    I.UI.setMode(CHARGEN_HOST_MODE)
                    if I.UI.setHudVisibility then
                        I.UI.setHudVisibility(false)
                    end
                    ownsProfileMode = true
                    activeProfileMode = CHARGEN_HOST_MODE
                end)
            else
                okMode, modeErr = activateMigrationProfileMode()
            end
            if not okMode then
                fatalUiError = true
                destroyElement()
                if requiemDebugEnabled() then print(string.format('[Requiem:ChargenUIError] Failed to restore profile cursor host: %s', tostring(modeErr))) end
            end
        end
        return
    end

    -- Finished/bypass startup: confirm its existing seed without a class modal.
    if state.classProfileConfirmed == true or not isCharGenFinished() then
        safeGameplayElapsed = 0.0
        return
    end

    if not modeIsSafeForMigration() then
        safeGameplayElapsed = 0.0
        return
    end
    if safeGameplayElapsed < PROFILE_OPEN_DELAY_SECONDS then
        return
    end

    safeGameplayElapsed = 0.0
    -- Bypass startup still needs a confirmed profile for XP/level rewards, but
    -- no interactive class window. Reuse the same validated commit/funding.
    self:sendEvent('Requiem_OpenCharacterProfile', { profile = chooseSeedProfile(state), silent = true })

end

if DEBUG_LOGGING then
    if requiemDebugEnabled() then print('[Requiem:ChargenUI] Silent bypass-start profile confirmation armed') end
end

return {
    engineHandlers = {
        -- v0.33: no chargen preview layer is created for new games.
        onUpdate = onUpdate,
    },
    eventHandlers = {
        Requiem_ChargenWizardPreview = function(data)
            if not data or data.active ~= true then
                pendingPreviewData = nil
                destroyPreviewElement()
                if DEBUG_LOGGING then
                    if requiemDebugEnabled() then print('[Requiem:ChargenSummary] Hidden') end
                end
                return
            end

            pendingPreviewData = data
            rebuildPreview()
            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ChargenSummary] Updated | Stage: %s | Major: %s | Minor: %s',
                    previewStage(data.state),
                    table.concat(data.majorSkills or {}, ', '),
                    table.concat(data.minorSkills or {}, ', ')
                )) end
            end
        end,
        Requiem_ApplyNativeChargenClassProfile = function(data)
            local interface = levelingInterface()
            if not interface or not interface.setTemporaryChargenClassProfile then
                if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Temporary chargen carrier apply failed: leveling interface unavailable') end
                core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
                return
            end

            local major = data and data.majorSkills or nil
            local minor = data and data.minorSkills or nil
            local favored = data and data.favoredAttributes or nil
            local specialization = data and data.specialization or nil

            local ok, err = interface.setTemporaryChargenClassProfile(major, minor, specialization, favored)
            if not ok then
                if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Temporary chargen carrier rejected: ' .. tostring(err)) end
                core.sendGlobalEvent('Requiem_ChargenClassProfileAbort', {})
                return
            end

            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ChargenUI] Native MWScript profile applied by PLAYER | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                    table.concat(major or {}, ', '), table.concat(minor or {}, ', '),
                    table.concat(favored or {}, ', '), tostring(specialization)
                )) end
            end

            core.sendGlobalEvent('Requiem_ChargenClassProfileConfirmed', {})
        end,
        Requiem_ApplyChargenClassProfile = function(data)
            if not nativeMenuOpen then
                if requiemDebugEnabled() then print('[Requiem:ChargenUIError] Ignoring MENU submit: native menu is not open') end
                return
            end

            local interface = levelingInterface()
            if not interface or not interface.setClassProfile then
                if requiemDebugEnabled() then print('[Requiem:ChargenUIError] MENU submit failed: leveling interface unavailable') end
                sendMenuEvent('Requiem_ChargenMenuApplyFailed', { reason = 'leveling-interface-unavailable' })
                return
            end

            local major = data and data.majorSkills or nil
            local minor = data and data.minorSkills or nil
            local favored = data and data.favoredAttributes or nil
            local specialization = data and data.specialization or nil

            local ok, err = interface.setClassProfile(
                major,
                minor,
                specialization,
                favored,
                false
            )
            if not ok then
                if requiemDebugEnabled() then print('[Requiem:ChargenUIError] MENU submit profile rejected: ' .. tostring(err)) end
                sendMenuEvent('Requiem_ChargenMenuApplyFailed', { reason = tostring(err) })
                return
            end

            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ChargenUI] MENU profile applied by PLAYER | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                    table.concat(major or {}, ', '),
                    table.concat(minor or {}, ', '),
                    table.concat(favored or {}, ', '),
                    tostring(specialization)
                )) end
            end

            closeNativeMenuUi('confirmed', true)
        end,
        UiModeChanged = function(data)
            local oldMode = data and data.oldMode or nil
            local newMode = data and data.newMode or nil

            if DEBUG_LOGGING and (containsClassWord(oldMode) or containsClassWord(newMode)
                or oldMode == CHARGEN_HOST_MODE or newMode == CHARGEN_HOST_MODE
                or tostring(oldMode):lower():find('chargenbirth', 1, true)
                or tostring(newMode):lower():find('chargenbirth', 1, true)) then
                if requiemDebugEnabled() then print(string.format('[Requiem:ChargenUI] UiModeChanged %s -> %s', tostring(oldMode), tostring(newMode))) end
            end

            -- v0.20t: native chargen selection is owned entirely by the MWScript
            -- MessageBox wizard. Never intercept ChargenClass/Create/Review UI modes here.

            if not isCharGenFinished()
                and tostring(oldMode):lower():find('chargenbirth', 1, true)
                and not tostring(newMode):lower():find('chargenbirth', 1, true)
            then
                applyStartingStatsAfterBirth()
            end
        end,
    },
}
