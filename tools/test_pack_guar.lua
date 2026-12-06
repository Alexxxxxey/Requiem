-- Run the actual optional GLOBAL authority. Runtime ids and FormIds differ in OpenMW.
local root = 'optional/requiem_cities_lite/scripts/requiem_cities_lite/'
local plugin = 'Requiem_Cities_Lite.omwaddon'
local cfg = require('scripts.Requiem.balance_config').packGuar
local sim, sold, activation = 1, 0
local messages, orders, transfers, installed = {}, {}, {}, false
local road = {isExterior=true,isInSameSpace=function(self,a) return a.cell==self end}
local room = {isExterior=false}
local function point(x)
    return setmetatable({x=x},{__sub=function(a,b)
        return {length=function() return math.abs(a.x-b.x) end}
    end})
end
local p = {cell=road,position=point(0)}
function p:sendEvent(name,value) messages[name]=value end
local pack = {cell=road,position=point(0),id='0x160',enabled=true,isValid=function()return true end}
function pack:teleport(cell,pos) self.cell,self.position=cell,pos;transfers[#transfers+1]=pos end
function pack:hasScript() return installed end
function pack:addScript() installed=true end
function pack:sendEvent(name,value) orders[name]=value end
local core = {contentFiles={has=function(file)return file==plugin end},
    getGMST=function()return 192 end,getFormId=function() return 'FormId:0x160' end,getSimulationTime=function()return sim end}
local world = {players={p},getObjectByFormId=function(id)assert(id=='FormId:0x160');return pack end,
    mwscript={getGlobalVariables=function() return {rqcity_guar_sold=sold} end},getExteriorCell=function()return road end}
package.loaded['openmw.core']=core
package.loaded['openmw.types']={Creature={},Actor={isDead=function(a)return a.dead end}}
package.loaded['openmw.util']={vector3=point}
package.loaded['openmw.world']=world
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function(_,fn) activation=fn end}}
local global=dofile(root..'pack_global.lua')
local update,event=global.engineHandlers,global.eventHandlers
update.onUpdate(1)
assert(activation(pack,p)==false and messages.RqCityPackMessage=='keeper' and not installed)
sold=1
update.onUpdate(1)
assert(installed and #transfers==1 and orders.RqCityPackOrder.mode=='follow')
assert(activation(pack,p)==false and messages.RqCityPackCargo==pack)
local function call() sim=sim+cfg.whistleCooldown+1;event.RqCityPackCall{player=p} end
p.position=pack.position
call();assert(orders.RqCityPackOrder.mode=='follow' and messages.RqCityPackOwned.animal==pack)
local function command(expected)
    event.RqCityPackCommand{player=p,actor=pack,expected=expected,reach=192}
end
p.position=point(5000);command('follow');assert(orders.RqCityPackOrder.mode=='follow')
p.position=pack.position
command('follow');command('follow');assert(orders.RqCityPackOrder.mode=='wait')
command('wait');assert(orders.RqCityPackOrder.mode=='follow')
command('follow');call();assert(orders.RqCityPackOrder.mode=='follow')
command('follow');assert(messages.RqCityPackOwned.mode=='wait')
local state=update.onSave()
update.onLoad(state);update.onUpdate(1)
assert(#transfers==1 and orders.RqCityPackOrder.mode=='wait')
event.RqCityPackDanger{player=p,danger=true};call()
assert(messages.RqCityPackMessage=='danger' and orders.RqCityPackOrder.mode=='wait')
event.RqCityPackDanger{player=p,danger=false}
event.RqCityPackAttacked{actor=pack};call();assert(messages.RqCityPackMessage=='danger')
sim=sim+cfg.hitMemorySeconds+1
p.cell=room;call();assert(messages.RqCityPackMessage=='outside')
p.cell,p.position=road,point(5000);call()
local issued=messages.RqCityPackFindRoad.issued
event.RqCityPackArrival{issued=issued,player=p}
assert(#transfers==1 and messages.RqCityPackMessage=='noRoad')
call();issued=messages.RqCityPackFindRoad.issued
event.RqCityPackDanger{player=p,danger=true}
event.RqCityPackArrival{issued=issued,player=p,point=point(5300)}
assert(#transfers==1)
event.RqCityPackDanger{player=p,danger=false};call()
issued=messages.RqCityPackFindRoad.issued
event.RqCityPackArrival{issued=issued,player=p,point=point(5300)}
event.RqCityPackArrival{issued=issued,player=p,point=point(5300)}
assert(#transfers==2 and orders.RqCityPackOrder.mode=='follow')
pack.dead=true;call()
assert(messages.RqCityPackMessage=='lost' and activation(pack,p)==nil and #transfers==2)
print('PASS Cities pack handover, cargo identity, current save, danger, indoor and remote whistle, death')
