#!/usr/bin/env python3
"""Decode the delivered Body3 surface NIF against frozen authoring inputs.

This suite deliberately does not call the native writer or its merge helper.
It verifies static native resources, not OpenMW assembly, animations or art fit.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import struct
import unittest

import numpy as np
from PIL import Image

from build_dark_seducer_blockout import export_body


ROOT = Path(__file__).resolve().parents[1]
BODY_SHA256 = '1b0853cd58cb06425decf66e16a3547309a4deef82a754ca0a753eb1266994f7'
SOURCE_SHA256 = 'd8245a982758795baf710f299f6a4e7fe6986d15a825604c65433efdd3887bcd'
CLOTH_NAMES = ('Tri Chest 1', 'Tri Groin 1')
OWNED_WEIGHT_PARTS = {
    'Tri Left Upper Arm', 'Tri Right Upper Arm', 'Tri Chest 0',
    'Tri Right Upper Leg', 'Tri Right Knee',
}
CONTEXT = None


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def repo_path(value):
    path = Path(value)
    return path.resolve() if path.is_absolute() else (ROOT / path).resolve()


def dense_weights(mesh, bones):
    result = np.zeros((len(bones), len(mesh['vertices'])), dtype=np.float64)
    index = {name: i for i, name in enumerate(bones)}
    for bone, entries in mesh['weights'].items():
        assert bone in index, ('Unknown weight bone', mesh['name'], bone)
        seen = set()
        for vertex, weight in entries:
            assert vertex not in seen, ('Duplicate bone/vertex weight', mesh['name'], bone, vertex)
            assert 0 <= vertex < result.shape[1] and np.isfinite(weight) and 0 <= weight <= 1.001
            seen.add(vertex)
            result[index[bone], vertex] = weight
    return result


def expected_meshes(body, garments):
    """Independent ordered concatenation; no welding or weight interpolation."""
    groups = {
        'Tri Chest 1': [row for row in garments['meshes'] if row['garmentGroup'] == 'chest'],
        'Tri Groin 1': [row for row in garments['meshes'] if row['garmentGroup'] in ('hips', 'knot')],
    }
    assert len(groups['Tri Chest 1']) == 3 and len(groups['Tri Groin 1']) == 7
    assert sum(map(len, groups.values())) == len(garments['meshes']) == 10
    merged, metadata = {}, {}
    for name, pieces in groups.items():
        row = dict(name=name, vertices=[], normals=[], uv=[], faces=[], weights={})
        metadata[name] = []
        for piece in pieces:
            vertex_start, face_start = len(row['vertices']), len(row['faces'])
            for key in ('vertices', 'normals', 'uv'):
                row[key].extend(piece[key])
            row['faces'].extend([[vertex_start + v for v in face] for face in piece['faces']])
            for bone, entries in piece['weights'].items():
                row['weights'].setdefault(bone, []).extend(
                    [[vertex_start + vertex, weight] for vertex, weight in entries])
            metadata[name].append(dict(sourceMesh=piece['name'], vertexStart=vertex_start,
                vertexCount=len(piece['vertices']), faceStart=face_start, faceCount=len(piece['faces'])))
        merged[name] = row
    return [merged.get(row['name'], row) for row in body['meshes']], metadata


def inverse_binds(mesh):
    # The established decoder emits nonempty palettes and matching spheres in
    # native NiSkinData order. Match by bone identity, never palette index.
    spheres = mesh['nativeLayout']['boneSpheres']
    assert len(spheres) == len(mesh['weights'])
    return dict(zip(mesh['weights'], spheres))


def context(args):
    manifest_path = args.manifest.resolve()
    manifest = json.loads(manifest_path.read_text())
    data_root = Path(manifest['dataRoot'])
    assert data_root.is_absolute(), 'The manifest must identify an absolute owned data root'
    data_root = data_root.resolve()
    body_path = repo_path(manifest['sourceBody']['path'])
    garment_path = repo_path(manifest['garments']['path'])
    body = json.loads(body_path.read_text())
    garments = json.loads(garment_path.read_text())
    source_path = args.source.resolve() if args.source else repo_path(manifest['sourceNif']['path'])
    model_path = args.model.resolve()
    assert model_path == (data_root / manifest['nativeModel']['path']).resolve()
    assert model_path != source_path and not source_path.is_relative_to(data_root)
    expected, groups = expected_meshes(body, garments)
    inputs = {body_path: sha256(body_path), garment_path: sha256(garment_path), source_path: sha256(source_path)}
    for key in ('authoringProfile', 'nativeProfile'):
        if key in manifest:
            path = repo_path(manifest[key]['path'])
            inputs[path] = sha256(path)
    for entry in manifest.get('externalSources', []):
        path = repo_path(entry['path'])
        assert sha256(path) == entry['sha256'], ('Changed external input', str(path))
        inputs[path] = sha256(path)
    source, native = export_body(source_path), export_body(model_path)
    return dict(manifest=manifest, manifest_path=manifest_path, data_root=data_root,
        body_path=body_path, garment_path=garment_path, body=body, garments=garments,
        source_path=source_path, source=source, model_path=model_path, native=native,
        expected=expected, groups=groups, inputs=inputs)


class SurfaceNativeChecks(unittest.TestCase):
    def test_frozen_inputs_hashes_and_unmodified_dependencies(self):
        c, m = CONTEXT, CONTEXT['manifest']
        self.assertEqual(sha256(c['body_path']), BODY_SHA256)
        self.assertEqual(m['sourceBody']['sha256'], BODY_SHA256)
        self.assertEqual(sha256(c['garment_path']), m['garments']['sha256'])
        self.assertEqual(c['garments']['sourceBodySha256'], BODY_SHA256)
        self.assertEqual(c['body']['sha256'], SOURCE_SHA256)
        self.assertEqual(sha256(c['source_path']), SOURCE_SHA256)
        self.assertEqual(m['sourceNif']['sha256'], SOURCE_SHA256)
        self.assertEqual(sha256(c['model_path']), m['nativeModel']['sha256'])
        for key in ('authoringProfile', 'nativeProfile'):
            if key in m:
                self.assertEqual(sha256(repo_path(m[key]['path'])), m[key]['sha256'], key)
        for path, before in c['inputs'].items():
            self.assertEqual(sha256(path), before, str(path))

    def test_shape_selection_names_order_and_replaced_old_underwear(self):
        c = CONTEXT
        self.assertEqual(len(c['native']['meshes']), 17)
        self.assertEqual([r['name'] for r in c['native']['meshes']], [r['name'] for r in c['body']['meshes']])
        self.assertEqual([r['name'] for r in c['expected']], [r['name'] for r in c['native']['meshes']])
        for name, vertices, faces in (('Tri Chest 1', 12102, 17920), ('Tri Groin 1', 19116, 31376)):
            row = next(r for r in c['native']['meshes'] if r['name'] == name)
            self.assertEqual((len(row['vertices']), len(row['faces'])), (vertices, faces), name)
            old = next(r for r in c['body']['meshes'] if r['name'] == name)
            self.assertNotEqual(len(row['vertices']), len(old['vertices']), 'Old Robert underwear survived')
        if 'mergeMetadata' in c['manifest']:
            self.assertEqual(c['manifest']['mergeMetadata']['groups'], c['groups'])

    def test_exact_triangle_connectivity_and_native_ushort_limits(self):
        for expected, actual in zip(CONTEXT['expected'], CONTEXT['native']['meshes']):
            with self.subTest(mesh=actual['name']):
                self.assertEqual(actual['faces'], expected['faces'])
                count = len(actual['vertices'])
                self.assertTrue(3 < count < 65536)
                self.assertTrue(0 < len(actual['faces']) < 65536)
                faces = np.asarray(actual['faces'])
                self.assertEqual(faces.shape[1], 3)
                self.assertTrue(np.all((0 <= faces) & (faces < count)))
                for entries in actual['weights'].values():
                    self.assertLess(len(entries), 65536)

    def test_positions_normals_and_uv_are_full_float32_authoring_data(self):
        for expected, actual in zip(CONTEXT['expected'], CONTEXT['native']['meshes']):
            for key, tolerance in (('vertices', 5e-5), ('normals', 2e-6), ('uv', 2e-6)):
                with self.subTest(mesh=actual['name'], field=key):
                    target = np.asarray(expected[key], dtype=np.float32).astype(np.float64)
                    values = np.asarray(actual[key], dtype=np.float64)
                    self.assertEqual(values.shape, target.shape)
                    self.assertTrue(np.isfinite(values).all())
                    np.testing.assert_allclose(values, target, rtol=0, atol=tolerance)
                    # World matrices are identity in this asset. Preserve the
                    # authored Groin0 normal exception; do not normalize it.
                    np.testing.assert_array_equal(values.astype(np.float32), target.astype(np.float32))

    def test_all_bone_weights_and_five_owned_skin_parts(self):
        c = CONTEXT
        bones = list(c['body']['bones'])
        changed = {row['name'] for row in c['body']['meshes']
                   if row.get('sourceWeights', row['weights']) != row['weights']}
        self.assertEqual(changed, OWNED_WEIGHT_PARTS)
        actual_by_name = {r['name']: r for r in c['native']['meshes']}
        source_by_name = {r['name']: r for r in c['source']['meshes']}
        for expected, actual in zip(c['expected'], c['native']['meshes']):
            with self.subTest(mesh=actual['name']):
                self.assertEqual(set(actual['weights']), set(expected['weights']))
                target = dense_weights(expected, bones).astype(np.float32)
                result = dense_weights(actual, bones)
                np.testing.assert_array_equal(result.astype(np.float32), target)
                self.assertLess(float(abs(result.sum(axis=0)-1).max()), 1e-6)
        for name in changed:
            original = dense_weights(source_by_name[name], bones)
            actual = dense_weights(actual_by_name[name], bones)
            self.assertGreater(float(abs(actual-original).max()), .001, name)
        for name in CLOTH_NAMES:
            actual = actual_by_name[name]
            self.assertIn('Bip01 Pelvis', actual['weights'], name)
            self.assertGreater(sum(weight for _, weight in actual['weights']['Bip01 Pelvis']), 1)

    def test_bone_hierarchy_world_and_inverse_bind_are_native_source(self):
        c = CONTEXT
        self.assertEqual(c['native']['bones'], c['source']['bones'])
        self.assertEqual(c['native']['bones'], c['body']['bones'])
        reference = {}
        for mesh in c['source']['meshes']:
            for bone, entry in inverse_binds(mesh).items():
                bind = entry['inverseBind']
                if bone in reference:
                    self.assertEqual(bind, reference[bone], bone)
                reference[bone] = bind
        body_by_name = {r['name']: r for r in c['body']['meshes']}
        for mesh in c['native']['meshes']:
            self.assertEqual(mesh['nativeLayout']['world'], body_by_name[mesh['name']]['nativeLayout']['world'])
            np.testing.assert_array_equal(mesh['nativeLayout']['world'], np.eye(4))
            for bone, entry in inverse_binds(mesh).items():
                self.assertEqual(entry['inverseBind'], reference[bone], (mesh['name'], bone))

    def test_geometry_and_every_weighted_bone_culling_sphere(self):
        data = CONTEXT['model_path'].read_bytes()
        for mesh in CONTEXT['native']['meshes']:
            vertices = np.asarray(mesh['vertices'])
            layout = mesh['nativeLayout']
            world = np.asarray(layout['world'])
            local = (vertices-world[:3, 3]) @ np.linalg.inv(world[:3, :3]).T
            bounds = [dict(offset=layout['boundsOffset'])] + layout['boneSpheres']
            for entry in bounds:
                points = local
                if 'inverseBind' in entry:
                    bind = entry['inverseBind']
                    points = local[entry['vertexIndices']] @ (np.reshape(bind[:9], (3, 3))*bind[12]).T + bind[9:12]
                center_radius = np.asarray(struct.unpack_from('<4f', data, entry['offset']))
                self.assertTrue(np.isfinite(center_radius).all())
                self.assertGreater(center_radius[3], 0)
                distance = np.linalg.norm(points-center_radius[:3], axis=1)
                self.assertLessEqual(float(distance.max()), float(center_radius[3])+.0001, mesh['name'])

    def test_closed_one_sided_native_cloth_and_nonzero_faces(self):
        for mesh in CONTEXT['native']['meshes']:
            self.assertTrue(mesh['renderState']['oneSided'], mesh['name'])
            self.assertEqual(mesh['renderState']['faceDrawMode'], 1, mesh['name'])
            if mesh['name'] not in CLOTH_NAMES:
                continue
            # Thickness-wall vertices have explicit hard splits. Weld only by
            # positions within 1e-5 native units for this topology audit. The
            # circumference seam has sin(-pi)/sin(pi) roundoff, not a real slit.
            # Leave all delivered vertices, UVs and indices unchanged.
            points = np.asarray(mesh['vertices'])
            _, remap = np.unique(np.round(points, 5), axis=0, return_inverse=True)
            geometric_edges = Counter()
            for a, b, c in remap[np.asarray(mesh['faces'])]:
                geometric_edges.update((tuple(sorted((a, b))), tuple(sorted((b, c))), tuple(sorted((c, a)))))
            # A coincident seam may have more than two incident triangles;
            # absence of a one-sided boundary is the bounded shell assertion.
            self.assertEqual(sum(count == 1 for count in geometric_edges.values()), 0, mesh['name'])
            triangles = points[np.asarray(mesh['faces'])]
            areas = np.linalg.norm(np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0]), axis=1)
            self.assertTrue(np.all(areas > 1e-10), mesh['name'])

    def test_owned_native_texture_paths_and_no_external_pixel_dependency(self):
        c = CONTEXT
        paths = {role: entry['nativePath'].replace('\\', '/') for role, entry in c['manifest']['textures'].items()}
        self.assertEqual(set(paths), {'skin', 'cloth'})
        for path in paths.values():
            self.assertTrue(path.startswith('textures/Requiem/bodies/'), path)
            self.assertFalse(Path(path).is_absolute())
            self.assertNotIn('..', Path(path).parts)
            self.assertTrue((c['data_root']/path).is_file(), path)
        for mesh in c['native']['meshes']:
            role = 'cloth' if mesh['name'] in CLOTH_NAMES else 'skin'
            self.assertEqual(mesh['sourceTexture'].replace('\\', '/'), paths[role], mesh['name'])
        self.assertNotIn(b'bbr\\', c['model_path'].read_bytes().lower())
        self.assertNotIn(b'bbr/', c['model_path'].read_bytes().lower())

    def test_texture_file_pixel_hashes_and_native_v_orientation(self):
        c = CONTEXT
        for role, entry in c['manifest']['textures'].items():
            with self.subTest(texture=role):
                source_path = repo_path(entry['sourcePath'])
                native_path = c['data_root']/entry['nativePath'].replace('\\', '/')
                self.assertEqual(sha256(source_path), entry['sourceSha256'])
                self.assertEqual(sha256(native_path), entry['nativeSha256'])
                self.assertEqual(entry['orientation'], 'flipY')
                with Image.open(source_path) as source, Image.open(native_path) as native:
                    expected = source.convert('RGBA').transpose(Image.Transpose.FLIP_TOP_BOTTOM)
                    actual = native.convert('RGBA')
                    self.assertEqual(actual.size, expected.size)
                    self.assertEqual(actual.getchannel('A').getextrema(), (255, 255))
                    self.assertEqual(actual.tobytes(), expected.tobytes())
                    self.assertEqual(hashlib.sha256(actual.tobytes()).hexdigest(), entry['pixelSha256'])
                    # A no-op copy must fail this test even if its file/hash
                    # manifest was updated along with the erroneous output.
                    self.assertNotEqual(actual.tobytes(), source.convert('RGBA').tobytes())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', type=Path, required=True)
    parser.add_argument('--manifest', type=Path, required=True)
    parser.add_argument('--source', type=Path)
    args = parser.parse_args()
    global CONTEXT
    CONTEXT = context(args)
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(SurfaceNativeChecks)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    for path, before in CONTEXT['inputs'].items():
        assert sha256(path) == before, ('Input changed while native suite ran', str(path))
    print('UNTESTED: native actor assembly, KF animations, equipment and game lighting')
    raise SystemExit(0 if result.wasSuccessful() else 1)


if __name__ == '__main__':
    main()
