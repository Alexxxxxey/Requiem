"""Read-only shoulder audit of shared Run/Sprint against source and native Idle.

Angles use each pose's Spine2->Neck axis, so forward trunk lean and root height
cannot masquerade as clavicle elevation. This diagnoses a pose/style difference,
not anatomically correct running or equipped native gameplay.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from build_kimodo_run_animation import CHANGE, periodic
from build_offhand_throw_animation import animation_keys, read_kf, tracks, SOURCES
from test_kimodo_run_animation import world_pose

ROOT = Path(__file__).resolve().parents[1]


def metrics(points):
    up = points['Neck']-points['Spine2']
    up /= np.linalg.norm(up)
    result = {}
    for side in ('L', 'R'):
        clavicle = points[side+' UpperArm']-points[side+' Clavicle']
        upper_arm = points[side+' Forearm']-points[side+' UpperArm']
        result[side] = dict(
            clavicle_elevation_degrees=float(np.degrees(np.arcsin(np.clip(
                clavicle@up/np.linalg.norm(clavicle), -1, 1)))),
            upper_arm_from_torso_down_degrees=float(np.degrees(np.arccos(np.clip(
                upper_arm@-up/np.linalg.norm(upper_arm), -1, 1)))),
            shoulder_height_relative_neck_units=float(
                (points[side+' UpperArm']-points['Neck'])@up))
    return result


def summary(rows):
    return {side: {key: dict(min=float(min(r[side][key] for r in rows)),
                            mean=float(np.mean([r[side][key] for r in rows])),
                            max=float(max(r[side][key] for r in rows)))
                   for key in rows[0][side]} for side in ('L', 'R')}


def audit(vanilla, output, run_asset=None, sprint_asset=None):
    female_path = ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
    male_path = ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json'
    female, male = [json.loads(p.read_text()) for p in (female_path, male_path)]
    assert female['bones'] == male['bones']
    rig = female['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
    paths = dict(idle=vanilla, vanilla_run=vanilla,
                 run=run_asset or ROOT/'Animations/xbase_anim/zz_requiem_kimodo_run.kf',
                 sprint=sprint_asset or ROOT/'Animations/xbase_anim/zz_requiem_sprint.kf')
    before = {name: digest(path) for name, path in paths.items()}
    assert before['idle'] == SOURCES['xbase_anim.kf']
    phases = np.linspace(0, 1, 241)
    report = dict(status='READ-ONLY POSE DIAGNOSTIC / NO RUNTIME CHANGE',
        method='241 evenly spaced loop phases; clavicle elevation relative to torso horizontal, derived from Spine2->Neck; positive means upward',
        bind_rigs_identical=True, clips={},
        limitations=['Native Idle is a comparison pose, not a running-quality standard',
                     'Bone pivots differ across Mixamo/Robert; source head/neck distances are not anatomical measurements',
                     'No new native running capture or equipped/armour visual certification',
                     'No motion, body, config, balance or save changes'])
    names = ['Spine2', 'Neck']+[s+' '+n for s in ('L', 'R')
                                        for n in ('Clavicle', 'UpperArm', 'Forearm')]
    for label, path in paths.items():
        parsed = read_kf(path.read_bytes())
        channels, keys = tracks(parsed), animation_keys(parsed)
        group = dict(idle='idle', vanilla_run='runforward', run='runforward', sprint='requiemsprintforward')[label]
        start = keys.get(group+': loop start', keys[group+': start'])
        stop = keys.get(group+': loop stop', keys[group+': stop'])
        rows = []
        for phase in phases:
            world = world_pose(channels, float(start+phase*(stop-start)), rig, bind)
            rows.append(metrics({n: world['Bip01 '+n][:3, 3] for n in names}))
        item = dict(asset=str(path), sha256=before[label], loop_seconds=stop-start,
                    native=summary(rows))
        if label in ('run', 'sprint'):
            source = ROOT/('docs/assets/mixamo_'+('slow' if label == 'run' else 'fast')+'_run_20261119')
            motion = np.load(source/'motion.npz')
            skeleton = json.loads((source/'skeleton.json').read_text())
            source_points = {n: periodic(motion['posed_joints'][:, skeleton['names'].index(
                skeleton['native_bone_map']['Bip01 '+n])]@CHANGE.T, phases) for n in names}
            source_rows = [metrics({n: p[i].copy() for n, p in source_points.items()})
                           for i in range(len(phases))]
            # Source positions are meters; compare only dimensionless angles.
            item['source_clavicle_elevation_degrees'] = {
                s: summary(source_rows)[s]['clavicle_elevation_degrees'] for s in ('L', 'R')}
            item['source_elevation_error_degrees'] = {
                s: dict(mean_signed=float(np.mean([r[s]['clavicle_elevation_degrees']-
                    t[s]['clavicle_elevation_degrees'] for r, t in zip(rows, source_rows)])),
                    max_absolute=float(max(abs(r[s]['clavicle_elevation_degrees']-
                    t[s]['clavicle_elevation_degrees']) for r, t in zip(rows, source_rows))))
                for s in ('L', 'R')}
            item['source_motion_sha256'] = digest(source/'motion.npz')
        report['clips'][label] = item
    for label in ('run', 'sprint'):
        report['clips'][label]['mean_clavicle_raise_vs_idle_degrees'] = {
            s: report['clips'][label]['native'][s]['clavicle_elevation_degrees']['mean']-
               report['clips']['idle']['native'][s]['clavicle_elevation_degrees']['mean']
            for s in ('L', 'R')}
    report['runtime_unchanged'] = before == {name: digest(path) for name, path in paths.items()}
    report['source_bodies_unchanged'] = all(digest(Path(b['source'])) == b['sha256'] for b in (male, female))
    assert report['runtime_unchanged'] and report['source_bodies_unchanged']
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2)+'\n')
    for label in ('run', 'sprint'):
        item = report['clips'][label]
        print(label, 'raise vs Idle:', item['mean_clavicle_raise_vs_idle_degrees'],
              'source error:', item['source_elevation_error_degrees'])
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--vanilla', type=Path, required=True)
    p.add_argument('--output', type=Path, default=ROOT/'docs/assets/run_shoulders_20261119/audit.json')
    p.add_argument('--run-asset', type=Path)
    p.add_argument('--sprint-asset', type=Path)
    args = p.parse_args()
    audit(args.vanilla, args.output, args.run_asset, args.sprint_asset)
