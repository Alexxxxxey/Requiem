---@omw-context player
local core=require('openmw.core')
local ui=require('openmw.ui')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local effectPresentation=require('scripts.Requiem.magic_effect_presentation')
local meterStyle=require('scripts.Requiem.resource_meter')
local v2, floor=util.vector2, math.floor
local L=core.l10n('RequiemHUD')
local directions={L('HudNorth'),L('HudEast'),L('HudSouth'),L('HudWest')}
local layer='RequiemPlayerHUD'
local white=ui.texture{path='white'}
local bronze=util.color.hex('847457')
local gold=util.color.hex('dbbd84')
local ink=util.color.hex('181512')
local paper=util.color.hex('f0e6ce')
local meters={
    fatigue={color=util.color.hex('587145'),light=util.color.hex('859866')},
    health={color=util.color.hex('902f28'),light=util.color.hex(effectPresentation.adverseColor)},
    magicka={color=util.color.hex('3d6190'),light=util.color.hex('658ab6')},
}
local elements,keys,textures={},{},{}
local M={}
local function remove(id)
    if elements[id] then elements[id]:destroy();elements[id]=nil;keys[id]=nil end
end
function M.clear()
    for id in pairs(elements) do remove(id) end
end
function M.viewport()
    if not ui.layers.indexOf(layer) then
        ui.layers.insertAfter('HUD',layer,{interactive=false})
        return
    end
    return ui.layers[ui.layers.indexOf(layer)].size
end
local function draw(id,key,x,y,w,h,children)
    local layout={name=id,type=ui.TYPE.Widget,layer=layer,
        props={position=v2(x,y),size=v2(w,h),propagateEvents=true},content=ui.content(children)}
    if elements[id] then elements[id].layout=layout;elements[id]:update()
    else elements[id]=ui.create(layout) end
    keys[id]=key
end
local function image(x,y,w,h,color,alpha,resource)
    return {type=ui.TYPE.Image,props={position=v2(x,y),size=v2(w,h),
        resource=resource or white,color=color,alpha=alpha,propagateEvents=true}}
end
local function text(caption,x,y,w,h,size)
    return {type=ui.TYPE.Text,template=I.MWUI.templates.textNormal,props={text=caption,
        position=v2(x,y),size=v2(w,h),autoSize=false,textSize=size,textColor=paper,textShadow=true,
        textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,propagateEvents=true}}
end
local function meterTop(size,h)
    return size.y-math.max(15,floor(size.y*.043))-h
