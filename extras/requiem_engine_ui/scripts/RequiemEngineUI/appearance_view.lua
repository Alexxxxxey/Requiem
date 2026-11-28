local async=require('openmw.async')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local util=require('openmw.util')
local picker=require('scripts.Requiem.item_picker_ui')
local style=require('scripts.Requiem.ui_style')
local windowPlacement=require('scripts.Requiem.window_placement')
local cfg=require('scripts.RequiemEngineUI.presentation_config')
local selection=require('scripts.RequiemEngineUI.appearance_selection')
local L=core.l10n('RequiemEngineUI')
local coreL=core.l10n('Requiem')
local v2=util.vector2
local M={}

function M.geometry(screen,bottomInset)
    local m,gap=cfg.margin,cfg.gap
    local width,height=screen.x-m*2,screen.y-m*2
    local wide=screen.x>=cfg.wideMinimumWidth and screen.y>=cfg.wideMinimumHeight
    local right=wide and cfg.detailsWidth or math.min(cfg.compactPanelWidth,width*cfg.compactPanelFraction)
    local left=wide and cfg.editorWidth or 0
    local bodyX=m+(wide and left+gap or 0)
    local bodyWidth=width-right-(wide and left+gap*2 or gap)
    height=math.max(1,height-(bottomInset or 0))
    return {wide=wide,compact=not wide,
        body={x=bodyX,y=m,w=bodyWidth,h=height},
        details={x=screen.x-m-right,y=m,w=right,h=height},
        editor={x=m,y=m,w=left,h=height}}
end

local function text(value,x,y,w,h,size,header)
    return {type=ui.TYPE.Text,template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={text=tostring(value or ''),position=v2(x,y),size=v2(w,h),autoSize=false,
            textSize=size or cfg.textSize,textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
            wordWrap=true,multiline=true,propagateEvents=true}}
end
local function paragraph(value,x,y,w,h,name)
    return {type=ui.TYPE.TextEdit,name=name,template=I.MWUI.templates.textParagraph,
        props={text=value,position=v2(x,y),size=v2(w,h),autoSize=false,textSize=cfg.textSize,
            readOnly=true,multiline=true,wordWrap=true,propagateEvents=true}}
end
local function click(node,fn,enabled,guard)
    node.props.propagateEvents=false
    if not enabled then node.props.textColor=picker.disabledTextColor end
    node.events={mouseClick=async:callback(function(event)
        if enabled and guard() and (not event or not event.button or event.button==1)then fn()end
        return false
    end)}
    return node
end
local function panel(name,box,content)
    return {type=ui.TYPE.Widget,name=name,template=style.flatPanelTemplate{alpha=style.flatPanelAlpha(),fixed=true},
        props={position=v2(box.x,box.y),size=v2(box.w,box.h)},content=ui.content(content)}
end

