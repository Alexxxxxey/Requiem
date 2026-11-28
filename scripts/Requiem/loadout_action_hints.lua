---@omw-context player
-- Screen-owned action hints reuse the in-world interaction keycaps. They stay
-- independent of the movable inventory pane and keep its action callbacks.
local async=require('openmw.async')
local core=require('openmw.core')
local input=require('openmw.input')
local storage=require('openmw.storage')
local ui=require('openmw.ui')
local util=require('openmw.util')
local common=require('scripts.Requiem.guard_common')
local context=require('scripts.Requiem.context_ui')
local picker=require('scripts.Requiem.item_picker_ui')
local R=core.l10n('Requiem')
local bindings=storage.playerSection('OMWInputBindings')
local v2=util.vector2
local M={bottomMargin=12}
local layerRequested=false
local function hintLayer(options)
    if options and options.layer then return options.layer end
    local name='RequiemActionHints'
    if ui.layers and ui.layers.indexOf and ui.layers.insertAfter then
        if ui.layers.indexOf(name) then layerRequested=false
        elseif not layerRequested then
            -- Native insertion and element creation share the ordered UI
            -- action queue; indexOf does not see the new layer until it flushes.
            ui.layers.insertAfter('Windows',name,{interactive=true})
            layerRequested=true
        end
        return name
    end
    return 'Windows'
end

local readable={Escape='Esc',NP_Enter='Enter',LeftCtrl='Ctrl',RightCtrl='Ctrl',
    LeftShift='Shift',RightShift='Shift',LeftAlt='Alt',RightAlt='Alt',Space='Space'}
function M.keyLabel(name)
    local code=input.KEY[name]
    if code and input.getKeyName then
        local ok,label=pcall(input.getKeyName,code)
        if ok and type(label)=='string' and label~='' then return label end
    end
    return readable[name] or tostring(name):gsub('_',' ')
end

local mouseNames={[1]='Left',[2]='Middle',[3]='Right',[4]='4',[5]='5'}
local controllerNames={}
for name,label in pairs({A='A',B='B',X='X',Y='Y',Back='Back',Guide='Guide',Start='Start',
    LeftStick='Left Stick',RightStick='Right Stick',LeftShoulder='LB',RightShoulder='RB',
    DPadUp='D-pad Up',DPadDown='D-pad Down',DPadLeft='D-pad Left',DPadRight='D-pad Right'}) do
    local code=input.CONTROLLER_BUTTON and input.CONTROLLER_BUTTON[name]
    if code~=nil then controllerNames[code]=label end
end
local function favoriteBinding()
    local binding=bindings:get(common.markFavoriteBindingSettingKey)
    if type(binding)=='table' or type(binding)=='userdata' then return binding end
end
function M.favoriteLabel()
    local binding=favoriteBinding()
    if binding and binding.button~=nil then
        if binding.device=='keyboard' and input.getKeyName then
            local ok,label=pcall(input.getKeyName,binding.button)
            if ok and type(label)=='string' and label~='' then return label end
        elseif binding.device=='mouse' and mouseNames[binding.button] then
            return 'Mouse '..mouseNames[binding.button]
        elseif binding.device=='controller' and controllerNames[binding.button] then
            return 'Controller '..controllerNames[binding.button]
        end
    end
    -- A missing assignment is not an F binding. Use the exact settings label.
    return R('SettingsMarkFavoriteName')
end
function M.favoriteHintLabel()
    local binding=favoriteBinding()
    if not binding or not binding.button then return false end
    -- Left-click marking belongs to the item row, not a global shortcut.
    -- Keep that action as an ordinary unframed control instead of a fake key.
    if binding.device=='mouse' and binding.button==1 then return false end
    return M.favoriteLabel()
end
function M.favoriteKeyConflict(name)
    local binding=favoriteBinding()
    local code=input.KEY[name]
    return code~=nil and binding~=nil and binding.device=='keyboard' and binding.button==code
end
local function caption(name,label,x,y,w,h,enabled,scrollable,textSize,singleRow)
    return {name=name,type=scrollable and ui.TYPE.TextEdit or ui.TYPE.Text,props={position=v2(x,y),size=v2(w,h),
        text=tostring(label or ''):gsub('#','##'),textSize=textSize or 16,autoSize=false,readOnly=scrollable and true or nil,
        multiline=not singleRow,wordWrap=not singleRow,textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
        textShadow=not scrollable and true or nil,
        textColor=enabled==false and picker.disabledTextColor or picker.selectedTextColor,
        propagateEvents=true}}