end
function M.meter(size,id,visible,value,maximum,selection)
    local labelId=id..'Selection'
    if not visible then remove(id);remove(labelId);return end
    local w=meterStyle.width(size.x)
    local h=math.max(18,math.min(32,floor(size.y*.022)))
    local margin=math.max(8,floor(size.x*.022))
    local x=id=='health' and floor((size.x-w)/2) or id=='fatigue' and margin or size.x-margin-w
    local y=meterTop(size,h)
    if selection and selection~='' then
        local labelW=floor(size.x*.46)-margin
        local labelX=id=='fatigue' and x or x+w-labelW
        local labelY=y-2*h-4
        local key=table.concat({labelX,labelY,labelW,h,selection},':')
        if keys[labelId]~=key then
            local label=text(selection,0,0,labelW,2*h,math.max(14,h-5))
            label.props.textAlignH=id=='fatigue' and ui.ALIGNMENT.Start or ui.ALIGNMENT.End
            label.props.textAlignV=ui.ALIGNMENT.End
            label.props.multiline=true
            label.props.wordWrap=true
            draw(labelId,key,labelX,labelY,labelW,2*h,{label})
        end
    else
        remove(labelId)
    end
    local filled=maximum>0 and floor((w-10)*math.max(0,math.min(1,value/maximum))+.5) or 0
    local caption=('%d / %d'):format(value<0 and math.ceil(value) or floor(value),floor(maximum))
    local previous=keys[id]
    if previous and previous.x==x and previous.y==y and previous.w==w and previous.h==h
        and (previous.filled>0)==(filled>0) then
        if previous.filled==filled and previous.caption==caption then return end
        local node=elements[id]
        local children=node.layout.content
        if previous.filled~=filled then
            -- The shared skin places fill and highlight after its three frame layers.
            for index=4,5 do
                local props=children[index].props
                props.size=v2(filled,props.size.y)
            end
        end
        children[#children].props.text=caption
        previous.filled,previous.caption=filled,caption
        node:update()
        return
    end
    local key={x=x,y=y,w=w,h=h,filled=filled,caption=caption}
    local color=meters[id]
    local children=meterStyle.content{width=w,height=h,filled=filled,color=color.color,light=color.light}
    children[#children+1]=text(caption,0,0,w,h,math.max(14,h-5))
    draw(id,key,x,y,w,h,children)
end
-- Position is the projected body anchor. Keep the whole
-- plate above it and move the existing widget as the actor/camera moves.
local nearDistance,farDistance=192,1600
local function displayHealth(value)
    return value>0 and math.max(1,floor(value)) or 0
end
function M.enemy(id,point,name,current,maximum,distance,size)
    local key='enemy.'..id
    if not point then remove(key);return end
    local w=math.min(280,size.x)
    local away=math.max(0,math.min(1,(distance-nearDistance)/(farDistance-nearDistance)))
    local nearWidth=math.max(112,math.min(152,size.x*.10))
    local font=floor(16-3*away+.5)
    local caption=('%d / %d'):format(displayHealth(current),displayHealth(maximum))
    local bar=math.min(w,math.max(floor(nearWidth*(1-.45*away)+.5),#caption*font*.6+8))
    bar=math.ceil(bar)
    local barH=font+5
    local titleH=font+5
    local height=titleH+barH
    local fraction=maximum>0 and math.max(0,math.min(1,current/maximum)) or 0
    local fill=floor((bar-4)*fraction+.5)
    local x,y=floor(point.x-w/2),point.y-height-5
    local stamp=table.concat({w,bar,font,fill,name or '',caption},':')
    local position=v2(x,y)
    if keys[key]==stamp then
        local node=elements[key]
        if node.layout.props.position~=position then
            node.layout.props.position=position
            node:update()
        end
        return
    end
    local left=floor((w-bar)/2)
    local children={text(name,0,0,w,titleH,font),image(left,titleH,bar,barH,bronze,.95),
        image(left+1,titleH+1,bar-2,barH-2,ink,1)}
    if fill>0 then children[#children+1]=image(left+2,titleH+2,fill,barH-4,meters.health.color,1) end
    children[#children+1]=text(caption,0,titleH,w,barH,font)
    draw(key,stamp,x,y,w,height,children)
end
local function compassWidth(size)
    return floor(math.min(size.x*.42,math.max(200,size.x*.26)))
end
function M.compass(size,visible,yaw)
    if not visible then remove('compass');return end
    local w=compassWidth(size)
    local x,y=floor((size.x-w)/2),math.max(6,floor(size.y*.033))
    -- One tick every 15 degrees, ascending clockwise like the map.
    local step=w/8
    local offset=floor((math.deg(yaw)%360)*step/15+.5)
    local key=table.concat({x,y,w,offset},':')
    if keys.compass==key then return end
    local center=floor(w/2)
    local children={image(0,24,w,2,ink,.75),image(0,24,w,1,bronze,.88)}
    local first=math.ceil((offset-center+2)/step)
    for tick=first,first+8 do
        local px=center+floor(tick*step-offset)
        if px>=1 and px<w-1 then
            local cardinal=tick%6==0
            children[#children+1]=image(px,cardinal and 17 or 21,1,cardinal and 7 or 3,paper,.85)
            if cardinal and px>=12 and px<=w-12 then
                children[#children+1]=text(directions[(tick/6)%4+1],px-12,0,24,18,16)
            end
        end
    end
    children[#children+1]=image(center-2,23,5,3,gold,1)
    children[#children+1]=image(center,21,1,7,gold,1)
    draw('compass',key,x,y,w,29,children)
end
function M.effects(size,rows)
    if #rows==0 then remove('effects');return end
    local y=math.max(8,floor(size.y*.06))
    local meterH=math.max(18,math.min(32,floor(size.y*.022)))
    local space=math.max(32,meterTop(size,meterH)-2*meterH-8-y)
    local margin=math.max(8,floor(size.x*.025))
    local right=size.x-margin
    local availableWidth=math.max(38,right-floor((size.x+compassWidth(size))/2)-margin)
    local longest,total=0,0
    for _,row in ipairs(rows) do
        longest=math.max(longest,#row)
        total=total+#row
    end
    local pitch=math.min(51,math.max(17,math.min(floor(space/#rows),floor((availableWidth+7)/longest))))
    local side=pitch-7
    local columns=math.min(longest,floor((availableWidth+7)/pitch))
    local rowLimit=floor(space/pitch)
    local overflow=#rows>rowLimit or longest>columns
    local visibleRows=math.min(#rows,rowLimit-(overflow and 1 or 0))
    local width=math.max(overflow and 38 or 0,columns*pitch-7)
    local x=right-width
    local parts={x,y,width,pitch}
    local hidden=total
    for i=1,visibleRows do
        local row=rows[i]
        local count=math.min(#row,columns)
        parts[#parts+1]=count
        hidden=hidden-count
        for j=1,count do
            local item=row[j]
            item.fill=item.fraction and math.ceil((side-2)*item.fraction)
            parts[#parts+1]=item.key..':'..item.icon..':'..tostring(item.fill)..':'..tostring(item.harmful)
        end
    end
    parts[#parts+1]=hidden
    local key=table.concat(parts,'|')
    if keys.effects==key then return end
    local children={}
    for i=1,visibleRows do
        local row,top=rows[i],(i-1)*pitch
        for j=1,math.min(#row,columns) do
            local item=row[j]
            local left=width-side-(j-1)*pitch
            textures[item.icon]=textures[item.icon] or ui.texture{path=item.icon}
            children[#children+1]=image(left+1,top+1,side-2,side-2,item.harmful and meters.health.light or nil,1,textures[item.icon])
            if item.fill then
                children[#children+1]=image(left,top+side,side,4,ink,.95)
                children[#children+1]=image(left+1,top+side+1,item.fill,2,item.harmful and meters.health.light or gold,1)
            end
        end
    end
    if overflow then children[#children+1]=text('+'..hidden,width-38,visibleRows*pitch,38,16,12) end
    draw('effects',key,x,y,width,visibleRows*pitch+(overflow and 16 or 0),children)
end
return M
