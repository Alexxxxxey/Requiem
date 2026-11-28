"""Check the exact zero-thickness native lower-garment construction."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from body_study_wraps import review_geometry
from build_dark_seducer_blockout import export_body

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--model', type=Path, default=Path('/private/tmp/requiem-linen-v4-stage/meshes/Requiem/bodies/robert_frame/im_f.nif'))
args = parser.parse_args()
root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4'
profile_path = root / 'tools/body_assets/robert_compact_linen_v4.json'
profile_raw = profile_path.read_bytes()
profile = json.loads(profile_raw)
garment_raw = (evidence / 'garments.json').read_bytes()
garments = json.loads(garment_raw)
assert garments['artProfileSha256'] == hashlib.sha256(profile_raw).hexdigest()
panel = next(row for row in garments['meshes'] if row.get('constructionRole') == 'pelvic_linen_shell')
body_raw = (root / profile['compactFit']['bodyJson']).read_bytes()
body = json.loads(body_raw)
geometry = review_geometry({'sourceBodySha256': hashlib.sha256(body_raw).hexdigest(), 'meshes': [panel]}, body)
model_raw = args.model.read_bytes()
native = export_body(args.model)
cloth = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 1')
n, m = panel['sourceSurfaceVertexCount'], panel['sourceSurfaceFaceCount']
points, normals, uv, faces = [np.asarray(cloth[key]) for key in ('vertices', 'normals', 'uv', 'faces')]
assert points.shape == (2*n, 3) and faces.shape == (2*m, 3)
assert np.array_equal(points[:n], points[n:])
assert np.array_equal(normals[:n], -normals[n:])
assert np.array_equal(uv[:n], uv[n:])
assert np.array_equal(faces[m:], faces[:m, ::-1]+n)
maximum_weight_pair_error = 0.
for entries in cloth['weights'].values():
    values = np.zeros(2*n)
    for index, weight in entries:
        values[index] = weight
    assert np.array_equal(values[:n], values[n:])
    maximum_weight_pair_error = max(maximum_weight_pair_error, float(np.max(abs(values[:n]-values[n:]))))
maximum_owner_point_error = float(np.max(abs(points-np.asarray(panel['vertices']))))
assert maximum_owner_point_error < 1e-5
assert args.model.read_bytes() == model_raw
report = {'status': 'PASS exact native coincident opposite-face construction',
    'scope': 'Native lower cloth static input identity proves paired lanes remain coincident under any common LBS matrices; no global skin/contact or game rendering assertion',
    'model': str(args.model), 'modelSha256': hashlib.sha256(model_raw).hexdigest(),
    'garmentsSha256': hashlib.sha256(garment_raw).hexdigest(),
    'profileSha256': hashlib.sha256(profile_raw).hexdigest(),
    'lowerConfig': profile['lowerLoincloth'], 'vertices': len(points), 'faces': len(faces),
    'frontVertices': n, 'oppositeFacePairs': m, 'wallVertices': 0,
    'exactCoincidentPositions': True, 'exactOppositeNormals': True,
    'exactDuplicateUV': True, 'exactReversedFacePairs': True,
    'exactDuplicateFinalWeights': True,
    'maximumWeightPairError': maximum_weight_pair_error,
    'maximumNativeOwnerPointError': maximum_owner_point_error, 'geometry': geometry}
(evidence / 'lower_thin_native_pairs.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({key: value for key, value in report.items() if key not in ('geometry', 'lowerConfig')}, indent=2))
