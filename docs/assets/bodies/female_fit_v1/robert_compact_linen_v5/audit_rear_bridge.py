"""Compare actual owned V4/V5 rear contours and bounded posed coverage.

Contours follow material points of the emitted triangle surfaces. Camera and
geometric-normal checks use the shared native-cull ray utility and unchanged
actual native actor surfaces. This is authoring evidence, not game acceptance.
"""
import copy
import hashlib
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from body_study_wraps import make_pelvic_linen_shell, review_geometry
from build_dark_seducer_blockout import export_body
from review_requiem_linen_wraps import pose_points, recipe_matrices
from test_robert_underwear import camera_facet_coverage, external_vertex_coverage
from test_sleep_variants import sampler

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v5'
profile_path = root / 'tools/body_assets/robert_compact_linen_v5.json'
profile_raw = profile_path.read_bytes()
profile = json.loads(profile_raw)
body_path = root / profile['compactFit']['bodyJson']
body_raw = body_path.read_bytes()
body = json.loads(body_raw)
v4_path = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4/garments.json'
v4_raw = v4_path.read_bytes()
v4 = next(row for row in json.loads(v4_raw)['meshes'] if row.get('constructionRole') == 'pelvic_linen_shell')
v5 = make_pelvic_linen_shell(body, profile)
native_path = Path('/private/tmp/requiem-linen-v4-stage/meshes/Requiem/bodies/robert_frame/im_f.nif')
native_raw = native_path.read_bytes()
native = export_body(native_path)
lower_index = next(i for i, row in enumerate(native['meshes']) if row['name'] == 'Tri Groin 1')
skin = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 0')
rest_skin = np.asarray(skin['vertices'])
skin_faces = np.asarray(skin['faces'])
centres = rest_skin[skin_faces].mean(1)
rear_face_ids = np.flatnonzero((abs(centres[:, 0]) < 3.75) & (centres[:, 1] < -4.)
                              & (centres[:, 2] > 72.) & (centres[:, 2] < 81.)).tolist()


def rear_material_point(panel, x, z):
    """Ray the rest surface along Y; return its rearmost triangle/bary point."""
    faces = np.asarray(panel['faces'])[:panel['outerFaceCount']]
    triangles = np.asarray(panel['vertices'])[faces]
    a = triangles[:, 0][:, [0, 2]]
    edge1 = triangles[:, 1][:, [0, 2]]-a
    edge2 = triangles[:, 2][:, [0, 2]]-a
    delta = np.asarray([x, z])-a
    det = edge1[:, 0]*edge2[:, 1]-edge1[:, 1]*edge2[:, 0]
    safe = np.where(abs(det) > 1e-12, det, 1.)
    u = (delta[:, 0]*edge2[:, 1]-delta[:, 1]*edge2[:, 0])/safe
    v = (edge1[:, 0]*delta[:, 1]-edge1[:, 1]*delta[:, 0])/safe
    valid = (abs(det) > 1e-12) & (u >= -1e-8) & (v >= -1e-8) & (u+v <= 1+1e-8)
    bary = np.stack((1-u-v, u, v), axis=1)
    y = np.einsum('bi,bi->b', bary, triangles[:, :, 1])
    index = int(np.argmin(np.where(valid, y, np.inf)))
    assert valid[index], ('Missing posterior material sample', x, z)
    return faces[index], bary[index]


samples = {name: {z: [rear_material_point(panel, x, z) for x in (-3.5, 0., 3.5)]
                  for z in (72., 73., 74., 75., 76., 77., 78., 79., 80., 81.)}
           for name, panel in (('v4', v4), ('v5', v5))}
recipes = json.loads((root / profile['compactFit']['poseRecipes']).read_text())
poses = {row['pose']: recipe_matrices(body, row['recipe']) for row in recipes['formStudy']['poses']
         if row['pose'] in ('t', 'a', 'raised', 'sit')}
