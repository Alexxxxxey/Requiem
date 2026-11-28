-- Exercise the two shipping Lua entry points at the actual quest boundaries.
local function vec(x,y,z)
    local meta={}
    meta.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
    meta.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
    meta.__index={length=function(a)return math.sqrt(a.x^2+a.y^2+a.z^2)end}
    return setmetatable({x=x,y=y,z=z},meta)
end
local town={isExterior=true,name='Seyda Neen',isInSameSpace=function()return true end}
local pos=vec(-12592.3,-71155.977,-43.445)
local function actor()
    return {cell=town,position=pos,enabled=true,isValid=function()return true end,
        getBoundingBox=function()return {center=pos,halfSize=vec(20,20,60)}end}
end
local pc=actor()
local target=actor()
local stage,mode,blocked=20,nil,false
local screen=vec(0,0,-500)
local view=setmetatable({inverse=function()return setmetatable({}, {__mul=function()return pos end})end},
    {__mul=function()return screen end})
local vars={atstump=1,outing=1,deposited=0,observed=0}
local bridge
package.loaded['openmw.world']={players={pc},mwscript={getGlobalScript=function()return {variables=vars}end},
    getObjectByFormId=function()return target end}
package.loaded['openmw.core']={getFormId=function(_,id)assert(id==0x1f7c4);return 'fargoth ref'end,
    isWorldPaused=function()return false end,sendGlobalEvent=function(name,data)bridge[name](data)end}
pc.object=pc
package.loaded['openmw.self']=pc
package.loaded['openmw.nearby']={getObjectByFormId=function()return target end,
    castRay=function()return {hit=blocked}end}
package.loaded['openmw.camera']={getViewTransform=function()return view end,
    getFieldOfView=function()return math.pi/2 end,getViewDistance=function()return 10000 end}
package.loaded['openmw.ui']={screenSize=function()return {x=1400,y=800}end}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.types']={Actor={isDead=function()return false end},
    Player={quests=function()return {ms_lookout={stage=stage}}end}}
package.loaded['openmw.interfaces']={UI={MODE={Rest='Rest'},getMode=function()return mode end}}
bridge=dofile('scripts/Requiem/fargoth_lookout_global.lua').eventHandlers
local script=dofile('scripts/Requiem/fargoth_lookout_player.lua')
local function witness(expected)
    vars.observed=0
    script.engineHandlers.onFrame(1)
    assert(vars.observed==expected)
end
witness(1)
screen=vec(0,0,500);witness(0)
screen=vec(3000,0,-500);witness(0)
screen=vec(0,0,-500);blocked=true;witness(0);blocked=false
mode='Rest';witness(0);mode=nil
vars.atstump=0;witness(0);vars.atstump=1
vars.deposited=1;witness(0);vars.deposited=0
target.position=pos+vec(900,0,0);witness(0);target.position=pos
vars.observed=0;bridge.RequiemLookoutWitness({actor=actor(),player=pc});assert(vars.observed==0)
stage=21;town.name='Bitter Coast Region';witness(1)
town.name='Seyda Neen'
local changed=script.eventHandlers.UiModeChanged
changed({newMode='Rest'});assert(vars.waitmenu==1)
changed({oldMode='Rest'});assert(vars.waitmenu==0)
changed({newMode='Rest',arg=actor()});assert(vars.waitmenu==0)
town.isExterior=false;witness(0)
town.isExterior=true;stage=90;witness(0)
print('PASS Fargoth lookout witness, dated branches and outdoor Wait admission')
