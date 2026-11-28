"""Read-only finite-coordinate witness across every saved final authoring scene."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import bpy
import numpy as np

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
parser=argparse.ArgumentParser()
parser.add_argument('--study-dir',type=Path,required=True)
parser.add_argument('--profile',type=Path,required=True)
parser.add_argument('--profile-sha',required=True)
parser.add_argument('--renderer-sha',required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
study=args.study_dir.resolve(); profile=args.profile.resolve()
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
expected={str(profile):args.profile_sha,str(ROOT/'tools/blender_dark_seducer_blockout.py'):args.renderer_sha}
scenes=sorted(study.glob('*.blend'))
assert len(scenes)==7,[(p.name,p.stat().st_size) for p in scenes]
expected.update({str(p):digest(p) for p in scenes})
assert all(digest(Path(p))==sha for p,sha in expected.items())
result=dict(status='RUNNING',scope='All saved Blender MESH/CURVE raw geometry and actual evaluated world-coordinate vertices, object matrices and armature rest/pose matrices. Read-only finite numeric audit; does not certify collision-free full motion or native-game behavior.',frozenInputs=expected,scenes=[],nonfiniteScalarCount=0)
for scene in scenes:
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    deps=bpy.context.evaluated_depsgraph_get()
    row=dict(scene=scene.name,geometryObjects=0,rawVertexCount=0,evaluatedVertexCount=0,armatureCount=0,boneMatrixCount=0,nonfiniteScalarCount=0,failures=[])
    def check(values,label,obj):
        arr=np.asarray(values,dtype=np.float64)
        n=int(np.count_nonzero(~np.isfinite(arr)))
        if n:
            row['nonfiniteScalarCount']+=n
            row['failures'].append(dict(object=obj,label=label,nonfiniteScalarCount=n))
    for obj in bpy.data.objects:
        check(obj.matrix_world,'object matrix_world',obj.name)
        if obj.type in ('MESH','CURVE','SURFACE','FONT'):
            row['geometryObjects']+=1
            if obj.type=='MESH':
                raw=np.empty((len(obj.data.vertices),3),dtype=np.float64)
                obj.data.vertices.foreach_get('co',raw.ravel())
                check(raw,'raw mesh vertex coordinates',obj.name);row['rawVertexCount']+=len(raw)
            elif obj.type in ('CURVE','SURFACE'):
                for spline in obj.data.splines:
                    for point in spline.points:
                        check(point.co,'raw spline point',obj.name);row['rawVertexCount']+=1
                    for point in spline.bezier_points:
                        check([*point.co,*point.handle_left,*point.handle_right],'raw Bezier point and handles',obj.name);row['rawVertexCount']+=1
            evaluated=obj.evaluated_get(deps)
            mesh=evaluated.to_mesh()
            try:
                coords=np.empty((len(mesh.vertices),3),dtype=np.float64)
                mesh.vertices.foreach_get('co',coords.ravel())
                check(coords,'actual evaluated local vertices',obj.name)
                matrix=np.asarray(evaluated.matrix_world,dtype=np.float64)
                check(matrix,'evaluated matrix_world',obj.name)
                with np.errstate(over='ignore',invalid='ignore'):
                    world=coords@matrix[:3,:3].T+matrix[:3,3]
                check(world,'actual evaluated world vertices',obj.name)
                row['evaluatedVertexCount']+=len(coords)
            finally: evaluated.to_mesh_clear()
        if obj.type=='ARMATURE':
            row['armatureCount']+=1
            for bone in obj.data.bones:
                check(bone.matrix_local,'rest bone matrix_local',obj.name+'/'+bone.name);row['boneMatrixCount']+=1
            for bone in obj.pose.bones:
                check(bone.matrix,'pose bone matrix',obj.name+'/'+bone.name);row['boneMatrixCount']+=1
    row['status']='PASS all finite' if row['nonfiniteScalarCount']==0 else 'FAIL nonfinite values'
    result['scenes'].append(row);result['nonfiniteScalarCount']+=row['nonfiniteScalarCount']
    print('FINITE_SCENE',scene.name,row['status'],row['evaluatedVertexCount'],flush=True)
assert all(digest(Path(p))==sha for p,sha in expected.items())
result['inputFilesUnchanged']=True
result['status']='PASS all actual geometry and rig coordinates finite' if result['nonfiniteScalarCount']==0 else 'FAIL nonfinite geometry/rig coordinates'
result['totalEvaluatedVertexCount']=sum(row['evaluatedVertexCount'] for row in result['scenes'])
result['checkerSha256']=digest(Path(__file__))
out=study/'finite_mesh_review.json';out.write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(dict(status=result['status'],vertices=result['totalEvaluatedVertexCount'],output=str(out))),flush=True)
raise SystemExit(0 if result['status'].startswith('PASS') else 1)
