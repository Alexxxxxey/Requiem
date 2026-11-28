-- Exercise the actual event renderer, including optional HUD transitions.
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end
local function find(layout, name)
    if layout.name == name then return layout end
    for _, child in ipairs(layout.content or {}) do
        local result = find(child, name)
        if result then return result end
    end
end
local latest, created, destroyed, updated = nil, 0, 0, 0
local paused, mode, hudVisible, optionalStyle = false, nil, true, nil
local interfaces = {UI={
    isHudVisible=function() return hudVisible end,
    getMode=function() return mode end,
},
    RequiemHUD={getCenterStyle=function() return optionalStyle end}}
local ui = {
    TYPE={Container='Container', Image='Image', Text='Text'}, ALIGNMENT={Center='Center'},
    texture=function(spec) return spec.path end, content=function(children) return children end,
    create=function(layout)
        created = created + 1
        local element = {layout=copy(layout)}
        function element:update() updated = updated + 1 end
        function element:destroy() destroyed = destroyed + 1 end
        latest = element
        return element
    end,
}
local util = {
    vector2=function(x, y) return {x=x, y=y} end,
    color={rgb=function(r,g,b) return {r=r,g=g,b=b} end, hex=function(value) return value end},
}
local cfg = {enabled=true, segmentCount=17, activeAlpha=.95, inactiveAlpha=.22}
local modules = {
    ['openmw.core']={isWorldPaused=function() return paused end},
    ['openmw.ui']=ui, ['openmw.util']=util, ['openmw.interfaces']=interfaces,
    ['scripts.Requiem.balance_config']={reflectChannel={wardMeterHud=cfg}},
    ['scripts.Requiem.debug_log']={print=function() end, enabled=function() return false end},
}
local environment = setmetatable({require=function(name) return assert(modules[name],name) end}, {__index=_G})
local chunk = assert(loadfile('scripts/Requiem/ward_power_hud.lua'));setfenv(chunk,environment)
local renderer = chunk()
local function frame() renderer.engineHandlers.onFrame() end
local function state(provider,current,maximum,normalized,active)
    renderer.eventHandlers.RequiemWardPowerHudState{
        active=active~=false,provider=provider,current=current,maxPower=maximum,normalized=normalized,
    }
end
local function props(name) return assert(find(latest.layout,name),name).props end
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' / '..tostring(b)) end

frame()
assert(not latest.layout.props.visible and created==1 and not find(latest.layout,'wardPower'))
state('reflect',75,100,.75);frame()
assert(latest.layout.props.visible and find(latest.layout,'segment17') and not find(latest.layout,'segment18'))
near(props('segment13').alpha,.95);near(props('segment14').alpha,.22)
local unchanged = updated;frame();assert(updated==unchanged)

optionalStyle = {ward={width=144,height=94,segmentCount=32,
    track='textures/Requiem/hud/ward_track.png',segmentPrefix='textures/Requiem/hud/ward_segment_',
    color='d8b979',trackAlpha=.25,fillAlpha=.95}}
frame()
assert(created==2 and destroyed==1 and latest.layout.props.visible)
assert(latest.layout.props.size.x==144 and latest.layout.props.size.y==94)
assert(props('wardTrack').resource=='textures/Requiem/hud/ward_track.png')
assert(props('segment32').resource=='textures/Requiem/hud/ward_segment_32.png')
assert(props('segment1').size.x==144 and props('segment1').size.y==94)
assert(not find(latest.layout,'wardPower'),'The arc must have no numeric power caption')
near(props('segment24').alpha,.95);near(props('segment25').alpha,0)
unchanged=updated;frame();assert(updated==unchanged)
state('ward',51,100,.51);frame()
assert(not find(latest.layout,'wardPower'))
near(props('segment16').alpha,.95);near(props('segment17').alpha,.95*.32)

-- Spell, worn shield/glove and activated enchanted staff states share a renderer.
for _,provider in ipairs({'ward','ward2','reflect','warlockBlock','spellbreakerBlock','wraithguardBlock','hasedoki','chrysamere','bitterMercy'}) do
    state(provider,40,80,.5);frame()
    assert(not find(latest.layout,'wardPower') and latest.layout.props.visible,provider)
    near(props('segment16').alpha,.95);near(props('segment17').alpha,0)
end
unchanged=updated
state('spellbreakerBlock',40.5,81,.5);frame()
assert(updated==unchanged,'Equal charge fractions must not repaint a text-free meter')
state('wraithguardBlock',0,81,0);frame()
assert(not find(latest.layout,'wardPower'))
for index=1,32 do near(props('segment'..index).alpha,0) end
state('hasedoki',81,81,1);frame()
for index=1,32 do near(props('segment'..index).alpha,.95) end

mode='Inventory';frame();assert(not latest.layout.props.visible)
mode=nil;paused=true;frame();assert(not latest.layout.props.visible)
paused=false;hudVisible=false;frame();assert(not latest.layout.props.visible)
hudVisible=true;frame();assert(latest.layout.props.visible)
cfg.enabled=false;frame();assert(not latest.layout.props.visible)
cfg.enabled=true
state('hasedoki',0,81,0,false);frame();assert(not latest.layout.props.visible)
state('reflect',30,100,.3);frame();assert(latest.layout.props.visible)

-- A live opt-out restores core presentation without losing authoritative state.
optionalStyle=nil;frame()
assert(created==3 and destroyed==2 and latest.layout.props.visible and not find(latest.layout,'wardPower'))
assert(find(latest.layout,'segment17') and not find(latest.layout,'segment18'))
interfaces.RequiemHUD.getCenterStyle=function() error('temporarily unavailable optional owner') end
frame();assert(latest.layout.props.visible and created==3)
interfaces.RequiemHUD=nil;frame();assert(latest.layout.props.visible and created==3)
renderer.engineHandlers.onLoad();frame()
assert(not latest.layout.props.visible,'No charge survives load before a fresh global-owner update')
renderer.eventHandlers.RequiemWardPowerHudState(nil);frame();assert(not latest.layout.props.visible)
renderer.engineHandlers.onInactive();frame();assert(not latest.layout.props.visible)
print('PASS ward HUD: shared spell/item state, smooth arc without numbers, live style toggle, visibility and lifecycle')
