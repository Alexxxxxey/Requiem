-- Morrowind Requiem — named class sections + blank Requiem choices
-- PLAYER-context native-stage chargen controller and shared Requiem editor.
--
-- 2026-10-29: the native editor shows only class name and confirmation.
-- Keep the shared Lua editor and the native custom-class commit at Socucius.
-- OpenMW's ChargenClassCreate therefore becomes the single authoritative place
-- where the player enters a class name and the engine creates a true runtime
-- ClassRecord for %PCClass/dialogue compatibility. The Requiem class draft is
-- selected immediately afterward, and our sign picker runs at the native sign
-- step. Starting stats are committed once the player takes the papers.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local vfs = require('openmw.vfs')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local balance = require('scripts.Requiem.balance_config')
local skillModel = require('scripts.Requiem.skill_model')
local startingSpellRules = require('scripts.Requiem.starting_spell_rules')
local windowPlacement = require('scripts.Requiem.window_placement')
local startingSpellUi = require('scripts.Requiem.starting_spell_ui')

local l10n = core.l10n('Requiem')
local HOST_MODE = 'Interface'
local CHARGEN_HOST_MODE = 'Alchemy'
local HOST_PAUSE_TAG = 'RequiemChargenEditor'
local NATIVE_CLASS_MENU_MODE = 'ChargenClassCreate'
local NATIVE_CLASS_OTHER_MODES = {
    ChargenClass = true,
    ChargenClassPick = true,
    ChargenClassGenerate = true,
}
local DEBUG_CHARGEN_DETAILS = false
local DEBUG_INPUT = false
local LAYER = 'RequiemPostChargenEditor'
local HINT_LAYER = LAYER .. 'Actions'

local MAJOR_COUNT = balance.chargen.class.majorSkillCount or 3
local MINOR_COUNT = balance.chargen.class.minorSkillCount or 3
local FAVORED_COUNT = balance.chargen.class.favoredAttributeCount or 2

