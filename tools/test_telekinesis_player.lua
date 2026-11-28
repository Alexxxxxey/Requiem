-- Actual player module: acquisition diagnostics, unchanged HOLD/upkeep and cleanup.
local balance = require('scripts.Requiem.balance_config')
local V = {}
V.__index = V
local function vec(x, y, z) return setmetatable({x=x, y=y, z=z}, V) end
function V:length() return math.sqrt(self.x^2 + self.y^2 + self.z^2) end
function V:normalize() return self * (1 / self:length()) end
function V.__add(a,b) return vec(a.x+b.x, a.y+b.y, a.z+b.z) end
function V.__sub(a,b) return vec(a.x-b.x, a.y-b.y, a.z-b.z) end
function V.__mul(a,b) return vec(a.x*b, a.y*b, a.z*b) end
local kinds = {'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous',
    'Book','Apparatus','Lockpick','Probe','Repair','Light'}
local function loadModule(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, setmetatable({}, {__index=_G}))
    return chunk()
end
local function fixture()
    local f = {logs={}, messages={}, animationStarts={}, animationStops={}, pulls={},
        releases={}, globalEvents={}, rayCalls=0, costCalls=0, phase='windup', rate=10,
        renderedEye=vec(0,0,60), renderedForward=vec(0,1,0), legacyCalls=0, mode='FirstPerson'}
    local cfg = {}
    for k,v in pairs(balance.telekinesis) do cfg[k]=v end
    cfg.debugLogging = true
    local cell = {}
    local player = {position=vec(0,0,0), cell=cell,
        rotation={getYaw=function() return 0 end}}
    player.object = player
    local stat = {current=100}
    local types = {Actor={stats={dynamic={magicka=function(actor)
        assert(actor == player); return stat
    end}}}}
    for _,name in ipairs(kinds) do
        local kind = name
        types[kind] = setmetatable({records={}}, {__tostring=function() return kind end})
        types[kind].objectIsInstance = function(obj) return obj.kind == kind end
    end
    local item = {position=vec(0,500,0), cell=cell, valid=true, kind='Weapon',
        recordId='test_weapon', type=types.Weapon}
    function item:isValid() return self.valid end
    function item:sendEvent(name,data)
        if f.eventError then error('pull event refused') end
        assert(data.culprit == player)
        if name == 'RequiemTelekinesisPull' then f.pulls[#f.pulls+1]=data
        else assert(name == 'RequiemTelekinesisRelease'); f.releases[#f.releases+1]=data end
    end
    types.Weapon.records[item.recordId] = {name='Test Weapon'}
    f.result = {hit=true, hitObject=item, hitPos=item.position}
    local camera = {
        getPosition=function()
            f.legacyCalls=f.legacyCalls+1
            return f.legacyEye or vec(0,0,60)
        end,
        viewportToWorldVector=function()
            f.legacyCalls=f.legacyCalls+1
            return f.legacyDirection or vec(0,1,0)
        end,
        MODE={FirstPerson='FirstPerson', ThirdPerson='ThirdPerson'},
        getMode=function() return f.mode end,
        getViewTransform=function()
            if f.viewError then error('view transform unavailable in this handler') end
            return {inverse=function()
                if f.viewNil then return nil end
                return setmetatable({}, {__mul=function(_,point)
                    if point.z == 0 then
                        assert(point.x == 0 and point.y == 0)
                        if f.positionError then error('position unavailable in this handler') end
                        if f.positionNil then return nil end
                        return f.renderedEye
                    end
                    assert(point.x == 0 and point.y == 0 and point.z == -1)
                    if f.directionError then error('direction unavailable in this handler') end
                    if f.directionNil then
                        return setmetatable({}, {__sub=function()
                            return {normalize=function() return nil end}
                        end})
                    end
                    return f.renderedEye + f.renderedForward
                end})
            end}
        end,
    }
    local I = {RequiemChannelAnimation={
        start=function(profile, duration, prepared)
            assert(profile == 'telekinesis' and duration == nil)
            f.animationStarts[#f.animationStarts+1] = prepared
            return true
        end,
        stop=function(reason, finish)
            f.animationStops[#f.animationStops+1] = {reason=reason, finish=finish}
            return true
        end,
        getPhase=function() return f.phase end,
    }}
    package.loaded['scripts.Requiem.balance_config'] = {telekinesis=cfg,magic=balance.magic}
    package.loaded['scripts.Requiem.magic_cost_rules'] = {getChannelCost=function(id,fallback)
        assert(id == cfg.spellId and fallback == cfg.magickaPerSecond)
        f.costCalls=f.costCalls+1; return f.rate
    end}
    package.loaded['scripts.Requiem.debug_log'] = {
        enabled=function() return true end,
        print=function(message) f.logs[#f.logs+1]=message end,
    }
    package.loaded['openmw.camera'] = camera
    package.loaded['openmw.self'] = player
    package.loaded['openmw.types'] = types
    package.loaded['openmw.interfaces'] = I
    package.loaded['openmw.util'] = {vector2=function(x,y)
        assert(x == .5 and y == .5); return {x=x,y=y}
    end, vector3=vec}
    package.loaded['openmw.ui'] = {showMessage=function(message)
        f.messages[#f.messages+1]=message
    end}
    package.loaded['openmw.core'] = {
        isWorldPaused=function() return f.paused == true end,
        l10n=function() return function(key) return key end end,
        sendGlobalEvent=function(name,data) f.globalEvents[#f.globalEvents+1]={name,data} end,
    }
    package.loaded['openmw.nearby'] = {
        castRenderingRay=function(from,to,options)
            f.rayCalls=f.rayCalls+1
            assert(options.ignore == player)
            assert((from-f.renderedEye):length() < 1e-6)
            assert(((to-from):normalize()-f.renderedForward:normalize()):length() < 1e-6)
            assert(math.abs((to-from):length()-cfg.maxGrabDistance) < 1e-6)
            if f.rayError then error('rendering ray prohibited') end
            return f.result
        end,
        castRay=function() return {hit=false} end,
    }
    f.module = loadModule('scripts/Requiem/telekinesis_player.lua')
    f.interface = f.module.interface
    f.handlers = f.module.engineHandlers
    f.handlers.onInit()
    f.player, f.item, f.stat, f.cfg, f.I = player, item, stat, cfg, I
    return f
end
local function failed(change, expected)
    local f = fixture()
    change(f)
    assert(f.interface.setExternalActive(true, 'channel-prepared') == false)
    assert(not f.interface.isActive() and not f.interface.isEngaged())
    assert(f.interface.getTarget() == nil and f.stat.current == 100)
    assert(f.costCalls == 0 and #f.pulls == 0 and #f.animationStarts == 0)
    assert(f.messages[1] == 'PhysicsTelekinesisNoTargetMessage')
    assert(f.logs[#f.logs]:find('START FAILED | reason='..expected, 1, true), f.logs[#f.logs])
    return f
end
failed(function(f) f.viewError=true end, 'camera-view-transform-error | error=')
failed(function(f) f.viewNil=true end, 'camera-view-transform-unavailable')
failed(function(f) f.positionError=true end, 'camera-position-error | error=')
failed(function(f) f.positionNil=true end, 'camera-position-unavailable')
failed(function(f) f.directionError=true end, 'camera-direction-error | error=')
failed(function(f) f.directionNil=true end, 'camera-direction-unavailable')
failed(function(f) f.rayError=true end, 'rendering-ray-error | error=')
failed(function(f) f.result=nil end, 'rendering-ray-unavailable')
failed(function(f) f.result={hit=false} end, 'rendering-ray-miss | range=1800.0')
failed(function(f) f.result={hit=true, hitPos=vec(0,250,60)} end,
    'rendering-ray-unmapped-hit | hitDistance=250.0 | range=1800.0')
failed(function(f) f.item.valid=false end, 'target-invalid | record=test_weapon | type=Weapon')
failed(function(f)
    f.item.kind='Light'; f.item.type='Light'
    f.item.recordId=balance.magic.alteration.spells.requiem_alt_light.orb.recordId
end, 'target-nonportable | record=requiem_alt_light_wisp | type=Light')
failed(function(f)
    f.item.kind='Container'; f.item.recordId='test_chest'; f.item.type='Container'
end, 'target-nonportable | record=test_chest | type=Container')
for _,kind in ipairs(kinds) do
    local f = fixture()
    f.item.kind=kind
    assert(f.interface.setExternalActive(true, 'channel-prepared'))
    assert(f.interface.getTarget() == f.item and f.stat.current == 100)
    assert(f.animationStarts[1] == true)
    f.interface.setExternalActive(false, 'test-release')
end
local poor = fixture()
poor.stat.current=0
assert(not poor.interface.setExternalActive(true))
assert(poor.rayCalls == 0 and poor.costCalls == 0 and poor.stat.current == 0)
assert(poor.messages[1] == 'PhysicsTelekinesisNoMagickaMessage')
-- The OpenMW legacy helper combines a rendered-view point with a separately
-- tracked eye. Reproduce that mismatch while requiring the actual acquisition
-- and paid hold position to follow the rendered centre ray in every view.
for _,mode in ipairs({'FirstPerson','ThirdPerson'}) do
    local aimed=fixture()
    aimed.mode=mode
    aimed.renderedEye=vec(20,-30,80)
    aimed.renderedForward=vec(1,2,-1):normalize()
    aimed.legacyEye=vec(-10,-30,100)
    aimed.legacyDirection=(aimed.renderedEye+aimed.renderedForward-aimed.legacyEye):normalize()
    assert((aimed.legacyDirection-aimed.renderedForward):length() > .1)
    assert(aimed.interface.setExternalActive(true, 'channel-prepared'))
    aimed.phase='hold'; aimed.handlers.onFrame(.25)
    local expected=aimed.renderedEye + aimed.renderedForward*aimed.cfg.holdDistance
        + vec(0,0,aimed.cfg.holdVerticalOffset)
    assert((aimed.pulls[1].targetPosition-expected):length() < 1e-6)
    assert(aimed.legacyCalls == 0 and aimed.stat.current == 97.5)
end
local f = fixture()
assert(f.interface.setExternalActive(true, 'channel-prepared'))
assert(f.interface.setExternalActive(true, 'duplicate'))
assert(f.rayCalls == 1 and #f.animationStarts == 1)
f.handlers.onFrame(.2)
assert(not f.interface.isEngaged() and f.stat.current == 100 and #f.pulls == 0)
f.phase='hold'
f.handlers.onFrame(.25)
assert(f.interface.isEngaged() and f.stat.current == 97.5 and #f.pulls == 1)
local pull = f.pulls[1]
assert(pull.targetPosition.y == f.cfg.holdDistance)
assert(pull.targetPosition.z == 60 + f.cfg.holdVerticalOffset)
assert(pull.dt == .25 and pull.followGain == f.cfg.followGain)
-- Feed the actual item-local bridge the unchanged paid HOLD request.
local impulses = {}
f.I.LuaPhysics = {physicsObject={velocity=vec(0,0,0), mass=2,
    applyImpulse=function(_, impulse, culprit)
        assert(culprit == f.player and impulse:length() > 0)
        impulses[#impulses+1]=impulse
    end}}
package.loaded['openmw.self'] = f.item
local bridge = loadModule('scripts/Requiem/telekinesis_item.lua')
bridge.eventHandlers.RequiemTelekinesisPull(pull)
assert(#impulses == 1)
f.paused=true; f.handlers.onFrame(2)
assert(f.stat.current == 97.5 and #f.pulls == 1)
f.paused=false; f.interface.setExternalActive(false, 'button-up')
assert(not f.interface.isActive() and f.interface.getTarget() == nil)
assert(#f.releases == 1 and f.releases[1].reason == 'button-up')
assert(f.animationStops[1].finish == true)
f.handlers.onFrame(1)
assert(f.stat.current == 97.5 and #f.pulls == 1)
local function cleanup(change, reason)
    local c=fixture(); assert(c.interface.setExternalActive(true))
    c.phase='hold'; change(c); c.handlers.onFrame(.25)
    assert(not c.interface.isActive() and c.interface.getTarget() == nil)
    assert(c.animationStops[#c.animationStops].reason == reason)
    return c
end
cleanup(function(c) c.item.cell=nil end, 'target-invalid')
cleanup(function(c) c.item.position=vec(0,c.cfg.breakDistance+1,0) end, 'target-too-far')
local missing = cleanup(function(c) c.rate=nil end, 'missing-cost')
assert(missing.stat.current == 100 and #missing.pulls == 0)
local empty = cleanup(function(c) c.stat.current=1 end, 'no-magicka')
assert(empty.stat.current == 1 and #empty.pulls == 0)
cleanup(function(c) c.positionError=true end, 'camera-unavailable')
cleanup(function(c) c.eventError=true end, 'event-error')
local inactive=fixture(); assert(inactive.interface.setExternalActive(true))
inactive.handlers.onInactive()
assert(not inactive.interface.isActive() and inactive.releases[1].reason == 'inactive')
local loaded=fixture(); assert(loaded.interface.setExternalActive(true))
loaded.phase='hold'; loaded.handlers.onFrame(.1)
local spent=loaded.stat.current
loaded.handlers.onLoad({})
assert(not loaded.interface.isActive() and not loaded.interface.isEngaged())
assert(loaded.interface.getTarget() == nil and loaded.animationStops[1].finish == false)
loaded.handlers.onFrame(1)
assert(loaded.stat.current == spent and #loaded.pulls == 1)
assert(loaded.interface.setExternalActive(true, 'channel-prepared'))
loaded.handlers.onFrame(.1)
assert(loaded.pulls[2].token ~= loaded.pulls[1].token)
package.loaded['scripts.Requiem.balance_config']=balance
io.write('PASS: actual Telekinesis rendered-view acquisition/hold with legacy-origin mismatch in FP/TP; failure diagnostics; all portable types; rejected starts cost nothing; paid HOLD/physics API; pause/release/failure/current-load cleanup\n')
