"""Own Б4 modeling scene; run with Blender --background --python FILE -- ARGS.

Imports the actual read-only Robert bind mesh and weights exported by the
companion script. The armature is an authoring reference, not a game skeleton
export. Proxy head and armor are explicitly preliminary geometry.
"""
import argparse
import hashlib
import json
import math
import re
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))

import bpy
import numpy as np
from mathutils import Matrix, Vector

S = .0125  # authoring display meters per game unit; not a gameplay scale edit
BODY = None
OUT = None
RIG = None
COLLECTIONS = {}
MATERIALS = {}
REPORT = {'status': '3D BLOCKOUT; NOT GAME READY', 'nativeAnimation': 'UNTESTED'}
BODY_ONLY = False
STEM = 'dark_seducer_b4'
VIEW_POSE = 'a'
ARMOR_PROFILE = None


def armor_art(section, key, default):
    """The new consumer owns its art settings; historical routes keep defaults."""
    return ARMOR_PROFILE['geometry'][section][key] if ARMOR_PROFILE is not None else default


def material(name, color, metal=0, rough=.6, one_sided=False):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*color, 1)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    mat.use_backface_culling = one_sided
    if one_sided:
        # Cycles ignores viewport backface-culling flags. Match the native NIF
        # by making only back-facing hits transparent. glTF uses doubleSided=false.
        geometry = mat.node_tree.nodes.new('ShaderNodeNewGeometry')
        transparent = mat.node_tree.nodes.new('ShaderNodeBsdfTransparent')
        mix = mat.node_tree.nodes.new('ShaderNodeMixShader')
        links = mat.node_tree.links
        links.new(geometry.outputs['Backfacing'], mix.inputs[0])
        links.new(shader.outputs[0], mix.inputs[1])
        links.new(transparent.outputs[0], mix.inputs[2])
        links.new(mix.outputs[0], mat.node_tree.nodes['Material Output'].inputs['Surface'])
        mat['nativeOneSided'] = True
    MATERIALS[name] = mat
    return mat


def armor_character_surface(name, cfg):
    """Optional owned leather/steel response, independent of geometry and maps."""
    mat = MATERIALS[name]
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes['Principled BSDF']
    model = cfg['surfaceModel']
    assert model in ('pebbled_leather_v1', 'brushed_metal_v1'), model
    position = nodes.new('ShaderNodeNewGeometry')
    position.name = 'Own material physical position'

    def noise(label, scale, vector):
        node = nodes.new('ShaderNodeTexNoise')
        node.name = label
        node.inputs['Scale'].default_value = scale
        node.inputs['Detail'].default_value = cfg['grainDetail']
        node.inputs['Roughness'].default_value = cfg['noiseRoughness']
        links.new(vector, node.inputs['Vector'])
        return node

    def mapped(label, value, limits):
        node = nodes.new('ShaderNodeMapRange')
        node.name = label
        node.inputs['To Min'].default_value = limits[0]
        node.inputs['To Max'].default_value = limits[1]
        links.new(value, node.inputs['Value'])
        return node

    if model == 'pebbled_leather_v1':
        pore = nodes.new('ShaderNodeTexVoronoi')
        pore.name = 'Own leather cell boundaries'
        pore.feature = 'DISTANCE_TO_EDGE'
        pore.inputs['Scale'].default_value = cfg['grainScale']
        links.new(position.outputs['Position'], pore.inputs['Vector'])
        relief = mapped('Own leather rounded pebble relief', pore.outputs['Distance'], (0., 1.))
        relief.interpolation_type = 'SMOOTHERSTEP'
        relief.inputs['From Max'].default_value = cfg['poreEdgeWidth']
        fine = noise('Own leather fine grain', cfg['microGrainScale'], position.outputs['Position'])
        micro = mapped('Own leather micro grain amount', fine.outputs['Fac'], (1. - cfg['microGrainMix'], 1.))
        combined = nodes.new('ShaderNodeMath')
        combined.name = 'Own leather combined grain'
        combined.operation = 'MULTIPLY'
        links.new(relief.outputs['Result'], combined.inputs[0])
        links.new(micro.outputs['Result'], combined.inputs[1])
        height = combined.outputs[0]
        broad = noise('Own leather broad grain', cfg['roughnessScale'], position.outputs['Position'])
        variation = broad.outputs['Fac']
    else:
        stretch = nodes.new('ShaderNodeVectorMath')
        stretch.name = 'Own metal brushing direction'
        stretch.operation = 'MULTIPLY'
        stretch.inputs[1].default_value = cfg['brushingVectorScale']
        links.new(position.outputs['Position'], stretch.inputs[0])
        brush = noise('Own metal fine brushed grain', cfg['grainScale'], stretch.outputs[0])
        height = variation = brush.outputs['Fac']

    rough = mapped('Own roughness variation', variation, cfg['roughnessRange'])
    links.new(rough.outputs['Result'], shader.inputs['Roughness'])
    factor = mapped('Own palette pigment factor', variation, cfg['colorFactorRange'])
    pigment = nodes.new('ShaderNodeMixRGB')
    pigment.name = 'Own palette-preserving pigment variation'
    pigment.blend_type = 'MULTIPLY'
    pigment.inputs[0].default_value = 1.
    pigment.inputs[1].default_value = (*ARMOR_PROFILE['materials'][name]['color'], 1.)
    links.new(factor.outputs['Result'], pigment.inputs[2])
    links.new(pigment.outputs['Color'], shader.inputs['Base Color'])
    bump = nodes.new('ShaderNodeBump')
    bump.name = 'Own small-scale material relief'
    bump.inputs['Strength'].default_value = cfg['bumpStrength']
    bump.inputs['Distance'].default_value = cfg['bumpDistanceNative'] * S
    links.new(height, bump.inputs['Height'])
    links.new(bump.outputs['Normal'], shader.inputs['Normal'])
    shader.inputs['Anisotropic'].default_value = cfg['anisotropic']
    shader.inputs['Specular IOR Level'].default_value = cfg['specularIORLevel']
    mat['ownAuthoringSurfaceDetail'] = True
    mat['ownMaterialSurfaceModel'] = model


def armor_textile_surface(name,cfg):
    """Opt-in physical yarn chart: interlaced relief and soft fibre response."""
    assert cfg['surfaceModel']=='woven_textile_v1'
    mat=MATERIALS[name];nodes=mat.node_tree.nodes;links=mat.node_tree.links
    shader=nodes['Principled BSDF']
    chart=nodes.new('ShaderNodeUVMap');chart.name='Own sewn textile chart'
    chart.uv_map=cfg['uvMap']

    def math_node(label,operation,a,b=None):
        node=nodes.new('ShaderNodeMath');node.name=label;node.operation=operation
        if hasattr(a,'node'):links.new(a,node.inputs[0])
        else:node.inputs[0].default_value=a
        if b is not None:
            if hasattr(b,'node'):links.new(b,node.inputs[1])
            else:node.inputs[1].default_value=b
        return node.outputs[0]

    def mapped(label,value,limits):
        node=nodes.new('ShaderNodeMapRange');node.name=label
        node.inputs['To Min'].default_value=limits[0];node.inputs['To Max'].default_value=limits[1]
        links.new(value,node.inputs['Value']);return node

    yarns=nodes.new('ShaderNodeVectorMath');yarns.name='Own textile physical yarn pitches'
    yarns.operation='MULTIPLY'
    yarns.inputs[1].default_value=tuple(1/(pitch*S) for pitch in cfg['threadPitchNative'])+(1.,)
    links.new(chart.outputs['UV'],yarns.inputs[0])
    xy=nodes.new('ShaderNodeSeparateXYZ');xy.name='Own warp and weft coordinates'
    links.new(yarns.outputs[0],xy.inputs[0])
    humps=[];cells=[]
    for axis,label in (('X','warp'),('Y','weft')):
        fraction=math_node('Own '+label+' yarn fraction','FRACT',xy.outputs[axis])
        sine=math_node('Own '+label+' rounded yarn','SINE',math_node('Own '+label+' yarn phase','MULTIPLY',fraction,math.pi))
        humps.append(math_node('Own '+label+' yarn crown','POWER',sine,cfg['threadCrownPower']))
        cells.append(math_node('Own '+label+' crossing index','FLOOR',xy.outputs[axis]))
    parity=math_node('Own alternating plain weave crossing','PINGPONG',math_node('Own textile crossing sum','ADD',cells[0],cells[1]),1.)
    warp=math_node('Own upper warp segment','MULTIPLY',humps[0],
        math_node('Own warp over-under amount','ADD',math_node('Own warp over-under contrast','MULTIPLY',parity,cfg['interlaceContrast']),1-cfg['interlaceContrast']))
    weft=math_node('Own upper weft segment','MULTIPLY',humps[1],
        math_node('Own weft over-under amount','SUBTRACT',1.,math_node('Own weft under amount','MULTIPLY',parity,cfg['interlaceContrast'])))
    woven=math_node('Own actual interlaced yarn relief','MAXIMUM',warp,weft)
    slub_vector=nodes.new('ShaderNodeVectorMath');slub_vector.name='Own irregular fibre direction'
    slub_vector.operation='MULTIPLY';slub_vector.inputs[1].default_value=cfg['slubVectorScale']
    links.new(chart.outputs['UV'],slub_vector.inputs[0])
    fibre=nodes.new('ShaderNodeTexNoise');fibre.name='Own small yarn fibre variation'
    fibre.inputs['Scale'].default_value=cfg['slubScale'];fibre.inputs['Detail'].default_value=cfg['grainDetail']
    fibre.inputs['Roughness'].default_value=cfg['noiseRoughness']
    links.new(slub_vector.outputs[0],fibre.inputs['Vector'])
    fibre_gain=mapped('Own restrained slub relief',fibre.outputs['Fac'],[1-cfg['slubReliefMix'],1.])
    relief=math_node('Own textile relief with fine fibres','MULTIPLY',woven,fibre_gain.outputs['Result'])
    broad=nodes.new('ShaderNodeTexNoise');broad.name='Own subtle textile pigment variation'
    broad.inputs['Scale'].default_value=cfg['pigmentScale'];broad.inputs['Detail'].default_value=cfg['grainDetail']
    broad.inputs['Roughness'].default_value=cfg['noiseRoughness']
    links.new(chart.outputs['UV'],broad.inputs['Vector'])
    factor=mapped('Own palette pigment factor',broad.outputs['Fac'],cfg['colorFactorRange'])
    pigment=nodes.new('ShaderNodeMixRGB');pigment.name='Own palette-preserving pigment variation'
    pigment.blend_type='MULTIPLY';pigment.inputs[0].default_value=1.
    pigment.inputs[1].default_value=(*ARMOR_PROFILE['materials'][name]['color'],1.)
    links.new(factor.outputs['Result'],pigment.inputs[2]);links.new(pigment.outputs['Color'],shader.inputs['Base Color'])
    rough=mapped('Own roughness variation',broad.outputs['Fac'],cfg['roughnessRange'])
    links.new(rough.outputs['Result'],shader.inputs['Roughness'])
    bump=nodes.new('ShaderNodeBump');bump.name='Own small-scale material relief'
    bump.inputs['Strength'].default_value=cfg['bumpStrength'];bump.inputs['Distance'].default_value=cfg['bumpDistanceNative']*S
    links.new(relief,bump.inputs['Height']);links.new(bump.outputs['Normal'],shader.inputs['Normal'])
    shader.inputs['Anisotropic'].default_value=cfg['anisotropic']
    shader.inputs['Specular IOR Level'].default_value=cfg['specularIORLevel']
    shader.inputs['Sheen Weight'].default_value=cfg['sheenWeight']
    shader.inputs['Sheen Roughness'].default_value=cfg['sheenRoughness']
    shader.inputs['Sheen Tint'].default_value=(*cfg['sheenTint'],1.)
    mat['ownAuthoringSurfaceDetail']=True;mat['ownMaterialSurfaceModel']=cfg['surfaceModel']


def armor_surface_details():
    """Restrained authoring grain/weave; no external maps or native shader edit."""
    if ARMOR_PROFILE is None or not ARMOR_PROFILE.get('surfaceDetails'):
        return
    for name, cfg in ARMOR_PROFILE['surfaceDetails'].items():
        if cfg.get('surfaceModel')=='woven_textile_v1':
            armor_textile_surface(name,cfg)
            continue
        if cfg.get('surfaceModel'):
            armor_character_surface(name, cfg)
            continue
        mat=MATERIALS[name];nodes=mat.node_tree.nodes;links=mat.node_tree.links
        shader=nodes['Principled BSDF']
        position=nodes.new('ShaderNodeNewGeometry')
        noise=nodes.new('ShaderNodeTexNoise');noise.name='Own restrained surface grain'
        noise.inputs['Scale'].default_value=cfg['grainScale']
        noise.inputs['Detail'].default_value=cfg['grainDetail']
        noise.inputs['Roughness'].default_value=.58
        links.new(position.outputs['Position'],noise.inputs['Vector'])
        rough=nodes.new('ShaderNodeMapRange');rough.name='Own roughness variation'
        rough.inputs['To Min'].default_value=cfg['roughnessRange'][0]
        rough.inputs['To Max'].default_value=cfg['roughnessRange'][1]
        links.new(noise.outputs['Fac'],rough.inputs['Value'])
        links.new(rough.outputs['Result'],shader.inputs['Roughness'])
        height=noise.outputs['Fac']
        if cfg.get('weaveScale'):
            waves=[]
            for direction in ('X','Z'):
                wave=nodes.new('ShaderNodeTexWave');wave.bands_direction=direction
                wave.inputs['Scale'].default_value=cfg['weaveScale']
                wave.inputs['Distortion'].default_value=.25
                links.new(position.outputs['Position'],wave.inputs['Vector'])
                waves.append(wave.outputs['Fac'])
            multiply=nodes.new('ShaderNodeMath');multiply.operation='MULTIPLY'
            links.new(waves[0],multiply.inputs[0]);links.new(waves[1],multiply.inputs[1])
            height=multiply.outputs[0]
        bump=nodes.new('ShaderNodeBump');bump.name='Own small-scale material relief'
        bump.inputs['Strength'].default_value=cfg['bumpStrength']
        bump.inputs['Distance'].default_value=cfg['bumpDistanceNative']*S
        links.new(height,bump.inputs['Height']);links.new(bump.outputs['Normal'],shader.inputs['Normal'])
        mat['ownAuthoringSurfaceDetail']=True
    REPORT['materialDetail']={'settings':ARMOR_PROFILE['surfaceDetails'],
        'status':'IMPLEMENTED procedural authoring grain/weave, not baked game maps',
        'baseColorsUnchanged':True,'nativeMaterials':'UNTESTED'}
    if any(cfg.get('surfaceModel') for cfg in ARMOR_PROFILE['surfaceDetails'].values()):
        REPORT['materialDetail'].update(
            status='IMPLEMENTED separate pebbled-leather and brushed-metal authoring shaders; not baked game maps',
            baseColorsUnchanged=False, basePaletteAnchorsUnchanged=True)
    if any(cfg.get('surfaceModel')=='woven_textile_v1' for cfg in ARMOR_PROFILE['surfaceDetails'].values()):
        REPORT['materialDetail']['status']='IMPLEMENTED separate woven-textile, pebbled-leather and brushed-metal authoring shaders; not baked game maps'


def collection(name):
    if name not in COLLECTIONS:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
        COLLECTIONS[name] = c
    return COLLECTIONS[name]


def relocate(obj, group):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    collection(group).objects.link(obj)


def mesh(name, vertices, faces, mat, group='Armor', bone=None, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata((np.asarray(vertices) * S).tolist(), [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    collection(group).objects.link(obj)
    obj.data.materials.append(MATERIALS[mat])
    for p in data.polygons:
        p.use_smooth = smooth
    if bone:
        obj.vertex_groups.new(name=bone).add(list(range(len(data.vertices))), 1, 'REPLACE')
        deform = obj.modifiers.new('Reference bone only', 'ARMATURE')
        deform.object = RIG
    return obj


def source_body(payload, direct_mesh=False):
    global RIG
    arm = bpy.data.armatures.new('Robert source bone reference')
    RIG = bpy.data.objects.new('Robert reference rig — authoring only', arm)
    collection('Body reference').objects.link(RIG)
    bpy.context.view_layer.objects.active = RIG
    RIG.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    children = {name: [] for name in payload['bones']}
    for name, row in payload['bones'].items():
        if row['parent']:
            children[row['parent']].append(name)
    for name, row in payload['bones'].items():
        bone = arm.edit_bones.new(name)
        head = np.asarray(row['world'])[:3, 3]
        tails = [np.asarray(payload['bones'][c]['world'])[:3, 3] for c in children[name]]
        tails = [p for p in tails if np.linalg.norm(p - head) > .1]
        # Toe/finger leaves are intentionally short, never zero-length bones.
        tail = tails[0] if tails else head + np.array([0, 0, 1.3])
        bone.head, bone.tail = Vector(head * S), Vector(tail * S)
    for name, row in payload['bones'].items():
        if row['parent']:
            arm.edit_bones[name].parent = arm.edit_bones[row['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    RIG.select_set(False)
    for row in payload['meshes']:
        name = row['name']
        lower = name.lower()
        mat = 'Glove skin' if not BODY_ONLY and any(w in lower for w in ('hand', 'wrist')) else 'Skin reference'
        if name in ('Tri Chest 1', 'Tri Groin 1'):
            mat = 'Underwear reference'
        original = row.get('sourceVertices')
        prefix = 'Requiem Fit / ' if original is not None else 'Robert / '
        points = row['vertices'] if direct_mesh or original is None else original
        obj = mesh(prefix + name, points, row['faces'], mat, 'Body reference')
        if original is not None and not direct_mesh:
            obj.shape_key_add(name='Robert original — credited source')
            key = obj.shape_key_add(name=payload['bodyAsset']['id'])
            for vertex, point in zip(key.data, row['vertices']):
                vertex.co = Vector(point) * S
            key.value = 1
        if original is not None:
            obj['body_asset_id'] = payload['bodyAsset']['id']
            obj['derivative_of'] = payload['bodyAsset']['derivativeOf']
        obj.data.normals_split_custom_set_from_vertices(row['normals'])
        obj['source_mesh'] = payload['source']
        obj['source_sha256'] = payload['sha256']
        obj['nif_one_sided'] = row.get('renderState', {}).get('oneSided', name not in ('Tri Chest 1', 'Tri Groin 1'))
        # Retain the exact source geometry, UVs and weights in the .blend file.
        uv = obj.data.uv_layers.new(name='Source UV')
        for loop in obj.data.loops:
            uv.data[loop.index].uv = row['uv'][loop.vertex_index]
        for bone, values in row['weights'].items():
            group = obj.vertex_groups.new(name=bone)
            for index, weight in values:
                group.add([index], weight, 'REPLACE')
        if not direct_mesh:
            deform = obj.modifiers.new('Actual source skin weights', 'ARMATURE')
            deform.object = RIG
    bpy.context.view_layer.update()
    if direct_mesh:
        checks = []
        for row in payload['meshes']:
            obj = next(obj for obj in collection('Body reference').objects
                       if obj.type == 'MESH' and obj.name.endswith(' / '+row['name']))
            actual = np.asarray([vertex.co[:] for vertex in obj.data.vertices])/S
            expected = np.asarray(row['vertices'])
            supplied = np.asarray(row['normals'])
            expected_normals = supplied[[loop.vertex_index for loop in obj.data.loops]]
            expected_normals /= np.linalg.norm(expected_normals, axis=1)[:,None]
            actual_normals = np.asarray([normal.vector[:] for normal in obj.data.corner_normals])
            actual_lengths = np.linalg.norm(actual_normals, axis=1)
            actual_normals /= np.maximum(actual_lengths[:,None], 1e-12)
            dots = np.sum(actual_normals*expected_normals, axis=1)
            angles = np.degrees(np.arccos(np.clip(dots, -1, 1)))
            weight_error=max((abs(obj.vertex_groups[bone].weight(index)-weight)
                for bone,values in row['weights'].items() for index,weight in values),default=0.)
            assert weight_error < 1e-7
            checks.append({'mesh': row['name'],
                           'maximumPositionErrorNative': float(np.max(np.abs(actual-expected))),
                           'maximumSuppliedNormalAngleDegrees': float(np.max(angles)),
                           'zeroLengthReadbackNormals': int(np.count_nonzero(actual_lengths < 1e-8)),
                           'maximumSuppliedWeightError': float(weight_error),
                           'shapeKeys': obj.data.shape_keys is not None,
                           'deformationModifiers': len(obj.modifiers)})
        REPORT['studyDirectMeshChecks'] = checks
        REPORT['studyNormalReadbackExceptions'] = [row for row in checks
            if row['maximumSuppliedNormalAngleDegrees'] > .1 or row['zeroLengthReadbackNormals']]
        REPORT['referenceGeometry'] = ('Supplied candidate vertices and vertex normals directly; '
                                       'no source Basis/target shape keys or armature deformation')


def srgb_linear(values):
    return [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in values]


def surface_study(profile_path, input_sha, clay_trial=False):
    """Attach owned textures and actual cloth meshes to the existing body scene.

    Body data is never altered. The temporary clay mode is explicit and only
    permits fit review before the owned skin bake exists; final mode requires
    every configured material bitmap and packs those real files in the BLEND.
    """
    root=Path(__file__).resolve().parents[1]
    profile_bytes=profile_path.read_bytes()
    profile=json.loads(profile_bytes)
    assert input_sha==profile['bodyJsonSha256'],'Surface study requires the frozen approved body7 input'
    garment_path=(root/profile['garmentsJson']).resolve()
    garment_bytes=garment_path.read_bytes()
    garments=json.loads(garment_bytes)
    assert garments['sourceBodySha256']==input_sha,'Garments were fitted to a different body'
    assert garments['bones']==BODY['bones'],'Garments must share the exact existing reference bones'
    texture_receipts=[]

    def texture(key, colorspace):
        path=(root/profile['textures'][key]).resolve()
        assert path.is_file(),f'Required owned surface texture is not ready: {key}: {path}'
        image=bpy.data.images.load(str(path),check_existing=True)
        image.filepath=str(path)
        image.reload()
        image.colorspace_settings.name=colorspace
        image.pack()
        image.filepath=bpy.path.relpath(str(path),start=str(OUT))
        texture_receipts.append({'key':key,'file':str(path.relative_to(root)),
            'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
            'colorSpace':colorspace,'pixels':list(image.size),'packed':image.packed_file is not None,
            'packedSha256':hashlib.sha256(image.packed_file.data).hexdigest()})
        return image

    def image_node(mat, image):
        node=mat.node_tree.nodes.new('ShaderNodeTexImage')
        node.image=image
        node.interpolation='Linear'
        node.extension='REPEAT'
        return node

    def apply_bitmap_material(mat, parameters, base_image, roughness_image=None, height_image=None, skin=False):
        shader=mat.node_tree.nodes['Principled BSDF']
        shader.inputs['Roughness'].default_value=parameters['roughness']
        shader.inputs['Specular IOR Level'].default_value=parameters['specularIORLevel']
        shader.inputs['Subsurface Weight'].default_value=parameters.get('subsurfaceWeight',0.)
        base=image_node(mat,base_image)
        tint=mat.node_tree.nodes.new('ShaderNodeMixRGB')
        tint.blend_type='MULTIPLY'
        tint.inputs[0].default_value=1
        tint.inputs[2].default_value=(*parameters['baseColor'],1)
        mat.node_tree.links.new(base.outputs['Color'],tint.inputs[1])
        mat.node_tree.links.new(tint.outputs[0],shader.inputs['Base Color'])
        if roughness_image is not None:
            rough=image_node(mat,roughness_image)
            mat.node_tree.links.new(rough.outputs['Color'],shader.inputs['Roughness'])
        height=image_node(mat,height_image) if height_image is not None else base
        bump=mat.node_tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=parameters['microBumpStrength' if skin else 'bumpStrength']
        bump.inputs['Distance'].default_value=parameters['microBumpDistanceNative' if skin else 'bumpDistanceNative']*S
        mat.node_tree.links.new(height.outputs['Color'],bump.inputs['Height'])
        mat.node_tree.links.new(bump.outputs['Normal'],shader.inputs['Normal'])
        mat['ownedSurfaceMaterial']=True
        mat['colorCalibration']='Baked image owns skin tone; only configured white multiplier in BSDF'

    # The deferred head gets one quiet average color, never the body UV atlas.
    proxy=profile['materials']['proxyHead']
    head_mat=material('Surface proxy head average only',srgb_linear(proxy['baseColorSRGB']),0,proxy['roughness'])
    for obj in collection('Proxy head').objects:
        if obj.type=='MESH':
            obj.data.materials.clear()
            obj.data.materials.append(head_mat)
    linen=material('Owned linen wraps',(.65,.61,.50),0,profile['materials']['linen']['roughness'],one_sided=True)
    apply_bitmap_material(linen,profile['materials']['linen'],texture('linenBaseColor','sRGB'))
    if not clay_trial:
        skin=MATERIALS['Skin reference']
        apply_bitmap_material(skin,profile['materials']['skin'],texture('skinBaseColor','sRGB'),
            texture('skinRoughness','Non-Color'),texture('skinMicroHeight','Non-Color'),skin=True)
        skin.diffuse_color=(*srgb_linear(profile['skinBake']['targetMeanSRGB']),1)
    checks=[]
    for row in garments['meshes']:
        assert row['material']=='linen' and row['thicknessGeometry']
        assert row['renderState']['oneSided']
        obj=mesh('Body3 Wrap / '+row['name'],row['vertices'],row['faces'],'Owned linen wraps','Linen wraps')
        obj.data.normals_split_custom_set_from_vertices(row['normals'])
        uv=obj.data.uv_layers.new(name='Garment UV')
        for loop in obj.data.loops:uv.data[loop.index].uv=row['uv'][loop.vertex_index]
        sums=np.zeros(len(row['vertices']))
        for bone,values in row['weights'].items():
            assert bone in BODY['bones']
            group=obj.vertex_groups.new(name=bone)
            for index,weight in values:
                assert weight>=0 and math.isfinite(weight)
                group.add([index],weight,'REPLACE')
                sums[index]+=weight
        assert np.max(abs(sums-1))<1e-6
        obj['surfaceGarmentGroup']=row['garmentGroup']
        obj['surfaceGarmentSourceSha256']=hashlib.sha256(garment_bytes).hexdigest()
        obj['nif_one_sided']=True
        obj.visible_shadow=True
        vertices=np.asarray([v.co[:] for v in obj.data.vertices])/S
        checks.append({'mesh':row['name'],'vertices':len(row['vertices']),'triangles':len(row['faces']),
            'maximumPositionReadbackErrorNative':float(np.max(abs(vertices-np.asarray(row['vertices'])))),
            'weightSumMaximumError':float(np.max(abs(sums-1))),
            'group':row['garmentGroup'],'physicalUVTileExtentNative':row['uvTileExtentNative'],
            'realThicknessAndCaps':True,'rendererGeometryModifiersApplied':False})
    REPORT['surfaceStudy']={'status':'CLAY FIT TRIAL / skin texture bake not used' if clay_trial else 'IMPLEMENTED / owned bitmaps and real weighted wraps',
        'profile':str(profile_path.resolve()),'profileSha256':hashlib.sha256(profile_bytes).hexdigest(),
        'garmentsJson':str(garment_path),'garmentsSha256':hashlib.sha256(garment_bytes).hexdigest(),
        'sourceBodyJsonSha256':input_sha,'bodyGeometryUVWeightsAndNormalsModified':False,
        'oldSourceUnderwearHiddenOnlyInNewViewer':['Tri Chest 1','Tri Groin 1'],
        'textures':texture_receipts,'texturePolicy':'Real owned PNGs packed; sRGB color decoded once, scalar maps Non-Color; linen UV repeat with no extra mapping scale',
        'skinRoughnessScope':'Baked absolute roughness, not multiplied by the material mean again',
        'normalScope':'Original body7 custom geometry normals retained; tiny material bump is presentation only',
        'proxyHeadScope':'Unchanged shape; separate SRGB-to-linear average color only, no body atlas on head',
        'garmentReadback':checks,'clayFitTrial':clay_trial,'nativeDelivery':'UNIMPLEMENTED / not installed'}
    return profile


def a_pose(degrees=75):
    for name in ('Bip01 L UpperArm', 'Bip01 R UpperArm'):
        pb = RIG.pose.bones[name]
        pivot = pb.matrix.translation.copy()
        sign = 1 if pivot.x > 0 else -1
        rotate = Matrix.Rotation(math.radians(degrees * sign), 4, 'Y')
        pb.matrix = Matrix.Translation(pivot) @ rotate @ Matrix.Translation(-pivot) @ pb.matrix
    bpy.context.view_layer.update()
    REPORT['armPoseDegreesFromSourceT'] = degrees


def review_pose():
    a_pose()
    if VIEW_POSE == 'together':
        amount = BODY.get('bodyAsset', {}).get('preview', {}).get('legAdductionDegrees', 6.0)
        for name in ('Bip01 L Thigh', 'Bip01 R Thigh'):
            pb = RIG.pose.bones[name]
            pivot = pb.matrix.translation.copy()
            sign = 1 if pivot.x > 0 else -1
            rotate = Matrix.Rotation(math.radians(amount * sign), 4, 'Y')
            pb.matrix = Matrix.Translation(pivot) @ rotate @ Matrix.Translation(-pivot) @ pb.matrix
        bpy.context.view_layer.update()
        REPORT['legReviewAdductionDegrees'] = amount
    REPORT['reviewPose'] = VIEW_POSE + '; authoring pose, not native animation'


def sphere(name, center, radii, mat, group='Proxy head'):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, location=Vector(center) * S)
    obj = bpy.context.object
    obj.name = name
    obj.scale = Vector(radii) * S
    obj.data.materials.append(MATERIALS[mat])
    relocate(obj, group)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def concept_head_study():
    """CC0 facial topology, own neck fitting/color and retained common pose owner.

    Westly is a read-only proportion/style reference; none of its data is used.
    The skin mesh is derived from MakeHuman graphical assets, not authored from
    scratch and not copied from the GPL addon code. Provenance accompanies it.
    """
    from mathutils.bvhtree import BVHTree
    cfg = ARMOR_PROFILE['geometry']['head']
    source_path = Path(__file__).resolve().parent.parent / cfg['sourceMesh']
    raw = source_path.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == cfg['sourceSha256'], 'Head source changed'
    source = json.loads(raw)
    src = np.asarray(source['vertices'], dtype=float)
    # Close the source's tiny neutral mouth opening without collapsing or
    # replacing the lip loops. The outer lip volume is retained.
    mouth_y = src[:, 1]-cfg['lipLineY']
    close = np.exp(-(mouth_y/cfg['mouthClosureSpread'])**2)
    close *= np.exp(-(src[:, 0]/cfg['lipHalfWidthSource'])**6)
    close *= src[:, 2] > cfg['lipFrontGate']
    src[:, 1] -= mouth_y*cfg['mouthClosure']*close
    sx, sy, sz = cfg['scaleXYZNative']
    def convert(points):
        p = np.asarray(points, dtype=float)
        return np.column_stack((p[:, 0]*sx,
            p[:, 2]*sy + cfg['frontOffset'],
            (p[:, 1]-cfg['verticalOrigin'])*sz+cfg['chinZ']))
    vertices = convert(src)
    # Fit only our lower neck to the untouched source neck. The underlying
    # head above the mandibular transition retains the anatomical base shape.
    neck = next(row for row in BODY['meshes'] if row['name'] == 'Tri Neck')
    nv = np.asarray(neck['vertices'], dtype=float)
    rim = np.unique(np.round(nv[nv[:, 2] > cfg['bodyNeckMinZ']], 6), axis=0)
    center = np.array([0., cfg['neckCenterY']])
    aa = np.arctan2(rim[:, 0], rim[:, 1]-center[1])
    order = np.argsort(aa); aa = aa[order]; rim = rim[order]
    angles = np.r_[aa[-1]-math.tau, aa, aa[0]+math.tau]
    ring = np.vstack((rim[-1], rim, rim[0]))
    q = np.arctan2(src[:, 0]/cfg['sourceNeckHalfWidth'],
                   (src[:, 2]-cfg['sourceNeckCenterFront'])/cfg['sourceNeckHalfDepth'])
    desired = np.column_stack([np.interp(q, angles, ring[:, i]) for i in range(3)])
    base = convert(np.column_stack((src[:, 0],
        np.full(len(src), source['neckCutY']), src[:, 2])))
    delta = desired-base
    t = np.clip((cfg['neckBlendEndY']-src[:, 1]) /
                (cfg['neckBlendEndY']-source['neckCutY']), 0., 1.)
    t = t*t*(3-2*t)
    protection = cfg.get('neckFaceProtectionFrontSource')
    if protection:
        # A higher owned neck cut leaves very little vertical space below the
        # chin. Continue fitting the throat/nape behind the mandible, without
        # pulling the chin or the anterior face back into the BODY ring.
        u = np.clip((src[:, 2]-protection[0])/(protection[1]-protection[0]),0.,1.)
        t *= 1-u*u*(3-2*u)
    vertices += delta*t[:, None]
    # A slight overlap goes under the unchanged BODY ring rather than opening
    # an exact coplanar seam. This is authoring fit, not production skinning.
    vertices[:, 2] -= cfg['neckOverlap']*t
    posterior=cfg.get('neckPosteriorContour')
    if posterior:
        # The misplaced attachment was only part of the S-profile: the source
        # nape itself still retreats too far forward. Reshape that owned rear
        # surface while retaining the face, X/Z, body and upper skull.
        before=vertices.copy()
        triangles=before[np.asarray([(f[0],f[j],f[j+1]) for f in source['faces'] for j in range(1,len(f)-1)])]
        profile=np.asarray(posterior['sectionsNative'],dtype=float)
        profile[0,0]=float(np.median(rim[:,2]))
        profile[0,1]=float(rim[:,1].min())
        def rear_y(z,triangles=triangles):
            origin=np.array([0.,posterior['rayOriginY'],float(z)])
            return float((origin+np.array([0.,1.,0.])*ray(triangles,origin,np.array([0.,1.,0.])))[1])
        probe=posterior['derivativeProbeNative']
        profile[-1,1]=rear_y(profile[-1,0])
        neck_triangles=nv[np.asarray(neck['faces'])]
        bottom_slope=(rear_y(profile[0,0]-probe,neck_triangles)-rear_y(profile[0,0]-3*probe,neck_triangles))/(2*probe)
        top_slope=(rear_y(profile[-1,0]+probe)-rear_y(profile[-1,0]-probe))/(2*probe)
        smoothstep=lambda x: np.clip(x,0.,1.)**2*(3-2*np.clip(x,0.,1.))
        dx=before[:,0]/posterior['angularRadiusXNative']
        dy=(before[:,1]-cfg['neckCenterY'])/posterior['angularRadiusYNative']
        rear_cosine=-dy/np.maximum(np.hypot(dx,dy),1e-12)
        angular=smoothstep((rear_cosine-posterior['angularStartCosine'])/(1-posterior['angularStartCosine']))
        lower=smoothstep((before[:,2]-profile[0,0])/posterior['lowerFadeNative'])
        cache={}
        for i in np.flatnonzero((before[:,2]>profile[0,0])&(before[:,2]<profile[-1,0])&(angular>0)):
            z=float(before[i,2]);key=round(z,7)
            if key not in cache:
                target=lower_smooth_section(z,profile[:,0],profile[:,1],(bottom_slope,top_slope))
                gap=max(0.,rear_y(z)-target)
                width=posterior['softnessNative']
                cache[key]=gap*gap/(2*width) if gap<width else gap-width/2
            vertices[i,1]-=cache[key]*angular[i]*lower[i]
        displacement=before[:,1]-vertices[:,1]
        REPORT['neckPosteriorContour']={'profile':'geometry.head.neckPosteriorContour',
            'sectionsNative':profile.tolist(),'changedHeadVertices':int(np.count_nonzero(displacement>1e-8)),
            'maximumPosteriorDisplacementNative':float(displacement.max()),
            'bodyModified':False,'headXZUnchanged':True,'faceAndUpperSkullOutsideSupportUnchanged':True,
            'scope':'Owned rear-neck art contour; actual silhouette and full posterior-section review required'}
    # Keep the original ear anatomy, lengthening just its upper outer tip.
    ear = np.clip((abs(src[:, 0])-cfg['earStartX'])/cfg['earSpanX'], 0., 1.)
    ear *= np.exp(-((src[:, 1]-cfg['earTipY'])/cfg['earTipSpreadY'])**2)
    vertices[:, 0] += np.sign(src[:, 0])*cfg['earOutward']*ear
    vertices[:, 2] += cfg['earLift']*ear
    # Axis permutation reverses handedness: reverse face indices AND UVs.
    faces = [tuple(reversed(f)) for f in source['faces']]
    obj = mesh('HEAD / CC0 female foundation + own character fit', vertices, faces,
               'Skin reference', group='Proxy head')
    uv = obj.data.uv_layers.new(name='Retained CC0 source UV')
    for poly, row in zip(obj.data.polygons, source['faceUV']):
        for loop, coord in zip(poly.loop_indices, reversed(row)):
            uv.data[loop].uv = coord
    # Smooth the real eyelid/nose/lip topology; no replacement Gaussian face.
    sub = obj.modifiers.new('Anatomical surface subdivision', 'SUBSURF')
    sub.levels = cfg['subdivision']; sub.render_levels = cfg['subdivision']
    # Only this new head receives the original neck's shading at its attachment.
    # This does not change any BODY position/normal/UV/weight or weld the assets.
    neck_group=obj.vertex_groups.new(name='Own neck normal transition')
    for i, y in enumerate(src[:, 1]):
        w=float(np.clip((cfg['neckNormalBlendEndY']-y)/
                        (cfg['neckNormalBlendEndY']-source['neckCutY']),0.,1.))
        if w: neck_group.add([i],w*w*(3-2*w),'REPLACE')
    normal_fit=obj.modifiers.new('Original neck shading at own attachment','DATA_TRANSFER')
    normal_fit.object=next(o for o in collection('Body reference').objects if o.name.endswith(' / Tri Neck'))
    normal_fit.use_loop_data=True;normal_fit.data_types_loops={'CUSTOM_NORMAL'}
    normal_fit.loop_mapping='POLYINTERP_NEAREST'
    normal_fit.vertex_group=neck_group.name
    normal_fit.mix_mode='REPLACE';normal_fit.mix_factor=1.
    # Own restrained lip/eye coloring on the actual skin surface. A basecolor
    # study, not a production baked texture or a borrowed Westly map.
    skin = np.asarray(ARMOR_PROFILE['materials']['Skin reference']['color'])
    lips = np.asarray(ARMOR_PROFILE['materials']['Face lips']['color'])
    recess = np.asarray(ARMOR_PROFILE['materials']['Face recess']['color'])
    color = np.tile(skin, (len(src), 1))
    u = src[:, 0]/cfg['lipHalfWidthSource']
    taper = np.maximum(0., 1-u*u)**.65
    line = cfg['lipLineY']+cfg['lipCurveY']*(1-u*u)
    height = np.where(src[:, 1] > line, cfg['upperLipSource'], cfg['lowerLipSource'])*taper
    lip = np.clip((1-abs(src[:, 1]-line)/np.maximum(height, 1e-5))*5, 0., 1.)
    lip *= (abs(u)<1)*(src[:, 2]>cfg['lipFrontGate'])
    color = color*(1-lip[:, None])+lips*lip[:, None]
    for side in (-1, 1):
        eye = np.exp(-((src[:, 0]-side*cfg['eyeSourceX'])/cfg['eyeShadowWidth'])**4
                     -((src[:, 1]-cfg['eyeSourceY'])/cfg['eyeShadowHeight'])**4)
        eye *= (src[:, 2]>cfg['eyeShadowFrontGate'])*cfg['eyeShadowStrength']
        color = color*(1-eye[:, None])+recess*eye[:, None]
    attr = obj.data.color_attributes.new(name='Own face basecolor study',type='FLOAT_COLOR',domain='POINT')
    for item, rgb in zip(attr.data, color): item.color = (*rgb, 1.)
    face_mat = MATERIALS['Skin reference'].copy(); face_mat.name='Own face color study / CC0 topology'
    obj.data.materials[0]=face_mat
    node=face_mat.node_tree.nodes.new('ShaderNodeVertexColor');node.layer_name=attr.name
    face_mat.node_tree.links.new(node.outputs['Color'],face_mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    # Place brows on the actual evaluated skin, not on an approximate ellipsoid.
    bpy.context.view_layer.update()
    bvh=BVHTree.FromObject(obj,bpy.context.evaluated_depsgraph_get())
    def skin_front(x,z):
        hit=bvh.ray_cast(Vector((x*S,100*S,z*S)),Vector((0,-1,0)))
        assert hit[0] is not None, ('Brow outside facial skin',x,z)
        return hit[0].y/S+cfg['browLift']
    for side in (-1,1):
        brow=[]
        path=np.asarray(cfg['browPathSource'])
        sampled=[]
        for i in range(len(path)-1):
            for t in np.linspace(0.,1.,cfg['browSamplesPerSpan'],endpoint=False):
                sampled.append(path[i]*(1-t)+path[i+1]*t)
        sampled.append(path[-1])
        for x,y,w in sampled:
            p=convert([[side*x,y,0.]])[0]
            for z in (p[2]-w*sz,p[2]+w*sz):
                brow.append([p[0],skin_front(p[0],z),z])
        bf=[(i*2,i*2+1,(i+1)*2+1,(i+1)*2) for i in range(len(brow)//2-1)]
        mesh(f'HEAD / own tapered eyebrow {side}',brow,bf,'Leather',group='Proxy head')
        cx,cy,cz=convert([[side*cfg['eyeSourceX'],cfg['eyeSourceY'],cfg['eyeSourceFront']]])[0]
        rx,ry,rz=cfg['eyeRadiiNative']
        eye=sphere(f'HEAD / eyeball {side}',[cx,cy,cz],[rx,ry,rz],'Face eye white',group='Proxy head')
        # The skin's proper eyelids cover the full eyeball outside the aperture.
        def eye_disc(name,radius,mat,lift):
            points=[[cx,cy+ry+lift,cz]];ff=[];columns=48;rows=6
            for k,r in enumerate(np.linspace(0,radius,rows+1)[1:]):
                for j in range(columns):
                    a=math.tau*j/columns;dx=r*math.cos(a);dz=r*math.sin(a)
                    yy=cy+ry*math.sqrt(max(0.,1-(dx/rx)**2-(dz/rz)**2))+lift
                    points.append([cx+dx,yy,cz+dz]);n=(j+1)%columns
                    if k==0:ff.append((0,n+1,j+1))
                    else:ff.append((1+(k-1)*columns+j,1+(k-1)*columns+n,1+k*columns+n,1+k*columns+j))
            mesh(f'HEAD / {name} {side}',points,ff,mat,group='Proxy head')
        eye_disc('iris limbus',cfg['irisRadius'],'Face iris rim',.012)
        eye_disc('iris',cfg['irisRadius']-.045,'Face iris',.019)
        eye_disc('pupil',cfg['pupilRadius'],'Face pupil',.027)
    obj['sourceAssetLicense']='CC0-1.0';obj['sourceBodyModified']=False
    obj['sourceMeshSha256']=cfg['sourceSha256']
    REPORT['head']='MakeHuman CC0 female facial topology; own fitting, coloring, pointed ear/brow and eye study. Westly style reference only; no Westly data copied.'
    REPORT['conceptHeadStudy']={'profile':'geometry.head','sourceMeshSha256':cfg['sourceSha256'],
        'sourceAssetLicense':'CC0-1.0','bodySourceModified':False,
        'neckBoundaryCount':len(source['neckBoundaryOrderedVertexIds']),
        'headAssemblyOffsetFromV2Native':cfg.get('headAssemblyOffsetFromV2Native',[0,0,0]),
        'delivery':'Separate authoring head in existing pose owner; native face animation/UV baking UNTESTED',
        'status':'IMPLEMENTED authoring foundation; character likeness/user acceptance UNTESTED'}


def proxy_head():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry'].get('head',{}).get('conceptFit',False):
        return concept_head_study()
    # Robert's body NIF stops at the neck. This neutral head is visibly labeled
    # in the scene and report, never claimed as the final face or source body.
    sphere('PROXY / neutral head — not final', (0, 1.2, 130.2), (5.3, 5.4, 9.0), 'Skin reference')
    sphere('PROXY / nose volume', (0, 6.25, 130.5), (.7, 1.2, 1.6), 'Skin reference')
    REPORT['head'] = 'Neutral authored proxy; final face not modeled'


def stage():
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 24
    # Native culling discards reverse faces without a ray-depth budget.
    # BODY caps overlap through several layers; Cycles' default8 transparent
    # hits terminate rays as black patches, although the native surface is whole.
    scene.cycles.transparent_max_bounces = 64
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.resolution_x, scene.render.resolution_y = 900, 1100
    scene.render.resolution_percentage = 100
    scene.world.use_nodes = True
    scene.world.node_tree.nodes['Background'].inputs['Color'].default_value = (.32, .34, .38, 1)
    scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = .25
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = -.8
    bpy.ops.mesh.primitive_plane_add(size=2000 * S, location=(0, 0, -.7 * S))
    ground = bpy.context.object
    ground.name = 'Studio floor'
    ground.data.materials.append(MATERIALS['Floor'])
    relocate(ground, 'Presentation')
    for name, position, power, size in (
        ('Key', (-180, 220, 240), 380, 160),
        ('Fill', (180, 120, 160), 190, 160),
        ('Rim', (30, -180, 220), 400, 120),
    ):
        data = bpy.data.lights.new(name, 'AREA')
        data.energy, data.shape, data.size = power, 'DISK', size * S
        light = bpy.data.objects.new(name, data)
        collection('Presentation').objects.link(light)
        light.location = Vector(position) * S
        light.rotation_euler = (Vector((0, 0, 78)) * S - light.location).to_track_quat('-Z', 'Y').to_euler()
    data = bpy.data.cameras.new('Review camera')
    camera = bpy.data.objects.new('Review camera', data)
    collection('Presentation').objects.link(camera)
    data.type, data.ortho_scale = 'ORTHO', 156 * S
    data.lens = 70
    scene.camera = camera
    camera.location = Vector((0, 360, 75)) * S
    target = Vector((0, 1, 75)) * S
    camera.rotation_euler = (target - camera.location).to_track_quat('-Z', 'Y').to_euler()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                view = area.spaces.active.region_3d
                view.view_location, view.view_distance = target, 2.4
                view.view_rotation = camera.rotation_euler.to_quaternion()


def render_views(prefix=''):
    scene = bpy.context.scene
    camera = scene.camera
    results = []
    for name, position in (('front', (0, 360, 75)), ('side', (360, 0, 75)),
                           ('back', (0, -360, 75)), ('threequarter', (235, 320, 110))):
        camera.location = Vector(position) * S
        target = Vector((0, 1, 75)) * S
        camera.rotation_euler = (target - camera.location).to_track_quat('-Z', 'Y').to_euler()
        path = OUT / (prefix + name + '.png')
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        results.append(path.name)
    REPORT['renders'] = results


def render_chest_clay_views(prefix='detail_chest_clay_', include_back=False, study_scene=None, render=True,
                            hide_profile_arms=False):
    """Render the supplied geometry with a continuous matte torso, no bra edge.

    The optional study scene is saved only to the caller's separate study path.
    This presentation helper does not add/remove breast or nipple geometry.
    """
    scene = bpy.context.scene
    camera = scene.camera
    # Use loaded scene datablocks; global MATERIALS can be stale after reload.
    chest = next(obj for obj in scene.objects if obj.name.endswith(' / Tri Chest 0'))
    underwear = next(obj for obj in scene.objects if obj.name.endswith(' / Tri Chest 1'))
    saved_materials = list(chest.data.materials)
    saved_indices = [face.material_index for face in chest.data.polygons]
    saved_visibility = underwear.hide_render, underwear.hide_get()
    saved_camera = camera.matrix_world.copy(), camera.data.ortho_scale, camera.data.type
    saved_path = scene.render.filepath
    profile_occluders = [(obj, obj.hide_render, obj.hide_get()) for obj in scene.objects
                         if hide_profile_arms and obj.type == 'MESH'
                         and any(token in obj.name.lower() for token in (' hand', ' wrist', ' forearm', ' upper arm'))
                         and sum(vertex.co.x for vertex in obj.data.vertices) > 0]
    clay = saved_materials[0].copy()
    clay.name = 'Diagnostic continuous chest clay — temporary'
    shader = clay.node_tree.nodes.get('Principled BSDF')
    for link in list(shader.inputs['Base Color'].links):
        clay.node_tree.links.remove(link)
    shader.inputs['Base Color'].default_value = saved_materials[0].diffuse_color
    shader.inputs['Metallic'].default_value = 0
    shader.inputs['Roughness'].default_value = .8
    outputs = []
    views = [('front', (0,240,107)), ('oblique', (155,220,107)), ('profile', (240,0,107))]
    if include_back:
        views.append(('back', (0,-240,107)))
    try:
        camera.data.type = 'ORTHO'
        chest.data.materials.clear()
        chest.data.materials.append(clay)
        for face in chest.data.polygons:
            face.material_index = 0
        underwear.hide_render = True
        underwear.hide_set(True)
        for index, (name, eye) in enumerate(views):
            # In a true side projection the source T-pose hand/arm overlaps the
            # chest. Hide only the nearer (+X) arm's separate parts in profile.
            for obj, hidden_render, hidden_viewport in profile_occluders:
                obj.hide_render = name == 'profile' or hidden_render
                obj.hide_set(name == 'profile' or hidden_viewport)
            camera.data.ortho_scale = 38*S
            camera.location = Vector(eye)*S
            target = Vector((0,0,104))*S
            camera.rotation_euler = (target-camera.location).to_track_quat('-Z','Y').to_euler()
            if index == 0 and study_scene is not None:
                bpy.ops.wm.save_as_mainfile(filepath=str(study_scene))
            if render:
                path = OUT/(prefix+name+'.png')
                scene.render.filepath = str(path)
                bpy.ops.render.render(write_still=True)
                outputs.append(path.name)
    finally:
        chest.data.materials.clear()
        for mat in saved_materials:
            chest.data.materials.append(mat)
        for face, index in zip(chest.data.polygons, saved_indices):
            face.material_index = index
        underwear.hide_render, hidden = saved_visibility
        underwear.hide_set(hidden)
        for obj, hidden_render, hidden_viewport in profile_occluders:
            obj.hide_render = hidden_render
            obj.hide_set(hidden_viewport)
        camera.matrix_world = saved_camera[0]
        camera.data.ortho_scale = saved_camera[1]
        camera.data.type = saved_camera[2]
        scene.render.filepath = saved_path
        bpy.data.materials.remove(clay)

    return outputs


def render_anatomy_study(render=True):
    """Full-figure T/A study of direct target geometry, never native delivery.

    The A-pose uses Blender's weighted armature on the supplied rest vertices
    and normals. There is no Robert Basis shape-key deformation in this route.
    It is a diagnostic authoring pose, not native animation validation.
    """
    scene = bpy.context.scene
    camera = scene.camera
    scene.render.resolution_x, scene.render.resolution_y = 1500, 1400
    camera.data.type, camera.data.ortho_scale = 'ORTHO', 160*S
    parts = [obj for obj in collection('Body reference').objects if obj.type == 'MESH']
    chest_bra = next(obj for obj in parts if obj.name.endswith(' / Tri Chest 1'))
    chest_bra.hide_render = True
    chest_bra.hide_set(True)
    for obj in parts:
        obj.select_set(False)
    target = Vector((0, 1, 70))*S
    eyes = [('front', (0, 360, 70)), ('profile', (360, 0, 70)),
            ('back', (0, -360, 70)), ('oblique', (255, 330, 70))]
    front_eye = Vector(eyes[0][1])*S
    front_rotation = (target-front_eye).to_track_quat('-Z', 'Y')
    for obj in scene.objects:
        if obj.type in ('CAMERA', 'LIGHT', 'ARMATURE') or obj.name == 'Studio floor':
            obj.hide_set(True)
        if obj.name == 'Studio floor':
            obj.hide_render = True
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type != 'VIEW_3D':
                continue
            space = area.spaces.active
            space.region_3d.view_location = target
            space.region_3d.view_distance = 2.6
            space.region_3d.view_rotation = front_rotation
            space.region_3d.view_perspective = 'ORTHO'
            space.shading.type = 'SOLID'
            space.shading.color_type = 'MATERIAL'
            space.overlay.show_overlays = False

    def coordinates(obj, evaluated=False):
        data = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data if evaluated else obj.data
        return np.asarray([obj.matrix_world @ vertex.co for vertex in data.vertices])/S

    rest = {obj.name: coordinates(obj) for obj in parts}
    pose_checks = []
    renders = []
    modifiers = []
    near_arm = [obj for obj in parts if any(token in obj.name.lower()
        for token in (' hand', ' wrist', ' forearm', ' upper arm'))
        and sum(vertex.co.x for vertex in obj.data.vertices) > 0]
    try:
        for pose, degrees in (('t', 0), ('a', 75)):
            if pose == 'a':
                for obj in parts:
                    modifier = obj.modifiers.new('Diagnostic weighted A-pose only', 'ARMATURE')
                    modifier.object = RIG
                    modifiers.append((obj, modifier))
                a_pose(degrees)
                bpy.context.view_layer.update()
                hand_checks = []
                for obj in parts:
                    if ' hand' not in obj.name.lower():
                        continue
                    posed = coordinates(obj, evaluated=True)
                    before = rest[obj.name]
                    drop = float(before[:,2].mean()-posed[:,2].mean())
                    assert drop > 20, ('A-pose did not lower actual hand mesh', obj.name, drop)
                    assert np.max(abs(posed-before)) > 20
                    hand_checks.append({'mesh': obj.name,
                        'meanHandDropNativeUnits': drop,
                        'maximumCoordinateChangeNativeUnits': float(np.max(abs(posed-before)))})
                pose_checks = hand_checks
            for view, eye in eyes:
                for obj in near_arm:
                    hide = pose == 't' and view == 'profile'
                    obj.hide_render = hide
                    obj.hide_set(hide)
                camera.location = Vector(eye)*S
                camera.rotation_euler = (target-camera.location).to_track_quat('-Z', 'Y').to_euler()
                if render:
                    name = 'body_'+pose+'_'+view+'.png'
                    scene.render.filepath = str(OUT/name)
                    bpy.ops.render.render(write_still=True)
                    renders.append(name)
            for obj in near_arm:
                obj.hide_render = False
                obj.hide_set(False)
            camera.location = front_eye
            camera.rotation_euler = front_rotation.to_euler()
            bpy.ops.wm.save_as_mainfile(filepath=str(OUT/('anatomy_'+pose+'_pose.blend')))
    finally:
        for obj, modifier in modifiers:
            obj.modifiers.remove(modifier)
        for bone in RIG.pose.bones:
            bone.matrix_basis.identity()
        for obj in near_arm:
            obj.hide_render = False
            obj.hide_set(False)
        bpy.context.view_layer.update()
    maximum_rest_error = max(float(np.max(abs(coordinates(obj)-rest[obj.name]))) for obj in parts)
    assert maximum_rest_error < 1e-7
    camera.location = front_eye
    camera.rotation_euler = front_rotation.to_euler()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'anatomy_full_body_view.blend'))
    REPORT['anatomyStudy'] = {
        'scope': 'Actual direct target rest geometry plus weighted diagnostic A-pose; no native acceptance',
        'canvasPixels': [1500,1400], 'orthographicScaleNativeUnits': 160,
        'cameraTargetNative': [0,1,70], 'camerasNative': dict(eyes),
        'posesDegreesFromSourceT': {'t':0,'a':75},
        'aPoseMethod': 'Temporary Blender armature skinning of direct target rest vertices/normals; no Basis shape keys',
        'aPoseHandEvaluation': pose_checks,
        'restGeometryMaximumErrorAfterPoseRemovalNativeUnits': maximum_rest_error,
        'profileScope': 'Nearest +X arm parts hidden only in T-profile in both before/after, to expose torso; source geometry retained',
        'garments': 'Source upper bra hidden for continuous-surface study; lower garment retained',
        'sourcePartCaps': 'Existing cap surfaces remain visible; no mesh deletion or image cleanup',
        'renders': renders,
        'savedScenes': ['anatomy_t_pose.blend','anatomy_a_pose.blend','anatomy_full_body_view.blend'],
        'nativeAnimation': 'UNTESTED', 'userShapeAcceptance': 'UNTESTED'}
    return renders


def render_shoulder_study(render=True, part_ids=False, pose_names=('t','mid','a')):
    """Inspect direct target shoulder geometry and its supplied weights in poses.

    Each pose starts from the same rest rig. Native-style backface shaders and
    all source closure faces remain; part-ID passes change base color only.
    """
    scene, camera = bpy.context.scene, bpy.context.scene.camera
    scene.render.resolution_x, scene.render.resolution_y = 1400, 1000
    camera.data.type, camera.data.ortho_scale = 'ORTHO', 50*S
    target = Vector((0,0,106))*S
    parts = [obj for obj in collection('Body reference').objects if obj.type == 'MESH']
    bra = next(obj for obj in parts if obj.name.endswith(' / Tri Chest 1'))
    bra.hide_render = True
    bra.hide_set(True)
    for obj in scene.objects:
        if obj.type in ('CAMERA','LIGHT','ARMATURE') or obj.name == 'Studio floor':
            obj.hide_set(True)
        if obj.name == 'Studio floor':
            obj.hide_render = True

    def evaluated_points(obj):
        data = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        return np.asarray([obj.matrix_world @ vertex.co for vertex in data.vertices])/S

    rest = {obj.name: np.asarray([vertex.co[:] for vertex in obj.data.vertices])/S for obj in parts}
    modifiers, outputs, pose_checks = [], [], []
    original_materials = {obj.name:list(obj.data.materials) for obj in parts}
    original_indices = {obj.name:[face.material_index for face in obj.data.polygons] for obj in parts}
    diagnostic_materials = {}
    if part_ids:
        for obj in parts:
            mat = original_materials[obj.name][0].copy()
            mat.name = 'Shoulder part ID / '+obj.name
            color = ((.58,.08,.08) if obj.name.endswith(' / Tri Chest 0')
                     else (.08,.48,.1) if obj.name.endswith(' / Tri Left Upper Arm')
                     else (.06,.19,.59) if obj.name.endswith(' / Tri Right Upper Arm')
                     else (.2,.2,.2))
            mat.diffuse_color = (*color,1)
            shader = mat.node_tree.nodes.get('Principled BSDF')
            for link in list(shader.inputs['Base Color'].links):
                mat.node_tree.links.remove(link)
            shader.inputs['Base Color'].default_value = (*color,1)
            diagnostic_materials[obj.name] = mat
    try:
        for obj in parts:
            modifier = obj.modifiers.new('Diagnostic shoulder weights only','ARMATURE')
            modifier.object = RIG
            modifiers.append((obj,modifier))
        pose_degrees={'t':0,'mid':45,'a':75,'raised':-45}
        assert pose_names and len(set(pose_names)) == len(pose_names)
        assert all(name in pose_degrees for name in pose_names)
        for pose in pose_names:
            degrees=pose_degrees[pose]
            for bone in RIG.pose.bones:
                bone.matrix_basis.identity()
            bpy.context.view_layer.update()
            a_pose(degrees)
            checks=[]
            for obj in parts:
                if ' hand' not in obj.name.lower():
                    continue
                actual=evaluated_points(obj)
                checks.append({'mesh':obj.name,
                    'meanHandDropNativeUnits':float(rest[obj.name][:,2].mean()-actual[:,2].mean()),
                    'maximumCoordinateChangeNativeUnits':float(np.max(abs(actual-rest[obj.name])))})
            if degrees>0:
                assert all(row['meanHandDropNativeUnits'] > 20 for row in checks)
            elif degrees<0:
                assert all(row['meanHandDropNativeUnits'] < -20 for row in checks)
            else:
                assert max(row['maximumCoordinateChangeNativeUnits'] for row in checks) < .0001
            pose_checks.append({'pose':pose,'degreesFromSourceT':degrees,'hands':checks})
            for diagnostic in (False,True) if part_ids else (False,):
                for obj in parts:
                    obj.data.materials.clear()
                    for mat in ([diagnostic_materials[obj.name]] if diagnostic else original_materials[obj.name]):
                        obj.data.materials.append(mat)
                    for face,index in zip(obj.data.polygons,original_indices[obj.name]):
                        face.material_index = 0 if diagnostic else index
                for view,eye in (('front',(0,260,106)),('back',(0,-260,106))):
                    camera.location=Vector(eye)*S
                    camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
                    if render:
                        name='shoulder_'+pose+'_'+view+('_parts' if diagnostic else '')+'.png'
                        scene.render.filepath=str(OUT/name)
                        bpy.ops.render.render(write_still=True)
                        outputs.append(name)
            for obj in parts:
                obj.data.materials.clear()
                for mat in original_materials[obj.name]:obj.data.materials.append(mat)
                for face,index in zip(obj.data.polygons,original_indices[obj.name]):face.material_index=index
            camera.location=Vector((0,260,106))*S
            camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
            bpy.ops.wm.save_as_mainfile(filepath=str(OUT/('shoulder_'+pose+'_pose.blend')))
    finally:
        for obj,modifier in modifiers:
            obj.modifiers.remove(modifier)
        for bone in RIG.pose.bones:bone.matrix_basis.identity()
        for obj in parts:
            obj.data.materials.clear()
            for mat in original_materials[obj.name]:obj.data.materials.append(mat)
            for face,index in zip(obj.data.polygons,original_indices[obj.name]):face.material_index=index
        bpy.context.view_layer.update()
    error=max(float(np.max(abs(evaluated_points(obj)-rest[obj.name]))) for obj in parts)
    assert error<.0001
    REPORT['shoulderStudy']={
        'scope':'Direct target geometry/normals and supplied skin weights; weighted Blender poses, native motion UNTESTED',
        'canvasPixels':[1400,1000],'orthographicScaleNativeUnits':50,
        'targetNative':[0,0,106],'poses':pose_checks,
        'restCoordinateErrorNativeUnits':error,
        'sourceClosureFacesRetained':True,'allShoulderPartsVisible':True,
        'garmentScope':'Upper source bra hidden only, no diagnostic color edge on torso',
        'partIDScope':'Base color only, original backface shader retained; Chest0 red, left UpperArm green, right UpperArm blue',
        'renders':outputs,'nativeAnimation':'UNTESTED','userShapeAcceptance':'UNTESTED'}
    return outputs


def render_body_details():
    """Actual geometry close-ups under the same diagnostic studio lighting."""
    scene = bpy.context.scene
    camera = scene.camera
    previous_scale = camera.data.ortho_scale
    elbow = RIG.pose.bones['Bip01 R Forearm'].matrix.translation / S
    outward = 1 if elbow.x > 0 else -1
    views = [
        ('knees_front', Vector((0,250,47)), Vector((0,0,44)), 34),
        ('knees_side', Vector((250,0,47)), Vector((0,0,44)), 34),
        ('calves_back', Vector((0,-250,28)), Vector((0,0,28)), 52),
        ('elbow_back', elbow+Vector((outward*110,-150,10)), elbow, 30),
        ('clavicles', Vector((0,240,117)), Vector((0,0,114)), 36),
        ('shoulders_front', Vector((0,240,115)), Vector((0,0,112)), 46),
        ('shoulders_back', Vector((0,-240,115)), Vector((0,0,112)), 46),
    ]
    outputs = []
    for name, eye, target, scale in views:
        camera.data.ortho_scale = scale*S
        camera.location = eye*S
        camera.rotation_euler = (target*S-camera.location).to_track_quat('-Z','Y').to_euler()
        path = OUT/('detail_'+name+'.png')
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        outputs.append(path.name)
    outputs.extend(render_chest_clay_views())
    camera.data.ortho_scale = previous_scale
    REPORT['detailRenders'] = outputs
    REPORT['chestClayScope'] = ('Neutral front/oblique/profile geometry studies: only Chest1 underwear hidden temporarily; '
                               'Chest0 uses continuous matte clay, lower garment retained. Materials, visibility and camera '
                               'restored; no geometry or delivered native appearance changes.')


FORM_POSES = {
    't': {'armDegrees': 0, 'rotations': []},
    'a': {'armDegrees': 75, 'rotations': []},
    'down': {'armDegrees': 90, 'rotations': []},
    'raised': {'armDegrees': -45, 'rotations': []},
    'closefeet': {'armDegrees': 75, 'rotations': [
        ['Bip01 L Thigh', 'Y', 'outwardSign', 5],
        ['Bip01 R Thigh', 'Y', 'outwardSign', 5]]},
    'stride': {'armDegrees': 80, 'rotations': [
        ['Bip01 L Thigh', 'X', 1, 25], ['Bip01 R Thigh', 'X', 1, -20],
        ['Bip01 L Calf', 'X', 1, -10], ['Bip01 R Calf', 'X', 1, -25]]},
    'sit': {'armDegrees': 75, 'rotations': [
        ['Bip01 L Thigh', 'X', 1, 80], ['Bip01 R Thigh', 'X', 1, 80],
        ['Bip01 L Calf', 'X', 1, -85], ['Bip01 R Calf', 'X', 1, -85],
        ['Bip01 L Forearm', 'NATIVE_ELBOW', 1, 65], ['Bip01 R Forearm', 'NATIVE_ELBOW', 1, 65]]},
    'squat': {'armDegrees': 40, 'rotations': [
        ['Bip01 Spine', 'X', 1, -15],
        ['Bip01 L Thigh', 'X', 1, 65], ['Bip01 R Thigh', 'X', 1, 65],
        ['Bip01 L Calf', 'X', 1, -95], ['Bip01 R Calf', 'X', 1, -95],
        ['Bip01 L Foot', 'X', 1, 30], ['Bip01 R Foot', 'X', 1, 30]]},
    'deep_elbow': {'armDegrees':75,'rotations':[
        ['Bip01 L Forearm','NATIVE_ELBOW',1,110],['Bip01 R Forearm','NATIVE_ELBOW',1,110]]},
}
FORM_GALLERY_POSES = ('t','a','down','raised','closefeet','stride','sit','squat')


def reset_reference_pose():
    for bone in RIG.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()


def rotate_reference_bone(name, axis, degrees):
    """Rotate a real weighted bone around its current world pivot, no mesh warp."""
    pb = RIG.pose.bones[name]
    pivot = pb.matrix.translation.copy()
    if axis == 'NATIVE_ELBOW':
        # Source forearm hinge Z must follow the actual current upper-arm
        # rotation. A fixed world X after arm lowering also twists the wrist.
        native = Vector(np.asarray(BODY['bones'][name]['world'])[:3,2])
        actual_axis = (pb.matrix @ pb.bone.matrix_local.inverted()).to_3x3() @ native
        actual_axis.normalize()
        hand = RIG.pose.bones[name.replace('Forearm','Hand')].matrix.translation
        if actual_axis.cross(hand-pivot).y < 0:
            actual_axis.negate()
    else:
        actual_axis = Vector({'X':(1,0,0),'Y':(0,1,0),'Z':(0,0,1)}[axis])
    turn = Matrix.Rotation(math.radians(degrees), 4, actual_axis)
    pb.matrix = Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot) @ pb.matrix
    bpy.context.view_layer.update()
    return list(actual_axis)


def apply_form_pose(name):
    reset_reference_pose()
    row = FORM_POSES[name]
    a_pose(row['armDegrees'])
    applied = []
    for bone, axis, sign, degrees in row['rotations']:
        if sign == 'outwardSign':
            sign = 1 if RIG.pose.bones[bone].matrix.translation.x > 0 else -1
        resolved = rotate_reference_bone(bone, axis, sign*degrees)
        applied.append({'bone': bone, 'axisMode': axis, 'resolvedWorldAxis':resolved,'degrees': sign*degrees})
    return {'armsDegreesFromT': row['armDegrees'], 'boneRotations': applied}


def render_form_study(render=True, pose_names=FORM_GALLERY_POSES, passes=('views','poses','details'),view_filter=(),surface=False,viewer_output=None,source_underwear=False,armor=False):
    """Actual all-angle/LBS authoring gallery; no native/KF/collision proof.

    Coordinates, weights and all bind lengths stay unchanged. Only real pose
    matrices change. Saved scenes keep those editable matrices/modifiers; every
    view uses original native-sided diagnostic materials and source face caps.
    """
    scene, camera = bpy.context.scene, bpy.context.scene.camera
    parts = [obj for obj in collection('Body reference').objects if obj.type == 'MESH']
    if surface:
        parts.extend(obj for obj in collection('Linen wraps').objects if obj.type=='MESH')
    skin_parts=list(parts)
    armor_parts=list(collection('Armor').objects) if armor else []
    parts.extend(armor_parts)
    prefix='armor' if armor else 'surface' if surface else 'form'
    proxies = list(collection('Proxy head').objects)
    bra = next(obj for obj in parts if obj.name.endswith(' / Tri Chest 1'))
    bra.hide_render = not source_underwear
    bra.hide_set(not source_underwear)
    if source_underwear:
        assert not surface,'The minimal source-frame trial does not load linen wraps'
        # Both original underwear pieces remain visible, with no clearance,
        # diagnostic band or geometry operation. Match the existing neutral
        # silhouette lighting without segmented-cap self-shadow artifacts.
        for obj in parts:
            obj.visible_shadow=False
            obj.hide_render=False
            obj.hide_set(False)
    if surface:
        old_hips=next(obj for obj in parts if obj.name.endswith(' / Tri Groin 1'))
        old_hips.hide_render=True
        old_hips.hide_set(True)
    for obj in scene.objects:
        obj.select_set(False)
        if obj.type in ('CAMERA','LIGHT','ARMATURE') or obj.name == 'Studio floor':
            obj.hide_set(True)
        if obj.name == 'Studio floor':
            obj.hide_render = True
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                space = area.spaces.active
                space.overlay.show_overlays = False
                space.shading.type = 'MATERIAL' if surface or armor else 'SOLID'
                space.shading.color_type = 'MATERIAL'
                if surface:
                    space.shading.use_scene_lights=False
                    space.shading.use_scene_world=False
                space.region_3d.view_perspective = 'ORTHO'

    def points(obj, evaluated=True):
        evaluated_obj = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()) if evaluated else obj
        if obj.type=='CURVE':
            data=bpy.data.meshes.new_from_object(evaluated_obj)
            result=np.asarray([evaluated_obj.matrix_world@vertex.co for vertex in data.vertices])/S
            bpy.data.meshes.remove(data)
            return result
        return np.asarray([evaluated_obj.matrix_world @ vertex.co for vertex in evaluated_obj.data.vertices])/S

    def point_camera(eye, target, scale, pixels):
        camera.data.type, camera.data.ortho_scale = 'ORTHO', scale*S
        camera.location = Vector(eye)*S
        rotation = (Vector(target)*S-camera.location).to_track_quat('-Z','Y')
        camera.rotation_euler = rotation.to_euler()
        scene.render.resolution_x, scene.render.resolution_y = pixels
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == 'VIEW_3D':
                    space = area.spaces.active
                    space.region_3d.view_location = Vector(target)*S
                    space.region_3d.view_distance = scale*S*1.4
                    space.region_3d.view_rotation = rotation
        bpy.context.view_layer.update()

    def render_view(name, eye, target, scale, pixels=(1500,1400), hidden_arm_sign=0):
        if view_filter and name not in view_filter:
            return
        occluders = [obj for obj in parts if hidden_arm_sign and obj.type=='MESH' and any(token in obj.name.lower()
                     for token in (' hand',' wrist',' forearm',' upper arm'))
                     and hidden_arm_sign*sum(vertex.co.x for vertex in obj.data.vertices)>0]
        for obj in occluders:
            obj.hide_render = True
            obj.hide_set(True)
        point_camera(eye,target,scale,pixels)
        if render:
            scene.render.filepath = str(OUT/(name+'.png'))
            bpy.ops.render.render(write_still=True)
        views.append({'file': name+'.png' if render else None, 'name': name,
                      'eyeNative': list(eye), 'targetNative': list(target),
                      'orthographicScaleNative': scale, 'canvasPixels': list(pixels),
                      'hiddenArmSide': hidden_arm_sign})
        for obj in occluders:
            obj.hide_render = False
            obj.hide_set(False)

    if armor:reset_reference_pose()
    rest = {obj.name: points(obj,obj in armor_parts) for obj in parts}
    original_proxy_matrices = {obj.name:obj.matrix_world.copy() for obj in proxies}
    reset_reference_pose()
    head_rest = RIG.pose.bones['Bip01 Head'].matrix.copy()
    original_bones = {bone.name: np.asarray(bone.matrix_local).tolist() for bone in RIG.data.bones}
    views, checks, saved, modifiers = [], [], [], []
    assert pose_names and len(set(pose_names)) == len(pose_names)
    assert all(name in FORM_POSES for name in pose_names)
    if source_underwear:
        comparison=BODY['bodyAsset']['comparison']
        assert set(pose_names).issubset(comparison['poseCameras']),'Minimal source-frame review uses its configured bounded pose matrix'
    assert passes and all(name in ('views','poses','details') for name in passes)
    eyes = [('front',(0,360,70)),('profile_right',(360,0,70)),
            ('back',(0,-360,70)),('profile_left',(-360,0,70)),
            ('oblique_right',(255,330,70)),('oblique_left',(-255,330,70)),
            ('back_oblique_right',(255,-330,70)),('back_oblique_left',(-255,-330,70))]
    try:
        for obj in skin_parts:
            modifier = obj.modifiers.new('Diagnostic actual supplied weights — authoring only','ARMATURE')
            modifier.object = RIG
            modifier.use_deform_preserve_volume = False
            modifiers.append((obj,modifier))
        for pose in pose_names:
            recipe = apply_form_pose(pose)
            head_delta = RIG.pose.bones['Bip01 Head'].matrix @ head_rest.inverted()
            for obj in proxies:
                obj.matrix_world = head_delta @ original_proxy_matrices[obj.name]
            bpy.context.view_layer.update()
            arrays = {obj.name:points(obj) for obj in parts}
            assert all(np.isfinite(values).all() for values in arrays.values())
            changes = {name:float(np.max(np.abs(values-rest[name]))) for name,values in arrays.items()}
            if pose == 't':
                assert max(changes.values()) < .0001
            else:
                assert max(changes.values()) > 1, 'Pose must deform actual evaluated weighted vertices'
            hands = {obj.name:float(rest[obj.name][:,2].mean()-arrays[obj.name][:,2].mean())
                     for obj in parts if ' hand' in obj.name.lower()}
            if pose in ('a','down','closefeet'):
                assert min(hands.values()) > 20
            if pose == 'raised':
                assert max(hands.values()) < -20
            # The imported source can put both feet in one BODY mesh. Audit
            # each physical side from its rest-X membership, not that mesh's
            # near-zero bilateral mean, which cannot measure adduction.
            feet, rest_feet = {}, {}
            for obj in parts:
                if ' foot' not in obj.name.lower():
                    continue
                for side in (-1,1):
                    mask = rest[obj.name][:,0]*side > 0
                    if not mask.any():
                        continue
                    name = obj.name+(' / negative-X foot' if side<0 else ' / positive-X foot')
                    feet[name] = arrays[obj.name][mask].mean(axis=0).tolist()
                    rest_feet[name] = rest[obj.name][mask].mean(axis=0).tolist()
            if pose == 'closefeet':
                assert all(abs(center[0]) < abs(rest_feet[name][0]) for name,center in feet.items())
            bounds = np.concatenate(list(arrays.values())+[points(obj,False) for obj in proxies])
            zlow, zhigh = float(bounds[:,2].min()), float(bounds[:,2].max())
            target = (0,float((bounds[:,1].min()+bounds[:,1].max())/2),(zlow+zhigh)/2)
            scale = max(160.,(zhigh-zlow)*1.16)
            if source_underwear:
                # Bounds differ after even a small frame change. A paired
                # comparison must not silently recenter or resize each body.
                camera_recipe=comparison['poseCameras'][pose]
                target,scale=camera_recipe['targetNative'],camera_recipe['orthographicScaleNative']
            if armor:
                camera_recipe=ARMOR_PROFILE['review']['poseCameras'][pose]
                target,scale=camera_recipe['targetNative'],camera_recipe['orthographicScaleNative']
            row = {'pose':pose,'recipe':recipe,'maximumPerMeshChangeNative':changes,
                   'handDropNative':hands,'footCentersNative':feet,'restFootCentersNative':rest_feet,
                   'boundNative':[bounds.min(axis=0).tolist(),bounds.max(axis=0).tolist()]}
            checks.append(row)
            if 'views' in passes and pose in ('t','a'):
                for view,eye in eyes:
                    hidden_side = (1 if view == 'profile_right' else -1) if not armor and pose == 't' and view.startswith('profile') else 0
                    render_view(prefix+'_'+pose+'_'+view,eye,
                        target if source_underwear or armor else (0,1,70),scale if source_underwear or armor else 160,
                        hidden_arm_sign=hidden_side)
            if 'poses' in passes and pose not in ('t','a'):
                for view,eye in (eyes[0],eyes[1],eyes[4],eyes[2]):
                    render_view(('armor_pose_' if armor else 'surface_pose_' if surface else 'pose_')+pose+'_'+view,eye,target,scale)
            if armor and 'details' in passes and pose=='a':
                for detail in ARMOR_PROFILE['review']['detailViews']:
                    if 'focusBone' in detail:
                        focus=RIG.pose.bones[detail['focusBone']].matrix.translation/S+Vector(detail['focusOffsetNative'])
                        eye=focus+Vector(detail['eyeOffsetNative'])
                    else:eye,focus=detail['eyeNative'],detail['targetNative']
                    hidden_state=[]
                    if detail.get('hideArmor',False):
                        for obj in armor_parts:
                            hidden_state.append((obj,obj.hide_render,obj.hide_get()))
                            obj.hide_render=True;obj.hide_set(True)
                    try:
                        render_view('detail_'+detail['name'],eye,focus,detail['orthographicScaleNative'],tuple(ARMOR_PROFILE['review']['detailCanvasPixels']))
                        if detail.get('saveHeadViewer',False):
                            bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'head_review.blend'))
                            REPORT['headViewer']='head_review.blend / bare head, authored study; armor hidden'
                    finally:
                        for obj,hidden_render,hidden_view in hidden_state:
                            obj.hide_render=hidden_render;obj.hide_set(hidden_view)
            if 'details' in passes and pose == 't' and not armor:
                detail_views = [
                    ('chest_front',(0,240,107),(0,0,104),38,0),
                    ('chest_profile',(240,0,107),(0,0,104),38,1),
                    ('chest_oblique',(155,220,107),(0,0,104),38,0),
                    ('chest_back',(0,-240,107),(0,0,104),38,0),
                    ('knees_front',(0,250,47),(0,0,44),34,0),
                    ('knees_profile',(250,0,47),(0,0,44),34,0),
                    ('knees_back',(0,-250,47),(0,0,44),34,0),
                    ('knees_oblique',(160,220,47),(0,0,44),34,0),
                    ('pelvis_profile',(250,0,74),(0,0,73),48,1),
                    ('pelvis_oblique',(180,220,75),(0,0,73),48,0),
                    ('underbutt',(0,-160,42),(0,0,69),50,0),
                    ('low_front',(0,200,30),(0,0,68),70,0),
                    ('shoulders_front',(0,240,115),(0,0,112),46,0),
                    ('shoulders_back',(0,-240,115),(0,0,112),46,0),
                    ('calves_back',(0,-250,28),(0,0,28),52,0),
                ]
                for view,eye,focus,detail_scale,hide in detail_views:
                    render_view('detail_'+view,eye,focus,detail_scale,(1200,1100),hide)
                if surface:
                    for view,eye,focus,detail_scale in (
                        ('hip_cloth_front',(0,220,78),(0,0,76),43),
                        ('hip_cloth_back',(0,-220,78),(0,0,76),43),
                        ('cloth_knot',(-180,180,78),(-13,2,77),22),
                        ('linen_weave',(0,180,103),(0,12,103),12),
                        ('skin_neck',(0,220,115),(0,0,115),28),
                        ('skin_hand_back',(52,2,280),(52,2,110),20),
                        ('skin_hand_palm',(52,2,-80),(52,2,110),20),
                        ('skin_feet_top',(0,32,38),(0,10,3),40)):
                        render_view('detail_'+view,eye,focus,detail_scale,(1200,1100))
            if surface and 'details' in passes and pose in ('a','raised'):
                chest_views = (('front',(0,240,107)),('oblique',(155,220,107))) if pose=='a' else (
                    ('oblique',(155,220,107)),('back',(0,-240,107)))
                for view,eye in chest_views:
                    render_view('detail_'+pose+'_chest_'+view,eye,(0,0,104),40,(1200,1100))
            if 'details' in passes and pose in ('sit','squat','stride') and not armor:
                knee = sum((RIG.pose.bones['Bip01 '+side+' Calf'].matrix.translation/S
                            for side in ('L','R')),Vector())/2
                for view,offset in (('front',(0,250,3)),('profile',(250,0,3)),
                                    ('oblique',(160,220,3))):
                    render_view('detail_'+pose+'_knees_'+view,knee+Vector(offset),knee,34,(1200,1100))
            if 'details' in passes and pose in ('sit','deep_elbow') and not armor:
                elbow = RIG.pose.bones['Bip01 R Forearm'].matrix.translation/S
                prefix='detail_sit_elbow' if pose=='sit' else 'detail_deep_elbow'
                for view,offset in (('front',(0,220,3)),('back',(0,-220,3)),
                                    ('oblique',(160,220,3))):
                    render_view(prefix+'_'+view,elbow+Vector(offset),elbow,30,(1200,1100))
            if surface and 'details' in passes and pose=='sit':
                # Higher context cameras distinguish the outer drape from the
                # intentionally visible underside of the short seated hem.
                for view,eye,focus,detail_scale in (
                    ('front_high',(0,240,100),(0,8,79),50),
                    ('above',(0,160,180),(0,12,79),55),
                    ('oblique_high',(180,200,120),(0,8,79),55)):
                    render_view('detail_sit_cloth_'+view,eye,focus,detail_scale,(1200,1000))
            point_camera((0,360,70),target,scale,(1500,1400))
            scene['formStudyPose'] = pose
            scene['formStudyPoseRecipe'] = json.dumps(recipe,sort_keys=True)
            scene['formStudyInputSha256'] = REPORT['studyInputJsonSha256']
            scene['formStudySourceFrameOnly']=source_underwear
            scene['armorStudy']=armor
            if armor:scene['armorStudyProfileSha256']=ARMOR_PROFILE['_profileSha256']
            if surface:
                scene['surfaceStudyMaterialProfileSha256']=REPORT['surfaceStudy']['profileSha256']
                scene['surfaceStudyGarmentsSha256']=REPORT['surfaceStudy']['garmentsSha256']
            name=prefix+'_'+pose+'_pose.blend'
            bpy.ops.wm.save_as_mainfile(filepath=str(OUT/name))
            saved.append(name)
    finally:
        for obj,modifier in modifiers:
            obj.modifiers.remove(modifier)
        reset_reference_pose()
        for obj in proxies:
            obj.matrix_world = original_proxy_matrices[obj.name]
        bpy.context.view_layer.update()
    rest_error = max(float(np.max(np.abs(points(obj)-rest[obj.name]))) for obj in parts)
    assert rest_error < 1e-7
    assert set(view_filter).issubset({row['name'] for row in views}), 'Requested diagnostic view was not produced'
    assert original_bones == {bone.name:np.asarray(bone.matrix_local).tolist() for bone in RIG.data.bones}
    point_camera((0,360,70),(0,1,70),160,(1500,1400))
    scene['formStudyPose'] = 't'
    scene['formStudyPoseRecipe'] = json.dumps(FORM_POSES['t'],sort_keys=True)
    viewer_path=viewer_output or OUT/(prefix+'_full_body_view.blend')
    viewer_pose='t'
    if (surface or source_underwear or armor) and 'a' in pose_names:
        # Use the complete editable weighted A scene, not a frozen posed copy.
        # Saving to the root also remaps packed image external-copy paths.
        bpy.ops.wm.open_mainfile(filepath=str(OUT/(prefix+'_a_pose.blend')))
        viewer_pose='a'
    viewer_path.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(viewer_path),relative_remap=True)
    saved.append(str(viewer_path) if surface else viewer_path.name)
    if surface:
        REPORT['surfaceStudy']['viewer']={'file':str(viewer_path),
            'sha256':hashlib.sha256(viewer_path.read_bytes()).hexdigest(),
            'defaultPose':viewer_pose,'materialPreview':True,'imagesPacked':True,
            'sourcePoseScene':'surface_'+viewer_pose+'_pose.blend',
            'method':'Saved complete editable source-pose scene with original body data, real cloth and packed PNGs; image paths remapped to viewer location'}
        (viewer_path.parent/'viewer_receipt.json').write_text(json.dumps({
            'status':'AUTHORING / no native delivery',
            'sourceBodyJsonSha256':REPORT['studyInputJsonSha256'],
            'garmentsSha256':REPORT['surfaceStudy']['garmentsSha256'],
            'materialProfileSha256':REPORT['surfaceStudy']['profileSha256'],
            'viewer':REPORT['surfaceStudy']['viewer'],
            'textures':REPORT['surfaceStudy']['textures'],
            'clayFitTrial':REPORT['surfaceStudy']['clayFitTrial'],
            'nativeAnimationAndEquipment':'UNTESTED'},indent=2)+'\n')
    REPORT['formStudy'] = {
        'scope':'Actual target rest mesh and supplied-weight LBS poses; separate head follows the common pose owner',
        'method':'Only real pose bone matrices, no direct coordinate warp, IK or authored KF',
        'legPoseScope':'Diagnostic flexion/adduction, not production sit/stride/squat animation or ground contact',
        'proxyPoseScope':('CC0-derived head/eyes/brows follow actual Head bone delta; this is not production neck/facial skinning'
                          if armor else 'Unchanged neutral head/nose geometry follows actual Head bone delta only'),
        'restCoordinateErrorAfterPoseRemovalNative':rest_error,'restBoneMatricesUnchanged':True,
        'culling':'Original native-sided materials and closure faces retained; diagnostic self-shadow setting unchanged',
        'garmentScope':('Real owned linen-wrap meshes and supplied skin weights; source Chest1/Groin1 hidden only in this new viewer'
                        if surface else 'Original Chest1 and Groin1 retained and visible; no generated clothing, clearance or diagnostic band'
                        if source_underwear else 'Upper source Chest1 hidden for continuous matte inspection; lower source garment retained'),
        'sourceFrameOnly':source_underwear,'viewerDefaultPose':viewer_pose,
        'armorConsumer':armor,'armorPoseScope':ARMOR_PROFILE['review']['poseClearance'] if armor else None,
        'pairedComparisonCameraScope':'Fixed per-pose camera target and scale across inputs' if source_underwear else 'Existing form study framing',
        'poses':checks,'views':views,'viewFilter':list(view_filter),'savedScenes':saved,
        'nativeKF':'UNTESTED','nativeSkinExport':'UNIMPLEMENTED','collisionOrEquipmentFit':'UNTESTED',
        'userShapeAcceptance':'UNTESTED'}
    return [row['file'] for row in views if row['file']]


def ray(triangles, origin, direction, furthest=False):
    a = triangles[:, 0]
    u, v = triangles[:, 1] - a, triangles[:, 2] - a
    p = np.cross(direction, v)
    det = np.einsum('ij,ij->i', u, p)
    with np.errstate(divide='ignore', invalid='ignore', over='ignore'):
        t = origin - a
        bu = np.einsum('ij,ij->i', t, p) / det
        q = np.cross(t, u)
        bv = q @ direction / det
        distance = np.einsum('ij,ij->i', v, q) / det
    hit = (abs(det) > 1e-8) & (bu >= -1e-5) & (bv >= -1e-5) & (bu + bv <= 1.00001) & (distance > 0)
    if not hit.any():
        raise ValueError(('Body-fit ray missed', origin.tolist(), direction.tolist()))
    return float(distance[hit].max() if furthest else distance[hit].min())


def source_triangles(words):
    parts = []
    for row in BODY['meshes']:
        if any(w.lower() in row['name'].lower() for w in words):
            parts.append(np.asarray(row['vertices'])[row['faces']])
    return np.concatenate(parts)


def grid(name, points, mat, bone=None, closed=False, metal=False, flip=False, start_pole=False, end_pole=False):
    points = np.asarray(points)
    rows, cols, _ = points.shape
    faces = []
    vertices=[];indices=[]
    for r,row in enumerate(points):
        if (start_pole and r==0) or (end_pole and r==rows-1):
            indices.append([len(vertices)]*cols);vertices.append(row[0])
        else:
            indices.append(list(range(len(vertices),len(vertices)+cols)));vertices.extend(row)
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            n = (c + 1) % cols
            face=[indices[r][c],indices[r+1][c],indices[r+1][n],indices[r][n]]
            face=[i for j,i in enumerate(face) if j==0 or i!=face[j-1]]
            if face[0]==face[-1]:face.pop()
            if len(face)>=3:faces.append(tuple(face))
    if flip:faces=[tuple(reversed(face)) for face in faces]
    obj = mesh(name, vertices, faces, mat, bone=bone)
    if metal:
        solid = obj.modifiers.new('Prototype plate thickness', 'SOLIDIFY')
        solid.thickness, solid.offset = armor_art('general','plateThickness',.35) * S, 0
        solid.use_even_offset = True
        bevel = obj.modifiers.new('Readable plate edge', 'BEVEL')
        bevel.width, bevel.segments = armor_art('general','plateBevel',.08) * S, armor_art('general','plateBevelSegments',2)
    return obj


def cord(name, points, radius, mat='Edge', bone=None, cyclic=False):
    curve = bpy.data.curves.new(name, 'CURVE')
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution = '3D', radius * S, 2
    spline = curve.splines.new('POLY')
    spline.points.add(len(points) - 1)
    for dst, src in zip(spline.points, points):
        dst.co = (*((np.asarray(src) * S).tolist()), 1)
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    collection('Armor').objects.link(obj)
    curve.materials.append(MATERIALS[mat])
    if bone:
        # Parent in bone space without changing the original world transform.
        obj.parent, obj.parent_type, obj.parent_bone = RIG, 'BONE', bone
        bpy.context.view_layer.update()
        obj.matrix_world = Matrix.Identity(4)
    return obj


def edge_rows(name, points, bone=None, all_edges=True):
    width=armor_art('general','edgeRadius',.10)
    cord(name + ' / lower rim', points[0], width, bone=bone)
    cord(name + ' / upper rim', points[-1], width, bone=bone)
    if all_edges:
        cord(name + ' / side rim L', points[:, 0], width*.8, bone=bone)
        cord(name + ' / side rim R', points[:, -1], width*.8, bone=bone)


def torso_surface(theta, z, clearance=.65):
    origin = np.array([0., 1., z])
    direction = np.array([math.sin(theta), math.cos(theta), 0.])
    distance = ray(TORSO, origin, direction)
    return origin + direction * (distance + clearance)


def box(name, center, size, mat='Leather', bone=None):
    x, y, z = np.asarray(center)
    a, b, c = np.asarray(size) / 2
    v = [(x + i * a, y + j * b, z + k * c) for i, j, k in
         ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
          (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    obj = mesh(name, v, f, mat, bone=bone, smooth=False)
    bevel = obj.modifiers.new('Soft edge', 'BEVEL')
    bevel.width, bevel.segments = armor_art('general','boxBevel',.1) * S, 2
    return obj


def cuirass_armhole_lining(cfg, front_shell_rows, angles):
    """Thin fitted leather understructure from the C1 removed-pauldron inset.

    This belongs to the cuirass, rather than the arm or a hidden pauldron.
    The cut follows its metal armhole and joins the existing shoulder bridge.
    """
    lining=cfg.get('armholeLining')
    if not lining:return
    bone='Bip01 Spine2'
    def fitted(a,z):
        point=torso_surface(a,z,lining['clearanceNative'])
        # At the upper front cut the pressed steel bridges shoulder/chest
        # relief. Keep its leather foundation immediately beneath that cut,
        # rather than losing the lining inside the recessed skin contour.
        degrees=abs(math.degrees(a))
        if degrees<=cfg['sectorDegrees']+lining['frontAngularBlendDegrees']:
            signed=float(np.clip(a,angles[0],angles[-1]))
            metal=np.array([np.interp(signed,angles,front_shell_rows[-1,:,j]) for j in range(3)])
            t=float(np.clip((z-metal[2]+lining['frontVerticalBlendNative'])/lining['frontVerticalBlendNative'],0,1))
            t=t*t*(3-2*t)
            u=float(np.clip((degrees-cfg['sectorDegrees'])/lining['frontAngularBlendDegrees'],0,1))
            t*=1-u*u*(3-2*u)
            skin_radius=np.linalg.norm(point[:2]-np.array([0.,1.]))
            metal_radius=np.linalg.norm(metal[:2]-np.array([0.,1.]))-lining['frontUnderlapNative']
            point[:2]=np.array([0.,1.])+np.array([math.sin(a),math.cos(a)])*(skin_radius+t*max(0.,metal_radius-skin_radius))
        return point
    def leather_shell(name,points,side):
        obj=grid(name,points,'Leather',bone,flip=side<0)
        solid=obj.modifiers.new('Actual leather lining thickness','SOLIDIFY')
        solid.thickness=lining['thicknessNative']*S;solid.offset=0
        solid.use_even_offset=False
        return obj
    def seams(name,points,side):
        points=np.asarray(points);vertices=[];faces=[]
        for edge in (lining['stitchInsetColumn'],points.shape[1]-1-lining['stitchInsetColumn']):
            edge_points=points[:,edge]
            radial=edge_points-np.array([0.,1.,0.]);radial[:,2]=0
            radial/=np.linalg.norm(radial,axis=1)[:,None]
            edge_points=edge_points+radial*lining['stitchLiftNative']
            for j in range(1,len(edge_points)-1,lining['stitchEveryRows']):
                along=edge_points[j+1]-edge_points[j-1];along/=np.linalg.norm(along)
                across=np.cross(radial[j],along);across/=np.linalg.norm(across)
                center=edge_points[j];i=len(vertices)
                vertices.extend([center+along*x+across*y for x,y in (
                    (-lining['stitchHalfLengthNative'],-lining['stitchHalfWidthNative']),
                    (lining['stitchHalfLengthNative'],-lining['stitchHalfWidthNative']),
                    (lining['stitchHalfLengthNative'],lining['stitchHalfWidthNative']),
                    (-lining['stitchHalfLengthNative'],lining['stitchHalfWidthNative']))])
                faces.append((i,i+1,i+2,i+3) if side>0 else (i+3,i+2,i+1,i))
        mesh(name+' / stitches',vertices,faces,lining['stitchMaterial'],bone=bone)
        for edge in (0,-1):
            cord(name+' / turned leather edge '+str(edge),points[:,edge],lining['edgeRadiusNative'],mat='Leather',bone=bone)
    # The front part tracks the actual metal cut. Its continuation curves
    # below the axilla, then climbs into the existing rear leather shoulder.
    guide=[]
    for degrees in lining['frontAnglesDegrees']:
        a=math.radians(degrees)
        z=float(np.interp(a,angles,front_shell_rows[-1,:,2]))
        guide.append([a,z])
    guide.extend([[math.radians(a),z] for a,z in lining['sideRearGuideAngleZ']])
    guide=np.asarray(guide)
    centers=np.asarray([fitted(a,z) for a,z in guide])
    arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(centers,axis=0),axis=1))]
    samples=np.linspace(0,arc[-1],lining['rows'])
    chart=np.column_stack([np.interp(samples,arc,guide[:,axis]) for axis in (0,1)])
    for side in (-1,1):
        strip=[]
        for j,(a,z) in enumerate(chart):
            before=chart[max(0,j-1)];after=chart[min(len(chart)-1,j+1)]
            radius=np.linalg.norm(fitted(a,z)[:2]-np.array([0.,1.]))
            tangent=np.array([(after[0]-before[0])*radius,after[1]-before[1]])
            tangent/=np.linalg.norm(tangent)
            across=np.array([-tangent[1],tangent[0]])
            row=[]
            for q in np.linspace(-lining['halfWidthNative'],lining['halfWidthNative'],lining['columns']):
                row.append(fitted(side*(a+across[0]*q/radius),z+across[1]*q))
            strip.append(row)
        name='Cuirass / leather armhole underlining '+str(side)
        leather_shell(name,strip,side);seams(name,strip,side)
    # A broad thin saddle is the same underlying leather continued over the
    # shoulder, with the original narrower fastening bridge above it.
    bridge=cfg['shoulderBridge'];controls=np.asarray(bridge['pointsNative'],dtype=float).copy()
    attach=math.radians(bridge['frontAttachAngleDegrees'])
    controls[0]=[np.interp(attach,angles,front_shell_rows[-1,:,j]) for j in range(3)]
    controls[-1]=torso_surface(math.radians(bridge['rearAttachAngleZ'][0]),bridge['rearAttachAngleZ'][1],lining['clearanceNative'])
    for side in (-1,1):
        strip=[]
        for u in np.linspace(0,len(controls)-1,lining['shoulderRows']):
            center=np.asarray([lower_smooth_section(u,np.arange(len(controls)),controls[:,j]) for j in range(3)])
            row=[]
            for q in np.linspace(-lining['shoulderHalfWidthNative'],lining['shoulderHalfWidthNative'],lining['columns']):
                point=center+np.array([q,0.,0.])
                origin=np.array([point[0],point[1],bridge['rayOriginZ']])
                point[2]=origin[2]-ray(TORSO,origin,np.array([0.,0.,-1.]))+lining['clearanceNative']
                point[0]*=side;row.append(point)
            strip.append(row)
        name='Cuirass / leather shoulder underlining '+str(side)
        leather_shell(name,strip,side);seams(name,strip,side)
    REPORT['cuirassArmholeLining']={'reference':'C1 removed-pauldron construction inset',
        'extent':'Continuous armhole facing plus shoulder saddle beneath existing fastening bridge',
        'material':'Leather','thicknessNative':lining['thicknessNative'],
        'bodyClearanceNative':lining['clearanceNative'],'bodyAndSkeletonChanged':False}


def molded_chest_offsets(vertices, faces, settings, ray_distance):
    """Get forward offsets for a smooth leather face over the fitted lining."""
    from mathutils.bvhtree import BVHTree

    def ease(value):
        t = np.clip(value, 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    x, y, z = vertices.T
    bottom, full, until, top = settings['z']
    side, outer = settings['absX']
    rear, front = settings['y']
    influence = ease((z - bottom) / (full - bottom)) * ease((top - z) / (top - until))
    influence *= ease((outer - np.abs(x)) / (outer - side)) * ease((y - rear) / (front - rear))

    mesh = BVHTree.FromPolygons(vertices.tolist(), faces.tolist(), all_triangles=True)
    step = settings['sampleStepNative']
    xs = np.arange(-outer, outer + step, step)
    zs = np.arange(bottom, top + step, step)
    samples = np.full((len(zs), len(xs)), np.nan)
    for row, height in enumerate(zs):
        for col, lateral in enumerate(xs):
            origin = Vector((lateral, ray_distance, height))
            hit, _, _, _ = mesh.ray_cast(origin, Vector((0, -1, 0)))
            if hit is not None and hit.y > rear:
                samples[row, col] = hit.y
        seen = np.isfinite(samples[row])
        assert np.any(seen), 'Chest forming grid must intersect the fitted front panel'
        samples[row] = np.interp(xs, xs[seen], samples[row, seen])

    # Grayscale closing with a rolling paraboloid bridges hollows between
    # contact points. Blend in its upper envelope to round convex marks.
    curvature_x, curvature_z = settings['curvatureXZ']
    cost_x = curvature_x * (xs[:, None] - xs[None, :])**2
    cost_z = curvature_z * (zs[:, None] - zs[None, :])**2
    upper_x = np.max(samples[:, :, None] - cost_x[None, :, :], axis=1)
    upper = np.max(upper_x[:, None, :] - cost_z[:, :, None], axis=0)
    closed_x = np.min(upper[:, :, None] + cost_x[None, :, :], axis=1)
    closed = np.min(closed_x[:, None, :] + cost_z[:, :, None], axis=0)
    share = settings['outerSupportFraction']
    target = (1.0 - share) * closed + share * upper
    kernel = (0.25, 0.5, 0.25)
    for _ in range(settings['fieldSmoothingPasses']):
        padded = np.pad(target, 1, mode='edge')
        target = sum(
            wx * wz * padded[iz:iz + len(zs), ix:ix + len(xs)]
            for ix, wx in enumerate(kernel) for iz, wz in enumerate(kernel)
        )

    selected = np.flatnonzero(influence > 0.0)
    ix = np.clip((x[selected] - xs[0]) / step, 0, len(xs) - 1.00000001)
    iz = np.clip((z[selected] - zs[0]) / step, 0, len(zs) - 1.00000001)
    x0, z0 = ix.astype(int), iz.astype(int)
    dx, dz = ix - x0, iz - z0
    lower = (1.0 - dx) * target[z0, x0] + dx * target[z0, x0 + 1]
    higher = (1.0 - dx) * target[z0 + 1, x0] + dx * target[z0 + 1, x0 + 1]
    fitted = (1.0 - dz) * lower + dz * higher
    rise = np.maximum(0.0, fitted + settings['faceAllowanceNative'] - y[selected])
    knee, limit = settings['limitingOnsetNative'], settings['maximumForwardNative']
    assert 0 <= knee < limit, 'Invalid chest facing allowance'
    excess = np.maximum(0.0, rise - knee)
    softened = np.minimum(rise, knee) - (limit - knee) * np.expm1(-excess / (limit - knee))
    offsets = np.zeros(len(vertices))
    offsets[selected] = softened * influence[selected]
    return offsets


def fit_molded_chest_lining(garment, shell, offsets):
    """Form both walls before skinning; return the inner wall to its fitted depth."""
    # Solidify can mark the generated inner wall with a separate material
    # slot. Both slots point to the same leather, including at the cut edges.
    garment.data.materials.append(garment.data.materials[0])
    shell.material_offset = 1
    inset = garment.data.attributes.new('Leather lining fit', 'FLOAT_VECTOR', 'POINT')
    correction = np.zeros((len(garment.data.vertices), 3), dtype=np.float32)
    correction[:len(offsets), 1] = -offsets * S
    inset.data.foreach_set('vector', correction.ravel())

    group = bpy.data.node_groups.new('Requiem / fitted inner leather wall', 'GeometryNodeTree')
    for direction in ('INPUT', 'OUTPUT'):
        group.interface.new_socket(name='Geometry', in_out=direction, socket_type='NodeSocketGeometry')
    group_in = group.nodes.new('NodeGroupInput')
    group_out = group.nodes.new('NodeGroupOutput')
    slot = group.nodes.new('GeometryNodeInputMaterialIndex')
    attr = group.nodes.new('GeometryNodeInputNamedAttribute')
    attr.data_type = 'FLOAT_VECTOR'
    attr.inputs['Name'].default_value = inset.name
    set_position = group.nodes.new('GeometryNodeSetPosition')
    group.links.new(group_in.outputs['Geometry'], set_position.inputs['Geometry'])
    group.links.new(slot.outputs['Material Index'], set_position.inputs['Selection'])
    group.links.new(attr.outputs['Attribute'], set_position.inputs['Offset'])
    group.links.new(set_position.outputs['Geometry'], group_out.inputs['Geometry'])
    wall = garment.modifiers.new('Fit lining of molded chest panel', 'NODES')
    wall.node_group = group
    # Carry both formed walls through the same pose transformation.
    armature = next(modifier for modifier in garment.modifiers if modifier.type == 'ARMATURE')
    garment.modifiers.move(garment.modifiers.find(armature.name), len(garment.modifiers) - 1)


def retopologize_armhole_crown(vertices, faces, config):
    """Merge sub-gauge slivers in the cut crown before making its leather wall."""
    import bmesh
    bm = bmesh.new()
    try:
        source_index = bm.verts.layers.int.new('Original leather vertex')
        source = []
        for i, point in enumerate(vertices):
            vertex = bm.verts.new(point * S)
            vertex[source_index] = i
            source.append(vertex)
        for face in faces:
            bm.faces.new([source[int(i)] for i in face])

        def in_crown(v):
            x, y, z = v.co / S
            return (config['absX'][0] < abs(x) < config['absX'][1]
                    and config['y'][0] < y < config['y'][1]
                    and config['z'][0] < z < config['z'][1])

        region = [v for v in bm.verts if in_crown(v)]
        bmesh.ops.remove_doubles(bm, verts=region, dist=config['mergeDistanceNative'] * S)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        local = [face for face in bm.faces if all(in_crown(v) for v in face.verts)]
        bm.edges.index_update()
        edges = sorted({edge for face in local for edge in face.edges}, key=lambda edge: edge.index)
        bmesh.ops.beautify_fill(bm, faces=local, edges=edges, method='AREA')
        bm.verts.index_update()
        retained = np.asarray([v[source_index] for v in bm.verts], dtype=int)
        triangles = np.asarray([[v.index for v in face.verts] for face in bm.faces], dtype=int)
        # Remove Doubles keeps an actual representative; unaffected regions
        # retain original float64 positions and the same lining offsets.
        return vertices[retained], triangles, retained
    finally:
        bm.free()


def cuirass_leather_foundation(cfg):
    """One body-fitted, skinned leather garment, before its removable plates.

    A periodic torso chart retains shared vertices across front/shoulders/back.
    Its armholes, open back and split collar are cuts in that same surface;
    no detached U strips or overlapping shoulder saddles are constructed.
    """
    from mathutils.bvhtree import BVHTree
    f=cfg['leatherFoundation']
    rear_contour=None
    if f.get('rearWindowContour'):
        # Explicit BODY-space quarter curves: rounded crown, near-parallel
        # side and a turned lower corner. The front chart is not redesigned.
        segments=np.asarray(f['rearWindowContour']['rightCubicSegmentsXZ'],dtype=float)
        curve=[]
        for controls in segments:
            for t in np.linspace(0,1,f['rearWindowContour']['samplesPerSegment'],endpoint=False):
                curve.append((1-t)**3*controls[0]+3*t*(1-t)**2*controls[1]+3*t*t*(1-t)*controls[2]+t**3*controls[3])
        curve=np.vstack((curve,segments[-1,-1]))
        assert np.all(np.diff(curve[:,1])<0),'Rear opening sides must descend without a fold'
        rear_contour=np.vstack((curve,curve[-1]*[-1,1],curve[-2::-1]*[-1,1]))
        rear_outer_curve=None
        if f.get('rearSupportOuter',{}).get('upperRightCubicXZ'):
            controls=np.asarray(f['rearSupportOuter']['upperRightCubicXZ'],dtype=float)
            rear_outer_curve=np.asarray([(1-t)**3*controls[0]+3*t*(1-t)**2*controls[1]+3*t*t*(1-t)*controls[2]+t**3*controls[3] for t in np.linspace(0,1,80)])
            assert np.all(np.diff(rear_outer_curve[:,1])<0)
        def rear_field(x,z):
            width=float(np.interp(z,curve[::-1,1],curve[::-1,0]))
            return max(abs(x)-width,z-curve[0,1],curve[-1,1]-z)
        def rear_support_width(z):
            support=f['rearSupportOuter'];lo,full,until,hi=support['z']
            a=float(np.clip((z-lo)/(full-lo),0,1));b=float(np.clip((hi-z)/(hi-until),0,1))
            mask=a*a*(3-2*a)*b*b*(3-2*b)
            inner=float(np.interp(z,curve[::-1,1],curve[::-1,0]))
            strap_width=support['widthNative']
            if 'lowerWidthNative' in support:
                start,end=support['lowerWidthBlendZ']
                blend=float(np.clip((z-start)/(end-start),0,1))
                strap_width=support['lowerWidthNative']+(strap_width-support['lowerWidthNative'])*blend*blend*(3-2*blend)
            outer=inner+strap_width+support['releaseNative']*(1-mask)
            if rear_outer_curve is not None and z>=rear_outer_curve[-1,1]:
                outer=float(np.interp(z,rear_outer_curve[::-1,1],rear_outer_curve[::-1,0]))
            return outer
    source=next(row for row in BODY['meshes'] if row['name']=='Tri Chest 0')
    body_vertices=np.asarray(source['vertices'],dtype=float)
    body_faces=np.asarray(source['faces'],dtype=int)
    triangles=body_vertices[body_faces]
    source_normals=np.asarray(source['normals'],dtype=float)
    tree=BVHTree.FromPolygons(body_vertices.tolist(),body_faces.tolist(),all_triangles=True)
    bone_names=list(source['weights'])
    source_weights=np.zeros((len(body_vertices),len(bone_names)))
    for j,name in enumerate(bone_names):
        for i,weight in source['weights'][name]:source_weights[i,j]=weight
    native_cache={};collar_fit_cache={};sample_stats={'frontY':0,'shoulderDown':0,'radial':0}
    def barycentric(point,face):
        a,b,c=triangles[face];v0=b-a;v1=c-a;v2=point-a
        d00=v0@v0;d01=v0@v1;d11=v1@v1;d20=v2@v0;d21=v2@v1
        divisor=d00*d11-d01*d01
        assert abs(divisor)>1e-12,'Degenerate source triangle in foundation fit'
        v=(d11*d20-d01*d21)/divisor;w=(d00*d21-d01*d20)/divisor
        weights=np.clip(np.array([1-v-w,v,w]),0,1);weights/=weights.sum()
        return weights
    def source_hit(origin,direction):
        hit,normal,index,distance=tree.ray_cast(Vector(origin),Vector(direction))
        assert hit is not None,('Leather foundation source ray missed',np.asarray(origin).tolist(),np.asarray(direction).tolist())
        point=np.asarray(hit,dtype=float);bary=barycentric(point,index)
        normal=bary@source_normals[body_faces[index]]
        normal/=np.linalg.norm(normal)
        if normal@np.asarray(direction)>0:normal=-normal
        return point,normal,index,bary
    def flank_influence(value, stops):
        rising = float(np.clip((value - stops[0]) / (stops[1] - stops[0]), 0, 1))
        falling = float(np.clip((stops[3] - value) / (stops[3] - stops[2]), 0, 1))
        return rising**2 * (3 - 2*rising) * falling**2 * (3 - 2*falling)

    def leather_clearance(point,normal,minimum=False):
        base=f['fairing']['minimumClearanceNative'] if minimum else f['clearanceNative']
        flank = f.get('flankSeat')
        if flank:
            angle = abs(math.degrees(math.atan2(point[0], point[1] - 1.0)))
            amount = flank_influence(angle, flank['anglesDegrees']) * flank_influence(point[2], flank['z'])
            target = flank['minimumClearanceNative'] if minimum else flank['clearanceNative']
            base += (target - base) * amount
        seat=f.get('shoulderSeat')
        if not seat:return base
        mask=float(np.clip((normal[2]-seat['normalZ'][0])/(seat['normalZ'][1]-seat['normalZ'][0]),0,1))
        mask*=float(np.clip((abs(point[0])-seat['absX'][0])/(seat['absX'][1]-seat['absX'][0]),0,1))
        mask*=float(np.clip((seat['maximumZ']-point[2])/(seat['maximumZ']-seat['fullToZ']),0,1))
        target=seat['minimumClearanceNative'] if minimum else seat['clearanceNative']
        return base+(target-base)*mask
    def sample(a,z):
        # Query from outside toward the real source surface. An initial radial
        # hit chooses its exact chart point; front and top shoulder then use
        # their appropriate projection direction, avoiding neck extrapolation.
        key=(round(float(a),9),round(float(z),9))
        if key in native_cache:return native_cache[key]
        radial=np.array([math.sin(a),math.cos(a),0.])
        point,normal,index,bary=source_hit(np.array([0.,1.,z])+radial*f['rayDistanceNative'],-radial)
        if abs(math.degrees(a))<=f['frontProjectionHalfDegrees']:
            point,normal,index,bary=source_hit([point[0],f['rayDistanceNative'],z],[0.,-1.,0.]);sample_stats['frontY']+=1
        elif z>=f['shoulderDownMinimumZ'] and normal[2]>=f['shoulderDownNormalMinimum']:
            point,normal,index,bary=source_hit([point[0],point[1],f['rayTopZ']],[0.,0.,-1.]);sample_stats['shoulderDown']+=1
        else:sample_stats['radial']+=1
        collar_t=float(np.clip((z-f['collarFlareStartZ'])/(f['topZ']-f['collarFlareStartZ']),0,1))
        clearance=f['clearanceNative']+f['collarUpperFlareNative']*collar_t*collar_t
        garment_point=point+normal*clearance
        if z>=f['collarLoftBlendFromZ']:
            collar_key=round(float(a),9)
            if collar_key not in collar_fit_cache:
                measured=[]
                for height in np.linspace(f['collarLoftBaseZ'],f['topZ'],f['collarFitSamples']):
                    raw,_,_,_=source_hit(np.array([0.,1.,height])+radial*f['rayDistanceNative'],-radial)
                    t=(height-f['collarLoftBaseZ'])/(f['topZ']-f['collarLoftBaseZ'])
                    measured.append(np.linalg.norm(raw[:2]-np.array([0.,1.]))+f['clearanceNative']+f['collarUpperFlareNative']*t*t)
                straight=np.linspace(measured[0],measured[-1],len(measured))
                allowance=max(0.,float((np.asarray(measured)-straight).max()))
                collar_fit_cache[collar_key]=(measured[0]+allowance,measured[-1]+allowance)
            low,high=collar_fit_cache[collar_key]
            t=float(np.clip((z-f['collarLoftBaseZ'])/(f['topZ']-f['collarLoftBaseZ']),0,1))
            loft=np.array([0.,1.,z])+radial*(low*(1-t)+high*t)
            blend=float(np.clip((z-f['collarLoftBlendFromZ'])/(f['collarLoftBaseZ']-f['collarLoftBlendFromZ']),0,1));blend=blend*blend*(3-2*blend)
            garment_point=garment_point*(1-blend)+loft*blend
        result=(garment_point,normal,index,bary)
        native_cache[key]=result
        return result
    def hem(a):return lower_smooth_section(abs(math.degrees(a)),f['hemAnglesDegrees'],f['hemZ'])
    def rear_hem_z(x):
        points=np.asarray(f['rearHemContourXZ'],dtype=float)
        return lower_smooth_section(abs(x),points[:,0],points[:,1])
    def fields(a,z,body_point=None):
        degrees=abs(math.degrees(a))
        arm_distance=abs(degrees-f['armholeCenterDegrees'])
        arm_width=f['armholeFrontHalfDegrees'] if degrees<f['armholeCenterDegrees'] else f['armholeHalfDegrees']
        arm=(arm_distance/arm_width)**2+((z-f['armholeCenterZ'])/f['armholeHalfHeightNative'])**2-1
        if f.get('armholeTopBlend'):
            top=f['armholeTopBlend']
            t=float(np.clip((z-top['z'][0])/(top['z'][1]-top['z'][0]),0,1))
            # The angular ellipse is not a valid chart on the flat shoulder.
            # Fade its cut locally into the actual protected outer shoulder
            # contour, rather than retaining a medial notch and outer tongue.
            arm+=top['fieldLift']*t*t*(3-2*t)
        rear_fraction=abs(180-degrees)/f['backWindowHalfDegrees']
        rear_top=f['backWindowTopZ']-f['backWindowArchDropNative']*rear_fraction**f['backWindowPower']
        rear=max(rear_fraction-1,(z-rear_top)/f['backWindowHalfHeightNative'],
                 (f['backWindowBottomZ']-z)/f['backWindowHalfHeightNative'])
        if rear_contour is not None:
            if body_point is None and degrees>90:body_point=sample(a,z)[0]
            rear=rear_field(body_point[0],z) if body_point is not None and body_point[1]<1 else 1.
        # Vary the cut height around the same fitted collar. The back stays
        # high while the two front lips meet a lower neckline.
        front_fraction = (1.0 + math.cos(a)) * 0.5
        collar_top = f['topZ'] - f.get('collarFrontDropNative', 0.0) * front_fraction
        slit_bottom = f['frontSlitBottomZ']
        slit = f['frontSlitTopHalfDegrees'] * max(0.0, (z - slit_bottom) / (collar_top - slit_bottom))
        return [z-hem(a), collar_top-z, arm, rear, max(degrees-slit, slit_bottom-z)]
    # Subdivide the real torso surface before cutting the garment. Horizontal
    # radial charts collapse on a flat shoulder and create serrated folded
    # strips; source triangles retain that shoulder's actual surface topology.
    scaffold=body_vertices.copy();scaffold_faces=body_faces.copy()
    for _ in range(f['sourceSubdivisionLevels']):
        refined=scaffold.tolist();midpoints={};new_faces=[]
        def midpoint(i,j):
            key=tuple(sorted((int(i),int(j))))
            if key not in midpoints:
                midpoints[key]=len(refined);refined.append(((scaffold[i]+scaffold[j])/2).tolist())
            return midpoints[key]
        for a,b,c in scaffold_faces:
            ab=midpoint(a,b);bc=midpoint(b,c);ca=midpoint(c,a)
            new_faces.extend(((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)))
        scaffold=np.asarray(refined);scaffold_faces=np.asarray(new_faces,dtype=int)
    vertices=[];faces=[];chart=[];lookup={};body_anchors=[];body_anchor_normals=[]
    def coordinates(point):return math.atan2(point[0],point[1]-1.),float(point[2])
    def garment_fields(point):
        result=fields(*coordinates(point),body_point=point)
        if rear_contour is not None:result[3]=rear_field(point[0],point[2]) if point[1]<1 else 1.
        if f.get('rearSupportOuter') and point[1]<1:
            support=f['rearSupportOuter'];z=point[2];outer=rear_support_width(z)
            if support.get('rearYBlend'):
                full_y,off_y=support['rearYBlend'];v=float(np.clip((off_y-point[1])/(off_y-full_y),0,1))
                outer+=support['releaseNative']*(1-v*v*(3-2*v))
            result[2]=min(result[2],outer-abs(point[0]))
        if f.get('rearHemContourXZ') and point[1]<1:
            v=float(np.clip((1-point[1])/2,0,1));v=v*v*(3-2*v)
            result[0]=point[2]-(hem(coordinates(point)[0])*(1-v)+rear_hem_z(point[0])*v)
        if f.get('rearSidePanelTop'):
            panel=f['rearSidePanelTop'];a=abs(math.degrees(coordinates(point)[0]))
            top=lower_smooth_section(a,panel['anglesDegrees'],panel['z'])
            if panel.get('replaceFromDegrees'):
                lo,hi=panel['replaceFromDegrees'];m=float(np.clip((a-lo)/(hi-lo),0,1));m=m*m*(3-2*m)
                side_field=top-point[2]
                strap_field=rear_support_width(point[2])-abs(point[0])
                explicit=max(side_field,strap_field)
                radius=panel.get('junctionRadiusNative',0.)
                if radius>0:
                    # Smooth the concave corner where the armhole returns into
                    # its rear support. Both input fields are in native units.
                    overlap=max(0.,radius-abs(side_field-strap_field))
                    explicit+=overlap*overlap/(4*radius)
                result[2]=result[2]*f['armholeHalfHeightNative']*(1-m)+explicit*m
            elif point[1]<1:result[2]=max(result[2],top-point[2])
        cap=f['shoulderCut']
        t=float(np.clip((point[1]-cap['frontBlendY'][0])/(cap['frontBlendY'][1]-cap['frontBlendY'][0]),0,1))
        width=cap['sideMaximumRawAbsX']+cap['frontExtraWidthNative']*t*t*(3-2*t)
        if cap.get('lowerSideMaximumRawAbsX'):
            lo,hi=cap['widthHeightBlend'];v=float(np.clip((point[2]-lo)/(hi-lo),0,1));v=v*v*(3-2*v)
            width+=(cap['lowerSideMaximumRawAbsX']-width)*(1-v)
        if cap.get('roundedFrontCrown'):
            crown=cap['roundedFrontCrown']
            t=float(np.clip((point[2]-crown['z'][0])/(crown['z'][1]-crown['z'][0]),0,1))
            fraction=max(0.,point[1]-crown['centerY'])/crown['radiusYNative']
            rounded=cap['sideMaximumRawAbsX']*math.sqrt(max(.01,1-fraction*fraction))
            width+=(rounded-width)*t*t*(3-2*t)
        if f.get('rearSupportOuter',{}).get('shoulderYBlend') and point[2]>=rear_outer_curve[-1,1]:
            lo,hi=f['rearSupportOuter']['shoulderYBlend'];m=float(np.clip((hi-point[1])/(hi-lo),0,1));m=m*m*(3-2*m)
            width=min(width,width*(1-m)+rear_support_width(point[2])*m)
        return result+[width-abs(point[0])]
    def vertex(point):
        a,z=coordinates(point)
        key=tuple(np.round(point,5))
        if key not in lookup:
            hit,normal,index,distance=tree.find_nearest(Vector(point));bary=barycentric(np.asarray(hit),index)
            normal=bary@source_normals[body_faces[index]];normal/=np.linalg.norm(normal)
            garment_point=np.asarray(point)+normal*leather_clearance(point,normal)
            if z>=f['collarLoftBlendFromZ']:garment_point=sample(a,z)[0]
            lookup[key]=len(vertices);vertices.append(garment_point);chart.append((a,z))
            body_anchors.append(np.asarray(point).copy());body_anchor_normals.append(normal.copy())
        return lookup[key]
    # Adjacent scaffold triangles and successive clips reuse the exact same
    # points. Keep the six signed cut distances together for this one build.
    cut_distances={}
    def cut_field(point,field):
        key=tuple(point)
        if key not in cut_distances:cut_distances[key]=garment_fields(point)
        return cut_distances[key][field]
    def clipped_triangle(points):
        polygon=[np.array(p,dtype=float) for p in points]
        for field in range(6):
            result=[]
            if not polygon:return
            for start,end in zip(polygon,polygon[1:]+polygon[:1]):
                fa=cut_field(start,field);fb=cut_field(end,field)
                inside_a=fa>=-1e-9;inside_b=fb>=-1e-9
                if inside_a:result.append(start)
                if inside_a!=inside_b:result.append(start+(end-start)*(fa/(fa-fb)))
            polygon=result
        indices=[vertex(p) for p in polygon]
        indices=[v for j,v in enumerate(indices) if j==0 or v!=indices[j-1]]
        if len(indices)>1 and indices[-1]==indices[0]:indices.pop()
        for j in range(1,len(indices)-1):
            triangle=(indices[0],indices[j],indices[j+1])
            if len(set(triangle))==3:faces.append(triangle)
    for face in scaffold_faces:clipped_triangle(scaffold[face])
    cut_distances.clear()
    vertices=np.asarray(vertices);faces=np.asarray(faces,dtype=int)
    assert np.isfinite(vertices).all() and len(faces)>1000
    fairing=f.get('fairing')
    if fairing:
        edges=np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
        edges=np.sort(edges,axis=1);edges,counts=np.unique(edges,axis=0,return_counts=True)
        boundary_edges=edges[counts==1]
        boundary_ids=np.unique(boundary_edges)
        left=np.r_[edges[:,0],edges[:,1]];right=np.r_[edges[:,1],edges[:,0]]
        degree=np.bincount(left,minlength=len(vertices))[:,None]
        bl=np.r_[boundary_edges[:,0],boundary_edges[:,1]];br=np.r_[boundary_edges[:,1],boundary_edges[:,0]]
        bd=np.maximum(1,np.bincount(bl,minlength=len(vertices)))[:,None]
        chart_array=np.asarray(chart)
        fixed=(chart_array[:,1]>=f['collarLoftBaseZ'])|((np.abs(chart_array[:,0])<1e-7)&(chart_array[:,1]<f['hemZ'][0]+.03))
        original=vertices.copy()
        for _ in range(fairing['passes']):
            totals=np.zeros_like(vertices);np.add.at(totals,left,vertices[right])
            delta=(totals/degree-vertices)*fairing['strength']
            rim=np.zeros_like(vertices);np.add.at(rim,bl,vertices[br])
            delta[boundary_ids]=(rim/bd-vertices)[boundary_ids]*fairing['boundaryStrength']
            distance=np.linalg.norm(delta,axis=1)
            delta*=np.minimum(1,fairing['maximumStepNative']/np.maximum(distance,1e-12))[:,None]
            delta[fixed]=0
            vertices+=delta
            for i,point in enumerate(vertices):
                if fixed[i]:continue
                hit,normal,index,distance=tree.find_nearest(Vector(point))
                hit=np.asarray(hit);bary=barycentric(hit,index)
                n=bary@source_normals[body_faces[index]];n/=np.linalg.norm(n)
                gap=(point-hit)@n
                minimum=leather_clearance(hit,n,minimum=True)
                if gap<minimum:vertices[i]+=n*(minimum-gap)
        REPORT['cuirassFoundationFairing']={'passes':fairing['passes'],
            'maximumVertexDisplacementNative':float(np.linalg.norm(vertices-original,axis=1).max()),
            'minimumRestoredClearanceNative':min(fairing['minimumClearanceNative'],f.get('shoulderSeat',{}).get('minimumClearanceNative',fairing['minimumClearanceNative'])),
            'method':'Positive-neighbor garment fairing with bounded steps, opening-contour fairing and source-body outward clearance restoration'}
    if f.get('frontDrape'):
        drape=f['frontDrape'];baseline=vertices.copy()
        xs=np.arange(*drape['sampleX'],drape['sampleStepNative'])
        zs=np.arange(drape['z'][0],drape['z'][-1]+drape['sampleStepNative']*.5,drape['sampleStepNative'])
        samples=[]
        for z in zs:
            for x in xs:
                hit,normal,index,distance=tree.ray_cast(Vector((x,f['rayDistanceNative'],z)),Vector((0,-1,0)))
                if hit is not None:samples.append((x,z,hit.y+f['clearanceNative']))
        samples=np.asarray(samples);assert len(samples)>500,'Insufficient actual chest support for leather tension'
        target=[]
        for z in zs:
            target.append([float(np.max(samples[:,2]-drape['curvatureX']*(samples[:,0]-x)**2-drape['curvatureZ']*(samples[:,1]-z)**2)) for x in xs])
        target=np.asarray(target)
        for _ in range(drape['fieldSmoothingPasses']):
            smooth=target.copy()
            smooth[1:-1,1:-1]=(target[1:-1,1:-1]*4+target[:-2,1:-1]+target[2:,1:-1]+target[1:-1,:-2]+target[1:-1,2:])/8
            target=smooth
        changed=0
        for i,point in enumerate(vertices):
            x,y,z=point
            if y<=drape['minimumY'] or not drape['z'][0]<z<drape['z'][-1]:continue
            a=abs(math.degrees(math.atan2(x,y-1)))
            mask=min(1,max(0,(z-drape['z'][0])/(drape['z'][1]-drape['z'][0])),max(0,(drape['z'][-1]-z)/(drape['z'][-1]-drape['z'][-2])))
            mask*=1-float(np.clip((a-drape['fullHalfDegrees'])/(drape['fadeHalfDegrees']-drape['fullHalfDegrees']),0,1))
            mask=mask*mask*(3-2*mask)
            support=np.interp(z,zs,[np.interp(x,xs,row) for row in target])
            rise=min(drape['maximumOutwardNative'],max(0.,support-y))*mask
            if rise>1e-8:vertices[i,1]+=rise;changed+=1
        REPORT['cuirassFoundationFrontDrape']={'method':'Smooth parabolic upper envelope of actual front-body height samples; only leather moves outward',
            'maximumOutwardNative':float((vertices[:,1]-baseline[:,1]).max()),'verticesChanged':changed,
            'curvatureXZ':[drape['curvatureX'],drape['curvatureZ']],'actualBodySamples':len(samples)}
    facing_offsets = None
    if f.get('breastConformFit'):
        fit=f['breastConformFit'];anchors=np.asarray(body_anchors);normals=np.asarray(body_anchor_normals)
        original=vertices.copy();lo,full,until,hi=fit['z']
        a=np.clip((anchors[:,2]-lo)/(full-lo),0,1);b=np.clip((hi-anchors[:,2])/(hi-until),0,1)
        mask=a*a*(3-2*a)*b*b*(3-2*b)
        degrees=np.abs(np.degrees(np.arctan2(anchors[:,0],anchors[:,1]-1)))
        side=np.clip((fit['fadeHalfDegrees']-degrees)/(fit['fadeHalfDegrees']-fit['fullHalfDegrees']),0,1)
        front=np.clip((normals[:,1]-fit['normalY'][0])/(fit['normalY'][1]-fit['normalY'][0]),0,1)
        mask*=side*side*(3-2*side)*front*front*(3-2*front)
        if fit.get('preserveUpperArmhole'):
            from mathutils.kdtree import KDTree
            preserve=fit['preserveUpperArmhole']
            ids=[i for i in boundary_ids if original[i,2]>=preserve['minimumZ']
                 and abs(original[i,0])>=preserve['minimumAbsX'] and original[i,1]>=preserve['minimumY']]
            assert ids,'Missing protected upper armhole contour'
            kd=KDTree(len(ids))
            for j,i in enumerate(ids):kd.insert(Vector(original[i]),j)
            kd.balance()
            for i in np.flatnonzero(mask>0):
                _,_,distance=kd.find(Vector(original[i]));t=float(np.clip(distance/preserve['blendDistanceNative'],0,1))
                mask[i]*=t*t*(3-2*t)
        target=anchors+normals*fit['midsurfaceGapNative']
        vertices=vertices*(1-mask[:,None])+target*mask[:,None]
        REPORT['cuirassBreastConformFit']={'method':'Original frozen torso surface anchors plus small physical normal offset; no breast-envelope tension fill',
            'targetMidsurfaceGapNative':fit['midsurfaceGapNative'],'thicknessNative':f['thicknessNative'],
            'fullFitVertices':int((mask>.999).sum()),'blendedVertices':int((mask>0).sum()),
            'maximumChangeFromFairedGarmentNative':float(np.linalg.norm(vertices-original,axis=1).max()),
            'bodyChanged':False}
        if fit.get('panelTension'):
            facing_offsets = molded_chest_offsets(vertices, faces, fit['panelTension'], f['rayDistanceNative'])
            vertices[:, 1] += facing_offsets
            REPORT['cuirassBreastConformFit'].update(
                method='Fitted torso lining and integral molded outer leather face, formed together before skinning',
                panelTension={'maximumForwardNative': float(facing_offsets.max()),
                              'movedVertices': int((facing_offsets > 1e-5).sum())})
    if f.get('armholeJoinRounding'):
        rounding=f['armholeJoinRounding'];original=vertices.copy()
        edges=np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
        edges,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
        rim_edges=edges[counts==1];rim_ids=np.unique(rim_edges)
        rim_neighbors={int(i):[] for i in rim_ids}
        for a,b in rim_edges:rim_neighbors[int(a)].append(int(b));rim_neighbors[int(b)].append(int(a))
        assert all(len(row)==2 for row in rim_neighbors.values()),'Branched shoulder rounding contour'
        unseen=set(rim_neighbors);contours=[]
        while unseen:
            first=next(iter(unseen));loop=[];previous=None;current=first
            while current in unseen:
                unseen.remove(current);loop.append(current)
                nxt=next(i for i in rim_neighbors[current] if i!=previous)
                previous,current=current,nxt
            assert current==first,'Open shoulder rounding contour'
            contours.append(np.asarray(loop,dtype=int))
        displacement=np.zeros_like(vertices)
        for side in (-1,1):
            ids=max(contours,key=lambda row:float(vertices[row,0].mean())*side)
            assert float(vertices[ids,0].mean())*side>5,'Missing actual armhole boundary'
            p=vertices[ids];closed=np.vstack((p,p[0]));arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(closed,axis=0),axis=1))]
            samples=np.arange(0,arc[-1],rounding['sampleStepNative'])
            regular=np.column_stack([np.interp(samples,arc,closed[:,axis]) for axis in range(3)])
            radius=math.ceil(3*rounding['sigmaNative']/rounding['sampleStepNative'])
            offsets=np.arange(-radius,radius+1)
            kernel=np.exp(-.5*(offsets*rounding['sampleStepNative']/rounding['sigmaNative'])**2);kernel/=kernel.sum()
            smooth=sum(weight*np.roll(regular,int(offset),axis=0) for offset,weight in zip(offsets,kernel))
            smooth=np.vstack((smooth,smooth[0]));sample_arc=np.r_[samples,arc[-1]]
            fitted=np.column_stack([np.interp(arc[:-1],sample_arc,smooth[:,axis]) for axis in range(3)])
            lo,full,until,hi=rounding['z']
            a=np.clip((p[:,2]-lo)/(full-lo),0,1);b=np.clip((hi-p[:,2])/(hi-until),0,1)
            mask=a*a*(3-2*a)*b*b*(3-2*b)
            y=np.clip((p[:,1]-rounding['minimumY'])/rounding['yBlendNative'],0,1);mask*=y*y*(3-2*y)
            displacement[ids]=(fitted-p)*mask[:,None]
        maximum=float(np.linalg.norm(displacement,axis=1).max())
        gain=min(1.,rounding['maximumDisplacementNative']/max(maximum,1e-12));displacement*=gain
        neighbors={i:[] for i in range(len(vertices))}
        for a,b in edges:neighbors[int(a)].append(int(b));neighbors[int(b)].append(int(a))
        changed=set(np.flatnonzero(np.linalg.norm(displacement,axis=1)>1e-10).tolist());active=set(changed)
        frontier=set(changed)
        for _ in range(rounding['supportRings']):
            following={j for i in frontier for j in neighbors[i]}-active
            active.update(following);frontier=following
        interior=sorted(active-set(rim_ids.tolist()))
        for _ in range(rounding['interiorPasses']):
            previous=displacement.copy()
            for i in interior:displacement[i]=previous[neighbors[i]].mean(axis=0)
        before=np.cross(original[faces[:,1]]-original[faces[:,0]],original[faces[:,2]]-original[faces[:,0]])
        if rounding.get('adaptiveGainPasses'):
            assert np.isfinite(before).all() and np.linalg.norm(before,axis=1).min()>1e-10,'Invalid source face before adaptive fillet'
        original_gaps={}
        if rounding.get('preserveExistingMinimumClearance'):
            for i in active:
                hit,_,index,_=tree.find_nearest(Vector(original[i]));hit=np.asarray(hit)
                n=barycentric(hit,index)@source_normals[body_faces[index]];n/=np.linalg.norm(n)
                original_gaps[i]=float((original[i]-hit)@n)
        for backtrack in range(rounding.get('adaptiveGainPasses',0)+1):
            local_gain=.5**backtrack;vertices=original+displacement*local_gain
            for i in active:
                hit,normal,index,distance=tree.find_nearest(Vector(vertices[i]));hit=np.asarray(hit)
                n=barycentric(hit,index)@source_normals[body_faces[index]];n/=np.linalg.norm(n)
                minimum=leather_clearance(hit,n,minimum=True)
                if i in original_gaps:minimum=min(minimum,original_gaps[i])
                gap=(vertices[i]-hit)@n
                if gap<minimum-1e-12:vertices[i]+=n*(minimum-gap)
            after=np.cross(vertices[faces[:,1]]-vertices[faces[:,0]],vertices[faces[:,2]]-vertices[faces[:,0]])
            if rounding.get('adaptiveGainPasses') and (not np.isfinite(after).all() or np.linalg.norm(after,axis=1).min()<=1e-10):
                dots=np.array([-1.]);continue
            lengths=np.linalg.norm(before,axis=1)*np.linalg.norm(after,axis=1)
            valid=lengths>1e-16;dots=np.sum(before[valid]*after[valid],axis=1)/lengths[valid]
            if dots.min()>0:break
        else:raise AssertionError(('Shoulder contour rounding folded a face',float(dots.min())))
        gain*=local_gain
        REPORT['cuirassArmholeJoinRounding']={'method':'Arc-length positive Gaussian boundary fillet with one global gain and local harmonic interior extension',
            'globalGain':gain,'maximumActualDisplacementNative':float(np.linalg.norm(vertices-original,axis=1).max()),
            'boundaryVerticesChanged':len(changed),'interiorVertices':len(interior),'minimumBeforeAfterFaceNormalDot':float(dots.min()),
            'scopeZ':rounding['z'],'sigmaNative':rounding['sigmaNative'],'positiveFaceBacktracks':backtrack,
            'preservedExistingMinimumClearance':bool(original_gaps)}
    if f.get('rearConstruction'):
        rear=f['rearConstruction'];original=vertices.copy()
        edges=np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
        edges,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
        rim=edges[counts==1];neighbors={int(i):[] for i in np.unique(rim)}
        for a,b in rim:neighbors[int(a)].append(int(b));neighbors[int(b)].append(int(a))
        unseen=set(neighbors);boundary_loops=[]
        while unseen:
            first=next(iter(unseen));loop=[];current=first;previous=None
            while current in unseen:
                unseen.remove(current);loop.append(current)
                nxt=next(i for i in neighbors[current] if i!=previous)
                previous,current=current,nxt
            assert current==first,'Open rear construction boundary'
            boundary_loops.append(np.asarray(loop,dtype=int))
        opening=min(boundary_loops,key=lambda ids:vertices[ids,1].mean())
        assert vertices[opening,1].mean()<0 and abs(vertices[opening,0].mean())<1,'Missing actual open-back loop'
        def seated_back(x,z):
            hit,n,_,_=source_hit([x,-f['rayDistanceNative'],z],[0.,1.,0.])
            return np.array([x,hit[1]-f['clearanceNative']/max(abs(n[1]),rear['minimumSupportNormalY']),z])
        delta=np.zeros_like(vertices);fixed=set()
        start=rear_contour[:-1];vectors=np.diff(rear_contour,axis=0)
        length2=np.sum(vectors*vectors,axis=1)
        for i in opening:
            p=vertices[i,[0,2]]
            t=np.clip(np.sum((p-start)*vectors,axis=1)/length2,0,1)
            closest=start+vectors*t[:,None];j=np.argmin(np.sum((closest-p)**2,axis=1))
            target=seated_back(*closest[j]);delta[i]=target-vertices[i];fixed.add(int(i))
        hem=min(boundary_loops,key=lambda ids:vertices[ids,2].mean())
        for i in hem:
            a=abs(math.degrees(math.atan2(vertices[i,0],vertices[i,1]-1)))
            t=float(np.clip((a-rear['hemBlendDegrees'][0])/(rear['hemBlendDegrees'][1]-rear['hemBlendDegrees'][0]),0,1));t=t*t*(3-2*t)
            if t:
                target_z=rear_hem_z(vertices[i,0]) if f.get('rearHemContourXZ') else rear['hemZ']
                z=vertices[i,2]*(1-t)+target_z*t
                target=seated_back(vertices[i,0],z);delta[i]=target-vertices[i];fixed.add(int(i))
        adjacent=[set() for _ in vertices]
        for a,b in edges:adjacent[a].add(int(b));adjacent[b].add(int(a))
        active=set(fixed);frontier=set(fixed)
        for _ in range(rear['supportRings']):
            frontier={j for i in frontier for j in adjacent[i]}-active;active|=frontier
        interior=sorted(active-fixed)
        for _ in range(rear['interiorPasses']):
            update=delta.copy()
            for i in interior:update[i]=np.mean(delta[list(adjacent[i])],axis=0)
            delta=update
        vertices+=delta
        # Restore skin clearance along the rear viewing axis so finished X/Z
        # seam lines remain the authored curves, instead of drifting in Z.
        for i in active:
            if vertices[i,1]>=1:continue
            hit,n,index,distance=tree.find_nearest(Vector(vertices[i]));hit=np.asarray(hit)
            n=barycentric(hit,index)@source_normals[body_faces[index]];n/=np.linalg.norm(n)
            minimum=leather_clearance(hit,n,minimum=True);gap=(vertices[i]-hit)@n
            if gap<minimum:
                if i in fixed and n[1]<-rear['minimumSupportNormalY']:
                    vertices[i,1]-=(minimum-gap)/abs(n[1])
                else:vertices[i]+=n*(minimum-gap)
        REPORT['cuirassRearConstruction']={'method':'Explicit rounded rear X/Z contour, actual source-back seating and local harmonic garment continuation',
            'openingVertices':len(opening),'supportVertices':len(active),'maximumChangeNative':float(np.linalg.norm(vertices-original,axis=1).max()),
            'rearHemZ':rear['hemZ'],'bodyChanged':False,'frontBreastFitRetained':True}
        if f.get('rearHemContourXZ'):
            # Preserve real vertices at curve/straight junctions. A chord
            # spanning the missing endpoint otherwise rounds away the very
            # boundary station that is meant to remain straight.
            anchors_added=0
            for boundary_loop,target_z,half in ((opening,f['backWindowBottomZ'],float(curve[-1,0])),
                    (hem,rear['hemZ'],rear['straightHemHalfWidthNative'])):
                for side in (-1,1):
                    x=side*half;candidates=[]
                    for a,b in zip(boundary_loop,np.roll(boundary_loop,-1)):
                        pa,pb=vertices[a],vertices[b]
                        if max(pa[1],pb[1])>=0 or abs(pb[0]-pa[0])<1e-10:continue
                        t=(x-pa[0])/(pb[0]-pa[0])
                        if 0<=t<=1:candidates.append((abs((pa[2]*(1-t)+pb[2]*t)-target_z),int(a),int(b),t))
                    assert candidates,'Missing actual rear boundary station'
                    _,a,b,t=min(candidates)
                    target=seated_back(x,target_z)
                    if min(t,1-t)<1e-7:vertices[a if t<.5 else b]=target;continue
                    rows=[i for i,face in enumerate(faces) if a in face and b in face]
                    assert len(rows)==1,'Rear station must split an actual opening edge'
                    row=rows[0];face=faces[row]
                    u,v=next((int(u),int(v)) for u,v in zip(face,np.roll(face,-1)) if {int(u),int(v)}=={a,b})
                    w=next(int(j) for j in face if j not in (a,b));new=len(vertices)
                    vertices=np.vstack((vertices,target));faces[row]=[u,new,w];faces=np.vstack((faces,[new,v,w]));anchors_added+=1
            REPORT['cuirassRearConstruction']['explicitBoundaryStationsAdded']=anchors_added
    if f.get('cutTopologyFairing'):
        repair=f['cutTopologyFairing'];positions=vertices.copy();changes=[]
        def adjacency():
            result={}
            for i,face in enumerate(faces):
                for a,b in zip(face,np.roll(face,-1)):result.setdefault(tuple(sorted((int(a),int(b)))),[]).append(i)
            return result
        opening_edges={edge for edge,rows in adjacency().items() if len(rows)==1}
        for _ in range(repair['maximumFlips']+1):
            normals=np.cross(vertices[faces[:,1]]-vertices[faces[:,0]],vertices[faces[:,2]]-vertices[faces[:,0]])
            areas=np.linalg.norm(normals,axis=1)
            assert np.isfinite(normals).all() and areas.min()>1e-10,'Invalid raw face before cut retopology'
            normals/=areas[:,None];neighbors=adjacency()
            bad=[(edge,rows) for edge,rows in neighbors.items() if len(rows)==2 and normals[rows[0]]@normals[rows[1]]<repair['foldDotThreshold']]
            if not bad:break
            accepted=False
            for edge,(i,j) in bad:
                a,b=next((int(a),int(b)) for a,b in zip(faces[i],np.roll(faces[i],-1)) if tuple(sorted((int(a),int(b))))==edge)
                c=next(int(v) for v in faces[i] if v not in edge);d=next(int(v) for v in faces[j] if v not in edge)
                if tuple(sorted((c,d))) in neighbors:continue
                proposed=np.asarray(((c,a,d),(c,d,b)));pn=np.cross(vertices[proposed[:,1]]-vertices[proposed[:,0]],vertices[proposed[:,2]]-vertices[proposed[:,0]])
                lengths=np.linalg.norm(pn,axis=1)
                if min(lengths)<=1e-10:continue
                pn/=lengths[:,None]
                if pn[0]@pn[1]<=0:continue
                valid=True
                for face,n in zip(proposed,pn):
                    center=vertices[face].mean(axis=0);hit,_,idx,_=tree.find_nearest(Vector(center));sn=barycentric(np.asarray(hit),idx)@source_normals[body_faces[idx]]
                    if n@sn<=0:valid=False;break
                    for u,v in zip(face,np.roll(face,-1)):
                        for other in neighbors.get(tuple(sorted((int(u),int(v)))),[]):
                            if other not in (i,j) and n@normals[other]<=0:valid=False
                if not valid:continue
                faces[i],faces[j]=proposed;changes.append({'oldEdge':list(edge),'newEdge':[c,d]});accepted=True;break
            assert accepted,('Rear cut has an unrepairable folded quadrilateral',bad)
        else:raise AssertionError('Rear cut topology repair exceeded its explicit limit')
        assert np.array_equal(vertices,positions),'Retopology must not move garment vertices'
        assert opening_edges=={edge for edge,rows in adjacency().items() if len(rows)==1},'Retopology changed an opening contour'
        REPORT['cuirassRearConstruction']['topologyRepair']={'method':'Replace only concave clipped-quad diagonals with outward valid triangles; opening edges and all positions retained',
            'flips':changes,'verticesMoved':0,'openingEdgesPreserved':True}
    if f.get('armholeCutRetopology'):
        original_count = len(vertices)
        vertices, faces, retained = retopologize_armhole_crown(vertices, faces, f['armholeCutRetopology'])
        if facing_offsets is not None:
            facing_offsets = np.pad(facing_offsets, (0, original_count - len(facing_offsets)))[retained]
        REPORT['cuirassCutCrown'] = dict(mergedVertices=original_count-len(vertices),
                                         mergeDistanceNative=f['armholeCutRetopology']['mergeDistanceNative'])
    foundation_tree=BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)
    def garment_surface(point,lift=0):
        hit,normal,index,distance=foundation_tree.find_nearest(Vector(point))
        assert hit is not None,'Missing final leather surface'
        normal=np.asarray(normal);normal/=np.linalg.norm(normal)
        return np.asarray(hit)+normal*lift
    bar_donor=None
    if f.get('rearBarBinding'):
        policy=f['rearBarBinding'];x,z=policy['donorXZ']
        hit,n,index,bary=source_hit([x,-f['rayDistanceNative'],z],[0.,1.,0.])
        bar_donor=bary@source_weights[body_faces[index]]
        bar_donor*=np.asarray([name in policy['allowedBones'] for name in bone_names]);bar_donor/=bar_donor.sum()
        REPORT['cuirassRearConstruction']['barBinding']={'method':'One original torso back donor, axial-bone weights normalized; local smooth blend only on rear lower strap',
            'sourcePointNative':hit.tolist(),'weights':{name:float(w) for name,w in zip(bone_names,bar_donor) if w>0},'bodyRigChanged':False}
    def bar_weight_mask(p):
        if bar_donor is None or p[1]>=policy['maximumY']:return 0.
        lo,full,until,hi=policy['z'];a=float(np.clip((p[2]-lo)/(full-lo),0,1));b=float(np.clip((hi-p[2])/(hi-until),0,1))
        x=float(np.clip((policy['absX'][1]-abs(p[0]))/(policy['absX'][1]-policy['absX'][0]),0,1))
        return a*a*(3-2*a)*b*b*(3-2*b)*x*x*(3-2*x)
    def weighted_mesh(name,points,polygons,material):
        obj=mesh(name,points,polygons,material)
        frame_bone=f.get('rearHardware',{}).get('frameRigidBone')
        rigid_frame=bool(frame_bone and re.fullmatch(r'Cuirass / leather fastening (buckle|tongue) [0-4]',name))
        if rigid_frame:assert frame_bone in bone_names,'Rigid frame must use an original torso bone'
        weights=[]
        for stored in obj.data.vertices:
            p=np.asarray(stored.co,dtype=float)/S
            hit,normal,index,distance=tree.find_nearest(Vector(p))
            assert hit is not None,('Missing source weight donor',name)
            bary=barycentric(np.asarray(hit),index)
            weight=bary@source_weights[body_faces[index]]
            if bar_donor is not None:
                blend=bar_weight_mask(p);weight=weight*(1-blend)+bar_donor*blend
            if f.get('rearUpperSeatBinding') and p[1]<f['rearUpperSeatBinding']['maximumY']:
                seat=f['rearUpperSeatBinding'];lo,full,until,hi=seat['z']
                a=float(np.clip((p[2]-lo)/(full-lo),0,1));b=float(np.clip((hi-p[2])/(hi-until),0,1))
                center=float(np.interp(p[2],curve[::-1,1],curve[::-1,0]))+seat['centerInsetNative']
                v=float(np.clip((seat['fadeHalfWidthNative']-abs(abs(p[0])-center))/(seat['fadeHalfWidthNative']-seat['fullHalfWidthNative']),0,1))
                blend=a*a*(3-2*a)*b*b*(3-2*b)*v*v*(3-2*v)
                target=np.zeros(len(bone_names));target[bone_names.index(seat['bone'])]=1.
                weight=weight*(1-blend)+target*blend
            if rigid_frame:
                weight=np.zeros(len(bone_names));weight[bone_names.index(frame_bone)]=1.
            total=weight.sum();assert total>.95,('Incomplete source body skin',name,total)
            weight[weight<=f['minimumWeight']]=0
            weights.append(weight/weight.sum())
        weights=np.asarray(weights)
        for j,name_bone in enumerate(bone_names):
            ids=np.flatnonzero(weights[:,j]>f['minimumWeight'])
            if len(ids):
                group=obj.vertex_groups.new(name=name_bone)
                for i in ids:group.add([int(i)],float(weights[i,j]),'REPLACE')
        obj.modifiers.new('Transferred original torso skin','ARMATURE').object=RIG
        if rigid_frame:
            obj['frameRigidBone']=frame_bone;obj['sourceFrameBinding']='Owned rigid fastening on original axial bone'
        else:obj['sourceTorsoFoundationBinding']='Frozen Tri Chest 0 / closest triangle barycentric skin transfer'
        obj['sourceTorsoFoundationBodySha256']=ARMOR_PROFILE['bodyJsonSha256']
        if bar_donor is not None:obj['rearBarBindingPolicy']=json.dumps(f['rearBarBinding'],sort_keys=True)
        if f.get('rearUpperSeatBinding') and not rigid_frame:obj['rearUpperSeatBindingPolicy']=json.dumps(f['rearUpperSeatBinding'],sort_keys=True)
        return obj
    garment=weighted_mesh('Cuirass / complete leather foundation',vertices,faces,f['material'])
    shell=garment.modifiers.new('Actual continuous leather thickness','SOLIDIFY');shell.thickness=f['thicknessNative']*S;shell.offset=0;shell.use_even_offset=False
    if facing_offsets is not None:
        fit_molded_chest_lining(garment, shell, facing_offsets)
    # The boundary graph belongs to the actual shared garment topology.
    # Follow each real opening for its turned hem and inset sewn edge.
    edge_counts={};edge_direction={};inward={}
    for face in faces:
        center=vertices[face].mean(axis=0)
        for u,v in zip(face,np.roll(face,-1)):
            key=tuple(sorted((int(u),int(v))));edge_counts[key]=edge_counts.get(key,0)+1;edge_direction[key]=(int(u),int(v))
            inward.setdefault(int(u),[]).append(center);inward.setdefault(int(v),[]).append(center)
    boundary=[edge_direction[e] for e,count in edge_counts.items() if count==1]
    following={u:v for u,v in boundary}
    assert len(following)==len(boundary),'Branched leather opening boundary'
    unseen=set(following);loops=[]
    while unseen:
        first=next(iter(unseen));loop=[];i=first
        while i in unseen:
            unseen.remove(i);loop.append(i);i=following[i]
        assert i==first,('Open leather perimeter',first,i)
        loops.append(loop)
    def normal_at(p):
        hit,normal,index,distance=tree.find_nearest(Vector(p));bary=barycentric(np.asarray(hit),index)
        n=bary@source_normals[body_faces[index]];return n/np.linalg.norm(n)
    def weighted_curve(name,segments,radius,material,closed=False):
        data=bpy.data.curves.new(name,'CURVE');data.dimensions='3D';data.bevel_depth=radius*S;data.bevel_resolution=1;data.use_fill_caps=True
        for points in segments:
            spline=data.splines.new('POLY');spline.points.add(len(points)-1);spline.use_cyclic_u=closed
            for dst,src in zip(spline.points,points):dst.co=(*(np.asarray(src)*S),1)
        obj=bpy.data.objects.new(name,data);collection('Armor').objects.link(obj);data.materials.append(MATERIALS[material])
        bpy.context.view_layer.update()
        graph=bpy.context.evaluated_depsgraph_get();evaluated=obj.evaluated_get(graph)
        actual=bpy.data.meshes.new_from_object(evaluated,depsgraph=graph)
        points=np.asarray([v.co for v in actual.vertices])/S;polygons=[tuple(p.vertices) for p in actual.polygons]
        bpy.data.objects.remove(obj,do_unlink=True);bpy.data.curves.remove(data)
        result=weighted_mesh(name,points,polygons,material);bpy.data.meshes.remove(actual)
        return result
    def stitches(name,points,closed=False):
        points=np.asarray(points)
        if closed:points=np.vstack((points,points[0]))
        arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(points,axis=0),axis=1))]
        segments=[]
        for start in np.arange(0,max(0,arc[-1]-f['stitchLengthNative']),f['stitchPitchNative']):
            ends=[]
            for t in (start,start+f['stitchLengthNative']):ends.append([np.interp(t,arc,points[:,j]) for j in range(3)])
            segments.append(ends)
        if segments:weighted_curve(name,segments,f['stitchRadiusNative'],f['stitchMaterial'])
    for ix,loop in enumerate(loops):
        points=vertices[loop];normals=np.asarray([normal_at(p) for p in points])
        edge=points+normals*f['edgeLiftNative']
        weighted_curve('Cuirass / leather turned perimeter '+str(ix),[edge],f['edgeRadiusNative'],f['material'],closed=True)
        sewn=[]
        for i,p,n in zip(loop,points,normals):
            toward=np.mean(inward[i],axis=0)-p;toward-=n*(toward@n);toward/=np.linalg.norm(toward)
            near=p+toward*f['stitchInsetNative']
            hit,normal,index,distance=tree.find_nearest(Vector(near));bary=barycentric(np.asarray(hit),index)
            normal=bary@source_normals[body_faces[index]];normal/=np.linalg.norm(normal)
            sewn.append(garment_surface(near,f['stitchLiftNative']))
        stitches('Cuirass / leather sewn perimeter '+str(ix),sewn,closed=True)
    # Construction seams on the garment, with no metal tracing or breast cups.
    for ix,controls in enumerate(f['seamPathsAngleZ']):
        controls=np.asarray(controls,dtype=float)
        centered=np.max(np.abs(np.sin(np.radians(controls[:,0]))))<1e-8
        for side in ((1,) if centered else (-1,1)):
            points=[]
            for t in np.linspace(0,len(controls)-1,f['seamSamples']):
                a,z=[lower_smooth_section(t,np.arange(len(controls)),controls[:,axis]) for axis in (0,1)]
                p,n,_,_=sample(math.radians(side*a),z);points.append(garment_surface(p,f['stitchLiftNative']))
            stitches('Cuirass / leather construction seam '+str(ix)+' '+str(side),points)
    collar_base=[]
    if f.get('collarBaseSeam'):
        seam=f['collarBaseSeam']
        for a in np.linspace(-math.pi,math.pi,f['seamSamples']*2,endpoint=False):
            z=lower_smooth_section(abs(math.degrees(a)),seam['anglesDegrees'],seam['z'])
            p,_,_,_=sample(a,z);collar_base.append(garment_surface(p,f['stitchLiftNative']))
        stitches('Cuirass / leather construction seam collar base',collar_base,closed=True)
    hem_loop=min(loops,key=lambda loop:vertices[loop,2].mean())
    for ix,controls in enumerate(f.get('seamPathsXZ',[])):
        controls=np.asarray(controls,dtype=float)
        for side in (-1,1):
            points=[]
            for t in np.linspace(0,len(controls)-1,f['seamSamples']):
                x,z=[lower_smooth_section(t,np.arange(len(controls)),controls[:,axis]) for axis in (0,1)]
                hit,normal,index,distance=foundation_tree.ray_cast(Vector((side*x,f['rayDistanceNative'],z)),Vector((0,-1,0)))
                assert hit is not None,('Leather panel seam left front',ix,side,x,z)
                points.append(np.asarray(hit)+np.asarray(normal)*f['stitchLiftNative'])
            anchors=[];x=side*controls[0,0]
            for i,j in zip(hem_loop,np.roll(hem_loop,-1)):
                a,b=vertices[i],vertices[j]
                if min(a[0],b[0])<=x<=max(a[0],b[0]) and abs(b[0]-a[0])>1e-8:
                    t=(x-a[0])/(b[0]-a[0]);p=a*(1-t)+b*t
                    if p[1]>3:anchors.append(p)
            assert anchors,'Princess seam did not reach actual lower hem'
            points.insert(0,garment_surface(max(anchors,key=lambda p:p[1]),f['stitchLiftNative']))
            if collar_base:
                eligible=[p for p in collar_base if p[1]>1 and p[0]*side>0]
                points.append(min(eligible,key=lambda p:np.linalg.norm(p-points[-1])))
            stitches('Cuirass / leather construction seam princess '+str(side),points)
    def actual_back_surface(x,z,lift):
        hit,n,_,_=foundation_tree.ray_cast(Vector((x,-f['rayDistanceNative'],z)),Vector((0.,1.,0.)))
        assert hit is not None,('Rear construction left actual main leather',x,z)
        body_hit,_,_,_=source_hit([x,-f['rayDistanceNative'],z],[0.,1.,0.])
        assert hit.y<body_hit[1] and n.y<0,('Rear construction crossed the open back onto the front',x,z)
        # Keep the X/Z construction chart injective. A full normal offset
        # also shifts X/Z near the spine and can fold a dense punched strap.
        return np.array([x,hit.y-lift/max(-n.y,f['rearConstruction']['minimumSupportNormalY']),z])
    if f.get('rearHardware',{}).get('straps'):
        hardware=f['rearHardware'];strap=hardware['straps'];strap_count=0;hole_count=0
        def strap_lift(name,z):
            if 'shoulder' not in name:return strap['liftNative']
            if not strap.get('junctionLiftNative'):return strap['liftNative']
            lo,hi=strap['junctionLiftZ'];t=float(np.clip((hi-z)/(hi-lo),0,1));t=t*t*(3-2*t)
            return strap['liftNative']+(strap['junctionLiftNative']-strap['liftNative'])*t
        def strap_surface(name,xzs,holes):
            nonlocal strap_count,hole_count
            rows,cols,_=xzs.shape;points=[];polygons=[]
            for row in xzs:
                for x,z in row:points.append(actual_back_surface(x,z,strap_lift(name,z)))
            for row in range(rows-1):
                for col in range(cols-1):
                    center=xzs[row:row+2,col:col+2].mean(axis=(0,1))
                    if any(np.linalg.norm(center-np.asarray(h))<strap['holeRadiusNative'] for h in holes):continue
                    a=row*cols+col;face=(a,a+1,a+cols+1,a+cols)
                    normal=np.cross(np.asarray(points[face[1]])-points[face[0]],np.asarray(points[face[3]])-points[face[0]])
                    polygons.append(tuple(reversed(face)) if normal[1]>0 else face)
            used=sorted({i for face in polygons for i in face});index={old:new for new,old in enumerate(used)}
            obj=weighted_mesh(name,np.asarray(points)[used],[tuple(index[i] for i in face) for face in polygons],f['material'])
            solid=obj.modifiers.new('Actual layered rear strap thickness','SOLIDIFY')
            solid.thickness=strap['thicknessNative']*S;solid.offset=0;solid.use_even_offset=False
            obj['rearConstructionLayer']='Actual fitted strap with punched overlay holes; continuous foundation underneath'
            strap_count+=1;hole_count+=len(holes)
            for c in (strap['stitchInsetColumns'],cols-1-strap['stitchInsetColumns']):
                stitches(name+' / long edge seam '+str(c),[actual_back_surface(*p,strap_lift(name,p[1])+strap['thicknessNative']*.5+f['stitchLiftNative']*.3) for p in xzs[:,c]])
        for side in (-1,1):
            zs=np.linspace(*strap['upperZ'],strap['upperRows']);xz=[];holes=[]
            for z in zs:
                row=[]
                end=float(np.clip((strap['upperZ'][1]+strap['endRoundNative']*2-z)/(strap['endRoundNative']*2),0,1))
                for u in np.linspace(-strap['upperHalfWidthNative'],strap['upperHalfWidthNative'],strap['upperColumns']):
                    rounded_z=z+strap['endRoundNative']*(1-math.sqrt(max(0.,1-(u/strap['upperHalfWidthNative'])**2)))*end
                    center=float(np.interp(rounded_z,curve[::-1,1],curve[::-1,0]))+strap['upperCenterInsetNative']
                    row.append([side*(center+u),rounded_z])
                xz.append(row)
            for z in strap['upperHoleZ']:
                x=float(np.interp(z,curve[::-1,1],curve[::-1,0]))+strap['upperCenterInsetNative'];holes.append([side*x,z])
            strap_surface('Cuirass / rear shoulder strap overlap '+str(side),np.asarray(xz),holes)
        xs=np.linspace(-strap['barHalfLengthNative'],strap['barHalfLengthNative'],strap['barColumns'])
        zs=np.linspace(*strap['barZ'],strap['barRows'])
        # Transpose the chart so the same seam owner follows its long edges.
        xz=np.asarray([[[x,z] for z in zs] for x in xs])
        strap_surface('Cuirass / rear horizontal strap overlap',xz,[[x,strap['barHoleZ']] for x in strap['barHoleX']])
        REPORT['cuirassRearConstruction'].update(layeredStraps=strap_count,punchedOverlayHoles=hole_count,
            holeScope='Physical holes in overlapping strap layer; continuous foundation remains beneath')
    # Small functional rear buckles are the only exposed metal at this stage.
    for ix,(degrees,z) in enumerate(f['buckleCentersAngleZ']):
        a=math.radians(degrees);base=sample(a,z)[0];radius=np.linalg.norm(base[:2]-np.array([0.,1.]));w,h=f['buckleHalfSizeNative']
        upper_tilt=None
        if ix<2 and f.get('rearHardware',{}).get('alignUpperFrameToStrap'):
            # Rotate the whole rigid pattern about the strap center. Sampling
            # the center independently for each frame row would shear its corners.
            low,mid,high=np.interp([z-h,z,z+h],curve[::-1,1],curve[::-1,0])
            upper_tilt=math.atan(math.copysign(1,degrees)*(high-low)/(2*h))
            upper_center=math.copysign(mid+f['rearHardware']['upperCenterInsetNative'],degrees)
        def buckle_point(x,dz):
            if f.get('rearHardware'):
                hardware=f['rearHardware'];center_x=base[0]
                if upper_tilt is not None:
                    sine,cosine=math.sin(upper_tilt),math.cos(upper_tilt)
                    x,dz=x*cosine+dz*sine,dz*cosine-x*sine
                    center_x=upper_center
                elif ix<2:
                    center_x=math.copysign(float(np.interp(z+dz,curve[::-1,1],curve[::-1,0]))+hardware['upperCenterInsetNative'],degrees)
                elif ix<4:
                    slope=hardware.get('lowerFrameSlopeXPerZ',0.);angle=math.atan(slope);side=math.copysign(1,degrees)
                    x,dz=x*math.cos(angle)+side*dz*math.sin(angle),dz*math.cos(angle)-side*x*math.sin(angle)
                    center_x=math.copysign(hardware['lowerCenterAbsXNative'],degrees)
                lift=hardware.get('upperFrameLiftNative',f['buckleLiftNative']) if ix<2 else f['buckleLiftNative']
                if ix in (2,3):
                    lift=hardware.get('lowerFrameLiftNative',f['buckleLiftNative'])
                    if hardware.get('lowerFrameLiftAboveStrapNative'):
                        lift=strap_lift('shoulder',z+dz)+hardware['lowerFrameLiftAboveStrapNative']
                at_x=center_x+x
                hit,n,_,_=foundation_tree.ray_cast(Vector((at_x,-f['rayDistanceNative'],z+dz)),Vector((0.,1.,0.)))
                skin,_,_,_=source_hit([at_x,-f['rayDistanceNative'],z+dz],[0.,1.,0.])
                if hit is not None and hit.y<skin[1] and n.y<0:
                    return actual_back_surface(at_x,z+dz,lift)
                assert ix<4,'Only side buckle frames may slightly overhang their narrow straps'
                center=actual_back_surface(center_x,z+dz,lift)
                _,normal,_,_=foundation_tree.ray_cast(Vector((center_x,-f['rayDistanceNative'],z+dz)),Vector((0.,1.,0.)))
                support=center.copy();support[0]+=x;support[1]+=lift/max(-normal.y,f['rearConstruction']['minimumSupportNormalY'])-normal.x/normal.y*x
                _,_,_,distance=foundation_tree.find_nearest(Vector(support))
                assert distance<=hardware['maximumFrameOverhangNative'],('Unsupported rear frame edge',ix,distance)
                center[0]+=x;center[1]-=normal.x/normal.y*x
                return center
            angle=a+x/radius
            assert min(fields(angle,z+dz))>=-1e-5,('Leather fastening left actual garment',ix,math.degrees(angle),z+dz)
            p,n,_,_=sample(angle,z+dz)
            hit,_,_,_=tree.find_nearest(Vector(p))
            assert min(garment_fields(np.asarray(hit)))>=-1e-4,('Leather buckle left physical garment cut',ix)
            return garment_surface(p,f['buckleLiftNative'])
        loop=[]
        corners=[(-w,-h),(w,-h),(w,h),(-w,h)]
        for (x0,z0),(x1,z1) in zip(corners,corners[1:]+corners[:1]):
            for u in np.linspace(0,1,8,endpoint=False):loop.append(buckle_point(x0*(1-u)+x1*u,z0*(1-u)+z1*u))
        if f.get('rearHardware',{}).get('frameWidthNative'):
            width=f['rearHardware']['frameWidthNative'];inner=[]
            corners_inner=[(-w+width,-h+width),(w-width,-h+width),(w-width,h-width),(-w+width,h-width)]
            for (x0,z0),(x1,z1) in zip(corners_inner,corners_inner[1:]+corners_inner[:1]):
                for u in np.linspace(0,1,8,endpoint=False):inner.append(buckle_point(x0*(1-u)+x1*u,z0*(1-u)+z1*u))
            n=len(loop);obj=weighted_mesh('Cuirass / leather fastening buckle '+str(ix),loop+inner,[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],f['hardwareMaterial'])
            solid=obj.modifiers.new('Actual rear buckle frame thickness','SOLIDIFY');solid.thickness=f['rearHardware']['frameThicknessNative']*S;solid.offset=0
            bevel=obj.modifiers.new('Rounded rear buckle corners','BEVEL');bevel.width=f['rearHardware']['frameBevelNative']*S;bevel.segments=2
        else:weighted_curve('Cuirass / leather fastening buckle '+str(ix),[loop],f['buckleRadiusNative'],f['hardwareMaterial'],closed=True)
        if f.get('rearHardware'):
            tongue=[buckle_point(-w,0),buckle_point(w*.25,0)] if ix==len(f['buckleCentersAngleZ'])-1 else [buckle_point(0,h),buckle_point(0,-h*.25)]
        else:tongue=[buckle_point(0,-h),buckle_point(0,h*.25)]
        weighted_curve('Cuirass / leather fastening tongue '+str(ix),[tongue],f['buckleRadiusNative']*.65,f['hardwareMaterial'])
    REPORT['cuirassLeatherFoundation']={'stage':'Leather alone; user-approved foundationV2 interpretation',
        'source':'Frozen Tri Chest0, original source skin weights interpolated by triangle barycentrics',
        'bodySkeletonChanged':False,'connectedGarmentObjects':1,'actualBoundaryLoops':len(loops),
        'baseVertices':len(vertices),'baseTriangles':len(faces),'projectionSamples':sample_stats,
        'clearanceNative':f['clearanceNative'],'thicknessNative':f['thicknessNative'],
        'metalPlates':0,'pauldrons':0,'nativeExport':'UNIMPLEMENTED','userAcceptance':'UNTESTED'}


def concept_cuirass():
    """Owned continuous breastplate with leaf seams, retaining the source body."""
    cfg=ARMOR_PROFILE['geometry']['cuirass'];bone='Bip01 Spine2'
    if cfg.get('foundationOnly'):
        cuirass_leather_foundation(cfg)
        return
    formed=cfg.get('formedPanels',False)
    angles=np.radians(np.linspace(-cfg['sectorDegrees'],cfg['sectorDegrees'],cfg['columns']))
    knots=np.asarray(cfg['edgeAngleDegrees'])
    def bounds(a):
        degrees=abs(math.degrees(a))
        if cfg.get('smoothBounds',False):
            return (lower_smooth_section(degrees,knots,cfg['lowerEdgeZ']),
                    lower_smooth_section(degrees,knots,cfg['upperEdgeZ']))
        return np.interp(degrees,knots,cfg['lowerEdgeZ']),np.interp(degrees,knots,cfg['upperEdgeZ'])
    rows=[]
    for t in np.linspace(0,1,cfg['rows']):
        row=[]
        for a in angles:
            low,high=bounds(a)
            row.append(torso_surface(a,low*(1-t)+high*t,cfg['clearance']))
        rows.append(row)
    rows=np.asarray(rows)
    for _ in range(cfg['fairingPasses']):
        rows[1:-1,1:-1]=(rows[1:-1,1:-1]*4+rows[:-2,1:-1]+rows[2:,1:-1]+rows[1:-1,:-2]+rows[1:-1,2:])/8
    # Fairing establishes an armor surface, then explicit clearance is restored.
    for row in rows:
        for point in row:
            origin=np.array([0.,1.,point[2]])
            direction=point-origin;direction[2]=0
            radius=np.linalg.norm(direction);direction/=radius
            minimum=ray(TORSO,origin,direction)+cfg['minimumAfterFairing']
            if radius<minimum:point[:2]=origin[:2]+direction[:2]*minimum
    if cfg.get('pressedShell'):
        # A pressed metal shell bridges small anatomical relief instead of
        # copying skin dimples into the steel. The obstacle envelope only grows;
        # neither BODY nor the declared skin clearance is changed.
        cut=cfg['pressedShell']
        radii=np.linalg.norm(rows[:,:,:2]-np.array([0.,1.]),axis=2)
        if cut.get('polynomialDegrees'):
            aa,tt=np.meshgrid(np.linspace(-1,1,len(angles)),np.linspace(-1,1,len(rows)))
            basis=np.polynomial.legendre.legvander2d(aa,tt,cut['polynomialDegrees'])
            matrix=basis.reshape(-1,basis.shape[-1])
            symmetric=(radii+radii[:,::-1])/2
            coefficients=np.linalg.lstsq(matrix,symmetric.ravel(),rcond=None)[0]
            envelope=np.einsum('ij,j->i',matrix,coefficients).reshape(radii.shape)
            assert np.isfinite(coefficients).all() and np.isfinite(envelope).all(),'Nonfinite pressed cuirass envelope'
            # One broad outward allowance keeps the fitted metal outside every
            # sampled skin obstacle without reintroducing its local dimples.
            allowance=np.maximum(0.,(radii-envelope).max(axis=0))
            for _ in range(cut['allowanceFairingPasses']):
                allowance[1:-1]=np.maximum(allowance[1:-1],(allowance[:-2]+2*allowance[1:-1]+allowance[2:])/4)
            if cut.get('allowancePolynomialDegree'):
                allowance_basis=np.polynomial.legendre.legvander(np.linspace(-1,1,len(angles)),cut['allowancePolynomialDegree'])
                fitted=np.einsum('ij,j->i',allowance_basis,np.linalg.lstsq(allowance_basis,allowance,rcond=None)[0])
                allowance=fitted+max(0.,float((allowance-fitted).max()))
            envelope+=allowance[None,:]
            REPORT['cuirassPressedShell']={'polynomialDegrees':cut['polynomialDegrees'],
                'maximumOutwardAllowanceNative':float(allowance.max()),'minimumRadialClearanceNative':float((envelope-radii).min()+cfg['minimumAfterFairing'])}
        else:
            envelope=radii.copy()
            for _ in range(cut['iterations']):
                smooth=envelope.copy()
                for _ in range(cut['angularPasses']):
                    smooth[:,1:-1]=(smooth[:,:-2]+2*smooth[:,1:-1]+smooth[:,2:])/4
                for _ in range(cut['verticalPasses']):
                    smooth[1:-1]=(smooth[:-2]+2*smooth[1:-1]+smooth[2:])/4
                envelope=np.maximum(radii,smooth)
        for j,a in enumerate(angles):
            rows[:,j,:2]=np.array([0.,1.])+np.array([math.sin(a),math.cos(a)])*(envelope[:,j]+cut['liftNative'])[:,None]
        if cfg.get('sternumBridge'):
            bridge=cfg['sternumBridge'];probe=math.radians(bridge['referenceAngleDegrees'])
            radial=np.linalg.norm(rows[:,:,:2]-np.array([0.,1.]),axis=2)
            smooth=lambda value:(lambda u:u*u*(3-2*u))(float(np.clip(value,0,1)))
            refs=[int(np.argmin(abs(angles-probe))),int(np.argmin(abs(angles+probe)))]
            for i,row in enumerate(rows):
                for j,a in enumerate(angles):
                    z=row[j,2];low,full,until,high=bridge['fadeZ']
                    target=np.mean([lower_smooth_section(z,rows[:,k,2],radial[:,k]) for k in refs])*math.cos(probe)
                    mask=smooth((z-low)/(full-low))*(1-smooth((z-until)/(high-until)))
                    mask*=1-smooth(abs(math.degrees(a))/bridge['halfAngleDegrees'])
                    desired=target/math.cos(a)
                    radius=radial[i,j]+mask*max(0.,desired-radial[i,j])
                    row[j,:2]=np.array([0.,1.])+np.array([math.sin(a),math.cos(a)])*radius
    if cfg.get('lowerTorsoFit'):
        # The lower cuirass wraps the actual ribs. Breast/cleavage allowances
        # must not be carried down as a floating bowl in front of the torso.
        fit=cfg['lowerTorsoFit'];zs=np.arange(fit['sampleZ'][0],fit['sampleZ'][1]+fit['sampleStepZ']*.5,fit['sampleStepZ'])
        rib=[]
        for z in zs:
            origin=np.array([0.,1.,z])
            rib.append([ray(TORSO,origin,np.array([math.sin(a),math.cos(a),0.]),furthest=True) for a in angles])
        rib=np.asarray(rib);required=rib.copy()
        for _ in range(fit['smoothingPasses']):
            fair=rib.copy()
            fair[:,1:-1]=(rib[:,:-2]+2*rib[:,1:-1]+rib[:,2:])/4
            fair[1:-1]=(fair[:-2]+2*fair[1:-1]+fair[2:])/4
            rib=np.clip(np.maximum(required,fair),required,required+fit['maximumSmoothingLiftNative'])
        for row in rows:
            for j,point in enumerate(row):
                z=point[2]
                if z>=fit['blendToZ']:continue
                target=lower_smooth_section(z,zs,rib[:,j])+fit['clearanceNative']
                t=float(np.clip((z-fit['fullToZ'])/(fit['blendToZ']-fit['fullToZ']),0,1));t=t*t*(3-2*t)
                radius=np.linalg.norm(point[:2]-np.array([0.,1.]))
                point[:2]=np.array([0.,1.])+np.array([math.sin(angles[j]),math.cos(angles[j])])*(target*(1-t)+radius*t)
        REPORT['cuirassLowerTorsoFit']={'method':'Physical-Z actual outer BODY rib fit, bounded local fairing; smooth connection to upper pressed shell',
            'fullToZ':fit['fullToZ'],'blendToZ':fit['blendToZ'],'clearanceNative':fit['clearanceNative'],
            'maximumActualSmoothingLiftNative':float((rib-required).max())}
    front_shell_rows=rows.copy()
    grid('Cuirass / continuous closed front',rows,'Metal',bone,metal=True)
    if cfg.get('sharedLowerHem'):
        # The formed underbust band shares this cut; only its common outer
        # hem owns the visible lower silver edge, avoiding nested hanging tips.
        cord('Cuirass / sculpted leaf edge / upper rim',rows[-1],armor_art('general','edgeRadius',.10),bone=bone)
        for index in (0,-1):cord('Cuirass / sculpted leaf edge / side '+str(index),rows[:,index],armor_art('general','edgeRadius',.10)*.8,bone=bone)
    else:edge_rows('Cuirass / sculpted leaf edge',rows,bone)
    plate_vertices=rows.reshape(-1,3)
    plate_faces=[]
    for r in range(len(rows)-1):
        for c in range(len(angles)-1):
            i=r*len(angles)+c;j=i+len(angles)
            plate_faces.extend(((i,j,j+1),(i,j+1,i+1)))
    plate_triangles=plate_vertices[np.asarray(plate_faces)]

    def surface(a,z,lift=0):
        low,high=bounds(a);z=float(np.clip(z,low+.015,high-.015))
        origin=np.array([0.,1.,z]);direction=np.array([math.sin(a),math.cos(a),0.])
        # Sample the already-faired actual plate rather than an approximate
        # skin fit: ribs must not disappear inside the solidified metal.
        return origin+direction*(ray(plate_triangles,origin,direction)+lift)

    # Slender intersecting leaf ribs replace the separate broad V-shaped yoke.
    for side in (() if formed else (-1,1)):
        for ix,path in enumerate(cfg['leafRibPaths']):
            path=np.asarray(path);zs=path[:,1]
            samples=[]
            for z in np.linspace(zs[0],zs[-1],cfg['ornamentSamples']):
                a=math.radians(side*np.interp(z,zs,path[:,0]))
                samples.append(surface(a,z,cfg['ribLift']))
            cord(f'Cuirass / raised leaf rib {side} {ix}',samples,cfg['ribRadius'],bone=bone)
        for ix,path in enumerate(cfg['engravingPaths']):
            samples=[];path=np.asarray(path)
            for t in np.linspace(0,len(path)-1,cfg['ornamentSamples']):
                j=min(len(path)-2,int(t));f=t-j
                a,z=path[j]*(1-f)+path[j+1]*f
                samples.append(surface(math.radians(side*a),z,cfg['engravingLift']))
            cord(f'Cuirass / etched leaf {side} {ix}',samples,cfg['engravingRadius'],mat='Dark engraving',bone=bone)

    # The continuous backing remains the chest authority. Formed leaf faces
    # and an underbust band add actual plate relief inside its old outline;
    # historical profiles retain the original ribs and exact geometry above.
    facing_triangles=[plate_triangles]
    if formed:
        backing_radii=np.linalg.norm(rows[:,:,:2]-np.array([0.,1.]),axis=2)
        def formed_surface(a,z,lift):
            low,high=bounds(a);z=float(np.clip(z,low+.015,high-.015))
            c=min(max(int(np.searchsorted(angles,a))-1,1),len(angles)-3)
            columns=np.arange(c-1,c+3)
            radial=[lower_smooth_section(z,rows[:,j,2],backing_radii[:,j]) for j in columns]
            distance=lower_smooth_section(a,angles[columns],radial)
            return np.array([0.,1.,z])+np.array([math.sin(a),math.cos(a),0.])*(distance+lift)
        def formed_leaf(name,outline,relief,panel=None,mirror=1):
            panel=panel or {}
            uv=np.asarray(outline,dtype=float);uv[:,0]=np.radians(uv[:,0])
            # Corner cutting stays inside the authored polygon footprint;
            # the panels read as curved pressed leaves rather than shields.
            for _ in range(0 if panel.get('coonsPatch') else cfg['formedOutlineFairingPasses']):
                cut=cfg['formedOutlineCornerWeight'];rounded=[]
                for k in range(len(uv)):
                    a,b=uv[k],uv[(k+1)%len(uv)]
                    rounded.extend((a*(1-cut)+b*cut,a*cut+b*(1-cut)))
                uv=np.asarray(rounded)
            midpoint=uv.mean(axis=0);vertices=[];faces=[];lookup={}
            span=(uv.max(axis=0)-uv.min(axis=0))/2
            border=(uv-midpoint)/span;segments=np.roll(border,-1,axis=0)-border
            segment_lengths=np.einsum('ij,ij->i',segments,segments)
            divisions=cfg['formedPanelSubdivisions']
            def vertex(point,center_weight):
                key=tuple(np.round(point,12))
                if key not in lookup:
                    lookup[key]=len(vertices)
                    q=(point-midpoint)/span
                    t=np.clip(np.einsum('ij,ij->i',q-border,segments)/segment_lengths,0,1)
                    distance=np.linalg.norm(q-(border+segments*t[:,None]),axis=1).min()
                    fade=np.clip(distance/cfg['formedPanelShoulderWidth'],0,1)
                    fade=fade*fade*(3-2*fade)
                    crown=math.exp(-cfg['formedPanelDomeFalloff']*float(q@q))*fade
                    lift=panel.get('edgeLiftNative',cfg['formedPanelEdgeLift'])+relief*crown
                    vertices.append(formed_surface(*point,lift))
                return lookup[key]
            if panel.get('coonsPatch'):
                # Four authored borders share a regular surface chart. This
                # avoids long ear-clipped chords folding across the chest dome.
                patch=panel['coonsPatch']
                def boundary(key,t):
                    path=patch[key];q=t*len(path);index=min(int(q),len(path)-1);u=q-index
                    c=np.asarray(path[index],dtype=float)
                    value=(1-u)**3*c[0]+3*(1-u)**2*u*c[1]+3*(1-u)*u*u*c[2]+u**3*c[3]
                    value[0]*=mirror
                    return value
                tl,tr,bl,br=boundary('top',0),boundary('top',1),boundary('bottom',0),boundary('bottom',1)
                assert max(np.max(abs(boundary(k,t)-p)) for k,t,p in (
                    ('left',0,tl),('left',1,bl),('right',0,tr),('right',1,br)))<1e-8,'Disconnected pressed-leaf borders'
                ids=[];chart=[]
                for v in np.linspace(1,0,cfg['formedPatchRows']):
                    row=[]
                    for u in np.linspace(0,1,cfg['formedPatchColumns']):
                        bilinear=(1-u)*(1-v)*tl+u*(1-v)*tr+(1-u)*v*bl+u*v*br
                        point=(1-v)*boundary('top',u)+v*boundary('bottom',u)+(1-u)*boundary('left',v)+u*boundary('right',v)-bilinear
                        point[0]=math.radians(point[0]);row.append(vertex(point,0));chart.append(point)
                    ids.append(row)
                for r in range(len(ids)-1):
                    for c in range(len(ids[r])-1):
                        a,b,d,e=ids[r][c],ids[r+1][c],ids[r+1][c+1],ids[r][c+1]
                        faces.extend(((a,b,d),(a,d,e)))
                if mirror<0:faces=[tuple(reversed(face)) for face in faces]
                chart=np.asarray(chart);uv_faces=chart[np.asarray(faces)]
                aa=uv_faces[:,1]-uv_faces[:,0];bb=uv_faces[:,2]-uv_faces[:,0]
                signed=aa[:,0]*bb[:,1]-aa[:,1]*bb[:,0]
                assert float(signed.max())<-cfg['formedPatchMinimumArea2'],('Folded pressed-leaf chart',name,float(signed.min()),float(signed.max()))
                triangles=[]
            else:
                triangles=[(midpoint,uv[k],uv[(k+1)%len(uv)]) for k in range(len(uv))]
            for triangle in triangles:
                indices={}
                for i in range(divisions+1):
                    for j in range(divisions+1-i):
                        weight=1-(i+j)/divisions
                        point=triangle[0]*weight+triangle[1]*(i/divisions)+triangle[2]*(j/divisions)
                        indices[i,j]=vertex(point,weight)
                for i in range(divisions):
                    for j in range(divisions-i):
                        faces.append((indices[i,j],indices[i+1,j],indices[i,j+1]))
                        if j<divisions-i-1:
                            faces.append((indices[i+1,j],indices[i+1,j+1],indices[i,j+1]))
            vertices=np.asarray(vertices)
            for k,face in enumerate(faces):
                a,b,c=vertices[list(face)];outward=(a+b+c)/3-np.array([0.,1.,(a[2]+b[2]+c[2])/3])
                if np.dot(np.cross(b-a,c-a),outward)<0:
                    assert not panel.get('coonsPatch'),('Folded actual pressed-leaf surface',name,k)
                    faces[k]=tuple(reversed(face))
            obj=mesh(name,vertices,faces,'Metal',bone=bone)
            solid=obj.modifiers.new('Own formed plate thickness','SOLIDIFY')
            solid.thickness=cfg['formedPanelThickness']*S;solid.offset=0
            # Concave swept cuts use bounded normal displacement. Even-offset
            # miters amplify near-tangent triangles into arbitrarily long spikes.
            solid.use_even_offset=not bool(panel.get('coonsPatch'))
            bevel=obj.modifiers.new('Own formed plate edge','BEVEL')
            bevel.width=cfg['formedPanelBevel']*S;bevel.segments=cfg['formedPanelBevelSegments']
            if panel.get('rim',True):
                rim=[]
                for k in range(len(uv)):
                    for t in np.linspace(0,1,cfg['formedPanelRimSamples'],endpoint=False):
                        point=uv[k]*(1-t)+uv[(k+1)%len(uv)]*t
                        rim.append(formed_surface(*point,panel.get('edgeLiftNative',cfg['formedPanelEdgeLift'])+cfg['formedPanelRimLift']))
                cord(name+' / folded edge',rim,cfg['formedPanelRimRadius'],bone=bone,cyclic=True)
            facing_triangles.append(np.asarray([vertices[list(face)] for face in faces]))
        for i,panel in enumerate(cfg['formedLeafPanels']):
            for side in ((-1,1) if panel.get('mirrored',True) else (1,)):
                if panel.get('coonsPatch'):
                    outline=[]
                    patch=panel['coonsPatch']
                    reverse=lambda path:[segment[::-1] for segment in path[::-1]]
                    borders=patch['top']+patch['right']+reverse(patch['bottom'])+reverse(patch['left'])
                    for controls in borders:
                        c=np.asarray(controls,dtype=float)
                        for t in np.linspace(0,1,cfg['formedBezierSamplesPerSegment'],endpoint=False):
                            a,z=(1-t)**3*c[0]+3*(1-t)**2*t*c[1]+3*(1-t)*t*t*c[2]+t**3*c[3]
                            outline.append([side*a,z])
                else:outline=[[side*a,z] for a,z in panel['outline']]
                formed_leaf(f'Cuirass / formed leaf {side} {i}',outline,panel['reliefNative'],panel,side)
        band=[]
        band_angles=np.radians(np.linspace(-cfg['underbustBandHalfAngleDegrees'],cfg['underbustBandHalfAngleDegrees'],cfg['columns']))
        for t in np.linspace(0,1,cfg['underbustBandRows']):
            ring=[]
            for a in band_angles:
                low,_=bounds(a)
                height=(lower_smooth_section(abs(math.degrees(a)),knots,cfg['underbustBandHeights'])
                        if cfg.get('smoothBounds',False) else np.interp(abs(math.degrees(a)),knots,cfg['underbustBandHeights']))
                z=low+cfg['underbustBandInset']*(1-t)+height*t
                lift=cfg['underbustBandLift']+cfg['underbustBandCrown']*math.sin(math.pi*t)
                if 'underbustTopSeatLift' in cfg:
                    lift+=(cfg['underbustTopSeatLift']-cfg['underbustBandLift'])*t*t
                if cfg.get('sharedLowerHem'):
                    u=float(np.clip(t/cfg['sharedLowerHem']['liftBlendFraction'],0,1))
                    lift*=u*u*(3-2*u)
                ring.append(formed_surface(a,z,lift))
            band.append(ring)
        band=np.asarray(band)
        obj=grid('Cuirass / formed underbust band',band,'Metal',bone,metal=True)
        obj.modifiers['Prototype plate thickness'].thickness=cfg['underbustBandThickness']*S
        obj.modifiers['Readable plate edge'].width=cfg['formedPanelBevel']*S
        for edge in (0,-1):
            rim=band[edge].copy()
            for point in rim:
                direction=point-np.array([0.,1.,point[2]]);direction/=np.linalg.norm(direction)
                point+=direction*cfg['underbustBandRimLift']
            cord('Cuirass / underbust folded edge '+str(edge),rim,cfg['underbustBandRimRadius'],bone=bone)
        band_vertices=band.reshape(-1,3);band_faces=[]
        for r in range(len(band)-1):
            for c in range(len(band_angles)-1):
                i=r*len(band_angles)+c;j=i+len(band_angles)
                band_faces.extend(((i,j,j+1),(i,j+1,i+1)))
        facing_triangles.append(band_vertices[np.asarray(band_faces)])
    clasp_triangles=np.concatenate(facing_triangles) if formed else plate_triangles
    if cfg.get('decorationOnEvaluatedShell'):
        # SOLIDIFY thickness and bevel change the actual outer face. Decorative
        # rays must land on that evaluated shell rather than its mid-surface.
        bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get();physical=[]
        for obj in collection('Armor').objects:
            if obj.type!='MESH' or not obj.name.startswith('Cuirass'):continue
            evaluated=obj.evaluated_get(graph);data=evaluated.to_mesh()
            try:
                data.calc_loop_triangles()
                vertices=np.asarray([evaluated.matrix_world@v.co for v in data.vertices])/S
                physical.append(vertices[np.asarray([list(t.vertices) for t in data.loop_triangles])])
            finally:evaluated.to_mesh_clear()
        clasp_triangles=np.concatenate(physical)
    def facing_surface(a,z,lift):
        low,high=bounds(a);z=float(np.clip(z,low+.015,high-.015))
        origin=np.array([0.,1.,z]);direction=np.array([math.sin(a),math.cos(a),0.])
        # From inside, the last outward face owns decoration placement.
        if formed:
            start=origin+direction*cfg['formedDecorationRayDistance']
            return start-direction*ray(clasp_triangles,start,-direction)+direction*lift
        return surface(a,z,lift)

    # The final outermost pressed leaf (including the underbust lap) owns each
    # inlay point. Fitting only to the backing buried sections of the scroll.
    for side in (-1,1):
        for ix,controls in enumerate(cfg.get('formedEngravingPaths',[])):
            controls=np.asarray(controls,dtype=float);points=[]
            for t in np.linspace(0,1,cfg['ornamentSamples']):
                a,z=(1-t)**3*controls[0]+3*(1-t)**2*t*controls[1]+3*(1-t)*t*t*controls[2]+t**3*controls[3]
                points.append(facing_surface(math.radians(side*a),z,cfg['formedEngravingLift']))
            cord(f'Cuirass / swept inlay {side} {ix}',points,cfg['formedEngravingRadius'],bone=bone)
        for ix,controls in enumerate(cfg.get('bandInlayPaths',[])):
            controls=np.asarray(controls,dtype=float);points=[]
            for t in np.linspace(0,1,cfg['ornamentSamples']):
                a,z=(1-t)**3*controls[0]+3*(1-t)**2*t*controls[1]+3*(1-t)*t*t*controls[2]+t**3*controls[3]
                points.append(facing_surface(math.radians(side*a),z,cfg['formedEngravingLift']))
            cord(f'Cuirass / underbust inlay {side} {ix}',points,cfg['formedEngravingRadius'],bone=bone)

    for side in (-1,1):
        for ix,controls in enumerate(cfg.get('upperSeamPaths',[])):
            controls=np.asarray(controls,dtype=float);points=[]
            for t in np.linspace(0,1,cfg['ornamentSamples']):
                a,z=(1-t)**3*controls[0]+3*(1-t)**2*t*controls[1]+3*(1-t)*t*t*controls[2]+t**3*controls[3]
                points.append(facing_surface(math.radians(side*a),z,cfg['upperSeamLift']))
            cord(f'Cuirass / upper leaf seam {side} {ix}',points,cfg['upperSeamRadius'],bone=bone)
        for ix,controls in enumerate(cfg.get('bandSectionPaths',[])):
            c=np.asarray(controls);points=[]
            for t in np.linspace(0,1,cfg['ornamentSamples']):
                a,z=(1-t)**3*c[0]+3*(1-t)**2*t*c[1]+3*(1-t)*t*t*c[2]+t**3*c[3]
                points.append(facing_surface(math.radians(side*a),z,cfg['upperSeamLift']))
            cord(f'Cuirass / ribcage section seam {side} {ix}',points,cfg['upperSeamRadius'],bone=bone)

    # Tall split collar; its lower front lands directly on the breastplate.
    collar=[]
    collar_top_coefficients=None
    if cfg.get('collarTopFairing'):
        slit=cfg['collarSlit'];sample_angles=np.linspace(0,math.tau,cfg['collarColumns'],endpoint=False);radii=[]
        basis=lambda a:np.array([1.,math.cos(a),math.sin(a),math.cos(2*a),math.sin(2*a)])
        for a in sample_angles:
            degrees=min(math.degrees(a),360-math.degrees(a))
            high=lower_smooth_section(degrees,slit['upperAngleDegrees'],slit['upperEdgeZ'])
            origin=np.array([0.,cfg['collarCenterY'],high]);direction=np.array([math.sin(a),math.cos(a),0.])
            flare=cfg['collarUpperFlareSidesNative']+(cfg['collarUpperFlareFrontBackNative']-cfg['collarUpperFlareSidesNative'])*math.cos(a)**2
            radii.append(ray(NECK,origin,direction)+cfg['collarClearance']+flare)
        matrix=np.asarray([basis(a) for a in sample_angles]);radii=np.asarray(radii)
        collar_top_coefficients=np.linalg.lstsq(matrix,radii,rcond=None)[0]
        collar_top_coefficients[0]+=max(0.,float((radii-np.einsum('ij,j->i',matrix,collar_top_coefficients)).max()))
    for t in np.linspace(0,1,cfg['collarRows']):
        ring=[]
        slit=cfg.get('collarSlit')
        gap=math.radians(slit['bottomGapDegrees']+(slit['topGapDegrees']-slit['bottomGapDegrees'])*t**slit['gapPower']) if slit else 0.
        for a in np.linspace(gap,math.tau-gap,cfg['collarColumns'],endpoint=bool(slit)):
            low,high=cfg['collarZ']
            if slit:
                degrees=min(math.degrees(a),360-math.degrees(a))
                low=lower_smooth_section(degrees,slit['lowerAngleDegrees'],slit['lowerEdgeZ'])
                high=lower_smooth_section(degrees,slit['upperAngleDegrees'],slit['upperEdgeZ'])
            z=low*(1-t)+(high-cfg['collarFrontNotch']*max(0,math.cos(a))**cfg['collarNotchPower'])*t
            if slit:z=low*(1-t)+high*t
            origin=np.array([0.,cfg['collarCenterY'],z]);direction=np.array([math.sin(a),math.cos(a),0.])
            upper_flare=cfg.get('collarUpperFlareSidesNative',0.)+(
                cfg.get('collarUpperFlareFrontBackNative',0.)-cfg.get('collarUpperFlareSidesNative',0.))*math.cos(a)**2
            clearance=cfg['collarClearance']+upper_flare*t**cfg.get('collarFlarePower',2.)
            point=origin+direction*(ray(NECK,origin,direction)+clearance)
            if slit and cfg.get('collarSharedFrontDegrees'):
                signed=(a+math.pi)%math.tau-math.pi
                amount=1-float(np.clip((abs(math.degrees(signed))-cfg['collarSharedFrontDegrees'][0])/(cfg['collarSharedFrontDegrees'][1]-cfg['collarSharedFrontDegrees'][0]),0,1))
                amount=amount*amount*(3-2*amount)
                anchor=np.asarray([np.interp(signed,angles,front_shell_rows[-1,:,j]) for j in range(3)])
                base_origin=np.array([0.,cfg['collarCenterY'],low])
                base=base_origin+direction*(ray(NECK,base_origin,direction)+cfg['collarClearance'])
                point+=(anchor-base)*amount*(1-t)**cfg['collarSharedBlendPower']
            if cfg.get('collarLoft'):
                # Rolled collar steel spans the anatomical neck/chest seam;
                # copying its intermediate radial jumps made false creases.
                base_origin=np.array([0.,cfg['collarCenterY'],low])
                lower=base_origin+direction*(ray(NECK,base_origin,direction)+cfg['collarClearance'])
                if slit and cfg.get('collarSharedFrontDegrees'):
                    lower+=(anchor-lower)*amount
                upper_origin=np.array([0.,cfg['collarCenterY'],high])
                upper_radius=(float(basis(a)@collar_top_coefficients) if collar_top_coefficients is not None else ray(NECK,upper_origin,direction)+cfg['collarClearance']+upper_flare)
                upper=upper_origin+direction*upper_radius
                point=lower*(1-t)+upper*t
            ring.append(point)
        collar.append(ring)
    collar=np.asarray(collar)
    grid('Cuirass / collar',collar,'Metal','Bip01 Neck',closed=not bool(cfg.get('collarSlit')),metal=True)
    for edge in (0,-1):cord('Cuirass / collar piping '+str(edge),collar[edge],cfg['collarRimRadius'],bone='Bip01 Neck',cyclic=not bool(cfg.get('collarSlit')))
    if cfg.get('collarSlit'):
        for edge in (0,-1):cord('Cuirass / collar split edge '+str(edge),collar[:,edge],cfg['collarRimRadius'],bone='Bip01 Neck')
    for a in np.radians(cfg['collarRibAnglesDegrees']):
        j=round((a%math.tau)/math.tau*cfg['collarColumns'])%cfg['collarColumns']
        radial=np.array([math.sin(a),math.cos(a),0.])
        cord('Cuirass / collar leaf rib '+str(float(a)),collar[:,j]+radial*cfg['collarRibLift'],cfg['collarRibRadius'],bone='Bip01 Neck')
    if cfg.get('collarInlayPaths') or cfg.get('collarStuds'):
        def collar_point(a,t,lift):
            t=float(np.clip(t,0,1));q=t*(len(collar)-1);i=min(int(q),len(collar)-2);f=q-i;points=[]
            for index in (i,i+1):
                v=index/(len(collar)-1);slit=cfg['collarSlit']
                gap=math.radians(slit['bottomGapDegrees']+(slit['topGapDegrees']-slit['bottomGapDegrees'])*v**slit['gapPower'])
                u=float(np.clip(((a%math.tau)-gap)/(math.tau-2*gap),0,1))*(len(collar[index])-1)
                k=min(int(u),len(collar[index])-2);g=u-k
                points.append(collar[index,k]*(1-g)+collar[index,k+1]*g)
            return points[0]*(1-f)+points[1]*f+np.array([math.sin(a),math.cos(a),0.])*lift
        for side in (-1,1):
            for ix,controls in enumerate(cfg.get('collarInlayPaths',[])):
                c=np.asarray(controls);points=[]
                for t in np.linspace(0,1,cfg['ornamentSamples']):
                    a,v=(1-t)**3*c[0]+3*(1-t)**2*t*c[1]+3*(1-t)*t*t*c[2]+t**3*c[3]
                    points.append(collar_point(math.radians(side*a),v,cfg['collarInlayLift']))
                cord(f'Cuirass / collar swept inlay {side} {ix}',points,cfg['collarInlayRadius'],bone='Bip01 Neck')
            for ix,v in enumerate(cfg.get('collarStuds',[])):
                slit=cfg['collarSlit'];a=slit['bottomGapDegrees']+(slit['topGapDegrees']-slit['bottomGapDegrees'])*v**slit['gapPower']+cfg['collarStudInsetDegrees']
                center=collar_point(math.radians(side*a),v,cfg['collarStudLift'])
                obj=sphere(f'Cuirass / collar silver stud {side} {ix}',center,[cfg['collarStudRadius']]*3,'Edge','Armor')
                obj.vertex_groups.new(name='Bip01 Neck').add(list(range(len(obj.data.vertices))),1,'REPLACE')
                obj.modifiers.new('Reference bone only','ARMATURE').object=RIG

    if cfg.get('shoulderBridge'):
        bridge=cfg['shoulderBridge'];control=np.asarray(bridge['pointsNative'],dtype=float)
        for side in (-1,1):
            path=control.copy();attach=math.radians(bridge['frontAttachAngleDegrees'])
            front=np.asarray([np.interp(attach,angles,front_shell_rows[-1,:,j]) for j in range(3)])
            front[2]-=bridge['frontOverlapNative']
            rear_a,rear_z=bridge['rearAttachAngleZ'];rear=torso_surface(math.radians(rear_a),rear_z,cfg['backClearance']-bridge['rearOverlapNative'])
            path[0]=front;path[-1]=rear
            for index in range(1,len(path)-1):
                origin=np.array([path[index,0],path[index,1],bridge['rayOriginZ']])
                path[index,2]=origin[2]-ray(TORSO,origin,np.array([0.,0.,-1.]))+bridge['clearanceNative']
            rows=[]
            for u in np.linspace(0,len(path)-1,bridge['rows']):
                center=np.asarray([lower_smooth_section(u,np.arange(len(path)),path[:,j]) for j in range(3)])
                center[0]*=side
                strip=[]
                for q in (-bridge['widthNative']/2,bridge['widthNative']/2):
                    point=center+np.array([side*q,0.,0.])
                    origin=np.array([point[0],point[1],bridge['rayOriginZ']])
                    skin_z=origin[2]-ray(TORSO,origin,np.array([0.,0.,-1.]))+bridge['clearanceNative']
                    point[2]=max(point[2],skin_z)
                    assert point[2]>bridge['minimumHitZ'],('Shoulder bridge left shoulder surface',point.tolist())
                    strip.append(point)
                rows.append(strip)
            obj=grid('Cuirass / over shoulder leather bridge '+str(side),rows,'Leather',bone,flip=side<0)
            solid=obj.modifiers.new('Actual shoulder leather thickness','SOLIDIFY');solid.thickness=bridge['thicknessNative']*S;solid.offset=0
            for edge in (0,1):cord('Cuirass / bridge seam '+str(side)+' '+str(edge),np.asarray(rows)[:,edge],bridge['edgeRadiusNative'],mat='Leather',bone=bone)

    # Functional narrow straps and buckles leave the actual central back bare.
    for side in (-1,1):
        strap=[]
        path=np.asarray(cfg['backShoulderStrapPath'])
        for t in np.linspace(0,len(path)-1,cfg['backStrapRows']):
            j=min(len(path)-2,int(t));f=t-j;a,z=path[j]*(1-f)+path[j+1]*f
            strap.append([torso_surface(math.radians(side*(a+q)),z,cfg['backClearance']) for q in (-cfg['backStrapHalfDegrees'],cfg['backStrapHalfDegrees'])])
        grid('Cuirass / rear shoulder strap '+str(side),strap,'Leather',bone,flip=side<0)
        for a,z in cfg['backBuckleCenters']:
            a=math.radians(side*a);center=torso_surface(a,z,cfg['backClearance']+cfg['backBuckleLift'])
            tangent=np.array([math.cos(a),-math.sin(a),0.])
            w,h=cfg['backBuckleHalfSize']
            points=[center+tangent*x+[0,0,dz] for x,dz in ((-w,-h),(w,-h),(w,h),(-w,h))]
            def buckle_point(x,dz,extra=0):
                if not cfg.get('backBuckleFitPerPoint'):return center+tangent*x+[0,0,dz]
                radius=np.linalg.norm(center[:2]-np.array([0.,1.]))
                return torso_surface(a+x/radius,z+dz,cfg['backClearance']+cfg['backBuckleLift']+extra)
            if cfg.get('backBuckleFitPerPoint'):
                points=[]
                corners=((-w,-h),(w,-h),(w,h),(-w,h))
                for (x0,z0),(x1,z1) in zip(corners,corners[1:]+corners[:1]):
                    for t in np.linspace(0,1,8,endpoint=False):points.append(buckle_point(x0*(1-t)+x1*t,z0*(1-t)+z1*t))
            cord('Cuirass / rear buckle '+str(side)+str(z),points,cfg['backBuckleRadius'],bone=bone,cyclic=True)
            if formed:
                radial=np.array([math.sin(a),math.cos(a),0.])
                raised=center+radial*cfg['backBuckleMechanismLift']
                crossbar=([buckle_point(x,0,cfg['backBuckleMechanismLift']) for x in np.linspace(-w,w,16)]
                          if cfg.get('backBuckleFitPerPoint') else [raised-tangent*w,raised+tangent*w])
                cord('Cuirass / rear buckle crossbar '+str(side)+str(z),crossbar,cfg['backBuckleMechanismRadius'],bone=bone)
                cord('Cuirass / rear buckle tongue '+str(side)+str(z),
                     ([buckle_point(0,dz,cfg['backBuckleMechanismLift']) for dz in np.linspace(0,-h*cfg['backBuckleTongueFraction'],12)]
                      if cfg.get('backBuckleFitPerPoint') else [raised,raised+np.array([0.,0.,-h*cfg['backBuckleTongueFraction']])]),
                     cfg['backBuckleMechanismRadius'],bone=bone)
    def rear_belt_z(a,z):
        drop=cfg.get('backUnderbustSideDrop')
        if not drop:return z
        degrees=math.degrees(a)%360
        distance=min(abs(degrees-90),abs(degrees-270))
        t=float(np.clip((distance-drop['fullWithinDegrees'])/(drop['fadeUntilDegrees']-drop['fullWithinDegrees']),0,1))
        return z-drop['depthNative']*(1-t*t*(3-2*t))
    strap=[[torso_surface(a,rear_belt_z(a,z),cfg['backClearance']) for a in np.radians(np.linspace(*cfg['backArcDegrees'],cfg['backColumns']))] for z in cfg['backStrapZ']]
    grid('Cuirass / narrow rear underbust strap',strap,'Leather',bone)
    if cfg.get('backCentralBuckle'):
        buckle=cfg['backCentralBuckle'];a=math.radians(buckle['angleDegrees'])
        center=torso_surface(a,buckle['z'],cfg['backClearance']+buckle['liftNative'])
        tangent=np.array([math.cos(a),-math.sin(a),0.]);w,h=buckle['halfSizeNative']
        cord('Cuirass / rear central buckle',[center+tangent*x+[0,0,z] for x,z in ((-w,-h),(w,-h),(w,h),(-w,h))],buckle['radiusNative'],bone=bone,cyclic=True)
        cord('Cuirass / rear central buckle tongue',[center,center+[0,0,-h]],buckle['radiusNative']*.65,bone=bone)
    for side in (-1,1):
        lateral=[[torso_surface(math.radians(side*a),z,cfg['sideClearance']) for a in cfg['sideArcDegrees']] for z in np.linspace(*cfg['sideZ'],cfg['sideRows'])]
        grid('Cuirass / lateral strap '+str(side),lateral,'Leather',bone,flip=side<0)
    # Crescent clasp and one short downward pendant, both on the armor surface.
    # Every clasp point is fitted separately to the plate. A flat U placed at
    # one center depth otherwise sinks into the outward chest slope below it.
    crescent=[]
    for a in np.radians(np.linspace(*cfg['crescentAnglesDegrees'],cfg['crescentSamples'])):
        x=cfg['crescentRadius']*math.cos(a)
        z=cfg['crescentZ']+cfg['crescentRadius']*math.sin(a)
        origin=np.array([x,100.,z]);direction=np.array([0.,-1.,0.])
        point=origin+direction*ray(clasp_triangles,origin,direction)
        point[1]+=cfg['crescentClearance'];crescent.append(point)
    cord('Cuirass / crescent clasp',crescent,cfg['crescentCordRadius'],bone=bone)
    pendant=np.asarray([facing_surface(math.radians(a),z,cfg['pendantLift']) for a,z in cfg['pendantOutline']])
    if len(pendant)==4:pendant_faces=[(0,1,2),(0,2,3)]
    else:
        center=facing_surface(0,float(np.mean(np.asarray(cfg['pendantOutline'])[:,1])),cfg['pendantLift'])
        count=len(pendant);pendant=np.vstack((center,pendant))
        pendant_faces=[(0,i+1,(i+1)%count+1) for i in range(count)]
    pendant_obj=mesh('Cuirass / pointed pendant',pendant,pendant_faces,'Edge',bone=bone)
    if cfg.get('pendantThicknessNative'):
        solid=pendant_obj.modifiers.new('Actual pendant thickness','SOLIDIFY');solid.thickness=cfg['pendantThicknessNative']*S;solid.offset=0
    if not formed:
        cord('Cuirass / central spine',[surface(0,z,cfg['ribLift']) for z in np.linspace(*cfg['centralSpineZ'],cfg['ornamentSamples'])],cfg['centralSpineRadius'],bone=bone)
    cuirass_armhole_lining(cfg,front_shell_rows,angles)


def concept_shoulders():
    """Two shallow pointed leaves, with a real forward asymmetric edge."""
    cfg=ARMOR_PROFILE['geometry']['shoulders']
    formed=cfg.get('formedCap',False)
    for side,bone in ((-1,'Bip01 L Clavicle'),(1,'Bip01 R Clavicle')):
        for tier,layer in enumerate(cfg['leafLayers']):
            rows=[]
            for t in np.linspace(0,1,cfg['leafRows']):
                row=[]
                for a in np.linspace(0,math.tau,cfg['leafColumns'],endpoint=False):
                    # The diagonal forward tip has its own true outer contour;
                    # a fluted shallow crown cannot collapse into a round cup.
                    tip=max(0,math.cos(a-math.radians(cfg['tipAngleDegrees'])))**cfg['tipPower']
                    rear=cfg['rearRadiusFactor'] if math.sin(a)<0 else 1.
                    rx=layer['radiusX']+cfg['tipExtension']*tip
                    ry=layer['radiusY']*rear+cfg['tipExtension']*tip
                    if formed:rx*=cfg['formedFootprintScale'];ry*=cfg['formedFootprintScale']
                    x=layer['center'][0]+rx*t*math.cos(a)
                    y=layer['center'][1]+ry*t*math.sin(a)
                    z=layer['center'][2]+layer['crownHeight']*(1-t*t)-layer['edgeDrop']*t*t-cfg['tipDrop']*tip*t*t
                    z+=cfg['ridgeHeight']*t*(1-t)*max(0,math.cos(a-math.radians(cfg['ridgeAngleDegrees'])))**2
                    if formed:z+=cfg['formedCapRiseNative'][tier]*max(0.,1-t*t)**cfg['formedCapPower']
                    row.append([side*x,y,z])
                rows.append(row)
            rows=np.asarray(rows)
            grid(f'Pauldron {side} / pointed leaf {tier}',rows,'Metal',bone,closed=True,metal=True,flip=side<0,start_pole=True)
            cord(f'Pauldron {side} / pointed edge {tier}',rows[-1],cfg['leafRimRadius'],bone=bone,cyclic=True)
            if formed:
                inner=rows[-1].copy();center=np.array([side*layer['center'][0],layer['center'][1],0.])
                inner[:,:2]=center[:2]+(inner[:,:2]-center[:2])*(1-cfg['formedEdgeReturnInset'])
                inner[:,2]-=cfg['formedEdgeReturnDepthNative']
                hem=grid(f'Pauldron {side} / returned leaf hem {tier}',np.asarray([rows[-1],inner]),
                         'Metal',bone,closed=True,metal=True,flip=side<0)
                hem.modifiers['Prototype plate thickness'].thickness=cfg['formedHemThicknessNative']*S
                hem.modifiers['Readable plate edge'].width=cfg['formedHemBevelNative']*S
            # A narrow curved inset rim follows the same shell; no floating ring.
            ring=rows[round(cfg['insetRingT']*(len(rows)-1))].copy();ring[:,2]+=cfg['insetLift']
            cord(f'Pauldron {side} / inset leaf rim {tier}',ring,cfg['insetRimRadius'],bone=bone,cyclic=True)
            a=math.radians(cfg['tipAngleDegrees']);c=round(a/math.tau*cfg['leafColumns'])%cfg['leafColumns']
            spine=rows[:,c].copy();spine[:,2]+=cfg['spineLift']
            cord(f'Pauldron {side} / leaf spine {tier}',spine,cfg['spineRadius'],bone=bone)
            if tier==0:
                if formed:
                    shell_vertices=rows.reshape(-1,3);shell_faces=[]
                    for r in range(len(rows)-1):
                        for c in range(cfg['leafColumns']):
                            i=r*cfg['leafColumns']+c;j=r*cfg['leafColumns']+(c+1)%cfg['leafColumns']
                            shell_faces.extend(((i,i+cfg['leafColumns'],j+cfg['leafColumns']),
                                                (i,j+cfg['leafColumns'],j)))
                    shell_triangles=shell_vertices[np.asarray(shell_faces)]
                for turn in (-1,1):
                    curl=[]
                    for t in np.linspace(0,1,cfg['ornamentSamples']):
                        a=turn*(cfg['curlStartAngle']+cfg['curlTurns']*math.tau*t)
                        radius=cfg['curlRadius']*(1-t)
                        x=layer['center'][0]+radius*math.cos(a)
                        y=layer['center'][1]+radius*math.sin(a)
                        z=layer['center'][2]+layer['crownHeight']*(1-(radius/layer['radiusX'])**2)+cfg['curlLift']
                        if formed:
                            origin=np.array([side*x,y,cfg['formedEngravingRayZ']])
                            z=origin[2]-ray(shell_triangles,origin,np.array([0.,0.,-1.]))+cfg['formedEngravingLift']
                        curl.append([side*x,y,z])
                    cord(f'Pauldron {side} / etched curl {turn}',curl,cfg['curlLineRadius'],mat='Dark engraving',bone=bone)
        tab=cfg['tabCenter'];box('Pauldron / shoulder tab '+str(side),(side*tab[0],tab[1],tab[2]),cfg['tabSize'],bone=bone)


def cuirass():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['cuirass'].get('conceptFit',False):
        before=set(collection('Armor').objects)
        concept_cuirass()
        steel=ARMOR_PROFILE['geometry']['cuirass'].get('steelMaterial')
        edge=ARMOR_PROFILE['geometry']['cuirass'].get('edgeMaterial')
        if steel or edge:
            for obj in set(collection('Armor').objects)-before:
                for slot in obj.material_slots:
                    if steel and slot.material==MATERIALS['Metal']:slot.material=MATERIALS[steel]
                    elif edge and slot.material==MATERIALS['Edge']:slot.material=MATERIALS[edge]
        return
    sector=armor_art('cuirass','sectorDegrees',108)
    angles = np.radians(np.linspace(-sector,sector,armor_art('cuirass','columns',37)))
    rows = []
    for t in np.linspace(0,1,armor_art('cuirass','rows',15)):
        row = []
        for a in angles:
            low = armor_art('cuirass','lowerBase',98.7)+armor_art('cuirass','lowerWave',.65)*abs(math.sin(2*a))
            high = armor_art('cuirass','upperBase',110.5)+armor_art('cuirass','upperFrontRise',3.6)*max(0,math.cos(a))
            row.append(torso_surface(a,low*(1-t)+high*t,armor_art('cuirass','clearance',.65)))
        rows.append(row)
    rows = np.array(rows)
    # Suppress the body's polygon-scale creases in the rigid plate surface.
    # This is still a fit draft; final retopology will establish its own form.
    for _ in range(armor_art('cuirass','fairingPasses',4)):
        rows[1:-1, 1:-1] = (rows[1:-1, 1:-1] * 4 + rows[:-2, 1:-1]
            + rows[2:, 1:-1] + rows[1:-1, :-2] + rows[1:-1, 2:]) / 8
    rows[:,:,1]+=armor_art('cuirass','frontShift',.32)
    if ARMOR_PROFILE is not None:
        # Fairing can pull a plate back through the side rib. Reproject only
        # the owned armor surface after smoothing, never the input body.
        for row in rows:
            for point in row:
                origin=np.array([0.,1.,point[2]])
                direction=point-origin;direction[2]=0
                radius=np.linalg.norm(direction);direction/=radius
                minimum=ray(TORSO,origin,direction)+armor_art('cuirass','minimumAfterFairing',.65)
                if radius<minimum:point[:2]=origin[:2]+direction[:2]*minimum
    grid('Cuirass / continuous closed front', rows, 'Metal', 'Bip01 Spine2', metal=True)
    edge_rows('Cuirass', rows, 'Bip01 Spine2')
    for side in (-1, 1):
        # The upper yoke joins the high collar to the front and shoulder tabs.
        points = [[side*x,y,z] for x,y,z in armor_art('cuirass','yokePoints',(
            (0, 5.6, 116.5), (5.0, 4.0, 116.0), (10.1, 3.9, 112.0),
            (9.0,6.5,110.0),(4.8,10.0,112.0),(0,8.8,114.0)))]
        faces=[(0,1,5),(1,4,5),(1,2,4),(2,3,4)]
        if ARMOR_PROFILE is not None and side<0:faces=[tuple(reversed(face)) for face in faces]
        obj=mesh('Cuirass / front yoke '+str(side),points,faces,'Metal',bone='Bip01 Spine2')
        obj.modifiers.new('Yoke thickness','SOLIDIFY').thickness=armor_art('cuirass','yokeThickness',.3)*S
        cord('Cuirass / yoke rim '+str(side),points,armor_art('general','rimRadius',.10),bone='Bip01 Spine2',cyclic=True)
    # Small collar ring and rear strap leave the central back open.
    collar = []
    for z in np.linspace(*armor_art('cuirass','collarZ',[114.5,121.]),armor_art('cuirass','collarRows',7)):
        ring = []
        for a in np.linspace(0,math.tau,armor_art('cuirass','collarColumns',48),endpoint=False):
            origin = np.array([0.,armor_art('cuirass','collarCenterY',1.2),z])
            direction = np.array([math.sin(a), math.cos(a), 0.])
            radius=ray(NECK,origin,direction)+armor_art('cuirass','collarClearance',.45)
            ring.append(origin + direction * radius)
        collar.append(ring)
    grid('Cuirass / collar', collar, 'Metal', 'Bip01 Neck', closed=True, metal=True)
    for z0,z1 in (armor_art('cuirass','backStrapZ',[100.2,101.1]),):
        rows = [[torso_surface(a,z,armor_art('cuirass','backClearance',.40)) for a in np.radians(np.linspace(*armor_art('cuirass','backArcDegrees',[105,255]),armor_art('cuirass','backColumns',44)))]
                for z in (z0, z1)]
        grid('Cuirass / narrow rear underbust strap', rows, 'Leather', 'Bip01 Spine2')
    for side in (-1, 1):
        # The narrow lateral strap follows the rib side, not the centre back.
        rows = [[torso_surface(math.radians(side*a),z,armor_art('cuirass','sideClearance',.5))
                 for a in armor_art('cuirass','sideArcDegrees',[100,107])]
                for z in np.linspace(*armor_art('cuirass','sideZ',[100.5,112.]),armor_art('cuirass','sideRows',16))]
        grid('Cuirass / lateral strap ' + str(side), rows, 'Leather', 'Bip01 Spine2')
    # Clearly visible crescent geometry, not a texture or final ornament pass.
    center=torso_surface(0,armor_art('cuirass','crescentZ',110),armor_art('cuirass','crescentClearance',1.1))
    radius=armor_art('cuirass','crescentRadius',1.)
    crescent=[center+np.array([radius*math.cos(a),0,radius*math.sin(a)])
              for a in np.linspace(*np.radians(armor_art('cuirass','crescentAnglesDegrees',[200,520])),armor_art('cuirass','crescentSamples',34))]
    cord('Cuirass / crescent marker',crescent,armor_art('cuirass','crescentCordRadius',.13),bone='Bip01 Spine2')


def shoulders():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['shoulders'].get('conceptFit',False):
        return concept_shoulders()
    for side, bone in ((-1, 'Bip01 L Clavicle'), (1, 'Bip01 R Clavicle')):
        # Offset toward +Y deliberately places protection in front of deltoid.
        c=armor_art('shoulders','center',[14.,3.2,110.5])
        center=np.array([side*c[0],c[1],c[2]])
        radii=armor_art('shoulders','radii',[6.,5.,4.5])
        for tier,(low,high,drop) in enumerate(armor_art('shoulders','tiers',[[.08,1.25,0],[.95,1.65,-.5]])):
            rows = []
            for phi in np.linspace(low,high,armor_art('shoulders','rows',9)):
                row = []
                for a in np.linspace(0,math.tau,armor_art('shoulders','columns',44),endpoint=False):
                    # A compact forward shell, with reduced rear overhang.
                    rear=armor_art('shoulders','rearRadiusFactor',.72) if math.sin(a)<0 else 1.
                    leaf=max(0,math.cos(a-math.radians(armor_art('shoulders','leafAngleDegrees',45))))**4
                    progress=(phi-low)/(high-low)
                    extension=armor_art('shoulders','leafExtension',0)*leaf*progress
                    leaf_drop=armor_art('shoulders','leafDrop',0)*leaf*progress**2
                    ridge=armor_art('shoulders','crownRidge',0)*abs(math.cos(a))*math.sin(phi)
                    row.append(center+np.array([side*(radii[0]*math.sin(phi)+extension)*math.cos(a),
                        (radii[1]*rear*math.sin(phi)+extension)*math.sin(a),
                        radii[2]*math.cos(phi)+drop-leaf_drop+ridge]))
                rows.append(row)
            rows = np.array(rows)
            grid(f'Pauldron {side} / shell {tier}',rows,'Metal',bone,closed=True,metal=True,flip=ARMOR_PROFILE is not None and side<0)
            cord(f'Pauldron {side} / rim {tier}',rows[-1],armor_art('shoulders','rimRadius',.13),bone=bone,cyclic=True)
        tab=armor_art('shoulders','tabCenter',[10.5,3.,112.])
        box('Pauldron / shoulder tab '+str(side),(side*tab[0],tab[1],tab[2]),armor_art('shoulders','tabSize',[2,3,.7]),bone=bone)


SKIRT_BODY_FIT=None
SKIRT_SKIN_SOURCE=None
SKIRT_LINING_SKIN=None
BELT_SURFACE=None
HIP_PLATE_BINDINGS={}


def initialize_skirt_body_fit(cfg):
    """Cross-sections of the frozen supplied body, not an invented waist oval."""
    global SKIRT_BODY_FIT,SKIRT_SKIN_SOURCE,SKIRT_LINING_SKIN
    SKIRT_BODY_FIT=SKIRT_SKIN_SOURCE=SKIRT_LINING_SKIN=None
    fit=cfg.get('bodyFittedWaist')
    if not fit:return
    parts=[row for row in BODY['meshes'] if row['name'] in fit['sourceParts']]
    triangles=np.concatenate([np.asarray(row['vertices'])[row['faces']] for row in parts])
    zs=np.linspace(*fit['zRange'],fit['rows'])
    if fit.get('includeSourceVertexHeights'):
        heights=triangles[:,:,2].ravel();zs=np.unique(np.concatenate((zs,heights[(heights>=fit['zRange'][0])&(heights<=fit['zRange'][1])])))
    angles=np.linspace(0,math.tau,fit['columns'],endpoint=False)
    directions=np.column_stack((np.sin(angles),np.cos(angles)));radii=[];raw_radii=[]
    for z in zs:
        cy=cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-z)/cfg['depthSpan']))
        cuts=[]
        selected=triangles[(triangles[:,:,2].min(1)<=z)&(triangles[:,:,2].max(1)>=z)]
        for tri in selected:
            points=[]
            for i,j in ((0,1),(1,2),(2,0)):
                a,b=tri[i],tri[j];dz=b[2]-a[2]
                if abs(dz)>1e-12 and (a[2]-z)*(b[2]-z)<=0:
                    points.append(a[:2]+(b[:2]-a[:2])*((z-a[2])/dz))
            if len(points)>=2:
                values=np.asarray(points);distances=np.linalg.norm(values[:,None]-values[None,:],axis=2)
                i,j=np.unravel_index(int(np.argmax(distances)),distances.shape)
                if distances[i,j]>1e-10:cuts.append((values[i],values[j]))
        segments=np.asarray(cuts)
        if z<fit.get('convexHullBelowZ',-math.inf):
            # One skirt surrounds both legs. Its support bridges the gap using
            # their actual convex cross-section, rather than widening an oval
            # until the diagonal thigh surfaces fit inside it.
            points=sorted(set(map(tuple,segments.reshape(-1,2))))
            cross=lambda a,b,c:(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
            lower=[];upper=[]
            for point in points:
                while len(lower)>1 and cross(lower[-2],lower[-1],point)<=0:lower.pop()
                lower.append(point)
            for point in reversed(points):
                while len(upper)>1 and cross(upper[-2],upper[-1],point)<=0:upper.pop()
                upper.append(point)
            hull=np.asarray(lower[:-1]+upper[:-1]);segments=np.stack((hull,np.roll(hull,-1,axis=0)),axis=1)
        p=segments[:,0]-[0,cy];edge=segments[:,1]-segments[:,0]
        section=[]
        for direction in directions:
            det=direction[0]*edge[:,1]-direction[1]*edge[:,0]
            good=abs(det)>1e-12
            t=np.divide(p[:,0]*edge[:,1]-p[:,1]*edge[:,0],det,out=np.zeros(len(det)),where=good)
            u=np.divide(p[:,0]*direction[1]-p[:,1]*direction[0],det,out=np.zeros(len(det)),where=good)
            good&=(t>0)&(u>=-1e-8)&(u<=1+1e-8)
            section.append(float(t[good].max()) if good.any() else np.nan)
        section=np.asarray(section);valid=np.isfinite(section)
        assert valid.all(),('Body waist section is incomplete',z,np.flatnonzero(~valid).tolist())
        original=section.copy();raw_radii.append(original)
        for _ in range(fit['angularSmoothPasses']):section=np.maximum(original,(np.roll(section,1)+2*section+np.roll(section,-1))/4)
        radii.append(section)
    radii=np.asarray(radii)
    if fit.get('lowerDrape',{}).get('verticalHangBelowZ') is not None:
        end=int(np.searchsorted(zs,fit['lowerDrape']['verticalHangBelowZ'],side='right'))
        # Free cloth hangs from the broadest hip/buttock section instead of
        # reproducing the leg or buttock indentation on the way to its hem.
        radii[:end]=np.maximum.accumulate(radii[:end][::-1],axis=0)[::-1]
    SKIRT_BODY_FIT={'z':zs,'radii':radii,'rawRadii':np.asarray(raw_radii),'columns':len(angles)}
    initialize_belt_surface(cfg)
    if cfg['clothBinding'].get('mode')=='source_surface':
        from mathutils.bvhtree import BVHTree
        parts=[row for row in BODY['meshes'] if row['name'] in cfg['clothBinding']['sourceParts']]
        names=sorted({name for row in parts for name in row['weights']})
        vertices=[];faces=[];weight_rows=[]
        for row in parts:
            v=np.asarray(row['vertices']);offset=len(vertices);vertices.extend(v);faces.extend(np.asarray(row['faces'])+offset)
            weights=np.zeros((len(v),len(names)))
            for name,entries in row['weights'].items():
                for index,value in entries:weights[index,names.index(name)]=value
            weight_rows.extend(weights)
        vertices=np.asarray(vertices);faces=np.asarray(faces)
        SKIRT_SKIN_SOURCE={'vertices':vertices,'faces':faces,'weights':np.asarray(weight_rows),'names':names,
            'tree':BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True),'reference':'BODY'}
        if cfg['clothBinding'].get('drapeField'):
            SKIRT_SKIN_SOURCE['halves']={}
            for side in (-1,1):
                half_faces=faces[vertices[faces][:,:,0].mean(1)*side>=0]
                SKIRT_SKIN_SOURCE['halves'][side]={'vertices':vertices,'faces':half_faces,'weights':np.asarray(weight_rows),'names':names,
                    'tree':BVHTree.FromPolygons(vertices.tolist(),half_faces.tolist(),all_triangles=True),'reference':'BODY half'}
    REPORT['skirtBodyFit']={'sourceParts':fit['sourceParts'],'sections':len(zs),'angles':len(angles),
        'minimumSourceRadiusNative':float(np.min(radii)),'maximumSourceRadiusNative':float(np.max(radii)),
        'sourceBodyModified':False,'method':('Actual skin triangle sections, lower two-leg convex support and vertical hanging envelope' if fit.get('lowerDrape') else
            'Actual horizontal source triangle sections with conservative angular smoothing')}


def belt_surface_design(theta,z,state):
    """Low-frequency periodic leather chart, smooth through the rear seam."""
    theta=np.asarray(theta,dtype=float);u=(np.asarray(z,dtype=float)-state['zCenter'])/state['zScale']
    angular=[np.ones_like(theta)]
    for k in range(1,state['angularHarmonics']+1):angular.extend((np.sin(k*theta),np.cos(k*theta)))
    return np.column_stack([u**degree*value for degree in range(state['heightDegree']+1) for value in angular])


def initialize_belt_surface(cfg):
    """Form firm leather over measured BODY, without copying scan creases."""
    global BELT_SURFACE
    BELT_SURFACE=None
    fit=cfg.get('bodyFittedWaist',{});setting=fit.get('beltSurface')
    if not setting:return
    source=SKIRT_BODY_FIT;columns=source['columns'];angles=np.arange(columns)/columns*math.tau
    source_z=source['z'];source_radius=source['rawRadii']
    def body_values(theta,zs):
        phase=(theta%math.tau)/math.tau*columns;column=int(phase);weight=phase-column
        radius=source_radius[:,column%columns]*(1-weight)+source_radius[:,(column+1)%columns]*weight
        return np.interp(zs,source_z,radius)
    rows=[]
    for angle in angles:
        zz=np.asarray([skirt_waist_height(z,angle,cfg) for z in np.linspace(*cfg['beltZ'],setting['heightSamples'])])
        rows.extend(zip(np.full(len(zz),angle),zz,body_values(angle,zz)))
    rows=np.asarray(rows)
    state={'heightDegree':setting['heightDegree'],'angularHarmonics':setting['angularHarmonics'],
           'zCenter':float((rows[:,1].min()+rows[:,1].max())*.5),
           'zScale':float((rows[:,1].max()-rows[:,1].min())*.5),
           'zRange':[float(rows[:,1].min()),float(rows[:,1].max())]}
    design=belt_surface_design(rows[:,0],rows[:,1],state)
    state['coefficients']=np.linalg.lstsq(design,rows[:,2],rcond=None)[0]
    checks=[]
    # Validate both source-ray resolution and the actual belt chart,
    # including half/third angular positions used by its triangulation.
    belt_angles=(np.arange(cfg['columns']*6)/(cfg['columns']*6)*math.tau+math.radians(cfg.get('clothAngularOffsetDegrees',0.)))%math.tau
    validation_angles=np.unique(np.concatenate((np.arange(columns*setting['validationAngularSubdivisions'])/(columns*setting['validationAngularSubdivisions'])*math.tau,belt_angles)))
    for angle in validation_angles:
        lo=skirt_waist_height(cfg['beltZ'][0],angle,cfg);hi=skirt_waist_height(cfg['beltZ'][1],angle,cfg)
        zz=np.unique(np.concatenate(([lo,hi],source_z[(source_z>lo)&(source_z<hi)])))
        checks.extend(zip(np.full(len(zz),angle),zz,body_values(angle,zz)))
    checks=np.asarray(checks);errors=belt_surface_design(checks[:,0],checks[:,1],state)@state['coefficients']-checks[:,2]
    nominal=fit['clearanceNative']+cfg['beltExtra']-cfg['beltConstruction']['strapThicknessNative']
    minimum,maximum=setting['innerGapRangeNative']
    lower=minimum-nominal-float(errors.min());upper=maximum-nominal-float(errors.max())
    assert lower<=upper,('Smooth belt cannot retain its declared BODY gap',float(errors.min()),float(errors.max()),minimum,maximum)
    state['outwardShiftNative']=(lower+upper)*.5;BELT_SURFACE=state
    gaps=errors+state['outwardShiftNative']+nominal
    REPORT['beltBodyFit']={'method':'Smooth periodic Fourier/angular and low-degree height fit to actual BODY sections; measured critical-height gap constraints',
        'heightDegree':state['heightDegree'],'angularHarmonics':state['angularHarmonics'],'validationSamples':len(checks),
        'minimumMeasuredInnerGapNative':float(gaps.min()),'maximumMeasuredInnerGapNative':float(gaps.max()),
        'fitSourceRmsNative':float(np.sqrt(np.mean(errors**2))),'zRangeNative':state['zRange'],
        'gapScope':'Base inner-band radial fit before local leather relief; actual inner/outer geometry and cloth ordering are checked independently',
        'localFrontConcavity':setting.get('frontConcavity'),
        'sourceBodyModified':False,'otherSkirtSurfacesModifiedByBeltFit':False}


def belt_fit_radius(z,theta,cfg):
    """Smooth BODY radius INCLUDING normal skirt clearance, before belt extra."""
    assert BELT_SURFACE is not None
    value=belt_surface_design([theta],[z],BELT_SURFACE)[0]@BELT_SURFACE['coefficients']
    relief=cfg['bodyFittedWaist']['beltSurface'].get('frontConcavity')
    if relief:
        angle=abs(math.atan2(math.sin(theta),math.cos(theta)))
        u=max(0.,1-angle/math.radians(relief['halfAngleDegrees']));u=u*u*(3-2*u)
        lo,mid,hi=relief['z'];v=float(np.clip((z-lo)/(mid-lo) if z<=mid else (hi-z)/(hi-mid),0,1));v=v*v*(3-2*v)
        value-=relief['insetNative']*u*v
    return float(value+BELT_SURFACE['outwardShiftNative']+cfg['bodyFittedWaist']['clearanceNative'])


def skirt_radius(z, theta, extra=0):
    t=(armor_art('skirt','z',[63,87])[1]-z)/armor_art('skirt','depthSpan',24)
    base=armor_art('skirt','baseRadii',[9.8,7.])
    growth=armor_art('skirt','radiusGrowth',[5.8,3.9])
    clearance=armor_art('skirt','clothClearance',0)
    rate=armor_art('skirt','taperRate',8)
    rx=base[0]+growth[0]*max(0,t)+clearance
    ry=base[1]+growth[1]*max(0,t)+armor_art('skirt','depthBulge',1.8)*(1-math.exp(-rate*max(0,t)))+clearance
    # Smooth envelope checked against the actual hip/leg bounds. Per-vertex
    # cross-section maxima introduced discontinuities into the metal plates.
    center_y=armor_art('skirt','centerY',3.)*math.exp(-rate*max(0,t))
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['skirt'].get('bodyFittedWaist') and SKIRT_BODY_FIT is not None:
        cfg=ARMOR_PROFILE['geometry']['skirt'];fit=cfg['bodyFittedWaist']
        index=(theta%math.tau)/math.tau*SKIRT_BODY_FIT['columns'];i=int(index);f=index-i
        values=SKIRT_BODY_FIT['radii'][:,i%SKIRT_BODY_FIT['columns']]*(1-f)+SKIRT_BODY_FIT['radii'][:,(i+1)%SKIRT_BODY_FIT['columns']]*f
        actual=float(np.interp(z,SKIRT_BODY_FIT['z'],values))
        if fit.get('rawWaistBlendZ'):
            raw=SKIRT_BODY_FIT['rawRadii'][:,i%SKIRT_BODY_FIT['columns']]*(1-f)+SKIRT_BODY_FIT['rawRadii'][:,(i+1)%SKIRT_BODY_FIT['columns']]*f
            lo,hi=fit['rawWaistBlendZ'];w=float(np.clip((z-lo)/(hi-lo),0,1));w=w*w*(3-2*w)
            actual=actual*(1-w)+float(np.interp(z,SKIRT_BODY_FIT['z'],raw))*w
        lo,hi=fit['blendZ'];u=float(np.clip((z-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
        free=1/math.sqrt((math.sin(theta)/rx)**2+(math.cos(theta)/ry)**2)
        radius=free*(1-u)+(actual+fit['clearanceNative'])*u+extra
        if fit.get('lowerDrape'):
            drape=fit['lowerDrape'];lo,hi=drape['fadeZ'];v=float(np.clip((hi-z)/(hi-lo),0,1));v=v*v*(3-2*v)
            ease=drape['clearanceNative']+drape['hemEaseNative']*max(0.,min(1.,t))
            radius=actual+fit['clearanceNative']+ease*v+extra
        return np.array([radius*math.sin(theta),center_y+radius*math.cos(theta),z])
    ripple=armor_art('skirt','rippleAmplitude',.18)*max(0,t)*math.cos(armor_art('skirt','rippleFrequency',12)*theta) if not extra else 0
    return np.array([(rx + extra + ripple) * math.sin(theta),
                     center_y + (ry + extra + ripple) * math.cos(theta), z])


def skin_armor_cloth(obj):
    """Bounded rest-space cloth field; no body changes or pose-specific warps."""
    cfg=ARMOR_PROFILE['geometry']['skirt']['clothBinding']
    if cfg.get('mode')=='source_surface' and not obj.name.startswith('Hip '):
        return skin_skirt_from_source(obj)
    obj.vertex_groups.clear()
    groups={name:obj.vertex_groups.new(name=name) for name in ('Bip01 Pelvis','Bip01 L Thigh','Bip01 R Thigh')}
    smooth=lambda value:(lambda t:t*t*(3-2*t))(max(0.,min(1.,value)))
    for vertex in obj.data.vertices:
        x,y,z=vertex.co/S
        depth=smooth((cfg['waistAnchorZ']-z)/(cfg['waistAnchorZ']-cfg.get('thighFollowZ',cfg['hemZ'])))
        front=smooth((y-cfg['frontYSpan'][0])/(cfg['frontYSpan'][1]-cfg['frontYSpan'][0]))
        if 'backThighFollowZ' in cfg:
            back_depth=smooth((cfg['waistAnchorZ']-z)/(cfg['waistAnchorZ']-cfg['backThighFollowZ']))
            thigh=back_depth*cfg['backFactor']*(1-front)+depth*cfg['frontFactor']*front
        else:thigh=depth*(cfg['backFactor']*(1-front)+cfg['frontFactor']*front)
        right=smooth((x+cfg['centerBlendWidth'])/(2*cfg['centerBlendWidth']))
        weights={'Bip01 Pelvis':1-thigh,'Bip01 L Thigh':thigh*(1-right),'Bip01 R Thigh':thigh*right}
        assert abs(sum(weights.values())-1)<1e-9 and min(weights.values())>=0
        for name,weight in weights.items():
            if weight>0:groups[name].add([vertex.index],weight,'REPLACE')
    obj['armorBinding']='Bounded analytic Pelvis/Thigh rest field; no pose-fitted constraints'


def skin_skirt_from_source(obj):
    """Transfer the existing complete source field, shared by every cloth layer."""
    source=SKIRT_LINING_SKIN if obj.name.startswith('Skirt /') and obj.name!='Skirt / continuous opaque cloth' and SKIRT_LINING_SKIN else SKIRT_SKIN_SOURCE
    assert source is not None,('Missing actual garment skin source',obj.name)
    obj.vertex_groups.clear();groups=[obj.vertex_groups.new(name=name) for name in source['names']]
    mapped=json.loads(obj['sourceClothVertexMap']) if 'sourceClothVertexMap' in obj else None
    if mapped is not None:
        assert source is SKIRT_LINING_SKIN and len(mapped)==len(obj.data.vertices)
    for vertex in obj.data.vertices:
        weights=(source['weights'][mapped[vertex.index]] if mapped is not None else
                 skirt_source_weights_at(np.asarray(vertex.co)/S,source))
        for group,value in zip(groups,weights):
            if value>0:group.add([vertex.index],float(value),'REPLACE')
    obj['sourceClothBinding']=('Exact actual lining vertex/full original weights' if mapped is not None else
                               'Nearest actual source garment-region triangle/full original weights')
    obj['sourceClothReference']=source['reference']
    obj['armorBinding']=('Full source-derived field with declared drape regularization; outer layers inherit the actual lining field' if ARMOR_PROFILE['geometry']['skirt']['clothBinding'].get('drapeField') else 'Complete original source field; outer layers inherit the actual lining field')


def skirt_source_weights_at(position,source):
    point,normal,index,distance=source['tree'].find_nearest(Vector(position))
    assert point is not None,'Garment skin query missed'
    binding=ARMOR_PROFILE['geometry']['skirt']['clothBinding'];radius=binding.get('sourceSmoothingNative',0.)
    if radius and source['reference'].startswith('BODY'):
        hits=source['tree'].find_nearest_range(Vector(position),distance+radius)
        indices=np.asarray([hit[2] for hit in hits]);points=np.asarray([hit[0][:] for hit in hits]);distances=np.asarray([hit[3] for hit in hits])
        kernel=np.maximum(0.,1-(distances-distance)/radius)**binding['sourceSmoothingPower']
    else:
        indices=np.asarray([index]);points=np.asarray([point[:]]);kernel=np.ones(1)
    triangles=source['vertices'][source['faces'][indices]];a=triangles[:,1]-triangles[:,0];b=triangles[:,2]-triangles[:,0];p=points-triangles[:,0]
    dot=lambda x,y:np.einsum('ij,ij->i',x,y)
    aa,ab,bb,pa,pb=dot(a,a),dot(a,b),dot(b,b),dot(p,a),dot(p,b);det=aa*bb-ab*ab
    valid=det>1e-14;assert valid.any();det=det[valid];aa,ab,bb,pa,pb=[x[valid] for x in (aa,ab,bb,pa,pb)]
    u=(bb*pa-ab*pb)/det;v=(aa*pb-ab*pa)/det;bary=np.maximum(0.,np.column_stack((1-u-v,u,v)));bary/=bary.sum(1)[:,None]
    values=np.einsum('ij,ijk->ik',bary,source['weights'][source['faces'][indices[valid]]])
    kernel=kernel[valid];weights=(values*kernel[:,None]).sum(0)/kernel.sum();weights/=weights.sum()
    cfg=ARMOR_PROFILE['geometry']['skirt']['clothBinding'].get('drapeField')
    if cfg and 'halves' in source:
        x,y,z=position;lo,hi=cfg['fadeZ'];depth=float(np.clip((hi-z)/(hi-lo),0,1));depth=depth*depth*(3-2*depth)
        half=cfg['midlineHalfWidthNative'];right=float(np.clip((x+half)/(2*half),0,1));right=right*right*(3-2*right)
        if depth>0 and abs(x)<half:
            left_values=skirt_source_weights_at(position,source['halves'][-1]);right_values=skirt_source_weights_at(position,source['halves'][1])
            smooth=left_values*(1-right)+right_values*right
            weights=weights*(1-depth)+smooth*depth
        cy=ARMOR_PROFILE['geometry']['skirt']['centerY']*math.exp(-ARMOR_PROFILE['geometry']['skirt']['taperRate']*max(0.,(ARMOR_PROFILE['geometry']['skirt']['z'][1]-z)/ARMOR_PROFILE['geometry']['skirt']['depthSpan']))
        radial=math.hypot(x,y-cy);cosine=(y-cy)/radial if radial>0 else 0.
        lo,hi=cfg['frontCosRange'];front=float(np.clip((cosine-lo)/(hi-lo),0,1));front=front*front*(3-2*front)
        thigh=[i for i,name in enumerate(source['names']) if ' Thigh' in name]
        current=float(weights[thigh].sum());minimum=cfg['minimumFrontThighWeight']*depth*front
        if current<minimum:
            for i in range(len(weights)):
                weights[i]=0. if i in thigh else weights[i]*(1-minimum)/(1-current)
            weights[source['names'].index('Bip01 L Thigh')]=minimum*(1-right)
            weights[source['names'].index('Bip01 R Thigh')]=minimum*right
        current=float(weights[thigh].sum());maximum=1-(1-cfg['maximumFrontThighWeight'])*depth*front
        if current>maximum:
            remaining=1-current
            if remaining>1e-8:waist=weights.copy()
            else:
                reference=np.asarray(position,dtype=float).copy();reference[2]=cfg['waistReferenceZ']
                waist=skirt_source_weights_at(reference,source)
            waist[thigh]=0;waist/=waist.sum()
            for i in range(len(weights)):
                weights[i]=weights[i]*maximum/current if i in thigh else waist[i]*(1-maximum)
    return weights/weights.sum()


def fitted_gloves():
    """Separate full-finger shells; a radial wrist field avoids cap-normal spikes."""
    cfg=ARMOR_PROFILE['geometry']['forearms']
    clearance=cfg['gloveShellClearance']
    for row in BODY['meshes']:
        if not any(token in row['name'].lower() for token in (' hand',' wrist')):continue
        vertices=np.asarray(row['vertices'],dtype=float)
        normals=np.asarray(row['normals']);normals=normals/np.linalg.norm(normals,axis=1)[:,None]
        direction=normals
        if 'gloveRadialBlendX' in cfg:
            blend0,blend1=cfg['gloveRadialBlendX']
            x=abs(vertices[:,0]);t=(x-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
            cy=cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t
            cz=cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t
            radial=np.column_stack((np.zeros(len(x)),vertices[:,1]-cy,vertices[:,2]-cz))
            radial/=np.maximum(np.linalg.norm(radial,axis=1)[:,None],1e-12)
            u=np.clip((x-blend0)/(blend1-blend0),0,1);normal_weight=u*u*(3-2*u)
            direction=radial*(1-normal_weight[:,None])+normals*normal_weight[:,None]
            direction/=np.maximum(np.linalg.norm(direction,axis=1)[:,None],1e-12)
        obj=mesh('Glove / fitted '+row['name'],vertices+direction*clearance,row['faces'],'Leather')
        obj.data.normals_split_custom_set_from_vertices(row['normals'])
        for name,values in row['weights'].items():
            group=obj.vertex_groups.new(name=name)
            for index,weight in values:group.add([index],weight,'REPLACE')
        modifier=obj.modifiers.new('Original hand and wrist skin weights','ARMATURE');modifier.object=RIG
        obj['armorBinding']=('Source hand/wrist weights; radial wrist to source-normal finger shell' if 'gloveRadialBlendX' in cfg else 'Source hand/wrist weights, own outward glove shell only')
        obj['sourceBodyPart']=row['name']
        source=next(part for part in collection('Body reference').objects if part.name.endswith(' / '+row['name']))
        source.hide_render=True;source.hide_set(True)


def skirt_and_belt():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['skirt'].get('conceptFit',False):
        return concept_skirt_and_belt()
    angles=np.linspace(0,math.tau,armor_art('skirt','columns',96),endpoint=False)
    rows=[[skirt_radius(z,a) for a in angles] for z in np.linspace(*armor_art('skirt','z',[63,87]),armor_art('skirt','rows',12))]
    cloth=grid('Skirt / continuous opaque cloth',rows,'Skirt cloth','Bip01 Pelvis',closed=True)
    if ARMOR_PROFILE is not None:skin_armor_cloth(cloth)
    # Belt and modest apron panels, not a rigid full metal pelvis.
    belt=[[skirt_radius(z,a,armor_art('skirt','beltExtra',.30)) for a in angles] for z in armor_art('skirt','beltZ',[85.1,87.2])]
    grid('Belt / leather', belt, 'Leather', 'Bip01 Pelvis', closed=True)
    buckle=skirt_radius(armor_art('skirt','buckleZ',86.),0,armor_art('skirt','buckleExtra',.7))
    br=armor_art('skirt','buckleRadii',[1.2,1.1])
    cord('Belt / ring buckle',[buckle+[br[0]*math.cos(a),0,br[1]*math.sin(a)]
          for a in np.linspace(0,math.tau,armor_art('skirt','buckleSamples',36),endpoint=False)],
         armor_art('skirt','buckleCordRadius',.19),bone='Bip01 Pelvis',cyclic=True)
    for angle in (0, math.pi):
        arc=armor_art('skirt','apronArcHalfWidth',.24)
        levels=armor_art('skirt','apronZ',[62.,67,75,85.])
        rows=[[skirt_radius(z+(armor_art('skirt','apronPointLift',0)*abs((a-angle)/arc) if z==levels[0] else 0),a,armor_art('skirt','apronExtra',.22))
               for a in np.linspace(angle-arc,angle+arc,armor_art('skirt','apronColumns',9))] for z in levels]
        apron=grid('Skirt / apron '+str(angle),rows,'Skirt cloth','Bip01 Pelvis')
        if ARMOR_PROFILE is not None:skin_armor_cloth(apron)
    for side in (-1, 1):
        for tier in range(armor_art('skirt','tassetTiers',3)):
            center=side*math.pi/2-side*armor_art('skirt','tassetSideSweep',.12)
            arc=armor_art('skirt','tassetArcHalfWidth',.65)
            angles=np.linspace(center-arc,center+arc,armor_art('skirt','tassetColumns',18))
            rows = []
            for t in np.linspace(0,1,armor_art('skirt','tassetRows',8)):
                row = []
                for i, a in enumerate(angles):
                    lobe = math.sin(math.pi * i / (len(angles) - 1))
                    step=armor_art('skirt','tassetTierStep',5.6)
                    top=armor_art('skirt','tassetTop',84.)-tier*step
                    bottom=armor_art('skirt','tassetBottom',79.5)-tier*step-lobe*armor_art('skirt','tassetLobeDrop',4.)
                    row.append(skirt_radius(top*(1-t)+bottom*t,a,armor_art('skirt','tassetExtra',1.2)-tier*armor_art('skirt','tassetExtraStep',.30)))
                rows.append(row)
            rows = np.array(rows)
            grid(f'Hip {side} / tasset {tier}', rows, 'Metal', 'Bip01 Pelvis', metal=True)
            edge_rows(f'Hip {side} / edge {tier}', rows, 'Bip01 Pelvis')


def forearms():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['forearms'].get('conceptFit',False):
        return concept_forearms()
    triangles = source_triangles(('forearm', 'wrist', 'upper arm'))
    for side, bone in ((-1, 'Bip01 L Forearm'), (1, 'Bip01 R Forearm')):
        def fit(x, theta, clearance):
            ax=armor_art('forearms','axisX',[29.65,46.553]);ay=armor_art('forearms','axisY',[.155,.724]);az=armor_art('forearms','axisZ',[111.169,110.280])
            t=(x-ax[0])/(ax[1]-ax[0])
            origin=np.array([side*x,ay[0]*(1-t)+ay[1]*t,az[0]*(1-t)+az[1]*t])
            direction = np.array([0, math.sin(theta), math.cos(theta)])
            return origin + direction * (ray(triangles, origin, direction) + clearance)
        rows=[[fit(x,a,armor_art('forearms','cuffClearance',.18)) for a in np.linspace(0,math.tau,armor_art('forearms','cuffColumns',44),endpoint=False)]
              for x in np.linspace(*armor_art('forearms','cuffX',[31.,46.]),armor_art('forearms','cuffRows',14))]
        grid('Glove / forearm cuff '+str(side),rows,'Leather',bone,closed=True,flip=ARMOR_PROFILE is not None and side<0)
        for tier in range(armor_art('forearms','plateTiers',3)):
            rows = []
            for t in np.linspace(0,1,armor_art('forearms','plateRows',7)):
                row = []
                for a in np.radians(np.linspace(*armor_art('forearms','plateArcDegrees',[-100,100]),armor_art('forearms','plateColumns',20))):
                    low=armor_art('forearms','plateStartX',30.2)+tier*armor_art('forearms','plateTierStep',5.2)-armor_art('forearms','plateVDepth',.65)*math.cos(a)
                    high=min(armor_art('forearms','plateEndX',46.),low+armor_art('forearms','plateLength',6.4))
                    row.append(fit(low*(1-t)+high*t,a,armor_art('forearms','plateClearance',.65)+tier*armor_art('forearms','plateClearanceStep',.08)))
                rows.append(row)
            rows = np.array(rows)
            grid(f'Forearm {side} / plate {tier}',rows,'Metal',bone,metal=True,flip=ARMOR_PROFILE is not None and side<0)
            edge_rows(f'Forearm {side} / rim {tier}', rows, bone)


def boots_and_greaves():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['boots'].get('conceptFit',False):
        return concept_boots_and_greaves()
    legs = source_triangles(('knee', 'ankle'))
    for side, calf, foot in ((-1, 'Bip01 L Calf', 'Bip01 L Foot'), (1, 'Bip01 R Calf', 'Bip01 R Foot')):
        def fit(z, theta, clearance):
            az=armor_art('boots','axisZ',[6.486,43.509]);ax=armor_art('boots','axisAbsX',[10.978,8.661]);ay=armor_art('boots','axisY',[.404,2.175])
            t=(z-az[0])/(az[1]-az[0])
            origin=np.array([side*(ax[0]*(1-t)+ax[1]*t),ay[0]*(1-t)+ay[1]*t,z])
            direction = np.array([math.sin(theta), math.cos(theta), 0])
            return origin + direction * (ray(legs, origin, direction) + clearance)
        rows=[[fit(z,a,armor_art('boots','shaftClearance',.28)) for a in np.linspace(0,math.tau,armor_art('boots','shaftColumns',56),endpoint=False)]
              for z in np.linspace(*armor_art('boots','shaftZ',[9,39]),armor_art('boots','shaftRows',16))]
        grid('Boot / leather shaft ' + str(side), rows, 'Leather', calf, closed=True)
        # Convex boot last wraps the actual Robert foot, merging toe silhouettes.
        vertices = np.concatenate([np.asarray(m['vertices']) for m in BODY['meshes'] if 'foot' in m['name'].lower()])
        vertices = vertices[vertices[:, 0] * side > 0]
        center = vertices.mean(0)
        expanded=center+(vertices-center)*np.array(armor_art('boots','footExpand',[1.07,1.045,1.04]))
        expanded[:,2]=np.maximum(expanded[:,2],armor_art('boots','footFloorZ',-.45))
        obj = mesh('Boot / plain leather foot ' + str(side), expanded, [], 'Leather', bone=foot)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        hull = bmesh.ops.convex_hull(bm, input=list(bm.verts))
        unused = set(hull.get('geom_unused', []) + hull.get('geom_interior', []))
        bmesh.ops.delete(bm, geom=[v for v in unused if isinstance(v, bmesh.types.BMVert)], context='VERTS')
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(obj.data)
        bm.free()
        if ARMOR_PROFILE is not None:
            # Keep the exact fitted hull and bounds; only its display normals
            # should be smooth rather than inheriting new bmesh flat flags.
            for polygon in obj.data.polygons:polygon.use_smooth=True
        for tier in range(armor_art('boots','plateTiers',3)):
            rows = []
            for t in np.linspace(0,1,armor_art('boots','plateRows',8)):
                row = []
                for a in np.radians(np.linspace(*armor_art('boots','plateArcDegrees',[-82,82]),armor_art('boots','plateColumns',23))):
                    low=armor_art('boots','plateStartZ',12.1)+tier*armor_art('boots','plateTierStep',8.)
                    high=min(armor_art('boots','plateTopZ',39.),low+armor_art('boots','plateLength',10.))-armor_art('boots','plateVDepth',1.)*math.cos(a)
                    row.append(fit(low*(1-t)+high*t,a,armor_art('boots','plateClearance',.72)+tier*armor_art('boots','plateClearanceStep',.08)))
                rows.append(row)
            rows = np.array(rows)
            grid(f'Shin {side} / plate {tier}', rows, 'Metal', calf, metal=True)
            edge_rows(f'Shin {side} / rim {tier}', rows, calf)
        for z in armor_art('boots','strapZ',[19,34]):
            width=armor_art('boots','strapHalfWidth',.45)
            rows=[[fit(h,a,armor_art('boots','strapClearance',.48)) for a in np.linspace(0,math.tau,armor_art('boots','strapColumns',48),endpoint=False)] for h in (z-width,z+width)]
            grid(f'Boot {side} / strap {z}', rows, 'Leather', calf, closed=True)


def helmet_concept_tube(name, controls, radii, mat, columns, samples, depth_factor=1., hair_detail=None, hair_drape=None):
    """Closed authored lock/horn; spline smoothing changes no source body data."""
    controls=np.asarray(controls,dtype=float)
    radii=np.asarray(radii,dtype=float)
    path=[];sizes=[]
    for segment in range(len(controls)-1):
        p0=controls[max(0,segment-1)];p1=controls[segment]
        p2=controls[segment+1];p3=controls[min(len(controls)-1,segment+2)]
        for t in np.linspace(0.,1.,samples,endpoint=False):
            path.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t))
            sizes.append(radii[segment]*(1-t)+radii[segment+1]*t)
    path.append(controls[-1]);sizes.append(radii[-1])
    path=np.asarray(path);rows=[]
    for i,(point,size) in enumerate(zip(path,sizes)):
        tangent=path[min(i+1,len(path)-1)]-path[max(0,i-1)]
        tangent/=np.linalg.norm(tangent)
        axis=np.cross(tangent,np.array([0.,1.,0.]));axis/=np.linalg.norm(axis)
        depth=np.cross(tangent,axis)
        width,thickness=(size,size*depth_factor) if np.ndim(size)==0 else size
        row=[]
        for a in np.linspace(0,math.tau,columns,endpoint=False):
            groove=1.
            if hair_detail is not None:
                groove-=hair_detail['hairGrooveDepth']*(.5+.5*math.cos(
                    hair_detail['hairGrooves']*a+hair_detail['hairGrooveTwist']*i/(len(path)-1)))
            row.append(point+(axis*width*math.cos(a)+depth*thickness*math.sin(a))*groove)
        rows.append(row)
    points=np.asarray(rows)
    if hair_drape is not None:
        points,posterior=helmet_hair_drape_rows(points,hair_drape,path[[0,-1]])
        path[:,1]-=posterior
    vertices=points.reshape(-1,3).tolist();faces=[]
    for i in range(len(rows)-1):
        for j in range(columns):
            k=(j+1)%columns
            faces.append((i*columns+j,i*columns+k,(i+1)*columns+k,(i+1)*columns+j))
    vertices.extend((path[0].tolist(),path[-1].tolist()))
    first,last=len(vertices)-2,len(vertices)-1
    for j in range(columns):
        k=(j+1)%columns
        faces.append((first,k,j))
        faces.append((last,(len(rows)-1)*columns+j,(len(rows)-1)*columns+k))
    obj=mesh(name,vertices,faces,mat,bone='Bip01 Head')
    if hair_detail is not None:
        uv=obj.data.uv_layers.new(name='Own longitudinal hair strand UV')
        side_faces=(len(rows)-1)*columns
        for face in obj.data.polygons:
            if face.index<side_faces:
                ring,j=divmod(face.index,columns)
                coords=((j/columns,ring/(len(rows)-1)),((j+1)/columns,ring/(len(rows)-1)),
                        ((j+1)/columns,(ring+1)/(len(rows)-1)),(j/columns,(ring+1)/(len(rows)-1)))
            else:coords=[(.5,.5)]*len(face.loop_indices)
            for loop,coord in zip(face.loop_indices,coords):uv.data[loop].uv=coord
        obj['hairSurface']='Own tapered volumetric strand; UV-aligned longitudinal relief, not alpha cards or wire outline'
        if hair_drape is not None:obj['hairDrape']='Whole-ring posterior envelope against evaluated BODY and own armor; rest fitting only'
    return obj


def helmet_hair_drape_context(cfg):
    """Read evaluated body/armor only; exclude scalp/crown and hidden BODY parts."""
    from mathutils.bvhtree import BVHTree
    vertices=[];faces=[];names=[];objects=[]
    for group in ('Body reference','Armor'):
        for obj in collection(group).objects:
            if obj.type not in ('MESH','CURVE') or obj.hide_render:continue
            if obj.name.startswith(('Helmet','Hair')):continue
            if group=='Body reference' and any(obj.name.endswith(' / '+name) for name in cfg['hairDrapeHiddenBodyParts']):continue
            objects.append(obj)
    matrices={bone.name:bone.matrix.copy() for bone in RIG.pose.bones}
    head_rest=RIG.pose.bones['Bip01 Head'].matrix.copy()
    report_before=dict(REPORT);temporary=[]
    try:
        # Exactly the existing gallery pose owner and skin-evaluation route:
        # the source BODY arrays are never moved to accommodate the hair.
        for obj in collection('Body reference').objects:
            if obj.type!='MESH':continue
            modifier=obj.modifiers.new('Temporary hair drape pose sampling','ARMATURE')
            modifier.object=RIG;modifier.use_deform_preserve_volume=False
            temporary.append((obj,modifier))
        for pose in cfg['hairDrapeObstaclePoses']:
            apply_form_pose(pose);bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
            # The authored locks follow the same Head delta as the gallery
            # proxies. Bring every obstacle pose into that lock-rest space.
            head_delta=RIG.pose.bones['Bip01 Head'].matrix@head_rest.inverted()
            to_head_rest=head_delta.inverted()
            for obj in objects:
                evaluated=obj.evaluated_get(graph);data=bpy.data.meshes.new_from_object(evaluated)
                data.calc_loop_triangles()
                start=len(vertices);vertices.extend([to_head_rest@(evaluated.matrix_world@v.co)/S for v in data.vertices])
                faces.extend([tuple(start+i for i in tri.vertices) for tri in data.loop_triangles])
                names.append(obj.name);bpy.data.meshes.remove(data)
    finally:
        for obj,modifier in temporary:obj.modifiers.remove(modifier)
        def depth(bone):
            level=0
            while bone.parent is not None:bone=bone.parent;level+=1
            return level
        for bone in sorted(RIG.pose.bones,key=depth):bone.matrix=matrices[bone.name]
        bpy.context.view_layer.update()
        REPORT.clear();REPORT.update(report_before)
    assert vertices and faces,'Hair drape needs the existing evaluated body/armor'
    tree=BVHTree.FromPolygons(vertices,faces,all_triangles=True)
    return {'tree':tree,'cfg':cfg,'cache':{},'stats':{
        'scope':'Owned hanging hair fitted behind evaluated rest BODY/armor; head geometry, source BODY and bones unchanged',
        'obstacleObjects':names,'obstacleVertices':len(vertices),'obstaclePolygons':len(faces),
        'obstaclePoses':cfg['hairDrapeObstaclePoses'],'temporaryPoseStateRestored':True,
        'posteriorClearanceNative':cfg['hairDrapeClearanceNative'],
        'fittingMethod':'Keep full strand sections; posterior translation uses a smooth lengthwise upper envelope of node and triangle-interior requirements',
        'strandsChecked':0,'rowsMoved':0,'maximumPosteriorMoveNative':0.,'sampledNodeAndInteriorQueries':0}}


def helmet_hair_drape_rows(points,context,caps):
    """Move complete sections with a smooth envelope; never flatten a surface cut."""
    cfg=context['cfg'];tree=context['tree'];cache=context['cache'];stats=context['stats']
    points=np.asarray(points,dtype=float);row_count,col_count,_=points.shape
    need=np.zeros(row_count)
    def requirement(point):
        if point[2]>cfg['hairDrapeMaximumZNative']:return 0.
        stats['sampledNodeAndInteriorQueries']+=1
        key=(round(float(point[0]),cfg['hairDrapeCacheDigits']),round(float(point[2]),cfg['hairDrapeCacheDigits']))
        if key not in cache:
            origin=Vector((point[0],cfg['hairDrapeRayOriginYNative'],point[2]))
            location,normal,index,distance=tree.ray_cast(origin,Vector((0,1,0)),cfg['hairDrapeRayLimitNative'])
            cache[key]=None if location is None else float(location.y)
        back_y=cache[key]
        return 0. if back_y is None else max(0.,point[1]-back_y+cfg['hairDrapeClearanceNative'])
    for r in range(row_count):
        for point in points[r]:need[r]=max(need[r],requirement(point))
    for row,center in ((0,caps[0]),(row_count-1,caps[1])):
        need[row]=max(need[row],requirement(center))
        for c in range(col_count):
            a=points[row,c];b=points[row,(c+1)%col_count]
            need[row]=max(need[row],requirement((center+a+b)/3),
                          requirement((center+a)/2),requirement((center+b)/2))
    # Probe both possible quad diagonals and edge midpoints. Assign the whole
    # local requirement to BOTH adjacent rows, retaining the interior margin
    # after their linear tessellation, not just at authoring control points.
    for r in range(row_count-1):
        for c in range(col_count):
            n=(c+1)%col_count
            a,b,d,e=points[r,c],points[r,n],points[r+1,c],points[r+1,n]
            probes=((a+b+d)/3,(a+b+e)/3,(a+d+e)/3,(b+d+e)/3,
                    (a+b)/2,(a+d)/2,(b+e)/2,(d+e)/2,(a+e)/2,(b+d)/2)
            amount=max(requirement(point) for point in probes)
            need[r]=max(need[r],amount);need[r+1]=max(need[r+1],amount)
    centers=points.mean(axis=1)
    arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(centers,axis=0),axis=1))]
    # A maximum of overlapping smooth contact envelopes remains continuous,
    # and is an upper bound on every measured requirement. There is no hard
    # clipping plane or sudden strand-section collapse at an obstacle edge.
    separation=(arc[:,None]-arc[None,:])/cfg['hairDrapeSmoothSpanNative']
    posterior=np.max(need[None,:]*np.exp(-separation*separation),axis=1)
    points=points.copy();points[:,:,1]-=posterior[:,None]
    stats['strandsChecked']+=1
    stats['rowsMoved']+=int(np.count_nonzero(posterior>cfg['hairDrapeMovedToleranceNative']))
    stats['maximumPosteriorMoveNative']=max(stats['maximumPosteriorMoveNative'],float(posterior.max()))
    return points,posterior


def helmet_hair_materials(cfg):
    """Own strand-local tonal relief; no dependency texture or alpha transport."""
    for name in cfg['hairStrandMaterials']:
        mat=MATERIALS[name];nodes=mat.node_tree.nodes;links=mat.node_tree.links
        shader=nodes.get('Principled BSDF');roughness=ARMOR_PROFILE['materials'][name]['roughness']
        tex=nodes.new('ShaderNodeTexCoord');tex.name='Own hair strand UV'
        stretch=nodes.new('ShaderNodeVectorMath');stretch.operation='MULTIPLY'
        stretch.inputs[1].default_value=cfg['hairTextureStretch']
        links.new(tex.outputs['UV'],stretch.inputs[0])
        noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=cfg['hairTextureScale']
        noise.inputs['Detail'].default_value=cfg['hairTextureDetail']
        links.new(stretch.outputs[0],noise.inputs['Vector'])
        ramp=nodes.new('ShaderNodeValToRGB')
        for item,factor in zip(ramp.color_ramp.elements,cfg['hairRoughnessFactors']):
            value=roughness*factor;item.color=(value,value,value,1.)
        links.new(noise.outputs['Fac'],ramp.inputs[0]);links.new(ramp.outputs['Color'],shader.inputs['Roughness'])
        bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=cfg['hairBumpStrength']
        bump.inputs['Distance'].default_value=cfg['hairBumpDistanceNative']*S
        links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],shader.inputs['Normal'])
        if 'Anisotropic IOR Level' in shader.inputs:
            shader.inputs['Anisotropic IOR Level'].default_value=cfg['hairAnisotropy']


def helmet_hair_cluster(name, controls, radii, cfg, lock_index, hair_drape=None):
    """Split a broad flow into overlapping softly waved, unequal length locks."""
    controls=np.asarray(controls,dtype=float);radii=np.asarray(radii,dtype=float)
    path=[];sizes=[]
    for segment in range(len(controls)-1):
        p0=controls[max(0,segment-1)];p1=controls[segment]
        p2=controls[segment+1];p3=controls[min(len(controls)-1,segment+2)]
        for t in np.linspace(0,1,cfg['hairClusterPathSamples'],endpoint=False):
            path.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t))
            sizes.append(radii[segment]*(1-t)+radii[segment+1]*t)
    path.append(controls[-1]);sizes.append(radii[-1]);path=np.asarray(path);sizes=np.asarray(sizes)
    distance=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))];distance/=distance[-1]
    count=cfg['hairStrandsPerLock']
    for strand in range(count):
        lateral=np.linspace(-cfg['hairClusterSpread'],cfg['hairClusterSpread'],count)[strand]
        phase=cfg['hairPhaseStep']*(strand+lock_index*cfg['hairLockPhaseStep'])
        end=cfg['hairLengthFractions'][(strand+lock_index)%len(cfg['hairLengthFractions'])]
        locations=np.linspace(0,end,cfg['hairClusterControls']);strand_path=[];strand_sizes=[]
        for q in locations:
            p=np.array([np.interp(q,distance,path[:,j]) for j in range(3)])
            size=np.array([np.interp(q,distance,sizes[:,j]) for j in range(2)])
            lo=max(0,q-cfg['hairTangentSample']);hi=min(1,q+cfg['hairTangentSample'])
            tangent=np.array([np.interp(hi,distance,path[:,j])-np.interp(lo,distance,path[:,j]) for j in range(3)])
            tangent/=np.linalg.norm(tangent);axis=np.cross(tangent,[0,1,0]);axis/=np.linalg.norm(axis)
            depth=np.cross(tangent,axis)
            free=np.clip((q-cfg['hairWaveStart'])/(1-cfg['hairWaveStart']),0,1)
            free=free*free*(3-2*free);fade=math.sin(math.pi*q)*free
            wave=cfg['hairWaveAmplitudeNative']*math.sin(math.tau*cfg['hairWaveTurns']*q+lock_index*cfg['hairPhaseStep'])*fade
            wave+=cfg['hairFineWaveAmplitudeNative']*math.sin(math.tau*cfg['hairFineWaveTurns']*q+phase)*fade
            offset=axis*(lateral*size[0]+wave)
            offset+=depth*(cfg['hairDepthSpread']*math.cos(phase)*size[1]+cfg['hairDepthWaveAmplitudeNative']*math.sin(math.tau*q+phase)*fade)
            strand_path.append(p+offset)
            progress=q/end
            taper=min(1.,max(0.,(1-progress)/(1-cfg['hairTipTaperStart'])))**cfg['hairTipTaperPower']
            strand_sizes.append([max(cfg['hairTipRadii'][0],size[0]*cfg['hairStrandWidthFactor']*taper),
                                 max(cfg['hairTipRadii'][1],size[1]*cfg['hairStrandDepthFactor']*taper)])
        mat=cfg['hairStrandMaterials'][(strand*cfg['hairMaterialStride']+lock_index)%len(cfg['hairStrandMaterials'])]
        helmet_concept_tube(f'{name} / individual strand {strand}',strand_path,strand_sizes,mat,
                            cfg['hairColumns'],cfg['hairSamplesPerSpan'],hair_detail=cfg,hair_drape=hair_drape)


def helmet_concept():
    """Own crown and locks fit the evaluated head without deforming that head."""
    cfg=ARMOR_PROFILE['geometry']['helmet']
    center=np.asarray(cfg['crownCenter'],dtype=float)
    radii=np.asarray(cfg['crownRadii'],dtype=float)
    scalp=None;surface_cache={};head_fit=None
    if cfg.get('fitEvaluatedHead',False):
        from mathutils.bvhtree import BVHTree
        bpy.context.view_layer.update()
        head=bpy.data.objects.get(cfg['fitHeadObject'])
        assert head is not None,('Missing current helmet fit head',cfg['fitHeadObject'])
        evaluated=head.evaluated_get(bpy.context.evaluated_depsgraph_get())
        data=evaluated.to_mesh()
        vertices=np.asarray([evaluated.matrix_world@v.co for v in data.vertices])/S
        faces=[tuple(face.vertices) for face in data.polygons]
        scalp=BVHTree.FromPolygons(vertices.tolist(),faces,all_triangles=False)
        head_fit={'scope':'Evaluated rest-head radial crown fitting only; not native motion or complete attachment clearance',
                  'headObject':head.name,'evaluatedVertices':len(vertices),'evaluatedPolygons':len(faces),
                  'headCoordinatesSha256':hashlib.sha256(vertices.tobytes()).hexdigest(),
                  'radialClearanceNative':cfg['fitRadialClearance'],'headDeformed':False}
        evaluated.to_mesh_clear()
    def surface(angle,progress,offset=0.):
        limit=np.interp(abs(math.degrees(angle)),cfg['crownAnglesDegrees'],cfg['crownLimits'])
        phi=progress*limit
        direction=np.array([math.sin(phi)*math.sin(angle),math.sin(phi)*math.cos(angle),math.cos(phi)])
        if scalp is not None:
            key=(round(float(angle),10),round(float(progress),10))
            if key not in surface_cache:
                location,normal,index,distance=scalp.ray_cast(Vector(center),Vector(direction),cfg['fitRayLimit'])
                assert location is not None and distance>cfg['fitMinimumHit'],('Crown ray missed current head',angle,progress)
                surface_cache[key]=center+direction*(distance+cfg['fitRadialClearance'])
            return surface_cache[key]+direction*offset
        point=center+radii*direction+direction*offset
        point[2]+=cfg['crownApexLift']*max(0.,1-progress)**cfg['crownApexPower']
        return point
    angles=np.linspace(-math.pi,math.pi,cfg['crownColumns'],endpoint=False)
    rows=np.asarray([[surface(a,t) for a in angles]
                     for t in np.linspace(cfg['crownStart'],1.,cfg['crownRows'])])
    crown=grid('Helmet / continuous pointed open crown',rows,'Metal','Bip01 Head',closed=True,metal=True)
    crown.modifiers['Prototype plate thickness'].thickness=cfg['crownThickness']*S
    # Close the tiny polar opening with an explicit own cap, never a body edit.
    pole=surface(0.,0.)
    vertices=np.vstack((pole,rows[0]));faces=[]
    for i in range(len(angles)):
        face=(0,i+1,(i+1)%len(angles)+1)
        a,b,c=vertices[list(face)]
        if np.dot(np.cross(b-a,c-a),(a+b+c)/3-center)<0:face=tuple(reversed(face))
        faces.append(face)
    mesh('Helmet / pointed crown cap',vertices,faces,'Metal',bone='Bip01 Head')
    cord('Helmet / continuous brow and temple edge',rows[-1],cfg['browRimRadius'],bone='Bip01 Head',cyclic=True)

    def panel(name,outline,extra):
        # Tessellate in helmet coordinates before projection, so broad leaf
        # plates cannot become flat fans cutting through the fitted crown.
        uv=np.asarray(outline,dtype=float);uv[:,0]=np.radians(uv[:,0])
        midpoint=uv.mean(axis=0);vertices=[];faces=[];n=cfg['leafSubdivision']
        for k in range(len(uv)):
            triangle=(midpoint,uv[k],uv[(k+1)%len(uv)])
            index={}
            for i in range(n+1):
                for j in range(n+1-i):
                    point=triangle[0]*(1-(i+j)/n)+triangle[1]*(i/n)+triangle[2]*(j/n)
                    index[i,j]=len(vertices);vertices.append(surface(*point,extra))
            for i in range(n):
                for j in range(n-i):
                    faces.append((index[i,j],index[i+1,j],index[i,j+1]))
                    if j<n-i-1:faces.append((index[i+1,j],index[i+1,j+1],index[i,j+1]))
        vertices=np.asarray(vertices)
        for k,face in enumerate(faces):
            a,b,c=vertices[list(face)]
            if np.dot(np.cross(b-a,c-a),(a+b+c)/3-center)<0:faces[k]=tuple(reversed(face))
        obj=mesh(name,vertices,faces,'Metal',bone='Bip01 Head')
        solid=obj.modifiers.new('Own leaf thickness','SOLIDIFY');solid.thickness=cfg['leafThickness']*S
        solid.offset=0
        edge=[]
        for i in range(len(uv)):
            for t in np.linspace(0.,1.,cfg['leafEdgeSamples'],endpoint=False):
                point=uv[i]*(1-t)+uv[(i+1)%len(uv)]*t
                edge.append(surface(*point,extra+cfg['leafRimLift']))
        cord(name+' / silver contour',edge,cfg['leafRimRadius'],bone='Bip01 Head',cyclic=True)

    panel('Helmet / central gothic leaf',cfg['centralLeaf'],cfg['leafClearance'])
    for side in (-1,1):
        for i,outline in enumerate(cfg['sideLeaves']):
            panel(f'Helmet {side} / swept crown leaf {i}',
                  [[side*a,t] for a,t in outline],cfg['leafClearance']+(i+1)*cfg['leafLayerStep'])
        controls=np.asarray([[side*x,y,z] for x,y,z in cfg['hornPath']])
        if scalp is not None:
            anchor=surface(side*math.radians(cfg['hornRootAngleDegrees']),cfg['hornRootProgress'],cfg['hornRootOffset'])
            controls+=anchor-controls[0]
        helmet_concept_tube(f'Helmet {side} / curved tapered horn',controls,cfg['hornRadii'],'Metal',
                            cfg['hornColumns'],cfg['hornSamplesPerSpan'],cfg['hornDepthFactor'])
    for i,route in enumerate(cfg['crownRidges']):
        points=[]
        for k in range(len(route)-1):
            a=np.asarray(route[k]);b=np.asarray(route[k+1])
            for t in np.linspace(0,1,cfg['ridgeSamplesPerSpan'],endpoint=False):
                q=a*(1-t)+b*t
                points.append(surface(math.radians(q[0]),q[1],cfg['ridgeClearance']))
        points.append(surface(math.radians(route[-1][0]),route[-1][1],cfg['ridgeClearance']))
        cord(f'Helmet / silver crown rib {i}',points,cfg['ridgeRadius'],bone='Bip01 Head')
    # Separate closed locks taper naturally and sweep toward the shoulders,
    # leaving the lower central back opening visible. No simulated hair claim.
    if cfg.get('hairStrandClusters',False):helmet_hair_materials(cfg)
    hair_drape=helmet_hair_drape_context(cfg) if cfg.get('hairBodyDrape',False) else None
    for i,lock in enumerate(cfg['hairLocks']):
        controls=np.asarray(lock['path'],dtype=float)
        if hair_drape is not None and i in cfg['hairDrapeRestoreLockIndices']:
            start=cfg['hairDrapeRestoreControlStart'];full=cfg['hairDrapeRestoreControlFull']
            for j in range(start,len(controls)):
                blend=np.clip((j-start+1)/(full-start+1),0.,1.)
                blend=blend*blend*(3-2*blend)
                controls[j]-=np.asarray(cfg['hairDrapePlacementTranslationNative'])*blend
        if scalp is not None and cfg.get('fitHairRoots',False):
            delta=controls[0]-center;direction=delta/np.linalg.norm(delta)
            location,normal,index,distance=scalp.ray_cast(Vector(center),Vector(direction),cfg['fitRayLimit'])
            assert location is not None,('Hair root ray missed current head',i)
            root=center+direction*(distance+cfg['hairRootClearance'])
            correction=root-controls[0]
            for j in range(min(cfg['hairRootFitControls'],len(controls))):
                controls[j]+=correction*max(0.,1-j/cfg['hairRootFitControls'])
            # The wide scalp-end cross-section must begin underneath the
            # crown, rather than exposing a dark flat cap through its metal.
            # Lower free locks retain their authored shoulder/back route.
            for j in range(min(cfg['hairCoveredControls'],len(controls))):
                delta=controls[j]-center;direction=delta/np.linalg.norm(delta)
                angle=math.atan2(direction[0],direction[1]);phi=math.acos(np.clip(direction[2],-1,1))
                limit=np.interp(abs(math.degrees(angle)),cfg['crownAnglesDegrees'],cfg['crownLimits'])
                if phi>limit*cfg['hairCoveredLimitFactor']:continue
                location,normal,index,distance=scalp.ray_cast(Vector(center),Vector(direction),cfg['fitRayLimit'])
                assert location is not None,('Covered hair control missed current head',i,j)
                width=max(lock['radii'][j])
                controls[j]=center+direction*(distance-cfg['hairCoverInset']-width*cfg['hairCoverInsetRadiusFactor'])
        if cfg.get('hairStrandClusters',False):
            helmet_hair_cluster(f'Hair / sculpted shoulder lock {i}',controls,lock['radii'],cfg,i,hair_drape=hair_drape)
        else:
            helmet_concept_tube(f'Hair / sculpted shoulder lock {i}',controls,lock['radii'],'Leather',
                                cfg['hairColumns'],cfg['hairSamplesPerSpan'])
    if head_fit is not None:
        head_fit['distinctCrownRays']=len(surface_cache)
        head_fit['poleNative']=pole.tolist()
        REPORT['helmetHeadFit']=head_fit
    if hair_drape is not None:
        hair_drape['stats']['distinctPosteriorRays']=len(hair_drape['cache'])
        REPORT['hairDrapeFit']=hair_drape['stats']
    REPORT['helmet']='Own layered crown, curved horns and individually authored hair locks; facial foundation tracked separately'


def lower_lift_points(name, points, amount):
    """Offset applied decoration beyond the plate mid-surface/Solidify shell."""
    points=np.asarray(points,dtype=float);shape=points.shape;flat=points.reshape(-1,3)
    if name.startswith('Hip'):
        cfg=ARMOR_PROFILE['geometry']['skirt']
        t=np.maximum(0,(cfg['z'][1]-flat[:,2])/cfg['depthSpan'])
        cy=cfg['centerY']*np.exp(-cfg['taperRate']*t)
        radial=flat-np.column_stack((np.zeros(len(flat)),cy,flat[:,2]))
    elif name.startswith('Forearm'):
        cfg=ARMOR_PROFILE['geometry']['forearms']
        t=(abs(flat[:,0])-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
        cy=cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t;cz=cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t
        radial=flat-np.column_stack((flat[:,0],cy,cz))
    elif name.startswith('Shin'):
        cfg=ARMOR_PROFILE['geometry']['boots']
        t=(flat[:,2]-cfg['axisZ'][0])/(cfg['axisZ'][1]-cfg['axisZ'][0])
        cx=(cfg['axisAbsX'][0]*(1-t)+cfg['axisAbsX'][1]*t)*np.sign(flat[:,0])
        cy=cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t
        radial=flat-np.column_stack((cx,cy,flat[:,2]))
    else:raise ValueError(('Unknown lower-armor surface',name))
    radial/=np.maximum(np.linalg.norm(radial,axis=1)[:,None],1e-12)
    return (flat+radial*amount).reshape(shape)


def hip_leaf_normals(rows,name=None):
    """Actual authored surface normals for thin plate edges and engraving."""
    rows=np.asarray(rows,dtype=float)
    if name is not None and name.startswith('Hip ') and name.rsplit(' ',1)[-1].isdigit():
        detail=ARMOR_PROFILE['geometry']['skirt'].get('sculptedPlates')
        tier=int(name.rsplit(' ',1)[-1])
        if detail and detail['tiers'][tier].get('authoredChart'):
            from dark_seducer_plate_chart import load_authored_chart
            values,_=load_authored_chart(detail,tier);flat=values.reshape(-1,2)
            side=int(name.split()[1]);center=side*(math.pi/2-detail['tiers'][tier]['sideSweep'])
            def fair(coordinates):
                chart=np.zeros((len(coordinates),1,4));chart[:,0,0]=center+side*coordinates[:,0];chart[:,0,1]=coordinates[:,1]
                return hip_fair_body_rows(chart,detail,tier)[0][:,0]
            expected=fair(flat).reshape(rows.shape)
            error=float(np.max(np.abs(expected-rows)))
            assert error<=1e-9,'Analytic hip normals require the unchanged fair authoring surface'
            da,dz=1e-4,1e-3
            angular=np.array([da,0.]);height=np.array([0.,dz])
            tangent_a=(fair(flat+angular)-fair(flat-angular))/(2*da)
            tangent_z=(fair(flat+height)-fair(flat-height))/(2*dz)
            normals=np.cross(tangent_a,tangent_z)
            lengths=np.linalg.norm(normals,axis=1);assert np.isfinite(lengths).all() and np.all(lengths>1e-12)
            normals/=lengths[:,None]
            cfg=ARMOR_PROFILE['geometry']['skirt'];radial=rows.reshape(-1,3).copy()
            depth=np.maximum(0.,(cfg['z'][1]-radial[:,2])/cfg['depthSpan'])
            radial[:,1]-=cfg['centerY']*np.exp(-cfg['taperRate']*depth);radial[:,2]=0.
            normals*=np.where(np.sum(normals*radial,axis=1)>=0.,1.,-1.)[:,None]
            REPORT.setdefault('analyticFairPlateNormals',{})[name]={
                'maximumSurfaceCoordinateErrorNative':error,
                'angleDifferenceRadians':da,'heightDifferenceNative':dz,
                'method':'Differential of the existing analytic fair surface; no surface coordinates or shell settings changed'}
            return normals.reshape(rows.shape)
    along=np.gradient(rows,axis=0);across=np.gradient(rows,axis=1)
    normals=np.cross(along,across)
    normals/=np.maximum(np.linalg.norm(normals,axis=2,keepdims=True),1e-12)
    cfg=ARMOR_PROFILE['geometry']['skirt']
    depth=np.maximum(0.,(cfg['z'][1]-rows[:,:,2])/cfg['depthSpan'])
    radial=rows.copy();radial[:,:,1]-=cfg['centerY']*np.exp(-cfg['taperRate']*depth);radial[:,:,2]=0
    normals*=np.where(np.sum(normals*radial,axis=2,keepdims=True)>=0.,1.,-1.)
    return normals


def hip_leaf_chart_sample(values,t,q):
    """Bilinear readback of an actual grid, also used for its normal field."""
    r=np.clip(t,0.,1.)*(len(values)-1);c=np.clip((q+1.)*.5,0.,1.)*(len(values[0])-1)
    ri=min(int(r),len(values)-2);ci=min(int(c),len(values[0])-2);fr=r-ri;fc=c-ci
    return values[ri,ci]*(1-fr)*(1-fc)+values[ri+1,ci]*fr*(1-fc)+values[ri,ci+1]*(1-fr)*fc+values[ri+1,ci+1]*fr*fc


def hip_leaf_bezier(t,controls):
    """One C1-authored piecewise cubic in the unwrapped plate chart."""
    controls=np.asarray(controls,dtype=float);segments=(len(controls)-1)//3
    assert len(controls)==segments*3+1 and segments>0
    parameter=float(np.clip(t,0.,1.))*segments;segment=min(int(parameter),segments-1);u=parameter-segment
    p=controls[segment*3:segment*3+4]
    return (1-u)**3*p[0]+3*(1-u)**2*u*p[1]+3*(1-u)*u*u*p[2]+u**3*p[3]


def hip_formed_strip(name,points,normals,material_name,bone,thickness,closed=False):
    """A thin explicit-triangle decorative strip, without a micro-bevel.

    Select a noncollapsed diagonal at each curved quad and retain the actual
    local outward normal. The owned hip skin pass subsequently gives every
    point the same complete rigid palette as its target leaf.
    """
    points=np.asarray(points,dtype=float);normals=np.asarray(normals,dtype=float)
    nr,nc,_=points.shape;vertices=points.reshape(-1,3);faces=[]
    for r in range(nr if closed else nr-1):
        rr=(r+1)%nr
        for c in range(nc-1):
            a,b,d,e=r*nc+c,rr*nc+c,rr*nc+c+1,r*nc+c+1
            choices=(((a,b,d),(a,d,e)),((a,b,e),(b,d,e)))
            def minimum_area(pair):
                triangles=vertices[np.asarray(pair)]
                return float(np.linalg.norm(np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0]),axis=1).min())
            pair=max(choices,key=minimum_area)
            assert minimum_area(pair)>1e-10,('Collapsed formed hip strip',name,r,c)
            outward=(normals[r,c]+normals[rr,c]+normals[rr,c+1]+normals[r,c+1])*.25
            for triangle in pair:
                p=vertices[np.asarray(triangle)]
                faces.append(triangle if np.dot(np.cross(p[1]-p[0],p[2]-p[0]),outward)>0 else tuple(reversed(triangle)))
    obj=mesh(name,vertices,faces,material_name,bone=bone)
    if thickness>0:
        solid=obj.modifiers.new('Thin formed decorative backing','SOLIDIFY')
        solid.thickness=thickness*S;solid.offset=-1.;solid.use_even_offset=False
    obj['hipTrimConstruction']='Actual leaf-chart flat strip; explicit positive-area triangles; no bevel modifier'
    return obj


def hip_physical_rim_band(name,rows,normals,bone,setting,detail,tier):
    """Keep the authored leaf border's width in actual surface units.

    The interior chart is allowed to redistribute for a concave contour.  A
    constant t/q inset would therefore produce a wide, wavy band.  Derive the
    local inward surface direction, step in physical cut coordinates and use
    the same verified chart inverse as the inlay owner.
    """
    from dark_seducer_plate_chart import load_authored_chart
    values,_=load_authored_chart(detail,tier)
    lift=setting.get('physicalLiftNative',setting['liftNative'])
    nr,nc,_=rows.shape;side=int(name.split()[1]);center=side*(math.pi/2-detail['tiers'][tier]['sideSweep'])
    boundary=([(0.,q) for q in np.linspace(-1.,1.,nc)]
              +[(t,1.) for t in np.linspace(0.,1.,nr)[1:]]
              +[(1.,q) for q in np.linspace(-1.,1.,nc)[-2::-1]]
              +[(t,-1.) for t in np.linspace(0.,1.,nr)[-2:0:-1]])
    cut=np.concatenate((values[0],values[1:,-1],values[-1,-2::-1],values[-2:0:-1,0]))
    grid_indices=np.arange(nr*nc).reshape(nr,nc)
    boundary_ids=np.concatenate((grid_indices[0],grid_indices[1:,-1],grid_indices[-1,-2::-1],grid_indices[-2:0:-1,0]))
    points,field=hip_physical_surface_sample(name,rows,normals,detail,tier,cut,vertex_indices=boundary_ids)
    tangent=np.roll(points,-1,axis=0)-np.roll(points,1,axis=0)
    tangent/=np.linalg.norm(tangent,axis=1)[:,None]
    inward=np.cross(field,tangent);inward/=np.linalg.norm(inward,axis=1)[:,None]
    # This small existing-grid reference selects the inward side only.  It
    # never sets the width or replaces an out-of-cut sample by a clamped one.
    dt=1/(nr-1);dq=2/(nc-1)
    references=np.asarray([hip_leaf_chart_sample(rows,dt+(1-2*dt)*t,(1-dq)*q) for t,q in boundary])
    flip=np.einsum('ij,ij->i',inward,references-points)<0.
    inward[flip]*=-1.
    def fair_surface(coordinates):
        chart=np.zeros((len(coordinates),1,4));chart[:,0,0]=center+side*coordinates[:,0];chart[:,0,1]=coordinates[:,1]
        return hip_fair_body_rows(chart,detail,tier)[0][:,0]
    # Metric of the same analytic fair surface, independent of chart skew.
    da,dz=1e-4,1e-3
    delta=np.array([da,0.]);height=np.array([0.,dz])
    ja=(fair_surface(cut+delta)-fair_surface(cut-delta))/(2*da)
    jz=(fair_surface(cut+height)-fair_surface(cut-height))/(2*dz)
    direction=np.asarray([np.linalg.lstsq(np.column_stack((a,z)),v,rcond=None)[0]
                          for a,z,v in zip(ja,jz,inward)])
    # At a sharp reflex corner, the geometric bisector can select the other
    # side of its narrow wedge.  A verified interior chart reference supplies
    # a safe local direction there.
    _,tiny_inside=hip_physical_chart_parameters(detail,tier,cut+direction*1e-4,strict=False)
    if not tiny_inside.all():
        reference_cut=np.asarray([hip_leaf_chart_sample(values,dt+(1-2*dt)*t,(1-dq)*q) for t,q in boundary])
        delta_cut=reference_cut-cut
        lengths=np.linalg.norm(fair_surface(reference_cut)-fair_surface(cut),axis=1)
        assert np.all(lengths>0.),'Collapsed physical hip rim interior reference'
        direction[~tiny_inside]=delta_cut[~tiny_inside]/lengths[~tiny_inside,None]
    width=(setting['widthNativeByTier'][tier] if setting.get('widthNativeByTier') else setting['widthNative'])
    widths=np.full(len(cut),width)
    progress=np.asarray([entry[0] for entry in setting['crossProfile']])
    assert progress[0]==0. and progress[-1]==1.
    # Width tapers at acute ends instead of sending any band sample outside
    # its real leaf.  Test every cross-profile point, not just the inner edge.
    vertex_ids=np.full((len(cut),len(progress)),-1,int);vertex_ids[:,progress==0.]=boundary_ids[:,None]
    for iteration in range(25):
        targets=cut[:,None,:]+direction[:,None,:]*widths[:,None,None]*progress[None,:,None]
        _,_,inside=hip_physical_surface_sample(name,rows,normals,detail,tier,targets.reshape(-1,2),strict=False,vertex_indices=vertex_ids.reshape(-1))
        bad=~inside.reshape(len(cut),len(progress)).all(axis=1)
        if not bad.any():break
        widths[bad]*=.5
    assert not bad.any() and widths.min()>1e-6,'No positive-width physical rim fits this cut'
    # Only reduce neighbouring widths to soften a tip taper; never add an
    # unverified width back next to the cut.
    for _ in range(3):widths=np.minimum(widths,(np.roll(widths,1)+2*widths+np.roll(widths,-1))*.25)
    desired_widths=widths.copy();crown_scale=desired_widths/width
    # Check the distance on the actual sampled leaf too.  The metric step is
    # only a first estimate on a finite, nonuniform curved grid.
    for correction in range(24):
        targets=cut[:,None,:]+direction[:,None,:]*widths[:,None,None]*progress[None,:,None]
        sampled,sampled_normals=hip_physical_surface_sample(name,rows,normals,detail,tier,targets.reshape(-1,2),vertex_indices=vertex_ids.reshape(-1))
        base=sampled.reshape(len(cut),len(progress),3);base_normals=sampled_normals.reshape(len(cut),len(progress),3)
        crowns=np.asarray([entry[1] for entry in setting['crossProfile']])
        raised=base+base_normals*(lift+setting['crownNative']*crown_scale[:,None]*crowns[None,:])[:,:,None]
        measured=np.linalg.norm(raised[:,-1]-raised[:,0],axis=1);wide=measured>desired_widths*1.01
        if not wide.any():break
        widths[wide]*=np.minimum(.8,desired_widths[wide]/measured[wide]*.995)
    assert np.all(measured<=desired_widths*1.03),'Actual physical rim width failed to converge'
    strip=[];normal_strip=[]
    for index,row in enumerate(base):
        line=[];normal_line=[]
        for point,normal,(_,crown) in zip(row,base_normals[index],setting['crossProfile']):
            line.append(point+normal*(lift+setting['crownNative']*crown*crown_scale[index]));normal_line.append(normal)
        strip.append(line);normal_strip.append(normal_line)
    obj=hip_formed_strip(name+' / flat silver border',strip,normal_strip,setting['material'],bone,setting['thicknessNative'],closed=True)
    if setting.get('innerReveal'):
        reveal=setting['innerReveal'];path=[]
        for point,normal in zip(base[:,-1],base_normals[:,-1]):
            path.append(point+normal*reveal['liftNative'])
        cord(name+' / recessed border reveal',path,reveal['radiusNative'],reveal['material'],bone=bone,cyclic=True)
    actual_widths=np.linalg.norm(np.asarray(strip)[:,-1]-np.asarray(strip)[:,0],axis=1)
    REPORT.setdefault('physicalPlateRims',{})[name]={'requestedWidthNative':width,
        'liftNative':lift,
        'minimumInsetWidthNative':float(widths.min()),'maximumInsetWidthNative':float(widths.max()),
        'maximumActualCrossStripDistanceNative':float(actual_widths.max()),
        'maximumActualToTargetWidthRatio':float((actual_widths/desired_widths).max()),
        'allCrossProfileSamplesInsideCut':True,'outsideSamplesClamped':False,
        'scope':'Actual-width band on the fixed authored cut; acute tips taper inward. Actual closed-shell/finish/contact checks remain separate.'}
    return obj


def hip_flat_rim_band(name,rows,normals,bone,setting):
    """Inset a narrow flat metal face inside the existing rolled silhouette.

    A nested chart rectangle stays on the actual leaf rather than extending a
    tangent-plane strip outside a sharp tip. Its physical width naturally
    narrows at those tips instead of generating zero-width cap triangles.
    """
    detail=ARMOR_PROFILE['geometry']['skirt']['sculptedPlates']
    tier=int(name.split('leaf ',1)[1].split()[0])
    if detail['tiers'][tier].get('authoredChart'):
        return hip_physical_rim_band(name,rows,normals,bone,setting,detail,tier)
    nr,nc,_=rows.shape
    center_length=float(np.linalg.norm(np.diff(rows[:,nc//2],axis=0),axis=1).sum())
    half_width=float(np.linalg.norm(rows[:,0]-rows[:,-1],axis=1).mean())*.5
    tier=int(name.split('leaf ',1)[1].split()[0]) if setting.get('widthNativeByTier') else 0
    width=setting['widthNativeByTier'][tier] if setting.get('widthNativeByTier') else setting['widthNative']
    dt=min(setting['maximumTInset'],width/max(center_length,1e-8))
    dq=min(setting['maximumQInset'],width/max(half_width,1e-8))
    boundary=([(0.,q) for q in np.linspace(-1.,1.,nc)]
              +[(t,1.) for t in np.linspace(0.,1.,nr)[1:]]
              +[(1.,q) for q in np.linspace(-1.,1.,nc)[-2::-1]]
              +[(t,-1.) for t in np.linspace(0.,1.,nr)[-2:0:-1]])
    points=[];field=[]
    for t,q in boundary:
        line=[];normal_line=[]
        inner_t=dt+(1-2*dt)*t;inner_q=(1-dq)*q
        for progress,crown in setting['crossProfile']:
            tt=t*(1-progress)+inner_t*progress;qq=q*(1-progress)+inner_q*progress
            normal=hip_leaf_chart_sample(normals,tt,qq);normal/=np.linalg.norm(normal)
            point=hip_leaf_chart_sample(rows,tt,qq)
            line.append(point+normal*(setting['liftNative']+setting['crownNative']*crown));normal_line.append(normal)
        points.append(line);field.append(normal_line)
    obj=hip_formed_strip(name+' / flat silver border',points,field,setting['material'],bone,
                         setting['thicknessNative'],closed=True)
    if setting.get('innerReveal'):
        reveal=setting['innerReveal'];path=[]
        for t,q in boundary:
            tt=dt+(1-2*dt)*t;qq=(1-dq)*q
            normal=hip_leaf_chart_sample(normals,tt,qq);normal/=np.linalg.norm(normal)
            path.append(hip_leaf_chart_sample(rows,tt,qq)+normal*reveal['liftNative'])
        cord(name+' / recessed border reveal',path,reveal['radiusNative'],reveal['material'],bone=bone,cyclic=True)
    return obj


HIP_PHYSICAL_CHART_CACHE = {}


def hip_physical_chart_parameters(detail,tier,points,strict=True):
    """Locate physical cut coordinates on the actual fixed lower-leaf grid.

    The returned t is a row-index fraction, as used by the existing surface
    sampler, rather than the outline's nonuniform construction progress.
    Outside points are rejected instead of silently stretching/clamping art.
    """
    from dark_seducer_plate_chart import load_authored_chart
    setting=detail['tiers'][tier]['authoredChart']
    chart,_=load_authored_chart(detail,tier)
    key=(setting['file'],setting['sha256'])
    if key not in HIP_PHYSICAL_CHART_CACHE:
        nr,nc=chart.shape[:2];faces=[]
        for r in range(nr-1):
            for c in range(nc-1):
                a=r*nc+c;b=a+nc;d=b+1;e=a+1
                faces.extend(((a,b,d),(a,d,e)))
        faces=np.asarray(faces,dtype=int);tri=chart.reshape(-1,2)[faces]
        u,v=np.meshgrid(np.linspace(0.,1.,nr),np.linspace(-1.,1.,nc),indexing='ij')
        uv=np.stack((u,v),axis=-1).reshape(-1,2)[faces]
        e1=tri[:,1]-tri[:,0];e2=tri[:,2]-tri[:,0]
        det=e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0]
        assert np.all(det>0.),'Physical inlay requires the validated unfolded cut'
        HIP_PHYSICAL_CHART_CACHE[key]=(tri[:,0],e1,e2,det,uv)
    origin,e1,e2,det,uv=HIP_PHYSICAL_CHART_CACHE[key]
    points=np.asarray(points,dtype=float).reshape(-1,2)
    assert np.isfinite(points).all()
    result=[];inside=[]
    for first in range(0,len(points),64):
        delta=points[first:first+64,None,:]-origin[None,:,:]
        a=(delta[:,:,0]*e2[None,:,1]-delta[:,:,1]*e2[None,:,0])/det
        b=(e1[None,:,0]*delta[:,:,1]-e1[None,:,1]*delta[:,:,0])/det
        bary=np.stack((1.-a-b,a,b),axis=-1)
        score=bary.min(axis=-1);index=np.argmax(score,axis=1)
        weight=bary[np.arange(len(index)),index]
        inside.extend(score[np.arange(len(index)),index]>=-1e-7)
        result.extend(np.sum(uv[index]*weight[:,:,None],axis=1))
    result=np.asarray(result);inside=np.asarray(inside,dtype=bool)
    if strict:
        assert inside.all(),('Physical hip ornament leaves the actual cut',points[~inside][:8].tolist())
        return result
    return result,inside


HIP_PHYSICAL_SURFACE_CACHE = {}


def hip_physical_surface_sample(name,rows,normals,detail,tier,coordinates,strict=True,vertex_indices=None):
    """Project physical cut points onto the actual outer core triangles.

    A barycentric chart inverse followed by a bilinear quad sampler is not
    the same map on a nonuniform grid.  Decoration therefore uses its smooth
    physical target and a short normal ray onto the real, unchanged core.
    """
    from mathutils.bvhtree import BVHTree
    coordinates=np.asarray(coordinates,float).reshape(-1,2)
    _,inside=hip_physical_chart_parameters(detail,tier,coordinates,strict=False)
    side=int(name.split()[1]);core_name=f'Hip {side} / curved leaf {tier}'
    core=bpy.data.objects.get(core_name)
    assert core is not None and core.type=='MESH',('Physical inlay has no actual outer core',core_name)
    count=np.asarray(rows).shape[0]*np.asarray(rows).shape[1]
    entry=HIP_PHYSICAL_SURFACE_CACHE.get(core_name)
    if entry is None or entry['object'] is not core or entry['mesh'] is not core.data:
        data=core.data;assert len(data.vertices)==count*2,'Physical inlay requires the actual closed paired core'
        data.calc_loop_triangles()
        triangles=np.asarray([tuple(triangle.vertices) for triangle in data.loop_triangles
                              if all(index<count for index in triangle.vertices)],int)
        assert len(triangles)>0
        vertices=np.asarray([vertex.co[:] for vertex in data.vertices[:count]])/S
        tree=BVHTree.FromPolygons(vertices.tolist(),triangles.tolist(),all_triangles=True)
        entry={'object':core,'mesh':data,'tree':tree}
        HIP_PHYSICAL_SURFACE_CACHE[core_name]=entry
    center=side*(math.pi/2-detail['tiers'][tier]['sideSweep'])
    def fair(points):
        chart=np.zeros((len(points),1,4));chart[:,0,0]=center+side*points[:,0];chart[:,0,1]=points[:,1]
        return hip_fair_body_rows(chart,detail,tier)[0][:,0]
    points=fair(coordinates);da,dz=1e-4,1e-3
    angular=np.array([da,0.]);height=np.array([0.,dz])
    ja=(fair(coordinates+angular)-fair(coordinates-angular))/(2*da)
    jz=(fair(coordinates+height)-fair(coordinates-height))/(2*dz)
    field=np.cross(ja,jz);field/=np.linalg.norm(field,axis=1)[:,None]
    radial=points.copy();radial[:,2]=0.
    field*=np.where(np.sum(field*radial,axis=1)>=0.,1.,-1.)[:,None]
    result=np.full_like(points,np.nan);hit_mask=np.zeros(len(points),bool)
    direct=np.zeros(len(points),bool)
    if vertex_indices is not None:
        from dark_seducer_plate_chart import load_authored_chart
        ids=np.asarray(vertex_indices,int);assert ids.shape==(len(points),)
        direct=ids>=0;assert np.all(ids[direct]<count)
        chart,_=load_authored_chart(detail,tier)
        expected=chart.reshape(-1,2)[ids[direct]]
        assert np.allclose(coordinates[direct],expected,rtol=0.,atol=1e-12),'Physical boundary read requires the exact authored grid coordinate'
        result[direct]=np.asarray([core.data.vertices[int(index)].co[:] for index in ids[direct]])/S
        hit_mask[direct]=True;inside[direct]=True
    pad=detail['attachmentProbeNative'];maximum=0.;tangent_error=0.
    for index,(point,normal) in enumerate(zip(points,field)):
        if direct[index]:continue
        if not inside[index]:continue
        hit,_,_,distance=entry['tree'].ray_cast(Vector(point+normal*pad),Vector(-normal),pad*2)
        if hit is None:continue
        result[index]=hit;hit_mask[index]=True
        delta=np.asarray(hit)-point;along=float(np.dot(delta,normal))
        maximum=max(maximum,abs(along));tangent_error=max(tangent_error,float(np.linalg.norm(delta-normal*along)))
    valid=inside&hit_mask
    review=REPORT.setdefault('physicalPlateSurfaceProjection',{}).setdefault(core_name,
        {'queries':0,'missedQueries':0,'exactBoundaryVertexQueries':0,'maximumNormalProjectionNative':0.,'maximumTangentialDriftNative':0.,
         'method':'Short analytic-normal ray to actual outer core BVH; exact authored boundary grid nodes read from actual outer vertices; no bilinear remap, nearest fallback or UV clamp'})
    review['queries']+=len(points);review['missedQueries']+=int(np.count_nonzero(~valid))
    review['exactBoundaryVertexQueries']+=int(np.count_nonzero(direct))
    review['maximumNormalProjectionNative']=max(review['maximumNormalProjectionNative'],maximum)
    review['maximumTangentialDriftNative']=max(review['maximumTangentialDriftNative'],tangent_error)
    if strict:
        assert valid.all(),('Physical ornament target missed the actual outer core',coordinates[~valid][:8].tolist())
        return result,field
    return result,field,valid


def hip_physical_inlaid_curve(name,rows,normals,bone,detail,setting,tier,index,curve,coordinates,parameters):
    """Form the existing inlay layers in physical cut coordinates.

    Both the centre path and its width follow the same authored surface.  A
    redistributed chart may not be used as an approximate width metric or
    silently clipped at the t/q edges.
    """
    centres,field=hip_physical_surface_sample(name,rows,normals,detail,tier,coordinates)
    side=int(name.split()[1]);center=side*(math.pi/2-detail['tiers'][tier]['sideSweep'])
    def fair(points):
        chart=np.zeros((len(points),1,4));chart[:,0,0]=center+side*points[:,0];chart[:,0,1]=points[:,1]
        return hip_fair_body_rows(chart,detail,tier)[0][:,0]
    da,dz=1e-4,1e-3;angular=np.array([da,0.]);height=np.array([0.,dz])
    ja=(fair(coordinates+angular)-fair(coordinates-angular))/(2*da)
    jz=(fair(coordinates+height)-fair(coordinates-height))/(2*dz)
    coordinate_tangent=np.gradient(coordinates,axis=0)
    tangents=ja*coordinate_tangent[:,0,None]+jz*coordinate_tangent[:,1,None]
    tangents/=np.linalg.norm(tangents,axis=1)[:,None]
    across=np.cross(field,tangents);across/=np.linalg.norm(across,axis=1)[:,None]
    direction=np.asarray([np.linalg.lstsq(np.column_stack((a,z)),v,rcond=None)[0]
                          for a,z,v in zip(ja,jz,across)])
    u=np.linspace(0.,1.,len(coordinates))
    tip=curve.get('tipWidthFraction',setting['tipWidthFraction'])
    taper=tip+(1-tip)*np.sin(math.pi*u)**curve.get('taperPower',setting['taperPower'])
    cross_profile=curve.get('crossProfile',setting['crossProfile'])
    offsets=np.asarray([entry[0] for entry in cross_profile],float)
    assert len(offsets)>=2 and np.isfinite(offsets).all() and np.ptp(offsets)>0.
    layers=curve.get('layers',setting['layers'])
    for layer in layers:
        raw_half=(curve.get('halfWidthNative',setting['halfWidthNative'])+layer.get('extraHalfWidthNative',0.))*taper
        assert np.all(raw_half>0.)
        half=raw_half.copy()
        for iteration in range(25):
            targets=coordinates[:,None,:]+direction[:,None,:]*half[:,None,None]*offsets[None,:,None]
            _,_,inside=hip_physical_surface_sample(name,rows,normals,detail,tier,targets.reshape(-1,2),strict=False)
            bad=~inside.reshape(len(coordinates),len(offsets)).all(axis=1)
            if not bad.any():break
            half[bad]*=.5
        assert not bad.any() and half.min()>1e-7,('No physical inlay width fits its centre path',curve.get('name'),layer['name'])
        # Reduce adjacent widths around a cut-edge taper without ever moving
        # the centre curve or restoring an unverified width.
        for _ in range(3):
            padded=np.pad(half,1,mode='edge');half=np.minimum(half,(padded[:-2]+2*padded[1:-1]+padded[2:])*.25)
        desired_half=half.copy();desired_distance=desired_half*float(np.max(abs(offsets)))
        for correction in range(24):
            targets=coordinates[:,None,:]+direction[:,None,:]*half[:,None,None]*offsets[None,:,None]
            sampled,sampled_normals=hip_physical_surface_sample(name,rows,normals,detail,tier,targets.reshape(-1,2))
            base=sampled.reshape(len(coordinates),len(offsets),3)
            base_normals=sampled_normals.reshape(len(coordinates),len(offsets),3)
            measured=np.linalg.norm(base-centres[:,None,:],axis=2).max(axis=1)
            wide=measured>desired_distance*1.01
            if not wide.any():break
            # A fixed physical direction can cross a grid-cell kink.  A
            # safeguarded reduction makes definite progress there instead
            # of assuming one linear metric correction will be exact.
            half[wide]*=np.minimum(.8,desired_distance[wide]/measured[wide]*.995)
        assert np.all(measured<=desired_distance*1.03),('Actual physical inlay width failed to converge',curve.get('name'))
        strip=[];normal_strip=[];crown_scale=desired_half/raw_half
        for row_index,line in enumerate(base):
            points=[];normal_line=[]
            for point,normal,(_,crown) in zip(line,base_normals[row_index],cross_profile):
                points.append(point+normal*(layer.get('liftNative',0.)+layer.get('crownNative',0.)*crown*crown_scale[row_index]))
                normal_line.append(normal)
            strip.append(points);normal_strip.append(normal_line)
        obj=hip_formed_strip(name+' / inlaid branch '+str(index)+' / '+layer['name'],strip,normal_strip,
            layer['material'],bone,layer.get('thicknessNative',0.))
        obj['hipOrnamentMotif']=curve.get('name','Physical cut ornament')
        obj['hipOrnamentCoordinates']='Physical cut centre and physical width; no t/q clamping'
        REPORT.setdefault('physicalPlateInlays',{})[obj.name]={
            'maximumActualHalfWidthNative':float(measured.max()),
            'maximumActualToTargetHalfWidthRatio':float((measured/desired_distance).max()),
            'minimumInsetHalfWidthNative':float(half.min()),
            'cutTaperedSamples':int(np.count_nonzero(desired_half<raw_half*.99)),
            'physicalCentreControlsChanged':False,'centrePathProjectedToActualOuterCore':True,
            'allCrossProfileSamplesInsideCut':True,'outsideSamplesClamped':False}


def hip_inlaid_ornaments(name,rows,normals,bone,detail,setting,tier=0):
    """Tapered shallow silver inlay with a narrow dark engraved surround."""
    curves=[]
    authored=setting.get('curvesByTier')
    inputs=authored[tier] if authored else detail['engravingCurves']
    for entry in inputs:
        controls=entry['controls'] if authored else entry
        controls=np.asarray(controls,dtype=float)
        if not authored and setting['joinMatchingBranches'] and curves and np.array_equal(curves[-1]['controls'][-1],controls[0]):
            curves[-1]['controls']=np.concatenate((curves[-1]['controls'],controls[1:]))
        else:curves.append(dict(entry,controls=controls) if authored else {'controls':controls})
    dt=1/(len(rows)-1);dq=2/(len(rows[0])-1)
    for index,curve in enumerate(curves):
        controls=curve['controls']
        count=curve.get('samples',setting['samples'])
        parameters=np.asarray([hip_leaf_bezier(u,controls) for u in np.linspace(0.,1.,count)])
        if curve.get('coordinateSpace')=='relativeAngleZNative':
            coordinates=parameters.copy();parameters=hip_physical_chart_parameters(detail,tier,coordinates)
            hip_physical_inlaid_curve(name,rows,normals,bone,detail,setting,tier,index,curve,coordinates,parameters)
            continue
        if setting.get('parameterRanges') and not authored:
            lo,hi=setting['parameterRanges'][tier]
            parameters[:,0]=lo+(hi-lo)*parameters[:,0]
        centres=np.asarray([hip_leaf_chart_sample(rows,t,q) for t,q in parameters])
        tangents=np.gradient(centres,axis=0);tangents/=np.linalg.norm(tangents,axis=1)[:,None]
        for layer in curve.get('layers',setting['layers']):
            strip=[];field=[]
            for i,((t,q),along) in enumerate(zip(parameters,tangents)):
                normal=hip_leaf_chart_sample(normals,t,q);normal/=np.linalg.norm(normal)
                across=np.cross(normal,along);across/=np.linalg.norm(across)
                jt=(hip_leaf_chart_sample(rows,t+dt,q)-hip_leaf_chart_sample(rows,t-dt,q))/(min(1.,t+dt)-max(0.,t-dt))
                jq=(hip_leaf_chart_sample(rows,t,q+dq)-hip_leaf_chart_sample(rows,t,q-dq))/(min(1.,q+dq)-max(-1.,q-dq))
                jacobian=np.column_stack((jt,jq))
                direction=np.linalg.lstsq(jacobian,across,rcond=None)[0]
                u=i/(len(parameters)-1)
                tip=curve.get('tipWidthFraction',setting['tipWidthFraction'])
                taper=tip+(1-tip)*math.sin(math.pi*u)**curve.get('taperPower',setting['taperPower'])
                half=(curve.get('halfWidthNative',setting['halfWidthNative'])+layer['extraHalfWidthNative'])*taper
                line=[];normal_line=[]
                for side,crown in curve.get('crossProfile',setting['crossProfile']):
                    tt=float(np.clip(t+direction[0]*half*side,0.,1.));qq=float(np.clip(q+direction[1]*half*side,-1.,1.))
                    n=hip_leaf_chart_sample(normals,tt,qq);n/=np.linalg.norm(n)
                    point=hip_leaf_chart_sample(rows,tt,qq)
                    line.append(point+n*(layer['liftNative']+layer['crownNative']*crown));normal_line.append(n)
                strip.append(line);field.append(normal_line)
            obj=hip_formed_strip(name+' / inlaid branch '+str(index)+' / '+layer['name'],strip,field,
                                  layer['material'],bone,layer['thicknessNative'])
            if authored:obj['hipOrnamentMotif']=curve['name']


def lower_leaf_rims(name, rows, bone, radius=None):
    """A continuous silver contour lies above the evaluated plate's outer face."""
    rows=np.asarray(rows)
    section='skirt' if name.startswith('Hip') else 'forearms' if name.startswith('Forearm') else 'boots'
    width=armor_art('general','edgeRadius',.10) if radius is None else radius
    outline=np.concatenate((rows[0],rows[1:,-1],rows[-1,-2::-1],rows[-2:0:-1,0]))
    sculpted=ARMOR_PROFILE['geometry']['skirt'].get('sculptedPlates') if name.startswith('Hip') else None
    if sculpted:
        normals=hip_leaf_normals(rows,name)
        edge_normals=np.concatenate((normals[0],normals[1:,-1],normals[-1,-2::-1],normals[-2:0:-1,0]))
        suffix=name.rsplit(' ',1)[-1];tier=int(suffix) if suffix.isdigit() else 0
        lift=(sculpted['rimLiftNativeByTier'][tier] if sculpted.get('rimLiftNativeByTier') else sculpted['rimLiftNative'])
        cord(name+' / silver contour',outline+edge_normals*lift,sculpted['rimRadiusNative'],bone=bone,cyclic=True)
        if sculpted.get('rimBand'):hip_flat_rim_band(name,rows,normals,bone,sculpted['rimBand'])
        return
    outline=lower_lift_points(name,outline,ARMOR_PROFILE['geometry'][section]['edgeLift'])
    cord(name+' / silver contour',outline,width,bone=bone,cyclic=True)


def lower_grid_point(rows,t,q):
    """Sample the actual authored leaf, retaining its diagonal bulge and contour."""
    r=np.clip(t,0,1)*(len(rows)-1);c=np.clip((q+1)/2,0,1)*(len(rows[0])-1)
    r0=min(int(r),len(rows)-2);c0=min(int(c),len(rows[0])-2);fr=r-r0;fc=c-c0
    return rows[r0,c0]*(1-fr)*(1-fc)+rows[r0+1,c0]*fr*(1-fc)+rows[r0,c0+1]*(1-fr)*fc+rows[r0+1,c0+1]*fr*fc


def lower_leaf_ornament(name,rows,bone,cfg):
    if name.startswith('Hip') and cfg.get('sculptedPlates'):
        detail=cfg['sculptedPlates'];normals=hip_leaf_normals(rows,name)
        if detail.get('inlayOrnament'):
            tier=int(name.split('leaf ',1)[1].split()[0])
            hip_inlaid_ornaments(name,np.asarray(rows),normals,bone,detail,detail['inlayOrnament'],tier)
            return
        for index,controls in enumerate(detail['engravingCurves']):
            path=[]
            for u in np.linspace(0.,1.,detail['engravingSamples']):
                t,q=hip_leaf_bezier(u,controls)
                point=hip_leaf_chart_sample(rows,t,q);normal=hip_leaf_chart_sample(normals,t,q)
                normal/=np.linalg.norm(normal)
                path.append(point+normal*detail['engravingLiftNative'])
            cord(name+' / etched branch '+str(index),path,detail['engravingRadiusNative'],detail['engravingMaterial'],bone=bone)
        return
    path=[]
    for t in np.linspace(0,1,cfg['ornamentSamples']):
        phase=cfg['ornamentTurns']*math.tau*t
        row_t=cfg['ornamentCenterT']+cfg['ornamentTRadius']*(1-t)*math.sin(phase)
        q=cfg['ornamentCenterQ']+cfg['ornamentQRadius']*(1-t)*math.cos(phase)
        path.append(lower_grid_point(rows,row_t,q))
    path=lower_lift_points(name,np.asarray(path),cfg['ornamentLift'])
    cord(name+' / restrained etched scroll',path,cfg['ornamentRadius'],cfg['ornamentMaterial'],bone=bone)


def lower_rivet(name, center, bone, radius):
    points=[np.asarray(center)+[radius*math.cos(a),0,radius*math.sin(a)]
            for a in np.linspace(0,math.tau,16,endpoint=False)]
    obj=mesh(name,[center,*points],[(0,i+1,(i+1)%len(points)+1) for i in range(len(points))],
             'Edge',bone=bone)
    return obj


def tailored_drape_crease(theta,progress,drape,cut):
    """A broad sewn pleat face with one narrow turn-under, not a cosine tube."""
    angle=math.acos(float(np.clip(math.cos(theta),-1.,1.))) if drape.get('mirrorCreases',False) else theta
    count=drape.get('creaseCount',cut['panelCount'])
    phase=angle/math.tau*count+drape.get('creasePhaseCycles',0.)
    phase+=drape['foldLeanCycles']*progress*math.sin(drape['driftFrequency']*angle)
    ridge=float(lower_smooth_section(phase%1.,drape['creasePositions'],drape['creaseHeights']))
    return float(np.clip(ridge,0.,1.)),phase


def tailored_skirt_hem(theta,cfg):
    cut=cfg['tailoredCloth']
    z=cfg['z'][0]-cut['hemSideDropNative']-cut['hemCenterDropNative']*abs(math.cos(theta))**cut['hemDropPower']
    hem_cut=cfg.get('tailoredDrape',{}).get('panelHemCut')
    if hem_cut:
        # The C1 underlay ends in a broad, shallow front/rear V. Its sides
        # retain a small real offset below the first regular lining row,
        # rather than producing coincident hem vertices at the side axes.
        center_angle=math.acos(float(np.clip(abs(math.cos(theta)),0.,1.)))
        flat=math.radians(hem_cut.get('centerFlatHalfAngleDegrees',0.))
        drop=1-float(np.clip((center_angle-flat)/(math.radians(hem_cut['centerHalfAngleDegrees'])-flat),0,1))
        z=cfg['z'][0]-hem_cut['minimumDropNative']-hem_cut['centerDropNative']*drop
    if cfg.get('tailoredDrape'):
        phase=(theta/math.tau*cut['panelCount'])%1.
        z-=cfg['tailoredDrape']['hemPanelDropNative']*(1-(2*phase-1)**2)
        drape=cfg['tailoredDrape']
        if drape.get('creasePositions'):
            ridge,_=tailored_drape_crease(theta,(cfg['z'][1]-z)/cfg['depthSpan'],drape,cut)
            z-=drape['hemFoldDropNative']*(1-ridge)
        chart=drape.get('sourceHemChart')
        if chart and chart.get('underlayFollowsCut'):
            z+=tailored_source_cut_relief(theta,chart)
    return z


def tailored_source_cut_relief(theta,chart):
    phase=(theta/math.tau*chart['cutCount']+chart['phaseCycles'])%1.
    flat=chart.get('cornerFlatHalfAngleDegrees',0.)/(180/chart['cutCount'])
    return chart['cornerRiseNative']*float(np.clip((abs(2*phase-1)-flat)/(1-flat),0,1))


SKIRT_PLATE_SURFACE=None
SKIRT_CLOTH_SURFACE=None
SKIRT_CLOTH_SUPPORT_CONFIG=None


def skirt_waist_height(z,theta,cfg):
    detail=cfg.get('garmentConstruction')
    if not detail:return z
    lo,hi=detail['waistSagFadeZ'];u=float(np.clip((z-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
    return z-detail['waistSagNative']*abs(math.cos(theta))**detail['waistSagPower']*u


def belt_surface_point(z,theta,extra,cfg):
    zz=skirt_waist_height(z,theta,cfg)
    if cfg.get('bodyFittedWaist',{}).get('beltSurface') and BELT_SURFACE is not None:
        radius=belt_fit_radius(zz,theta,cfg)+extra
        ease=cfg['bodyFittedWaist']['beltSurface'].get('localClothEase')
        if ease:
            # A small smooth pocket accommodates the real sewn rear stack.
            # The independent actual-body fit bounds are unchanged.
            x=abs(radius*math.sin(theta))
            wx=1-float(np.clip(abs(x-ease['absXCenterNative'])/ease['xHalfWidthNative'],0,1))
            wz=1-float(np.clip(abs(zz-ease['zCenterNative'])/ease['zHalfWidthNative'],0,1))
            lo,hi=ease['rearCosRange'];back=float(np.clip((-math.cos(theta)-lo)/(hi-lo),0,1))
            smooth=lambda u:u*u*(3-2*u)
            radius+=ease['outwardNative']*smooth(wx)*smooth(wz)*smooth(back)
        cy=cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-zz)/cfg['depthSpan']))
        return np.array([radius*math.sin(theta),cy+radius*math.cos(theta),zz])
    return skirt_radius(zz,theta,extra)


TAILORED_CLOTH_SUPPORT_CACHE={}


def tailored_box_pleat_added(z,theta,cfg,setting,point):
    """Broad planar pleat faces separated by narrow turned-under channels."""
    count=setting['count'];period=math.tau/count
    phase=theta/period+setting['phaseCycles'];sector=math.floor(phase);u=phase-sector
    centre=(sector+.5-setting['phaseCycles'])*period
    key=(id(cfg),id(SKIRT_BODY_FIT),round(float(z),8),sector,'box')
    if key not in TAILORED_CLOTH_SUPPORT_CACHE:
        angles=centre+np.linspace(-setting['faceHalfSpanCycles'],setting['faceHalfSpanCycles'],setting['supportSamples'])*period
        support=[]
        for angle in angles:
            p=skirt_radius(z,float(angle));t=max(0.,(cfg['z'][1]-z)/cfg['depthSpan'])
            cy=cfg['centerY']*math.exp(-cfg['taperRate']*t)
            radius=math.hypot(p[0],p[1]-cy)
            support.append(radius*math.cos(angle-centre))
        TAILORED_CLOTH_SUPPORT_CACHE[key]=max(support)
    waist=skirt_waist_height(cfg['beltZ'][0],theta,cfg);depth=max(0.,waist-z)
    strength=depth/(depth+setting['growthNative'])
    scales=setting.get('perPanelDepthScale')
    if scales is not None:assert len(scales)==count and min(scales)>0
    depth_scale=scales[sector%count] if scales is not None else 1.
    distance=TAILORED_CLOTH_SUPPORT_CACHE[key]+setting['depthNative']*depth_scale*strength
    t=max(0.,(cfg['z'][1]-z)/cfg['depthSpan']);cy=cfg['centerY']*math.exp(-cfg['taperRate']*t)
    radius=math.hypot(point[0],point[1]-cy)
    target=distance/max(math.cos(theta-centre),.5)
    lo,hi=setting['facePhaseRange']
    rise=float(np.clip(u/lo,0,1));fall=float(np.clip((1-u)/(1-hi),0,1))
    # Short softened turns retain real creases without a rounded sine flute.
    rise=rise*rise*(3-2*rise);fall=fall*fall*(3-2*fall)
    weight=min(rise,fall)
    return max(0.,target-radius)*weight


def tailored_suspended_cloth(z,theta,cfg,setting,point,fold):
    """Suspend cloth across the covered hip area instead of molding each step."""
    angle=math.acos(float(np.clip(abs(math.cos(theta)),0,1)))
    lo,hi=np.radians(setting['halfAngleRangeDegrees'])
    angular=1-float(np.clip((angle-lo)/(hi-lo),0,1));angular=angular*angular*(3-2*angular)
    a,b,c,d=setting['verticalRangeZ']
    lower=float(np.clip((z-a)/(b-a),0,1));lower=lower*lower*(3-2*lower)
    upper=1-float(np.clip((z-c)/(d-c),0,1));upper=upper*upper*(3-2*upper)
    mask=angular*lower*upper
    if mask<=0:return fold
    side=1 if math.cos(theta)>=0 else -1;centre=0. if side>0 else math.pi
    key=(id(cfg),id(SKIRT_BODY_FIT),side,'suspended')
    if key not in TAILORED_CLOTH_SUPPORT_CACHE:
        root=skirt_waist_height(cfg['beltZ'][0],centre,cfg);tip=setting['tipZ']
        zs=np.linspace(root,tip,setting['supportSamples'])
        values=np.asarray([side*skirt_radius(float(zz),centre)[1] for zz in zs])
        s=(root-zs)/(root-tip);fractions=(1-np.exp(-setting['falloff']*s))/(1-math.exp(-setting['falloff']))
        valid=fractions>1e-6;start=float(values[0])
        end=max(float(values.max()),start+float(np.max((values[valid]-start)/fractions[valid])))+setting['supportPaddingNative']
        TAILORED_CLOTH_SUPPORT_CACHE[key]=(root,tip,start,end)
    root,tip,start,end=TAILORED_CLOTH_SUPPORT_CACHE[key]
    s=float(np.clip((root-z)/(root-tip),0,1));fraction=(1-math.exp(-setting['falloff']*s))/(1-math.exp(-setting['falloff']))
    target=start+(end-start)*fraction
    addition=max(0.,(target-side*point[1])/max(abs(math.cos(theta)),.5))
    return fold*(1-mask*(1-setting['retainedFoldFraction']))+addition*mask


def fair_plate_cloth_base(point,theta,cfg,hit,hit_normal,nearest,near_normal):
    """Fit the soft base under new fair steel, retaining a real BODY floor.

    Only the owned cloth moves. Near an open plate edge, the same correction
    continues briefly outside the cut so the fabric cannot acquire a step.
    No metal vertex, BODY point, cloth cut coordinate or topology is altered.
    """
    setting=cfg.get('fairPlateClothFit')
    if not setting:return point,0.
    radial=np.array([math.sin(theta),math.cos(theta),0.])
    target=hit if hit is not None else nearest
    normal=hit_normal if hit is not None else near_normal
    if target is None:return point,0.
    delta=np.asarray(target)-point
    along=float(np.linalg.norm(delta-radial*np.dot(delta,radial)))
    fraction=float(np.clip(along/setting['boundaryBlendNative'],0.,1.))
    weight=1. if hit is not None else 1-fraction*fraction*(3-2*fraction)
    if weight<=0:return point,0.
    thickness=cfg['sculptedPlates']['thicknessNative']
    dot=max(setting['minimumRadialNormalDot'],abs(float(np.dot(normal,radial))))
    permitted=float(np.dot(delta,radial))-(thickness+setting['coveringLayerReserveNative'])/dot
    if permitted>=0:return point,0.
    fit=SKIRT_BODY_FIT;phase=(theta%math.tau)/math.tau*fit['columns'];column=int(phase);blend=phase-column
    body=fit['rawRadii'][:,column%fit['columns']]*(1-blend)+fit['rawRadii'][:,(column+1)%fit['columns']]*blend
    depth=max(0.,(cfg['z'][1]-point[2])/cfg['depthSpan'])
    cy=cfg['centerY']*math.exp(-cfg['taperRate']*depth)
    radius=float(np.dot(point-[0.,cy,point[2]],radial))
    floor=float(np.interp(point[2],fit['z'],body))+setting['minimumBodyClearanceNative']
    movement=min(0.,max(permitted,floor-radius))*weight
    review=REPORT.setdefault('clothUnderFairPlates',{'correctedBaseSamples':0,
        'maximumInwardMovementNative':0.,'maximumBodyFloorConflictNative':0.,
        'scope':'Soft cloth under actual fair plate faces with a raw BODY/hull floor; whole-geometry clearance still requires actual checks'})
    if movement<0:
        review['correctedBaseSamples']+=1
        review['maximumInwardMovementNative']=max(review['maximumInwardMovementNative'],-movement)
    review['maximumBodyFloorConflictNative']=max(review['maximumBodyFloorConflictNative'],floor-radius-permitted)
    return point+radial*movement,movement


def tailored_cloth_point(z,theta,cfg,lift=0.):
    """Outward-only panel folds retain the previous opaque body envelope."""
    cut=cfg['tailoredCloth'];z=skirt_waist_height(z,theta,cfg);point=skirt_radius(z,theta)
    progress=(cfg['z'][1]-z)/cfg['depthSpan']
    lo,hi=cut['foldFadeProgress'];t=float(np.clip((progress-lo)/(hi-lo),0,1))
    fade=t*t*(3-2*t)
    phase=((theta-math.radians(cut['panelPhaseDegrees']))/math.tau*cut['panelCount'])%1.
    edge=abs(2*phase-1)
    lo,hi=cut['foldShoulderRange'];u=float(np.clip((edge-lo)/(hi-lo),0,1))
    fold=1-u*u*(3-2*u)
    # Tailoring stays flatter under the hip leaves/shield. Leave the approved
    # metal footprint in place rather than pushing it out into the hands.
    lo,hi=cut['uncoveredBackCosRange'];u=float(np.clip((-math.cos(theta)-lo)/(hi-lo),0,1))
    back=u*u*(3-2*u)
    front=0.
    if 'uncoveredFrontCosRange' in cut:
        lo,hi=cut['uncoveredFrontCosRange'];u=float(np.clip((math.cos(theta)-lo)/(hi-lo),0,1))
        front=u*u*(3-2*u)
    lo,hi=cut['freeHemZRange'];u=float(np.clip((hi-z)/(hi-lo),0,1))
    hem=u*u*(3-2*u)
    gain=cut['underMetalFoldFactor']+(1-cut['underMetalFoldFactor'])*max(back,hem,front)
    added=cut['foldDepthNative']*fade*fold*gain
    if cfg.get('tailoredDrape'):
        drape=cfg['tailoredDrape'];waist=skirt_waist_height(cfg['beltZ'][0],theta,cfg)
        depth=max(0.,waist-z);u=float(np.clip(depth/drape['gatherDepthNative'],0,1));u=u*u*(3-2*u)
        if drape.get('creasePositions'):
            ridge,phase=tailored_drape_crease(theta,progress,drape,cut)
            lo,hi=drape['creaseAmplitudeDepthNative'];v=float(np.clip((depth-lo)/(hi-lo),0,1));v=v*v*(3-2*v)
            strength=drape['waistFoldFraction']+(1-drape['waistFoldFraction'])*v
            gather=(.5+.5*math.cos(math.tau*phase*drape['gatherCyclesPerPanel']+drape['gatherPhase']))**drape['gatherCrownPower']
            gather*=math.exp(-depth/drape['gatherFalloffNative'])
            added=u*(drape['foldDepthNative']*strength*ridge+drape['gatherAmplitudeNative']*gather)
            variation=drape.get('creaseVariation')
            if variation:
                wave=sum(weight*math.cos(frequency*theta+offset) for frequency,offset,weight in
                         zip(variation['frequencies'],variation['phases'],variation['weights']))/sum(variation['weights'])
                added*=1+variation['amplitude']*wave
        else:
            phase=theta/math.tau*cut['panelCount']+drape['foldLeanCycles']*progress*math.sin(drape['driftFrequency']*theta)
            broad=.5+.5*math.cos(math.tau*phase)
            gather=(.5+.5*math.cos(math.tau*phase*2+drape['gatherPhase']))*math.exp(-depth/drape['gatherFalloffNative'])
            added=u*(drape['foldDepthNative']*broad+drape['gatherAmplitudeNative']*gather)
        if drape.get('boxPleats'):
            added=tailored_box_pleat_added(z,theta,cfg,drape['boxPleats'],point)*u
        if drape.get('suspendedClothField'):
            added=tailored_suspended_cloth(z,theta,cfg,drape['suspendedClothField'],point,added)
    radial=np.array([math.sin(theta),math.cos(theta),0.])
    if cfg.get('garmentConstruction') and SKIRT_PLATE_SURFACE is not None:
        detail=cfg['garmentConstruction'];pad=detail['foldRayPadNative']
        hit,normal,index,distance=SKIRT_PLATE_SURFACE.ray_cast(Vector(point-radial*pad),Vector(radial),pad*2)
        nearest,near_normal,near_index,near_distance=SKIRT_PLATE_SURFACE.find_nearest(Vector(point))
        point,movement=fair_plate_cloth_base(point,theta,cfg,hit,normal,nearest,near_normal)
        if hit is not None:distance-=movement
        clearance=(cfg['fairPlateClothFit']['coveringLayerReserveNative']
                   if cfg.get('fairPlateClothFit') else detail['foldMetalClearanceNative'])
        if hit is not None:
            # Reserve the existing plate half-thickness; never enlarge the
            # approved metal footprint to pay for extra cloth folds.
            support=SKIRT_CLOTH_SUPPORT_CONFIG or cfg
            thickness=(support['sculptedPlates']['thicknessNative'] if support.get('sculptedPlates') else ARMOR_PROFILE['geometry']['general']['plateThickness']*.5)
            reserve=thickness+clearance
            if cfg.get('fairPlateClothFit'):
                # The fair base reserves wall/layer depth along the actual
                # face normal. Its fold cap must use the same projection;
                # a radial-only cap can add the removed volume back again.
                reserve/=max(cfg['fairPlateClothFit']['minimumRadialNormalDot'],
                             abs(float(np.dot(normal,radial))))
            gap=distance-pad-reserve
            added=min(added,max(0.,gap))
        if nearest is not None:
            delta=np.asarray(nearest)-point;radial_gap=float(np.dot(delta,radial))
            along=float(np.linalg.norm(delta-radial*radial_gap))
            u=float(np.clip(along/detail['foldBoundaryFadeNative'],0,1));fade_edge=u*u*(3-2*u)
            support=SKIRT_CLOTH_SUPPORT_CONFIG or cfg
            thickness=(support['sculptedPlates']['thicknessNative'] if support.get('sculptedPlates') else ARMOR_PROFILE['geometry']['general']['plateThickness']*.5)
            reserve=thickness+clearance
            if cfg.get('fairPlateClothFit'):
                reserve/=max(cfg['fairPlateClothFit']['minimumRadialNormalDot'],
                             abs(float(np.dot(near_normal,radial))))
            allowed=max(0.,radial_gap-reserve)
            drape=cfg.get('tailoredDrape',{})
            maximum=(drape.get('foldDepthNative',cut['foldDepthNative'])+drape.get('gatherAmplitudeNative',0))*(1+drape.get('creaseVariation',{}).get('amplitude',0))
            if drape.get('suspendedClothField'):maximum=max(maximum,drape['suspendedClothField']['maximumAddedNative'])
            added=min(added,allowed+(maximum-allowed)*fade_edge)
    point+=radial*(added+lift)
    return point


def tailored_skirt(cfg,angles,bone):
    global SKIRT_CLOTH_SURFACE,SKIRT_LINING_SKIN
    cut=cfg['tailoredCloth'];rows=[];row_nominal_z=None
    chart=cfg.get('tailoredDrape',{}).get('sourceHemChart')
    if chart:
        rows,row_nominal_z=tailored_source_hem_rows(cfg,angles,chart)
    else:
        for v in np.linspace(0,1,cfg['rows']):
            rows.append([tailored_cloth_point(cfg['z'][0]*(1-v)+cfg['z'][1]*v,a,cfg) for a in angles])
        # Extend the hem below the old grid. Moving every row to follow the new
        # hem would change the cloth's existing skin weights under the plates.
        rows.insert(0,[tailored_cloth_point(tailored_skirt_hem(a,cfg),a,cfg) for a in angles])
    cloth=grid('Skirt / continuous opaque cloth',rows,'Skirt cloth',bone,closed=True)
    if cfg.get('tailoredDrape',{}).get('facingConstruction')=='integrated':
        # Freeze the source diagonals before any deformation. Quad tessellation
        # otherwise changes in bent poses while mapped outer panels retain the
        # old diagonal, despite sharing all source corners and skin weights.
        data=cloth.data;data.calc_loop_triangles()
        triangles=[tuple(t.vertices) for t in data.loop_triangles];vertices=[v.co[:] for v in data.vertices]
        data.clear_geometry();data.from_pydata(vertices,[],triangles);data.update()
        for poly in data.polygons:poly.use_smooth=True
    skin_armor_cloth(cloth)
    if cfg.get('garmentConstruction'):
        from mathutils.bvhtree import BVHTree
        cloth.data.calc_loop_triangles()
        SKIRT_CLOTH_SURFACE=BVHTree.FromPolygons(
            [tuple(vertex.co/S) for vertex in cloth.data.vertices],
            [tuple(triangle.vertices) for triangle in cloth.data.loop_triangles],all_triangles=True)
        if cfg['clothBinding'].get('mode')=='source_surface':
            names=[g.name for g in cloth.vertex_groups];values=np.zeros((len(cloth.data.vertices),len(names)))
            for vertex in cloth.data.vertices:
                for group in vertex.groups:values[vertex.index,group.group]=group.weight
            SKIRT_LINING_SKIN={'vertices':np.asarray([v.co[: ] for v in cloth.data.vertices])/S,
                'faces':np.asarray([tuple(t.vertices) for t in cloth.data.loop_triangles]),'weights':values,'names':names,
                'tree':SKIRT_CLOTH_SURFACE,'reference':'Skirt / continuous opaque cloth'}
            if row_nominal_z is not None:SKIRT_LINING_SKIN['rowNominalZ']=row_nominal_z
    solid=cloth.modifiers.new('Opaque cloth hem thickness','SOLIDIFY')
    solid.thickness=cfg['clothThickness']*S;solid.offset=-1
    if cfg.get('tailoredDrape',{}).get('facingConstruction')=='integrated':
        cloth.data.materials.append(MATERIALS['Cloth facing'])
        for poly in cloth.data.polygons:
            facing_rows=chart.get('liningFacingSourceRows',3) if chart else 3
            if min(poly.vertices)<len(angles)*facing_rows:poly.material_index=1
        cloth['integratedHemFacing']=True
        return cloth
    facing=[]
    for v in (0.,1.):
        facing.append([tailored_cloth_point(tailored_skirt_hem(a,cfg)+v*cut['hemFacingWidthNative'],a,cfg,cut['hemFacingLiftNative']) for a in angles])
    band=grid('Skirt / sewn hem facing',facing,'Cloth facing',bone,closed=True)
    skin_armor_cloth(band)
    for panel in range(cut['panelCount']):
        center=math.tau*panel/cut['panelCount']+math.radians(cut['panelPhaseDegrees'])
        seam=[]
        for v in np.linspace(0,1,cut['seamRows']):
            row=[]
            for a in center+np.radians([-cut['seamHalfAngleDegrees'],cut['seamHalfAngleDegrees']]):
                z=(tailored_skirt_hem(a,cfg)+cut['hemFacingWidthNative'])*(1-v)+cfg['z'][1]*v
                row.append(tailored_cloth_point(z,a,cfg,cut['seamLiftNative']))
            seam.append(row)
        stitch=grid('Skirt / panel seam '+str(panel),seam,'Cloth seam',bone)
        skin_armor_cloth(stitch)
    return cloth


def tailored_source_hem_rows(cfg,angles,chart):
    """Refine the existing lining chart with actual angular cut/seam rows.

    Every layer continues to use the same triangulated source chart and complete
    skin field. The lower underlay supports the V corners instead of leaving
    single exposed source vertices hanging beneath a higher arbitrary cut.
    """
    underlay=np.asarray([tailored_skirt_hem(a,cfg) for a in angles])
    relief=0 if chart.get('underlayFollowsCut') else np.asarray([tailored_source_cut_relief(a,chart) for a in angles])
    cut=underlay+chart['minimumCutLiftNative']+relief
    join=chart['joinZ'];assert np.all(cut>underlay) and float(cut.max())<join
    facing=chart['facingWidthNative'];raised=chart['raisedCutOffsetNative']
    assert 0<facing<raised and float((cut+raised+facing).max())<join
    # Each of the two permitted outer cuts has its own exact facing edge.
    levels=[underlay,cut,cut+facing,cut+raised,cut+raised+facing]
    last=levels[-1]
    levels.extend(last+(join-last)*fraction for fraction in chart['joiningFractions'])
    assert chart['joiningFractions'][0]>0 and chart['joiningFractions'][-1]==1
    assert np.all(np.diff(chart['joiningFractions'])>0)
    for z in np.linspace(cfg['z'][0],cfg['z'][1],cfg['rows']):
        if z>join+1e-8:levels.append(np.full(len(angles),z))
    assert np.all(np.diff(np.asarray(levels),axis=0)>0),'Nonmonotone shared hem source chart'
    rows=[[tailored_cloth_point(float(z),a,cfg) for z,a in zip(level,angles)] for level in levels]
    return rows,[float(np.max(level)) for level in levels]


def tailored_belt_stud(name,center,normal,tangent,cfg,bone):
    """A closed shallow domed belt fastener, separate from the plate rivets."""
    detail=cfg['beltConstruction']['c1Hardware'];radius=detail['studRadiusNative']
    normal=np.asarray(normal);normal/=np.linalg.norm(normal)
    tangent=np.asarray(tangent);tangent/=np.linalg.norm(tangent)
    up=np.cross(normal,tangent);rings=detail['studProfile'];n=detail['studColumns']
    vertices=[]
    for scale,height in rings:
        vertices.extend(center+normal*height+radius*scale*(tangent*math.cos(a)+up*math.sin(a))
                        for a in np.linspace(0,math.tau,n,endpoint=False))
    faces=[tuple(reversed(range(n)))]
    for r in range(len(rings)-1):
        for c in range(n):
            a=r*n+c;b=r*n+(c+1)%n;d=(r+1)*n+(c+1)%n;e=(r+1)*n+c
            faces.extend(((a,b,d),(a,d,e)))
    faces.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    obj=mesh(name,vertices,faces,detail['material'],bone=bone)
    obj['beltConstructionRole']='Closed domed fastener with a rolled shoulder'
    return obj


def tailored_belt_buckle(cfg,bone):
    """A real closed metal frame and circular ring over the folded belt tongue."""
    detail=cfg['beltConstruction']['c1Hardware'];buckle=belt_surface_point(cfg['buckleZ'],0,cfg['buckleExtra'],cfg)
    hw,hh=detail['frameHalfSizeNative'];width=detail['frameWidthNative'];depth=detail['frameDepthNative']
    corner=detail['frameCornerNative'];samples=detail['frameCornerSamples']
    def rectangle(w,h,r):
        result=[]
        for x,z,start in ((w-r,h-r,0),(-w+r,h-r,90),(-w+r,-h+r,180),(w-r,-h+r,270)):
            for a in np.radians(np.linspace(start,start+90,samples,endpoint=False)):
                result.append([x+r*math.cos(a),z+r*math.sin(a)])
        return result
    outer=rectangle(hw,hh,corner);inner=rectangle(hw-width,hh-width,max(corner-width*.5,corner*.3));n=len(outer)
    vertices=[]
    for y in (detail['frameLiftNative']-depth,detail['frameLiftNative']):
        for contour in (outer,inner):vertices.extend(buckle+[x,y,z] for x,z in contour)
    faces=[]
    for i in range(n):
        j=(i+1)%n
        faces.extend(((i,j,j+n,i+n),(i+2*n,i+3*n,j+3*n,j+2*n),
                      (i,i+2*n,j+2*n,j),(i+n,j+n,j+3*n,i+3*n)))
    frame=mesh('Belt / rectangular buckle frame',vertices,faces,detail['material'],bone=bone,smooth=False)
    bevel=frame.modifiers.new('Forged rounded buckle edges','BEVEL');bevel.width=detail['frameBevelNative']*S;bevel.segments=3
    # The ring stands proud of the rectangular mounting frame and the tongue.
    ring_center=buckle+[0,detail['ringLiftNative'],0];radii=cfg['buckleRadii']
    cord('Belt / ring buckle',[ring_center+[radii[0]*math.cos(a),0,radii[1]*math.sin(a)]
         for a in np.linspace(0,math.tau,cfg['buckleSamples'],endpoint=False)],
         cfg['buckleCordRadius'],detail['material'],bone,cyclic=True)
    pin=detail['pinEndpoints'];cord('Belt / buckle pin',[
        ring_center+[x,detail['pinForwardNative'],z] for x,z in pin],detail['pinRadiusNative'],detail['material'],bone)
    # A recessed line around each flat bracket reads as worked metal, not a
    # second wire rectangle obscuring the broad metal face.
    for side in (-1,1):
        x=side*(hw-width*.5)
        cord('Belt / buckle bracket inset '+str(side),[buckle+[x,detail['frameLiftNative']+.003,z]
             for z in np.linspace(-hh+corner,hh-corner,10)],detail['bracketGrooveRadiusNative'],'Dark engraving',bone)


def tailored_belt_details(cfg,bone):
    detail=cfg['beltConstruction']
    def band(name,arc,zs,extra,mat='Leather'):
        if detail.get('c1Hardware'):
            zs=np.linspace(zs[0],zs[-1],detail['c1Hardware']['strapRows'])
        rows=[[belt_surface_point(z,a,extra,cfg) for a in np.radians(np.linspace(*arc,detail['bandColumns']))] for z in zs]
        obj=grid(name,rows,detail.get('leatherMaterial',mat) if mat=='Leather' else mat,bone)
        shell=obj.modifiers.new('Leather strap thickness','SOLIDIFY')
        shell.thickness=detail['strapThicknessNative']*S;shell.offset=-1
        return obj
    band('Belt / overlapping leather tongue',detail['tongueArcDegrees'],detail['tongueZ'],detail['tongueExtra'])
    band('Belt / folded buckle attachment',[-detail['attachmentHalfArcDegrees'],detail['attachmentHalfArcDegrees']],detail['attachmentZ'],detail['attachmentExtra'])
    for angle in detail['keeperAnglesDegrees']:
        if detail.get('c1Hardware'):
            fit=detail['c1Hardware'];rows=[]
            for z in np.linspace(*detail['keeperZ'],fit['keeperRows']):
                u=(z-detail['keeperZ'][0])/(detail['keeperZ'][1]-detail['keeperZ'][0])
                lift=detail['keeperExtra']+fit['keeperBowNative']*math.sin(math.pi*u)**2
                rows.append([belt_surface_point(z,a,lift,cfg) for a in np.radians(np.linspace(
                    angle-detail['keeperHalfArcDegrees'],angle+detail['keeperHalfArcDegrees'],7))])
            keeper=grid('Belt / leather keeper '+str(angle),rows,detail['leatherMaterial'],bone)
            shell=keeper.modifiers.new('Folded keeper leather thickness','SOLIDIFY');shell.thickness=detail['strapThicknessNative']*S;shell.offset=-1
            for side,j in ((-1,1),(1,-2)):
                cord('Belt / keeper stitch '+str(angle)+' '+str(side),[p[j] for p in rows],
                     fit['keeperThreadRadiusNative'],detail['stitchMaterial'],bone)
        else:
            band('Belt / leather keeper '+str(angle),[angle-detail['keeperHalfArcDegrees'],angle+detail['keeperHalfArcDegrees']],detail['keeperZ'],detail['keeperExtra'])
    if detail.get('edgeBindingWidthNative'):
        width=detail['edgeBindingWidthNative'];inset=detail['edgeBindingInsetNative']
        for label,zs in [('lower',(cfg['beltZ'][0]+inset,cfg['beltZ'][0]+inset+width)),
                         ('upper',(cfg['beltZ'][1]-inset-width,cfg['beltZ'][1]-inset))]:
            angles=np.linspace(0,math.tau,cfg['columns'],endpoint=False)
            rows=[[belt_surface_point(z,a,cfg['beltExtra']+detail['edgeBindingLiftNative'],cfg) for a in angles] for z in zs]
            obj=grid('Belt / '+label+' bound leather edge',rows,detail['edgeBindingMaterial'],bone,closed=True)
            solid=obj.modifiers.new('Thin bound leather edge','SOLIDIFY')
            solid.thickness=detail['edgeBindingThicknessNative']*S;solid.offset=-1
    buckle=belt_surface_point(cfg['buckleZ'],0,cfg['buckleExtra'],cfg)
    if not detail.get('c1Hardware'):
        cord('Belt / buckle pin',[buckle+[-detail['pinHalfWidthNative'],detail['pinLiftNative'],0],
                                buckle+[detail['pinHalfWidthNative'],detail['pinLiftNative'],0]],detail['pinRadiusNative'],bone=bone)
    for angle in detail['holeAnglesDegrees']:
        a=math.radians(angle);extra=detail['holeExtra']
        if detail.get('c1Hardware'):
            lo,hi=detail['tongueArcDegrees']
            extra=(detail['tongueExtra'] if lo<=angle<=hi else cfg['beltExtra'])+detail['c1Hardware']['holeSurfaceLiftNative']
        center=belt_surface_point(detail['holeZ'],a,extra,cfg)
        tangent=np.array([math.cos(a),-math.sin(a),0.])
        points=[center+tangent*(detail['holeRadiusNative']*math.cos(t))+[0,0,detail['holeRadiusNative']*math.sin(t)]
                for t in np.linspace(0,math.tau,detail['holeColumns'],endpoint=False)]
        mat=detail['c1Hardware']['holeMaterial'] if detail.get('c1Hardware') else 'Dark engraving'
        mesh('Belt / punched hole '+str(angle),points,[tuple(range(len(points)))],mat,bone=bone)
        if detail.get('c1Hardware'):
            fit=detail['c1Hardware'];cord('Belt / compressed punched hole edge '+str(angle),points,
                fit['holeEdgeRadiusNative'],fit['holeEdgeMaterial'],bone,cyclic=True)
    if cfg.get('bodyFittedWaist'):
        vertices=[];faces=[]
        for z in (cfg['beltZ'][0]+detail['seamInsetNative'],cfg['beltZ'][1]-detail['seamInsetNative']):
            for angle in np.arange(0,360,detail['threadPitchDegrees']):
                i=len(vertices)
                for zz,aa in [(z-detail['seamHalfWidthNative'],angle),(z+detail['seamHalfWidthNative'],angle),
                              (z+detail['seamHalfWidthNative'],angle+detail['threadDashDegrees']),(z-detail['seamHalfWidthNative'],angle+detail['threadDashDegrees'])]:
                    vertices.append(belt_surface_point(zz,math.radians(aa),cfg['beltExtra']+detail['threadLiftNative'],cfg))
                faces.append((i,i+1,i+2,i+3))
        mesh('Belt / sewn leather borders',vertices,faces,detail.get('stitchMaterial','Leather seam'),bone=bone)


def skirt_layer_point(z,theta,cfg,lift):
    """Fit a textile layer to the actual lining triangles, not a second loft."""
    point=tailored_cloth_point(z,theta,cfg)
    radial=Vector((math.sin(theta),math.cos(theta),0.))
    pad=cfg['garmentConstruction']['foldRayPadNative']
    hit,normal,index,distance=SKIRT_CLOTH_SURFACE.ray_cast(Vector(point)-radial*pad,radial,pad*2)
    assert hit is not None,('Textile layer missed its actual lining',z,theta)
    if cfg.get('tailoredDrape'):
        source=SKIRT_LINING_SKIN
        if source is not None:
            if 'normals' not in source:
                lining=collection('Armor').objects['Skirt / continuous opaque cloth']
                source['normals']=np.asarray([v.normal[:] for v in lining.data.vertices])
            face=source['faces'][index];triangle=source['vertices'][face]
            a=triangle[1]-triangle[0];b=triangle[2]-triangle[0];p=np.asarray(hit)-triangle[0]
            aa,ab,bb,pa,pb=np.dot(a,a),np.dot(a,b),np.dot(b,b),np.dot(p,a),np.dot(p,b)
            determinant=aa*bb-ab*ab;assert determinant>1e-14
            u=(bb*pa-ab*pb)/determinant;v=(aa*pb-ab*pa)/determinant
            bary=np.maximum(0.,np.array([1-u-v,u,v]));bary/=bary.sum()
            # Match the mapped panels' actual vertex-normal offset field.
            # A flat triangle normal points sideways at a sharp cloth turn
            # and can drive the apron through its adjacent outer panel.
            outward=bary@source['normals'][face]
        else:outward=np.asarray(normal)
        if np.dot(outward,np.asarray(radial))<0:outward=-outward
        return np.asarray(hit)+outward*lift
    return np.asarray(hit)+np.asarray(radial)*lift


def sewn_cloth_outline(name,outline,cfg,bone):
    """A narrow textile facing follows the actual overlay, with its skin field."""
    detail=cfg['garmentConstruction'];outline=np.asarray(outline)
    rows=[]
    for i,point in enumerate(outline):
        tangent=outline[(i+1)%len(outline)]-outline[(i-1)%len(outline)]
        outward=np.array([point[0],point[1]-cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-point[2])/cfg['depthSpan'])),0.])
        outward/=np.linalg.norm(outward)
        across=np.cross(outward,tangent);across/=np.linalg.norm(across)
        center=point+outward*detail['overlayEdgeLiftNative']
        rows.append([center-across*detail['overlayEdgeHalfWidthNative'],center+across*detail['overlayEdgeHalfWidthNative']])
    rows.append(rows[0])
    obj=grid(name,rows,'Cloth facing',bone);skin_armor_cloth(obj)


def tailored_belt_inner_tree():
    """The existing closed leather band, queried from inside along an axis."""
    from mathutils.bvhtree import BVHTree
    obj=collection('Armor').objects['Belt / leather']
    evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get());data=evaluated.to_mesh();data.calc_loop_triangles()
    tree=BVHTree.FromPolygons([tuple(evaluated.matrix_world@v.co/S) for v in data.vertices],
        [tuple(t.vertices) for t in data.loop_triangles],all_triangles=True)
    evaluated.to_mesh_clear();return tree


def tailored_tabard_inner_half(z,half,setting,facing):
    """Miter the continuous facing's inset lines in the actual X/Z cut chart."""
    zs=np.asarray(setting['widthZ']);xs=np.asarray(setting['halfWidthsNative'])
    slope=np.diff(xs)/np.diff(zs);intercept=xs[:-1]-slope*zs[:-1]-facing*np.sqrt(1+slope*slope)
    inner_z=[float(zs[0])];inner_x=[float(slope[0]*zs[0]+intercept[0])]
    for i in range(1,len(slope)):
        if abs(slope[i-1]-slope[i])<1e-12:zz=zs[i]
        else:zz=(intercept[i]-intercept[i-1])/(slope[i-1]-slope[i])
        inner_z.append(float(zz));inner_x.append(float(slope[i]*zz+intercept[i]))
    inner_z.append(float(zs[-1]));inner_x.append(float(slope[-1]*zs[-1]+intercept[-1]))
    assert np.all(np.diff(inner_z)>0),'Facing miter reversed the cut chart'
    result=max(half*setting['minimumInnerFraction'],float(np.interp(z,inner_z,inner_x)))
    assert 0<result<half,'Inset facing left the physical cut outline'
    return result


def tailored_tabard_belt_cap(belt,point,side,setting):
    """Continue the real band/lining gap briefly below its lower edge.

    The actual band constrains every point inside its height. A short smooth
    continuation below the edge avoids a cap switching on as a rectangular
    dent. It follows the actual lining's change in depth, not a second loft.
    """
    pad=setting['axisRayPadNative'];span=setting['beltCapLookaheadNative']
    for delta in np.linspace(0,span,setting['beltCapLookaheadSamples']):
        height=point[2]+delta
        inner,_,_,_=belt.ray_cast(Vector((point[0],0,height)),Vector((0,side,0)),pad)
        if inner is None:continue
        depth=side*inner[1]-setting['beltInnerClearanceNative']
        if delta>0:
            here,_,_,_=SKIRT_CLOTH_SURFACE.ray_cast(Vector((point[0],side*pad,point[2])),Vector((0,-side,0)),pad*2)
            above,_,_,_=SKIRT_CLOTH_SURFACE.ray_cast(Vector((point[0],side*pad,height)),Vector((0,-side,0)),pad*2)
            assert here is not None and above is not None,'Belt continuation missed actual lining'
            depth+=side*(here[1]-above[1])
        blend=1-delta/span;blend=blend*blend*(3-2*blend)
        return depth,blend
    return None


def tailored_tabard_inner_support(rows,cfg,setting,panels,belt,side):
    """Fit the actual normal-inward shell at its shifted X/Z support query.

    A stand-off at the outer vertex alone cannot certify an inward Solidify
    shell over a sloping fold: that shell also moves in X/Z. Recompute the
    same mesh vertex normals and constrain the resulting real inner points.
    """
    rows=np.asarray(rows);nr,nc=rows.shape[:2];pad=setting['axisRayPadNative']
    faces=[(r*nc+c,(r+1)*nc+c,(r+1)*nc+c+1,r*nc+c+1) for r in range(nr-1) for c in range(nc-1)]
    thickness=cfg['garmentConstruction']['overlayThicknessNative']
    face_floor=np.full(nr*nc,-math.inf)
    denominator=setting['innerSupportBaryDenominator']
    bary=np.asarray([(i/denominator,j/denominator,1-(i+j)/denominator)
        for i in range(denominator+1) for j in range(denominator+1-i)
        if max(i,j,denominator-i-j)<denominator]+[(1/3,1/3,1/3)])
    for iteration in range(setting['innerSupportIterations']):
        data=bpy.data.meshes.new('Temporary cloth shell normal query')
        data.from_pydata(rows.reshape(-1,3).tolist(),[],faces);data.update()
        data.calc_loop_triangles();triangles=np.asarray([t.vertices[:] for t in data.loop_triangles])
        normals=np.asarray([v.normal[:] for v in data.vertices]).reshape(rows.shape);bpy.data.meshes.remove(data)
        movement=0.
        for r in range(nr):
            for c in range(nc):
                point=rows[r,c]
                if point[2]<setting['innerSupportAboveZ']:continue
                normal=normals[r,c];inner=point-normal*thickness
                origin=Vector((inner[0],side*pad,inner[2]));direction=Vector((0,-side,0))
                required=face_floor[r*nc+c]
                if panels is not None:
                    hit,_,_,_=panels.ray_cast(origin,direction,pad*2)
                    if hit is not None:required=max(required,side*hit[1]+setting['stackGapNative']+side*normal[1]*thickness)
                hit,_,_,_=SKIRT_CLOTH_SURFACE.ray_cast(origin,direction,pad*2)
                if hit is not None:
                    required=max(required,side*hit[1]+setting['liningInnerGapNative']+side*normal[1]*thickness)
                before=side*point[1];depth=max(before,required)
                if belt is not None:
                    cap=tailored_tabard_belt_cap(belt,point,side,setting)
                    if cap is not None:
                        maximum,blend=cap
                        depth=max(required,depth*(1-blend)+min(depth,maximum)*blend)
                point[1]=side*depth;movement=max(movement,abs(depth-before))
        # Vertices alone do not bound a curved source ridge between them.
        # Sample each actual inner triangle near the root and lift all of its
        # corners by the worst measured deficit; retain that required floor
        # through subsequent normal/cap iterations.
        flat_rows=rows.reshape(-1,3);inner=flat_rows-normals.reshape(-1,3)*thickness
        raises=np.zeros(len(flat_rows))
        for tri in triangles:
            points=inner[tri]
            if points[:,2].max()<setting['innerSupportFaceAboveZ']:continue
            deficit=0.
            for point in bary@points:
                origin=Vector((point[0],side*pad,point[2]));direction=Vector((0,-side,0))
                for tree,gap in ((panels,setting['stackGapNative']),(SKIRT_CLOTH_SURFACE,setting['liningInnerGapNative'])):
                    if tree is None:continue
                    hit,_,_,_=tree.ray_cast(origin,direction,pad*2)
                    if hit is not None:
                        deficit=max(deficit,side*(hit[1]-point[1])+gap+setting['innerSupportSampleMarginNative'])
            if deficit>0:raises[tri]=np.maximum(raises[tri],deficit)
        if raises.max()>0:
            flat_rows[:,1]+=side*raises
            active=raises>0;face_floor[active]=np.maximum(face_floor[active],side*flat_rows[active,1])
            movement=max(movement,float(raises.max()))
        if movement<setting['innerSupportConvergenceNative']:break
    conflicts=[]
    if belt is not None:
        for point in rows.reshape(-1,3):
            if point[2]<setting['innerSupportAboveZ']:continue
            hit,_,_,_=belt.ray_cast(Vector((point[0],0,point[2])),Vector((0,side,0)),pad)
            if hit is not None:
                maximum=side*hit[1]-setting['beltInnerClearanceNative']
                if side*point[1]>maximum+setting['innerSupportConvergenceNative']:
                    conflicts.append(dict(point=point.tolist(),requiredOuterDepth=float(side*point[1]),maximumUnderBelt=float(maximum)))
    REPORT.setdefault('garmentConstructionDiagnostics',{})['front' if side>0 else 'rear']={
        'innerShellSupportIterations':iteration+1,'maximumFinalAxisAdjustmentNative':movement,
        'actualRootBoundsConflicts':len(conflicts),'rootBoundsConflictExamples':conflicts[:8]}
    return rows


def tailored_tabard_rows(cfg,angle,setting):
    """Cut a broad straight-sided tabard over the real source cloth stack.

    Its free portion bridges the narrow pleats instead of reproducing every
    under-fold. The root still tucks into the actual sagged belt. All support
    queries use the generated lining/panels; skinning keeps their full field.
    """
    from mathutils.bvhtree import BVHTree
    detail=cfg['garmentConstruction'];drape=cfg['tailoredDrape']
    side=1 if math.cos(math.radians(angle))>=0 else -1;centre=0. if side>0 else math.pi
    points=[];faces=[];depsgraph=bpy.context.evaluated_depsgraph_get()
    for obj in collection('Armor').objects:
        if not obj.name.startswith('Skirt / overlapping outer panel '):continue
        evaluated=obj.evaluated_get(depsgraph);data=evaluated.to_mesh();data.calc_loop_triangles();offset=len(points)
        points.extend([tuple(evaluated.matrix_world@v.co/S) for v in data.vertices])
        faces.extend([tuple(offset+i for i in tri.vertices) for tri in data.loop_triangles]);evaluated.to_mesh_clear()
    panels=BVHTree.FromPolygons(points,faces,all_triangles=True) if faces else None
    rows=[];pad=setting['axisRayPadNative'];belt=tailored_belt_inner_tree() if setting.get('actualBeltRootCap') else None
    for z in np.linspace(setting['tipZ'],setting['rootZ'],detail['overlayRows']):
        half=float(np.interp(z,setting['widthZ'],setting['halfWidthsNative']))
        qs=np.linspace(-1,1,detail['overlayColumns'])
        if setting.get('edgeAlignedFacing'):
            inner=tailored_tabard_inner_half(z,half,setting,detail['overlayCut']['facingWidthNative'])/half
            segments=setting['facingSegments'];middle=detail['overlayColumns']-2*segments
            assert segments>0 and middle>=3
            qs=np.concatenate((np.linspace(-1,-inner,segments+1),np.linspace(-inner,inner,middle)[1:-1],np.linspace(inner,1,segments+1)))
        axis=skirt_radius(z,centre);radius=abs(axis[1]);raw=[];required=[];lining_depth=[]
        for q in qs:
            local_x=half*q;theta=centre+math.asin(float(np.clip(local_x/radius,-.95,.95)))
            actual_z=skirt_waist_height(float(z),theta,cfg)
            origin=Vector((side*local_x,side*pad,actual_z));direction=Vector((0,-side,0))
            hit,_,_,_=SKIRT_CLOTH_SURFACE.ray_cast(origin,direction,pad*2)
            assert hit is not None,('Tailored tabard missed actual lining',z,q)
            lift=setting.get('freeLiftNative',detail['overlayLiftNative'])
            belt_bottom=skirt_waist_height(cfg['beltZ'][0],theta,cfg)
            lo,hi=drape['apronRootFadeFromBeltBottomNative']
            tuck=float(np.clip((actual_z-belt_bottom-lo)/(hi-lo),0,1));tuck=tuck*tuck*(3-2*tuck)
            lift=lift*(1-tuck)+drape['apronRootLiftNative']*tuck
            # Keep the physical cut chart's X/Z coordinates exact. Offsetting
            # along a rapidly changing source normal also shifts Z; at the
            # dense root rows that can reverse row order and fold the overlay
            # through its otherwise correctly sampled support surfaces.
            position=np.asarray(hit).copy();position[1]+=side*lift
            raw.append(position);lining_depth.append(side*hit[1])
            support=side*position[1]
            if panels is not None:
                outer,_,_,_=panels.ray_cast(origin,direction,pad*2)
                if outer is not None:
                    support=max(support,side*outer[1]+detail['overlayThicknessNative']+setting['stackGapNative'])
            required.append(support)
        raw=np.asarray(raw);lo,hi=setting['flatBlendZ']
        flat=1-float(np.clip((z-lo)/(hi-lo),0,1));flat=flat*flat*(3-2*flat)
        row_depth=max(required);row=[]
        for q,position,support,underlay in zip(qs,raw,required,lining_depth):
            target=position.copy();target[0]=side*half*q
            progress=(z-setting['tipZ'])/(setting['rootZ']-setting['tipZ'])
            wrinkle=setting.get('longitudinalBendNative',0.)*math.sin(math.pi*progress)*(.5+.5*math.cos(math.pi*q))
            target[1]=side*(row_depth+setting['camberNative']*(1-q*q)*(half/max(setting['halfWidthsNative']))**2+wrinkle)
            target[2]=skirt_waist_height(float(z),centre+math.asin(float(np.clip(half*q/radius,-.95,.95))),cfg)
            point=position*(1-flat)+target*flat
            # A sewn panel can bend along its length, but cannot float away
            # from the actual underlay to preserve an idealized flat plane.
            layer_depth=min(side*point[1],underlay+setting['maximumAxisGapNative'])
            point[1]=side*max(layer_depth,support)
            if panels is not None:
                # The final root/flat blend shifts X/Z from the original ray.
                # Re-query the evaluated real stack at the resulting point;
                # checking only the pre-blend lining chart misses root folds.
                origin=Vector((point[0],side*pad,point[2]));direction=Vector((0,-side,0))
                outer,_,_,_=panels.ray_cast(origin,direction,pad*2)
                if outer is not None:
                    point[1]=side*max(side*point[1],side*outer[1]+detail['overlayThicknessNative']+setting['stackGapNative'])
            if belt is not None:
                cap=tailored_tabard_belt_cap(belt,point,side,setting)
                if cap is not None:
                    maximum,blend=cap;depth=side*point[1]
                    point[1]=side*(depth*(1-blend)+min(depth,maximum)*blend)
            row.append(point)
        rows.append(row)
    return tailored_tabard_inner_support(rows,cfg,setting,panels,belt,side) if setting.get('innerSupportIterations') else np.asarray(rows)


def pointed_skirt_overlays(cfg,bone):
    """The drawn front/rear pointed pieces are cloth, not rigid metal shields."""
    detail=cfg['garmentConstruction']
    cut=detail.get('overlayCut')
    for label,angle in zip(detail['overlayNames'],detail['overlayAnglesDegrees']):
        rows=[]
        tabard=detail.get('tailoredTabardSurface')
        for t in ([] if tabard else np.linspace(0,1,detail['overlayRows'])):
            width=math.radians(detail['overlayHalfArcDegrees'])*(detail['overlayTipHalfWidthFactor']+(1-detail['overlayTipHalfWidthFactor'])*min(1.,t/detail['overlayShoulderProgress']))
            z=detail['overlayZ'][0]*(1-t)+detail['overlayZ'][1]*t
            if cut:
                # The broad cloth panel is tucked more narrowly under the
                # upper plates. Widen its visible body below the inner tips,
                # rather than moving those tips or the underlying armor.
                lo,hi=cut['upperWidthFadeZ'];u=float(np.clip((z-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
                width=width*(1-u)+math.radians(cut['upperHalfArcDegrees'])*u
            row=[]
            for q in np.linspace(-1,1,detail['overlayColumns']):
                theta=math.radians(angle)+q*width
                lift=detail['overlayLiftNative']
                if cfg.get('tailoredDrape'):
                    drape=cfg['tailoredDrape'];lift+=drape['apronWrinkleAmplitudeNative']*(.5+.5*math.sin(math.tau*drape['apronWrinkleCycles']*q+t))*math.sin(math.pi*t)
                    if 'apronRootLiftNative' in drape:
                        actual_z=skirt_waist_height(z,theta,cfg);belt_bottom=skirt_waist_height(cfg['beltZ'][0],theta,cfg)
                        lo,hi=drape['apronRootFadeFromBeltBottomNative'];u=float(np.clip((actual_z-belt_bottom-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
                        lift=lift*(1-u)+drape['apronRootLiftNative']*u
                row.append(skirt_layer_point(z,theta,cfg,lift))
            rows.append(row)
        rows=tailored_tabard_rows(cfg,angle,tabard) if tabard else np.asarray(rows)
        obj=grid('Skirt / pointed '+label+' overlay',rows,'Skirt cloth',bone)
        skin_armor_cloth(obj)
        shell=obj.modifiers.new('Sewn pointed overlay thickness','SOLIDIFY')
        shell.thickness=detail['overlayThicknessNative']*S;shell.offset=-1
        if cfg.get('tailoredDrape',{}).get('facingConstruction')=='integrated':
            obj.data.materials.append(MATERIALS['Cloth facing']);obj['integratedHemFacing']=True
            nc=detail['overlayColumns'];nr=detail['overlayRows']
            for poly in obj.data.polygons:
                r=poly.index//(nc-1);c=poly.index%(nc-1)
                if tabard and tabard.get('edgeAlignedFacing'):
                    if r==0 or c<tabard['facingSegments'] or c>=nc-1-tabard['facingSegments']:poly.material_index=1
                elif cut:
                    point=rows[r:r+2,c:c+2].mean(axis=(0,1))
                    def edge_distance(a,b):
                        delta=b-a;length=float(np.dot(delta,delta))
                        u=float(np.clip(np.dot(point-a,delta)/max(length,1e-16),0,1))
                        return float(np.linalg.norm(point-(a+delta*u)))
                    distance=min(edge_distance(rows[r,0],rows[r+1,0]),
                                 edge_distance(rows[r,-1],rows[r+1,-1]))
                    if r==0 or distance<=cut['facingWidthNative']:poly.material_index=1
                elif r==0 or c in (0,nc-2):poly.material_index=1
            continue
        outline=np.concatenate((rows[0],rows[1:,-1],rows[-1,-2::-1],rows[-2:0:-1,0]))
        sewn_cloth_outline('Skirt / '+label+' overlay sewn edge',outline,cfg,bone)


def overlapping_skirt_panels(cfg,bone):
    """Sewn overlapping outer panels retain an uninterrupted opaque lining."""
    detail=cfg['garmentConstruction']['outerPanels']
    if cfg.get('tailoredDrape',{}).get('facingConstruction')=='integrated':
        return mapped_skirt_panels(cfg,bone)
    count=detail['count'];width=math.pi/count+math.radians(detail['overlapHalfAngleDegrees'])
    for index in range(count):
        center=math.tau*(index+.5)/count;rows=[]
        for t in np.linspace(0,1,detail['rows']):
            row=[]
            for q in np.linspace(-1,1,detail['columns']):
                angle=center+q*width
                low=tailored_skirt_hem(angle,cfg)+detail['hemInsetNative']
                z=low*(1-t)+cfg['garmentConstruction']['overlayZ'][1]*t
                lift=detail['liftNative']+q*detail['overlapStepNative']
                if cfg.get('tailoredDrape'):
                    lo,hi=cfg['tailoredDrape']['outerWaistLiftFadeZ'];u=float(np.clip((z-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
                    lift=lift*(1-u)+cfg['tailoredDrape']['outerWaistLiftNative']*u
                row.append(skirt_layer_point(z,angle,cfg,lift))
            rows.append(row)
        rows=np.asarray(rows);name='Skirt / overlapping outer panel '+str(index)
        obj=grid(name,rows,'Skirt cloth',bone);skin_armor_cloth(obj)
        shell=obj.modifiers.new('Overlapping sewn textile thickness','SOLIDIFY')
        shell.thickness=detail['thicknessNative']*S;shell.offset=-1
        if cfg.get('tailoredDrape'):
            # Flat hem and overlap facings avoid a hooked ribbon corner.
            faces=[];points=[]
            def strip(array):
                array=np.asarray(array);nr,nc=array.shape[:2];offset=len(points);points.extend(array.reshape(-1,3))
                faces.extend((offset+r*nc+c,offset+(r+1)*nc+c,offset+(r+1)*nc+c+1,offset+r*nc+c+1)
                             for r in range(nr-1) for c in range(nc-1))
            lower=[];upper=[]
            for j in range(len(rows[0])):
                p=rows[0,j];z=p[2]+cfg['tailoredDrape']['hemFacingWidthNative']
                q=np.array([np.interp(z,rows[:,j,2],rows[:,j,k]) for k in range(3)])
                n,_=skirt_surface_frame(p,cfg);lower.append(p+n*detail['edgeLiftNative'])
                n,_=skirt_surface_frame(q,cfg);upper.append(q+n*detail['edgeLiftNative'])
            strip([lower,upper]);vertical=[]
            for row in rows:
                p=row[-1];along=p-row[-2];along/=np.linalg.norm(along);n,_=skirt_surface_frame(p,cfg)
                vertical.append([p-along*detail['edgeHalfWidthNative']*2+n*detail['edgeLiftNative'],p+n*detail['edgeLiftNative']])
            strip(vertical)
            edge=mesh(name+' / faced seam',points,faces,'Cloth facing',bone=bone);skin_armor_cloth(edge)
            continue
        # Lower and visible overlap edge are faced with cloth, not metal wire.
        path=np.concatenate((rows[0],rows[1:,-1]))
        stitch=[]
        for k,point in enumerate(path):
            normal,tangent=skirt_surface_frame(point,cfg)
            along=path[min(k+1,len(path)-1)]-path[max(0,k-1)]
            across=np.cross(normal,along);across/=np.linalg.norm(across)
            width=(cfg['tailoredDrape']['hemFacingWidthNative']*.5 if cfg.get('tailoredDrape') and k<len(rows[0]) else detail['edgeHalfWidthNative'])
            stitch.append([point+normal*detail['edgeLiftNative']-across*width,
                           point+normal*detail['edgeLiftNative']+across*width])
        edge=grid(name+' / faced seam',stitch,'Cloth facing',bone);skin_armor_cloth(edge)


def mapped_skirt_panels(cfg,bone):
    """Cut panels from the lining chart, retaining exact vertices and diagonals.

    Transferring only interpolated weights to an unrelated grid does not retain
    the same skinned triangle under multi-bone deformation. Here the layer has
    identical source corners and triangles; its small physical offset follows
    the same complete weights. Hem/overlap facings are actual material faces.
    """
    detail=cfg['garmentConstruction']['outerPanels'];drape=cfg['tailoredDrape']
    source=SKIRT_LINING_SKIN;lining=collection('Armor').objects['Skirt / continuous opaque cloth']
    columns=cfg['columns'];count=detail['count'];assert columns%count==0
    per=columns//count;extra=drape['panelOverlapSourceColumns']
    panel_top=detail.get('separatePanelConstruction',{}).get('upperSourceZNative',cfg['garmentConstruction']['overlayZ'][1])
    top=1+int((panel_top-cfg['z'][0])/(cfg['z'][1]-cfg['z'][0])*(cfg['rows']-1))
    chart=drape.get('sourceHemChart')
    if chart:
        top=max(i for i,z in enumerate(source['rowNominalZ']) if z<=panel_top)
    normals=np.asarray([v.normal[:] for v in lining.data.vertices]);vertices=source['vertices']
    root=drape.get('actualBeltRootTuck');belt=tailored_belt_inner_tree() if root else None
    for panel in range(count):
        schedule=drape.get('outerHemSourceRows')
        start=(int(schedule[panel]) if schedule is not None else 0)
        if schedule is not None:
            assert len(schedule)==count and 0<=start<top,('Invalid mapped hem row schedule',panel,start)
        if chart:assert start in chart['cutSourceRows'],('Cut must start on an actual faced source row',panel,start)
        phase=detail.get('phaseSourceColumns',0)
        cols=[c%columns for c in range(panel*per-extra+phase,(panel+1)*per+extra+phase+1)]
        indices=[r*columns+c for r in range(start,top+1) for c in cols]
        lookup={src:i for i,src in enumerate(indices)}
        faces=[tuple(lookup[int(i)] for i in tri) for tri in source['faces'] if all(int(i) in lookup for i in tri)]
        points=[]
        for r in range(start,top+1):
            for j,c in enumerate(cols):
                index=r*columns+c;point=vertices[index];q=2*j/(len(cols)-1)-1
                lift=detail['liftNative']+q*detail['overlapStepNative']
                lap=detail.get('separatePanelConstruction')
                if lap:
                    # The cut pieces retain their exact lining triangles and
                    # weights. Only their normal stand-off changes: a shallow
                    # turned free edge exposes the sewn lap over its neighbour.
                    edge=float(np.clip((j-(len(cols)-1-lap['edgeTurnColumns']))/lap['edgeTurnColumns'],0,1))
                    edge=edge*edge*(3-2*edge)
                    lift+=lap['edgeTurnLiftNative']*edge
                lo,hi=drape['outerWaistLiftFadeZ'];u=float(np.clip((point[2]-lo)/(hi-lo),0,1));u=u*u*(3-2*u)
                root_lift=(lap['rootLiftNative']+q*lap['rootOverlapStepNative'] if lap else drape['outerWaistLiftNative'])
                lift=lift*(1-u)+root_lift*u
                if belt is not None:
                    side=1 if point[1]>=0 else -1
                    for _ in range(2):
                        target=point+normals[index]*lift
                        inner,_,_,_=belt.ray_cast(Vector((target[0],0,target[2])),Vector((0,side,0)),root['axisRayPadNative'])
                        if inner is None:break
                        reserve=lap['beltStackReserveNative'] if lap else root['stackReserveNative']
                        allowable=side*inner[1]-reserve-side*point[1]
                        if side*normals[index,1]>1e-6:lift=max(root['minimumLiftNative'],min(lift,allowable/(side*normals[index,1])))
                points.append(point+normals[index]*lift)
        obj=mesh('Skirt / overlapping outer panel '+str(panel),points,faces,'Skirt cloth',bone=bone)
        obj['sourceClothVertexMap']=json.dumps(indices,separators=(',',':'))
        if schedule is not None:obj['sourceClothHemRow']=start
        obj['integratedHemFacing']=True;obj.data.materials.append(MATERIALS['Cloth facing'])
        for poly in obj.data.polygons:
            rows=[int(i)//len(cols) for i in poly.vertices];js=[int(i)%len(cols) for i in poly.vertices]
            hem_rows=1 if chart else drape['hemFacingSourceRows']
            facing_columns=detail.get('separatePanelConstruction',{}).get('facingColumns',1)
            if max(rows)<=hem_rows or min(js)>=len(cols)-1-facing_columns:poly.material_index=1
        skin_armor_cloth(obj)
        shell=obj.modifiers.new('Overlapping sewn textile thickness','SOLIDIFY')
        shell.thickness=detail['thicknessNative']*S;shell.offset=-1
        if detail.get('separatePanelConstruction'):
            shell.use_even_offset=False
            shell.material_offset_rim=1
            obj['separateSewnPanel']=panel


def skirt_surface_frame(point,cfg):
    """Normal of the smooth elliptical support, independent of the plate bevel."""
    z=point[2];t=max(0.,(cfg['z'][1]-z)/cfg['depthSpan'])
    cy=cfg['centerY']*math.exp(-cfg['taperRate']*t)
    rx=cfg['baseRadii'][0]+cfg['radiusGrowth'][0]*t+cfg['clothClearance']
    ry=cfg['baseRadii'][1]+cfg['radiusGrowth'][1]*t+cfg['depthBulge']*(1-math.exp(-cfg['taperRate']*t))+cfg['clothClearance']
    if cfg.get('bodyFittedWaist') and SKIRT_BODY_FIT is not None:
        theta=math.atan2(point[0],point[1]-cy);delta=math.tau/SKIRT_BODY_FIT['columns']
        center=skirt_radius(z,theta);extra=float(np.linalg.norm(point[:2]-[0,cy])-np.linalg.norm(center[:2]-[0,cy]))
        horizontal=skirt_radius(z,theta+delta,extra)-skirt_radius(z,theta-delta,extra)
        dz=(cfg['bodyFittedWaist']['zRange'][1]-cfg['bodyFittedWaist']['zRange'][0])/(cfg['bodyFittedWaist']['rows']-1)
        vertical=skirt_radius(z+dz,theta,extra)-skirt_radius(z-dz,theta,extra)
        normal=np.cross(vertical,horizontal)
        if np.dot(normal,[math.sin(theta),math.cos(theta),0])<0:normal=-normal
    else:normal=np.array([point[0]/(rx*rx),(point[1]-cy)/(ry*ry),0.])
    normal/=np.linalg.norm(normal)
    tangent=np.cross(normal,[0.,0.,1.]);tangent/=np.linalg.norm(tangent)
    return normal,tangent


def skirt_suspension_rivet(name,center,normal,tangent,cfg,bone,radius=None):
    """A small closed fastener is oriented to the side attachment, not world Y."""
    detail=cfg['garmentConstruction'];radius=detail['rivetRadiusNative'] if radius is None else radius
    up=np.cross(normal,tangent);vertices=[]
    for height in (0.,detail['rivetHeightNative']):
        vertices.extend(center+normal*height+radius*(tangent*math.cos(a)+up*math.sin(a))
                        for a in np.linspace(0,math.tau,detail['rivetColumns'],endpoint=False))
    n=detail['rivetColumns'];faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    obj=mesh(name,vertices,faces,'Edge',bone=bone)
    obj['skirtAttachmentRole']='Closed rivet on the actual short suspension tab'


def skirt_suspension_tabs(cfg,top_leaves,bone):
    """Two short leather attachments join the belt to each upper tasset."""
    detail=cfg['garmentConstruction']
    for side,leaf in top_leaves.items():
        actual_plate=None
        if cfg.get('sculptedPlates'):
            from mathutils.bvhtree import BVHTree
            bpy.context.view_layer.update();obj=collection('Armor').objects[f'Hip {side} / curved leaf 0']
            data=bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()));data.calc_loop_triangles()
            actual_plate=BVHTree.FromPolygons([tuple(obj.matrix_world@v.co/S) for v in data.vertices],
                [tuple(t.vertices) for t in data.loop_triangles],all_triangles=True);bpy.data.meshes.remove(data)
        for j,q in enumerate(detail['hangerLeafAcross']):
            anchor=lower_grid_point(leaf,detail['hangerLeafProgress'],q)
            normal,_=skirt_surface_frame(anchor,cfg)
            dt=1/(len(leaf)-1);dq=2/(len(leaf[0])-1);t=detail['hangerLeafProgress']
            along=lower_grid_point(leaf,t+dt,q)-lower_grid_point(leaf,t-dt,q)
            across=lower_grid_point(leaf,t,q+dq)-lower_grid_point(leaf,t,q-dq)
            leaf_normal=np.cross(across,along);leaf_normal/=np.linalg.norm(leaf_normal)
            if np.dot(leaf_normal,normal)<0:leaf_normal=-leaf_normal
            normal=leaf_normal
            half=(0. if cfg.get('sculptedPlates') else ARMOR_PROFILE['geometry']['general']['plateThickness']*.5)
            end=anchor+normal*(half+detail['hangerPlateClearanceNative'])
            cy=cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-anchor[2])/cfg['depthSpan']))
            theta=math.atan2(anchor[0],anchor[1]-cy)
            start=belt_surface_point(detail['hangerTopZ'],theta,detail['hangerTopExtraNative'],cfg)
            rows=[]
            for t in np.linspace(0,1,detail['hangerRows']):
                point=end*(1-t)+start*t;normal,tangent=skirt_surface_frame(point,cfg)
                rows.append([point+tangent*u*detail['hangerHalfWidthNative'] for u in np.linspace(-1,1,detail['hangerColumns'])])
            rows=np.asarray(rows);name=f'Hip {side} / belt suspension tab {j}'
            obj=grid(name,rows,'Leather',bone)
            obj['skirtAttachmentRole']='Short leather belt-to-upper-tasset suspension'
            shell=obj.modifiers.new('Suspension leather thickness','SOLIDIFY')
            shell.thickness=detail['hangerThicknessNative']*S;shell.offset=-1
            for k,sign in enumerate((-1,1)):
                stitch=[]
                for row in rows:
                    center=row[len(row)//2];normal,tangent=skirt_surface_frame(center,cfg)
                    point=center+tangent*sign*(detail['hangerHalfWidthNative']-detail['hangerStitchInsetNative'])+normal*detail['hangerStitchLiftNative']
                    stitch.append([point-tangent*detail['hangerStitchHalfWidthNative'],point+tangent*detail['hangerStitchHalfWidthNative']])
                grid(f'Hip {side} / suspension stitch {j} {k}',stitch,'Leather seam',bone)
            center=end+(start-end)*(detail['rivetFromTabEndNative']/np.linalg.norm(start-end))
            normal=leaf_normal;tangent=np.cross(normal,[0.,0.,1.]);tangent/=np.linalg.norm(tangent)
            if actual_plate is not None:
                pad=cfg['sculptedPlates']['attachmentProbeNative']
                hit,n,index,distance=actual_plate.ray_cast(Vector(center+leaf_normal*pad),Vector(-leaf_normal),pad*2)
                if hit is None:hit,n,index,distance=actual_plate.find_nearest(Vector(center))
                normal=np.asarray(n)
                if np.dot(normal,leaf_normal)<0:normal=-normal
                # Seat the head on the outer face, rather than retaining an
                # independently interpolated point inside a thin/bevelled shell.
                center=np.asarray(hit)+normal*detail['hangerPlateClearanceNative']
                tangent=np.cross(normal,[0.,0.,1.]);tangent/=np.linalg.norm(tangent)
            skirt_suspension_rivet(f'Hip {side} / suspension rivet {j}',center,normal,tangent,cfg,bone)


def sculpted_hip_chart(side,tier,cfg,support_reference=False,progress_values=None):
    from dark_seducer_plate_chart import get_plate_grid_shape
    detail=cfg['sculptedPlates']
    cut=(detail['supportReferenceTiers'][tier] if support_reference and detail.get('supportReferenceTiers')
         else detail['tiers'][tier])
    rows,columns=get_plate_grid_shape(detail,tier,support_reference=support_reference)
    center=side*(math.pi/2-cut['sideSweep']);chart_rows=[]
    if cut.get('authoredChart') and not support_reference:
        from dark_seducer_plate_chart import load_authored_chart, cut_definition, cut_progress
        schedule=(cut_progress(cut_definition(detail,tier)) if progress_values is None
                  else np.asarray(progress_values,dtype=float))
        values,review=load_authored_chart(detail,tier,schedule)
        q=np.linspace(-1.,1.,columns)
        result=np.stack((center+side*values[:,:,0],values[:,:,1],
            np.broadcast_to(schedule[:,None],values.shape[:2]),
            np.broadcast_to(q[None,:],values.shape[:2])),axis=-1)
        REPORT.setdefault('authoredPlateCharts',{})[f'{side}/{tier}']=review
        return result
    schedule=np.linspace(0.,1.,rows) if progress_values is None else np.asarray(progress_values,dtype=float)
    assert schedule.shape==(rows,) and np.all(np.diff(schedule)>0.) and schedule.min()>=0. and schedule.max()<=1.
    for t in schedule:
        left=hip_leaf_bezier(t,cut['leftBoundary']);right=hip_leaf_bezier(t,cut['rightBoundary'])
        if cut.get('freeContour') and not support_reference:
            # The root patch retains its exact existing chart/attachment
            # coordinates. Only the freely hanging convex/concave margins
            # change; the old support field remains separately reproducible.
            sculpt=cut['freeContour'];lo,hi=sculpt['rootFadeProgress']
            blend=float(np.clip((t-lo)/(hi-lo),0.,1.));blend=blend*blend*(3-2*blend)
            left=left+hip_leaf_bezier(t,sculpt['leftDelta'])*blend
            right=right+hip_leaf_bezier(t,sculpt['rightDelta'])*blend
        if t==0. or t==1.:
            # Keep a tiny real end width so the inward shell closes
            # cleanly without duplicate pole vertices or zero-area faces.
            left=left.copy();right=right.copy()
            left[0]-=detail['endHalfAngle'];right[0]+=detail['endHalfAngle']
        row=[]
        for q in np.linspace(-1.,1.,columns):
            chart=left*(1-q)*.5+right*(1+q)*.5
            row.append((center+side*chart[0],chart[1],t,q))
        chart_rows.append(row)
    return np.asarray(chart_rows)


class HipClosedNestingSurface:
    """One actual upper shell, shared by fitting queries and exact contacts."""
    def __init__(self,tree,contact_pack):
        self.tree=tree;self.contact_pack=contact_pack

    def ray_cast(self,*args,**kwargs):return self.tree.ray_cast(*args,**kwargs)
    def find_nearest(self,*args,**kwargs):return self.tree.find_nearest(*args,**kwargs)


def hip_closed_nesting_surface(side,tier,rows,cfg):
    """Read the real closed upper shell through the existing plate generator.

    The temporary object has no bone/pose modifier. Its SOLIDIFY construction
    is exactly the one later baked for the delivered authoring leaf, including
    the inner face and acute cut walls that a front-only chart cannot see.
    """
    from mathutils.bvhtree import BVHTree
    from armor_mesh_contacts import pack
    proxy=concept_hip_plate(f'Hip {side} / nesting shell probe {tier}',rows,None,side,cfg)
    raw=proxy.data
    try:
        bpy.context.view_layer.update()
        evaluated=proxy.evaluated_get(bpy.context.evaluated_depsgraph_get())
        data=evaluated.to_mesh()
        try:
            data.calc_loop_triangles()
            points=[tuple(evaluated.matrix_world@vertex.co/S) for vertex in data.vertices]
            faces=[tuple(triangle.vertices) for triangle in data.loop_triangles]
            assert len(points)==2*rows.shape[0]*rows.shape[1], 'Expected the actual paired closed hip shell'
            tree=BVHTree.FromPolygons(points,faces,all_triangles=True)
            contact_pack=pack([{'name':f'Actual closed upper leaf {side}/{tier}',
                               'triangles':np.asarray(points)[np.asarray(faces,dtype=int)]}])
            surface=HipClosedNestingSurface(tree,contact_pack)
            counts={'actualUpperClosedVertices':len(points),'actualUpperClosedTriangles':len(faces),
                    'actualUpperClosedZRangeNative':[min(p[2] for p in points),max(p[2] for p in points)]}
        finally:evaluated.to_mesh_clear()
    finally:
        bpy.data.objects.remove(proxy,do_unlink=True)
        if raw.users==0:bpy.data.meshes.remove(raw)
    return surface,counts


def hip_closed_boundary_inset(surface,point,direction,pad,setting):
    """Protect near-miss cut edges using distances to that same actual shell.

    Conservative distance tracing finds the first approach to a small physical
    trim envelope, even where a horizontal ray misses a wall's silhouette.
    This does not certify the lower shell/trim interiors or BODY clearance;
    those remain whole-geometry checks after construction.
    """
    reserve=setting.get('boundaryClearanceNative',0.)
    if reserve<=0:return 0.,0,False
    tolerance=setting['traceToleranceNative'];maximum=setting['maximumTraceIterations']
    margin=setting['traceSafetyNative']
    assert reserve>tolerance>0 and maximum>0 and margin>=0
    travel=0.;origin=np.asarray(point)-direction*pad
    for iteration in range(maximum):
        nearest,_,_,distance=surface.find_nearest(Vector(origin+direction*travel))
        assert nearest is not None, 'Closed nesting distance query missed its real shell'
        step=float(distance)-reserve
        if step<=tolerance:
            return min(0.,travel-pad-margin),iteration+1,False
        if travel+step>=pad:
            return 0.,iteration+1,False
        travel+=step
    # Keep the last conservative inner position if a tangent approach reaches
    # the configured iteration bound. Report it; never infer a fit PASS here.
    return min(0.,travel-pad-margin),maximum,True


def hip_nesting_direction(points,cfg):
    points=np.asarray(points,dtype=float)
    center=cfg['centerY']*np.exp(-cfg['taperRate']*np.maximum(0.,(cfg['z'][1]-points[...,2])/cfg['depthSpan']))
    direction=points.copy();direction[...,1]-=center;direction[...,2]=0.
    return direction/np.maximum(np.linalg.norm(direction,axis=-1,keepdims=True),1e-12)


def hip_actual_nesting_samples(rows,side,tier,cfg,setting,z_range,upper_surface):
    """Sample actual lower core/trim and map constraints to its source grid.

    Core front/inner vertices retain their real paired source index. Actual
    closed triangle samples retain their contributing source corners. Trim is
    constructed by the ordinary rim/inlay owners and mapped to the nearest
    actual front triangle, rather than to an unrelated support loft.
    """
    from mathutils.bvhtree import BVHTree
    from armor_mesh_contacts import pack,intersections
    before=set(collection('Armor').objects);created=[];samples=[];contact_rows=[];contact_maps={}
    try:
        core=concept_hip_plate(f'Hip {side} / nesting lower core probe {tier}',rows,None,side,cfg)
        if setting.get('includeTrim'):
            name=f'Hip {side} / leaf {tier} nesting support probe'
            lower_leaf_rims(name,rows,None,cfg['tassetRimRadius'])
            lower_leaf_ornament(name,rows,None,cfg)
        created=list(set(collection('Armor').objects)-before)
        bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
        evaluated=core.evaluated_get(graph);data=evaluated.to_mesh()
        try:
            data.calc_loop_triangles()
            points=np.asarray([evaluated.matrix_world@v.co/S for v in data.vertices])
            triangles=np.asarray([t.vertices[:] for t in data.loop_triangles],dtype=int)
            count=rows.shape[0]*rows.shape[1]
            assert len(points)==2*count, 'Expected the real lower paired shell'
            front_triangles=triangles[np.max(triangles,axis=1)<count]
            front=BVHTree.FromPolygons(points[:count].tolist(),front_triangles.tolist(),all_triangles=True)
        finally:evaluated.to_mesh_clear()
        bary=np.asarray(setting['triangleBarycentrics'],dtype=float)
        assert bary.ndim==2 and bary.shape[1]==3 and np.all(bary>=0.) and np.all(abs(bary.sum(axis=1)-1)<1e-10)
        low,high=z_range
        for obj in created:
            evaluated=obj.evaluated_get(graph);data=evaluated.to_mesh()
            try:
                data.calc_loop_triangles()
                values=np.asarray([evaluated.matrix_world@v.co/S for v in data.vertices])
                faces=np.asarray([t.vertices[:] for t in data.loop_triangles],dtype=int)
                is_core=obj==core
                contact_rows.append({'name':obj.name,'triangles':values[faces]})
                contact_maps[obj.name]=(is_core,faces.copy())
                def retain(point,indices=None):
                    if not low<=point[2]<=high:return
                    if indices is None:
                        nearest,_,index,_=front.find_nearest(Vector(point))
                        assert nearest is not None, 'Actual trim missed the real lower front grid'
                        indices=front_triangles[index]
                    samples.append((point,np.unique(np.asarray(indices,dtype=int)%count)))
                for index,point in enumerate(values):retain(point,[index%count] if is_core else None)
                for face in faces:
                    tri=values[face]
                    if tri[:,2].max()<low or tri[:,2].min()>high:continue
                    for weights in bary:
                        retain(weights@tri,face[weights>0] if is_core else None)
            finally:evaluated.to_mesh_clear()
        # Positive gaps at a finite barycentric set do not prove an entire
        # triangle clear: its chord can cross a thin upper cut wall between
        # those samples. Reuse the exact canonical intersection owner and add
        # each real lower-triangle crossing as a source-corner constraint.
        hits,_,_=intersections(upper_surface.contact_pack,pack(contact_rows),
            ARMOR_PROFILE['constructionChecks']['crossingEpsilonNative'])
        witness_examples=[]
        for hit in hits:
            point=np.asarray(hit['midpointNative'],dtype=float)
            is_core,faces=contact_maps[hit['bObject']]
            if is_core:indices=faces[hit['bTriangle']]%count
            else:
                nearest,_,index,_=front.find_nearest(Vector(point))
                assert nearest is not None, 'Actual trim crossing missed its own front grid'
                indices=front_triangles[index]
            samples.append((point,np.unique(indices)))
            if len(witness_examples)<ARMOR_PROFILE['fitChecks']['maxExamples']:
                witness_examples.append({'object':hit['bObject'],'actualTriangle':hit['bTriangle'],
                    'pointNative':point.tolist(),'sourceGridCorners':np.unique(indices).tolist()})
    finally:
        # Keep the construction scene and its normal inventory free of probe
        # geometry, including the actual curve data used for rolled contours.
        for obj in list(set(collection('Armor').objects)-before):
            raw=obj.data;kind=obj.type;bpy.data.objects.remove(obj,do_unlink=True)
            if raw.users==0:
                if kind=='MESH':bpy.data.meshes.remove(raw)
                elif kind=='CURVE':bpy.data.curves.remove(raw)
    return samples,{'exactCrossingPairs':len(hits),'exactCrossingExamples':witness_examples}


def hip_closed_surface_fit(rows,surface,side,tier,cfg,closed,counts):
    """Fit real lower shell/face interiors locally to the closed upper shell.

    Every correction is a rest-space radial displacement of existing grid
    corners; topology and the common rigid palette stay with their owners.
    Whole BODY/cloth/arm/stack tests remain decisive after this finite fit.
    """
    setting=closed.get('actualSurfaceFit')
    if not setting:return rows,{}
    rows=np.asarray(rows,dtype=float).copy();nr,nc,_=rows.shape
    clearance=setting['clearanceNative'];tolerance=setting['toleranceNative']
    safety=setting['safetyNative'];pad=cfg['sculptedPlates']['nestingRayPadNative']
    assert clearance>0 and tolerance>0 and safety>=0 and setting['iterations']>0
    distance=dict(closed,boundaryClearanceNative=clearance)
    low,high=counts['actualUpperClosedZRangeNative'];z_range=(low-clearance,high+clearance)
    total=np.zeros(nr*nc);query_count=trace_limits=0;last=0.;converged=False;sample_count=0
    exact_counts=[];witnesses={}
    for iteration in range(setting['iterations']):
        samples,witnesses=hip_actual_nesting_samples(rows,side,tier,cfg,setting,z_range,surface)
        exact_counts.append(witnesses['exactCrossingPairs'])
        sample_count=len(samples);query_count+=sample_count
        flat=rows.reshape(-1,3);directions=hip_nesting_direction(flat,cfg);insets=np.zeros(nr*nc)
        for point,indices in samples:
            direction=hip_nesting_direction(point,cfg)
            hit,_,_,travel=surface.ray_cast(Vector(point-direction*pad),Vector(direction),pad*2)
            movement=min(0.,travel-pad-clearance) if hit is not None else 0.
            boundary,_,limited=hip_closed_boundary_inset(surface,point,direction,pad,distance)
            trace_limits+=limited;movement=min(movement,boundary)
            if movement>=-tolerance:continue
            projection=directions[indices]@direction
            assert np.all(projection>0.), 'Lower shell constraint lost its own radial source corners'
            insets[indices]=np.maximum(insets[indices],(-movement+safety)/projection)
        last=float(insets.max())
        if last<=tolerance:
            assert witnesses['exactCrossingPairs']==0, 'Actual nesting crossings produced no source-corner correction'
            converged=True;break
        field=insets.reshape(nr,nc)
        for _ in range(setting.get('smoothingPasses',0)):
            padded=np.pad(field,1,mode='edge')
            mean=sum(padded[r:r+nr,c:c+nc] for r in range(3) for c in range(3))/9.
            field=np.maximum(field,mean*setting['smoothingWeight'])
        insets=field.reshape(-1);flat-=directions*insets[:,None];total+=insets
    return rows,{'actualSurfaceFitIterations':iteration+1,'actualSurfaceFitConverged':converged,
        'actualSurfaceFitLastInsetNative':last,'actualSurfaceFitMaximumAdditionalInsetNative':float(total.max()),
        'actualSurfaceFitCorrectedGridVertices':int(np.count_nonzero(total)),
        'actualSurfaceFitLastSampleCount':sample_count,'actualSurfaceFitTotalQueries':query_count,
        'actualSurfaceFitTraceLimitStops':int(trace_limits),
        'actualSurfaceFitExactCrossingPairs':witnesses.get('exactCrossingPairs'),
        'actualSurfaceFitExactCrossingPairsByIteration':exact_counts,
        'actualSurfaceFitExactCrossingExamples':witnesses.get('exactCrossingExamples',[]),
        'actualSurfaceFitScope':'Actual lower paired core, ordinary trim, barycentric samples and exact canonical triangle-intersection witnesses, locally corrected through original grid corners; not BODY, cloth, arm, motion or native acceptance'}


def hip_smooth_rest_forms(chart,setting):
    """Broad analytic rest forming, with no contact-driven vertex corrections.

    Windows are explicit authoring fields in native height, world angle or the
    leaf's own broad progress/across coordinates. They act on the original
    smooth support, never on an already indented cap. Actual closed core/trim,
    BODY, cloth and arm contacts must be checked after constructing the leaf.
    """
    flat=np.asarray(chart,dtype=float).reshape(-1,4)
    radial=np.zeros(len(flat));vertical=np.zeros(len(flat));review=[]
    fields={'zFadeInNative':flat[:,1],'zFadeOutNative':flat[:,1],
            'absCosFadeIn':abs(np.cos(flat[:,0])),
            'absCosFadeOut':abs(np.cos(flat[:,0])),
            'cosFadeIn':np.cos(flat[:,0]),'cosFadeOut':np.cos(flat[:,0]),
            'progressFadeIn':flat[:,2],'progressFadeOut':flat[:,2],
            'acrossFadeIn':flat[:,3],'acrossFadeOut':flat[:,3]}
    for form in setting['forms']:
        weight=np.ones(len(flat))
        for key,values in fields.items():
            if key not in form:continue
            lo,hi=form[key];assert hi>lo,('Invalid broad hip-form window',key)
            u=np.clip((values-lo)/(hi-lo),0.,1.);u=u*u*(3-2*u)
            weight*=1-u if 'FadeOut' in key else u
        if form.get('diagonalAngleFadeIn'):
            diagonal=form['diagonalAngleFadeIn'];width=diagonal['widthRadians'];assert width>0
            edge=diagonal['edgeAngleRadians']+diagonal['anglePerDescendingZ']*(diagonal['referenceZNative']-flat[:,1])
            u=np.clip((abs(flat[:,0])-edge)/width,0.,1.);weight*=u*u*(3-2*u)
        dr=weight*form.get('radialNative',0.);dz=weight*form.get('verticalNative',0.)
        radial+=dr;vertical+=dz
        review.append({'radialRangeNative':[float(dr.min()),float(dr.max())],
                       'verticalRangeNative':[float(dz.min()),float(dz.max())]})
    assert np.all(np.isfinite(radial)) and np.all(np.isfinite(vertical))
    return radial,vertical,review


def hip_fair_body_rows(chart,detail,tier):
    """Parallel shells over one smooth convex oval body envelope.

    A single low-degree height profile controls each ellipse radius and its
    center. No source bump, dome or contact-driven local displacement enters
    the face. The only optional local feature is the deliberate upper lip.
    """
    fair=detail['fairBodySurface'];flat=np.asarray(chart,dtype=float).reshape(-1,4)
    scale=fair['scaleZNative'];assert scale>0
    u=(flat[:,1]-fair['centerZNative'])/scale
    def profile(key):
        coefficients=np.asarray(fair[key],dtype=float)
        assert 1<=len(coefficients)<=4, 'Fair hip height profiles must remain at most cubic'
        value=np.polynomial.polynomial.polyval(u,coefficients)
        derivative=np.polynomial.polynomial.polyval(u,np.polynomial.polynomial.polyder(coefficients))/scale
        return value,derivative
    rx,dx=profile('radiiXCoefficients');ry,dy=profile('radiiYCoefficients')
    if fair.get('centerYExponential'):
        center=fair['centerYExponential']
        shift=center['amplitudeNative']*np.exp(center['ratePerNative']*(flat[:,1]-center.get('referenceZNative',fair['centerZNative'])))
        cy=center.get('baseNative',0.)+shift
        dc=shift*center['ratePerNative']
    else:
        cy,dc=profile('centerYCoefficients')
    assert np.all(rx>0) and np.all(ry>0)
    sine=np.sin(flat[:,0]);cosine=np.cos(flat[:,0])
    power=fair.get('crossSectionPower',2.);assert 2.<=power<=4.
    # The cut chart stores physical polar angles, not parametric ellipse
    # angles. Preserve those directions for both ordinary and fuller ovals.
    radius=((abs(sine)/rx)**power+(abs(cosine)/ry)**power)**(-1./power)
    x=radius*sine;y=radius*cosine
    ax=abs(x/rx);ay=abs(y/ry)
    nx=np.sign(x)*ax**(power-1)/rx;ny=np.sign(y)*ay**(power-1)/ry
    normal=np.column_stack((nx,ny,-dx/rx*ax**power-dy/ry*ay**power-dc*ny))
    normal/=np.linalg.norm(normal,axis=1)[:,None]
    leaf=np.column_stack((x,cy+y,flat[:,1]))
    offset=fair['tierNormalOffsetsNative'][tier]
    if isinstance(offset,dict):
        if len(offset['heightNative'])==2:
            low,high=offset['heightNative'];assert high>low
            fraction=np.clip((flat[:,1]-low)/(high-low),0.,1.)
            weight=fraction*fraction*(3-2*fraction)
            bottom,top=offset['offsetNative']
            shift=bottom+(top-bottom)*weight
        else:
            heights=np.asarray(offset['heightNative'],dtype=float)
            offsets=np.asarray(offset['offsetNative'],dtype=float)
            assert heights.ndim==1 and len(heights)>2 and offsets.shape==heights.shape
            assert np.isfinite(heights).all() and np.isfinite(offsets).all() and np.all(np.diff(heights)>0)
            segment=np.clip(np.searchsorted(heights,flat[:,1],side='right')-1,0,len(heights)-2)
            fraction=np.clip((flat[:,1]-heights[segment])/(heights[segment+1]-heights[segment]),0.,1.)
            weight=fraction*fraction*(3-2*fraction)
            shift=offsets[segment]+(offsets[segment+1]-offsets[segment])*weight
    else:
        shift=np.full(len(flat),offset)
    leaf+=normal*shift[:,None]
    lip=fair.get('upperLip') if tier==0 else None
    if lip:
        low,high=lip['heightRangeNative'];assert high>low
        fraction=np.clip((flat[:,1]-low)/(high-low),0.,1.)
        # Zero slope at the start of the rolled lip; the edge can turn out.
        bend=fraction*fraction
        leaf+=normal*(lip['outwardNative']*bend)[:,None]
        leaf[:,2]+=lip.get('riseNative',0.)*bend
    assert np.isfinite(leaf).all()
    return leaf.reshape(chart.shape[0],chart.shape[1],3),{
        'method':'Shared convex oval body envelope with physical polar cut angles and analytic normal offsets',
        'fairBodySurface':fair,'normalOffsetNative':offset,
        'bodyBumpSupportApplied':False,'domeApplied':False,
        'localNestingCapsApplied':False,'actualSurfaceFitApplied':False,
        'wallThicknessNative':detail['thicknessNative']}


def concept_hip_leaf_rows(side,tier,cfg):
    if cfg.get('sculptedPlates'):
        detail=cfg['sculptedPlates'];cut=detail['tiers'][tier]
        forming=detail.get('smoothRestNesting');progress=None
        if forming and forming['tiers'][tier].get('trimHiddenRoot'):
            from dark_seducer_plate_chart import get_plate_grid_shape
            trim=forming['tiers'][tier]['trimHiddenRoot'];start=trim['startProgress'];end=trim['unchangedAfterProgress']
            assert 0.<=start<end<=1. and 1.5*start<end, 'Hidden-root recut must retain a strictly increasing progress chart'
            progress=np.linspace(0.,1.,get_plate_grid_shape(detail,tier)[0]);u=np.clip(progress/end,0.,1.)
            progress+=start*(1-u*u*(3-2*u))
        chart=sculpted_hip_chart(side,tier,cfg,progress_values=progress);flat=chart.reshape(-1,4)
        if detail.get('fairBodySurface'):
            assert forming and forming['mode']=='fair_body_ellipse'
            leaf,review=hip_fair_body_rows(chart,detail,tier)
            REPORT.setdefault('sculptedPlateSupport',{})[f'{side}/{tier}']=review
            return leaf
        samples=np.concatenate([sculpted_hip_chart(side,i,cfg,support_reference=bool(detail.get('supportReferenceTiers'))).reshape(-1,4)
                                for i in range(len(detail['tiers']))])
        sample_z=samples[:,1];depth=np.maximum(0.,(cfg['z'][1]-sample_z)/cfg['depthSpan'])
        sample_cy=cfg['centerY']*np.exp(-cfg['taperRate']*depth)
        probe=detail['supportProbeExtraNative']
        base=np.asarray([skirt_radius(z,a,probe) for a,z,t,q in samples]);base[:,1]-=sample_cy
        required=np.linalg.norm(base[:,:2],axis=1)-probe
        # A formed steel plate follows broad anatomy rather than every
        # source BODY bump. Fit a smooth low-frequency support, then lift it
        # outward enough to retain every sampled source clearance witness.
        angle_center=(samples[:,0].min()+samples[:,0].max())*.5
        angle_scale=max(float((samples[:,0].max()-samples[:,0].min())*.5),1e-12)
        z_center=(sample_z.min()+sample_z.max())*.5
        z_scale=max(float((sample_z.max()-sample_z.min())*.5),1e-12)
        x=(samples[:,0]-angle_center)/angle_scale;y=(sample_z-z_center)/z_scale
        degree=detail['supportFitDegree']
        design=np.column_stack([x**i*y**j for total in range(degree+1) for i in range(total+1) for j in [total-i]])
        coefficients=np.linalg.lstsq(design,required,rcond=None)[0];smooth=design@coefficients
        lift=max(0.,float(np.max(required-smooth)))+detail['supportFitMarginNative']
        smooth+=lift
        xx=(flat[:,0]-angle_center)/angle_scale;yy=(flat[:,1]-z_center)/z_scale
        current_design=np.column_stack([xx**i*yy**j for total in range(degree+1) for i in range(total+1) for j in [total-i]])
        dome=cut['domeNative']*np.maximum(0.,1-flat[:,3]**2)**detail['domeAcrossPower']*np.sin(math.pi*flat[:,2])**detail['domeLengthPower']
        radius=current_design@coefficients+lift+cut['surfaceExtraNative']+dome
        if cut.get('radialTipFlare'):
            flare=cut['radialTipFlare'];lo,hi=flare['zRangeNative']
            blend=np.clip((hi-flat[:,1])/(hi-lo),0.,1.);blend=blend*blend*(3-2*blend)
            radius+=flare['outwardNative']*blend
        if cut.get('clearanceFlare'):
            flare=cut['clearanceFlare'];lo,hi=flare['absCosRange']
            blend=np.clip((abs(np.cos(flat[:,0]))-lo)/(hi-lo),0.,1.);blend=blend*blend*(3-2*blend)
            lo,hi=flare['progressRange'];progress=np.clip((flat[:,2]-lo)/(hi-lo),0.,1.)
            radius+=flare['outwardNative']*blend*progress*progress*(3-2*progress)
        if cut.get('topClothClearanceNative'):
            u=np.clip(1-flat[:,2]/cut['topClothClearanceProgress'],0,1);u=u*u*(3-2*u)
            radius+=cut['topClothClearanceNative']*u
        form_review=[]
        if forming:
            assert forming['mode']=='analytic_rest_forms', 'Unknown smooth hip nesting owner'
            assert len(forming['tiers'])==len(detail['tiers']), 'Each actual hip leaf needs an explicit rest-form entry'
            dr,dz,form_review=hip_smooth_rest_forms(flat,forming['tiers'][tier])
            radius+=dr
        current_depth=np.maximum(0.,(cfg['z'][1]-flat[:,1])/cfg['depthSpan'])
        cy=cfg['centerY']*np.exp(-cfg['taperRate']*current_depth)
        leaf=np.column_stack((np.sin(flat[:,0])*radius,cy+np.cos(flat[:,0])*radius,flat[:,1])).reshape(chart.shape[0],chart.shape[1],3)
        if forming:leaf[:,:,2]+=dz.reshape(chart.shape[:2])
        REPORT.setdefault('sculptedPlateSupport',{})[f'{side}/{tier}']={
            'method':'Polynomial formed support over actual source radii, raised to contain every sampled support',
            'degree':degree,'sharedAcrossTiers':True,'outwardSupportLiftNative':lift,'minimumSupportOverSourceNative':float(np.min(smooth-required)),
            'sourceFitRmsNative':float(np.sqrt(np.mean((smooth-required)**2)))}
        if forming:
            # This opt-in branch intentionally bypasses BOTH historical local
            # owners: first-entry vertex caps and actualSurfaceFit corner
            # insets. No failed broad form may silently fall back to a dent.
            REPORT['sculptedPlateSupport'][f'{side}/{tier}'].update(
                nestingMethod='Original smooth support plus explicit broad analytic rest forms; independent actual-contact checks required',
                smoothRestForms=form_review,localNestingCapsApplied=False,
                actualSurfaceFitApplied=False,wallThicknessNative=detail['thicknessNative'])
        if tier>0 and not forming:
            from mathutils.bvhtree import BVHTree
            upper=concept_hip_leaf_rows(side,tier-1,cfg)
            closed=detail.get('closedNestingSurface')
            if closed:
                assert isinstance(closed,dict), 'Closed nesting needs explicit authoring settings'
                surface,counts=hip_closed_nesting_surface(side,tier-1,upper,cfg)
                # The first inner-to-outward hit is the actual inner surface.
                # Its real wall is already included: subtract only trim room.
                clearance=detail['stackClearanceNative']
            else:
                nr,nc,_=upper.shape
                faces=[(r*nc+c,(r+1)*nc+c,(r+1)*nc+c+1,r*nc+c+1)
                       for r in range(nr-1) for c in range(nc-1)]
                surface=BVHTree.FromPolygons([tuple(p) for p in upper.reshape(-1,3)],faces)
                clearance=detail['thicknessNative']+detail['stackClearanceNative']
            pad=detail['nestingRayPadNative'];maximum_inset=0.
            hits=misses=boundary_adjusted=trace_maximum=trace_limits=0
            for row in leaf:
                for point in row:
                    depth=max(0.,(cfg['z'][1]-point[2])/cfg['depthSpan'])
                    cy=cfg['centerY']*math.exp(-cfg['taperRate']*depth)
                    direction=np.array([point[0],point[1]-cy,0.]);direction/=np.linalg.norm(direction)
                    hit,normal,index,distance=surface.ray_cast(Vector(point-direction*pad),Vector(direction),pad*2)
                    movement=0.
                    if hit is not None:
                        # The concealed lower shell and its rolled edge sit
                        # underneath the actual upper plate, not through it.
                        movement=min(0.,distance-pad-clearance)
                        hits+=1
                    else:
                        misses+=1
                    if closed:
                        boundary,steps,limited=hip_closed_boundary_inset(surface,point,direction,pad,closed)
                        boundary_adjusted+=boundary<movement;movement=min(movement,boundary)
                        trace_maximum=max(trace_maximum,steps);trace_limits+=limited
                    maximum_inset=max(maximum_inset,-movement)
                    point+=direction*movement
            REPORT['sculptedPlateSupport'][f'{side}/{tier}']['maximumNestingInsetNative']=maximum_inset
            if closed:
                REPORT['sculptedPlateSupport'][f'{side}/{tier}'].update(
                    nestingMethod='Actual closed upper shell, first inner-to-outward entry; no second nominal-wall subtraction',
                    nestingStackClearanceNative=clearance,actualUpperRayHits=hits,actualUpperRayMisses=misses,
                    boundaryProtectedPoints=int(boundary_adjusted),maximumBoundaryTraceIterations=trace_maximum,
                    boundaryTraceLimitStops=int(trace_limits),**counts)
                leaf,review=hip_closed_surface_fit(leaf,surface,side,tier,cfg,closed,counts)
                REPORT['sculptedPlateSupport'][f'{side}/{tier}'].update(review)
        return leaf
    formed=cfg.get('formedLeaves',{});cut=formed.get('tiers',[{}]*cfg['tassetTiers'])[tier]
    center=side*(math.pi/2-cut.get('sideSweep',cfg['tassetSideSweep']))
    top=cut.get('topZ',cfg['tassetTop']-tier*cfg['tassetTierStep'])
    bottom=cut.get('bottomZ',cfg['tassetBottom']-tier*cfg['tassetTierStep'])
    leaf=[]
    for t in np.linspace(0,1,cfg['tassetRows']):
        if cfg.get('formedLeaves'):
            span=float(np.interp(t,formed['progress'],cut.get('halfSpan',formed['halfSpan'])))
        else:span=cfg['tassetTipSpan']+(1-cfg['tassetTipSpan'])*math.sin(math.pi*t)**cfg['tassetWidthPower']
        row=[]
        for q in np.linspace(-1,1,cfg['tassetColumns']):
            a=center+side*(cut.get('halfArc',cfg['tassetArcHalfWidth'])*q*span+cut.get('diagonalSweep',cfg['tassetDiagonalSweep'])*(t-.5))
            z=top*(1-t)+bottom*t+cut.get('diagonalRise',cfg['tassetDiagonalRise'])*q*math.sin(math.pi*t)
            row.append(skirt_radius(z,a,cfg['tassetExtra']-tier*cfg['tassetExtraStep']+cfg['tassetCenterRidge']*(1-q*q)*math.sin(math.pi*t)))
        leaf.append(row)
    return np.asarray(leaf)


def hip_analytic_paired_wall(obj,rows,normals,shell,detail):
    """Retain the closed shell topology, using the fair surface's true normal.

    A nonuniform cut grid must not bend the inner wall through averaged face
    normals.  This is one constant analytic parallel offset for every paired
    vertex, never a contact-driven correction or a change to the outer face.
    """
    original=obj.data;outer=np.asarray([v.co[:] for v in original.vertices])
    count=len(outer);assert count==np.asarray(rows).shape[0]*np.asarray(rows).shape[1]
    states=[(modifier,modifier.show_viewport,modifier.show_render)
            for modifier in obj.modifiers if modifier!=shell]
    try:
        for modifier,_,_ in states:modifier.show_viewport=False;modifier.show_render=False
        bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
        closed=bpy.data.meshes.new_from_object(obj.evaluated_get(graph),preserve_all_data_layers=True,depsgraph=graph)
    finally:
        for modifier,viewport,render in states:modifier.show_viewport=viewport;modifier.show_render=render
    assert len(closed.vertices)==count*2,'Authored analytic wall requires the original paired Solidify topology'
    baked_outer=np.asarray([v.co[:] for v in closed.vertices[:count]])
    assert np.array_equal(outer,baked_outer),'Analytic wall may not change any outer mesh coordinate'
    normal=np.asarray(normals).reshape(-1,3);thickness=float(detail['thicknessNative'])
    inner=outer-normal*(thickness*S)
    for vertex,point in zip(closed.vertices[count:],inner):vertex.co=point
    closed.update()
    loop_normals=np.empty((len(closed.loops),3))
    for polygon in closed.polygons:
        ids=np.asarray(polygon.vertices)
        if np.all(ids<count):values=normal[ids]
        elif np.all(ids>=count):values=-normal[ids-count]
        else:values=np.broadcast_to(np.asarray(polygon.normal), (len(ids),3))
        loop_normals[np.asarray(polygon.loop_indices)]=values
    closed.normals_split_custom_set(loop_normals.tolist())
    obj.data=closed;obj.modifiers.remove(shell)
    if original.users==0:bpy.data.meshes.remove(original)
    actual_inner=np.asarray([v.co[:] for v in closed.vertices[count:]])
    vectors=(outer-actual_inner)/S;lengths=np.linalg.norm(vectors,axis=1)
    obj['hipInnerWallConstruction']='Original closed paired topology; every inner vertex is outer minus analytic fair normal times full thickness'
    REPORT.setdefault('analyticPairedPlateWalls',{})[obj.name]={
        'pairedVertices':count,'maximumOuterCoordinateErrorNative':0.,
        'nominalThicknessNative':thickness,
        'minimumPairedOffsetNative':float(lengths.min()),'maximumPairedOffsetNative':float(lengths.max()),
        'maximumAnalyticWallVectorErrorNative':float(np.linalg.norm(vectors-normal*thickness,axis=1).max()),
        'contactDrivenCorrectionsApplied':False,
        'scope':'Actual baked closed inner wall at one full analytic normal offset; outer coordinates exact. Actual contact and motion checks remain separate.'}


def concept_hip_plate(name,rows,bone,side,cfg):
    """Own formed inward shell; shared armor thickness remains historical."""
    detail=cfg.get('sculptedPlates')
    if not detail:return grid(name,rows,'Metal',bone,metal=True,flip=side>0)
    obj=grid(name,rows,detail.get('plateMaterial','Metal'),bone,flip=side>0)
    tier=int(name.rsplit(' ',1)[-1])
    if detail['tiers'][tier].get('authoredChart'):
        normals=hip_leaf_normals(rows,name)
        obj.data.normals_split_custom_set_from_vertices(normals.reshape(-1,3).tolist())
        obj['normalFieldConstruction']='Differential of the same fixed analytic fair surface; shading normals only'
    shell=obj.modifiers.new('Forged hip plate inward thickness','SOLIDIFY')
    shell.thickness=detail['thicknessNative']*S;shell.offset=-1.
    shell.use_even_offset=detail.get('evenShellOffset',True)
    if detail.get('shellRimMaterial'):
        # Colour the actual closed cut wall, rather than substituting a
        # thicker decorative tube for a genuinely thicker forged plate.
        # Keep the same paired front/inner topology and original face steel.
        obj.data.materials.append(MATERIALS[detail['shellRimMaterial']])
        shell.material_offset_rim=len(obj.data.materials)-1
    if detail['tiers'][tier].get('authoredChart'):
        hip_analytic_paired_wall(obj,rows,normals,shell,detail)
    if detail['bevelNative']>0:
        bevel=obj.modifiers.new('Small forged hip plate edge','BEVEL')
        bevel.width=detail['bevelNative']*S;bevel.segments=detail['bevelSegments']
    obj['hipPlateConstruction']='Smooth cubic silhouette, transverse dome, inward-only forged shell; separate rolled edge'
    obj['hipPlateNominalThicknessNative']=float(detail['thicknessNative'])
    return obj


def concept_skirt_and_belt():
    from mathutils.bvhtree import BVHTree
    global SKIRT_PLATE_SURFACE,SKIRT_CLOTH_SURFACE,HIP_PLATE_BINDINGS,SKIRT_CLOTH_SUPPORT_CONFIG
    cfg=ARMOR_PROFILE['geometry']['skirt'];bone='Bip01 Pelvis'
    initialize_skirt_body_fit(cfg)
    leaves={(side,tier):concept_hip_leaf_rows(side,tier,cfg) for side in (-1,1) for tier in range(cfg['tassetTiers'])}
    HIP_PLATE_BINDINGS={}
    binding=cfg.get('sculptedPlates',{}).get('rigidBinding')
    if binding:
        for (side,tier),leaf in leaves.items():
            anchor=lower_grid_point(leaf,binding['sampleProgress'][tier],0.)
            weights=skirt_source_weights_at(anchor,SKIRT_SKIN_SOURCE)
            values={name:float(value) for name,value in zip(SKIRT_SKIN_SOURCE['names'],weights) if ' Thigh' not in name}
            total=sum(values.values());assert total>0
            follow=binding['thighFollow'][tier]
            values={name:value/total*(1-follow) for name,value in values.items() if value/total*(1-follow)>1e-8}
            values['Bip01 '+('L' if side<0 else 'R')+' Thigh']=follow
            total=sum(values.values());values={name:value/total for name,value in values.items()}
            HIP_PLATE_BINDINGS[(side,tier)]=values
        if binding.get('sharedSidePalette'):
            for side in (-1,1):
                for tier in range(1,cfg['tassetTiers']):HIP_PLATE_BINDINGS[(side,tier)]=dict(HIP_PLATE_BINDINGS[(side,0)])
    SKIRT_PLATE_SURFACE=None
    SKIRT_CLOTH_SURFACE=None
    SKIRT_CLOTH_SUPPORT_CONFIG=None
    support_leaves=leaves
    reference=cfg.get('clothPlateSupportReference')
    if reference:
        # The garment is already fitted. A later metal-wall revision must not
        # silently change its folds, cut pieces, source normals or full weights.
        path=Path(__file__).resolve().parents[1]/reference['profile']
        data=path.read_bytes();assert hashlib.sha256(data).hexdigest()==reference['sha256']
        profile=json.loads(data);assert profile['bodyJsonSha256']==ARMOR_PROFILE['bodyJsonSha256']
        SKIRT_CLOTH_SUPPORT_CONFIG=profile['geometry']['skirt']
        actual=REPORT.get('sculptedPlateSupport',{}).copy()
        support_leaves={(side,tier):concept_hip_leaf_rows(side,tier,SKIRT_CLOTH_SUPPORT_CONFIG)
                        for side in (-1,1) for tier in range(cfg['tassetTiers'])}
        REPORT['clothPlateSupportReference']={'profile':str(path),'sha256':reference['sha256'],
            'supportDiagnostics':REPORT.get('sculptedPlateSupport',{}).copy(),
            'scope':'Pinned original garment support only; actual metal geometry is generated and checked independently'}
        REPORT['sculptedPlateSupport']=actual
    if cfg.get('garmentConstruction'):
        vertices=[];faces=[]
        for leaf in support_leaves.values():
            offset=len(vertices);nr,nc,_=leaf.shape;vertices.extend(leaf.reshape(-1,3))
            faces.extend((offset+r*nc+c,offset+(r+1)*nc+c,offset+(r+1)*nc+c+1,offset+r*nc+c+1)
                         for r in range(nr-1) for c in range(nc-1))
        SKIRT_PLATE_SURFACE=BVHTree.FromPolygons([tuple(p) for p in vertices],faces)
    angles=np.linspace(0,math.tau,cfg['columns'],endpoint=False)+math.radians(cfg.get('clothAngularOffsetDegrees',0))
    if cfg.get('tailoredCloth'):
        tailored_skirt(cfg,angles,bone)
    else:
        rows=np.asarray([[skirt_radius(z,a) for a in angles] for z in np.linspace(*cfg['z'],cfg['rows'])])
        cloth=grid('Skirt / continuous opaque cloth',rows,'Skirt cloth',bone,closed=True)
        skin_armor_cloth(cloth)
        lining=cloth.modifiers.new('Opaque cloth hem thickness','SOLIDIFY')
        lining.thickness=cfg['clothThickness']*S;lining.offset=-1
    belt_z=(np.linspace(*cfg['beltZ'],cfg['bodyFittedWaist']['beltRows']) if cfg.get('bodyFittedWaist') else cfg['beltZ'])
    belt=np.asarray([[belt_surface_point(z,a,cfg['beltExtra'],cfg) for a in angles] for z in belt_z])
    belt_material=cfg.get('beltConstruction',{}).get('leatherMaterial','Leather')
    belt_obj=grid('Belt / leather',belt,belt_material,bone,closed=True)
    if cfg.get('bodyFittedWaist'):
        # Close the band radially at the same measured heights. Normal
        # Solidify would move its inner edge into sharp segmented-body folds.
        thickness=cfg['beltConstruction']['strapThicknessNative'];inner=[]
        for row in belt:
            line=[]
            for point in row:
                z=point[2];cy=cfg['centerY']*math.exp(-cfg['taperRate']*max(0.,(cfg['z'][1]-z)/cfg['depthSpan']))
                radial=np.array([point[0],point[1]-cy,0.]);radial/=np.linalg.norm(radial)
                line.append(point-radial*thickness)
            inner.append(line)
        outer=belt.reshape(-1,3);inside=np.asarray(inner).reshape(-1,3);nr,nc=belt.shape[:2];faces=[];n=len(outer)
        for r in range(nr-1):
            for c in range(nc):
                q=(c+1)%nc;a=r*nc+c;b=(r+1)*nc+c;d=(r+1)*nc+q;e=r*nc+q
                faces.extend([(a,b,d,e),(e+n,d+n,b+n,a+n)])
        for c in range(nc):
            q=(c+1)%nc;faces.extend([(c,q,q+n,c+n),((nr-1)*nc+q,(nr-1)*nc+c,(nr-1)*nc+c+n,(nr-1)*nc+q+n)])
        data=belt_obj.data;data.clear_geometry();data.from_pydata((np.concatenate((outer,inside))*S).tolist(),[],faces);data.update()
        for poly in data.polygons:poly.use_smooth=True
        skin_skirt_from_source(belt_obj)
    elif cfg.get('beltConstruction'):
        shell=belt_obj.modifiers.new('Leather belt thickness','SOLIDIFY')
        shell.thickness=cfg['beltConstruction']['strapThicknessNative']*S;shell.offset=-1
    for row in (belt[[0,-1]] if cfg.get('bodyFittedWaist') else belt):
        cord('Belt / stitched edge',row,cfg['beltStitchRadius'],belt_material,bone,cyclic=True)
    buckle=belt_surface_point(cfg['buckleZ'],0,cfg['buckleExtra'],cfg)
    br=cfg['buckleRadii']
    if cfg.get('beltConstruction',{}).get('c1Hardware'):
        tailored_belt_buckle(cfg,bone)
    else:
        cord('Belt / ring buckle',[buckle+[br[0]*math.cos(a),0,br[1]*math.sin(a)]
            for a in np.linspace(0,math.tau,cfg['buckleSamples'],endpoint=False)],
            cfg['buckleCordRadius'],bone=bone,cyclic=True)
    if cfg.get('garmentConstruction') and not cfg.get('beltConstruction',{}).get('c1Hardware'):
        detail=cfg['garmentConstruction'];hw,hh=detail['buckleFrameHalfSizeNative'];border=detail['buckleFrameWidthNative']
        points=[buckle+[x,detail['buckleFrameLiftNative'],z] for w,h in [(hw,hh),(hw-border,hh-border)]
                for x,z in [(-w,-h),(w,-h),(w,h),(-w,h)]]
        mesh('Belt / rectangular buckle frame',points,[(i+4,(i+1)%4+4,(i+1)%4,i) for i in range(4)],'Metal',bone=bone)
    for a in np.radians(cfg['beltRivetAnglesDegrees']):
        center=belt_surface_point(cfg['buckleZ'],a,cfg['beltRivetExtra'],cfg)
        if cfg.get('garmentConstruction'):
            normal,tangent=skirt_surface_frame(center,cfg)
            if cfg.get('beltConstruction',{}).get('c1Hardware'):
                tailored_belt_stud('Belt / rivet '+str(float(a)),center,normal,tangent,cfg,bone)
            else:
                skirt_suspension_rivet('Belt / rivet '+str(float(a)),center,normal,tangent,cfg,bone,
                                       cfg.get('beltConstruction',{}).get('studRadiusNative'))
        else:lower_rivet('Belt / rivet '+str(float(a)),center,bone,cfg['beltRivetRadius'])
    if cfg.get('beltConstruction'):tailored_belt_details(cfg,bone)
    if cfg.get('garmentConstruction'):
        overlapping_skirt_panels(cfg,bone)
        pointed_skirt_overlays(cfg,bone)
    else:
        legacy_central_skirt_shield(cfg,bone)
    # Broad overlapping tapered leaves angle across the hip instead of straight bands.
    top_leaves={}
    for side in (-1,1):
        for tier in range(cfg['tassetTiers']):
            leaf=leaves[(side,tier)]
            if tier==0:top_leaves[side]=leaf
            concept_hip_plate(f'Hip {side} / curved leaf {tier}',leaf,bone,side,cfg)
            lower_leaf_rims(f'Hip {side} / leaf {tier}',leaf,bone,cfg['tassetRimRadius'])
            lower_leaf_ornament(f'Hip {side} / leaf {tier}',leaf,bone,cfg)
    if cfg.get('garmentConstruction'):skirt_suspension_tabs(cfg,top_leaves,bone)
    if cfg['clothBinding'].get('mode')=='source_surface':bind_fitted_belt(cfg)
    if cfg.get('articulatedHipAttachments',False):skin_hip_attachments()
    if cfg.get('fabricUV'):assign_skirt_fabric_uv(cfg)


def bind_fitted_belt(cfg):
    """The leather belt follows the same original waist field as its fabric."""
    bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
    for original in list(collection('Armor').objects):
        if not original.name.startswith('Belt /') or original.type not in ('MESH','CURVE'):continue
        name=original.name;world=original.matrix_world.copy();data=bpy.data.meshes.new_from_object(original.evaluated_get(graph))
        for vertex in data.vertices:vertex.co=world@vertex.co
        bpy.data.objects.remove(original,do_unlink=True)
        obj=bpy.data.objects.new(name,data);collection('Armor').objects.link(obj)
        modifier=obj.modifiers.new('Original full waist surface field','ARMATURE');modifier.object=RIG
        skin_skirt_from_source(obj)


def assign_skirt_fabric_uv(cfg):
    chart=cfg['fabricUV']
    for obj in collection('Armor').objects:
        if not obj.name.startswith('Skirt /') or obj.type!='MESH':continue
        uv=obj.data.uv_layers.new(name=chart['name'])
        points=np.asarray([v.co[:] for v in obj.data.vertices])/S
        t=np.maximum(0.,(cfg['z'][1]-points[:,2])/cfg['depthSpan']);cy=cfg['centerY']*np.exp(-cfg['taperRate']*t)
        angles=np.arctan2(points[:,0],points[:,1]-cy)
        panel_detail=cfg.get('garmentConstruction',{}).get('outerPanels',{})
        panel_match=re.match(r'^Skirt / overlapping outer panel (\d+)$',obj.name)
        weave_angles=panel_detail.get('separatePanelConstruction',{}).get('weaveDegreesByPanel')
        turn=math.radians(weave_angles[int(panel_match[1])]) if panel_match and weave_angles else 0.
        center=np.array([0.,float(points[:,2].mean())*S])
        rotation=np.array([[math.cos(turn),-math.sin(turn)],[math.sin(turn),math.cos(turn)]])
        for face in obj.data.polygons:
            values=angles[list(face.vertices)].copy()
            if np.ptp(values)>math.pi:values[values<0]+=math.tau
            for loop_index,angle,index in zip(face.loop_indices,values,face.vertices):
                value=np.array([angle*chart['referenceRadiusNative']*S,points[index,2]*S])
                uv.data[loop_index].uv=rotation@(value-center)+center if turn else value


def legacy_central_skirt_shield(cfg,bone):
    """Preserve historical V1–V8 central-shield geometry for exact comparisons."""
    shield=[]
    for t in np.linspace(0,1,cfg['shieldRows']):
        width=cfg['shieldArcHalfWidth']*(cfg['shieldTipWidth']+(1-cfg['shieldTipWidth'])*min(1.,t/cfg['shieldShoulderT']))
        z=cfg['shieldZ'][0]*(1-t)+cfg['shieldZ'][1]*t
        shield.append([skirt_radius(z+cfg['shieldBottomPointLift']*(1-t)*abs(q),q*width,cfg['shieldExtra'])
                       for q in np.linspace(-1,1,cfg['shieldColumns'])])
    shield=np.asarray(shield)
    grid('Hip / central pointed shield',shield,'Metal',bone,metal=True)
    lower_leaf_rims('Hip / central shield',shield,bone,cfg['shieldRimRadius'])
    cord('Hip / central shield spine',lower_lift_points('Hip',shield[:,len(shield[0])//2],cfg['shieldSpineLift']),cfg['shieldSpineRadius'],bone=bone)


def skin_hip_attachments():
    """Articulate own hip plates and trims, baking their finished rest shells."""
    bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
    for original in list(collection('Armor').objects):
        if not original.name.startswith('Hip ') or original.name.startswith('Hip / central') or original.type not in ('MESH','CURVE'):continue
        # Freeze only the owned shell/trim construction at rest. In particular,
        # pose-dependent Bevel must not change a skinned plate's topology.
        name=original.name;world=original.matrix_world.copy()
        data=bpy.data.meshes.new_from_object(original.evaluated_get(graph))
        for vertex in data.vertices:vertex.co=world@vertex.co
        bpy.data.objects.remove(original,do_unlink=True)
        obj=bpy.data.objects.new(name,data);collection('Armor').objects.link(obj)
        modifier=obj.modifiers.new('Hip attachment reference skin','ARMATURE');modifier.object=RIG
        if HIP_PLATE_BINDINGS and ('leaf ' in name or '/ suspension rivet ' in name):
            side=int(name.split()[1]);tier=(int(name.split('leaf ',1)[1].split()[0]) if 'leaf ' in name else 0)
            values=HIP_PLATE_BINDINGS[(side,tier)]
            obj.vertex_groups.clear()
            for group,weight in values.items():obj.vertex_groups.new(name=group).add(list(range(len(data.vertices))),weight,'REPLACE')
            modifier.use_deform_preserve_volume=True
            obj['rigidAttachmentWeights']=json.dumps(values,sort_keys=True)
            obj['armorBinding']='One complete constant source-derived DQ palette per formed leaf and all its trim'
        elif HIP_PLATE_BINDINGS:
            skin_skirt_from_source(obj)
        else:skin_armor_cloth(obj)
        obj['hipAttachment']=('Constant full-palette DQ formed plate and matching trim' if 'rigidAttachmentWeights' in obj else
            'Source-surface leather suspension' if 'sourceClothBinding' in obj else 'Rest-baked shell/trim with bounded waist-to-thigh field; authored pose study, not native cloth simulation')


def lower_wrist_transition(side,bone):
    """A smooth own leather overlap hides segmented wrist-part end caps."""
    cfg=ARMOR_PROFILE['geometry']['forearms'];triangles=source_triangles((' hand',' wrist'))
    angles=np.linspace(0,math.tau,cfg['wristTransitionColumns'],endpoint=False)
    sections=[]
    for x in cfg['wristTransitionSampleX']:
        t=(x-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
        origin=np.array([side*x,cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t])
        reach=float(np.linalg.norm(triangles.reshape(-1,3)-origin,axis=1).max())+cfg['wristTransitionRayPad']
        radii=[]
        for a in angles:
            direction=np.array([0,math.sin(a),math.cos(a)])
            radius=reach-ray(triangles,origin+direction*reach,-direction)
            assert radius>0,('Wrist overlap sampled outside the source cross-section',x,a)
            radii.append(radius)
        sections.append(radii)
    sections=np.asarray(sections);rows=[]
    for x in np.linspace(*cfg['wristTransitionX'],cfg['wristTransitionRows']):
        t=(x-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
        origin=np.array([side*x,cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t])
        u=(x-cfg['wristTransitionSampleX'][0])/(cfg['wristTransitionSampleX'][1]-cfg['wristTransitionSampleX'][0])
        radii=sections[0]*(1-u)+sections[1]*u+cfg['wristTransitionClearance']+cfg['wristTransitionBulge']*math.sin(math.pi*u)
        rows.append([origin+np.array([0,math.sin(a),math.cos(a)])*r for a,r in zip(angles,radii)])
    grid('Glove / seamless wrist overlap '+str(side),rows,'Leather',bone,closed=True,flip=side<0)


def lower_functional_fastener(name,surface,bone,cfg,flip=False):
    """A small framed buckle, engaged pin, real strap end and leather keeper.

    The caller supplies a curved native-space strap chart (wrap,width,lift).
    No flat frame is positioned using a single tangent-plane approximation.
    """
    length,width=cfg['frameHalfLength'],cfg['frameHalfWidth']
    lift=cfg['frameLift']
    frame=[surface(u,v,lift) for u,v in ((-length,-width),(length,-width),(length,width),(-length,width))]
    obj=cord(name+' / buckle frame',frame,cfg['frameRadius'],bone=bone,cyclic=True)
    obj['closureConstruction']='Framed buckle with pin, overlapping leather end and keeper'
    cord(name+' / engaged buckle pin',[
        surface(-length,0,lift),surface(0,0,lift+cfg['pinBow']),
        surface(length+cfg['pinEngagement'],0,lift)],cfg['pinRadius'],bone=bone)
    tail=[]
    for t in np.linspace(0,1,cfg['tailRows']):
        u=-length+(2*length+cfg['tailLength'])*t
        tip=np.clip((t-cfg['tailTipStart'])/(1-cfg['tailTipStart']),0,1)
        half=cfg['tailHalfWidth']*(1-(1-cfg['tailTipFraction'])*tip*tip*(3-2*tip))
        tail.append([surface(u,v,cfg['tailLift']) for v in (-half,0,half)])
    leather=grid(name+' / overlapping strap end',tail,'Leather',bone,flip=flip)
    solid=leather.modifiers.new('Real leather end thickness','SOLIDIFY')
    solid.thickness=cfg['leatherThickness']*S;solid.offset=0;solid.use_even_offset=True
    bevel=leather.modifiers.new('Soft leather end edge','BEVEL')
    bevel.width=cfg['leatherBevel']*S;bevel.segments=cfg['bevelSegments']
    keeper=[]
    for u in (length+cfg['keeperOffset']-cfg['keeperHalfLength'],length+cfg['keeperOffset']+cfg['keeperHalfLength']):
        keeper.append([surface(u,v,h) for v,h in (
            (-cfg['keeperHalfWidth'],cfg['keeperEndLift']),
            (-cfg['keeperHalfWidth']*cfg['keeperShoulder'],cfg['keeperLift']),
            (0,cfg['keeperLift']),
            (cfg['keeperHalfWidth']*cfg['keeperShoulder'],cfg['keeperLift']),
            (cfg['keeperHalfWidth'],cfg['keeperEndLift']))])
    leather=grid(name+' / leather keeper',keeper,'Leather',bone,flip=flip)
    solid=leather.modifiers.new('Closed leather keeper thickness','SOLIDIFY')
    solid.thickness=cfg['leatherThickness']*S;solid.offset=0;solid.use_even_offset=True
    bevel=leather.modifiers.new('Soft keeper edge','BEVEL')
    bevel.width=cfg['leatherBevel']*S;bevel.segments=cfg['bevelSegments']


def concept_forearms():
    cfg=ARMOR_PROFILE['geometry']['forearms'];triangles=source_triangles(('forearm','wrist','upper arm'))
    for side,bone in ((-1,'Bip01 L Forearm'),(1,'Bip01 R Forearm')):
        def fit(x,a,clearance):
            t=(x-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
            origin=np.array([side*x,cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t])
            direction=np.array([0,math.sin(a),math.cos(a)])
            return origin+direction*(ray(triangles,origin,direction)+clearance)
        cuff=[[fit(x,a,cfg['cuffClearance']) for a in np.linspace(0,math.tau,cfg['cuffColumns'],endpoint=False)]
              for x in np.linspace(*cfg['cuffX'],cfg['cuffRows'])]
        grid('Glove / forearm cuff '+str(side),cuff,'Leather',bone,closed=True,flip=side<0)
        lower_wrist_transition(side,bone)
        center=math.radians(cfg['leafCenterDegrees']);arc=math.radians(cfg['leafHalfArcDegrees'])
        plate=[]
        for t in np.linspace(0,1,cfg['leafRows']):
            row=[]
            for q in np.linspace(-1,1,cfg['leafColumns']):
                a=center+arc*q
                low=cfg['leafX'][0]+cfg['leafElbowSideInset']*abs(q)**cfg['leafPointPower']
                high=cfg['leafX'][1]-cfg['leafWristSideInset']*abs(q)**cfg['leafPointPower']
                row.append(fit(low*(1-t)+high*t,a,cfg['leafClearance']+cfg['leafRidge']*(1-q*q)*math.sin(math.pi*t)))
            plate.append(row)
        plate=np.asarray(plate)
        grid(f'Forearm {side} / pointed main leaf',plate,'Metal',bone,metal=True,flip=side<0)
        lower_leaf_rims(f'Forearm {side} / main leaf',plate,bone,cfg['leafRimRadius'])
        for ix,x in enumerate(cfg['ribX']):
            rib=[]
            for t in (0,1):
                rib.append([fit(x+cfg['ribVDepth']*abs(q)+t*cfg['ribWidth'],center+arc*q,cfg['leafClearance']+cfg['ribLift'])
                            for q in np.linspace(-1,1,cfg['leafColumns'])])
            grid(f'Forearm {side} / diagonal leaf rib {ix}',rib,'Metal',bone,metal=True,flip=side<0)
            cord(f'Forearm {side} / silver rib {ix}',lower_lift_points('Forearm',rib[0],cfg['edgeLift']),cfg['ribRimRadius'],bone=bone)
        lower_leaf_ornament(f'Forearm {side} / main leaf',plate,bone,cfg)
        for x in cfg['strapX']:
            strap=[[fit(v,a,cfg['strapClearance']) for a in np.linspace(0,math.tau,cfg['cuffColumns'],endpoint=False)]
                   for v in (x-cfg['strapHalfWidth'],x+cfg['strapHalfWidth'])]
            obj=grid(f'Glove / rear strap {side} {x}',strap,'Leather',bone,closed=True,flip=side<0)
            if cfg.get('functionalFasteners',False):
                fastening=cfg['fastenerConstruction']
                solid=obj.modifiers.new('Actual leather strap thickness','SOLIDIFY')
                solid.thickness=fastening['leatherThickness']*S;solid.offset=0;solid.use_even_offset=True
                a=math.radians(cfg['buckleAngleDegrees'])
                t=(x-cfg['axisX'][0])/(cfg['axisX'][1]-cfg['axisX'][0])
                origin=np.array([side*x,cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,cfg['axisZ'][0]*(1-t)+cfg['axisZ'][1]*t])
                radius=np.linalg.norm(fit(x,a,cfg['strapClearance'])-origin)
                def surface(u,v,lift):return fit(x+v,a+u/radius,cfg['strapClearance']+lift)
                lower_functional_fastener(f'Glove / fastening {side} {x}',surface,bone,fastening,flip=side>0)
        # Restrained rolled seam at the glove/cuff join covers the inherited part caps.
        cord(f'Glove / wrist seam {side}',[fit(cfg['wristSeamX'],a,cfg['wristSeamClearance'])
             for a in np.linspace(0,math.tau,cfg['cuffColumns'],endpoint=False)],cfg['wristSeamRadius'],'Leather',bone,cyclic=True)


def lower_smooth_section(x,knots,values,endpoint_slopes=None):
    """Monotone cubic interpolation of an authored silhouette profile."""
    knots=np.asarray(knots);values=np.asarray(values);h=np.diff(knots);delta=np.diff(values)/h
    slopes=np.zeros(len(values));slopes[0]=delta[0];slopes[-1]=delta[-1]
    for i in range(1,len(values)-1):
        if delta[i-1]*delta[i]>0:
            w1=2*h[i]+h[i-1];w2=h[i]+2*h[i-1]
            slopes[i]=(w1+w2)/(w1/delta[i-1]+w2/delta[i])
    if endpoint_slopes is not None:
        for index,segment,slope in ((0,0,endpoint_slopes[0]),(-1,-1,endpoint_slopes[1])):
            slopes[index]=delta[segment]*np.clip(slope/delta[segment],0.,3.) if abs(delta[segment])>1e-12 else 0.
    i=min(max(int(np.searchsorted(knots,x,side='right'))-1,0),len(knots)-2)
    t=np.clip((x-knots[i])/h[i],0,1)
    return (2*t**3-3*t*t+1)*values[i]+(t**3-2*t*t+t)*h[i]*slopes[i]+(-2*t**3+3*t*t)*values[i+1]+(t**3-t*t)*h[i]*slopes[i+1]


def concept_boot_sole(side,foot,outline):
    """Shared closed sole/heel owner, used with the current upper footprint."""
    cfg=ARMOR_PROFILE['geometry']['boots']
    sole=[[p[0],p[1],z] for z in cfg['soleZ'] for p in outline]
    n=len(outline);faces=[]
    for i in range(n):faces.append((i,(i+1)%n,n+(i+1)%n,n+i))
    faces.extend((tuple(reversed(range(n))),tuple(range(n,2*n))))
    obj=mesh('Boot / leather sole '+str(side),sole,faces,'Leather',bone=foot,smooth=False)
    bevel=obj.modifiers.new('Rounded leather sole lip','BEVEL');bevel.width=cfg['soleBevel']*S;bevel.segments=3
    if cfg.get('commonSoleHeel',False):
        # The heel is a clipped, inset section of the exact same footprint as
        # the sole. It cannot retain the old unrelated rectangular corners.
        clipped=[];front=cfg['heelFrontY']
        for p,q in zip(outline,outline[1:]+outline[:1]):
            inside,other_inside=p[1]<=front,q[1]<=front
            if inside:clipped.append(np.asarray(p[:2],dtype=float))
            if inside!=other_inside:
                t=(front-p[1])/(q[1]-p[1])
                clipped.append(np.asarray(p[:2])*(1-t)+np.asarray(q[:2])*t)
        center=np.mean(clipped,axis=0)
        clipped=[p+(center-p)/np.linalg.norm(center-p)*cfg['heelFootprintInset'] for p in clipped]
        n=len(clipped)
        points=[[p[0],p[1],z] for z in cfg['heelZ'] for p in clipped]
        faces=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
        faces.extend((tuple(reversed(range(n))),tuple(range(n,2*n))))
        heel=mesh('Boot / low leather heel '+str(side),points,faces,'Leather',bone=foot,smooth=False)
        bevel=heel.modifiers.new('Shared-outline rounded heel edge','BEVEL')
        bevel.width=cfg['heelBevel']*S;bevel.segments=cfg['heelBevelSegments']
        heel['footwearConstruction']='Closed heel clipped/inset from the same sole footprint; positive sole overlap'
        cord('Boot / stitched leather welt '+str(side),[[p[0],p[1],cfg['weltZ']] for p in outline],
            cfg['weltRadius'],'Leather',foot,cyclic=True)
    else:
        heel=cfg['heelCenter'];box('Boot / low leather heel '+str(side),[side*heel[0],heel[1],heel[2]],cfg['heelSize'],'Leather',foot)


def concept_boot_last(side,foot):
    """Authored rounded shoe, sole and low heel; no imported shoe or metal toe."""
    cfg=ARMOR_PROFILE['geometry']['boots'];sections=np.asarray(cfg['lastSections'])
    ys=np.linspace(sections[0,0],sections[-1,0],cfg['lastRows'])
    rings=[]
    for y in ys:
        width=lower_smooth_section(y,sections[:,0],sections[:,1]);height=lower_smooth_section(y,sections[:,0],sections[:,2])
        cx=side*lower_smooth_section(y,sections[:,0],sections[:,3])
        ring=[]
        for a in np.linspace(0,math.tau,cfg['lastColumns'],endpoint=False):
            sn=math.sin(a)
            z=cfg['lastBaseZ']+(height*sn**cfg['lastUpperRoundness'] if sn>=0 else cfg['lastLowerRoundness']*sn)
            ring.append([cx+width*math.cos(a),y,z])
        rings.append(ring)
    obj=grid('Boot / plain leather foot '+str(side),rings,'Leather',foot,closed=True)
    # End caps have distinct vertices; no collapsed all-vertex rings.
    for n,ring in enumerate((rings[0],rings[-1])):
        mesh(f'Boot / rounded last end {side} {n}',ring,[tuple(range(len(ring))) if n else tuple(reversed(range(len(ring))))],
             'Leather',bone=foot)
    if cfg.get('continuousUpper'):return
    outline=[]
    sole_sections=[[y,lower_smooth_section(y,sections[:,0],sections[:,1]),lower_smooth_section(y,sections[:,0],sections[:,3])] for y in np.linspace(sections[0,0],sections[-1,0],cfg['soleOutlineRows'])]
    for sign,values in ((1,sole_sections),(-1,sole_sections[::-1])):
        for y,width,cx in values:outline.append([side*cx+sign*(width+cfg['soleLip']),y,cfg['soleZ'][0]])
    concept_boot_sole(side,foot,outline)
    # A low toe seam follows the upper rather than adding a metal toe plate.
    y=cfg['toeSeamY'];width=lower_smooth_section(y,sections[:,0],sections[:,1]);height=lower_smooth_section(y,sections[:,0],sections[:,2]);cx=side*lower_smooth_section(y,sections[:,0],sections[:,3])
    seam=[[cx+width*math.cos(a),y+cfg['toeSeamBow']*math.sin(a),cfg['lastBaseZ']+height*max(0,math.sin(a))**cfg['lastUpperRoundness']+cfg['toeSeamLift']]
           for a in np.linspace(0,math.pi,cfg['lastColumns']//2)]
    cord('Boot / leather toe seam '+str(side),seam,cfg['toeSeamRadius'],'Leather',foot)


def formed_boot_radii(side,zs,centers,radii,required,cfg):
    """A controlled counter/ankle last, retaining the required outer envelope."""
    cut=cfg['formedCounter'];sections=np.asarray(cut['sections'])
    angles=np.linspace(0,math.tau,radii.shape[1],endpoint=False)
    directions=np.c_[np.sin(angles),np.cos(angles)]
    smooth=lambda t:(lambda u:u*u*(3-2*u))(float(np.clip(t,0,1)))
    result=radii.copy();candidates=radii.copy();masks=np.zeros_like(radii);allowances=np.zeros(len(zs))
    for i,z in enumerate(zs):
        if z>=cut['shaftFadeZ'][1]:continue
        cx,cy,rx,ry=[lower_smooth_section(z,sections[:,0],sections[:,j]) for j in range(1,5)]
        offset=np.asarray(centers[i][:2])-[side*cx,cy];rr=np.array([rx,ry])**2
        a=np.sum(directions**2/rr,axis=1);b=2*np.sum(directions*offset/rr,axis=1)
        c=np.sum(offset**2/rr)-1
        assert np.min(b*b-4*a*c)>0,('Counter section origin outside its envelope',side,z)
        envelope=(-b+np.sqrt(b*b-4*a*c))/(2*a)
        low,high=cut['posteriorMaskCosRange']
        t=np.clip((np.cos(angles)-low)/(high-low),0,1)
        rear=1-t*t*(3-2*t)
        whole=smooth((z-cut['wholeAnkleZ'][0])/(cut['wholeAnkleZ'][1]-cut['wholeAnkleZ'][0]))
        fade=1-smooth((z-cut['shaftFadeZ'][0])/(cut['shaftFadeZ'][1]-cut['shaftFadeZ'][0]))
        mask=(rear+(1-rear)*whole)*fade
        desired=envelope
        for _ in range(cut['angularSmoothPasses']):
            desired=(np.roll(desired,2)+4*np.roll(desired,1)+6*desired+4*np.roll(desired,-1)+np.roll(desired,-2))/16
        active=mask>cut['envelopeActiveMask']
        if active.any():allowances[i]=max(0.,float((required[i]-desired)[active].max()))+cut['envelopeLiftNative']
        candidates[i]=desired;masks[i]=mask
    for _ in range(cut['allowanceSmoothPasses']):
        allowances[1:-1]=np.maximum(allowances[1:-1],(allowances[:-2]+2*allowances[1:-1]+allowances[2:])/4)
    for i in range(len(zs)):
        # Replace the old lathed rear bulges where actual skin clearance
        # permits it. Merely filling their dents preserves the wrong last.
        desired=candidates[i]+allowances[i]
        result[i]=np.maximum(required[i],radii[i]+masks[i]*(desired-radii[i]))
    # A formed heel counter bears on the sole. Fill its low rear wall to
    # the existing counter maximum instead of leaving an unsupported lip.
    if cut.get('heelBaseSupport'):
        support=cut['heelBaseSupport'];target=result[zs<=support['sampleMaxZ']].max(axis=0)
        low,high=cut['posteriorMaskCosRange'];u=np.clip((np.cos(angles)-low)/(high-low),0,1)
        rear=1-u*u*(3-2*u)
        for i,z in enumerate(zs):
            fade=1-smooth((z-support['fullToZ'])/(support['fadeToZ']-support['fullToZ']))
            result[i]+=rear*fade*np.maximum(0,target-result[i])
    return result


def boot_counter_details(side,calf,foot,upper,cfg):
    """Fitted leather counter panel and seams, using the same ankle skin owner."""
    cut=cfg['counterDetails'];shape=np.asarray(cfg['formedCounter']['sections'])
    from mathutils.bvhtree import BVHTree
    data=upper.data;data.calc_loop_triangles()
    points=np.asarray([v.co[:] for v in data.vertices])/S
    faces=[list(t.vertices) for t in data.loop_triangles]
    tree=BVHTree.FromPolygons(points.tolist(),faces,all_triangles=True)
    ring_points=points.reshape(-1,cfg['columns'],3)
    ring_z=ring_points[:,0,2]
    ring_cx=(ring_points[:,:,0].min(axis=1)+ring_points[:,:,0].max(axis=1))/2
    smooth=lambda value:(lambda t:t*t*(3-2*t))(float(np.clip(value,0,1)))
    def bottom_fade(z):
        return smooth((z-cut['bottomZ'])/(cut['bottomBlendTopZ']-cut['bottomZ']))
    def surface(z,a,lift):
        cx=side*lower_smooth_section(z,shape[:,0],shape[:,1]);cy=lower_smooth_section(z,shape[:,0],shape[:,2])
        start=Vector((cx,cy,z));direction=Vector((math.sin(a),math.cos(a),0.))
        hit,normal,index,distance=tree.ray_cast(start,direction)
        assert hit is not None,('Counter detail missed continuous upper',side,z,a)
        return np.asarray(hit)+np.asarray(direction)*lift
    objects=[];half=math.radians(cut['halfArcDegrees'])
    panel=[]
    for v in np.linspace(0,1,cut['rows']):
        row=[]
        for q in np.linspace(-1,1,cut['columns']):
            top=cut['sideTopZ']+(cut['centerTopZ']-cut['sideTopZ'])*math.cos(q*math.pi/2)
            z=cut['bottomZ']*(1-v)+top*v
            side_fade=smooth((1-abs(q))/cut['sideBlendFraction'])
            lift=-cut['edgeInsetNative']+(cut['panelLiftNative']+cut['edgeInsetNative'])*side_fade*bottom_fade(z)
            row.append(surface(z,math.pi+half*q,lift))
        panel.append(row)
    objects.append(grid(f'Boot / formed leather heel counter {side}',panel,'Leather',calf))
    stitch=[]
    for dz in (-cut['stitchHalfWidthNative'],cut['stitchHalfWidthNative']):
        stitch.append([surface(cut['sideTopZ']+(cut['centerTopZ']-cut['sideTopZ'])*math.cos(q*math.pi/2)+dz,
                      math.pi+half*q,-cut['edgeInsetNative']+(cut['stitchLiftNative']+cut['edgeInsetNative'])*smooth((1-abs(q))/cut['sideBlendFraction'])) for q in np.linspace(-1,1,cut['columns'])])
    objects.append(grid(f'Boot / counter top seam {side}',stitch,'Leather seam',calf))
    seam=[]
    for z in np.linspace(cut['bottomZ'],cut['rearSeamTopZ'],cut['rearSeamRows']):
        cx=side*lower_smooth_section(z,shape[:,0],shape[:,1])
        if z>=cfg['joinTopZ']:cx=float(np.interp(z,ring_z,ring_cx))
        cy=lower_smooth_section(z,shape[:,0],shape[:,2]);row=[]
        for dx in (-cut['stitchHalfWidthNative'],cut['stitchHalfWidthNative']):
            start=Vector((cx+dx,cy,z));direction=Vector((0,-1,0))
            hit,normal,index,distance=tree.ray_cast(start,direction)
            assert hit is not None,('Rear seam missed boot',side,z)
            lift=-cut['edgeInsetNative']+(cut['stitchLiftNative']+cut['edgeInsetNative'])*bottom_fade(z)
            row.append(np.asarray(hit)+[0,-lift,0])
        seam.append(row)
    objects.append(grid(f'Boot / rear construction seam {side}',seam,'Leather seam',calf))
    return objects


def concept_boot_continuous_upper(side,calf,foot,fit):
    """One fitted leather upper through heel/instep/ankle, on the existing rig."""
    cfg=ARMOR_PROFILE['geometry']['boots'];cut=cfg['continuousUpper']
    names=[f'Boot / plain leather foot {side}',*[f'Boot / rounded last end {side} {i}' for i in range(2)]]
    last=[]
    for name in names:
        obj=bpy.data.objects[name];obj.data.calc_loop_triangles()
        points=np.asarray([v.co[:] for v in obj.data.vertices])/S
        last.extend(points[np.asarray([list(t.vertices) for t in obj.data.loop_triangles])])
    last=np.asarray(last)
    skin=source_triangles(('foot','ankle'));skin=skin[skin[:,:,0].mean(axis=1)*side>0]
    zs=np.unique(np.r_[np.linspace(cut['baseZ'],cut['joinTopZ'],cut['lowerRows']),
                       np.linspace(cut['joinTopZ'],cfg['shaftZ'][1],cut['upperRows'])])
    angles=np.linspace(0,math.tau,cut['columns'],endpoint=False)
    centers=[];radii=[];required=[]
    for z in zs:
        t=max(0,(z-cfg['axisZ'][0])/(cfg['axisZ'][1]-cfg['axisZ'][0]))
        origin=np.array([side*(cfg['axisAbsX'][0]*(1-t)+cfg['axisAbsX'][1]*t),cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,z])
        centers.append(origin);row=[];required_row=[]
        for a in angles:
            direction=np.array([math.sin(a),math.cos(a),0.])
            if z>=cut['joinTopZ']:
                radius=np.linalg.norm(fit(z,a,cfg['shaftClearance'])-origin)
                needed=radius
            else:
                try:last_r=ray(last,origin,direction,furthest=True)
                except ValueError:last_r=0.
                try:skin_r=ray(skin,origin,direction,furthest=True)+cut['sourceClearance']
                except ValueError:skin_r=0.
                assert max(last_r,skin_r)>0,('Boot radial section missed both envelopes',side,z,a)
                radius=.5*(last_r+skin_r+math.sqrt((last_r-skin_r)**2+cut['filletNative']**2))
                needed=skin_r
            row.append(radius)
            required_row.append(needed)
        radii.append(row);required.append(required_row)
    radii=np.asarray(radii)
    # Outward-only smoothing retains the measured skin envelope. The ankle
    # joint is real geometry, not a dark cylinder edge concealed by a seam.
    for _ in range(cut['smoothPasses']):
        smoothed=(radii[:-2]+2*radii[1:-1]+radii[2:])/4
        radii[1:-1]=np.maximum(radii[1:-1],smoothed)
    if cut.get('formedCounter'):
        radii=formed_boot_radii(side,zs,centers,radii,np.asarray(required),cut)
    rows=np.asarray(centers)[:,None,:]+radii[:,:,None]*np.array([[math.sin(a),math.cos(a),0.] for a in angles])[None,:,:]
    for name in names:bpy.data.objects.remove(bpy.data.objects[name],do_unlink=True)
    obj=grid(names[0],rows,'Leather',calf,closed=True)
    bound=[obj]
    for i,(ring,bone) in enumerate(((rows[0],foot),(rows[-1],calf))):
        bound.append(mesh(names[i+1],ring,[tuple(range(len(ring))) if i==0 else tuple(reversed(range(len(ring))))],'Leather',bone=bone))
    if cut.get('counterDetails'):
        bound.extend(boot_counter_details(side,calf,foot,obj,cut))
    # Transfer the existing ankle field spatially; a height-only blend loses
    # the front/back difference when the foot actually flexes relative to calf.
    from mathutils.bvhtree import BVHTree
    from mathutils.geometry import barycentric_transform
    source_points=[];source_faces=[];source_weights=[]
    for part in BODY['meshes']:
        if not any(word in part['name'].lower() for word in ('foot','ankle')):continue
        points=np.asarray(part['vertices']);offset=len(source_points)
        foot_w=np.zeros(len(points));calf_w=np.zeros(len(points))
        for name,target in ((foot,foot_w),(calf,calf_w)):
            for index,weight in part['weights'].get(name,[]):target[index]=weight
        source_points.extend(points.tolist());source_weights.extend(np.c_[foot_w,calf_w].tolist())
        source_faces.extend([[offset+i for i in face] for face in part['faces'] if points[face,0].mean()*side>0])
    tree=BVHTree.FromPolygons(source_points,source_faces,all_triangles=True)
    for owned in bound:
        owned.vertex_groups.clear();groups={name:owned.vertex_groups.new(name=name) for name in (foot,calf)}
        for vertex in owned.data.vertices:
            point=vertex.co/S
            if point.z>=cut['joinTopZ']:weights=[0.,1.]
            else:
                nearest,normal,index,distance=tree.find_nearest(point);assert nearest is not None
                face=source_faces[index]
                total=[sum(source_weights[i]) for i in face]
                assert min(total)>cut['minimumSourceAnkleWeightSum'],('Unexpected ankle influence',face,total)
                calf_weights=[source_weights[i][1]/sum(source_weights[i]) for i in face]
                amount=float(barycentric_transform(nearest,*[Vector(source_points[i]) for i in face],
                    *[Vector((w,0,0)) for w in calf_weights]).x)
                amount=float(np.clip(amount,0,1));weights=[1-amount,amount]
            for name,weight in zip((foot,calf),weights):
                if weight>0:groups[name].add([vertex.index],weight,'REPLACE')
        owned['bootAnkleBinding']='Continuous leather upper; nearest actual source ankle/foot triangle barycentric weights, native export pending'
    footprint=radii[zs<=cut['soleFootprintMaxZ']].max(axis=0)+cfg['soleLip']
    outline=[[*p[:2],cfg['soleZ'][0]] for p in (np.asarray(centers[0])[None,:]+footprint[:,None]*np.array([[math.sin(a),math.cos(a),0.] for a in angles]))]
    # Shared sole/heel builder expects a counter-clockwise footprint.
    concept_boot_sole(side,foot,list(reversed(outline)))
    # Reproject the same restrained toe seam onto the actual fitted upper.
    data=obj.data;data.calc_loop_triangles();v=np.asarray([q.co[:] for q in data.vertices])/S
    triangles=v[np.asarray([list(t.vertices) for t in data.loop_triangles])]
    for name in names[1:]:
        cap=bpy.data.objects[name].data;cap.calc_loop_triangles()
        v=np.asarray([q.co[:] for q in cap.vertices])/S
        triangles=np.concatenate((triangles,v[np.asarray([list(t.vertices) for t in cap.loop_triangles])]))
    sections=np.asarray(cfg['lastSections']);y=cfg['toeSeamY']
    cx=side*lower_smooth_section(y,sections[:,0],sections[:,3]);path=[]
    over=math.radians(cut['toeSeamUnderturnDegrees'])
    for a in np.linspace(-over,math.pi+over,cfg['lastColumns']//2):
        start=np.array([cx,y+cfg['toeSeamBow']*max(0,math.sin(a)),cut['toeSeamAnchorZ']])
        direction=np.array([math.cos(a),0.,math.sin(a)])
        hit=ray(triangles,start,direction,furthest=True)
        path.append(start+direction*(hit+cfg['toeSeamLift']))
    cord('Boot / leather toe seam '+str(side),path,cfg['toeSeamRadius'],'Leather',foot)


def concept_boots_and_greaves():
    cfg=ARMOR_PROFILE['geometry']['boots'];legs=source_triangles(('knee','ankle'))
    for side,calf,foot in ((-1,'Bip01 L Calf','Bip01 L Foot'),(1,'Bip01 R Calf','Bip01 R Foot')):
        ankle_union=None
        if cfg.get('ankleSourceUnion'):
            union=source_triangles(('ankle','foot'))
            ankle_union=union[np.mean(union[:,:,0],axis=1)*side>0]
        def fit(z,a,clearance):
            t=(z-cfg['axisZ'][0])/(cfg['axisZ'][1]-cfg['axisZ'][0])
            origin=np.array([side*(cfg['axisAbsX'][0]*(1-t)+cfg['axisAbsX'][1]*t),cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,z])
            direction=np.array([math.sin(a),math.cos(a),0])
            lower=ankle_union is not None and z<cfg['ankleSourceUnion']['topZ']
            return origin+direction*(ray(ankle_union if lower else legs,origin,direction,furthest=lower)+clearance)
        rows=[[fit(z,a,cfg['shaftClearance']) for a in np.linspace(0,math.tau,cfg['shaftColumns'],endpoint=False)]
              for z in np.linspace(*cfg['shaftZ'],cfg['shaftRows'])]
        if not cfg.get('continuousUpper'):
            grid('Boot / leather shaft '+str(side),rows,'Leather',calf,closed=True)
        concept_boot_last(side,foot)
        if cfg.get('continuousUpper'):concept_boot_continuous_upper(side,calf,foot,fit)
        if cfg.get('ankleRolledSeam',False):
            cord('Boot / ankle rolled leather seam '+str(side),
                [fit(cfg['ankleSeamZ'],a,cfg['ankleSeamClearance']) for a in np.linspace(0,math.tau,cfg['shaftColumns'],endpoint=False)],
                cfg['ankleSeamRadius'],'Leather',calf,cyclic=True)
        arc=math.radians(cfg['leafHalfArcDegrees']);plate=[]
        def arc_factor(t):
            return lower_smooth_section(t,[0,cfg['leafCalfT'],1],[cfg['leafAnkleArcFactor'],1,cfg['leafKneeArcFactor']])
        for t in np.linspace(0,1,cfg['leafRows']):
            row=[]
            for q in np.linspace(-1,1,cfg['leafColumns']):
                a=arc*arc_factor(t)*q
                low=cfg['leafZ'][0]+cfg['leafAnkleSideLift']*abs(q)**cfg['leafPointPower']
                high=cfg['leafZ'][1]-cfg['leafKneeNotch']*(1-abs(q))**cfg['leafPointPower']
                row.append(fit(low*(1-t)+high*t,a,cfg['leafClearance']+cfg['leafRidge']*(1-q*q)*math.sin(math.pi*t)))
            plate.append(row)
        plate=np.asarray(plate)
        grid(f'Shin {side} / elongated pointed leaf',plate,'Metal',calf,metal=True)
        lower_leaf_rims(f'Shin {side} / main leaf',plate,calf,cfg['leafRimRadius'])
        for iz,z in enumerate(cfg['ribZ']):
            rib=[]
            for t in (0,1):
                row=[]
                for q in np.linspace(-1,1,cfg['leafColumns']):
                    zz=z+cfg['ribVDepth']*abs(q)+t*cfg['ribWidth']
                    low=cfg['leafZ'][0]+cfg['leafAnkleSideLift']*abs(q)**cfg['leafPointPower']
                    high=cfg['leafZ'][1]-cfg['leafKneeNotch']*(1-abs(q))**cfg['leafPointPower']
                    row.append(fit(zz,arc*arc_factor((zz-low)/(high-low))*q,cfg['leafClearance']+cfg['ribLift']))
                rib.append(row)
            grid(f'Shin {side} / nested leaf rib {iz}',rib,'Metal',calf,metal=True)
            cord(f'Shin {side} / silver rib {iz}',lower_lift_points('Shin',rib[0],cfg['edgeLift']),cfg['ribRimRadius'],bone=calf)
        lower_leaf_ornament(f'Shin {side} / main leaf',plate,calf,cfg)
        for z in cfg['strapZ']:
            strap=[[fit(h,a,cfg['strapClearance']) for a in np.linspace(0,math.tau,cfg['strapColumns'],endpoint=False)]
                   for h in (z-cfg['strapHalfWidth'],z+cfg['strapHalfWidth'])]
            obj=grid(f'Boot {side} / rear strap {z}',strap,'Leather',calf,closed=True)
            if cfg.get('functionalFasteners',False):
                fastening=cfg['fastenerConstruction']
                solid=obj.modifiers.new('Actual leather strap thickness','SOLIDIFY')
                solid.thickness=fastening['leatherThickness']*S;solid.offset=0;solid.use_even_offset=True
                a=side*math.radians(cfg['buckleAngleDegrees'])
                t=(z-cfg['axisZ'][0])/(cfg['axisZ'][1]-cfg['axisZ'][0])
                origin=np.array([side*(cfg['axisAbsX'][0]*(1-t)+cfg['axisAbsX'][1]*t),cfg['axisY'][0]*(1-t)+cfg['axisY'][1]*t,z])
                radius=np.linalg.norm(fit(z,a,cfg['strapClearance'])-origin)
                def surface(u,v,lift):return fit(z+v,a+u/radius,cfg['strapClearance']+lift)
                lower_functional_fastener(f'Boot {side} / fastening {z}',surface,calf,fastening,flip=True)
                continue
            # Buckles are mounted at the back-quarter so they read in side/rear views.
            a=side*math.radians(cfg['buckleAngleDegrees'])
            center=fit(z,a,cfg['buckleClearance']);radial=np.array([math.sin(a),math.cos(a),0]);tangent=np.array([math.cos(a),-math.sin(a),0])
            pts=[center+tangent*u+np.array([0,0,v]) for u,v in ((-cfg['buckleWidth'], -cfg['buckleHeight']), (cfg['buckleWidth'],-cfg['buckleHeight']), (cfg['buckleWidth'],cfg['buckleHeight']),(-cfg['buckleWidth'],cfg['buckleHeight']))]
            cord(f'Boot {side} / silver buckle {z}',pts,cfg['buckleCordRadius'],bone=calf,cyclic=True)


def helmet():
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['helmet'].get('conceptFit',False):
        return helmet_concept()
    # Open-faced skull shell; the head under it remains a labeled proxy.
    rows = []
    phi_range=armor_art('helmet','phi',[.05,1.7])
    radii=armor_art('helmet','radii',[6.,6.,9.]);center=armor_art('helmet','center',[0,1.1,132.])
    for phi in np.linspace(*phi_range,armor_art('helmet','rows',16)):
        row = []
        for a in np.linspace(0,math.tau,armor_art('helmet','columns',64),endpoint=False):
            # Front ends above eyes; sides and back reach below the skull.
            limit=armor_art('helmet','frontLimit',.91) if math.cos(a)>armor_art('helmet','frontThreshold',.3) else armor_art('helmet','sideLimit',1.7)
            p=phi/phi_range[1]*limit
            row.append([center[0]+radii[0]*math.sin(p)*math.sin(a),
                        center[1]+radii[1]*math.sin(p)*math.cos(a),center[2]+radii[2]*math.cos(p)])
        rows.append(row)
    grid('Helmet / open-faced crown', rows, 'Metal', 'Bip01 Head', closed=True, metal=True)
    for side in (-1, 1):
        points=[[side*x,y,z] for x,y,z in armor_art('helmet','cheekPoints',[[4.7,4.7,136.5],[5.8,3.8,134],[5.7,3.6,125.2],[4.8,5.3,128.4]])]
        face=(3,2,1,0) if ARMOR_PROFILE is not None and side<0 else (0,1,2,3)
        obj=mesh('Helmet / cheek guard '+str(side),points,[face],'Metal',bone='Bip01 Head')
        solid = obj.modifiers.new('Cheek thickness', 'SOLIDIFY')
        solid.thickness=armor_art('helmet','cheekThickness',.3)*S
        cord('Helmet / cheek rim '+str(side),points,armor_art('general','rimRadius',.1),bone='Bip01 Head',cyclic=True)
        path=np.array([[side*x,y,z] for x,y,z in armor_art('helmet','hornPath',[[5.,0,139.5],[7.8,-.8,144.],[8.2,-1.9,148.4],[6.4,-2.7,151.]])])
        points = []
        for i, p in enumerate(path):
            radius=armor_art('helmet','hornRadii',[1.6,1.1,.65,.03])[i]
            points.append([p+[radius*math.cos(a),radius*armor_art('helmet','hornDepthFactor',.55)*math.sin(a),0]
                           for a in np.linspace(0,math.tau,armor_art('helmet','hornColumns',16),endpoint=False)])
        grid('Helmet / original slim horn ' + str(side), points, 'Metal', 'Bip01 Head', closed=True)
    crest=armor_art('helmet','crest',[[-1.,6.1,137.8],[1.,6.1,137.8],[0,5.5,147],[0,3.7,143]])
    mesh('Helmet / central crest', crest, [(0, 1, 2), (0, 2, 3), (1, 3, 2), (0, 3, 1)], 'Metal', bone='Bip01 Head')
    # Hair mass follows one shoulder so it does not close the back opening.
    rows = []
    for x,y,z,width in armor_art('helmet','hairSections',[[0,-4.2,138,4.7],[-1,-4.7,130,4.7],[-3.8,-4.2,122,3.2],[-6.8,-2.6,115,2.5],[-9.2,-.7,109,.6]]):
        rows.append([[x+width*math.cos(a),y+armor_art('helmet','hairDepth',.75)*math.sin(a),z]
                     for a in np.linspace(0,math.tau,armor_art('helmet','hairColumns',28),endpoint=False)])
    grid('Hair / temporary swept volume', rows, 'Leather', 'Bip01 Head', closed=True)


def build_armor():
    global TORSO, NECK, ALL_VERTICES
    TORSO = source_triangles(('chest 0', 'groin 0'))
    NECK = source_triangles(('neck', 'chest 0'))
    skirt_parts=('Tri Chest 0','Tri Groin 0','Tri Right Upper Leg')+(('Tri Groin 1',) if ARMOR_PROFILE is not None else ())
    ALL_VERTICES=np.concatenate([m['vertices'] for m in BODY['meshes'] if m['name'] in skirt_parts])
    cuirass()
    if ARMOR_PROFILE is None or ARMOR_PROFILE['geometry']['shoulders'].get('enabled',True):
        shoulders()
    skirt_and_belt()
    forearms()
    if ARMOR_PROFILE is not None:fitted_gloves()
    boots_and_greaves()
    helmet()
    for obj in collection('Body reference').objects:
        if ARMOR_PROFILE is not None and obj.type=='MESH':obj.visible_shadow=False
        if obj.name.endswith(('Tri Chest 1', 'Tri Right Foot')):
            obj.hide_render = True
            obj.hide_set(True)
        if ARMOR_PROFILE is not None and obj.name.split(' / ')[-1] in ARMOR_PROFILE['geometry']['skirt'].get('coveredSourceUnderwearParts',[]):
            assert obj.name.endswith(('Tri Chest 1','Tri Groin 1')),'Only covered source underwear may be hidden here'
            obj.hide_render=True;obj.hide_set(True)
    REPORT['armor'] = ('Authored concept-fitted leaf armor on frozen minimal Robert; own materials, production/native acceptance pending' if ARMOR_PROFILE is not None and ARMOR_PROFILE.get('revision',1)>=2 else 'Authored separate-part source-fitted rough geometry; placeholder materials, no final textures')
    REPORT['lockedFeatures'] = ['Б4 leather hands', 'Open back', 'Closed chest/open abdomen',
                               'Skirt/no trousers', 'Bare knees', 'Leather feet; shin-only metal']
    # Check all source body vertices inside the opaque skirt's vertical range,
    # not just the chosen camera view. This does not certify animated clearance.
    skirt_z=armor_art('skirt','z',[63,87])
    covered=(ARMOR_PROFILE['geometry']['skirt'].get('coveredSourceUnderwearParts',[]) if ARMOR_PROFILE is not None else [])
    source_vertices=(np.concatenate([np.asarray(row['vertices']) for row in BODY['meshes'] if row['name'] not in covered]) if covered else ALL_VERTICES)
    samples=source_vertices[(source_vertices[:,2]>=skirt_z[0])&(source_vertices[:,2]<=skirt_z[1])]
    t=(skirt_z[1]-samples[:,2])/armor_art('skirt','depthSpan',24)
    base=armor_art('skirt','baseRadii',[9.8,7.]);growth=armor_art('skirt','radiusGrowth',[5.8,3.9])
    clearance=armor_art('skirt','clothClearance',0);rate=armor_art('skirt','taperRate',8)
    rx=base[0]+growth[0]*t+clearance
    ry=base[1]+growth[1]*t+armor_art('skirt','depthBulge',1.8)*(1-np.exp(-rate*t))+clearance
    cy=armor_art('skirt','centerY',3)*np.exp(-rate*t)
    radius = np.sqrt((samples[:, 0] / rx)**2 + ((samples[:, 1] - cy) / ry)**2)
    if ARMOR_PROFILE is not None and ARMOR_PROFILE['geometry']['skirt'].get('bodyFittedWaist'):
        # This consumer uses actual BODY-section support at the waist. Checking
        # the superseded free ellipse there would reject a correctly fitted band.
        theta=np.arctan2(samples[:,0],samples[:,1]-cy)
        support=np.asarray([skirt_radius(float(p[2]),float(a)) for p,a in zip(samples,theta)])
        radius=np.hypot(samples[:,0],samples[:,1]-cy)/np.hypot(support[:,0],support[:,1]-cy)
    assert radius.max()<armor_art('skirt','restEnvelopeMaxRatio',.99),('Source body outside skirt envelope',float(radius.max()),samples[int(np.argmax(radius))].tolist())
    shin_vertices = np.concatenate([[v.co[:] for v in obj.data.vertices]
        for obj in collection('Armor').objects if obj.type == 'MESH' and obj.name.startswith('Shin ')]) / S
    metal_z=armor_art('boots','metalZLimits',[11.02,43.50])
    assert shin_vertices[:,2].min()>metal_z[0] and shin_vertices[:,2].max()<metal_z[1]
    forearm_vertices = np.concatenate([[v.co[:] for v in obj.data.vertices]
        for obj in collection('Armor').objects if obj.type == 'MESH' and obj.name.startswith('Forearm ')]) / S
    assert abs(forearm_vertices[:,0]).max()<=armor_art('forearms','maximumMetalAbsX',46.01)
    REPORT['geometryChecks'] = {'skirtSourceVerticesChecked': len(samples),
        'maxSourceSkirtEllipseRadius': float(radius.max()),
        'shinMetalNativeZ': [float(shin_vertices[:, 2].min()), float(shin_vertices[:, 2].max())],
        'forearmMetalMaxNativeAbsX': float(abs(forearm_vertices[:, 0]).max()),
        'scope': 'Rest geometry only; no motion or full-surface collision certification'}
    if ARMOR_PROFILE is not None:
        wearables=[]
        roles={'Cuirass':'cuirass','Pauldron':'pauldron','Skirt':'cloth','Belt':'belt','Hip':'tasset','Forearm':'forearmMetal','Glove':'glove','Boot':'boot','Shin':'shinMetal','Helmet':'helmet','Hair':'hair'}
        for obj in collection('Armor').objects:
            role=roles[obj.name.split(' ')[0]]
            binding=('source_torso_foundation' if 'sourceTorsoFoundationBinding' in obj else 'rigid_attachment' if 'rigidAttachmentWeights' in obj else 'source_skin_weights' if 'sourceBodyPart' in obj else 'source_cloth' if 'sourceClothBinding' in obj else 'source_ankle' if 'bootAnkleBinding' in obj else 'analytic_cloth' if 'armorBinding' in obj else 'bone_parent' if obj.parent_type=='BONE' else 'rigid_reference_bone')
            obj['armorRole']=role;obj['binding']=binding;obj['armorSourceBodyJsonSha256']=ARMOR_PROFILE['bodyJsonSha256']
            wearables.append({'name':obj.name,'type':obj.type,'role':role,'binding':binding,
                'bone':obj.parent_bone if obj.parent_type=='BONE' else list(obj.vertex_groups.keys()) if obj.type=='MESH' else None,
                'sourceBodyPart':obj.get('sourceBodyPart'),'materials':[mat.name for mat in obj.data.materials]})
        hidden=[obj.name.split(' / ',1)[-1] for obj in collection('Body reference').objects if obj.type=='MESH' and obj.hide_render]
        REPORT['armorStudy']={'status':ARMOR_PROFILE['status'],
            'bodyJsonSha256':ARMOR_PROFILE['bodyJsonSha256'],'profile':str(ARMOR_PROFILE['_profilePath']),
            'profileSha256':ARMOR_PROFILE['_profileSha256'],'hiddenBodyParts':hidden,'wearables':wearables,
            'geometryParameters':ARMOR_PROFILE['geometry'],'lockedFeatures':ARMOR_PROFILE['lockedFeatures'],
            'bodyGeometryUVNormalsWeightsAndRigModified':False,
            'referenceHead':REPORT.get('head','Unfinished neutral head proxy; not final character face'),
            'bodySelfShadows':'Disabled only for inherited segmented-cap diagnostic; armor shadows retained',
            'clothBinding':('Bounded analytic Pelvis/Thigh field on opaque lining, overlapping textile panels/front-rear overlays and rest-baked side leaves/short suspension; no new rigid articulation claim'
                            if ARMOR_PROFILE['geometry']['skirt'].get('garmentConstruction') else
                            'Bounded analytic Pelvis/Thigh field on cloth and rest-baked side hip leaves/trim; central shield and other plates retain rigid reference binding'
                            if ARMOR_PROFILE['geometry']['skirt'].get('conceptFit') else
                            'Bounded analytic Pelvis/Thigh field on owned cloth only; tassets/plates retain rigid reference bone binding'),
            'nativeDelivery':'UNIMPLEMENTED / no game or optional-resource changes'}


def preview_clothing():
    """Show the delivered underwear geometry instead of a misleading Z band."""
    for obj in collection('Body reference').objects:
        if obj.type != 'MESH': continue
        # Match the no-shadow native diagnostic scene. Overlapping segmented
        # BODY caps otherwise cast Cycles-only black self-shadow patches. This
        # is a silhouette review, not proof of PBR/manifold surface acceptance.
        obj.visible_shadow = False
        obj.hide_render = False; obj.hide_set(False)
    REPORT['previewClothing'] = 'Delivered source underwear geometry with owned flat colors; no horizontal diagnostic band; native underwear design retained'
    REPORT['bodySurfaceDisplay'] = 'Native one-sided skin; reverse seam/cap faces culled, not deleted'
    REPORT['bodySelfShadows'] = 'Disabled only for offline diagnostic review, matching native fixture; cap self-shadow cleanup remains unaccepted'


def inspect_and_export():
    """Export an evaluated static review copy; retain editable source rig in BLEND."""
    bpy.ops.object.select_all(action='DESELECT')
    depsgraph = bpy.context.evaluated_depsgraph_get()
    copies, counts = [], {'objects': 0, 'vertices': 0, 'triangles': 0, 'zeroAreaTriangles': 0}
    for group in ('Body reference', 'Armor', 'Proxy head', 'Preview clothing'):
        for obj in list(collection(group).objects):
            if obj.type not in ('MESH', 'CURVE') or obj.hide_render:
                continue
            evaluated = obj.evaluated_get(depsgraph)
            data = bpy.data.meshes.new_from_object(evaluated)
            data.calc_loop_triangles()
            assert all(math.isfinite(c) for v in data.vertices for c in v.co), obj.name
            counts['zeroAreaTriangles'] += sum(t.area < 1e-12 for t in data.loop_triangles)
            counts['objects'] += 1
            counts['vertices'] += len(data.vertices)
            counts['triangles'] += len(data.loop_triangles)
            copy = bpy.data.objects.new(obj.name, data)
            collection('Static export — temporary').objects.link(copy)
            copy.matrix_world = obj.matrix_world.copy()
            copy.select_set(True)
            copies.append(copy)
    # Export standard opaque PBR + native culling. The Cycles-only transparent
    # backface mix is restored for the editable scene and actual renders.
    restore = []
    for mat in MATERIALS.values():
        if not mat.get('nativeOneSided'):
            continue
        output = mat.node_tree.nodes['Material Output'].inputs['Surface']
        restore.append((mat, output.links[0].from_socket))
        mat.node_tree.links.new(mat.node_tree.nodes['Principled BSDF'].outputs[0], output)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (STEM + '_review.glb')),
        export_format='GLB', use_selection=True, export_animations=False,
        export_apply=True, export_materials='EXPORT', export_cameras=False, export_lights=False)
    for mat, socket in restore:
        mat.node_tree.links.new(socket, mat.node_tree.nodes['Material Output'].inputs['Surface'])
    for obj in copies:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(data)
    bpy.data.collections.remove(COLLECTIONS.pop('Static export — temporary'))
    REPORT['evaluatedStaticReview'] = counts
    assert counts['zeroAreaTriangles'] == 0, counts
    REPORT['glb'] = 'Static evaluated review pose; no game rig/animation compatibility is implied'
    REPORT['limitations'] = [
        'Rough geometry and placeholder materials; no final UV/textures/ornament pass',
        'Neutral proxy head and swept hair volume; face and finished hair not modeled',
        'Rigid reference bone groups on armor; skirt/shoulder articulation not production skinned',
        'Final body surface quality and armor layering need native visual acceptance',
        'No native NIF export, OpenMW deformation test or installed replacement',
    ]
    if BODY.get('bodyAsset'):
        REPORT['limitations'][-1] = 'Native body preview NIF exists separately; see separate native review receipt; no installed replacement'
        REPORT['limitations'].append('Native skin/cloth sidedness is preserved; source duplicate pelvis face remains in the native resource')


def main():
    global BODY, OUT, BODY_ONLY, STEM, VIEW_POSE, TORSO, NECK, ALL_VERTICES, RIG, ARMOR_PROFILE
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body-json', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--body-only', action='store_true')
    parser.add_argument('--ribcage-study', action='store_true',
                        help='Separate four-view clay study of staged input geometry; no normal delivery/export')
    parser.add_argument('--anatomy-study', action='store_true',
                        help='Separate full-body direct T/A-pose diagnostic study; no native/export delivery')
    parser.add_argument('--shoulder-study', action='store_true',
                        help='Separate direct target shoulder/weight study in T, intermediate and A poses')
    parser.add_argument('--form-study', action='store_true',
                        help='Separate direct body turnarounds, detail views and actual weighted pose gallery')
    parser.add_argument('--surface-study',action='store_true',
                        help='Existing direct body/pose route with own real linen wraps and packed skin/fabric PNGs')
    parser.add_argument('--armor-study',action='store_true',help='Separate B4 armor consumer of the frozen minimal Robert body; no native or game output')
    parser.add_argument('--armor-profile',type=Path,default=Path(__file__).parent/'body_assets/dark_seducer_frame_fit_v29.json')
    parser.add_argument('--surface-profile',type=Path,default=Path(__file__).parent/'body_assets/body3_surface_v1.json')
    parser.add_argument('--surface-clay-trial',action='store_true',
                        help='Explicit cloth-fit trial using original clay skin while skin bake is pending; real linen bitmap required')
    parser.add_argument('--surface-viewer-output',type=Path,
                        help='Optional final portable surface BLEND path; saved from complete A pose with remapped packed-image references')
    parser.add_argument('--form-poses', default=','.join(FORM_GALLERY_POSES),
                        help='Comma-separated whole-body poses: '+','.join(FORM_POSES))
    parser.add_argument('--form-passes', default='views,poses,details',
                        help='Comma-separated whole-form review passes: views,poses,details')
    parser.add_argument('--form-view-filter',default='',
                        help='Optional comma-separated exact form/detail view names for a bounded diagnostic trial')
    parser.add_argument('--diagnostic-parts', action='store_true',
                        help='Add culling-correct base-color part-ID passes to a shoulder study')
    parser.add_argument('--shoulder-poses', default='t,mid,a',
                        help='Comma-separated shoulder diagnostic poses: t,mid,a,raised')
    parser.add_argument('--no-render', action='store_true')
    parser.add_argument('--stem', default='dark_seducer_b4')
    parser.add_argument('--pose', choices=('a', 'together'), default='a')
    parser.add_argument('--palette', type=Path, default=Path(__file__).parent / 'body_assets/dark_seducer_b4_palette.json')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    OUT = args.output.resolve()
    assert sum((args.ribcage_study,args.anatomy_study,args.shoulder_study,args.form_study,args.surface_study,args.armor_study)) <= 1
    assert not args.surface_clay_trial or args.surface_study,'Clay cloth trial requires --surface-study'
    assert not args.surface_viewer_output or args.surface_study,'Surface viewer destination requires --surface-study'
    study_mode = args.ribcage_study or args.anatomy_study or args.shoulder_study or args.form_study or args.surface_study or args.armor_study
    if study_mode:
        args.body_only=not args.armor_study
        live_body = Path(__file__).resolve().parents[1]/'docs/assets/bodies/female_fit_v1'
        live_component = Path(__file__).resolve().parents[1]/'optional/requiem_visuals'
        assert OUT != live_body and not OUT.is_relative_to(live_body/'review'), 'Use a separate ribcage-study output directory'
        assert not OUT.is_relative_to(live_component), 'A study must not write to delivered Visuals resources'
        if args.armor_study:
            armor_output=Path(__file__).resolve().parents[1]/'docs/assets/dark_seducer'
            assert OUT.is_relative_to(armor_output) and OUT.relative_to(armor_output).parts[0].startswith('frame_fit_v'),'Keep armor studies in their own versioned authoring directory'
        if args.surface_viewer_output:
            args.surface_viewer_output=args.surface_viewer_output.resolve()
            assert args.surface_viewer_output.is_relative_to(live_body/'surface_study_v8'),'Keep the new viewer inside surface8 authoring assets'
            assert 'a' in args.form_poses.split(','),'The final surface viewer requires the actual A pose'
        if (args.shoulder_study or args.form_study or args.surface_study) and OUT.is_relative_to(live_body):
            allowed = ('surface_study_v8',) if args.surface_study else ('form_study_v7','robert_frame_study_v1') if args.form_study else (
                'shoulder_study_v3', 'proportion_study_v4', 'profile_study_v5', 'pelvis_study_v6', 'form_study_v7')
            assert OUT.relative_to(live_body).parts[0] in allowed, 'Keep earlier body study artifacts unchanged'
    OUT.mkdir(parents=True, exist_ok=True)
    body_bytes = args.body_json.read_bytes()
    input_sha = hashlib.sha256(body_bytes).hexdigest()
    BODY = json.loads(body_bytes)
    frame_only=bool(BODY.get('bodyAsset',{}).get('frameOnly',False)) and args.form_study
    frame_output=Path(__file__).resolve().parents[1]/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1'
    if frame_only:
        assert args.form_study and OUT.is_relative_to(frame_output),'Frame-only comparison uses its own form-study directory'
        comparison=BODY['bodyAsset']['comparison']
    elif args.form_study and OUT.is_relative_to(frame_output):
        raise AssertionError('Both source and candidate require bodyAsset.frameOnly=true')
    if args.armor_study:
        profile_bytes=args.armor_profile.read_bytes();ARMOR_PROFILE=json.loads(profile_bytes)
        repo=Path(__file__).resolve().parents[1]
        assert input_sha==ARMOR_PROFILE['bodyJsonSha256'],'Armor consumer requires the exact frozen minimal body input'
        assert args.body_json.resolve()==(repo/ARMOR_PROFILE['bodyJson']).resolve()
        if ARMOR_PROFILE.get('bodyDerivative'):
            from dark_seducer_body_input_checks import review_body_input
            REPORT['bodyInputReview']=review_body_input(ARMOR_PROFILE,args.body_json,BODY)
        ARMOR_PROFILE['_profilePath']=str(args.armor_profile.resolve())
        ARMOR_PROFILE['_profileSha256']=hashlib.sha256(profile_bytes).hexdigest()
        FORM_POSES['cast']=ARMOR_PROFILE['review']['castPose']
        if args.form_poses==','.join(FORM_GALLERY_POSES):args.form_poses=','.join(ARMOR_PROFILE['review']['poses'])
    BODY_ONLY, STEM, VIEW_POSE = args.body_only, args.stem, args.pose
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.preferences.filepaths.save_version = 0
    material('Skin reference', comparison['skinBaseColorLinear'] if frame_only else (.25,.21,.27), 0, .7, one_sided=True)
    material('Glove skin', (.009, .010, .015), 0, .85, one_sided=True)
    material('Underwear reference', comparison['underwearBaseColorLinear'] if frame_only else (.025,.028,.036), 0, .85)
    material('Leather', (.009, .010, .015), 0, .85)
    material('Metal', (.035, .025, .050), .45, .56)
    material('Edge', (.24, .22, .27), .6, .43)
    material('Floor', (.32, .31, .30), 0, .85)
    if not args.body_only:
        palette=({'id':ARMOR_PROFILE['id'],'materials':ARMOR_PROFILE['materials']} if args.armor_study else json.loads(args.palette.read_text()))
        for name, values in palette['materials'].items():
            if name not in MATERIALS:
                material(name, values['color'], values['metallic'], values['roughness'])
            else:
                mat = MATERIALS[name]
                mat.diffuse_color = (*values['color'], 1)
                shader = mat.node_tree.nodes['Principled BSDF']
                shader.inputs['Base Color'].default_value = (*values['color'], 1)
                shader.inputs['Metallic'].default_value = values['metallic']
                shader.inputs['Roughness'].default_value = values['roughness']
        REPORT['armorPalette'] = palette
    armor_surface_details()
    source_body(BODY, direct_mesh=study_mode)
    proxy_head()
    if BODY.get('bodyAsset'):
        REPORT['bodyAsset'] = BODY['bodyAsset']
        if not study_mode:
            REPORT['referenceGeometry'] = 'Robert-derived shape; original coordinates retained in Basis shape keys'
        if args.body_only and not frame_only:
            TORSO = source_triangles(('chest 0', 'groin 0'))
            NECK = source_triangles(('neck', 'chest 0'))
            ALL_VERTICES=np.concatenate([m['vertices'] for m in BODY['meshes'] if m['name'] in ('Tri Chest 0','Tri Groin 0','Tri Right Upper Leg')])
            preview_clothing()
    elif study_mode and not frame_only and not args.armor_study:
        preview_clothing()
    if frame_only:
        REPORT['sourceFrameComparison']={'scope':'Minimal source-frame trial; identical neutral materials, original underwear, cameras and pose recipes',
            'originalUnderwearVisible':['Tri Chest 1','Tri Groin 1'],
            'previewClothingCalled':False,'rendererClothingClearanceApplied':False,'diagnosticBandApplied':False,
            'comparisonSettings':comparison,
            'sourceGeometryUVNormalsWeightsAndRig':'Supplied JSON read directly, without renderer geometry changes'}
    if args.surface_study:
        surface_study(args.surface_profile,input_sha,clay_trial=args.surface_clay_trial)
    if not args.body_only:
        build_armor()
    if study_mode:
        a_pose(0)
        REPORT['reviewPose'] = 'Source T-pose; arms clear of the ribcage study'
    else:
        review_pose()
    stage()
    REPORT.update(sourceBody=BODY['source'], sourceSha256=BODY['sha256'],
                  sourceMeshes=len(BODY['meshes']), sourceVertices=sum(len(m['vertices']) for m in BODY['meshes']),
                  sourceBones=len(BODY['bones']), sceneScaleMetersPerGameUnit=S,
                  referenceGeometry=REPORT.get('referenceGeometry', 'Actual Robert bind mesh/weights; posed in authoring rig'),
                  installedGameModified=False, externalFilesModified=False)
    if args.armor_study:
        REPORT.update(studyOnly=True,productionOutputsWritten=False,
            studyInputJson=str(args.body_json.resolve()),studyInputJsonSha256=input_sha,
            studyRendererSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
        render_form_study(render=not args.no_render,pose_names=tuple(args.form_poses.split(',')),
            passes=tuple(args.form_passes.split(',')),view_filter=tuple(filter(None,args.form_view_filter.split(','))),armor=True)
        (OUT/'armor_study_report.json').write_text(json.dumps(REPORT,indent=2)+'\n')
        print('ARMOR_STUDY_DONE',OUT,flush=True)
        return
    if args.surface_study:
        REPORT.update(studyOnly=True,productionOutputsWritten=False,
            studyInputJson=str(args.body_json.resolve()),studyInputJsonSha256=input_sha,
            studyRendererSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
        render_form_study(render=not args.no_render,pose_names=tuple(args.form_poses.split(',')),
            passes=tuple(args.form_passes.split(',')),view_filter=tuple(filter(None,args.form_view_filter.split(','))),
            surface=True,viewer_output=args.surface_viewer_output)
        (OUT/'surface_study_report.json').write_text(json.dumps(REPORT,indent=2)+'\n')
        print('SURFACE_STUDY_DONE',OUT,flush=True)
        return
    if args.form_study:
        REPORT.update(studyOnly=True,productionOutputsWritten=False,
            studyInputJson=str(args.body_json.resolve()),
            studyInputJsonSha256=input_sha,
            studyRendererSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
        render_form_study(render=not args.no_render,
            pose_names=tuple(args.form_poses.split(',')),passes=tuple(args.form_passes.split(',')),
            view_filter=tuple(filter(None,args.form_view_filter.split(','))),source_underwear=frame_only)
        (OUT/'form_study_report.json').write_text(json.dumps(REPORT,indent=2)+'\n')
        print('FORM_STUDY_DONE',OUT,flush=True)
        return
    if args.shoulder_study:
        REPORT.update(studyOnly=True,productionOutputsWritten=False,
            studyInputJson=str(args.body_json.resolve()),
            studyInputJsonSha256=input_sha,
            studyRendererSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
        render_shoulder_study(render=not args.no_render,part_ids=args.diagnostic_parts,
            pose_names=tuple(args.shoulder_poses.split(',')))
        (OUT/'shoulder_study_report.json').write_text(json.dumps(REPORT,indent=2)+'\n')
        print('SHOULDER_STUDY_DONE',OUT,flush=True)
        return
    if args.anatomy_study:
        REPORT.update(studyOnly=True, productionOutputsWritten=False,
            studyInputJson=str(args.body_json.resolve()),
            studyInputJsonSha256=input_sha,
            studyRendererSha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
        render_anatomy_study(render=not args.no_render)
        (OUT/'anatomy_study_report.json').write_text(json.dumps(REPORT, indent=2)+'\n')
        print('ANATOMY_STUDY_DONE', OUT, flush=True)
        return
    if args.ribcage_study:
        REPORT['studyOnly'] = True
        REPORT['productionOutputsWritten'] = False
        REPORT['studyInputJson'] = str(args.body_json.resolve())
        REPORT['studyInputJsonSha256'] = input_sha
        REPORT['studyRendererSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
        REPORT['ribcageStudyScope'] = ('Supplied staged geometry only, orthographic front/side/oblique/back clay; '
                                       'Chest1 bra hidden, lower garment retained, no height-band colouring. '
                                       'Only the nearer (+X) arm/hand parts hidden in profile to expose the torso silhouette; '
                                       'no source geometry deleted. '
                                       'The renderer does not certify zero breast volume or reconstruct anatomy.')
        REPORT['ribcageStudyRenders'] = render_chest_clay_views(
            prefix='ribcage_clay_', include_back=True, study_scene=OUT/'ribcage_study.blend',
            render=not args.no_render, hide_profile_arms=True)
        (OUT/'ribcage_study_report.json').write_text(json.dumps(REPORT, indent=2)+'\n')
        print('RIBCAGE_STUDY_DONE', OUT, flush=True)
        return
    inspect_and_export()
    scene_path = str(OUT / (STEM + '.blend'))
    bpy.ops.wm.save_as_mainfile(filepath=scene_path)
    if not args.no_render:
        # Render the delivered scene from a fresh dependency graph. glTF's
        # evaluated temporary meshes must not remain in Cycles' export cache.
        bpy.ops.wm.open_mainfile(filepath=scene_path)
        render_views('body_' if args.body_only else '')
        if args.body_only:
            # Loading the saved file invalidates old datablock references.
            RIG = bpy.data.objects['Robert reference rig — authoring only']
            render_body_details()
    (OUT / 'scene_report.json').write_text(json.dumps(REPORT, indent=2) + '\n')
    print('B4_SCENE_DONE', OUT, flush=True)


if __name__ == '__main__':
    main()
