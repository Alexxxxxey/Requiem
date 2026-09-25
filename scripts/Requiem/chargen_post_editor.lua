-- Morrowind Requiem v0.96z81ax — arrow-paged class profile + blank Requiem choices
-- PLAYER-context hybrid chargen controller + post-chargen Requiem editor.
--
-- v0.32 keeps the proven post-chargen Lua UI, but moves the one native custom
-- class commit to its natural vanilla position immediately after Socucius.
-- OpenMW's ChargenClassCreate therefore becomes the single authoritative place
-- where the player enters a class name and the engine creates a true runtime
-- ClassRecord for %PCClass/dialogue compatibility. After vanilla chargen is
-- fully finished, this script reads that native class name and uses the Lua
-- editor only for Morrowind Requiem's configurable class mechanics, followed by
-- the Requiem Birthsign selector. No second class-name entry or name matching.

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

local l10n = core.l10n('Requiem')
local HOST_MODE = 'Interface'
local NATIVE_CLASS_MENU_MODE = 'ChargenClass'
local NATIVE_CLASS_TERMINAL_MODES = {
    ChargenClassPick = true,
    ChargenClassCreate = true,
    ChargenClassGenerate = true,
}
local DEBUG_CHARGEN_DETAILS = false
local DEBUG_INPUT = false
local LAYER = 'RequiemPostChargenEditor'
local BACKDROP_TEXTURE = ui.texture { path = 'textures/Requiem/white.png' }

local MAJOR_COUNT = balance.chargen.class.majorSkillCount or 3
local MINOR_COUNT = balance.chargen.class.minorSkillCount or 3
local FAVORED_COUNT = balance.chargen.class.favoredAttributeCount or 2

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
    { id = 'luck',         l10n = 'AttributeLuck' },
}

local element = nil
local sawUnfinished = false
local flowStarted = false
local completed = false
local transitionLogged = false
local stage = 'class'
local classPage = 'specialization'
local draftMajor = {}
local draftMinor = {}
local draftSkillOrder = {}
local draftFavored = {}
local draftSpecialization = nil
local draftClassName = l10n('ChargenDefaultClassName')
local selectedBirthSign = nil
local awaitingBirthSign = false
local applyError = nil
local hostActivated = false
local hostGraceFrames = 0
local layerInsertRequested = false
local layerInsertFrames = 0
local previousHudVisible = nil
local rebuilding = false
local effectTooltipElement = nil
local effectTooltipKey = nil
local iconTextureCache = {}

local rebuildUi

local CHARGEN_UI = (((balance or {}).uiPresentation or {}).chargen or {})
local CHARGEN_SECTION_ALPHA = tonumber(CHARGEN_UI.sectionAlpha) or 0.18
local CHARGEN_SELECTED_ALPHA = tonumber(CHARGEN_UI.selectedAlpha) or 0.15
local CHARGEN_EFFECT_ICON_SIZE = math.max(24, math.floor(tonumber(CHARGEN_UI.effectIconSize) or 38))
local CHARGEN_TOOLTIP_ICON_SIZE = math.max(36, math.floor(tonumber(CHARGEN_UI.effectTooltipIconSize) or 64))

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

local function hideEffectTooltip()
    if effectTooltipElement then effectTooltipElement:destroy(); effectTooltipElement = nil end
    effectTooltipKey = nil
end

local function destroyUi()
    hideEffectTooltip()
    if element then element:destroy(); element = nil end
end

local function restoreHost()
    destroyUi()
    if hostActivated and I.UI and I.UI.removeMode then
        pcall(I.UI.removeMode, HOST_MODE)
    end
    hostActivated = false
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
            return true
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
    if not hostActivated then
        if previousHudVisible == nil and I.UI.isHudVisible then
            local okHud, visible = pcall(I.UI.isHudVisible)
            if okHud then previousHudVisible = visible == true end
        end
        local ok, err = pcall(function()
            I.UI.setMode(HOST_MODE, { windows = {} })
            if I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
        end)
        if not ok then
            applyError = 'Interface host failed: ' .. tostring(err)
            if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
            return false
        end
        hostActivated = true
        hostGraceFrames = 0
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Interface host requested after chargen') end end
        return false
    end

    hostGraceFrames = hostGraceFrames + 1
    local mode = I.UI.getMode and I.UI.getMode() or nil
    if mode == HOST_MODE then return true end

    -- setMode propagation was observed to take several frames in v0.28c. Do
    -- not emit a false error on the same frame. Once the editor is active,
    -- Escape is treated as an attempted bypass and the empty Interface host is
    -- restored automatically.
    if hostGraceFrames < 30 then return false end
    local ok, err = pcall(function()
        I.UI.setMode(HOST_MODE, { windows = {} })
        if I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
    end)
    hostGraceFrames = 0
    if not ok then
        applyError = 'Interface host restore failed: ' .. tostring(err)
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
    else
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Interface host restored') end end
    end
    return false
