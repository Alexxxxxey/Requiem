-- Floating Requiem windows share profile-local geometry. Positions are fractions
-- of the free space. Sizes are logical pixels, clamped to the current viewport.
local async = require('openmw.async')
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local util = require('openmw.util')
local v2 = util.vector2
local positions = storage.playerSection('RequiemWindowPositions')

local function clamp(n, low, high)
    return math.max(low, math.min(high, n))
end

local function number(n)
    if type(n) == 'number' and n == n and math.abs(n) < math.huge then return n end
end

local function savedSize(key)
    local saved = positions:getCopy(key)
    if type(saved) == 'table' then return number(saved.width), number(saved.height) end
end

local function viewport()
    local i = ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer = i and ui.layers[i]
    return layer and layer.size or ui.screenSize()
end

-- Keep a one-row layout usable when UI scaling makes the entire layer smaller
-- than the menu's minimum. Relative anchors remain fractions of their parent.
local function fitSmallLayout(node, scale)
    local props = node.props
    if props then
        for _, name in ipairs({'size', 'position'}) do
            local value = props[name]
            if value then props[name] = util.vector2(value.x * scale, value.y * scale) end
        end
        if props.textSize or node.type == ui.TYPE.Text or node.type == ui.TYPE.TextEdit then
            props.textSize = math.max(1, math.floor((props.textSize or 16) * scale + .5))
        end
        if props.gap then props.gap = props.gap * scale end
    end
    for _, child in ipairs(node.content or {}) do fitSmallLayout(child, scale) end
end

local function resizeGrip()
    local marks = {}
    for i=1,3 do
        marks[i] = {type=ui.TYPE.Image, props={position=v2(3+i*3,16-i*3),
            size=v2(2,i*3),resource=ui.texture{path='white'},color=util.color.rgb(.81,.69,.45),
            propagateEvents=true}}
    end
    return {name='resizeGrip', type=ui.TYPE.Widget, props={size=v2(18,18),relativePosition=v2(1,1),
        anchor=v2(1,1),propagateEvents=false}, content=ui.content(marks)}
end

local function new(key, getElement, isActive)
    local saved = positions:getCopy(key)
    if type(saved) ~= 'table' then saved = {} end
    local x, y = number(saved.x), number(saved.y)
    local width, height = number(saved.width), number(saved.height)
    local minW, minH, maxW, maxH
    local drag

    local function point(defaultX, defaultY)
        return clamp(x or defaultX or .5,0,1), clamp(y or defaultY or .5,0,1)
    end

    local function origin(screen,w,h,defaultX,defaultY)
        local px,py = point(defaultX,defaultY)
        return px*math.max(0,screen.x-w), py*math.max(0,screen.y-h)
    end

    local function size(screen,defaultW,defaultH,minWidth,minHeight,maxWidth,maxHeight)
        maxW = math.max(1,math.min(screen.x,maxWidth or screen.x))
        maxH = math.max(1,math.min(screen.y,maxHeight or screen.y))
        minW = clamp(minWidth or defaultW,1,maxW)
        minH = clamp(minHeight or defaultH,1,maxH)
        return clamp(width or defaultW,minW,maxW), clamp(height or defaultH,minH,maxH)
    end

    local function apply(root,screen,opts)
        opts = opts or {}
        local px,py = point(opts.defaultX, opts.defaultY)
        -- A screen-level action strip stays below this floating window.
        -- Keep normalized saved positions relative to the remaining space.
        root.props.position = v2(0,-py*(opts.bottomInset or 0))
        root.props.relativePosition = v2(px,py)
        root.props.anchor = root.props.relativePosition
    end

    local function finish()
        if drag and drag.changed then
            positions:set(key,{x=x,y=y,width=width,height=height})
        end
        drag = nil
    end

    local function attach(root,title,screen,opts)
        opts = opts or {}
        local bottomInset=opts.bottomInset or 0
        local usableHeight=math.max(1,screen.y-bottomInset)
        local w,h = root.props.size.x,root.props.size.y
        if drag and (drag.screenX~=screen.x or drag.screenY~=screen.y
            or drag.bottomInset~=bottomInset
            or (drag.mode=='move' and (drag.w~=w or drag.h~=h))) then finish() end
        apply(root,screen,opts)
        local function current()
            local el = getElement()
            return el and el.layout==(opts.ownerRoot or root) and isActive()
        end

        local function step(pointer)
            local dx,dy = pointer.x-drag.pointer.x,pointer.y-drag.pointer.y
            if drag.mode=='resize' then
                -- Keep the opposite corner stationary as the bottom right follows the mouse.
                local nw = clamp(math.floor(drag.w+dx+.5),minW,math.max(minW,math.min(maxW,screen.x-drag.left)))
                local nh = clamp(math.floor(drag.h+dy+.5),minH,math.max(minH,math.min(maxH,usableHeight-drag.top)))
                if nw==w and nh==h then return end
                width,height = nw,nh
                x = screen.x>nw and clamp(drag.left/(screen.x-nw),0,1) or drag.x
                y = usableHeight>nh and clamp(drag.top/(usableHeight-nh),0,1) or drag.y
                drag.changed=true
                opts.resize()
            else
                local roomX,roomY=screen.x-w,usableHeight-h
                local nx=roomX>0 and clamp(drag.x+dx/roomX,0,1) or drag.x
                local ny=roomY>0 and clamp(drag.y+dy/roomY,0,1) or drag.y
                local px,py=point(opts.defaultX,opts.defaultY)
                if nx==px and ny==py then return end
                x,y=nx,ny
                drag.changed=true
                apply(root,screen,opts)
                if opts.moved then opts.moved() end
                getElement():update()
            end
        end

        local function bind(widget,mode)
            widget.props.propagateEvents=false
            widget.events={
                mousePress=async:callback(function(event)
                    if event.button~=1 or not current() then return false end
                    finish()
                    local px,py=point(opts.defaultX,opts.defaultY)
                    drag={mode=mode,pointer=event.position,x=px,y=py,w=w,h=h,
                        left=px*(screen.x-w),top=py*(usableHeight-h),screenX=screen.x,screenY=screen.y,bottomInset=bottomInset}
                    return false
                end),
                mouseMove=async:callback(function(event)
                    if drag and drag.mode==mode and current() then
                        if event.button==1 then step(event.position) else finish() end
                    end
                    return false
                end),
                mouseRelease=async:callback(function(event)
                    if drag and drag.mode==mode and event.button==1 and current() then
                        step(event.position)
                        finish()
                    end
                    return false
                end),
            }
        end
        bind(title,'move')
        if opts.secondTitle then bind(opts.secondTitle,'move') end
        if opts.resize then
            local grip=resizeGrip()
            root.content:add(grip)
            bind(grip,'resize')
        end
        return root
    end
    return {size=size, origin=origin, apply=apply, attach=attach, finish=finish}
end

return {new=new,savedSize=savedSize,viewport=viewport,fitSmallLayout=fitSmallLayout}
