import sys,json,hashlib
from pathlib import Path
import bpy
root=Path(__file__).resolve().parents[5]
sys.path.insert(0,str(root/'tools'))
from check_dark_seducer_material_graph import graph_signature
paths={
 'referenceScene':root/'docs/assets/dark_seducer/frame_fit_v7/armor_a_pose.blend',
 'candidateScene':root/'docs/assets/dark_seducer/frame_fit_v8/armor_a_pose.blend',
 'referenceProfile':root/'tools/body_assets/dark_seducer_frame_fit_v7.json',
 'candidateProfile':root/'tools/body_assets/dark_seducer_frame_fit_v8.json',
}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
before={key:sha(p) for key,p in paths.items()}
reference=json.loads(paths['referenceProfile'].read_text());current=json.loads(paths['candidateProfile'].read_text())
profileNames=[n for n in reference['materials'] if n not in {'Leather','Metal','Edge','Leather seam'}]
bpy.ops.wm.open_mainfile(filepath=str(paths['referenceScene']))
names=[m.name for m in bpy.data.materials if m.name not in {'Leather','Metal','Edge','Leather seam'}]
ref={n:graph_signature(bpy.data.materials[n]) for n in names}
referenceMissingProfileMaterials=sorted(set(profileNames)-set(names))
bpy.ops.wm.open_mainfile(filepath=str(paths['candidateScene']))
equal={n:graph_signature(bpy.data.materials[n])==ref[n] for n in names}
config={n:reference['materials'][n]==current['materials'][n] for n in profileNames}
details={n:reference['surfaceDetails'].get(n)==current['surfaceDetails'].get(n) for n in profileNames}
currentMissingProfileMaterials=sorted(n for n in profileNames if n not in bpy.data.materials)
assert referenceMissingProfileMaterials==currentMissingProfileMaterials
assert all(equal.values()) and all(config.values()) and all(details.values()),(equal,config,details)
unchanged=all(sha(p)==before[k] for k,p in paths.items());assert unchanged
result={'status':'PASS final protected material graphs equal V7','inputSha256':before,'materialGraphEquality':equal,'materialProfileEquality':config,'surfaceDetailEquality':details,'inputFilesUnchanged':unchanged,'unusedProfileMaterialsAbsentInBothScenes':referenceMissingProfileMaterials,'scope':'Exact material graph/default/link equality for all actual protected materials in saved A scenes, including body skin, source face materials, hair and continuous cloth; unused profile-only material names separately recorded. No geometry or runtime material validation.'}
output=root/'docs/assets/dark_seducer/frame_fit_v8/protected_material_graph_review.json';output.write_text(json.dumps(result,indent=2)+'\n')
print('PROTECTED_MATERIAL_REVIEW',output,flush=True)
