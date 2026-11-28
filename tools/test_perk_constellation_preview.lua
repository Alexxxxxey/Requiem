-- Actual owned-window lifecycle with modeled public OpenMW UI surfaces.
-- Purchases change fixture state only; no game renderer is exercised.
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
local geometry=assert(loadfile('scripts/Requiem/perk_constellation_geometry.lua'))()
local function walk(layout,check)
    if layout.layout then return walk(layout.layout,check) end
    if check(layout) then return layout end
    for _,child in ipairs(layout.content or {}) do
        local found=walk(child,check);if found then return found end
    end
end
local function textAt(element,value)
    return walk(element.layout,function(layout) return layout.props and layout.props.text==value end)
end
local function buttonFor(element,value)
    local function matches(layout)
        return layout.name~='perkLevelRewards' and layout.events and layout.events.mouseRelease and walk(layout,function(child)
            return child.props and child.props.text==value
        end)~=nil
    end
    return walk(element.layout,matches) or (element.hintLayout and walk(element.hintLayout,matches))
end
local function hitboxes(element)
    local found={}
    walk(element.layout,function(layout)
        local size=layout.props and layout.props.size
        if layout.events and layout.events.mouseRelease and size and size.x==size.y and not layout.content then
            found[#found+1]=layout
        end
        return false
    end)
    return found
end
local function sprites(element,name)
    local found={}
    walk(element.layout,function(layout)
        local resource=layout.props and layout.props.resource
        if layout.type=='Image' and resource and resource.path=='textures/Requiem/ui/perks/'..name..'.png' then
            found[#found+1]=layout.props
        end
        return false
    end)
    return found
end
local function assertGold(color)
    assert(color.r==.87 and color.g==.74 and color.b==.49,'Learned progression must use stable bright gold')
end
local function assertMuted(color)
    assert(color.r==.48 and color.g==.54 and color.b==.66,'Unlearned links must remain muted')
end
local function title(element)
    local found=walk(element.layout,function(layout)
        local p=layout.props and layout.props.position
        return p and math.abs(p.x*214-p.y*1130)<.001 and p.x>0 and layout.props.text~=nil
    end)
    return found and found.props.text
end
local function named(element,name)
    local function matches(layout)return layout.name==name end
    return walk(element.layout,matches) or (element.hintLayout and walk(element.hintLayout,matches))
end
local function settle(state)
    state.preview.onFrame(.46)
end
local function openOverview(state)
    buttonFor(state.element,'ConstellationAllSkills').events.mouseRelease({button=1})
    settle(state)
end
local function selectTree(state,id)
    named(state.element,'perkSkillTile.'..id).events.mouseRelease({button=1})
    settle(state)
end
local function showTree(state,id)
    assert(state.preview.show())
    selectTree(state,id or 'destruction')
    if not id or id=='destruction' then state.preview.onKeyPress({code=state.keys.UpArrow}) end
    return true
end
local function assertOpeningOverview(state)
    assert(named(state.element,'perkSkillOverview') and named(state.element,'perkSkillTile.destruction')
        and not named(state.element,'perkGraph') and not named(state.element,'perkDetailsDocument')
        and not named(state.element,'perkZoom') and title(state.element)==nil
        and not buttonFor(state.element,'PerkWindowLearn') and not buttonFor(state.element,'ConstellationAllSkills')
        and not buttonFor(state.element,'ConstellationBackToTree'),
        'Opening always settles on the neutral overview with no last-skill document or return shortcut')
    for _,key in ipairs({'ConstellationEyebrow','ConstellationOverviewTitle','ConstellationOverviewSummary:19',
        'PerkWindowCombat','PerkWindowMagic','PerkWindowStealth'})do
        assert(not textAt(state.element,key),'Overview must omit redundant page and group headings')
    end
    assert(named(state.element,'perkPage').props.alpha==1)
end
local function absoluteBounds(element,target)
    local function visit(layout,x,y)
        if layout.layout then return visit(layout.layout,x,y) end
        local props=layout.props or {}
        local position=props.position or {x=0,y=0}
        x,y=x+position.x,y+position.y
        if layout==target then
            assert(props.size,'Expected a fixed-size widget')
            return {x=x,y=y,w=props.size.x,h=props.size.y}
        end
        for _,child in ipairs(layout.content or {}) do
            local found=visit(child,x,y);if found then return found end
        end
    end
    return assert(visit(element.layout,0,0) or (element.hintLayout and visit(element.hintLayout,0,0)),'Widget missing from preview')
end
local function assertReachable(element,target,viewport)
    assert(target,'Expected visible preview widget')
    local bounds=absoluteBounds(element,target)
    local tolerance=.001
    assert(bounds.x>=-tolerance and bounds.y>=-tolerance
        and bounds.x+bounds.w<=viewport.x+tolerance
        and bounds.y+bounds.h<=viewport.y+tolerance,
        'Preview widget must fit the logical UI layer')
    return bounds
end
local function near(a,b,message)
    assert(math.abs(a-b)<1e-7,message or 'Unexpected zoom geometry')
end
local function assertSkillProgress(state,id,fraction,caption)
    local widget=assert(named(state.element,'perkSkillProgress.'..id))
    local meter=assert(named(state.element,'perkSkillProgressMeter.'..id))
    local track=assert(named(state.element,'perkSkillProgressTrack.'..id))
    local fill=assert(named(state.element,'perkSkillProgressFill.'..id))
    local highlight=assert(named(state.element,'perkSkillProgressHighlight.'..id))
    local frame=assert(named(state.element,'perkSkillProgressFrame.'..id))
    local text=named(state.element,'perkSkillProgressText.'..id)
    local scale=widget.props.size.y/(text and 47 or 13.5)
    local compact=text and 1 or .75
    local skinScale=scale*compact
    near(meter.props.size.x,text and 355*scale or widget.props.size.x*compact)
    near(meter.props.position.x,text and 0 or (widget.props.size.x-meter.props.size.x)/2,
        'Detailed meters keep their left edge; overview meters stay centered')
    near(meter.props.size.y,18*skinScale)
    near(fill.props.size.x,(meter.props.size.x-10*skinScale)*(fraction or 0),'Skill bar must use the inset width and owner fraction')
    near(fill.props.position.x,5*skinScale);near(fill.props.size.y,8*skinScale)
    near(highlight.props.size.x,fill.props.size.x);near(highlight.props.size.y,2*skinScale)
    near(frame.props.position.x,2*skinScale);near(frame.props.size.x,meter.props.size.x-4*skinScale)
    near(frame.props.color.r,0x84/255);near(fill.props.color.r,0xdb/255)
    assert(fill.props.visible==((fraction or 0)>0) and highlight.props.visible==fill.props.visible,
        'Empty/unavailable progress must hide both fill and highlight')
    near(meter.props.alpha,fraction and 1 or .4,'Unavailable progression needs a dim meter')
    near(track.props.alpha,.96)
    if caption then assert(text and text.props.text==caption,'Wrong skill XP caption for '..id)
    else assert(not text,'Overview bars do not add detailed XP captions') end
    return widget,track,fill,text
end
local function checkZoom(state,from,to,clipFrom,clipTo,progress,large,graph,focus)
    local viewport=state.layer or state.screen
    local scale=math.min(viewport.x/1600,(viewport.y-48)/900)
    local ox,oy=(viewport.x-1600*scale)/2,(viewport.y-48-900*scale)/2
    local function mix(a,b,t) return a+(b-a)*t end
    local flight=assert(named(state.element,'perkZoom'),'Moving constellation must have its own overlay')
    local clip=absoluteBounds(state.element,flight)
    near(clip.x,ox+mix(clipFrom.x,clipTo.x,progress)*scale)
    near(clip.y,oy+mix(clipFrom.y,clipTo.y,progress)*scale)
    near(clip.w,mix(clipFrom.width,clipTo.width,progress)*scale)
    near(clip.h,mix(clipFrom.height,clipTo.height,progress)*scale)
    assert(clip.y>=oy+185*scale-1e-7 and clip.y+clip.h<=oy+795*scale+1e-7,
        'Moving graph clipping must leave the Close footer uncovered')
    assert((flight.props.alpha or 1)==1,'Flight must stay opaque above fading page chrome')
    for _,node in ipairs(graph.nodes) do
        local chosen=node.id==focus
        local star=assert(named(state.element,'perkZoomStar.'..node.id))
        local halo=assert(named(state.element,'perkZoomHalo.'..node.id))
        local starBox=absoluteBounds(state.element,star)
        near(starBox.x+starBox.w/2,ox+mix(from[node.id].x,to[node.id].x,progress)*scale)
        near(starBox.y+starBox.h/2,oy+mix(from[node.id].y,to[node.id].y,progress)*scale)
        local largeStar=(node.owned and 56 or node.available and 40 or 36)+(chosen and 4 or 0)
        local largeHalo=(node.owned and 110 or node.available and 68 or 60)+(chosen and 6 or 0)
        local starAlpha=node.owned and 1 or node.available and .82 or .36
        local haloAlpha=node.owned and .95 or node.available and .36 or .14
        if chosen then starAlpha=math.min(1,starAlpha+.12);haloAlpha=math.min(1,haloAlpha+.14) end
        near(star.props.size.x,mix(node.owned and 9 or 6,largeStar,large)*scale)
        near(halo.props.size.x,mix(node.owned and 24 or 16,largeHalo,large)*scale)
        near(star.props.alpha,mix(node.owned and 1 or node.available and .85 or .42,starAlpha,large))
        near(halo.props.alpha,mix(node.owned and .85 or node.available and .35 or .14,haloAlpha,large))
    end
end
local function noLearnedCounts(element)
    walk(element.layout,function(layout)
        local text=layout.props and layout.props.text
        assert(not text or not text:find('PerkWindowMiniProgress',1,true)
            and not text:find('PerkWindowTreeSummary',1,true),'Learned-count labels must be absent')
        return false
    end)
end
local function fixture(realCharacterModel,realHints)
    local state={mode=nil,screen={x=1600,y=900},created={},added=0,removed=0,
        snapshots=0,overviews=0,updates=0,destroys=0,documentDestroys=0,documentUpdates=0,pressed=false,confirmed=true,
        characterSnapshots=0,characterDocumentUpdates=0,characterDocumentDestroys=0,
        characterData={profile={{title='Class',text='A current class profile.'}},
            attributes={{id='strength',title='Strength',text='45',hasTooltip=true,description='Current melee damage +15%.'}}},
        modeRequests={},points=3,purchases={},refunds={},snapshotTrees={},externalAccesses=0,
        triggerHandlers={},triggerRegistrations=0,asyncCallbacks={},skillQueries=0,progressQueries={},
        owned={['requiem.destruction.novice']=true},skills={},progress={}}
    local nodes={
        {id='requiem.destruction.novice',name='Novice',description='Learn the basics.',x=.5,y=.9,
            requirements={}},
        {id='requiem.destruction.apprentice',name='Apprentice',description=string.rep('Long localized description.\n',100),
            x=.5,y=.7,parent='requiem.destruction.novice',requirements={{name='Destruction 25',satisfied=true}}},
        {id='requiem.destruction.pyromancy',name='Pyromancy',description='Fire branch.',x=.8,y=.7,
            parent='requiem.destruction.apprentice',requirements={{name='Apprentice',satisfied=false}}},
    }
    local restorationNodes={{id='requiem.restoration.novice',name='Restoration Novice',
        description='Restoration root.',x=.5,y=.5,requirements={}}}
    local trees,byTree={}, {destruction=nodes,restoration=restorationNodes}
    local groups={
        {'armor','block','marksman','onehanded','twohanded','smithing'},
        {'alteration','conjuration','destruction','enchanting','illusion','mysticism','restoration'},
        {'alchemy','evasion','pickpocket','security','sneak','speechcraft'},
    }
    for order,group in ipairs(groups) do
        for index,id in ipairs(group) do
            local name=id:sub(1,1):upper()..id:sub(2)
            trees[#trees+1]={id=id,name=name,order=order}
            if not byTree[id] then
                byTree[id]={{id='requiem.'..id..'.novice',name=name..' Novice',description=name..' root.',
                    x=index/(#group+1),y=.2+order*.15,requirements={}}}
            end
        end
    end
    local definitions={}
    for _,list in pairs(byTree) do
        for _,node in ipairs(list) do definitions[node.id]=node end
    end
    state.fixtureTrees,state.nodesByTree=trees,byTree
    local function available(node)
        return not state.owned[node.id] and state.points>0
            and (not node.parent or state.owned[node.parent]==true)
    end
    local ownPerks={
        getPerkPoints=function() return state.points end,
        purchasePerk=function(id)
            state.purchases[#state.purchases+1]=id
            if state.purchaseError then error('Modeled purchase error') end
            if state.purchaseReject then return false,'requirements-changed' end
            local node=definitions[id]
            if not node or not available(node) then return false,'requirements' end
            state.owned[id]=true;state.points=state.points-1
            return true
        end,
        refundPerk=function(id)
            state.refunds[#state.refunds+1]=id
            error('Permanent perk UI must never call refundPerk')
        end,
    }
    -- Native OpenMW rejects unknown enum names instead of returning nil.
    local key=setmetatable({Escape=1,Home=2,LeftArrow=3,RightArrow=4,UpArrow=5,DownArrow=6,Enter=7,NP_Enter=8,
        W=9,A=10,S=11,D=12,C=13,Backspace=14,R=15,E=16,Space=17,F=18},
        {__index=function(_,name) error('Key not found: '..tostring(name)) end})
    local interfaces={
        UI={
            getMode=function() return state.mode end,
            addMode=function(mode,options)
                assert(state.mode==nil,'Preview must only claim gameplay');assert(mode=='Interface')
                assert(type(options)=='table' and type(options.windows)=='table' and next(options.windows)==nil,
                    'The owned Interface must not reveal native inventory windows')
                if state.addModeError then error('Modeled addMode error') end
                state.modeRequests[#state.modeRequests+1]={mode=mode}
                state.mode=mode;state.added=state.added+1
            end,
            removeMode=function(mode)
                assert(mode=='Interface');state.removed=state.removed+1
                if state.mode==mode then
                    state.mode=nil;state.modeRequests[#state.modeRequests+1]={mode=nil}
                end
            end,
        },
        MWUI={templates={textNormal={},textHeader={}}},
        RequiemLeveling={getState=function()
            local value=copy(state.levelingState or {});value.classProfileConfirmed=state.confirmed;return value
        end,
            getSkillBase=function(id) state.skillQueries=state.skillQueries+1;state.lastSkillQuery=id;return state.skills[id] or 42 end,
            getSkillProgress=function(id)
                state.progressQueries[#state.progressQueries+1]=id
                if state.progressError then error('Modeled unavailable skill progress') end
                return copy(state.progress[id])
            end},
        RequiemPerks=ownPerks,
    }
    setmetatable(interfaces,{__index=function(_,name)
        if name=='ErnPerkFramework' then
            state.externalAccesses=state.externalAccesses+1
            error('Owned UI must never access external Perk Framework')
        end
    end})
    state.interfaces=interfaces
    local ui={TYPE={Image='Image',Text='Text',TextEdit='TextEdit',Widget='Widget',Container='Container',Flex='Flex'},
        ALIGNMENT={Start='Start',Center='Center'},
        texture=function(spec) return copy(spec) end,
        content=function(content) return content end,
        screenSize=function() return copy(state.screen) end,
        create=function(layout)
            if state.createError or (state.rootCreateError and layout.layer)
                or (state.documentCreateError and layout.name=='perkDetailsDocument')
                or (state.rewardMessageCreateError and layout.name=='levelRewardMessage')
                or (state.characterDocumentCreateError and layout.name=='perkCharacterDocument') then
                error('Modeled create error')
            end
            local element={layout=layout,isElement=true,nativeScroll=0}
            local isTooltip=layout.name=='sharedItemTooltip'
            local isCharacterDocument=layout.name=='perkCharacterDocument'
            local isHint=layout.name=='RequiemLoadoutHints'
            local isRoot=layout.layer~=nil and not isTooltip and not isHint
            function element:update()
                if state.updateError or (isCharacterDocument and state.characterDocumentUpdateError) then error('Modeled update error') end
                assert(not self.destroyed,'Destroyed Elements cannot update')
                if isHint then
                    state.hintLayout=self.layout
                    if state.element then state.element.hintLayout=self.layout end
                elseif isTooltip then state.tooltipUpdates=(state.tooltipUpdates or 0)+1
                elseif isRoot then state.updates=state.updates+1
                elseif isCharacterDocument then state.characterDocumentUpdates=state.characterDocumentUpdates+1
                else state.documentUpdates=state.documentUpdates+1 end
                -- Native parent Element:update deliberately skips child Elements.
            end
            function element:destroy()
                assert(not self.destroyed,'Every independent Element must be destroyed exactly once')
                if isHint then
                    state.hintLayout=nil;state.hintElement=nil
                    if state.element then state.element.hintLayout=nil end
                elseif isTooltip then
                    state.tooltipDestroys=(state.tooltipDestroys or 0)+1
                    if state.tooltip==self then state.tooltip=nil end
                elseif isRoot then state.destroys=state.destroys+1
                elseif isCharacterDocument then state.characterDocumentDestroys=state.characterDocumentDestroys+1
                else state.documentDestroys=state.documentDestroys+1 end
                self.destroyed=true
            end
            state.created[#state.created+1]=element
            if isHint then
                state.hintElement=element;state.hintLayout=layout
                if state.element then state.element.hintLayout=layout end
            elseif isTooltip then state.tooltip=element
            elseif isRoot then state.element=element;element.hintLayout=state.hintLayout
            elseif layout.name=='levelRewardMessage' then state.rewardDocument=element
            elseif isCharacterDocument then state.characterDocument=element
            elseif layout.name=='perkStatsHost' then state.statsHost=element
            else state.document=element end
            return element
        end,
    }
    ui.layers=setmetatable({indexOf=function(name)
        state.viewportReads=(state.viewportReads or 0)+1
        assert(name=='Windows','Preview must size itself against its own layer')
        if not state.layerMissing then return 1 end
    end},{__index=function(_,index)
        assert(index==1,'Unexpected UI layer index')
        return {name='Windows',size=copy(state.layer or state.screen)}
    end})
    state.ui=ui
    local modules={
        ['openmw.async']={callback=function(_,fn) state.asyncCallbacks[fn]=true;return fn end},
        ['openmw.core']={isWorldPaused=function()return state.paused==true end,getGMST=function(name)
            state.gmstQueries=state.gmstQueries or {};state.gmstQueries[#state.gmstQueries+1]=name
            if state.gmstErrors and state.gmstErrors[name] then error('Modeled missing native setting')end
            return (state.levelMessages or {})[name]
        end,l10n=function()
            -- OpenMW exposes L10nContext userdata with __call, not a function.
            local context=newproxy(true)
            getmetatable(context).__call=function(_,key,params)
                if state.localized then return state.localized(key,params)end
                local translated=(state.labels or {})[key]
                if translated then return (translated:gsub('{([%w_]+)}',function(name)
                    return tostring(assert(params and params[name],'Missing localization parameter '..name))
                end))end
                if params and params.owned then return key..':'..params.owned..'/'..params.total end
                if params and params.count then return key..':'..params.count end
                if params and params.current and params.required then return key..':'..params.current..'/'..params.required end
                if params then return key..':'..tostring(params.value) end;return (state.labels or {})[key] or key
            end
            state.l10nContext=context
            return context
        end},
        ['openmw.interfaces']=interfaces,
        ['openmw.vfs']={fileExists=function(path)
            return not state.missingArtwork and path:sub(-4)=='.dds'
        end},
        ['scripts.Requiem.birthsign_catalog']=require('scripts.Requiem.birthsign_catalog'),
        ['openmw.input']={KEY=key,getBooleanActionValue=function(action)
            assert(action=='perkMenuAction','Native Activate is a trigger, never a Boolean action');return state.pressed
        end,isKeyPressed=function(code)
            return state.keyDown and state.keyDown[code]==true or false
        end,registerTriggerHandler=function(action,handler)
            assert(action=='Activate','Use the remappable native action rather than a hardcoded key')
            assert(state.asyncCallbacks[handler],'Native trigger requires an async callback')
            state.triggerRegistrations=state.triggerRegistrations+1
            assert(state.triggerHandlers[action]==nil,'Register Activate only once at module load')
            state.triggerHandlers[action]=handler
        end},
        ['openmw.ui']=ui,
        ['openmw.storage']={playerSection=function()return {get=function()return nil end}end},
        ['openmw.util']={vector2=function(x,y) return {x=x,y=y} end,
            color={rgb=function(r,g,b) return {r=r,g=g,b=b} end,
                hex=function(value)return {r=tonumber(value:sub(1,2),16)/255,g=tonumber(value:sub(3,4),16)/255,b=tonumber(value:sub(5,6),16)/255}end}},
        ['openmw.types']={Player={isCharGenFinished=function()return state.finished~=false end},
            Actor={stats={}},NPC={stats={skills={destruction=function() return {base=37} end}}}},
        ['openmw.self']={sendEvent=function() error('Owned UI must use its direct owner transaction API') end},
        ['scripts.Requiem.balance_config']={derivedAttributes=require('scripts.Requiem.balance_config').derivedAttributes,
            leveling={skillCap=100,attributePointsPerLevel=2,maxAttributeIncreasePerLevel=1,resourcePointsPerInvestment=5},perks={constellationPreview={enabled=true},
            perkMenuHotkey={enabled=true,debugLogging=false}}},
        ['scripts.Requiem.loadout_action_hints']={newMenu=function(active)
            local revision,actions=0,{}
            local menu={}
            function menu.update(screen,nextActions)
                revision=revision+1;actions=nextActions
                local token,children=revision,{}
                local span=(screen.x-16)/math.max(1,#actions)
                for i,action in ipairs(actions)do
                    children[#children+1]={name=action.id,props={position={x=(i-1)*span,y=0},size={x=span,y=28}},
                        content={{props={text=action.label}}},events={mouseRelease=function(event)
                            if event.button==1 and revision==token and active() and action.enabled~=false and action.run then action.run(event)end
                        end}}
                end
                state.hintLayout={props={position={x=8,y=screen.y-40}},content=children}
                if state.element then state.element.hintLayout=state.hintLayout end
                return 48
            end
            function menu.destroy()revision=revision+1;state.hintLayout=nil;if state.element then state.element.hintLayout=nil end end
            function menu.onFrame()
                if active() and state.hintPressed then
                    for _,action in ipairs(actions)do
                        if action.key and state.hintPressed[action.key] and action.enabled~=false then action.run()end
                    end
                end
            end
            function menu.onKeyPress(event)
                for _,action in ipairs(actions)do
                    if action.key and key[action.key]==event.code and active() then
                        if action.enabled~=false then action.run(event)end
                        return true
                    end
                end
                return false
            end
            return menu
        end},
        ['scripts.Requiem.perk_constellation_model']={},
        ['scripts.Requiem.perk_character_model']={snapshot=function(options)
            assert(options.interfaces==interfaces and options.skillValue==nil,
                'Sheet snapshot uses public owners without requesting numeric skill values')
            assert(type(options.l10n('PerkCharacterTitle'))=='string',
                'The engine localization context must be callable without requiring a Lua function')
            state.characterSnapshots=state.characterSnapshots+1
            if state.characterSnapshotError then error('Modeled character snapshot error') end
            return copy(state.characterData)
        end},
        ['scripts.Requiem.equipment_stats']={},
        ['scripts.Requiem.perk_constellation_geometry']=geometry,
        ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
        ['scripts.Requiem.guard_common']={perkMenuActionKey='perkMenuAction'},
    }
    local function loadModule(path)
        local chunk=assert(loadfile(path))
        setfenv(chunk,setmetatable({require=function(name)
            assert(modules[name]~=nil,'Unexpected module '..name);return modules[name]
        end,print=function() end},{__index=_G}))
        return chunk()
    end
    local function treeView(id)
        assert(byTree[id],'Unknown modeled tree '..tostring(id))
        local current=copy(byTree[id])
        local ownedCount=0
        for _,node in ipairs(current) do
            node.owned=state.owned[node.id]==true
            node.available=available(node)==true
            if node.owned then ownedCount=ownedCount+1 end
            if node.parent and node.requirements[1] then node.requirements[1].satisfied=state.owned[node.parent]==true end
        end
        local edges={}
        for _,node in ipairs(current) do
            if node.parent then edges[#edges+1]={from=node.parent,to=node.id,
                owned=state.owned[node.parent]==true and node.owned,
                available=state.owned[node.parent]==true and node.available} end
        end
        return current,edges,ownedCount
    end
    local fixtureModel=modules['scripts.Requiem.perk_constellation_model']
    fixtureModel.snapshot=function(owner,currency,treeId)
        state.snapshots=state.snapshots+1
        assert(owner==interfaces.RequiemPerks and currency==owner,'Both model inputs must use Requiem ownership')
        state.snapshotTrees[#state.snapshotTrees+1]=treeId
        if not owner then return {nodes={},edges={},trees={},points=0,unavailable=true} end
        local current,edges=treeView(treeId)
        local name
        for _,tree in ipairs(trees) do if tree.id==treeId then name=tree.name end end
        local result={nodes=current,edges=edges,trees=copy(trees),treeId=treeId,treeName=name,points=owner.getPerkPoints()}
        state.lastSnapshot=copy(result)
        return result
    end
    fixtureModel.overview=function(owner,currency)
        state.overviews=state.overviews+1
        assert(owner==interfaces.RequiemPerks and currency==owner,'Overview uses the same canonical owner')
        local result={points=owner and owner.getPerkPoints() or 0,trees={}}
        if not owner then result.unavailable=true;return result end
        for _,tree in ipairs(trees) do
            local row=copy(tree)
            row.nodes,row.edges,row.ownedCount=treeView(tree.id)
            row.totalCount=#row.nodes
            result.trees[#result.trees+1]=row
        end
        state.lastOverview=copy(result)
        return result
    end
    -- Exercise the actual native text helper; no fake wrapping/height algorithm.
    modules['scripts.Requiem.perk_text_layout']=loadModule('scripts/Requiem/perk_text_layout.lua')
    modules['scripts.Requiem.ui_style']=loadModule('scripts/Requiem/ui_style.lua')
    modules['scripts.Requiem.resource_meter']=loadModule('scripts/Requiem/resource_meter.lua')
    modules['scripts.Requiem.gameplay_input']=loadModule('scripts/Requiem/gameplay_input.lua')
    modules['scripts.Requiem.item_picker_ui']=loadModule('scripts/Requiem/item_picker_ui.lua')
    modules['scripts.Requiem.perk_character_sheet']=loadModule('scripts/Requiem/perk_character_sheet.lua')
    modules['scripts.Requiem.alcohol_rules']=require('scripts.Requiem.alcohol_rules')
    modules['scripts.Requiem.derived_attributes']=loadModule('scripts/Requiem/derived_attributes.lua')
    modules['scripts.Requiem.character_attribute_presentation']=loadModule('scripts/Requiem/character_attribute_presentation.lua')
    if realCharacterModel then
        modules['scripts.Requiem.perk_character_model']=loadModule('scripts/Requiem/perk_character_model.lua')
    end
    state.itemPicker=modules['scripts.Requiem.item_picker_ui']
    if realHints then
        -- Exercise the real hint input owner and native-shaped layout, rather
        -- than the cheap presentation fixture used for graph geometry cases.
        ui.layers.insertAfter=false
        modules['scripts.Requiem.context_ui']={keycap=function(label)
            return {type=ui.TYPE.Widget,props={size={x=math.max(24,#label*8+12),y=24}},
                content={{type=ui.TYPE.Image,props={}},{type=ui.TYPE.Text,props={text=label}}}}
        end}
        modules['scripts.Requiem.loadout_action_hints']=loadModule('scripts/Requiem/loadout_action_hints.lua')
    end
    local preview=loadModule('scripts/Requiem/perk_constellation_preview.lua')
    state.config=modules['scripts.Requiem.balance_config'].perks
    state.types=modules['openmw.types']
    state.actorStats=modules['openmw.types'].Actor.stats
    assert(state.triggerRegistrations==0 and not state.triggerHandlers.Activate,
        'Menu purchase must not depend on the native gameplay Activate trigger')
    state.learn=function()return preview.onKeyPress{code=key.E}end
    state.preview,state.keys=preview,key
    state.gameplayInput=modules['scripts.Requiem.gameplay_input']
    modules['scripts.Requiem.perk_constellation_preview']=preview
    state.loadOwner=function() return loadModule('scripts/Requiem/perk_stats_autopen.lua') end
    return state,preview
end

-- Physical movement keys ignore the keyboard layout, and opening is independent of catalogue order.
do
    local state,preview=fixture()
    local nodes=state.nodesByTree.destruction
    state.nodesByTree.destruction={nodes[3],nodes[2],nodes[1]}
    local shuffled=copy(state.nodesByTree.destruction)
    assert(preview.show());assertOpeningOverview(state)
    selectTree(state,'destruction')
    assert(title(state.element)=='Novice' and state.lastSnapshot.nodes[1].name=='Pyromancy',
        'Entering a tree chooses its lowest perk rather than the first catalogue node')
    local movement={{key='W',symbol='ц',name='Apprentice'}, {key='D',symbol='в',name='Pyromancy'},
        {key='A',symbol='ф',name='Apprentice'}, {key='S',symbol='ы',name='Novice'}}
    for _,step in ipairs(movement)do
        assert(preview.onKeyPress({code=state.keys[step.key],symbol=step.symbol})==true
            and title(state.element)==step.name,'WASD must follow physical keys under a Russian keyboard layout')
        assert(#state.purchases==0 and state.points==3,'Selecting a perk must never buy it')
    end
    for _,modifier in ipairs({'withCtrl','withAlt','withSuper','withShift'})do
        local layout=state.element.layout
        for _,key in ipairs({'W','A','S','D','DownArrow'})do
            local event={code=state.keys[key],symbol='ц'};event[modifier]=true
            assert(preview.onKeyPress(event)==nil and state.element.layout==layout
                and title(state.element)=='Novice','Modified movement keys must not navigate or leave the tree')
        end
    end
    assert(preview.onKeyPress({code=999,symbol='w'})==nil
        and preview.onKeyPress({symbol='ы'})==nil and title(state.element)=='Novice',
        'Typed symbols alone must not act as physical movement keys')
    for _,exitKey in ipairs({'S','DownArrow'})do
        assert(preview.onKeyPress({code=state.keys[exitKey],symbol='ы'})==true
            and named(state.element,'perkZoom'),'Moving below the bottom perk starts the overview transition')
        local layout=state.element.layout
        for _,key in ipairs({'W','A','S','D','DownArrow'})do
            assert(preview.onKeyPress({code=state.keys[key],symbol='ц'})==true
                and state.element.layout==layout,'Transition consumes movement without a second navigation')
        end
        settle(state);assertOpeningOverview(state)
        layout=state.element.layout
        local snapshots=state.snapshots
        for _,key in ipairs({'W','A','S','D','DownArrow'})do
            assert(preview.onKeyPress({code=state.keys[key],symbol='ц'})==true
                and title(state.element)==nil and state.snapshots==snapshots,
                'Overview movement focuses miniatures without selecting a hidden perk')
        end
        selectTree(state,'destruction')
        assert(title(state.element)=='Novice','Re-entering from the overview selects the bottom starting perk')
    end
    state.mode='Console'
    local layout=state.element.layout
    for _,key in ipairs({'W','A','S','D','DownArrow'})do
        assert(preview.onKeyPress({code=state.keys[key],symbol='ц'})==nil
            and state.element.layout==layout,'A foreign UI mode owns movement input')
    end
    state.mode='Interface'
    for index,node in ipairs(state.nodesByTree.destruction)do
        assert(node.id==shuffled[index].id and node.x==shuffled[index].x and node.y==shuffled[index].y,
            'Initial focus must not reorder or mutate the source constellation')
    end
    assert(#state.purchases==0 and #state.refunds==0 and state.points==3)
    preview.close()
end
do
    local state,preview=fixture()
    local nodes=state.nodesByTree.destruction
    for _,node in ipairs(nodes)do node.y=.9 end
    nodes[1].x=.8;nodes[2].x=.5;nodes[3].x=.5
    state.nodesByTree.destruction={nodes[3],nodes[1],nodes[2]}
    assert(preview.show());selectTree(state,'destruction')
    assert(title(state.element)=='Apprentice','Equally low perks use the leftmost position and then stable ID')
    preview.close()
    nodes[1].x=.3
    assert(preview.show());selectTree(state,'destruction')
    assert(title(state.element)=='Novice','Horizontal position takes precedence over ID for equally low perks')
    assert(#state.purchases==0 and state.points==3);preview.close()
end
print('PASS physical WASD, bottom-perk overview navigation, deterministic initial focus and input ownership')

-- Spatial keyboard focus in the real overview; opening still uses the existing
-- guarded zoom and a separate E/Enter press, never the perk purchase route.
do
    local function focused(state)
        for _,tree in ipairs(state.lastOverview.trees)do
            local name=named(state.element,'perkSkillName.'..tree.id)
            local color=name and name.props.textColor
            if color and color.r==.87 and color.g==.74 and color.b==.49 then return tree.id end
        end
    end
    local state,preview=fixture()
    assert(preview.show() and focused(state)=='armor','Opening must focus the top-left miniature immediately')
    for _,step in ipairs({{'LeftArrow','armor'},{'D','block'},{'DownArrow','conjuration'},
        {'S','evasion'},{'UpArrow','conjuration'},{'A','alteration'},{'W','armor'},
        {'LeftArrow','armor'},{'UpArrow','armor'}})do
        assert(preview.onKeyPress{code=state.keys[step[1]],symbol='ф'}==true)
        assert(focused(state)==step[2] and state.snapshots==0 and state.document==nil
            and #state.purchases==0,'overview spatial focus: '..step[1]..' -> '..step[2])
    end
    for _,modifier in ipairs({'withCtrl','withAlt','withSuper','withShift'})do
        local event={code=state.keys.D};event[modifier]=true
        assert(preview.onKeyPress(event)==nil and focused(state)=='armor')
    end
    assert(preview.onKeyPress{code=state.keys.NP_Enter}==true)
    preview.onKeyPress{code=state.keys.RightArrow};settle(state)
    assert(title(state.element)=='Armor Novice' and state.snapshots==1 and #state.purchases==0)
    openOverview(state);assert(focused(state)=='armor','returning preserves the matching miniature focus')
    named(state.element,'perkSkillTile.restoration').events.mouseMove()
    assert(focused(state)=='restoration','mouse and keyboard must share the same miniature focus')
    state.learn();settle(state)
    assert(title(state.element)=='Restoration Novice' and #state.purchases==0,'E opens the focused tree without buying')
    preview.close();assert(preview.show() and focused(state)=='armor','Reopening focuses the top-left miniature')
    state.mode='Console'
    assert(preview.onKeyPress{code=state.keys.RightArrow}==nil and focused(state)=='armor')
    preview.close()

    state,preview=fixture(false,true)
    assert(preview.show());preview.onFrame(.01)
    state.keyDown={[state.keys.E]=true};preview.onFrame(.01)
    preview.onFrame(.46);preview.onFrame(.01)
    assert(title(state.element)=='Armor Novice' and #state.purchases==0,
        'holding the polled Open key must not buy the newly opened tree root')
    state.keyDown={};preview.onFrame(.01)
    preview.close()
end
print('PASS overview WASD/arrows, uneven rows/edges, shared mouse focus, E/Enter zoom, top-left reopen, foreign modes and held E purchase isolation')

-- Show/select/scroll/keyboard/resize/pulse never purchase or alter source data.
local s,p=fixture()
assert(showTree(s) and p.isOpen() and s.mode=='Interface' and s.added==1)
assert(s.snapshots==1 and textAt(s.element,'ConstellationPoints:3'))
assert(textAt(s.element,'ConstellationSkill:42') and buttonFor(s.element,'PerkWindowLearn')
    and not buttonFor(s.element,'PerkWindowRefund') and not textAt(s.element,'PerkWindowRefundHint')
    and not textAt(s.element,'ConstellationPreviewOnly'))
assert(named(s.element,'perkLearn') and not walk(s.element.layout,function(node)return node.name=='perkLearn'end),
    'Permanent purchase belongs to the screen-bottom hints')
assert(title(s.element)=='Apprentice' and #hitboxes(s.element)==3)
local x=hitboxes(s.element)[1].props.position.x
local overviewY=hitboxes(s.element)[1].props.position.y
local unknownPointerLayout=s.element.layout
p.onMouseWheel(1)
assert(s.element.layout==unknownPointerLayout,'Unknown pointer cannot zoom behind native document scrolling')
s.element.layout.events.mouseMove({position={x=400,y=400}})
p.onMouseWheel(1)
assert(hitboxes(s.element)[1].props.position.y~=overviewY,'Graph zoom must rebuild positions')
p.onKeyPress({code=s.keys.Home})
assert(hitboxes(s.element)[1].props.position.x==x and hitboxes(s.element)[1].props.position.y==overviewY)
local y=hitboxes(s.element)[1].props.position.y
p.onMouseWheel(0);assert(hitboxes(s.element)[1].props.position.y==y)
s.element.layout.events.mouseMove({position={x=1450,y=400}})
local longDocument=s.document
assert(longDocument.layout.type=='TextEdit' and longDocument.layout.name=='perkDetailsDocument')
assert(longDocument.layout.props.readOnly and longDocument.layout.props.autoSize==false
    and longDocument.layout.props.multiline and longDocument.layout.props.wordWrap
    and longDocument.layout.props.size.x==375*(852/900) and longDocument.layout.props.size.y==340*(852/900))
assert(longDocument.layout.props.text:find('Long localized description.\n',1,true)
    and longDocument.layout.props.text:find('ConstellationRequirements',1,true),
    'Native document contains the full long body and requirement sections')
longDocument.nativeScroll=147
local layoutBeforeWheel,updatesBeforeWheel=s.element.layout,s.updates
p.onMouseWheel(-1);p.onMouseWheel(1)
assert(s.document==longDocument and s.document.nativeScroll==147
    and s.element.layout==layoutBeforeWheel and s.updates==updatesBeforeWheel,
    'Host card wheel must defer to native measured scrolling without rebuilding')
assert(hitboxes(s.element)[1].props.position.y==overviewY,'Card wheel must not zoom graph')
hitboxes(s.element)[2].events.mouseRelease({button=1})
assert(s.document==longDocument and not longDocument.destroyed,'Re-selecting the same node preserves native scroll')
p.onFrame(.05)
assert(s.document==longDocument and s.document.nativeScroll==147 and s.documentUpdates==0,
    'Parent pulse updates skip the independently owned document Element')
hitboxes(s.element)[3].events.mouseRelease({button=1})
assert(title(s.element)=='Pyromancy' and textAt(s.element,'ConstellationLocked'))
assert(longDocument.destroyed and s.document~=longDocument,'Changing the selected node replaces the native document')
assert(p.onKeyPress({code=s.keys.LeftArrow})==true and title(s.element)=='Apprentice')
assert(p.onKeyPress({code=s.keys.DownArrow})==true and title(s.element)=='Novice')
assert(p.onKeyPress({code=s.keys.UpArrow})==true and title(s.element)=='Apprentice')
assert(p.onKeyPress({code=s.keys.RightArrow})==true and title(s.element)=='Pyromancy')
assert(p.onKeyPress({code=999})==nil)
local before=s.updates;p.onFrame(.01);assert(s.updates==before)
p.onFrame(.05);assert(s.updates==before+1)
s.screen={x=1920,y=1080};p.onFrame(.1)
assert(s.element.layout.props.size.x==1920 and s.element.layout.props.size.y==1080)
assert(s.snapshots==1,'Animation/resize must not poll perk state every frame')
assert(p.onKeyPress({code=s.keys.Escape})==true and not p.isOpen())
assert(s.removed==1 and s.destroys==1 and s.mode==nil and s.document.destroyed)
assert(s.documentDestroys==#s.created-1,'All independently created documents must be destroyed on replacement or close')
p.close();assert(s.removed==1 and s.destroys==1)

-- Learned stars are the primary visual signal; focus changes only the star
-- and halo. Links record learned, available and locked paths independently.
local visualScale=852/900
local visual,visualPreview=fixture();assert(showTree(visual))
local stars,halos,links=sprites(visual.element,'star'),sprites(visual.element,'halo'),sprites(visual.element,'links')
assert(#stars==3 and #halos==3 and #links==2)
assertGold(stars[1].color);assertGold(halos[1].color)
assert(stars[1].size.x==56*visualScale and stars[1].alpha==1 and halos[1].size.x==110*visualScale and halos[1].alpha==.95)
assert(stars[2].size.x==44*visualScale and math.abs(stars[2].alpha-.94)<1e-9
    and halos[2].size.x==74*visualScale and halos[2].alpha==.5,
    'Available focus gains modest brightness while remaining smaller and dimmer than learned progression')
assert(stars[3].size.x==36*visualScale and stars[3].alpha==.36 and halos[3].size.x==60*visualScale and halos[3].alpha==.14)
assertGold(links[1].color);assert(links[1].alpha==.5,'An available child path is gold at medium brightness')
assertMuted(links[2].color);assert(links[2].alpha==.28,'An unmet ancestor keeps its path locked')
local underline=walk(visual.element.layout,function(layout)
    local props=layout.props or {};local resource=props.resource
    return resource and resource.path=='white' and props.size.x==36*visualScale and props.size.y==1*visualScale and props.alpha==.75
end)
assert(not underline,'Focus must not draw an underline beneath the star')
visualPreview.onFrame(.1)
assert(stars[1].alpha==1 and halos[1].alpha==.95,'Learned star and halo stay bright rather than pulsing')
assert(halos[2].alpha~=.5 and halos[3].alpha~=.14,'Only unlearned halos pulse')
hitboxes(visual.element)[3].events.mouseRelease({button=1})
stars,halos,links=sprites(visual.element,'star'),sprites(visual.element,'halo'),sprites(visual.element,'links')
assert(stars[3].size.x==40*visualScale and math.abs(stars[3].alpha-.48)<1e-9
    and halos[3].size.x==66*visualScale and halos[3].alpha==.28,'Locked focus has only a modest local brightness increase')
assertGold(links[1].color);assert(links[1].alpha==.5)
assertMuted(links[2].color);assert(links[2].alpha==.28,'Selecting a locked descendant cannot brighten its link')
hitboxes(visual.element)[1].events.mouseRelease({button=1})
stars,halos,links=sprites(visual.element,'star'),sprites(visual.element,'halo'),sprites(visual.element,'links')
assert(stars[1].size.x==60*visualScale and stars[1].alpha==1 and halos[1].size.x==116*visualScale and halos[1].alpha==1,
    'Selected learned brightness clamps to one')
visualPreview.onFrame(.1)
assert(halos[1].alpha==1,'Selected learned halo remains constant through animation')
assert(stars[2].size.x==40*visualScale and halos[2].size.x==68*visualScale,'Changing focus gives only the small selection size delta')
assertGold(links[1].color);assert(links[1].alpha==.5)
assertMuted(links[2].color);assert(links[2].alpha==.28)
hitboxes(visual.element)[2].events.mouseRelease({button=1});visual.learn()
links=sprites(visual.element,'links')
assertGold(links[1].color);assert(links[1].alpha==.9)
assertGold(links[2].color);assert(links[2].alpha==.5,
    'Learning the parent opens a medium-brightness path to its available child')
hitboxes(visual.element)[3].events.mouseRelease({button=1})
links=sprites(visual.element,'links')
assertGold(links[1].color);assert(links[1].alpha==.9)
assertGold(links[2].color);assert(links[2].alpha==.5,
    'Selecting the available descendant cannot change either link brightness')
visualPreview.close()

-- An otherwise eligible path is locked when the current model has no points;
-- neither selecting its parent nor its child may highlight either path.
visual,visualPreview=fixture();visual.points=0;assert(showTree(visual))
for _,index in ipairs({2,1,3}) do
    hitboxes(visual.element)[index].events.mouseRelease({button=1})
    for _,link in ipairs(sprites(visual.element,'links')) do
        assertMuted(link.color);assert(link.alpha==.28,'No-point paths remain dim regardless of selection')
    end
end
visualPreview.close()
print('PASS star focus brightness without underline; learned, available and locked links reflect model state independently of selection')

-- Retina backing pixels and MyGUI layer coordinates differ in the real run.
-- Every important edge control and detail viewport must fit the latter.
local retina,retinaPreview=fixture()
retina.screen={x=3456,y=2168};retina.layer={x=1728,y=1084}
assert(showTree(retina))
assert(retina.element.layout.props.size.x==1728 and retina.element.layout.props.size.y==1084,
    'Root must use layer coordinates, not backing-pixel screenSize')
local function checkLogicalControls(state)
    local viewport=state.layer
    local scale=math.min(viewport.x/1600,(viewport.y-48)/900)
    local ox=(viewport.x-1600*scale)/2
    local closeButton=buttonFor(state.element,'ConstellationClose')
    local allSkillsButton=buttonFor(state.element,'ConstellationAllSkills')
    assertReachable(state.element,closeButton,viewport)
    assertReachable(state.element,allSkillsButton,viewport)
    assertReachable(state.element,buttonFor(state.element,'PerkWindowLearn'),viewport)
    assert(not buttonFor(state.element,'PerkWindowRefund') and not textAt(state.element,'PerkWindowRefundHint'))
    assertReachable(state.element,textAt(state.element,'ConstellationPoints:3'),viewport)
    local details=walk(state.element.layout,function(layout)
        local props=layout.props or {}
        return layout.name=='perkDetailsDocument' and layout.type=='TextEdit' and props.position and props.size
            and props.position.x==1130*scale and props.position.y==340*scale
            and props.size.x==375*scale and props.size.y==340*scale
    end)
    assertReachable(state.element,details,viewport)
    assert(details.props.readOnly and details.props.multiline and details.props.wordWrap and details.props.autoSize==false)
    walk(state.element.layout,function(layout)
        if layout.type=='Text' then
            assert(layout.props.autoSize==false and layout.props.multiline and layout.props.wordWrap,
                'Native labels must respect their fixed bounds and authored newlines')
        end
        return false
    end)
    return scale,ox
end
checkLogicalControls(retina)
local rawBefore=copy(retina.screen)
local previousLayout=retina.element.layout
local previousDocument=retina.document
local updatesBefore=retina.updates
retina.layer={x=1600,y=1000};retinaPreview.onFrame(.001)
assert(retina.screen.x==rawBefore.x and retina.screen.y==rawBefore.y)
assert(retina.element.layout~=previousLayout and retina.updates==updatesBefore+1,
    'A layer-only resize must rebuild even when backing resolution is unchanged')
assert(retina.element.layout.props.size.x==1600 and retina.element.layout.props.size.y==1000)
checkLogicalControls(retina)
assert(previousDocument.destroyed and retina.document~=previousDocument,
    'A viewport scale change recreates the native text viewport at its new pixel bounds')
retinaPreview.close()

-- Letterboxing moves the card boundary; the wheel must follow its actual
-- panel position instead of an approximate fraction of screen width.
retina,retinaPreview=fixture()
retina.screen={x=6000,y=1800};retina.layer={x=3000,y=900}
assert(showTree(retina))
local scale,ox=checkLogicalControls(retina)
assert(ox+1100*scale<retina.layer.x*.68,'Fixture must expose the old wheel split')
retina.element.layout.events.mouseMove({position={x=ox+1100*scale+1,y=400}})
local graphY=hitboxes(retina.element)[1].props.position.y
local letterboxLayout,letterboxDocument=retina.element.layout,retina.document
retinaPreview.onMouseWheel(-1)
assert(retina.element.layout==letterboxLayout and retina.document==letterboxDocument,
    'Native card wheel must use its rendered letterboxed boundary without rebuilding')
assert(hitboxes(retina.element)[1].props.position.y==graphY,'Card wheel must not zoom a letterboxed graph')
retinaPreview.close()

-- Environments without a layer API, a missing Windows layer or a zero-size
-- layer retain the documented raw-size fallback instead of failing to open.
for _,fallback in ipairs({'api','missing','zero'}) do
    local fallbackState,fallbackPreview=fixture()
    fallbackState.screen={x=1920,y=1080}
    if fallback=='api' then fallbackState.ui.layers=nil
    elseif fallback=='missing' then fallbackState.layerMissing=true
    else fallbackState.layer={x=0,y=0} end
    assert(showTree(fallbackState))
    assert(fallbackState.element.layout.props.size.x==1920 and fallbackState.element.layout.props.size.y==1080)
    fallbackPreview.close()
end
print('PASS logical layer viewport, Retina controls, layer-only resize, letterboxed wheel split, raw fallback, strict native arrow keys')

-- Overview uses the full page, actual thumbnail data and one Interface lease.
-- Its active constellation really shrinks into the matching miniature.
s,p=fixture()
assert(p.show());assertOpeningOverview(s)
assert(s.snapshots==0 and s.overviews==1 and s.document==nil,
    'Opening reads only the batch overview without querying or selecting Destruction')
assert(buttonFor(s.element,'ConstellationOpenTree') and #s.purchases==0 and s.snapshots==0)
assert(p.onKeyPress({code=s.keys.Home})==nil and p.onKeyPress({code=s.keys.UpArrow})==true)
assert(s.snapshots==0 and s.document==nil,'overview focus must not open a perk tree')
assert(p.show() and not p.isOpen());assert(p.show());assertOpeningOverview(s)
assert(s.snapshots==0 and s.overviews==2 and s.document==nil,'Reopening never selects the previous tree')
selectTree(s,'destruction');p.onKeyPress({code=s.keys.UpArrow})
local overviewsBeforePicker=s.overviews
buttonFor(s.element,'ConstellationAllSkills').events.mouseRelease({button=3})
assert(p.isOpen() and #hitboxes(s.element)==3 and s.overviews==overviewsBeforePicker)
local removedBeforePicker=s.removed
local modeRequestsBeforePicker=#s.modeRequests
local snapshotsBeforePicker=s.snapshots
local oldDocument=s.document
local oldLearn=buttonFor(s.element,'PerkWindowLearn').events.mouseRelease
local oldNode=hitboxes(s.element)[3].events.mouseRelease
local oldAllSkills=buttonFor(s.element,'ConstellationAllSkills').events.mouseRelease
local fullGraph=copy(s.lastSnapshot)
local main=geometry.main(fullGraph,'requiem.destruction.apprentice',1)
local mainRect={x=45,y=185,width=1005,height=610}
oldAllSkills({button=1})
local mini,miniRect=geometry.mini(s.lastOverview,'destruction')
assert(s.overviews==overviewsBeforePicker+1 and s.snapshots==snapshotsBeforePicker and title(s.element)=='Apprentice')
assert(s.document==oldDocument and not oldDocument.destroyed,'Starting zoom preserves the current native document')
assert(#sprites({layout=named(s.element,'perkGraph')},'star')==0
    and #sprites({layout=named(s.element,'perkGraph')},'links')==0,'Flight hides duplicate full-size graph sprites')
checkZoom(s,main,mini,mainRect,miniRect,0,1,fullGraph,'requiem.destruction.apprentice')
oldAllSkills({button=1});oldNode({button=1});oldLearn({button=1});s.learn()
assert(p.onKeyPress({code=s.keys.RightArrow})==true and title(s.element)=='Apprentice'
    and s.overviews==overviewsBeforePicker+1 and #s.purchases==0,'Zoom blocks node, native, keyboard and rapid navigation callbacks')
local page=named(s.element,'perkPage')
local baseX=page.props.position.x
p.onFrame(.1125)
assert(page.props.alpha>0 and page.props.alpha<1 and page.props.position.x==baseX,
    'Chrome fades in place while the constellation moves geometrically')
checkZoom(s,main,mini,mainRect,miniRect,.15625,.84375,fullGraph,'requiem.destruction.apprentice')
assert(not oldDocument.destroyed and s.overviews==overviewsBeforePicker+1 and s.snapshots==snapshotsBeforePicker)
p.onFrame(.1125)
page=named(s.element,'perkPage')
assert(named(s.element,'perkSkillOverview') and oldDocument.destroyed and title(s.element)==nil)
assert(page.props.alpha==0 and page.props.position.x==baseX,'Page swap occurs at the geometry midpoint without sliding')
checkZoom(s,main,mini,mainRect,miniRect,.5,.5,fullGraph,'requiem.destruction.apprentice')
assert(not buttonFor(s.element,'PerkWindowLearn') and not named(s.element,'perkDetailsDocument')
    and not named(s.element,'perkGraph') and not textAt(s.element,'ConstellationRequirements')
    and not textAt(s.element,'ConstellationOverviewTitle') and not textAt(s.element,'ConstellationOverviewSummary:19'),
    'Overview must not retain a last-perk panel, document, status or purchase action')
assert(#sprites({layout=named(s.element,'perkSkillTile.destruction')},'star')==0,
    'Destination miniature stays hidden while its stars are in flight')
s.learn();oldLearn({button=1});oldNode({button=1})
local restorationTile=named(s.element,'perkSkillTile.restoration')
restorationTile.events.mouseRelease({button=1})
p.onFrame(.1125)
checkZoom(s,main,mini,mainRect,miniRect,.84375,.15625,fullGraph,'requiem.destruction.apprentice')
p.onFrame(.1125)
page=named(s.element,'perkPage')
assert(page.props.alpha==1 and page.props.position.x==baseX and not named(s.element,'perkZoom') and #s.purchases==0
    and s.snapshots==snapshotsBeforePicker and s.overviews==overviewsBeforePicker+1,
    'Completing zoom restores static sprites without scheduling ignored interactions')
assert(p.isOpen() and s.mode=='Interface' and #hitboxes(s.element)==0)
assert(s.removed==removedBeforePicker and #s.modeRequests==modeRequestsBeforePicker)
local overviewBounds=assertReachable(s.element,named(s.element,'perkSkillOverview'),s.screen)
assert(overviewBounds.w==1600*(852/900) and overviewBounds.h==852,'Skill overview fits above the screen-bottom hints')
for _,tree in ipairs(s.lastOverview.trees) do
    local tile=named(s.element,'perkSkillTile.'..tree.id)
    assertReachable(s.element,tile,s.screen)
    assert(#sprites({layout=tile},'star')==#tree.nodes and #sprites({layout=tile},'links')==#tree.edges,
        'Every thumbnail renders its own real nodes and prerequisite links')
    noLearnedCounts({layout=tile})
    walk(tile,function(child)
        local props=child.props or {}
        if child.type=='Image' and props.resource and props.resource.path=='white' then
            local meter=named(s.element,'perkSkillProgressMeter.'..tree.id)
            assert(meter and walk(meter,function(part)return part==child end),
                'Skill tiles permit the framed experience meter, without tile backgrounds, borders or top rules')
        end
        return false
    end)
    local points,rect=geometry.mini(s.lastOverview,tree.id)
    for index,node in ipairs(tree.nodes) do
        local sprite=sprites({layout=tile},'star')[index]
        near(rect.x+(sprite.position.x+sprite.size.x/2)/(852/900),points[node.id].x,
            'The rendered star and the zoom endpoint must have the same x coordinate')
        near(rect.y+(sprite.position.y+sprite.size.y/2)/(852/900),points[node.id].y,
            'The rendered star and the zoom endpoint must have the same y coordinate')
    end
end
local overviewLayout=s.element.layout
local overviewUpdates=s.updates
p.onMouseWheel(-1)
assert(p.onKeyPress({code=s.keys.RightArrow})==true and title(s.element)==nil)
assert(s.element.layout~=overviewLayout and s.updates==overviewUpdates+1 and #s.purchases==0,
    'Overview navigation changes only miniature focus, without hidden-card zoom or purchases')
restorationTile.events.mouseRelease({button=3})
assert(s.snapshots==snapshotsBeforePicker,'Only primary release selects a tree')
local miniature,miniatureRect=geometry.mini(s.lastOverview,'restoration')
restorationTile.events.mouseRelease({button=1})
local destination=copy(s.lastSnapshot)
local destinationFocus=destination.nodes[1].id
local expanded=geometry.main(destination,destinationFocus,1)
assert(s.snapshots==snapshotsBeforePicker+1,'Destination is read exactly once at zoom start')
checkZoom(s,miniature,expanded,miniatureRect,mainRect,0,0,destination,destinationFocus)
assert(#sprites({layout=named(s.element,'perkSkillTile.restoration')},'star')==0,
    'Zoom-in hides source miniature stars instead of leaving a duplicate behind')
p.onFrame(.225)
checkZoom(s,miniature,expanded,miniatureRect,mainRect,.5,.5,destination,destinationFocus)
assert(s.snapshots==snapshotsBeforePicker+1 and s.overviews==overviewsBeforePicker+1
    and #sprites({layout=named(s.element,'perkGraph')},'star')==0,
    'Midpoint reuses the prefetched tree and keeps destination stars in flight')
p.onFrame(.225)
assert(not named(s.element,'perkZoom') and #sprites({layout=named(s.element,'perkGraph')},'star')==1)
assert(s.snapshotTrees[#s.snapshotTrees]=='restoration' and #hitboxes(s.element)==1)
assert(title(s.element)=='Restoration Novice');noLearnedCounts(s.element)
assert(named(s.element,'perkSkillValue.restoration').props.text=='ConstellationSkill:42',
    'Every skill tree must expose its current skill level')
assert(s.removed==removedBeforePicker and #s.modeRequests==modeRequestsBeforePicker)
openOverview(s);selectTree(s,'destruction')
assert(s.snapshotTrees[#s.snapshotTrees]=='destruction' and title(s.element)=='Novice'
    and #hitboxes(s.element)==3,'Switching trees refreshes data and selects the new tree root')
hitboxes(s.element)[2].events.mouseRelease({button=1})
s.element.layout.events.mouseMove({position={x=400,y=400}});p.onMouseWheel(1)
openOverview(s)
assertOpeningOverview(s)
local chosenMini,chosenRect=geometry.mini(s.lastOverview,'destruction')
named(s.element,'perkSkillTile.destruction').events.mouseRelease({button=1})
local chosenSnapshot=copy(s.lastSnapshot)
local chosenFocus=chosenSnapshot.nodes[1].id
local chosenMain=geometry.main(chosenSnapshot,chosenFocus,1)
checkZoom(s,chosenMini,chosenMain,chosenRect,mainRect,0,0,chosenSnapshot,chosenFocus)
p.onFrame(.225)
checkZoom(s,chosenMini,chosenMain,chosenRect,mainRect,.5,.5,chosenSnapshot,chosenFocus)
p.onFrame(.225)
assert(#hitboxes(s.element)==3 and title(s.element)=='Novice','Clicking a mini explicitly opens its root at the overview graph zoom')
assert(#s.purchases==0 and #s.refunds==0 and s.points==3 and s.externalAccesses==0,
    'Browsing must never transact or access Framework')
p.close()
s.interfaces.RequiemPerks=nil
assert(p.show() and textAt(s.element,'ConstellationUnavailable'))
s.learn();assert(#s.purchases==0,'Missing owner remains inert under the E key')
assert(textAt(s.element,'ConstellationUnavailable') and not named(s.element,'perkDetailsDocument'))
buttonFor(s.element,'ConstellationClose').events.mouseRelease({button=1})
assert(not p.isOpen())

-- All 19 actual tile cases remain reachable in logical Retina/letterbox sizes.
for _,viewport in ipairs({{x=1600,y=900},{x=1728,y=1084},{x=3000,y=900},{x=1280,y=720}}) do
    s,p=fixture();s.screen={x=viewport.x*2,y=viewport.y*2};s.layer=viewport
    assert(showTree(s))
    local logicalGraph=copy(s.lastSnapshot)
    local logicalMain=geometry.main(logicalGraph,'requiem.destruction.apprentice',1)
    buttonFor(s.element,'ConstellationAllSkills').events.mouseRelease({button=1})
    local logicalMini,logicalRect=geometry.mini(s.lastOverview,'destruction')
    checkZoom(s,logicalMain,logicalMini,mainRect,logicalRect,0,1,logicalGraph,'requiem.destruction.apprentice')
    p.onFrame(.225)
    checkZoom(s,logicalMain,logicalMini,mainRect,logicalRect,.5,.5,logicalGraph,'requiem.destruction.apprentice')
    p.onFrame(.225)
    for _,tree in ipairs(s.lastOverview.trees) do
        local tile=assert(named(s.element,'perkSkillTile.'..tree.id))
        assertReachable(s.element,tile,viewport)
        tile.events.mouseRelease({button=3})
    end
    assert(#s.purchases==0 and s.overviews==2 and s.snapshots==1);p.close()
end

-- Closing, load/ownership loss and render errors discard pending navigation.
for _,ending in ipairs({'escape','close','mode','update-error','load','inactive'}) do
    s,p=fixture();assert(showTree(s))
    local host=s.loadOwner()
    buttonFor(s.element,'ConstellationAllSkills').events.mouseRelease({button=1})
    p.onFrame(.06)
    local pendingSnapshots=s.snapshots
    if ending=='escape' then p.onKeyPress({code=s.keys.Escape})
    elseif ending=='close' then p.close()
    elseif ending=='mode' then s.mode='Dialogue';p.onFrame(.02)
    elseif ending=='update-error' then s.updateError=true;p.onFrame(.02)
    elseif ending=='load' then host.engineHandlers.onLoad()
    else host.engineHandlers.onInactive() end
    assert(not p.isOpen() and s.document.destroyed)
    p.onFrame(.5);s.learn()
    assert(s.snapshots==pendingSnapshots and #s.purchases==0,'No deferred navigation or action survives closure')
end
print('PASS true constellation zoom in both directions, style/clipping interpolation, mini-only tree entry, count-free borderless 19-tree overview, logical bounds and cancelled navigation')

-- Mouse and the menu-local E key share the permanent-purchase path.
-- Disabled actions, secondary clicks and stale callbacks cannot transact.
s,p=fixture()
s.learn();assert(#s.purchases==0 and s.snapshots==0,'Closed E handler is inert')
assert(showTree(s))
local snapshotsBeforePurchase=s.snapshots
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=3})
assert(#s.purchases==0 and #s.refunds==0 and s.snapshots==snapshotsBeforePurchase)
local staleLearn=buttonFor(s.element,'PerkWindowLearn').events.mouseRelease
openOverview(s)
staleLearn({button=1})
assert(#s.purchases==0 and s.snapshots==snapshotsBeforePurchase and not buttonFor(s.element,'PerkWindowLearn'),
    'Overview removes purchase controls and blocks a prior enabled button callback')
selectTree(s,'destruction');p.onKeyPress({code=s.keys.UpArrow})
snapshotsBeforePurchase=s.snapshots
s.mode='Dialogue';s.learn();staleLearn({button=1})
assert(#s.purchases==0 and s.snapshots==snapshotsBeforePurchase,'Another UI mode blocks the shared purchase gate')
s.mode='Interface'
local documentBeforePurchase=s.document
documentBeforePurchase.nativeScroll=91
s.learn()
assert(s.document==documentBeforePurchase and s.document.nativeScroll==91 and not documentBeforePurchase.destroyed,
    'A purchase with unchanged text preserves the independent native scroll viewport')
assert(#s.purchases==1 and s.purchases[1]=='requiem.destruction.apprentice'
    and s.owned['requiem.destruction.apprentice'] and s.points==2)
assert(s.snapshots==snapshotsBeforePurchase+1 and title(s.element)=='Apprentice'
    and textAt(s.element,'ConstellationOwned') and textAt(s.element,'ConstellationPoints:2'))
s.learn();staleLearn({button=1})
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(#s.purchases==1,'Repeated E and mouse releases cannot rebuy an owned perk')
hitboxes(s.element)[3].events.mouseRelease({button=1})
assert(textAt(s.element,'ConstellationAvailable'))
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(s.points==1 and s.owned['requiem.destruction.pyromancy']
    and s.purchases[2]=='requiem.destruction.pyromancy')
assert(not buttonFor(s.element,'PerkWindowRefund') and not textAt(s.element,'PerkWindowRefundHint')
    and not textAt(s.element,'PerkWindowLearnHint') and #s.refunds==0)
p.close();s.learn();staleLearn({button=1})
assert(#s.purchases==2 and #s.refunds==0 and s.points==1,'Closing leaves no latent purchase callback')

-- Both inputs must reject owned and locked selections before calling ownership.
s,p=fixture();assert(showTree(s))
hitboxes(s.element)[1].events.mouseRelease({button=1});s.learn()
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(title(s.element)=='Novice' and #s.purchases==0,'An owned root is not purchasable')
hitboxes(s.element)[3].events.mouseRelease({button=1});s.learn()
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(textAt(s.element,'ConstellationLocked') and #s.purchases==0 and s.snapshots==1,
    'Unmet perk requirements block both purchase routes')
p.close()

-- A stale available view can be rejected by the owner. Errors and rejections
-- must keep the window open and refresh without changing ownership, via either input.
for _,failure in ipairs({'reject','error'}) do
    for _,route in ipairs({'mouse','activate'}) do
        s,p=fixture();assert(showTree(s))
        local failedDocument=s.document
        s.nodesByTree.destruction[2].description=s.nodesByTree.destruction[2].description..'\nChanged authoritative text.'
        if failure=='reject' then s.purchaseReject=true else s.purchaseError=true end
        if route=='mouse' then buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
        else s.learn() end
        assert(p.isOpen() and s.mode=='Interface' and #s.purchases==1 and s.points==3
            and not s.owned['requiem.destruction.apprentice'])
        assert(s.snapshots==2 and textAt(s.element,'PerkWindowActionFailed') and textAt(s.element,'ConstellationPoints:3'))
        assert(failedDocument.destroyed and s.document~=failedDocument
            and s.document.layout.props.text:find('Changed authoritative text.',1,true),
            'Changed authoritative content replaces the native document even when the selected node is unchanged')
        s.purchaseReject=false;s.purchaseError=false
        if route=='mouse' then s.learn()
        else buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1}) end
        assert(s.points==2 and #s.purchases==2 and s.snapshots==3
            and not textAt(s.element,'PerkWindowLearnHint') and not textAt(s.element,'PerkWindowActionFailed'))
        assert(#s.refunds==0 and s.externalAccesses==0);p.close()
    end
end

-- Refresh after a successful transaction disables further purchases at zero.
s,p=fixture();s.points=1;assert(showTree(s))
s.learn()
assert(s.points==0 and textAt(s.element,'ConstellationPoints:0'))
hitboxes(s.element)[3].events.mouseRelease({button=1});s.learn()
buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(#s.purchases==1 and s.snapshots==2 and textAt(s.element,'ConstellationLocked'))
p.close()
-- External point changes reject a stale view and become authoritative on refresh.
s,p=fixture();assert(showTree(s));s.points=0;s.learn()
assert(#s.purchases==1 and s.snapshots==2 and textAt(s.element,'ConstellationPoints:0')
    and textAt(s.element,'PerkWindowActionFailed') and not s.owned['requiem.destruction.apprentice'])
s.learn();assert(#s.purchases==1,'Fresh no-points view cannot repeat an owner call');p.close()

-- Switching the catalogue also switches the transaction target and summary.
s,p=fixture();assert(showTree(s))
openOverview(s)
selectTree(s,'restoration')
s.learn()
assert(s.purchases[1]=='requiem.restoration.novice' and s.points==2
    and textAt(s.element,'ConstellationOwned'))
noLearnedCounts(s.element)
assert(s.snapshotTrees[#s.snapshotTrees]=='restoration')
s.learn();buttonFor(s.element,'PerkWindowLearn').events.mouseRelease({button=1})
assert(#s.purchases==1 and #s.refunds==0 and s.points==2,
    'Learned alternate-tree perk is permanent and cannot be repurchased')
assert(s.externalAccesses==0);p.close()

-- Other modes retain their state; only the preview's Interface lease is removed.
s,p=fixture();s.mode='Inventory'
assert(not p.show() and not p.isOpen() and s.added==0 and s.removed==0)
s.mode=nil;assert(p.show());s.mode='Dialogue';p.onFrame(.1)
assert(not p.isOpen() and s.mode=='Dialogue' and s.removed==1 and s.destroys==1)
s,p=fixture();s.createError=true
assert(not p.show() and not p.isOpen() and s.mode==nil and s.added==0 and s.removed==0)
assert(#s.modeRequests==0,'Layout/create failures must never queue an Interface-to-nil cycle')
s,p=fixture();s.addModeError=true
assert(not p.show() and not p.isOpen() and s.mode==nil and s.added==0 and s.removed==0)
assert(s.destroys==1,'A failed mode acquisition must destroy the already-created view')

-- Opening failure creates no speculative skill document; replacing a selected
-- tree's document can still fail without leaking the window or Interface.
s,p=fixture();s.rootCreateError=true
assert(not p.show() and not p.isOpen() and s.document==nil and s.documentDestroys==0
    and s.added==0 and s.removed==0 and #s.modeRequests==0)
s,p=fixture();assert(showTree(s));s.documentCreateError=true
hitboxes(s.element)[3].events.mouseRelease({button=1})
assert(not p.isOpen() and s.mode==nil and s.document.destroyed and s.destroys==1)

-- A renderer error after creation must also release the owned UI mode.
s,p=fixture();assert(showTree(s));s.updateError=true
pcall(p.onFrame,.1)
assert(not p.isOpen() and s.mode==nil,'Frame rendering error must release Interface ownership')
s,p=fixture();assert(showTree(s));s.updateError=true;s.screen={x=1920,y=1080}
p.onFrame(.01)
assert(not p.isOpen() and s.mode==nil,'Resize rendering error must release Interface ownership')
s,p=fixture();assert(showTree(s));s.updateError=true
hitboxes(s.element)[3].events.mouseRelease({button=1})
assert(not p.isOpen() and s.mode==nil,'Selection rendering error must release Interface ownership')

-- Existing configurable hotkey always opens the neutral overview, including
-- after a tree was used, after load and through the explicit event entry point.
s,p=fixture();local owner=s.loadOwner();local handlers=owner.engineHandlers
assert(s.gameplayInput.allowed(),'A closed perk window must leave gameplay shortcuts available')
s.pressed=true;handlers.onUpdate();assert(p.isOpen() and s.externalAccesses==0)
assertOpeningOverview(s)
assert(s.snapshots==0 and s.overviews==1 and s.document==nil)
-- Native Interface propagation can lag behind the custom element's lifetime.
-- The owner query must still block every gameplay shortcut during this gap.
s.mode=nil
assert(s.gameplayInput.blocked(),'Visible perk element without native Interface must block gameplay shortcuts')
s.pressed=false;handlers.onUpdate();s.pressed=true;handlers.onUpdate()
assert(p.isOpen(),'A second shortcut during Interface propagation toggled the perk window')
s.mode='Interface'
assert(#s.purchases==0,'Opening an overview never purchases a perk')
selectTree(s,'restoration')
assert(title(s.element)=='Restoration Novice' and s.snapshots==1)
handlers.onUpdate();assert(p.isOpen(),'Held hotkey must not toggle repeatedly')
s.pressed=false;handlers.onUpdate();s.pressed=true;handlers.onUpdate()
assert(p.isOpen(),'A gameplay hotkey must not toggle even its own open menu')
p.close()
assert(s.gameplayInput.allowed(),'Closing the perk element must release its custom-menu query')
s.pressed=true;handlers.onUpdate();assert(not p.isOpen(),'Closing a menu must not replay its held hotkey')
s.pressed=false;handlers.onUpdate();s.confirmed=false;s.pressed=true;handlers.onUpdate()
assert(not p.isOpen() and s.externalAccesses==0)
s.confirmed=true;s.pressed=false;handlers.onUpdate();s.pressed=true;handlers.onUpdate()
assert(p.isOpen());assertOpeningOverview(s)
assert(s.snapshots==1 and s.overviews==2 and s.document.destroyed,
    'Reopening after another tree does not create or query a last/default tree')
local ownerPickerRequests=#s.modeRequests
local ownerPickerRemovals=s.removed
selectTree(s,'destruction');openOverview(s)
assert(p.isOpen() and s.mode=='Interface' and named(s.element,'perkSkillTile.restoration'))
assert(s.removed==ownerPickerRemovals and #s.modeRequests==ownerPickerRequests,
    'Owner routing must keep the overview inside the same window')
local snapshotsBeforeLoad=s.snapshots
handlers.onLoad();assert(not p.isOpen() and s.mode==nil)
owner.eventHandlers.RequiemOpenPerkPreview();assert(p.isOpen());assertOpeningOverview(s)
assert(s.snapshots==snapshotsBeforeLoad,'Load/event opening cannot restore a forced last-tree selection')
handlers.onInactive();assert(not p.isOpen() and s.mode==nil)
s.mode='Inventory';s.pressed=false;handlers.onUpdate();s.pressed=true;handlers.onUpdate()
assert(not p.isOpen() and s.externalAccesses==0 and s.mode=='Inventory',
    'Blocked owned window must preserve the active UI mode')
assert(#s.purchases==0 and #s.refunds==0 and s.triggerRegistrations==0,
    'Hotkey and lifecycle callbacks cannot transact or register native purchase input')
print('PASS permanent perk window: E and mouse purchases, all admission guards, rejection refresh, tree switching, layout, selection, scrolling, zoom, resize, strict keyboard, ownership/error cleanup, missing owner and hotkey')

-- Optional navigation enters through the same existing PLAYER owner rather
-- than creating another preview instance or bypassing the profile gate.
s,p=fixture();owner=s.loadOwner()
assert(owner.interfaceName=='RequiemPerkMenu')
local public=owner.interface
assert(public.isAvailable() and public.canOpen() and not public.isOpen())
s.mode='Interface'
assert(public.isAvailable() and not public.canOpen() and not public.show()
    and s.mode=='Interface' and #s.created==0,
    'The selector may inspect availability inside its own Interface but must close before opening perks')
s.mode='Dialogue'
assert(public.isAvailable() and not public.canOpen() and not public.show()
    and s.mode=='Dialogue' and #s.created==0,'Public opening cannot replace a foreign mode')
s.mode=nil
assert(public.show() and public.isOpen() and s.mode=='Interface');assertOpeningOverview(s)
assert(s.snapshots==0 and s.overviews==1 and s.added==1,
    'Public opening uses the genuine All Skills overview and one Interface')
local publicCreated,publicAdded,publicRemoved=#s.created,s.added,s.removed
assert(public.isAvailable() and not public.canOpen() and not public.show() and p.isOpen()
    and #s.created==publicCreated and s.added==publicAdded and s.removed==publicRemoved,
    'Repeated public opening must not toggle, duplicate or rebuild the existing window')
selectTree(s,'restoration');owner.engineHandlers.onLoad()
assert(not public.isOpen() and public.canOpen() and public.show());assertOpeningOverview(s)
assert(s.snapshots==1 and s.overviews==2,
    'Public reopening after load/tree selection cannot restore a last-tree page')
owner.engineHandlers.onInactive();assert(not public.isOpen() and s.mode==nil)
s.confirmed=false
assert(not public.isAvailable() and not public.canOpen() and not public.show())
s.confirmed=true
local leveling=s.interfaces.RequiemLeveling
s.interfaces.RequiemLeveling=nil
assert(not public.isAvailable() and not public.canOpen() and not public.show())
s.interfaces.RequiemLeveling={getState=function()error('Modeled unavailable profile')end}
assert(not public.isAvailable() and not public.canOpen() and not public.show())
s.interfaces.RequiemLeveling=leveling
s.config.constellationPreview.enabled=false
assert(not public.isAvailable() and not public.canOpen() and not public.show())
assert(#s.purchases==0 and #s.refunds==0 and s.triggerRegistrations==0,
    'Public availability/opening cannot transact or register duplicate native input')
s,p=fixture();s.config.perkMenuHotkey.enabled=false;owner=s.loadOwner();public=owner.interface
s.pressed=true;owner.engineHandlers.onUpdate();assert(not p.isOpen())
assert(public.isAvailable() and public.canOpen() and public.show());assertOpeningOverview(s)
assert(s.snapshots==0 and s.overviews==1 and s.externalAccesses==0,
    'Disabling only the dedicated action must leave explicit menu navigation available')
owner.engineHandlers.onInactive()
print('PASS public perk-menu owner: availability, profile/config gates, foreign modes, idempotent opening, All Skills, lifecycle and independently disabled hotkey')

-- Native Stats alone precedes the papers. Even a staged confirmed class may
-- enter Perks only when the same tutorial unlocks Inventory.
s,p=fixture();s.finished=false;owner=s.loadOwner();public=owner.interface
s.interfaces.UI.WINDOW={Stats='Stats',Inventory='Inventory'}
local allowed={Stats='Stats'}
s.interfaces.UI.getWindowsForMode=function(mode)assert(mode=='Interface');return allowed end
assert(not public.isAvailable() and not public.show() and not p.isOpen())
allowed.Inventory='Inventory'
assert(public.isAvailable() and public.show() and p.isOpen() and not s.finished)
owner.engineHandlers.onInactive()
allowed.Inventory=false
assert(not public.isAvailable(),'False permission is not an enabled native window')
s.finished=true
assert(public.isAvailable(),'Finished/debug characters retain ordinary availability')
print('PASS tutorial perk access: staged profile waits for native Inventory papers permission; native completion gate remains independent')

-- Actual OpenMW hierarchy: Actor.stats has no skills. Prefer Requiem's
-- canonical base-skill owner; only the NPC API offers native skill getters.
s,p=fixture();s.interfaces.RequiemLeveling.getSkillBase=nil
assert(showTree(s) and textAt(s.element,'ConstellationSkill:37'));p.close()
s.interfaces.RequiemLeveling.getSkillBase=function()return 0 end
assert(showTree(s) and textAt(s.element,'ConstellationSkill:0'));p.close()
-- Opening failures and disabled config fail closed without external fallback.
s,p=fixture();s.createError=true;owner=s.loadOwner();s.pressed=true
owner.engineHandlers.onUpdate()
assert(not p.isOpen() and s.externalAccesses==0 and s.mode==nil)
s,p=fixture();s.config.constellationPreview.enabled=false
assert(not p.isEnabled() and not p.show() and #s.created==0 and s.added==0 and s.snapshots==0)
s.learn();assert(#s.purchases==0,'E cannot purchase without an enabled window')
owner=s.loadOwner();s.pressed=true;owner.engineHandlers.onUpdate()
owner.eventHandlers.RequiemOpenPerkPreview()
assert(not p.isOpen() and s.mode==nil and #s.created==0 and s.externalAccesses==0)
s,p=fixture();s.config.perkMenuHotkey.enabled=false
owner=s.loadOwner();s.pressed=true;owner.engineHandlers.onUpdate()
assert(not p.isOpen() and #s.created==0 and s.externalAccesses==0)
print('PASS native NPC skill API hierarchy and disabled/failing owned menu without Framework access')

local function levelFixture()
    local state,preview=fixture()
    state.levelingState={characterLevel=2,levelXp=75,levelXpRequired=187.5,
        pendingAttributePoints=2,pendingResourceChoices=1,maxHealthBase=100,maxMagickaBase=120,maxFatigueBase=90}
    state.points=101
    state.levelMessages={Level_Up_Level2='Native reflection for level two.',Level_Up_Level3='Native reflection for level three.',Level_Up_Default='Native default reflection.'}
    state.actorStats.attributes={};state.actorStats.dynamic={}
    state.dynamic={health={current=60,base=120,modifier=25},fatigue={current=80,base=90,modifier=0},magicka={current=40,base=120,modifier=-10}}
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        local stat={base=40,modified=40};state.actorStats.attributes[id]=function()return stat end
    end
    state.interfaces.RequiemMovement={getSourceSpeed=function()return state.actorStats.attributes.speed().modified end}
    for id,stat in pairs(state.dynamic)do state.actorStats.dynamic[id]=function()return stat end end
    state.applications={}
    state.interfaces.RequiemLeveling.applyLevelRewards=function(attrs,resources,expectedLevel)
        assert(expectedLevel==state.levelingState.characterLevel)
        state.applications[#state.applications+1]={attrs=copy(attrs),resources=copy(resources)}
        if state.rejectReward then return false end
        state.levelingState.pendingAttributePoints=0;state.levelingState.pendingResourceChoices=0
        for id,amount in pairs(attrs)do
            local stat=state.actorStats.attributes[id]();stat.base=stat.base+amount
        end
        if (state.moreLevels or 0)>0 then
            state.moreLevels=state.moreLevels-1
            state.levelingState.characterLevel=state.levelingState.characterLevel+1
            state.levelingState.pendingAttributePoints=2;state.levelingState.pendingResourceChoices=1
            state.points=state.points+1
        end
        return true
    end
    return state,preview
end
do
    for _,viewport in ipairs({{x=640,y=480},{x=800,y=600},{x=1600,y=900},{x=2560,y=1440}})do
        local state,preview=levelFixture()
        state.screen={x=viewport.x*2,y=viewport.y*2};state.layer=viewport
        state.levelingState.pendingAttributePoints=0;state.levelingState.pendingResourceChoices=0
        assert(preview.show())
        local scale=math.min(viewport.x/1600,(viewport.y-48)/900)
        local meter=assert(named(state.element,'perkCharacter.progress'))
        local frame=assert(named(state.element,'perkCharacter.frame'))
        local fill=assert(named(state.element,'perkCharacter.fill'))
        local highlight=assert(named(state.element,'perkCharacter.highlight'))
        local bounds=assertReachable(state.element,meter,viewport)
        near(bounds.w,355*scale);near(bounds.h,18*scale)
        assert(not named(state.element,'perkCharacter.xp'),'Character XP must have no numeric caption')
        local title=assertReachable(state.element,named(state.element,'perkCharacter.level'),viewport)
        near(bounds.y,title.y+title.h+6*scale,'Removing the XP row must close the gap below the level')
        near(frame.props.position.x,2*scale);near(frame.props.size.x,351*scale)
        near(frame.props.color.r,0x84/255);near(frame.props.alpha,.85)
        near(fill.props.position.x,5*scale);near(fill.props.size.y,8*scale)
        near(fill.props.color.r,0xdb/255);near(highlight.props.size.y,2*scale)
        local ready=assertReachable(state.element,named(state.element,'perkCharacter.ready'),viewport)
        assert(bounds.y+bounds.h<ready.y,'The framed level meter must leave room for its sleep caption')
        local layout=state.element.layout
        for _,case in ipairs({{0,187.5,0},{75,187.5,.4},{500,187.5,1},{-10,187.5,0},{75,0,0}})do
            state.levelingState.levelXp=case[1];state.levelingState.levelXpRequired=case[2]
            preview.onFrame(.21)
            assert(state.element.layout==layout and named(state.element,'perkCharacter.fill')==fill,
                'Level XP updates must retain the native meter and graph widgets')
            near(fill.props.size.x,345*scale*case[3]);near(highlight.props.size.x,fill.props.size.x)
            assert(fill.props.visible==(case[3]>0) and highlight.props.visible==fill.props.visible,
                'Empty XP must hide both fill and highlight; later XP restores them')
        end
        buttonFor(state.element,'PerkCharacterTitle').events.mouseRelease({button=1})
        assert(named(state.element,'perkCharacter.progress').props.visible==false,
            'Character overlay must hide the entire level meter, including its frame')
        buttonFor(state.element,'PerkCharacterBack').events.mouseRelease({button=1})
        assert(named(state.element,'perkCharacter.progress').props.visible==true)
        preview.close()
    end
end
print('PASS shared resource skin for character level only: scaled frame/inset fill, live empty/partial/full XP, logical Retina bounds and Character overlay visibility')
s,p=levelFixture();assert(p.show())
assert(named(s.element,'perkLevelRewards') and named(s.element,'perkSkillOverview'))
local modal=named(s.element,'perkLevelRewards')
assert(s.element.layout.content[#s.element.layout.content]==modal
    and not walk(named(s.element,'perkPage'),function(node)return node==modal end),
    'Level reward window must paint above the ordinary perk page, never replace/become its contents')
assert(modal.events.mousePress({button=1})==false and modal.events.mouseRelease({button=1})==false
    and modal.events.mouseClick({button=1})==false and modal.props.propagateEvents==false,
    'Modal shield consumes pointer input outside the dialog')
assert(named(s.element,'levelRewardWindow').template.content[1].props.alpha==.60
    and named(s.element,'levelRewardAttributePanel').template.content[1].props.alpha==.50,
    'Use the actual shared class-style panel template and presentation settings')
assert(textAt(s.element,'LevelUpTitle').template==s.interfaces.MWUI.templates.textHeader)
local function backgroundCaptionsVisible(state,visible)
    local overview=named(state.element,'perkSkillOverview')
    for _,key in ipairs({'PerkWindowCombat','PerkWindowMagic','PerkWindowStealth'})do
        local found=walk(overview,function(node)return node.props and node.props.text==key end)
        assert(not found,'Group captions stay absent with or without a reward modal')
    end
    for _,tree in ipairs(state.lastOverview.trees)do
        local tile=named(state.element,'perkSkillTile.'..tree.id)
        local title=walk(tile,function(node)return node.props and node.props.text==tree.name end)
        assert((title~=nil)==visible,'Skill names only disappear while reward modal is open')
        assert((named(state.element,'perkSkillProgress.'..tree.id)~=nil)==visible,
            'Skill progress must follow reward-modal background visibility')
        assert(walk(tile,function(node)return node.type=='Image' end),'Keep the constellations visible')
    end
end
backgroundCaptionsVisible(s,false)
assert(not named(s.element,'levelRewardPlus.strength') and not named(s.element,'levelRewardMinus.strength'))
selectTree(s,'destruction');assert(not named(s.element,'perkClose'),'Reward modal must replace background action hints')
p.onKeyPress({code=s.keys.UpArrow});p.onMouseWheel(1);s.learn()
local rewardLayout=s.element.layout
for _,key in ipairs({'W','A','S','D','DownArrow'})do
    assert(p.onKeyPress({code=s.keys[key],symbol='ц'})==true and s.element.layout==rewardLayout,
        'Level reward modal consumes physical movement keys without navigating the background')
end
assert(p.isOpen() and named(s.element,'perkSkillOverview') and named(s.element,'perkLevelRewards')
    and not named(s.element,'perkGraph') and not named(s.element,'perkZoom') and #s.purchases==0,
    'Background navigation, close, wheel and E purchase must remain blocked')
assert(textAt(s.element,'ConstellationPoints:101') and textAt(s.element,'PerkCharacterLevel:2'))
assert(named(s.element,'perkCharacter.health').props.text=='ResourceHealth   60 / 145')
assert(named(s.element,'perkCharacter.magicka').props.text=='ResourceMagicka   40 / 110')
assert(math.abs(named(s.element,'perkCharacter.fill').props.size.x-138*(852/900))<1e-6)
local messageBefore=s.rewardDocument
assert(messageBefore.layout.props.text:find(s.levelMessages.Level_Up_Level2,1,true)
    and messageBefore.layout.type=='TextEdit' and messageBefore.layout.props.readOnly
    and messageBefore.layout.props.multiline and messageBefore.layout.props.wordWrap)
assert(#s.gmstQueries==1 and s.gmstQueries[1]=='Level_Up_Level2',
    'Read the committed level, with no off-by-one from the native pre-commit dialog')
messageBefore.nativeScroll=25
local function previewValue(state,id)
    return assert(walk(named(state.element,id),function(node)
        return node.props and type(node.props.text)=='string' and node.props.text:match('^%d+$')
    end))
end
local function assertWhite(node)
    local color=node.props.textColor
    assert(color and color.r==1 and color.g==1 and color.b==1,'Selected preview must be white')
end
assert(previewValue(s,'levelRewardAttribute.strength').props.text=='40')
assert(previewValue(s,'levelRewardResource.health').props.text=='100')
assert(not walk(s.element.layout,function(node)
    local size=node.props and node.props.size
    return node.type=='Image' and size and size.x>10 and size.y==1
end),'Perk chrome/buttons must not draw decorative horizontal underlines')
assert(not walk(named(s.element,'perkLevelRewards'),function(node)
    local value=node.props and node.props.text
    return type(value)=='string' and (value:find('→',1,true) or value:find('·',1,true) or value:find('___',1,true))
end),'Do not draw value pairs or typographic separator glyphs')
buttonFor(s.element,'LevelUpConfirm').events.mouseRelease({button=1});s.learn()
assert(#s.applications==0 and #s.purchases==0,'incomplete reward / E must not spend')
local function rewardClick(id)
    local events=named(s.element,id).events;(events.mouseClick or events.mouseRelease)({button=1})
end
rewardClick('levelRewardAttribute.strength')
assert(previewValue(s,'levelRewardAttribute.strength').props.text=='41' and s.actorStats.attributes.strength().base==40)
assertWhite(previewValue(s,'levelRewardAttribute.strength'))
assert(s.rewardDocument==messageBefore and not messageBefore.destroyed and messageBefore.nativeScroll==25,
    'Selecting an attribute must preserve the native message scroll')
assert(named(s.element,'levelRewardAttribute.strength').content[2].props.alpha==.95,
    'Selected attribute uses the actual shared selectionSlot accent')
rewardClick('levelRewardAttribute.strength')
assert(named(s.element,'levelRewardAttribute.strength').content[2].props.alpha==0)
assert(previewValue(s,'levelRewardAttribute.strength').props.text=='40' and previewValue(s,'levelRewardAttribute.strength').props.textColor==nil)
rewardClick('levelRewardAttribute.strength')
rewardClick('levelRewardResource.health');rewardClick('levelRewardResource.magicka')
assert(previewValue(s,'levelRewardResource.magicka').props.text=='125');assertWhite(previewValue(s,'levelRewardResource.magicka'))
assert(previewValue(s,'levelRewardResource.health').props.text=='100' and previewValue(s,'levelRewardResource.health').props.textColor==nil)
buttonFor(s.element,'LevelUpConfirm').events.mouseRelease({button=1});assert(#s.applications==0)
rewardClick('levelRewardAttribute.personality');rewardClick('levelRewardAttribute.agility')
assert(named(s.element,'levelRewardAttribute.agility').content[2].props.alpha==0,
    'A third attribute cannot enter the two-selection draft')
s.rejectReward=true;buttonFor(s.element,'LevelUpConfirm').events.mouseRelease({button=1})
assert(#s.applications==1 and named(s.element,'perkLevelRewards') and named(s.element,'perkSkillOverview'))
assert(s.applications[1].attrs.strength==1 and s.applications[1].attrs.personality==1 and s.applications[1].attrs.luck==nil
    and s.applications[1].resources.magicka==1 and s.applications[1].resources.health==nil)
s.rejectReward=false
rewardClick('levelRewardAttribute.strength');rewardClick('levelRewardAttribute.personality');rewardClick('levelRewardResource.health')
buttonFor(s.element,'LevelUpReset').events.mouseRelease({button=1})
buttonFor(s.element,'LevelUpConfirm').events.mouseRelease({button=1});assert(#s.applications==1)
rewardClick('levelRewardAttribute.strength');rewardClick('levelRewardAttribute.personality');rewardClick('levelRewardResource.fatigue')
local oldConfirm=buttonFor(s.element,'LevelUpConfirm')
oldConfirm.events.mouseRelease({button=1});oldConfirm.events.mouseRelease({button=1})
assert(#s.applications==2 and s.applications[2].resources.fatigue==1)
assert(messageBefore.destroyed,'The message viewport must be destroyed after the final reward')
assertOpeningOverview(s);backgroundCaptionsVisible(s,true);assert(s.points==101 and #s.purchases==0 and s.added==1 and s.removed==0)
selectTree(s,'destruction')
local documentBefore=s.document;local layoutBefore=s.element.layout
s.dynamic.health.current=25;s.levelingState.levelXp=500;s.levelingState.levelReady=true
p.onFrame(.21)
assert(s.document==documentBefore and not documentBefore.destroyed and s.element.layout==layoutBefore,
    'live resources/XP must update in place without recreating the selected description')
assert(named(s.element,'perkCharacter.health').props.text=='ResourceHealth   25 / 145')
assert(named(s.element,'perkCharacter.fill').props.size.x==345*(852/900) and textAt(s.element,'PerkCharacterSleep'))
s.levelingState.pendingAttributePoints=2;s.levelingState.pendingResourceChoices=1;s.levelingState.characterLevel=3
p.onFrame(.21);assert(named(s.element,'perkLevelRewards') and not named(s.element,'perkGraph'))
p.onKeyPress({code=s.keys.Escape});assert(not p.isOpen())
assert(p.show() and named(s.element,'perkLevelRewards'))
buttonFor(s.element,'LevelUpConfirm').events.mouseRelease({button=1});assert(#s.applications==2)
for _,viewport in ipairs({{x=640,y=480},{x=1600,y=900},{x=800,y=600},{x=1280,y=720},{x=2560,y=1440}})do
    s,p=levelFixture();s.screen=viewport;s.layer=viewport;assert(p.show())
    local attributeBottom=0
    local previous
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        local row=assertReachable(s.element,named(s.element,'levelRewardAttribute.'..id),viewport)
        assert(row.w<=320 and row.h<=28,'Attribute choices must remain compact list rows')
        if previous then
            near(row.x,previous.x);near(row.w,previous.w);near(row.h,previous.h)
            assert(previous.y+previous.h<row.y,'All seven attributes must share one non-overlapping vertical column')
        end
        attributeBottom=math.max(attributeBottom,row.y+row.h)
        previous=row
    end
    local reference=named(s.element,'levelRewardAttribute.strength')
    local referenceBounds=assertReachable(s.element,reference,viewport)
    local panelBounds=assertReachable(s.element,named(s.element,'levelRewardResourcePanel'),viewport)
    previous=nil
    for _,id in ipairs({'health','fatigue','magicka'})do
        local node=named(s.element,'levelRewardResource.'..id)
        local card=assertReachable(s.element,node,viewport)
        near(card.x,referenceBounds.x);near(card.w,referenceBounds.w);near(card.h,referenceBounds.h)
        assert(card.y>attributeBottom and card.y>=panelBounds.y and card.y+card.h<=panelBounds.y+panelBounds.h,
            'Three matching list rows must fit their panel beneath all seven attributes')
        for index=1,2 do
            local actual,expected=node.content[1].content[index],reference.content[1].content[index]
            near(actual.props.position.x,expected.props.position.x);near(actual.props.position.y,expected.props.position.y)
            near(actual.props.size.x,expected.props.size.x);near(actual.props.size.y,expected.props.size.y)
            near(actual.props.textSize,expected.props.textSize)
            assert(actual.template==expected.template and actual.props.textAlignH==expected.props.textAlignH
                and actual.props.textAlignV==expected.props.textAlignV,'Resource labels/values share attribute typography and alignment')
        end
        if previous then
            assert(previous.y+previous.h<card.y,'Vertical resource rows must not overlap')
        end
        previous=card
    end
    assert(previous.y+previous.h<assertReachable(s.element,named(s.element,'levelRewardHint'),viewport).y,
        'The allocation hint must remain below the vertical resource list')
    assertReachable(s.element,buttonFor(s.element,'LevelUpConfirm'),viewport)
    assertReachable(s.element,named(s.element,'levelRewardMessage'),viewport)
    assertReachable(s.element,named(s.element,'perkCharacter.health'),viewport)
    local bounds=assertReachable(s.element,named(s.element,'levelRewardWindow'),viewport)
    near(bounds.x,(viewport.x-bounds.w)/2);near(bounds.y,(viewport.y-48-bounds.h)/2)
    assert(bounds.w<=880 and bounds.h<=750 and bounds.x>=20 and bounds.y>=20,
        'Independent dialog scale keeps a readable compact size, centered with safe margins')
    rewardClick('levelRewardClose');assert(not p.isOpen() and s.levelingState.pendingAttributePoints==2)
    assert(p.show() and named(s.element,'perkLevelRewards'))
    s.screen={x=viewport.x*2,y=viewport.y*2};p.onFrame(.21)
    local retina=absoluteBounds(s.element,named(s.element,'levelRewardWindow'))
    near(retina.x,bounds.x);near(retina.y,bounds.y);near(retina.w,bounds.w);near(retina.h,bounds.h)
end
-- Each successful confirmation can reveal the next separate level, with a
-- fresh selection. Queued callbacks from the old modal cannot affect it.
s,p=levelFixture();s.moreLevels=1;assert(p.show())
rewardClick('levelRewardAttribute.strength');rewardClick('levelRewardAttribute.personality');rewardClick('levelRewardResource.health')
local priorLevelMessage=s.rewardDocument
local staleConfirm=named(s.element,'levelRewardConfirm')
local staleAttribute=named(s.element,'levelRewardAttribute.strength')
local staleResource=named(s.element,'levelRewardResource.magicka')
local staleClose=named(s.element,'levelRewardClose')
rewardClick('levelRewardConfirm')
assert(s.levelingState.characterLevel==3 and s.points==102 and #s.applications==1 and named(s.element,'perkLevelRewards'))
assert(textAt(s.element,'PerkCharacterLevel:3'));backgroundCaptionsVisible(s,false)
assert(priorLevelMessage.destroyed and s.rewardDocument~=priorLevelMessage
    and s.rewardDocument.layout.props.text:find(s.levelMessages.Level_Up_Level3,1,true))
staleConfirm.events.mouseRelease({button=1});staleAttribute.events.mouseClick({button=1})
staleResource.events.mouseClick({button=1});staleClose.events.mouseRelease({button=1})
assert(p.isOpen() and #s.applications==1 and not textAt(s.element,'PerkLevelFailed:nil'))
assert(named(s.element,'levelRewardAttribute.strength').content[2].props.alpha==0,
    'The next level begins with no selections; old callbacks cannot toggle it')
rewardClick('levelRewardConfirm');assert(#s.applications==1)
p.close();assert(p.show() and named(s.element,'perkLevelRewards'))
rewardClick('levelRewardAttribute.strength');rewardClick('levelRewardAttribute.personality');rewardClick('levelRewardResource.magicka')
rewardClick('levelRewardConfirm')
assert(#s.applications==2 and s.points==102 and s.actorStats.attributes.strength().base==42)
assertOpeningOverview(s);backgroundCaptionsVisible(s,true)
assert(s.added==2 and s.removed==1,'Sequential confirmations never cycle Interface; only explicit close/reopen does')
print('PASS two-level dialog sequence, shared selectable rows, two-choice cap/toggle, hidden/restored background labels and stale prior-level input')
print('PASS modal perk rewards: class-style overlay, input shield, compact logical/Retina bounds, distinct attributes, one resource, reset/refusal/stale clicks, confirm-to-overview, reopen, live level/XP/resources and scaled bounds')

-- Native level text uses the same configured level/default lookup as OpenMW.
-- Missing imports receive a short authored localized reflection, never an ID.
for _,case in ipairs({
    {level=25,settings={Level_Up_Default='Late-level native reflection.'},expected='Late-level native reflection.'},
    {level=2,settings={Level_Up_Level2='',Level_Up_Default='Default after empty level text.'},expected='Default after empty level text.'},
    {level=2,settings={},errors={Level_Up_Level2=true,Level_Up_Default=true},expected='PerkLevelReflectionFallback'},
})do
    s,p=levelFixture();s.levelingState.characterLevel=case.level;s.levelMessages=case.settings;s.gmstErrors=case.errors
    assert(p.show() and s.rewardDocument.layout.props.text:find(case.expected,1,true))
    assert(s.gmstQueries[1]=='Level_Up_Level'..case.level and s.gmstQueries[2]=='Level_Up_Default')
    local doc=s.rewardDocument;p.close();assert(doc.destroyed)
end
s,p=levelFixture();s.levelMessages.Level_Up_Level2=string.rep('Long localized reflection. ',200)
assert(p.show());local longMessage=s.rewardDocument;longMessage.nativeScroll=150
rewardClick('levelRewardAttribute.strength');p.onFrame(.21)
assert(s.rewardDocument==longMessage and longMessage.nativeScroll==150 and not longMessage.destroyed)
s.layer={x=800,y=600};p.onFrame(.21)
assert(longMessage.destroyed and s.rewardDocument~=longMessage)
assertReachable(s.element,named(s.element,'levelRewardMessage'),s.layer)
p.close();assert(s.rewardDocument.destroyed)
s,p=levelFixture();s.rootCreateError=true;assert(not p.show() and s.rewardDocument.destroyed)
s,p=levelFixture();s.rewardMessageCreateError=true;assert(not p.show() and s.mode==nil)
print('PASS single values/white selection, no underline separators, native level/default reflection, localized absent-settings fallback, long-text scroll and lifecycle cleanup')

-- The paper-stage opening carries a persistent hint through tree selection;
-- ordinary later openings recover their regular controls footer.
do
    local state=fixture()
    local preview=state.preview
    local hint='Your starting perk points are ready. Choose Lockpicking → Cheap Tricks to use lockpicks.'
    assert(preview.show({tutorial=hint}))
    assert(named(state.element,'perkTutorialHint').props.text==hint)
    local help=absoluteBounds(state.element,named(state.element,'perkTutorialHint'))
    local area=state.layer or state.screen
    assert(help.y>area.y*.8 and help.y+help.h<=state.hintLayout.props.position.y,
        'Navigation help belongs immediately above the bottom action strip')
    near(help.x+help.w/2,area.x/2)
    -- Rebuilds must retain the tutorial text while the same opening is active.
    preview.onFrame(.21)
    assert(named(state.element,'perkTutorialHint').props.text==hint)
    preview.close()
    assert(preview.show())
    preview.onKeyPress({code=state.keys.C})
    assert(not named(state.element,'perkCharacterSheet'),'The old C shortcut no longer opens Character')
    assert(not named(state.element,'perkTutorialHint') and buttonFor(state.element,'ConstellationOverviewControls'),
        'Ordinary navigation belongs in the action row, without another controls paragraph')
    preview.close()
end
print('PASS persistent paper-stage perk guidance and clean ordinary reopening')

-- Attribute descriptions use the real shared tooltip renderer, independently
-- of the reward draft and the root menu Element. Native font fit is not modeled.
do
    local ids={'strength','intelligence','willpower','agility','speed','endurance','personality'}
    local function localize(state,locale)
        state.labels={}
        for line in io.lines('l10n/Requiem/'..locale..'.yaml')do
            local key,value=line:match('^([%w_]+): "(.*)"$')
            if key then state.labels[key]=value:gsub('\\n','\n') end
        end
    end
    local function hover(state,id)
        local entry=assert(named(state.element,'levelRewardAttribute.'..id))
        assert(entry.events.mouseMove and entry.events.focusLoss,'Attributes need hover and leave callbacks')
        local viewport=state.layer or state.screen
        assert(entry.events.mouseMove({position={x=viewport.x-2,y=viewport.y-2}})==false)
        return assert(state.tooltip,'Hover must display the shared description tooltip'),entry
    end
    for _,locale in ipairs({'ru','en'})do
        local state,preview=levelFixture()
        localize(state,locale)
        state.layer={x=800,y=600};state.screen={x=1600,y=1200}
        assert(preview.show())
        for _,id in ipairs(ids)do
            local menu=state.element
            local key='Attribute'..id:sub(1,1):upper()..id:sub(2)
            local tooltip,entry=hover(state,id)
            assert(state.element==menu and not menu.destroyed and #state.applications==0 and #state.purchases==0
                and state.actorStats.attributes[id]().base==40 and entry.content[2].props.alpha==0,
                'Hover must not replace the menu, select a reward, change stats or spend anything')
            assert(tooltip.layout.layer=='Windows','Tooltip belongs above the perk window on its logical layer')
            assertReachable(tooltip,tooltip.layout,state.layer)
            local titleNode=assert(textAt(tooltip,assert(state.labels[key])))
            local description=assert(state.labels[key..'DescriptionRequiem'])
            local paragraph=assert(named(tooltip,'sharedItemTooltipDescription'))
            assert(paragraph.props.text:find(description:gsub('#','##'),1,true) and paragraph.props.multiline
                and paragraph.props.wordWrap and paragraph.props.autoSize==false and paragraph.props.readOnly,
                'All seven descriptions must preserve the complete canonical RU/EN text and native wrapping')
            near(tooltip.layout.props.size.x,500);near(paragraph.props.size.y,280)
            near(titleNode.props.textSize,18);near(paragraph.props.textSize,16)
            local created=#state.created
            entry.events.mouseMove({position={x=700,y=500}})
            assert(state.tooltip==tooltip and #state.created==created and state.tooltipUpdates>0,
                'Pointer movement repositions the same tooltip rather than recreating it')
            assert(entry.events.focusLoss()==false)
            preview.onFrame(0)
            assert(tooltip.destroyed and not state.tooltip,
                'Leaving an attribute clears its description')
            entry.events.mouseClick({button=1})
            local selectedTooltip,selectedEntry=hover(state,id)
            local selectedText=named(selectedTooltip,'sharedItemTooltipDescription').props.text
            assert(selectedText:find(' -> ',1,true) and state.actorStats.attributes[id]().base==40
                and #state.applications==0,'Selecting previews benefits without applying the reward')
            selectedEntry.events.mouseClick({button=1})
            local plainTooltip=hover(state,id)
            assert(not named(plainTooltip,'sharedItemTooltipDescription').props.text:find(' -> ',1,true),
                'Deselecting removes projected benefit values')
        end
        preview.close()
    end

    -- Bonuses use the effective source attribute, not its base or the hidden
    -- native Speed adapter. One immutable owner snapshot is cached per row.
    local state,preview=levelFixture()
    localize(state,'en')
    state.actorStats.attributes.endurance().modified=80
    state.actorStats.attributes.speed().modified=999
    local scans=0
    state.interfaces.RequiemDerivedAttributes={getBreakdown=function()
        scans=scans+1
        return {speed={value=80}}
    end}
    assert(preview.show())
    local tooltip,entry=hover(state,'endurance')
    local description=named(tooltip,'sharedItemTooltipDescription').props.text
    assert(description:find('+53.0%',1,true) and description:find('+35.0%',1,true)
        and description:find('+138.0%',1,true),'Current buffs affect only their attribute contribution')
    entry.events.focusLoss();tooltip.layout.events.focusGain();preview.onFrame(0)
    assert(state.tooltip==tooltip and not tooltip.destroyed,
        'The pointer can enter the native scrolling description without closing it')
    local beforeScans=scans
    entry.events.mouseMove({position={x=300,y=300}})
    assert(scans==beforeScans,'Moving the pointer reuses the row preview without scanning effects again')
    entry.events.mouseClick({button=1});tooltip=hover(state,'endurance')
    description=named(tooltip,'sharedItemTooltipDescription').props.text
    assert(description:find('+53.0% -> +53.6%',1,true),
        'A +1 base selection previews modified80 -> 81 rather than base40 -> 41')
    tooltip=hover(state,'speed')
    assert(named(tooltip,'sharedItemTooltipDescription').props.text:find('+10.0%',1,true),
        'Hidden native Speed compensation must not inflate the source benefit')
    named(state.element,'levelRewardReset').events.mouseRelease({button=1})
    tooltip=hover(state,'endurance')
    assert(not named(tooltip,'sharedItemTooltipDescription').props.text:find(' -> ',1,true))
    local staleTooltip=tooltip
    tooltip.layout.events.focusLoss();preview.onFrame(0)
    assert(tooltip.destroyed and not state.tooltip,'Leaving the popup clears it on the next frame')
    tooltip=hover(state,'endurance')
    staleTooltip.layout.events.focusLoss();preview.onFrame(0)
    assert(state.tooltip==tooltip and not tooltip.destroyed,'Stale popup focus callbacks cannot close a new popup')
    state.actorStats.attributes.endurance().modified=30
    state.actorStats.attributes.endurance().damage=10
    named(state.element,'levelRewardReset').events.mouseRelease({button=1})
    tooltip,entry=hover(state,'endurance')
    description=named(tooltip,'sharedItemTooltipDescription').props.text
    assert(not description:find('+53.0%',1,true) and description:find('+0.0%',1,true),
        'Attribute damage lowers its contribution rather than exposing the base bonus')
    entry.events.mouseClick({button=1});tooltip=hover(state,'endurance')
    assert(named(tooltip,'sharedItemTooltipDescription').props.text:find('+0.0% -> +19.5%',1,true),
        'A damaged source30 previews its actual next regeneration threshold at31')
    preview.close()

    local state,preview=levelFixture();assert(preview.show())
    local oldTooltip,oldStrength=hover(state,'strength')
    local currentTooltip,oldAgility=hover(state,'agility')
    assert(oldTooltip.destroyed)
    oldStrength.events.focusLoss()
    assert(state.tooltip==currentTooltip and not currentTooltip.destroyed,
        'Late leave from another row must not clear the current attribute description')
    oldAgility.events.mouseClick({button=1})
    assert(currentTooltip.destroyed and not state.tooltip and previewValue(state,'levelRewardAttribute.agility').props.text=='41',
        'Selecting still updates the reward draft and clears the old tooltip')
    oldAgility.events.mouseMove({position={x=300,y=300}})
    assert(not state.tooltip,'Queued hover from a rebuilt row must not recreate its description')
    currentTooltip=hover(state,'agility')
    oldStrength.events.focusLoss();oldAgility.events.focusLoss()
    assert(state.tooltip==currentTooltip and not currentTooltip.destroyed,
        'Queued leave from the old layout must not clear the current tooltip')
    state.layer={x=800,y=600};state.screen={x=1600,y=1200};preview.onFrame(.21)
    assert(currentTooltip.destroyed and not state.tooltip,'Resize clears the tooltip before rebuilding the menu')
    currentTooltip,oldAgility=hover(state,'agility')
    assertReachable(currentTooltip,currentTooltip.layout,state.layer)
    preview.close()
    assert(currentTooltip.destroyed and not state.tooltip,'Closing the window clears its attribute description')
    oldAgility.events.mouseMove({position={x=300,y=300}})
    assert(not state.tooltip,'Closed-menu hover cannot restore a tooltip')
    assert(preview.show());currentTooltip=hover(state,'strength')
    oldAgility.events.focusLoss()
    assert(state.tooltip==currentTooltip,'Old close-generation callbacks cannot hide a reopened tooltip')
    state.mode='Console';preview.onFrame(.01)
    assert(not preview.isOpen() and currentTooltip.destroyed and not state.tooltip,
        'Losing Interface ownership clears the tooltip together with the perk window')

    -- Closing an ordinary perk window must not steal a tooltip that it did not
    -- create (the helper is shared with other Requiem menus).
    state,preview=fixture();assert(preview.show())
    state.itemPicker.showTooltip('other.menu',{x=20,y=20},{title='Another menu'})
    local unrelated=assert(state.tooltip)
    preview.close()
    assert(state.tooltip==unrelated and not unrelated.destroyed,'Cleanup only owns attribute tooltips from this menu')
    state.itemPicker.hideTooltip()
end
print('PASS all seven RU/EN attribute hover descriptions: class typography, logical Retina bounds, nonmutating hover, cache, leave/rebuild/resize/close/mode cleanup and stale-callback ownership')

-- Every overview/tree reads the same canonical base skill as perk requirements,
-- including virtual skills and the two differently named native skill trees.
do
    local state,preview=fixture()
    state.skills={armorer=53,enchant=67,smithing=999,enchanting=999,armor=105,
        block=100,onehanded=33,twohanded=44,pickpocket=0,evasion=19.9}
    local aliases={smithing='armorer',enchanting='enchant'}
    local expectedProgress={}
    for index,tree in ipairs(state.fixtureTrees)do
        local fraction=tree.id=='pickpocket' and 0 or index/20
        expectedProgress[tree.id]=fraction
        state.progress[aliases[tree.id] or tree.id]={progress=fraction,skillXp=index*2,skillXpRequired=100+index}
    end
    -- The cap is presentation-only: the owner can retain zero/raw progress at
    -- or above100, and neither retained value means learning toward level101.
    state.progress.armor.progress=0;state.progress.block.progress=0
    assert(preview.show())
    local expected={smithing='53',enchanting='67',armor='105',block='100',onehanded='33',twohanded='44',pickpocket='0',evasion='19'}
    local trees=copy(state.lastOverview.trees)
    assert(#trees==19)
    for index,tree in ipairs(trees)do
        local value=assert(named(state.element,'perkSkillValue.'..tree.id))
        assert(value.props.text==(expected[tree.id] or '42'),'Wrong overview skill: '..tree.id)
        assertReachable(state.element,value,state.screen)
        local capped=tree.id=='armor' or tree.id=='block'
        local fraction=capped and 1 or expectedProgress[tree.id]
        assertSkillProgress(state,tree.id,fraction)
        selectTree(state,tree.id)
        assert(named(state.element,'perkSkillValue.'..tree.id).props.text=='ConstellationSkill:'..(expected[tree.id] or '42'))
        assertSkillProgress(state,tree.id,fraction,capped and 'ConstellationSkillMaximum' or '')
        openOverview(state)
    end
    local queried={}
    for _,id in ipairs(state.progressQueries)do queried[id]=true end
    assert(queried.armorer and queried.enchant and queried.onehanded and queried.twohanded and queried.evasion
        and queried.pickpocket and not queried.smithing and not queried.enchanting,
        'Progress reads use canonical native aliases and actual virtual skills')
    assert(not queried.armor and not queried.block,'Capped skills do not request progression toward another level')
    local value=named(state.element,'perkSkillValue.pickpocket')
    local bar,_,fill=assertSkillProgress(state,'pickpocket',0)
    local layout=state.element.layout
    local overviewReads=state.overviews
    state.skills.pickpocket=26;state.progress.pickpocket={progress=.75,skillXp=19.5,skillXpRequired=26}
    preview.onFrame(.21)
    assert(named(state.element,'perkSkillValue.pickpocket')==value and value.props.text=='26'
        and state.overviews==overviewReads and state.element.layout==layout,'Live skill refresh rebuilt the overview')
    assert(assertSkillProgress(state,'pickpocket',.75)==bar
        and named(state.element,'perkSkillProgressFill.pickpocket')==fill,'Live progress must update the existing fill')
    selectTree(state,'destruction')
    local document=state.document;document.nativeScroll=81
    value=named(state.element,'perkSkillValue.destruction')
    bar=named(state.element,'perkSkillProgress.destruction');layout=state.element.layout
    local caption=named(state.element,'perkSkillProgressText.destruction')
    state.skills.destruction=58;state.progress.destruction={progress=.6,skillXp=7.4,skillXpRequired=73}
    preview.onFrame(.21)
    assert(value==named(state.element,'perkSkillValue.destruction') and value.props.text=='ConstellationSkill:58'
        and state.document==document and document.nativeScroll==81 and state.element.layout==layout,
        'Live skill refresh reset the perk description scroll or rebuilt the page')
    assert(assertSkillProgress(state,'destruction',.6,'')==bar
        and named(state.element,'perkSkillProgressText.destruction')==caption,
        'Live XP updates only the bar, without reintroducing a numeric caption')
    -- The largest halos at both extremes exercise the full supported graph height.
    state.nodesByTree.armor[1].y=0
    state.nodesByTree.block[1].y=1
    state.owned[state.nodesByTree.armor[1].id]=true
    state.owned[state.nodesByTree.block[1].id]=true
    openOverview(state)
    for _,size in ipairs({{800,600},{960,540},{1024,768},{1600,900}})do
        state.layer={x=size[1],y=size[2]};state.screen={x=size[1]*2,y=size[2]*2};preview.onFrame(.21)
        local scale=math.min(size[1]/1600,(size[2]-48)/900)
        for _,tree in ipairs(trees)do
            local tileLayout=named(state.element,'perkSkillTile.'..tree.id)
            local tile=absoluteBounds(state.element,tileLayout)
            local title=absoluteBounds(state.element,textAt({layout=tileLayout},tree.name))
            local value=assertReachable(state.element,named(state.element,'perkSkillValue.'..tree.id),state.layer)
            local bounds=assertReachable(state.element,named(state.element,'perkSkillProgress.'..tree.id),state.layer)
            near(bounds.x,tile.x+16*scale)
            near(bounds.w,tile.w-32*scale);near(bounds.h,13.5*scale)
            local meter=assertReachable(state.element,named(state.element,'perkSkillProgressMeter.'..tree.id),state.layer)
            near(meter.w,bounds.w*.75);near(meter.x,bounds.x+(bounds.w-meter.w)/2)
            assert(bounds.y>=math.max(title.y+title.h,value.y+value.h)+scale-.001,
                'The progress bar must sit below both the skill name and its level in '..tree.id)
            local halos=sprites({layout=tileLayout},'halo')
            assert(#halos==#tree.nodes)
            for _,halo in ipairs(halos)do
                local top=tile.y+halo.position.y
                assert(top>=bounds.y+bounds.h+scale-.001 and top+halo.size.y<=tile.y+tile.h+.001,
                    'Every star halo must fit between the progress bar and the bottom of '..tree.id)
            end
        end
        selectTree(state,'destruction')
        local bounds=assertReachable(state.element,named(state.element,'perkSkillProgress.destruction'),state.layer)
        local captionBounds=assertReachable(state.element,named(state.element,'perkSkillProgressText.destruction'),state.layer)
        local valueBounds=assertReachable(state.element,named(state.element,'perkSkillValue.destruction'),state.layer)
        near(captionBounds.y,valueBounds.y)
        assert(captionBounds.x>valueBounds.x+valueBounds.w,'Detailed XP and skill level must have separate space on the same row')
        local track=assertReachable(state.element,named(state.element,'perkSkillProgressTrack.destruction'),state.layer)
        local graph=absoluteBounds(state.element,named(state.element,'perkGraph'))
        near(track.y,bounds.y+32*scale);near(track.h,12*scale)
        assert(bounds.y+bounds.h<graph.y,'Detailed XP caption and bar must remain above the unchanged graph')
        openOverview(state)
    end
    state.interfaces.RequiemLeveling.getSkillBase=function()error('Owner temporarily unavailable')end
    preview.onFrame(.21)
    assert(named(state.element,'perkSkillValue.destruction').props.text=='37'
        and named(state.element,'perkSkillValue.onehanded').props.text=='—',
        'Native fallback must not invent values for virtual skills')
    preview.close()
    state,preview=levelFixture();assert(preview.show())
    assert(named(state.element,'perkLevelRewards') and not named(state.element,'perkSkillValue.destruction')
        and not named(state.element,'perkSkillProgress.destruction') and #state.progressQueries==0,
        'Level reward overlay must hide skill labels, values and bars without querying progress')
    state.skills.destruction=62;state.progress.destruction={progress=.5,skillXp=31,skillXpRequired=62}
    preview.onFrame(.21);assert(#state.progressQueries==0,'Hidden reward backdrop must not poll skill progress')
    state.levelingState.pendingAttributePoints=0;state.levelingState.pendingResourceChoices=0
    preview.onFrame(.21)
    assertSkillProgress(state,'destruction',.5)
    assert(named(state.element,'perkSkillValue.destruction').props.text=='62',
        'Finishing the reward overlay restores the current progression rather than a stale background')
    preview.close()

    state,preview=fixture()
    local calls=0
    state.interfaces.RequiemPerks.getSpellRewards=function()calls=calls+1;error('Retired spell reward API')end
    state.interfaces.RequiemPerks.learnRewardSpell=function()calls=calls+1;error('Retired spell reward API')end
    assert(showTree(state));state.learn();preview.onFrame(.21)
    assert(#state.purchases==1 and state.owned['requiem.destruction.apprentice']
        and not named(state.element,'perkSpellRewards') and not named(state.element,'perkSpellRewardWindow') and calls==0,
        'A mastery purchase must remain in the perk tree without spell choices')
    preview.close();assert(preview.show());assert(calls==0 and named(state.element,'perkSkillOverview'));preview.close()
end
do
    local state,preview=fixture();assert(showTree(state))
    local document,layout=state.document,state.element.layout
    document.nativeScroll=43
    local invalid={false,'unavailable',{},
        {progress=0/0,skillXp=1,skillXpRequired=10},
        {progress=math.huge,skillXp=1,skillXpRequired=10},
        {progress=.5,skillXp=math.huge,skillXpRequired=10},
        {progress=.5,skillXp=-1,skillXpRequired=10},
        {progress=.5,skillXp=1,skillXpRequired=0},
        {progress=.5,skillXp=1,skillXpRequired=-10},
        {progress=.5,skillXp=1,skillXpRequired=0/0},
        {progress=.5,skillXp=1,skillXpRequired=math.huge},
        {progress=.5,skillXp=1}}
    for _,value in ipairs(invalid)do
        state.progress.destruction=value;preview.onFrame(.21)
        assertSkillProgress(state,'destruction',nil,'ConstellationSkillProgressUnavailable')
    end
    state.progress.destruction=nil;preview.onFrame(.21)
    assertSkillProgress(state,'destruction',nil,'ConstellationSkillProgressUnavailable')
    state.progressError=true;preview.onFrame(.21)
    assertSkillProgress(state,'destruction',nil,'ConstellationSkillProgressUnavailable')
    state.progressError=false
    local getter=state.interfaces.RequiemLeveling.getSkillProgress
    state.interfaces.RequiemLeveling.getSkillProgress=nil;preview.onFrame(.21)
    assertSkillProgress(state,'destruction',nil,'ConstellationSkillProgressUnavailable')
    state.interfaces.RequiemLeveling.getSkillProgress=getter
    for _,case in ipairs({{raw=0,display=0},{raw=-.4,display=0},{raw=1.4,display=1}})do
        state.progress.destruction={progress=case.raw,skillXp=0,skillXpRequired=42}
        preview.onFrame(.21)
        assertSkillProgress(state,'destruction',case.display,'')
    end
    for _,base in ipairs({100,123.5})do
        local reads=#state.progressQueries
        state.skills.destruction=base;state.progress.destruction=nil;preview.onFrame(.21)
        assertSkillProgress(state,'destruction',1,'ConstellationSkillMaximum')
        assert(#state.progressQueries==reads,'Capped presentation does not require available progress data')
    end
    state.skills.destruction=0;state.progress.destruction={progress=0,skillXp=0,skillXpRequired=1}
    preview.onFrame(.21)
    assertSkillProgress(state,'destruction',0,'')
    assert(state.element.layout==layout and state.document==document and document.nativeScroll==43
        and not document.destroyed and #state.purchases==0,
        'Unavailable, capped and recovered progress must update in place without affecting the selected perk')
    preview.close()
end
print('PASS all19 skill values/XP bars, canonical aliases, owner fractions/captions, cap100/over100, invalid/missing data, live nonrebuilding refresh, logical Retina bounds, hidden reward backdrop and no spell reward API calls')

-- Actual character-sheet view, shared tabs and native child TextEdit. The
-- independent model suite owns the profile/attribute gameplay data contract.
do
    local function backgroundCaptionsVisible(state,visible)
        local page={layout=assert(named(state.element,'perkPage'))}
        for _,tree in ipairs(state.lastOverview.trees)do
            local tile=named(page,'perkSkillTile.'..tree.id)
            if tile then
                assert((textAt({layout=tile},tree.name)~=nil)==visible
                    and (named(page,'perkSkillValue.'..tree.id)~=nil)==visible
                    and (named(page,'perkSkillProgress.'..tree.id)~=nil)==visible,
                    'Character overlay controls background name/value/progress visibility for '..tree.id)
                assert(tile.events.mouseRelease and #sprites({layout=tile},'star')==#tree.nodes,
                    'Hiding skill captions must preserve each constellation and its hitbox')
            end
        end
        local graph=named(page,'perkGraph')
        if graph then
            local tree=state.lastSnapshot
            assert((textAt(page,tree.treeName)~=nil)==visible
                and (named(page,'perkSkillValue.'..tree.treeId)~=nil)==visible
                and (named(page,'perkSkillProgress.'..tree.treeId)~=nil)==visible,
                'Detailed tree title, skill value and progress follow character-overlay visibility')
            assert(#sprites({layout=graph},'star')==#tree.nodes and walk(graph,function(node)
                return node.events and node.events.mouseRelease
            end),'The detailed constellation and perk hitboxes remain behind the overlay')
        end
    end
    local function openCharacter(state)
        local root, leases = state.element, state.added
        local progressReads=#state.progressQueries
        assert(buttonFor(root,'PerkCharacterTitle')).events.mouseRelease({button=1})
        assert(state.element==root and state.added==leases and state.mode=='Interface'
            and named(root,'perkCharacterSheet') and state.characterDocument
            and not state.characterDocument.destroyed,
            'Character details must overlay the existing perk Interface lease')
        local strength=assert(named(state.characterDocument,'perkCharacterStat.strength')).content[1]
        assert(strength.type=='Text'and strength.events.mouseMove,
            'Attributes share Statistics plain-label rows and direct hover')
        assert(strength.props.text:find('Strength',1,true)and strength.props.text:find('45',1,true)
            and not strength.props.text:find('Current melee damage',1,true),
            'Every Character opening starts on Attributes, including after a previous Class visit')
        backgroundCaptionsVisible(state,false)
        assert(#state.progressQueries==progressReads,'Opening Character must not read hidden skill progress')
        return state.characterDocument
    end
    local function switchCharacterTab(state,id)
        assert(named(state.element,'perkCharacterTabs.'..id)).events.mouseClick({button=1})
        if state.preview.isOpen() then backgroundCaptionsVisible(state,false) end
    end
    local function closeCharacter(state)
        assert(named(state.element,'perkCharacterBack')).events.mouseRelease({button=1})
        backgroundCaptionsVisible(state,true)
    end

    local state,preview=fixture();assert(preview.show())
    local document=openCharacter(state)
    switchCharacterTab(state,'profile');document=state.characterDocument
    local root,layout=state.element,state.element.layout
    assert(named(root,'perkSkillOverview') and not named(root,'perkGraph'))
    assert(document.layout.props.text:find('A current class profile.',1,true))
    local tabs=assert(named(root,'perkCharacterTabs'))
    assert(#tabs.content==4 and named(root,'perkCharacterTabs.profile') and named(root,'perkCharacterTabs.attributes')
        and named(root,'perkCharacterTabs.statistics') and named(root,'perkCharacterTabs.birthsign'),
        'Character sheet always has four distinct shared tabs without SWE')
    local shield=assert(named(root,'perkCharacterSheet'))
    assert(shield.props.propagateEvents==false)
    for _,event in ipairs({'mousePress','mouseRelease','mouseClick'})do
        assert(shield.events[event]({button=1})==false,'The full-screen overlay consumes background pointer input')
    end
    local staleOverviewTile=named(root,'perkSkillTile.destruction')
    staleOverviewTile.events.mouseRelease({button=1})
    assert(state.element.layout==layout and not named(root,'perkZoom') and #state.purchases==0)
    document.nativeScroll=97
    local childUpdates=state.characterDocumentUpdates
    local progressReads=#state.progressQueries
    state.skills.destruction=57;state.progress.destruction={progress=.5,skillXp=28.5,skillXpRequired=57}
    preview.onFrame(.21)
    backgroundCaptionsVisible(state,false)
    assert(state.characterDocument==document and document.nativeScroll==97
        and state.characterDocumentUpdates==childUpdates and state.element.layout==layout
        and #state.progressQueries==progressReads,
        'Unchanged live data keeps the child viewport and native scroll without a caption update or rebuild')
    state.characterData.profile[1].text='Changed current class profile.'
    preview.onFrame(.21)
    backgroundCaptionsVisible(state,false)
    assert(state.characterDocument==document and state.characterDocumentUpdates==childUpdates+1
        and document.layout.props.text:find('Changed current class profile.',1,true)
        and state.element.layout==layout,'Live profile changes update the existing child Element')
    local staleAttributes=named(root,'perkCharacterTabs.attributes')
    switchCharacterTab(state,'attributes')
    assert(document.destroyed and state.characterDocument~=document
        and named(state.characterDocument,'perkCharacterStat.strength').content[1].props.text:find('45',1,true),
        'Hiding background values must not hide current values inside the character sheet')
    local attributeDocument=state.characterDocument
    preview.onFrame(.21);backgroundCaptionsVisible(state,false)
    assert(state.characterDocument==attributeDocument
        and named(attributeDocument,'perkCharacterStat.strength').content[1].props.text:find('45',1,true))
    staleAttributes.events.mouseClick({button=1})
    assert(state.characterDocument==attributeDocument and not attributeDocument.destroyed,
        'Queued input from a previous tab generation cannot recreate its viewport')
    assert(preview.onKeyPress({code=state.keys.Escape})==true)
    assert(preview.isOpen() and state.mode=='Interface' and state.added==1 and state.removed==0
        and attributeDocument.destroyed and not named(root,'perkCharacterSheet') and named(root,'perkSkillOverview'))
    backgroundCaptionsVisible(state,true)
    assert(named(root,'perkSkillValue.destruction').props.text=='57',
        'Escape restores the latest skill value after a hidden update')
    assertSkillProgress(state,'destruction',.5)
    local snapshots=state.characterSnapshots
    staleAttributes.events.mouseClick({button=1})
    assert(state.characterSnapshots==snapshots,'Closed-sheet tab callbacks cannot read or reopen the view')
    preview.onKeyRelease({code=state.keys.Escape})
    document=openCharacter(state);switchCharacterTab(state,'profile');closeCharacter(state)
    document=openCharacter(state);closeCharacter(state)
    preview.close()

    -- Native GameMenu removes Interface before Lua receives KeyPressed. Model
    -- that ordering through the actual PLAYER host, not only a direct key call
    -- while the fixture still reports Interface.
    for _,page in ipairs({'overview','after-tree'})do
        state,preview=fixture();local host=state.loadOwner();local handlers=host.engineHandlers
        assert(handlers.onKeyRelease==preview.onKeyRelease and type(handlers.onKeyRelease)=='function',
            'The sole PLAYER owner must forward releases to the Escape latch')
        if page=='after-tree' then assert(showTree(state));openOverview(state) else assert(preview.show()) end
        document=openCharacter(state);root=state.element;local detailBefore=state.document
        if detailBefore then detailBefore.nativeScroll=71 end
        state.mode=nil
        assert(handlers.onKeyPress({code=state.keys.Escape})==true)
        assert(preview.isOpen() and state.element==root and state.mode=='Interface'
            and state.added==2 and state.removed==0 and document.destroyed
            and not named(root,'perkCharacterSheet') and state.document==detailBefore,
            'Native Escape restores only the popped owned host and closes only Character')
        if detailBefore then assert(detailBefore.destroyed,'Returning to the overview must not retain a live tree document') end
        backgroundCaptionsVisible(state,true)
        handlers.onFrame(.01)
        local returnedLayout=root.layout
        assert(handlers.onKeyPress({code=state.keys.Escape})==true)
        handlers.onKeyRelease({code=state.keys.Home})
        assert(handlers.onKeyPress({key=state.keys.Escape})==true and preview.isOpen()
            and root.layout==returnedLayout and state.added==2 and state.removed==0,
            'Repeated Escape stays consumed until that physical key is released')
        handlers.onKeyRelease({key=state.keys.Escape})
        state.mode=nil
        handlers.onKeyPress({code=state.keys.Escape});handlers.onFrame(.01)
        assert(not preview.isOpen() and state.mode==nil and root.destroyed
            and state.added==2 and state.removed==1,
            'The next physical Escape closes the parent without restoring a host that has no sheet')
    end

    state,preview=fixture();assert(preview.show());document=openCharacter(state)
    local lostDetail=state.document
    state.mode=nil;preview.onFrame(.01)
    assert(not preview.isOpen() and document.destroyed and (not lostDetail or lostDetail.destroyed)
        and state.mode==nil and state.added==1 and state.removed==1,
        'Unrelated mode loss without Escape cannot restore an owned Interface')

    state,preview=fixture();assert(showTree(state));root=state.element
    state.mode=nil;preview.onKeyPress({code=state.keys.Escape});preview.onFrame(.01)
    assert(not preview.isOpen() and root.destroyed and state.mode==nil and state.added==1,
        'Ordinary native Escape without Character must never reopen the perk menu')

    state,preview=fixture();assert(preview.show());document=openCharacter(state)
    lostDetail=state.document;state.mode=nil;state.addModeError=true
    assert(preview.onKeyPress({code=state.keys.Escape})==true)
    assert(not preview.isOpen() and state.mode==nil and document.destroyed and (not lostDetail or lostDetail.destroyed)
        and state.added==1 and state.removed==1,
        'A failed native Escape return must clean both documents and release owned state')

    state,preview=fixture();assert(preview.show())
    local oldCharacter=buttonFor(state.element,'PerkCharacterTitle')
    selectTree(state,'destruction');preview.onKeyPress({code=state.keys.UpArrow})
    local detail,selectedTitle=state.document,title(state.element)
    detail.nativeScroll=81
    local layoutBefore=state.element.layout
    local snapshotsBefore=state.characterSnapshots
    assert(not buttonFor(state.element,'PerkCharacterTitle'),'Character action is unavailable inside a skill')
    preview.onKeyPress({code=state.keys.F})
    oldCharacter.events.mouseRelease({button=1})
    assert(not named(state.element,'perkCharacterSheet') and state.characterSnapshots==snapshotsBefore
        and state.element.layout==layoutBefore and state.document==detail and detail.nativeScroll==81
        and title(state.element)==selectedTitle and #state.purchases==0,
        'F and a queued overview click cannot open Character over a selected skill')
    buttonFor(state.element,'ConstellationAllSkills').events.mouseRelease({button=1})
    preview.onKeyPress({code=state.keys.F})
    preview.onFrame(.24);preview.onKeyPress({code=state.keys.F})
    assert(not named(state.element,'perkCharacterSheet') and state.characterSnapshots==snapshotsBefore,
        'Character remains blocked through both halves of the return transition')
    settle(state)
    assert(named(state.element,'perkSkillOverview') and buttonFor(state.element,'PerkCharacterTitle'))
    document=openCharacter(state)
    local staleBack=named(state.element,'perkCharacterBack')
    closeCharacter(state)
    document=openCharacter(state)
    staleBack.events.mouseRelease({button=1})
    assert(named(state.element,'perkCharacterSheet') and not document.destroyed,
        'A Back callback from a closed sheet cannot close a newer opening')
    closeCharacter(state)
    selectTree(state,'destruction');preview.onKeyPress({code=state.keys.UpArrow});state.learn()
    assert(#state.purchases==1 and state.owned['requiem.destruction.apprentice'],
        'Returning through the overview retains ordinary perk purchases')
    preview.close()

    state,preview=levelFixture()
    state.levelingState.pendingAttributePoints=0;state.levelingState.pendingResourceChoices=0
    assert(preview.show());document=openCharacter(state)
    local staleOpen=buttonFor(state.element,'PerkCharacterTitle')
    state.levelingState.pendingAttributePoints=2;state.levelingState.pendingResourceChoices=1
    preview.onFrame(.21)
    assert(document.destroyed and named(state.element,'perkLevelRewards')
        and not named(state.element,'perkCharacterSheet') and state.mode=='Interface' and state.added==1)
    snapshots=state.characterSnapshots
    staleOpen.events.mouseRelease({button=1})
    assert(not buttonFor(state.element,'PerkCharacterTitle'),'Pending rewards must replace the background Character hint')
    assert(state.characterSnapshots==snapshots and not named(state.element,'perkCharacterSheet')
        and #state.applications==0 and #state.purchases==0,'Pending level rewards preempt and block the read-only sheet')
    preview.close()

    for _,size in ipairs({{800,600},{960,540},{1024,768},{1600,900}})do
        state,preview=fixture();state.layer={x=size[1],y=size[2]};state.screen={x=size[1]*2,y=size[2]*2}
        assert(preview.show())
        if size[1]==1024 then selectTree(state,'destruction');openOverview(state) end
        document=openCharacter(state)
        for _,name in ipairs({'perkCharacterSheet','perkCharacterWindow','perkCharacterBody','perkCharacterTabs',
            'perkCharacterTabs.profile','perkCharacterTabs.attributes','perkCharacterBack','perkCharacterDocument'})do
            assertReachable(state.element,named(state.element,name),state.layer)
        end
        local window=absoluteBounds(state.element,named(state.element,'perkCharacterWindow'))
        near(window.x+window.w/2,state.layer.x/2);near(window.y+window.h/2,(state.layer.y-48)/2)
        state.layer={x=1200,y=700};state.screen={x=2400,y=1400};preview.onFrame(.01)
        assert(document.destroyed and state.characterDocument~=document and state.added==1,
            'Logical resize replaces only the differently sized child viewport')
        backgroundCaptionsVisible(state,false)
        assertReachable(state.element,named(state.element,'perkCharacterDocument'),state.layer)
        closeCharacter(state)
        preview.close();assert(state.characterDocument.destroyed)
    end

    for _,mode in ipairs({'Console','MainMenu','Dialogue'})do
        state,preview=fixture();assert(preview.show());document=openCharacter(state)
        detail=state.document;local back=named(state.element,'perkCharacterBack')
        state.mode=mode;state.paused=true;preview.onKeyPress({code=state.keys.Escape})
        assert(state.mode==mode and state.added==1 and not document.destroyed,
            'Escape cannot restore Interface over a foreign paused or dialogue mode')
        preview.onFrame(.01)
        assert(not preview.isOpen() and state.mode==mode and document.destroyed and (not detail or detail.destroyed)
            and state.characterDocumentDestroys==1 and state.removed==1,
            'Paused mode loss closes both documents without clearing the foreign mode')
        back.events.mouseRelease({button=1});assert(state.mode==mode and state.characterDocumentDestroys==1)
    end
    for _,route in ipairs({'onLoad','onInactive','direct'})do
        state,preview=fixture();local host=state.loadOwner();assert(preview.show());document=openCharacter(state)
        detail=state.document
        if route=='direct' then preview.close() else host.engineHandlers[route]() end
        assert(not preview.isOpen() and state.mode==nil and document.destroyed and (not detail or detail.destroyed)
            and state.characterDocumentDestroys==1 and state.removed==1)
    end
    for _,failure in ipairs({'create','rootUpdate','snapshotOpen','snapshotTab','snapshotRefresh','documentUpdate'})do
        state,preview=fixture();assert(preview.show());detail=state.document
        if failure=='create' then
            state.characterDocumentCreateError=true
            buttonFor(state.element,'PerkCharacterTitle').events.mouseRelease({button=1})
        elseif failure=='rootUpdate' then
            state.updateError=true
            buttonFor(state.element,'PerkCharacterTitle').events.mouseRelease({button=1})
        elseif failure=='snapshotOpen' then
            state.characterSnapshotError=true
            local ok=pcall(function()buttonFor(state.element,'PerkCharacterTitle').events.mouseRelease({button=1})end)
            assert(ok,'An initial character snapshot failure must not escape the mouse callback')
        else
            document=openCharacter(state)
            if failure=='snapshotTab' then
                state.characterSnapshotError=true
                local ok=pcall(function()switchCharacterTab(state,'profile')end)
                assert(ok,'A tab snapshot failure must not escape the shared-tab callback')
            elseif failure=='snapshotRefresh' then state.characterSnapshotError=true
            else
                state.characterData.attributes[1].text='Changed data for failure.'
                state.characterDocumentUpdateError=true
            end
            if failure~='snapshotTab' then preview.onFrame(.21) end
        end
        assert(not preview.isOpen() and state.mode==nil and (not detail or detail.destroyed) and state.removed==1
            and (not state.characterDocument or state.characterDocument.destroyed),
            'Character-sheet ' .. failure .. ' failure must release all owned UI and the sole Interface lease')
    end
end
print('PASS character sheet overlay: Attributes default, actual shared tabs/native text, native pop-before-key Escape return/release latch, overview-only admission and selected-tree isolation, input shield, stale callbacks, live unchanged-scroll refresh, level precedence, logical/Retina bounds and paused/load/error cleanup')

-- The real model and shared attribute formatter must reach the native document
-- through OpenMW's callable localization userdata, not only function mocks.
do
    local state,preview=fixture(true)
    state.levelMessages={fDispPersonalityBase=50,fDispPersonalityMult=.5}
    assert(type(state.l10nContext)=='userdata')
    state.levelingState={className='Current class',specialization='magic',favoredAttributes={'strength','intelligence'},
        majorSkills={'destruction'},minorSkills={'restoration'},characterLevel=3,levelXp=75,levelXpRequired=200}
    state.types.NPC.record=function()return{name='Native player name must be absent',race='testRace'}end
    state.types.NPC.races={records={testRace={name='Current race'}}}
    state.types.Player.getBirthSign=function()return'testSign'end
    state.types.Player.birthSigns={records={testSign={name='Current sign'}}}
    state.interfaces.RequiemLeveling.getAvailableSkills=function()return{
        {id='destruction',name='Destruction'},{id='restoration',name='Restoration'},
    }end
    state.skills.destruction=5;state.skills.restoration=10
    state.actorStats.attributes={}
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        state.actorStats.attributes[id]=function()return{base=40,modified=45}end
    end
    state.interfaces.RequiemDerivedAttributes={getBreakdown=function()return{
        strength={value=45,attributeMeleeDamagePercent=15,attributeCarryBonus=20,attributeHandToHandFlatBonus=2},
        personality={value=45,dispositionBonus=27},
    }end}
    assert(preview.show())
    local skillQueries=state.skillQueries
    buttonFor(state.element,'PerkCharacterTitle').events.mouseRelease({button=1})
    assert(named(state.characterDocument,'perkCharacterStat.strength').content[1].props.text:find('AttributeStrength',1,true),
        'The real model also opens directly on current Attributes')
    named(state.element,'perkCharacterTabs.profile').events.mouseClick({button=1})
    local document=assert(state.characterDocument)
    for _,label in ipairs({'StatsClassName','Current class','PerkCharacterRace: Current race',
        'PerkCharacterBirthsign: Current sign','Destruction','Restoration','ClassProfileSpecialization',
        'ClassProfileMagic','ClassProfileMajorSkills','ClassProfileMinorSkills','PerkCharacterProgress','PerkCharacterVitals'})do
        assert(document.layout.props.text:find(label,1,true),
            'Actual character profile lost localization through native callable context: '..label)
    end
    assert(not document.layout.props.text:find('PerkCharacterIdentity',1,true)
        and not document.layout.props.text:find('PerkCharacterXp',1,true)
        and not document.layout.props.text:find('Native player name must be absent',1,true),
        'The Class page omits numeric XP, the removed identity section and native player name')
    assert(not document.layout.props.text:find('Destruction:',1,true)
        and not document.layout.props.text:find('Restoration:',1,true) and state.skillQueries==skillQueries,
        'Class skill lists show names only and do not query their current numeric values')
    named(state.element,'perkCharacterTabs.attributes').events.mouseClick({button=1})
    for _,name in ipairs({'Strength','Intelligence','Willpower','Agility','Speed','Endurance','Personality'})do
        local row=assert(named(state.characterDocument,'perkCharacterStat.'..name:lower()))
        assert(row.content[1].props.text:find('Attribute'..name,1,true)and row.content[1].props.text:find('45',1,true),
            'Actual attribute title became unavailable with callable localization: '..name)
        row.content[1].events.mouseMove{position={x=800,y=450}}
        local text=assert(named(state.tooltip,'sharedItemTooltipDescription')).props.text
        assert(text:find('Attribute'..name..'DescriptionRequiem',1,true))
        if name=='Strength'or name=='Personality'then
            assert(text:find(name=='Strength'and'StatsAttributeStrengthContribution'or'StatsAttributePersonalityContribution',1,true))
        end
        assert(text:find('PerkCharacterAttributeCalculation',1,true),
            'Base and source-current calculation passes through callable localization')
    end
    preview.close()
end
print('PASS actual character model/view/helper with native-shaped L10nContext userdata: profile headings, all7 attribute labels, contributions and base-value text')

-- Both scalar pages share the renderer; Attributes supplies its own detached
-- descriptions and must not query the Statistics API or require edit focus.
do
    for _,width in ipairs({1600,320})do
        local state,preview=fixture()
        state.layer={x=width,y=width==320 and 300 or 900}
        state.screen={x=width*2,y=state.layer.y*2}
        state.characterData.attributes={}
        for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
            state.characterData.attributes[#state.characterData.attributes+1]={id=id,title=id,text='45',hasTooltip=true,
                description=id..' actual breakdown '..string.rep('long description # ',60)}
        end
        state.interfaces.RequiemCharacterStats={getTooltip=function()error('Attributes must not request Statistics descriptions')end}
        assert(preview.show());preview.onKeyPress{code=state.keys.F}
        local document=state.characterDocument
        assert(#document.layout.content==7 and not named(document,'perkCharacterStatisticsScrollbar'))
        for index,entry in ipairs(state.characterData.attributes)do
            local row=assert(named(document,'perkCharacterStat.'..entry.id))
            assert(row.content[1].type=='Text'and row.events==row.content[1].events and not row.events.mouseClick)
            assert(not row.content[1].props.text:find('actual breakdown',1,true),'Inline text contains only label and value')
            assertReachable(state.element,row,state.layer)
            row.content[1].events.mouseMove{position={x=width/2,y=state.layer.y/2}}
            assert(named(state.tooltip,'sharedItemTooltipDescription').props.text:find(entry.id..' actual breakdown',1,true))
        end
        local strength=assert(named(document,'perkCharacterStat.strength'))
        strength.content[1].events.mouseMove{position={x=width/2,y=state.layer.y/2}}
        state.characterData.attributes[1].text='51'
        state.characterData.attributes[1].description='Updated Strength source calculation'
        preview.onFrame(.21)
        assert(state.characterDocument==document and strength.content[1].props.text:find('51',1,true)
            and named(state.tooltip,'sharedItemTooltipDescription').props.text:find('Updated Strength source calculation',1,true),
            'Current values and an already-open attribute explanation refresh without replacing its row')
        state.characterData.attributes[1].description='Updated details with the same current value'
        preview.onFrame(.21)
        assert(named(state.tooltip,'sharedItemTooltipDescription').props.text:find('Updated details with the same current value',1,true))
        local oldHover=strength.content[1].events.mouseMove
        named(state.element,'perkCharacterTabs.profile').events.mouseClick{button=1}
        assert(document.destroyed and not state.tooltip and state.characterDocument.layout.type=='TextEdit')
        oldHover{position={x=1,y=1}};assert(not state.tooltip,'Prior Attributes callbacks cannot reopen a popup on Class')
        named(state.element,'perkCharacterTabs.attributes').events.mouseClick{button=1}
        local reopened=state.characterDocument
        local current=assert(named(reopened,'perkCharacterStat.strength'))
        current.content[1].events.mouseMove{position={x=width/2,y=state.layer.y/2}}
        preview.onMouseWheel(-1)
        assert(state.characterDocument==reopened,'Seven compact rows fit without list scrolling')
        preview.close();assert(not state.tooltip and reopened.destroyed)
        current.content[1].events.mouseMove{position={x=1,y=1}}
        assert(not state.tooltip,'Closed Attributes rows cannot resurrect details')
    end
end
print('PASS compact Attributes: all7 direct-hover label/value rows, logical Retina bounds, own descriptions, live value/detail-only refresh, Class native document and stale tab/close callbacks')

-- A keycap is an actual physical shortcut, independent of pointer position.
do
    local state,preview=fixture()
    assert(preview.show())
    state.element.layout.events.mouseMove({position={x=1,y=1}})
    assert(preview.onKeyPress({code=state.keys.F})==true and named(state.element,'perkCharacterSheet'),
        'F must open Character without clicking its hint')
    preview.onKeyPress({code=state.keys.Escape});preview.onKeyRelease({code=state.keys.Escape})
    assert(preview.isOpen() and not named(state.element,'perkCharacterSheet'))
    selectTree(state,'destruction')
    assert(preview.onKeyPress({code=state.keys.Space})==true)
    settle(state)
    assert(named(state.element,'perkSkillOverview') and not named(state.element,'perkGraph'),
        'Space must return to all skills without clicking its hint')
    preview.close()

    state,preview=levelFixture();assert(preview.show())
    local function allocate(id)
        local events=named(state.element,id).events
        local callback=events.mouseClick or events.mouseRelease
        callback({button=1})
    end
    preview.onKeyPress({code=state.keys.E})
    assert(#state.applications==0,'E must not confirm an incomplete reward draft')
    allocate('levelRewardAttribute.strength')
    assert(previewValue(state,'levelRewardAttribute.strength').props.text=='41')
    assert(preview.onKeyPress({code=state.keys.R})==true)
    assert(previewValue(state,'levelRewardAttribute.strength').props.text=='40',
        'R must reset the reward draft without clicking its hint')
    allocate('levelRewardAttribute.strength')
    allocate('levelRewardAttribute.intelligence')
    allocate('levelRewardResource.health')
    state.element.layout.events.mouseMove({position={x=1,y=1}})
    assert(preview.onKeyPress({code=state.keys.E})==true and #state.applications==1,
        'E must commit the complete reward draft from any pointer location')
    assert(state.levelingState.pendingAttributePoints==0 and state.levelingState.pendingResourceChoices==0)
    preview.close()
end
print('PASS physical Perk hint keys: F Character from overview, Space all skills, R reset, E gated purchase/reward confirm, independent of pointer position')

do
    local state,preview=fixture();assert(preview.show())
    local before=state.viewportReads
    state.hintPressed={Escape=true}
    assert(pcall(preview.onFrame,.21),'Polled Escape must close without a raw key event')
    assert(not preview.isOpen() and state.hintLayout==nil and state.element.destroyed)
    assert(state.viewportReads==before,'A polled close must return before reading or updating the closed view')
end
print('PASS Perks polled Escape: frame returns immediately after closing, without a key event or orphan hints')

-- The real shared hint owner must work with printable keys consumed by MyGUI
-- and with either ordering of Escape polling, raw events and native mode pop.
do
    local state,preview=fixture(false,true)
    state.keyDown={[state.keys.E]=true}
    assert(showTree(state))
    local learn=assert(buttonFor(state.element,'PerkWindowLearn'))
    assert(walk(learn,function(node)return node.props and node.props.text=='E'end),
        'Purchase must advertise a real E key rather than the native action name')
    local all=assert(buttonFor(state.element,'ConstellationAllSkills'))
    assert(walk(all,function(node)return node.props and node.props.text=='Space'end))
    preview.onFrame(.01);preview.onKeyPress{code=state.keys.E}
    assert(#state.purchases==0,'Held opening E must not purchase on entering a tree')
    state.keyDown[state.keys.E]=nil;preview.onFrame(.01)
    state.keyDown[state.keys.E]=true;preview.onFrame(.01)
    assert(#state.purchases==1 and state.purchases[1]=='requiem.destruction.apprentice',
        'A GUI-consumed physical E must purchase through the permanent owner')
    preview.onKeyPress{code=state.keys.E};preview.onFrame(.01)
    assert(#state.purchases==1,'Raw and polled E may not spend twice')
    state.keyDown[state.keys.E]=nil;preview.onFrame(.01)
    state.keyDown[state.keys.Space]=true;preview.onFrame(.01)
    preview.onKeyPress{code=state.keys.Space};settle(state)
    assert(named(state.element,'perkSkillOverview') and #state.purchases==1,
        'Physical Space must return to all skills without buying another perk')
    preview.close();assert(not state.hintElement)

    state,preview=fixture(false,true);assert(preview.show())
    local characterHint=assert(buttonFor(state.element,'PerkCharacterTitle'))
    assert(walk(characterHint,function(node)return node.props and node.props.text=='F'end),
        'Character must advertise the physical F key')
    preview.onKeyPress{code=state.keys.C}
    assert(not named(state.element,'perkCharacterSheet'))
    selectTree(state,'destruction')
    local currentDetail=state.document
    local characterReads=state.characterSnapshots
    assert(not buttonFor(state.element,'PerkCharacterTitle'))
    state.keyDown={[state.keys.F]=true};preview.onFrame(.01)
    preview.onKeyPress{code=state.keys.F}
    assert(not named(state.element,'perkCharacterSheet') and state.characterSnapshots==characterReads
        and state.document==currentDetail and not currentDetail.destroyed,
        'Raw and GUI-consumed F cannot open Character over a skill')
    preview.onKeyPress{code=state.keys.Space};settle(state)
    assert(named(state.element,'perkSkillOverview') and not named(state.element,'perkCharacterSheet'),
        'Holding F while leaving a skill must not activate the newly available action')
    state.keyDown[state.keys.F]=nil;preview.onFrame(.01)
    state.keyDown[state.keys.F]=true;preview.onFrame(.01)
    assert(named(state.element,'perkCharacterSheet') and not named(state.element,'perkTutorialHint'),
        'A new F press opens Character from the overview without background navigation text')
    preview.close()

    state,preview=fixture(false,true);assert(showTree(state))
    local mousePurchase=assert(buttonFor(state.element,'PerkWindowLearn')).events.mouseRelease
    mousePurchase{button=1};mousePurchase{button=1}
    assert(#state.purchases==1,'The real clickable hint must share purchase and stale-callback guards')
    preview.close()

    for _,order in ipairs({'poll-before-pop','poll-before-pop-no-key','pop-before-poll','key-before-poll','poll-only'})do
        state,preview=fixture(false,true);assert(preview.show())
        local root=state.element
        preview.onKeyPress{code=state.keys.F}
        local document=state.characterDocument
        assert(named(root,'perkCharacterSheet'))
        state.keyDown={[state.keys.Escape]=true}
        if order=='poll-before-pop' or order=='poll-before-pop-no-key' then
            preview.onFrame(.01)
            state.mode=nil
            if order=='poll-before-pop' then preview.onKeyPress{code=state.keys.Escape}
            else preview.onFrame(.01) end
        elseif order=='pop-before-poll' then
            state.mode=nil;preview.onFrame(.01)
            preview.onKeyPress{code=state.keys.Escape}
        elseif order=='key-before-poll' then
            state.mode=nil;preview.onKeyPress{code=state.keys.Escape}
            preview.onFrame(.01)
        else preview.onFrame(.01) end
        preview.onFrame(.01);preview.onKeyPress{code=state.keys.Escape}
        assert(preview.isOpen() and state.element==root and state.mode=='Interface'
            and not named(root,'perkCharacterSheet') and document.destroyed
            and not state.document and named(root,'perkSkillOverview'),
            'One Character Escape must preserve the parent, focus and document: '..order)
        -- No KeyReleased callback: polling must still notice physical release.
        state.keyDown[state.keys.Escape]=nil;preview.onFrame(.01)
        state.keyDown[state.keys.Escape]=true;preview.onFrame(.01)
        assert(not preview.isOpen() and root.destroyed and not state.hintElement,
            'A second separate Escape must close the parent: '..order)
    end

    state,preview=fixture(false,true);assert(preview.show())
    preview.onKeyPress{code=state.keys.F}
    buttonFor(state.element,'PerkCharacterBack').events.mouseRelease{button=1}
    assert(preview.isOpen() and not named(state.element,'perkCharacterSheet'))
    preview.onKeyPress{code=state.keys.Escape}
    assert(not preview.isOpen(),'Mouse Back must not swallow the next physical Escape')

    for _,mode in ipairs({'Console','MainMenu','Dialogue'})do
        state,preview=fixture(false,true);assert(preview.show())
        preview.onKeyPress{code=state.keys.F}
        state.keyDown={[state.keys.Escape]=true};state.mode=mode;preview.onFrame(.01)
        assert(not preview.isOpen() and state.mode==mode and state.added==1,
            'Escape may not restore the perk host over a foreign mode')
    end
end
print('PASS real Perks/hint integration: E purchase/click/poll/held/stale guards, Space overview, all five Escape orderings, release without key event, mouse Back and foreign-mode isolation')

-- Statistics has real row hit areas and the same canonical hover descriptions,
-- without SWE. Plain row labels receive hover directly; long popup text uses
-- native TextEdit so it remains scrollable.
do
    local state,preview=fixture()
    state.characterData.statistics={}
    for i=1,15 do state.characterData.statistics[i]={id='stat'..i,title='Statistic '..i,
        text=i==5 and string.rep('long current value ',90) or '95.0',hasTooltip=i~=4}end
    local reads=0
    state.interfaces.RequiemCharacterStats={getTooltip=function(id)
        reads=reads+1;return id..'\n'..string.rep('Complete canonical breakdown # with a long paragraph. ',100)
    end}
    state.interfaces.StatsWindow=setmetatable({},{__index=function()error('Character cannot access SWE')end})
    assert(preview.show());preview.onKeyPress{code=state.keys.F}
    local document=state.characterDocument
    named(state.element,'perkCharacterTabs.statistics').events.mouseClick{button=1}
    local statistics=state.characterDocument
    assert(document.destroyed and statistics~=document and #statistics.layout.content==15)
    local first=assert(named(statistics,'perkCharacterStat.stat1'))
    for _,row in ipairs(statistics.layout.content)do
        local value=row.content[1]
        assert(value.type=='Text' and value.props.wordWrap and value.props.propagateEvents
            and value.events==row.events,'Visible labels and full rows must share hover events without an input field')
        assertReachable(state.element,row,state.layer or state.screen)
    end
    assert(first.content[1].props.text:find('Statistic 1',1,true) and first.content[1].props.text:find('95.0',1,true))
    assert(named(state.element,'perkCharacter.health').props.visible==false
        and named(state.element,'perkCharacter.level').props.visible==false,
        'The background summary must not overlap Character headings on a smaller viewport')
    preview.onFrame(.21);preview.onMouseWheel(-2)
    assert(state.characterDocument==statistics and named(statistics,'perkCharacterStat.stat1')==first and reads==0,
        'Idle values must not build 14 unused detailed tooltips')
    state.characterData.statistics[1].text='110.0';preview.onFrame(.21)
    assert(state.characterDocument==statistics and named(statistics,'perkCharacterStat.stat1')==first
        and first.content[1].props.text:find('110.0',1,true),'Live values preserve each row label and hover target')
    for i=1,15 do
        local row=assert(named(statistics,'perkCharacterStat.stat'..i))
        row.content[1].events.mouseMove{position={x=state.screen.x-2,y=state.screen.y-2}}
        if i==4 then assert(not state.tooltip,'The original summary header has no tooltip')
        else
            local tooltip=assert(state.tooltip)
            local body=assert(named(tooltip,'sharedItemTooltipDescription'))
            assert(body.type=='TextEdit' and body.props.readOnly and body.props.wordWrap)
            assert(body.template==nil,'A Text template must not be attached to native TextEdit')
            assert(body.props.text:find('Complete canonical breakdown ##',1,true))
            assertReachable(tooltip,tooltip.layout,state.layer or state.screen)
            assert(tooltip.layout.props.position.y+tooltip.layout.props.size.y<state.screen.y-48,
                'Tooltip bounds exclude the bottom action hints')
        end
    end
    -- Leaving one row must not clear the next row's tooltip. Entering the
    -- popup after leaving its row keeps long descriptions reachable by wheel.
    local last=assert(named(statistics,'perkCharacterStat.stat15'))
    local tooltip=assert(state.tooltip)
    local updateCount=state.tooltipUpdates or 0
    preview.onFrame(.21)
    assert(state.tooltip==tooltip and (state.tooltipUpdates or 0)==updateCount,
        'A stationary status refresh must not reapply a native caption and reset tooltip scroll')
    state.characterData.statistics[15].text='Updated value';preview.onFrame(.21)
    local previous=tooltip;tooltip=assert(state.tooltip)
    assert(previous.destroyed and previous~=tooltip)
    previous.layout.events.focusLoss();preview.onFrame(.01)
    assert(state.tooltip==tooltip,'Old content callbacks cannot hide the refreshed description')
    first.events.focusLoss();preview.onFrame(.01);assert(state.tooltip==tooltip)
    last.events.focusLoss();tooltip.layout.events.focusGain();preview.onFrame(.01)
    assert(state.tooltip==tooltip and not tooltip.destroyed,'Allow focus to pass into a scrollable popup')
    tooltip.layout.events.focusLoss();preview.onFrame(.01)
    assert(tooltip.destroyed and not state.tooltip,'Leaving the row and popup clears the description')
    first.events.mouseMove{position={x=200,y=200}};tooltip=assert(state.tooltip)
    named(state.element,'perkCharacterTabs.attributes').events.mouseClick{button=1}
    assert(statistics.destroyed and state.characterDocument~=statistics and tooltip.destroyed)
    first.events.mouseMove{position={x=200,y=200}};assert(not state.tooltip,'Old rows cannot resurrect a tooltip')
    named(state.element,'perkCharacterTabs.statistics').events.mouseClick{button=1}
    local reopened=state.characterDocument
    local current=assert(named(reopened,'perkCharacterStat.stat1'))
    current.events.mouseMove{position={x=200,y=200}};tooltip=assert(state.tooltip)
    first.events.focusLoss();preview.onFrame(.01);assert(state.tooltip==tooltip,'Stale leave cannot hide a new document tooltip')
    preview.onKeyPress{code=state.keys.Escape}
    assert(reopened.destroyed and preview.isOpen() and tooltip.destroyed
        and named(state.element,'perkCharacter.health').props.visible)
    preview.close();assert(not preview.isOpen())
end
print('PASS Statistics without SWE: direct label hover without click, lazy scrollable descriptions, popup focus transfer, live refresh, stale-callback ownership and tab/Escape cleanup')
do
    for _,size in ipairs({{800,600},{320,240}})do
        local state,preview=fixture()
        state.layer={x=size[1],y=size[2]};state.screen={x=size[1]*2,y=size[2]*2}
        state.characterData.statistics={}
        for i=1,15 do state.characterData.statistics[i]={id='stat'..i,title='Resource '..i,text='95',hasTooltip=true}end
        state.interfaces.RequiemCharacterStats={getTooltip=function()return string.rep('Long description. ',100)end}
        assert(preview.show());preview.onKeyPress{code=state.keys.F}
        named(state.element,'perkCharacterTabs.statistics').events.mouseClick{button=1}
        local row=assert(named(state.characterDocument,'perkCharacterStat.stat15'))
        local document=state.characterDocument
        row.events.focusGain()
        local tooltip=assert(state.tooltip)
        assertReachable(tooltip,tooltip.layout,state.layer)
        near(named(tooltip,'sharedItemTooltipDescription').props.textSize,row.content[1].props.textSize*16/18)
        state.layer.x=state.layer.x+20;preview.onFrame(.01)
        assert(tooltip.destroyed and not state.tooltip,'Resizing clears the old tooltip and its logical bounds')
        row.events.mouseMove{position={x=10,y=10}}
        if state.characterDocument~=document then assert(not state.tooltip,'Recreated rows invalidate old callbacks')
        else
            local current=assert(state.tooltip)
            tooltip.layout.events.focusLoss();preview.onFrame(.01)
            assert(state.tooltip==current,'A late popup leave cannot hide a new tooltip on a retained row')
            assertReachable(current,current.layout,state.layer)
        end
        preview.close()
    end
end
print('PASS Statistics tooltip typography/logical Retina bounds at800/320, native focus admission and resize/stale callback cleanup')

-- Expanded single-value Statistics uses the shared scrollbar, with real row
-- hit areas after every offset change; focused popups keep native wheel input.
do
    for _,size in ipairs({{1600,900},{320,240}})do
        local state,preview=fixture()
        state.layer={x=size[1],y=size[2]};state.screen={x=size[1]*2,y=size[2]*2}
        state.characterData.statistics={}
        for i=1,43 do state.characterData.statistics[i]={id='stat'..i,title='Statistic '..i,text='value'..i,hasTooltip=true}end
        local tooltipId
        state.interfaces.RequiemCharacterStats={getTooltip=function(id)tooltipId=id;return 'Description of '..id end}
        assert(preview.show());preview.onKeyPress{code=state.keys.F}
        named(state.element,'perkCharacterTabs.statistics').events.mouseClick{button=1}
        local root,leases=state.element,state.added
        local original=state.characterDocument
        local originalRow=assert(named(original,'perkCharacterStat.stat1'))
        local originalBar=assert(named(original,'perkCharacterStatisticsScrollbar'))
        assert(#original.layout.content==19 and named(original,'perkCharacterStat.stat18')
            and not named(original,'perkCharacterStat.stat19'),'Show 18 readable rows and one shared scrollbar')
        originalBar.content[3].events.mouseClick()
        local document=state.characterDocument
        assert(original.destroyed and named(document,'perkCharacterStat.stat2')
            and not named(document,'perkCharacterStat.stat1')and state.element==root and state.added==leases,
            'Scrollbar arrows change offset without acquiring a new Interface or parent window')
        originalRow.events.mouseMove{position={x=10,y=10}}
        originalBar.content[3].events.mouseClick()
        assert(not state.tooltip and state.characterDocument==document,'Old rows and scrollbar callbacks are invalidated')
        preview.onMouseWheel(-100)
        document=state.characterDocument
        local last=assert(named(document,'perkCharacterStat.stat43'))
        assert(named(document,'perkCharacterStat.stat26')and not named(document,'perkCharacterStat.stat16'),
            'Wheel input clamps to the complete last page')
        for _,row in ipairs(document.layout.content)do assertReachable(state.element,row,state.layer)end
        last.events.focusGain()
        local tooltip=assert(state.tooltip)
        assert(tooltipId=='stat43','Hover after scrolling must query the visible statistic, not its old slot')
        tooltip.layout.events.focusGain();preview.onMouseWheel(100)
        assert(state.characterDocument==document,'Wheel over a focused tooltip must remain native popup scrolling')
        tooltip.layout.events.focusLoss();preview.onFrame(.01)
        state.characterData.statistics[43].text='Changed last value';preview.onFrame(.21)
        assert(state.characterDocument==document and named(document,'perkCharacterStat.stat43')==last
            and last.content[1].props.text:find('Changed last value',1,true),
            'Live updates retain the visible page and its native rows')
        state.layer.x=math.floor(state.layer.x*.8);state.layer.y=math.floor(state.layer.y*.8);preview.onFrame(.01)
        assert(document.destroyed and named(state.characterDocument,'perkCharacterStat.stat43'),
            'Resize retains list offset while replacing scaled row viewports')
        last.events.mouseMove{position={x=10,y=10}}
        assert(not state.tooltip,'Pre-resize rows cannot show a new popup')
        local bar=assert(named(state.characterDocument,'perkCharacterStatisticsScrollbar'))
        bar.content[2].events.mousePress{offset={y=0}}
        assert(named(state.characterDocument,'perkCharacterStat.stat1'),'Scaled track click reaches the first page')
        bar=assert(named(state.characterDocument,'perkCharacterStatisticsScrollbar'))
        bar.content[2].events.mousePress{offset={y=bar.content[2].props.size.y}}
        assert(named(state.characterDocument,'perkCharacterStat.stat43'),'Scaled track click reaches the last page')
        while #state.characterData.statistics>12 do table.remove(state.characterData.statistics)end
        preview.onFrame(.21)
        assert(named(state.characterDocument,'perkCharacterStat.stat1')and named(state.characterDocument,'perkCharacterStat.stat12')
            and not named(state.characterDocument,'perkCharacterStatisticsScrollbar'),
            'A changed row schema clamps offset and rebuilds actual hit areas without an obsolete scrollbar')
        preview.close();assert(state.characterDocument.destroyed)
    end
end
print('PASS 43-row Statistics: shared arrows/track/wheel, 18 readable rows, correct hovered ID, native tooltip wheel, retained live/resize offset, stale callbacks and shrinking schema at1600/320 logical widths')

-- The actual action strip advertises pointer hover on both scalar pages, with
-- no extra keycap/action. Plain label mouse movement opens the explanation.
do
    for _,language in ipairs({'ru','en'})do
        local file=assert(io.open('l10n/Requiem/'..language..'.yaml'))
        local source=file:read('*a');file:close()
        local labels={}
        for _,key in ipairs({'PerkCharacterStatisticsHoverHint','PerkCharacterBack'})do
            labels[key]=assert(source:match('\n'..key..': "([^\n"]*)"'))
        end
        for _,width in ipairs({1774,640,320})do
            local state,preview=fixture(false,true)
            state.labels=labels;state.layer={x=width,y=width<560 and 300 or 900}
            state.screen={x=width*2,y=state.layer.y*2}
            state.characterData.statistics={{id='health',title='Health',text='95',hasTooltip=true}}
            state.interfaces.RequiemCharacterStats={getTooltip=function(id)assert(id=='health');return 'Health details'end}
            assert(preview.show());preview.onKeyPress{code=state.keys.F}
            assert(named(state.element,'hint.perkStatisticsHover'),'Attributes advertise the same hover interaction')
            named(state.element,'perkCharacterTabs.statistics').events.mouseClick{button=1}
            local hint=assert(named(state.element,'hint.perkStatisticsHover'))
            local back=assert(named(state.element,'hint.perkCharacterBack'))
            assert(#hint.content==1 and hint.content[1].props.text==labels.PerkCharacterStatisticsHoverHint,
                'The localized hover hint is passive text without a misleading keycap')
            local footer=state.hintLayout.props
            local function hintBounds(node)
                local x=state.layer.x*footer.relativePosition.x-footer.size.x*footer.anchor.x+footer.position.x+node.props.position.x
                local y=state.layer.y*footer.relativePosition.y-footer.size.y*footer.anchor.y+footer.position.y+node.props.position.y
                assert(x>=0 and y>=0 and x+node.props.size.x<=state.layer.x+.001
                    and y+node.props.size.y<=state.layer.y+.001,'Shared hint cells must fit the logical viewport')
                return {x=x,y=y}
            end
            near(hintBounds(hint).y,hintBounds(back).y,'Hover and Back hints occupy one bottom row')
            local row=assert(named(state.characterDocument,'perkCharacterStat.health'))
            assert(not state.tooltip and row.content[1].type=='Text'and not row.content[1].props.readOnly
                and not row.events.mouseClick,'A statistic is a hoverable label, not a click-to-focus field')
            row.content[1].events.mouseMove{position={x=width/2,y=state.layer.y/2}}
            assert(state.tooltip,'Mouse movement over the visible label opens details without a click or focus event')
            hint.events.mouseRelease{button=1}
            assert(preview.isOpen()and named(state.element,'perkCharacterSheet'),'Passive hover guidance never invokes an action')
            named(state.element,'perkCharacterTabs.attributes').events.mouseClick{button=1}
            assert(named(state.element,'hint.perkStatisticsHover')and not state.tooltip,
                'Switching scalar pages clears the old tooltip and retains shared hover guidance')
            named(state.element,'perkCharacterTabs.profile').events.mouseClick{button=1}
            assert(not named(state.element,'hint.perkStatisticsHover'),'Class retains its native text document without scalar guidance')
            preview.close()
        end
    end
end
print('PASS RU/EN Statistics plain-label hover without click, passive shared bottom hint, one-row1774/640/320 bounds and tab cleanup')

-- Actual Character model/view/catalogue chain, with localized current native
-- sign records and the same artwork/prose used by the chargen picker.
do
    local signs=require('scripts.Requiem.birthsign_catalog')
    local function translations(language)
        local f=assert(io.open('l10n/Requiem/'..language..'.yaml'));local source=f:read('*a');f:close()
        local labels={}
        for key,value in source:gmatch('\n([%w_]+): "([^\n]*)"')do labels[key]=value end
        return function(key,params)
            return ((labels[key]or key):gsub('{([%w_]+)}',function(name)return tostring(params and params[name]or'')end))
        end
    end
    for _,language in ipairs({'ru','en'})do
        local translate=translations(language)
        for _,size in ipairs({{1600,900},{640,480},{320,300}})do
            local state,preview=fixture(true,true)
            state.localized=translate;state.layer={x=size[1],y=size[2]};state.screen={x=size[1]*2,y=size[2]*2}
            local current='fay'
            local records={}
            for _,sign in ipairs(signs.all())do
                records[sign.id]={name=translate(sign.nameKey),description='STALE NATIVE EFFECTS',texture=sign.texture}
            end
            state.types.Player.getBirthSign=function()return current end
            state.types.Player.birthSigns={records=records}
            assert(preview.show());preview.onKeyPress{code=state.keys.F}
            assert(named(state.element,'perkCharacterStat.strength'),'Attributes remains the default page')
            local page=assert(named(state.element,'perkCharacterTabs.birthsign'))
            assertReachable(state.element,page,state.layer)
            local beforePoints,beforeWrites=state.points,#state.purchases
            page.events.mouseClick{button=1}
            assert(not named(state.element,'hint.perkStatisticsHover'),'Birthsign has no scalar hover guidance')
            local document=state.characterDocument
            for _,sign in ipairs(signs.all())do
                current=sign.id;preview.onFrame(.21)
                assert(state.characterDocument==document and not document.destroyed,
                    'Refresh must retain the child Element embedded in the Character window')
                local description=assert(named(state.element,'perkCharacterBirthsignDescription'))
                local art=assert(named(state.element,'perkCharacterBirthsignArtwork'))
                assert(description.type=='TextEdit'and description.props.readOnly and description.props.multiline
                    and description.props.wordWrap and description.props.text:find(translate(sign.descriptionKey,sign.params),1,true))
                assert(art.props.resource.path=='textures/'..sign.texture:gsub('\\','/'):gsub('%.[^./]+$','.dds'))
                assertReachable(state.element,description,state.layer);assertReachable(state.element,art,state.layer)
                assert(description.props.position.y>=art.props.position.y+art.props.size.y,
                    'Art and full scrollable prose must not overlap')
            end
            local description=assert(named(document,'perkCharacterBirthsignDescription'))
            local art=assert(named(document,'perkCharacterBirthsignArtwork'))
            local originalTop=description.props.position.y
            local updates=state.characterDocumentUpdates
            document.nativeScroll=87;preview.onFrame(.21)
            assert(state.characterDocument==document and document.nativeScroll==87
                and named(document,'perkCharacterBirthsignDescription')==description
                and state.characterDocumentUpdates==updates,'Unchanged live data must preserve native text scrolling')
            state.missingArtwork=true;preview.onFrame(.21)
            assert(not named(document,'perkCharacterBirthsignArtwork')
                and named(document,'perkCharacterBirthsignDescription').props.position.y<originalTop,
                'Missing art must free its space while retaining the complete description')
            assert(state.points==beforePoints and #state.purchases==beforeWrites,
                'Reading a birthsign must not buy perks or mutate progression')
            named(state.element,'perkCharacterTabs.attributes').events.mouseClick{button=1}
            assert(document.destroyed and not named(state.element,'perkCharacterBirthsignDescription'))
            local stalePage=page
            named(state.element,'perkCharacterTabs.birthsign').events.mouseClick{button=1}
            document=state.characterDocument
            preview.onKeyPress{code=state.keys.Escape};preview.onKeyRelease{code=state.keys.Escape}
            assert(preview.isOpen()and not named(state.element,'perkCharacterSheet')and document.destroyed,
                'Escape from Birthsign returns to the existing perk overview')
            stalePage.events.mouseClick{button=1}
            assert(not named(state.element,'perkCharacterSheet'),'A stale tab callback cannot reopen Character')
            preview.close()
        end
    end
end
print('PASS Character Birthsign view: all13 RU/EN current-native signs, four shared tabs, art/full native scrolling, logical/Retina bounds, unchanged-scroll refresh, missing-art prose, read-only lifecycle and Escape/stale callbacks')
