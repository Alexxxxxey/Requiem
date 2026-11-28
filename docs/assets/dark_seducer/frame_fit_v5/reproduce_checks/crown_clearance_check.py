from pathlib import Path
import json,hashlib,argparse,sys
import bpy,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
REPO=next(parent for parent in Path(__file__).resolve().parents if (parent/'tools/body_assets/dark_seducer_frame_fit_v5.json').is_file())
parser=argparse.ArgumentParser(description='Read-only evaluated crown/head radial clearance')
parser.add_argument('--study-dir',type=Path,default=Path(__file__).resolve().parent.parent)
parser.add_argument('--profile',type=Path,default=REPO/'tools/body_assets/dark_seducer_frame_fit_v5.json')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
root=args.study_dir.resolve();profile_path=args.profile.resolve();profile=json.loads(profile_path.read_text());cfg=profile['geometry']['helmet'];S=.0125
profile_sha=hashlib.sha256(profile_path.read_bytes()).hexdigest();build=json.loads((root/'armor_study_report.json').read_text());assert build['armorStudy']['profileSha256']==profile_sha
scene=root/'armor_a_pose.blend';before=hashlib.sha256(scene.read_bytes()).hexdigest();bpy.ops.wm.open_mainfile(filepath=str(scene));bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
def evaluated(obj):
 e=obj.evaluated_get(graph);m=e.to_mesh();v=np.asarray([e.matrix_world@x.co for x in m.vertices])/S;f=[tuple(p.vertices) for p in m.polygons];e.to_mesh_clear();return v,f
head=bpy.data.objects[cfg['fitHeadObject']];hv,hf=evaluated(head);skin=BVHTree.FromPolygons(hv.tolist(),hf,all_triangles=False);center=np.asarray(cfg['crownCenter']);checked=[]
for name in ('Helmet / continuous pointed open crown','Helmet / pointed crown cap'):
 v,f=evaluated(bpy.data.objects[name]);centroids=np.asarray([v[list(face)].mean(axis=0) for face in f]);points=np.vstack((v,centroids));gaps=[];misses=0
 for point in points:
  delta=point-center;length=np.linalg.norm(delta);direction=delta/length;location,normal,index,distance=skin.ray_cast(Vector(center),Vector(direction),cfg['fitRayLimit'])
  if location is None:misses+=1;continue
  gaps.append(float(length-distance))
 assert misses==0 and min(gaps)>0,(name,misses,min(gaps))
 checked.append({'mesh':name,'evaluatedVertices':len(v),'evaluatedPolygons':len(f),'sampledNodesAndFaceCentroids':len(points),'rayMisses':misses,'minimumRadialGapNative':min(gaps),'maximumRadialGapNative':max(gaps)})
assert hashlib.sha256(scene.read_bytes()).hexdigest()==before
report={'status':'MEASURED bounded evaluated crown-skin radial clearance; not art acceptance or complete all-pose/hair/horn acceptance','sourceScene':str(scene),'sourceSceneSha256':before,'profileSha256':profile_sha,'checkerSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'sourceSceneUnchanged':True,'sampleGroups':checked,'visualViewsReviewed':['detail_armor_helmet.png','detail_armor_face_profile.png','armor_a_back.png','armor_a_oblique_right.png'],'visualRemaining':['Hair remains stylized authored strand groups rather than a finished groom','Leaves/ribs/horns retain provisional ornament and attachment topology','Native deformation and user art acceptance untested']}
(root/'crown_clearance_review.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n');print(json.dumps(report,ensure_ascii=False),flush=True)
