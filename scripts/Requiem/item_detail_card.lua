-- The selected item and projected crafting results share the same fixed header
-- and clipped, scrollable document. All coordinates are logical UI pixels.
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local typography=require('scripts.Requiem.perk_text_layout')
local v2=util.vector2
local M={}

function M.chargeBar(quote,x,y,w,h)
    local preview=require('scripts.Requiem.inventory_charge_preview')
    local fractions=preview.fractions(quote.current,quote.maximum,quote.cost or 0)
    if not fractions then return nil end
    local picker=require('scripts.Requiem.item_picker_ui')
    local inner=math.max(0,w-10)
    local children=require('scripts.Requiem.resource_meter').content{
        prefix='detailCharge',width=w,height=h,filled=inner*fractions.filled,
        color=util.color.rgb(.20,.38,.65),light=util.color.rgb(.52,.70,.92)}
    if fractions.width>0 then
        children[#children+1]={name='detailChargeCostPreview',type=ui.TYPE.Image,props={
            position=v2(5+inner*fractions.start,5),size=v2(inner*fractions.width,math.max(1,h-10)),
            resource=children[1].props.resource,color=util.color.rgb(.95,.73,.25),propagateEvents=true}}
    end
    local caption=quote.text or preview.formatCharge(fractions.current)..' / '..preview.formatCharge(fractions.maximum)
    local _,letters=caption:gsub('[^\128-\191]','')
    local text=typography.paragraph{name='detailChargeText',text=caption,x=2,y=0,width=math.max(1,w-4),height=h,
        textSize=math.min(13,math.max(9,(w-8)/math.max(1,letters*.62))),color=picker.selectedTextColor}
    text.props.textAlignH=ui.ALIGNMENT.Center
    text.props.textAlignV=ui.ALIGNMENT.Center
    text.props.propagateEvents=true
    children[#children+1]=text
    return {name='detailCharge',type=ui.TYPE.Widget,props={position=v2(x,y),size=v2(w,h),propagateEvents=true},
        content=ui.content(children)}
end

function M.document(detail,x,y,w,h,opts)
    local picker=require('scripts.Requiem.item_picker_ui')
    local barW=22
    local visible=math.max(1,math.floor(h/17))
    local columns=math.max(1,math.floor((w-barW)/9))
    local lines=0
    for line in (detail..'\n'):gmatch('(.-)\n') do
        local _,letters=line:gsub('[^\128-\191]','')
        lines=lines+math.max(1,math.ceil(letters/columns))
    end
    local steps=math.max(1,lines-visible)
    local show=lines>visible and w>2*barW and h>=24
    local doc=typography.document(opts.sections or {{text=detail}},{name='detail',width=show and w-barW or w,height=h,textSize=15,color=opts.color})
    doc.props.autoSize=true
    if opts.focus then
        doc.events={mouseMove=async:callback(function()opts.focus(true);return false end),
            focusLoss=async:callback(function()opts.focus(false);return false end)}
    end
    local viewport={name='detailViewport',type=ui.TYPE.Widget,props={position=v2(x,y),size=v2(w,h)}}
    local function position(step)
        step=math.min(step,steps)
        local fraction=step/steps
        doc.props.anchor=v2(0,fraction)
        doc.props.relativePosition=v2(0,fraction)
        local children={doc}
        if show then
            local bar=picker.verticalScrollbar{width=barW,height=h,totalRows=lines,visibleRows=visible,
                offset=step,onPointerFocus=opts.focus,onOffsetChanged=function(value)
                    if opts.scroll then opts.scroll(value)
                    else position(value);opts.update() end
                end}
            bar.name='detailScrollbar';bar.props.position=v2(w-barW,0)
            children[#children+1]=bar
        end
        viewport.content=ui.content(children)
    end
    position(opts.step or 0)
    return viewport,steps
end

function M.append(children,spec,x,y,w,h,titleH,opts)
    local picker=require('scripts.Requiem.item_picker_ui')
    local chargeY=y+h-18
    local charge=spec.charge and require('scripts.Requiem.inventory_charge_preview')
        .fractions(spec.charge.current,spec.charge.maximum,spec.charge.cost or 0)
    if charge then
        h=math.max(1,h-22)
    end
    local icon=spec.icon and picker.texture(spec.icon)
    if icon then
        local size=math.min((spec.effectIcons or spec.poisoned) and 56 or 44,h,math.floor(w*.2))
        children[#children+1]={name='detailIcon',type=ui.TYPE.Image,
            props={position=v2(x,y),size=v2(size,size),resource=icon,alpha=opts.iconAlpha or 1,propagateEvents=true}}
        local artWidth=size
        if spec.effectIcons or spec.poisoned then
            artWidth=require('scripts.Requiem.potion_icon').overlay(children,spec.effectIcons,x,y,size,picker.texture,w*.36,nil,spec.poisoned)
        end
        x=x+artWidth+6;w=w-artWidth-6
    end
    if charge then
        children[#children+1]=M.chargeBar(spec.charge,x,chargeY,math.min(260,w),18)
    end
    local font=opts.titleSize or 17
    local _,letters=spec.title:gsub('[^\128-\191]','')
    if letters*font*.58>w then titleH=math.max(titleH,math.min(h-32,font*2+6)) end
    local title=typography.paragraph{name=opts.titleName or 'selection',text=spec.title,x=x,y=y,width=w,height=titleH,
        textSize=font,color=opts.color or picker.selectedTextColor}
    title.props.textAlignV=ui.ALIGNMENT.Center
    children[#children+1]=title
    if opts.nativeDocument then
        -- These pickers delegate wheel scrolling to the native read-only text.
        local body=typography.document({{text=spec.detail}},{name=opts.nativeDocument,x=x,y=y+titleH,
            width=w,height=math.max(1,h-titleH),textSize=15})
        body.events={mouseMove=opts.onBodyMove}
        children[#children+1]=body
        return
    end
    local body,steps=M.document(spec.detail,x,y+titleH,w,math.max(1,h-titleH),opts)
    children[#children+1]=body
    return steps
end
return M
