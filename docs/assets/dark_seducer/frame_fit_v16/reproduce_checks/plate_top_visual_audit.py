import bpy,json,math,hashlib
from pathlib import Path
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');S=.0125
SCENE=ROOT/'docs/assets/dark_seducer/frame_fit_v16/armor_t_pose.blend'
PROFILE=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json'
cfg=json.loads(PROFILE.read_text())['geometry']['skirt'];detail=cfg['sculptedPlates']
NR=detail['rows'];NC=detail['columns'];N=NR*NC

import hashlib
_scene_path=Path('/Users/aleksey/Code/Requiem/Requiem/docs/assets/dark_seducer/frame_fit_v16/armor_t_pose.blend')
_scene_sha=hashlib.sha256(_scene_path.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SCENE))
graph=bpy.context.evaluated_depsgraph_get()

def surface(obj):
 e=obj.evaluated_get(graph);m=e.to_mesh()
 try:
  m.calc_loop_triangles()
  return dict(name=obj.name,v=np.asarray([e.matrix_world@v.co for v in m.vertices])/S,
              f=np.asarray([tuple(t.vertices) for t in m.loop_triangles],dtype=int))
 finally:e.to_mesh_clear()

def tree(surfaces):
 v=[];f=[];names=[];offset=0
 for a in surfaces:
  v.extend(a['v'].tolist());f.extend((a['f']+offset).tolist());offset+=len(a['v'])
  names.extend([a['name']]*len(a['f']))
 return BVHTree.FromPolygons(v,f,all_triangles=True),names

body=[surface(o) for o in bpy.data.collections['Body reference'].objects if o.type=='MESH' and o.name.split(' / ')[-1] not in ('Tri Chest 1','Tri Groin 1')]
cloth=[surface(o) for o in bpy.data.collections['Armor'].objects if o.type in ('MESH','CURVE') and o.name.startswith('Skirt /') and not o.hide_render]
belt=[surface(o) for o in bpy.data.collections['Armor'].objects if o.type in ('MESH','CURVE') and o.name.startswith('Belt /') and not o.hide_render]
trees={name:tree(rows) for name,rows in [('BODY',body),('cloth',cloth),('belt',belt)]}

def center_y(z):return cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-z)/cfg['depthSpan']))

def gap(point,name):
 cy=center_y(point[2]);d=np.array([point[0],point[1]-cy,0.]);d/=np.linalg.norm(d)
 bvh,names=trees[name];origin=point+d*40
 hit,normal,index,distance=bvh.ray_cast(Vector(origin),Vector(-d),100)
 near=bvh.find_nearest(Vector(point))
 return dict(radialGapNative=None if hit is None else float(distance-40),
             rayObject=None if index is None else names[index],
             nearestDistanceNative=None if near[0] is None else float(near[3]),
             nearestObject=None if near[2] is None else names[near[2]])

def summary(vals):
 vals=np.asarray([v for v in vals if v is not None]);return dict(n=len(vals),minimum=float(vals.min()),median=float(np.median(vals)),p90=float(np.percentile(vals,90)),maximum=float(vals.max())) if len(vals) else dict(n=0)

out=dict(status='MEASURED read-only saved V16 T geometry',scope='Exact evaluated inner paired core vertices; radial gap is first actual BODY/textile/belt hit from an exterior ray in the same horizontal plane, relative to the inner metal point. Nearest distance is separate unsigned Euclidean proximity. Not a signed solid-distance or contact acceptance test. Both sides; all per-vertex measurements retained.',
 inputSha256={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in (SCENE,PROFILE)},surfaces={k:[a['name'] for a in rows] for k,rows in [('BODY',body),('cloth',cloth),('belt',belt)]},plates=[],horizontalReference=[])
