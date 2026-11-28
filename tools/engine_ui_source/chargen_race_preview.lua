---@omw-context player
-- Optional patched-engine appearance template, never registered in core.
-- Generated with safe native modal cleanup and the inline appearance editor.
local async = require('openmw.async')
local previewCamera = require('scripts.Requiem.character_preview_camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local nearby = require('openmw.nearby')
local balance = require('scripts.Requiem.balance_config')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local windowPlacement = require('scripts.Requiem.window_placement')
local style = require('scripts.Requiem.ui_style')
local presentation = require('scripts.Requiem.race_presentation')

local L = core.l10n('Requiem')
local cfg = ((balance.uiPresentation or {}).chargen or {}).racePreview or {}
local TAG = 'RequiemRacePreview'
local LAYER = 'RequiemPostChargenEditor'
local HOST = 'Alchemy'
local NATIVE = 'ChargenRace'
local phase = 'idle'
local complete = false
local snapshot, element
local cameraOwned, hostOwned, pauseOwned = false, false, false
local generation = 0
local resumeNative = false
local readySent = false
local holdAcknowledged = false
local requestId, requestSequence = nil, 0
local screenX, screenY
local orbitYaw, previewZoom = 0, 0
local cameraPose, standingBounds, boundsKey, lastCameraTime, searchedAngle = {}, nil, nil, nil, false
local dragPointer

local function mode() return I.UI and I.UI.getMode and I.UI.getMode() or nil end
local function getElement() return element end
local function active() return phase=='preview' and not complete and mode()==HOST end
local detailsPlacement = windowPlacement.new('chargen.race.details',getElement,active)
local footerPlacement = windowPlacement.new('chargen.race.actions',getElement,active)
local function finished() return types.Player.isCharGenFinished(self) end
local function hold(active)
    if active then
        requestSequence=requestSequence+1
        requestId=string.format('%.9f:%d',core.getRealTime(),requestSequence)
    end
    if requestId then core.sendGlobalEvent('Requiem_RacePreviewHold',{active=active,requestId=requestId}) end
end
local function destroy()
    detailsPlacement.finish()
    footerPlacement.finish()
    generation = generation + 1
    if element then element:destroy(); element=nil end
end
local function cameraLease(active)
    previewCamera.lease(TAG,active)
end
local function capture()
    if snapshot then return end
    snapshot=previewCamera.capture()
    snapshot.hud=I.UI and I.UI.isHudVisible and I.UI.isHudVisible()
end
local function restoreCamera()
    cameraPose={};standingBounds=nil;boundsKey=nil;lastCameraTime=nil;dragPointer=nil;searchedAngle=false
    cameraLease(false)
    if snapshot then
        previewCamera.restore(snapshot)
        if type(snapshot.hud)=='boolean' and I.UI and I.UI.setHudVisibility then I.UI.setHudVisibility(snapshot.hud) end
    end
    cameraOwned=false
end
local function releaseHost()
    destroy()
    if hostOwned and I.UI and I.UI.removeMode then I.UI.removeMode(HOST) end
    hostOwned=false
    if pauseOwned then core.sendGlobalEvent('Unpause',TAG);pauseOwned=false end
end
local function leave(done)
    releaseHost();restoreCamera();hold(false)
    phase='idle';complete=done==true;snapshot=nil;resumeNative=false;holdAcknowledged=false
end
local function nativeEditor()
    if phase~='preview' or mode()~=HOST then return end
    -- Queue native mode first, then release only our own pause. The native race
    -- menu now owns its ordinary pause; the dock's41 hold remains until Continue.
    destroy();restoreCamera()
    I.UI.setMode(NATIVE)
    hostOwned=false
    if pauseOwned then core.sendGlobalEvent('Unpause',TAG);pauseOwned=false end
    phase='native'
end
local function ensureLayer()
    if not ui.layers or not ui.layers.indexOf then return false end
    local index=ui.layers.indexOf(LAYER)
    if index then
        local blocker,pointer=ui.layers.indexOf('InputBlocker'),ui.layers.indexOf('Pointer')
        return blocker and pointer and index>blocker and index<pointer
    end
    if ui.layers.indexOf('InputBlocker') and ui.layers.indexOf('Pointer') then
        ui.layers.insertBefore('Pointer',LAYER,{interactive=true})
    end
    return false
end
local function viewport()
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf(LAYER)
    local layer=index and ui.layers[index]
    return layer and layer.size or ui.screenSize()
end
local function geometry(screen)
    local gap=tonumber(cfg.columnGap) or 24
    local groupWidth=math.min(tonumber(cfg.sceneWidth) or 1040,screen.x-32)
    local groupHeight=math.min(tonumber(cfg.sceneHeight) or 900,screen.y-32)
    local paneWidth=math.min(tonumber(cfg.detailsWidth) or 480,math.floor((groupWidth-gap)*.49))
    local bodyWidth=groupWidth-paneWidth-gap
    local compact=bodyWidth<360
    local footerHeight=compact and (tonumber(cfg.compactFooterHeight) or 148)
        or (tonumber(cfg.footerHeight) or 112)
    local bodyHeight=groupHeight-footerHeight-16
    local x,y=(screen.x-groupWidth)/2,(screen.y-groupHeight)/2
    local paneHeight=math.min(tonumber(cfg.detailsHeight) or 620,groupHeight)
    return {body={x=x,y=y,w=bodyWidth,h=bodyHeight},
        details={x=x+bodyWidth+gap,y=y+math.max(0,(bodyHeight-paneHeight)/2),w=paneWidth,h=paneHeight},
        footer={x=x,y=y+groupHeight-footerHeight,w=bodyWidth,h=footerHeight},compact=compact}
end
local function frameCharacter(screen)
    if not cameraOwned then cameraLease(true);cameraOwned=true end
    local record=types.NPC.record(self)
    local key=record.race..':'..tostring(record.isMale)
    if boundsKey~=key then
        -- Physics dimensions do not include hair, gear or a transient animation.
        standingBounds=types.Actor.getPathfindingAgentBounds(self).halfExtents
        boundsKey=key
    end
    local now=core.getRealTime()
    local elapsed=math.max(0,now-(lastCameraTime or now));lastCameraTime=now
    local options={}
    for k,value in pairs(cfg)do options[k]=value end
    options.eyeHeightFraction=cfg.eyeHeightFraction or .72
    options.frontYawDegrees=orbitYaw
    options.cropLowerFraction=previewZoom*(cfg.zoomMaxCropFraction or .75)
    options.pose=cameraPose
    options.blend=1-math.exp(-elapsed/(cfg.cameraSmoothingSeconds or .18))
    if searchedAngle then options.searchAngles={} end
    local collision=nearby.COLLISION_TYPE
    local radius=cfg.obstructionRadius or 5
    local function clearance(center,front,distance)
        local target=center+front*distance
        -- OpenMW cannot exclude an object from a sphere sweep. Keep actors
        -- out of that sweep, then use a zero-radius actor ray ignoring self.
        local worldRay=nearby.castRay(center,target,{radius=radius,
            collisionType=collision.World+collision.Door+collision.HeightMap+collision.Camera})
        local actorRay=nearby.castRay(center,target,{ignore=self,
            collisionType=collision.Actor})
        local available=distance
        for _,ray in ipairs({worldRay,actorRay})do
            if ray.hit then available=math.min(available,(ray.hitPos-center):length()-radius)end
        end
        return math.max(1,available)
    end
    local yaw=previewCamera.frame(screen,geometry(screen).body,options,clearance,standingBounds)
    if yaw then orbitYaw=yaw;searchedAngle=true end
    if I.UI and I.UI.setHudVisibility then I.UI.setHudVisibility(false) end
end
local function text(value,x,y,w,h,header)
    return {type=ui.TYPE.Text,template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={text=value,position=util.vector2(x,y),size=util.vector2(w,h),autoSize=false,
            textSize=header and 20 or 16,textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center}}
end
local function button(label,x,y,w,h,fn)
    local current=generation
    local result=text(label,x,y,w,h,true)
    result.props.textSize=15
    result.events={mouseClick=async:callback(function()
        if current==generation and element and phase=='preview' and mode()==HOST then fn() end
        return false
    end)}
    return result
end
local function cameraControls(body,hideHints)
    local height=32
    local controls={button('‹',0,body.h-height,32,height,function()orbitYaw=orbitYaw-(cfg.orbitButtonDegrees or 20)end),
        button('›',body.w-32,body.h-height,32,height,function()orbitYaw=orbitYaw+(cfg.orbitButtonDegrees or 20)end)}
    if not hideHints then
        controls[#controls+1]=text(L('ChargenRaceZoomHint'),36,body.h-height,body.w-72,height,false)
        controls[#controls].props.textSize=14
        controls[#controls+1]=text(L('ChargenRaceOrbitHint'),4,0,body.w-8,28,false)
        controls[#controls].props.textSize=14
    end
    return {type=ui.TYPE.Widget,name='racePreviewCamera',props={position=util.vector2(body.x,body.y),
        size=util.vector2(body.w,body.h),propagateEvents=false},content=ui.content(controls),events={
        mouseWheel=async:callback(function(event)
            if active() then
                previewZoom=math.max(0,math.min(1,previewZoom+(event.delta or 0)*(cfg.zoomWheelStep or .08)))
            end
            return false
        end),
        mousePress=async:callback(function(event)
            if active() and event.button==1 then dragPointer=event.position end
            return false
        end),
        mouseMove=async:callback(function(event)
            if active() and dragPointer and event.button==1 then
                orbitYaw=orbitYaw+(event.position.x-dragPointer.x)*(cfg.orbitDegreesPerPixel or .35)
                dragPointer=event.position
            else dragPointer=nil end
            return false
        end),
        mouseRelease=async:callback(function()dragPointer=nil;return false end)}}
end
local function layout(screen)
    local g=geometry(screen)
    local pane,actions=g.details,g.footer
    local function anchored(placement,box,minW,minH)
        local x=box.x/math.max(1,screen.x-box.w)
        local y=box.y/math.max(1,screen.y-box.h)
        box.w,box.h=placement.size(screen,box.w,box.h,math.min(minW,box.w),math.min(minH,box.h))
        return {defaultX=x,defaultY=y}
    end
    local paneOptions=anchored(detailsPlacement,pane,300,460)
    local footerOptions=anchored(footerPlacement,actions,360,g.compact and 148 or 112)
    local width=actions.w
    local record=types.NPC.record(self)
    local profile=presentation.get(record.race,record.isMale)
    local skills={}
    local baseline=balance.chargen.skills.base
    for _,skill in ipairs(profile and profile.skills or {}) do
        if tonumber(skill.value) and skill.value>baseline then skills[#skills+1]=skill end
    end
    local columns=#skills>8 and 2 or 1
    local rows=math.ceil(#skills/columns)
    local rowHeight=columns==2 and 24 or 26
    local innerWidth=pane.w-28
    local columnWidth=(innerWidth-(columns-1)*12)/columns
    local valueInset=tonumber(cfg.skillValueInset) or 12
    local fontSize=columns==2 and columnWidth<180 and 14 or 16
    local skillRows={}
    for index,skill in ipairs(skills) do
        local column=math.floor((index-1)/math.max(1,rows))
        local row=(index-1)%math.max(1,rows)
        -- A bounded paragraph keeps right alignment inside its own viewport;
        -- the ordinary Text widget can size itself from the rendered caption.
        local number={type=ui.TYPE.TextEdit,name='racePreviewSkillValue.'..tostring(skill.id or index),
            template=I.MWUI.templates.textParagraph,
            props={position=util.vector2(columnWidth-36-valueInset,0),size=util.vector2(36,rowHeight),
                text=tostring(skill.value),textSize=fontSize,autoSize=false,readOnly=true,
                multiline=true,wordWrap=false,textAlignH=ui.ALIGNMENT.End,textAlignV=ui.ALIGNMENT.Center}}
        skillRows[#skillRows+1]={type=ui.TYPE.Widget,name='racePreviewSkill.'..tostring(skill.id or index),
            props={position=util.vector2(column*(columnWidth+12),row*rowHeight),size=util.vector2(columnWidth,rowHeight)},
            content=ui.content({{type=ui.TYPE.TextEdit,name='racePreviewSkillName.'..tostring(skill.id or index),
                template=I.MWUI.templates.textParagraph,
                props={position=util.vector2(0,0),size=util.vector2(columnWidth-40-valueInset,rowHeight),text=tostring(skill.name),
                    textSize=fontSize,autoSize=false,readOnly=true,multiline=true,wordWrap=true,textAlignV=ui.ALIGNMENT.Center}},number})}
    end
    local skillsHeight=rows*rowHeight
    local traitsY=#skills>0 and 80+skillsHeight+12 or 48
    local detailText=profile and profile.abilityText or ''
    local detailHeading='ChargenRaceTraitsTitle'
    if profile and #(profile.attributes or {})>0 then
        local lines={}
        for _,attribute in ipairs(profile.attributes)do
            lines[#lines+1]=attribute.name..' — '..tostring(attribute.value)
        end
        detailText=table.concat(lines,'\n')..'\n\n'..L('ChargenRaceTraitsTitle')..'\n'..detailText
        detailHeading='ChargenRaceAttributesTitle'
    end
    local traitsTitle=text(L(detailHeading),14,traitsY,innerWidth,28,true)
    traitsTitle.name='racePreviewTraitsTitle';traitsTitle.props.textSize=18
    local detailContent={text(profile and profile.name or '',14,12,innerWidth,30,true),traitsTitle,{
        type=ui.TYPE.TextEdit,name='racePreviewDescription',template=I.MWUI.templates.textParagraph,
        props={position=util.vector2(14,traitsY+34),size=util.vector2(innerWidth,math.max(40,pane.h-traitsY-48)),
            text=detailText,autoSize=false,textSize=16,readOnly=true,multiline=true,wordWrap=true}}}
    if #skills>0 then
        local title=text(L('ChargenRaceSkillsTitle'),14,46,innerWidth,28,true)
        title.name='racePreviewSkillsTitle';title.props.textSize=18
        detailContent[#detailContent+1]=title
        detailContent[#detailContent+1]={type=ui.TYPE.Widget,name='racePreviewSkills',
            props={position=util.vector2(14,80),size=util.vector2(innerWidth,skillsHeight)},content=ui.content(skillRows)}
    end
    detailContent[1].name='racePreviewDetailsTitle'
    local details={type=ui.TYPE.Widget,name='racePreviewDetails',
        template=style.flatPanelTemplate{alpha=style.flatPanelAlpha(),fixed=true},
        props={position=util.vector2(pane.x,pane.y),size=util.vector2(pane.w,pane.h)},content=ui.content(detailContent)}
    local compact=width<360
    local actionY=actions.h-(compact and 80 or 44)
    local controls={text(L('ChargenRacePreviewTitle'),12,8,width-24,24,true),{
        type=ui.TYPE.TextEdit,template=I.MWUI.templates.textParagraph,
        props={position=util.vector2(12,35),size=util.vector2(width-24,actionY-40),
            text=L('ChargenRacePreviewHint'),
            textSize=14,autoSize=false,readOnly=true,multiline=true,wordWrap=true}}}
    if compact then
        controls[#controls+1]=button(L('ChargenRacePreviewEdit'),12,actionY,width-24,30,nativeEditor)
        controls[#controls+1]=button(L('ChargenRacePreviewContinue'),12,actionY+36,width-24,30,function()leave(true)end)
    else
        controls[#controls+1]=button(L('ChargenRacePreviewEdit'),12,actionY,(width-36)/2,30,nativeEditor)
        controls[#controls+1]=button(L('ChargenRacePreviewContinue'),24+(width-36)/2,actionY,(width-36)/2,30,function()leave(true)end)
    end
    controls[1].name='racePreviewActionsTitle'
    local footer={type=ui.TYPE.Widget,name='racePreviewFooter',
        template=style.flatPanelTemplate{alpha=style.flatPanelAlpha(),fixed=true},
        props={position=util.vector2(g.footer.x,g.footer.y),size=util.vector2(width,g.footer.h)},content=ui.content(controls)}
    local stop=async:callback(function()return false end)
    local root={layer=LAYER,type=ui.TYPE.Widget,name='racePreviewRoot',props={size=screen,propagateEvents=false},
        events={mousePress=stop,mouseRelease=stop,mouseClick=stop},content=ui.content({cameraControls(g.body),details,footer})}
    local function resize()
        element.layout=layout(viewport())
        element:update()
    end
    paneOptions.ownerRoot,paneOptions.resize=root,resize
    footerOptions.ownerRoot,footerOptions.resize=root,resize
    detailsPlacement.attach(details,detailContent[1],screen,paneOptions)
    footerPlacement.attach(footer,controls[1],screen,footerOptions)
    return root
end
local function showPreview()
    phase='preview'
    if not pauseOwned then core.sendGlobalEvent('Pause',TAG);pauseOwned=true end
    if not holdAcknowledged then return end
    I.UI.setMode(HOST,{windows={}});hostOwned=true
end
local function openInitialPreview()
    if phase~='idle' or complete or finished() or mode()==NATIVE then return end
    -- The owned dock source has not created a RaceDialog. Its GLOBAL offer
    -- already holds41; claim it before opening the supported empty host.
    capture();phase='preview';holdAcknowledged=false;hold(true)
end
local function onFrame()
    if complete then return end
    if finished() then
        if phase~='idle' then leave(true) end
        return
    end
    local current=mode()
    if phase~='idle' and phase~='native-class' and current=='ChargenClass' then
        -- ClassChoice is a physical native modal. Replacing only its mode leaves
        -- it alive under our input shield, so restore native ownership instead.
        -- Keep the dock lease until the player uses its real Back or class route.
        releaseHost();restoreCamera();phase='native-class';resumeNative=false
        ui.showMessage(L('ChargenRacePreviewNativeHandoff'))
        return
    end
    if phase=='idle' then
        if not readySent then
            readySent=true
            core.sendGlobalEvent('Requiem_RacePreviewReady',{})
        end
        if current~=NATIVE then return end
        capture();hold(true);phase='native'
        return
    end
    if phase=='native-class' then
        if resumeNative then
            if current=='ChargenClass' or current==NATIVE then resumeNative=false
            elseif current==nil then
                -- A current save may restore the lease without native widgets.
                -- Recreate its real hub, never the overlay that trapped input.
                I.UI.setMode('ChargenClass');resumeNative=false
                return
            end
        end
        if current==NATIVE then
            -- Only the real native Back action closes ClassChoice and returns
            -- to RaceDialog. It remains free to edit appearance again.
            phase='native';resumeNative=false
        elseif current=='ChargenName' or current=='ChargenClassPick'
            or current=='ChargenClassCreate' or current=='ChargenClassGenerate'
            or current=='ChargenBirth' or current=='ChargenReview' then
            leave(true)
        end
        return
    end
    if phase=='native' then
        if resumeNative then
            if current==NATIVE then resumeNative=false
            elseif current==nil then
                I.UI.setMode(NATIVE);resumeNative=false
            end
            return
        end
        if current==NATIVE then return end
        if current=='ChargenName' then leave(false);return end
        if holdAcknowledged and current==nil then
            showPreview()
        end
        return
    end
    if not holdAcknowledged then return end
    if current~=HOST then
        if element then destroy() end
        if cameraOwned then restoreCamera() end
        if current==nil then showPreview() end
        return
    end
    if not hostOwned then showPreview();return end
    if not ensureLayer() then return end
    local screen=viewport()
    frameCharacter(screen)
    if not element or screen.x~=screenX or screen.y~=screenY then
        destroy();screenX,screenY=screen.x,screen.y
        element=ui.create(layout(screen),{noWarnUnused=true})
    end
end
local function safeFrame()
    local ok,err=pcall(onFrame)
    if not ok then
        leave(true)
        ui.showMessage(L('ChargenApplyError')..': '..tostring(err))
    end
end
local function onLoad(data)
    releaseHost();restoreCamera();cameraLease(false)
    core.sendGlobalEvent('Unpause',TAG)
    phase='idle';complete=false;snapshot=nil;resumeNative=false;holdAcknowledged=false
    readySent=false
    requestId=nil;requestSequence=0
    if type(data)=='table' then
        phase=(data.phase=='native' or data.phase=='preview' or data.phase=='native-class') and data.phase or 'idle'
        complete=data.complete==true;snapshot=data.snapshot
        orbitYaw=tonumber(data.orbitYaw) or 0;previewZoom=math.max(0,math.min(1,tonumber(data.previewZoom) or 0))
        requestId=data.requestId;requestSequence=tonumber(data.requestSequence) or 0
    end
    if phase~='idle' and not complete and not finished() then
        if snapshot then restoreCamera() end
        hold(true)
        if phase=='preview' then
            local current=mode()
            if current==HOST then I.UI.removeMode(HOST);showPreview()
            elseif current==nil then showPreview()
            else
                core.sendGlobalEvent('Pause',TAG);pauseOwned=true
            end
        elseif phase=='native' or phase=='native-class' then resumeNative=true end
    else hold(false) end
end

gameplayInput.registerMenu(TAG,function()return phase~='idle' and not complete end)
return {
    interfaceName='RequiemRacePreview',
    interface={version=1,isActive=function()return phase~='idle' and not complete end,
        isOpen=function()return phase=='preview' and element~=nil end},
    eventHandlers={Requiem_RacePreviewOpen=openInitialPreview,Requiem_RacePreviewHoldState=function(data)
        if phase=='idle' or complete or type(data)~='table' or data.requestId~=requestId then return end
        if type(data)=='table' and data.held==true then holdAcknowledged=true
        elseif type(data)=='table' and data.pending==true then holdAcknowledged=false
        else leave(true) end
    end},
    engineHandlers={onFrame=safeFrame,onLoad=onLoad,
        onSave=function()return {phase=phase,complete=complete,snapshot=snapshot,
            requestId=requestId,requestSequence=requestSequence,orbitYaw=orbitYaw,previewZoom=previewZoom}end,
        onInactive=function()leave(true)end},
}
