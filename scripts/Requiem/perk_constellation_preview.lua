-- Owned Requiem perk window: catalogue and permanent purchases use RequiemPerks.
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local types = require('openmw.types')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')
local model = require('scripts.Requiem.perk_constellation_model')
local textLayout = require('scripts.Requiem.perk_text_layout')
local geometry = require('scripts.Requiem.perk_constellation_geometry')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local characterModel = require('scripts.Requiem.perk_character_model')
local attributePresentation = require('scripts.Requiem.character_attribute_presentation')
local characterSheetView = require('scripts.Requiem.perk_character_sheet')
local actionHints = require('scripts.Requiem.loadout_action_hints')
local meterStyle = require('scripts.Requiem.resource_meter')
local cfg = ((balance.perks or {}).constellationPreview or {})
local L = core.l10n('Requiem')
local v2 = util.vector2
local M = {}
local element, selected, snapshot, ownsMode
local overview, detailElement, detailKey, page, pageOrigin, transition, flight
local treeId, treePicker, actionFailed = nil, true, false
local overviewSelected
local clock, pulseTick, zoom = 0, 0, 1
local screenX, screenY, pulses = 0, 0, {}
local pointerX, cardLeft = nil, 0
local textures, lineTextures = {}, {}
local rewardState, rewardSignature, rewardFailed, characterWidgets
local rewardMessageElement, rewardMessageKey
local uiGeneration, hoveredAttribute = 0, nil
local attributeTooltipRevision,pendingAttributeTooltipLeave=0,false
local draftAttributes, draftResources = {}, {}
local statusElapsed, displayedPoints = 0, nil
local tutorialText
local skillWidgets = {}
local characterSheet
local escapeConsumed = false
local escapeReturnsToPerks, escapeObservedHeld = false, false
local rebuild, close, changeTree, navigate, learnSelected
local hints=actionHints.newMenu(function()
    return element~=nil and ownsMode==true and I.UI and I.UI.getMode()=='Interface' or false
end,{singleRow=true})
local gold = util.color.rgb(.87, .74, .49)
local ivory = util.color.rgb(.88, .91, .97)
local muted = util.color.rgb(.48, .54, .66)
local red = util.color.rgb(.87, .48, .43)
local black = util.color.rgb(.015, .022, .04)
local white = util.color.rgb(1, 1, 1)
local function tex(name)
    if not textures[name] then
        textures[name] = ui.texture { path = name == 'white' and 'white' or 'textures/Requiem/ui/perks/' .. name .. '.png' }
    end
    return textures[name]
end
local function image(resource, x, y, w, h, color, alpha)
    return { type=ui.TYPE.Image, props={position=v2(x,y),size=v2(w,h),
        resource=resource,color=color or white,alpha=alpha or 1,propagateEvents=true} }