end

local function makeText(text, width, height, header, align)
    return {
        type = ui.TYPE.Text,
        template = header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props = {
            text = tostring(text or ''),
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

local function makeButton(label, onClick, width, height)
    local text = tostring(label)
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
                if onClick and not awaitingBirthSign then onClick() end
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

local function makeChoiceButton(label, onClick, width, height, selected)
    local w, h = width or 120, height or 30
    local titleColor = selected and itemPicker.selectedTextColor or nil
    local children = {
        {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textHeader,
            props = {
                position = util.vector2(0, 0),
                size = util.vector2(w, h),
                autoSize = false,
                text = tostring(label or ''),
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
        props = { autoSize=false, size=util.vector2(w,h), propagateEvents=false },
        events = {
            mouseClick = async:callback(function()
                if onClick and not awaitingBirthSign then onClick() end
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
    classPage = 'specialization'
    applyError = nil
    rebuildUi()
end

local function skillGroups()
    local groups = { combat = {}, magic = {}, stealth = {} }
    for _, def in ipairs(skillModel.activeDefinitions(l10n)) do
        local spec = def.specialization
        if groups[spec] then
            groups[spec][#groups[spec] + 1] = { id = def.id, name = def.name or def.id }
        end
    end
    for _, spec in ipairs(SPECIALIZATIONS) do
        table.sort(groups[spec.id], function(a, b) return tostring(a.name) < tostring(b.name) end)
    end
    return groups
end

local CLASS_SKILL_COLUMN_WIDTH = 266
local CLASS_SELECTION_BODY_HEIGHT = 350
local CLASS_PAGE_WIDTH = 900
local CLASS_PAGE_ORDER = { 'specialization', 'favored', 'skills' }

local function skillColumn(spec, skills)
    local content = { makeText(l10n(spec.l10n), CLASS_SKILL_COLUMN_WIDTH-16, 28, true, ui.ALIGNMENT.Center) }
    for _, skill in ipairs(skills) do
        local isMajor = draftMajor[skill.id] == true
        local isMinor = draftMinor[skill.id] == true
        local selected = isMajor or isMinor
        local role = isMajor and l10n('ClassProfileMajorShort')
            or (isMinor and l10n('ClassProfileMinorShort') or '')
        content[#content + 1] = makeRow({
            makeChoiceButton(skill.name, function() toggleSkill(skill.id) end, 194, 26, selected),
            makeText(role, 48, 26, false, ui.ALIGNMENT.Center),
        }, 3, false)
    end
    return flatPanel({
        {
            type = ui.TYPE.Flex,
            props = { horizontal=false, gap=2, arrange=ui.ALIGNMENT.Start },
            content = ui.content(content),
        },
    }, CLASS_SKILL_COLUMN_WIDTH, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=8,right=8,top=5,bottom=5} })
end

local function setClassPage(page)
    classPage = page
    applyError = nil
    rebuildUi()
end

local function classPageLabel(page)
    if page == 'favored' then return l10n('ChargenFavoredSidebarTitle') end
    if page == 'skills' then return l10n('ClassProfileSkillsTab') end
    return l10n('ClassProfileSpecialization')
end

local function classPageNav(width)
    local index = 1
    for i, page in ipairs(CLASS_PAGE_ORDER) do
        if page == classPage then index = i; break end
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
        makeText(classPageLabel(classPage), labelWidth, 30, true, ui.ALIGNMENT.Center),
        makeButton('>', function() step(1) end, 50, 30),
    }, 10)
end

local function specializationPage(width)
    local rows = {
        makeText(l10n('ClassProfileSpecialization'), width-30, 28, true, ui.ALIGNMENT.Center),
        makeText(l10n('ClassProfileSpecializationHint'), width-40, 24, false, ui.ALIGNMENT.Center),
    }
    for _, spec in ipairs(SPECIALIZATIONS) do
        local id = spec.id
        rows[#rows + 1] = makeChoiceButton(
            l10n(spec.l10n),
            function() draftSpecialization = id; applyError = nil; rebuildUi() end,
            420, 42, draftSpecialization == id
        )
    end
    return flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=8,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content(rows),
    }}, width, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=12,right=12,top=12,bottom=12} })
end

