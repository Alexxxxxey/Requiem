"""Measure saved actual plate contours and paired radial footprint overlap.

MEASURED only: shared physical angle/height samples, never source t/q area,
contact or C1 artistic acceptance. All source scenes/profiles remain read-only.
"""
import argparse,hashlib,json,math,sys
from pathlib import Path
import bpy,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_fit as f
from dark_seducer_plate_chart import get_plate_grid_shape
p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--samples',type=int,default=161);p.add_argument('--output',type=Path)
a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);assert a.samples>=33
study=a.study_dir.resolve();profile_path=a.profile.resolve();base=ROOT/'docs/assets/dark_seducer/frame_fit_v17';base_profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v17.json'
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
paths=[profile_path,base_profile,study/'armor_t_pose.blend',base/'armor_t_pose.blend',Path(f.__file__)]
pins={str(path):sha(path) for path in paths}
old_cfg=json.loads(base_profile.read_text())['geometry']['skirt']
def center_y(z):return old_cfg['centerY']*math.exp(-old_cfg['taperRate']*max(0.,(old_cfg['z'][1]-z)/old_cfg['depthSpan']))
def angle(xyz,side):
 vals=np.arctan2(xyz[:,0],xyz[:,1]-np.array([center_y(float(z)) for z in xyz[:,2]]));middle=side*math.pi/2
 return middle+(vals-middle+math.pi)%math.tau-math.pi
models={};far=0.
for label,directory,pp in [('V17',base,base_profile),('V19',study,profile_path)]:
 cfg=json.loads(pp.read_text())['geometry']['skirt']['sculptedPlates']
 bpy.ops.wm.open_mainfile(filepath=str(directory/'armor_t_pose.blend'));graph=bpy.context.evaluated_depsgraph_get();plates={}
 for side in (-1,1):
  for tier in (0,1):
   nr,nc=get_plate_grid_shape(cfg,tier);count=nr*nc
   obj=bpy.data.objects[f'Hip {side} / curved leaf {tier}'];surface=f.evaluated_surface(obj,graph);v=surface['vertices'];faces=surface['faces']
   assert len(v)==2*count and np.isfinite(v).all(),obj.name
   outer_faces=faces[np.max(faces,axis=1)<count];inner_faces=faces[np.min(faces,axis=1)>=count]
   assert len(outer_faces) and len(inner_faces)
   # Perimeter of the saved original front grid, without smoothing/refitting.
   ids=list(range(nc))+[r*nc+nc-1 for r in range(1,nr)]+[(nr-1)*nc+c for c in range(nc-2,-1,-1)]+[r*nc for r in range(nr-2,0,-1)]
   boundary=v[ids];radius=np.hypot(v[:,0],v[:,1]-np.array([center_y(float(z)) for z in v[:,2]]));far=max(far,float(radius.max()))
   plates[(side,tier)]=dict(vertices=v[:count],boundary=boundary,outer=BVHTree.FromPolygons(v.tolist(),outer_faces.tolist(),all_triangles=True),inner=BVHTree.FromPolygons(v.tolist(),inner_faces.tolist(),all_triangles=True),sourceGrid=[nr,nc],outerTriangles=len(outer_faces),innerTriangles=len(inner_faces),actualVertexCount=len(v))
 models[label]=plates;print('ACTUAL_CONTOURS_LOADED',label,flush=True)
far+=10.
def radial(tree,theta,z):
 direction=Vector((math.sin(theta),math.cos(theta),0.));origin=Vector((0.,center_y(z),z))+direction*far
 hit,normal,index,distance=tree.ray_cast(origin,-direction,far)
 return None if hit is None else far-float(distance)
def stats(values):
 values=np.asarray([v for v in values if v is not None],dtype=float)
 if not len(values):return dict(valid=0)
 return dict(valid=len(values),minimumNative=float(values.min()),p05Native=float(np.percentile(values,5)),p50Native=float(np.median(values)),p95Native=float(np.percentile(values,95)),maximumNative=float(values.max()))
