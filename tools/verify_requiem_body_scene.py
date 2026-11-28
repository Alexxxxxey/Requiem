"""Run in Blender to verify shared Fit body and its separate armor consumer.

Checks stored source/target shape keys, UVs/weights and static GLB roundtrip.
This is not an animation/deformation or complete surface-clearance test.
"""
import argparse
from datetime import date
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dark_seducer_body_input_checks as body_input_checks
from dark_seducer_plate_chart import get_plate_grid_shape


def verify_surface_material(mat, profile, texture_hashes, role):
    """Check the active shader chain, not merely loaded/packed image datablocks."""
    shader=mat.node_tree.nodes['Principled BSDF']
    def linked(socket):
        assert len(socket.links)==1,(mat.name,socket.name,'Missing actual material link')
        return socket.links[0].from_node
    def bitmap(node,key,colorspace):
        assert node.bl_idname=='ShaderNodeTexImage' and node.image is not None
        image=node.image
        assert image.packed_file is not None,(mat.name,key,'Bitmap is not packed')
        digest=hashlib.sha256(image.packed_file.data).hexdigest()
        assert digest==texture_hashes[key],(key,'Wrong actual shader image')
        assert image.colorspace_settings.name==colorspace
        assert node.extension=='REPEAT'
        assert not node.inputs['Vector'].is_linked,'Use the exact existing active UV coordinates, no extra mapping scale'
        if key.startswith('skin'):assert list(image.size)==[profile['skinBake']['resolution']]*2
        return digest
    parameters=profile['materials'][role]
    tint=linked(shader.inputs['Base Color'])
    assert tint.bl_idname=='ShaderNodeMixRGB' and tint.blend_type=='MULTIPLY'
    assert abs(tint.inputs[0].default_value-1)<1e-7
    assert np.max(abs(np.asarray(tint.inputs[2].default_value[:3])-parameters['baseColor']))<1e-7
    color_key='skinBaseColor' if role=='skin' else 'linenBaseColor'
    bitmap(linked(tint.inputs[1]),color_key,'sRGB')
    bump=linked(shader.inputs['Normal'])
    assert bump.bl_idname=='ShaderNodeBump'
    strength='microBumpStrength' if role=='skin' else 'bumpStrength'
    distance='microBumpDistanceNative' if role=='skin' else 'bumpDistanceNative'
    assert abs(bump.inputs['Strength'].default_value-parameters[strength])<1e-7
    assert abs(bump.inputs['Distance'].default_value-parameters[distance]*.0125)<1e-7
    bitmap(linked(bump.inputs['Height']),'skinMicroHeight' if role=='skin' else 'linenBaseColor','Non-Color' if role=='skin' else 'sRGB')
    if role=='skin':bitmap(linked(shader.inputs['Roughness']),'skinRoughness','Non-Color')
    else:
        assert not shader.inputs['Roughness'].is_linked
        assert abs(shader.inputs['Roughness'].default_value-parameters['roughness'])<1e-7
    assert mat.use_backface_culling and mat['nativeOneSided']
    return {'material':mat.name,'role':role,'baseColorBitmapActuallyLinked':True,
            'roughnessBitmapActuallyLinked':role=='skin','bumpHeightBitmapActuallyLinked':True,
            'packedImageHashesMatch':True,'UVMappingUnchanged':True}


def verify_direct_study(directory,surface_profile=None,frame_input=None):
    """Read back staged meshes and editable weighted poses, never native proof."""
    root=Path(__file__).resolve().parents[1]
    directory=directory.resolve()
    if surface_profile is not None:surface_profile=surface_profile.resolve()
    surface=surface_profile is not None
    frame=frame_input is not None
    assert not (surface and frame)
    if frame:
        frame_input=frame_input.resolve()
        frame_root=root/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1'
        assert directory in (frame_root/'source',frame_root/'candidate')
        assert frame_input==frame_root/('source_body.json' if directory.name=='source' else 'body.json')
    profile=json.loads(surface_profile.read_text()) if surface else None
    body_path=frame_input if frame else (root/profile['bodyJson']).resolve() if surface else directory/'body.json'
    body=json.loads(body_path.read_text())
    if frame:
        assert body['bodyAsset']['frameOnly']
        comparison=body['bodyAsset']['comparison']
    digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
    body_sha=digest(body_path)
    reports=([directory/'form_study_report.json'] if frame else [directory/'review/surface_study_report.json'] if surface else
             [directory/'full_body/anatomy_study_report.json',directory/'form_review/form_study_report.json'])
    garments=None
    texture_hashes={}
    for path in reports:
        report=json.loads(path.read_text())
        assert report['studyInputJsonSha256']==body_sha,(path,'Stale body input')
        if frame:
            assert report['sourceFrameComparison']['comparisonSettings']==comparison
            assert report['sourceFrameComparison']['previewClothingCalled'] is False
            assert report['sourceFrameComparison']['rendererClothingClearanceApplied'] is False
            assert report['sourceFrameComparison']['diagnosticBandApplied'] is False
            assert report['formStudy']['sourceFrameOnly']
        if surface:
            assert not report['surfaceStudy']['clayFitTrial'],'A clay fit trial is not a final textured surface build'
            assert report['surfaceStudy']['profileSha256']==digest(surface_profile)
            garments_path=(root/profile['garmentsJson']).resolve()
            assert report['surfaceStudy']['garmentsSha256']==digest(garments_path)
            garments=json.loads(garments_path.read_text())
            assert garments['sourceBodySha256']==body_sha==profile['bodyJsonSha256']
            texture_hashes={row['key']:row['sha256'] for row in report['surfaceStudy']['textures']}
            assert set(texture_hashes)=={'skinBaseColor','skinRoughness','skinMicroHeight','linenBaseColor'}
            for key,expected in texture_hashes.items():assert digest(root/profile['textures'][key])==expected
    scenes=(sorted(directory.glob('form_*_pose.blend')) if frame else sorted((directory/'review').glob('surface_*_pose.blend')) if surface else
            sorted((directory/'full_body').glob('anatomy_*_pose.blend'))+
            sorted((directory/'form_review').glob('form_*_pose.blend'))+
            sorted((directory/'deep_elbow_review').glob('form_*_pose.blend')))
    viewer=directory/('surface_full_body_view.blend' if surface else 'form_full_body_view.blend')
    if viewer.exists():scenes.append(viewer)
    if frame:
        assert len(scenes)==6 and viewer in scenes,'Five actual poses plus A viewer required'
        assert {p.stem[len('form_'):-len('_pose')] for p in scenes if p!=viewer}=={'t','a','raised','stride','sit'}
    else:
        assert len(scenes)>=(8 if surface else 10),'Complete editable pose set required'
    if surface:
        assert {path.stem[len('surface_'):-len('_pose')] for path in scenes if path!=viewer}=={
            't','a','down','raised','closefeet','stride','sit','squat'},'Eight complete actual editable poses required'
        assert viewer in scenes,'Portable default viewer required'
    snapshot={str(path):digest(path) for path in [body_path,*reports,*scenes]}
    checks=[]
    maximum_position=maximum_weight=maximum_uv=maximum_bone_head=0.
    normal_exceptions={}
    material_checks=[]
    garment_checks=[]
    for path in scenes:
        bpy.ops.wm.open_mainfile(filepath=str(path.resolve()))
        scene=bpy.context.scene
        assert scene.cycles.transparent_max_bounces>=64
        if 'formStudyInputSha256' in scene:
            assert scene['formStudyInputSha256']==body_sha
        if frame:
            assert scene['formStudySourceFrameOnly']
        if surface:
            assert scene['surfaceStudyMaterialProfileSha256']==digest(surface_profile)
            assert scene['surfaceStudyGarmentsSha256']==digest(garments_path)
        rig=bpy.data.objects['Robert reference rig — authoring only']
        assert len(rig.data.bones)==len(body['bones'])
        for name,row in body['bones'].items():
            error=float(np.max(np.abs(np.asarray(rig.data.bones[name].head_local)/.0125-np.asarray(row['world'])[:3,3])))
            maximum_bone_head=max(maximum_bone_head,error)
            assert error<.00003,(path,name,error)
        movements={}
        hands=[]
        for row in body['meshes']:
            if frame:
                matches=[obj for obj in bpy.data.collections['Body reference'].objects if obj.type=='MESH' and obj.name.endswith(' / '+row['name'])]
                assert len(matches)==1
                obj=matches[0]
            else:obj=bpy.data.objects['Requiem Fit / '+row['name']]
            assert obj.data.shape_keys is None
            actual=np.asarray([v.co[:] for v in obj.data.vertices])/.0125
            error=float(np.max(np.abs(actual-np.asarray(row['vertices']))))
            maximum_position=max(maximum_position,error)
            assert error<.00003,(path,row['name'],error)
            assert [list(face.vertices) for face in obj.data.polygons]==row['faces']
            for bone,rows in row['weights'].items():
                error=max((abs(obj.vertex_groups[bone].weight(i)-weight) for i,weight in rows),default=0.)
                maximum_weight=max(maximum_weight,error)
                assert error<1e-7,(path,row['name'],bone,error)
            uv=obj.data.uv_layers['Source UV'].data
            assert obj.data.uv_layers.active.name=='Source UV' and obj.data.uv_layers['Source UV'].active_render
            error=max(float(np.max(np.abs(np.asarray(uv[loop.index].uv[:])-row['uv'][loop.vertex_index])))
                      for loop in obj.data.loops)
            maximum_uv=max(maximum_uv,error)
            assert error<1e-7
            if row['renderState']['oneSided']:
                mat=obj.data.materials[0]
                assert mat.use_backface_culling and mat['nativeOneSided']
            supplied=np.asarray(row['normals'])[[loop.vertex_index for loop in obj.data.loops]]
            supplied/=np.linalg.norm(supplied,axis=1)[:,None]
            normals=np.asarray([normal.vector[:] for normal in obj.data.corner_normals])
            lengths=np.linalg.norm(normals,axis=1)
            normals/=np.maximum(lengths[:,None],1e-12)
            angle=float(np.max(np.degrees(np.arccos(np.clip((normals*supplied).sum(axis=1),-1,1)))))
            if angle>.1 or (lengths<1e-8).any():
                if frame:
                    assert row['name']=='Tri Groin 0' and not (lengths<1e-8).any(),(path,row['name'],'New normal readback exception')
                normal_exceptions[row['name']]={'mesh':row['name'],'maximumSuppliedNormalAngleDegrees':angle,
                    'zeroLengthReadbackNormals':int((lengths<1e-8).sum()),'scope':'Explicit readback exception; not a normal PASS'}
            evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
            posed=np.asarray([evaluated.matrix_world@v.co for v in evaluated.data.vertices])/.0125
            assert np.isfinite(posed).all()
            movements[row['name']]=float(np.max(np.abs(posed-actual)))
            if ' hand' in row['name'].lower():hands.append(float(actual[:,2].mean()-posed[:,2].mean()))
            if frame:
                assert not obj.hide_render and not obj.hide_get(),(path,row['name'],'Every original part and both underwear pieces must remain visible')
                assert not obj.visible_shadow,'Segmented-cap diagnostic shadow limit must remain explicit and equal'
                assert len(obj.modifiers)==1 and obj.modifiers[0].type=='ARMATURE' and obj.modifiers[0].object==rig
                assert {g.name for g in obj.vertex_groups}==set(row['weights'])
                assert len(obj.data.materials)==1
                mat=obj.data.materials[0];shader=mat.node_tree.nodes['Principled BSDF']
                cloth=row['name'] in ('Tri Chest 1','Tri Groin 1')
                expected=comparison['underwearBaseColorLinear' if cloth else 'skinBaseColorLinear']
                assert not shader.inputs['Base Color'].is_linked and not shader.inputs['Normal'].is_linked
                assert np.max(abs(np.asarray(shader.inputs['Base Color'].default_value[:3])-expected))<1e-7
                assert not any(n.bl_idname=='ShaderNodeTexImage' for n in mat.node_tree.nodes)
                material_checks.append({'scene':str(path.relative_to(directory)),'mesh':row['name'],'role':'originalUnderwear' if cloth else 'skin',
                    'baseColorLinear':list(shader.inputs['Base Color'].default_value[:3]),
                    'roughness':shader.inputs['Roughness'].default_value,'metallic':shader.inputs['Metallic'].default_value,
                    'textureNodes':False,'visible':True,'selfShadows':'Disabled diagnostic limit; not a PBR proof'})
            if surface:
                old_cloth=row['name'] in ('Tri Chest 1','Tri Groin 1')
                assert obj.hide_render==old_cloth and obj.hide_get()==old_cloth
                if not old_cloth:
                    assert len(obj.data.materials)==1
                    material_checks.append(verify_surface_material(obj.data.materials[0],profile,texture_hashes,'skin'))
        if surface:
            for row in garments['meshes']:
                obj=bpy.data.objects['Body3 Wrap / '+row['name']]
                assert not obj.hide_render and not obj.hide_get()
                assert obj.visible_shadow,(path,row['name'],'Final cloth must retain its actual shadows')
                actual=np.asarray([v.co[:] for v in obj.data.vertices])/.0125
                error=float(np.max(abs(actual-np.asarray(row['vertices']))))
                assert error<.00003,(path,row['name'],error)
                assert [list(face.vertices) for face in obj.data.polygons]==row['faces']
                for bone,weights in row['weights'].items():
                    assert max((abs(obj.vertex_groups[bone].weight(i)-w) for i,w in weights),default=0)<1e-7
                assert max(float(np.max(abs(np.asarray(obj.data.uv_layers['Garment UV'].data[loop.index].uv[:])-row['uv'][loop.vertex_index]))) for loop in obj.data.loops)<2e-6
                assert obj.data.uv_layers.active.name=='Garment UV' and obj.data.uv_layers['Garment UV'].active_render
                assert len(obj.modifiers)==1 and obj.modifiers[0].type=='ARMATURE' and obj.modifiers[0].object==rig
                material_checks.append(verify_surface_material(obj.data.materials[0],profile,texture_hashes,'linen'))
                evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
                posed=np.asarray([v.co[:] for v in evaluated.data.vertices])/.0125
                garment_checks.append({'scene':str(path.relative_to(directory)),'mesh':row['name'],
                    'storedCoordinatesUVWeightsAndFacesMatch':True,'actualClothShadowsEnabled':True,
                    'actualWeightedMovementNative':float(np.max(abs(posed-actual)))})
            skin_mat=bpy.data.materials['Skin reference']
            for obj in bpy.data.collections['Proxy head'].objects:
                mat=obj.data.materials[0]
                assert mat!=skin_mat and not any(n.bl_idname=='ShaderNodeTexImage' for n in mat.node_tree.nodes)
                expected=np.asarray([v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in profile['materials']['proxyHead']['baseColorSRGB']])
                assert np.max(abs(np.asarray(mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value[:3])-expected))<1e-6
        pose=scene.get('formStudyPose')
        if pose is None:pose='a' if path.stem=='anatomy_a_pose' else 't'
        if (surface or frame) and path==viewer:assert pose=='a','Viewer must open in the complete relaxed A pose'
        if pose=='t':assert max(movements.values())<.0001
        else:assert max(movements.values())>1
        if pose in ('a','down','closefeet'):assert min(hands)>20
        if pose=='raised':assert max(hands)<-20
        helpers=[obj for obj in scene.objects if obj.type in ('CAMERA','LIGHT','ARMATURE') or obj.name=='Studio floor']
        assert all(obj.hide_get() for obj in helpers),'Viewer helper overlays must be hidden'
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type=='VIEW_3D':
                    assert not area.spaces.active.overlay.show_overlays
                    if surface:assert area.spaces.active.shading.type=='MATERIAL'
        check={'scene':str(path.relative_to(directory)),'sha256':digest(path),'pose':pose,
               'maximumEvaluatedMovementNative':max(movements.values()),'handDropNative':hands}
        if frame:
            pose_matrices={name:[list(row) for row in rig.pose.bones[name].matrix] for name in body['bones']}
            check['actualPoseBoneMatrixSha256']=hashlib.sha256(json.dumps(pose_matrices,sort_keys=True).encode()).hexdigest()
            check['cameraMatrixWorld']=[list(row) for row in scene.camera.matrix_world]
            check['cameraOrthographicScaleNative']=scene.camera.data.ortho_scale/.0125
            check['canvasPixels']=[scene.render.resolution_x,scene.render.resolution_y]
            proxies=[{'name':obj.name,'vertices':[list(v.co) for v in obj.data.vertices],
                      'matrixWorld':[list(row) for row in obj.matrix_world]}
                     for obj in sorted(bpy.data.collections['Proxy head'].objects,key=lambda obj:obj.name)]
            check['proxyGeometryAndPoseSha256']=hashlib.sha256(json.dumps(proxies,sort_keys=True).encode()).hexdigest()
        checks.append(check)
    assert snapshot=={str(path):digest(path) for path in [body_path,*reports,*scenes]}
    receipt={'status':'PASS / geometry, weights, UV, reference bone heads and editable pose readback',
        'bodyJsonSha256':body_sha,'maximumStoredPositionErrorNative':maximum_position,
        'maximumWeightError':maximum_weight,'maximumUVError':maximum_uv,
        'maximumReferenceBoneHeadErrorNative':maximum_bone_head,
        'normalReadbackExceptions':list(normal_exceptions.values()),'scenes':checks,
        'surfaceMaterialAndImageWiring':material_checks,'garmentReadback':garment_checks,
        'sourceFilesModified':False,'nativeAnimationAndEquipment':'UNTESTED','finalAnatomyAndUserAcceptance':'UNTESTED'}
    if surface:
        receipt['surfaceInputs']={'materialProfileSha256':digest(surface_profile),
            'garmentsSha256':digest(garments_path),'texturesSha256':texture_hashes}
    if frame:
        receipt['frameComparisonSettings']=comparison
        receipt['scope']='Stored target coordinates/normals/UV/weights/bone heads, visible original underwear and actual sampled authoring poses only'
        receipt['noGeneratedClothingOrClearance']=True
    receipt['verifierSha256']=digest(Path(__file__))
    (directory/'scene_verification.json').write_text(json.dumps(receipt,indent=2)+'\n')
    return receipt


