"""Reopen the saved trial and compare it with the user-selected V4 scene."""
import hashlib
import json
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
PROFILE = json.loads((ROOT/'tools/body_assets/breton_head_finish_v5.json').read_text())
OUT = ROOT/PROFILE['output']


def snapshot():
    result = {}
    for obj in bpy.data.objects:
        if obj.type != 'MESH':
            continue
        mesh = obj.data
        result[obj.name] = {
            'vertices': [tuple(v.co) for v in mesh.vertices],
            'polygons': [tuple(p.vertices) for p in mesh.polygons],
            'matrix': [tuple(row) for row in obj.matrix_world],
            'uv': [[tuple(row.uv) for row in layer.data] for layer in mesh.uv_layers],
            'weights': [[(g.group, g.weight) for g in v.groups] for v in mesh.vertices],
            'keys': {key.name: [tuple(v.co) for v in key.data]
                     for key in mesh.shape_keys.key_blocks} if mesh.shape_keys else {},
        }
    return result


source = ROOT/PROFILE['sourceBlend']
assert hashlib.sha256(source.read_bytes()).hexdigest() == PROFILE['sourceBlendSha256']
bpy.ops.wm.open_mainfile(filepath=str(source))
before = snapshot()
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Breton_Robert_V5.blend'))
after = snapshot()
for name, data in before.items():
    assert after[name] == data, name
assert set(after)-set(before) == {'Breton MakeHuman bob01'}
hair = bpy.data.objects['Breton MakeHuman bob01']
hair.data.calc_loop_triangles()
export = json.loads((OUT/'hair_geometry.json').read_text())['meshes'][0]
rows, faces, lookup = [], [], {}
for tri in hair.data.loop_triangles:
    face = []
    for vi, li in zip(tri.vertices, tri.loops):
        uv = hair.data.uv_layers.active.data[li].uv
        key = (vi, float(uv.x), float(uv.y))
        if key not in lookup:
            lookup[key] = len(rows)
            v = hair.data.vertices[vi]
            rows.append([*v.co, *v.normal, uv.x, 1-uv.y, 1, 1, 1, 1])
        face.append(lookup[key])
    faces.append(face)
np.testing.assert_allclose(rows, export['vertices'], atol=1e-7, rtol=0)
assert faces == export['faces']
maps = [n.image for obj in (hair, bpy.data.objects['Breton · MakeHuman V4'])
        for mat in obj.data.materials for n in mat.node_tree.nodes
        if n.type == 'TEX_IMAGE' and n.image]
assert maps and all(im.packed_file for im in maps)
report = {
    'status': 'PASS saved-scene readback',
    'preservedMeshCount': len(before),
    'exactFields': list(next(iter(before.values()))),
    'headKeys': list(before['Breton · MakeHuman V4']['keys']),
    'hairNativeExportMatchesSavedScene': True,
    'textureMapsPacked': True,
    'sourceSha256': PROFILE['sourceBlendSha256'],
}
(OUT/'saved_scene_verification.json').write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report))
