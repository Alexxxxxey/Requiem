"""Actual original-Robert arm skin against torso, pelvis and thighs in Walking."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_kimodo_run_animation import ROOT
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value
from test_kimodo_run_animation import world_pose, intersecting_triangles

BASE = ROOT/'docs/assets/walking_arm_clearance_20261120'


def contact_trace(data, body, count=61):
    channels = tracks(read_kf(data))
    keys = animation_keys(read_kf(data))
    a, b = [keys['walkforward: '+s] for s in ('loop start', 'loop stop')]
    rig = body['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    inverse = {n: np.linalg.inv(v) for n, v in bind.items()}
    meshes = []
    coverage = {}
    for row in body['meshes']:
        name = row['name'].lower()
        kind = ('upper_arm' if 'upper arm' in name else 'distal_arm' if any(
            word in name for word in ('forearm', 'wrist', 'hand')) else
            'trunk' if any(word in name for word in ('chest', 'groin', 'neck')) else
            'thigh_knee' if any(word in name for word in ('upper leg', 'knee')) else None)
        if not kind:
            continue
        vertices, faces = np.array(row['vertices']), np.array(row['faces'])
        if kind == 'upper_arm':
            # The proximal shoulder rim joins the torso by construction.
            # Check the remaining humerus surface, not that attachment seam.
            side = 'L' if 'left' in name else 'R'
            h, e = [bind['Bip01 '+side+' '+n][:3, 3] for n in ('UpperArm', 'Forearm')]
            fraction = (vertices-h)@(e-h)/np.dot(e-h, e-h)
            faces = faces[(fraction[faces] > .25).all(axis=1)]
        coverage[row['name']] = dict(kind=kind, checked_triangles=len(faces), total_triangles=len(row['faces']))
        weights = []
        for bone, entries in row['weights'].items():
            entries = np.array(entries)
            weights.append((bone, entries[:, 0].astype(int), entries[:, 1]))
        meshes.append((kind, np.column_stack([vertices, np.ones(len(vertices))]), faces, weights))
    result = []
    for t in np.linspace(a, b, count):
        world = world_pose(channels, float(t), rig, bind)
        shapes = {k: [] for k in ('upper_arm', 'distal_arm', 'trunk', 'thigh_knee')}
        for kind, vertices, faces, weights in meshes:
            posed = np.zeros((len(vertices), 3))
            for bone, ids, w in weights:
                posed[ids] += (vertices[ids]@(world[bone]@inverse[bone]).T)[:, :3]*w[:, None]
            shapes[kind].append(posed[faces])
        shapes = {kind: np.concatenate(rows) for kind, rows in shapes.items()}
        hits = {arm+'/'+body_part: len(intersecting_triangles(shapes[arm], shapes[body_part]))
                for arm in ('upper_arm', 'distal_arm') for body_part in ('trunk', 'thigh_knee')}
        result.append(dict(time=float(t), **hits))
    contacts = [row for row in result if any(v for k, v in row.items() if k != 'time')]
    return dict(poses=count, coverage=coverage, contact_poses=len(contacts), contacts=contacts,
                maximum_triangle_pairs=max(sum(v for k, v in row.items() if k != 'time') for row in result))


def main(asset, output, count):
    before = (BASE/'before.kf').read_bytes()
    data = asset.read_bytes()
    old, new = tracks(read_kf(before)), tracks(read_kf(data))
    changed = {(n, i) for n in old for i in range(3) if old[n][i] != new[n][i]}
    # The later swing fit changes Foot rotations and vertical floor fitting.
    # The Walking suite owns those tracks. Keep the arm-stage contract exact
    # for the rest of the body, including the thigh and calf tracks.
    foot_fit = {('Bip01', 1), ('Bip01 L Foot', 0), ('Bip01 R Foot', 0)}
    changed_arms = {('Bip01 '+s+' UpperArm', 0) for s in ('L', 'R')}
    assert changed - foot_fit == changed_arms, changed
    assert next(v for k, v in read_kf(before) if k == 'NiTextKeyExtraData') == next(v for k, v in read_kf(data) if k == 'NiTextKeyExtraData')
    cfg = json.loads((ROOT/'tools/animation_assets/mixamo_walking_trial.json').read_text())
    keys = animation_keys(read_kf(data))
    angles = []
    for side in ('L', 'R'):
        n = 'Bip01 '+side+' UpperArm'
        for t in np.linspace(keys['walkforward: loop start'], keys['walkforward: loop stop'], 121):
            q, p = [Rotation.from_quat(np.array(boundary_value(ch[n][0], float(t), ()))[[1, 2, 3, 0]]) for ch in (new, old)]
            angle = float(np.degrees((q*p.inv()).magnitude()))
            angles.append(angle)
            assert abs(angle-cfg['upperArmOutwardDegrees']) < .03, ('arm correction amplitude', side, t, angle)
    result = {}
    for sex, path in [('female', 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),
                      ('male', 'docs/assets/run_baseline_robert_20261119/male_body.json')]:
        body = json.loads((ROOT/path).read_text())
        previous, current = [contact_trace(kf, body, count) for kf in (before, data)]
        result[sex] = dict(before=previous, after=current)
        print(sex, 'contact poses before/after', previous['contact_poses'], current['contact_poses'], flush=True)
    report = dict(status='PASS' if all(v['after']['contact_poses'] == 0 for v in result.values()) else 'FAIL',
        kf_sha256=hashlib.sha256(data).hexdigest(), changed_channels=sorted([n, i] for n, i in changed),
        exact_feet_root_legs_clavicles_cues_and_local_elbow_wrist_fingers=changed == changed_arms, bodies=result,
        upper_arm_outward_degrees=cfg['upperArmOutwardDegrees'], measured_rotation_range=[min(angles), max(angles)],
        limitations=['Original bodies, sampled poses and triangle-surface contacts only',
            'Proximal25% humerus attachment excluded; original geometry/weights remain unchanged',
            'No native visual, equipment or continuous skin/containment/sliding certification'])
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2)+'\n')
    assert any(v['before']['contact_poses'] for v in result.values()), 'negative control did not reproduce the reported clipping'
    assert report['status'] == 'PASS', 'actual arm/body skin contacts; see report'


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--asset', type=Path, default=ROOT/'docs/assets/mixamo_walking_20261120/walkforward.kf')
    p.add_argument('--output', type=Path, default=BASE/'validation.json')
    p.add_argument('--poses', type=int, default=61)
    a = p.parse_args()
    main(a.asset, a.output, a.poses)