def verify_frame_study(directory):
    """Paired source/candidate readback through the existing direct verifier."""
    root=Path(__file__).resolve().parents[1]
    directory=directory.resolve()
    assert directory==root/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1'
    results={name:verify_direct_study(directory/name,frame_input=directory/body)
             for name,body in (('source','source_body.json'),('candidate','body.json'))}
    source,candidate=results['source'],results['candidate']
    assert source['frameComparisonSettings']==candidate['frameComparisonSettings']
    for a,b in zip(source['scenes'],candidate['scenes']):
        assert a['scene']==b['scene'] and a['pose']==b['pose']
        for key in ('actualPoseBoneMatrixSha256','cameraMatrixWorld','cameraOrthographicScaleNative','canvasPixels','proxyGeometryAndPoseSha256'):
            assert a[key]==b[key],(a['scene'],key,'Source/candidate scene mismatch')
    for a,b in zip(source['surfaceMaterialAndImageWiring'],candidate['surfaceMaterialAndImageWiring']):
        assert a==b,'Source/candidate neutral material mismatch'
    receipt={'status':'PASS / 12 saved authoring scenes and paired neutral setup; visual/native acceptance UNTESTED',
        'variants':{name:{'bodyJsonSha256':result['bodyJsonSha256'],'scenes':len(result['scenes']),
            'sceneVerification':name+'/scene_verification.json',
            'sceneVerificationSha256':hashlib.sha256((directory/name/'scene_verification.json').read_bytes()).hexdigest(),
            'normalReadbackExceptions':result['normalReadbackExceptions']} for name,result in results.items()},
        'pairedReferenceSkeletonPoseCameraProxyAndMaterialsMatch':True,'originalChest1AndGroin1Visible':True,
        'geometryAlteredByReadback':False,
        'normalExceptionScope':('Observed exceptions are recorded per variant and are not a normal PASS'
            if any(result['normalReadbackExceptions'] for result in results.values())
            else 'No supplied-normal readback exceptions observed in this pair; older form7 exceptions are not inherited by assertion'),
        'diagnosticSelfShadows':'Disabled equally; no production surface/shadow claim',
        'nativeAnimationEquipmentAndUserArtAcceptance':'UNTESTED',
        'verifierSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    path=directory/'scene_verification.json';path.write_text(json.dumps(receipt,indent=2)+'\n')
    return receipt


def verify_owned_armor_material(material, expected, detail, scale):
    """Read the active optional armor shader; legacy graphs retain their checks."""
    shader = material.node_tree.nodes['Principled BSDF']
    assert np.max(abs(np.asarray(shader.inputs['Base Color'].default_value[:3])-expected['color'])) < 1e-7
    assert abs(shader.inputs['Metallic'].default_value-expected['metallic']) < 1e-7
    assert abs(shader.inputs['Roughness'].default_value-expected['roughness']) < 1e-7

    def linked(socket):
        assert len(socket.links) == 1, (material.name, socket.name, 'Missing active shader link')
        return socket.links[0].from_node

    model = detail.get('surfaceModel') if detail else None
    if not model:
        assert not shader.inputs['Base Color'].is_linked
    else:
        assert model in ('pebbled_leather_v1', 'brushed_metal_v1', 'woven_textile_v1')
        assert material['ownMaterialSurfaceModel'] == model
        pigment = linked(shader.inputs['Base Color'])
        assert pigment.type == 'MIX_RGB' and pigment.blend_type == 'MULTIPLY'
        assert abs(pigment.inputs[0].default_value-1.) < 1e-7
        assert np.max(abs(np.asarray(pigment.inputs[1].default_value[:3])-expected['color'])) < 1e-7
        factor = linked(pigment.inputs[2])
        assert factor.type == 'MAP_RANGE'
        actual = [factor.inputs[key].default_value for key in ('To Min', 'To Max')]
        assert np.max(abs(np.asarray(actual)-detail['colorFactorRange'])) < 1e-7
        assert abs(shader.inputs['Anisotropic'].default_value-detail['anisotropic']) < 1e-7
        assert abs(shader.inputs['Specular IOR Level'].default_value-detail['specularIORLevel']) < 1e-7
        assert not any(node.type == 'TEX_IMAGE' for node in material.node_tree.nodes)
    if not detail:
        return
    rough = linked(shader.inputs['Roughness'])
    assert rough.type == 'MAP_RANGE' and rough.inputs['Value'].is_linked
    actual = [rough.inputs[key].default_value for key in ('To Min', 'To Max')]
    assert np.max(abs(np.asarray(actual)-detail['roughnessRange'])) < 1e-7
    bump = linked(shader.inputs['Normal'])
    assert bump.type == 'BUMP' and bump.inputs['Height'].is_linked
    assert abs(bump.inputs['Distance'].default_value-detail['bumpDistanceNative']*scale) < 1e-9
    assert abs(bump.inputs['Strength'].default_value-detail['bumpStrength']) < 1e-7
    if not model:
        return

    def physical_position(socket):
        source = linked(socket)
        assert source.type == 'NEW_GEOMETRY'
        assert socket.links[0].from_socket.name == 'Position'

    def noise(node, noise_scale):
        assert node.type == 'TEX_NOISE'
        assert abs(node.inputs['Scale'].default_value-noise_scale) < 1e-5
        assert abs(node.inputs['Detail'].default_value-detail['grainDetail']) < 1e-7
        assert abs(node.inputs['Roughness'].default_value-detail['noiseRoughness']) < 1e-7

    assert linked(factor.inputs['Value']) == linked(rough.inputs['Value'])
    if model == 'woven_textile_v1':
        broad=linked(rough.inputs['Value'])
        noise(broad,detail['pigmentScale'])
        chart=linked(broad.inputs['Vector'])
        assert chart.type=='UVMAP' and chart.uv_map==detail['uvMap']
        yarns=material.node_tree.nodes['Own textile physical yarn pitches']
        assert yarns.type=='VECT_MATH' and yarns.operation=='MULTIPLY'
        assert linked(yarns.inputs[0])==chart
        pitches=np.asarray(detail['threadPitchNative'])*scale
        assert np.max(abs(np.asarray(yarns.inputs[1].default_value[:2])-1/pitches))<1e-3
        assert material.node_tree.nodes['Own alternating plain weave crossing'].operation=='PINGPONG'
        combined=linked(bump.inputs['Height'])
        assert combined.type=='MATH' and combined.operation=='MULTIPLY'
        assert linked(combined.inputs[0]).operation=='MAXIMUM'
        for key,param in [('Sheen Weight','sheenWeight'),('Sheen Roughness','sheenRoughness')]:
            assert abs(shader.inputs[key].default_value-detail[param])<1e-7
        assert np.max(abs(np.asarray(shader.inputs['Sheen Tint'].default_value[:3])-detail['sheenTint']))<1e-7
        for obj in bpy.data.objects:
            if obj.type!='MESH' or material not in list(obj.data.materials):continue
            assert detail['uvMap'] in obj.data.uv_layers,(obj.name,'Missing rest-space textile chart')
            values=np.asarray([uv.uv[:] for uv in obj.data.uv_layers[detail['uvMap']].data])
            assert np.isfinite(values).all() and values.shape[0]==len(obj.data.loops)
    elif model == 'brushed_metal_v1':
        brushed = linked(rough.inputs['Value'])
        assert linked(bump.inputs['Height']) == brushed
        noise(brushed, detail['grainScale'])
        stretch = linked(brushed.inputs['Vector'])
        assert stretch.type == 'VECT_MATH' and stretch.operation == 'MULTIPLY'
        assert np.max(abs(np.asarray(stretch.inputs[1].default_value)-detail['brushingVectorScale'])) < 1e-5
        physical_position(stretch.inputs[0])
    else:
        broad = linked(rough.inputs['Value'])
        noise(broad, detail['roughnessScale'])
        physical_position(broad.inputs['Vector'])
        combined = linked(bump.inputs['Height'])
        assert combined.type == 'MATH' and combined.operation == 'MULTIPLY'
        relief = linked(combined.inputs[0])
        assert relief.type == 'MAP_RANGE' and relief.interpolation_type == 'SMOOTHERSTEP'
        assert abs(relief.inputs['From Max'].default_value-detail['poreEdgeWidth']) < 1e-7
        assert abs(relief.inputs['To Min'].default_value) < 1e-7
        assert abs(relief.inputs['To Max'].default_value-1.) < 1e-7
        pore = linked(relief.inputs['Value'])
        assert pore.type == 'TEX_VORONOI' and pore.feature == 'DISTANCE_TO_EDGE'
        assert abs(pore.inputs['Scale'].default_value-detail['grainScale']) < 1e-5
        physical_position(pore.inputs['Vector'])
        micro = linked(combined.inputs[1])
        assert micro.type == 'MAP_RANGE'
        assert abs(micro.inputs['To Min'].default_value-(1.-detail['microGrainMix'])) < 1e-7
        assert abs(micro.inputs['To Max'].default_value-1.) < 1e-7
        fine = linked(micro.inputs['Value'])
        noise(fine, detail['microGrainScale'])
        physical_position(fine.inputs['Vector'])


def verify_formed_plate_finish(obj, config):
    """Read actual forged-shell face finishes, including an optional cut wall.

    Historical plates retain their exact single-material contract. A declared
    separate wall finish must be present on the real baked paired shell walls,
    never merely loaded into an unused material slot or painted on the crown.
    """
    primary = config['plateMaterial']
    rim = config.get('shellRimMaterial')
    actual = {material.name for material in obj.data.materials}
    expected = {primary} | ({rim} if rim else set())
    assert actual == expected, (obj.name, 'Formed plate material differs from its declared finish', actual, expected)
    if not rim:
        return dict(object=obj.name, status='PASS historical single plate finish', materials=sorted(actual))
    assert obj.type == 'MESH' and rim != primary, (obj.name, 'Expected distinct physical cut-wall finish')
    tier=int(obj.name.rsplit(' ',1)[-1])
    rows,columns=get_plate_grid_shape(config,tier);count=rows*columns
    assert count > 0 and len(obj.data.vertices) == 2 * count, (obj.name, 'Expected actual baked paired plate shell')
    counts = dict(front=0, inner=0, wall=0)
    for face in obj.data.polygons:
        low, high = min(face.vertices), max(face.vertices)
        role = 'front' if high < count else 'inner' if low >= count else 'wall'
        wanted = rim if role == 'wall' else primary
        assert face.material_index < len(obj.data.materials)
        finish = obj.data.materials[face.material_index].name
        assert finish == wanted, (obj.name, face.index, role, 'Wrong actual shell face finish', finish, wanted)
        counts[role] += 1
    assert all(counts.values()), (obj.name, 'Missing actual front, inner or cut wall faces', counts)
    return dict(object=obj.name, status='PASS actual formed plate crown, inner and cut-wall finishes',
        materials=sorted(actual), actualStoredVertices=len(obj.data.vertices),
        expectedPairedVertices=2 * count, actualFaceCounts=counts,
        sourceGridShape=[rows,columns],
        frontMaterial=primary, innerMaterial=primary, wallMaterial=rim,
        scope='All actual baked mesh polygons classified by paired-shell vertex topology; unused material slots alone cannot establish the wall finish.')


def verify_declared_physical_hip_inlay(obj, config):
    """Recognize only an exact authored physical inlay layer using core steel.

    The core-only material remains forbidden on unrelated equipment. A layer
    must have an exact side/tier/curve/layer name declared by the profile and
    use that single material on all its actual faces.
    """
    primary=config.get('plateMaterial');inlay=config.get('inlayOrnament',{})
    curves=inlay.get('curvesByTier',[])
    for tier,cut in enumerate(config.get('tiers',[])):
        if not cut.get('authoredChart') or tier>=len(curves):continue
        for index,curve in enumerate(curves[tier]):
            if curve.get('coordinateSpace')!='relativeAngleZNative':continue
            for layer in curve.get('layers',inlay.get('layers',[])):
                if layer.get('material')!=primary:continue
                for side in(-1,1):
                    expected=f"Hip {side} / leaf {tier} / inlaid branch {index} / {layer['name']}"
                    if obj.name!=expected:continue
                    assert obj.type=='MESH' and len(obj.data.polygons)>0,(obj.name,'Declared physical steel inlay has no actual mesh faces')
                    actual={material.name for material in obj.data.materials}
                    assert len(obj.data.materials)==1 and actual=={primary},(obj.name,'Declared physical steel inlay material differs',actual,primary)
                    assert all(face.material_index==0 for face in obj.data.polygons),(obj.name,'Physical steel inlay has an undeclared face finish')
                    return dict(object=obj.name,status='PASS exact declared physical hip-steel inlay',tier=tier,curveIndex=index,
                                layer=layer['name'],material=primary,actualPolygons=len(obj.data.polygons),
                                scope='Exact authored profile layer and actual single-material faces; does not relax core wall/crown finishes or unrelated equipment restrictions.')
    return None


def verify_hip_material_ownership(obj, config):
    """Keep core finishes, exact physical layers and unrelated gear distinct."""
    primary=config.get('plateMaterial')
    if not primary:return None
    if obj.name.startswith(('Hip -1 / curved leaf ','Hip 1 / curved leaf ')):
        return 'core',verify_formed_plate_finish(obj,config)
    declared=verify_declared_physical_hip_inlay(obj,config)
    if declared is not None:return 'physicalInlay',declared
    actual={material.name for material in obj.data.materials}
    assert primary not in actual,(obj.name,'Hip-only finish leaked to unrelated equipment')
    return None


def verify_hip_material_leak_controls(wearables, config):
    """Exercise the same ownership guard on actual temporary mesh mutations."""
    import copy
    targets=[obj for obj in wearables if verify_declared_physical_hip_inlay(obj,config) is not None]
    if not targets:return dict(status='PASS legacy core-only material policy',negativeControls=[])
    obj=targets[0];name=obj.name;material=obj.data.materials[0];rows=[]
    def rejected(label,alter,restore,cfg=config):
        try:
            alter()
            try:verify_hip_material_ownership(obj,cfg)
            except AssertionError as exc:rows.append(dict(name=label,status='PASS negative rejected',reason=str(exc)))
            else:raise AssertionError(('Hip-only material leak negative accepted',label))
        finally:restore()
    rejected('unrelatedEquipmentWithHipSteel',lambda:setattr(obj,'name','QA unrelated boot with hip steel'),lambda:setattr(obj,'name',name))
    rejected('undeclaredPhysicalCurveWithHipSteel',lambda:setattr(obj,'name',name.rsplit(' / inlaid branch ',1)[0]+' / inlaid branch 999 / '+name.rsplit(' / ',1)[1]),lambda:setattr(obj,'name',name))
    bad=copy.deepcopy(config)
    for cut in bad['tiers']:cut.pop('authoredChart',None)
    rejected('physicalLayerWithoutAuthoredCut',lambda:None,lambda:None,bad)
    replacement=next(value for value in bpy.data.materials if value.name!=config['plateMaterial'])
    rejected('declaredPhysicalLayerWrongActualMaterial',lambda:obj.data.materials.__setitem__(0,replacement),lambda:obj.data.materials.__setitem__(0,material))
    assert obj.name==name and obj.data.materials[0]==material
    assert verify_hip_material_ownership(obj,config)[0]=='physicalInlay'
    return dict(status='PASS actual hip-material ownership negative controls',negativeControls=rows,
                scope='Temporary in-memory changes only; unrelated names, undeclared curves, missing authored declaration and wrong actual material must fail the same production verifier.')


FOUNDATION_MAIN='Cuirass / complete leather foundation'
_FOUNDATION_SOURCE_CACHE={}
_FOUNDATION_UPPER_CURVE_CACHE={}


def foundation_only(profile):
    declared=profile['geometry']['cuirass'].get('foundationOnly',False)
    assert isinstance(declared,bool),'foundationOnly must be explicit boolean'
    return declared


def foundation_materials(profile):
    f=profile['geometry']['cuirass']['leatherFoundation']
    return {key:f[key] for key in ('material','stitchMaterial','hardwareMaterial')}


def foundation_rigid_hardware_names(profile):
    if not foundation_only(profile):return set()
    f=profile['geometry']['cuirass']['leatherFoundation']
    bone=f.get('rearHardware',{}).get('frameRigidBone')
    if bone is None:return set()
    assert bone in ('Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck')
    assert len(f['buckleCentersAngleZ'])==5,'Rigid foundation hardware is scoped to the five declared buckles'
    return {f'Cuirass / leather fastening {kind} {i}' for i in range(5) for kind in ('buckle','tongue')}


def review_foundation_rigid_hardware(obj,profile,body):
    """An existing axial bone owns metal hardware; no barycentric claim."""
    assert obj.name in foundation_rigid_hardware_names(profile),'Undeclared rigid foundation hardware'
    bone=profile['geometry']['cuirass']['leatherFoundation']['rearHardware']['frameRigidBone']
    assert bone in body['bones'],'Rigid hardware adds no source skeleton bone'
    modifiers=[mod for mod in obj.modifiers if mod.type=='ARMATURE']
    structural=(obj.type=='MESH' and obj.get('armorRole')=='cuirass'
        and obj.get('binding')=='rigid_reference_bone' and obj.get('frameRigidBone')==bone
        and 'sourceTorsoFoundationBinding' not in obj and list(obj.vertex_groups.keys())==[bone]
        and obj.get('sourceTorsoFoundationBodySha256')==profile['bodyJsonSha256']
        and isinstance(obj.get('sourceFrameBinding'),str) and bool(obj.get('sourceFrameBinding'))
        and len(modifiers)==1 and modifiers[0].object is not None
        and len(modifiers[0].object.data.bones)==39 and bone in modifiers[0].object.data.bones)
    maximum=0.
    for vertex in obj.data.vertices:
        values={obj.vertex_groups[g.group].name:float(g.weight) for g in vertex.groups}
        error=abs(values.get(bone,0.)-1.)
        if set(values)!={bone}:error=max(error,1.)
        maximum=max(maximum,error)
    return dict(status='PASS rigid existing axial hardware' if structural and maximum<1e-6 else 'FAIL rigid existing axial hardware',
        vertices=len(obj.data.vertices),bone=bone,binding=obj.get('binding'),maximumUnitBoneWeightError=maximum,
        originalBonePresent=True,sourceBarycentricClaimAbsent='sourceTorsoFoundationBinding' not in obj,
        scope='Only the ten explicitly named foundation frames/tongues. One original axial reference bone at unit weight, explicit rigid metadata and no closest-source barycentric claim; BODY and its39bone skeleton stay unchanged.')


def foundation_rear_bar_mask(point,config):
    """Declared own-garment blend; never changes the frozen BODY weights."""
    if not config:return 0.
    lo,full,until,hi=map(float,config['z']);xfull,xfade=map(float,config['absX'])
    assert lo<full<until<hi and 0<xfull<xfade
    assert float(config['maximumY'])<=0
    if point[1]>=config['maximumY']:return 0.
    def smooth(value):
        t=float(np.clip(value,0,1));return t*t*(3-2*t)
    return smooth((point[2]-lo)/(full-lo))*smooth((hi-point[2])/(hi-until)) \
        *smooth((xfade-abs(point[0]))/(xfade-xfull))


def foundation_rear_bar_donor(profile,points,faces,names,source_weights,tree):
    """Independently read the declared axial donor from actual frozen BODY."""
    from mathutils import Vector
    config=profile['geometry']['cuirass']['leatherFoundation'].get('rearBarBinding')
    if not config:return None,None
    allowed=set(config['allowedBones'])
    assert allowed and allowed<=set(('Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck'))
    x,z=map(float,config['donorXZ']);assert np.isfinite([x,z]).all()
    origin=Vector((x,float(points[:,1].min())-profile['fitChecks']['rayPadNative'],z))
    hit,normal,index,distance=tree.ray_cast(origin,Vector((0,1,0)))
    assert hit is not None and normal.y<-profile['fitChecks']['minimumNormalAxisDot'],'Missing outward frozen BACK donor surface'
    a,b,c=points[faces[index]];u=b-a;v=c-a;q=np.asarray(hit)-a
    uu,uv,vv,qu,qv=u@u,u@v,v@v,q@u,q@v;denominator=uu*vv-uv*uv;assert abs(denominator)>1e-12
    beta=(vv*qu-uv*qv)/denominator;gamma=(uu*qv-uv*qu)/denominator
    bary=np.clip([1-beta-gamma,beta,gamma],0,1);bary/=bary.sum()
    donor=bary@source_weights[faces[index]]
    donor[[name not in allowed for name in names]]=0
    assert donor.sum()>0;donor/=donor.sum()
    return donor,dict(sourcePart='Tri Chest 0',sourceTriangle=int(index),pointNative=list(hit),
        donorXZ=config['donorXZ'],allowedBones=sorted(allowed),
        normalizedAxialSourceWeights={name:float(value) for name,value in zip(names,donor) if value>0},
        scope='Actual frozen-body backward ray, original source triangle barycentric weights, explicitly allowed axial bones only. Garment policy only; original BODY/rig data remain unchanged.')


def foundation_upper_seat_mask(point,profile):
    f=profile['geometry']['cuirass']['leatherFoundation'];config=f.get('rearUpperSeatBinding')
    if not config:return 0.
    assert config['bone'] in ('Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck')
    lo,full,until,hi=map(float,config['z']);wfull=float(config['fullHalfWidthNative']);wfade=float(config['fadeHalfWidthNative'])
    assert lo<full<until<hi and 0<wfull<wfade and config['maximumY']<=0
    if point[1]>=config['maximumY'] or point[2]<=lo or point[2]>=hi:return 0.
    declaration=f['rearWindowContour'];key=json.dumps(declaration,sort_keys=True)
    if key not in _FOUNDATION_UPPER_CURVE_CACHE:
        curve=[];segments=np.asarray(declaration['rightCubicSegmentsXZ'],dtype=float)
        for segment in segments:
            for t in np.linspace(0,1,int(declaration['samplesPerSegment']),endpoint=False):
                curve.append((1-t)**3*segment[0]+3*(1-t)**2*t*segment[1]+3*(1-t)*t*t*segment[2]+t**3*segment[3])
        curve=np.asarray(curve+[segments[-1,-1]])
        assert (np.diff(curve[::-1,1])>=0).all(),'Upper-seat curve must define an unambiguous Z interpolation'
        _FOUNDATION_UPPER_CURVE_CACHE[key]=curve
    curve=_FOUNDATION_UPPER_CURVE_CACHE[key]
    center=float(np.interp(point[2],curve[::-1,1],curve[::-1,0]))+config['centerInsetNative']
    def smooth(value):
        t=float(np.clip(value,0,1));return t*t*(3-2*t)
    return smooth((point[2]-lo)/(full-lo))*smooth((hi-point[2])/(hi-until)) \
        *smooth((wfade-abs(abs(point[0])-center))/(wfade-wfull))


def review_source_torso_foundation_binding(obj,profile,body):
    """Reconstruct original torso skin at actual stored garment vertices."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    assert foundation_only(profile) and obj.type=='MESH' and obj.name.startswith('Cuirass / ')
    assert obj.get('sourceTorsoFoundationBodySha256')==profile['bodyJsonSha256']
    assert obj.get('sourceTorsoFoundationBinding')=='Frozen Tri Chest 0 / closest triangle barycentric skin transfer'
    key=profile['bodyJsonSha256']
    if key not in _FOUNDATION_SOURCE_CACHE:
        source=next(row for row in body['meshes'] if row['name']=='Tri Chest 0')
        points=np.asarray(source['vertices'],dtype=float);faces=np.asarray(source['faces'],dtype=int)
        names=list(source['weights']);weights=np.zeros((len(points),len(names)))
        for j,name in enumerate(names):
            for i,weight in source['weights'][name]:weights[i,j]=weight
        _FOUNDATION_SOURCE_CACHE[key]=(points,faces,names,weights,
            BVHTree.FromPolygons(points.tolist(),faces.tolist(),all_triangles=True))
    points,faces,names,source_weights,tree=_FOUNDATION_SOURCE_CACHE[key]
    actual_names={group.index:group.name for group in obj.vertex_groups}
    assert set(actual_names.values())<=set(names),'Foundation adds a non-source bone group'
    threshold=float(profile['geometry']['cuirass']['leatherFoundation']['minimumWeight'])
    assert 0<=threshold<=1e-6,'Do not coarsen original source skin transfer'
    bar_config=profile['geometry']['cuirass']['leatherFoundation'].get('rearBarBinding')
    upper_config=profile['geometry']['cuirass']['leatherFoundation'].get('rearUpperSeatBinding')
    if upper_config:
        assert upper_config['bone'] in names and upper_config['bone'] in body['bones']
        assert isinstance(obj.get('rearUpperSeatBindingPolicy'),str) \
            and json.loads(obj['rearUpperSeatBindingPolicy'])==upper_config,'Missing/mismatched explicit own-garment upper-seat policy'
    donor,donor_receipt=foundation_rear_bar_donor(profile,points,faces,names,source_weights,tree)
    maximum=0.;bad=[];bar_vertices=0;full_bar_vertices=0;nonaxial_full=[]
    upper_vertices=0;full_upper_vertices=0;upper_violations=[]
    for vertex in obj.data.vertices:
        point=np.asarray(obj.matrix_world@vertex.co)/.0125
        hit,normal,index,distance=tree.find_nearest(Vector(point));assert hit is not None
        a,b,c=points[faces[index]];u=b-a;v=c-a;q=np.asarray(hit)-a
        uu,uv,vv,qu,qv=u@u,u@v,v@v,q@u,q@v
        denominator=uu*vv-uv*uv;assert abs(denominator)>1e-12
        beta=(vv*qu-uv*qv)/denominator;gamma=(uu*qv-uv*qu)/denominator
        bary=np.clip([1-beta-gamma,beta,gamma],0,1);bary/=bary.sum()
        expected=bary@source_weights[faces[index]]
        amount=foundation_rear_bar_mask(point,bar_config)
        if amount>0:
            bar_vertices+=1;expected=expected*(1-amount)+donor*amount
        upper_amount=foundation_upper_seat_mask(point,profile)
        if upper_amount>0:
            upper_vertices+=1;expected*=1-upper_amount;expected[names.index(upper_config['bone'])]+=upper_amount
        expected[expected<=threshold]=0
        assert expected.sum()>0;expected/=expected.sum()
        actual={actual_names[g.group]:float(g.weight) for g in vertex.groups}
        if amount==1.:
            full_bar_vertices+=1
            unexpected={name:value for name,value in actual.items() if value>0 and name not in bar_config['allowedBones']}
            if unexpected and len(nonaxial_full)<20:nonaxial_full.append(dict(vertex=vertex.index,nonAxialWeights=unexpected))
        if upper_amount==1.:
            full_upper_vertices+=1
            unexpected={name:value for name,value in actual.items() if value>0 and name!=upper_config['bone']}
            if unexpected and len(upper_violations)<20:upper_violations.append(dict(vertex=vertex.index,otherBoneWeights=unexpected))
        error=max(abs(actual.get(name,0)-value) for name,value in zip(names,expected))
        maximum=max(maximum,float(error))
        if error>=1e-6 and len(bad)<20:bad.append(dict(vertex=vertex.index,maximumWeightError=float(error)))
    modifiers=[mod for mod in obj.modifiers if mod.type=='ARMATURE']
    armature_ok=len(modifiers)==1 and modifiers[0].object is not None and len(modifiers[0].object.data.bones)==39
    return dict(status='PASS original torso skin transfer' if maximum<1e-6 and armature_ok and not nonaxial_full and not upper_violations else 'FAIL original torso skin transfer',
        vertices=len(obj.data.vertices),sourcePart='Tri Chest 0',maximumWeightError=maximum,
        sourceBodySha256=key,minimumWeightPruning=threshold,examples=bad,
        rearBarBinding=None if bar_config is None else dict(donor=donor_receipt,affectedVertices=bar_vertices,
            fullAxialVertices=full_bar_vertices,unexpectedFullBarNonAxialWeights=nonaxial_full),
        rearUpperSeatBinding=None if upper_config is None else dict(bone=upper_config['bone'],affectedVertices=upper_vertices,
            fullRigidVertices=full_upper_vertices,unexpectedFullSeatOtherBoneWeights=upper_violations,
            scope='Explicit own-garment upper-seat blend, independently reconstructed from declared rear cubic and actual stored native coordinates; after bar blend and before final pruning.'),
        scope='Actual stored raw world/native vertices independently query frozen torso triangles; optional rear-bar donor and explicit upper-seat axial blend affect own garment only. Expected weights are finally pruned and renormalized, then compared at existing1e-6 precision. No original BODY weight or rig is changed.')


def review_leather_foundation_scene(wearables,profile):
    """Explicit leather-stage contents and one integral five-opening shell."""
    if not foundation_only(profile):return None
    from collections import Counter,deque
    import check_dark_seducer_construction as construction
    import check_dark_seducer_fit as fit
    materials=foundation_materials(profile);f=profile['geometry']['cuirass']['leatherFoundation']
    cuirass=[obj for obj in wearables if obj.name.startswith('Cuirass')]
    main=next((obj for obj in cuirass if obj.name==FOUNDATION_MAIN),None)
    assert main is not None and main.type=='MESH','Missing integral leather foundation'
    expected={FOUNDATION_MAIN,*[f'Cuirass / leather turned perimeter {i}' for i in range(5)]}
    expected.update(f'Cuirass / leather fastening {kind} {i}' for i in range(len(f['buckleCentersAngleZ'])) for kind in ('buckle','tongue'))
    straps=f.get('rearHardware',{}).get('straps');overlays={};overlay_seams=set()
    if straps:
        inset=int(straps['stitchInsetColumns'])
        overlays={**{f'Cuirass / rear shoulder strap overlap {side}':int(straps['upperColumns']) for side in (-1,1)},
            'Cuirass / rear horizontal strap overlap':int(straps['barRows'])}
        for name,columns in overlays.items():
            assert 0<=inset<columns-1-inset
            overlay_seams.update(name+' / long edge seam '+str(i) for i in (inset,columns-1-inset))
        expected.update(overlays);expected.update(overlay_seams)
    missing=sorted(expected-{obj.name for obj in cuirass});unexpected=[];material_failures=[];oversized_hardware=[]
    material_roles_ok=all(profile['materials'][materials[key]]['metallic']==0 for key in ('material','stitchMaterial'))
    for obj in cuirass:
        name=obj.name
        hardware=name.startswith(('Cuirass / leather fastening buckle ','Cuirass / leather fastening tongue '))
        thread=name.startswith(('Cuirass / leather sewn perimeter ','Cuirass / leather construction seam ')) or name in overlay_seams
        leather=name==FOUNDATION_MAIN or name.startswith('Cuirass / leather turned perimeter ') or name in overlays
        if not(hardware or thread or leather):unexpected.append(name)
        wanted=materials['hardwareMaterial' if hardware else 'stitchMaterial' if thread else 'material']
        if {mat.name for mat in obj.data.materials}!={wanted}:material_failures.append(name)
        if name in overlays:
            solid=[mod for mod in obj.modifiers if mod.type=='SOLIDIFY']
            if obj.get('rearConstructionLayer')!='Actual fitted strap with punched overlay holes; continuous foundation underneath' \
                    or obj.type!='MESH' or len(solid)!=1 or solid[0].offset!=0 \
                    or abs(solid[0].thickness/.0125-straps['thicknessNative'])>=1e-6:
                material_failures.append(name+' / undeclared rear overlay construction')
        if hardware and obj.type=='MESH':
            raw=np.asarray([obj.matrix_world@vertex.co for vertex in obj.data.vertices])/.0125
            limit=2*(sum(f['buckleHalfSizeNative'])+f['buckleRadiusNative'])
            if float(np.ptp(raw,axis=0).max())>limit:oversized_hardware.append(name)
        if obj.get('frameRigidBone') is not None and name not in foundation_rigid_hardware_names(profile):
            unexpected.append(name+' / undeclared rigid hardware binding')
    incidence=Counter();adjacency=[set() for _ in main.data.vertices];directions=Counter()
    for face in main.data.polygons:
        indices=list(face.vertices)
        for a,b in zip(indices,indices[1:]+indices[:1]):
            edge=tuple(sorted((int(a),int(b))));incidence[edge]+=1;directions[edge]+=1 if a<b else -1
            adjacency[a].add(b);adjacency[b].add(a)
    pending=set(range(len(adjacency)));components=0
    while pending:
        components+=1;queue=[next(iter(pending))]
        while queue:
            i=queue.pop()
            if i in pending:pending.remove(i);queue.extend(adjacency[i]&pending)
    boundary={}
    for (a,b),count in incidence.items():
        if count==1:boundary.setdefault(a,set()).add(b);boundary.setdefault(b,set()).add(a)
    pending=set(boundary);loops=0
    while pending:
        loops+=1;queue=[next(iter(pending))]
        while queue:
            i=queue.pop()
            if i in pending:pending.remove(i);queue.extend(boundary[i]&pending)
    branched=sum(len(neighbors)!=2 for neighbors in boundary.values())
    nonmanifold=sum(count>2 for count in incidence.values())
    winding=sum(count==2 and directions[edge]!=0 for edge,count in incidence.items())
    solids=[mod for mod in main.modifiers if mod.type=='SOLIDIFY']
    actual_shell=len(solids)==1 and abs(solids[0].thickness/.0125-f['thicknessNative'])<1e-6 and solids[0].offset==0
    construction.SETTINGS=profile['constructionChecks']
    row=fit.evaluated_surface(main,bpy.context.evaluated_depsgraph_get());closure=construction.closed([row])
    topology_ok=components==1 and loops==5 and not branched and not nonmanifold and not winding
    passed=bool(cuirass) and not missing and not unexpected and not material_failures and not oversized_hardware and material_roles_ok and topology_ok and actual_shell and closure['status']=='PASS'
    return dict(status='PASS explicit leather foundation assembly' if passed else 'FAIL explicit leather foundation assembly',
        stage='leather_foundation',objects=len(cuirass),requiredMainObject=FOUNDATION_MAIN,missingRequiredObjects=missing,
        unexpectedCuirassObjects=unexpected,materialFailures=material_failures,oversizedHardware=oversized_hardware,
        leatherAndThreadNonmetallic=material_roles_ok,rawConnectedComponents=components,
        rawOpeningLoops=loops,rawBranchedBoundaryVertices=branched,rawNonManifoldEdges=nonmanifold,
        rawSharedEdgeWindingErrors=winding,declaredPhysicalLeatherThickness=actual_shell,evaluatedMainClosure=closure,
        scope='One continuous front/shoulder/collar/rear foundation with five actual sheet openings; no old metal plates, crescents or pauldrons. Only named small fasteners use the hardware material.')


def armor_abdomen_probe_policy(profile, baseline_profile=None):
    """Keep legacy probes; allow only the declared user-requested lower hem."""
    legacy=[88.,90.,92.,94.,96.,97.5]
    old_roi=(baseline_profile or {}).get('fitChecks',{}).get('abdomenROI',{}).get('z',[88.,97.5])
    foundation=foundation_only(profile)
    config=profile['geometry']['cuirass'].get('leatherFoundation' if foundation else 'lowerTorsoFit')
    if not config:
        return dict(status='PASS legacy abdomen policy',declaredLowerExtension=False,
            oldOpeningZ=list(old_roi),newOpeningZ=[88.,97.5],probeZ=legacy)
    roi=profile['fitChecks']['abdomenROI']['z'];hem=config['hemZ' if foundation else 'newHemZ']
    if not foundation:assert hem==profile['geometry']['cuirass']['lowerEdgeZ'],'Declared lower hem differs from actual configured edge'
    knots=config['hemAnglesDegrees'] if foundation else profile['geometry']['cuirass']['edgeAngleDegrees']
    assert len(hem)==len(knots) and np.isfinite(hem).all()
    top=float(config['openAbdomenMaxZ'])
    assert len(roi)==2 and float(roi[0])==float(old_roi[0])==88.,'Lower-extension authorization does not change abdomen bottom'
    assert float(roi[1])==top==94.5 and top<=float(old_roi[1])<=97.5 and top<min(hem)<97.5, \
        'Only the declared lowered upper opening boundary is authorized'
    zs=[z for z in legacy if z<top]+[top]
    assert len(zs)>=4,'Keep at least four rows of actual open-abdomen witnesses'
    return dict(status='PASS explicitly authorized lower cuirass extension',declaredLowerExtension=True,
        studyStage='leather_foundation' if foundation else 'metal_cuirass',
        authorization='Explicit user request: extend the lower cuirass and follow the ribcage; keep the midabdomen open.',
        oldOpeningZ=list(old_roi),newOpeningZ=list(roi),declaredHemZ=list(hem),
        changedOpeningBandZ=[top,float(old_roi[1])],probeZ=zs,
        retainedPolicy='Existing ray/depth tolerances, X samples and legacy Z rows below the new top remain unchanged; add the declared top endpoint.')


def verify_armor_study(directory, profile_path):
    """Read a separate Б4 consumer of the frozen minimal Robert body.

    This measures the stored body, actual saved bindings/materials, selected
    authoring poses and small rest-space coverage regions. It does not certify
    production skinning, every triangle clearance or a native armor export.
    """
    from collections import Counter
    from mathutils import Matrix, Vector
    from mathutils.bvhtree import BVHTree

    root=Path(__file__).resolve().parents[1]
    directory=directory.resolve();profile_path=profile_path.resolve()
    digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
    profile=json.loads(profile_path.read_text())
    body_path=(root/profile['bodyJson']).resolve()
    body=json.loads(body_path.read_text());body_sha=digest(body_path)
    assert body_sha==profile['bodyJsonSha256']
    body_review=body_input_checks.review_body_input(profile,body_path,body)
    assert (body['bodyAsset'].get('frameOnly') or body_review['kind']=='neck-shortening-v1') and len(body['meshes'])==17 and len(body['bones'])==39
    report_path=directory/'armor_study_report.json'
    report=json.loads(report_path.read_text());armor_report=report['armorStudy']
    assert report['studyInputJsonSha256']==body_sha==armor_report['bodyJsonSha256']
    assert armor_report['profileSha256']==digest(profile_path)
    assert armor_report['geometryParameters']==profile['geometry']
    assert armor_report['bodyGeometryUVNormalsWeightsAndRigModified'] is False
    assert armor_report['nativeDelivery'].startswith('UNIMPLEMENTED')
    foundation=foundation_only(profile)
    if foundation:
        assert profile.get('authoringStage')=='leather_foundation'
        assert armor_report.get('authoringStage')=='leather_foundation','Require a fresh explicit foundation report'
    poses=('t','a','cast','stride','sit')
    scenes=[directory/('armor_'+pose+'_pose.blend') for pose in poses]
    viewer=directory/'armor_full_body_view.blend';scenes.append(viewer)
    assert all(path.is_file() for path in scenes)
    inputs=[body_path,profile_path,report_path,*scenes,Path(body_input_checks.__file__).resolve(),
        *[Path(name) for name in body_review['protectedInputPaths']]]
    if foundation:
        concept_path=(root/profile['foundationConcept']).resolve()
        assert digest(concept_path)==profile['foundationConceptSha256'],'Foundation concept source changed'
        inputs.append(concept_path)
    snapshot={str(path):digest(path) for path in inputs}
    reference_rig=None
    if body_review['kind']=='neck-shortening-v1':
        bpy.ops.wm.open_mainfile(filepath=body_review['referenceScene'])
        reference_rig=body_input_checks.authoring_rig_snapshot(bpy.data.objects['Robert reference rig — authoring only'])
    hidden={'Tri Chest 1','Tri Right Foot','Tri Left hand','Tri Right Hand','Tri Left Wrist','Tri Right Wrist'}
    covered_underwear=profile['geometry']['skirt'].get('coveredSourceUnderwearParts',[])
    assert len(set(covered_underwear))==len(covered_underwear)
    assert set(covered_underwear)<={'Tri Chest 1','Tri Groin 1'}
    hidden.update(covered_underwear)
    assert set(armor_report['hiddenBodyParts'])==hidden
    declared={row['name']:row for row in armor_report['wearables']}
    assert len(declared)==len(armor_report['wearables'])
    source_by_name={row['name']:row for row in body['meshes']}
    checks=[];normal_exceptions=[];coverage=None
    maximum_position=maximum_weight=maximum_uv=maximum_bone_head=maximum_bone_tail=0.
    scale=.0125
    children={name:[] for name in body['bones']}
    for name,row in body['bones'].items():
        if row['parent']:children[row['parent']].append(name)

    def expected_glove_offset(original):
        """Independently reconstruct the declared owned glove-shell contract."""
        config=profile['geometry']['forearms']
        vertices=np.asarray(original['vertices'],dtype=float)
        normals=np.asarray(original['normals'],dtype=float)
        normals/=np.linalg.norm(normals,axis=1)[:,None]
        if 'gloveRadialBlendX' not in config:
            return normals*config['gloveShellClearance']
        x=abs(vertices[:,0]);start,end=config['axisX']
        fraction=(x-start)/(end-start)
        center=np.column_stack((np.zeros(len(x)),
            config['axisY'][0]*(1-fraction)+config['axisY'][1]*fraction,
            config['axisZ'][0]*(1-fraction)+config['axisZ'][1]*fraction))
        radial=vertices-center;radial[:,0]=0
        radial/=np.maximum(np.linalg.norm(radial,axis=1)[:,None],1e-12)
        lo,hi=config['gloveRadialBlendX']
        t=np.clip((x-lo)/(hi-lo),0,1)
        blend=(1-t*t*(3-2*t))[:,None]
        direction=blend*radial+(1-blend)*normals
        direction/=np.linalg.norm(direction,axis=1)[:,None]
        assert np.isfinite(direction).all(),'Invalid declared glove displacement'
        return direction*config['gloveShellClearance']

    def pose_activity(rig, name):
        """Require actual skeletal poses, not duplicate files with new labels."""
        expected={}
        if name!='t':
            arm_angle=profile['review']['castPose']['armDegrees'] if name=='cast' else 80 if name=='stride' else 75
            expected.update({f'Bip01 {side} UpperArm':arm_angle for side in ('L','R')})
        if name=='cast':
            expected.update({bone:abs(sign*angle) for bone,axis,sign,angle in profile['review']['castPose']['rotations']})
        elif name=='stride':
            expected.update({'Bip01 L Thigh':25,'Bip01 R Thigh':20,'Bip01 L Calf':10,'Bip01 R Calf':25})
        elif name=='sit':
            expected.update({f'Bip01 {side} {part}':angle for side in ('L','R')
                for part,angle in (('Thigh',80),('Calf',85),('Forearm',65))})
        actual={bone.name:float(np.degrees(bone.matrix_basis.to_quaternion().angle)) for bone in rig.pose.bones}
        active={bone:angle for bone,angle in actual.items() if angle>.01}
        assert set(active)==set(expected),(name,'Missing/extra active pose bones',active,expected)
        for bone,angle in expected.items():
            assert abs(actual[bone]-angle)<.02,(name,bone,'Incorrect actual pose angle',actual[bone],angle)
        return {'actualLocalRotationDegrees':active,'expectedLocalRotationDegrees':expected}

    def weights(obj):
        groups={group.index:group.name for group in obj.vertex_groups}
        result={name:[] for name in groups.values()}
        for vertex in obj.data.vertices:
            for entry in vertex.groups:
                result[groups[entry.group]].append((vertex.index,entry.weight))
        return result

    def compare_weights(obj, expected):
        actual=weights(obj)
        assert set(actual)==set(expected),(obj.name,'Extra/missing bone group')
        maximum=0.
        for bone,entries in expected.items():
            target=dict(entries);values=dict(actual[bone])
            assert set(values)==set(target),(obj.name,bone,'Extra/missing vertex influence')
            maximum=max(maximum,max((abs(values[i]-weight) for i,weight in target.items()),default=0.))
        assert maximum<1e-7,(obj.name,'Weight readback differs',maximum)
        return maximum

    def evaluated_geometry(objects, graph):
        vertices=[];faces=[]
        for obj in objects:
            evaluated=obj.evaluated_get(graph)
            data=evaluated.to_mesh()
            try:
                data.calc_loop_triangles();offset=len(vertices)
                vertices.extend([list((evaluated.matrix_world@v.co)/scale) for v in data.vertices])
                faces.extend([[offset+i for i in face.vertices] for face in data.loop_triangles])
            finally:evaluated.to_mesh_clear()
        points=np.asarray(vertices,dtype=float);indices=np.asarray(faces,dtype=int)
        assert len(points) and len(indices) and np.isfinite(points).all()
        return points,indices

    def rest_coverage(rig, body_objects, wearables):
        # This changes only in-memory pose matrices in a reopened scene. No
        # geometry, bindings or saved files are changed by the diagnostic.
        previous={bone.name:bone.matrix_basis.copy() for bone in rig.pose.bones}
        try:
            for bone in rig.pose.bones:bone.matrix_basis=Matrix.Identity(4)
            bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
            body_points,body_faces=evaluated_geometry(
                [body_objects[name] for name in ('Tri Chest 0','Tri Groin 0')],graph)
            armor_points,armor_faces=evaluated_geometry(
                [obj for obj in wearables if obj.get('armorRole')!='hair'],graph)
            body_tree=BVHTree.FromPolygons(body_points.tolist(),body_faces.tolist(),all_triangles=True)
            armor_tree=BVHTree.FromPolygons(armor_points.tolist(),armor_faces.tolist(),all_triangles=True)
            regions=[];abdomen_policy=armor_abdomen_probe_policy(profile)
            for name,zs,front,closed in (
                ('closed_front_chest',(100.,102.,104.,106.,108.,110.,112.),True,True),
                ('open_central_back',(102.,104.,106.,108.,110.,112.),False,False),
                ('open_abdomen',tuple(abdomen_policy['probeZ']),True,False)):
                probes=[]
                for x in (-4.,-2.,0.,2.,4.):
                    for z in zs:
                        origin=Vector((x,100. if front else -100.,z))
                        direction=Vector((0.,-1. if front else 1.,0.))
                        body_hit=body_tree.ray_cast(origin,direction)
                        if body_hit[0] is None:continue
                        armor_hit=armor_tree.ray_cast(origin,direction)
                        gap=None if armor_hit[0] is None else float(body_hit[3]-armor_hit[3])
                        occluded=gap is not None and gap>.01
                        probes.append({'x':x,'z':z,'bodyDistance':float(body_hit[3]),
                                       'armorAheadOfBody':occluded,'armorBodyRayGapNative':gap})
                assert len(probes)>=20,(name,'Not enough actual body intersections')
                failures=[row for row in probes if row['armorAheadOfBody']!=closed]
                assert not failures,(name,'Bounded coverage witness failed',failures[:5])
                regions.append({'region':name,'probes':probes,'expectedCovered':closed})
            forearm=[obj for obj in wearables if obj.get('armorRole')=='forearmMetal']
            shin=[obj for obj in wearables if obj.get('armorRole')=='shinMetal']
            forearm_points,_=evaluated_geometry(forearm,graph)
            shin_points,_=evaluated_geometry(shin,graph)
            wrist=min(abs(np.asarray(body['bones']['Bip01 '+side+' Hand']['world'])[0,3]) for side in ('L','R'))
            assert float(abs(forearm_points[:,0]).max())<wrist,(wrist,'Metal reaches the native hand')
            zlow,zhigh=profile['geometry']['boots']['metalZLimits']
            assert zlow<float(shin_points[:,2].min())<float(shin_points[:,2].max())<zhigh
            return {'regions':regions,'authorizedAbdomenPolicy':abdomen_policy,'forearmMetalMaximumAbsXNative':float(abs(forearm_points[:,0]).max()),
                'nativeWristMinimumAbsX':float(wrist),'shinMetalZNative':[float(shin_points[:,2].min()),float(shin_points[:,2].max())],
                'scope':'Small rest-T central coverage regions and evaluated metal endpoints, excluding deferred hair; not complete surface clearance'}
        finally:
            for name,matrix in previous.items():rig.pose.bones[name].matrix_basis=matrix
            bpy.context.view_layer.update()

    for path in scenes:
        bpy.ops.wm.open_mainfile(filepath=str(path));bpy.context.view_layer.update()
        scene=bpy.context.scene;rig=bpy.data.objects['Robert reference rig — authoring only']
        rigid_reference_review=body_input_checks.compare_authoring_rig(rig,reference_rig) if reference_rig else None
        assert sum(obj.type=='ARMATURE' for obj in scene.objects)==1
        assert np.max(abs(np.asarray(rig.matrix_world)-np.eye(4)))<1e-8,'Reference rig world transform changed'
        assert set(rig.data.bones.keys())==set(body['bones'])
        for name,row in body['bones'].items():
            bone=rig.data.bones[name]
            assert (bone.parent.name if bone.parent else None)==row['parent'],name
            error=float(np.max(abs(np.asarray(bone.head_local)/scale-np.asarray(row['world'])[:3,3])))
            maximum_bone_head=max(maximum_bone_head,error);assert error<3e-5,(name,error)
            head=np.asarray(row['world'])[:3,3]
            tails=[np.asarray(body['bones'][child]['world'])[:3,3] for child in children[name]]
            tails=[tail for tail in tails if np.linalg.norm(tail-head)>.1]
            target=tails[0] if tails else head+np.array([0.,0.,1.3])
            error=float(np.max(abs(np.asarray(bone.tail_local)/scale-target)))
            maximum_bone_tail=max(maximum_bone_tail,error);assert error<3e-5,(name,'Reference tail',error)
        body_objects={}
        for row in body['meshes']:
            matches=[obj for obj in bpy.data.collections['Body reference'].objects
                     if obj.type=='MESH' and obj.name.endswith(' / '+row['name'])]
            assert len(matches)==1;obj=matches[0];body_objects[row['name']]=obj
            assert obj.data.shape_keys is None,'The armor consumer must not add a body morph'
            assert np.max(abs(np.asarray(obj.matrix_world)-np.eye(4)))<1e-8
            actual=np.asarray([v.co[:] for v in obj.data.vertices])/scale
            error=float(np.max(abs(actual-np.asarray(row['vertices']))))
            maximum_position=max(maximum_position,error);assert error<3e-5,(path,row['name'],error)
            assert [list(face.vertices) for face in obj.data.polygons]==row['faces']
            maximum_weight=max(maximum_weight,compare_weights(obj,row['weights']))
            assert len(obj.data.uv_layers)==1 and obj.data.uv_layers.active.name=='Source UV'
            uv=obj.data.uv_layers['Source UV'].data
            error=max(float(np.max(abs(np.asarray(uv[loop.index].uv[:])-row['uv'][loop.vertex_index])))
                      for loop in obj.data.loops)
            maximum_uv=max(maximum_uv,error);assert error<1e-7
            assert obj.hide_render==(row['name'] in hidden) and obj.hide_get()==(row['name'] in hidden)
            assert not obj.visible_shadow,'Retained segmented-cap diagnostic shadow limit must be explicit'
            assert len(obj.modifiers)==1 and obj.modifiers[0].type=='ARMATURE' and obj.modifiers[0].object==rig
            supplied=np.asarray(row['normals'])[[loop.vertex_index for loop in obj.data.loops]]
            supplied/=np.linalg.norm(supplied,axis=1)[:,None]
            normal=np.asarray([item.vector[:] for item in obj.data.corner_normals])
            lengths=np.linalg.norm(normal,axis=1);normal/=np.maximum(lengths[:,None],1e-12)
            angle=float(np.max(np.degrees(np.arccos(np.clip((normal*supplied).sum(axis=1),-1,1)))))
            if angle>.1 or (lengths<1e-8).any():
                assert row['name']=='Tri Groin 0' and not (lengths<1e-8).any(),(path,row['name'],'New normal exception')
                normal_exceptions.append({'scene':path.name,'mesh':row['name'],'maximumSuppliedNormalAngleDegrees':angle,
                                          'scope':'Retained supplied-normal readback exception; not a normal PASS'})
        wearables=[obj for obj in bpy.data.collections['Armor'].objects if obj.type in ('MESH','CURVE')]
        assert {obj.name for obj in wearables}==set(declared)
        bindings=Counter();roles=Counter();gloves=[];plate_finishes=[];physical_steel_inlays=[];foundation_bindings=[];graph=bpy.context.evaluated_depsgraph_get()
        leak_controls=verify_hip_material_leak_controls(wearables,profile['geometry']['skirt'].get('sculptedPlates',{})) if path==scenes[0] else None
        for obj in wearables:
            entry=declared[obj.name];binding=obj['binding'];role=obj['armorRole']
            finish_review=verify_hip_material_ownership(obj,profile['geometry']['skirt'].get('sculptedPlates',{}))
            if finish_review is not None:
                kind,review=finish_review
                (plate_finishes if kind=='core' else physical_steel_inlays).append(review)
            assert entry['type']==obj.type and entry['role']==role and entry['binding']==binding
            assert obj['armorSourceBodyJsonSha256']==body_sha
            assert not obj.hide_render and not obj.hide_get() and obj.visible_shadow
            bindings[binding]+=1;roles[role]+=1
            for material in obj.data.materials:
                assert material.name in profile['materials'],(obj.name,material.name)
                expected=profile['materials'][material.name]
                detail=profile.get('surfaceDetails',{}).get(material.name)
                verify_owned_armor_material(material,expected,detail,scale)
            if obj.type=='CURVE':
                assert binding=='bone_parent' and obj.parent==rig and obj.parent_type=='BONE'
                assert obj.parent_bone in body['bones'] and obj.parent_bone==entry['bone']
            else:
                modifiers=[modifier for modifier in obj.modifiers if modifier.type=='ARMATURE']
                assert len(modifiers)==1 and modifiers[0].object==rig
                assert list(obj.vertex_groups.keys())==entry['bone'],(obj.name,'Binding palette differs from report')
                actual_weights=weights(obj);sums=np.zeros(len(obj.data.vertices))
                for bone,entries in actual_weights.items():
                    assert bone in body['bones']
                    for index,weight in entries:
                        assert np.isfinite(weight) and 0<=weight<=1.000001;sums[index]+=weight
                assert float(abs(sums-1).max())<1e-6
                if binding=='rigid_reference_bone':assert len(actual_weights)==1
                elif binding=='source_torso_foundation':
                    assert foundation,'Source torso foundation binding belongs only to its explicit study'
                    foundation_binding=review_source_torso_foundation_binding(obj,profile,body)
                    assert foundation_binding['status'].startswith('PASS'),(obj.name,foundation_binding)
                    foundation_bindings.append(dict(object=obj.name,**foundation_binding))
                elif binding=='source_ankle':
                    side='L' if np.mean([v.co.x for v in obj.data.vertices])<0 else 'R'
                    foot,calf='Bip01 '+side+' Foot','Bip01 '+side+' Calf'
                    assert set(actual_weights).issubset({foot,calf}) and actual_weights
                    top=profile['geometry']['boots']['continuousUpper']['joinTopZ']
                    for vertex in obj.data.vertices:
                        actual={obj.vertex_groups[g.group].name:g.weight for g in vertex.groups}
                        if vertex.co.z/scale>=top:assert actual.get(calf,0)>1-1e-6
                    assert 'nearest actual source ankle/foot triangle' in obj['bootAnkleBinding']
                elif binding=='rigid_attachment':
                    import check_dark_seducer_construction as rigid_fit
                    rigid_fit.FIT_SETTINGS=profile['fitChecks']
                    declared_rigid=rigid_fit.rigid_binding(obj)
                    assert declared_rigid['status']=='PASS',(obj.name,declared_rigid)
                    assert not obj.get('sourceClothBinding'),(obj.name,'Conflicting rigid and cloth owners')
                elif binding=='source_cloth':
                    import check_dark_seducer_fit as cloth_fit
                    assert profile['geometry']['skirt']['clothBinding'].get('mode')=='source_surface'
                    assert 'sourceBodyPart' not in obj, (obj.name,'Cloth must not masquerade as source gloves')
                    source_field=cloth_fit.source_cloth_binding_review(obj,profile,body)
                    assert source_field['status']=='PASS',(obj.name,source_field)
                elif binding=='analytic_cloth':
                    assert set(actual_weights)=={'Bip01 Pelvis','Bip01 L Thigh','Bip01 R Thigh'}
                    short_suspension=(profile['geometry']['skirt'].get('garmentConstruction')
                        and obj.name.startswith('Hip ')
                        and any(token in obj.name for token in (' / belt suspension tab ',' / suspension stitch ',' / suspension rivet ')))
                    if short_suspension:
                        # These short waist attachments lie entirely above
                        # the existing thigh-follow field, so a blended
                        # vertex would be a binding error rather than proof.
                        top=profile['geometry']['skirt']['clothBinding']['waistAnchorZ']
                        for vertex in obj.data.vertices:
                            assert vertex.co.z/scale>=top,(obj.name,'Suspension left the pelvis anchor region')
                            actual={obj.vertex_groups[g.group].name:g.weight for g in vertex.groups}
                            assert abs(actual.get('Bip01 Pelvis',0)-1)<1e-6
                            assert actual.get('Bip01 L Thigh',0)<1e-6 and actual.get('Bip01 R Thigh',0)<1e-6
                    else:
                        assert any(0<entry.weight<1 for vertex in obj.data.vertices for entry in vertex.groups),(obj.name,'Missing cloth blend')
                elif binding=='source_skin_weights':
                    part=obj['sourceBodyPart'];assert part==entry['sourceBodyPart'] and part in hidden
                    original=source_by_name[part];gloves.append(part)
                    assert [list(face.vertices) for face in obj.data.polygons]==original['faces']
                    maximum_weight=max(maximum_weight,compare_weights(obj,original['weights']))
                    offset=np.asarray([v.co[:] for v in obj.data.vertices])/scale-np.asarray(original['vertices'])
                    clearance=profile['geometry']['forearms']['gloveShellClearance']
                    assert float(np.max(abs(np.linalg.norm(offset,axis=1)-clearance)))<3e-5
                    assert float(np.max(abs(offset-expected_glove_offset(original))))<3e-5,(obj.name,'Glove construction differs from declared fit contract')
                    assert {mat.name for mat in obj.data.materials}=={'Leather'}
                else:raise AssertionError((obj.name,'Unknown armor binding',binding))
            points,faces=evaluated_geometry([obj],graph)
            triangles=points[faces]
            areas=np.linalg.norm(np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0]),axis=1)
            assert (areas>1e-10).all(),(path,obj.name,'Evaluated degenerate armor triangle')
        assert set(gloves)=={'Tri Left hand','Tri Right Hand','Tri Left Wrist','Tri Right Wrist'}
        required_roles=('cuirass','cloth','glove','boot','forearmMetal','shinMetal')
        assert all(roles[name]>0 for name in required_roles)
        # The cuirass-only review assembly deliberately contains no pauldrons.
        # Older profiles retain their positive-role requirement; disabling
        # shoulders must remove the objects, rather than merely hide them.
        shoulders_enabled=profile['geometry']['shoulders'].get('enabled',True)
        assert isinstance(shoulders_enabled,bool),'Shoulder assembly declaration must be boolean'
        if shoulders_enabled:
            assert roles['pauldron']>0,'Declared shoulder assembly is missing'
        else:
            assert roles['pauldron']==0,'Disabled shoulders retain a pauldron role'
            assert not any(obj.name.startswith('Pauldron') for obj in wearables), \
                'Disabled shoulders retain a named pauldron object'
        assert len([obj for obj in wearables if obj.name.startswith('Boot / plain leather foot ')])==2
        assert bindings['source_skin_weights']==4 and bindings['analytic_cloth']+bindings['source_cloth']>0
        assert bindings['rigid_reference_bone']>0 and bindings['bone_parent']>0
        foundation_assembly=review_leather_foundation_scene(wearables,profile) if foundation else None
        if foundation:assert foundation_assembly['status'].startswith('PASS'),foundation_assembly
        rigid_hardware=[]
        rigid_names=foundation_rigid_hardware_names(profile) if foundation else set()
        if rigid_names:
            assert rigid_names<={obj.name for obj in wearables},'Missing declared rigid rear hardware'
            for obj in wearables:
                if obj.name not in rigid_names:continue
                review=review_foundation_rigid_hardware(obj,profile,body)
                assert review['status'].startswith('PASS'),(obj.name,review)
                rigid_hardware.append(dict(object=obj.name,**review))
        scene_pose='a' if path==viewer else path.stem[len('armor_'):-len('_pose')]
        if 'armorStudyPose' in scene:assert scene['armorStudyPose']==scene_pose
        activity=pose_activity(rig,scene_pose)
        pose_matrices={name:[list(row) for row in rig.pose.bones[name].matrix] for name in body['bones']}
        checks.append({'scene':path.name,'sha256':digest(path),'pose':scene_pose,
            'wearableObjects':len(wearables),'roles':dict(roles),'bindings':dict(bindings),
            'shoulderAssemblyEnabled':shoulders_enabled,
            'authoringStage':'leather_foundation' if foundation else 'metal_cuirass',
            'leatherFoundationAssembly':foundation_assembly,'sourceTorsoFoundationBindings':foundation_bindings,
            'rigidFoundationHardwareBindings':rigid_hardware,
            'formedPlateSurfaceFinishes':plate_finishes,
            'declaredPhysicalHipSteelInlays':physical_steel_inlays,
            'hipMaterialOwnershipNegativeControls':leak_controls,
            'actualPoseBoneMatrixSha256':hashlib.sha256(json.dumps(pose_matrices,sort_keys=True).encode()).hexdigest(),
            'poseActivity':activity,
            'neckDerivativeReferenceRig':rigid_reference_review,
            'bodyAndGloveStoredDataReadBack':True,'finiteNondegenerateEvaluatedArmor':True,
            'actualArmorShadowsEnabled':True})
        if path==viewer:
            hand_drop=[]
            for name in ('Tri Left hand','Tri Right Hand'):
                obj=body_objects[name];evaluated=obj.evaluated_get(graph)
                hand_drop.append(float(np.asarray(source_by_name[name]['vertices'])[:,2].mean()
                    -np.asarray([evaluated.matrix_world@v.co for v in evaluated.data.vertices])[:,2].mean()/scale))
            assert min(hand_drop)>20,'The portable armor viewer must open in actual A pose'
        if coverage is None:coverage=rest_coverage(rig,body_objects,wearables)
    assert snapshot=={str(path):digest(path) for path in inputs},'Readback must not alter the body, profile or saved scenes'
    unique_pose_hashes={row['actualPoseBoneMatrixSha256'] for row in checks if row['scene']!=viewer.name}
    assert len(unique_pose_hashes)==len(poses),'The saved diagnostic poses must be distinct actual skeletal states'
    receipt={'status':'PASS / bounded stored-body, armor construction, saved authoring-pose and rest-coverage readback',
        'bodyJsonSha256':body_sha,'bodyInputReview':body_review,'armorProfileSha256':digest(profile_path),'verifierSha256':digest(Path(__file__)),
        'maximumStoredBodyPositionErrorNative':maximum_position,'maximumFullWeightError':maximum_weight,
        'maximumSourceUVError':maximum_uv,'maximumReferenceBoneHeadErrorNative':maximum_bone_head,
        'maximumReferenceBoneTailErrorNative':maximum_bone_tail,
        'sourceBodyAndFrozenInputsModified':False,'scenes':checks,'normalReadbackExceptions':normal_exceptions,
        'boundedRestCoverage':coverage,
        'limits':['The small central rest coverage grid does not certify complete surface or every posed triangle clearance.',
                  'Plates, tassets and curves retain rigid reference-bone construction; skirt has a bounded analytic field.',
                  'The source body and glove/boot construction remain Robert/Moranar-derived; source closures are retained.',
                  'Head, hair and materials are provisional; this is not final Б4 shape or user art acceptance.',
                  'Native NIF armor export, game animations/equipment/lighting and installed replacement remain UNIMPLEMENTED/UNTESTED.']}
    (directory/'scene_verification.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')
    return receipt


def surface_verification_summary(directory, surface_profile):
    """Collect current bounded evidence; stale trials never become final proof."""
    root=Path(__file__).resolve().parents[1]
    directory=directory.resolve();surface_profile=surface_profile.resolve()
    assert directory==root/'docs/assets/bodies/female_fit_v1/surface_study_v8'
    def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
    def relative(path):return str(path.resolve().relative_to(root))
    def record(path):return {'file':relative(path),'sha256':digest(path),'bytes':path.stat().st_size}
    def load(path):return json.loads(path.read_text())
    profile=load(surface_profile)
    body_path=(root/profile['bodyJson']).resolve()
    garment_path=(root/profile['garmentsJson']).resolve()
    hashes={'body':digest(body_path),'garments':digest(garment_path),'profile':digest(surface_profile)}
    assert hashes['body']==profile['bodyJsonSha256']
    render_path=directory/'review/surface_study_report.json'
    scene_path=directory/'scene_verification.json'
    viewer_path=directory/'viewer_receipt.json'
    recipe_path=directory/'surface_comparison_recipe.json'
    render=load(render_path);scene=load(scene_path);viewer=load(viewer_path);recipe=load(recipe_path)
    surface=render['surfaceStudy']
    assert not surface['clayFitTrial']
    assert render['studyInputJsonSha256']==hashes['body']==scene['bodyJsonSha256']==viewer['sourceBodyJsonSha256']
    assert surface['garmentsSha256']==hashes['garments']==scene['surfaceInputs']['garmentsSha256']==viewer['garmentsSha256']
    assert surface['profileSha256']==hashes['profile']==scene['surfaceInputs']['materialProfileSha256']==viewer['materialProfileSha256']
    assert render['studyRendererSha256']==digest(root/'tools/blender_dark_seducer_blockout.py')
    assert scene['verifierSha256']==digest(Path(__file__))
    assert scene['status'].startswith('PASS')
    textures={row['key']:row for row in surface['textures']}
    assert set(textures)=={'skinBaseColor','skinRoughness','skinMicroHeight','linenBaseColor'}
    for key,row in textures.items():
        assert row['packed'] and row['sha256']==row['packedSha256']==digest(root/profile['textures'][key])
        assert scene['surfaceInputs']['texturesSha256'][key]==row['sha256']
    assert viewer['viewer']['defaultPose']=='a' and viewer['viewer']['materialPreview'] and viewer['viewer']['imagesPacked']
    final_viewer=directory/'surface_full_body_view.blend'
    assert digest(final_viewer)==viewer['viewer']['sha256']==surface['viewer']['sha256']
    render_paths=[directory/'review'/row['file'] for row in render['formStudy']['views']]
    assert len(render_paths)==len(set(render_paths))==82,'Complete default 82-view surface review required'
    pose_names={row['pose'] for row in render['formStudy']['poses']}
    assert pose_names=={'t','a','down','raised','closefeet','stride','sit','squat'}
    scene_paths=[]
    for row in scene['scenes']:
        path=directory/row['scene'];assert digest(path)==row['sha256'];scene_paths.append(path)
    assert len(scene_paths)==9 and final_viewer in scene_paths
    sheet_paths=[]
    for sheet in recipe['sheets']:
        path=root/sheet['file'];assert digest(path)==sheet['sha256'];sheet_paths.append(path)
        for source in sheet['inputs']:
            path=root/source['file'];assert path in render_paths
            assert digest(path)==source['sha256']
    assert {path.name for path in sheet_paths}=={
        'surface_turnaround.png','surface_detail_gallery.png','surface_pose_gallery.png'}
    input_paths=[body_path,garment_path,surface_profile,root/profile['garmentProfile'],
        *(root/profile['textures'][key] for key in textures),
        root/'tools/blender_dark_seducer_blockout.py',root/'tools/body_review_sheets.py',Path(__file__),
        root/'tools/body_study_wraps.py']
    if 'skinSourceTile' in profile['textures']:input_paths.append(root/profile['textures']['skinSourceTile'])
    garment=load(garment_path)
    if garment.get('artProfileSha256'):
        assert garment['artProfileSha256']==digest(root/profile['garmentProfile'])
    evidence=[]
    for name in ('garment_geometry_review.json','garment_motion_review.json','liner_coverage_review.json',
                 'textures/skin_uv_mapping_receipt.json','visual_review.json'):
        path=directory/name
        if not path.exists():
            evidence.append({'file':relative(path),'status':'UNTESTED / receipt absent'});continue
        data=load(path)
        claimed_body=data.get('bodySha256',data.get('sourceBodySha256'))
        claimed_garment=data.get('garmentSha256',data.get('garmentsSha256'))
        match=(claimed_body is None or claimed_body==hashes['body']) and (claimed_garment is None or claimed_garment==hashes['garments'])
        evidence.append({**record(path),'status':'MEASURED / bounded receipt, inspect its scope' if match else 'STALE / not current acceptance',
                         'claimedStatus':data.get('status'),'currentBodyAndGarmentClaimsMatch':match,
                         'scope':data.get('scope')})
    output_paths=set([*render_paths,*scene_paths,*sheet_paths,render_path,scene_path,viewer_path,recipe_path])
    for path in (directory/'review/scene_report.json',directory/'review/viewer_receipt.json'):
        if path.exists():output_paths.add(path)
    summary={
        'status':'PASS / current authoring data, packed material wiring and sampled pose readback only',
        'reviewDate':date.today().isoformat(),'bodyJsonSha256':hashes['body'],
        'garmentsSha256':hashes['garments'],'materialProfileSha256':hashes['profile'],
        'inputs':[record(path) for path in dict.fromkeys(input_paths)],
        'outputs':[record(path) for path in sorted(output_paths)],
        'receipts':{'render':record(render_path),'savedSceneMaterialAndPoseReadback':record(scene_path),
                    'viewer':record(viewer_path),'sheets':record(recipe_path),'boundedIndependentEvidence':evidence},
        'checks':{
            'currentInputAndReceiptHashes':'PASS','sourceBodyGeometryUVWeightsAndRigUnchanged':'PASS / saved-file readback against frozen body7',
            'actualSkinAndLinenShaderImageWiring':'PASS / visible skin and cloth BaseColor, scalar maps and packed PNGs read back',
            'wholeFigureViewer':'PASS / editable A pose, MATERIAL preview, hidden helper overlays',
            'authoredPoseData':'PASS / 8 poses and 9 saved scenes; real bone matrices, no direct vertex warps',
            'renderEvidence':'MEASURED / 82 actual camera renders, including higher seated-cloth views and A/raised chest details; 3 contact sheets use crop, uniform resize and labels only',
            'clothClearance':'MEASURED / separate bounded fit and visual receipts; no all-pose or whole-triangle guarantee',
            'nativeAnimationEquipmentAndGameLighting':'UNTESTED','nativeSkinAndGarmentDelivery':'UNIMPLEMENTED / authoring assets only',
            'finalUserArtAcceptance':'UNTESTED'},
        'normalReadbackExceptions':scene['normalReadbackExceptions'],
        'limits':['The inherited Groin0 supplied corner-normal readback exception remains explicit and is not a normal PASS.',
                  'The neutral head proxy is unchanged; final head and face are not modeled.',
                  'Sampled authoring poses do not certify native KF playback, ground contact or every possible animation.',
                  'Hashes cover current selected inputs and delivered review outputs; rejected fit trials and this self-referential summary are excluded.']}
    path=directory/'verification_summary.json'
    path.write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n')
    return {'file':relative(path),'sha256':digest(path),'status':summary['status'],
            'renderCount':len(render_paths),'savedSceneCount':len(scene_paths),'sheets':len(sheet_paths)}


def verify_scene(directory, stem, body, body_only):
    bpy.ops.wm.open_mainfile(filepath=str(directory / (stem + '.blend')))
    bpy.context.view_layer.update()
    assert bpy.context.scene.cycles.transparent_max_bounces >= 64
    maximum = 0.
    for row in body['meshes']:
        obj = bpy.data.objects['Requiem Fit / ' + row['name']]
        keys = obj.data.shape_keys.key_blocks
        source, target = keys[0], keys[body['bodyAsset']['id']]
        assert target.value == 1
        for key, expected in ((source, row['sourceVertices']), (target, row['vertices'])):
            error = float(np.max(abs(np.array([v.co[:] for v in key.data]) / .0125 - expected)))
            assert error < .00003, (row['name'], key.name, error)
            maximum = max(maximum, error)
        for bone, rows in row['weights'].items():
            assert all(abs(obj.vertex_groups[bone].weight(i) - weight) < .00001 for i, weight in rows)
        uv = obj.data.uv_layers['Source UV'].data
        assert all(np.max(abs(np.array(uv[loop.index].uv[:]) - row['uv'][loop.vertex_index])) < 1e-7
                   for loop in obj.data.loops)
        assert obj['body_asset_id'] == body['bodyAsset']['id']
        assert obj['nif_one_sided'] == row['renderState']['oneSided']
        if row['renderState']['oneSided']:
            mat = obj.data.materials[0]
            assert mat.use_backface_culling and mat['nativeOneSided']
    assert len(bpy.data.objects['Robert reference rig — authoring only'].data.bones) == len(body['bones'])
    if body_only:
        # Main review views must show the same real garment geometry as native;
        # a height-colored band previously disguised the chest's lower contour.
        for name in ('Tri Chest 1','Tri Groin 1'):
            obj = bpy.data.objects['Requiem Fit / ' + name]
            assert not obj.hide_render and not obj.hide_get(), name
        chest = bpy.data.objects['Requiem Fit / Tri Chest 0']
        assert len(chest.data.uv_layers) == 1
    assert bool(len(bpy.data.collections['Armor'].objects)) != body_only
    graph = bpy.context.evaluated_depsgraph_get()
    points = []
    for group in ('Body reference', 'Armor', 'Proxy head', 'Preview clothing'):
        for obj in bpy.data.collections[group].objects:
            if obj.type not in ('MESH', 'CURVE') or obj.hide_render:
                continue
            data = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
            points.extend([obj.matrix_world @ v.co for v in data.vertices])
            bpy.data.meshes.remove(data)
    bounds = np.array([np.min(points, axis=0), np.max(points, axis=0)])
    report = json.loads((directory / 'scene_report.json').read_text())
    assert report['bodyAsset']['profileSha256'] == body['bodyAsset']['profileSha256']
    if not body_only:
        assert report['geometryChecks']['maxSourceSkirtEllipseRadius'] < .99
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(directory / (stem + '_review.glb')))
    count, triangles, points = 0, 0, []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        count += 1
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
        points.extend([obj.matrix_world @ v.co for v in obj.data.vertices])
    imported = np.array([np.min(points, axis=0), np.max(points, axis=0)])
    # Original pelvis has exactly one opposite-winding duplicate. glTF removes
    # it, while the editable/native source topology intentionally retains it.
    assert count == report['evaluatedStaticReview']['objects']
    assert triangles == report['evaluatedStaticReview']['triangles'] - 1
    assert float(abs(bounds - imported).max()) < .00001
    return {'status': 'PASS', 'storedSourceAndMorphMaxErrorNativeUnits': maximum,
        'sourceUVAndWeightsRetained': True, 'bodyHasArmor': not body_only,
        'glbObjects': count, 'glbTriangles': triangles,
        'glbMaxBoundsErrorMeters': float(abs(bounds - imported).max()),
        'nativeMotionAndFullClearance': 'UNTESTED'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body-dir', type=Path)
    parser.add_argument('--direct-study-dir', type=Path, help='Read back direct target whole-body study and its eight editable poses')
    parser.add_argument('--frame-study-dir',type=Path,help='Read back the isolated raw-Robert/minimal-frame pair and its 12 saved scenes')
    parser.add_argument('--surface-study-dir',type=Path,help='Read back textured body/wrap poses and actual packed shader wiring')
    parser.add_argument('--surface-profile',type=Path,default=Path(__file__).parent/'body_assets/body3_surface_v1.json')
    parser.add_argument('--surface-summary-only',action='store_true',help='Refresh current-input/output summary from existing successful surface readback and sheets')
    parser.add_argument('--armor-study-dir',type=Path,help='Read back the separate Б4 consumer of the frozen minimal Robert body')
    parser.add_argument('--armor-profile',type=Path,default=Path(__file__).parent/'body_assets/dark_seducer_frame_fit_v1.json')
    parser.add_argument('--seducer-dir', type=Path)
    parser.add_argument('--review-date', type=date.fromisoformat, default=date.today())
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    if args.armor_study_dir:
        result=verify_armor_study(args.armor_study_dir,args.armor_profile)
        print('ARMOR_CONSUMER_VERIFIED',json.dumps({'status':result['status'],'scenes':len(result['scenes']),
            'maximumStoredBodyPositionErrorNative':result['maximumStoredBodyPositionErrorNative'],
            'coverageRegions':len(result['boundedRestCoverage']['regions'])}))
        raise SystemExit(0)
    if args.frame_study_dir:
        result=verify_frame_study(args.frame_study_dir)
        print('PAIRED_FRAME_STUDY_VERIFIED',json.dumps(result))
        raise SystemExit(0)
    if args.surface_study_dir:
        if not args.surface_summary_only:
            result=verify_direct_study(args.surface_study_dir,surface_profile=args.surface_profile)
            print('SURFACE_BODY_STUDY_VERIFIED',json.dumps({'status':result['status'],'scenes':len(result['scenes']),
                'materials':len(result['surfaceMaterialAndImageWiring']),'garments':len(result['garmentReadback'])}))
        result=surface_verification_summary(args.surface_study_dir,args.surface_profile)
        print('SURFACE_VERIFICATION_SUMMARY',json.dumps(result))
        raise SystemExit(0)
    if args.direct_study_dir:
        result=verify_direct_study(args.direct_study_dir)
        print('DIRECT_BODY_STUDY_VERIFIED',json.dumps(result))
        raise SystemExit(0)
    assert args.body_dir,'--body-dir or --direct-study-dir required'
    body = json.loads((args.body_dir / 'body.json').read_text())
    body_result = verify_scene(args.body_dir / 'review', 'female_fit_v1', body, True)
    armor_result = verify_scene(args.seducer_dir, 'dark_seducer_b4_fit_v1', body, False) if args.seducer_dir else {'status': 'NOT RUN; body-first review, earlier armor fit is stale'}
    receipt = {'date': args.review_date.isoformat(), 'tool': bpy.app.version_string,
        'scope': 'Editable source/morph/UV/weights and static GLB; no game animation acceptance',
        'body': body_result, 'armorConsumer': armor_result}
    (args.body_dir / 'scene_verification.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print('SHARED_BODY_AND_CONSUMER_VERIFIED', json.dumps(receipt))
