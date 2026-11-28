"""Two new cameras of frozen V14 A; no mesh/material/light or source scene writes."""
import argparse,hashlib,json,sys
from pathlib import Path
import bpy
from mathutils import Vector
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');S=.0125
parser=argparse.ArgumentParser();parser.add_argument('--output-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v15/review_baseline');args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
folder=args.output_dir.resolve();folder.mkdir(parents=True,exist_ok=True)
source=ROOT/'docs/assets/dark_seducer/frame_fit_v14/armor_a_pose.blend';profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v14.json'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
source_sha=sha(source);profile_sha=sha(profile)
bpy.ops.wm.open_mainfile(filepath=str(source));scene=bpy.context.scene;camera=scene.camera
pixels=json.loads(profile.read_text())['review']['detailCanvasPixels'];views=[]
for name,side in (('detail_armor_plate_rear_tip',1),('detail_armor_plate_rear_tip_left',-1)):
 eye=[105*side,-43,76];target=[12.5*side,-4.8,74.5];scale=9
 camera.data.type='ORTHO';camera.data.ortho_scale=scale*S;camera.location=Vector(eye)*S;camera.rotation_euler=(Vector(target)*S-camera.location).to_track_quat('-Z','Y').to_euler();scene.render.resolution_x,scene.render.resolution_y=pixels
 output=folder/('v14_'+name+'.png');scene.render.filepath=str(output);bpy.context.view_layer.update();bpy.ops.render.render(write_still=True)
 views.append(dict(name=name,file=output.name,sha256=sha(output),eyeNative=eye,targetNative=target,orthographicScaleNative=scale,canvasPixels=pixels,hiddenArmSide=0))
assert sha(source)==source_sha and sha(profile)==profile_sha
receipt=dict(status='RENDERED new rear-tip cameras of immutable V14 A',sourceScene=str(source),sourceSceneSha256=source_sha,profile=str(profile),profileSha256=profile_sha,checkerSha256=sha(Path(__file__)),views=views,sourceFilesUnchanged=True,scope='Only in-memory camera location/rotation/type/scale, render canvas and output filepath changed. Existing V14 geometry, pose, light, materials and visibility loaded directly; no rebuilding or saved source-scene writes.')
(folder/'v14_rear_tip_render_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');print('V14_REAR_TIP_BASELINE_READY',flush=True)