local SPECIALIZATIONS = {
    { id = 'combat', l10n = 'ClassProfileCombat', description = 'ClassProfileCombatDescription' },
    { id = 'magic', l10n = 'ClassProfileMagic', description = 'ClassProfileMagicDescription' },
    { id = 'stealth', l10n = 'ClassProfileStealth', description = 'ClassProfileStealthDescription' },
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

local element = nil
local uiGeneration = 0
local flowStarted = false
local completed = false
local classConfirmed = false
local birthsignConfirmed = false
local birthsignStepActive = false
local tutorialPerksGranted = false
gameplayInput.registerMenu('RequiemChargenEditor', function()
    return element ~= nil or (flowStarted and not completed)
end)
local profileOnly = false
local stage = 'class'
local startingSpellChoices = {}
local startingSpellSchool = nil
local startingSpellOffset = 0
local startingSpellCommitLocked = false
local classPage = 'favored'
local draftMajor = {}
local draftMinor = {}
local draftSkillOrder = {}
local draftFavored = {}
local draftSpecialization = nil
local draftClassName = l10n('ChargenDefaultClassName')
local selectedBirthSign = nil
local awaitingBirthSign = false
local pendingBirthSign = nil
local resumeBirthSignRequest = false
local applyError = nil
local hostActivated = false
local hostPauseOwned = false
local activeHostMode = nil
local hostGraceFrames = 0
local layerInsertRequested = false
local layerInsertFrames = 0
local previousHudVisible = nil
local rebuilding = false

local rebuildUi
local chargenViewportSize
local placements = {}
for _, page in ipairs({'class','spells','birthsign'}) do
    placements[page] = windowPlacement.new('chargen.'..page, function() return element end, function()
        return stage == page and flowStarted and not completed and I.UI.getMode() == activeHostMode
    end)
end

local CHARGEN_UI = (((balance or {}).uiPresentation or {}).chargen or {})
local CHARGEN_SELECTED_ALPHA = tonumber(CHARGEN_UI.selectedAlpha) or 0.15
local CHARGEN_DESCRIPTION_WIDTH = tonumber(CHARGEN_UI.descriptionTooltipWidth) or 500
local CHARGEN_DESCRIPTION_HEIGHT = tonumber(CHARGEN_UI.descriptionTooltipHeight) or 280
local CHARGEN_DESCRIPTION_TITLE_SIZE = tonumber(CHARGEN_UI.descriptionTooltipTitleSize) or 18
local CHARGEN_DESCRIPTION_TEXT_SIZE = tonumber(CHARGEN_UI.descriptionTooltipTextSize) or 16

-- Native-first bridge state. This is active only while CharGenClassNPC is
-- held at state 11. The native class record is created before vanilla chargen
-- continues; after that its name is treated as authoritative by Requiem too.
local nativeFirstActive = false
local nativeFirstSeen = false
local nativeTerminalSeen = false
local nativeFirstFrames = 0
local nativeFirstExitFrames = 0
local nativeBeforeSnapshot = nil
local nativeClassId = nil
local nativeClassName = nil
local nativeNameConfirmed = false
local hintInset = 0
local hintLayerRequested, hintLayerFrames = false, 0
local actionHints = require('scripts.Requiem.loadout_action_hints').newMenu(function()
    return element ~= nil and flowStarted and not completed and I.UI ~= nil
        and I.UI.getMode() == activeHostMode
end, {layer=HINT_LAYER})


local function levelingInterface()
    return I.RequiemLeveling
end

local function isFinished()
    if not types.Player or not types.Player.isCharGenFinished then return false end
    local ok, result = pcall(types.Player.isCharGenFinished, self)
    return ok and result == true
end

local function countSet(set)
    local n = 0
    for _, value in pairs(set or {}) do if value then n = n + 1 end end
    return n
end

local function copySet(set)
    local out = {}
    for id, value in pairs(set or {}) do if value then out[id] = true end end
    return out
end

local function copyStartingSpells(choices)
    local out = {}
    for school, id in pairs(choices or {}) do
        if type(school)=='string' and type(id)=='string' then out[school]=id end
    end
    return out
end

local function setToArray(set)
    local out = {}
    for id, value in pairs(set or {}) do if value then out[#out + 1] = id end end
    table.sort(out)
    return out
end

local function arrayToSet(array)
    local out = {}
    for _, id in ipairs(array or {}) do out[id] = true end
    return out
end

local function copyArray(source)
    local out = {}
    for i, value in ipairs(source or {}) do out[i] = value end
    return out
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
    append(major, MAJOR_COUNT)
    append(minor, MINOR_COUNT)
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
            if majorSeen < MAJOR_COUNT then
                majorSeen = majorSeen + 1
                final[#final + 1] = id
            else
                draftMajor[id] = nil
            end
        elseif draftMinor[id] then
            if minorSeen < MINOR_COUNT then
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
        if minorCount < MINOR_COUNT then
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
        if majorCount < MAJOR_COUNT then
            draftMajor[skillId] = true
            draftMinor[skillId] = nil
            ensureSkillInOrder(skillId)
        elseif minorCount < MINOR_COUNT then
            draftMinor[skillId] = true
            draftMajor[skillId] = nil
            ensureSkillInOrder(skillId)
        else
            return
        end
    end

    normalizeSkillState()
    applyError = nil
    rebuildUi()
end

local function destroyUi()
    for _, placement in pairs(placements) do placement.finish() end
    uiGeneration = uiGeneration + 1
    itemPicker.hideTooltip()
    if element then element:destroy(); element = nil end
    actionHints.destroy()
end

local function restoreHost()
    destroyUi()
    if hostActivated and I.UI and I.UI.removeMode then
        pcall(I.UI.removeMode, activeHostMode)
    end
    hostActivated = false
    activeHostMode = nil
    if hostPauseOwned then
        core.sendGlobalEvent('Unpause', HOST_PAUSE_TAG)
        hostPauseOwned = false
    end
    if previousHudVisible ~= nil and I.UI and I.UI.setHudVisibility then
        pcall(I.UI.setHudVisibility, previousHudVisible)
    end
    previousHudVisible = nil
end

local function ensureLayer()
    if not ui.layers or not ui.layers.indexOf or not ui.layers.insertBefore then return false end
    local layerIndex = ui.layers.indexOf(LAYER)
    if layerIndex then
        local blocker = ui.layers.indexOf('InputBlocker')
        local pointer = ui.layers.indexOf('Pointer')
        if blocker and pointer and layerIndex > blocker and layerIndex < pointer then
            layerInsertRequested = false
            layerInsertFrames = 0
            local hintLayer=ui.layers.indexOf(HINT_LAYER)
            if hintLayer and hintLayer>layerIndex and hintLayer<pointer then
                hintLayerRequested=false;hintLayerFrames=0
                return true
            end
            if hintLayer then return false end
            if hintLayerRequested then
                hintLayerFrames=hintLayerFrames+1
                if hintLayerFrames<30 then return false end
            end
            ui.layers.insertBefore('Pointer',HINT_LAYER,{interactive=true})
            hintLayerRequested=true;hintLayerFrames=0
            return false
        end
        return false
    end
    if not ui.layers.indexOf('InputBlocker') or not ui.layers.indexOf('Pointer') then return false end
    if layerInsertRequested then
        layerInsertFrames = layerInsertFrames + 1
        if layerInsertFrames < 30 then return false end
        layerInsertRequested = false
        layerInsertFrames = 0
    end
    ui.layers.insertBefore('Pointer', LAYER, { interactive = true })
    layerInsertRequested = true
    layerInsertFrames = 0
    if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Requested interactive layer immediately before Pointer') end end
    return false
end

local function activateHost()
    if not I.UI or not I.UI.setMode then return false end
    -- Native Inventory/Interface is silently refused before EnableStatsMenu.
    -- Alchemy exposes a filterable native window and accepts an empty window
    -- set before Inventory is unlocked. It never opens its hidden native UI.
    -- Requiem gameplay Alchemy is real-time, so this editor owns a separate
    -- named pause instead of changing that shared mode's policy.
    local targetMode = activeHostMode or (isFinished() and HOST_MODE or CHARGEN_HOST_MODE)
    local mode = I.UI.getMode and I.UI.getMode() or nil
    if not hostActivated then
        if mode ~= nil then return false end
        if previousHudVisible == nil and I.UI.isHudVisible then
            local okHud, visible = pcall(I.UI.isHudVisible)
            if okHud then previousHudVisible = visible == true end
        end
        local ok, err = pcall(function()
            I.UI.setMode(targetMode, { windows = {} })
            if I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
        end)
        if not ok then
            applyError = targetMode .. ' host failed: ' .. tostring(err)
            if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
            return false
        end
        hostActivated = true
        activeHostMode = targetMode
        if targetMode == CHARGEN_HOST_MODE and not hostPauseOwned then
            core.sendGlobalEvent('Pause', HOST_PAUSE_TAG)
            hostPauseOwned = true
        end
        hostGraceFrames = 0
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] ' .. targetMode .. ' host requested for Requiem editor') end end
        return false
    end

    hostGraceFrames = hostGraceFrames + 1
    if mode == targetMode then return true end
    -- Console/system/foreign menus keep their own focus. Only a missing host
    -- is restored; do not clear a different menu from the frame handler.
    if mode ~= nil then return false end

    -- setMode propagation was observed to take several frames in v0.28c. Do
    -- not emit a false error on the same frame. Once the editor is active,
    -- Escape is treated as an attempted bypass and the empty owned host is
    -- restored automatically.
    if hostGraceFrames < 30 then return false end
    local ok, err = pcall(function()
        I.UI.setMode(targetMode, { windows = {} })
        if I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
    end)
    hostGraceFrames = 0
    if not ok then
        applyError = targetMode .. ' host restore failed: ' .. tostring(err)
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
    else
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] ' .. targetMode .. ' host restored') end end
    end
    return false
end

-- Strip presentation-only underscore dividers, leaving prose and identifiers
-- intact. The player's class name is displayed verbatim in its own slot.
local function cleanDisplayText(value)
    local text = tostring(value or ''):gsub('\r\n', '\n')
    local lines = {}
    for line in (text .. '\n'):gmatch('(.-)\n') do
        if not line:match('^%s*_+%s*$') then
            line = (' ' .. line .. ' '):gsub('%f[%S]__+%f[%s]', '')
            lines[#lines + 1] = line:sub(2, -2)
        end
    end
    return table.concat(lines, '\n')
end

local function makeText(text, width, height, header, align)
    return {
        type = ui.TYPE.Text,
        template = header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props = {
            text = cleanDisplayText(text),
            autoSize = width == nil,
            size = width and util.vector2(width, height or 26) or nil,
            textSize = header and 18 or 15,
            textAlignH = align or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
        },
    }
end

local function utf8Truncate(text, maxChars)
    text = tostring(text or '')
    local chars = 0
    local i = 1
    while i <= #text do
        if chars >= maxChars then return text:sub(1, i - 1) end
        local b = text:byte(i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2 end
        i = i + step
        chars = chars + 1
    end
    return text
end

local function normalizedClassName()
    local name = tostring(draftClassName or ''):gsub('[\r\n]+', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then name = l10n('ChargenDefaultClassName') end
    return utf8Truncate(name, 48)
end

local function callbackCurrent(generation)
    return generation == uiGeneration and element ~= nil and flowStarted and not completed
        and not awaitingBirthSign and activeHostMode ~= nil and I.UI and I.UI.getMode
        and I.UI.getMode() == activeHostMode
end

local function makeButton(label, onClick, width, height)
    local text = cleanDisplayText(label)
    local generation = uiGeneration
    return {
        type = ui.TYPE.Text,
        template = I.MWUI.templates.textHeader,
        props = {
            text = text,
            autoSize = false,
            size = util.vector2(width or 120, height or 30),
            textSize = 15,
            textAlignH = ui.ALIGNMENT.Center,
            textAlignV = ui.ALIGNMENT.Center,
            propagateEvents = false,
        },
        events = {
            mousePress = async:callback(function(event)
                if DEBUG_INPUT then
                    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditorInput] Press | %s | Mouse: %s', text, tostring(event and event.button))) end
                end
                return false
            end),
            mouseClick = async:callback(function()
                if onClick and callbackCurrent(generation) then onClick() end
                return false
            end),
        },
    }
end

local function flatPanel(content, width, height, opts)
    opts = opts or {}
    return {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate {
            alpha = opts.alpha == nil and 0 or opts.alpha,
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

local function makeChoiceButton(label, onClick, width, height, selected, description, opts)
    opts = opts or {}
    label = cleanDisplayText(label)
    description = description and cleanDisplayText(description)
    local w, h = width or 120, height or 30
    local generation = uiGeneration
    local events = {
        mouseClick = async:callback(function()
            if onClick and callbackCurrent(generation) then onClick() end
            return false
        end),
    }
    if description and description ~= '' then
        events.mouseMove = async:callback(function(event)
            if callbackCurrent(generation) and stage == 'class' then
                itemPicker.showTooltip('chargen.choice.' .. tostring(label), event and event.position, {
                    title=label, description=description, layer=LAYER, viewport=chargenViewportSize(),
                    width=CHARGEN_DESCRIPTION_WIDTH, descriptionHeight=CHARGEN_DESCRIPTION_HEIGHT,
                    titleTextSize=CHARGEN_DESCRIPTION_TITLE_SIZE, descriptionTextSize=CHARGEN_DESCRIPTION_TEXT_SIZE,
                })
            end
            return false
        end)
        events.focusLoss = async:callback(function()
            if generation == uiGeneration then itemPicker.hideTooltip() end
            return false
        end)
    end
    local titleColor = selected and itemPicker.selectedTextColor or nil
    local children = {
        {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textHeader,
            props = {
                position = util.vector2(opts.showValue and 10 or 0, 0),
                size = util.vector2(opts.showValue and w-62 or w, h),
                autoSize = false,
                text = tostring(label or ''),
                textColor = titleColor,
                textSize = 15,
                textAlignH = opts.showValue and ui.ALIGNMENT.Start or ui.ALIGNMENT.Center,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                propagateEvents = true,
            },
        },
    }
    if opts.showValue then
        children[#children + 1] = {
            type=ui.TYPE.Text, name=opts.valueName, template=I.MWUI.templates.textHeader,
            props={position=util.vector2(w-44,0),size=util.vector2(36,h),autoSize=false,
                text=type(opts.value)=='number' and string.format('%.0f',opts.value) or '—',
                textSize=15,textColor=(selected or opts.valueHighlighted) and itemPicker.selectedTextColor or nil,
                textAlignH=ui.ALIGNMENT.End,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
        }
    end
    if selected then children[#children + 1] = itemPicker.selectionAccent(true, h) end
    return {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate {
            alpha = selected and CHARGEN_SELECTED_ALPHA or 0.0,
            padding = 0,
        },
        props = { autoSize=false, size=util.vector2(w,h), propagateEvents=false },
        events = events,
        content = ui.content(children),
    }
end

local function makeRow(children, gap, centered)
    return {
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            gap = gap or 6,
            arrange = centered == false and ui.ALIGNMENT.Start or ui.ALIGNMENT.Center,
            align = ui.ALIGNMENT.Center,
        },
        content = ui.content(children),
    }
end

local function canContinueClass()
    return draftSpecialization ~= nil
        and countSet(draftMajor) == MAJOR_COUNT
        and countSet(draftMinor) == MINOR_COUNT
        and countSet(draftFavored) == FAVORED_COUNT
end

local function selectFavored(attributeId)
    if draftFavored[attributeId] then
        draftFavored[attributeId] = nil
    else
        if countSet(draftFavored) >= FAVORED_COUNT then return end
        draftFavored[attributeId] = true
    end
    applyError = nil
    rebuildUi()
end

local function resetClassDraft()
    draftSkillOrder = {}
    draftMajor = {}
    draftMinor = {}
    draftFavored = {}
    draftSpecialization = nil
    classPage = 'favored'
    applyError = nil
    rebuildUi()
end

local function skillGroups()
    local groups = { combat = {}, magic = {}, stealth = {} }
    for _, def in ipairs(skillModel.activeDefinitions(l10n)) do
        local spec = def.specialization
        if groups[spec] then
            groups[spec][#groups[spec] + 1] = { id = def.id, name = def.name or def.id, description = def.description }
        end
    end
    for _, spec in ipairs(SPECIALIZATIONS) do
        table.sort(groups[spec.id], function(a, b) return tostring(a.name) < tostring(b.name) end)
    end
    return groups
end

local CLASS_SKILL_COLUMN_WIDTH = 266
local CLASS_SELECTION_BODY_HEIGHT = tonumber(CHARGEN_UI.classPageHeight) or 350
local CLASS_NAVIGATION_HEIGHT = tonumber(CHARGEN_UI.classNavigationHeight) or 40
local CLASS_SECTION_GAP = tonumber(CHARGEN_UI.classSectionGap) or 16
local CLASS_PAGE_WIDTH = 900
local CLASS_PAGE_ORDER = { 'favored', 'skills' }

local function skillGrid(groups, preview, columnWidth)
    local rowHeight, columnGap = 28, 8
    local content, maxRows = {}, 0
    local function place(layout, x, y)
        layout.props = layout.props or {}
        layout.props.position = util.vector2(x, y)
        layout.props.relativePosition = util.vector2(0, 0)
        layout.props.anchor = util.vector2(0, 0)
        content[#content + 1] = layout
    end
    for column, spec in ipairs(SPECIALIZATIONS) do
        local skills = groups[spec.id]
        maxRows = math.max(maxRows, #skills)
        local x = (column - 1) * (columnWidth + columnGap)
        for row, skill in ipairs(skills) do
            local isMajor, isMinor = draftMajor[skill.id] == true, draftMinor[skill.id] == true
            local role = isMajor and l10n('ClassProfileMajorShort')
                or (isMinor and l10n('ClassProfileMinorShort') or '')
            local y = (row - 1) * rowHeight
            local button = makeChoiceButton(skill.name, function() toggleSkill(skill.id) end,
                columnWidth - 56, 26, isMajor or isMinor, skill.description, {
                    showValue=true,value=preview.skills[skill.id],valueName='classSkill.'..skill.id..'.value',
                    valueHighlighted=draftSpecialization==spec.id,
                })
            button.name = 'classSkill.' .. skill.id
            place(button, x + 8, y)
            place(makeText(role, 36, 26, false, ui.ALIGNMENT.Center), x + columnWidth - 44, y)
        end
    end
    return {
        type=ui.TYPE.Container,
        props={autoSize=false, size=util.vector2(
            #SPECIALIZATIONS * columnWidth + (#SPECIALIZATIONS - 1) * columnGap,
            maxRows * rowHeight)},
        content=ui.content(content),
    }
end

local function setClassPage(page)
    classPage = page
    applyError = nil
    rebuildUi()
end

local function classPageLabel(page)
    if page == 'favored' then return l10n('ChargenFavoredSidebarTitle') end
    return l10n('ClassProfileSkillsTab')
end

local function classPageNav(width, height)
    local generation = uiGeneration
    local tabs = {}
    for _, page in ipairs(CLASS_PAGE_ORDER) do
        tabs[#tabs + 1] = { id=page, label=classPageLabel(page) }
    end
    return itemPicker.sectionTabs {
        name='classPageTabs', width=width or CLASS_PAGE_WIDTH, height=height or CLASS_NAVIGATION_HEIGHT, gap=8,
        tabs=tabs, active=classPage, onSelect=function(page)
            if callbackCurrent(generation) then setClassPage(page) end
        end, enabled=not awaitingBirthSign,
    }
end

-- Every class page reserves the same space: center choices in a fixed viewport
-- and keep the explanatory hint below it. Navigation supplies the section title.
local function classPageBody(width, height, hint, choices)
    local tight = height < CLASS_SELECTION_BODY_HEIGHT
    local padding, gap, hintHeight = tight and 0 or 12, tight and 2 or 12, tight and 30 or 36
    local innerHeight = height - 2*padding
    local hintRow = makeText(hint, width-40, hintHeight, false, ui.ALIGNMENT.Center)
    hintRow.name = 'classPageHint'
    hintRow.props.multiline = true
    hintRow.props.wordWrap = true
    local choicesViewport = {
        type=ui.TYPE.Flex, name='classChoicesViewport',
        props={autoSize=false,size=util.vector2(width-24,innerHeight-hintHeight-gap),
            horizontal=false,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({choices}),
    }
    local body = itemPicker.area({{
        type=ui.TYPE.Flex, name='classPageContent',
        props={autoSize=false,size=util.vector2(width-24,innerHeight),
            horizontal=false,gap=gap,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Start},
        content=ui.content({choicesViewport,hintRow}),
    }}, width, height, {padding={left=12,right=12,top=padding,bottom=padding}})
    body.name = 'classPageBody'
    return body
end

local function specializationChoices(columnWidth)
    local rows = {}
    for _, spec in ipairs(SPECIALIZATIONS) do
        local id = spec.id
        local button = makeChoiceButton(
            l10n(spec.l10n),
            function() draftSpecialization = id; applyError = nil; rebuildUi() end,
            columnWidth, 34, draftSpecialization == id, l10n(spec.description)
        )
        button.name = 'classSpecialization.' .. id
        rows[#rows + 1] = button
    end
    local choices = makeRow(rows, 8)
    choices.name = 'classSpecializationChoices'
    return choices
end

local function favoredPage(width, height, preview)
    local choices = {}
    for _, attribute in ipairs(ATTRIBUTES) do
        local id = attribute.id
        local button = makeChoiceButton(
            l10n(attribute.l10n),
            function() selectFavored(id) end,
            320, 28, draftFavored[id] == true, l10n(attribute.l10n .. 'DescriptionRequiem'), {
                showValue=true,value=preview.attributes[id],valueName='classFavored.'..id..'.value',
            }
        )
        button.name = 'classFavored.' .. id
        choices[#choices + 1] = button
    end
    local attributeList = {
        type=ui.TYPE.Flex, name='classFavoredList',
        props={horizontal=false,gap=3,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content(choices),
    }
    return classPageBody(width, height,
        string.format(l10n('ChargenFavoredSidebarHint'), FAVORED_COUNT, balance.chargen.favoredAttributeBonus),
        attributeList)
end

local function skillsPage(width, height, groups, preview)
    local columnWidth = CLASS_SKILL_COLUMN_WIDTH + math.floor((width-CLASS_PAGE_WIDTH)/3)
    local grid = skillGrid(groups, preview, columnWidth)
    grid.name = 'classSkillGrid'
    grid.props.position = util.vector2(0,66)
    local choices = specializationChoices(columnWidth)
    choices.props.position = util.vector2(0,24)
    local caption = makeText(l10n('ClassProfileSpecialization'),grid.props.size.x,20,false,ui.ALIGNMENT.Center)
    local content = {
        type=ui.TYPE.Container,name='classSkillsChoices',
        props={autoSize=false,size=util.vector2(grid.props.size.x,66+grid.props.size.y)},
        content=ui.content({caption,choices,grid}),
    }
    return classPageBody(width,height,l10n('ChargenSkillsHint'),content)
end

local function confirmProfileOnly(silent)
    if not canContinueClass() then return false end
    local interface = levelingInterface()
    if not interface or not interface.setClassProfile then return false end
    local major, minor = selectedSkillArrays()
    local ok, err = interface.setClassProfile(major, minor, draftSpecialization,
        setToArray(draftFavored), false, normalizedClassName())
    if not ok then
        applyError = l10n('ChargenApplyError') .. ': ' .. tostring(err)
        if not silent then rebuildUi() end
        return false
    end
    flowStarted, completed = false, true
    if not silent then restoreHost() end
    local perks = I.RequiemPerks
    if perks and type(perks.grantStartingPerkPoints) == 'function' then
        perks.grantStartingPerkPoints()
    end
    if not silent then ui.showMessage(l10n('ClassProfileApplied')) end
    return true
end

local function startingSpellRecords()
    local magic = core.magic or {}
    return magic.spells and magic.spells.records,
        magic.SPELL_TYPE and magic.SPELL_TYPE.Spell
end

local function startingSpellsValid()
    local major, minor = selectedSkillArrays()
    local records, spellType = startingSpellRecords()
    return startingSpellRules.validate(major, minor, startingSpellChoices, records, spellType)
end

local function syncStartingSpells()
    local major, minor = selectedSkillArrays()
    local records, spellType = startingSpellRecords()
    local schools = startingSpellRules.schools(major, minor)
    local retained, active = {}, false
    for _, school in ipairs(schools) do
        local id = startingSpellChoices[school]
        if id and startingSpellRules.canChoose(school, id, records, spellType) then retained[school] = id end
        if school == startingSpellSchool then active = true end
    end
    startingSpellChoices = retained
    if not active then startingSpellSchool = schools[1] end
    startingSpellOffset = 0
    return schools
end

local function completeNativeClass()
    if awaitingBirthSign or not canContinueClass() or not startingSpellsValid() then return end
    if birthsignStepActive then
        stage = 'birthsign'
        applyError = nil
        rebuildUi()
        return
    end
    if classConfirmed or not nativeNameConfirmed or not nativeClassId or not nativeClassName then return end
    classConfirmed = true
    flowStarted = false
    applyError = nil
    restoreHost()
    core.sendGlobalEvent('Requiem_NativeChargenClassCreated', {
        id = nativeClassId, name = nativeClassName,
    })
end

local function confirmNativeClass()
    if awaitingBirthSign or not canContinueClass() then return end
    local owner = levelingInterface()
    if not owner or not owner.stageClassProfile then return end
    local major, minor = selectedSkillArrays()
    local ok, err = owner.stageClassProfile(major, minor, draftSpecialization,
        setToArray(draftFavored), normalizedClassName())
    if not ok then
        applyError = l10n('ChargenApplyError') .. ': ' .. tostring(err)
        rebuildUi()
        return
    end
    -- Keep the existing class hold/host until every selected magical skill has
    -- its mandatory Novice choice. The selection is still a draft here.
    local schools = syncStartingSpells()
    applyError = nil
    if #schools > 0 then stage = 'spells'; rebuildUi(); return end
    completeNativeClass()
end

local function startingSpellLayout(screen)
    local major, minor = selectedSkillArrays()
    local schools = startingSpellRules.schools(major, minor)
    local records, spellType = startingSpellRecords()
    local school = startingSpellSchool or schools[1]
    local generation = uiGeneration
    local function action(fn)
        return function(...)
            if generation ~= uiGeneration or completed or not flowStarted or stage ~= 'spells'
                or startingSpellCommitLocked or not element or not I.UI or I.UI.getMode() ~= activeHostMode then return end
            fn(...)
        end
    end
    local options={
        screen=screen, placement=placements.spells, schools=schools, choices=startingSpellChoices, activeSchool=school,
        offers=startingSpellRules.available(school, records, spellType),
        selectedId=startingSpellChoices[school], offset=startingSpellOffset,
        canConfirm=startingSpellsValid(), errorText=applyError, locked=startingSpellCommitLocked,
        onSchool=action(function(id)
            for _, known in ipairs(schools) do
                if id == known then startingSpellSchool=id;startingSpellOffset=0;applyError=nil;rebuildUi();return end
            end
        end),
        onSelect=action(function(id)
            if startingSpellRules.canChoose(school,id,records,spellType) then
                startingSpellChoices[school]=id;applyError=nil;rebuildUi()
            end
        end),
        onOffset=action(function(value)startingSpellOffset=value;rebuildUi()end),
        onBack=action(function()
            stage='class';classPage='skills';startingSpellOffset=0;applyError=nil;rebuildUi()
        end),
        onConfirm=action(completeNativeClass),
    }
    hintInset=actionHints.update(screen,startingSpellUi.actions(options))
    options.bottomInset=hintInset
    return startingSpellUi.build(options)
end

local function classLayout(screen)
    local nextLabel = canContinueClass() and l10n(profileOnly and 'ClassProfileConfirm' or 'ChargenContinue')
        or string.format(l10n('ChargenClassIncomplete'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT)
    hintInset=actionHints.update(screen,{
        {id='classReset',label=l10n('ClassProfileReset'),key='R',run=resetClassDraft},
        {id='classContinue',label=nextLabel,key='E',enabled=canContinueClass(),run=function()
            if not canContinueClass() then return end
            if profileOnly then confirmProfileOnly();return end
            confirmNativeClass()
        end},
    })
    local groups = skillGroups()
    local preview = {attributes={},skills={}}
    local owner = levelingInterface()
    if owner and owner.previewClassProfile then
        local major, minor = selectedSkillArrays()
        preview = owner.previewClassProfile(major, minor, draftSpecialization,
            setToArray(draftFavored), not profileOnly) or preview
    end
    local defaultWidth = math.min(tonumber(CHARGEN_UI.classWidth) or 1120, screen.x - 40)
    local defaultHeight = math.min(tonumber(CHARGEN_UI.classHeight) or 820, screen.y - 40)
    local panelWidth, panelHeight = placements.class.size(screen, defaultWidth, defaultHeight,
        math.min(700, defaultWidth), math.min(440, defaultHeight),nil,screen.y-hintInset)
    local innerWidth = panelWidth - 36
    local pageWidth = math.min(CLASS_PAGE_WIDTH + math.max(0, panelWidth-defaultWidth), innerWidth - 20)
    local compact = panelHeight < 680
    -- Short windows keep the actual name, both pages, their hints and all actions on screen.
    local bodyHeight = compact and panelHeight-110 or CLASS_SELECTION_BODY_HEIGHT + math.max(0, panelHeight-defaultHeight)

    local counts = string.format(
        l10n('ChargenClassCounts'),
        countSet(draftMajor), MAJOR_COUNT,
        countSet(draftMinor), MINOR_COUNT,
        countSet(draftFavored), FAVORED_COUNT
    )

    local classNameText = makeText('', math.min(620,innerWidth-60),26,true,ui.ALIGNMENT.Center)
    classNameText.props.text = normalizedClassName()
    local classNameBlock = flatPanel({
        {
            type=ui.TYPE.Flex,
            props={autoSize=false,size=util.vector2(innerWidth-16,26),
                horizontal=false,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
            content=ui.content({
                classNameText,
            }),
        },
    }, innerWidth, 34, {padding={left=8,right=8,top=4,bottom=4}})
    classNameBlock.name = 'classNameBlock'

    local pageContent
    if classPage == 'skills' then
        pageContent = skillsPage(pageWidth, bodyHeight, groups, preview)
    else
        classPage = 'favored'
        pageContent = favoredPage(pageWidth, bodyHeight, preview)
    end

    local tabs = classPageNav(pageWidth, compact and 30 or CLASS_NAVIGATION_HEIGHT)
    local pageBlockHeight = CLASS_NAVIGATION_HEIGHT + CLASS_SECTION_GAP + bodyHeight
    local editorHeight = pageBlockHeight + CLASS_SECTION_GAP + 24 + 24
    local tabbedPage = {
        type=ui.TYPE.Flex, name='classTabbedPage',
        props={autoSize=false,size=util.vector2(pageWidth,pageBlockHeight),
            horizontal=false,gap=CLASS_SECTION_GAP,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Start},
        content=ui.content({tabs,pageContent}),
    }
    local countLine = makeText(counts, innerWidth-30, 24, false, ui.ALIGNMENT.Center)
    countLine.name = 'classSelectionCounts'
    local editorBlock = flatPanel({{
        type=ui.TYPE.Flex, name='classEditorContent',
        props={autoSize=false,size=util.vector2(innerWidth-16,editorHeight-24),
            horizontal=false,gap=CLASS_SECTION_GAP,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Start},
        content=ui.content({tabbedPage,countLine}),
    }}, innerWidth, editorHeight, {alpha=0,padding={left=8,right=8,top=12,bottom=12}})
    editorBlock.name = 'classEditorBlock'

    local errorLine = makeText(applyError or '', innerWidth, 26, true, ui.ALIGNMENT.Center)
    local content = {
        makeText(l10n('ChargenEditorTitle'), innerWidth, 30, true, ui.ALIGNMENT.Center),
        makeText(string.format(l10n('ChargenClassDescription'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT), innerWidth, 30, false, ui.ALIGNMENT.Center),
        classNameBlock,
        editorBlock,
        errorLine,
    }

    local title=content[1]
    title.name='classTitle'
    if compact then
        title.props.size=util.vector2(innerWidth,22)
        classNameText.props.size=util.vector2(innerWidth,20)
        countLine.props.size=util.vector2(innerWidth,20)
        if applyError then countLine.props.text=applyError end
        return {
            type=ui.TYPE.Widget,template=uiStyle.flatPanelTemplate{alpha=uiStyle.flatPanelAlpha(),fixed=true},
            props={size=util.vector2(panelWidth,panelHeight),propagateEvents=false},
            content=ui.content({{
                type=ui.TYPE.Flex,props={size=util.vector2(panelWidth,panelHeight),autoSize=false,
                    horizontal=false,gap=3,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
                content=ui.content({title,classNameText,tabs,pageContent,countLine}),
            }}),
        }, title
    end
    return {
        layer = LAYER,
        type = ui.TYPE.Widget,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), fixed=true },
        props = {
            relativePosition = util.vector2(0.5, 0.5),
            anchor = util.vector2(0.5, 0.5),
            size = util.vector2(panelWidth, panelHeight),
            propagateEvents = false,
        },
        content = ui.content({{
            type=ui.TYPE.Container,
            template=uiStyle.flatPanelTemplate { alpha=0.0, padding={left=16,right=16,top=12,bottom=12} },
            props={autoSize=false,size=util.vector2(panelWidth-4,panelHeight-4),propagateEvents=false},
            content=ui.content({{
                type=ui.TYPE.Flex,
                props={autoSize=false,size=util.vector2(panelWidth-36,panelHeight-28),horizontal=false,gap=5,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
                content=ui.content(content),
            }}),
        }}),
    }, title
end

local function birthSignRecords()
    local out = {}
    for _, record in pairs(types.Player.birthSigns.records) do
        out[#out + 1] = record
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end

local function selectedBirthRecord()
    if not selectedBirthSign then return nil end
    return types.Player.birthSigns.records[selectedBirthSign]
end

local function copyList(list)
    local out = {}
    if list then
        for _, value in ipairs(list) do out[#out + 1] = tostring(value) end
    end
    return out
end

local function nativeClassSnapshot()
    local okNpc, npc = pcall(types.NPC.record, self)
    if not okNpc or not npc then return nil, 'player NPC record unavailable: ' .. tostring(npc) end
    local classId = tostring(npc.class or '')
    if classId == '' then return nil, 'player native class id is empty' end
    local record = types.NPC.classes and types.NPC.classes.records and types.NPC.classes.records[classId] or nil
    if not record then return nil, 'native ClassRecord not found for id ' .. classId end
    return {
        id = tostring(record.id or classId),
        name = tostring(record.name or ''),
        specialization = tostring(record.specialization or ''),
        attributes = copyList(record.attributes),
        majorSkills = copyList(record.majorSkills),
        minorSkills = copyList(record.minorSkills),
    }
end

local function nativeSnapshotText(snapshot)
    if not snapshot then return '<nil>' end
    return string.format(
        'ID: %s | Name: %s | Spec: %s | Attr: %s | Major: %s | Minor: %s',
        tostring(snapshot.id), tostring(snapshot.name), tostring(snapshot.specialization),
        table.concat(snapshot.attributes or {}, ', '), table.concat(snapshot.majorSkills or {}, ', '),
        table.concat(snapshot.minorSkills or {}, ', ')
    )
end

local function requestNativeClassMenu()
    if nativeFirstActive or flowStarted or nativeNameConfirmed or classConfirmed or isFinished() then return end
    nativeBeforeSnapshot = select(1, nativeClassSnapshot())
    nativeFirstActive = true
    nativeFirstSeen = false
    nativeTerminalSeen = false
    nativeFirstFrames = 0
    nativeFirstExitFrames = 0
    nativeNameConfirmed = false
    if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:NativeClass] BEFORE | ' .. nativeSnapshotText(nativeBeforeSnapshot)) end end

    local ok, err = pcall(function()
        I.UI.setMode(NATIVE_CLASS_MENU_MODE)
    end)
    if not ok then
        nativeFirstActive = false
        if requiemDebugEnabled() then print('[Requiem:NativeClass:ERROR] Could not open native class-name editor: ' .. tostring(err)) end
        core.sendGlobalEvent('Requiem_NativeChargenClassRetry', { reason = tostring(err) })
        return
    end
    if requiemDebugEnabled() then print('[Requiem:NativeClass] Native class-name editor opened at Socucius') end
end

local function retryNativeClassMenu(reason)
    nativeFirstActive = false
    nativeFirstSeen = false
    nativeTerminalSeen = false
    nativeFirstFrames = 0
    nativeFirstExitFrames = 0
    if requiemDebugEnabled() then print('[Requiem:NativeClass:WARN] Native class was not committed; requesting retry | ' .. tostring(reason or 'unknown')) end
    ui.showMessage(l10n('NativeClassRequired'))
    core.sendGlobalEvent('Requiem_NativeChargenClassRetry', { reason = tostring(reason or '') })
end

local function finishNativeFirstAfterExit()
    local snapshot, snapshotErr = nativeClassSnapshot()
    if not snapshot then
        retryNativeClassMenu('ClassRecord read failed: ' .. tostring(snapshotErr))
        return
    end

    local hasName = tostring(snapshot.name or ''):gsub('%s+', '') ~= ''
    if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:NativeClass] AFTER | ' .. nativeSnapshotText(snapshot)) end end

    -- Reopening native Create can update the same runtime class. Reaching the
    -- name editor and closing it is the commit signal, not an ID change.
    if not nativeTerminalSeen or not hasName then
        retryNativeClassMenu(string.format('terminalSeen=%s hasName=%s', tostring(nativeTerminalSeen), tostring(hasName)))
        return
    end

    nativeFirstActive = false
    nativeClassId = snapshot.id
    nativeClassName = snapshot.name
    draftClassName = snapshot.name
    nativeNameConfirmed = true
    if requiemDebugEnabled() then print(string.format('[Requiem:NativeClass] COMMITTED at Socucius | Name: %s | ID: %s | vanilla Major: %s | vanilla Minor: %s',
        tostring(snapshot.name), tostring(snapshot.id), table.concat(snapshot.majorSkills or {}, ', '), table.concat(snapshot.minorSkills or {}, ', '))) end
    -- The next update opens our mechanics editor while the native class script
    -- remains held. Its Continue button, not name entry alone, releases that step.
end

local function updateNativeFirst()
    if not nativeFirstActive then return false end
    nativeFirstFrames = nativeFirstFrames + 1
    local mode = I.UI.getMode and I.UI.getMode() or nil

    -- Native Back/controller navigation can return to the old class hub. It
    -- also creates a temporary class, so it must never count as confirmation.
    if NATIVE_CLASS_OTHER_MODES[mode] then
        nativeTerminalSeen = false
        nativeFirstExitFrames = 0
        local ok, err = pcall(I.UI.setMode, NATIVE_CLASS_MENU_MODE)
        if not ok then retryNativeClassMenu('name editor redirect failed: ' .. tostring(err)) end
        return true
    end

    -- Earlier race/name navigation remains native; only the name-only Create
    -- screen can finish this held class step.
    if mode == NATIVE_CLASS_MENU_MODE or mode == 'ChargenRace' or mode == 'ChargenName' then
        nativeFirstSeen = true
        nativeTerminalSeen = mode == NATIVE_CLASS_MENU_MODE
        nativeFirstExitFrames = 0
        return true
    end

    if not nativeFirstSeen then
        if nativeFirstFrames > 180 then
            retryNativeClassMenu('open timeout; current mode=' .. tostring(mode))
        end
        return true
    end

    if mode ~= nil then
        -- Another transient UI mode is still active; do not infer completion.
        nativeFirstExitFrames = 0
        return true
    end

    nativeFirstExitFrames = nativeFirstExitFrames + 1
    if nativeFirstExitFrames < 3 then return true end
    finishNativeFirstAfterExit()
    return true
end

local function finishCreation()
    if awaitingBirthSign or not birthsignStepActive or not classConfirmed
        or not selectedBirthSign or not canContinueClass() then return end
    if not startingSpellsValid() then
        applyError = l10n('ChargenStartingSpellsInvalid')
        rebuildUi()
        return
    end
    startingSpellCommitLocked = true
    awaitingBirthSign = true
    pendingBirthSign = selectedBirthSign
    applyError = nil
    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] Native sign step | Class: %s | requesting birthsign %s', normalizedClassName(), tostring(selectedBirthSign))) end
    local major, minor = selectedSkillArrays()
    core.sendGlobalEvent('Requiem_ApplyBirthSign', { id = pendingBirthSign, nativeStage = true,
        startingSpells = {major=major,minor=minor,choices=copyStartingSpells(startingSpellChoices)},
    })
    rebuildUi()
end

local function birthsignLayout(screen)
    local records = birthSignRecords()
    local selected = selectedBirthRecord()
    local finishLabel = selected and l10n('ChargenFinish') or l10n('ChargenBirthsignChooseFirst')
    hintInset=actionHints.update(screen,{
        {id='birthsignBack',label=l10n('ChargenBack'),key='Backspace',enabled=not startingSpellCommitLocked,run=function()
            if startingSpellCommitLocked then return end
            stage='class';classPage='skills';applyError=nil;rebuildUi()
        end},
        {id='birthsignFinish',label=finishLabel,key='E',enabled=selected~=nil and not awaitingBirthSign,run=finishCreation},
    })
    local defaultWidth = math.min(tonumber(CHARGEN_UI.birthsignWidth) or 920, screen.x - 40)
    local defaultHeight = math.min(tonumber(CHARGEN_UI.birthsignHeight) or 566, screen.y - 40)
    local panelWidth, panelHeight = placements.birthsign.size(screen, defaultWidth, defaultHeight,
        math.min(580, defaultWidth), math.min(432, defaultHeight),nil,screen.y-hintInset)
    local innerWidth = panelWidth - 36
    local bodyHeight = panelHeight - 80
    local listWidth = math.min(220, math.floor(innerWidth * 0.32))
    local detailWidth = innerWidth - listWidth - 16
    local rowGap = 3
    local rowHeight = math.min(30, math.max(18,
        math.floor((bodyHeight - 24 - math.max(0, #records - 1) * rowGap) / math.max(1, #records))))
    local listHeight = #records * rowHeight + math.max(0, #records - 1) * rowGap
    local choices = {}
    for _, record in ipairs(records) do
        local id = record.id
        local button = makeChoiceButton(tostring(record.name), function()
            if startingSpellCommitLocked then return end
            selectedBirthSign = id
            applyError = nil
            rebuildUi()
        end, listWidth - 24, rowHeight, selectedBirthSign == id)
        button.name = 'birthsignChoice.' .. id
        if startingSpellCommitLocked then button.props.enabled=false end
        choices[#choices + 1] = button
    end
    local list = {
        type=ui.TYPE.Flex, name='birthsignList',
        props={autoSize=false,size=util.vector2(listWidth-24,listHeight),
            horizontal=false,gap=rowGap,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Start},
        content=ui.content(choices),
    }
    local signListPanel = flatPanel({list}, listWidth, bodyHeight, {
        alpha=itemPicker.selectionAreaAlpha(),padding=12,
    })
    signListPanel.name = 'birthsignListPanel'

    -- Canonical Requiem prose already describes the actual effects, including
    -- mechanics that native spell-effect icons cannot represent. Keep the full
    -- text in one scrollable field instead of a second spell/tooltip renderer.
    local catalog = require('scripts.Requiem.birthsign_catalog')
    local presentation = catalog.presentation(selected, l10n)
    local detailName, detailDesc = presentation.name, presentation.description
    local textWidth = detailWidth - 24
    local contentHeight = bodyHeight - 24
    local name = makeText(detailName, textWidth, 34, true, ui.ALIGNMENT.Center)
    name.props.position = util.vector2(0,0)
    -- Original BSGN artwork is presentation only. Effects remain ordinary text.
    local artworkSize = math.min(tonumber(CHARGEN_UI.birthsignArtworkSize) or 208,
        textWidth, math.floor(contentHeight * 0.45))
    local texturePath = catalog.artworkPath(presentation.texture, vfs.fileExists)
    local artwork = texturePath and itemPicker.texture(texturePath) or nil
    local descriptionTop = artwork and (48 + artworkSize) or 42
    local description = {
        type=ui.TYPE.TextEdit, name='birthsignDescription',template=I.MWUI.templates.textParagraph,
        props={position=util.vector2(0,descriptionTop),text=detailDesc,autoSize=false,
            size=util.vector2(textWidth,contentHeight-descriptionTop-28),textSize=16,
            readOnly=true,multiline=true,wordWrap=true},
    }
    local statusText = applyError or (awaitingBirthSign and l10n('ChargenApplying') or '')
    local status = makeText(statusText,textWidth,24,true,ui.ALIGNMENT.Center)
    status.name = 'birthsignStatus'
    status.props.position = util.vector2(0,contentHeight-24)
    local details = {name,description,status}
    if artwork then
        details[#details+1] = {
            type=ui.TYPE.Image,name='birthsignArtwork',
            props={position=util.vector2((textWidth-artworkSize)/2,40),
                size=util.vector2(artworkSize,artworkSize),resource=artwork,propagateEvents=true},
        }
    end
    local detailsPanel = flatPanel({{
        type=ui.TYPE.Widget,props={autoSize=false,size=util.vector2(textWidth,contentHeight)},
        content=ui.content(details),
    }}, detailWidth, bodyHeight, {padding=12})
    detailsPanel.name = 'birthsignDetails'

    local body = makeRow({signListPanel,detailsPanel},16,false)
    body.name = 'birthsignBody'
    body.props.autoSize = false
    body.props.size = util.vector2(innerWidth,bodyHeight)
    local title = makeText(l10n('ChargenBirthsignTitle'),innerWidth,36,true,ui.ALIGNMENT.Center)
    title.name = 'birthsignTitle'
    return {
        layer=LAYER,type=ui.TYPE.Widget,
        template=uiStyle.flatPanelTemplate {alpha=uiStyle.flatPanelAlpha(),fixed=true},
        props={relativePosition=util.vector2(0.5,0.5),anchor=util.vector2(0.5,0.5),
            size=util.vector2(panelWidth,panelHeight),propagateEvents=false},
        content=ui.content({{
            type=ui.TYPE.Container,
            template=uiStyle.flatPanelTemplate {alpha=0,padding={left=16,right=16,top=12,bottom=12}},
            props={autoSize=false,size=util.vector2(panelWidth-4,panelHeight-4),propagateEvents=false},
            content=ui.content({{
                type=ui.TYPE.Flex,
                props={autoSize=false,size=util.vector2(innerWidth,panelHeight-28),horizontal=false,
                    gap=8,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
                content=ui.content({title,body}),
            }}),
        }}),
    }, title
end

local lastLayoutDiagnostic = nil

chargenViewportSize = function()
    -- ui.screenSize() can describe the macOS backing-pixel window, while Lua UI
    -- widgets are laid out in the coordinate space of their layer. On Retina
    -- displays those can differ. Prefer the actual custom-layer size.
    if ui.layers and ui.layers.indexOf then
        local index = ui.layers.indexOf(LAYER)
        local layer = index and ui.layers[index] or nil
        if layer and layer.size and layer.size.x > 0 and layer.size.y > 0 then
            return layer.size
        end
    end
    return ui.screenSize()
end

local function buildLayout()
    local rawScreen = ui.screenSize()
    local viewport = chargenViewportSize()
    local panel, title
    if stage == 'birthsign' then
        panel, title = birthsignLayout(viewport)
    elseif stage == 'spells' then
        panel, title = startingSpellLayout(viewport)
    else
        panel, title = classLayout(viewport)
    end
    panel.name = 'chargenPanel'

    local panelSize = panel.props and panel.props.size or util.vector2(0, 0)
    local diagnostic = string.format('%s|%.0fx%.0f|%.0fx%.0f|%.0fx%.0f',
        tostring(stage), rawScreen.x, rawScreen.y, viewport.x, viewport.y, panelSize.x, panelSize.y)
    if diagnostic ~= lastLayoutDiagnostic then
        lastLayoutDiagnostic = diagnostic
        if requiemDebugEnabled() then print(string.format('[Requiem:ChargenLayout] stage=%s | screen %.0fx%.0f | layer %.0fx%.0f | panel %.0fx%.0f | host=Widget',
            tostring(stage), rawScreen.x, rawScreen.y, viewport.x, viewport.y, panelSize.x, panelSize.y)) end
    end

    local root = {
        layer = LAYER,
        -- Important: Container explicitly does not support relative positioning
        -- for ordinary children in OpenMW. Widget does, so the centered panel's
        -- relativePosition/anchor are actually honored here.
        type = ui.TYPE.Widget,
        props = { size = viewport, propagateEvents = false },
        events = {
            mousePress = async:callback(function() return false end),
            mouseRelease = async:callback(function() return false end),
            mouseClick = async:callback(function() return false end),
        },
        -- Keep the transparent event shield without dimming the whole 3D scene.
        content = ui.content({panel}),
    }
    placements[stage].attach(panel,title,viewport,{ownerRoot=root,bottomInset=hintInset,resize=function() rebuildUi(true) end})
    return root
end

rebuildUi = function(keepElement)
    if rebuilding or completed or not flowStarted then return end
    rebuilding = true
    if keepElement and element then
        uiGeneration = uiGeneration + 1
        itemPicker.hideTooltip()
    else
        destroyUi()
    end
    local ok, result = pcall(function()
        if keepElement and element then
            element.layout = buildLayout()
            element:update()
            return element
        end
        return ui.create(buildLayout(), { noWarnUnused = true })
    end)
    if ok then
        element = result
    else
        actionHints.destroy()
        applyError = 'UI create failed: ' .. tostring(result)
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
    end
    rebuilding = false
    -- The owner element exists again after a stage/selection rebuild. Restore
    -- hint visibility now, keeping the shared held-opening latch intact.
    if ok then actionHints.onFrame() end
end

local function startFlow(profile)
    if flowStarted or (completed and not profile) then return end
    profileOnly = profile ~= nil
    completed = false
    flowStarted = true
    stage = 'class'
    startingSpellChoices = {}
    startingSpellSchool = nil
    startingSpellOffset = 0
    startingSpellCommitLocked = false
    classPage = 'favored'
    draftMajor, draftMinor, draftSkillOrder, draftFavored = {}, {}, {}, {}
    draftSpecialization = nil
    local snapshot = select(1, nativeClassSnapshot())
    if snapshot and tostring(snapshot.name or '') ~= '' then
        nativeClassId = snapshot.id
        nativeClassName = snapshot.name
        draftClassName = snapshot.name

        -- v0.96z81ax: the native class contributes only its locked name.
        -- Requiem specialization, favored attributes, Major and Minor skills
        -- always start empty and must be chosen explicitly in this editor.
    elseif nativeClassName and nativeClassName ~= '' then
        draftClassName = nativeClassName
    else
        draftClassName = l10n('ChargenDefaultClassName')
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:WARN] Native class name unavailable; using profile default') end
    end
    if profileOnly then
        draftMajor = arrayToSet(profile.majorSkills)
        draftMinor = arrayToSet(profile.minorSkills)
        draftSkillOrder = skillOrderFromArrays(profile.majorSkills, profile.minorSkills)
        draftFavored = arrayToSet(profile.favoredAttributes)
        draftSpecialization = profile.specialization
        draftClassName = profile.className or draftClassName
        nativeClassName = draftClassName
        normalizeSkillState()
    end
    selectedBirthSign = nil
    awaitingBirthSign = false
    pendingBirthSign = nil
    classConfirmed = false
    birthsignConfirmed = false
    birthsignStepActive = false
    applyError = nil
    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] Starting Requiem mechanics editor | Native class: %s (%s) | Major %d | Minor %d | Favored %d',
        normalizedClassName(), tostring(nativeClassId or '<unknown>'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT)) end
end

local function onInit()
    if isFinished() then
        -- An already-finished start uses only the explicit profile dispatcher;
        -- the normal tutorial menus require their native-stage requests.
        completed = true
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Chargen already finished at init; editor suppressed for existing save') end end
    else
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Armed on unfinished chargen') end end
    end
end

local function openNativeClassStep()
    if isFinished() or flowStarted or birthsignConfirmed then return end
    if classConfirmed then
        -- GLOBAL restarts its request after a current-state load. A staged
        -- confirmation may be replayed to release that exact held class step.
        core.sendGlobalEvent('Requiem_NativeChargenClassCreated', {
            id = nativeClassId, name = nativeClassName,
        })
        return
    end
    if not nativeNameConfirmed then requestNativeClassMenu() end
end

local function openBirthsignStep()
    if isFinished() or profileOnly or not nativeNameConfirmed or not classConfirmed
        or birthsignConfirmed or flowStarted then return end
    birthsignStepActive = true
    flowStarted = true
    completed = false
    stage = 'birthsign'
    applyError = nil
    -- A fresh request after a current-state load resumes the same selection.
    awaitingBirthSign = false
    pendingBirthSign = nil
end

local function finalizeCharacter()
    if profileOnly or completed or not classConfirmed or not birthsignConfirmed then return end
    local interface = levelingInterface()
    if not interface or not interface.finalizeStartingProfileAtPapers then return end
    -- The progression owner verifies actual paper pickup, then applies the
    -- already-confirmed profile. Native exit must never reapply it or reset XP.
    local ok, err = interface.finalizeStartingProfileAtPapers()
    if not ok then
        if not err then return end -- Still waiting for the actual paper pickup.
        local message = l10n('ChargenApplyError') .. ': ' .. tostring(err)
        if applyError ~= message then
            applyError = message
            ui.showMessage(message)
            if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] Final class apply failed: ' .. tostring(err)) end
        end
        return
    end
    flowStarted = false
    completed = true
    applyError = nil
end

local function updateTutorialPerks()
    if profileOnly or not classConfirmed or not birthsignConfirmed or tutorialPerksGranted then return end
    local leveling = levelingInterface()
    if not leveling or not leveling.isGameplayReady or not leveling.isGameplayReady() then return end
    -- The papers unlock Inventory and the existing Perks entry. Fund its pool
    -- without opening a menu or replacing the native tutorial prompt.
    if not tutorialPerksGranted then
        local perks = I.RequiemPerks
        if not perks or type(perks.grantStartingPerkPoints) ~= 'function' then return end
        local ok = pcall(perks.grantStartingPerkPoints)
        if not ok then return end
        tutorialPerksGranted = true
    end
end

local function updateEditorHost()
    if not flowStarted or completed then return end
    local mode = I.UI and I.UI.getMode and I.UI.getMode()
    if hostActivated and mode ~= nil and mode ~= activeHostMode then
        -- Our layer is above InputBlocker. Remove its input shield while a
        -- foreign menu is in front, then rebuild when our host is visible again.
        if element then destroyUi() end
        return
    end
    if not ensureLayer() or not activateHost() then return end
    if not element then
        rebuildUi()
    else
        local viewport = chargenViewportSize()
        local old = element.layout.props.size
        if old.x ~= viewport.x or old.y ~= viewport.y then rebuildUi(true) end
    end
end

local function onFrame()
    -- Both native naming and our explicitly paused early host stop simulation.
    -- This path only reads state, queues events and operates UI; gameplay stat
    -- application remains in the simulation handler below.
    if nativeFirstActive then updateNativeFirst() end
    if completed then return end
    if resumeBirthSignRequest then
        resumeBirthSignRequest = false
        local major, minor = selectedSkillArrays()
        core.sendGlobalEvent('Requiem_ApplyBirthSign', { id = pendingBirthSign, nativeStage = true,
            startingSpells={major=major,minor=minor,choices=copyStartingSpells(startingSpellChoices)},
        })
    end
    updateEditorHost()
    actionHints.onFrame()
end

local function onUpdate()
    if not nativeFirstActive and not completed and not flowStarted then
        if classConfirmed and birthsignConfirmed then
            finalizeCharacter()
        elseif nativeNameConfirmed and not classConfirmed and not isFinished() then
            startFlow()
        end
    end
    -- Funding can retry even after the starting-stat transaction completes.
    updateTutorialPerks()
end

local function onSave()
    local major, minor = selectedSkillArrays()
    return {
        profileOnly = profileOnly,
        flowStarted = flowStarted,
        completed = completed,
        classConfirmed = classConfirmed,
        birthsignConfirmed = birthsignConfirmed,
        birthsignStepActive = birthsignStepActive,
        tutorialPerksGranted = tutorialPerksGranted,
        nativeNameConfirmed = nativeNameConfirmed,
        nativeFirstActive = nativeFirstActive,
        nativeFirstSeen = nativeFirstSeen,
        nativeTerminalSeen = nativeTerminalSeen,
        stage = stage,
        startingSpellChoices = copyStartingSpells(startingSpellChoices),
        startingSpellSchool = startingSpellSchool,
        startingSpellCommitLocked = startingSpellCommitLocked,
        major = major,
        minor = minor,
        skillOrder = copyArray(draftSkillOrder),
        favored = setToArray(draftFavored),
        specialization = draftSpecialization,
        className = draftClassName,
        nativeClassId = nativeClassId,
        nativeClassName = nativeClassName,
        birthsign = selectedBirthSign,
        awaitingBirthSign = awaitingBirthSign,
        pendingBirthSign = pendingBirthSign,
        previousHudVisible = previousHudVisible,
        activeHostMode = activeHostMode,
    }
end

local function onLoad(data)
    restoreHost()
    -- The dedicated tag belongs to this current-state editor alone. Reacquire
    -- it only with the restored owned host; other pause tags are untouched.
    core.sendGlobalEvent('Unpause', HOST_PAUSE_TAG)
    if type(data) ~= 'table' then return end
    profileOnly = data.profileOnly == true
    flowStarted = data.flowStarted == true
    completed = data.completed == true
    classConfirmed = data.classConfirmed == true
    birthsignConfirmed = data.birthsignConfirmed == true
    birthsignStepActive = data.birthsignStepActive == true
    tutorialPerksGranted = data.tutorialPerksGranted == true
    nativeNameConfirmed = data.nativeNameConfirmed == true
    stage = (data.stage == 'birthsign' or data.stage == 'spells') and data.stage or 'class'
    startingSpellChoices = copyStartingSpells(data.startingSpellChoices)
    startingSpellSchool = type(data.startingSpellSchool)=='string' and data.startingSpellSchool or nil
    startingSpellOffset = 0
    startingSpellCommitLocked = data.startingSpellCommitLocked==true
    draftMajor = arrayToSet(data.major)
    draftMinor = arrayToSet(data.minor)
    if type(data.skillOrder) == 'table' then
        draftSkillOrder = copyArray(data.skillOrder)
    else
        draftSkillOrder = skillOrderFromArrays(data.major, data.minor)
    end
    normalizeSkillState()
    draftFavored = arrayToSet(data.favored)
    draftSpecialization = data.specialization
    draftClassName = type(data.className) == 'string' and data.className or l10n('ChargenDefaultClassName')
    nativeClassId = type(data.nativeClassId) == 'string' and data.nativeClassId or nil
    nativeClassName = type(data.nativeClassName) == 'string' and data.nativeClassName or nil
    selectedBirthSign = data.birthsign
    pendingBirthSign = type(data.pendingBirthSign) == 'string' and data.pendingBirthSign or nil
    awaitingBirthSign = data.awaitingBirthSign == true and birthsignStepActive
        and pendingBirthSign ~= nil and pendingBirthSign == selectedBirthSign
    resumeBirthSignRequest = awaitingBirthSign
    if not awaitingBirthSign then pendingBirthSign = nil end
    local mode = I.UI and I.UI.getMode and I.UI.getMode()
    nativeFirstActive = data.nativeFirstActive == true and not nativeNameConfirmed
        and (mode == NATIVE_CLASS_MENU_MODE or NATIVE_CLASS_OTHER_MODES[mode]
            or mode == 'ChargenName' or mode == 'ChargenRace') or false
    nativeFirstSeen = false
    nativeTerminalSeen = false
    nativeFirstFrames = 0
    nativeFirstExitFrames = 0
    nativeBeforeSnapshot = nil
    applyError = nil
    if flowStarted and not completed then
        hostActivated = false
        local savedHost = data.activeHostMode
        if (savedHost == CHARGEN_HOST_MODE or savedHost == HOST_MODE) and mode == savedHost
            and I.UI and I.UI.removeMode then
            -- Reacquire a restored owned mode with windows={} in this VM, so
            -- the hidden native host stays absent behind the editor.
            pcall(I.UI.removeMode, savedHost)
        end
        if type(data.previousHudVisible) == 'boolean' then previousHudVisible = data.previousHudVisible end
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Resuming unfinished native-stage editor from save') end
    end
end

local function onInactive()
    restoreHost()
    if awaitingBirthSign then
        resumeBirthSignRequest = true
    elseif birthsignStepActive then
        core.sendGlobalEvent('Requiem_NativeBirthsignRetry', {})
    end
end

return {
    engineHandlers = {
        onInit = onInit,
        onFrame = onFrame,
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
        onInactive = onInactive,
        onKeyPress = function(event) return actionHints.onKeyPress(event) end,
    },
    eventHandlers = {
        Requiem_OpenCharacterProfile = function(data)
            if not isFinished() or flowStarted then return end
            -- The debug-start dispatcher can have queued this while final
            -- application was still pending. It must not reopen normal chargen.
            if nativeNameConfirmed then return end
            local interface = levelingInterface()
            if not interface or not data or type(data.profile) ~= 'table' then return end
            if data.silent == true and interface.getState then
                local state = interface.getState()
                if state and state.classProfileConfirmed == true then return end
            end
            startFlow(data.profile)
            if data.silent == true and not confirmProfileOnly(true) then
                -- Retry through the existing dispatcher without opening a host,
                -- hiding the HUD or stealing input on a failed silent commit.
                flowStarted, completed = false, true
            end
        end,
        Requiem_OpenNativeChargenClassMenu = openNativeClassStep,
        -- Compatibility alias for saves/scripts from v0.32-v0.33.
        Requiem_OpenNativeChargenClassCreate = openNativeClassStep,
        Requiem_OpenBirthsignMenu = openBirthsignStep,
        Requiem_BirthSignApplied = function(data)
            if not awaitingBirthSign or not data or data.nativeStage ~= true
                or data.id ~= pendingBirthSign then return end
            awaitingBirthSign = false
            pendingBirthSign = nil
            resumeBirthSignRequest = false
            if not data or data.ok ~= true then
                local reason = tostring(data and data.reason or 'birthsign apply failed')
                applyError = reason:find('starting%-spell') and l10n('ChargenStartingSpellsCommitFailed')
                    or l10n('ChargenApplyError') .. ': ' .. reason
                if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] Birthsign apply rejected: ' .. tostring(data and data.reason)) end
                rebuildUi()
                return
            end

            birthsignConfirmed = true
            birthsignStepActive = false
            flowStarted = false
            if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] SIGN CONFIRMED | Class: %s | NativeClassId: %s | Birthsign: %s | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                normalizedClassName(), tostring(nativeClassId or '<unknown>'), tostring(data.id), table.concat(setToArray(draftMajor), ', '),
                table.concat(setToArray(draftMinor), ', '), table.concat(setToArray(draftFavored), ', '), tostring(draftSpecialization))) end

            -- Leave the empty Interface host explicitly. v0.34 only destroyed
            -- our widgets and cleared hostActivated, which left OpenMW in
            -- Interface mode (visible cursor + blocked movement) until Esc.
            restoreHost()
            if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Native tutorial mode restored after sign picker') end

            -- The native tutorial continues at its original next step. Starting
            -- stats and starter perks wait for actual census-paper pickup.
        end,
    },
}
