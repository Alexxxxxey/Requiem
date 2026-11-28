-- Actual adapter against delayed AI stats and an independent reduced native
-- Hello state machine (OpenMW f4bec41444 actors.cpp:435). No movement overrides.
local adapter = require('scripts.Requiem.npc_greeting')
local cfg = require('scripts.Requiem.balance_config').stealthPrototype.nativeGreeting
assert(cfg.enabled and cfg.frontHalfAngleDegrees == 90)
local values, pending, writes = {base=30, modifier=5}, {}, 0
local stat = setmetatable({}, {
    __index=function(_, key)
        if key == 'modified' then return math.max(0, values.base + values.modifier) end
        return values[key]
    end,
    __newindex=function(_, key, value)
        assert(key == 'modifier', 'the adapter must not write base Hello or other AI stats')
        pending[key] = value; writes = writes + 1
    end,
})
local cell = {}; function cell:isInSameSpace(a) return a.cell == self end
local actor = {position={x=0,y=0,z=0},cell=cell,enabled=true,yaw=0}
actor.rotation = {getYaw=function() return actor.yaw end}
local player = {position={x=0,y=-100,z=0},cell=cell,enabled=true}
function player:isValid() return not self.invalid end
local Actor = {stats={ai={hello=function(a) assert(a==actor); return stat end}},
    isDead=function(a) return a.dead == true end}
local core = {getGMST=function(id) assert(id=='iGreetDistanceMultiplier'); return 10 end}
local gate = adapter.new(actor, Actor, core, cfg)
local function flush()
    for k,v in pairs(pending) do values[k]=v end; pending={}
end
local function tick()
    gate.update(player); flush()
end
local function at(angle, distance)
    player.position={x=math.sin(math.rad(angle))*(distance or 100),
        y=math.cos(math.rad(angle))*(distance or 100),z=0}
end
local function nativeGreetings(useGate)
    local timer, greetings = 0, 0
    for frame=1,120 do
        if useGate then tick() end
        if frame % 15 == 0 then -- native 0.25s greeting interval at 60 FPS
            local p=player.position
            if p.x*p.x+p.y*p.y <= (stat.modified*10)^2 then timer=timer+1 end
            if timer>=2 then greetings=greetings+1; break end
        end
    end
    return greetings
end
assert(nativeGreetings(false)==1, 'control reproduces a non-sneaking rear greeting')
assert(nativeGreetings(true)==0 and stat.modified==0, 'a rear approach cannot start Hello')
assert(writes==1, 'steady rear suppression must not rewrite or compound modifiers')
for _,yaw in ipairs({0, math.pi/2, -math.pi/2, math.pi}) do
    actor.yaw=yaw
    at(math.deg(yaw)+180);tick();assert(stat.modified==0)
    at(math.deg(yaw)+89);tick();assert(stat.modified==35)
    at(math.deg(yaw)+91);tick();assert(stat.modified==0)
    at(math.deg(yaw));tick();assert(stat.modified==35)
end
actor.yaw=0;at(90);tick();assert(stat.modified==0, 'side boundary cannot greet')
at(180,350);tick();assert(stat.modified==0, 'native reach is inclusive')
at(180,350.01);tick();assert(stat.modified==35, 'restore idle chatter outside native Hello range')
at(180);tick()
player.position.z=400;tick();assert(stat.modified==35, 'reach is 3D')
at(0);tick();assert(nativeGreetings(true)==1, 'front greetings still run in the native owner')

-- Restore exactly our delta, preserving base and additive foreign changes.
at(180);tick();values.base=40;values.modifier=values.modifier+7;tick()
assert(stat.modified==0 and values.base==40)
at(0);tick();assert(values.modifier==12 and stat.modified==52)
values.modifier=-10;at(180);tick();assert(stat.modified==0)
at(0);tick();assert(values.modifier==-10 and stat.modified==30)
values.base=0;values.modifier=0;at(180);local before=writes;tick()
assert(writes==before and stat.modified==0, 'authored Hello=0 stays silent')
values.base=30;values.modifier=5;tick()
local saved=gate.save();assert(saved==-35)
gate=adapter.new(actor,Actor,core,cfg);gate.recover(saved);tick()
assert(stat.modified==0 and gate.save()==-35, 'load does not double-apply the saved modifier')
at(0);tick();assert(stat.modified==35 and gate.save()==0)
at(180);tick();gate.release();flush();gate.release();flush();assert(stat.modified==35)

for _,reason in ipairs({'disabled','dead','playerDisabled','playerDead','invalid','space','missing','config'}) do
    at(180);tick();assert(stat.modified==0)
    if reason=='disabled' then actor.enabled=false
    elseif reason=='dead' then actor.dead=true
    elseif reason=='playerDisabled' then player.enabled=false
    elseif reason=='playerDead' then player.dead=true
    elseif reason=='invalid' then player.invalid=true
    elseif reason=='space' then player.cell={}
    elseif reason=='config' then cfg.enabled=false end
    if reason=='missing' then gate.update(nil);flush() else tick() end
    assert(stat.modified==35 and gate.save()==0, 'release on '..reason)
    actor.enabled=true;actor.dead=false;player.enabled=true;player.dead=false
    player.invalid=false;player.cell=cell;cfg.enabled=true
end
-- Hello cannot cancel an already running native greeting. Keep this limitation
-- explicit rather than modelling the adapter as a body/AI lock.
at(0);tick();assert(nativeGreetings(true)==1)
at(180);tick();assert(stat.modified==0)
print('PASS: rear native Hello prevention, front/range/yaw gates, delayed modifier ownership, current save/load and release; no AI/control writes')

at(0);tick()
gate.silence();flush();assert(stat.modified==0)
local asleepWrites=writes
at(180);gate.silence();flush()
assert(stat.modified==0 and writes==asleepWrites)
gate.release();flush();assert(stat.modified==35)
print('PASS: a sleeping NPC suppresses front and rear greetings without compounding Hello, then restores its original value')
