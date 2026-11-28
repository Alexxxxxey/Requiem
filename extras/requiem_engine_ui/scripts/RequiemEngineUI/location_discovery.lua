-- First visits are presentation-only. No map markers, XP, UI mode or controls.
local core=require('openmw.core')
local ui=require('openmw.ui')
local util=require('openmw.util')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local progress=require('scripts.Requiem.chargen_progress')
local cfg=require('scripts.Requiem.balance_config').uiPresentation.locationDiscovery
local M={}
local visited={}
local lastCell,pending,active,element,lastTick,lastSize,lastError
local function location(cell)
    if not cell or not cell.isExterior or not cell.name or cell.name=='' then return end
    local key='exterior:'..tostring(cell.worldSpaceId)..':'..cell.name:lower()
    return {key=key,name=cell.displayName and cell.displayName~='' and cell.displayName or cell.name}
end
local function clearView()
    if element then element:destroy();element=nil end
    lastSize=nil
end
function M.release()
    clearView();pending,active,lastTick=nil,nil,nil
end
local function viewport()
    local index=ui.layers.indexOf('Notification')
    return index and ui.layers[index].size or ui.screenSize()
end
local function layout(size)
    local width=math.min(cfg.width,size.x-cfg.padding*2)
    local titleSize=width<cfg.compactWidth and cfg.compactTitleSize or cfg.titleSize
    local gold=util.color.rgb(.87,.74,.49)
    local function text(name,value,y,height,fontSize)
        return {type=ui.TYPE.Text,name=name,template=I.MWUI.templates.textNormal,
            props={position=util.vector2(0,y),size=util.vector2(width,height),
                text=value,textSize=fontSize,textColor=gold,textShadow=true,
                textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
                multiline=true,wordWrap=true,autoSize=false,propagateEvents=true}}
    end
    local bottom=cfg.titleHeight+cfg.gap
    return {type=ui.TYPE.Widget,layer='Notification',name='requiemLocationDiscovery',
        props={relativePosition=util.vector2(.5,cfg.relativeY),anchor=util.vector2(.5,0),
            size=util.vector2(width,bottom+1),alpha=0,propagateEvents=true},
        content=ui.content({
            text('locationName',active.name,0,cfg.titleHeight,titleSize),
            {type=ui.TYPE.Image,props={position=util.vector2((width-math.min(width,cfg.separatorWidth))/2,bottom),
                size=util.vector2(math.min(width,cfg.separatorWidth),1),alpha=cfg.separatorAlpha,
                resource=ui.texture{path='textures/Requiem/white.png'},color=gold,propagateEvents=true}},
        })}
end
local function update()
    if not cfg.enabled then M.release();return end
    local now=core.getRealTime()
    local elapsed=lastTick and math.max(0,now-lastTick) or 0
    lastTick=now
    local ready=progress.isGameplayReady()
    if self.cell~=lastCell then
        lastCell=self.cell;pending=nil
        local current=location(lastCell)
        if active and (not current or active.key~=current.key)then active=nil;clearView()end
        if current and not visited[current.key]then
            visited[current.key]=true
            if ready then pending=current end -- Intro cells count silently.
        end
    end
    if not ready or I.UI.getMode()~=nil or not I.UI.isHudVisible() or core.isWorldPaused()then
        clearView();return -- Freeze the banner during menus/pause/hidden HUD.
    end
    if pending then
        active={key=pending.key,name=pending.name,age=0};pending=nil;clearView()
    elseif active then active.age=active.age+elapsed end
    if not active then return end
    if active.age>=cfg.durationSeconds then active=nil;clearView();return end
    local size=viewport()
    if not element or lastSize.x~=size.x or lastSize.y~=size.y then
        local view=layout(size)
        if element then element.layout=view else element=ui.create(view,{noWarnUnused=true})end
        lastSize={x=size.x,y=size.y}
    end
    element.layout.props.alpha=math.max(0,math.min(1,active.age/cfg.fadeInSeconds,
        (cfg.durationSeconds-active.age)/cfg.fadeOutSeconds))
    element:update()
end
function M.update()
    local ok,err=pcall(update)
    if not ok then
        M.release()
        if err~=lastError then print('[RequiemEngineUI:Discovery] '..tostring(err));lastError=err end
    end
end
function M.save()
    local result={};for key in pairs(visited)do result[key]=true end;return result
end
function M.load(data)
    M.release();lastCell=nil;visited={};lastError=nil
    for key,value in pairs(type(data)=='table' and data or {})do
        if type(key)=='string' and value==true then visited[key]=true end
    end
end
return M
