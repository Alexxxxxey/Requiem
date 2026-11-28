"""Verify the frozen V4 leg-seam triangles survive V5's bounded refinement."""
import hashlib
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from body_study_wraps import make_pelvic_linen_shell, review_geometry
from review_requiem_linen_wraps import pose_points
from test_robert_underwear import posed_normals
from test_sleep_variants import sampler

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v5'
profile_path = root / 'tools/body_assets/robert_compact_linen_v5.json'
profile_raw = profile_path.read_bytes()
profile = json.loads(profile_raw)
assert profile['lowerLoincloth']['refine']['maxAbsX'] == 10.5
assert profile['lowerLoincloth']['wrapRelief']['lateralFadeX'] == [9.5, 11.0]
body_path = root / profile['compactFit']['bodyJson']
body_raw = body_path.read_bytes()
body = json.loads(body_raw)
v4_raw = (root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4/garments.json').read_bytes()
v4 = next(row for row in json.loads(v4_raw)['meshes'] if row.get('constructionRole') == 'pelvic_linen_shell')
v5 = make_pelvic_linen_shell(body, profile)
skin = next(row for row in body['meshes'] if row['name'] == 'Tri Groin 0')
v4_parent, v5_parent = np.asarray(v4['sourceSurfaceFaceIndices']), np.asarray(v5['sourceSurfaceFaceIndices'])
v4_faces, v5_faces = np.asarray(v4['faces']), np.asarray(v5['faces'])


def corner_weights(panel, face):
    values = {bone: dict(entries) for bone, entries in panel['weights'].items()}
    return [{bone: entries[index] for bone, entries in values.items() if index in entries} for index in face]


preservation = []
for parent in (413, 844):
    old = np.flatnonzero(v4_parent == parent)
    new = np.flatnonzero(v5_parent == parent)
    assert len(old) == len(new) == 1
    old_face, new_face = v4_faces[old[0]], v5_faces[new[0]]
    assert np.array_equal(np.asarray(v4['vertices'])[old_face], np.asarray(v5['vertices'])[new_face])
    assert corner_weights(v4, old_face) == corner_weights(v5, new_face)
    preservation.append({'sourceFace': parent, 'v4OwnFace': int(old[0]), 'v5OwnFace': int(new[0]),
        'exactRestCoordinates': True, 'exactFinalCornerWeights': True, 'triangleCount': 1})

bank = root / 'Animations/xbase_anim/requiem_bed.kf'
bank_raw = bank.read_bytes()
channels, keys, at = sampler(bank_raw)
fk = rig_fk(body['bones'])
inverse = {name: np.linalg.inv(np.asarray(row['world'])) for name, row in body['bones'].items()}
results = []
for side in ('south', 'north'):
    for suffix in ('', 'sleep2'):
        group = 'requiembed'+side+suffix
        start, loop_start, loop_stop, stop = [keys[group+': '+key] for key in ('start', 'loop start', 'loop stop', 'stop')]
        for phase, stamp in (('entry2.4', start+2.4), ('entry70', start+.70*(loop_start-start)),
                             ('rise_mid', (loop_stop+stop)*.5)):
            world = fk({name: [at(name, c, float(stamp)) for c in (0, 1)] for name in channels})
            matrices = {name: world[name] @ inverse[name] for name in inverse}
            skin_points = pose_points(skin, matrices)
            v4_points, v5_points = pose_points(v4, matrices), pose_points(v5, matrices)
            shader = posed_normals(v5, matrices)
            old_shader = posed_normals(v4, matrices)
            row = {'group': group, 'phase': phase, 'nativeTime': float(stamp), 'facets': []}
            for kept in preservation:
                parent, own = kept['sourceFace'], kept['v5OwnFace']
                face = v5_faces[own]
                triangle = v5_points[face]
                old_triangle = v4_points[v4_faces[kept['v4OwnFace']]]
                assert np.array_equal(triangle, old_triangle)
                source = skin_points[np.asarray(skin['faces'][parent])]
                normal = np.cross(triangle[1]-triangle[0], triangle[2]-triangle[0])
                source_normal = np.cross(source[1]-source[0], source[2]-source[0])
                shade = shader[face].mean(0)
                old_shade = old_shader[v4_faces[kept['v4OwnFace']]].mean(0)
                cosine = float(normal @ source_normal/(np.linalg.norm(normal)*np.linalg.norm(source_normal)))
                row['facets'].append({'sourceFace': parent, 'ownFace': own,
                    'exactV4PosedCoordinates': True, 'sourceRelativeNormalCosine': cosine,
                    'shaderGeometricNormalCosine': float(normal @ shade/(np.linalg.norm(normal)*np.linalg.norm(shade))),
                    'v4ShaderGeometricNormalCosine': float(normal @ old_shade/(np.linalg.norm(normal)*np.linalg.norm(old_shade))),
                    'maximumRestNormalDifferenceFromV4': float(np.max(np.linalg.norm(
                        np.asarray(v5['normals'])[face]-np.asarray(v4['normals'])[v4_faces[kept['v4OwnFace']]], axis=1))),
                    'posedTriangleArea': float(np.linalg.norm(normal)*.5)})
                assert cosine > 0
            results.append(row)

assert body_path.read_bytes() == body_raw and bank.read_bytes() == bank_raw and profile_path.read_bytes() == profile_raw
report = {'status': 'PASS exact V4 leg-seam coordinates/weights/posed coordinates and positive parent-normal agreement',
    'scope': __doc__+' Helper doubles and12selected actualKF poses; native-float, broad visibility and final art remain separate.',
    'profileSha256': hashlib.sha256(profile_raw).hexdigest(), 'bodySha256': hashlib.sha256(body_raw).hexdigest(),
    'bankSha256': hashlib.sha256(bank_raw).hexdigest(), 'lowerConfig': profile['lowerLoincloth'],
    'geometry': review_geometry({'meshes': [v5], 'sourceBodySha256': hashlib.sha256(body_raw).hexdigest()}, body),
    'preservation': preservation, 'poses': results}
(evidence / 'leg_seam_nonregression.json').write_text(json.dumps(report, indent=2)+'\n')
print(report['status'])
print(json.dumps({'vertices': len(v5['vertices']), 'faces': len(v5['faces']),
    'worstParentNormalCosine': min(f['sourceRelativeNormalCosine'] for row in results for f in row['facets']),
    'worstShaderNormalCosine': min(f['shaderGeometricNormalCosine'] for row in results for f in row['facets'])}, indent=2))
