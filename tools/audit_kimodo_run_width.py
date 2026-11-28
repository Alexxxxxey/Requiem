"""Read-only lateral gait audit using the existing native KF reader.

Measures joint-center spacing, not heel-strike step width or skin clearance.
Uses the unmodified Robert bind reference. No NumPy/inference SDK required.
"""
import argparse
import hashlib
import json
from pathlib import Path
from statistics import mean

from build_offhand_throw_animation import (
    SOURCES, animation_keys, boundary_value, quaternion_matrix, read_kf, tracks,
)

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
EVIDENCE = ROOT/'docs/assets/kimodo_running_trial_20261118/native_robert'


def multiply(a, b):
    return [[sum(a[i][k]*b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def rigid_inverse(a):
    return [[a[j][i] for j in range(3)]+[-sum(a[j][i]*a[j][3] for j in range(3))]
            for i in range(3)]+[[0, 0, 0, 1]]


def sample_world(rig, local_bind, channels, stamp, matrices=False):
    world = {}

    def pose(name):
        if name in world:
            return world[name]
        local = [row[:] for row in local_bind[name]]
        parent = rig[name]['parent']
        if name in channels:
            q = boundary_value(channels[name][0], stamp, None)
            p = boundary_value(channels[name][1], stamp, None)
            if q is not None:
                rotation = quaternion_matrix(q)
                for i in range(3):
                    local[i][:3] = rotation[3*i:3*i+3]
            if p is not None:
                for i in range(3):
                    local[i][3] = p[i]
        world[name] = multiply(pose(parent), local) if parent else local
        return world[name]

    for name in rig:
        pose(name)
    if matrices:
        return world
    return {name: [row[3] for row in matrix[:3]] for name, matrix in world.items()}


def summary(values):
    return dict(min=min(values), mean=mean(values), max=max(values))


def audit(vanilla, asset=None, label='current'):
    rig_bytes = REFERENCE.read_bytes()
    rig = json.loads(rig_bytes)['bones']
    bind = {name: row['world'] for name, row in rig.items()}
    local_bind = {name: multiply(rigid_inverse(bind[row['parent']]), bind[name])
                  if row['parent'] else bind[name] for name, row in rig.items()}
    sources = {
        'vanilla': vanilla,
        'v1': EVIDENCE/'run_v2/previous_run.kf',
        'v2': EVIDENCE/'run_v3/previous_run.kf',
    }
    assert label not in sources, 'Current clip label would replace a reference'
    sources[label] = asset or ROOT/'Animations/xbase_anim/zz_requiem_kimodo_run.kf'
    assert hashlib.sha256(vanilla.read_bytes()).hexdigest() == SOURCES['xbase_anim.kf']
    report = {
        'method': '241 uniformly spaced samples including both loop endpoints; world X is lateral; native units',
        'reference': str(REFERENCE.relative_to(ROOT)),
        'reference_sha256': hashlib.sha256(rig_bytes).hexdigest(),
        'scope': 'Joint-center lateral spacing on original Robert bind; no native visual/contact/skin-clearance certification',
        'clips': {},
        'current_clip': label,
    }
    for label, path in sources.items():
        data = path.read_bytes()
        parsed = read_kf(data)
        channels, keys = tracks(parsed), animation_keys(parsed)
        start, stop = (keys['runforward: '+key] for key in ('loop start', 'loop stop'))
        frames = []
        for index in range(241):
            phase = index/240
            positions = sample_world(rig, local_bind, channels, start+phase*(stop-start))
            pelvis = positions['Bip01 Pelvis']
            joints = {name: [p[i]-pelvis[i] for i in range(3)]
                      for name, p in positions.items()
                      if name.endswith(('Thigh', 'Calf', 'Foot'))}
            frames.append(dict(phase=phase, joints_relative_pelvis=joints))
        metrics = {}
        for name, joint in [('hip_width', 'Thigh'), ('knee_width', 'Calf'), ('ankle_width', 'Foot')]:
            metrics[name] = summary([frame['joints_relative_pelvis']['Bip01 R '+joint][0]
                                    -frame['joints_relative_pelvis']['Bip01 L '+joint][0]
                                    for frame in frames])
        for side, sign in [('L', -1), ('R', 1)]:
            metrics[side] = {}
            for joint in ['Calf', 'Foot']:
                metrics[side][joint+'_outward_from_hip'] = summary([
                    sign*(frame['joints_relative_pelvis']['Bip01 '+side+' '+joint][0]
                          -frame['joints_relative_pelvis']['Bip01 '+side+' Thigh'][0])
                    for frame in frames])
        report['clips'][label] = dict(source=str(path.relative_to(ROOT)) if path.is_relative_to(ROOT)
                                     else str(path), sha256=hashlib.sha256(data).hexdigest(),
                                     loop_duration=stop-start, metrics=metrics, frames=frames)
    original, current = [report['clips'][name]['metrics'] for name in ('vanilla', label)]
    report['current_ankle_mean_increase_percent'] = (current['ankle_width']['mean']/original['ankle_width']['mean']-1)*100
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vanilla', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--asset', type=Path)
    parser.add_argument('--label', default='current')
    args = parser.parse_args()
    report = audit(args.vanilla.resolve(), args.asset.resolve() if args.asset else None, args.label)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2)+'\n')
    for name, clip in report['clips'].items():
        print(name, json.dumps(clip['metrics']))
    print('Current mean ankle spacing increase: %.2f%%' % report['current_ankle_mean_increase_percent'])
