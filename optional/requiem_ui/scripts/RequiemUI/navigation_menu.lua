---@omw-context player
-- Four explicit directions; the destination window keeps its existing owner.
local async=require('openmw.async')
local I=require('openmw.interfaces')
local input=require('openmw.input')
local ui=require('openmw.ui')
local util=require('openmw.util')
local picker=require('scripts.Requiem.item_picker_ui')
local L=require('openmw.core').l10n('RequiemUI')
local M={}
local OWNER='RequiemUINavigation'
local backdrop=ui.texture{path='textures/RequiemUI/navigation_cross.png'}
local selectedColor,muted=util.color.rgb(1,.3,0),util.color.rgb(.46,.47,.47)
-- Four disjoint caption targets around an empty center.
local options={
    {id='Perks',key='NavigationPerks',x=110,y=50,w=140,h=72},
    {id='Magic',key='NavigationMagic',x=16,y=144,w=140,h=72},
    {id='Inventory',key='NavigationInventory',x=204,y=144,w=140,h=72},
    {id='Map',key='NavigationMap',x=110,y=238,w=140,h=72},
}
local keys={UpArrow='Perks',LeftArrow='Magic',RightArrow='Inventory',DownArrow='Map',
    W='Perks',A='Magic',D='Inventory',S='Map'}
local callbacks,element,ownsMode,registered,selected
local generation,width,height=0,0,0
local views={}
local rebuild
local function viewport()
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer=index and ui.layers[index]
    if layer and layer.size and layer.size.x>0 and layer.size.y>0 then return layer.size end
    return ui.screenSize()
end
local function nativeWindowVisible()
    -- Stats is still relevant for a foreign native takeover, but is not a choice.
    for _,name in ipairs({'Inventory','Magic','Map','Stats'}) do
        if I.UI.isWindowVisible(I.UI.WINDOW[name]) then return true end
    end
    return false
end
local function active(token)
    return element~=nil and ownsMode and (not token or token==generation)
        and I.UI.getMode()=='Interface' and not nativeWindowVisible() and picker.keyboardAllowed(OWNER)
end
local function available(id) return callbacks and callbacks.available(id)==true end
local function choose(id) if id and active() and available(id) then callbacks.choose(id) end end
local function tint(view,id)
    if not view.enabled then view.caption.props.textColor=muted
    elseif selected==id then view.caption.props.textColor=selectedColor
    else view.caption.props.textColor=nil end -- inherit the native theme
end
local function select(id)
    if selected==id then return end
    selected=id
    for name,view in pairs(views) do tint(view,name) end
    -- Update colors in place: rebuilding on hover would invalidate the release
    -- callback already queued by the same mouse click.
    local ok,err=pcall(function() element:update() end)
    if not ok then M.close();print('[RequiemUI:Navigation] UPDATE FAILED | '..tostring(err)) end
end
local function layout()
    generation=generation+1
    local token=generation
    local size=viewport()
    width,height=size.x,size.y
    local scale=math.min(size.x/1280,size.y/900)
    local w,h=360*scale,360*scale
    local body={{type=ui.TYPE.Image,props={size=util.vector2(w,h),resource=backdrop,propagateEvents=true}}}
    views={}
    for _,option in ipairs(options) do
        local view={enabled=available(option.id)}
        view.caption={type=ui.TYPE.Text,template=I.MWUI.templates.textNormal,
            props={size=util.vector2(option.w*scale,option.h*scale),text=L(option.key),autoSize=false,
                multiline=true,wordWrap=true,textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
                textShadow=true,propagateEvents=true}}
        tint(view,option.id);views[option.id]=view
        body[#body+1]={type=ui.TYPE.Widget,name='navigation.'..option.id,
            props={position=util.vector2(option.x*scale,option.y*scale),size=util.vector2(option.w*scale,option.h*scale)},
            content=ui.content{view.caption},events={
                mouseMove=async:callback(function()
                    if active(token) then select(option.id) end
                    return false
                end),
                focusLoss=async:callback(function()
                    if active(token) and selected==option.id then select(nil) end
                    return false
                end),
                mouseRelease=async:callback(function(event)
                    if event.button==1 and active(token) then choose(option.id) end
                    return true
                end),
            }}
    end
    return {type=ui.TYPE.Widget,name='requiemUINavigation',layer='Windows',
        props={position=util.vector2((size.x-w)/2,(size.y-h)/2),size=util.vector2(w,h)},content=ui.content(body)}
end
function M.close(keepMode)
    local mode=I.UI and I.UI.getMode()
    local remove=not keepMode and ownsMode and I.UI and (mode~='Interface'
        or (not nativeWindowVisible() and (not registered or picker.keyboardAllowed(OWNER))))
    if element then element:destroy();element=nil end
    if registered then picker.unregisterKeyboardMenu(OWNER);registered=false end
    if remove then I.UI.removeMode('Interface') end
    ownsMode=false;selected=nil;views={};generation=generation+1
end
rebuild=function()
    if not element then return end
    local ok,err=pcall(function() element.layout=layout();element:update() end)
    if not ok then M.close();print('[RequiemUI:Navigation] UPDATE FAILED | '..tostring(err)) end
end
function M.configure(value)
    assert(not callbacks,'Navigation menu already configured')
    for _,key in ipairs({'available','choose','close'}) do assert(type(value[key])=='function',key) end
    callbacks=value
end
function M.isOpen() return element~=nil end
function M.show()
    if element or not callbacks or not I.UI or I.UI.getMode()~=nil then return false end
    selected=nil
    local ok,err=pcall(function()
        element=ui.create(layout(),{noWarnUnused=true})
        I.UI.addMode('Interface',{windows={}});ownsMode=true
        picker.registerKeyboardMenu(OWNER,M.isOpen,'Interface');registered=true
    end)
    if not ok then M.close();print('[RequiemUI:Navigation] OPEN FAILED | '..tostring(err));return false end
    return true
end
function M.onFrame()
    if not element then return end
    if not active() then M.close();return end
    local size=viewport()
    if size.x~=width or size.y~=height then rebuild() end
end
function M.onModeChanged()
    if element and not active() then M.close() end
end
function M.onKeyPress(event)
    if not event or not active() then return end
    if event.withCtrl or event.withAlt or event.withShift or event.withSuper then return true end
    if event.code==input.KEY.Escape then callbacks.close();return true end
    for name,id in pairs(keys) do
        if event.code==input.KEY[name] then choose(id);return true end
    end
    if picker.isSelectionConfirmKey(event) then choose(selected) end
    return true
end
return M
