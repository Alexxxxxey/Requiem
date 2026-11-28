---@omw-context player
-- Shared skin extracted from the player HUD's Health/Magicka/Fatigue meters.
-- Callers own the value/fraction, caption, placement, visibility and lifetime.
local ui=require('openmw.ui')
local util=require('openmw.util')
local white=ui.texture{path='white'}
local bronze=util.color.hex('847457')
local ink=util.color.hex('181512')
local M={}

function M.width(viewportWidth)
    return math.floor(math.min(viewportWidth*.24,math.max(136,viewportWidth*.175)))
end

function M.content(options)
    local w,h=options.width,options.height
    local fill=math.max(0,math.min(w-10,options.filled or 0))
    local function image(suffix,x,y,width,height,color,alpha)
        return {name=options.prefix and options.prefix..suffix or nil,type=ui.TYPE.Image,
            props={position=util.vector2(x,y),size=util.vector2(width,height),
                resource=white,color=color,alpha=alpha,propagateEvents=true}}
    end
    local children={image('Outer',0,4,w,h-8,ink,.94),
        image('Frame',2,2,w-4,h-4,bronze,.85),
        image('Track',4,3,w-8,h-6,ink,.96)}
    if fill>0 then
        children[#children+1]=image('Fill',5,5,fill,h-10,options.color,1)
        children[#children+1]=image('Highlight',5,5,fill,2,options.light,.88)
    end
    return children
end

return M
