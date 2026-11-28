import argparse,bpy,json,hashlib,sys
import numpy as np
from pathlib import Path
from mathutils import Vector
p=argparse.ArgumentParser();p.add_argument('--scene',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);a.output.mkdir(parents=True,exist_ok=True)
hashfile=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();before=hashfile(a.scene);bpy.ops.wm.open_mainfile(filepath=str(a.scene));graph=bpy.context.evaluated_depsgraph_get();S=.0125
head=bpy.data.objects['HEAD / CC0 female foundation + own character fit']
def surface(o):
 e=o.evaluated_get(graph);m=e.to_mesh();v=np.array([tuple(e.matrix_world@x.co) for x in m.vertices])/S;e.to_mesh_clear();return v
hv=surface(head);body_objects=[o for o in bpy.data.collections['Body reference'].objects if o.type=='MESH'];body=np.concatenate([surface(o) for o in body_objects])
profile=json.loads(a.profile.read_text());hs=json.loads((Path.cwd()/profile['geometry']['head']['sourceMesh']).read_text());src=np.array(hs['vertices']);chin_id=next(i for i,pv in enumerate(hs['vertexProvenance']) if pv.get('sourceVertex')==732);chin=np.array(head.matrix_world@head.data.vertices[chin_id].co)/S;raw=np.array([tuple(head.matrix_world@x.co) for x in head.data.vertices])/S
cranial_ids=np.flatnonzero((src[:,1]>=7.1)&(src[:,1]<=7.5));cranial=raw[cranial_ids]
rig=bpy.data.objects['Robert source bone reference'] if 'Robert source bone reference' in bpy.data.objects else next(o for o in bpy.data.objects if o.type=='ARMATURE')
clav=[np.array(rig.matrix_world@rig.pose.bones[n].head)/S for n in ('Bip01 L Clavicle','Bip01 R Clavicle')];clav_z=float(np.mean([v[2] for v in clav]));foot=float(body[:,2].min());crown=float(hv[:,2].max());chinz=float(chin[2]);headH=crown-chinz;stature=crown-foot
result=dict(sourceScene=str(a.scene),sourceSceneSha256=before,method='Read-only actual evaluated saved meshes; no helmet/hair/armor or shoes in stature; chin is retained source anatomical vertex732 found by provenance; inner clavicle height is a skeleton proxy, not a clinical landmark',units='native; optional preview meter conversion .0125 is an authoring scale',headCrownZ=crown,chinPointNative=chin.tolist(),headHeightNative=headH,footZ=foot,statureNative=stature,headCountsInStature=stature/headH,innerClavicleHeightZ=clav_z,chinToInnerClavicleVerticalNative=chinz-clav_z,chinToInnerClavicleRelativeHead=(chinz-clav_z)/headH,cranialBandWidthNative=float(np.ptp(cranial[:,0])),cranialBandSourceY=[7.1,7.5],headOverallEarInclusiveWidthNative=float(np.ptp(hv[:,0])),headDepthNative=float(np.ptp(hv[:,1])),headScaleXYZNative=profile['geometry']['head']['scaleXYZNative'],sourceSceneModified=False)
# Neutral whole figure: original source underwear visible; no source-file change.
for o in bpy.data.collections['Armor'].objects:o.hide_render=True
for o in body_objects:o.hide_render=False
for o in body_objects:
 if o.name.endswith((' / Tri Chest 1',' / Tri Groin 1')):
  mat=bpy.data.materials.new('Diagnostic opaque source underwear '+o.name);mat.use_nodes=True;sh=mat.node_tree.nodes.get('Principled BSDF');sh.inputs['Base Color'].default_value=(.025,.028,.035,1);sh.inputs['Roughness'].default_value=.8;o.data.materials.clear();o.data.materials.append(mat)
scene=bpy.context.scene;scene.cycles.samples=16;scene.render.resolution_x=1200;scene.render.resolution_y=1600;scene.render.resolution_percentage=100
for name,eye in (('front',(0,300,70)),('profile',(300,0,70))):
 cam=scene.camera;cam.data.type='ORTHO';cam.data.ortho_scale=160*S;cam.location=Vector(eye)*S;cam.rotation_euler=(Vector((0,1,70))*S-cam.location).to_track_quat('-Z','Y').to_euler();scene.render.filepath=str(a.output/('figure_'+name+'.png'));bpy.ops.render.render(write_still=True)
 result.setdefault('renders',[]).append(dict(file=scene.render.filepath,sha256=hashfile(Path(scene.render.filepath)),eyeNative=eye,targetNative=[0,1,70],orthographicScaleNative=160,canvas=[1200,1600]))
assert hashfile(a.scene)==before
(a.output/'measurements.json').write_text(json.dumps(result,indent=2)+'\n');print('PROPORTIONS_MEASURED',json.dumps({k:result[k] for k in ('headHeightNative','statureNative','headCountsInStature','chinToInnerClavicleVerticalNative','chinToInnerClavicleRelativeHead','cranialBandWidthNative')}))
