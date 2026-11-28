-- Optional appearance template and shared GLOBAL lease, without a running game.
local function source(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function loadModule(path,modules)
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local chunk=assert(loadstring(source(path),'@'..path));setfenv(chunk,env);return chunk()
end
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then a,b=b,a end;return v(a.x*b,a.y*b,a.z*b)end
local function copy(value)
    if type(value)~='table'then return value end
    local result={};for k,item in pairs(value)do result[k]=copy(item)end;return result
end
local function walk(node,predicate)
    if predicate(node)then return node end
    for _,child in ipairs(node.content or {})do local found=walk(child,predicate);if found then return found end end
end
local function named(s,name)return walk(assert(s.element).layout,function(n)return n.name==name end)end
local function origin(node,viewport)
    local p=node.props
    local position,anchor,relative=p.position or v(0,0),p.anchor or v(0,0),p.relativePosition or v(0,0)
    return v(position.x+relative.x*viewport.x-anchor.x*p.size.x,position.y+relative.y*viewport.y-anchor.y*p.size.y)
end
local function click(s,key)
    local node=assert(walk(s.element.layout,function(n)return n.props and n.props.text==key and n.events end),key)
    node.events.mouseClick({button=1});return node
end
local function fixture(saved,initialMode,width,height)
    local s={mode=initialMode or 'ChargenRace',finished=false,hud=true,pending={},events={},tags={},cameraTags={},physicalScale=2,
        camera={mode=1,position=v(9,8,7),projection=v(7,-11),yaw=.1,pitch=.2,roll=.3,extraYaw=.4,extraPitch=.5,extraRoll=.6},
        viewport=v(width or 1280,height or 800),race='dark elf',hold=true,profileCalls={}}
    if initialMode==false then s.mode=nil end
    s.nativeOpenCount=0;s.nativeClassOpenCount=0
    local camera={MODE={FirstPerson=1,ThirdPerson=2,Static=3}}
    for _,key in ipairs({'Yaw','Pitch','Roll','ExtraYaw','ExtraPitch','ExtraRoll','Mode'})do
        local field=key:sub(1,1):lower()..key:sub(2)
        camera['get'..key]=function()return s.camera[field]end
        camera['set'..key]=function(value)s.camera[field]=value end
    end
    camera.getProjectionOffset=function()return s.camera.projection end
    camera.setProjectionOffset=function(value)s.camera.projection=value end
    camera.getPosition=function()return s.camera.position end
    camera.setStaticPosition=function(value)assert(s.camera.mode==3);s.camera.position=value end
    camera.getFieldOfView=function()return math.rad(60)end
    local ui={texture=function(value)return value end,TYPE={Image='Image',Widget='Widget',Container='Container',Text='Text',TextEdit='TextEdit'},ALIGNMENT={Center='Center',End='End'},
        content=function(value)return setmetatable(value,{__index={add=table.insert}})end,screenSize=function()return v(s.viewport.x*s.physicalScale,s.viewport.y*s.physicalScale)end,
        showMessage=function(value)s.errorMessage=value end}
    ui.layers={indexOf=function(name)return ({InputBlocker=1,RequiemPostChargenEditor=2,Pointer=3})[name]end,
        [2]={size=s.viewport},insertBefore=function()error('Existing shared layer must be reused')end}
    ui.create=function(layout)
        if s.createError then error('modeled renderer failure')end
        local element={layout=layout,update=function()end,destroy=function(self)self.destroyed=true end};s.element=element;return element
    end
    local interfaces={UI={getMode=function()return s.mode end,
        setMode=function(mode,options)
            assert(mode=='ChargenRace' or mode=='ChargenClass' or mode=='Alchemy' and next(options.windows)==nil)
            if mode=='ChargenRace' then s.nativeOpenCount=s.nativeOpenCount+1 end
            if mode=='ChargenClass' then s.nativeClassOpenCount=s.nativeClassOpenCount+1 end
            s.pending[#s.pending+1]=function()
                s.mode=mode
                if mode=='ChargenClass'then s.nativeClassModal=true end
            end
        end,
        removeMode=function(mode)
            assert(mode=='Alchemy');s.removed=mode
            s.pending[#s.pending+1]=function()if s.mode==mode then s.mode=nil end end
        end,isHudVisible=function()return s.hud end,setHudVisibility=function(value)s.hud=value end},
        MWUI={templates={textHeader={},textNormal={},textParagraph={}}},Camera={}}
    for _,feature in ipairs({'ModeControl','Zoom','StandingPreview','HeadBobbing','ThirdPersonOffsetControl'})do
        s.cameraTags[feature]={Foreign=true}
        interfaces.Camera['disable'..feature]=function(tag)s.cameraTags[feature][tag]=true end
        interfaces.Camera['enable'..feature]=function(tag)s.cameraTags[feature][tag]=nil end
    end
    local actor={position=v(0,0,0),rotation={apply=function(_,value)
            local angle=s.actorYaw or 0
            return v(value.x*math.cos(angle)-value.y*math.sin(angle),
                value.x*math.sin(angle)+value.y*math.cos(angle),value.z)
        end},
        getBoundingBox=function()return {center=v(0,0,90),halfSize=v(25,25,s.zeroBox and 0 or 90)}end}
    local preferences={}
    local storage={playerSection=function()return {
        get=function(_,key)return preferences[key]end,getCopy=function(_,key)return preferences[key]end,
        set=function(_,key,value)preferences[key]=value end,
    }end}
    local modules={['openmw.storage']=storage,['openmw.nearby']={COLLISION_TYPE={World=1,Door=2,HeightMap=4,Actor=8,Camera=16},castRay=function(a,b,opts) if s.ray then return s.ray(a,b,opts) end;return {hit=false}end},['openmw.async']={callback=function(_,fn)return fn end},['openmw.camera']=camera,
        ['openmw.core']={getRealTime=function()return s.time or 100 end,l10n=function()return function(key)return key end end,sendGlobalEvent=function(name,data)
            s.events[#s.events+1]={name=name,data=data}
            if name=='Pause'then s.tags[data]=true elseif name=='Unpause'then s.tags[data]=nil
            elseif name=='Requiem_RacePreviewHold' and data.active then
                s.pending[#s.pending+1]=function()
                    s.api.eventHandlers.Requiem_RacePreviewHoldState({held=s.hold,pending=s.holdPending,requestId=data.requestId})
                end
            end
        end},['openmw.interfaces']=interfaces,['openmw.self']=actor,['openmw.ui']=ui,
        ['openmw.util']={vector2=v,vector3=v,color={rgb=v}},['openmw.types']={Actor={getPathfindingAgentBounds=function()return {halfExtents=v(25,25,(s.actorHeight or 180)/2)}end},Player={isCharGenFinished=function()return s.finished end},
            NPC={record=function()return {race=s.race,isMale=true}end}},
        ['scripts.Requiem.balance_config']={chargen={skills={base=5}},uiPresentation={chargen={racePreview={
            sceneWidth=1040,sceneHeight=900,detailsWidth=480,detailsHeight=620,columnGap=24,skillValueInset=12,
            width=620,footerHeight=112,compactFooterHeight=148,
            framingMargin=1.12,frontYawDegrees=0,fallbackHeight=180}}}},
        ['scripts.Requiem.gameplay_input']={registerMenu=function(key,fn)assert(key=='RequiemRacePreview');s.menu=fn end},
        ['scripts.Requiem.ui_style']={flatPanelAlpha=function()return .6 end,flatPanelTemplate=function()return {}end},
        ['scripts.Requiem.race_presentation']={get=function(race,isMale)
            s.profileCalls[#s.profileCalls+1]={race=race,isMale=isMale}
            local skills={}
            for i=1,19 do
                local value=s.noBoosts and 5 or s.manyBoosts and (i+5) or i<=6 and (i%2==0 and 15 or 10) or 5
                if i==19 and not s.manyBoosts then value=nil end
                if s.ownerUnavailable then value=nil end
                local localized={'Одноручное оружие','Восстановление','Кузнечное дело','Мистицизм','Скрытность','Иллюзии'}
                skills[i]={id=tostring(i),name=s.localizedSkills and localized[i] or 'Own skill '..i,value=value}
            end
            local attributes={}
            if s.withAttributes then
                for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
                    attributes[#attributes+1]={id=id,name=id,value=30}
                end
            end
            return {name='Race '..race,skills=skills,attributes=attributes,abilityText='Complete racial trait prose\nSecond full effect.'}
        end}}
    -- Discovery has its own controller suite; generated appearance consumers
    -- still execute the real shared PLAYER host with these lifecycle hooks.
    modules['scripts.RequiemEngineUI.location_discovery']={update=function()end,release=function()end,
        load=function()end,save=function()return {}end}
    modules['scripts.RequiemEngineUI.world_tooltips']=loadModule('extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua',modules)
    modules['scripts.Requiem.window_placement']=loadModule('scripts/Requiem/window_placement.lua',modules)
    modules['scripts.Requiem.character_preview_camera']=loadModule('scripts/Requiem/character_preview_camera.lua',modules)
    modules['scripts.Requiem.native_race_menu']=loadModule('scripts/Requiem/native_race_menu.lua',modules)
    s.api=loadModule('tools/engine_ui_source/chargen_race_preview.lua',modules)
    s.step=function(count)
        for _=1,count or 1 do
            local pending=s.pending;s.pending={};for _,fn in ipairs(pending)do fn()end
            s.time=(s.time or 100)+1/60
            s.api.engineHandlers.onFrame()
        end
    end
    -- A physical native modal is independent of the Lua mode stack. Its own
    -- callbacks close it; an overlaid Requiem root intercepts the click first.
    s.nativeClassAction=function(target)
        if not s.nativeClassModal or s.mode~='ChargenClass'
            or s.element and not s.element.destroyed then return false end
        s.nativeClassModal=false;s.mode=target
        return true
    end
    if saved then s.api.engineHandlers.onLoad(saved)end
    return s
end
local function open(s)
    -- The owned dock script has reached its original40 gate without creating
    -- a native RaceDialog; GLOBAL's first offer opens our review directly.
    s.race='argonian';s.mode=nil
    s.api.eventHandlers.Requiem_RacePreviewOpen({})
    s.step(3)
    assert(s.api.interface.isOpen() and s.mode=='Alchemy' and s.tags.RequiemRacePreview and not s.hud)
    assert(s.nativeOpenCount==0,'The first review must not create and then hide a native race modal')
end
local function assertRestored(s)
    assert(s.camera.mode==1 and s.camera.yaw==.1 and s.camera.pitch==.2 and s.camera.roll==.3)
    assert(s.camera.extraYaw==.4 and s.camera.extraPitch==.5 and s.camera.extraRoll==.6)
    assert(s.camera.projection.x==7 and s.camera.projection.y==-11,'Original projection offset must be restored exactly')
    assert(s.hud and not s.tags.RequiemRacePreview)
    for _,tags in pairs(s.cameraTags)do assert(tags.Foreign and not tags.RequiemRacePreview)end
end
-- Preview comes first even when the player accepts the original/default race
-- without entering the native appearance editor. Duplicate/lost offer delivery
-- does not open a native menu, and Continue keeps the original record intact.
do
    local initial=fixture(nil,false)
    initial.step(2)
    assert(not initial.api.interface.isActive() and initial.nativeOpenCount==0)
    assert(initial.events[1].name=='Requiem_RacePreviewReady')
    initial.api.eventHandlers.Requiem_RacePreviewOpen({})
    local firstRequest=initial.api.engineHandlers.onSave().requestId
    initial.api.eventHandlers.Requiem_RacePreviewOpen({})
    assert(initial.api.engineHandlers.onSave().requestId==firstRequest)
    initial.step(3)
    assert(initial.api.interface.isOpen() and initial.nativeOpenCount==0 and initial.race=='dark elf')
    local savedInitial=initial.api.engineHandlers.onSave()
    assert(savedInitial.phase=='preview')
    click(initial,'ChargenRacePreviewContinue');initial.step(2)
    assertRestored(initial)
    assert(initial.api.engineHandlers.onSave().complete and initial.nativeOpenCount==0 and initial.race=='dark elf')
    initial.api.eventHandlers.Requiem_RacePreviewOpen({});initial.step(2)
    assert(not initial.api.interface.isActive() and initial.nativeOpenCount==0)
end
do
    local viewer=fixture();open(viewer)
    local element=viewer.element
    local pane,footer=named(viewer,'racePreviewDetails'),named(viewer,'racePreviewFooter')
    local original,actions=origin(pane,viewer.viewport),origin(footer,viewer.viewport)
    local initialWidth=pane.props.size.x
    local title=named(viewer,'racePreviewDetailsTitle')
    title.events.mousePress({button=1,position=v(900,100)})
    title.events.mouseRelease({button=1,position=v(810,110)})
    local grip=pane.content[#pane.content];assert(grip.name=='resizeGrip')
    grip.events.mousePress({button=1,position=v(1000,700)})
    grip.events.mouseRelease({button=1,position=v(1050,660)})
    pane,footer=named(viewer,'racePreviewDetails'),named(viewer,'racePreviewFooter')
    assert(viewer.element==element and math.abs(pane.props.size.x-initialWidth-50)<.001)
    assert(math.abs(origin(pane,viewer.viewport).x-original.x+90)<.001)
    assert(math.abs(origin(footer,viewer.viewport).x-actions.x)<.001)
    assert(named(viewer,'racePreviewDescription').props.size.x==pane.props.size.x-28)
    assert(viewer.api.engineHandlers.onSave().phase=='preview' and viewer.camera.mode==3)
end
-- Actual controller commit logic -> world avatar, boosted canonical skills and complete prose.
-- This fixture does not itself remove the stock engine's orphaned native dialogs.
local s=fixture();open(s)
assert(s.camera.mode==3 and s.profileCalls[#s.profileCalls].race=='argonian')
local description=named(s,'racePreviewDescription')
assert(description.props.readOnly and description.props.multiline and description.props.wordWrap)
assert(named(s,'racePreviewSkillName.1').props.text=='Own skill 1'
    and named(s,'racePreviewSkillValue.1').props.text=='10')
assert(not named(s,'racePreviewSkillName.7') and not named(s,'racePreviewSkillName.19'),
    'Baseline-five and unavailable skills are excluded rather than shown as irrelevant rows')
assert(not description.props.text:find('nil',1,true),'Prose must not expose missing-value debug text')
assert(description.props.text:find('Complete racial trait prose\nSecond full effect.',1,true))
for _,child in ipairs(named(s,'racePreviewDetails').content)do
    if child.name~='resizeGrip' then
        assert(not walk(child,function(n)return n.type=='Image'end),'No ability icons or hover-only effect rows')
    end
end
local stale=click(s,'ChargenRacePreviewEdit');s.step(2)
assert(s.mode=='ChargenRace' and not s.api.interface.isOpen() and s.api.interface.isActive())
assertRestored(s)
stale.events.mouseClick({button=1});assert(s.mode=='ChargenRace')
-- The first explicit native edit starts at CSE_NameChosen and commits without
-- the class hub. Editing remains available after this first review.
s.mode=nil;s.step(3);assert(s.mode=='Alchemy' and s.api.interface.isOpen())
assert(walk(s.element.layout,function(n)return n.props and n.props.text=='ChargenRacePreviewEdit' and n.events end),
    'The race editor is not restricted to a single visit')
click(s,'ChargenRacePreviewContinue');s.step(2)
assert(not s.api.interface.isActive() and s.mode==nil);assertRestored(s)
assert(s.events[#s.events].name=='Requiem_RacePreviewHold' and s.events[#s.events].data.active==false)
s.mode='ChargenRace';s.step(3);assert(not s.api.interface.isActive(),'Completed viewer must not rearm later dialogs')
-- Native Back applies appearance but returns to Name; preserve that navigation.
s=fixture();s.step(2);s.mode='ChargenName';s.step();assert(s.mode=='ChargenName' and not s.api.interface.isActive())
-- A foreign console keeps focus and pause; the avatar/camera returns only when
-- our underlying host returns. No queued old button may steal focus.
s=fixture();open(s);local old=s.element;local staleContinue=walk(old.layout,function(n)return n.props and n.props.text=='ChargenRacePreviewContinue' and n.events end)
s.tags.Foreign=true;s.mode='Console';s.step();assert(old.destroyed and s.mode=='Console' and s.camera.mode==1)
staleContinue.events.mouseClick({button=1});assert(s.api.interface.isActive() and s.mode=='Console')
s.mode='Alchemy';s.step();assert(s.camera.mode==3 and s.api.interface.isOpen())
s.api.engineHandlers.onInactive();s.step();assert(s.mode==nil and s.tags.Foreign);assertRestored(s)
-- Current native and viewer saves resume without interpreting load itself as
-- a native acceptance. All original camera values survive the round trip.
for _,phase in ipairs({'native','preview'})do
    s=fixture();s.step(2);if phase=='preview'then s.mode=nil;s.step(3)end
    local saved=s.api.engineHandlers.onSave()
    local resumed=fixture(saved,phase=='preview' and 'Alchemy' or 'Console')
    if phase=='native'then
        resumed.step(2);assert(resumed.mode=='Console' and not resumed.api.interface.isOpen())
        resumed.mode=nil;resumed.step(2);assert(resumed.mode=='ChargenRace' and not resumed.api.interface.isOpen())
        resumed.mode=nil;resumed.step(3)
    else resumed.step(3)end
    assert(resumed.api.interface.isOpen() and resumed.tags.RequiemRacePreview)
    click(resumed,'ChargenRacePreviewContinue');resumed.step(2);assertRestored(resumed)
end
-- Current-load foreign focus and stale hold ACKs never steal/cancel a newer
-- native race visit, even when the same viewer is resumed from a save.
s=fixture();open(s);local viewerSave=s.api.engineHandlers.onSave()
local resumed=fixture(viewerSave,'Console');resumed.step(2)
assert(resumed.mode=='Console' and not resumed.api.interface.isOpen() and resumed.tags.RequiemRacePreview,
    'A preview save must preserve the current foreign menu until it closes')
assert(resumed.api.engineHandlers.onSave().requestId~=viewerSave.requestId)
resumed.api.eventHandlers.Requiem_RacePreviewHoldState({held=false,pending=false,requestId=viewerSave.requestId})
assert(resumed.api.interface.isActive(),'An ACK from the saved request must not cancel its new load lease')
resumed.mode=nil;resumed.step(3);assert(resumed.api.interface.isOpen())
resumed.api.engineHandlers.onInactive()
s=fixture();s.step(2);local oldRequest=s.api.engineHandlers.onSave().requestId
s.mode='ChargenName';s.step();s.mode='ChargenRace';s.step(2)
assert(s.api.engineHandlers.onSave().requestId~=oldRequest)
s.api.eventHandlers.Requiem_RacePreviewHoldState({held=false,pending=false,requestId=oldRequest})
assert(s.api.interface.isActive() and s.mode=='ChargenRace','Old release ACK must not cancel a new native race visit')
s.mode=nil;s.step(3);assert(s.api.interface.isOpen());s.api.engineHandlers.onInactive()
s=fixture();s.zeroBox=true;open(s)
assert(math.abs(s.camera.position.y)>100,'Transient zero first-person bounds must use the full-height fallback')
s.api.engineHandlers.onInactive()

-- Requests can be early while native30 is moving toward40. Pending is not a
-- rejection; a final denied hold fails open without stealing the native menu.
s=fixture();s.hold=false;s.holdPending=true;s.step(2)
assert(s.api.interface.isActive() and s.mode=='ChargenRace')
s.api.eventHandlers.Requiem_RacePreviewHoldState({held=true,requestId=s.api.engineHandlers.onSave().requestId});s.mode=nil;s.step(3)
assert(s.api.interface.isOpen());s.api.engineHandlers.onInactive()
s=fixture();s.hold=false;s.step(3);assert(not s.api.interface.isActive() and s.mode=='ChargenRace')
s=fixture();s.finished=true;s.step(3);assert(not s.api.interface.isActive())
s=fixture();open(s);s.finished=true;s.step(2);assert(not s.api.interface.isActive());assertRestored(s)
s=fixture();s.createError=true;s.step(2);s.mode=nil;s.step(3)
assert(s.errorMessage and not s.api.interface.isActive());assertRestored(s)
-- Project actual world bounds through the real camera convention, including
-- physical-pixel projection offsets. A centered group keeps the enlarged info
-- panel beside the body, and the camera eye stays directly in front of it.
for _,viewport in ipairs({{640,480},{800,600},{1280,800},{1728,1084},{1920,1080}})do
 for _,physicalScale in ipairs({1,2})do
    s=fixture(nil,nil,viewport[1],viewport[2]);s.physicalScale=physicalScale
    s.actorYaw=.73
    open(s)
    local pos,yaw=s.camera.position,s.camera.yaw
    local facing=v(-math.sin(s.actorYaw),math.cos(s.actorYaw),0)
    assert(math.abs(pos.x*facing.y-pos.y*facing.x)<.00001 and pos.x*facing.x+pos.y*facing.y>0,
        'The eye must stay on the actor forward axis; lens shift must not become a sideways camera move')
    assert(math.abs(pos.z-129.6)<.00001,'Camera stays level at chest height')
    local forward=v(math.sin(yaw),math.cos(yaw),0);local right=v(forward.y,-forward.x,0)
    assert(math.abs(forward.x+facing.x)<.00001 and math.abs(forward.y+facing.y)<.00001)
    local tangent=math.tan(math.rad(60)/2);local aspect=s.viewport.x/s.viewport.y
    local pane=named(s,'racePreviewDetails');local footer=named(s,'racePreviewFooter')
    local grid=named(s,'racePreviewSkills');local prose=named(s,'racePreviewDescription')
    assert(#grid.content==6 and prose.props.text=='Complete racial trait prose\nSecond full effect.')
    assert(prose.props.size.y>=100 and prose.props.position.y>=grid.props.position.y+grid.props.size.y,
        'Only boosted skill rows leave a separate visible scrollable prose viewport')
    assert(pane.props.size.x>=math.min(480,math.floor((s.viewport.x-56)*.49)))
    local paneOrigin,footerOrigin=origin(pane,s.viewport),origin(footer,s.viewport)
    assert(math.abs(paneOrigin.x-footerOrigin.x-footer.props.size.x-24)<.001,
        'The information pane stays beside the body/footer with one bounded gap, not at the screen edge')
    assert(math.abs((footerOrigin.x+paneOrigin.x+pane.props.size.x)/2-s.viewport.x/2)<.001,
        'Body and information form one centered group')
    for _,node in ipairs({pane,footer})do
        local position,size=origin(node,s.viewport),node.props.size
        assert(position.x>=16 and position.y>=16 and position.x+size.x<=s.viewport.x-16+.001
            and position.y+size.y<=s.viewport.y-16+.001,'Both panes stay inside the logical viewport')
    end
    local columns={}
    for index,row in ipairs(grid.content)do
        local position,size=row.props.position,row.props.size
        columns[position.x]=true
        assert(position.x>=0 and position.y>=0 and position.x+size.x<=grid.props.size.x+.001
            and position.y+size.y<=grid.props.size.y+.001,'Each boosted row stays in its visible column')
        local name,value=named(s,'racePreviewSkillName.'..index),named(s,'racePreviewSkillValue.'..index)
        assert(name.props.text=='Own skill '..index and name.props.readOnly and name.props.wordWrap)
        assert(value.props.text==(index%2==0 and '15' or '10') and name.props.textSize>=16)
        assert(value.type=='TextEdit' and value.props.readOnly and value.props.autoSize==false
            and value.props.multiline and not value.props.wordWrap and value.props.textAlignH=='End',
            'Skill numbers must use a fixed read-only right-aligned viewport')
        assert(name.props.size.x+4<=value.props.position.x+.001
            and value.props.position.x+value.props.size.x<=size.x-12+.001,
            'A number must keep a visible inset from its column end and a gap from the name')
        assert(grid.props.position.x+position.x+value.props.position.x+value.props.size.x<=pane.props.size.x-26+.001,
            'Skill numbers must stay visibly away from the information panel border')
    end
    local columnCount=0;for _ in pairs(columns)do columnCount=columnCount+1 end
    assert(columnCount==1,'A short racial bonus list uses one readable column')
    for _,child in ipairs(footer.content)do
        local p,size=origin(child,footer.props.size),child.props.size
        assert(p.x>=0 and p.y>=0 and p.x+size.x<=footer.props.size.x+.001
            and p.y+size.y<=footer.props.size.y+.001,'Compact stacked/wide controls stay inside the footer')
    end
    local groupY=(s.viewport.y-math.min(900,s.viewport.y-32))/2
    local body={x=footerOrigin.x,y=groupY,w=footer.props.size.x,h=footerOrigin.y-16-groupY}
    local function project(point)
        local delta=point-pos
        local depth=delta.x*forward.x+delta.y*forward.y
        local horizontal=delta.x*right.x+delta.y*right.y
        local physicalX=(.5+horizontal/(2*depth*tangent*aspect))*s.viewport.x*physicalScale+s.camera.projection.x
        local physicalY=(.5-delta.z/(2*depth*tangent))*s.viewport.y*physicalScale-s.camera.projection.y
        return physicalX/physicalScale,physicalY/physicalScale,depth
    end
    local centerX,centerY=project(v(0,0,90))
    assert(math.abs(centerX-body.x-body.w/2)<.001 and math.abs(centerY-body.y-body.h/2)<.001,
        'Physical projection offsets place the frontal body at the logical body viewport center')
    for _,x in ipairs({-25,25})do for _,y in ipairs({-25,25})do for _,z in ipairs({0,180})do
        local px,py,depth=project(v(x,y,z))
        assert(depth>0 and px>=body.x-.001 and px<=body.x+body.w+.001
            and py>=body.y-.001 and py<=body.y+body.h+.001,
            string.format('Full-body bounds: viewport%d,%d scale%d point%g,%g,%g projected%g,%g body%g,%g,%g,%g',s.viewport.x,s.viewport.y,physicalScale,x,y,z,px,py,body.x,body.y,body.w,body.h))
    end end end
    local original=s.element;s.viewport.x=s.viewport.x+40;s.viewport.y=s.viewport.y+30;s.step()
    assert(original.destroyed and s.api.interface.isOpen(),'Logical viewport changes rebuild the same viewer')
    s.api.engineHandlers.onInactive();assertRestored(s)
 end
end
-- More than eight boosted values uses both columns; absent/no bonuses never
-- leave an empty skill heading or show baseline/missing values.
for _,viewport in ipairs({{640,480},{800,600},{1280,800}})do
    s=fixture(nil,nil,viewport[1],viewport[2]);s.manyBoosts=true;open(s)
    local grid=named(s,'racePreviewSkills');assert(#grid.content==19)
    local columns={}
    for index,row in ipairs(grid.content)do
        columns[row.props.position.x]=true
        local name,value=named(s,'racePreviewSkillName.'..index),named(s,'racePreviewSkillValue.'..index)
        assert(value.props.text==tostring(index+5))
        assert(name.props.size.x+4<=value.props.position.x+.001
            and value.props.position.x+value.props.size.x<=row.props.size.x-12+.001,
            'Both skill columns retain a number gutter at narrow logical sizes')
    end
    local count=0;for _ in pairs(columns)do count=count+1 end;assert(count==2)
    s.api.engineHandlers.onInactive()
end
s=fixture();s.localizedSkills=true;open(s)
for index,name in ipairs({'Одноручное оружие','Восстановление','Кузнечное дело','Мистицизм','Скрытность','Иллюзии'})do
    local label=named(s,'racePreviewSkillName.'..index)
    assert(label.props.text==name and label.props.textSize==16 and label.props.wordWrap,
        'Localized skill glyphs are preserved verbatim in readable wrapped rows')
end
assert(named(s,'racePreviewDescription').props.textSize==16)
s.api.engineHandlers.onInactive()
for _,flag in ipairs({'noBoosts','ownerUnavailable'})do
    s=fixture();s[flag]=true;open(s)
    assert(not named(s,'racePreviewSkills') and not named(s,'racePreviewSkillsTitle'),
        'No boosted values means no empty skill grid/title')
    assert(named(s,'racePreviewDescription').props.text=='Complete racial trait prose\nSecond full effect.')
    s.api.engineHandlers.onInactive()
end
-- Repeated native OK opens a physical ClassChoiceDialog. Preserve its real
-- mode and buttons rather than replacing its stack entry under our input root.
s=fixture();open(s);click(s,'ChargenRacePreviewEdit');s.step(2)
s.mode=nil;s.step(3);click(s,'ChargenRacePreviewEdit');s.step(2)
s.mode='ChargenClass';s.nativeClassModal=true;s.step(3)
assert(s.mode=='ChargenClass' and not s.api.interface.isOpen() and s.api.interface.isActive()
    and s.nativeClassModal and s.api.engineHandlers.onSave().phase=='native-class',
    'Unexpected native class ownership must remain intact without the Requiem shield')
assertRestored(s)
assert(s.errorMessage=='ChargenRacePreviewNativeHandoff')
local lastRecoveryHold
for _,event in ipairs(s.events)do
    if event.name=='Requiem_RacePreviewHold'then lastRecoveryHold=event.data.active end
end
assert(lastRecoveryHold==true,'The dock lease remains until native Back or a class route resolves ownership')
local recoverySave=s.api.engineHandlers.onSave()
assert(s.nativeClassAction('ChargenRace'),'Native Back must be clickable after returning its original ownership')
s.step(2)
assert(s.mode=='ChargenRace' and s.api.engineHandlers.onSave().phase=='native' and not s.nativeClassModal)
-- Stock OpenMW may open ClassChoice again after another native OK. Back does
-- not pretend to repair C++ creation-stage state or directly reopen our preview.
s.mode='ChargenClass';s.nativeClassModal=true;s.step(2)
assert(s.nativeClassAction('ChargenClassCreate'),'The original native class route remains clickable')
s.step(2)
assert(s.mode=='ChargenClassCreate' and not s.api.interface.isActive())
assert(s.events[#s.events].name=='Requiem_RacePreviewHold' and s.events[#s.events].data.active==false)
assertRestored(s)
-- A current recovery save preserves the real modal and reacquires only the
-- dock lease; it never pushes Race/Alchemy over that physical modal on load.
local recovered=fixture(recoverySave,'ChargenClass');recovered.nativeClassModal=true;recovered.step(3)
assert(recovered.mode=='ChargenClass' and recovered.nativeOpenCount==0
    and not recovered.api.interface.isOpen() and recovered.api.interface.isActive())
assertRestored(recovered)
assert(recovered.nativeClassAction('ChargenRace'));recovered.step(2)
assert(recovered.mode=='ChargenRace' and recovered.api.engineHandlers.onSave().phase=='native')
recovered.api.engineHandlers.onInactive()
local recoveredMissing=fixture(recoverySave,'Console');recoveredMissing.step(2)
assert(recoveredMissing.mode=='Console' and recoveredMissing.nativeClassOpenCount==0)
recoveredMissing.mode=nil;recoveredMissing.step(3)
assert(recoveredMissing.mode=='ChargenClass' and recoveredMissing.nativeClassOpenCount==1
    and recoveredMissing.nativeOpenCount==0 and recoveredMissing.nativeClassModal
    and not recoveredMissing.api.interface.isOpen(),
    'A current recovery load restores only its genuine native hub after foreign focus closes')
assertRestored(recoveredMissing)
assert(recoveredMissing.nativeClassAction('ChargenRace'));recoveredMissing.step(2)
assert(recoveredMissing.mode=='ChargenRace' and recoveredMissing.api.engineHandlers.onSave().phase=='native')
recoveredMissing.api.engineHandlers.onInactive()
-- A foreign overlay during native recovery retains focus. On returning to the
-- real class mode there is still no replacement mode or Requiem input shield.
s=fixture();open(s);local previewElement=s.element
local staleContinue=walk(previewElement.layout,function(n)return n.props and n.props.text=='ChargenRacePreviewContinue' and n.events end)
s.mode='ChargenClass';s.nativeClassModal=true;s.step(2)
assert(previewElement.destroyed and s.mode=='ChargenClass')
staleContinue.events.mouseClick({button=1});assert(s.api.interface.isActive() and s.mode=='ChargenClass')
s.mode='Console';s.step(2);assert(s.mode=='Console' and s.api.engineHandlers.onSave().phase=='native-class')
s.mode='ChargenClass';s.step(2);assert(s.nativeClassAction('ChargenRace'))
s.api.engineHandlers.onInactive()
print('PASS race UI/camera logic: filtered boosted skills, complete prose, centered enlarged panes, true frontal eye, physical projection/Retina bounds, restoration and current-state flow guards')
print('PASS native modal recovery: retain real ClassChoice ownership, remove our shield/pause, allow native Back and class routes, preserve current recovery saves; engine cleanup remains unavailable')

-- Existing GLOBAL bridge owns only the race script's documented40 state.
local function bridge(saved,state)
    local s={state=state or 40,timer=.7,replies={},finished=false}
    local script={recordId='chargenracenpc',variables=s}
    local transform={};transform.__index=transform
    transform.__mul=function(a,b)return setmetatable({z=a.z+b.z,y=a.y+b.y,x=a.x+b.x},transform)end
    function transform:getAnglesZYX()return self.z,self.y,self.x end
    local function rot(z,y,x)return setmetatable({z=z,y=y,x=x},transform)end
    local t={rotateZ=function(z)return rot(z,0,0)end,rotateY=function(y)return rot(0,y,0)end,rotateX=function(x)return rot(0,0,x)end}
    local r=saved and saved.racePreviewRotation
    local player={cell='dock',position=v(10,20,30),rotation=rot(r and r.z+math.pi or .7,.2,.1),
        sendEvent=function(_,name,data)s.replies[#s.replies+1]={name=name,data=data}end,
        teleport=function(self,cell,pos,opts)
            assert(cell==self.cell and pos==self.position,'preview turn must preserve position and cell')
            s.turns=(s.turns or 0)+1;self.rotation=opts.rotation
        end}
    s.player=player
    local world={players={player},activeActors={{script=script}},mwscript={getLocalScript=function(actor)return actor.script end}}
    local modules={['openmw.world']=world,['openmw.core']={},['openmw.util']={transform=t},
        ['scripts.Requiem.starting_spell_rules']=require('scripts.Requiem.starting_spell_rules'),
        ['openmw.types']={Actor={getPathfindingAgentBounds=function()return {halfExtents=v(25,25,(s.actorHeight or 180)/2)}end},Player={isCharGenFinished=function()return s.finished end,birthSigns={records={}}}},
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}}
    local api=loadModule('scripts/Requiem/chargen_bridge.lua',modules)
    if saved then api.engineHandlers.onLoad(saved)end
    return s,api
end
local b,api=bridge();api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='lease1'})
assert(b.state==41 and b.timer==0 and b.replies[1].data.held)
api.engineHandlers.onUpdate();assert(b.state==41 and #b.replies==1)
local saved=api.engineHandlers.onSave();b,api=bridge(saved,41);api.engineHandlers.onUpdate()
assert(b.state==41 and b.replies[1].data.held)
api.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='lease1'});assert(b.state==40 and b.timer==0)
b.timer=.7;api.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='lease1'});assert(b.timer==.7,'Duplicate release must not restart native delay')
b,api=bridge(nil,30);api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='lease1'})
assert(b.state==30 and b.replies[1].data.pending and not b.replies[1].data.held)
b.state=40;api.engineHandlers.onUpdate();assert(b.state==41 and b.replies[#b.replies].data.held)
api.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='lease1'});assert(b.state==40)
b,api=bridge(nil,50);api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='lease1'})
assert(b.state==50 and not b.replies[1].data.held and not b.replies[1].data.pending)
b,api=bridge();b.finished=true;api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='lease1'});assert(b.state==40)
-- Transfer a restored/new request over the owned41 hold; a delayed old
-- release must not unlock the newer lease.
b,api=bridge();api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='old'})
assert(b.state==41)
api.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='new'})
assert(api.engineHandlers.onSave().racePreviewRequestId=='new' and b.replies[#b.replies].data.requestId=='new')
api.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='old'});assert(b.state==41)
api.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='new'});assert(b.state==40)
print('PASS native race lease: scoped40→41 hold, early30 pending/ACK, current save, exact release/original delay, unrelated-stage and duplicate-release protection')