local function favoredPage(width)
    local left, right = {}, {}
    for index, attribute in ipairs(ATTRIBUTES) do
        local id = attribute.id
        local button = makeChoiceButton(
            l10n(attribute.l10n),
            function() selectFavored(id) end,
            300, 36, draftFavored[id] == true
        )
        if index <= 4 then left[#left + 1] = button else right[#right + 1] = button end
    end
    local function attrColumn(items)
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
            makeText(l10n('ChargenFavoredSidebarTitle'), width-30, 28, true, ui.ALIGNMENT.Center),
            makeText(string.format(l10n('ChargenFavoredSidebarHint'), FAVORED_COUNT, balance.chargen.favoredAttributeBonus), width-40, 24, false, ui.ALIGNMENT.Center),
            makeRow({ attrColumn(left), attrColumn(right) }, 18),
        }),
    }}, width, CLASS_SELECTION_BODY_HEIGHT, { alpha=0.11, padding={left=12,right=12,top=12,bottom=12} })
end

local function skillsPage(width, groups)
    return flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=5,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            makeText(l10n('ClassProfileSkillHint'), width-40, 28, false, ui.ALIGNMENT.Center),
            makeRow({
                skillColumn(SPECIALIZATIONS[1], groups.combat),
                skillColumn(SPECIALIZATIONS[2], groups.magic),
                skillColumn(SPECIALIZATIONS[3], groups.stealth),
            }, 8),
        }),
    }}, width, CLASS_SELECTION_BODY_HEIGHT + 42, { alpha=0.0, padding={left=4,right=4,top=0,bottom=0} })
end

