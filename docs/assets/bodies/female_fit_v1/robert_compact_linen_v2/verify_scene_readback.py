"""Read-only saved Blender scene QA; writes only a small evidence receipt."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'tools'))
from build_dark_seducer_blockout import export_body
from review_requiem_linen_wraps import pose_points, recipe_matrices

parser = argparse.ArgumentParser()
parser.add_argument('--component', type=Path, required=True)
parser.add_argument('--output', type=Path, default=Path(__file__).with_name('scene_readback.json'))
args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
model = args.component / 'meshes/Requiem/bodies/robert_frame/im_f.nif'
native = export_body(model)
recipe_file = ROOT / 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/candidate/form_study_report.json'
recipes = json.loads(recipe_file.read_text())['formStudy']['poses']
recipe = next(row['recipe'] for row in recipes if row['pose'] == 'a')
matrices = recipe_matrices(native, recipe)
current = bpy.data.collections['Current linen wraps']
previous = bpy.data.collections['Previous underwear']
assert not current.hide_viewport and previous.hide_viewport
assert len(current.objects) == len(previous.objects) == 17
assert all(not obj.hide_render and obj.visible_get() for obj in current.objects)
assert all(obj.hide_render and not obj.visible_get() for obj in previous.objects)
rows = []
for expected in native['meshes']:
    obj = current.objects['after ' + expected['name']]
    assert obj.type == 'MESH' and len(obj.data.vertices) == len(expected['vertices'])
    assert np.max(abs(np.asarray(obj.matrix_world) - np.eye(4))) < 1e-8
    coords = np.empty(len(obj.data.vertices) * 3, dtype=np.float64)
    obj.data.vertices.foreach_get('co', coords)
    coords = coords.reshape(-1, 3)
    assert np.isfinite(coords).all(), obj.name
    error = float(np.max(abs(coords - pose_points(expected, matrices))))
    assert error < 1e-4, (obj.name, error)
    rows.append({'mesh': obj.name, 'vertices': len(coords), 'maximumAPoseVertexError': error})
for collection in (current, previous):
    for obj in collection.objects:
        for vertex in obj.data.vertices:
            assert np.isfinite(tuple(vertex.co)).all() and np.isfinite(tuple(vertex.normal)).all(), obj.name
        for normal in obj.data.corner_normals:
            assert np.isfinite(tuple(normal.vector)).all(), obj.name
images = []
for image in bpy.data.images:
    if not image.filepath:
        continue
    assert image.packed_file is not None, image.name
    images.append({'image': image.name, 'packed': True, 'size': list(image.size)})
assert images
scene = Path(bpy.data.filepath)
args.output.write_text(json.dumps({'status': 'PASS independent reopened Blender scene readback',
    'scene': str(scene.relative_to(ROOT)), 'sceneSha256': hashlib.sha256(scene.read_bytes()).hexdigest(),
    'nativeModelSha256': hashlib.sha256(model.read_bytes()).hexdigest(),
    'currentAssemblyVisible': True, 'previousAssemblyHidden': True, 'currentAssemblyParts': len(rows),
    'savedPose': 'A', 'maximumVertexError': max(row['maximumAPoseVertexError'] for row in rows),
    'currentAndPreviousCoordinatesAndNormalsFinite': True, 'allFileTexturesPacked': True,
    'images': images, 'meshes': rows, 'nativeGameAcceptance': 'UNTESTED'}, indent=2) + '\n')
print('SCENE READBACK PASS:', args.output)