def encode(values):return [None if not np.isfinite(v) else float(v) for v in np.asarray(values).ravel()]
result=dict(status='MEASURED actual saved contours and paired footprint overlap',scope='Actual T-pose front/inner triangles and original boundary vertices. Shared physical angle/Z coverage is a cylindrical projection diagnostic, not source UV/tq coordinates, calibrated C1 area, collision proof or artistic PASS. Full canonical actual triangle tests and visual comparison remain separate.',inputSha256=pins,checkerSha256=sha(Path(__file__)),physicalOrigin=dict(policy='Baseline V17 skirt centerline is used for BOTH models, at each real height',centerY=old_cfg['centerY'],taperRate=old_cfg['taperRate'],z=old_cfg['z'],depthSpan=old_cfg['depthSpan']),sides={})
for side in (-1,1):
 allverts=np.concatenate([models[label][(side,tier)]['vertices'] for label in models for tier in (0,1)])
 angles=angle(allverts,side);theta=np.linspace(float(angles.min()),float(angles.max()),a.samples);zs=np.linspace(float(allverts[:,2].min()),float(allverts[:,2].max()),a.samples)
 dtheta=float(theta[1]-theta[0]);dz=float(zs[1]-zs[0]);rec=dict(angleDegrees=np.degrees(theta).tolist(),zNative=zs.tolist(),cellMeasureRadiansTimesNative=dtheta*dz,models={})
 for label,plates in models.items():
  up=[];lo=[];inner=[]
  for z in zs:
   for t in theta:
    up.append(radial(plates[(side,0)]['outer'],float(t),float(z)));lo.append(radial(plates[(side,1)]['outer'],float(t),float(z)));inner.append(radial(plates[(side,0)]['inner'],float(t),float(z)))
  u=np.asarray([np.nan if x is None else x for x in up]);l=np.asarray([np.nan if x is None else x for x in lo]);inn=np.asarray([np.nan if x is None else x for x in inner]);um=np.isfinite(u);lm=np.isfinite(l);both=um&lm;union=um|lm
  gap=np.where(both&np.isfinite(inn),inn-l,np.nan);outer_gap=np.where(both,u-l,np.nan)
  spans=[]
  mask=both.reshape(len(zs),len(theta))
  for col in range(len(theta)):
   rows=np.flatnonzero(mask[:,col])
   if len(rows):spans.append(float(zs[rows[-1]]-zs[rows[0]]+dz))
  contours={}
  for tier in (0,1):
   plate=plates[(side,tier)];v=plate['vertices'];boundary=plate['boundary'];contours[str(tier)]=dict(actualOuterBoundaryNative=boundary.tolist(),frontXZ=boundary[:,[0,2]].tolist(),profileYZ=boundary[:,[1,2]].tolist(),boundsNative=[v.min(axis=0).tolist(),v.max(axis=0).tolist()],sourceGrid=plate['sourceGrid'],actualOuterTriangles=plate['outerTriangles'],actualInnerTriangles=plate['innerTriangles'],actualVertices=plate['actualVertexCount'])
  rec['models'][label]=dict(upperCoverageCells=int(um.sum()),lowerCoverageCells=int(lm.sum()),overlapCoverageCells=int(both.sum()),unionCoverageCells=int(union.sum()),overlapFractionOfUpperFootprint=float(both.sum()/um.sum()) if um.any() else None,overlapFractionOfLowerFootprint=float(both.sum()/lm.sum()) if lm.any() else None,overlapFractionOfUnion=float(both.sum()/union.sum()) if union.any() else None,overlapProjectedMeasureRadiansTimesNative=float(both.sum()*dtheta*dz),overlapVerticalSpanNative=stats(spans),upperInnerToLowerOuterRadialGapNative=stats(encode(gap)),upperOuterToLowerOuterRadialGapNative=stats(encode(outer_gap)),coverageEncoding='0=none,1=upper only,2=lower only,3=both',coverage=(um.astype(np.uint8)+2*lm.astype(np.uint8)).tolist(),radialLayerGapNative=encode(gap),contours=contours)
  print('ACTUAL_OVERLAP',label,side,rec['models'][label]['overlapFractionOfUpperFootprint'],rec['models'][label]['overlapFractionOfLowerFootprint'],flush=True)
 result['sides'][str(side)]=rec
assert all(sha(Path(path))==pin for path,pin in pins.items())
result['inputFilesUnchanged']=True;output=a.output.resolve() if a.output else study/'plate_contour_measurements.json';output.write_text(json.dumps(result,indent=2,allow_nan=False)+'\n');print('ACTUAL_CONTOURS_MEASURED',output,flush=True)