local function classLayout(screen)
    local groups = skillGroups()
    local panelWidth = math.min(tonumber(CHARGEN_UI.classWidth) or 1120, screen.x - 40)
    local panelHeight = math.min(tonumber(CHARGEN_UI.classHeight) or 820, screen.y - 40)
    local innerWidth = panelWidth - 36
    local pageWidth = math.min(CLASS_PAGE_WIDTH, innerWidth - 20)

    local counts = string.format(
        l10n('ChargenClassCounts'),
        countSet(draftMajor), MAJOR_COUNT,
        countSet(draftMinor), MINOR_COUNT,
        countSet(draftFavored), FAVORED_COUNT
    )
    local nextLabel = canContinueClass() and l10n('ChargenContinue')
        or string.format(l10n('ChargenClassIncomplete'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT)

    local classNameBlock = flatPanel({
        {
            type=ui.TYPE.Flex,
            props={horizontal=false,gap=1,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
            content=ui.content({
                makeText(l10n('ChargenNativeClassName'), innerWidth-30, 20, true, ui.ALIGNMENT.Center),
                makeText(normalizedClassName(), math.min(620, innerWidth-60), 26, true, ui.ALIGNMENT.Center),
                makeText(l10n('ChargenNativeClassNameHint'), innerWidth-50, 20, false, ui.ALIGNMENT.Center),
            }),
        },
    }, innerWidth, 76)

    local pageContent
    if classPage == 'favored' then
        pageContent = favoredPage(pageWidth)
    elseif classPage == 'skills' then
        pageContent = skillsPage(pageWidth, groups)
    else
        classPage = 'specialization'
        pageContent = specializationPage(pageWidth)
    end

    local editorBlock = flatPanel({{
        type=ui.TYPE.Flex,
        props={horizontal=false,gap=6,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
        content=ui.content({
            classPageNav(pageWidth),
            makeText(counts, innerWidth-30, 24, true, ui.ALIGNMENT.Center),
            pageContent,
        }),
    }}, innerWidth, 470)

    local errorLine = makeText(applyError or '', innerWidth, 26, true, ui.ALIGNMENT.Center)
    local footer = makeRow({
        makeButton(l10n('ClassProfileReset'), resetClassDraft, 190, 34),
        makeButton(nextLabel, function()
            if not canContinueClass() then return end
            stage = 'birthsign'; applyError = nil; rebuildUi()
            if DEBUG_CHARGEN_DETAILS then
                if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] Class draft complete | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                    table.concat(setToArray(draftMajor), ', '), table.concat(setToArray(draftMinor), ', '),
                    table.concat(setToArray(draftFavored), ', '), tostring(draftSpecialization))) end
            end
        end, 380, 34),
    }, 12)

    local content = {
        makeText(l10n('ChargenEditorTitle'), innerWidth, 30, true, ui.ALIGNMENT.Center),
        makeText(string.format(l10n('ChargenClassDescription'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT), innerWidth, 30, false, ui.ALIGNMENT.Center),
        classNameBlock,
        editorBlock,
        errorLine,
        footer,
    }

    return {
        layer = LAYER,
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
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
    }
end

local function birthSignRecords()
    local out = {}
    for _, record in pairs(types.Player.birthSigns.records) do
        out[#out + 1] = record
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end

local function textureForIcon(path)
    path = tostring(path or '')
    if path == '' then return BACKDROP_TEXTURE end
    if iconTextureCache[path] then return iconTextureCache[path] end
    local ok, resource = pcall(ui.texture, { path = path })
    if not ok then return BACKDROP_TEXTURE end
    iconTextureCache[path] = resource
    return resource
end

local function numberText(value)
    value = tonumber(value) or 0
    if math.abs(value - math.floor(value + 0.5)) < 0.001 then return tostring(math.floor(value + 0.5)) end
    return string.format('%.1f', value)
end

local function attributeLabel(id)
    for _, attribute in ipairs(ATTRIBUTES) do
        if attribute.id == id then return l10n(attribute.l10n) end
    end
    return tostring(id or '')
end

local function skillLabel(id)
    return skillModel.displayName(id, l10n)
end

local function rangeLabel(value)
    if value == core.magic.RANGE.Self then return l10n('ChargenEffectRangeSelf') end
    if value == core.magic.RANGE.Touch then return l10n('ChargenEffectRangeTouch') end
    if value == core.magic.RANGE.Target then return l10n('ChargenEffectRangeTarget') end
    return tostring(value or '')
end

local function spellTypeLabel(value)
    if value == core.magic.SPELL_TYPE.Ability then return l10n('ChargenSpellTypeAbility') end
    if value == core.magic.SPELL_TYPE.Power then return l10n('ChargenSpellTypePower') end
    if value == core.magic.SPELL_TYPE.Spell then return l10n('ChargenSpellTypeSpell') end
    return l10n('ChargenSpellTypeOther')
end

local function effectParameterText(effectWithParams)
    local effect = effectWithParams and (effectWithParams.effect or core.magic.effects.records[effectWithParams.id]) or nil
    if not effect then return '' end
    local parts = {}
    if effect.hasMagnitude then
        local minv = tonumber(effectWithParams.magnitudeMin) or 0
        local maxv = tonumber(effectWithParams.magnitudeMax) or minv
        if math.abs(minv - maxv) < 0.001 then
            parts[#parts + 1] = l10n('ChargenEffectMagnitude') .. ': ' .. numberText(minv)
        else
            parts[#parts + 1] = l10n('ChargenEffectMagnitude') .. ': ' .. numberText(minv) .. '-' .. numberText(maxv)
        end
    end
    if effect.hasDuration and (tonumber(effectWithParams.duration) or 0) > 0 then
        parts[#parts + 1] = l10n('ChargenEffectDuration') .. ': ' .. numberText(effectWithParams.duration) .. ' ' .. l10n('ChargenEffectSeconds')
    end
    parts[#parts + 1] = l10n('ChargenEffectRange') .. ': ' .. rangeLabel(effectWithParams.range)
    if (tonumber(effectWithParams.area) or 0) > 0 then
        parts[#parts + 1] = l10n('ChargenEffectArea') .. ': ' .. numberText(effectWithParams.area)
    end
    if effectWithParams.affectedAttribute then
        parts[#parts + 1] = l10n('ChargenEffectAttribute') .. ': ' .. attributeLabel(effectWithParams.affectedAttribute)
    end
    if effectWithParams.affectedSkill then
        parts[#parts + 1] = l10n('ChargenEffectSkill') .. ': ' .. skillLabel(effectWithParams.affectedSkill)
    end
    return table.concat(parts, '   ')
end

local function tooltipPosition(mousePos, width, height)
    local screen = ui.screenSize()
    local x = (mousePos and mousePos.x or screen.x * 0.5) + 18
    local y = (mousePos and mousePos.y or screen.y * 0.5) + 18
    if x + width > screen.x - 8 then x = math.max(8, (mousePos and mousePos.x or screen.x) - width - 18) end
    if y + height > screen.y - 8 then y = math.max(8, screen.y - height - 8) end
    return util.vector2(x, y)
end

local function showEffectTooltip(effectWithParams, mousePos)
    local effect = effectWithParams and (effectWithParams.effect or core.magic.effects.records[effectWithParams.id]) or nil
    if not effect then return end
    local key = table.concat({ tostring(effect.id), tostring(effectWithParams.index or ''), tostring(effectWithParams.magnitudeMin or ''), tostring(effectWithParams.magnitudeMax or ''), tostring(effectWithParams.duration or ''), tostring(effectWithParams.range or '') }, '|')
    local width, height = 430, 250
    local pos = tooltipPosition(mousePos, width, height)
    if effectTooltipElement and effectTooltipKey == key then
        effectTooltipElement.layout.props.position = pos
        effectTooltipElement:update()
        return
    end
    hideEffectTooltip()
    effectTooltipKey = key

    local school = effect.school and core.stats.Skill.records[effect.school] or nil
    local schoolName = school and tostring(school.name or school.id) or l10n('StatsUnknown')
    local icon = textureForIcon(effect.icon)
    local info = {
        makeText(tostring(effect.name or effect.id), 315, 30, true, ui.ALIGNMENT.Start),
        makeText(l10n('ChargenEffectSchool') .. ': ' .. schoolName, 315, 24, false, ui.ALIGNMENT.Start),
        makeText(effectParameterText(effectWithParams), 315, 55, false, ui.ALIGNMENT.Start),
    }
    local layout = {
        layer = LAYER,
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
        props = { position = pos, size = util.vector2(width, height), propagateEvents = false },
        content = ui.content({{
            type = ui.TYPE.Container,
            template = I.MWUI.templates.padding,
            props = { size = util.vector2(width - 10, height - 10) },
            content = ui.content({{
                type = ui.TYPE.Flex,
                props = { horizontal = false, gap = 8, arrange = ui.ALIGNMENT.Start },
                content = ui.content({
                    makeRow({
                        { type = ui.TYPE.Image, props = { size = util.vector2(CHARGEN_TOOLTIP_ICON_SIZE, CHARGEN_TOOLTIP_ICON_SIZE), resource = icon } },
                        { type = ui.TYPE.Flex, props = { horizontal = false, gap = 2 }, content = ui.content(info) },
                    }, 10, false),
                    makeText(tostring(effect.description or ''), width - 30, 120, false, ui.ALIGNMENT.Start),
                }),
            }}),
        }}),
    }
    local ok, created = pcall(function() return ui.create(layout, { noWarnUnused = true }) end)
    if ok then effectTooltipElement = created else effectTooltipKey = nil end
end

local function effectIcon(effectWithParams)
    local effect = effectWithParams and (effectWithParams.effect or core.magic.effects.records[effectWithParams.id]) or nil
    local icon = effect and textureForIcon(effect.icon) or BACKDROP_TEXTURE
    local outer = CHARGEN_EFFECT_ICON_SIZE + 6
    return {
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=0.12, padding=0 },
        props = { size = util.vector2(outer, outer), propagateEvents = false },
        events = {
            mouseMove = async:callback(function(event)
                showEffectTooltip(effectWithParams, event and event.position)
                return false
            end),
            focusLoss = async:callback(function()
                hideEffectTooltip()
                return false
            end),
        },
        content = ui.content({{
            type = ui.TYPE.Image,
            props = { position = util.vector2(3, 3), size = util.vector2(CHARGEN_EFFECT_ICON_SIZE, CHARGEN_EFFECT_ICON_SIZE), resource = icon, propagateEvents = true },
        }}),
    }
end

local function spellAbilityRows(record)
    local rows = {}
    if record then
        for _, spellId in ipairs(record.spells or {}) do
            local spell = core.magic.spells.records[tostring(spellId)]
            if spell then
                local icons = {}
                for _, effectWithParams in ipairs(spell.effects or {}) do
                    icons[#icons + 1] = effectIcon(effectWithParams)
                end
                if #icons == 0 then icons[#icons + 1] = makeText('-', 42, 36, false, ui.ALIGNMENT.Center) end
                rows[#rows + 1] = {
                    type = ui.TYPE.Flex,
                    props = { horizontal = false, gap = 3, arrange = ui.ALIGNMENT.Start },
                    content = ui.content({
                        makeText(string.format('%s [%s]', tostring(spell.name or spell.id), spellTypeLabel(spell.type)), 450, 26, true, ui.ALIGNMENT.Start),
                        makeRow(icons, 5, false),
                    }),
                }
            end
        end
    end
    if #rows == 0 then rows[#rows + 1] = makeText(l10n('ChargenBirthsignNoSpells'), 450, 42, false) end
    return rows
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
    if nativeFirstActive or isFinished() then return end
    nativeBeforeSnapshot = select(1, nativeClassSnapshot())
    nativeFirstActive = true
    nativeFirstSeen = false
    nativeTerminalSeen = false
    nativeFirstFrames = 0
    nativeFirstExitFrames = 0
    if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:NativeClass] BEFORE | ' .. nativeSnapshotText(nativeBeforeSnapshot)) end end

    local ok, err = pcall(function()
        I.UI.setMode(NATIVE_CLASS_MENU_MODE)
    end)
    if not ok then
        nativeFirstActive = false
        if requiemDebugEnabled() then print('[Requiem:NativeClass:ERROR] Could not open standard ChargenClass menu: ' .. tostring(err)) end
        core.sendGlobalEvent('Requiem_NativeChargenClassRetry', { reason = tostring(err) })
        return
    end
    if requiemDebugEnabled() then print('[Requiem:NativeClass] Standard class menu opened at Socucius') end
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

    -- For ready classes the selected id may legitimately be identical to the
    -- engine's temporary pre-Socucius class (for example Acrobat). Reaching a
    -- terminal native class mode and closing it is therefore the commit signal;
    -- an id change is NOT required.
    if not nativeTerminalSeen or not hasName then
        retryNativeClassMenu(string.format('terminalSeen=%s hasName=%s', tostring(nativeTerminalSeen), tostring(hasName)))
        return
    end

    nativeFirstActive = false
    nativeClassId = snapshot.id
    nativeClassName = snapshot.name
    draftClassName = snapshot.name
    if requiemDebugEnabled() then print(string.format('[Requiem:NativeClass] COMMITTED at Socucius | Name: %s | ID: %s | vanilla Major: %s | vanilla Minor: %s',
        tostring(snapshot.name), tostring(snapshot.id), table.concat(snapshot.majorSkills or {}, ', '), table.concat(snapshot.minorSkills or {}, ', '))) end
    core.sendGlobalEvent('Requiem_NativeChargenClassCreated', { id = snapshot.id, name = snapshot.name })
end

local function updateNativeFirst()
    if not nativeFirstActive then return false end
    nativeFirstFrames = nativeFirstFrames + 1
    local mode = I.UI.getMode and I.UI.getMode() or nil

    -- Standard class hub can move through several native chargen modes. Going
    -- Back to Race/Name is allowed; keep ownership until a terminal class mode
    -- (Pick/Create/Generate) has actually been visited and then closed.
    if mode == NATIVE_CLASS_MENU_MODE or NATIVE_CLASS_TERMINAL_MODES[mode] or mode == 'ChargenRace' or mode == 'ChargenName' then
        nativeFirstSeen = true
        if NATIVE_CLASS_TERMINAL_MODES[mode] then nativeTerminalSeen = true end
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
    if awaitingBirthSign or not selectedBirthSign or not canContinueClass() then return end
    local interface = levelingInterface()
    if not interface or not interface.setClassProfile then
        applyError = l10n('ChargenApplyError') .. ': leveling interface unavailable'
        rebuildUi(); return
    end

    local major, minor = selectedSkillArrays()
    local favored = setToArray(draftFavored)
    local finalClassName = normalizedClassName()
    local ok, err = interface.setClassProfile(major, minor, draftSpecialization, favored, true, finalClassName)
    if not ok then
        applyError = l10n('ChargenApplyError') .. ': ' .. tostring(err)
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] Final class apply failed: ' .. tostring(err)) end
        rebuildUi(); return
    end

    awaitingBirthSign = true
    applyError = nil
    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] Final class applied | Name: %s | requesting birthsign %s', finalClassName, tostring(selectedBirthSign))) end
    core.sendGlobalEvent('Requiem_ApplyBirthSign', { id = selectedBirthSign })
    rebuildUi()
end

local function birthsignLayout(screen)
    local records = birthSignRecords()
    local selected = selectedBirthRecord()
    local panelWidth = math.min(tonumber(CHARGEN_UI.birthsignWidth) or 1040, screen.x - 40)
    local panelHeight = math.min(tonumber(CHARGEN_UI.birthsignHeight) or 760, screen.y - 40)
    local innerWidth = panelWidth - 36

    local left, right = {}, {}
    for i, record in ipairs(records) do
        local id = record.id
        local button = makeChoiceButton(tostring(record.name), function()
            selectedBirthSign = id; applyError = nil; rebuildUi()
            if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Birthsign selected: ' .. tostring(id)) end end
        end, 220, 30, selectedBirthSign == id)
        if i <= math.ceil(#records / 2) then left[#left + 1] = button else right[#right + 1] = button end
    end

    local detailName = selected and tostring(selected.name) or l10n('ChargenBirthsignChoose')
    local detailDesc = selected and tostring(selected.description or '') or l10n('ChargenBirthsignDescriptionHint')

    -- Keep the right half of the Birthsign window physically stable. Different
    -- signs have different numbers of spell/power rows (for example one sign
    -- may have one ability while another has an ability + a power). If those
    -- rows are appended directly to the outer Flex, the footer visibly shifts.
    -- Reserve a fixed-height spell/effect slot and a fixed status slot instead.
    local abilityRows = spellAbilityRows(selected)
    local abilitySlot = {
        type = ui.TYPE.Container,
        props = { autoSize=false, size=util.vector2(470, 190), propagateEvents=false },
        content = ui.content({{
            type = ui.TYPE.Flex,
            props = { autoSize=false, size=util.vector2(470, 190), horizontal=false, gap=5, arrange=ui.ALIGNMENT.Start, align=ui.ALIGNMENT.Start },
            content = ui.content(abilityRows),
        }}),
    }

    local statusText = ''
    if applyError then
        statusText = applyError
    elseif awaitingBirthSign then
        statusText = l10n('ChargenApplying')
    end
    local statusSlot = makeText(statusText, 470, 42, true, ui.ALIGNMENT.Center)

    local details = {
        makeText(detailName, 470, 34, true, ui.ALIGNMENT.Center),
        makeText(detailDesc, 470, 155, false),
        makeText(l10n('ChargenBirthsignAbilities'), 470, 28, true, ui.ALIGNMENT.Center),
        makeText(l10n('ChargenBirthsignEffectHint'), 470, 28, false, ui.ALIGNMENT.Center),
        abilitySlot,
        statusSlot,
    }

    local signListPanel = flatPanel({
        {
            type=ui.TYPE.Flex,
            props={horizontal=false,gap=8,arrange=ui.ALIGNMENT.Start,align=ui.ALIGNMENT.Center},
            content=ui.content({
                makeText(l10n('ChargenBirthsignChoose'), 454, 28, true, ui.ALIGNMENT.Center),
                {
                    type=ui.TYPE.Flex,
                    props={horizontal=true,gap=6,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Start},
                    content=ui.content({
                        { type=ui.TYPE.Flex, props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start}, content=ui.content(left) },
                        { type=ui.TYPE.Flex, props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start}, content=ui.content(right) },
                    }),
                },
            }),
        },
    }, 476, 570)

    local detailsPanel = flatPanel({
        {
            type=ui.TYPE.Flex,
            props={horizontal=false,gap=8,arrange=ui.ALIGNMENT.Start,align=ui.ALIGNMENT.Center},
            content=ui.content(details),
        },
    }, 500, 570)

    local body = makeRow({ signListPanel, detailsPanel }, 16, false)
    local finishLabel = selected and l10n('ChargenFinish') or l10n('ChargenBirthsignChooseFirst')
    local footer = makeRow({
        makeButton(l10n('ChargenBack'), function() stage = 'class'; classPage = 'skills'; applyError = nil; rebuildUi() end, 200, 36),
        makeButton(finishLabel, finishCreation, 360, 36),
    }, 12)

    local content = {
        makeText(l10n('ChargenBirthsignTitle'), innerWidth, 36, true, ui.ALIGNMENT.Center),
        makeText(l10n('ChargenBirthsignSubtitle'), innerWidth, 30, false, ui.ALIGNMENT.Center),
        body,
        footer,
    }

    return {
        layer = LAYER,
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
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
                props={autoSize=false,size=util.vector2(panelWidth-36,panelHeight-28),horizontal=false,gap=8,arrange=ui.ALIGNMENT.Center,align=ui.ALIGNMENT.Center},
                content=ui.content(content),
            }}),
        }}),
    }
