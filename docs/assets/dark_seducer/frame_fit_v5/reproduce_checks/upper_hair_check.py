"""Read-only actual head / full-helmet contact review with explicit tiny buried roots."""
from pathlib import Path
import bpy,numpy as np,json,hashlib,argparse,sys,math
from mathutils import Vector,geometry
from mathutils.bvhtree import BVHTree
parser=argparse.ArgumentParser()
REPO=next(parent for parent in Path(__file__).resolve().parents if (parent/'tools/body_assets/dark_seducer_frame_fit_v5.json').is_file())
parser.add_argument('--study-dir',type=Path,default=Path(__file__).resolve().parent.parent)
parser.add_argument('--profile',type=Path,default=REPO/'tools/body_assets/dark_seducer_frame_fit_v5.json')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
root=args.study_dir.resolve();profile=args.profile.resolve()
cfg=json.loads(profile.read_text())['geometry']['helmet'];S=.0125
sha=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
build=json.loads((root/'armor_study_report.json').read_text())
assert build['armorStudy']['profileSha256']==sha(profile),'Profile must match saved study build'
scene=root/'armor_a_pose.blend';digest=sha(scene)
bpy.ops.wm.open_mainfile(filepath=str(scene));bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get()
def arrays(obj):
    evaluated=obj.evaluated_get(dg);data=bpy.data.meshes.new_from_object(evaluated)
    data.calc_loop_triangles()
    vertices=np.asarray([evaluated.matrix_world@p.co/S for p in data.vertices])
    faces=np.asarray([tuple(t.vertices) for t in data.loop_triangles],dtype=int)
    bpy.data.meshes.remove(data)
    return vertices,faces
head_vertices,head_faces=arrays(bpy.data.objects[cfg['fitHeadObject']])
head=BVHTree.FromPolygons(head_vertices.tolist(),head_faces.tolist(),all_triangles=True)
center=np.asarray(cfg['crownCenter']);cache={}
def covered(point):
    q=point-center;length=np.linalg.norm(q)
    if length<1e-8:return True
    phi=math.acos(np.clip(q[2]/length,-1,1))
    angle=abs(math.degrees(math.atan2(q[0],q[1])))
    return phi<=np.interp(angle,cfg['crownAnglesDegrees'],cfg['crownLimits'])
def skin_margin(point):
    delta=point-center;length=np.linalg.norm(delta)
    if length<1e-8:return None
    direction=delta/length;key=tuple(round(float(x),6) for x in direction)
    if key not in cache:
        hit,normal,index,distance=head.ray_cast(Vector(center),Vector(direction),cfg['fitRayLimit'])
        cache[key]=None if hit is None else float(distance)
    return None if cache[key] is None else length-cache[key]
def intersections(vertices,faces,target_vertices,target_faces,target):
    tree=BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)
    pairs=tree.overlap(target);hits=[]
    for hair_index,target_index in pairs:
        one=vertices[faces[hair_index]];two=target_vertices[target_faces[target_index]]
        for triangle,other in ((one,two),(two,one)):
            for j in range(3):
                origin=Vector(triangle[j]);delta=Vector(triangle[(j+1)%3])-origin
                length=delta.length
                if length<1e-8:continue
                hit=geometry.intersect_ray_tri(Vector(other[0]),Vector(other[1]),Vector(other[2]),delta.normalized(),origin,True)
                if hit is not None and 1e-5<(hit-origin).length<length-1e-5:
                    hits.append({'hairTriangle':int(hair_index),'targetTriangle':int(target_index),
                                 'pointNative':list(hit),'crownCoveredDirection':bool(covered(np.array(hit)))})
                    break
            else:continue
            break
    return len(pairs),hits
helmet=[]
for obj in sorted((obj for obj in bpy.context.scene.objects if obj.type in ('MESH','CURVE') and obj.name.startswith('Helmet') and not obj.hide_render),key=lambda obj:obj.name):
    vertices,faces=arrays(obj)
    helmet.append((obj.name,vertices,faces,BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)))