end

function M.new(options)
    local passive=options and options.passive==true or false
    local shown,revision=true,0
    local element
    local api={}
    function api.update(screen,hints)
        revision=revision+1
        local version=revision
        hints=hints or {}
        local sw,sh=math.max(1,screen.x),math.max(1,screen.y)
        local singleRow=options and options.singleRow==true
        local compact=sw<560 and not singleRow
        local count=#hints
        local margin=math.min(M.bottomMargin,math.floor(sh*.1))
        local gap=sw<560 and 6 or 16
        local available=math.max(1,sw-2*math.min(12,math.floor(sw*.06)))
        local target=sw<560 and 132 or 230
        local columns=math.max(1,math.min(count,math.floor((available+gap)/(target+gap))))
        local rows=math.max(1,math.ceil(count/columns))
        local width=math.min(available,columns*target+(columns-1)*gap)
        local cellW=math.max(1,(width-(columns-1)*gap)/columns)
        local widths,scale={},1
        if singleRow then
            local natural=gap*math.max(0,count-1)
            for index,hint in ipairs(hints)do
                widths[index]=math.max(1,tonumber(hint.width) or target)
                natural=natural+widths[index]
            end
            scale=math.min(1,available/math.max(1,natural))
            width=math.max(1,natural*scale);gap=gap*scale;columns=math.max(1,count);rows=1
        end
        local maxH=math.max(1,math.min(math.floor(sh*.45),sh-margin-2))
        local rowGap=math.min(6,math.max(0,math.floor((maxH-rows)/math.max(1,rows-1))))
        local cellH=math.max(1,math.min(56*scale,math.floor((maxH-(rows-1)*rowGap)/rows)))
        local height=count>0 and rows*cellH+(rows-1)*rowGap or 0
        local children={}
        local cursor=0
        for index,hint in ipairs(hints) do
            if singleRow then cellW=widths[index]*scale end
            local id=tostring(hint.id or index)
            local fields={}
            if hint.keyLabel==false then
                fields[1]=caption('hint.'..id..'.label',hint.label,0,0,cellW,cellH,hint.enabled,compact and not passive,16*scale,singleRow)
            else
            local key=context.keycap(hint.keyLabel or '')
            key.name='hint.'..id..'.key'
            local keyW=math.min(key.props.size.x*scale,cellW)
            local stacked=not singleRow and (keyW>cellW*.45 or cellW<100)
            local keyH=math.min(stacked and math.min(key.props.size.x>cellW and 32 or 24,
                math.max(1,cellH-18)) or 24*scale,cellH)
            key.props.size=v2(keyW,keyH)
            key.props.position=v2(stacked and (cellW-keyW)/2 or 0,stacked and 0 or (cellH-keyH)/2)
            -- A deliberately tiny GUI viewport can be shorter than the native
            -- font. Keep fixed bounds and native wrapping/scrolling rather
            -- than shrinking every key and action into unreadable text.
            local keyText=key.content and key.content[2]
            if keyText then
                if compact and not passive then
                    keyText.type=ui.TYPE.TextEdit
                    keyText.template=nil -- A TYPE.Text template cannot own a TextEdit.
                    keyText.props.textShadow=nil -- Unsupported by LuaTextEdit.
                end
                keyText.props.size=v2(keyW,keyH)
                keyText.props.autoSize=false
                keyText.props.readOnly=compact and not passive and true or nil
                keyText.props.multiline=not singleRow
                keyText.props.wordWrap=not singleRow
                if singleRow then keyText.props.textSize=16*scale end
                if hint.enabled==false then keyText.props.textColor=picker.disabledTextColor end
            end
            if hint.enabled==false and key.content and key.content[1] then key.content[1].props.alpha=.35 end
            fields[#fields+1]=key
            local labelX=stacked and 0 or math.min(cellW-1,keyW+8*scale)
            local labelY=stacked and math.min(cellH-1,keyH+2) or 0
            fields[#fields+1]=caption('hint.'..id..'.label',hint.label,labelX,labelY,
                math.max(1,cellW-labelX),math.max(1,cellH-labelY),hint.enabled,compact and not passive,16*scale,singleRow)
            end
            children[#children+1]={name='hint.'..id,type=ui.TYPE.Widget,
                props={position=v2(singleRow and cursor or ((index-1)%columns)*(cellW+gap),math.floor((index-1)/columns)*(cellH+rowGap)),
                    size=v2(cellW,cellH),propagateEvents=passive},content=ui.content(fields),events=not passive and {
                    mouseRelease=async:callback(function(event)
                        if element and shown and revision==version and hint.enabled~=false
                            and (not event or not event.button or event.button==1) and hint.run then hint.run(event) end
                        return false
                    end)} or nil}
            cursor=cursor+cellW+gap
        end
        local layout={name='RequiemLoadoutHints',layer=hintLayer(options),type=ui.TYPE.Widget,
            props={relativePosition=v2(.5,1),anchor=v2(.5,1),position=v2(0,-margin),
                size=v2(width,math.max(1,height)),visible=shown and count>0,propagateEvents=true},
            content=ui.content(children)}
        if element then element.layout=layout;element:update()
        elseif count>0 then element=ui.create(layout) end
        return height
    end
    function api.visible(value)
        shown=value~=false
        if not element then return end
        local visible=shown and #element.layout.content>0
        if element.layout.props.visible~=visible then
            element.layout.props.visible=visible
            element:update()
        end
    end
    function api.destroy()
        revision=revision+1
        if element then element:destroy();element=nil end
        shown=true
    end
    function api.element() return element end
    return api
end
-- The same strip can serve other owned menus. Their existing callbacks keep
-- transaction/permission authority; this adapter only owns menu input edges.
function M.newMenu(isActive,options)
    local surface=M.new(options)
    local actions,codes,held={},{},{}
    local revision,lastActive=0,false
    local menu={}
    local function active() return isActive==nil or isActive()==true end
    local function pressed(code) return input.isKeyPressed and input.isKeyPressed(code)==true end
    local function capture()
        for code in pairs(codes) do held[code]=pressed(code) or nil end
    end
    local function modifier(event,name,query)
        if event and event[name]~=nil then return event[name]==true end
        return input[query] and input[query]()==true or false
    end
    local modifiers={{'withCtrl','isCtrlPressed'},{'withShift','isShiftPressed'},
        {'withAlt','isAltPressed'},{'withSuper','isSuperPressed'}}
    local function matches(action,event)
        if not action.key or input.KEY[action.key]~=event.code then return false end
        for _,entry in ipairs(modifiers) do
            if modifier(event,entry[1],entry[2])~=(action[entry[1]]==true) then return false end
        end
        return true
    end
    function menu.update(screen,nextActions)
        local opening=surface.element()==nil
        revision=revision+1
        local token=revision
        local previousCodes=codes
        actions,codes=nextActions or {},{}
        local hints={}
        for i,action in ipairs(actions) do
            local code=action.key and input.KEY[action.key]
            if code then
                codes[code]=true
                if not previousCodes[code] then held[code]=pressed(code) or nil end
            end
            hints[#hints+1]={id=action.id or tostring(i),label=action.label,width=action.width,
                keyLabel=action.keyLabel or (action.key and M.keyLabel(action.key)) or false,
                enabled=action.enabled,run=function(event)
                    if token==revision and active() and action.enabled~=false and action.run then action.run(event) end
                end}
        end
        if opening then held={};capture();lastActive=active() end
        local height=surface.update(screen,hints)
        surface.visible(active())
        return math.max(0,math.min(height+M.bottomMargin+8,screen.y-48))
    end
    function menu.onKeyPress(event)
        if not event or not event.code or not active() then return false end
        for _,action in ipairs(actions) do
            if matches(action,event) then
                if not held[event.code] then
                    held[event.code]=true
                    if action.enabled~=false and action.run then action.run(event) end
                end
                return true
            end
        end
        return false
    end
    function menu.onFrame()
        local focused=active()
        surface.visible(focused)
        if not focused then capture();lastActive=false;return end
        if not lastActive then capture() end
        lastActive=true
        for code in pairs(codes) do
            if not pressed(code) then held[code]=nil
            elseif not held[code] then menu.onKeyPress{code=code} end
        end
    end
    function menu.destroy()
        revision=revision+1
        actions,codes,held={},{},{}
        lastActive=false
        surface.destroy()
    end
    menu.element=surface.element
    menu.visible=surface.visible
    return menu
end
return M