end

local lastLayoutDiagnostic = nil

local function chargenViewportSize()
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
    local panel
    if stage == 'birthsign' then
        panel = birthsignLayout(viewport)
    else
        panel = classLayout(viewport)
    end

    local panelSize = panel.props and panel.props.size or util.vector2(0, 0)
    local diagnostic = string.format('%s|%.0fx%.0f|%.0fx%.0f|%.0fx%.0f',
        tostring(stage), rawScreen.x, rawScreen.y, viewport.x, viewport.y, panelSize.x, panelSize.y)
    if diagnostic ~= lastLayoutDiagnostic then
        lastLayoutDiagnostic = diagnostic
        if requiemDebugEnabled() then print(string.format('[Requiem:ChargenLayout] stage=%s | screen %.0fx%.0f | layer %.0fx%.0f | panel %.0fx%.0f | host=Widget',
            tostring(stage), rawScreen.x, rawScreen.y, viewport.x, viewport.y, panelSize.x, panelSize.y)) end
    end

    return {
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
        content = ui.content({
            { type = ui.TYPE.Image, props = { size = viewport, resource = BACKDROP_TEXTURE, color = util.color.rgb(0.025, 0.025, 0.025), alpha = 0.98 } },
            panel,
        }),
    }
end

rebuildUi = function()
    if rebuilding or completed or not flowStarted then return end
    rebuilding = true
    destroyUi()
    local ok, result = pcall(function()
        return ui.create(buildLayout(), { noWarnUnused = true })
    end)
    if ok then
        element = result
    else
        applyError = 'UI create failed: ' .. tostring(result)
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] ' .. applyError) end
    end
    rebuilding = false
