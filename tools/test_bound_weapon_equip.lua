-- Real lifecycle with deferred equipment mutation, as opposed to synchronous mocks.
local report=print
local function item(id)return {id=id,recordId=id,isValid=function()return true end}end
local old,new,ammo=item('old'),item('new'),item('ammo')
local equip={ [1]=old,[3]=item('shield') }
local queued,events,draws,active,stance=nil,{},0,{},0
local self={id='player'}
local Actor={EQUIPMENT_SLOT={CarriedRight=1,Ammunition=2},STANCE={Weapon=1},
 getEquipment=function(_,slot)if slot then return equip[slot]end;local r={};for k,v in pairs(equip)do r[k]=v end;return r end,
 setEquipment=function(_,value)queued=value end,
 setStance=function(_,value)assert(equip[1]==new,'drew previous weapon before equip confirmation');draws=draws+1;stance=value end,
 getStance=function()return stance end,
 activeSpells=function()return setmetatable(active,{__index={remove=function(_,id)active[1]=nil end}})end}
package.loaded['openmw.core']={sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.self']=self
local Player={};self.type=Player
package.loaded['openmw.types']={Actor=Actor,Player=Player,Item={itemData=function()return {}end}}
package.loaded['openmw.interfaces']={}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local api=dofile('scripts/Requiem/bound_weapons.lua')
local function start()
 events={};queued=nil;equip[1]=old;draws=0;stance=0
 active={{id='requiem_conj_bound_heavy_bow',activeSpellId='marker'}}
 api.engineHandlers.onInit();api.eventHandlers.RequiemBoundWeaponPurged()
 local request=events[#events].data
 api.eventHandlers.RequiemBoundWeaponCreated({token=request.token,ok=true,item=new,ammo=ammo})
 assert(queued[1]==new and queued[2]==ammo and queued[3]==equip[3] and draws==0)
end
local function flush()if queued then equip=queued;queued=nil end end
start();api.engineHandlers.onUpdate(.05);assert(draws==0)
flush();api.engineHandlers.onUpdate(.01);assert(draws==1 and equip[1]==new)
-- A competing deferred equipment snapshot restores old weapon during handoff.
equip[1]=old;stance=0;api.engineHandlers.onUpdate(.06);assert(draws==1)
flush();api.engineHandlers.onUpdate(.01);assert(equip[1]==new and draws==2)
-- Once the short guard ends, an intentional sheath follows existing cleanup.
api.engineHandlers.onUpdate(.4);stance=0;api.engineHandlers.onUpdate(.1)
assert(events[#events].name=='RequiemBoundWeaponCleanup')
-- Failed deferred equip never draws old weapon and times out/cleans temporary gear.
start();for i=1,25 do api.engineHandlers.onUpdate(.05)end
assert(draws==0 and events[#events].name=='RequiemBoundWeaponCleanup')
-- Expiry before confirmation cannot draw or retain a stale bound weapon.
start();active={};api.engineHandlers.onUpdate(.1)
assert(draws==0 and events[#events].name=='RequiemBoundWeaponCleanup')
report('PASS: delayed equipment confirms bound instance before draw; restoration retry; ammo/shield preservation; sheath, timeout and expiry cleanup')
