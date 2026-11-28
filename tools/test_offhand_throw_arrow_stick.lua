-- Actual Requiem adapter plus the installed Arrow Stick placement/lifecycle owner.
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)if type(a)=='number'then a,b=b,a end return vec(a.x*b,a.y*b,a.z*b)end
mt.__div=function(a,b)return vec(a.x/b,a.y/b,a.z/b)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
 normalize=function(a)return a/a:length()end}
local matrix={}
local function mat(values)return setmetatable(values,matrix)end
matrix.__mul=function(a,b)
 if getmetatable(b)==mt then return vec(a[1]*b.x+a[2]*b.y+a[3]*b.z,
  a[4]*b.x+a[5]*b.y+a[6]*b.z,a[7]*b.x+a[8]*b.y+a[9]*b.z)end
 local r={}for row=0,2 do for col=0,2 do local n=0
  for k=0,2 do n=n+a[row*3+k+1]*b[k*3+col+1]end r[row*3+col+1]=n
 end end return mat(r)
end
local util={transform={rotateZ=function(t)local c,s=math.cos(t),math.sin(t)
 return mat({c,s,0,-s,c,0,0,0,1})end,
 rotateX=function(t)local c,s=math.cos(t),math.sin(t)return mat({1,0,0,0,c,s,0,-s,c})end}}
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function same(a,b)near(a.x,b.x);near(a.y,b.y);near(a.z,b.z)end
local arrowStickDirectory
do local file=io.open((os.getenv('HOME') or '')..'/Library/Preferences/openmw/openmw.cfg','r')
 if file then
  for line in file:lines()do
   local dir=line:match('^data%s*=%s*"(.-)"')
   if dir then local probe=io.open(dir..'/scripts/ArrowStick/global.lua','r')
    if probe then arrowStickDirectory=dir;probe:close()end
   end
  end file:close()
 end
