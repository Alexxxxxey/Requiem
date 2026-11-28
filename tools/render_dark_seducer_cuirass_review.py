"""Focused, read-only scene review; run with Blender --background --python FILE -- ARGS.

Optional rebuilding calls the existing cuirass owner in a temporary loaded scene.
The supplied .blend and all frozen BODY/head/rig/hair inputs are never saved over.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_dark_seducer_blockout as owner

REPO = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resolve(path):
    return path.resolve() if path.is_absolute() else (REPO / path).resolve()


def delete_role(prefix):
    removed = []
    for obj in list(bpy.data.collections['Armor'].objects):
        if obj.name.startswith(prefix):
            removed.append(obj.name)
            bpy.data.objects.remove(obj, do_unlink=True)
    return sorted(removed)


def setup_owner(profile, profile_path):
    body_path = resolve(Path(profile['bodyJson']))
    assert digest(body_path) == profile['bodyJsonSha256'], 'Frozen BODY digest mismatch'
    owner.BODY = json.loads(body_path.read_text())
    owner.ARMOR_PROFILE = profile
    owner.ARMOR_PROFILE['_profilePath'] = str(profile_path)
    owner.ARMOR_PROFILE['_profileSha256'] = digest(profile_path)
    owner.COLLECTIONS = {name: bpy.data.collections[name] for name in ('Armor', 'Body reference')}
    # The finished external head can supersede unused palette entries such as
    # Face lips. Reuse actual scene materials; the cuirass owner asks by name.
    owner.MATERIALS = {material.name: material for material in bpy.data.materials}
    for name, setting in profile['materials'].items():
        if name in owner.MATERIALS:
            continue
        owner.material(name, setting['color'], setting['metallic'], setting['roughness'])
        detail = profile.get('surfaceDetails', {}).get(name)
        if detail and detail.get('surfaceModel') in ('brushed_metal_v1', 'pebbled_leather_v1'):
            owner.armor_character_surface(name, detail)
    rigs = [obj for obj in bpy.data.collections['Body reference'].objects if obj.type == 'ARMATURE']
    assert len(rigs) == 1, 'Expected the existing frozen source rig'
    owner.RIG = rigs[0]
    owner.TORSO = owner.source_triangles(('chest 0', 'groin 0'))
    owner.NECK = owner.source_triangles(('neck', 'chest 0'))
    return body_path


def rebuild_cuirass(profile, profile_path):
    setup_owner(profile, profile_path)
    rig = owner.RIG
    pose={bone.name:{key:tuple(getattr(bone,key)) for key in ('location','rotation_euler','rotation_quaternion','rotation_axis_angle','scale')}
          for bone in rig.pose.bones}
    modes={bone.name:bone.rotation_mode for bone in rig.pose.bones}
    removed = delete_role('Cuirass')
    try:
        # The leather constructor uses frozen BODY arrays throughout. It must
        # not round-trip any original pose channel merely to build rest meshes.
        if not profile['geometry']['cuirass'].get('foundationOnly'):owner.reset_reference_pose()
        owner.cuirass()
    finally:
        if not profile['geometry']['cuirass'].get('foundationOnly'):
            for bone in rig.pose.bones:
                bone.rotation_mode=modes[bone.name]
                for key,value in pose[bone.name].items():setattr(bone,key,value)
        bpy.context.view_layer.update()
    for obj in bpy.data.collections['Armor'].objects:
        if obj.name.startswith('Cuirass'):
            obj['armorRole'] = 'cuirass'
            obj['armorSourceBodyJsonSha256'] = profile['bodyJsonSha256']
            obj['binding'] = ('source_torso_foundation' if 'sourceTorsoFoundationBinding' in obj else
                              'bone_parent' if obj.parent_type == 'BONE' else 'rigid_reference_bone')
    return removed


def near_arm_objects():
    graph = bpy.context.evaluated_depsgraph_get()
    candidates = []
    for obj in bpy.context.scene.objects:
        lower = obj.name.lower()
        body_arm = ('Body reference' in [c.name for c in obj.users_collection]
                    and any(token in lower for token in (' hand', ' wrist', ' forearm', ' upper arm')))
        armor_arm = obj.name.startswith(('Forearm', 'Glove'))
        if obj.type not in ('MESH', 'CURVE') or not (body_arm or armor_arm):
            continue
        evaluated = obj.evaluated_get(graph)
        data = bpy.data.meshes.new_from_object(evaluated)
        try:
            if data.vertices and sum((evaluated.matrix_world @ v.co).x for v in data.vertices) > 0:
                candidates.append(obj)
        finally:
            bpy.data.meshes.remove(data)
    return candidates


def rebuild_saved_pose_set(source_dir, destination, profile, profile_path):
    """Replace only the cuirass in the six already-authored baseline poses."""
    assert destination != source_dir and not destination.is_relative_to(source_dir)
    names=['armor_t_pose.blend','armor_a_pose.blend','armor_cast_pose.blend',
           'armor_stride_pose.blend','armor_sit_pose.blend','armor_full_body_view.blend']
    destination.mkdir(parents=True,exist_ok=True)
    sources={name:digest(source_dir/name) for name in names}
    poses=[];wearables=[]
    for name in names:
        bpy.ops.wm.open_mainfile(filepath=str(source_dir/name))
        removed=rebuild_cuirass(profile,profile_path)
        omitted=delete_role('Pauldron')
        wearables=[]
        for obj in bpy.data.collections['Armor'].objects:
            wearables.append({'name':obj.name,'type':obj.type,'role':obj.get('armorRole'),
                'binding':obj.get('binding'),
                'bone':obj.parent_bone if obj.parent_type=='BONE' else list(obj.vertex_groups.keys()) if obj.type=='MESH' else None,
                'sourceBodyPart':obj.get('sourceBodyPart'),
                'materials':[material.name for material in obj.data.materials]})
        bpy.ops.wm.save_as_mainfile(filepath=str(destination/name))
        poses.append({'file':name,'sourceSha256':sources[name],'sha256':digest(destination/name),
                      'cuirassRebuilt':True,'removedCuirass':len(removed),'removedPauldrons':len(omitted)})
    assert sources=={name:digest(source_dir/name) for name in names},'Protected baseline scene changed'
    report=json.loads((source_dir/'armor_study_report.json').read_text())
    report.pop('cuirassPressedShell',None)
    report['status']=profile['status']
    report['studyRendererSha256']=digest(Path(owner.__file__))
    report['studyReplacementRendererSha256']=digest(Path(__file__))
    report['cuirassLeatherFoundation']=owner.REPORT['cuirassLeatherFoundation']
    report['cuirassFoundationFairing']=owner.REPORT.get('cuirassFoundationFairing')
    report['cuirassFoundationFrontDrape']=owner.REPORT.get('cuirassFoundationFrontDrape')
    report['cuirassArmholeJoinRounding']=owner.REPORT.get('cuirassArmholeJoinRounding')
    report['cuirassBreastConformFit']=owner.REPORT.get('cuirassBreastConformFit')
    report['cuirassRearConstruction']=owner.REPORT.get('cuirassRearConstruction')
    report['armorStudy'].update(status=profile['status'],profile=str(profile_path),
        profileSha256=digest(profile_path),geometryParameters=profile['geometry'],
        wearables=wearables,authoringStage=profile.get('authoringStage'),
        bodyGeometryUVNormalsWeightsAndRigModified=False,
        nativeDelivery='UNIMPLEMENTED / authoring study only')
    for pose in report['formStudy']['poses']:
        pose['maximumPerMeshChangeNative']={key:value for key,value in pose.get('maximumPerMeshChangeNative',{}).items()
            if not key.startswith(('Cuirass','Pauldron'))}
        pose['cuirassMotionReadback']='Fresh independent foundation receipt required'
    report['formStudy'].update(savedScenes=names,views=[],viewFilter=[],
        scope='Existing source pose recipes retained exactly; only cuirass replaced with source-weighted leather foundation',
        userShapeAcceptance='UNTESTED',collisionOrEquipmentFit='UNTESTED pending fresh independent receipt')
    report['savedPoseReplacement']={'sourceDirectory':str(source_dir),'poses':poses,
        'preservation':'BODY/head/rig/Hair and every non-Cuirass/non-Pauldron object copied from source scenes',
        'native':'UNTESTED','profileSha256':digest(profile_path)}
    (destination/'armor_study_report.json').write_text(json.dumps(report,indent=2)+'\n')
    return poses


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--rebuild-cuirass', action='store_true')
    parser.add_argument('--without-pauldrons', action='store_true',
                        help='Explicit baseline comparison omission in temporary scene only')
    parser.add_argument('--save-trial', type=Path)
    parser.add_argument('--save-pose-set',type=Path,
                        help='Rebuild only the cuirass in all six baseline saved scenes into this new study directory')
    parser.add_argument('--diagnostic-profile-hide-near-arm', action='store_true')
    parser.add_argument('--views', default='front,rightprofile,back,oblique,rear_oblique,lower,armhole,collar')
    parser.add_argument('--leather-foundation', action='store_true',
                        help='Matched six-view and detail framing for the accepted leather-only sheet')
    parser.add_argument('--isolate-foundation',action='store_true',
                        help='Temporarily hide other armor and hair in the leather review renders')
    parser.add_argument('--save-isolated-viewer',type=Path,
                        help='Save an additional editable leather-focused viewer with other armor hidden')
    parser.add_argument('--viewer-direction', choices=('oblique', 'back'), default='oblique',
                        help='Opening direction of the saved leather-focused viewer')
    parser.add_argument('--pixels', type=int, default=900)
    parser.add_argument('--samples', type=int, default=16)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    scene_path, profile_path, output = resolve(args.scene), resolve(args.profile), resolve(args.output)
    assert output != scene_path.parent, 'Keep focused review in its own directory'
    if args.save_trial:
        args.save_trial = resolve(args.save_trial)
        assert args.save_trial != scene_path, 'Never overwrite the source scene'
    before = {'scene': digest(scene_path), 'profile': digest(profile_path)}
    profile = json.loads(profile_path.read_text())
    output.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    if args.save_isolated_viewer and not args.rebuild_cuirass:setup_owner(profile,profile_path)
    removed_cuirass = rebuild_cuirass(profile, profile_path) if args.rebuild_cuirass else []
    omit = args.without_pauldrons or not profile['geometry']['shoulders'].get('enabled', True)
    removed_pauldrons = delete_role('Pauldron') if omit else []
    scene = bpy.context.scene
    camera = scene.camera
    assert camera is not None, 'Use the existing actual scene camera and lighting'
    scene.render.resolution_x = scene.render.resolution_y = args.pixels
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    recipes = {
        'front': ((0, 361, 109), (0, 1, 109), 48),
        'rightprofile': ((360, 1, 109), (0, 1, 109), 48),
        'leftprofile': ((-360, 1, 109), (0, 1, 109), 48),
        'back': ((0, -359, 109), (0, 1, 109), 48),
        'oblique': ((255, 331, 117), (0, 1, 109), 48),
        'rear_oblique': ((255, -329, 117), (0, 1, 109), 48),
        'lower': ((90, 301, 107), (0, 4, 103), 29),
        'armhole': ((210, 171, 116), (7, 1, 113), 24),
        'collar': ((100, 301, 125), (0, 1, 118), 24),
        'shoulder_high_right': ((180,240,195),(10,2,117),17),
        'shoulder_high_left': ((-180,240,195),(-10,2,117),17),
        'shoulders_top_front': ((0,90,260),(0,1,116),34),
        'rear_arch': ((0,-300,119),(0,-2,113),22),
        'rear_bar': ((0,-300,102),(0,-3,100.3),25),
        'rear_oblique_right': ((255,-254,108),(0,1,108),37),
    }
    if args.leather_foundation:
        assert profile['geometry']['cuirass'].get('foundationOnly'), 'Leather framing requires leather-only stage'
        recipes.update({
            'front': ((0,361,108),(0,1,108),37),
            'rightprofile': ((360,1,108),(0,1,108),37),
            'leftprofile': ((-360,1,108),(0,1,108),37),
            'back': ((0,-359,108),(0,1,108),37),
            'oblique': ((255,256,108),(0,1,108),37),
            'rear_oblique': ((-255,-254,108),(0,1,108),37),
            'lower': ((-120,-279,104),(-5,-3,101),15),
            'armhole': ((200,201,116),(8,2,113),15),
            'collar': ((100,301,122),(0,1,118),15),
        })
    requested = args.views.split(',')
    assert requested and len(set(requested)) == len(requested)
    assert all(name in recipes for name in requested), requested
    views = []
    isolated=[obj for obj in bpy.data.collections['Armor'].objects if not obj.name.startswith('Cuirass')] if args.isolate_foundation else []
    if args.isolate_foundation:assert args.leather_foundation,'Isolated garment view requires explicit leather stage'

    def render(name, recipe, hidden=()):
        eye, target, scale = recipe
        states = [(obj, obj.hide_render, obj.hide_get()) for obj in hidden]
        try:
            for obj, _, _ in states:
                obj.hide_render = True
                obj.hide_set(True)
            camera.data.type, camera.data.ortho_scale = 'ORTHO', scale * owner.S
            camera.location = Vector(eye) * owner.S
            camera.rotation_euler = (Vector(target) * owner.S - camera.location).to_track_quat('-Z', 'Y').to_euler()
            scene.render.filepath = str(output / (name + '.png'))
            bpy.ops.render.render(write_still=True)
            views.append({'file': name + '.png', 'eyeNative': eye, 'targetNative': target,
                          'orthographicScaleNative': scale, 'hiddenObjects': [obj.name for obj in hidden],
                          'diagnosticCutaway': bool(hidden)})
        finally:
            for obj, render_hidden, view_hidden in states:
                obj.hide_render = render_hidden
                obj.hide_set(view_hidden)

    for name in requested:
        render(name, recipes[name],isolated)
    if args.diagnostic_profile_hide_near_arm:
        render('diagnostic_rightprofile_arm_hidden', recipes['rightprofile'], near_arm_objects())
    if args.save_trial:
        args.save_trial.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(args.save_trial))
    if args.save_isolated_viewer:
        destination=resolve(args.save_isolated_viewer)
        assert args.leather_foundation and destination!=scene_path
        states=[(obj,obj.hide_render,obj.hide_get()) for obj in isolated]
        try:
            for obj,_,_ in states:obj.hide_render=True;obj.hide_set(True)
            owner.RIG.hide_set(True)
            eye,target,scale=recipes[args.viewer_direction]
            camera.location=Vector(eye)*owner.S
            camera.rotation_euler=(Vector(target)*owner.S-camera.location).to_track_quat('-Z','Y').to_euler()
            camera.data.ortho_scale=scale*owner.S
            for screen in bpy.data.screens:
                for area in screen.areas:
                    if area.type=='VIEW_3D':
                        space=area.spaces.active;space.overlay.show_extras=False
                        space.shading.type='MATERIAL'
                        space.region_3d.view_location=Vector(target)*owner.S
                        space.region_3d.view_rotation=camera.rotation_euler.to_quaternion()
                        space.region_3d.view_distance=scale*owner.S
                        space.region_3d.view_perspective='ORTHO'
            destination.parent.mkdir(parents=True,exist_ok=True)
            bpy.ops.wm.save_as_mainfile(filepath=str(destination))
        finally:
            owner.RIG.hide_set(False)
            for obj,render_hidden,view_hidden in states:obj.hide_render=render_hidden;obj.hide_set(view_hidden)
    after = {'scene': digest(scene_path), 'profile': digest(profile_path)}
    assert before == after, 'Read-only source unexpectedly changed'
    report = {'status': 'RENDERED actual loaded geometry; art acceptance and game/native testing pending',
              'scene': str(scene_path), 'profile': str(profile_path), 'sourceBefore': before, 'sourceAfter': after,
              'rebuildCuirass': args.rebuild_cuirass, 'existingCuirassRemoved': removed_cuirass,
              'pauldronsOmitted': omit, 'removedPauldronObjects': removed_pauldrons,
              'frozenGeometry': 'BODY, head, rig, hair and all non-cuirass/non-pauldron objects were not rebuilt',
              'hairRefit': False, 'saveTrial': str(args.save_trial) if args.save_trial else None,
              'samples': args.samples, 'pixels': args.pixels, 'views': views,
              'isolatedViewer':str(resolve(args.save_isolated_viewer)) if args.save_isolated_viewer else None,
              'isolatedViewerDirection':args.viewer_direction if args.save_isolated_viewer else None,
              'foundationConstruction':owner.REPORT.get('cuirassLeatherFoundation'),
              'foundationFairing':owner.REPORT.get('cuirassFoundationFairing'),
              'foundationFrontDrape':owner.REPORT.get('cuirassFoundationFrontDrape'),
              'armholeJoinRounding':owner.REPORT.get('cuirassArmholeJoinRounding'),
              'breastConformFit':owner.REPORT.get('cuirassBreastConformFit'),
              'rearConstruction':owner.REPORT.get('cuirassRearConstruction')}
    (output / 'cuirass_review.json').write_text(json.dumps(report, indent=2) + '\n')
    if args.save_pose_set:
        assert profile['geometry']['cuirass'].get('foundationOnly'),'Pose replacement currently scoped to leather-only foundation'
        rebuild_saved_pose_set(scene_path.parent,resolve(args.save_pose_set),profile,profile_path)
    print('CUIRASS_REVIEW_DONE', output, flush=True)


if __name__ == '__main__':
    main()
