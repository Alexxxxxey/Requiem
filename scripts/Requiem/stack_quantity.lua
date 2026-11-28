---@omw-context player
-- The picker stays in the owner's UI mode so the merchant offer and the
-- container's temporary loot model survive a quantity choice.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local picker = require('scripts.Requiem.item_picker_ui')
local style = require('scripts.Requiem.ui_style')
local placement = require('scripts.Requiem.window_placement')
local text = require('scripts.Requiem.perk_text_layout').paragraph
local L = core.l10n('RequiemLoadout')
local v2 = util.vector2

local function new()
    local q, element, confirm, held = {}, nil, nil, {}
    local hints
    local cancel, confirmationOnly
    local maximum, value, label, thumb, trackWidth

    function q.isOpen() return element ~= nil end
    function q.close()
        local onCancel=cancel
        if element then element:destroy() end
        if hints then hints.destroy() end
        element, confirm, label, thumb = nil, nil, nil, nil
        cancel,confirmationOnly=nil,nil
        if onCancel then onCancel() end
    end
    local function setValue(n)
        value = math.max(1, math.min(maximum, math.floor(n + .5)))
        label.props.text = tostring(value)..' / '..tostring(maximum)
        thumb.props.position = v2((trackWidth-thumb.props.size.x)*(value-1)/(maximum-1), 3)
        if element then element:update() end
    end
    local function accept()
        local callback, count = confirm, value
        cancel=nil
        q.close()
        callback(count)
    end
    local function captureHeld(event)
        held={}
        for _, name in ipairs({'E','Enter','NP_Enter'}) do
            local code=input.KEY[name]
            if code and (input.isKeyPressed(code) or event and event.code==code) then held[code]=true end
        end
    end
    local function actionHints(screen,owner,acceptId,acceptLabel,cancelId,cancelLabel)
        local factory=require('scripts.Requiem.loadout_action_hints')
        if not hints then hints=factory.new() end
        local height=hints.update(screen,{
            {id=acceptId,label=acceptLabel,keyLabel=factory.keyLabel('E')..' / '..factory.keyLabel('Enter'),
                run=function()if element and element==owner() then accept()end end},
            {id=cancelId,label=cancelLabel,keyLabel=factory.keyLabel('Escape')..' / '..factory.keyLabel('Backspace'),
                run=function()if element and element==owner() then q.close()end end},
        }) or 0
        return math.max(0,math.min(height+(factory.bottomMargin or 12)+8,screen.y-48))
    end
    function q.choose(action, title, event, onConfirm)
        if element or action.enabled == false then return end
        local max = action.quantity
        if type(max) ~= 'number' or max < 1 or max ~= math.floor(max) then return end
        local ctrl = event and event.withCtrl
        local shift = event and event.withShift
        if ctrl == nil then ctrl = input.isCtrlPressed() end
        if shift == nil then shift = input.isShiftPressed() end
        if max == 1 or ctrl then onConfirm(1); return end
        if shift then onConfirm(max); return end

        maximum, confirm = max, onConfirm
        captureHeld(event)
        local screen = placement.viewport()
        local owner
        local inset=actionHints(screen,function()return owner end,'stackConfirm',L('ConfirmQuantity'),'stackCancel',L('CancelAction'))
        local w, h = math.min(380,screen.x), math.min(154,screen.y-inset)
        local pad, buttonH = math.min(12,w*.04), math.min(29,h*.2)
        local body = {}
        local function caption(id, captionText, x,y,width,height,color,fontSize)
            local node = text{name=id,text=captionText,x=x,y=y,width=width,height=height,
                textSize=math.max(1,math.min(fontSize or 16,height*.75)),color=color,center=true}
            node.props.textAlignV=ui.ALIGNMENT.Center
            return node
        end
        local function button(id,captionText,x,y,width,callback)
            local node=caption(id,captionText,x,y,width,buttonH,picker.accentColor,math.min(16,w/21))
            node.props.propagateEvents=false
            -- OpenMW mouseClick has no event payload.
            node.events={mouseClick=async:callback(function()
                if owner == element and element then callback() end
                return false
            end)}
            body[#body+1]=node
        end
        body[#body+1]=caption('stackItem',title,pad,2,w-2*pad,h*.24,picker.selectedTextColor)
        body[#body+1]=caption('stackPrompt',L('Quantity'),pad,h*.24,(w-2*pad)*.5,h*.19,picker.selectedTextColor)
        label=caption('stackCount','',w*.50,h*.24,w*.50-pad,h*.19,picker.accentColor)
        body[#body+1]=label
        local endW=math.min(30,w*.1)
        trackWidth=w-2*(pad+endW)
        local trackH=math.min(24,h*.19)
        local trackY=h*.49
        local white=picker.texture('white')
        thumb={name='stackThumb',type=ui.TYPE.Image,props={size=v2(math.min(12,trackWidth),trackH-6),
            color=picker.accentColor,resource=white,propagateEvents=true}}
        local function slide(e)
            if element and owner == element and e.button == 1 and e.offset then
                local start = thumb.props.size.x/2
                setValue(1+(maximum-1)*(e.offset.x-start)/math.max(1,trackWidth-2*start))
            end
            return false
        end
        body[#body+1]={name='stackTrack',type=ui.TYPE.Widget,
            props={position=v2(pad+endW,trackY),size=v2(trackWidth,trackH),propagateEvents=false},
            content=ui.content{{type=ui.TYPE.Image,props={position=v2(0,math.floor(trackH/2)-1),
                size=v2(trackWidth,3),color=picker.disabledTextColor,resource=white,propagateEvents=true}},thumb},
            events={mousePress=async:callback(slide),mouseMove=async:callback(slide)}}
        button('stackMinus','−',pad,trackY,endW,function() setValue(value-1) end)
        button('stackPlus','+',w-pad-endW,trackY,endW,function() setValue(value+1) end)
        setValue(max)
        local box={name='stackDialog',type=ui.TYPE.Widget,template=style.flatPanelTemplate{fixed=true,alpha=.98},
            props={relativePosition=v2(.5,.5),anchor=v2(.5,.5),position=v2(0,-inset*.5),size=v2(w,h)},content=ui.content(body)}
        owner=ui.create{name='stackQuantity',layer='Windows',type=ui.TYPE.Widget,
            props={relativeSize=v2(1,1),propagateEvents=false},content=ui.content{box}}
        element=owner
        hints.visible(true)
    end
    -- Reuse the same modal input/close owner for a two-choice confirmation.
    function q.confirm(options,onConfirm,onCancel)
        if element then return false end
        confirm,cancel,confirmationOnly=onConfirm,onCancel,true
        value=nil
        captureHeld()
        local screen=placement.viewport()
        local owner
        local inset=actionHints(screen,function()return owner end,'confirmationAccept',options.confirmLabel,'confirmationCancel',options.cancelLabel)
        local w,h=math.min(440,screen.x),math.min(224,screen.y-inset)
        local pad=math.min(12,w*.04)
        local titleH=math.min(34,h*.20)
        local children={}
        local function caption(id,value,x,y,width,height,font,color)
            local node=text{name=id,text=value,x=x,y=y,width=width,height=height,
                textSize=font,color=color,center=true}
            node.props.textAlignV=ui.ALIGNMENT.Center
            return node
        end
        children[#children+1]=caption('confirmationTitle',options.title,pad,pad,w-2*pad,titleH,
            math.min(18,w/23),picker.accentColor)
        local bodyY=pad+titleH
        children[#children+1]=caption('confirmationMessage',options.message,pad,bodyY,w-2*pad,
            h-bodyY-pad,math.min(16,w/24,h/12),picker.selectedTextColor)
        local box={name='confirmationDialog',type=ui.TYPE.Widget,
            template=style.flatPanelTemplate{fixed=true,alpha=.98},
            props={relativePosition=v2(.5,.5),anchor=v2(.5,.5),position=v2(0,-inset*.5),size=v2(w,h)},content=ui.content(children)}
        owner=ui.create{name='itemConfirmation',layer='Windows',type=ui.TYPE.Widget,
            props={relativeSize=v2(1,1),propagateEvents=false},content=ui.content{box}}
        element=owner
        hints.visible(true)
        return true
    end
    function q.onKeyPress(e)
        if not element or not e or not e.code or held[e.code] then return end
        local k, code = input.KEY, e.code
        if code==k.Escape or code==k.Backspace then q.close()
        elseif code==k.E or code==k.Enter or code==k.NP_Enter then accept()
        elseif confirmationOnly then return
        elseif code==k.LeftArrow or code==k.A then
            if code==k.A then held[code]=true end
            setValue(value-1)
        elseif code==k.RightArrow or code==k.D then
            if code==k.D then held[code]=true end
            setValue(value+1)
        elseif code==k.Home then setValue(1)
        elseif code==k.End then setValue(maximum) end
    end
    function q.onMouseWheel(delta)
        if element and not confirmationOnly and delta~=0 then setValue(value+(delta>0 and 1 or -1)) end
    end
    function q.onFrame()
        if not element then return end
        if hints then hints.visible(true) end
        for code in pairs(held) do if not input.isKeyPressed(code) then held[code]=nil end end
        for _, name in ipairs({'E','Enter','NP_Enter','A','D'}) do
            local code=input.KEY[name]
            if code and not held[code] and input.isKeyPressed(code) then
                q.onKeyPress{code=code}
                held[code]=true
                if not element then return end
            end
        end
    end
    return q
end

return {new=new}