end
local function fixture()
 local f={installed=true,roll=0,gmst=37,events={},created={},vfx={},sfx={},material='Wood',
  settings={stickChance=100,stickEnchanted=false,stickUnderwater=false,despawnArrows=false,enableScatter=true},
  impactSettings={impactEffects=true,checkMaterial=false}}
 f.actor={id='player',player=true,cell={name='test cell'},isValid=function(o)return not o.invalid end}
 f.item={isValid=function(o)return not o.invalid end,count=4}
 f.record={id='steel throwing knife',type=11,model='w/w_dagger_dragon.nif'}
 f.hit={material='Wood',isValid=function(o)return not o.invalid end}
 f.shot={actor=f.actor,item=f.item,recordId=f.record.id,origin=vec(0,0,10),direction=vec(.6,.8,0)}
 f.collision={hitPos=vec(60,80,10),hitObject=f.hit,hitNormal=vec(0,-1,0),velocity=vec(600,800,0)}
 f.core={contentFiles={has=function(name)assert(name=='ArrowStick.omwscripts');return f.installed end},
  getGMST=function(name)assert(name=='fProjectileThrownStoreChance');return f.gmst end,
  sendGlobalEvent=function(name,data)f.events[#f.events+1]={name=name,data=data}end}
 f.types={Actor={objectIsInstance=function(o)return o and o.actor==true end},
  Player={objectIsInstance=function(o)return o==f.actor end},
  Weapon={TYPE={MarksmanThrown=11},record=function(id)assert(id==f.record.id);return f.record end}}
 f.I={impactEffects={getMaterialByObject=function(o)return o.material end,
  spawnEffect=function(data)f.vfx[#f.vfx+1]=data end,
  playSoundEffect=function(data)f.sfx[#f.sfx+1]=data end}}
 local function section(t)return {get=function(_,key)return t[key]end}end
 package.loaded['openmw.core']=f.core;package.loaded['openmw.types']=f.types
 package.loaded['openmw.util']=util;package.loaded['openmw.interfaces']=f.I
 package.loaded['openmw.storage']={globalSection=function(name)
  if name=='SettingsArrowStick'then return section(f.settings)end
  assert(name=='SettingsArrowStick_impactEffects');return section(f.impactSettings)
 end}
 package.loaded['openmw.world']={createObject=function(id)
  assert(id==f.record.id,'placement used something other than the original projectile record')
  local object={id='arrow:'..(#f.created+1),recordId=id,isValid=function(o)return not o.removed end}
  object.teleport=function(_,cell,pos,rot)object.cell=cell;object.position=pos;object.rotation=rot end
  object.setScale=function(_,scale)object.scale=scale end
  object.addScript=function(_,path)object.script=path end
  object.removeScript=function(_,path)assert(path==object.script);object.script=nil end
  object.remove=function()object.removed=true end
  f.created[#f.created+1]=object;return object
 end}
 package.loaded['scripts.Requiem.offhand_throw_arrow_stick']=nil
 f.adapter=require('scripts.Requiem.offhand_throw_arrow_stick')
 if arrowStickDirectory then
  package.loaded['scripts.ArrowStick.utils.impactEffects']=dofile(arrowStickDirectory..'/scripts/ArrowStick/utils/impactEffects.lua')
  package.loaded['scripts.ArrowStick.utils.consts']=dofile(arrowStickDirectory..'/scripts/ArrowStick/utils/consts.lua')
  f.mod=dofile(arrowStickDirectory..'/scripts/ArrowStick/global.lua')
 end
 function f.surface(shot,collision)
  local original=math.random;math.random=function()return f.roll end
  local ok,result=pcall(f.adapter.surface,shot or f.shot,collision or f.collision)
  math.random=original;assert(ok,result);return result
 end
 function f.dispatch()
  assert(f.mod,'Arrow Stick installed integration requested without installed source')
  local index=1
  while index<=#f.events do local event=f.events[index];index=index+1
   assert(f.mod.eventHandlers[event.name],event.name)(event.data)
  end
 end
 return f
end

do local f=fixture();assert(f.surface());assert(#f.events==1)
 local event=f.events[1];assert(event.name=='ArrowStick_PlaceNewArrow')
 local data=event.data
 assert(data.id==f.record.id and data.actor==f.actor and data.hitObj==f.hit and data.weapon==f.item)
 same(data.position,f.collision.hitPos);same(data.waterPos,f.collision.hitPos)
 same(data.rotation*vec(0,1,0),f.shot.direction)
 assert(not f.surface() and #f.events==1,'repeated collision placed or rolled twice')
 assert(f.item.count==4,'surface recovery consumed the original again')
end
-- The actual flight basis is retained, including exact mapped -Y model correction.
do local f=fixture();f.record.model='w/w_knife_iron.nif';f.shot.direction=vec(.36,.48,.8)
 assert(f.surface());same(f.events[1].data.rotation*vec(0,-1,0),f.shot.direction)
end
for _,case in ipairs({'no-mod','missing-setting','zero-chance','chance-fail','enchanted','actor','invalid-object',
 'invalid-player','not-thrown','bad-hit','zero-direction'})do local f=fixture()
 if case=='no-mod'then f.installed=false
 elseif case=='missing-setting'then f.settings.stickChance=nil
 elseif case=='zero-chance'then f.settings.stickChance=0;f.roll=.1
 elseif case=='chance-fail'then f.settings.stickChance=50;f.roll=.51
 elseif case=='enchanted'then f.record.enchant='private fire damage'
 elseif case=='actor'then f.hit.actor=true
 elseif case=='invalid-object'then f.hit.invalid=true
 elseif case=='invalid-player'then f.actor.invalid=true
 elseif case=='not-thrown'then f.record.type=12
 elseif case=='bad-hit'then f.collision.hitPos=vec(0,0,0/0)
 elseif case=='zero-direction'then f.shot.direction=vec(0,0,0)end
 assert(not f.surface(),case);assert(#f.events==0,case)
end
do local f=fixture();f.settings.stickChance=-1;f.roll=.38;assert(not f.surface())end
do local f=fixture();f.settings.stickChance=-1;f.roll=.37;assert(f.surface())end
do local f=fixture();f.record.enchant='private frost';f.settings.stickEnchanted=true
 f.item.invalid=true;assert(f.surface() and f.events[1].data.weapon==nil,'last consumed item was required')end
do local f=fixture();f.collision.hitObject=nil;assert(f.surface(),'terrain collision was rejected')end

if arrowStickDirectory then
 -- The external owner, not this adapter, creates the one recoverable object.
 do local f=fixture();f.settings.despawnArrows=true;assert(f.surface());f.dispatch()
  assert(#f.created==1 and f.created[1].recordId==f.record.id)
  local object=f.created[1];assert(not object.removed and object.cell==f.actor.cell.name)
  assert(object.script=='scripts/ArrowStick/customArrow.lua')
  assert(#f.vfx==1 and #f.sfx==1)
  same(object.rotation*vec(0,1,0),f.shot.direction)
  local save=f.mod.engineHandlers.onSave();assert(save.shotArrows[object.id]==object)
  f.mod.engineHandlers.onLoad(save)
  f.mod.engineHandlers.onActivate(object,f.actor)
  f.mod.eventHandlers.ArrowStick_ArrowInactive(object.id)
  assert(not object.removed,'picked-up object was later despawned')
 end
 do local f=fixture();f.settings.despawnArrows=true;assert(f.surface());f.dispatch()
  f.mod.eventHandlers.ArrowStick_ArrowInactive(f.created[1].id)
  assert(f.created[1].removed and f.created[1].script==nil)
 end
 -- Arrow Stick retains its own rejection/removal and Impact Effects policies.
 for _,material in ipairs({'Stone','Metal','MetalHeavy'})do local f=fixture()
  f.hit.material=material;f.impactSettings.checkMaterial=true
  assert(f.surface());f.dispatch()
  assert(#f.created==1 and f.created[1].scale==0 and f.created[1].removed,material)
 end
 for _,underwater in ipairs({false,true})do local f=fixture()
  f.actor.cell.waterLevel=0;f.collision.hitPos=vec(60,80,-10)
  f.settings.stickUnderwater=underwater
  assert(f.surface());same(f.events[1].data.waterPos,vec(30,40,0));f.dispatch()
  assert(f.created[1].removed~=underwater,'Arrow Stick underwater policy bypassed')
  assert(f.vfx[1].material=='Water');same(f.vfx[1].hitPos,vec(30,40,0))
 end
 do local f=fixture();f.I.impactEffects=nil;f.collision.hitObject=nil
  assert(f.surface());f.dispatch();assert(#f.created==1 and not f.created[1].removed)
 end
 -- Scatter does not invent a second predicted hit after a real physical impact.
 for _,scatter in ipairs({false,true})do local f=fixture();f.settings.enableScatter=scatter
  assert(f.surface());f.dispatch();same(f.created[1].position,f.collision.hitPos)
 end
 print('offhand Arrow Stick: installed GLOBAL material/water/VFX/despawn/pickup/current-save PASS')
end
print('offhand Arrow Stick: optional event/auth/gates/rotation/one-placement PASS')
