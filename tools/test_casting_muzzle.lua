-- Real hand policy + generated KF frames + real shared aim, with engine math mocked.
local balance=require('scripts.Requiem.balance_config')
local frames=require('scripts.Requiem.casting_emitters')
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
-- Packed parent frames permit <0.01 world-unit error against unquantized FK.
local function same(a,b)assert(a and b and (a-b):length()<.01,debug.traceback('different muzzle/aim point'))end
local s={fp=true,stance=0,race='human',male=true,scale=1,eye=vec(0,0,150),forward=vec(0,1,0),time=-1}
local npc={};local creature={}
local actor={type=npc,position=vec(0,0,0),scale=1,id='caster',isValid=function()return true end,
 getBoundingBox=function()return {halfSize=vec(20,20,70)}end,
 rotation=setmetatable({},{__mul=function(_,v)
  local p=s.pitch or 0;return vec(v.x,v.y*math.cos(p)-v.z*math.sin(p),v.y*math.sin(p)+v.z*math.cos(p))
 end})}
actor.object=actor;actor.cell={isInSameSpace=function()return true end}
local races={human={height={male=1,female=.95},weight={male=1,female=.9}},
 beast={isBeast=true,height={male=1.1,female=1.05},weight={male=1,female=.8}}}
npc.record=function()return {race=s.race,isMale=s.male}end;npc.races={records=races}
local kinds={LongBladeOneHand=1,LongBladeTwoHand=2,BluntTwoClose=3,BluntTwoWide=4,SpearTwoWide=5,AxeTwoHand=6,MarksmanBow=7,MarksmanCrossbow=8}
local types={NPC=npc,Creature=creature,
 Actor={STANCE={Nothing=0,Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},
  getStance=function()return s.stance end,getEquipment=function(_,slot)return slot==1 and s.left or slot==2 and s.right end},
 Weapon={TYPE=kinds,objectIsInstance=function(v)return v.weapon==true end,record=function(v)return {type=v.kind}end}}
local camera={MODE={FirstPerson=1},getMode=function()return s.fp and 1 or 0 end,
 getTrackedPosition=function()return s.tracked or s.eye end,
 getViewTransform=function()assert(s.fp,'third-person aim borrowed camera');return {inverse=function()
  return setmetatable({},{__mul=function(_,v)return s.eye+s.forward*-v.z+vec(v.x,0,v.y)end})end}end}
local rays={}
package.loaded['openmw.self']=actor;package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={};package.loaded['openmw.camera']=camera
package.loaded['openmw.util']={vector3=vec,vector2=function(x,y)return {x=x,y=y}end}
package.loaded['openmw.animation']={BONE_GROUP={LeftArm=3,RightArm=4},
 getActiveGroup=function(_,lane)
  if not s.active then return nil end
  if s.active:find('right',1,true)then return lane==4 and s.active or 'requiemcastfreeleftaside' end
  return s.active
 end,
 getCurrentTime=function(_,group)return s.active==group and s.time or s.baseGroup==group and s.baseTime or -1 end,
 getTextKeyTime=function(_,key)return key:match('^requiemcast_hold_')and 400 or 100 end}
