"""Read-only paired actual-triangle sections and physical angle/Z gap fields.

Not a contact gate, source-envelope proof, or artistic fairness certification.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_construction as q
import check_dark_seducer_fit as f

parser=argparse.ArgumentParser()
parser.add_argument('--study-dir',type=Path,required=True)
parser.add_argument('--profile',type=Path,required=True)
parser.add_argument('--before-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v15')
parser.add_argument('--before-profile',type=Path,default=ROOT/'tools/body_assets/dark_seducer_frame_fit_v15.json')
parser.add_argument('--output',type=Path)
a=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
study=a.study_dir.resolve();before=a.before_dir.resolve()
profile_path=a.profile.resolve();old_profile=a.before_profile.resolve()
output=a.output.resolve() if a.output else study/'plate_body_fit_sections.json'
paths=(old_profile,profile_path,before/'armor_t_pose.blend',study/'armor_t_pose.blend',Path(q.__file__),Path(f.__file__),ROOT/'tools/armor_mesh_contacts.py')
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
pins={str(p):sha(p) for p in paths}
models={}

def load_model(label,scene_path,p):
 profile=json.loads(p.read_text());cfg=profile['geometry']['skirt']
 n=cfg['sculptedPlates']['rows']*cfg['sculptedPlates']['columns']
 bpy.ops.wm.open_mainfile(filepath=str(scene_path))
 graph=bpy.context.evaluated_depsgraph_get()
 def actual(obj):
  e=obj.evaluated_get(graph);mesh=e.to_mesh()
  try:
   mesh.calc_loop_triangles()
   vertices=np.asarray([e.matrix_world@v.co for v in mesh.vertices])/f.S
   faces=np.asarray([t.vertices[:] for t in mesh.loop_triangles],dtype=int)
   assert np.isfinite(vertices).all(),('nonfinite actual mesh',obj.name)
   return dict(name=obj.name,vertices=vertices,triangles=vertices[faces])
  finally:e.to_mesh_clear()
 skin=[actual(obj) for obj in bpy.data.collections['Body reference'].objects if obj.type=='MESH' and obj.get('sourceBodyPart',obj.name.split(' / ')[-1]) not in f.UNDERWEAR]
 textile=[actual(obj) for obj in bpy.data.collections['Armor'].objects if obj.type=='MESH' and not obj.hide_render and obj.name.startswith(('Skirt /','Belt /'))]
 body=q.pack(skin);cloth=q.pack(textile)
 surfaces={};groups={'BODY':body['tri'],'Cloth/belt':cloth['tri']}
 extent=max(float(np.linalg.norm(row['vertices'][:,:2],axis=1).max()) for row in skin+textile)
 for side in (-1,1):
  for tier in (0,1):
   obj=bpy.data.objects[f'Hip {side} / curved leaf {tier}'];e=obj.evaluated_get(graph);mesh=e.to_mesh()
   try:
    mesh.calc_loop_triangles();v=np.asarray([e.matrix_world@p.co for p in mesh.vertices])/f.S
    faces=np.asarray([t.vertices[:] for t in mesh.loop_triangles],dtype=int)
    assert len(v)==2*n and np.isfinite(v).all(),('unexpected closed core',obj.name)
    front=v[faces[np.max(faces,axis=1)<n]]
    inner=v[faces[np.min(faces,axis=1)>=n]]
    surfaces[(side,tier)]=dict(front=front,inner=inner,frontTree=q.pack([dict(name='front',triangles=front)])['tree'],innerTree=q.pack([dict(name='inner',triangles=inner)])['tree'],frontVertices=v[:n])
    groups[f'{side}/{tier} front']=front;groups[f'{side}/{tier} inner']=inner
    extent=max(extent,float(np.linalg.norm(v[:,:2],axis=1).max()))
   finally:e.to_mesh_clear()
 print('ACTUAL_BODY_FIT_MODEL',label,'loaded',flush=True)
 return dict(profile=profile,body=body,cloth=cloth,surfaces=surfaces,groups=groups,extent=extent)

models['V15']=load_model('V15',before/'armor_t_pose.blend',old_profile)
models['V16']=load_model('V16',study/'armor_t_pose.blend',profile_path)
# Fix origin convention to the baseline curve for both actual models. No t/q coordinates.
center_cfg=models['V15']['profile']['geometry']['skirt']
def center_y(z):return center_cfg['centerY']*math.exp(-center_cfg['taperRate']*max(0.,(center_cfg['z'][1]-z)/center_cfg['depthSpan']))
far=max(model['extent'] for model in models.values())+10.
zlo=min(float(s['frontVertices'][:,2].min()) for model in models.values() for s in model['surfaces'].values())
zhi=max(float(s['frontVertices'][:,2].max()) for model in models.values() for s in model['surfaces'].values())
zs=np.linspace(zlo+.003,zhi-.003,81)
grids={}
for side in (-1,1):
 for tier in (0,1):
  angles=[]
  for model in models.values():
   v=model['surfaces'][(side,tier)]['frontVertices']
   cy=np.asarray([center_y(float(z)) for z in v[:,2]])
   raw=np.arctan2(v[:,0],v[:,1]-cy)
   center=side*math.pi/2
   angles.extend((center+(raw-center+math.pi)%math.tau-math.pi).tolist())
  grids[(side,tier)]=np.linspace(min(angles),max(angles),97)

def radial_hit(tree,theta,z):
 direction=Vector((math.sin(theta),math.cos(theta),0.))
 origin=Vector((0.,center_y(z),z))+direction*far
 hit,_,_,distance=tree.ray_cast(origin,-direction,far)
 return None if hit is None else far-float(distance)

def summary(values,points):
 arr=np.asarray([np.nan if v is None else v for v in values]);valid=np.isfinite(arr);v=arr[valid]
 if not len(v):return dict(valid=0,missing=int((~valid).sum()))
 indices=np.flatnonzero(valid);maxidx=int(indices[np.argmax(v)]);minidx=int(indices[np.argmin(v)])
 return dict(valid=int(valid.sum()),missing=int((~valid).sum()),minimumNative=float(v.min()),p50Native=float(np.median(v)),p95Native=float(np.percentile(v,95)),maximumNative=float(v.max()),negativeSamples=int((v<0).sum()),maximumAt=points[maxidx],minimumAt=points[minidx])

rows={}
for key,angles in grids.items():
 side,tier=key;plate=dict(side=side,tier=tier,angleDegrees=np.degrees(angles).tolist(),zNative=zs.tolist(),models={})
 points=[dict(angleDegrees=math.degrees(float(theta)),zNative=float(z)) for z in zs for theta in angles]
 for label,model in models.items():
  surface=model['surfaces'][key]
  fields={k:[] for k in ('bodyGap','garmentGap','outermostSupportGap','wallRadialProjection','frontRadius','innerRadius')}
  for z in zs:
   for theta in angles:
    ri=radial_hit(surface['innerTree'],theta,z);rf=radial_hit(surface['frontTree'],theta,z)
    valid=ri is not None and rf is not None
    rb=radial_hit(model['body']['tree'],theta,z) if valid else None
    rg=radial_hit(model['cloth']['tree'],theta,z) if valid else None
    fields['frontRadius'].append(rf if valid else None);fields['innerRadius'].append(ri if valid else None)
    fields['bodyGap'].append(None if not valid or rb is None else ri-rb)
    fields['garmentGap'].append(None if not valid or rg is None else ri-rg)
    fields['outermostSupportGap'].append(None if not valid or (rb is None and rg is None) else ri-max(r for r in (rb,rg) if r is not None))
    fields['wallRadialProjection'].append(None if not valid else rf-ri)
  stats={name:summary(values,points) for name,values in fields.items()}
  plate['models'][label]=dict(fields=fields,statistics=stats)
  print('ACTUAL_BODY_FIT_GAP',label,side,tier,json.dumps(stats['outermostSupportGap']),flush=True)
 common={}
 for field in ('bodyGap','garmentGap','outermostSupportGap','frontRadius','innerRadius'):
  old=plate['models']['V15']['fields'][field];new=plate['models']['V16']['fields'][field]
  delta=[None if v is None or w is None else w-v for v,w in zip(old,new)]
  common[field]=dict(deltaStatistics=summary(delta,points),commonSampleCount=sum(v is not None and w is not None for v,w in zip(old,new)))
 plate['commonCoverageComparison']=common
 rows[f'{side}/{tier}']=plate

def cuts(triangles,z):
 tri=triangles[(triangles[:,:,2].min(axis=1)<=z)&(triangles[:,:,2].max(axis=1)>=z)];out=[]
 for t in tri:
  points=[]
  for i,j in ((0,1),(1,2),(2,0)):
   dz=t[j,2]-t[i,2]
   if abs(dz)>1e-10 and (t[i,2]-z)*(t[j,2]-z)<=0:points.append(t[i,:2]+(t[j,:2]-t[i,:2])*(z-t[i,2])/dz)
  if len(points)>=2:
   values=np.unique(np.round(points,8),axis=0)
   if len(values)>=2:
    distances=np.linalg.norm(values[:,None]-values[None,:],axis=2);i,j=np.unravel_index(np.argmax(distances),distances.shape)
    if distances[i,j]>1e-8:out.append([values[i].tolist(),values[j].tolist()])
 return out
section_z=(70.,74.,79.,83.5,84.4)
sections={label:{str(z):{name:cuts(tri,z) for name,tri in model['groups'].items()} for z in section_z} for label,model in models.items()}
assert all(sha(Path(path))==value for path,value in pins.items()),'Inputs changed during read-only paired diagnostic'
result=dict(status='MEASURED actual paired surfaces; no fit or art acceptance',inputSha256=pins,checkerSha256=sha(Path(__file__)),physicalGrid=dict(coordinateSystem='angleDegrees/zNative',sameAcrossModels=True,shapePerPlate=[81,97],origin='Fixed V15 exponential centerY(z), identical for both actual models',rayLengthNative=far,sectionHeightsNative=list(section_z),millimetersPerNative=12.5),plates=rows,horizontalSections=sections,graphs=[],inputFilesUnchanged=True,scope='Actual evaluated saved T-pose triangles: BODY excluding original underwear, actual Skirt/Belt, four closed metal front/inner faces. Shared fixed physical angle/Z samples and fixed ray centers; no source t/q registration. Rays go from outside toward hip center and stop at center. Misses remain null. Positive gaps are radial separations, not normal distances; low lower-plate BODY coverage between legs is not a universal closeness target. True horizontal sections intersect actual triangles, not generator envelopes. Common-coverage deltas exclude rays absent in either model. No geometry, profile, thresholds, visibility, shading, normals or source changes. Measures spatial fit; global artistic fairness and complete motion require separate review.')
output.parent.mkdir(parents=True,exist_ok=True);output.write_text(json.dumps(result,indent=2)+'\n')
print('ACTUAL_BODY_FIT_READY',output,flush=True)