for side in(-1,1):
 for tier in(0,1):
  name=f'Hip {side} / curved leaf {tier}';a=surface(bpy.data.objects[name]);front=a['v'][:N];inner=a['v'][N:2*N];measure=[]
  for i,p in enumerate(inner):
   cy=center_y(p[2]);r=math.hypot(p[0],p[1]-cy)
   measure.append(dict(index=i,row=i//NC,column=i%NC,pointNative=p.tolist(),outerPointNative=front[i].tolist(),radiusNative=r,angleDegrees=math.degrees(math.atan2(p[0],p[1]-cy)),**{key:gap(p,key) for key in trees}))
  top=[m for m in measure if m['row']<=10];rows=[]
  for i in range(NR):
   points=measure[i*NC:(i+1)*NC]
   rows.append(dict(row=i,meanZNative=float(np.mean([p['pointNative'][2] for p in points])),radius=summary([p['radiusNative'] for p in points]),**{key:summary([p[key]['radialGapNative'] for p in points]) for key in trees}))
  record=dict(name=name,topRows0to10={key:summary([p[key]['radialGapNative'] for p in top]) for key in trees},allGaps={key:summary([p[key]['radialGapNative'] for p in measure]) for key in trees},maximumTopGapWitnesses={key:sorted([p for p in top if p[key]['radialGapNative'] is not None],key=lambda p:p[key]['radialGapNative'],reverse=True)[:8] for key in trees},rows=rows,vertices=measure)
  out['plates'].append(record)
  print('PLATE',name,'TOP',record['topRows0to10'],flush=True)

# Whole-body and textile horizontal silhouettes: fit an ellipse independently
# at each actual sampled height. This is a geometric reference, not new armor.
for z in (85.5,84.5,83.5,82.5,81.5,80.5,79.5,78.5,77.5,76.5,75.5,74.5):
 for kind in ('BODY','cloth'):
  bvh,names=trees[kind];points=[];radii=[]
  for angle in np.linspace(0,math.tau,144,endpoint=False):
   d=Vector((math.sin(angle),math.cos(angle),0));center=Vector((0,center_y(z),z));hit,n,index,dist=bvh.ray_cast(center+d*40,-d,80)
   if hit is not None and dist<40:
    points.append(tuple(hit));radii.append(dict(angleDegrees=math.degrees(angle),radiusNative=40-float(dist),object=names[index]))
  q=np.asarray(points);ellipse=None
  if len(q)>=20:
   design=np.column_stack((q[:,0]**2,q[:,1]**2,q[:,1]));aa,bb,cc=np.linalg.lstsq(design,np.ones(len(q)),rcond=None)[0]
   if aa>0 and bb>0:
    cy=-cc/(2*bb);k=1+cc*cc/(4*bb);rx=math.sqrt(k/aa);ry=math.sqrt(k/bb)
    norm=q[:,0]**2/(rx*rx)+(q[:,1]-cy)**2/(ry*ry)-1
    ellipse=dict(radiusXNative=rx,radiusYNative=ry,centerYNative=cy,implicitResidualRms=float(np.sqrt(np.mean(norm*norm))))
  out['horizontalReference'].append(dict(zNative=z,surface=kind,samples=len(points),ellipse=ellipse,radii=radii))
(Path(__file__).resolve().parent/'plate_top_visual_audit.json').write_text(json.dumps(out,indent=2)+'\n')

# Actual BODY + original textile/belt + both complete Hip assemblies. Only the
# neutral metal material is changed in memory to expose formed geometry.
scene=bpy.context.scene
visible=set(out['surfaces']['BODY']+out['surfaces']['cloth']+out['surfaces']['belt'])
for obj in bpy.data.objects:
 if obj.type in('MESH','CURVE'):
  obj.hide_render=not(obj.name in visible or obj.name.startswith('Hip '))
 if obj.type=='LIGHT':obj.hide_render=True
clay=bpy.data.materials.new('Read-only matte plate diagnostic');clay.use_nodes=True
p=clay.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(.20,.20,.20,1);p.inputs['Roughness'].default_value=.5;p.inputs['Metallic'].default_value=0
for obj in bpy.data.objects:
 if obj.name.startswith('Hip ') and 'leaf' in obj.name and obj.type=='MESH':
  for i in range(len(obj.data.materials)):obj.data.materials[i]=clay
scene.view_layers[0].material_override=None
scene.view_settings.exposure=-.7
scene.world.use_nodes=True;bg=scene.world.node_tree.nodes.get('Background');bg.inputs['Color'].default_value=(.05,.05,.05,1);bg.inputs['Strength'].default_value=.3
target=Vector((10,0,81))*S
for name,loc,energy,size in [('Gap inspection key',(55,80,160),70,55),('Gap inspection fill',(-40,-20,140),30,70)]:
 data=bpy.data.lights.new(name,'AREA');lamp=bpy.data.objects.new(name,data);scene.collection.objects.link(lamp);lamp.location=Vector(loc)*S;lamp.rotation_euler=(target-lamp.location).to_track_quat('-Z','Y').to_euler();data.energy=energy;data.size=size*S
camera=scene.camera;camera.data.type='ORTHO'
scene.render.resolution_x=1400;scene.render.resolution_y=1200;scene.render.resolution_percentage=100
if scene.render.engine=='CYCLES':scene.cycles.samples=48
for name,eye,focus,scale in [('above_front',(85,85,170),(10,1,81),36),('above_rear',(110,-110,170),(12,-3,81),30),('top_gap_close',(80,90,126),(12,4,83),18)]:
 eye=Vector(eye)*S;focus=Vector(focus)*S;camera.location=eye;camera.rotation_euler=(focus-eye).to_track_quat('-Z','Y').to_euler();camera.data.ortho_scale=scale*S
 scene.render.filepath=str(Path(__file__).resolve().parent/f'v16_{name}.png');bpy.ops.render.render(write_still=True)
print('V16_V15_GAP_AUDIT_DONE',flush=True)

assert hashlib.sha256(_scene_path.read_bytes()).hexdigest()==_scene_sha,'Source scene changed during read-only review'
print('READ_ONLY_SOURCE_SHA',_scene_sha,flush=True)

import json
_audit_dir=Path(__file__).resolve().parent
_profile_path=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json'
_names=['v16_above_front.png', 'v16_above_rear.png', 'v16_top_gap_close.png']
_context=dict(status='RENDERED actual final saved scene; individual inspection is recorded separately',sourceScene=str(_scene_path),sourceSceneSha256=_scene_sha,profileSha256=hashlib.sha256(_profile_path.read_bytes()).hexdigest(),scriptSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),renderedImageSha256={name:hashlib.sha256((_audit_dir/name).read_bytes()).hexdigest() for name in _names},sourceUnchanged=True)
(_audit_dir/'plate_top_visual_audit_context.json').write_text(json.dumps(_context,indent=2)+'\n')
