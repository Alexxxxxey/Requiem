-- Expected poses independently evaluated from hash-locked native KF inputs.
-- Exercise actual generated reference data and independent torso/lower clocks.
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
local state={}
package.loaded['openmw.self']={}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.animation']={BONE_GROUP={LowerBody=1,Torso=2},
 getActiveGroup=function(_,lane)return state[lane] and state[lane][1] end,
 getCurrentTime=function(_,group)
  for _,lane in ipairs(state)do if lane[1]==group then return lane[2]end end
  return -1
 end}
local parents=require('scripts.Requiem.casting_parent_pose')
local rigs=require('scripts.Requiem.casting_emitters')
local function same(a,b)
 for _,key in ipairs({'x','y','z'})do assert(math.abs(a[key]-b[key])<.003,key..' differs')end
end
local function check(fp,beast,p,q,female)
 local rig=rigs[fp and (beast and 'xbase_animkna.1st' or 'xbase_anim.1st') or 'xbase_anim']
 local actual,rotation,eye=parents.resolve(rig,fp,beast,female)
 same(actual,vec(unpack(p)))
 same(parents.turn(rotation,vec(1,0,0)),parents.turn(q,vec(1,0,0)))
 if fp then assert(eye and eye.x==eye.x)end
end
state={{'idle1h',87.2},{'idle1h',87.2}}
check(false,false,{.381522017,2.962092527,111.475485142},{.711452488,-.120591775,-.691797545,.026629859})
state={{'idle1h',7.8},{'idle1h',7.8}}
for _,beast in ipairs({false,true})do
 check(true,beast,{-1.716032026,-1.710202443,114.623519086},{.707274031,-.085485581,-.697321188,-.078732216})
end -- Beast FP weapon groups fall through to human FP, not the beast HH clock.
state={{'idlehh',.33},{'idlehh',.33}}
check(true,true,{.000811504,1.353370110,114.670048759},{.702656782,.078688140,-.703985917,.066972506})
state={{'idle1h',87.2},{'idlehh',83.7}}
check(false,false,{.520993900,4.931737798,111.153948197},{.656119445,-.300449277,-.678515949,-.137294294})
state={{'walkforward1h',204.700012207},{'idle1h',86.800001526}}
check(false,false,{2.053658212,-1.798723151,112.721228925},{-.739580331,.098665097,.665385904,-.023402276})
state={{'walkforward',10},{'idle1h',86.8}}
check(false,false,{-.541545148,-1.169113517,110.020730858},{.714132034,-.091058416,-.692466999,-.047044622},true)
state={{'idle1h',87.2},{'idle1h',87.2}}
check(false,false,{.381522017,2.962092527,111.475485142},{.711452488,-.120591775,-.691797545,.026629859},true)
print('PASS: native parent pose, independent clocks, root-motion removal and female/beast FP overlays/fallthrough')