end

local function startFlow()
    if flowStarted or completed then return end
    flowStarted = true
    stage = 'class'
    classPage = 'specialization'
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
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor:WARN] Native class name unavailable after chargen; using fallback name') end
    end
    selectedBirthSign = nil
    awaitingBirthSign = false
    applyError = nil
    if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] Starting post-chargen Requiem mechanics editor | Native class: %s (%s) | Major %d | Minor %d | Favored %d',
        normalizedClassName(), tostring(nativeClassId or '<unknown>'), MAJOR_COUNT, MINOR_COUNT, FAVORED_COUNT)) end
end

local function onInit()
    if isFinished() then
        -- Existing characters and old v0.28c test saves must not be forced
        -- through a new chargen editor merely because the mod was updated.
        completed = true
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Chargen already finished at init; editor suppressed for existing save') end end
    else
        sawUnfinished = true
        if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Armed on unfinished chargen') end end
    end
end

local function onUpdate()
    ensureLayer()
    if updateNativeFirst() then return end
    if completed then return end

    if not flowStarted then
        local finished = isFinished()
        if not finished then sawUnfinished = true; return end
        if not sawUnfinished then return end
        if not transitionLogged then
            transitionLogged = true
            if DEBUG_CHARGEN_DETAILS then if requiemDebugEnabled() then print('[Requiem:ChargenEditor] isCharGenFinished() changed false -> true') end end
        end
        startFlow()
    end

    if not activateHost() then return end
    if not ensureLayer() then return end
    if not element then rebuildUi() end
