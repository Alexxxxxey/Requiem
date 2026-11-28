"""Two new above cameras of frozen V15 A; no mesh/material/light or source scene writes."""
import argparse,hashlib,json,sys
from pathlib import Path
import bpy
from mathutils import Vector
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');S=.0125
parser=argparse.ArgumentParser();parser.add_argument('--output-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v16/review_baseline');args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
folder=args.output_dir.resolve();folder.mkdir(parents=True,exist_ok=True)
source=ROOT/'docs/assets/dark_seducer/frame_fit_v15/armor_a_pose.blend';profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v15.json'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
source_sha=sha(source);profile_sha=sha(profile)
bpy.ops.wm.open_mainfile(filepath=str(source));scene=bpy.context.scene;camera=scene.camera
pixels=json.loads(profile.read_text())['review']['detailCanvasPixels'];views=[]
old_receipt=folder/'v15_above_render_receipt.json';old=json.loads(old_receipt.read_text()) if old_receipt.exists() else {}
for name,eye,target,scale in (('detail_armor_above_rear',[65,-70,215],[12,-3,82],30),('detail_armor_above_front',[110,115,168],[11,3,81],30)):
 camera.data.type='ORTHO';camera.data.ortho_scale=scale*S;camera.location=Vector(eye)*S;camera.rotation_euler=(Vector(target)*S-camera.location).to_track_quat('-Z','Y').to_euler();scene.render.resolution_x,scene.render.resolution_y=pixels
 output=folder/('v15_'+name+'.png')
 previous=next((row for row in old.get('views',[]) if row['name']==name),None)
 reusable=bool(previous and output.exists() and old.get('sourceSceneSha256')==source_sha and old.get('profileSha256')==profile_sha and previous['eyeNative']==eye and previous['targetNative']==target and previous['orthographicScaleNative']==scale and previous['canvasPixels']==pixels and previous['sha256']==sha(output))
 if not reusable:
  scene.render.filepath=str(output);bpy.context.view_layer.update();bpy.ops.render.render(write_still=True)
 views.append(dict(name=name,file=output.name,sha256=sha(output),eyeNative=eye,targetNative=target,orthographicScaleNative=scale,canvasPixels=pixels,hiddenArmSide=0,reusedUnchangedRender=reusable))
assert sha(source)==source_sha and sha(profile)==profile_sha
receipt=dict(status='RENDERED new rear-tip cameras of immutable V15 A',sourceScene=str(source),sourceSceneSha256=source_sha,profile=str(profile),profileSha256=profile_sha,checkerSha256=sha(Path(__file__)),views=views,sourceFilesUnchanged=True,scope='Only in-memory camera location/rotation/type/scale, render canvas and output filepath changed. Existing V15 geometry, pose, light, materials and visibility loaded directly; no rebuilding or saved source-scene writes.')
(folder/'v15_above_render_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');print('V15_ABOVE_BASELINE_READY',flush=True)
