-- Actual chargen controller + shared section/style helpers on public OpenMW UI mocks.
-- Layout-tree checks model geometry; they do not exercise native text rendering.
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
end
local function translations(language)
    local result={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        result[key]=value
    end
    return result
end
local birthsignCatalog=require('scripts.Requiem.birthsign_catalog')
local function localized(labels,key,params)
    local text=(labels[key] or key):gsub('{([%w_]+)}',function(name)
        return params and params[name]~=nil and tostring(params[name]) or '{'..name..'}'
    end)
    return text
end
local function walk(layout,predicate)
    if predicate(layout)then return layout end
    for _,child in ipairs(layout.content or {})do
        local found=walk(child,predicate);if found then return found end
    end
end
local function named(state,name)
    local found=walk(state.element.layout,function(node)return node.name==name end)
    found=found or state.hints and walk(state.hints,function(node)return node.name==name end)
    assert(found,'Missing '..name);return found
end
local function button(state,label)
    local found=walk(state.element.layout,function(node)
        return node.type~='Widget' and node.events and node.events.mouseClick and walk(node,function(child)
            return child.props and child.props.text==label
        end)
    end)
    found=found or state.hints and walk(state.hints,function(node)return node.props and node.props.text==label and node.events end)
    assert(found,'Missing button '..label);return found
end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' ~= '..tostring(b))end
local function contains(list,value)
    for _,item in ipairs(list)do if item==value then return true end end
    return false
end
local function intrinsicSize(node)
    local props=node.props or {}
    if props.size then return props.size.x,props.size.y end
    assert(node.type=='Flex','Only modeled auto-sized Flex has intrinsic dimensions')
    local major,minor=0,0
    for index,child in ipairs(node.content or {})do
        local width,height=intrinsicSize(child)
        major=major+(props.horizontal and width or height)+(index>1 and (props.gap or 0) or 0)
        minor=math.max(minor,props.horizontal and height or width)
    end
    if props.horizontal then return major,minor end
    return minor,major
end
local function parentOf(root,target)
    for index,child in ipairs(root.content or {})do
        if child==target then return root,index end
        local parent,childIndex=parentOf(child,target)
        if parent then return parent,childIndex end
    end
