#!/usr/bin/env python3
"""Read-only real plate-stack check with a rejected vertex-only fixture.

Run through Blender. The accepted full T scene must pass the canonical stack
owner; the durable four-core fixture must fail the same unchanged gate.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import check_dark_seducer_construction as construction
import check_dark_seducer_fit as fit
import armor_mesh_contacts as contacts


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def actual_stack(scene, profile, *, core_only=False):
    construction.SETTINGS = profile['constructionChecks']
    construction.FIT_SETTINGS = profile['fitChecks']
    construction.EPS = construction.SETTINGS['crossingEpsilonNative']
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    graph = bpy.context.evaluated_depsgraph_get()
    collection = bpy.data.collections['Armor']
    objects = [obj for obj in collection.objects
               if obj.type in ('MESH', 'CURVE') and not obj.hide_render]
    names = {obj.name for obj in objects}
    expected = {f'Hip {side} / curved leaf {tier}'
                for side in (-1, 1) for tier in (0, 1)}
    assert expected <= names, 'Missing actual upper/lower core geometry'
    if core_only:
        assert names == expected, 'The rejected fixture must contain only its four real cores'
        assert not any(obj.type == 'ARMATURE' for obj in bpy.context.scene.objects)
    surfaces = [fit.evaluated_surface(obj, graph) for obj in objects]
    cores = [surface for surface in surfaces if surface['name'] in expected]
    closed = [construction.closed([surface]) for surface in cores]
    assert all(row['status'] == 'PASS' for row in closed), 'Control requires actual closed core shells'
    review = construction.skirt_plate_stack(surfaces, profile)
    assert review is not None
    return dict(review=review, actualClosedCores=closed,
                actualCoreVertices=sum(len(surface['vertices']) for surface in cores),
                actualCoreTriangles=sum(len(surface['faces']) for surface in cores))


def main():
    fixtures = ROOT / 'docs/assets/dark_seducer/frame_fit_v14/reproduce_checks'
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--rejected-scene', type=Path,
                        default=fixtures / 'rejected_vertex_only_nesting.blend')
    parser.add_argument('--rejected-profile', type=Path,
                        default=fixtures / 'rejected_vertex_only_nesting_profile.json')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    paths = [path.resolve() for path in (args.scene, args.profile,
                                        args.rejected_scene, args.rejected_profile)]
    pins = {str(path): digest(path) for path in paths}
    profile, rejected_profile = [json.loads(path.read_text()) for path in (paths[1], paths[3])]
    for group in ('fitChecks', 'constructionChecks'):
        for name, value in rejected_profile[group].items():
            assert name in profile[group] and profile[group][name] == value, \
                (group, name, 'Existing acceptance values must not change')
    positive = actual_stack(paths[0], profile)
    assert positive['review']['status'].startswith('PASS'), \
        'Accepted scene has real upper/lower core or trim intersections'
    negative = actual_stack(paths[2], rejected_profile, core_only=True)
    assert negative['review']['status'] == 'FAIL actual plate nesting', \
        'Rejected actual vertex-only stack was accepted'
    assert all(side['actualTransverseCrossings']['crossingTrianglePairs'] > 0
               for side in negative['review']['sides'].values()), \
        'Both actual rejected upper/lower core stacks must remain decisive'
    unchanged = all(digest(Path(path)) == pin for path, pin in pins.items())
    assert unchanged, 'Read-only regression modified an input'
    result = dict(
        status='PASS actual full plate stack and rejected closed-core vertex-only fixture',
        checkerSha256=digest(Path(__file__)),
        canonicalCheckerSha256=digest(Path(construction.__file__)),
        contactOwnerSha256=digest(Path(contacts.__file__)),
        inputSha256=pins,
        positiveActualFullStack=positive,
        negativeActualVertexOnlyStack=dict(status='PASS rejected actual closed-core crossings',
                                           **negative),
        inputFilesUnchanged=unchanged,
        scope='The same canonical whole upper/lower plate-stack owner over actual saved/evaluated geometry. The accepted scene includes real trim; the compact negative fixture contains four closed cores baked from a genuinely failed build. No scene/profile saved, contact excluded, or threshold changed. Not full motion, native or artistic acceptance.')
    args.output.resolve().write_text(json.dumps(result, indent=2) + '\n')
    print('PLATE_NESTING_REGRESSION', result['status'], flush=True)


if __name__ == '__main__':
    main()
