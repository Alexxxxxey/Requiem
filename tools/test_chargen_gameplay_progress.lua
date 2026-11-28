-- Query the actual shared helper and Sprint admission; no progression writes.
local finished, ready, ownerError = false, false, false
local I = {}
local self = {}
local modules = {['openmw.interfaces']=I, ['openmw.self']=self,
    ['openmw.types']={Player={isCharGenFinished=function(actor)
        assert(actor==self);return finished
    end}}}
local env = setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
local chunk=assert(loadfile('scripts/Requiem/chargen_progress.lua'));setfenv(chunk,env)
local progress=chunk()
assert(not progress.isGameplayReady())
finished=true;assert(progress.isGameplayReady())
I.RequiemLeveling={isGameplayReady=function()
    if ownerError then error('unavailable progression owner')end
    return ready
end}
assert(not progress.isGameplayReady(),'an available owner is authoritative')
ready=true;finished=false;assert(progress.isGameplayReady(),'paper-stage commit must work before native completion')
ownerError=true;assert(not progress.isGameplayReady(),'failed owner query must fail closed')
ownerError=false
local source=assert(io.open('scripts/Requiem/movement.lua')):read('*a')
local sprintSource=assert(source:match('(local function sprintDirectionAllowed.-)\nlocal function intoxicationMovementMultipliers'))
local fatigue={current=100}
local Player={}
self.type=Player;self.controls={run=true,movement=1,sideMovement=0}
local moving,paused,movable,held=true,false,true,true
local sprintEnv=setmetatable({self=self,Player=Player,input={},chargenProgress=progress,
    core={isWorldPaused=function()return paused end},isMoving=function()return moving end,
    Actor={canMove=function()return movable end,stats={dynamic={fatigue=function()return fatigue end}}},
    cfg=require('scripts.Requiem.balance_config').movement,number=function(value,default)return tonumber(value)or default end,
    I={RequiemSprintInput={isCustomPressed=function()return held end}},common={}}, {__index=_G})
chunk=assert(loadstring(sprintSource..'\nreturn isPlayerSprintRequested'));setfenv(chunk,sprintEnv)
local sprint=chunk()
ready=false;assert(not sprint())
ready=true;assert(sprint(),'Sprint still waited for full native completion')
for _,gate in ipairs({'pause','move','canMove','sneak','walk','fatigue','held','dodge'})do
    paused=gate=='pause';moving=gate~='move';movable=gate~='canMove'
    self.controls.sneak=gate=='sneak';fatigue.current=gate=='fatigue'and 0 or 100
    self.controls.run=gate~='walk'
    held=gate~='held';sprintEnv.dodgeActive=gate=='dodge'
    assert(not sprint(),'paper-stage Sprint bypassed '..gate)
end
print('PASS: read-only authoritative gameplay readiness, native fallback, fail-closed owner and actual paper-stage Sprint with existing restrictions')
