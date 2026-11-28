import bpy,sys,math
from pathlib import Path
from mathutils import Vector
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');S=.0125

import hashlib
_scene_path=Path('/Users/aleksey/Code/Requiem/Requiem/docs/assets/dark_seducer/frame_fit_v16/armor_t_pose.blend')
_scene_sha=hashlib.sha256(_scene_path.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'docs/assets/dark_seducer/frame_fit_v16/armor_t_pose.blend'))
scene=bpy.context.scene
clay=bpy.data.materials.new('Read-only diagnostic neutral clay');clay.use_nodes=True;p=clay.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(.18,.18,.18,1);p.inputs['Metallic'].default_value=0.;p.inputs['Roughness'].default_value=.52
scene.view_layers[0].material_override=clay
camera=scene.camera;camera.data.type='ORTHO';camera.data.ortho_scale=18*S
eye=Vector((120,-180,91))*S;target=Vector((12.3,-4.8,74.2))*S
camera.location=eye;camera.rotation_euler=(target-eye).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_x=1100;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.exposure=-.5
scene.world.use_nodes=True
world_background=scene.world.node_tree.nodes.get('Background')
if world_background:
 world_background.inputs['Color'].default_value=(.04,.04,.04,1)
 world_background.inputs['Strength'].default_value=.3
if scene.render.engine=='CYCLES':scene.cycles.samples=48
for obj in bpy.data.objects:
 if obj.type=='LIGHT':obj.hide_render=True
lightdata=bpy.data.lights.new('Diagnostic broad grazing key','AREA');light=bpy.data.objects.new('Diagnostic broad grazing key',lightdata);scene.collection.objects.link(light);light.location=Vector((48,-80,92))*S;light.rotation_euler=(target-light.location).to_track_quat('-Z','Y').to_euler();lightdata.energy=25;lightdata.shape='DISK';lightdata.size=38*S
filldata=bpy.data.lights.new('Diagnostic gentle fill','AREA');fill=bpy.data.objects.new('Diagnostic gentle fill',filldata);scene.collection.objects.link(fill);fill.location=Vector((-30,-50,65))*S;fill.rotation_euler=(target-fill.location).to_track_quat('-Z','Y').to_euler();filldata.energy=3;filldata.size=50*S
# Only the positive-X two-leaf assembly: no wrists or trim mask the actual surfaces.
for obj in bpy.data.objects:
 if obj.type in('MESH','CURVE'):
  obj.hide_render=not obj.name.startswith(('Hip 1 / curved leaf 0','Hip 1 / curved leaf 1'))
scene.render.filepath=str(Path(__file__).resolve().parent/'v16_rear_oblique_clay.png');bpy.ops.render.render(write_still=True)
bpy.data.objects['Hip 1 / curved leaf 0'].hide_render=True
scene.render.filepath=str(Path(__file__).resolve().parent/'v16_lower_only_clay.png');bpy.ops.render.render(write_still=True)
normal=bpy.data.materials.new('Read-only normal-direction diagnostic');normal.use_nodes=True
nodes=normal.node_tree.nodes;links=normal.node_tree.links;nodes.clear()
g=nodes.new('ShaderNodeNewGeometry');mul=nodes.new('ShaderNodeVectorMath');mul.operation='MULTIPLY';mul.inputs[1].default_value=(.5,.5,.5);add=nodes.new('ShaderNodeVectorMath');add.operation='ADD';add.inputs[1].default_value=(.5,.5,.5);emit=nodes.new('ShaderNodeEmission');output=nodes.new('ShaderNodeOutputMaterial')
links.new(g.outputs['Normal'],mul.inputs[0]);links.new(mul.outputs['Vector'],add.inputs[0]);links.new(add.outputs['Vector'],emit.inputs['Color']);links.new(emit.outputs['Emission'],output.inputs['Surface'])
scene.view_layers[0].material_override=normal
scene.view_settings.exposure=0
scene.render.filepath=str(Path(__file__).resolve().parent/'v16_lower_only_normals.png');bpy.ops.render.render(write_still=True)
bpy.data.objects['Hip 1 / curved leaf 0'].hide_render=False
scene.render.filepath=str(Path(__file__).resolve().parent/'v16_rear_oblique_normals.png');bpy.ops.render.render(write_still=True)
def diagnostic_view(name, eye_native, target_native, scale_native, visible_sides, tiers):
 global camera
 for obj in bpy.data.objects:
  if obj.type in ('MESH','CURVE'):
   obj.hide_render=not any(obj.name.startswith(f'Hip {side} / curved leaf {tier}') for side in visible_sides for tier in tiers)
 eye=Vector(eye_native)*S;target=Vector(target_native)*S
 camera.location=eye;camera.rotation_euler=(target-eye).to_track_quat('-Z','Y').to_euler();camera.data.ortho_scale=scale_native*S
 scene.view_layers[0].material_override=clay;scene.view_settings.exposure=-.5
 scene.render.filepath=str(Path(__file__).resolve().parent/f'v16_{name}_clay.png');bpy.ops.render.render(write_still=True)
 scene.view_layers[0].material_override=normal;scene.view_settings.exposure=0
 scene.render.filepath=str(Path(__file__).resolve().parent/f'v16_{name}_normals.png');bpy.ops.render.render(write_still=True)
diagnostic_view('upper_only',(120,-180,91),(12,0,79.5),20,(1,),(0,))
diagnostic_view('whole_side_right',(210,0,90),(11.5,0,75.5),28,(1,),(0,1))
light.location.x=-light.location.x;fill.location.x=-fill.location.x
for lamp in(light,fill):lamp.rotation_euler=(Vector((-11.5,0,75.5))*S-lamp.location).to_track_quat('-Z','Y').to_euler()
diagnostic_view('whole_side_left',(-210,0,90),(-11.5,0,75.5),28,(-1,),(0,1))
print('DIAGNOSTIC_VIEWS_DONE')

assert hashlib.sha256(_scene_path.read_bytes()).hexdigest()==_scene_sha,'Source scene changed during read-only review'
print('READ_ONLY_SOURCE_SHA',_scene_sha,flush=True)

import json
_audit_dir=Path(__file__).resolve().parent
_profile_path=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json'
_names=['v16_rear_oblique_clay.png', 'v16_lower_only_clay.png', 'v16_lower_only_normals.png', 'v16_rear_oblique_normals.png', 'v16_upper_only_clay.png', 'v16_upper_only_normals.png', 'v16_whole_side_right_clay.png', 'v16_whole_side_right_normals.png', 'v16_whole_side_left_clay.png', 'v16_whole_side_left_normals.png']
_context=dict(status='RENDERED actual final saved scene; individual inspection is recorded separately',sourceScene=str(_scene_path),sourceSceneSha256=_scene_sha,profileSha256=hashlib.sha256(_profile_path.read_bytes()).hexdigest(),scriptSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),renderedImageSha256={name:hashlib.sha256((_audit_dir/name).read_bytes()).hexdigest() for name in _names},sourceUnchanged=True)
(_audit_dir/'plate_surface_visual_audit_context.json').write_text(json.dumps(_context,indent=2)+'\n')