bank = root / 'Animations/xbase_anim/requiem_bed.kf'
bank_raw = bank.read_bytes()
channels, keys, at = sampler(bank_raw)
fk = rig_fk(body['bones'])
inverse = {name: np.linalg.inv(np.asarray(row['world'])) for name, row in body['bones'].items()}
for style, group in (('prone_side', 'requiembedsouth'), ('supine', 'requiembedsouthsleep2')):
    start, loop_start, loop_stop, stop = [keys[group+': '+key] for key in ('start', 'loop start', 'loop stop', 'stop')]
    for phase, stamp in (('entry65', start+.65*(loop_start-start)),
                         ('loop_mid', (loop_start+loop_stop)/2), ('rise65', loop_stop+.65*(stop-loop_stop))):
        world = fk({name: [at(name, c, float(stamp)) for c in (0, 1)] for name in channels})
        poses[style+'_'+phase] = {name: world[name] @ inverse[name] for name in inverse}

report = {'scope': __doc__, 'sourceBodySha256': hashlib.sha256(body_raw).hexdigest(),
          'v4GarmentsSha256': hashlib.sha256(v4_raw).hexdigest(),
          'profileSha256': hashlib.sha256(profile_raw).hexdigest(),
          'nativeSkinBaselineSha256': hashlib.sha256(native_raw).hexdigest(),
          'bankSha256': hashlib.sha256(bank_raw).hexdigest(),
          'contourMetric': 'Positive depth = average posterior projection of material samples atX±3.5 minus centre projection; smaller means less inward cleft indentation. Samples remain fixed in rest triangle barycentric coordinates.',
          'rearCoverageSourceFaceIds': rear_face_ids,
          'geometry': review_geometry({'meshes': [v5], 'sourceBodySha256': hashlib.sha256(body_raw).hexdigest()}, body),
          'poses': []}

for pose, matrices in poses.items():
    posterior = -matrices['Bip01 Pelvis'][:3, 1]
    posterior /= np.linalg.norm(posterior)
    result = {'pose': pose}
    for name, original in (('v4', v4), ('v5', v5)):
        panel = copy.copy(original)
        panel['name'] = 'Tri Groin 1'
        native['meshes'][lower_index] = panel
        points = pose_points(panel, matrices)
        contours = []
        for z, row in samples[name].items():
            actual = np.asarray([bary @ points[face] for face, bary in row])
            depth = float(((actual[0]+actual[2])*.5-actual[1]) @ posterior)
            contours.append({'restZ': z, 'centreIndentDepth': depth,
                             'centrePoint': actual[1].tolist()})
        posed_skin = pose_points(skin, matrices)
        triangles = posed_skin[skin_faces[rear_face_ids]]
        source_points = triangles.mean(1)
        normals = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-12)
        cloth = points[np.asarray(panel['faces'])]
        accepted, covered, hidden = external_vertex_coverage(native, matrices, source_points, normals, cloth)
        cameras = {}
        for view, axis in (('back', [0., -1., 0.]), ('rear_right', [.55, -.8, .2]), ('rear_left', [-.55, -.8, .2])):
            cameras[view] = camera_facet_coverage(native, matrices, rear_face_ids,
                [[1/3]*3, [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]], axis)
        result[name] = {'contours': contours,
            'maximumCentreIndentZ74to80': max(row['centreIndentDepth'] for row in contours if 74 <= row['restZ'] <= 80),
            'rearFacetNormalSamples': len(accepted), 'rearFacetNormalUncovered': int((~accepted).sum()),
            'rearFacetNormalRawClothMisses': int((~covered).sum()), 'rearFacetNormalOtherBodyOccluded': int(hidden.sum()),
            'rearFacetNormalVisibleMissSourceFaces': np.asarray(rear_face_ids)[~accepted].tolist(),
            'cameras': cameras}
    report['poses'].append(result)
    print(json.dumps({'pose': pose, 'v4MaxIndent': result['v4']['maximumCentreIndentZ74to80'],
        'v5MaxIndent': result['v5']['maximumCentreIndentZ74to80'],
        'v5RearNormalMisses': result['v5']['rearFacetNormalUncovered'],
        'v5CameraMisses': {key: row['visibleUncoveredSamples'] for key, row in result['v5']['cameras'].items()}}), flush=True)

assert body_path.read_bytes() == body_raw and bank.read_bytes() == bank_raw
assert profile_path.read_bytes() == profile_raw and v4_path.read_bytes() == v4_raw
(evidence / 'rear_bridge_comparison.json').write_text(json.dumps(report, indent=2)+'\n')