-- First offer is latched BEFORE delivery; a dropped event/current save is
-- retried until a PLAYER claim. A consumed/released offer never reopens.
do
    local state,owner=bridge()
    owner.engineHandlers.onUpdate()
    assert(state.state==41 and state.timer==0 and #state.replies==1)
    assert(state.replies[1].name=='Requiem_RacePreviewOpen')
    owner.engineHandlers.onUpdate()
    assert(state.state==41 and #state.replies==2,'Lost first delivery must be retried while held')
    local offered=owner.engineHandlers.onSave()
    assert(offered.racePreviewOfferPending and not offered.racePreviewOfferConsumed)
    state,owner=bridge(offered,41)
    owner.eventHandlers.Requiem_RacePreviewReady({})
    assert(state.replies[1].name=='Requiem_RacePreviewOpen','PLAYER readiness retries a held current save without a simulation tick')
    owner.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='first-preview'})
    local claimed=owner.engineHandlers.onSave()
    assert(claimed.racePreviewOfferConsumed and not claimed.racePreviewOfferPending and state.state==41)
    assert(state.replies[#state.replies].name=='Requiem_RacePreviewHoldState' and state.replies[#state.replies].data.held)
    owner.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='first-preview'})
    assert(state.state==40 and state.timer==0)
    local count=#state.replies
    state.timer=.7;owner.engineHandlers.onUpdate();owner.eventHandlers.Requiem_RacePreviewReady({})
    assert(#state.replies==count and state.timer==.7,'Continue must not reopen the consumed first offer or restart its delay')
    local completed=owner.engineHandlers.onSave()
    state,owner=bridge(completed,40);owner.engineHandlers.onUpdate();owner.eventHandlers.Requiem_RacePreviewReady({})
    assert(#state.replies==0,'Loading a consumed/released offer must not reopen it')
    state,owner=bridge(nil,30);owner.engineHandlers.onUpdate()
    assert(state.state==30 and #state.replies==0,'Original dock speech gate remains in charge before40')
end
print('PASS preview-first entry: no native RaceDialog, default-race Continue, initial offer retry/claim/current-save receipt and original delayed dock continuation')

-- Nearby actors count as obstructions without disabling/moving the dock NPC.
do
    local view=fixture(nil,false)
    view.ray=function(a,b,opts)
        assert(not (opts.ignore and (opts.radius or 0)>0),'unsupported native sphere-ignore combination')
        assert(opts.collisionType==23 or opts.collisionType==8)
        if opts.collisionType==23 then
            assert(not opts.ignore and opts.radius==5)
            return {hit=false}
        end
        assert(opts.ignore and not opts.radius)
        local d=b-a
        if d.y>math.sqrt(d.x*d.x+d.y*d.y)*.95 then return {hit=true,hitPos=a+d*.2}end
        return {hit=false}
    end
    open(view)
    assert(math.abs(view.camera.position.x)>1,'blocked frontal view did not select a free angle')
    local stable=view.camera.position
    view.zeroBox=true;view.step(12)
    assert((view.camera.position-stable):length()<.001,'animation/head bounds shook the camera')
    local canvas=named(view,'racePreviewCamera')
    canvas.events.mousePress({button=1,position=v(100,100)})
    canvas.events.mouseMove({button=1,position=v(220,100)})
    canvas.events.mouseRelease({button=1})
    view.step(90)
    assert((view.camera.position-stable):length()>10,'drag did not orbit the camera')
    local fullDistance=math.sqrt(view.camera.position.x^2+view.camera.position.y^2)
    named(view,'racePreviewCamera').events.mouseWheel({delta=8});view.step(90)
    local waistDistance=math.sqrt(view.camera.position.x^2+view.camera.position.y^2)
    assert(waistDistance<fullDistance*.8,'waist view did not move closer')
    local saved=view.api.engineHandlers.onSave()
    assert(saved.previewZoom>0 and saved.orbitYaw~=0,'current view selection was not saved')
    named(view,'racePreviewCamera').events.mouseWheel({delta=-100});view.step(90)
    assert(view.api.engineHandlers.onSave().previewZoom==0)
    view.api.engineHandlers.onInactive();assertRestored(view)
end
print('PASS actor-aware initial angle, stable physics framing, chest-level drag orbit, wheel zoom and saved view selection')

do
    local view=fixture(nil,false,640,480);view.withAttributes=true;open(view)
    local prose=named(view,'racePreviewDescription')
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        assert(prose.props.text:find(id..' — 30',1,true),'missing starting attribute '..id)
    end
    assert(prose.props.text:find('Complete racial trait prose',1,true))
    assert(prose.props.position.y+prose.props.size.y<=named(view,'racePreviewDetails').props.size.y,
        'compact attributes/prose must stay in the existing scrollable viewport')
    view.api.engineHandlers.onInactive()
end
print('PASS all seven starting attributes and racial prose share a bounded scrollable pane in the optional appearance template')

do
    local view,owner=bridge()
    owner.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='turn'})
    assert(view.turns==1 and math.abs(view.player.rotation.z-.7-math.pi)<.0001)
    owner.eventHandlers.Requiem_RacePreviewHold({active=true,requestId='new-turn'})
    assert(view.turns==1,'repeated claim must not accumulate turns')
    local saved=owner.engineHandlers.onSave()
    local loaded,newOwner=bridge(saved,41);newOwner.engineHandlers.onUpdate()
    assert(loaded.turns==1 and math.abs(loaded.player.rotation.z-.7-math.pi)<.0001,'load must reissue absolute facing without accumulating a turn')
    newOwner.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='new-turn'})
    assert(loaded.turns==2 and math.abs(loaded.player.rotation.z-.7)<.0001)
    assert(loaded.player.rotation.y==.2 and loaded.player.rotation.x==.1)
    owner.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='turn'})
    assert(view.turns==1,'stale release restored an active newer hold')
    owner.eventHandlers.Requiem_RacePreviewHold({active=false,requestId='new-turn'})
    assert(view.turns==2 and math.abs(view.player.rotation.z-.7)<.0001)
end
print('PASS common bridge: turn player once by pi, preserve position/pitch/roll, restore on matching release, save/load without double turn')
