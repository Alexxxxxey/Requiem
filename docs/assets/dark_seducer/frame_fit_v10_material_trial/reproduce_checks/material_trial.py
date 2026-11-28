"""Read-only V9 geometry comparison for the opt-in V10 woven textile shader."""
from pathlib import Path
import sys,json,hashlib,copy,math
import bpy
import numpy as np
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[5]
sys.path.insert(0,str(ROOT/'tools'))
import blender_dark_seducer_blockout as renderer
from check_dark_seducer_material_graph import graph_signature
from verify_requiem_body_scene import verify_owned_armor_material
OUT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'docs/assets/dark_seducer/frame_fit_v9/armor_a_pose.blend'
PROFILE=ROOT/'tools/body_assets/dark_seducer_frame_fit_v9.json'
SETTINGS=OUT/'textile_sections.json'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
pins={str(p.relative_to(ROOT)):sha(p) for p in [SOURCE,PROFILE,SETTINGS]}
profile=json.loads(PROFILE.read_text());cfg=json.loads(SETTINGS.read_text())['surfaceDetails']
current=copy.deepcopy(profile);current['surfaceDetails'].update(cfg)
current['geometry']['skirt']['fabricUV']={'name':'Garment weave','referenceRadiusNative':12.0}
(OUT/'material_profile.json').write_text(json.dumps(current,indent=2)+'\n')

def geometry():
 result={}
 for obj in bpy.data.objects:
  if obj.type!='MESH':continue
  payload={'vertices':[tuple(v.co) for v in obj.data.vertices], 'faces':[tuple(p.vertices) for p in obj.data.polygons], 'weights':[[[obj.vertex_groups[g.group].name,g.weight] for g in v.groups] for v in obj.data.vertices], 'objectMatrix':[list(row) for row in obj.matrix_world]}
  result[obj.name]=hashlib.sha256(json.dumps(payload,sort_keys=True).encode()).hexdigest()
 return result

bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
before=geometry();protected={m.name:graph_signature(m) for m in bpy.data.materials if m.name not in cfg}
scene=bpy.context.scene
scene.render.image_settings.file_format='PNG'
scene.render.resolution_percentage=100
views=[('skirt_front',(0,220,79),(0,0,76),43,(1200,1100)),('skirt_back',(0,-220,79),(0,0,76),43,(1200,1100)),('textile_close',(0,210,81),(0,12,75),11,(1200,1100)),('figure_front',(0,360,70),(0,1,70),160,(1500,1400))]
images=[]
def render(label):
 for name,eye,target,scale,canvas in views:
  cam=scene.camera;cam.location=Vector(eye)*renderer.S
  cam.rotation_euler=(Vector(target)*renderer.S-cam.location).to_track_quat('-Z','Y').to_euler()
  cam.data.type='ORTHO';cam.data.ortho_scale=scale*renderer.S
  scene.render.resolution_x,scene.render.resolution_y=canvas
  path=OUT/(label+'_'+name+'.png');scene.render.filepath=str(path)
  bpy.ops.render.render(write_still=True)
  images.append({'file':path.name,'sha256':sha(path),'materialVersion':label,'camera':{'eyeNative':eye,'targetNative':target,'orthographicScaleNative':scale,'canvasPixels':canvas}})
if '--reuse-reference' in sys.argv:
 old=json.loads((OUT/'material_trial_review.json').read_text())
 assert old['inputSha256'][str(SOURCE.relative_to(ROOT))]==sha(SOURCE)
 assert old['inputSha256'][str(PROFILE.relative_to(ROOT))]==sha(PROFILE)
 for entry in old['images']:
  if entry['materialVersion']=='v9':
   assert sha(OUT/entry['file'])==entry['sha256']
   images.append(entry)
 assert len(images)==len(views)
else:render('v9')
renderer.ARMOR_PROFILE=current;renderer.MATERIALS={}
for name in cfg:
 source=bpy.data.materials[name]
 source.name='Legacy comparison / '+name
 mat=renderer.material(name,current['materials'][name]['color'],current['materials'][name]['metallic'],current['materials'][name]['roughness'])
 renderer.MATERIALS[name]=mat
 renderer.armor_textile_surface(name,cfg[name])
 for obj in bpy.data.objects:
  if obj.type!='MESH':continue
  for slot in obj.material_slots:
   if slot.material==source:slot.material=mat
for obj in bpy.data.objects:
 if obj.type!='MESH' or not obj.name.startswith('Skirt /'):continue
 uv=obj.data.uv_layers.get('Garment weave') or obj.data.uv_layers.new(name='Garment weave')
 for poly in obj.data.polygons:
  angles=[];values=[]
  for index in poly.loop_indices:
   x,y,z=obj.data.vertices[obj.data.loops[index].vertex_index].co/renderer.S
   t=max(0.,(profile['geometry']['skirt']['z'][1]-z)/profile['geometry']['skirt']['depthSpan'])
   cy=profile['geometry']['skirt']['centerY']*math.exp(-profile['geometry']['skirt']['taperRate']*t)
   angle=math.atan2(x,y-cy);angles.append(angle);values.append(z)
  first=angles[0]
  for index,angle,z in zip(poly.loop_indices,angles,values):
   angle=first+(angle-first+math.pi)%(2*math.pi)-math.pi
   uv.data[index].uv=(angle*12.*renderer.S,z*renderer.S)
for name in cfg:verify_owned_armor_material(renderer.MATERIALS[name],current['materials'][name],cfg[name],renderer.S)
assert geometry()==before,'Material-only trial changed source geometry/weights'
assert all(graph_signature(bpy.data.materials[name])==signature for name,signature in protected.items())
render('v10')
scene['materialTrial']='V9 geometry, V10 cloth shader and physical rest-space weave UV only'
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'material_trial.blend'))
assert all(sha(ROOT/path)==value for path,value in pins.items())
receipt={'candidateSceneSha256':sha(OUT/'material_trial.blend'),'status':'PASS material-only frozen geometry and protected graph checks; visual inspection separate','inputSha256':pins,'geometryPositionsFacesFullWeightsAndObjectMatricesEqual':True,'protectedMaterialGraphEquality':{name:True for name in protected},'uvOnlyChange':'Added Garment weave rest-space chart on Skirt meshes; no geometry/UV change outside cloth','images':images,'scope':'Actual V9 saved geometry rendered with both shaders and identical cameras/light; not native material export or V10 final geometry acceptance','sourceSceneUnchanged':True}
(OUT/'material_trial_review.json').write_text(json.dumps(receipt,indent=2)+'\n')
print('MATERIAL_TRIAL_DONE',OUT,flush=True)