end
local function verticalChildY(parent,index)
    assert(parent.type=='Flex' and parent.props.horizontal==false)
    local _,height=intrinsicSize(parent)
    local occupied,before=0,0
    for i,child in ipairs(parent.content)do
        local _,childHeight=intrinsicSize(child)
        if i==index then before=occupied end
        occupied=occupied+childHeight+(i<#parent.content and (parent.props.gap or 0) or 0)
    end
    assert(occupied<=height+.001,'Vertical content overflows its reserved area')
    -- OpenMW Flex uses align for the main axis and arrange for the cross axis.
    -- https://openmw.readthedocs.io/en/latest/reference/lua-scripting/widgets/flex.html
    local align=parent.props.align
    return before+(align=='Center' and (height-occupied)/2 or align=='End' and height-occupied or 0)
end
local function verticalChildX(parent,index)
    assert(parent.type=='Flex' and parent.props.horizontal==false)
    local width=intrinsicSize(parent)
    local childWidth=intrinsicSize(parent.content[index])
    assert(childWidth<=width+.001,'Horizontal content overflows its reserved area')
    local arrange=parent.props.arrange
    return arrange=='Center' and (width-childWidth)/2 or arrange=='End' and width-childWidth or 0
end
local function topPadding(panel)
    local slot=assert(panel.template and panel.template.content[2])
    assert(slot.external and slot.external.slot,'Expected actual shared panel content slot')
    return slot.props.position.y
end
local function leftPadding(panel)
    return assert(panel.template.content[2].props.position).x
end
local function assertTransparentHost(state)
    local root=state.element.layout
    assert(root.type=='Widget' and root.props.propagateEvents==false,
        'Transparent full-screen host must retain the existing input shield')
    near(root.props.size.x,state.viewport.x);near(root.props.size.y,state.viewport.y)
    assert(#root.content==1 and root.content[1]==named(state,'chargenPanel'),
        'Only the centered panel should be drawn; no full-screen dimming image')
    for _,event in ipairs({'mousePress','mouseRelease','mouseClick'})do
        assert(root.events[event] and root.events[event]({button=1})==false,
            'Removing the backdrop must not forward '..event..' into the world')
    end
end
local function countText(root,text)
    local count=root.type=='Text' and root.props.text==text and 1 or 0
    for _,child in ipairs(root.content or {})do count=count+countText(child,text)end
    return count
end
local seed={majorSkills={'skill1','skill2','skill3'},minorSkills={'skill4','skill5','skill6'},
    favoredAttributes={'strength','personality'},specialization='combat',className='Tester'}
local function fixture(language,profile,saved,realSkills,expectIdle,initialHud,restoredMode,realSigns,viewport,silentProfile)
    local labels=translations(language)
    local expectedHud=initialHud~=false
    local state={created=0,destroyed=0,finished=profile~=nil or saved and saved.profileOnly==true,hud=expectedHud,
        gameplayReady=saved and saved.completed==true or false,paperCount=0,
        mode=restoredMode or (expectIdle=='native' and 'ChargenClassCreate' or nil),
        applied={},stagedProfiles={},grants=0,perkShows=0,allowedWindows={},messages={},events={},pauseTags={},pauseEvents={},logs={},viewport=viewport or {x=1280,y=900},
        refusedInterface=0,frameCalls=0,updateCalls=0,setModeCalls={},removedModes={}}
    if restoredMode=='Alchemy' then state.pauseTags.RequiemChargenEditor=true end
    state.spellRecords={}
    for _,meta in ipairs(require('scripts.Requiem.spell_catalog').implemented())do
        state.spellRecords[meta.id]={id=meta.id,name=meta.nameKey and localized(labels,meta.nameKey)or meta.id,type='Spell'}
    end
    local function paused()
        return next(state.pauseTags)~=nil or state.mode=='MainMenu'
            or state.mode=='ChargenClassCreate' or state.mode=='Console'
    end
    local ui={TYPE={Text='Text',TextEdit='TextEdit',Container='Container',Widget='Widget',Flex='Flex',Image='Image'},
        ALIGNMENT={Center='Center',Start='Start',End='End'},content=function(value)return setmetatable(value,{__index={add=table.insert}})end,
        texture=function(value)return value end,screenSize=function()return {x=state.viewport.x*2,y=state.viewport.y*2}end,
        showMessage=function(value)state.messages[#state.messages+1]=value end}
    ui.layers={indexOf=function(name)
        return ({InputBlocker=1,RequiemPostChargenEditor=2,RequiemPostChargenEditorActions=3,Pointer=4})[name]
    end,insertBefore=function()error('The modeled editor layer is already registered')end,
        [2]={name='RequiemPostChargenEditor',size=state.viewport}}
    ui.create=function(layout)
        local element={layout=layout}
        function element:destroy()
            self.destroyed=true;state.destroyed=state.destroyed+1
            if state.tooltip==self then state.tooltip=nil end
        end
        function element:update()self.updates=(self.updates or 0)+1 end
        state.created=state.created+1
        if layout.name=='sharedItemTooltip' then state.tooltip=element
        else state.element=element end
        return element
    end
    local definitions={}
    state.previewUsesStartingStats=not (profile~=nil or saved and saved.profileOnly==true)
    state.raceAttributes={strength=40,intelligence=50,willpower=30,agility=45,speed=40,endurance=35,personality=40}
    state.currentAttributes={strength=63,intelligence=71,willpower=57,agility=49,speed=62,endurance=68,personality=51}
    state.raceSkills={};state.currentSkills={};state.previewCalls=0
    local interfaces={MWUI={templates=setmetatable({},{__index=function(_,key)return {name=key}end})},UI={
        WINDOW={Inventory='Inventory',Stats='Stats'},
        getWindowsForMode=function(mode)assert(mode=='Interface');return state.allowedWindows end,
        getMode=function()return state.mode end,setMode=function(mode,opts)
            assert(mode=='ChargenClassCreate' or (mode=='Interface' or mode=='Alchemy') and next(opts.windows)==nil)
            state.setModeCalls[#state.setModeCalls+1]=mode
            -- Actual OpenMW0.51 WindowManager::pushGuiMode silently refuses
            -- GM_Inventory/Interface while new-game allowed windows are empty.
            if mode=='Interface' and not state.finished then
                state.refusedInterface=state.refusedInterface+1
                return
            end
            state.mode=mode
        end,removeMode=function(mode)
            assert(mode=='Interface' or mode=='Alchemy')
            state.removedHost=mode
            state.removedModes[#state.removedModes+1]=mode
            if state.mode==mode then state.mode=nil end
        end,
        isHudVisible=function()return state.hud end,setHudVisibility=function(value)state.hud=value end,
    },RequiemLeveling={previewClassProfile=function(major,minor,specialization,favored,applyStartingStats)
        assert(applyStartingStats==state.previewUsesStartingStats,
            'Normal creation previews starting stats; debug profile changes never rewrite current stats')
        state.previewCalls=state.previewCalls+1
        state.lastPreview={major=table.concat(major,','),minor=table.concat(minor,','),
            specialization=specialization,favored=table.concat(favored,','),applyStartingStats=applyStartingStats}
        if state.previewUnavailable then return nil,'modeled unavailable race' end
        local result={attributes={},skills={},appliesStartingStats=applyStartingStats}
        for id,value in pairs(state.raceAttributes)do
            result.attributes[id]=applyStartingStats and value+(contains(favored,id)and 10 or 0) or state.currentAttributes[id]
        end
        for _,definition in ipairs(definitions)do
            local id=definition.id
            local choiceBonus=contains(major,id)and 20 or contains(minor,id)and 10 or 0
            local specializationBonus=definition.specialization==specialization and 5 or 0
            result.skills[id]=applyStartingStats and state.raceSkills[id]+choiceBonus+specializationBonus or state.currentSkills[id]
        end
        return result
    end,stageClassProfile=function(major,minor,specialization,favored,name)
        assert(not state.finished,'Only unfinished native class choices may be staged')
        if state.rejectStage then return false,'modeled staging rejection' end
        state.stagedProfiles[#state.stagedProfiles+1]={major=major,minor=minor,specialization=specialization,
            favored=favored,name=name};return true
    end,isGameplayReady=function()return state.finished or state.gameplayReady end,
    finalizeStartingProfileAtPapers=function()
        if state.gameplayReady then return true end
        if not state.allowedWindows.Inventory or state.paperCount<=0 then return false end
        assert(state.handler=='onUpdate','Starting stats must stay out of paused/UI frame work')
        if state.rejectApply then return false,'modeled profile rejection' end
        local draft=state.stagedProfiles[#state.stagedProfiles] or assert(saved)
        state.applied[#state.applied+1]={major=draft.major,minor=draft.minor,
            specialization=draft.specialization,favored=draft.favored,stats=true,
            name=draft.name or draft.className}
        state.gameplayReady=true
        return true
    end,setClassProfile=function(major,minor,specialization,favored,stats,name)
        assert(not stats or state.finished,'Starting stats cannot be applied before native chargen finishes')
        assert(not stats or state.handler=='onUpdate','Starting stats must stay out of paused/UI frame work')
        if state.rejectApply then return false,'modeled profile rejection' end
        state.applied[#state.applied+1]={major=major,minor=minor,specialization=specialization,
            favored=favored,stats=stats,name=name};return true
    end},RequiemPerks={grantStartingPerkPoints=function()
        if state.rejectGrant then error('modeled unavailable points owner')end
        state.grants=state.grants+1;return 5
    end},RequiemPerkMenu={show=function(options)
        assert(state.mode==nil and not paused(),'Automatic perks wait for an unobscured native mode')
        state.perkShowOptions=options;state.perkShowAttempts=(state.perkShowAttempts or 0)+1
        if state.rejectPerkShow then return false end
        state.perkShows=state.perkShows+1;state.mode='Interface';return true
    end}}
    for index=1,6 do definitions[index]={id='skill'..index,name='Skill '..index,
        description=(language=='ru' and 'Описание навыка ' or 'Skill description ')..index,
        specialization=({'combat','magic','stealth'})[math.floor((index-1)/2)+1]}end
    local preferences={}
    local storage={playerSection=function()return {
        get=function(_,key)return preferences[key]end,getCopy=function(_,key)return preferences[key]end,
        set=function(_,key,value)preferences[key]=value end,
    }end}
    local modules={
        ['openmw.async']={callback=function(_,fn)return fn end},
        ['openmw.core']={magic={spells={records=state.spellRecords},SPELL_TYPE={Spell='Spell'}},
            isWorldPaused=paused,l10n=function()return function(key,params)return localized(labels,key,params) end end,
            sendGlobalEvent=function(name,data)
                if name=='Pause' or name=='Unpause' then
                    assert(data=='RequiemChargenEditor','Only the explicit editor pause may be modified')
                    state.pauseEvents[#state.pauseEvents+1]={name=name,tag=data}
                    state.pauseTags[data]=name=='Pause' and true or nil
                    return
                end
                if name=='Requiem_NativeChargenClassCreated' then
                    assert(state.mode~='Alchemy','Release the paused native host before resuming the tutorial script')
                    assert(not state.pauseTags.RequiemChargenEditor,'Release the owned pause before native class continuation')
                end
                state.events[#state.events+1]={name=name,data=data}
            end},
        ['openmw.input']={KEY={E=18,R=19,Backspace=14,Escape=1},
            getBooleanActionValue=function()return false end,
            isKeyPressed=function(code)return state.pressed and state.pressed[code]==true end},
        ['openmw.interfaces']=interfaces,['openmw.self']={},['openmw.ui']=ui,
        ['openmw.vfs']={fileExists=function(path)
            state.textureQueries=state.textureQueries or {};state.textureQueries[#state.textureQueries+1]=path
            return not state.missingArtwork and path:sub(-4)=='.dds'
        end},
        ['openmw.types']={Player={isCharGenFinished=function()return state.finished end,birthSigns={records={
                sign_alpha={id='sign_alpha',name='Sign A',description='First sign',spells={}},
                sign_beta={id='sign_beta',name='Sign B',description='Second sign',spells={}},
            }}},
            NPC={record=function()return {class='native'}end,classes={records={native={id='native',name='Native'}}}}},
        ['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,
            color={rgb=function(r,g,b)return {r=r,g=g,b=b}end,hex=function(value)return {hex=value}end}},
        ['openmw.storage']=storage,
        ['scripts.Requiem.balance_config']={mysticismTeleport=require('scripts.Requiem.balance_config').mysticismTeleport,
            chargen={class={majorSkillCount=3,minorSkillCount=realSkills and 1 or 3,favoredAttributeCount=2},
            startingSpells={choicesPerSchool=1,rank='novice'},favoredAttributeBonus=10},uiPresentation={chargen={classWidth=1120,classHeight=820,
                classPageHeight=350,classNavigationHeight=40,classSectionGap=16,
                descriptionTooltipWidth=500,descriptionTooltipHeight=280,
                descriptionTooltipTitleSize=18,descriptionTooltipTextSize=16}}},
        ['scripts.Requiem.skill_model']={activeDefinitions=function()return definitions end},
        ['scripts.Requiem.debug_log']={print=function(value)state.logs[#state.logs+1]=value end,enabled=function()return true end},
        ['scripts.Requiem.guard_common']={},['scripts.Requiem.equipment_stats']={},
        ['scripts.Requiem.birthsign_catalog']=birthsignCatalog,
    }
    -- Exercise the actual shared physical-key controller; only its visual
    -- surface is projected into this chargen fixture's separate hint tree.
    state.pressed={}
    local hintLibrary={bottomMargin=12,keyLabel=function(name)return name end,
        clickLabel=function()error('Chargen hints must carry actual physical keys')end}
    function hintLibrary.new(options)
        assert(options.layer=='RequiemPostChargenEditorActions','Hints must be above the full-screen editor shield')
        local revision,root=0,nil
        return {update=function(screen,hints)
            revision=revision+1;local token=revision
            local nodes={}
            for _,hint in ipairs(hints)do
                nodes[#nodes+1]={type='Text',name=hint.id,props={text=hint.label,keyLabel=hint.keyLabel,
                    enabled=hint.enabled,size={x=screen.x/#hints,y=56}},events={mouseClick=function(event)
                    if token==revision and root and state.hintsShown and hint.enabled~=false
                        and (not event or not event.button or event.button==1) then hint.run(event)end
                end}}
            end
            root={props={position={x=0,y=screen.y-68},size={x=screen.x,y=56}},content=nodes}
            state.hints=root;state.hintsShown=true
            return 56
        end,visible=function(value)state.hintsShown=value~=false end,
        element=function()return root end,
        destroy=function()revision=revision+1;root=nil;state.hints=nil;state.hintsShown=false end}
    end
    local controllerSource=assert(read('scripts/Requiem/loadout_action_hints.lua'):match('(function M.newMenu.-)\nreturn M'))
    local controller=assert(loadstring(controllerSource))
    setfenv(controller,setmetatable({M=hintLibrary,input=modules['openmw.input']},{__index=_G}));controller()
    modules['scripts.Requiem.loadout_action_hints']=hintLibrary
    local function loadModule(path)
        local chunk=assert(loadfile(path));setfenv(chunk,setmetatable({require=function(name)
            return assert(modules[name],'Unexpected dependency '..name)
        end},{__index=_G}));return chunk()
    end
    modules['scripts.Requiem.window_placement']=loadModule('scripts/Requiem/window_placement.lua')
    if realSigns then
        local records={}
        for _,sign in ipairs(birthsignCatalog.all())do
            records[sign.id]={id=sign.id,name=localized(labels,sign.nameKey),
                texture=sign.texture,description='STALE NATIVE DESCRIPTION '..sign.id,spells={sign.spellId}}
        end
        modules['openmw.types'].Player.birthSigns.records=records
        modules['scripts.Requiem.birthsign_catalog']=birthsignCatalog
        state.birthsignRecords=records
    end
    if realSkills then
        -- Supply the native catalogue as engine data; let the actual skill model
        -- perform exclusions, virtual additions, naming and specialization overrides.
        local native={
            combat={'block','armorer','mediumarmor','heavyarmor','bluntweapon','longblade','axe','spear','athletics'},
            magic={'enchant','destruction','alteration','illusion','conjuration','mysticism','restoration','alchemy','unarmored'},
            stealth={'security','sneak','acrobatics','lightarmor','shortblade','marksman','mercantile','speechcraft','handtohand'},
        }
        local nativeNames={
            block={'Блокирование','Block'},armorer={'Оружейник','Armorer'},marksman={'Меткость','Marksman'},
            enchant={'Зачарование','Enchant'},destruction={'Разрушение','Destruction'},alteration={'Изменение','Alteration'},
            illusion={'Иллюзия','Illusion'},conjuration={'Колдовство','Conjuration'},mysticism={'Мистицизм','Mysticism'},
            restoration={'Восстановление','Restoration'},alchemy={'Алхимия','Alchemy'},security={'Взлом','Security'},
            sneak={'Скрытность','Sneak'},speechcraft={'Красноречие','Speechcraft'},
        }
        local records={}
        for specialization,ids in pairs(native)do for _,id in ipairs(ids)do
            local names=nativeNames[id]
            local record={id=id,specialization=specialization,name=names and names[language=='ru' and 1 or 2] or id,
                description=(language=='ru' and 'Нативное описание ' or 'Native description ')..id}
            records[#records+1]=record;records[id]=record
        end end
        assert(#records==27,'Geometry fixture must supply every native skill record')
        modules['openmw.core'].stats={Skill={records=records}}
        local weaponTypes={}
        for index,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
            'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
            'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do weaponTypes[name]=index-1 end
        modules['openmw.types'].Weapon={TYPE=weaponTypes}
        modules['scripts.Requiem.weapon_specializations']=loadModule('scripts/Requiem/weapon_specializations.lua')
        modules['scripts.Requiem.skill_model']=loadModule('scripts/Requiem/skill_model.lua')
        definitions=modules['scripts.Requiem.skill_model'].activeDefinitions(function(key)return labels[key] or key end)
    end
    for index,definition in ipairs(definitions)do
        state.raceSkills[definition.id]=10+index
        state.currentSkills[definition.id]=50+index
    end
    modules['scripts.Requiem.ui_style']=loadModule('scripts/Requiem/ui_style.lua')
    modules['scripts.Requiem.perk_text_layout']=loadModule('scripts/Requiem/perk_text_layout.lua')
    modules['scripts.Requiem.gameplay_input']=loadModule('scripts/Requiem/gameplay_input.lua')
    local gameplayInput=modules['scripts.Requiem.gameplay_input']
    local registerMenu=gameplayInput.registerMenu
    gameplayInput.registerMenu=function(owner,query)
        assert(owner=='RequiemChargenEditor','Section tabs must not create an extra input owner')
        assert(not state.menuQuery,'Register the editor owner only once')
        state.menuQuery=query;registerMenu(owner,query)
    end
    modules['scripts.Requiem.item_picker_ui']=loadModule('scripts/Requiem/item_picker_ui.lua')
    modules['scripts.Requiem.spell_catalog']=require('scripts.Requiem.spell_catalog')
    modules['scripts.Requiem.spell_merchant_stock']=loadModule('scripts/Requiem/spell_merchant_stock.lua')
    modules['scripts.Requiem.spell_buying_rules']=loadModule('scripts/Requiem/spell_buying_rules.lua')
    modules['scripts.Requiem.magic_icons']=require('scripts.Requiem.magic_icons')
    modules['scripts.Requiem.loadout_columns']=loadModule('scripts/Requiem/loadout_columns.lua')
    modules['scripts.Requiem.spell_buying_description']=loadModule('scripts/Requiem/spell_buying_description.lua')
    modules['scripts.Requiem.starting_spell_rules']=loadModule('scripts/Requiem/starting_spell_rules.lua')
    modules['scripts.Requiem.loadout_columns']=loadModule('scripts/Requiem/loadout_columns.lua')
    modules['scripts.Requiem.item_detail_card']=loadModule('scripts/Requiem/item_detail_card.lua')
    modules['scripts.Requiem.spell_picker_ui']=loadModule('scripts/Requiem/spell_picker_ui.lua')
    modules['scripts.Requiem.starting_spell_ui']=loadModule('scripts/Requiem/starting_spell_ui.lua')
    local api=loadModule('scripts/Requiem/chargen_post_editor.lua')
    assert(type(api.engineHandlers.onFrame)=='function','Native name entry must be observed on paused frames')
    local function update(count)
        for _=1,count or 1 do
            state.handler='onFrame';state.frameCalls=state.frameCalls+1
            api.engineHandlers.onFrame()
            if not paused() then
                state.handler='onUpdate';state.updateCalls=state.updateCalls+1
                api.engineHandlers.onUpdate()
            end
            state.handler=nil
        end
    end
    assert(state.menuQuery and not state.menuQuery(),'The Lua editor must initially be closed')
    if state.mode~=nil then
        assert(gameplayInput.blocked(),'A visible native/restored host window must block gameplay shortcuts')
    else
        assert(gameplayInput.allowed(),'An idle closed chargen owner must permit gameplay shortcuts')
    end
    assert(type(api.engineHandlers.onKeyPress)=='function','Terminal hints must expose actual physical-key handling')
    function state.press(name)
        local code=assert(modules['openmw.input'].KEY[name],name)
        state.pressed[code]=true
        return api.engineHandlers.onKeyPress{code=code}
    end
    function state.release(name)
        state.pressed[assert(modules['openmw.input'].KEY[name],name)]=nil
        api.engineHandlers.onFrame()
    end
    if saved then api.engineHandlers.onLoad(saved)
    else
        api.engineHandlers.onInit()
        if profile then
            api.eventHandlers.Requiem_OpenCharacterProfile({profile=profile,silent=silentProfile})
            if silentProfile then
                assert(state.mode==nil and not state.menuQuery() and gameplayInput.allowed(),
                    'Silent bypass confirmation must not claim a UI/input host')
            else
                assert(state.mode==nil and state.menuQuery()and gameplayInput.blocked(),
                    'Active profile flow must block shortcuts before its native host exists')
            end
        else
            api.eventHandlers.Requiem_OpenNativeChargenClassMenu({})
            assert(state.mode=='ChargenClassCreate','Normal creation must first visit native name entry')
            api.engineHandlers.onFrame()
            if expectIdle~='native' then
                state.mode=nil
                for _=1,3 do api.engineHandlers.onFrame()end
                local staged=api.engineHandlers.onSave()
                assert(staged.nativeNameConfirmed and not staged.flowStarted and not state.finished,
                    'Paused-frame observation must stage the native name before a gameplay update opens class choices')
                assert(#state.events==0,'Name entry must not yet release the original class step')
            end
        end
    end
    update(3)
    state.labels=labels;state.api=api;state.picker=modules['scripts.Requiem.item_picker_ui'];state.definitions=definitions
    state.interfaces=interfaces
    state.gameplayInput=gameplayInput
    state.update=update
    if expectIdle=='native' then
        assert(not state.element and state.mode=='ChargenClassCreate' and state.hud==expectedHud,
            'A native name draft must retain its own active window across save/load')
        return state
    end
    if expectIdle then
        assert(not state.element and state.mode==nil and state.hud==expectedHud,'A staged native wait must not reopen the editor')
        return state
    end
    local expectedHost=state.finished and 'Interface' or 'Alchemy'
    assert(state.element and state.mode==expectedHost and not state.hud,
        'The shared editor must open despite the native unfinished-game Interface refusal')
    assert(state.refusedInterface==0,'Do not repeatedly request a host forbidden by native new-game permissions')
    if not state.finished then
        assert(state.pauseTags.RequiemChargenEditor,
            'The hidden Alchemy host needs its own pause without changing gameplay Alchemy policy')
        local updates=state.updateCalls
        local frames=state.frameCalls
        update(3)
        assert(state.updateCalls==updates and state.frameCalls==frames+3 and state.mode=='Alchemy'
            and state.element and not state.element.destroyed,
            'Unfinished class/sign menus must remain rendered while the native host pauses all simulation updates')
    end
    state.mode=nil
    assert(state.menuQuery()and gameplayInput.blocked(),'Visible chargen element must cover delayed host propagation')
    state.mode=expectedHost
    return state
end
local function click(node,mouseButton)node.events.mouseClick({button=mouseButton or 1})end
local function tab(state,id)click(named(state,'classPageTabs.'..id))end
local function saved(state)return state.api.engineHandlers.onSave()end
local function assertValueFits(choice,value)
    local label=choice.content[1]
    assert(value==choice.content[2] and value.props.textAlignH=='End')
    for _,node in ipairs({label,value})do
        assert(node.props.position.x>=0 and node.props.position.y>=0
            and node.props.position.x+node.props.size.x<=choice.props.size.x
            and node.props.position.y+node.props.size.y<=choice.props.size.y,
            'Name and value must both fit their clickable row')
    end
    assert(label.props.position.x+label.props.size.x<value.props.position.x,
        'The live value must not overlap its skill or attribute name')
end
local function assertPreviewValues(state,page)
    local draft=saved(state)
    assert(state.previewCalls>0 and state.lastPreview,'The editor must request a read-only stat preview')
    assert(state.lastPreview.major==table.concat(draft.major,',')
        and state.lastPreview.minor==table.concat(draft.minor,',')
        and state.lastPreview.favored==table.concat(draft.favored,',')
        and state.lastPreview.specialization==draft.specialization,
        'Every preview must use the current draft after changing any choice')
    if page=='favored' then
        for id,base in pairs(state.raceAttributes)do
            local value=named(state,'classFavored.'..id..'.value')
            assertValueFits(named(state,'classFavored.'..id),value)
            local expected=state.previewUsesStartingStats and base+(contains(draft.favored,id)and 10 or 0)
                or state.currentAttributes[id]
            assert(value.type=='Text' and tonumber(value.props.text)==expected,
                'Attribute preview must show one current value including its favored choice')
            assert(value.props.textColor==(contains(draft.favored,id)and state.picker.selectedTextColor or nil))
        end
    else
        for _,definition in ipairs(state.definitions)do
            local id=definition.id
            local major,minor=contains(draft.major,id),contains(draft.minor,id)
            local specialized=definition.specialization==draft.specialization
            local expected=state.previewUsesStartingStats and state.raceSkills[id]+(major and 20 or minor and 10 or 0)
                +(specialized and 5 or 0) or state.currentSkills[id]
            local value=named(state,'classSkill.'..id..'.value')
            assertValueFits(named(state,'classSkill.'..id),value)
            assert(value.type=='Text' and tonumber(value.props.text)==expected,
                'Skill preview must include current Major/Minor and specialization choices')
            assert(value.props.textColor==((major or minor or specialized)and state.picker.selectedTextColor or nil),
                'Specialization must visibly update even otherwise unselected skills')
        end
    end
end
local function draftSignature(state)
    local value=saved(state)
    return table.concat({tostring(value.specialization),table.concat(value.major,','),
        table.concat(value.minor,','),table.concat(value.favored,','),tostring(value.stage)},'|')
end
local function hoverDescription(state,choice,title,description)
    assert(type(description)=='string' and description~='', 'Every choice needs a real description')
    local menu,before=state.element,draftSignature(state)
    assert(choice.events.mouseMove and choice.events.focusLoss,'Choice description needs hover/leave callbacks')
    assert(choice.events.mouseMove({position={x=state.viewport.x-2,y=state.viewport.y-2}})==false)
    local tooltip=assert(state.tooltip,'Hover must create a description tooltip')
    assert(state.element==menu and not menu.destroyed and draftSignature(state)==before,
        'Hover must not replace the menu, select anything or change the draft')
    local layout=tooltip.layout
    assert(layout.name=='sharedItemTooltip' and layout.layer=='RequiemPostChargenEditor',
        'Class descriptions must render above the class editor, on its own layer')
    local position,size=layout.props.position,layout.props.size
    assert(position.x>=0 and position.y>=0 and position.x+size.x<=state.viewport.x
        and position.y+size.y<=state.viewport.y,
        'Tooltip must fit logical layer bounds rather than double-size backing pixels')
    assert(countText(layout,title)==1,'Tooltip title must name the hovered choice')
    local titleNode=assert(walk(layout,function(node)return node.props and node.props.text==title end))
    near(titleNode.props.textSize,18)
    near(layout.props.size.x,500)
    local escaped=description:gsub('#','##')
    local paragraph=assert(walk(layout,function(node)return node.props and node.props.text==escaped end),
        'Tooltip must use the complete canonical description')
    assert(paragraph.props.multiline and paragraph.props.wordWrap and paragraph.props.autoSize==false
        and paragraph.props.textAlignV=='Start','Descriptions must wrap within explicit bounds')
    near(paragraph.props.textSize,16);near(paragraph.props.size.y,280)
    local created=state.created
    choice.events.mouseMove({position={x=state.viewport.x-40,y=state.viewport.y-30}})
    assert(state.tooltip==tooltip and state.created==created and (tooltip.updates or 0)>0,
        'Moving over the same choice should update the tooltip, not recreate it')
    return tooltip
end
local function leaveDescription(state,choice,tooltip)
    assert(choice.events.focusLoss()==false and tooltip.destroyed and state.tooltip==nil,
        'Leaving the choice must remove its tooltip')
end
local function assertSpecializationChoices(state)
    local row=named(state,'classSpecializationChoices')
    assert(row.type=='Flex' and row.props.horizontal==true and #row.content==3,
        'Specializations must form one compact horizontal row')
    near(row.props.gap,8)
    assert(row.props.align=='Center' and row.props.arrange=='Center')
    local width,height=intrinsicSize(row);near(width,814);near(height,34)
    local viewport=named(state,'classChoicesViewport')
    local combined=viewport.content[1]
    assert(parentOf(combined,row)==combined,'Specialization now belongs to the skills page')
    near(row.props.position.x,0);near(row.props.position.y,24)
    near(combined.props.size.x,814)
    near(verticalChildX(viewport,1)+combined.props.size.x/2,viewport.props.size.x/2)
    local selected=saved(state).specialization
    local selectedCount=0
    for index,id in ipairs({'combat','magic','stealth'})do
        local choice=named(state,'classSpecialization.'..id)
        local chosen=id==selected
        assert(choice==row.content[index] and #choice.content==(chosen and 2 or 1),
            'Only the chosen specialization has one selection stripe beside its caption')
        near(choice.template.content[1].props.alpha,chosen and .15 or 0)
        near(choice.props.size.x,266);near(choice.props.size.y,34)
        local text=choice.content[1]
        assert(text.type=='Text' and text.props.textAlignH=='Center')
        assert(text.props.textColor==(chosen and state.picker.selectedTextColor or nil),
            'Specializations use the same selected and ordinary text colors as other choices')
        if chosen then
            local stripe=choice.content[2]
            assert(stripe.type=='Image' and stripe.props.color==state.picker.accentColor
                and stripe.props.propagateEvents,'The shared accent must not intercept choice clicks')
            near(stripe.props.position.x,1);near(stripe.props.position.y,5)
            near(stripe.props.size.x,2);near(stripe.props.size.y,24)
            near(stripe.props.alpha,.95)
            selectedCount=selectedCount+1
        end
    end
    assert(selectedCount==(selected and 1 or 0))
end
local function assertStableLayout(state)
    -- This invariant deliberately works for the previous layout too: compare
    -- rendered blocks across pages, rather than only expecting new node names.
    local page=named(state,'classTabbedPage')
    local editor,pageIndex=parentOf(state.element.layout,page)
    local editorPanel=assert(parentOf(state.element.layout,editor))
    local outer,editorIndex=parentOf(state.element.layout,editorPanel)
    local editorY=verticalChildY(outer,editorIndex)+topPadding(editorPanel)
    local pageY=editorY+verticalChildY(editor,pageIndex)
    local countsIndex=pageIndex==1 and 2 or 1
    local panel=named(state,'chargenPanel')
    local geometry={windowWidth=panel.props.size.x,windowHeight=panel.props.size.y,
        navigationY=pageY+verticalChildY(page,1),bodyY=pageY+verticalChildY(page,2),
        bodyHeight=page.content[2].props.size.y,
        countsY=editorY+verticalChildY(editor,countsIndex),footerY=verticalChildY(outer,#outer.content)}
    if state.stableLayout then
        for _,key in ipairs({'bodyHeight','navigationY','bodyY','countsY','footerY','windowWidth','windowHeight'})do
            assert(math.abs(geometry[key]-state.stableLayout[key])<.001,
                key..' changed while switching pages: '..state.stableLayout[key]..' -> '..geometry[key])
        end
    else state.stableLayout=geometry end
end
local function assertTabs(state,active)
    assert(not state.element.destroyed,table.concat(state.logs,'\n'))
    assertTransparentHost(state)
    assertStableLayout(state)
    if active=='skills' then assertSpecializationChoices(state) end
    assertPreviewValues(state,active)
    local tabs=named(state,'classPageTabs')
    near(tabs.props.size.y,40)
    local page=named(state,'classTabbedPage')
    assert(page.props.autoSize==false and page.props.horizontal==false and page.props.gap==16
        and #page.content==2 and page.content[1]==tabs,
        'Navigation needs its own fixed strip, separated from the fixed page body')
    local pageWidth,pageHeight=intrinsicSize(page)
    near(pageWidth,tabs.props.size.x)
    near(page.content[2].props.size.x,tabs.props.size.x)
    near(pageHeight,406)
    local body=named(state,'classPageBody')
    assert(page.content[2]==body and body.props.autoSize==false)
    near(body.props.size.y,350)
    near(body.template.content[1].props.alpha,state.picker.area({},1,1).template.content[1].props.alpha)
    near(topPadding(body),12)
    local pageContent=named(state,'classPageContent')
    assert(body.content[1]==pageContent and pageContent.props.autoSize==false
        and pageContent.props.horizontal==false and pageContent.props.arrange=='Center'
        and pageContent.props.align=='Start','All pages must share a fixed, top-aligned content area')
    near(pageContent.props.size.x,pageWidth-24);near(pageContent.props.size.y,326)
    near(pageContent.props.gap,12)
    local hint=named(state,'classPageHint')
    assert(pageContent.content[2]==hint and #pageContent.content==2,
        'The explanatory hint belongs below the choice list')
    near(hint.props.size.y,36)
    assert(hint.props.wordWrap and hint.props.multiline,'Long RU/EN hints need a reserved wrapping area')
    local viewport=named(state,'classChoicesViewport')
    assert(pageContent.content[1]==viewport and viewport.props.autoSize==false
        and viewport.props.horizontal==false and viewport.props.arrange=='Center'
        and viewport.props.align=='Center' and #viewport.content==1,
        'Every choice list must be centered horizontally and vertically inside the reserved viewport')
    near(viewport.props.size.x,pageContent.props.size.x);near(viewport.props.size.y,278)
    local choices=viewport.content[1]
    local choicesWidth,choicesHeight=intrinsicSize(choices)
    assert(choicesWidth<=viewport.props.size.x and choicesHeight<=viewport.props.size.y,
        'Every choice must fit in the viewport above the hint without moving navigation')
    local choicesY=verticalChildY(viewport,1)
    near(choicesY,viewport.props.size.y-choicesY-choicesHeight)
    near(choicesY+choicesHeight/2,viewport.props.size.y/2)
    local choicesX=verticalChildX(viewport,1)
    near(choicesX+choicesWidth/2,viewport.props.size.x/2)
    assert(choicesX>=0 and choicesY>=0)
    near(verticalChildY(pageContent,2),viewport.props.size.y+12)
    near(verticalChildY(pageContent,2)+hint.props.size.y,pageContent.props.size.y)
    local editor=assert(walk(state.element.layout,function(node)
        return node.type=='Flex' and node.content and node.content[1]==page
    end))
    assert(editor.props.autoSize==false and #editor.content==2 and editor.props.gap==16
        and editor.content[2].type=='Text' and editor.content[2].props.size.y==24
        and editor.content[2].props.textSize==15,'Selection counts must be secondary text below the page')
    local _,editorHeight=intrinsicSize(editor)
    near(editorHeight,446)
    local editorPanel=assert(parentOf(state.element.layout,editor))
    near(editorPanel.props.size.y,470);near(topPadding(editorPanel),12)
    near(editorPanel.template.content[1].props.alpha,0)
    local outer,editorIndex=parentOf(state.element.layout,editorPanel)
    local editorY=verticalChildY(outer,editorIndex)+topPadding(editorPanel)
    local pageY=editorY+verticalChildY(editor,1)
    local bodyY=pageY+verticalChildY(page,2)
    local nameBlock=named(state,'classNameBlock')
    local nameParent,nameIndex=parentOf(state.element.layout,nameBlock)
    assert(nameParent==outer,'Class name and editor must share the same outer column')
    near(nameBlock.template.content[1].props.alpha,0)
    local classAxis=verticalChildX(outer,nameIndex)+nameBlock.props.size.x/2
    local nameContent=nameBlock.content[1]
    local nameContentX=verticalChildX(outer,nameIndex)+leftPadding(nameBlock)
    near(topPadding(nameBlock),4)
    near(nameContent.props.size.y,26)
    near(nameBlock.props.size.y,34)
    assert(#nameContent.content==1,'Only the actual class name belongs in this block')
    assert(countText(state.element.layout,state.labels.ChargenNativeClassName)==0
        and countText(state.element.layout,state.labels.ChargenNativeClassNameHint)==0,
        'Class creation must omit the redundant name label and native-editor explanation')
    assert(state.labels.ChargenEditorTitle=='Создание класса' or state.labels.ChargenEditorTitle=='Class Creation')
    assert(countText(state.element.layout,state.labels.ChargenEditorTitle)==1)
    for index,label in ipairs(nameContent.content)do
        assert(label.type=='Text' and label.props.textAlignH=='Center')
        near(nameContentX+verticalChildX(nameContent,index)+label.props.size.x/2,classAxis)
    end
    local editorX=verticalChildX(outer,editorIndex)+leftPadding(editorPanel)
    local pageX=editorX+verticalChildX(editor,1)
    local bodyX=pageX+verticalChildX(page,2)
    local pageContentX=bodyX+leftPadding(body)
    local viewportX=pageContentX+verticalChildX(pageContent,1)
    -- Compute actual positions using OpenMW's axes, rather than assuming that
    -- any Center property centers the child on the horizontal axis.
    near(pageX+pageWidth/2,classAxis)
    near(pageX+verticalChildX(page,1)+tabs.props.size.x/2,classAxis)
    near(bodyX+body.props.size.x/2,classAxis)
    near(viewportX+choicesX+choicesWidth/2,classAxis)
    near(pageContentX+verticalChildX(pageContent,2)+hint.props.size.x/2,classAxis)
    near(editorX+verticalChildX(editor,2)+editor.content[2].props.size.x/2,classAxis)
    local panel=named(state,'chargenPanel')
    local positions={panel.props.size.x,panel.props.size.y,
        pageY+verticalChildY(page,1),bodyY,
        bodyY+topPadding(body)+verticalChildY(pageContent,1),
        bodyY+topPadding(body)+verticalChildY(pageContent,2),
        bodyY+topPadding(body)+verticalChildY(pageContent,1)+choicesY+choicesHeight/2,
        editorY+verticalChildY(editor,2),verticalChildY(outer,#outer.content)}
    near(panel.props.size.x,1120);near(panel.props.size.y,820)
    if state.fixedGeometry then
        for index,value in ipairs(positions)do near(value,state.fixedGeometry[index])end
    else state.fixedGeometry=positions end
    local ids={'favored','skills'}
    local keys={favored='ChargenFavoredSidebarTitle',skills='ClassProfileSkillsTab'}
    local activeIndex
    for index,id in ipairs(ids)do if id==active then activeIndex=index end end
    assert(activeIndex,'Unknown active section '..tostring(active))
    local ordered=ids
    assert(#tabs.content==2,'Class creation must have only Favored Attributes and Skills tabs')
    assert(not walk(tabs,function(node)return node.name=='classPageTabs.specialization'end),
        'Specialization must not retain a separate navigation tab')
    assert(tabs.template==nil,'The whole navigation strip must remain transparent')
    local previous
    for index,id in ipairs(ordered)do
        local entry=named(state,'classPageTabs.'..id)
        assert(entry==tabs.content[index],'Order must be previous, current, next around the active section')
        assert(#entry.content==1,'Section entries retain one caption without borders or selection stripes')
        if id==active then
            local template=assert(entry.template,'The active title needs the same background as the list')
            assert(#template.content==2 and template.content[1].type=='Image'
                and template.content[2].external.slot,
                'The active title background must be one flat image and content slot, without borders')
            near(template.content[1].props.alpha,state.picker.selectionAreaAlpha())
            near(template.content[1].props.alpha,body.template.content[1].props.alpha)
            near(topPadding(entry),0);near(leftPadding(entry),0)
            near(template.content[1].props.size.x,0);near(template.content[1].props.size.y,0)
            near(template.content[1].props.relativeSize.x,1);near(template.content[1].props.relativeSize.y,1)
        else
            assert(entry.template==nil,'Neighbor title slots must remain transparent')
        end
        local caption=entry.content[1]
        assert(caption.type=='Text' and caption.props.text==state.labels[keys[id]],
            'All section labels must be visible in the current locale')
        assert(countText(state.element.layout,state.labels[keys[id]])==1,
            'Page headings must appear only in the navigation, without a second title below')
        assert(caption.props.textAlignH=='Center' and caption.props.textAlignV=='Center',
            'Current and neighboring labels must be centered in their own slots')
        near(caption.props.textSize,id==active and 17 or 14)
        assert(caption.props.textColor==(id==active and state.picker.selectedTextColor or state.picker.disabledTextColor),
            'Neighbors use gray text while the current section stays bright')
        near(entry.props.position.y,0)
        near(entry.props.position.y+entry.props.size.y,tabs.props.size.y)
        assert(entry.props.position.x+entry.props.size.x<=tabs.props.size.x+.001)
        if previous then near(entry.props.position.x,previous.props.position.x+previous.props.size.x+8)end
        if id==active then near(entry.props.position.x+entry.props.size.x/2,tabs.props.size.x/2)end
        previous=entry
    end
    assert(not walk(tabs,function(node)
        return node.type=='Image' or node.props and (node.props.text=='<' or node.props.text=='>')
    end),'Title captions must not contain arrows, borders or selection stripes')
end
do
    local small=fixture('ru',nil,nil,true,false,nil,nil,false,{x=640,y=480})
    for _,page in ipairs({'favored','skills'})do
        tab(small,page)
        local panel=named(small,'chargenPanel')
        assert(not walk(panel,function(node)return node.name=='classFooter'end),'Class terminal controls must leave the panel')
        assert(small.hintsShown and named(small,'classContinue'))
        local viewport=named(small,'classChoicesViewport')
        local w,h=intrinsicSize(viewport.content[1])
        assert(w<=viewport.props.size.x and h<=viewport.props.size.y)
    end
    local state=fixture('ru',nil,nil,true)
    tab(state,'skills')
    local element=state.element
    local title=named(state,'classTitle')
    title.events.mousePress({button=1,position={x=100,y=100}})
    title.events.mouseRelease({button=1,position={x=60,y=70}})
    local panel=named(state,'chargenPanel')
    near(panel.props.relativePosition.x*(state.viewport.x-panel.props.size.x),40)
    local grip=named(state,'resizeGrip')
    grip.events.mousePress({button=1,position={x=1100,y=800}})
    grip.events.mouseMove({button=1,position={x=785,y=700}})
    named(state,'resizeGrip').events.mouseRelease({button=1,position={x=780,y=690}})
    panel=named(state,'chargenPanel')
    near(panel.props.size.x,800);near(panel.props.size.y,710)
    near(panel.props.relativePosition.x*(state.viewport.x-panel.props.size.x),40)
    assert(state.element==element and not element.destroyed)
    assert(named(state,'classSkillGrid').props.size.x<750 and #named(state,'classSkillGrid').content==38)
    assert(not walk(panel,function(node)return node.name=='classFooter'end))
    local bottom=panel.props.relativePosition.y*(state.viewport.y-panel.props.size.y)+(panel.props.position and panel.props.position.y or 0)+panel.props.size.y
    assert(bottom<=state.hints.props.position.y-8,'Resized class panel must clear screen-bottom actions')
    click(named(state,'classSpecialization.magic'))
    near(named(state,'chargenPanel').props.size.x,800)
    assertTransparentHost(state)
end
for _,language in ipairs({'ru','en'})do
    local state=fixture(language)
    assertTabs(state,'favored')
    local initial=saved(state)
    assert(#initial.favored==0 and #initial.major==0 and #initial.minor==0 and initial.specialization==nil)
    local created=state.created
    tab(state,'favored');click(named(state,'classPageTabs.skills'),2)
    assert(state.created==created,'Current tab and right mouse clicks must not rebuild or navigate')
    tab(state,'skills');assertTabs(state,'skills')
    for _,id in ipairs({'magic','stealth','combat'})do
        click(named(state,'classSpecialization.'..id));assertTabs(state,'skills')
        assert(saved(state).specialization==id)
    end
    tab(state,'favored');assertTabs(state,'favored')
    local list=named(state,'classFavoredList')
    assert(list.type=='Flex' and list.props.horizontal==false and list.props.align=='Center' and #list.content==7)
    local width,height=intrinsicSize(list);near(width,320);near(height,214)
    assert(height+36+12<=350-12*2,'The full favored list and wrapping hint must fit the common page body')
    local attributes={'strength','intelligence','willpower','agility','speed','endurance','personality'}
    for index,id in ipairs(attributes)do
        local row=named(state,'classFavored.'..id)
        assert(row==list.content[index]);near(row.props.size.x,320);near(row.props.size.y,28)
    end
    click(named(state,'classFavored.strength'));assertPreviewValues(state,'favored')
    click(named(state,'classFavored.personality'));assertPreviewValues(state,'favored')
    click(named(state,'classFavored.agility'));assertPreviewValues(state,'favored')
    assert(#saved(state).favored==2 and not contains(saved(state).favored,'agility'),'The third favored choice must be rejected')
    click(named(state,'classFavored.personality'));assertPreviewValues(state,'favored')
    click(named(state,'classFavored.agility'));assertPreviewValues(state,'favored')
    assert(contains(saved(state).favored,'strength') and contains(saved(state).favored,'agility'))
    for _,id in ipairs({'strength','agility'})do
        local selected=named(state,'classFavored.'..id)
        assert(selected.template.content[1].props.alpha>0 and #selected.content==3
            and selected.content[3].type=='Image' and selected.content[3].props.alpha>0
            and selected.content[1].props.textColor==state.picker.selectedTextColor,
            'Favored attributes retain their existing selected fill, stripe and bright text')
    end
    tab(state,'skills');assertTabs(state,'skills')
    for index=1,6 do
        click(button(state,'Skill '..index));assertPreviewValues(state,'skills')
    end
    local before=saved(state)
    assert(#before.major==3 and #before.minor==3 and before.specialization=='combat')
    tab(state,'favored');assertTabs(state,'favored')
    tab(state,'skills');assertTabs(state,'skills')
    local after=saved(state)
    assert(table.concat(before.major)==table.concat(after.major) and table.concat(before.minor)==table.concat(after.minor)
        and table.concat(before.favored)==table.concat(after.favored),'Section navigation must preserve every draft choice')
    local resumed=fixture(language,nil,after)
    assertTabs(resumed,'favored')
    assert(table.concat(saved(resumed).favored)==table.concat(after.favored),'Current save/load must retain the draft')
    local hoveredSkill=named(state,'classSkill.skill1')
    local transitionTooltip=hoverDescription(state,hoveredSkill,state.definitions[1].name,state.definitions[1].description)
    local continue=button(state,state.labels.ChargenContinue)
    click(continue)
    assert(transitionTooltip.destroyed and not state.tooltip,'Confirming the class must remove its tooltip')
    hoveredSkill.events.mouseMove({position={x=100,y=100}})
    assert(not state.tooltip,'A stale class hover must not reopen a closed class editor')
    assert(saved(state).classConfirmed and not saved(state).flowStarted and not saved(state).completed)
    assert(#state.applied==0 and #state.events==1 and state.events[1].name=='Requiem_NativeChargenClassCreated',
        'Class choices release only the held original class step; starting stats wait for native completion')
    assert(state.mode==nil and state.hud and state.element.destroyed and state.removedHost=='Alchemy')
    assert(not state.pauseTags.RequiemChargenEditor,'Class confirmation releases the editor pause')
    click(continue);state.update(3)
    assert(#state.events==1 and #state.applied==0,'Repeated class confirmation must not release twice')
    assert(not state.finished,'The custom class screen must complete during native creation')
    state.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    state.update(3)
    assert(saved(state).stage=='birthsign' and saved(state).flowStarted and #state.applied==0,
        'Only the original birthsign-stage request opens our separate sign picker')
    assertTransparentHost(state)
    assert(table.concat(saved(state).major)==table.concat(after.major))
    local debug=fixture(language,seed)
    tab(debug,'favored');tab(debug,'skills')
    local closingChoice=named(debug,'classSkill.skill1')
    local closingTooltip=hoverDescription(debug,closingChoice,debug.definitions[1].name,debug.definitions[1].description)
    click(button(debug,debug.labels.ClassProfileConfirm))
    assert(#debug.applied==1 and debug.applied[1].stats==false and debug.applied[1].name=='Tester')
    assert(debug.grants==1 and debug.mode==nil and debug.hud and debug.element.destroyed
        and debug.removedHost=='Interface',
        'Profile-only confirmation must restore the host/HUD and grant through the existing owner once')
    assert(saved(debug).completed and #debug.events==0,'Profile-only completion must never request Birthsign')
    assert(closingTooltip.destroyed and not debug.tooltip,'Closing the profile must remove the tooltip')
    closingChoice.events.mouseMove({position={x=100,y=100}})
    assert(not debug.tooltip,'A stale hover must not resurrect a closed editor tooltip')
end
for _,language in ipairs({'ru','en'})do
    local state=fixture(language,nil,nil,true)
    tab(state,'skills');assertTabs(state,'skills')
    local specificationKeys={combat='ClassProfileCombat',magic='ClassProfileMagic',stealth='ClassProfileStealth'}
    for _,id in ipairs({'combat','magic','stealth'})do
        local choice=named(state,'classSpecialization.'..id)
        local key=specificationKeys[id]
        local tooltip=hoverDescription(state,choice,state.labels[key],state.labels[key..'Description'])
        leaveDescription(state,choice,tooltip)
    end
    local old=named(state,'classSpecialization.combat')
    local tip=hoverDescription(state,old,state.labels.ClassProfileCombat,state.labels.ClassProfileCombatDescription)
    click(old)
    assert(tip.destroyed and not state.tooltip,'Choosing a specialization must clear its old tooltip')
    old.events.mouseMove({position={x=200,y=200}})
    assert(not state.tooltip,'A hover from the previous menu generation must be ignored')
    local current=named(state,'classSpecialization.magic')
    tip=hoverDescription(state,current,state.labels.ClassProfileMagic,state.labels.ClassProfileMagicDescription)
    old.events.focusLoss()
    assert(state.tooltip==tip and not tip.destroyed,'A stale leave must not hide a newer tooltip')
    tab(state,'favored')
    assert(tip.destroyed and not state.tooltip,'Changing pages must clear the old tooltip')
    current.events.mouseMove({position={x=200,y=200}})
    assert(not state.tooltip)
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        local choice=named(state,'classFavored.'..id)
        local key='Attribute'..id:gsub('^%l',string.upper)
        tip=hoverDescription(state,choice,state.labels[key],state.labels[key..'DescriptionRequiem'])
        leaveDescription(state,choice,tip)
    end
    tab(state,'skills')
    for _,definition in ipairs(state.definitions)do
        local choice=named(state,'classSkill.'..definition.id)
        tip=hoverDescription(state,choice,definition.name,definition.description)
        leaveDescription(state,choice,tip)
    end
    local resetting=named(state,'classSkill.'..state.definitions[1].id)
    tip=hoverDescription(state,resetting,state.definitions[1].name,state.definitions[1].description)
    click(button(state,state.labels.ClassProfileReset))
    assert(tip.destroyed and not state.tooltip,'Reset must clear the previous tooltip')
    assertTabs(state,'favored');tab(state,'skills');assertTabs(state,'skills')
    resetting.events.mouseMove({position={x=200,y=200}})
    assert(not state.tooltip)
end
for _,language in ipairs({'ru','en'})do
    local state=fixture(language,nil,nil,true)
    local counts={combat=0,magic=0,stealth=0}
    for _,def in ipairs(state.definitions)do counts[def.specialization]=counts[def.specialization]+1 end
    assert(#state.definitions==19 and counts.combat==6 and counts.magic==7 and counts.stealth==6,
        'Geometry must cover the actual 19-skill catalogue, including the longest seven-row column')
    for _,page in ipairs({'favored','skills','favored','skills','favored','skills'})do
        tab(state,page);assertTabs(state,page)
        if page=='skills' then
            local combined=named(state,'classSkillsChoices')
            local cw,ch=intrinsicSize(combined);near(cw,814);near(ch,262)
            local grid=named(state,'classSkillGrid')
            local width,height=intrinsicSize(grid);near(width,814);near(height,196)
            near(grid.props.position.x,0);near(grid.props.position.y,66)
            local buttons=0
            for _,child in ipairs(grid.content)do
                local x,y=child.props.position.x,child.props.position.y
                local childWidth,childHeight=intrinsicSize(child)
                assert(x>=0 and y>=0 and x+childWidth<=width and y+childHeight<=height,
                    'Every real skill row and column header must fit the fixed grid')
                if child.events and child.events.mouseClick then buttons=buttons+1 end
            end
            assert(buttons==19,'All 19 skills must remain selectable')
            for _,def in ipairs(state.definitions)do button(state,def.name)end
        end
    end
end
-- Values follow choices in both directions; preview calls must never commit or
-- mutate the current actor values, even when the native class stage is unfinished.
for _,language in ipairs({'ru','en'})do
    local state=fixture(language)
    local currentAttributes,currentSkills={},{}
    for id,value in pairs(state.currentAttributes)do currentAttributes[id]=value end
    for id,value in pairs(state.currentSkills)do currentSkills[id]=value end
    click(named(state,'classFavored.strength'));assertPreviewValues(state,'favored')
    click(named(state,'classFavored.strength'));assertPreviewValues(state,'favored')
    tab(state,'skills')
    click(named(state,'classSpecialization.combat'));assertPreviewValues(state,'skills')
    click(named(state,'classSkill.skill1'));assertPreviewValues(state,'skills')
    assert(tonumber(named(state,'classSkill.skill1.value').props.text)==state.raceSkills.skill1+25)
    click(named(state,'classSkill.skill1'));assertPreviewValues(state,'skills')
    assert(contains(saved(state).minor,'skill1') and not contains(saved(state).major,'skill1'))
    assert(tonumber(named(state,'classSkill.skill1.value').props.text)==state.raceSkills.skill1+15)
    click(named(state,'classSkill.skill1'));assertPreviewValues(state,'skills')
    assert(not contains(saved(state).minor,'skill1'))
    assert(tonumber(named(state,'classSkill.skill1.value').props.text)==state.raceSkills.skill1+5)
    click(named(state,'classSpecialization.magic'));assertPreviewValues(state,'skills')
    assert(tonumber(named(state,'classSkill.skill1.value').props.text)==state.raceSkills.skill1
        and tonumber(named(state,'classSkill.skill3.value').props.text)==state.raceSkills.skill3+5,
        'Changing specialization must both remove its old bonus and add the new one')
    click(button(state,state.labels.ClassProfileReset));assertTabs(state,'favored')
    tab(state,'skills');assertTabs(state,'skills')
    assert(saved(state).specialization==nil)
    for id,value in pairs(currentAttributes)do assert(state.currentAttributes[id]==value)end
    for id,value in pairs(currentSkills)do assert(state.currentSkills[id]==value)end
    assert(#state.applied==0 and #state.events==0 and state.grants==0,
        'Previewing and resetting must not apply stats, release a native stage or grant points')
    local debug=fixture(language,seed)
    assertPreviewValues(debug,'favored')
    tab(debug,'skills');assertPreviewValues(debug,'skills')
    click(named(debug,'classSpecialization.magic'));assertPreviewValues(debug,'skills')
    click(named(debug,'classSkill.skill1'));assertPreviewValues(debug,'skills')
    assert(#debug.applied==0,'Debug profile preview must not rewrite current stats')
end
-- Cleanup applies only to presentation separators, not canonical prose/IDs or
-- the player's actual name. The later description rewrite is a separate task.
for _,language in ipairs({'ru','en'})do
    local profile={majorSkills=seed.majorSkills,minorSkills=seed.minorSkills,
        favoredAttributes=seed.favoredAttributes,specialization=seed.specialization,className='Forge __ Scholar'}
    local state=fixture(language,profile)
    local source='First __ second\n_____\nThird #ABCDEF key_like_this'
    local cleaned='First  second\nThird #ABCDEF key_like_this'
    state.labels.AttributeStrengthDescriptionRequiem=source
    state.labels.ChargenClassDescription='Intro __ Detail\n___\nTail key_like_this'
    tab(state,'skills');tab(state,'favored')
    assert(countText(state.element.layout,'Intro  Detail\nTail key_like_this')==1,
        'Window captions must remove underscore separator runs and divider lines')
    assert(countText(state.element.layout,'Forge __ Scholar')==1,
        'A user-supplied class name must remain verbatim')
    local choice=named(state,'classFavored.strength')
    local tooltip=hoverDescription(state,choice,state.labels.AttributeStrength,cleaned)
    leaveDescription(state,choice,tooltip)
    assert(state.labels.AttributeStrengthDescriptionRequiem==source,
        'Description cleanup must not overwrite the canonical source text')
    state.definitions[1].description=source
    tab(state,'skills')
    choice=named(state,'classSkill.skill1')
    tooltip=hoverDescription(state,choice,state.definitions[1].name,cleaned)
    leaveDescription(state,choice,tooltip)
    assert(state.definitions[1].description==source)
end
-- The native creation script owns stage timing; our class/sign views must
-- remain separate from the final gameplay-profile application.
local function completeDraft(state)
    tab(state,'skills')
    click(named(state,'classSpecialization.combat'))
    tab(state,'favored')
    click(named(state,'classFavored.strength'));click(named(state,'classFavored.personality'))
    tab(state,'skills')
    for index=1,6 do click(button(state,'Skill '..index))end
end
local function eventCount(state,name)
    local count=0
    for _,entry in ipairs(state.events)do if entry.name==name then count=count+1 end end
    return count
end
for _,language in ipairs({'ru','en'})do
    local naming=fixture(language,nil,nil,nil,'native')
    local nativeSave=saved(naming)
    assert(nativeSave.nativeFirstActive and not nativeSave.nativeNameConfirmed and not nativeSave.flowStarted)
    local resumedName=fixture(language,nil,nativeSave,nil,'native')
    assert(saved(resumedName).nativeFirstActive and #resumedName.events==0)
    resumedName.mode=nil
    for _=1,2 do resumedName.api.engineHandlers.onFrame()end
    assert(not saved(resumedName).nativeNameConfirmed,'A restored name draft still requires a stable native exit')
    resumedName.api.engineHandlers.onFrame()
    assert(saved(resumedName).nativeNameConfirmed and not saved(resumedName).flowStarted)
    resumedName.update(3)
    assertTabs(resumedName,'favored')
    assert(#resumedName.events==0 and not resumedName.finished)
    local state=fixture(language)
    assert(not state.finished and saved(state).nativeNameConfirmed and not saved(state).classConfirmed)
    local firstElement=state.element
    state.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    state.api.eventHandlers.Requiem_OpenNativeChargenClassMenu({})
    state.update(2)
    assert(state.element==firstElement and saved(state).stage=='class' and not saved(state).classConfirmed,
        'Out-of-order sign/native-name requests must not interrupt active class choices')
    completeDraft(state)
    state.rejectStage=true
    click(button(state,state.labels.ChargenContinue))
    assert(not saved(state).classConfirmed and #state.stagedProfiles==0 and #state.events==0
        and saved(state).flowStarted,
        'A failed profile staging owner must retain the editable draft and native hold')
    state.rejectStage=false
    click(button(state,state.labels.ChargenContinue))
    local staged=saved(state)
    assert(staged.classConfirmed and not staged.birthsignConfirmed and not staged.completed and not staged.flowStarted)
    assert(#state.applied==0 and state.grants==0 and eventCount(state,'Requiem_NativeChargenClassCreated')==1)
    assert(#state.stagedProfiles==1 and state.stagedProfiles[1].name=='Native',
        'Class Continue must confirm the real draft in the existing leveling owner before native release')
    state.update(5)
    assert(#state.applied==0 and state.element.destroyed and state.mode==nil,
        'Waiting for the native sign stage must not reopen class or apply starting stats')
    local wait=fixture(language,nil,staged,nil,true)
    assert(saved(wait).classConfirmed and not saved(wait).flowStarted and #wait.events==0)
    wait.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    wait.update(3)
    assert(saved(wait).birthsignStepActive and saved(wait).stage=='birthsign' and not wait.finished)
    click(button(wait,'Sign A'))
    local selected=saved(wait)
    assert(selected.birthsign=='sign_alpha')
    local selectedElement=wait.element
    wait.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    wait.update(2)
    assert(wait.element==selectedElement and saved(wait).birthsign=='sign_alpha',
        'A repeated stage request must preserve the sign draft and its active view')
    click(button(wait,wait.labels.ChargenBack));assertTabs(wait,'skills')
    assert(saved(wait).birthsignStepActive and saved(wait).classConfirmed)
    click(button(wait,wait.labels.ChargenContinue))
    assert(saved(wait).stage=='birthsign' and eventCount(wait,'Requiem_NativeChargenClassCreated')==0,
        'Birthsign Back/class Continue must not release the original class step again')
    assert(#wait.stagedProfiles==1,'Back/class Continue updates the same staged profile')
    assert(saved(wait).birthsign=='sign_alpha','Returning from class review preserves the selected sign')
    local finish=button(wait,wait.labels.ChargenFinish)
    click(finish)
    assert(eventCount(wait,'Requiem_ApplyBirthSign')==1 and #wait.applied==0)
    local request=wait.events[#wait.events]
    assert(request.name=='Requiem_ApplyBirthSign' and request.data.id=='sign_alpha' and request.data.nativeStage==true)
    local pending=wait.element
    click(finish);click(button(wait,'Sign B'));click(button(wait,wait.labels.ChargenBack))
    assert(eventCount(wait,'Requiem_ApplyBirthSign')==1 and wait.element==pending
        and saved(wait).stage=='birthsign' and saved(wait).birthsign=='sign_alpha',
        'Pending birthsign application must reject repeats and class/sign draft mutations')
    wait.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_beta',nativeStage=true})
    wait.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_alpha',nativeStage=false})
    assert(not saved(wait).birthsignConfirmed and wait.mode=='Alchemy',
        'A mismatched id or non-native receipt cannot complete the requested sign stage')
    local pendingSave=saved(wait)
    assert(pendingSave.awaitingBirthSign and pendingSave.pendingBirthSign=='sign_alpha')
    local pendingLoad=fixture(language,nil,pendingSave)
    assert(saved(pendingLoad).birthsign=='sign_alpha' and saved(pendingLoad).stage=='birthsign'
        and saved(pendingLoad).awaitingBirthSign)
    assert(eventCount(pendingLoad,'Requiem_ApplyBirthSign')==1,
        'A current pending save must replay its exact sign request once to recover a lost receipt')
    local replay=pendingLoad.events[#pendingLoad.events]
    assert(replay.data.id=='sign_alpha' and replay.data.nativeStage==true)
    click(button(pendingLoad,pendingLoad.labels.ChargenFinish));pendingLoad.update(3)
    assert(eventCount(pendingLoad,'Requiem_ApplyBirthSign')==1,
        'Pending resume must not repeatedly apply the sign or accept another manual submission')
    pendingLoad.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_beta',nativeStage=true})
    assert(not saved(pendingLoad).birthsignConfirmed and saved(pendingLoad).awaitingBirthSign)
    pendingLoad.api.eventHandlers.Requiem_BirthSignApplied({ok=false,id='sign_alpha',nativeStage=true,reason='modeled failure'})
    assert(not saved(pendingLoad).birthsignConfirmed and pendingLoad.mode=='Alchemy')
    click(button(pendingLoad,pendingLoad.labels.ChargenFinish))
    pendingLoad.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_alpha',nativeStage=true})
    local beforeNativeFinish=saved(pendingLoad)
    assert(beforeNativeFinish.birthsignConfirmed and beforeNativeFinish.classConfirmed
        and not beforeNativeFinish.completed and not beforeNativeFinish.flowStarted)
    assert(#pendingLoad.applied==0 and pendingLoad.grants==0 and pendingLoad.mode==nil
        and pendingLoad.removedHost=='Alchemy'
        and pendingLoad.hud and pendingLoad.element.destroyed,
        'The original sign step must close without applying a premature gameplay profile')
    assert(not pendingLoad.pauseTags.RequiemChargenEditor,'Sign completion releases the same owned pause')
    pendingLoad.update(4)
    assert(#pendingLoad.applied==0)

    -- Actual paper pickup commits stats and makes gameplay/XP ready, before exit.
    -- Funding may happen under a native prompt; no automatic opening follows.
    local early=fixture(language,nil,beforeNativeFinish,nil,true)
    early.allowedWindows.Stats='Stats';early.update(2)
    assert(early.grants==0 and early.perkShows==0 and not saved(early).tutorialPerksGranted,
        'Stats alone must not award or open tutorial perks before the papers')
    early.allowedWindows.Inventory='Inventory';early.update(2)
    assert(#early.applied==0 and early.grants==0 and not early.gameplayReady and not saved(early).completed,
        'Opening the papers enables Inventory before pickup and must not commit the profile')
    early.paperCount=1;early.mode='Dialogue';early.rejectGrant=true
    early.update(1)
    assert(early.grants==0 and not saved(early).tutorialPerksGranted
        and #early.applied==1 and saved(early).completed and early.gameplayReady and not early.finished,
        'Paper pickup commits stats in simulation; a failed currency owner leaves only funding pending')
    early.rejectGrant=false;early.update(3)
    assert(early.grants==1 and saved(early).tutorialPerksGranted and early.perkShows==0
        and early.mode=='Dialogue' and #early.applied==1 and not early.finished,
        'Funding retries after commit without applying stats again or replacing the native prompt')
    local funded=saved(early)
    local resumedPerks=fixture(language,nil,funded,nil,true)
    resumedPerks.allowedWindows.Inventory='Inventory';resumedPerks.update(2)
    assert(resumedPerks.grants==0 and resumedPerks.perkShows==0
        and (resumedPerks.perkShowAttempts or 0)==0 and resumedPerks.mode==nil
        and resumedPerks.gameplayReady and not resumedPerks.finished and resumedPerks.paperCount==0,
        'Current-load readiness survives after the captain removes papers, before native completion')
    resumedPerks.mode='Dialogue';resumedPerks.update(2)
    assert(resumedPerks.mode=='Dialogue' and resumedPerks.perkShows==0,
        'The native tutorial keeps focus after perks become available')
    resumedPerks.mode=nil;resumedPerks.update(3)
    assert(resumedPerks.mode==nil and resumedPerks.perkShows==0 and resumedPerks.grants==0
        and #resumedPerks.messages==0 and #resumedPerks.applied==0,
        'Closing a tutorial prompt must not force the available perk menu open')
    resumedPerks.finished=true;resumedPerks.update(2)
    assert(#resumedPerks.applied==0 and resumedPerks.grants==0 and resumedPerks.perkShows==0
        and #resumedPerks.messages==0 and saved(resumedPerks).completed,
        'Final native completion cannot reapply stats/reset progress or repeat the perk handoff')
    local handedOff=fixture(language,nil,saved(resumedPerks),nil,true)
    handedOff.allowedWindows.Inventory='Inventory';handedOff.update(3)
    assert(handedOff.perkShows==0 and handedOff.grants==0 and #handedOff.applied==0,
        'Current save/load never causes another opening, grant or stat commit')

    local postSign=fixture(language,nil,beforeNativeFinish,nil,true)
    postSign.allowedWindows.Inventory='Inventory';postSign.paperCount=1
    postSign.rejectApply=true
    postSign.update(1)
    assert(#postSign.applied==0 and postSign.grants==0 and not saved(postSign).completed and not postSign.gameplayReady,
        'A failed paper commit must retain the staged draft without granting points or unlocking gameplay')
    postSign.rejectApply=false
    postSign.update(3)
    assert(#postSign.applied==1 and postSign.applied[1].stats==true and postSign.applied[1].name=='Native'
        and postSign.grants==1 and saved(postSign).completed and #postSign.messages==1 and not postSign.finished,
        'Paper retry applies the validated starting profile and funds once; no completion popup')
    postSign.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_alpha',nativeStage=true})
    postSign.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    postSign.update(5)
    assert(#postSign.applied==1 and postSign.grants==1 and not postSign.element,
        'Completed native creation cannot reopen sign/class or reapply stats from stale requests')
    local signature=draftSignature(postSign)
    local created=postSign.created
    postSign.api.eventHandlers.Requiem_OpenCharacterProfile({profile=seed})
    postSign.update(3)
    local normalDone=saved(postSign)
    assert(normalDone.completed and normalDone.nativeNameConfirmed and normalDone.classConfirmed
        and normalDone.birthsignConfirmed and not normalDone.profileOnly and not normalDone.flowStarted
        and postSign.created==created and not postSign.element and draftSignature(postSign)==signature,
        'A late queued debug profile event must not reopen/reset completed normal creation')
    assert(#postSign.applied==1 and postSign.grants==1)
    local completed=fixture(language,nil,normalDone,nil,true)
    completed.api.eventHandlers.Requiem_OpenCharacterProfile({profile=seed})
    completed.update(3)
    local loadedDone=saved(completed)
    assert(#completed.applied==0 and completed.grants==0 and not completed.element and completed.created==0,
        'Current completed save must not grant/apply again or reopen from a late debug event')
    assert(loadedDone.completed and loadedDone.nativeNameConfirmed and loadedDone.classConfirmed
        and loadedDone.birthsignConfirmed and not loadedDone.profileOnly and not loadedDone.flowStarted
        and draftSignature(completed)==signature)
end
-- A console/system overlay keeps focus even after the host restore timeout.
-- The custom layer is above InputBlocker, so its shield must leave that overlay
-- usable and stale class callbacks must no longer act while it is obscured.
for _,language in ipairs({'ru','en'})do
    local state=fixture(language)
    click(named(state,'classFavored.strength'))
    local previous=state.element
    local stale=named(state,'classFavored.strength')
    local staleReset=button(state,state.labels.ClassProfileReset)
    local staleTab=named(state,'classPageTabs.skills')
    local signature=draftSignature(state)
    local calls=#state.setModeCalls
    local created=state.created
    local updates=state.updateCalls
    state.mode='Console'
    state.update(45)
    assert(state.mode=='Console' and #state.setModeCalls==calls and state.updateCalls==updates,
        'Paused UI frame work must not clear a foreign console or force its own host above it')
    assert(state.pauseTags.RequiemChargenEditor,'A temporary foreign overlay retains the existing editor pause')
    assert(previous.destroyed and saved(state).flowStarted and draftSignature(state)==signature,
        'Hide only the input shield while preserving the draft under a foreign menu')
    click(stale)
    assert(draftSignature(state)==signature and state.created==created,
        'An obscured old class callback cannot mutate the draft or rebuild over the foreign menu')
    click(staleReset)
    assert(draftSignature(state)==signature and state.created==created,
        'An obscured old footer callback cannot reset or rebuild the draft')
    click(staleTab)
    assert(draftSignature(state)==signature and state.created==created,
        'An obscured old navigation callback cannot rebuild over the foreign menu')
    state.mode='Alchemy';state.update(2)
    assert(state.element~=previous and not state.element.destroyed and #state.setModeCalls==calls,
        'Returning to the existing native host must rebuild UI without replacing the menu stack')
    state.mode=nil;state.update(35)
    assert(state.mode=='Alchemy' and state.setModeCalls[#state.setModeCalls]=='Alchemy'
        and state.element and not state.element.destroyed and state.refusedInterface==0,
        'Only a missing unfinished-game host should be restored, using the permitted native mode')
    state.pauseTags.ForeignSystemPause=true
    state.mode='Console';state.api.engineHandlers.onInactive()
    assert(state.mode=='Console' and state.removedHost=='Alchemy',
        'Inactive cleanup removes only the owned Alchemy host and leaves the foreign overlay alone')
    assert(not state.pauseTags.RequiemChargenEditor and state.pauseTags.ForeignSystemPause,
        'Inactive cleanup releases only its named pause and preserves another system pause')
end
-- The engine may save its HUD as hidden while our active editor owns it. The
-- original visibility must survive that save, including an explicitly false one.
for _,language in ipairs({'ru','en'})do
    for _,visibleBefore in ipairs({true,false})do
        local active=fixture(language,nil,nil,nil,nil,visibleBefore)
        completeDraft(active)
        local draft=saved(active)
        assert(active.hud==false and draft.previousHudVisible==visibleBefore)
        local resumed=fixture(language,nil,draft,nil,nil,false,'Alchemy')
        assert(resumed.hud==false and saved(resumed).previousHudVisible==visibleBefore,
            'Loading a hidden-HUD editor must preserve the saved visibility instead of recapturing false')
        assert(draft.activeHostMode=='Alchemy' and resumed.removedModes[1]=='Alchemy'
            and resumed.setModeCalls[1]=='Alchemy',
            'A restored native host must be reacquired with its window hidden in the new Lua context')
        assert(resumed.pauseEvents[1].name=='Unpause' and resumed.pauseEvents[2].name=='Pause'
            and #resumed.pauseEvents==2 and resumed.pauseTags.RequiemChargenEditor,
            'A current active-host load releases the saved tag then acquires it once with the restored editor')
        click(button(resumed,resumed.labels.ChargenContinue))
        assert(saved(resumed).classConfirmed and resumed.mode==nil and resumed.hud==visibleBefore,
            'Class confirmation after an active-UI save must restore the original HUD visibility')
        assert(not resumed.pauseTags.RequiemChargenEditor and resumed.pauseEvents[3].name=='Unpause')
    end
end
for _,language in ipairs({'ru','en'})do
    local debug=fixture(language,seed)
    local draft=saved(debug)
    assert(draft.activeHostMode=='Interface' and draft.profileOnly)
    local resumed=fixture(language,nil,draft,nil,nil,false,'Interface')
    assert(resumed.finished and resumed.mode=='Interface' and resumed.removedModes[1]=='Interface'
        and resumed.setModeCalls[1]=='Interface' and resumed.refusedInterface==0,
        'A finished debug profile retains and safely reacquires its ordinary Interface host')
    click(button(resumed,resumed.labels.ClassProfileConfirm))
    assert(resumed.removedHost=='Interface' and resumed.mode==nil and resumed.hud
        and #resumed.applied==1 and resumed.applied[1].stats==false and resumed.grants==1)
end
-- Every canonical sign uses the same single-column selection layout and full
-- authored effect prose. Supplying real sign spell IDs but no core.magic also
-- catches accidental return to icon/native-spell effect rendering.
for _,language in ipairs({'ru','en'})do
    local before=fixture(language)
    completeDraft(before)
    click(button(before,before.labels.ChargenContinue))
    local staged=saved(before)
    local profiles=birthsignCatalog.all()
    assert(#profiles==13)
    for _,viewport in ipairs({{x=640,y=480},{x=800,y=600},{x=1024,y=768},{x=1280,y=900}})do
        local state=fixture(language,nil,staged,nil,true,nil,nil,true,viewport)
        state.api.eventHandlers.Requiem_OpenBirthsignMenu({})
        state.update(3)
        assertTransparentHost(state)
        local panel=named(state,'chargenPanel')
        assert(panel.props.size.x<=viewport.x-40 and panel.props.size.y<=viewport.y-40,
            'The sign panel must retain logical viewport margins, including Retina layers')
        local title=named(state,'birthsignTitle')
        assert(title.props.text==(language=='ru' and 'Знак рождения' or 'Birthsign'))
        assert(countText(state.element.layout,title.props.text)==1,
            'Only the concise birthsign title should appear')
        for _,key in ipairs({'ChargenBirthsignChoose','ChargenBirthsignSubtitle',
            'ChargenBirthsignAbilities','ChargenBirthsignEffectHint'})do
            assert(countText(state.element.layout,state.labels[key])==0,
                'The sign window must omit redundant headings and icon-hover instructions: '..key)
        end
        local body=named(state,'birthsignBody')
        assert(body.type=='Flex' and body.props.horizontal==true and #body.content==2)
        assert(body.content[1]==named(state,'birthsignListPanel') and body.content[2]==named(state,'birthsignDetails'))
        local bodyWidth,bodyHeight=intrinsicSize(body)
        assert(bodyWidth<=panel.props.size.x-36 and bodyHeight<=panel.props.size.y-80,
            'Both sign list and effect prose must fit the panel body')
        local list=named(state,'birthsignList')
        assert(list.type=='Flex' and list.props.horizontal==false and #list.content==13,
            'All thirteen signs must form one vertical list, without a second column')
        local records={}
        for _,record in pairs(state.birthsignRecords)do records[#records+1]=record end
        table.sort(records,function(a,b)return a.name<b.name end)
        local x,previousBottom
        for index,record in ipairs(records)do
            local choice=named(state,'birthsignChoice.'..record.id)
            assert(list.content[index]==choice and countText(choice,record.name)==1,
                'Keep every localized native sign exactly once in stable name order')
            local rowX=verticalChildX(list,index)
            local rowY=verticalChildY(list,index)
            local width,height=intrinsicSize(choice)
            if x then near(rowX,x)else x=rowX end
            assert(not previousBottom or rowY>=previousBottom,
                'Vertical sign hit targets must not overlap')
            previousBottom=rowY+height
            assert(width<=list.props.size.x and previousBottom<=list.props.size.y+.001)
        end
        assert(not walk(panel,function(node)return node.name=='birthsignFooter'end),
            'Birthsign actions belong to the screen-bottom strip')
        assert(named(state,'birthsignBack') and named(state,'birthsignFinish') and state.hintsShown)
        local bottom=panel.props.relativePosition.y*(state.viewport.y-panel.props.size.y)
            +(panel.props.position and panel.props.position.y or 0)+panel.props.size.y
        assert(bottom<=state.hints.props.position.y-8,'Sign panel must clear the full screen-bottom strip')
        assert(named(state,'birthsignDescription').props.text=='',
            'No selection means no duplicate Choose birthsign prompt in the description')
        for _,profile in ipairs(profiles)do
            local choice=named(state,'birthsignChoice.'..profile.id)
            click(choice)
            local description=named(state,'birthsignDescription')
            local expected=localized(state.labels,profile.descriptionKey,profile.params)
            assert(description.type=='TextEdit' and description.props.readOnly
                and description.props.multiline and description.props.wordWrap)
            assert(description.props.text==expected and not description.props.text:find('{[%w_]+}'),
                'Each sign must show its complete canonical text with current configured values: '..profile.id)
            local descriptionHost=assert(parentOf(state.element.layout,description))
            local position,size=description.props.position,description.props.size
            assert(position.x>=0 and position.y>=0 and size.x>0 and size.y>0
                and position.x+size.x<=descriptionHost.props.size.x
                and position.y+size.y<=descriptionHost.props.size.y,
                'The full scrollable description viewport must remain inside its details host')
            assert(not description.props.text:find('STALE NATIVE DESCRIPTION',1,true))
            local details=named(state,'birthsignDetails')
            local artwork=named(state,'birthsignArtwork')
            assert(artwork.type=='Image' and artwork.props.resource.path==
                ('textures/'..profile.texture:gsub('\\','/'):gsub('%.[^./]+$','.dds')),
                'Each sign uses its original native picture with DDS resolution through the VFS')
            local artPosition,artSize=artwork.props.position,artwork.props.size
            assert(artPosition.x>=0 and artPosition.y>=0
                and artPosition.x+artSize.x<=descriptionHost.props.size.x
                and artPosition.y+artSize.y<description.props.position.y,
                'The original sign picture fits its host above the readable full effect description')
            assert(not walk(details,function(node)
                return node.type=='Image' and node~=artwork or node.events and node.events.mouseMove~=nil
            end),'Only sign artwork is allowed; effects remain ordinary text without icons or hover-only content')
            local signature=draftSignature(state)
            local current=state.element
            click(choice)
            assert(draftSignature(state)==signature and state.element==current,
                'A queued old sign click must not replace the current text/selection')
        end
        assert(#state.applied==0 and eventCount(state,'Requiem_ApplyBirthSign')==0,
            'Reading all effects must never apply a sign or starting stats')
        state.missingArtwork=true
        click(named(state,'birthsignChoice.'..profiles[1].id))
        assert(not walk(named(state,'birthsignDetails'),function(node)return node.type=='Image'end)
            and named(state,'birthsignDescription').props.text==localized(state.labels,profiles[1].descriptionKey,profiles[1].params),
            'Missing original artwork retains the complete readable description without copying assets')
        local selected=saved(state).birthsign
        click(button(state,state.labels.ChargenFinish))
        assert(saved(state).awaitingBirthSign and eventCount(state,'Requiem_ApplyBirthSign')==1)
        local current=state.element
        click(named(state,'birthsignChoice.'..records[1].id))
        click(button(state,state.labels.ChargenBack))
        assert(saved(state).birthsign==selected and saved(state).stage=='birthsign'
            and state.element==current and eventCount(state,'Requiem_ApplyBirthSign')==1,
            'The new list must preserve pending sign/back/duplicate-confirmation guards')
    end
end
-- Class starting spells are a mandatory stage of the same native11 transaction.
local startingRules=require('scripts.Requiem.starting_spell_rules')
local function magicDraft(language,skills)
    local state=fixture(language,nil,nil,true)
    tab(state,'skills');click(named(state,'classSpecialization.magic'))
    tab(state,'favored');click(named(state,'classFavored.strength'));click(named(state,'classFavored.personality'))
    tab(state,'skills')
    for _,id in ipairs(skills)do click(named(state,'classSkill.'..id))end
    return state
end
local function chooseStarting(state,school,id)
    local current=saved(state)
    local schools=startingRules.schools(current.major,current.minor)
    for _=1,#schools do
        local target=walk(state.element.layout,function(node)return node.name=='startingSpellTabs.1.'..school end)
        if target then click(target);break end
        local active=saved(state).startingSpellSchool
        for index,known in ipairs(schools)do
            if known==active then
                click(named(state,'startingSpellTabs.1.'..schools[index%#schools+1]));break
            end
        end
    end
    local offers=startingRules.available(school,state.spellRecords,'Spell')
    id=id or assert(offers[1]).id
    click(named(state,'startingSpellChoice.'..id))
    return id
end
-- Footer keycaps are actual physical shortcuts, independent of pointer focus.
-- Only the structural class/sign/spell choices below use mouse callbacks.
for _,language in ipairs({'ru','en'})do
    local skills={'alteration','destruction','restoration','conjuration'}
    local reset=magicDraft(language,skills)
    assert(reset.press('R'));reset.release('R')
    local cleared=saved(reset)
    assert(next(cleared.major)==nil and next(cleared.minor)==nil and next(cleared.favored)==nil
        and cleared.specialization==nil,'Physical R must reset the class draft without clicking its hint')
    assert(reset.press('E'));reset.release('E')
    assert(saved(reset).stage=='class' and not saved(reset).classConfirmed,'Physical E cannot confirm an incomplete class')
    assert(not reset.press('Escape'));reset.release('Escape')
    assert(saved(reset).stage=='class' and saved(reset).flowStarted,'Escape must not bypass mandatory chargen')

    local state=magicDraft(language,skills)
    state.mode='Console'
    assert(not state.press('E'));state.release('E')
    assert(saved(state).stage=='class' and not saved(state).classConfirmed,'A foreign menu must block terminal shortcuts')
    state.mode='Alchemy';state.update(3)
    assert(state.press('E') and saved(state).stage=='spells')
    state.press('E');state.update(2)
    assert(not saved(state).classConfirmed and eventCount(state,'Requiem_NativeChargenClassCreated')==0)
    state.release('E')
    assert(state.press('Backspace') and saved(state).stage=='class');state.release('Backspace')
    assert(state.press('E') and saved(state).stage=='spells');state.release('E')
    for _,school in ipairs(startingRules.schools(saved(state).major,saved(state).minor))do chooseStarting(state,school)end
    assert(state.press('Backspace') and saved(state).stage=='class');state.release('Backspace')
    assert(state.press('E') and saved(state).stage=='spells')
    state.press('E');state.update(3)
    assert(saved(state).stage=='spells' and not saved(state).classConfirmed,
        'Holding class E into an already-complete spell stage must not confirm again')
    state.release('E')
    assert(state.press('E') and saved(state).classConfirmed and not saved(state).flowStarted)
    state.release('E')
    assert(eventCount(state,'Requiem_NativeChargenClassCreated')==1)
    state.api.eventHandlers.Requiem_OpenBirthsignMenu({});state.update(3)
    assert(saved(state).stage=='birthsign')
    assert(state.press('E'));state.release('E')
    assert(eventCount(state,'Requiem_ApplyBirthSign')==0,'No selected sign means physical E cannot apply it')
    click(button(state,'Sign A'))
    assert(state.press('Backspace') and saved(state).stage=='class');state.release('Backspace')
    assert(state.press('E') and saved(state).stage=='spells');state.release('E')
    assert(state.press('E') and saved(state).stage=='birthsign')
    state.press('E');state.update(3)
    assert(eventCount(state,'Requiem_ApplyBirthSign')==0 and not saved(state).awaitingBirthSign,
        'Holding spell E into a selected sign must not apply the final transaction')
    state.release('E')
    assert(state.press('E') and saved(state).awaitingBirthSign)
    state.press('E');state.press('Backspace');state.update(2)
    assert(eventCount(state,'Requiem_ApplyBirthSign')==1 and saved(state).stage=='birthsign',
        'Pending physical E/Backspace may neither duplicate nor revise the immutable sign commit')
    state.release('E');state.release('Backspace')
end
print('PASS physical chargen hints: R reset, E gated Continue/Finish, Backspace Back, foreign/mandatory guards and held E across complete spell/sign stages')

for _,language in ipairs({'ru','en'})do
    local state=magicDraft(language,{'alteration','destruction','restoration','conjuration'})
    local oldClassContinue=button(state,state.labels.ChargenContinue)
    click(oldClassContinue)
    assert(saved(state).stage=='spells' and saved(state).flowStarted and not saved(state).classConfirmed
        and state.mode=='Alchemy' and state.pauseTags.RequiemChargenEditor
        and eventCount(state,'Requiem_NativeChargenClassCreated')==0,
        'Class Continue must keep native11 held while the mandatory school tabs are incomplete')
    assertTransparentHost(state)
    local schoolNav=named(state,'startingSpellTabs.1')
    assert(#schoolNav.content==3 and not walk(schoolNav,function(node)
        return node.name and node.name:find('Edge',1,true)
    end),'Starting schools must use the ordinary borderless neighboring-title strip')
    local activeSchool=named(state,'startingSpellTabs.1.'..saved(state).startingSpellSchool)
    assert(activeSchool.content[1].props.textSize==17
        and activeSchool.content[1].props.text==state.labels['SpellSchool'..saved(state).startingSpellSchool],
        'The current school uses the shared centered title, without extra prefix markers')
    click(named(state,'startingSpellContinue'));click(oldClassContinue)
    state.api.eventHandlers.Requiem_OpenBirthsignMenu({})
    assert(saved(state).stage=='spells' and eventCount(state,'Requiem_NativeChargenClassCreated')==0)
    local oldSpellContinue=named(state,'startingSpellContinue')
    click(named(state,'startingSpellBack'),3)
    assert(saved(state).stage=='spells','Secondary click must not return to the class')
    click(named(state,'startingSpellBack'))
    assert(saved(state).stage=='class' and saved(state).flowStarted and not saved(state).classConfirmed
        and state.mode=='Alchemy' and state.pauseTags.RequiemChargenEditor
        and eventCount(state,'Requiem_NativeChargenClassCreated')==0,
        'Incomplete Back returns only to the class draft, keeping native11 and pause held')
    click(oldSpellContinue)
    assert(saved(state).stage=='class','A stale spell confirmation cannot leave the class draft')
    click(button(state,state.labels.ChargenContinue))
    assert(saved(state).stage=='spells')
    state.mode=nil;state.update(35)
    assert(state.mode=='Alchemy' and saved(state).stage=='spells' and state.pauseTags.RequiemChargenEditor,
        'Escape/host removal must not dismiss the unfinished stage or resume gameplay')
    local first=chooseStarting(state,'alteration')
    click(named(state,'startingSpellBack'))
    assert(saved(state).startingSpellChoices.alteration==first and saved(state).stage=='class')
    click(button(state,state.labels.ChargenContinue))
    assert(saved(state).startingSpellChoices.alteration==first and saved(state).stage=='spells',
        'Back to the unchanged class retains its valid starting spell choice')
    local savedDraft=saved(state)
    assert(savedDraft.startingSpellChoices.alteration==first and type(first)=='string')
    state=fixture(language,nil,savedDraft,true)
    assert(saved(state).stage=='spells' and saved(state).startingSpellChoices.alteration==first)
    local obsolete=named(state,'startingSpellChoice.'..first)
    state.mode='Console';click(obsolete);state.update(35)
    assert(state.mode=='Console' and saved(state).stage=='spells'
        and saved(state).startingSpellChoices.alteration==first)
    state.mode=nil;state.update(35)
    chooseStarting(state,'conjuration');chooseStarting(state,'destruction')
    click(named(state,'startingSpellContinue'))
    assert(saved(state).stage=='spells' and not saved(state).classConfirmed,
        'A selected Minor magic school is as mandatory as each Major school')
    chooseStarting(state,'restoration')
    local choices=saved(state).startingSpellChoices
    click(named(state,'startingSpellContinue'))
    assert(saved(state).classConfirmed and not saved(state).flowStarted
        and eventCount(state,'Requiem_NativeChargenClassCreated')==1 and state.mode==nil)
    state.api.eventHandlers.Requiem_OpenBirthsignMenu({});state.update(3)
    click(button(state,state.labels.ChargenBack));click(button(state,state.labels.ChargenContinue))
    assert(saved(state).stage=='spells' and saved(state).startingSpellChoices.alteration==first,
        'Birthsign Back reuses the valid school choices without teaching/releasing anything')
    click(named(state,'startingSpellContinue'))
    assert(saved(state).stage=='birthsign' and eventCount(state,'Requiem_NativeChargenClassCreated')==1)
    click(button(state,'Sign A'));click(button(state,state.labels.ChargenFinish))
    local request=state.events[#state.events]
    assert(request.name=='Requiem_ApplyBirthSign' and request.data.startingSpells
        and request.data.startingSpells.choices.alteration==first and saved(state).startingSpellCommitLocked)
    for school,id in pairs(choices)do assert(request.data.startingSpells.choices[school]==id)end
    local pending=saved(state)
    state=fixture(language,nil,pending,true)
    assert(saved(state).startingSpellCommitLocked and saved(state).awaitingBirthSign)
    state.api.eventHandlers.Requiem_BirthSignApplied({ok=false,id='sign_alpha',nativeStage=true,reason='starting-spell-add-failed'})
    click(button(state,state.labels.ChargenBack));click(button(state,'Sign B'))
    assert(saved(state).stage=='birthsign' and saved(state).birthsign=='sign_alpha',
        'A partially committed spell grant freezes class/sign choices but permits retry')
    click(button(state,state.labels.ChargenFinish))
    assert(state.events[#state.events].data.startingSpells.choices.alteration==first)
    state.api.eventHandlers.Requiem_BirthSignApplied({ok=true,id='sign_alpha',nativeStage=true})
    assert(saved(state).birthsignConfirmed and not saved(state).flowStarted and state.mode==nil)
end
-- Revising the class keeps only choices for still-selected schools, and the
-- Back round-trip never teaches a spell or releases the native class hold.
do
    local state=magicDraft('ru',{'alteration','destruction','restoration','conjuration'})
    click(button(state,state.labels.ChargenContinue))
    local removed=chooseStarting(state,'alteration')
    local retained=chooseStarting(state,'destruction')
    click(named(state,'startingSpellBack'))
    state=fixture('ru',nil,saved(state),true)
    assert(saved(state).stage=='class' and saved(state).startingSpellChoices.alteration==removed
        and saved(state).startingSpellChoices.destruction==retained,
        'Saving during Back/class review retains the spell draft without committing it')
    tab(state,'skills')
    click(named(state,'classSkill.alteration'));click(named(state,'classSkill.onehanded'))
    click(button(state,state.labels.ChargenContinue))
    assert(saved(state).stage=='spells' and saved(state).startingSpellChoices.alteration==nil
        and saved(state).startingSpellChoices.destruction==retained
        and eventCount(state,'Requiem_NativeChargenClassCreated')==0,
        'Removing a class school prunes only its obsolete choice')
end
-- An empty native school catalogue cannot silently count as a completed choice.
do
    local state=magicDraft('ru',{'alteration','onehanded','marksman','block'})
    for id in pairs(state.spellRecords)do state.spellRecords[id]=nil end
    click(button(state,state.labels.ChargenContinue))
    assert(saved(state).stage=='spells' and not saved(state).startingSpellChoices.alteration)
    click(named(state,'startingSpellContinue'))
    assert(saved(state).stage=='spells' and eventCount(state,'Requiem_NativeChargenClassCreated')==0)
end
print('PASS mandatory class starting spells: standard school navigation, incomplete Back without native release, saved choices, no gameplay/foreign bypass, complete-only handoff, birthsign review and immutable commit retry, empty-catalog gate')
print('PASS: actual two-tab class editor RU/EN, specialization within skills, live race/draft previews, larger tooltips and separator cleanup; native permission refusal, paused-frame Alchemy/foreign focus/save/HUD guards and unchanged debug profile')
print('PASS: all13 birthsigns in one bounded vertical RU/EN list at four logical/Retina sizes, concise title, full configured prose without icons/hover prompts and unchanged pending/stale callback guards')
print('PASS: original VFS birthsign art/DDS and missing-resource prose; early paper-stage perk availability/funding without auto-opening, focus/retry receipts, RU/EN lockpick guidance, current-save resume and no late completion popup')


-- The actual debug/bypass profile event commits without creating any window.
for _,language in ipairs({'ru','en'})do
    for _,visible in ipairs({true,false})do
        local state=fixture(language,seed,nil,nil,true,visible,nil,nil,nil,true)
        assert(state.created==0 and state.mode==nil and state.hud==visible)
        assert(#state.setModeCalls==0 and #state.pauseEvents==0 and #state.messages==0)
        assert(#state.applied==1 and state.applied[1].stats==false and state.grants==1)
        local draft=saved(state)
        assert(draft.completed and not draft.flowStarted and draft.profileOnly)
        state.interfaces.RequiemLeveling.getState=function()
            return {classProfileConfirmed=#state.applied>0}
        end
        state.api.eventHandlers.Requiem_OpenCharacterProfile({profile=seed,silent=true})
        assert(#state.applied==1 and state.grants==1,'late silent request repeated the commit')
        state.applied={};state.grants=0;state.rejectApply=true
        state.api.eventHandlers.Requiem_OpenCharacterProfile({profile=seed,silent=true});state.update(3)
        assert(state.created==0 and #state.applied==0 and state.grants==0 and not state.menuQuery())
        assert(state.hud==visible and state.gameplayInput.allowed(),'failed silent commit opened a host')
        state.rejectApply=false
        state.api.eventHandlers.Requiem_OpenCharacterProfile({profile=seed,silent=true});state.update(3)
        assert(#state.applied==1 and state.grants==1 and state.created==0 and #state.messages==0)
    end
end
print('PASS: RU/EN silent bypass class confirmation, existing profile/funding commit without UI/HUD/input/stat changes, duplicate guard and headless failure/retry')

-- Execute the existing startup dispatch boundary, not a fabricated payload.
do
    local source=read('scripts/Requiem/class_profile_ui.lua')
    local first=assert(source:find('    -- Finished/bypass startup:',1,true))
    local last=assert(source:find('\nif DEBUG_LOGGING then',first,true))
    local messages={}
    local env=setmetatable({state={classProfileConfirmed=false},safeGameplayElapsed=1,
        PROFILE_OPEN_DELAY_SECONDS=1,finished=true,safe=true,
        chooseSeedProfile=function()return seed end}, {__index=_G})
    env.isCharGenFinished=function()return env.finished end
    env.modeIsSafeForMigration=function()return env.safe end
    env.self={sendEvent=function(_,name,data)messages[#messages+1]={name=name,data=data}end}
    local chunk=assert(loadstring('return function()\n'..source:sub(first,last-1)))
    setfenv(chunk,env);local dispatch=chunk()
    dispatch()
    assert(#messages==1 and messages[1].name=='Requiem_OpenCharacterProfile'
        and messages[1].data.profile==seed and messages[1].data.silent==true)
    env.state.classProfileConfirmed=true;env.safeGameplayElapsed=1;dispatch();assert(#messages==1)
    env.state.classProfileConfirmed=false;env.finished=false;env.safeGameplayElapsed=1;dispatch();assert(#messages==1)
    env.finished=true;env.safe=false;env.safeGameplayElapsed=1;dispatch();assert(#messages==1)
end
print('PASS: actual bypass dispatcher requests a silent profile; confirmed, unfinished and open-menu guards retained')
