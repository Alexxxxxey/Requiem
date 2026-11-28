"""Render actual frozen Robert hand/foot UVs, original vs staged DDS colours.

Blender --background --python FILE -- --source-data PATH --component PATH
--output PATH. With --underwear --bed-poses, sample the actual installed bed
bank through the existing asset Python KF/FK helpers and preserve two hidden
loop snapshots. --rear-bed-views adds two posterior cameras to each bed case.
--pelvis-preview renders only eight matched A-pose hip views for shape review.
Authoring-only; no game profile, body or animation edits.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

# The optional same-file helper runs in the asset Python environment because
# Blender's bundled Python need not contain SciPy. It only samples the existing
# KF/FK utilities; Blender remains the renderer and pose_points owns skinning.
if '--bed-matrix-helper' not in sys.argv:
    import bpy
    from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]


def bed_pose_matrices(bones, bank):
    """Actual installed KF samples; no pose construction or new skinning math."""
    sys.path.insert(0,str(ROOT/'tools'))
    import numpy as np
    from test_sleep_variants import sampler
    from bake_furniture_contacts import rig_fk
    raw=bank.read_bytes();channels,keys,at=sampler(raw)
    bind={name:np.asarray(row['world']) for name,row in bones.items()}
    inverse={name:np.linalg.inv(matrix) for name,matrix in bind.items()}
    fk=rig_fk(bones);cases=[]
    for style,group in [('prone_side','requiembedsouth'),('supine','requiembedsouthsleep2')]:
        start,loop_start,loop_stop,stop=[keys[group+': '+marker] for marker in ('start','loop start','loop stop','stop')]
        for phase,stamp in [('entry65',start+.65*(loop_start-start)),
                            ('loop_mid',(loop_start+loop_stop)/2),
                            ('rise65',loop_stop+.65*(stop-loop_stop))]:
            world=fk({name:[at(name,channel,stamp) for channel in (0,1)] for name in channels})
            relative={name:(world[name]@inverse[name]).tolist() for name in bones}
            cases.append({'name':style+'_'+phase,'style':style,'phase':phase,'group':group,
                'time':float(stamp),'markers':dict(start=start,loopStart=loop_start,loopStop=loop_stop,stop=stop),
                'matrices':relative,'matricesSha256':hashlib.sha256(json.dumps(relative,sort_keys=True).encode()).hexdigest()})
    return {'bank':str(bank.resolve()),'bankSha256':hashlib.sha256(raw).hexdigest(),
        'boneCount':len(bones),'trackCount':len(channels),
        'sampler':'test_sleep_variants.sampler (native per-track cycle clocks)',
        'forwardKinematics':'bake_furniture_contacts.rig_fk',
        'relativeConvention':'world[bone] @ inverse(actual native body bind[bone]); no root/ground translation added',
        'bodyBindSha256':hashlib.sha256(json.dumps(bones,sort_keys=True).encode()).hexdigest(),
        'nativeGameScreenshot':False,'furnitureGeometry':False,'cases':cases}


def load_bed_pose_matrices(args,bones):
    bank=ROOT/'Animations/xbase_anim/requiem_bed.kf'
    if args.bed_pose_python:
        bind_path=args.output/'bed_pose_bind.json'
        bind_path.write_text(json.dumps(bones)+'\n')
        run=subprocess.run([str(args.bed_pose_python),str(Path(__file__).resolve()),
            '--bed-matrix-helper',str(bind_path.resolve()),str(bank.resolve())],
            capture_output=True,text=True)
        if run.returncode:
            raise RuntimeError('Existing bed KF/FK helper failed:\n'+run.stdout+'\n'+run.stderr)
        result=json.loads(run.stdout)
    else:
        try:result=bed_pose_matrices(bones,bank)
        except ModuleNotFoundError as error:
            raise RuntimeError('Bed pose sampling needs the existing NumPy/SciPy asset Python; '
                'pass --bed-pose-python /path/to/asset/python. No animation files were changed.') from error
    assert result['bankSha256']==hashlib.sha256(bank.read_bytes()).hexdigest(),'Bed bank changed during review'
    return result


def equivalent_coplanar_sheet(row):
    """Verify an actual native pair before using one two-sided Cycles sheet.

    OpenGL rejects the reverse triangle before depth testing. Cycles uses a
    transparent backface shader instead, and coincident reverse faces can
    wrongly shadow or skip each other. Only an exact pair with identical
    skinning and UVs is equivalent; retain native rows and every native vertex.
    """
    import numpy as np
    faces=np.asarray(row['faces'],dtype=int)
    if row['name']!='Tri Groin 1' or not row.get('renderState',{}).get('oneSided'):
        return row['faces'],None
    if not len(faces):return row['faces'],None
    vertices=np.asarray(row['vertices']);normals=np.asarray(row['normals']);uv=np.asarray(row['uv'])
    # A paired opaque base may be followed by actual closed-thickness strips.
    # Find and verify only that exact prefix; keep every solid-strip face.
    matches=np.flatnonzero(np.all(vertices==vertices[0],axis=1)&np.all(normals==-normals[0],axis=1))
    if not len(matches):return row['faces'],None
    count=int(matches[0])
    reverse=faces[0,::-1]+count
    matches=np.flatnonzero(np.all(faces==reverse,axis=1))
    if not len(matches):return row['faces'],None
    half=int(matches[0])
    if not half or len(faces)<2*half:return row['faces'],None
    if not np.array_equal(faces[half:2*half],faces[:half,::-1]+count):return row['faces'],None
    if faces[:half].min()<0 or faces[:half].max()>=count:return row['faces'],None
    assert len(vertices)>=2*count,'Native coplanar pair has incomplete vertices'
    for name,values in [('positions',vertices),('UVs',uv)]:
        np.testing.assert_array_equal(values[:count],values[count:2*count],
            err_msg='Native coplanar pair differs in '+name)
    np.testing.assert_array_equal(normals[:count],-normals[count:2*count],
        err_msg='Native coplanar pair normals are not exact opposites')
    for bone,entries in row['weights'].items():
        weights=np.zeros(len(vertices))
        for index,value in entries:weights[int(index)]=value
        np.testing.assert_array_equal(weights[:count],weights[count:2*count],
            err_msg='Native coplanar pair differs in skinning: '+bone)
    proof={'mesh':row['name'],'representation':'Verified native coplanar reverse-face pair rendered as its unchanged front sheet with a two-sided material',
        'reason':'Avoid Cycles transparent-backface self-occlusion artifacts; OpenGL culls backfaces before depth testing',
        'nativeVertexCount':len(vertices),'pairedSurfaceVertexCount':count,
        'nativeFaceCount':len(faces),'displayFaceCount':len(faces)-half,
        'pairedOuterFaceCount':half,'retainedSolidFaceCount':len(faces)-2*half,
        'positionsExact':True,'uvExact':True,'weightsExact':True,'normalsExactOpposite':True,
        'nativeFacesSha256':hashlib.sha256(json.dumps(row['faces'],separators=(',',':')).encode()).hexdigest(),
        'posedNormals':'Unchanged actual native outer normals, existing linear skinning; no geometric or pose-specific normal substitution'}
    return row['faces'][:half]+row['faces'][2*half:],proof


def rig_inspection_scene(scene, body, objects, poses):
    """Keep the fitted native shapes editable and put each measured pose on a frame."""
    import numpy as np
    from mathutils import Matrix
    from review_requiem_linen_wraps import pose_points

    armature = bpy.data.armatures.new('Robert bind')
    rig = bpy.data.objects.new('Garment fitting rig', armature)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, row in body['bones'].items():
        bone = armature.edit_bones.new(name)
        bone.tail = (0, 1, 0)
        bone.matrix = Matrix(row['world'])
        bone.length = 2
    for name, row in body['bones'].items():
        if row['parent']:
            armature.edit_bones[name].parent = armature.edit_bones[row['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    for obj, row in objects:
        obj.data.vertices.foreach_set('co', np.asarray(row['vertices'], dtype='f').ravel())
        obj.data.normals_split_custom_set_from_vertices(row['normals'])
        for name, entries in row['weights'].items():
            group = obj.vertex_groups.new(name=name)
            for index, weight in entries:
                group.add([index], weight, 'REPLACE')
        modifier = obj.modifiers.new('Native skin weights', 'ARMATURE')
        modifier.object = rig
        obj.data.update()
    # Use the evaluated Blender rest frames (native binds can contain tiny
    # float errors). Parent-relative basis reproduces the NIF linear skin.
    rest = {bone.name: bone.matrix_local.copy() for bone in armature.bones}
    receipt = []
    for frame, (name, deltas) in enumerate(poses.items(), start=1):
        target = {key: Matrix(delta) @ rest[key] for key, delta in deltas.items()}
        for bone in rig.pose.bones:
            key = bone.name
            basis = rest[key].inverted()
            if bone.parent:
                parent = bone.parent.name
                basis = basis @ rest[parent] @ target[parent].inverted()
            bone.matrix_basis = basis @ target[key]
            for prop in ('location', 'rotation_quaternion', 'scale'):
                bone.keyframe_insert(data_path=prop, frame=frame, group=key)
        scene.timeline_markers.new(name, frame=frame)
        scene.frame_set(frame)
        graph = bpy.context.evaluated_depsgraph_get()
        worst = 0.
        for obj, row in objects:
            verts = obj.evaluated_get(graph).data.vertices
            actual = np.empty(len(verts) * 3, dtype='f')
            verts.foreach_get('co', actual)
            error = np.linalg.norm(actual.reshape(-1, 3) - pose_points(row, deltas), axis=1)
            worst = max(worst, float(error.max()))
        if worst > .001:
            raise ValueError(f'Rig diverges from decoded NIF pose {name} by {worst}')
        receipt.append(dict(frame=frame, pose=name, maxVertexErrorNative=worst))
    scene.frame_end = len(poses)
    scene.frame_set(1)
    rig.hide_set(True)
    return receipt


def underwear_review(args):
    """Actual before/after native assemblies, sharing the frozen pose recipes."""
    sys.path.insert(0,str(ROOT/'tools'))
    import numpy as np
    from build_dark_seducer_blockout import export_body
    from review_requiem_linen_wraps import recipe_matrices,pose_points
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=40
    scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=900 if args.pelvis_preview else 1100;scene.render.resolution_percentage=100
    scene.view_settings.view_transform='Standard';scene.view_settings.look='None';scene.world.color=(.24,.24,.24)
    bodies={label:export_body(root/f'meshes/Requiem/bodies/robert_frame/{args.race}_f.nif',expected_mesh_count=None)
            for label,root in [('before',args.source_data),('after',args.component)]}
    if args.before_body_json:
        bodies['before']=json.loads(args.before_body_json.read_text())
    before_names={row['name'] for row in bodies['before']['meshes']}
    after_names={row['name'] for row in bodies['after']['meshes']}
    owned_prefix='Tri Groin 1 Requiem '
    native_names={name for name in before_names if not name.startswith(owned_prefix)}
    assert len(native_names)==17 and native_names=={name for name in after_names if not name.startswith(owned_prefix)}
    extra_names=after_names-native_names
    preview_unchanged=[]
    if args.pelvis_preview:
        assert bodies['before']['bones']==bodies['after']['bones'],'Pelvis preview changed the native rig'
        prior={row['name']:row for row in bodies['before']['meshes']}
        for row in bodies['after']['meshes']:
            if row['name']=='Tri Groin 1' or row['name'] in extra_names:continue
            old=prior[row['name']]
            for field in ('vertices','normals','uv','faces'):
                np.testing.assert_array_equal(row[field],old[field],
                    err_msg='Pelvis-only preview changed '+row['name']+' '+field)
            assert row['weights'].keys()==old['weights'].keys()
            for bone,entries in row['weights'].items():
                np.testing.assert_array_equal(entries,old['weights'][bone],
                    err_msg='Pelvis-only preview changed '+row['name']+' '+bone)
            preview_unchanged.append(row['name'])
        assert len(preview_unchanged)==16
    groups={};material_cache={};surface_representations=[]
    for label,body in bodies.items():
        objects=[];data_root=args.source_data if label=='before' else args.component
        for row in body['meshes']:
            display_faces,representation=equivalent_coplanar_sheet(row)
            if representation:surface_representations.append(dict(assembly=label,**representation))
            path=data_root/row['sourceTexture'].replace('\\','/')
            if label=='before' and args.before_cloth_texture and row['name'] in ('Tri Chest 1','Tri Groin 1'):
                path=args.before_cloth_texture
            cull=bool(row.get('renderState',{}).get('oneSided') and not representation)
            key=str(path.resolve())+(' [native backface culling]' if cull else ' [verified native coplanar pair]' if representation else '')
            if key not in material_cache:
                mat=bpy.data.materials.new(key);mat.use_nodes=True
                shader=mat.node_tree.nodes['Principled BSDF'];shader.inputs['Roughness'].default_value=1
                shader.inputs['Specular IOR Level'].default_value=0
                tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(path.resolve()),check_existing=True)
                mat.node_tree.links.new(tex.outputs['Color'],shader.inputs['Base Color']);material_cache[key]=mat
                if cull:
                    # Cycles otherwise shows both sides, which could conceal a
                    # missing native-facing surface in an under-hem review.
                    mat.use_backface_culling=True
                    geometry=mat.node_tree.nodes.new('ShaderNodeNewGeometry')
                    transparent=mat.node_tree.nodes.new('ShaderNodeBsdfTransparent')
                    mix=mat.node_tree.nodes.new('ShaderNodeMixShader')
                    mat.node_tree.links.new(geometry.outputs['Backfacing'],mix.inputs[0])
                    mat.node_tree.links.new(shader.outputs['BSDF'],mix.inputs[1])
                    mat.node_tree.links.new(transparent.outputs['BSDF'],mix.inputs[2])
                    output=mat.node_tree.nodes.get('Material Output')
                    mat.node_tree.links.new(mix.outputs[0],output.inputs['Surface'])
            mesh=bpy.data.meshes.new(label+' '+row['name']);mesh.from_pydata(row['vertices'],[],display_faces);mesh.update()
            obj=bpy.data.objects.new(mesh.name,mesh);scene.collection.objects.link(obj);mesh.materials.append(material_cache[key])
            if representation:
                # Keep the complete actual native topology in the inspection
                # file as well as its explicit, verified display equivalence.
                mesh['native_source_faces_json']=json.dumps(row['faces'],separators=(',',':'))
                mesh['native_surface_equivalence_json']=json.dumps(representation,sort_keys=True)
            if representation and representation.get('retainedSolidFaceCount'):
                solid=material_cache[key].copy();solid.name+=' [solid strips native culling]'
                solid.use_backface_culling=True
                nodes=solid.node_tree.nodes;links=solid.node_tree.links
                geometry=nodes.new('ShaderNodeNewGeometry');transparent=nodes.new('ShaderNodeBsdfTransparent')
                mix=nodes.new('ShaderNodeMixShader')
                links.new(geometry.outputs['Backfacing'],mix.inputs[0])
                links.new(nodes['Principled BSDF'].outputs['BSDF'],mix.inputs[1])
                links.new(transparent.outputs['BSDF'],mix.inputs[2])
                links.new(mix.outputs[0],nodes['Material Output'].inputs['Surface'])
                mesh.materials.append(solid)
                for polygon in mesh.polygons:
                    if polygon.index>=representation['pairedOuterFaceCount']:polygon.material_index=1
            uv=mesh.uv_layers.new(name='Actual native UV')
            for loop in mesh.loops:
                u,v=row['uv'][loop.vertex_index];uv.data[loop.index].uv=(u,1-v)
            for poly in mesh.polygons:poly.use_smooth=True
            objects.append((obj,row))
        groups[label]=objects
    def pose_objects(label,matrices,pose):
        for obj,row in groups[label]:
            points=pose_points(row,matrices)
            normals=np.zeros((len(row['vertices']),3));original=np.asarray(row['normals'])
            for bone,entries in row['weights'].items():
                if not entries:continue
                values=np.asarray(entries);ids=values[:,0].astype(int)
                normals[ids]+=(original[ids]@matrices[bone][:3,:3].T)*values[:,1,None]
            normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-10)
            assert np.isfinite(points).all() and np.isfinite(normals).all(),(label,pose,row['name'])
            for vertex,point in zip(obj.data.vertices,points):vertex.co=point
            obj.data.normals_split_custom_set_from_vertices(normals)
    recipes=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/candidate/form_study_report.json').read_text())
    recipes={row['pose']:row['recipe'] for row in recipes['formStudy']['poses']}
    extra_poses={}
    if args.extra_pose_profile:
        extra_poses=json.loads(args.extra_pose_profile.read_text())['poses']
        assert not set(extra_poses)&set(recipes)
        recipes.update(extra_poses)
    for name,loc,power,size in [('Key',(65,120,210),180000,120),('Fill',(-95,35,115),110000,100),('Rear',(30,-105,155),130000,100)]:
        light=bpy.data.lights.new(name,'AREA');light.energy=power;light.shape='DISK';light.size=size
        obj=bpy.data.objects.new(name,light);scene.collection.objects.link(obj);obj.location=loc
        obj.rotation_euler=(Vector((0,0,85))-obj.location).to_track_quat('-Z','Y').to_euler()
    camera=bpy.data.cameras.new('Matched garment camera');cam=bpy.data.objects.new('Camera',camera)
    scene.collection.objects.link(cam);scene.camera=cam;camera.type='ORTHO';camera.clip_end=1000
    review_scale=48 if args.pelvis_preview else 82
    review_target=(0,0,78) if args.pelvis_preview else (0,0,87)
    camera.ortho_scale=review_scale
    views=({'front':(0,300,78),'back':(0,-300,78),'rear_oblique':(190,-240,80),'side':(300,0,78)}
           if args.pelvis_preview else {'front':(0,300,89),'back':(0,-300,89),'side':(300,0,89),'oblique':(220,270,89)})
    images=[]
    for label,body in bodies.items():
        poses=['a'] if label=='before' or args.pelvis_preview else ['a','t','raised','stride','sit']
        if not args.pelvis_preview:poses+=list(extra_poses)
        for pose in poses:
            matrices=recipe_matrices(body,recipes[pose])
            for phase,objects in groups.items():
                for obj,row in objects:obj.hide_render=phase!=label
            pose_objects(label,matrices,pose)
            for view in (views if pose=='a' else ('front','oblique') if pose=='sit' else ('oblique',)):
                eye=views[view];target=review_target
                cam.location=eye;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
                file=f'{label}_{pose}_{view}.png';scene.render.filepath=str((args.output/file).resolve())
                bpy.ops.render.render(write_still=True);images.append(file)
    bed_review=None
    if args.bed_poses:
        assert bodies['before']['bones']==bodies['after']['bones'],'Bed comparison requires the same actual body bind'
        before_skin={row['name']:row for row in bodies['before']['meshes']
                     if row['name']!='Tri Chest 1' and not row['name'].startswith('Tri Groin 1')}
        after_skin={row['name']:row for row in bodies['after']['meshes']
                    if row['name']!='Tri Chest 1' and not row['name'].startswith('Tri Groin 1')}
        assert len(before_skin)==len(after_skin)==15 and before_skin.keys()==after_skin.keys()
        for name,before_row in before_skin.items():
            after_row=after_skin[name]
            for field in ('vertices','normals','uv','faces'):
                np.testing.assert_array_equal(np.asarray(before_row[field]),np.asarray(after_row[field]),
                    err_msg='Bed review changed the base body: '+name+' '+field)
            assert before_row['weights'].keys()==after_row['weights'].keys(),('Bed review changed body bones',name)
            for bone,entries in before_row['weights'].items():
                # Frozen comparison JSON has lists; the native decoder uses
                # tuples. Compare exact numeric contents, never container type
                # and never a tolerance that could conceal a body weight edit.
                np.testing.assert_array_equal(np.asarray(entries),np.asarray(after_row['weights'][bone]),
                    err_msg='Bed review changed base-body weights: '+name+' '+bone)
        bed_review=load_bed_pose_matrices(args,bodies['after']['bones'])
        bed_review.update(skinning='review_requiem_linen_wraps.pose_points; existing linear normal blend',
            cameraFocus='Posed Tri Groin 0 bounding-box centre, equal before/after',
            nativeBackfaceCulling=True,orthoScale=76,savedSnapshotCollections=[],
            posteriorViews=bool(args.rear_bed_views),
            bodyContactComparison='All15 base skin parts are exact in both assemblies and use the same matrices; skin-to-skin contact is a shared body baseline, not evidence of garment clearance')
        for case in bed_review['cases']:
            matrices={name:np.asarray(value) for name,value in case['matrices'].items()}
            targets={}
            for label in bodies:
                groin=next(row for row in bodies[label]['meshes'] if row['name']=='Tri Groin 0')
                points=pose_points(groin,matrices)
                targets[label]=(points.min(axis=0)+points.max(axis=0))*.5
            np.testing.assert_allclose(targets['before'],targets['after'],atol=1e-6)
            target=targets['after'];pelvis=matrices['Bip01 Pelvis'][:3,:3]
            side,front,longitudinal=(pelvis@np.asarray(axis) for axis in ((1,0,0),(0,1,0),(0,0,1)))
            bed_views={'oblique':front*.8+side*.55+longitudinal*.2,
                       'underhem':front*.35-side*.4-longitudinal*.85}
            if args.rear_bed_views:
                bed_views.update(rear_oblique=-front*.8+side*.55+longitudinal*.2,
                                 rear_underhem=-front*.35-side*.4-longitudinal*.85)
            case['cameraTarget']=target.tolist();case['cameraEyes']={}
            for label in bodies:
                for phase,objects in groups.items():
                    for obj,row in objects:obj.hide_render=phase!=label
                pose_objects(label,matrices,'bed_'+case['name'])
                for view,direction in bed_views.items():
                    eye=target+direction/np.linalg.norm(direction)*250
                    camera.ortho_scale=76;cam.location=eye
                    cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
                    case['cameraEyes'][view]=eye.tolist()
                    file=f'{label}_bed_{case["name"]}_{view}.png';scene.render.filepath=str((args.output/file).resolve())
                    bpy.ops.render.render(write_still=True);images.append(file)
                if label=='after' and case['phase']=='loop_mid':
                    name='Bed snapshot — current — '+case['style']+' loop midpoint'
                    collection=bpy.data.collections.new(name);scene.collection.children.link(collection)
                    collection.hide_viewport=True;collection.hide_render=True
                    collection['review_provenance']=json.dumps({key:case[key] for key in ('group','time','matricesSha256')})
                    collection['bank_sha256']=bed_review['bankSha256']
                    for obj,row in groups['after']:
                        clone=obj.copy();clone.data=obj.data.copy();clone.name=name+' / '+row['name']
                        clone.hide_render=False;collection.objects.link(clone)
                    assert len(collection.objects)==len(bodies['after']['meshes'])
                    bed_review['savedSnapshotCollections'].append(name)
    for image in bpy.data.images:
        if image.filepath:image.pack()
    # Leave a useful inspection scene: the current assembly in A-pose, with
    # the comparison assembly isolated and hidden rather than overlapping it.
    for label,objects in groups.items():
        collection=bpy.data.collections.new('Current linen wraps' if label=='after' else 'Previous underwear')
        scene.collection.children.link(collection)
        matrices=recipe_matrices(bodies[label],recipes['a'])
        pose_objects(label,matrices,'saved_a')
        for obj,row in objects:
            for owner in list(obj.users_collection):owner.objects.unlink(obj)
            collection.objects.link(obj)
            obj.hide_render=label!='after'
        collection.hide_viewport=label!='after'
    camera.ortho_scale=review_scale
    cam.location=views['rear_oblique' if args.pelvis_preview else 'oblique'];cam.rotation_euler=(Vector(review_target)-cam.location).to_track_quat('-Z','Y').to_euler()
    for obj in scene.objects:
        obj.select_set(False)
        if obj.type in ('LIGHT','CAMERA'):obj.hide_set(True)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type!='VIEW_3D':continue
            area.spaces.active.overlay.show_overlays=False
            area.spaces.active.shading.type='MATERIAL'
            region=area.spaces.active.region_3d;region.view_location=review_target if args.pelvis_preview else (0,0,75)
            region.view_rotation=cam.rotation_euler.to_quaternion();region.view_distance=110 if args.pelvis_preview else 175;region.view_perspective='ORTHO'
    rig_poses = []
    if args.rigged_scene:
        body = bodies['after']
        poses = {name: recipe_matrices(body, recipes[name])
                 for name in ('a', 'stride', 'wide_stride', 'sit') if name in recipes}
        if bed_review:
            poses.update({case['name']: {bone: np.asarray(value) for bone, value in case['matrices'].items()}
                          for case in bed_review['cases']})
        rig_poses = rig_inspection_scene(scene, body, groups['after'], poses)
    bpy.ops.wm.save_as_mainfile(filepath=str((args.output/'compact_linen_review.blend').resolve()), compress=args.rigged_scene)
    (args.output/'recipe.json').write_text(json.dumps({'images':images,'nativeGameScreenshot':False,
        'body':'Actual native assemblies; skin unchanged','poses':'Existing frozen Robert frame recipes',
        'camera':views,'target':list(review_target),'orthoScale':review_scale,'sourceAndAfterSameLight':True,
        'pelvisPreview':bool(args.pelvis_preview),'previewUnchangedParts':preview_unchanged,
        'savedScenePose':'a','savedSceneCurrentOnly':True,'bedPoses':bed_review,
        'nativeSurfaceRepresentations':surface_representations, 'editableRigFrames':rig_poses,
        'extraPoseProfile':str(args.extra_pose_profile) if args.extra_pose_profile else None,
        'additionalNativeShapes':sorted(extra_names),'nativePartCounts':{label:len(body['meshes']) for label,body in bodies.items()},
        'nativeAssemblySha256':{label:body['sha256'] for label,body in bodies.items()}},indent=2)+'\n')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source-data', type=Path, required=True)
    parser.add_argument('--component', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--race', default='im')
    parser.add_argument('--first-person-json',type=Path)
    parser.add_argument('--underwear',action='store_true')
    parser.add_argument('--rigged-scene',action='store_true',help='Keep native vertex groups and an editable armature with one reviewed pose per frame')
    parser.add_argument('--before-body-json',type=Path)
    parser.add_argument('--extra-pose-profile',type=Path,help='Optional own authoring stress poses in the existing recipe format')
    parser.add_argument('--before-cloth-texture',type=Path)
    parser.add_argument('--pelvis-preview',action='store_true',help='Eight matched A-pose pelvis images only; requires unchanged skin/upper and --underwear')
    parser.add_argument('--bed-poses',action='store_true',help='Actual installed KF bed entry/loop/rise samples; underwear review only')
    parser.add_argument('--rear-bed-views',action='store_true',help='Add two posterior views per actual bed case, 61 images total; requires --bed-poses')
    parser.add_argument('--bed-pose-python',type=Path,help='NumPy/SciPy asset Python for existing KF/FK utilities when Blender lacks SciPy')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    if args.bed_poses and not args.underwear:parser.error('--bed-poses requires --underwear')
    if args.rigged_scene and not args.underwear:parser.error('--rigged-scene requires --underwear')
    if args.pelvis_preview and not args.underwear:parser.error('--pelvis-preview requires --underwear')
    if args.pelvis_preview and args.bed_poses:parser.error('--pelvis-preview is an A-pose-only review; omit --bed-poses')
    if args.rear_bed_views and not args.bed_poses:parser.error('--rear-bed-views requires --bed-poses')
    args.output.mkdir(parents=True, exist_ok=True)
    if args.underwear:
        underwear_review(args);return
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    body = json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json').read_text())
    fp=json.loads(args.first_person_json.read_text()) if args.first_person_json else None
    if fp:body=fp['poses']['cast']
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    if fp:
        scene.cycles.samples=64
        scene.cycles.use_denoising=True
        scene.render.resolution_x=1920
        scene.render.resolution_y=1440
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.world.color = (.24, .24, .24)
    material = bpy.data.materials.new('Actual diffuse only; no new bump or specular')
    material.use_nodes = True
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value = 1
    shader.inputs['Specular IOR Level'].default_value = 0
    texture = material.node_tree.nodes.new('ShaderNodeTexImage')
    texture.interpolation = 'Linear'
    material.node_tree.links.new(texture.outputs['Color'], shader.inputs['Base Color'])
    for row in body['meshes']:
        if not any(word in row['name'].lower() for word in ('hand', 'wrist', 'forearm', 'ankle', 'foot')):
            continue
        mesh = bpy.data.meshes.new(row['name'])
        mesh.from_pydata(row['vertices'], [], row['faces'])
        mesh.update()
        obj = bpy.data.objects.new(row['name'], mesh)
        scene.collection.objects.link(obj)
        obj.data.materials.append(material)
        uv = mesh.uv_layers.new(name='Exact native UV, top-origin DDS converted for Blender')
        for loop in mesh.loops:
            u, v = row['uv'][loop.vertex_index]
            uv.data[loop.index].uv = (u, 1-v)
        for poly in mesh.polygons:
            poly.use_smooth = True
        mesh.normals_split_custom_set_from_vertices(row['normals'])
    for name, location, power, size in (
            ('Key', (25, 20, 180), 140000, 100),
            ('Fill', (-80, 40, 80), 90000, 90),
            ('Sole fill', (0, 10, -55), 18000, 50)):
        light = bpy.data.lights.new(name, 'AREA')
        light.energy, light.shape, light.size = power, 'DISK', size
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = location
        obj.rotation_euler = (Vector((0, 0, 65))-obj.location).to_track_quat('-Z', 'Y').to_euler()
    camera = bpy.data.cameras.new('Matched orthographic camera')
    cam = bpy.data.objects.new('Camera', camera)
    scene.collection.objects.link(cam)
    scene.camera = cam
    camera.type = 'ORTHO'
    camera.clip_end = 1000
    camera.clip_start = .05
    views = {
        'hand_back': ((54, -4, 160), (54, 1, 110), 22),
        'hand_palm': ((54, 1, 60), (54, 1, 110), 22),
        'feet': ((0, 48, 38), (0, 8, 3), 38),
        'soles': ((0, 8, -55), (0, 8, 1), 38),
    }
    if fp:
        views={name:(row['eye'],row['target'],None) for name,row in fp['views'].items()}
        camera.type='PERSP'
        camera.angle=math.radians(60)
    paths = {
        'before': (args.source_data/f'textures/Requiem/bodies/robert_frame/{args.race}_f.dds' if fp else args.source_data/f'Textures/bbr/{args.race}_f.dds'),
        'after': args.component/f'textures/Requiem/bodies/robert_frame/{args.race}_f{("_hands" if fp else "")}.dds',
    }
    for label, path in paths.items():
        texture.image = bpy.data.images.load(str(path.resolve()), check_existing=False)
        for view, (eye, target, scale) in views.items():
            if fp:
                for row in fp['poses'][view]['meshes']:
                    obj=bpy.data.objects[row['name']]
                    for vertex,point in zip(obj.data.vertices,row['vertices']):vertex.co=point
                    obj.data.normals_split_custom_set_from_vertices(row['normals'])
            cam.location = eye
            cam.rotation_euler = (Vector(target)-cam.location).to_track_quat('-Z', 'Y').to_euler()
            if scale:camera.ortho_scale = scale
            scene.render.filepath = str((args.output/f'{args.race}_{view}_{label}.png').resolve())
            bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=str((args.output/f'{args.race}_texture_review.blend').resolve()))
    (args.output/f'{args.race}_recipe.json').write_text(json.dumps({
        'body': 'actual Robert FP mesh/UV with KF skinning' if fp else 'frozen6158, original mesh/UV/custom normals',
        'paths': {key: str(value) for key, value in paths.items()},
        'views': views, 'pose': 'actual shipped cast + native idlespell KF' if fp else 'native bind T',
        'shader': 'identical diffuse only, no bump, no specular',
        'nativeGame': 'not a native screenshot'}, indent=2)+'\n')


if __name__ == '__main__':
    if '--bed-matrix-helper' in sys.argv:
        index=sys.argv.index('--bed-matrix-helper')
        bones=json.loads(Path(sys.argv[index+1]).read_text())
        print(json.dumps(bed_pose_matrices(bones,Path(sys.argv[index+2]))))
    else:main()