package.loaded['openmw.nearby']={castRay=function(from,to,options)
 assert(options.ignore==actor);rays[#rays+1]={from=from,to=to}
 return {hit=false}
end}
local muzzle=require('scripts.Requiem.casting_muzzle')
local aim=require('scripts.Requiem.elemental_projectile_aim')
local profile={type='release',animationProfile='boundWeapon'}
local function point(rig,group,key,side)
 local row=frames[rig].groups[group][key..side]
 local function v(a)return vec(a[1],a[2],a[3])end
 local p=v(row[1])+v(row[2])*balance.magicCasting.projectiles.muzzle.palmForward
 return p,vec(unpack(frames[rig].anchor))
end
local function expected(rig,group,key,side)
 local p,anchor=point(rig,group,key,side)
 if s.fp then return s.eye+p-anchor end
 return actor.position+p
end

-- Ordinary free-left, shield/torch right, supporting two-hand grip, Spell stance.
local sword={weapon=true,kind=kinds.LongBladeOneHand}
for _,row in ipairs({{nil,nil,0,'left'},{nil,sword,1,'left1h'},{{shield=true},sword,1,'rightweapon'},
 {{torch=true},sword,1,'rightweapon'},{{shield=true},nil,1,'right'},
 {nil,{weapon=true,kind=kinds.LongBladeTwoHand},1,'left2c'},
 {nil,{weapon=true,kind=kinds.BluntTwoWide},1,'left2w'},
 {nil,{weapon=true,kind=kinds.MarksmanCrossbow},1,'leftcrossbow'},
 {nil,{weapon=true,kind=kinds.MarksmanBow},1,'left1h'},{{shield=true},sword,2,'left'}})do
 s.left,s.right,s.stance=row[1],row[2],row[3]
 for _,fp in ipairs({true,false})do
  s.fp=fp;rays={};local rig=fp and 'xbase_anim.1st' or 'xbase_anim'
  local side=row[4]:sub(1,4)=='left' and 'Left' or 'Right'
  local origin,direction=aim.resolveBolt(false,profile,false)
  same(origin,expected(rig,'requiemcastaimed'..row[4],'release',side))
  if fp then assert((row[4]:sub(1,4)=='left' and origin.x<s.eye.x)or(row[4]:sub(1,4)~='left' and origin.x>s.eye.x))end
  assert(#rays==2)
  local eye=fp and s.eye or aim.resolveCentered()
  same(direction,(eye+vec(0,1,0)*balance.magicCasting.projectiles.muzzle.aimDistance-origin):normalize())
 end
end

-- Empowerment emits exactly at the midpoint of its own two palms, not an
-- ordinary palm or a separately guessed camera offset.
s.left,s.right,s.stance=nil,nil,2
for _,fp in ipairs({true,false})do
 s.fp=fp;local rig=fp and 'xbase_anim.1st' or 'xbase_anim'
 local left=expected(rig,'requiemcastaimedboth','release','Left')
 local right=expected(rig,'requiemcastaimedboth','release','Right')
 local origin=aim.resolveBolt(false,profile,true);same(origin,(left+right)*.5)
end

-- The actual playing hand wins if equipment is rebuilt while the held visual
-- still owns its lane. NPC Quick's charge key and channels' terminal clock differ.
s.fp=true;s.active='requiemcastaimedrightweapon';s.time=100+.92
same(aim.resolveBolt(false,profile,false),expected('xbase_anim.1st',s.active,'release','Right'))
s.active='requiemcastaimedleft1h';s.time=100+.65
same(aim.resolveBolt(false,profile,false),expected('xbase_anim.1st',s.active,'ready','Left'))
s.active='requiemcastaimedleft';s.time=100+.65
same(aim.resolveBolt(false,profile,false),expected('xbase_anim.1st',s.active,'ready','Left'))
s.active='requiemcastaimedchannelboth';s.time=100+.92
same(aim.resolveBolt(false,{type='channel',animationProfile='boundWeapon'},true),
 (expected('xbase_anim.1st','requiemcastaimedboth','release','Left')+expected('xbase_anim.1st','requiemcastaimedboth','release','Right'))*.5)
-- Cosmetic arm drift moves the socket; it never changes the release clock.
local function heldExpected(rig,group,seconds,side)
 local data=frames[rig].holds[group];local series=require('scripts.Requiem.casting_curve_codec').palmFrames(data[side])
 local frame=math.max(0,math.min(#series-1,seconds/data.step));local index=math.min(#series-1,math.floor(frame))+1
 local weight=frame-(index-1)
 local function p(row)
  return vec(unpack(row[1]))+vec(unpack(row[2]))*balance.magicCasting.projectiles.muzzle.palmForward
 end
 local localPoint=p(series[index])*(1-weight)+p(series[math.min(#series,index+1)])*weight
 return s.fp and s.eye+localPoint-vec(unpack(frames[rig].anchor))or actor.position+localPoint
end
for _,variant in ipairs({'left','left1h','left2c','left2w','leftcrossbow','right','rightweapon','both'})do
 for _,channel in ipairs({false,true})do
  s.baseGroup='requiemcastaimed'..(channel and 'channel'or'')..variant;s.baseTime=100+(channel and .92 or .65)
  s.active=s.baseGroup:gsub('^requiemcast','requiemcast_hold_')
  for _,fp in ipairs({false,true})do
   s.fp=fp;local rig=fp and 'xbase_anim.1st'or'xbase_anim'
   for _,seconds in ipairs({0,.3,.9,1.4,2.2,2.8})do
    s.time=400+seconds
    local expectedPoint=variant=='both'and(heldExpected(rig,s.active,seconds,'Left')+heldExpected(rig,s.active,seconds,'Right'))*.5
      or heldExpected(rig,s.active,seconds,variant:match('^left')and'Left'or'Right')
    same(aim.resolveBolt(false,{type=channel and'channel'or'release',animationProfile='boundWeapon'},variant=='both'),expectedPoint)
    assert(s.baseTime==100+(channel and .92 or .65),'cosmetic time advanced gameplay')
   end
  end
 end
end
s.fp=true
s.baseGroup,s.baseTime=nil,nil
s.active=nil

-- Actual neck pitch follows 75% of actor look, while rendered aim keeps the
-- full pitch. A displaced view eye cannot drag the physical muzzle with it.
s.fp=true;s.stance=0
for _,pitch in ipairs({-.9,.8,math.pi/2})do
 s.pitch=pitch;s.tracked=vec(5,-10,140);s.eye=vec(12,-20,150);s.forward=vec(0,math.cos(pitch),math.sin(pitch))
 local palm,anchor=point('xbase_anim.1st','requiemcastaimedleft','release','Left')
 local d=palm-anchor;local a=pitch*balance.magicCasting.projectiles.muzzle.firstPersonPitchFactor
 rays={};local origin,direction=aim.resolveBolt(false,profile,false)
 same(origin,s.tracked+vec(d.x,d.y*math.cos(a)-d.z*math.sin(a),d.y*math.sin(a)+d.z*math.cos(a)))
 same(rays[1].from,s.eye);same(direction,(s.eye+s.forward*balance.magicCasting.projectiles.muzzle.aimDistance-origin):normalize())
end
s.pitch,s.tracked=nil,nil;s.eye=vec(0,0,150);s.forward=vec(0,1,0)

-- Female and beast rigs/racial scaling, including non-unit reference scale.
for _,race in ipairs({'human','beast'})do for _,male in ipairs({true,false})do
 s.race,s.male=race,male;actor.scale=1.2;s.fp=false
 local rig=race=='beast' and 'xbase_animkna' or not male and 'xbase_anim_female' or 'xbase_anim'
 local p=point(rig,'requiemcastaimedleft','release','Left');local sex=male and 'male' or 'female'
 local x,z=1.2*races[race].weight[sex],1.2*races[race].height[sex]
 same(aim.resolveBolt(false,profile,false),actor.position+vec(p.x*x,p.y*x,p.z*z))
 s.fp=true
 rig=race=='beast' and 'xbase_animkna.1st' or 'xbase_anim.1st'
 local palm,eyeAnchor=point(rig,'requiemcastaimedleft','release','Left')
 same(aim.resolveBolt(false,profile,false),s.eye+(palm-eyeAnchor)*z)
end end
s.race,s.male='human',true;actor.scale=1;s.fp=false
local target={position=vec(0,400,0),isValid=function()return true end,
 getBoundingBox=function()return {center=vec(0,400,50),halfSize=vec(10,10,50)}end}
local origin,direction,hit=aim.atTarget(target,profile,false)
same(direction,(hit-origin):normalize());same(origin,expected('xbase_anim','requiemcastaimedleft','release','Left'))
actor.type=creature
assert(muzzle.localPoint(false,profile,false)==nil)
same(aim.resolveBolt(false,profile,false),aim.resolveCentered())
print('PASS: real generated palm frames, hand/equipment matrix, empowered midpoint, live lane/clock, racial scales, NPC target and creature centre')
