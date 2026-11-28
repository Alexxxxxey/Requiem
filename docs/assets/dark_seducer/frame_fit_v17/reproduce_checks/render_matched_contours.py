"""Read-only matched contour review of the actual saved V16/V17 T scenes.

No reconstruction, mesh deformation, material substitution or source save.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
S=.0125
parser=argparse.ArgumentParser()
parser.add_argument('--study-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v17')
parser.add_argument('--profile',type=Path,default=ROOT/'tools/body_assets/dark_seducer_frame_fit_v17.json')
parser.add_argument('--baseline-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v16')
parser.add_argument('--baseline-profile',type=Path,default=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json')
a=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
study=a.study_dir.resolve();baseline=a.baseline_dir.resolve();study.mkdir(parents=True,exist_ok=True);(study/'review_baseline').mkdir(exist_ok=True)
scenes={'V16':baseline/'armor_t_pose.blend','V17':study/'armor_t_pose.blend'}
profiles={'V16':a.baseline_profile.resolve(),'V17':a.profile.resolve()}
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
for path in (*scenes.values(),*profiles.values()):assert path.is_file(),('Missing actual saved review input',str(path))
source_pins={str(path):digest(path) for path in (*scenes.values(),*profiles.values())}
recipes=[
 ('front',[0,220,79],[0,0,76],43),
 ('profile',[220,-20,80],[0,0,76],43),
 ('oblique',[115,180,95],[0,0,76],43),
 ('back',[0,-220,79],[0,0,76],43),
]
canvas=[1200,1200]
lights=[
 ('Matched contour key',[55,90,145],60,65),
 ('Matched contour fill',[-45,-25,120],22,70),
 ('Matched contour rim',[15,-70,130],32,55),
]
receipt=dict(status='RUNNING read-only matched actual saved T-scene review',
 scope='Actual saved V16/V17 geometry and original armor material graphs. Equal camera, lighting and framing per pair. No mesh reconstruction, paint-over or contour fitting; not contact/native/user artistic acceptance.',
 sourceScenes={model:dict(file=str(path),sha256=source_pins[str(path)]) for model,path in scenes.items()},
 profiles={model:dict(file=str(path),sha256=source_pins[str(path)]) for model,path in profiles.items()},
 scriptSha256=digest(Path(__file__)),canvasPixels=canvas,views=[],hiddenStateExplicit={},
 geometryVisibilityPolicy='Preserve original per-object geometry hide_render flags. No arms or suspension hidden; T-pose arms lie outside the hip crop.',
 studio=dict(lights=[dict(name=n,locationNative=p,energy=e,sizeNative=s) for n,p,e,s in lights],
  exposure=-.7,worldColor=[.05,.05,.05,1],worldStrength=.30,cyclesSamples=32),
 inputFilesUnchanged=None)
output=study/'contour_comparison_render_receipt.json'
def flush():output.write_text(json.dumps(receipt,indent=2)+'\n')
flush();view_settings=None
for model,scene_path in scenes.items():
 bpy.ops.wm.open_mainfile(filepath=str(scene_path));scene=bpy.context.scene
 # Take color-management settings from the immutable V16 scene and apply
 # exactly those to the second actual model; both receive the same exposure.
 if view_settings is None:
  view_settings={key:getattr(scene.view_settings,key) for key in ('view_transform','look','gamma')}
  receipt['studio']['colorManagement']=view_settings
 for key,value in view_settings.items():setattr(scene.view_settings,key,value)
 scene.view_settings.exposure=-.7
 receipt['hiddenStateExplicit'][model]=sorted(obj.name for obj in bpy.data.objects if obj.type in('MESH','CURVE') and obj.hide_render)
 for obj in bpy.data.objects:
  if obj.type=='LIGHT':obj.hide_render=True
 world=bpy.data.worlds.new('Matched actual contour review world');world.use_nodes=True
 bg=world.node_tree.nodes.get('Background');bg.inputs['Color'].default_value=(.05,.05,.05,1);bg.inputs['Strength'].default_value=.30;scene.world=world
 target=Vector((0,0,76))*S
 for name,loc,energy,size in lights:
  data=bpy.data.lights.new(name,'AREA');lamp=bpy.data.objects.new(name,data);scene.collection.objects.link(lamp)
  lamp.location=Vector(loc)*S;lamp.rotation_euler=(target-lamp.location).to_track_quat('-Z','Y').to_euler();data.energy=energy;data.size=size*S
 camera=scene.camera;assert camera is not None;camera.data.type='ORTHO'
 scene.render.engine='CYCLES';scene.cycles.samples=32
 scene.render.resolution_x=canvas[0];scene.render.resolution_y=canvas[1];scene.render.resolution_percentage=100
 scene.render.film_transparent=False;scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA'
 for name,eye,focus,scale in recipes:
  camera.location=Vector(eye)*S;target=Vector(focus)*S;camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.ortho_scale=scale*S
  relative=Path('review_baseline')/f'v16_contour_{name}.png' if model=='V16' else Path(f'contour_{name}.png')
  path=study/relative;scene.render.filepath=str(path);bpy.ops.render.render(write_still=True)
  receipt['views'].append(dict(model=model,name=name,file=relative.as_posix(),sha256=digest(path),eyeNative=eye,targetNative=focus,orthographicScaleNative=scale,canvasPixels=canvas))
  flush();print('MATCHED_ACTUAL_CONTOUR_VIEW',model,name,path,flush=True)
 assert digest(scene_path)==source_pins[str(scene_path)],('Source scene changed',model)
assert all(digest(Path(path))==value for path,value in source_pins.items()),'A read-only model/profile input changed'
for name,_,_,_ in recipes:
 rows=[row for row in receipt['views'] if row['name']==name];assert len(rows)==2
 for key in ('name','eyeNative','targetNative','orthographicScaleNative','canvasPixels'):assert rows[0][key]==rows[1][key]
receipt['inputFilesUnchanged']=True;receipt['status']='RENDERED matched actual saved T scenes; individual inspection remains separate';flush()
print('MATCHED_ACTUAL_CONTOURS_DONE',output,flush=True)