end

local function onSave()
    local major, minor = selectedSkillArrays()
    return {
        sawUnfinished = sawUnfinished,
        flowStarted = flowStarted,
        completed = completed,
        stage = stage,
        major = major,
        minor = minor,
        skillOrder = copyArray(draftSkillOrder),
        favored = setToArray(draftFavored),
        specialization = draftSpecialization,
        className = draftClassName,
        nativeClassId = nativeClassId,
        nativeClassName = nativeClassName,
        birthsign = selectedBirthSign,
        awaitingBirthSign = false,
    }
end

local function onLoad(data)
    if type(data) ~= 'table' then return end
    sawUnfinished = data.sawUnfinished == true
    flowStarted = data.flowStarted == true
    completed = data.completed == true
    stage = data.stage == 'birthsign' and 'birthsign' or 'class'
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
    awaitingBirthSign = false
    nativeFirstActive = false
    nativeFirstSeen = false
    nativeTerminalSeen = false
    nativeFirstFrames = 0
    nativeFirstExitFrames = 0
    nativeBeforeSnapshot = nil
    applyError = nil
    if flowStarted and not completed then
        hostActivated = false
        if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Resuming unfinished post-chargen editor from save') end
    end
end

return {
    engineHandlers = {
        onInit = onInit,
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
    eventHandlers = {
        Requiem_OpenNativeChargenClassMenu = function()
            if isFinished() then
                if requiemDebugEnabled() then print('[Requiem:NativeClass:WARN] Ignoring Socucius native-class request after chargen finished') end
                return
            end
            requestNativeClassMenu()
        end,
        -- Compatibility alias for saves/scripts from v0.32-v0.33.
        Requiem_OpenNativeChargenClassCreate = function()
            if not isFinished() then requestNativeClassMenu() end
        end,
        Requiem_BirthSignApplied = function(data)
            if not awaitingBirthSign then return end
            awaitingBirthSign = false
            if not data or data.ok ~= true then
                applyError = l10n('ChargenApplyError') .. ': ' .. tostring(data and data.reason or 'birthsign apply failed')
                if requiemDebugEnabled() then print('[Requiem:ChargenEditor:ERROR] Birthsign apply rejected: ' .. tostring(data and data.reason)) end
                rebuildUi()
                return
            end

            flowStarted = false
            completed = true
            if requiemDebugEnabled() then print(string.format('[Requiem:ChargenEditor] COMPLETE | Class: %s | NativeClassId: %s | Birthsign: %s | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
                normalizedClassName(), tostring(nativeClassId or '<unknown>'), tostring(data.id), table.concat(setToArray(draftMajor), ', '),
                table.concat(setToArray(draftMinor), ', '), table.concat(setToArray(draftFavored), ', '), tostring(draftSpecialization))) end

            -- Leave the empty Interface host explicitly. v0.34 only destroyed
            -- our widgets and cleared hostActivated, which left OpenMW in
            -- Interface mode (visible cursor + blocked movement) until Esc.
            restoreHost()
            if requiemDebugEnabled() then print('[Requiem:ChargenEditor] Gameplay UI mode restored after editor') end

            local starterGranted = 0
            local perks = I.RequiemPerks
            if perks and type(perks.grantStartingPerkPoints) == 'function' then
                local ok, granted = pcall(perks.grantStartingPerkPoints)
                if ok then starterGranted = tonumber(granted) or 0 end
                if not ok then
                    if requiemDebugEnabled() then print('[Requiem:ChargenEditor:WARN] Starter perk grant failed: ' .. tostring(granted)) end
                end
            end

            if starterGranted > 0 then
                ui.showMessage(l10n('ChargenCompleteWithPerks', { count = starterGranted }))
            else
                ui.showMessage(l10n('ChargenComplete'))
            end
        end,
    },
}
