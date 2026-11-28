"""Authoring fit candidates against the shared dense actual-KF visibility gate.

Candidates use emitted doubles in memory. The selected native float32 NIF must
be checked again; this report is not native or continuous-contact acceptance.
"""
import copy
import hashlib
import json
from pathlib import Path

from body_study_wraps import make_pelvic_linen_shell
from build_dark_seducer_blockout import export_body
from test_robert_underwear import bed_patch_camera_report

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4'
profile_path = root / 'tools/body_assets/robert_compact_linen_v4.json'
profile_raw = profile_path.read_bytes()
profile = json.loads(profile_raw)
body_path = root / profile['compactFit']['bodyJson']
body_raw = body_path.read_bytes()
body = json.loads(body_raw)
native_path = Path('/private/tmp/requiem-linen-v4-stage/meshes/Requiem/bodies/robert_frame/im_f.nif')
native_raw = native_path.read_bytes()
native = export_body(native_path)
reference = json.loads((evidence / 'visible_crotch_reference.json').read_text())
lower_index = next(i for i, row in enumerate(native['meshes']) if row['name'] == 'Tri Groin 1')
results = []
for clearance in (.025, .035, .045):
    for retention in (.99, .98, .97):
        candidate = copy.deepcopy(profile)
        candidate['lowerLoincloth'].update(mode='thin_paired', clearance=clearance, thickness=0.)
        candidate['lowerLoincloth']['binding']['sourceThighScale'] = retention
        panel = make_pelvic_linen_shell(body, candidate)
        panel['name'] = 'Tri Groin 1'
        native['meshes'][lower_index] = panel
        report = bed_patch_camera_report(native, reference, root / 'Animations/xbase_anim/requiem_bed.kf')
        row = {'clearance': clearance, 'sourceThighScale': retention,
               'totalVisibleUncoveredSamples': sum(p['visibleUncoveredSamples'] for p in report['poses']),
               'poses': report['poses']}
        results.append(row)
        print(json.dumps({key: value for key, value in row.items() if key != 'poses'}), flush=True)
        output = {'scope': __doc__, 'sourceBodySha256': hashlib.sha256(body_raw).hexdigest(),
                  'nativeBaselineSha256': hashlib.sha256(native_raw).hexdigest(),
                  'profileAtReadSha256': hashlib.sha256(profile_raw).hexdigest(),
                  'candidates': results}
        (evidence / 'thin_fit_grid.json').write_text(json.dumps(output, indent=2) + '\n')
assert body_path.read_bytes() == body_raw
assert json.dumps(body) == json.dumps(json.loads(body_raw))
