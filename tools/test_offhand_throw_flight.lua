-- Real source-mesh tip/tail witnesses, transformed through the public util
-- convention. Source facts came from the official NIFs after MW root reset and
-- every child transform; source SHA256s document the audited geometry.
local fixes=assert(require('scripts.Requiem.balance_config').offhandThrowTest.flightModelYawDegrees)
local flight=require('scripts.Requiem.offhand_throw_flight')
package.loaded['openmw.util']=nil
package.preload['openmw.util']=function()error('unmapped model loaded engine util')end
for _,model in ipairs({'unknown.nif','custom/w_knife_iron.nif','meshes/w/w_dagger_dragon.nif',
 'meshes/w/w_dwarvenspheredart.nif','meshes/w/w_steel_star .nif'})do
 assert(flight.rotation(nil,model,fixes)==nil,'unmapped model orientation changed: '..model)
end

local vm={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},vm)end
vm.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
vm.__index={dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
 length=function(a)return math.sqrt(a:dot(a))end,
 normalize=function(a)local n=a:length();return vec(a.x/n,a.y/n,a.z/n)end}
local tm={}
local function transform(rows)return setmetatable({rows=rows},tm)end
tm.__mul=function(a,b)
 if b.rows then
  local rows={{},{},{}}
  for i=1,3 do for j=1,3 do
   rows[i][j]=0
   for k=1,3 do rows[i][j]=rows[i][j]+a.rows[i][k]*b.rows[k][j]end
  end end
  return transform(rows)
 end
 return vec(a.rows[1][1]*b.x+a.rows[1][2]*b.y+a.rows[1][3]*b.z,
  a.rows[2][1]*b.x+a.rows[2][2]*b.y+a.rows[2][3]*b.z,
  a.rows[3][1]*b.x+a.rows[3][2]*b.y+a.rows[3][3]*b.z)
end
-- OpenMW0.51 utilpackage.cpp: rotateX/Z rotate about NEGATIVE X/Z; Lua A*B
-- applies B first (its OSG quaternion product is reversed at the binding).
local function rx(a)local c,s=math.cos(a),math.sin(a)
 return transform({{1,0,0},{0,c,s},{0,-s,c}})end
local function rz(a)local c,s=math.cos(a),math.sin(a)
 return transform({{c,s,0},{-s,c,0},{0,0,1}})end
package.loaded['openmw.util']={transform={rotateX=rx,rotateZ=rz}}
local function basis(dir)
 return rz(math.atan2(dir.x,dir.y))*rx(-math.asin(dir.z))
end
local function point(row)return vec(row[1],row[2],row[3])end
local sources={
 {model='w/w_knife_iron.nif',flipped=true,
  sha='ee1767d3c1f38dfa71f522c62a973f669a13b6a0bad7f6d89bed7abacbd6b964',
  tip={1.096976995,-2.533977509,-1.532118678},tail={.291284233,21.580575943,-1.342729688}},
 {model='w/w_knife_glass.nif',flipped=true,
  sha='e1c362973e479781dd8d5fbe72a4f55f2f6427f01d1d55a2065bd815832c9209',
  tip={1.212361336,-2.324798584,-1.935114622},tail={2.572293282,22.264974594,-1.934750438}},
 {model='w/w_dart_steel.nif',flipped=true,
  sha='ca787a7b36ad47f682e220fa530600a30ac6a777e694b90a00df4b3167dd34f0',
  tip={.886986732,-1.768673897,-1.174011172},tail={.903037069,17.847174644,-1.171585083}},
 {model='w/w_dart_daedric.nif',flipped=true,
  sha='4ee750432c7c818e7cad2eaa8501df705e76033947ce46aaf5983ded19daf680',
  tip={.864460886,-2.301611185,-1.205787897},tail={.864460886,19.258125305,-.748919189}},
 {model='w/w_dart_ebony.nif',flipped=true,
  sha='869f5a18ae911cf3a2363b28aef9000ab1ba0fb68cdfcf6f2edadd217cf9fbee',
  tip={.840744555,-3.100973129,-1.197904110},tail={.840744555,22.333522797,-1.197902322}},
 {model='w/w_dart_silver.nif',flipped=true,
  sha='46b2c633c0aa1316a2d86b8a608005eb91a0abb94dc9cd3ca3c7297d22d72bfd',
  tip={1.112054586,-1.975018978,-1.118835211},tail={.843318164,15.861384392,-.520450294}},
 {model='w/w_dagger_dragon.nif',flipped=false,
  sha='1f0372774f5e698357ffa8398e9f72bcdd4d170dd1ac45fe4a02399cfb56f7be',
  tip={.069619775,27.534624100,.495306313},tail={-.053869843,-6.990539074,-.109814048}},
 {model='w/w_dwarvenspheredart.nif',flipped=false,
  sha='fa90606975953adc282d92883afd622e67dbd7870f271cd0cf1f845ed518e89c',
  tip={.049055722,28.781717300,-.039307974},tail={.060900595,-5.748947620,-.003919926}},
}
local aims={vec(0,1,0),vec(1,0,0),vec(0,-1,0),vec(-1,0,0),
 vec(.36,.48,.8),vec(-.6,.72,-.35),vec(.3,-.4,-.85),vec(-.4,-.7,.2),
 vec(.00001,.00002,1),vec(0,0,1),vec(0,0,-1)}
local configured={}
for _,source in ipairs(sources)do
 assert(#source.sha==64)
 local axis=(point(source.tip)-point(source.tail)):normalize()
 if source.flipped then
  assert(fixes[source.model]==180,'source -Y mesh is not explicitly corrected: '..source.model)
  configured[source.model]=true
 else assert(fixes[source.model]==nil or fixes[source.model]==0,'source +Y mesh was reversed')end
 for _,aim in ipairs(aims)do
  local dir=aim:normalize()
  local native=basis(dir)
  assert((native*vec(0,1,0)):dot(dir)>1-1e-10,'public SFP +Y-facing basis is wrong')
  local unchanged=(native*axis):dot(dir)
  assert(source.flipped and unchanged<-.998 or not source.flipped and unchanged>.998,
   'original geometry did not demonstrate its audited tip/tail direction')
  local actual=flight.rotation(dir,'Meshes\\'..source.model:upper(),fixes)
  assert((actual~=nil)==source.flipped,'path normalization or default changed')
  actual=actual or native
  local placed=(actual*point(source.tip))-(actual*point(source.tail))
  assert(placed:normalize():dot(dir)>.998,'tip trails handle at oblique aim: '..source.model)
  assert(math.abs(placed:length()-(point(source.tip)-point(source.tail)):length())<1e-8,
   'flight correction changed geometry scale')
  assert((actual*vec(0,0,1)):dot(native*vec(0,0,1))>1-1e-10,
   'local yaw correction changed the model normal/roll')
 end
end
for model,degrees in pairs(fixes)do
 assert(configured[model]and degrees==180,'unreviewed model received a flight correction: '..model)
end
assert(flight.rotation(vec(.36,.48,.8),'w/w_steel_star .nif',fixes)==nil,
 'flat star acquired an arbitrary 180-degree phase change')
print('PASS: actual source tip/tail witnesses, six exact model corrections, public negative-axis/local composition, eleven cardinal/oblique/vertical aims; +Y models, stars and unknown models unchanged')