rows=[]
for obj in sorted((obj for obj in bpy.context.scene.objects if obj.type=='MESH' and obj.name.startswith('Hair /')),key=lambda obj:obj.name):
    vertices,faces=arrays(obj);columns=cfg['hairColumns']
    assert (len(vertices)-2)%columns==0,'Expected actual closed authored tube topology'
    # Permit only the closed first cap and the first two short strips connecting rings0/1/2.
    # Negative root clearance is intentional scalp growth. Do not exclude the
    # rest of the head or all crown-covered hair from the collision report.
    allow_buried_root=cfg['hairRootClearance']<0
    root_vertex=(np.arange(len(vertices))<3*columns)|(np.arange(len(vertices))==len(vertices)-2)
    root_face=np.all(root_vertex[faces],axis=1)
    if not allow_buried_root:root_vertex[:]=False;root_face[:]=False
    root_center=vertices[-2]
    root_rings=np.asarray([vertices[k*columns:(k+1)*columns].mean(axis=0) for k in range(3)])
    root_section_length=float(np.linalg.norm(np.diff(root_rings,axis=0),axis=1).sum())
    assert not allow_buried_root or root_section_length<=.5,'Declared buried root section must remain shorter than .5 native'
    negative_examples=[];root_negative_examples=[];minimum=math.inf;root_negative=0
    probes=[(point,bool(root_vertex[i])) for i,point in enumerate(vertices)]
    probes.extend((vertices[face].mean(axis=0),bool(root_face[i])) for i,face in enumerate(faces))
    for point,permitted in probes:
        margin=skin_margin(point)
        if margin is None:continue
        if not permitted:minimum=min(minimum,margin)
        if margin<-.01:
            example={'pointNative':point.tolist(),'radialMarginNative':float(margin)}
            if permitted:
                root_negative+=1
                if len(root_negative_examples)<12:root_negative_examples.append(example)
            elif len(negative_examples)<12:negative_examples.append(example)
    pairs,head_hits=intersections(vertices,faces,head_vertices,head_faces,head)
    buried_hits=[hit for hit in head_hits if root_face[hit['hairTriangle']]]
    exposed_hits=[hit for hit in head_hits if not root_face[hit['hairTriangle']]]
    helmet_rows=[]
    for name,target_vertices,target_faces,tree in helmet:
        candidates,hits=intersections(vertices,faces,target_vertices,target_faces,tree)
        if candidates or hits:
            helmet_rows.append({'mesh':name,'bvhOverlapCandidates':candidates,
                                'crossings':hits[:30],'crossingCount':len(hits)})
    rows.append({'mesh':obj.name,'evaluatedVertices':len(vertices),'evaluatedTriangles':len(faces),
                 'rootRegion':{'permitted':allow_buried_root,'firstTwoStripsAxisLengthNative':root_section_length,'permittedStrips':2,'maximumPermittedLengthNative':.5,
                               'maximumDistanceFromCapCenterNative':float(np.linalg.norm(vertices[root_vertex]-root_center,axis=1).max()) if allow_buried_root else 0.,
                               'vertexCount':int(root_vertex.sum()),'triangleCount':int(root_face.sum())},
                 'minimumExposedRadialSkinMarginNative':None if minimum==math.inf else float(minimum),
                 'exposedSkinPenetrationExamples':negative_examples,
                 'buriedRootNegativeSkinProbeCount':root_negative,'buriedRootSkinProbeExamples':root_negative_examples,
                 'headBvhOverlapCandidates':pairs,'headFiniteCrossingCount':len(head_hits),
                 'headBuriedRootCrossingCount':len(buried_hits),'headBuriedRootCrossings':buried_hits[:12],
                 'headExposedCrossingCount':len(exposed_hits),'headExposedCrossings':exposed_hits[:20],
                 'crownCrossings':helmet_rows})
assert sha(scene)==digest
summary={'hairMeshes':len(rows),'headExposedCrossings':sum(row['headExposedCrossingCount'] for row in rows),
         'exposedSkinPenetrationMeshes':sum(bool(row['exposedSkinPenetrationExamples']) for row in rows),
         'headBuriedRootCrossings':sum(row['headBuriedRootCrossingCount'] for row in rows),
         'buriedRootNegativeSkinProbes':sum(row['buriedRootNegativeSkinProbeCount'] for row in rows),
         'maximumPermittedRootSectionLengthNative':max(row['rootRegion']['firstTwoStripsAxisLengthNative'] for row in rows),
         'helmetTargets':len(helmet),'helmetCrossings':sum(sum(item['crossingCount'] for item in row['crownCrossings']) for row in rows)}
report={'status':'MEASURED / actual hair/head/full-helmet geometry; buried first cap/two short strips separated from exposed hair',
        'sceneSha256':digest,'sceneUnchanged':True,'profileSha256':sha(profile),
        'sourceBuildReportSha256':sha(root/'armor_study_report.json'),'checkerSha256':sha(Path(__file__)),
        'rootDefinition':'Only the first closed cap and two first actual strips between rings0/1/2 (bounded to .5 native total length) are allowed to enter skin, and only when hairRootClearance<0. Actual length/count and every crossing are reported. No exclusion for the rest of the crown-covered head. All helmet triangles have zero exclusions.',
        'skinProbeToleranceNative':.01,'helmetTargetMeshes':[item[0] for item in helmet],
        'summary':summary,'results':rows}
(root/'upper_hair_actual_check.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(summary,indent=2),flush=True)
