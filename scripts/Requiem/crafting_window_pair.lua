-- A workbench and its tool chooser start side by side. The chooser follows
-- the bench until the player gives it a position of its own.
local placement = require('scripts.Requiem.window_placement')
local picker = require('scripts.Requiem.item_picker_ui')
local ui = require('openmw.ui')
local util=require('openmw.util')

local M = {}

-- The action strip can leave less than one full workbench form on a small
-- layer. Fit fixed content within its declared native bounds, as the service
-- shell does, while keeping the screen-owned action hints at their own size.
local function fitContent(node)
    for _,child in ipairs(node.content or {})do fitContent(child)end
    local p=node.props
    if node.type~=ui.TYPE.Flex or not p or p.autoSize~=false or not p.size then return end
    local axis=p.horizontal and 'x' or 'y'
    local extent=0
    for _,child in ipairs(node.content or {})do
        if not child.props or not child.props.size then return end
        extent=extent+child.props.size[axis]
    end
    extent=extent+math.max(0,#(node.content or {})-1)*(p.gap or 0)
    if extent<=p.size[axis] or extent<=0 then return end
    local scale=p.size[axis]/extent
    for _,child in ipairs(node.content or {})do placement.fitSmallLayout(child,scale)end
    if p.gap then p.gap=p.gap*scale end
end

local function relative(pixel, available)
    return available > 0 and math.max(0, math.min(1, pixel / available)) or .5
end

function M.new(key, getElement, isActive, getTools)
    local main = placement.new(key, getElement, isActive)
    local side = placement.new(key..'Tools', getTools or getElement, isActive)
    local pair = {main=main, side=side, viewport=placement.viewport}
    local hints,inset
    function pair.setActions(actions)
        if not hints then hints=require('scripts.Requiem.loadout_action_hints').newMenu(isActive) end
        inset=hints.update(placement.viewport(),actions)
        return inset
    end
    function pair.onKeyPress(event)return hints and hints.onKeyPress(event) or false end
    function pair.onFrame()if hints then hints.onFrame() end end
    for _,owner in ipairs({main,side})do
        local original=owner.size
        owner.size=function(screen,dw,dh,mw,mh,xw,xh)
            return original(screen,dw,dh,mw,mh,xw,math.min(xh or screen.y,math.max(1,screen.y-(inset or 0)-32)))
        end
    end
    local toolOptions
    local function sideAnchor(m)
        local width, height = m.mainWidth, m.height
        local screen = m.viewport
        local usable=util.vector2(screen.x,math.max(1,screen.y-(inset or 0)))
        local left, top = main.origin(usable, width, height, m.defaultX, .5)
        local sideX = m.sideX + left - m.mainX + width - m.defaultMainWidth
        local sideY = top + (height-m.sideHeight)/2
        return relative(sideX, screen.x-m.sideWidth), relative(sideY, usable.y-m.sideHeight)
    end

    function pair.defaults(screen, withTools)
        local m=picker.rightToolLayout(util.vector2(screen.x,math.max(1,screen.y-(inset or 0))),{mainWidth=706,sideWidth=360})
        m.viewport=screen
        if not withTools then
            m.mainWidth=math.min(706,screen.x-32)
            m.mainX=(screen.x-m.mainWidth)/2
        end
        m.defaultMainWidth=m.mainWidth
        m.defaultX=relative(m.mainX, screen.x-m.mainWidth)
        return m
    end

    function pair.attachMain(root, title, m, rebuild, owner)
        fitContent(root)
        return main.attach(root,title,m.viewport,{defaultX=m.defaultX,defaultY=.5,ownerRoot=owner,bottomInset=inset or 0,
            resize=rebuild, moved=function()
                local el=(getTools or getElement)()
                local chooser=el and (getTools and el.layout or el.layout.content[2])
                if chooser and toolOptions and m.sideHeight then
                    toolOptions.defaultX,toolOptions.defaultY=sideAnchor(m)
                    side.apply(chooser,m.viewport,toolOptions)
                    if getTools then el:update() end
                end
            end})
    end

    function pair.attachSide(root, title, m, rebuild, owner)
        fitContent(root)
        toolOptions={ownerRoot=owner,resize=rebuild,bottomInset=inset or 0}
        toolOptions.defaultX,toolOptions.defaultY=sideAnchor(m)
        return side.attach(root,title,m.viewport,toolOptions)
    end

    function pair.smithingMetrics(screen, withTools, base)
        local m=pair.defaults(screen,withTools)
        local defaultRows=math.min(5,math.max(1,math.floor((m.availableHeight-base-7)/61)))
        m.mainWidth,m.height=main.size(screen,m.mainWidth,base+7+61*defaultRows,math.min(360,m.mainWidth),base+68)
        m.bodyWidth=m.mainWidth-28
        m.innerWidth=m.bodyWidth-16
        m.listHeight=math.max(1,m.height-base-10)
        m.visibleRows=math.max(1,math.floor((m.listHeight+3)/61))
        if withTools then
            m.sideWidth,m.sideHeight=side.size(screen,m.sideWidth,392,230,312)
            m.hammerHeight=math.max(1,math.floor((m.sideHeight-72)/5))
        end
        return m
    end

    function pair.smithingWindows(mainPanel, title, sidePanel, sideTitle, metrics, rebuild, name)
        local panels={mainPanel,sidePanel}
        local owner={layer='Windows',type=ui.TYPE.Widget,name=name,
            props={size=metrics.viewport,propagateEvents=true},content=ui.content(panels)}
        pair.attachMain(mainPanel,title,metrics,rebuild,owner)
        if sidePanel then
            pair.attachSide(sidePanel,sideTitle,metrics,rebuild,owner)
        end
        return owner
    end

    function pair.finish()
        main.finish()
        side.finish()
        toolOptions=nil
        if hints then hints.destroy() end
    end
    return pair
end

return M
