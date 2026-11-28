"""Finish the selected V4 portrait with licensed MakeHuman hair and a baked neck material.

Run in Blender, passing --profile tools/body_assets/breton_head_finish_v5.json.
The user-selected body/head coordinates and both expression keys stay exact.
"""
import argparse,hashlib,json,math,sys
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[1]

def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def smooth(x):
 x=np.clip(x,0,1);return x*x*(3-2*x)
def arrays(obj):return np.asarray([tuple(v.co) for v in obj.data.vertices],dtype=np.float32)
def image_array(image):
 data=np.empty(len(image.pixels),np.float32);image.pixels.foreach_get(data);return data.reshape(image.size[1],image.size[0],4)
def sample(image,uv):
 h,w,_=image.shape;x=(uv[0]%1)*w-.5;y=(uv[1]%1)*h-.5;ix=int(math.floor(x));iy=int(math.floor(y));a=x-ix;b=y-iy
 return (1-b)*((1-a)*image[iy%h,ix%w,:3]+a*image[iy%h,(ix+1)%w,:3])+b*((1-a)*image[(iy+1)%h,ix%w,:3]+a*image[(iy+1)%h,(ix+1)%w,:3])
def bake(objects,name,path,size):
 image=bpy.data.images.new(name,width=size,height=size,alpha=False);image.colorspace_settings.name='sRGB'
 for obj in objects:
  for material in obj.data.materials:
   tree=material.node_tree;bs=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED');out=next(n for n in tree.nodes if n.type=='OUTPUT_MATERIAL');old=out.inputs['Surface'].links[0].from_socket;em=tree.nodes.new('ShaderNodeEmission');colour=bs.inputs['Base Color']
   if colour.is_linked:tree.links.new(colour.links[0].from_socket,em.inputs['Color'])
   else:em.inputs['Color'].default_value=colour.default_value
   tree.links.new(em.outputs[0],out.inputs['Surface']);node=tree.nodes.new('ShaderNodeTexImage');node.image=image;tree.nodes.active=node;material['bake_restore_socket']=old.node.name
 bpy.ops.object.select_all(action='DESELECT')
 for obj in objects:obj.select_set(True)
 bpy.context.view_layer.objects.active=objects[0];bpy.context.scene.render.bake.margin=12;bpy.ops.object.bake(type='EMIT',use_clear=True)
 image.filepath_raw=str(path);image.file_format='PNG';image.save();image.pack()
 for obj in objects:
  for material in obj.data.materials:
   tree=material.node_tree;bs=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED');out=next(n for n in tree.nodes if n.type=='OUTPUT_MATERIAL');tree.links.new(bs.outputs['BSDF'],out.inputs['Surface'])
 return image

