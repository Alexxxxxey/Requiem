from pathlib import Path
import json,hashlib,math,argparse,sys
import bpy,numpy as np
from mathutils import Vector,geometry
from mathutils.bvhtree import BVHTree
REPO=next(parent for parent in Path(__file__).resolve().parents if (parent/'tools/body_assets/dark_seducer_frame_fit_v4.json').is_file())
parser=argparse.ArgumentParser(description='Independent saved hair/BODY/armor geometry review')
parser.add_argument('--study-dir',type=Path,default=Path(__file__).resolve().parent.parent)
parser.add_argument('--profile',type=Path,default=REPO/'tools/body_assets/dark_seducer_frame_fit_v4.json')
parser.add_argument('--poses',default='t,a,cast,stride,sit')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
ROOT=args.study_dir.resolve();PROFILE=args.profile.resolve();cfg=json.loads(PROFILE.read_text())['geometry']['helmet'];build=json.loads((ROOT/'armor_study_report.json').read_text());S=.0125
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert build['armorStudy']['profileSha256']==sha(PROFILE)
allowed=set(build['hairDrapeFit']['obstacleObjects']);results=[]
def evaluated(obj,graph):
 e=obj.evaluated_get(graph);data=bpy.data.meshes.new_from_object(e);data.calc_loop_triangles()
 v=np.asarray([e.matrix_world@p.co/S for p in data.vertices]);f=np.asarray([tuple(t.vertices) for t in data.loop_triangles],dtype=int);bpy.data.meshes.remove(data);return v,f
for pose in args.poses.split(','):
 path=ROOT/f'armor_{pose}_pose.blend';digest=sha(path);bpy.ops.wm.open_mainfile(filepath=str(path));bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get();ov=[];of=[];owner=[]
 for name in sorted(allowed):
  obj=bpy.data.objects.get(name)
  if obj is None or obj.hide_render:continue
  v,f=evaluated(obj,graph);offset=len(ov);ov.extend(v.tolist());of.extend((f+offset).tolist());owner.extend([name]*len(f))
 ov=np.asarray(ov);of=np.asarray(of);obstacles=BVHTree.FromPolygons(ov.tolist(),of.tolist(),all_triangles=True);cache={};all_min=math.inf;sampled=0;withhit=0;violations=[];overlap_candidates=0;crossings=[];strands=[]
 def gap(point):
  global sampled,withhit,all_min
  if point[2]>cfg['hairDrapeMaximumZNative']:return None
  sampled+=1;key=(round(float(point[0]),6),round(float(point[2]),6))
  if key not in cache:
   p,n,i,d=obstacles.ray_cast(Vector((point[0],cfg['hairDrapeRayOriginYNative'],point[2])),Vector((0,1,0)),cfg['hairDrapeRayLimitNative']);cache[key]=None if p is None else float(p.y)
  y=cache[key]
  if y is None:return None
  withhit+=1;g=y-float(point[1]);all_min=min(all_min,g)
  if g<cfg['hairDrapeClearanceNative']-.001 and len(violations)<20:violations.append({'point':point.tolist(),'posteriorGapNative':g})
  return g
 def crossed(h,b):
  for triangle,target in ((h,b),(b,h)):
   for j in range(3):
    a=Vector(triangle[j]);d=Vector(triangle[(j+1)%3])-a;length=d.length
    if length<1e-8:continue
    hit=geometry.intersect_ray_tri(Vector(target[0]),Vector(target[1]),Vector(target[2]),d.normalized(),a,True)
    if hit is not None and (hit-a).length<length-1e-5 and (hit-a).length>1e-5:return True
  return False
 for obj in sorted((o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('Hair /') and not o.hide_render),key=lambda o:o.name):
  v,f=evaluated(obj,graph);local_min=math.inf;local_count=0
  for point in v:
   g=gap(point)
   if g is not None:local_min=min(local_min,g);local_count+=1
  for face in f:
   triangle=v[face]
   for point in (triangle.mean(axis=0),(triangle[0]+triangle[1])/2,(triangle[1]+triangle[2])/2,(triangle[2]+triangle[0])/2):
    g=gap(point)
    if g is not None:local_min=min(local_min,g);local_count+=1
  tree=BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True);pairs=tree.overlap(obstacles);overlap_candidates+=len(pairs)
  for hi,bi in pairs:
   if crossed(v[f[hi]],ov[of[bi]]):
    crossings.append({'hair':obj.name,'bodyOrArmor':owner[bi],'hairTriangle':int(hi),'obstacleTriangle':int(bi)})
    if len(crossings)>20:break
  strands.append({'mesh':obj.name,'evaluatedVertices':len(v),'evaluatedTriangles':len(f),'posteriorSamplesWithObstacle':local_count,'minimumPosteriorGapNative':None if local_min==math.inf else local_min})
 assert sha(path)==digest
 row={'pose':pose,'scene':path.name,'sceneSha256':digest,'sceneUnchanged':True,'hairMeshes':len(strands),'sampledNodesTriangleCentroidsAndEdgeMidpoints':sampled,'samplesWithObstacle':withhit,'minimumPosteriorGapNative':all_min,'belowClearanceExamples':violations,'bvhOverlapCandidates':overlap_candidates,'finiteEdgeTriangleCrossings':crossings,'strands':strands};results.append(row)
 print(json.dumps({k:value for k,value in row.items() if k!='strands'},ensure_ascii=False),flush=True)
report={'status':'PASS / evaluated hanging-hair posterior samples and angle-independent BVH triangle regression' if all(not x['belowClearanceExamples'] and not x['finiteEdgeTriangleCrossings'] for x in results) else 'FAIL / actual evaluated hair clearance','scope':'Actual saved surfaces with nodes, triangulated face centroids and edge midpoints, independent of camera direction. BVH candidates are checked with finite edge/triangle tests; this is bounded authoring-pose evidence, not complete native animation or head-turn clearance. Covered roots/scalp/crown intentionally excluded from BODY/armor obstacles.','profileSha256':sha(PROFILE),'sourceBuildReportSha256':sha(ROOT/'armor_study_report.json'),'checkerSha256':sha(Path(__file__)),'bodyJsonSha256':build['armorStudy']['bodyJsonSha256'],'posesRequested':args.poses.split(','),'requiredPosteriorGapNative':cfg['hairDrapeClearanceNative'],'numericToleranceNative':.001,'results':results}
(ROOT/'hair_drape_actual_check.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n');assert report['status'].startswith('PASS'),report['status']
