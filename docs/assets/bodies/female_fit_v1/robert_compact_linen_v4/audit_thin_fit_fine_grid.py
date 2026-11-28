"""Fine static cloth fit: dense camera patch and full60Hz source winding.

Authoring doubles only; repeat native float32 acceptance after selection.
"""
import copy
import hashlib
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from body_study_wraps import make_pelvic_linen_shell
from build_dark_seducer_blockout import export_body
from review_requiem_linen_wraps import pose_points
from test_robert_underwear import bed_patch_camera_report
from test_sleep_variants import sampler

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4'
profile_raw = (root / 'tools/body_assets/robert_compact_linen_v4.json').read_bytes()
profile = json.loads(profile_raw)
body_path = root / profile['compactFit']['bodyJson']
body_raw = body_path.read_bytes()
body = json.loads(body_raw)
native_path = Path('/private/tmp/requiem-linen-v4-stage/meshes/Requiem/bodies/robert_frame/im_f.nif')
native_raw = native_path.read_bytes()
native = export_body(native_path)
reference = json.loads((evidence / 'visible_crotch_reference.json').read_text())
lower_index = next(i for i, row in enumerate(native['meshes']) if row['name'] == 'Tri Groin 1')
bank = root / 'Animations/xbase_anim/requiem_bed.kf'
bank_raw = bank.read_bytes()
candidates = []
report = {'scope': __doc__, 'sourceBodySha256': hashlib.sha256(body_raw).hexdigest(),
          'nativeBaselineSha256': hashlib.sha256(native_raw).hexdigest(),
          'profileAtReadSha256': hashlib.sha256(profile_raw).hexdigest(),
          'sourceKfSha256': hashlib.sha256(bank_raw).hexdigest(), 'candidates': []}
output = evidence / 'thin_fit_fine_grid.json'

for clearance in (.020, .021, .022, .023, .024):
    config = copy.deepcopy(profile)
    config['lowerLoincloth'].update(mode='thin_paired', clearance=clearance, thickness=0.)
    config['lowerLoincloth']['binding']['sourceThighScale'] = .99
    panel = make_pelvic_linen_shell(body, config)
    panel['name'] = 'Tri Groin 1'
    native['meshes'][lower_index] = panel
    visibility = bed_patch_camera_report(native, reference, bank)
    row = {'clearance': clearance, 'sourceThighScale': .99,
           'totalVisibleUncoveredSamples': sum(p['visibleUncoveredSamples'] for p in visibility['poses']),
           'poses': visibility['poses'], 'orientation60Hz': []}
    report['candidates'].append(row)
    print(json.dumps({key: value for key, value in row.items() if key not in ('poses', 'orientation60Hz')}), flush=True)
    output.write_text(json.dumps(report, indent=2) + '\n')
    n = panel['sourceSurfaceVertexCount']
    outer = dict(panel, vertices=panel['vertices'][:n],
                 weights={bone: [[i, w] for i, w in entries if i < n] for bone, entries in panel['weights'].items()})
    candidates.append((outer, np.asarray(panel['faces'])[:panel['outerFaceCount']], row))

source = next(row for row in body['meshes'] if row['name'] == profile['lowerLoincloth']['sourceMesh'])
source_faces = np.asarray(source['faces'])[panel['sourceSurfaceFaceIndices']]
fk = rig_fk(body['bones'])
inverse = {name: np.linalg.inv(np.asarray(row['world'])) for name, row in body['bones'].items()}
channels, keys, at = sampler(bank_raw)
for direction in ('south', 'north'):
    for suffix in ('', 'sleep2'):
        group = 'requiembed' + direction + suffix
        start, loop_start, loop_stop, stop = [keys[group + ': ' + key] for key in ('start', 'loop start', 'loop stop', 'stop')]
        times = np.unique(np.r_[np.linspace(start, stop, int(np.ceil((stop-start)*60))+1), start, loop_start, loop_stop, stop])
        stats = [{'group': group, 'samples60Hz': len(times), 'sourceRelativeFlippedOuterTriangles': 0,
                  'minimumSourceRelativeNormalCosine': 1., 'limitingCase': None} for _ in candidates]
        for stamp in times:
            world = fk({name: [at(name, c, float(stamp)) for c in (0, 1)] for name in channels})
            matrices = {name: world[name] @ inverse[name] for name in inverse}
            source_tri = pose_points(source, matrices)[source_faces]
            source_normal = np.cross(source_tri[:, 1]-source_tri[:, 0], source_tri[:, 2]-source_tri[:, 0])
            for (outer, faces, _), stat in zip(candidates, stats):
                tri = pose_points(outer, matrices)[faces]
                normal = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
                cosine = np.einsum('ij,ij->i', normal, source_normal)/(np.linalg.norm(normal, axis=1)*np.linalg.norm(source_normal, axis=1))
                assert np.isfinite(cosine).all()
                stat['sourceRelativeFlippedOuterTriangles'] = max(stat['sourceRelativeFlippedOuterTriangles'], int((cosine < 0).sum()))
                index = int(np.argmin(cosine))
                if cosine[index] < stat['minimumSourceRelativeNormalCosine']:
                    stat['minimumSourceRelativeNormalCosine'] = float(cosine[index])
                    stat['limitingCase'] = {'secondsFromStart': float(stamp-start), 'outerFace': index,
                                            'sourceFace': panel['sourceSurfaceFaceIndices'][index]}
        for (_, _, row), stat in zip(candidates, stats):
            row['orientation60Hz'].append(stat)
        output.write_text(json.dumps(report, indent=2) + '\n')
        print(group, [(row['clearance'], stat['sourceRelativeFlippedOuterTriangles'], stat['minimumSourceRelativeNormalCosine'])
                       for (_, _, row), stat in zip(candidates, stats)], flush=True)
assert body_path.read_bytes() == body_raw and bank.read_bytes() == bank_raw