def main():
 parser=argparse.ArgumentParser();parser.add_argument('--profile',type=Path,required=True);args=parser.parse_args(sys.argv[sys.argv.index('--')+1:]);profile=json.loads(args.profile.read_text());out=ROOT/profile['output'];out.mkdir(parents=True,exist_ok=True)
 source=ROOT/profile['sourceBlend'];assert digest(source)==profile['sourceBlendSha256'];bpy.ops.wm.open_mainfile(filepath=str(source));originals={o.name:arrays(o).copy() for o in bpy.data.objects if o.type=='MESH'};head=bpy.data.objects['Breton · MakeHuman V4'];neck=bpy.data.objects['Tri Neck'];old_keys={k.name:np.asarray([tuple(v.co) for v in k.data],dtype=np.float32) for k in head.data.shape_keys.key_blocks};original_polys={o.name:[list(p.vertices) for p in o.data.polygons] for o in bpy.data.objects if o.type=='MESH'}
 scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True;scene.render.resolution_x=700;scene.render.resolution_y=800;scene.render.resolution_percentage=100;scene.world.color=(.26,.26,.26);scene.view_settings.view_transform='AgX'
 # Project the existing skin pigment at the actual V4 collar; never move a body vertex.
 neck.data.calc_loop_triangles();triangles=list(neck.data.loop_triangles);tree=BVHTree.FromPolygons([neck.matrix_world@v.co for v in neck.data.vertices],[tuple(t.vertices) for t in triangles],all_triangles=True);nimg=next(n.image for n in neck.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE');hmat=head.data.materials[0].copy();head.data.materials[0]=hmat;htex=next(n for n in hmat.node_tree.nodes if n.type=='TEX_IMAGE');ni=image_array(nimg);hi=image_array(htex.image);huv=head.data.uv_layers.active;uv_by_vertex={l.vertex_index:np.array(huv.data[l.index].uv) for l in head.data.loops};attr=head.data.color_attributes.new(name='Requiem collar material match',type='FLOAT_COLOR',domain='POINT');weights=[];ratios=[]
 head.data.calc_loop_triangles();neck_normals=np.asarray([tuple(v.normal) for v in neck.data.vertices]);head_normal_rows=np.zeros((len(head.data.vertices),3));head_normal_count=np.zeros(len(head.data.vertices))
 for loop in head.data.loops:head_normal_rows[loop.vertex_index]+=np.array(head.data.corner_normals[loop.index].vector);head_normal_count[loop.vertex_index]+=1
 head_normal_rows/=np.maximum(head_normal_count,1)[:,None];normal_overrides=[]
 for i,v in enumerate(head.data.vertices):
  p=head.matrix_world@v.co;nearest,normal,index,distance=tree.find_nearest(p);w=float((1-smooth((distance-.002)/.012))*(1-smooth((p.z-1.515)/.035))) if nearest else 0.;ratio=np.ones(3)
  if w>0:
   tri=triangles[index];xyz=np.array([neck.matrix_world@neck.data.vertices[j].co for j in tri.vertices]);ab=np.stack((xyz[1]-xyz[0],xyz[2]-xyz[0]),axis=1);bc=np.linalg.lstsq(ab,np.array(nearest)-xyz[0],rcond=None)[0];bary=np.array([1-bc.sum(),*bc]);uv=bary@np.array([neck.data.uv_layers.active.data[j].uv for j in tri.loops]);target=sample(ni,uv);current=sample(hi,uv_by_vertex[i]);target_normal=bary@neck_normals[list(tri.vertices)];target_normal/=np.linalg.norm(target_normal);head_normal_rows[i]=(1-w)*head_normal_rows[i]+w*target_normal;normal_overrides.append({'index':i,'normalBlend':head_normal_rows[i].tolist()});ratio=np.clip(target/np.maximum(current,.015),.55,1.8)**2.2;ratio=1+w*(ratio-1)
  attr.data[i].color=(*ratio,1);weights.append(w);ratios.append(ratio.tolist())
 head_normal_rows/=np.maximum(np.linalg.norm(head_normal_rows,axis=1)[:,None],1e-12);head.data.normals_split_custom_set_from_vertices(head_normal_rows);(out/'head_shading.json').write_text(json.dumps({'scope':'Collar normals only; geometry/expression coordinates unchanged','overrides':normal_overrides}))
 nodes=hmat.node_tree.nodes;colour=nodes.new('ShaderNodeVertexColor');colour.layer_name=attr.name;mix=nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;hmat.node_tree.links.new(htex.outputs['Color'],mix.inputs[1]);hmat.node_tree.links.new(colour.outputs['Color'],mix.inputs[2]);bs=nodes.get('Principled BSDF');hmat.node_tree.links.new(mix.outputs[0],bs.inputs['Base Color']);head_image=bake([head],'Breton V5 matched collar',out/'head_albedo.png',2048);head_image_node=nodes.new('ShaderNodeTexImage');head_image_node.image=head_image;hmat.node_tree.links.new(head_image_node.outputs['Color'],bs.inputs['Base Color'])
 # Fit licensed MakeHuman geometry, keeping its original strand texture and alpha.
 mh=profile['makehumanHair'];fit=json.loads((ROOT/mh['fitGeometry']).read_text());controls=np.load(ROOT/mh['fitControls']);np.testing.assert_allclose(arrays(head)[controls['indices']],controls['target'],rtol=0,atol=7e-8)
 collection=bpy.data.collections.new('MakeHuman fitted hair');scene.collection.children.link(collection);mesh=bpy.data.meshes.new('MakeHuman bob01 fitted');mesh.from_pydata(fit['vertices'],[],[[x[0] for x in face] for face in fit['faces']]);mesh.update();obj=bpy.data.objects.new('Breton MakeHuman bob01',mesh);collection.objects.link(obj);uv=mesh.uv_layers.new(name='UVMap')
 for poly,face in zip(mesh.polygons,fit['faces']):
  for loop,ref in zip(poly.loop_indices,face):uv.data[loop].uv=fit['uv'][ref[1]]
 config=profile['hairFit'];head.data.calc_loop_triangles();scalp=BVHTree.FromPolygons([head.matrix_world@v.co for v in head.data.vertices],[tuple(t.vertices) for t in head.data.loop_triangles],all_triangles=True)
 for vertex in mesh.vertices:
  p=np.array(vertex.co)
  for _ in range(config['fitIterations']):
   near,normal,idx,distance=scalp.find_nearest(Vector(p));signed=(Vector(p)-near).dot(normal)
   if signed>=config['scalpClearanceMeters'] or distance>config['maximumProjectionDistanceMeters']:break
   p=np.array(near+normal*config['scalpClearanceMeters'])
  vertex.co=p
 for poly in mesh.polygons:poly.use_smooth=True
 hair=[obj];hair_image=bpy.data.images.load(str(ROOT/mh['diffuse']),check_existing=True);hair_image.pack();hairmat=bpy.data.materials.new('MakeHuman bob01 strand albedo');hairmat.use_nodes=True;bs=hairmat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.72;bs.inputs['Specular IOR Level'].default_value=.15;node=hairmat.node_tree.nodes.new('ShaderNodeTexImage');node.image=hair_image;hairmat.node_tree.links.new(node.outputs['Color'],bs.inputs['Base Color']);hairmat.node_tree.links.new(node.outputs['Alpha'],bs.inputs['Alpha']);hairmat.surface_render_method='DITHERED';hairmat.use_backface_culling=False
 exported=[]
 for obj in hair:
  obj.data.materials.clear();obj.data.materials.append(hairmat);obj.data.calc_loop_triangles();tri=np.asarray([t.vertices for t in obj.data.loop_triangles]);uv=obj.data.uv_layers.active
  # Split UV corners before native export, preserving all shared geometric normals.
  rows=[];faces=[];lookup={}
  for t in obj.data.loop_triangles:
   f=[]
   for vi,li in zip(t.vertices,t.loops):
    st=uv.data[li].uv;key=(vi,float(st.x),float(st.y))
    if key not in lookup:
     lookup[key]=len(rows);v=obj.data.vertices[vi];rows.append([*v.co,*v.normal,st.x,1-st.y,1,1,1,1])
    f.append(lookup[key])
   faces.append(f)
  exported.append({'name':obj.name,'vertices':rows,'faces':faces})
 (out/'hair_geometry.json').write_text(json.dumps({'source':profile['makehumanHair']['asset'],'meshes':exported}))
 for name,v in originals.items():assert np.array_equal(arrays(bpy.data.objects[name]),v),name;assert [list(p.vertices) for p in bpy.data.objects[name].data.polygons]==original_polys[name],name
 for k in head.data.shape_keys.key_blocks:assert np.array_equal(np.asarray([tuple(v.co) for v in k.data],dtype=np.float32),old_keys[k.name]),k.name
 proof={'status':'PASS original V4 body/head/neck/expressions exact','sourceBlend':profile['sourceBlend'],'sourceSha256':digest(source),'preservedMeshes':list(originals),'preservedKeys':list(old_keys),'collarMaterialVertices':int(np.count_nonzero(weights)),'hairParts':[{'name':x['name'],'vertices':len(x['vertices']),'faces':len(x['faces'])} for x in exported],'vanillaHairUsed':False};(out/'authoring_verification.json').write_text(json.dumps(proof,indent=2)+'\n')
 # Keep the full V4 figure, and use consistent portrait cameras for native-style review.
 for obj in list(bpy.data.objects):
  if obj.type in ('LIGHT','CAMERA'):bpy.data.objects.remove(obj,do_unlink=True)
 for name,loc,power,size in [('Key',(-2,-3,3),180,3),('Fill',(2,-2,1.7),80,2),('Rim',(0,2,2.3),100,2)]:
  light=bpy.data.lights.new(name,'AREA');light.energy=power;light.shape='DISK';light.size=size;o=bpy.data.objects.new(name,light);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1.57))-o.location).to_track_quat('-Z','Y').to_euler()
 cam=bpy.data.cameras.new('Breton portrait');camera=bpy.data.objects.new('Breton portrait',cam);scene.collection.objects.link(camera);scene.camera=camera;cam.type='ORTHO';cam.ortho_scale=.34;target=Vector((0,-.01,1.565))
 for name,angle in [('front',0),('oblique',38),('profile',90),('back',180)]:
  t=math.radians(angle);camera.location=(.9*math.sin(t),-.9*math.cos(t),1.58);camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler();scene.render.filepath=str(out/f'portrait_{name}.png');bpy.ops.render.render(write_still=True)
 camera.location=(0,-.9,1.58);camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler();bpy.ops.object.select_all(action='DESELECT')
 for area in bpy.context.screen.areas:
  if area.type=='VIEW_3D':area.spaces.active.region_3d.view_location=(0,0,1.0);area.spaces.active.region_3d.view_distance=2.4
 bpy.ops.wm.save_as_mainfile(filepath=str(out/'Breton_Robert_V5.blend'));print(json.dumps(proof))
if __name__=='__main__':main()
