---@omw-context player
-- Temporary floating numbers for actual Health loss/gain on nearby actors and
-- the player. First-person self numbers use a fixed visible HUD anchor.
local camera = require('openmw.camera')
local core = require('openmw.core')
local print = require('scripts.Requiem.debug_log').print
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local cfg = require('scripts.Requiem.balance_config').damageNumbers
if not cfg or cfg.enabled ~= true then return {} end
local samplerFactory=require('scripts.Requiem.health_number_sampler')

local entries = {}
local damageColor = util.color.hex(cfg.color)
local healingColor = util.color.hex(cfg.healingColor)
local diagnostics = 0
local projectionLogged = false
local sampler

local function valid(actor)
    local ok, value = pcall(function() return actor and actor:isValid() end)
    return ok and value == true
end

local function formatNumber(kind,amount)
    local text = string.format('%.2f', amount):gsub('0+$', ''):gsub('%.$', '')
    return (kind=='heal' and '+' or '-')..text
end

local function samplePlayer()
    local ok,stat=pcall(types.Actor.stats.dynamic.health,self)
    if not ok or not stat then return nil,nil end
    return tonumber(stat.current),(tonumber(stat.base) or 0)+(tonumber(stat.modifier) or 0)
end

local function headHeight(target)
    local height = cfg.fallbackHeadHeight
    local ok, box = pcall(function() return target:getBoundingBox() end)
    if ok and box and box.center and box.halfSize then
        height = box.center.z + box.halfSize.z - target.position.z
    end
    return math.max(20, math.min(500, height)) + cfg.headClearanceWorld
end

local function destroy(entry)
    if entry.element then entry.element:destroy(); entry.element=nil end
end

local function clear()
    for _,entry in ipairs(entries) do destroy(entry) end
    entries={}
end

local function reset()
    clear()
    local health,maximum=samplePlayer()
    sampler.reset(health,maximum)
end

-- OpenMW 0.51 worldToViewportVector can be in backing pixels on macOS.
-- Calibrate from the centre ray, as the existing Detect HUD does, rather than
-- assuming the projection already uses 0..1 coordinates.
local function viewportDimensions()
    local center = camera.getPosition()
        + camera.viewportToWorldVector(util.vector2(.5,.5)):normalize() * 1024
    local probe = camera.worldToViewportVector(center)
    if not probe then return nil end
    local fullX,fullY = 1,1
    if math.abs(probe.x-.5)>.20 or math.abs(probe.y-.5)>.20 then
        fullX,fullY=math.abs(probe.x)*2,math.abs(probe.y)*2
        if fullX<1e-6 or fullY<1e-6 then return nil end
    end
    if cfg.debugLogging and not projectionLogged then
        projectionLogged=true
        print(string.format('[Requiem:DamageNumbers] PROJECTION | center=%.1f,%.1f | full=%.1f,%.1f',
            probe.x,probe.y,fullX,fullY))
    end
    return fullX,fullY
end

local function onDamage(data)
    if type(data) ~= 'table' or not valid(data.target) then return end
    local kind=data.kind=='heal' and 'heal' or 'damage'
    local amount = tonumber(data.amount) or 0
    if amount < (kind=='heal' and cfg.minHealthGain or cfg.minHealthLoss) then return end
    if #entries >= cfg.maxVisible then destroy(table.remove(entries,1)) end
    local entry={target=data.target,selfTarget=data.selfTarget==true,
        kind=kind,age=0,height=headHeight(data.target),
        lastPosition=data.target.position}
    entry.element=ui.create({layer='HUD',type=ui.TYPE.Text,props={
        text=formatNumber(kind,amount),textSize=cfg.textSize,
        textColor=kind=='heal' and healingColor or damageColor,
        textShadow=true,textShadowColor=util.color.rgb(0,0,0),
        anchor=util.vector2(.5,1),visible=false,
    }},{noWarnUnused=true})
    entries[#entries+1]=entry
    if cfg.debugLogging and diagnostics<8 then
        diagnostics=diagnostics+1
        print(string.format('[Requiem:DamageNumbers] HUD_RECEIVED | target=%s | kind=%s | amount=%.2f',
            tostring(data.target.recordId),kind,amount))
    end
end

sampler=samplerFactory.new(cfg,function(kind,amount)
    onDamage({target=self.object,selfTarget=true,kind=kind,amount=amount})
end)

local function onUpdate(dt)
    if core.isWorldPaused() then return end
    local health,maximum=samplePlayer()
    sampler.update(health,maximum,dt,false)
    if #entries==0 then return end
    local firstPerson=false
    if camera.getMode and camera.MODE then
        local ok,mode=pcall(camera.getMode)
        firstPerson=ok and mode==camera.MODE.FirstPerson
    end
    local fullX,fullY
    local elapsed=math.max(0,tonumber(dt) or 0)
    for i=#entries,1,-1 do
        local entry=entries[i]
        entry.age=entry.age+elapsed
        if entry.age >= cfg.lifetimeSeconds then
            destroy(entry);table.remove(entries,i)
        else
            local screen,onScreen
            if entry.selfTarget and firstPerson then
                screen=util.vector3(entry.kind=='heal' and cfg.playerHealFirstPersonX
                    or cfg.playerDamageFirstPersonX,cfg.playerFirstPersonY,1)
                onScreen=true
            else
                if valid(entry.target) then entry.lastPosition=entry.target.position end
                -- Camera, viewport and projection mode are shared by all
                -- world-space labels in this update. Retry next frame on failure.
                if fullX==nil then
                    local ok,x,y=pcall(viewportDimensions)
                    fullX,fullY=ok and x or false,y
                end
                if fullX then
                    local point=entry.lastPosition+util.vector3(0,0,entry.height)
                    local ok,p=pcall(camera.worldToViewportVector,point)
                    if ok and p then screen=util.vector3(p.x/fullX,p.y/fullY,p.z) end
                end
                onScreen=screen and screen.z>0 and screen.x>=0 and screen.x<=1
                    and screen.y>=0 and screen.y<=1
            end
            local props=entry.element.layout.props
            if onScreen then
                props.visible=true
                props.relativePosition=util.vector2(screen.x,screen.y)
                props.position=util.vector2(0,-entry.age*cfg.risePixelsPerSecond)
                props.alpha=math.max(0,1-entry.age/cfg.lifetimeSeconds)
                entry.element:update()
            elseif props.visible then
                props.visible=false
                entry.element:update()
            end
            if cfg.debugLogging and diagnostics<12 then
                diagnostics=diagnostics+1
                print(string.format('[Requiem:DamageNumbers] HUD_FRAME | visible=%s | viewport=%s | projectionOK=%s',
                    tostring(props.visible),screen and string.format('%.3f,%.3f,%.1f',screen.x,screen.y,screen.z) or 'nil',tostring(screen~=nil)))
            end
        end
    end
end

return {eventHandlers={RequiemDamageNumberDisplay=onDamage},
    engineHandlers={onInit=reset,onUpdate=onUpdate,onLoad=reset,onInactive=reset}}
