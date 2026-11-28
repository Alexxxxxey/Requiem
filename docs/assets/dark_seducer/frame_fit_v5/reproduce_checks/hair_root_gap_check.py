import bpy,numpy as np,json,hashlib,argparse,sys
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
REPO=next(parent for parent in Path(__file__).resolve().parents if (parent/'tools/body_assets/dark_seducer_frame_fit_v5.json').is_file())
parser=argparse.ArgumentParser(description='Read-only actual root-cap signed skin depth and rim distance')
parser.add_argument('--study-dir',type=Path,default=Path(__file__).resolve().parent.parent)
parser.add_argument('--profile',type=Path,default=REPO/'tools/body_assets/dark_seducer_frame_fit_v5.json')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
root=args.study_dir.resolve();profile=args.profile.resolve();cfg=json.loads(profile.read_text())['geometry']['helmet'];scene=root/'armor_a_pose.blend';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();digest=sha(scene);S=.0125
build=json.loads((root/'armor_study_report.json').read_text());assert build['armorStudy']['profileSha256']==sha(profile)
bpy.ops.wm.open_mainfile(filepath=str(scene));bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
def arrays(obj):
 e=obj.evaluated_get(dg);m=bpy.data.meshes.new_from_object(e);m.calc_loop_triangles();v=np.asarray([e.matrix_world@p.co/S for p in m.vertices]);f=[tuple(t.vertices) for t in m.loop_triangles];bpy.data.meshes.remove(m);return v,f
hv,hf=arrays(bpy.data.objects[cfg['fitHeadObject']]);skin=BVHTree.FromPolygons(hv.tolist(),hf,all_triangles=True)
rv,rf=arrays(bpy.data.objects['Helmet / continuous brow and temple edge']);rim=BVHTree.FromPolygons(rv.tolist(),rf,all_triangles=True)
cv,cf=arrays(bpy.data.objects['Helmet / continuous pointed open crown']);crown=BVHTree.FromPolygons(cv.tolist(),cf,all_triangles=True)
results=[];radial_center=np.asarray(cfg['crownCenter'])
def signed_skin_margin(point):
 delta=point-radial_center;length=np.linalg.norm(delta);hit,n,index,distance=skin.ray_cast(Vector(radial_center),Vector(delta/length),cfg['fitRayLimit']);assert hit is not None;return float(length-distance)
for obj in sorted((o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('Hair /')),key=lambda x:x.name):
 v,f=arrays(obj);center=v[-2];points=np.vstack((v[:cfg['hairColumns']],center));row={'mesh':obj.name,'capCenterNative':center.tolist(),'headDistanceNative':min(skin.find_nearest(Vector(p))[3] for p in points),'rimDistanceNative':min(rim.find_nearest(Vector(p))[3] for p in points),'crownDistanceNative':min(crown.find_nearest(Vector(p))[3] for p in points)};margins=[signed_skin_margin(p) for p in points];row['minimumCapRadialSkinMarginNative']=min(margins);row['maximumCapRadialSkinMarginNative']=max(margins);row['capFullyInsideSkin']=max(margins)<-1e-5;results.append(row)
assert sha(scene)==digest
report={'status':'MEASURED actual closed root caps / no model mutation','profileSha256':sha(profile),'sceneSha256':digest,'sceneUnchanged':True,'checkerSha256':sha(Path(__file__)),'sourceBuildReportSha256':sha(root/'armor_study_report.json'),'capIdentification':'Tube first ring and penultimate vertex (authored first closed cap center), evaluated through saved scene modifiers','rootClearanceNative':cfg['hairRootClearance'],'allClosedCapsInsideSkin':all(row['capFullyInsideSkin'] for row in results),'results':results}
(root/'hair_root_gap_review.json').write_text(json.dumps(report,indent=2)+'\n')
for side in range(7):
 rows=[r for r in results if f'lock {side} /'in r['mesh']]
 print(side,'head range',min(r['headDistanceNative']for r in rows),max(r['headDistanceNative']for r in rows),'rim range',min(r['rimDistanceNative']for r in rows),max(r['rimDistanceNative']for r in rows))