function M.build(opts)
    local state,model,view=opts.model.state,opts.model,opts.view
    local g=M.geometry(opts.screen,opts.bottomInset)
    local usable=v2(opts.screen.x,math.max(1,opts.screen.y-(opts.bottomInset or 0)))
    local p=cfg.panelPadding
    local function size(placement,box,minW,minH)
        local anchors={defaultX=box.x/math.max(1,opts.screen.x-box.w),defaultY=box.y/math.max(1,opts.screen.y-box.h)}
        box.w,box.h=placement.size(usable,box.w,box.h,math.min(minW,box.w),math.min(minH,box.h))
        return anchors
    end
    local editorBox=g.wide and g.editor or g.details
    local editorPlacement=g.wide and opts.editorPlacement or opts.detailsPlacement
    local editorOptions=size(editorPlacement,editorBox,cfg.minimumPanelWidth,cfg.minimumPanelHeight)
    local detailsOptions=g.wide and size(opts.detailsPlacement,g.details,cfg.minimumPanelWidth,cfg.minimumPanelHeight)
    local editorScale=math.min(1,editorBox.w/cfg.minimumPanelWidth,editorBox.h/cfg.minimumPanelHeight)
    local editorWidth,editorHeight=editorBox.w/editorScale,editorBox.h/editorScale
    local width=editorWidth-p*2
    local unlocked=model.canEdit()
    local function changed(fn,...)
        if not opts.guard() then return end
        fn(...);opts.invalidate()
    end
    local title=text(L('AppearanceTitle'),p,p,width,cfg.titleHeight,cfg.headingSize,true)
    title.name='appearanceTitle'
    local content={title}
    local y=p+cfg.titleHeight+cfg.sectionGap
    local showTraits=not g.wide and view.tab=='traits'
    if not g.wide then
        local tabs=picker.sectionTabs{name='appearanceTabs',width=width,height=cfg.tabHeight,
            tabs={{id='appearance',label=L('AppearanceTitle')},{id='traits',label=L('AppearanceTraits')}},
            active=view.tab or 'appearance',onSelect=function(id)changed(function()view.tab=id end)end}
        tabs.props.position=v2(p,y);content[#content+1]=tabs;y=y+cfg.tabHeight+cfg.sectionGap
    end
    local function racialText()
        local parts={}
        if opts.profile then
            local attributes={}
            for _,attribute in ipairs(opts.profile.attributes or {})do
                attributes[#attributes+1]=attribute.name..' — '..tostring(attribute.value)
            end
            if #attributes>0 then parts[#parts+1]=coreL('ChargenRaceAttributesTitle')..'\n'..table.concat(attributes,'\n')end
            local skills={}
            for _,skill in ipairs(opts.profile.skills or {})do
                if tonumber(skill.value) and skill.value>opts.baseline then
                    skills[#skills+1]=tostring(skill.name)..' — '..tostring(skill.value)
                end
            end
            if #skills>0 then parts[#parts+1]=coreL('ChargenRaceSkillsTitle')..'\n'..table.concat(skills,'\n')end
            parts[#parts+1]=opts.profile.abilityText or ''
        end
        return table.concat(parts,'\n\n')
    end
    if showTraits then
        content[#content+1]=paragraph(racialText(),p,y,width,editorHeight-y-p,'appearanceTraitsText')
    else
        local sex=picker.sectionTabs{name='appearanceSex',variant='toggle',width=width,height=cfg.controlHeight,
            tabs={{id='male',label=L('AppearanceMale')},{id='female',label=L('AppearanceFemale')}},
            active=state.draft and (state.draft.isMale and 'male' or 'female'),enabled=unlocked,
            onSelect=function(id)changed(model.choose,'isMale',id=='male')end}
        sex.props.position=v2(p,y);content[#content+1]=sex;y=y+cfg.controlHeight+cfg.sectionGap
        content[#content+1]=text(L('AppearanceRace'),p,y,width,cfg.labelHeight);y=y+cfg.labelHeight
        local reserved=cfg.sectionGap*3+(cfg.labelHeight+cfg.controlHeight)*2+cfg.statusHeight+p
        local listHeight=math.max(cfg.raceListMinimum,editorHeight-y-reserved)
        local rowHeight=math.max(cfg.raceRowMinimumHeight,math.min(cfg.raceRowHeight,listHeight/math.max(1,#state.races)))
        local visible=math.max(1,math.floor(listHeight/rowHeight+.0001))
        view.offset=math.max(0,math.min(view.offset or 0,#state.races-visible))
        local rows={}
        for index=view.offset+1,math.min(#state.races,view.offset+visible)do
            local race=state.races[index]
            local caption=text(race.name or race.id,0,0,width-cfg.scrollbarWidth-p,rowHeight,cfg.textSize)
            caption.props.textAlignH=ui.ALIGNMENT.Start
            local row=picker.selectionSlot(caption,width-cfg.scrollbarWidth,rowHeight,
                state.draft and state.draft.race==race.id,
                function()if unlocked then changed(model.choose,'race',race.id)end end)
            row.name='appearanceRace.'..race.id;row.props.position=v2(0,(index-view.offset-1)*rowHeight)
            rows[#rows+1]=row
        end
        if visible<#state.races then
        local scroll=picker.verticalScrollbar{height=listHeight,totalRows=#state.races,visibleRows=visible,offset=view.offset,
            onOffsetChanged=function(value)changed(function()view.offset=value end)end}
        scroll.props.position=v2(width-cfg.scrollbarWidth,0);rows[#rows+1]=scroll
        end
        local list=picker.area(rows,width,listHeight,{padding=0})
        list.name='appearanceRaces';list.props.position=v2(p,y)
        list.events={mouseWheel=async:callback(function(event)
            if opts.guard() then
                view.offset=math.max(0,math.min(math.max(0,#state.races-visible),view.offset-(event.delta or 0)))
                opts.invalidate()
            end
            return false
        end)}
        content[#content+1]=list;y=y+listHeight+cfg.sectionGap
        for _,field in ipairs({'head','hair'})do
            local values=field=='head' and state.options.heads or state.options.hairs
            local label=L(field=='head' and 'AppearanceHead' or 'AppearanceHair')
            content[#content+1]=text(label,p,y,width,cfg.labelHeight);y=y+cfg.labelHeight
            local side=(width-cfg.counterWidth-cfg.controlGap*2)/2
            local previous=text('<',p,y,side,cfg.controlHeight,cfg.headingSize,true)
            previous.name='appearancePrevious.'..field
            content[#content+1]=click(previous,function()changed(model.cycle,field,-1)end,unlocked and #values>1,opts.guard)
            local counter=text(L('AppearanceCounter',{current=selection.index(values,state.draft and state.draft[field])or 0,
                total=#values}),p+side+cfg.controlGap,y,cfg.counterWidth,cfg.controlHeight)
            counter.name='appearanceCounter.'..field;content[#content+1]=counter
            local next=text('>',p+side+cfg.counterWidth+cfg.controlGap*2,y,side,cfg.controlHeight,cfg.headingSize,true)
            next.name='appearanceNext.'..field
            content[#content+1]=click(next,function()changed(model.cycle,field,1)end,unlocked and #values>1,opts.guard)
            y=y+cfg.controlHeight+cfg.sectionGap
        end
        local status=state.status=='error' and L('AppearanceError')
            or (state.status=='pending' or state.status=='finishing' or state.status=='idle') and L('AppearancePending')or ''
        local error=state.status=='error'
        content[#content+1]=paragraph(status,p,y,width-(error and cfg.retryWidth+cfg.controlGap or 0),
            cfg.statusHeight,'appearanceStatus')
        if error then
            local retry=text(L('AppearanceRetry'),editorWidth-p-cfg.retryWidth,y,cfg.retryWidth,cfg.controlHeight)
            retry.name='appearanceRetry';content[#content+1]=click(retry,function()changed(model.retry)end,true,opts.guard)
        end
    end
    if editorScale<1 then for _,node in ipairs(content)do windowPlacement.fitSmallLayout(node,editorScale)end end
    local editor=panel('appearanceEditor',editorBox,content)
    local children={opts.cameraControls(g.body,true),editor}
    local details,detailsTitle
    if g.wide then
        detailsTitle=text(opts.profile and opts.profile.name or L('AppearanceTraits'),p,p,g.details.w-p*2,cfg.titleHeight,cfg.headingSize,true)
        details=panel('racePreviewDetails',g.details,{detailsTitle,
            paragraph(racialText(),p,p+cfg.titleHeight+cfg.sectionGap,g.details.w-p*2,
                g.details.h-cfg.titleHeight-cfg.sectionGap-p*2,'appearanceTraitsText')})
        children[#children+1]=details
    end
    local stop=async:callback(function()return false end)
    local root={layer=opts.layer,type=ui.TYPE.Widget,name='racePreviewRoot',props={size=opts.screen,propagateEvents=false},
        events={mousePress=stop,mouseRelease=stop,mouseClick=stop},content=ui.content(children)}
    for _,entry in ipairs({{editorPlacement,editor,title,editorOptions}})do
        entry[4].ownerRoot=root;entry[4].resize=opts.resize
        entry[1].attach(entry[2],entry[3],usable,entry[4])
    end
    if details then
        detailsOptions.ownerRoot=root;detailsOptions.resize=opts.resize
        opts.detailsPlacement.attach(details,detailsTitle,usable,detailsOptions)
    end
    return root
end

return M