end
local function meterParts(width,s,prefix)
    -- Design-space skin; both level and skill meters scale with the menu.
    local children=meterStyle.content{prefix=prefix,width=width,height=18,filled=width,
        color=util.color.hex('dbbd84'),light=util.color.hex('f0e6ce')}
    local parts={}
    for _,part in ipairs(children)do
        local key=part.name:sub(#prefix+1):lower()
        parts[key]=part
        part.name=prefix..key
        part.props.position=v2(part.props.position.x*s,part.props.position.y*s)
        part.props.size=v2(part.props.size.x*s,part.props.size.y*s)
    end
    return children,parts
end
local function label(text,x,y,w,h,size,color,center)
    local result=textLayout.paragraph{text=text,x=x,y=y,width=w,height=h,
        textSize=size,color=color or ivory,center=center}
    result.props.textAlignV=ui.ALIGNMENT.Center
    return result
end
local function colorFor(node)
    if node.id:find('fire',1,true) or node.id:find('pyromancy',1,true) or node.id:find('cremation',1,true) then
        return util.color.rgb(1,.57,.31)
    elseif node.id:find('frost',1,true) or node.id:find('cryomancy',1,true) or node.id:find('deep_freeze',1,true) then
        return util.color.rgb(.47,.82,1)
    elseif node.id:find('lightning',1,true) or node.id:find('electro',1,true) then
        return util.color.rgb(.76,.64,1)
    end
    return gold
end
local function byId(id)
    for _,node in ipairs(snapshot and snapshot.nodes or {}) do if node.id==id then return node end end
end
local function firstPerk(tree)
    -- Prerequisite links rise from the entry perk; catalogue ID order does not.
    local first
    for _,node in ipairs(tree.nodes) do
        if not first or node.y>first.y
            or node.y==first.y and (node.x<first.x or node.x==first.x and node.id<first.id) then
            first=node
        end
    end
    return first and first.id
end
local attributes={
    {'strength','AttributeStrength'},{'intelligence','AttributeIntelligence'},
    {'willpower','AttributeWillpower'},{'agility','AttributeAgility'},
    {'speed','AttributeSpeed'},{'endurance','AttributeEndurance'},
    {'personality','AttributePersonality'},
}
local resources={{'health','ResourceHealth','maxHealthBase',util.color.rgb(.82,.35,.32)},
    {'fatigue','ResourceFatigue','maxFatigueBase',util.color.rgb(.40,.72,.48)},
    {'magicka','ResourceMagicka','maxMagickaBase',util.color.rgb(.40,.58,.90)}}
local function levelState()
    local owner=I.RequiemLeveling
    if not owner or not owner.getState then return nil end
    return owner.getState()
end
local function pending(state)
    return state and (tonumber(state.pendingAttributePoints) or 0)+(tonumber(state.pendingResourceChoices) or 0)>0
end
local function rewardKey(state)
    return pending(state) and table.concat({state.characterLevel,state.pendingAttributePoints,state.pendingResourceChoices},':') or nil
end
local function sum(values)local n=0;for _,v in pairs(values)do n=n+v end;return n end
local function resetRewardDraft(state)
    rewardState=pending(state) and state or nil;rewardSignature=rewardKey(state)
    draftAttributes={};draftResources={};rewardFailed=false
end
local function toggleAttribute(id)
    if not element or not rewardState or I.UI.getMode()~='Interface' then return end
    if draftAttributes[id] then draftAttributes[id]=nil
    elseif sum(draftAttributes)<rewardState.pendingAttributePoints then draftAttributes[id]=1
    else return end
    rewardFailed=false;rebuild()
end
local function confirmRewards()
    if not element or not rewardState or I.UI.getMode()~='Interface' then return end
    local owner=I.RequiemLeveling
    local ok,applied=pcall(owner.applyLevelRewards,draftAttributes,draftResources,rewardState.characterLevel)
    if not ok or applied~=true then
        resetRewardDraft(levelState());rewardFailed=true;rebuild();return
    end
    resetRewardDraft(levelState())
    treePicker=true;treeId=nil;snapshot=nil;selected=nil;transition=nil;overviewSelected=nil
    overview=model.overview(I.RequiemPerks,I.RequiemPerks)
    rebuild()
end
local function status(node)
    return L(node.owned and 'ConstellationOwned' or node.available and 'ConstellationAvailable' or 'ConstellationLocked')
end
local function addLine(content,a,b,color,alpha)
    local dx,dy=b.x-a.x,b.y-a.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<1 then return end
    local angle=math.floor(math.deg(math.atan2(dy,dx))+.5)%180
    if not lineTextures[angle] then
        lineTextures[angle]=ui.texture{path='textures/Requiem/ui/perks/links.png',
            offset=v2((angle%16)*128,math.floor(angle/16)*128),size=v2(128,128)}
    end
    content[#content+1]=image(lineTextures[angle],(a.x+b.x-distance)/2,(a.y+b.y-distance)/2,distance,distance,color,alpha)
end
local treeSkills={smithing='armorer',enchanting='enchant'}
local function skillValue(id)
    local skill=treeSkills[id] or id
    local function number(value)
        value=tonumber(value)
        if value and value==value and value>=0 and value<math.huge then return math.floor(value) end
    end
    local leveling=I.RequiemLeveling
    if leveling and type(leveling.getSkillBase)=='function' then
        local ok,value=pcall(leveling.getSkillBase,skill)
        if ok and number(value) then return tostring(number(value)) end
    end
    -- Native skills have an NPC getter; virtual Requiem skills must come from
    -- their owner, never be guessed from retired vanilla skill values.
    local skills=types.NPC and types.NPC.stats and types.NPC.stats.skills
    local getter=skills and skills[skill]
    if type(getter)=='function' then
        local ok,stat=pcall(getter,self)
        local value=ok and stat and number(stat.base)
        if value then return tostring(value) end
    end
    return '—'
end
local function skillCaption(value,detailed)
    return detailed and L('ConstellationSkill',{value=value}) or value
end
local function skillLabel(id,x,y,w,h,size,detailed)
    local value=skillValue(id)
    local result=label(skillCaption(value,detailed),x,y,w,h,size,detailed and muted or gold,not detailed)
    result.name='perkSkillValue.'..id
    local entry={id=id,layout=result,detailed=detailed,value=value}
    skillWidgets[#skillWidgets+1]=entry
    return result,entry
end
local function skillProgressState(entry)
    local cap=tonumber((balance.leveling or {}).skillCap)
    local base=tonumber(entry.value)
    if cap and base and base>=cap then return 1,L('ConstellationSkillMaximum') end
    local owner=I.RequiemLeveling
    local ok,state=false,nil
    if owner and type(owner.getSkillProgress)=='function' then
        ok,state=pcall(owner.getSkillProgress,treeSkills[entry.id] or entry.id)
    end
    local function finite(value)
        value=tonumber(value)
        if value and value==value and value>-math.huge and value<math.huge then return value end
    end
    if ok and type(state)=='table' then
        local fraction=finite(state.progress)
        local current,required=finite(state.skillXp),finite(state.skillXpRequired)
        if fraction and current and current>=0 and required and required>0 then
            return math.max(0,math.min(1,fraction)),''
        end
    end
    return nil,L('ConstellationSkillProgressUnavailable')
end
local function refreshSkillProgress(entry)
    local progress=entry.progress
    if not progress then return end
    local fraction,caption=skillProgressState(entry)
    local filled=progress.width*(fraction or 0)
    progress.fill.props.size=v2(filled,progress.height)
    progress.highlight.props.size=v2(filled,progress.highlight.props.size.y)
    progress.fill.props.visible=filled>0
    progress.highlight.props.visible=filled>0
    progress.meter.props.alpha=fraction and 1 or .4
    if progress.caption then progress.caption.props.text=caption end
end
local function skillProgress(entry,x,y,w,s,detailed)
    local compact=detailed and 1 or .75
    local height=18*s*compact
    local width=detailed and 355*s or w*compact
    local barY=detailed and 29*s or 0
    local skin,parts=meterParts(width/(s*compact),s*compact,'perkSkillProgress.'..entry.id..'.')
    for key,part in pairs(parts)do
        part.name='perkSkillProgress'..key:sub(1,1):upper()..key:sub(2)..'.'..entry.id
    end
    local meter={type=ui.TYPE.Widget,name='perkSkillProgressMeter.'..entry.id,
        props={position=v2(detailed and 0 or (w-width)/2,barY),size=v2(width,height),propagateEvents=true},content=ui.content(skin)}
    local children={meter}
    local caption
    if detailed then
        caption=label('',265*s,0,w-265*s,28*s,14*s,muted)
        caption.name='perkSkillProgressText.'..entry.id
        children[#children+1]=caption
    end
    entry.progress={meter=meter,fill=parts.fill,highlight=parts.highlight,caption=caption,
        width=parts.fill.props.size.x,height=parts.fill.props.size.y}
    refreshSkillProgress(entry)
    return {type=ui.TYPE.Widget,name='perkSkillProgress.'..entry.id,
        props={position=v2(x,y),size=v2(w,barY+height),propagateEvents=true},content=ui.content(children)}
end
local function refreshSkills()
    for _,entry in ipairs(skillWidgets) do
        entry.value=skillValue(entry.id)
        entry.layout.props.text=skillCaption(entry.value,entry.detailed)
        refreshSkillProgress(entry)
    end
end
characterSheet=characterSheetView.new{
    snapshot=function(page)
        return characterModel.snapshot{state=levelState(),interfaces=I,actor=self,types=types,l10n=L,page=page,getGMST=core.getGMST}
    end,
    allowed=function()
        return element and ownsMode and treePicker and not rewardState and not transition and I.UI.getMode()=='Interface'
    end,
    changed=function() rebuild() end,
    failed=function(err)
        close();print('[Requiem:PerkPreview] CHARACTER FAILED | '..tostring(err))
    end,
}
local function viewportSize()
    -- MyGUI layouts and pointer events use layer coordinates. screenSize()
    -- reports backing pixels on Retina and can be twice this logical size.
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer=index and ui.layers[index]
    if layer and layer.size and layer.size.x>0 and layer.size.y>0 then return layer.size end
    return ui.screenSize()
end
local function clearDocument()
    if detailElement then detailElement:destroy();detailElement=nil end
    detailKey=nil
end
local function clearRewardMessage()
    if rewardMessageElement then rewardMessageElement:destroy();rewardMessageElement=nil end
    rewardMessageKey=nil
end
local function clearAttributeTooltip()
    if hoveredAttribute then itemPicker.hideTooltip();hoveredAttribute=nil end
    pendingAttributeTooltipLeave=false;attributeTooltipRevision=attributeTooltipRevision+1
end
local function attributeRewardDescription(id,key,increase)
    local owner=I.RequiemDerivedAttributes
    local breakdown
    if owner and owner.getBreakdown then
        local ok,result=pcall(owner.getBreakdown)
        if ok then breakdown=result end
    end
    local stat=types.Actor.stats.attributes[id](self)
    local value=attributePresentation.value(id,breakdown,stat)
    -- Native Speed includes the hidden movement adapter; only its source value
    -- belongs in a benefit preview when the broad attribute snapshot is absent.
    if id=='speed' and not (breakdown and breakdown.speed) then
        local movement=I.RequiemMovement
        if movement and movement.getSourceSpeed then
            local ok,source=pcall(movement.getSourceSpeed)
            value=ok and source or nil
        else value=nil end
    end
    local contribution=attributePresentation.previewContribution(id,value,increase,L,stat and stat.base)
    if id=='personality' and breakdown and breakdown.personality
        and breakdown.personality.dispositionBonus==nil then
        contribution=attributePresentation.contribution(id,breakdown,L)
    end
    return L(key..'DescriptionRequiem')..'\n\n'..contribution
end
local function rewardMessage(s)
    -- Match native LevelupDialog: level-specific INI text, then its default.
    -- getGMST also exposes OpenMW fallback settings without changing them.
    local function setting(key)
        local ok,value=pcall(core.getGMST,key)
        return ok and type(value)=='string' and value:match('%S') and value or nil
    end
    local level=rewardState.characterLevel
    local message=setting('Level_Up_Level'..tostring(level)) or setting('Level_Up_Default')
        or L('PerkLevelReflectionFallback')
    local key=tostring(level)..'\0'..tostring(s)..'\0'..message
    if key~=rewardMessageKey then
        clearRewardMessage()
        local spec=textLayout.document({{text=message,color=ivory}},
            {name='levelRewardMessage',x=44*s,y=90*s,width=792*s,height=104*s,textSize=16*s,color=ivory,center=true})
        rewardMessageElement=ui.create(spec,{noWarnUnused=true});rewardMessageKey=key
    end
    -- Keep the independent native read-only viewport so long translations can
    -- scroll without draft changes/live header refresh resetting their position.
    return rewardMessageElement
end
-- A modal above the ordinary perk page, using the class editor's own flat
-- panels and native typography. It shares the existing Interface/state owner.
local function rewardWindow(screen)
    local s=math.min(1,(screen.x-40)/880,(screen.y-40)/750)
    local presentation=(balance.uiPresentation or {}).chargen or {}
    local sectionAlpha=itemPicker.selectionAreaAlpha()
    local selectedAlpha=tonumber(presentation.selectedAlpha) or .15
    local selectedColor=white
    local presentedLevel=rewardState.characterLevel
    local generation=uiGeneration
    local function rewardAction(fn)
        return function()
            if element and rewardState and rewardState.characterLevel==presentedLevel and I.UI.getMode()=='Interface' then fn() end
        end
    end
    local function text(value,x,y,w,h,size,header,center,color)
        return {type=ui.TYPE.Text,template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
            props={text=value,position=v2(x*s,y*s),size=v2(w*s,h*s),autoSize=false,
                textSize=size*s,textColor=color,textShadow=true,multiline=true,wordWrap=true,
                textAlignH=center and ui.ALIGNMENT.Center or ui.ALIGNMENT.Start,
                textAlignV=ui.ALIGNMENT.Center,propagateEvents=true}}
    end
    local function panel(name,x,y,w,h,alpha,children)
        return {type=ui.TYPE.Container,name=name,template=uiStyle.flatPanelTemplate{alpha=alpha,padding=0},
            props={position=v2(x*s,y*s),size=v2(w*s,h*s),autoSize=false,propagateEvents=false},
            content=ui.content(children or {})}
    end
    local function choice(name,caption,value,y,chosen,fn)
        local inner={type=ui.TYPE.Widget,props={size=v2(320*s,28*s),propagateEvents=true},content=ui.content({
            text(caption,12,0,208,28,16,true,false,chosen and selectedColor or nil),
            text(value,232,0,76,28,16,false,true,chosen and selectedColor or nil),
        })}
        local entry=itemPicker.selectionSlot(inner,320*s,28*s,chosen,rewardAction(fn),0,0)
        entry.name=name
        entry.props.position=v2(280*s,y*s)
        entry.template=uiStyle.flatPanelTemplate{alpha=chosen and selectedAlpha or 0,padding=0}
        return entry
    end
    local body={
        text(L('LevelUpTitle'),28,20,824,32,24,true,true),
        text(L('PerkCharacterLevel',{value=rewardState.characterLevel}),28,57,824,25,16,false,true),
        rewardMessage(s),
        panel('levelRewardAttributePanel',264,208,352,294,sectionAlpha),
        panel('levelRewardResourcePanel',264,514,352,144,sectionAlpha),
        text(L('PerkLevelAttributes',{remaining=rewardState.pendingAttributePoints-sum(draftAttributes)}),280,218,320,26,18,true,true),
        text(L('PerkLevelResource',{value=balance.leveling.resourcePointsPerInvestment}),280,524,320,24,18,true,true),
    }
    -- One centered vertical list: full names on the left, values on the right.
    for i,row in ipairs(attributes)do
        local id,key=row[1],row[2]
        local chosen=draftAttributes[id] or 0
        local base=types.Actor.stats.attributes[id](self).base
        local entry=choice('levelRewardAttribute.'..id,L(key),string.format('%d',base+chosen),
            252+(i-1)*30,chosen>0,function()toggleAttribute(id)end)
        local tooltipDescription
        entry.events.mouseMove=async:callback(function(event)
            if generation==uiGeneration and element and rewardState
                and rewardState.characterLevel==presentedLevel and I.UI.getMode()=='Interface' then
                if hoveredAttribute~=id then attributeTooltipRevision=attributeTooltipRevision+1 end
                hoveredAttribute=id;pendingAttributeTooltipLeave=false
                local revision=attributeTooltipRevision
                local function tooltipActive()
                    return generation==uiGeneration and hoveredAttribute==id and attributeTooltipRevision==revision
                        and element and rewardState and rewardState.characterLevel==presentedLevel and I.UI.getMode()=='Interface'
                end
                tooltipDescription=tooltipDescription or attributeRewardDescription(id,key,chosen)
                itemPicker.showTooltip('perks.attribute.'..id,event and event.position,{
                    title=L(key),description=tooltipDescription,layer='Windows',viewport=viewportSize(),scrollDescription=true,
                    width=tonumber(presentation.descriptionTooltipWidth) or 500,
                    descriptionHeight=tonumber(presentation.descriptionTooltipHeight) or 280,
                    titleTextSize=tonumber(presentation.descriptionTooltipTitleSize) or 18,
                    descriptionTextSize=tonumber(presentation.descriptionTooltipTextSize) or 16,
                    events={
                        focusGain=async:callback(function()if tooltipActive()then pendingAttributeTooltipLeave=false end;return false end),
                        mouseMove=async:callback(function()if tooltipActive()then pendingAttributeTooltipLeave=false end;return false end),
                        focusLoss=async:callback(function()if tooltipActive()then pendingAttributeTooltipLeave=true end;return false end),
                    },
                })
            end
            return false
        end)
        entry.events.focusLoss=async:callback(function()
            if generation==uiGeneration and hoveredAttribute==id then pendingAttributeTooltipLeave=true end
            return false
        end)
        body[#body+1]=entry
    end
    for i,row in ipairs(resources)do
        local id,key,stateKey=row[1],row[2],row[3]
        local chosen=draftResources[id] or 0
        local node=choice('levelRewardResource.'..id,L(key),
            string.format('%.0f',rewardState[stateKey]+chosen*balance.leveling.resourcePointsPerInvestment),
            556+(i-1)*30,chosen>0,function()
                draftResources={[id]=rewardState.pendingResourceChoices};rewardFailed=false;rebuild()
            end)
        body[#body+1]=node
    end
    local hint=text(L(rewardFailed and 'PerkLevelFailed' or 'PerkLevelHint',
        {attributes=balance.leveling.attributePointsPerLevel}),44,668,792,42,14,false,true,rewardFailed and red or nil)
    hint.name='levelRewardHint';body[#body+1]=hint
    local window=panel('levelRewardWindow',0,0,880,750,uiStyle.flatPanelAlpha(),body)
    window.props.position=v2((screen.x-880*s)/2,(screen.y-750*s)/2)
    local function swallow()return false end
    return {type=ui.TYPE.Widget,name='perkLevelRewards',props={size=screen,propagateEvents=false},
        events={mousePress=async:callback(swallow),mouseRelease=async:callback(swallow),mouseClick=async:callback(swallow)},
        content=ui.content({image(tex('white'),0,0,screen.x,screen.y,black,.42),window})}
end
local function characterStatus(state)
    if not characterWidgets then return end
    state=state or {}
    local value=tonumber(state.levelXp) or 0;local required=tonumber(state.levelXpRequired) or 0
    characterWidgets.level.props.text=L('PerkCharacterLevel',{value=state.characterLevel or 1})
    local filled=characterWidgets.width*(required>0 and math.max(0,math.min(1,value/required)) or 0)
    characterWidgets.fill.props.size=v2(filled,characterWidgets.height)
    characterWidgets.highlight.props.size=v2(filled,characterWidgets.highlight.props.size.y)
    characterWidgets.fill.props.visible=filled>0
    characterWidgets.highlight.props.visible=filled>0
    characterWidgets.ready.props.text=state.levelReady and not pending(state) and L('PerkCharacterSleep') or ''
    local dynamic=types.Actor.stats.dynamic
    for _,row in ipairs(resources)do
        local stat=dynamic and dynamic[row[1]] and dynamic[row[1]](self)
        local text=stat and string.format('%.0f / %.0f',tonumber(stat.current) or 0,
            math.max(0,(tonumber(stat.base) or 0)+(tonumber(stat.modifier) or 0))) or '—'
        characterWidgets[row[1]].props.text=L(row[2])..'   '..text
    end
    local points=I.RequiemPerks and I.RequiemPerks.getPerkPoints and I.RequiemPerks.getPerkPoints() or 0
    characterWidgets.points.props.text=L('ConstellationPoints',{value=points})
    return points
end
local function characterHeader(body,s)
    characterWidgets={}
    local function add(key,node)
        node.props.visible=not characterSheet.isOpen()
        node.name='perkCharacter.'..key;characterWidgets[key]=node;body[#body+1]=node
    end
    add('level',label('',700*s,37*s,355*s,32*s,25*s,gold))
    -- Retain fill/highlight widgets so the status tick does not rebuild the graph.
    local meter,parts=meterParts(355,s,'perkCharacter.')
    for key,part in pairs(parts)do characterWidgets[key]=part end
    characterWidgets.width=characterWidgets.fill.props.size.x
    characterWidgets.height=characterWidgets.fill.props.size.y
    add('progress',{type=ui.TYPE.Widget,props={position=v2(700*s,75*s),size=v2(355*s,18*s),
        propagateEvents=true},content=ui.content(meter)})
    add('ready',label('',700*s,103*s,355*s,25*s,15*s,gold))
    add('points',label('',1135*s,40*s,400*s,35*s,22*s,gold))
    for i,row in ipairs(resources)do add(row[1],label('',1135*s,(81+(i-1)*24)*s,400*s,23*s,17*s,row[4]))end
    displayedPoints=characterStatus(levelState())
end
local function documentFor(node,s)
    local sections={{text=node.description,color=ivory},
        {text=L('ConstellationRequirements'),color=gold,after='\n'}}
    for _,requirement in ipairs(node.requirements) do
        sections[#sections+1]={text=(requirement.satisfied and '+ ' or '– ')..requirement.name,
            color=requirement.satisfied and muted or red,after='\n'}
    end
    local spec=textLayout.document(sections,{name='perkDetailsDocument',x=1130*s,y=340*s,
        width=375*s,height=340*s,textSize=16*s,color=ivory})
    local key=node.id..'\0'..tostring(s)..'\0'..spec.props.text
    if detailKey~=key then
        clearDocument()
        detailElement=ui.create(spec,{noWarnUnused=true});detailKey=key
    end
    return detailElement
end
local function smooth(value)
    value=math.max(0,math.min(1,value))
    return value*value*(3-2*value)
end
local function posePage()
    if not page then return end
    local alpha=1
    if transition then
        local half=transition.duration/2
        alpha=transition.swapped and smooth((transition.elapsed-half)/half)
            or 1-smooth(transition.elapsed/half)
    end
    page.props.alpha=alpha
    page.props.position=v2(pageOrigin.x,pageOrigin.y)
end
local function flightContent(s)
    local content={}
    if not transition or not transition.from then return content end
    local progress=smooth(transition.elapsed/transition.duration)
    local points=geometry.mix(transition.from,transition.to,progress)
    local large=transition.picker and 1-progress or progress
    local function mix(a,b) return a+(b-a)*large end
    for _,edge in ipairs(transition.graph.edges) do
        local a,b=points[edge.from],points[edge.to]
        if a and b then
            local smallAlpha=edge.owned and .85 or edge.available and .55 or .32
            local largeAlpha=edge.owned and .9 or edge.available and .5 or .28
            addLine(content,{x=a.x*s,y=a.y*s},{x=b.x*s,y=b.y*s},
                (edge.owned or edge.available) and gold or muted,mix(smallAlpha,largeAlpha))
        end
    end
    for _,node in ipairs(transition.graph.nodes) do
        local point=points[node.id]
        if point then
            local chosen=node.id==transition.focus
            local largeHalo=(node.owned and 110 or node.available and 68 or 60)+(chosen and 6 or 0)
            local largeStar=(node.owned and 56 or node.available and 40 or 36)+(chosen and 4 or 0)
            local haloAlpha=node.owned and .95 or node.available and .36 or .14
            local starAlpha=node.owned and 1 or node.available and .82 or .36
            if chosen then haloAlpha=math.min(1,haloAlpha+.14);starAlpha=math.min(1,starAlpha+.12) end
            local haloSize=mix(node.owned and 24 or 16,largeHalo)*s
            local starSize=mix(node.owned and 9 or 6,largeStar)*s
            local halo=image(tex('halo'),point.x*s-haloSize/2,point.y*s-haloSize/2,
                haloSize,haloSize,node.owned and gold or colorFor(node),
                mix(node.owned and .85 or node.available and .35 or .14,haloAlpha))
            halo.name='perkZoomHalo.'..node.id;content[#content+1]=halo
            local star=image(tex('star'),point.x*s-starSize/2,point.y*s-starSize/2,
                starSize,starSize,node.owned and gold or node.available and ivory or colorFor(node),
                mix(node.owned and 1 or node.available and .85 or .42,starAlpha))
            star.name='perkZoomStar.'..node.id;content[#content+1]=star
        end
    end
    return content
end
local function poseFlight()
    if not flight or not transition then return end
    local progress=smooth(transition.elapsed/transition.duration)
    local a,b=transition.clipFrom,transition.clipTo
    local function mix(x,y) return x+(y-x)*progress end
    local x,y=mix(a.x,b.x),mix(a.y,b.y)
    local s=pageOrigin.scale
    flight.props.position=v2(pageOrigin.x+x*s,pageOrigin.y+y*s)
    flight.props.size=v2(mix(a.width,b.width)*s,mix(a.height,b.height)*s)
    local carrier=flight.content[1]
    carrier.props.position=v2(-x*s,-y*s)
    carrier.content=ui.content(flightContent(s))
end
local function overviewContent(s)
    local content,groups={},{ {},{},{} }
    for _,tree in ipairs(overview and overview.trees or {}) do
        local row=tree.order and tree.order>=1 and tree.order<=3 and tree.order or 3
        groups[row][#groups[row]+1]=tree
    end
    for row,trees in ipairs(groups) do
        local y=185+(row-1)*202
        local gap=12
        local width=(1472-gap*math.max(0,#trees-1))/math.max(1,#trees)
        for column,tree in ipairs(trees) do
            local tile={}
            if not rewardState and not characterSheet.isOpen() then
                local name=label(tree.name,8*s,5*s,(width-54)*s,34*s,15*s,overviewSelected==tree.id and gold or ivory,true)
                name.name='perkSkillName.'..tree.id
                tile[#tile+1]=name
                local value,entry=skillLabel(tree.id,(width-42)*s,5*s,34*s,34*s,17*s,false)
                tile[#tile+1]=value
                tile[#tile+1]=skillProgress(entry,16*s,40*s,(width-32)*s,s,false)
            end
            local absolute,rect=geometry.mini(overview,tree.id)
            local points={}
            for id,point in pairs(absolute) do points[id]={x=(point.x-rect.x)*s,y=(point.y-rect.y)*s} end
            if not (transition and transition.from and transition.treeId==tree.id) then
            for _,edge in ipairs(tree.edges) do
                local a,b=points[edge.from],points[edge.to]
                if a and b then addLine(tile,a,b,(edge.owned or edge.available) and gold or muted,
                    edge.owned and .85 or edge.available and .55 or .32) end
            end
            for _,node in ipairs(tree.nodes) do
                local point=points[node.id]
                local tint=node.owned and gold or colorFor(node)
                local haloSize=(node.owned and 24 or 16)*s
                tile[#tile+1]=image(tex('halo'),point.x-haloSize/2,point.y-haloSize/2,
                    haloSize,haloSize,tint,node.owned and .85 or node.available and .35 or .14)
                local size=(node.owned and 9 or 6)*s
                tile[#tile+1]=image(tex('star'),point.x-size/2,point.y-size/2,size,size,
                    node.owned and gold or node.available and ivory or tint,node.owned and 1 or node.available and .85 or .42)
            end
            end -- flying constellation is drawn above both page states
            content[#content+1]={type=ui.TYPE.Widget,name='perkSkillTile.'..tree.id,
                props={position=v2((64+(column-1)*(width+gap))*s,(y+29)*s),size=v2(width*s,157*s)},
                events={mouseMove=async:callback(function()
                    if element and ownsMode and I.UI.getMode()=='Interface' and treePicker
                        and not transition and not rewardState and not characterSheet.isOpen()
                        and overviewSelected~=tree.id then overviewSelected=tree.id;rebuild()end
                end),mouseRelease=async:callback(function(event)
                    if event.button==1 then changeTree(tree.id);return true end
                end)},content=ui.content(tile)}
        end
    end
    if not overview or #overview.trees==0 then
        content[#content+1]=label(L('ConstellationUnavailable'),64*s,340*s,1472*s,100*s,22*s,muted,true)
    end
    return content
end
local function footerEscape(event)
    -- Polling and raw key events share the latch on both pages: returning from
    -- Character can rebuild the footer before the hint owner polls this press.
    -- A mouse Back click does not consume a later keyboard press.
    if event and event.code then return M.onKeyPress(event) end
    if characterSheet.isOpen() then characterSheet.close() else close() end
end
local function footerActions()
    if characterSheet.isOpen() then
        local actions={}
        if characterSheet.hasRowTooltips()then
            actions[#actions+1]={id='perkStatisticsHover',label=L('PerkCharacterStatisticsHoverHint'),keyLabel=false,width=420}
        end
        actions[#actions+1]={id='perkCharacterBack',label=L('PerkCharacterBack'),key='Escape',run=footerEscape}
        return actions
    end
    if rewardState then
        return {{id='levelRewardReset',label=L('LevelUpReset'),key='R',run=function()resetRewardDraft(levelState());rebuild()end},
            {id='levelRewardClose',label=L('ConstellationClose'),key='Escape',run=footerEscape},
            {id='levelRewardConfirm',label=L('LevelUpConfirm'),key='E',run=confirmRewards,
                enabled=sum(draftAttributes)==rewardState.pendingAttributePoints and sum(draftResources)==rewardState.pendingResourceChoices}}
    end
    local actions={{id='perkNavigation',label=L(treePicker and 'ConstellationOverviewControls' or 'ConstellationControls'),
        keyLabel=false,width=treePicker and 350 or 460}}
    if treePicker then
        actions[#actions+1]={id='perkOpenTree',label=L('ConstellationOpenTree'),key='E',
            enabled=not transition and overviewSelected~=nil,
            run=function()if overviewSelected then changeTree(overviewSelected)end end}
    else
        local node=byId(selected)
        actions[#actions+1]={id='perkLearn',label=L('PerkWindowLearn'),key='E',
            enabled=not transition and node~=nil and node.available==true,run=function()learnSelected()end}
    end
    if treePicker then
        actions[#actions+1]={id='perkCharacter',label=L('PerkCharacterTitle'),key='F',enabled=not transition,
            run=function()characterSheet.open()end}
    end
    if not treePicker then
        actions[#actions+1]={id='perkAllSkills',label=L('ConstellationAllSkills'),key='Space',enabled=not transition,
            run=function()navigate(true)end}
    end
    actions[#actions+1]={id='perkClose',label=L('ConstellationClose'),key='Escape',run=footerEscape}
    return actions
end
local function layout()
    local screen=viewportSize()
    screenX,screenY=screen.x,screen.y
    if treePicker then
        local _,focused=geometry.mini(overview,overviewSelected)
        if not focused then overviewSelected=geometry.overviewFirst(overview)end
    end
    local inset=hints.update(screen,footerActions())
    local usable=v2(screen.x,math.max(1,screen.y-inset))
    local s=math.min(screen.x/1600,usable.y/900)
    local ox,oy=(screen.x-1600*s)/2,(usable.y-900*s)/2
    cardLeft=ox+1100*s
    local content={}
    local cover=math.max(screen.x/1672,screen.y/941)
    content[#content+1]=image(tex('destruction_sky_v1'),(screen.x-1672*cover)/2,(screen.y-941*cover)/2,1672*cover,941*cover)
    content[#content+1]=image(tex('vignette'),0,0,screen.x,screen.y)
    local body={}
    pulses={};skillWidgets={}
    if not treePicker and not characterSheet.isOpen() then
        body[#body+1]=label(snapshot and snapshot.treeName or L('ConstellationUnavailable'),60*s,52*s,610*s,65*s,38*s,ivory)
        local value,entry=skillLabel(treeId,64*s,118*s,250*s,28*s,17*s,true)
        body[#body+1]=value
        body[#body+1]=skillProgress(entry,64*s,118*s,610*s,s,true)
    end
    characterHeader(body,s)
    if treePicker then
        clearDocument()
        body[#body+1]={type=ui.TYPE.Widget,name='perkSkillOverview',props={size=v2(1600*s,900*s)},
            content=ui.content(overviewContent(s))}
    else
    local graph,points={},{}
    local gw,gh=1005*s,610*s
    local absolute=geometry.main(snapshot,selected,zoom)
    for id,point in pairs(absolute) do points[id]={x=(point.x-45)*s,y=(point.y-185)*s} end
    local moving=transition and transition.from and transition.treeId==treeId
    if not moving then
    for _,edge in ipairs(snapshot.edges) do
        local a,b=points[edge.from],points[edge.to]
        if a and b then
            -- Learned routes are brightest; currently learnable steps glow less.
            -- Focus alone never changes the prerequisite-link state.
            addLine(graph,a,b,(edge.owned or edge.available) and gold or muted,
                edge.owned and .9 or edge.available and .5 or .28)
        end
    end
    end
    for _,node in ipairs(snapshot.nodes) do
        local p=points[node.id]
        local chosen=node.id==selected
        local tint=colorFor(node)
        if not moving then
        local glowSize=((node.owned and 110 or node.available and 68 or 60)+(chosen and 6 or 0))*s
        local haloAlpha=node.owned and .95 or node.available and .36 or .14
        local starAlpha=node.owned and 1 or node.available and .82 or .36
        if chosen then haloAlpha=math.min(1,haloAlpha+.14);starAlpha=math.min(1,starAlpha+.12) end
        local halo=image(tex('halo'),p.x-glowSize/2,p.y-glowSize/2,glowSize,glowSize,
            node.owned and gold or tint,haloAlpha)
        if not node.owned then pulses[#pulses+1]={layout=halo,base=halo.props.alpha} end
        graph[#graph+1]=halo
        local size=((node.owned and 56 or node.available and 40 or 36)+(chosen and 4 or 0))*s
        graph[#graph+1]=image(tex('star'),p.x-size/2,p.y-size/2,size,size,
            node.owned and gold or node.available and ivory or tint,starAlpha)
        end
        local name=node.name
        graph[#graph+1]=label(name,p.x-93*s,p.y+17*s,186*s,43*s,14*s,
            node.owned and gold or chosen and ivory or node.available and ivory or muted,true)
        graph[#graph+1]={type=ui.TYPE.Widget,props={position=v2(p.x-26*s,p.y-23*s),size=v2(52*s,52*s)},
            events={mouseRelease=async:callback(function(event)
                if event.button==1 and not rewardState and not transition and not characterSheet.isOpen() then
                    selected=node.id;actionFailed=false;rebuild();return true
                end
            end)}}
    end
    if #snapshot.nodes==0 then graph[#graph+1]=label(L('ConstellationUnavailable'),60*s,200*s,880*s,100*s,22*s,muted,true) end
    body[#body+1]={type=ui.TYPE.Widget,name='perkGraph',props={position=v2(45*s,185*s),size=v2(gw,gh)},content=ui.content(graph)}
    -- Quiet, opaque enough for the actual localized descriptions to stay legible.
    body[#body+1]=image(tex('white'),1100*s,193*s,435*s,593*s,black,.82)
    body[#body+1]=image(tex('white'),1100*s,193*s,1*s,593*s,gold,.3)
    local node=byId(selected)
    if node then
        local title=node.name
        body[#body+1]=label(title,1130*s,214*s,375*s,76*s,26*s,ivory)
        body[#body+1]=label(status(node),1130*s,295*s,375*s,28*s,16*s,node.owned and gold or node.available and ivory or muted)
        body[#body+1]=documentFor(node,s)
        body[#body+1]=label(L('PerkWindowScrollHint'),1130*s,686*s,375*s,20*s,12*s,muted,true)
        if actionFailed then
            body[#body+1]=label(L('PerkWindowActionFailed'),1130*s,760*s,375*s,23*s,12*s,muted,true)
        end
    end
    end -- tree page
    page={type=ui.TYPE.Widget,name='perkPage',props={size=v2(1600*s,900*s)},content=ui.content(body)}
    pageOrigin={x=ox,y=oy,scale=s};posePage()
    content[#content+1]=page
    flight=nil
    if transition and transition.from then
        flight={type=ui.TYPE.Widget,name='perkZoom',props={},content=ui.content({
            {type=ui.TYPE.Widget,name='perkZoomContent',props={size=v2(1600*s,900*s)}}})}
        poseFlight()
        content[#content+1]=flight
    end
    if tutorialText and not rewardState and not characterSheet.isOpen() then
        local helpH=44*s
        local controls=label(tutorialText,
            24*s,screen.y-inset-helpH,screen.x-48*s,helpH,15*s,tutorialText and gold or muted,true)
        controls.name='perkTutorialHint'
        content[#content+1]=controls
    end
    -- Last sibling paints/hit-tests above the still-visible overview and header.
    if rewardState then content[#content+1]=rewardWindow(usable)
    else
        clearRewardMessage()
        if characterSheet.isOpen() then content[#content+1]=characterSheet.layout(screen,inset) end
    end
    return {type=ui.TYPE.Widget,layer='Windows',props={size=screen},
        events={mouseMove=async:callback(function(e) pointerX=e.position.x end)},content=ui.content(content)}
end
close=function()
    hints.destroy()
    escapeConsumed=false
    escapeReturnsToPerks=false;escapeObservedHeld=false
    uiGeneration=uiGeneration+1;clearAttributeTooltip()
    characterSheet.close(false)
    if element then element:destroy();element=nil end
    pulses={}
    transition=nil;page=nil;flight=nil;overview=nil;clearDocument();clearRewardMessage()
    snapshot=nil;selected=nil;treeId=nil;overviewSelected=nil;tutorialText=nil
    rewardState=nil;rewardSignature=nil;characterWidgets=nil;draftAttributes={};draftResources={}
    skillWidgets={}
    if ownsMode and I.UI and I.UI.removeMode then I.UI.removeMode('Interface') end
    ownsMode=false
end
local function refreshSnapshot()
    snapshot=model.snapshot(I.RequiemPerks,I.RequiemPerks,treeId)
    if not byId(selected) then selected=firstPerk(snapshot) end
end
navigate=function(picker,id)
    if not element or rewardState or transition or characterSheet.isOpen() or not ownsMode or not I.UI or I.UI.getMode()~='Interface' then return end
    if picker==treePicker then return end
    if not picker and not id then return end
    overviewSelected=id or treeId
    local nextOverview=picker and model.overview(I.RequiemPerks,I.RequiemPerks) or overview
    local nextSnapshot,nextSelected,nextZoom=snapshot,selected,zoom
    local activeTree=id or treeId
    if not picker then
        nextSnapshot=model.snapshot(I.RequiemPerks,I.RequiemPerks,activeTree)
        if id then nextSelected=firstPerk(nextSnapshot);nextZoom=1 end
    end
    local mini,miniRect=geometry.mini(nextOverview,activeTree)
    local main=geometry.main(nextSnapshot,nextSelected,nextZoom)
    transition={elapsed=0,picker=picker,id=id,overview=nextOverview,swapped=false,
        duration=.45,treeId=activeTree,graph=nextSnapshot,focus=nextSelected,
        nextSnapshot=nextSnapshot,nextSelected=nextSelected,nextZoom=nextZoom}
    if next(mini) and next(main) then
        transition.from=picker and main or mini
        transition.to=picker and mini or main
        local mainRect={x=45,y=185,width=1005,height=610}
        transition.clipFrom=picker and mainRect or miniRect
        transition.clipTo=picker and miniRect or mainRect
    else transition.duration=.30 end
    rebuild()
end
changeTree=function(id) navigate(false,id) end
learnSelected=function()
    local owner=I.RequiemPerks
    local node=byId(selected)
    if not element or rewardState or characterSheet.isOpen() or not ownsMode or not I.UI or I.UI.getMode()~='Interface' or treePicker
        or transition or not node or not node.available or not owner or type(owner.purchasePerk)~='function' then return end
    local ok,success,reason=pcall(owner.purchasePerk,selected)
    actionFailed=not ok or success~=true
    if actionFailed then print('[Requiem:Perks] ACTION DENIED | purchasePerk | '..tostring(reason or success)) end
    refreshSnapshot();rebuild()
end
rebuild=function()
    if not element then return end
    uiGeneration=uiGeneration+1;clearAttributeTooltip()
    local ok,err=pcall(function() element.layout=layout();element:update() end)
    if not ok then close();print('[Requiem:PerkPreview] UPDATE FAILED | '..tostring(err)) end
end
function M.isOpen()return element~=nil end
function M.isEnabled()return cfg.enabled~=false end
function M.show(options)
    if cfg.enabled==false then return false end
    if element then close();return true end
    if not I.UI or not I.UI.getMode or I.UI.getMode()~=nil then return false end
    treeId=nil;treePicker=true;actionFailed=false;transition=nil;snapshot=nil;selected=nil;overviewSelected=nil
    tutorialText=type(options)=='table' and type(options.tutorial)=='string' and options.tutorial or nil
    resetRewardDraft(levelState());statusElapsed=0
    overview=model.overview(I.RequiemPerks,I.RequiemPerks)
    zoom=1;clock=0;pulseTick=0;pointerX=nil
    local ok,result=pcall(function()
        -- Build first: a bad layout must never enqueue a spurious mode cycle.
        local created=ui.create(layout(),{noWarnUnused=true})
        element=created
        I.UI.addMode('Interface',{windows={}});ownsMode=true
        return created
    end)
    if not ok then
        close();print('[Requiem:PerkPreview] OPEN FAILED | '..tostring(result));return false
    end
    element=result
    print('[Requiem:PerkPreview] OPEN | All Skills trees='..#overview.trees)
    return true
end
function M.onFrame(dt)
    if not element then return end
    local escapePressed=input.isKeyPressed and input.isKeyPressed(input.KEY.Escape)==true
    if escapeObservedHeld and not escapePressed then
        escapeConsumed=false;escapeReturnsToPerks=false;escapeObservedHeld=false
    end
    if escapePressed then
        escapeObservedHeld=true
        -- GameMenu may remove our mode before either Lua key dispatch or the
        -- hint poll. Repair only the Character-return press, never mode loss
        -- unrelated to Escape or a foreign mode.
        local mode=I.UI and I.UI.getMode()
        if ownsMode and mode==nil and (characterSheet.isOpen() or escapeReturnsToPerks) then
            M.onKeyPress{code=input.KEY.Escape}
        end
    end
    if not element then return end
    if not I.UI or I.UI.getMode()~='Interface' then close();return end
    -- Let native row focusLoss and tooltip focusGain settle together, so the
    -- bounded description remains reachable for wheel scrolling.
    if pendingAttributeTooltipLeave then clearAttributeTooltip() end
    characterSheet.onFrame()
    hints.onFrame()
    if not element then return end
    local screen=viewportSize()
    if screen.x~=screenX or screen.y~=screenY then rebuild();return end
    dt=math.max(0,dt or 0)
    statusElapsed=statusElapsed+dt
    if statusElapsed>=.2 then
        statusElapsed=0
        local state=levelState()
        if rewardKey(state)~=rewardSignature then
            characterSheet.close(false)
            resetRewardDraft(state);transition=nil;treePicker=true;treeId=nil;snapshot=nil;selected=nil;overviewSelected=nil
            overview=model.overview(I.RequiemPerks,I.RequiemPerks);rebuild();return
        end
        local points=characterStatus(state)
        if points~=displayedPoints then
            if treePicker then overview=model.overview(I.RequiemPerks,I.RequiemPerks)else refreshSnapshot()end
            rebuild();return
        end
        refreshSkills()
        local ok,err=pcall(function()characterSheet.refresh();element:update()end)
        if not ok then close();print('[Requiem:PerkPreview] STATUS FAILED | '..tostring(err));return end
    end
    if transition then
        transition.elapsed=transition.elapsed+dt
        if not transition.swapped and transition.elapsed>=transition.duration/2 then
            treePicker=transition.picker;actionFailed=false
            if treePicker then overview=transition.overview
            else
                treeId=transition.treeId;selected=transition.nextSelected;zoom=transition.nextZoom
                snapshot=transition.nextSnapshot
            end
            transition.swapped=true;rebuild()
            if not element then return end
        end
        if transition.elapsed>=transition.duration then transition=nil;rebuild();return end
        posePage()
        poseFlight()
        local ok,err=pcall(function() element:update() end)
        if not ok then close();print('[Requiem:PerkPreview] TRANSITION FAILED | '..tostring(err)) end
        return
    end
    if #pulses==0 then return end
    clock=clock+dt;pulseTick=pulseTick+dt
    if pulseTick<.05 then return end
    pulseTick=0
    for i,pulse in ipairs(pulses) do pulse.layout.props.alpha=pulse.base*(.88+.12*math.sin(clock*1.6+i*.7)) end
    local ok,err=pcall(function() element:update() end)
    if not ok then close();print('[Requiem:PerkPreview] PULSE FAILED | '..tostring(err)) end
end
function M.onMouseWheel(vertical)
    if not element or I.UI.getMode()~='Interface' then return end
    if not vertical or vertical==0 then return end
    if characterSheet.isOpen() then characterSheet.onMouseWheel(vertical);return end
    if rewardState or treePicker or transition then return end
    -- The separate read-only TextEdit uses native measured wheel scrolling.
    -- Rebuilding here would discard that scroll position.
    if pointerX==nil or pointerX>cardLeft then return end
    zoom=math.max(.8,math.min(1.45,zoom+(vertical>0 and .1 or -.1)));rebuild()
end
function M.onKeyPress(event)
    if not element then return end
    local key=event.code or event.key
    local mode=I.UI and I.UI.getMode()
    if key==input.KEY.Escape then
        if ownsMode and (characterSheet.isOpen() or escapeConsumed and escapeReturnsToPerks)
            and (mode=='Interface' or mode==nil) then
            -- Native GameMenu pops Interface before dispatching this Lua key
            -- event. Restore only our now-empty host, never a foreign mode.
            escapeConsumed=true
            escapeReturnsToPerks=true
            if input.isKeyPressed and input.isKeyPressed(key) then escapeObservedHeld=true end
            if mode==nil then
                local ok,err=pcall(function() I.UI.addMode('Interface',{windows={}}) end)
                if not ok then
                    close();print('[Requiem:PerkPreview] CHARACTER RETURN FAILED | '..tostring(err))
                    return true
                end
            end
            characterSheet.close()
            return true
        end
        if escapeConsumed then return true end
        if mode=='Interface' then close();return true end
        return
    end
    if mode~='Interface' then return end
    if hints.onKeyPress(event) then return true end
    if characterSheet.isOpen() then return true end
    if rewardState then return true end
    if transition then return true end
    if treePicker then
        if event.withCtrl or event.withAlt or event.withSuper or event.withShift then return end
        if key==input.KEY.Enter or input.KEY.NP_Enter and key==input.KEY.NP_Enter then
            if overviewSelected then changeTree(overviewSelected)end
            return true
        end
        local dx,dy=0,0
        if key==input.KEY.LeftArrow or key==input.KEY.A then dx=-1
        elseif key==input.KEY.RightArrow or key==input.KEY.D then dx=1
        elseif key==input.KEY.UpArrow or key==input.KEY.W then dy=-1
        elseif key==input.KEY.DownArrow or key==input.KEY.S then dy=1 else return end
        local nextTree=geometry.overviewNeighbour(overview,overviewSelected,dx,dy)
        if nextTree~=overviewSelected then overviewSelected=nextTree;rebuild()end
        return true
    end
    if key==input.KEY.Home then zoom=1;rebuild();return true end
    if event.withCtrl or event.withAlt or event.withSuper or event.withShift then return end
    local dx,dy=0,0
    if key==input.KEY.LeftArrow or key==input.KEY.A then dx=-1
    elseif key==input.KEY.RightArrow or key==input.KEY.D then dx=1
    elseif key==input.KEY.UpArrow or key==input.KEY.W then dy=-1
    elseif key==input.KEY.DownArrow or key==input.KEY.S then dy=1 else return end
    local current=byId(selected)
    local best,score
    if current then
        for _,node in ipairs(snapshot.nodes) do
            local x,y=node.x-current.x,node.y-current.y
            local along=x*dx+y*dy
            if along>.001 then
                local value=(x*x+y*y)/along
                if not score or value<score then best=node;score=value end
            end
        end
    end
    if best then selected=best.id;actionFailed=false;rebuild()
    elseif current and dy==1 then navigate(true) end
    return true
end
function M.onKeyRelease(event)
    if (event.code or event.key)==input.KEY.Escape then
        escapeConsumed=false;escapeReturnsToPerks=false;escapeObservedHeld=false
    end
end
M.close=close
-- Purchase is a menu-local E action, with the same guarded owner for polling,
-- raw key events and clicks. Native Activate may be consumed by MyGUI and its
-- remapped physical key can also be one of this menu's navigation keys.
return M
