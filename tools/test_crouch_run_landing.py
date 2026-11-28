"""Check the exported fast Sneak landing on the ordinary male and female Robert feet."""
import json

import numpy as np

from build_crouch_walk import OUTPUT, REFERENCE, ROOT, rig_fk, sample_pose
from build_kimodo_run_animation import skinned_feet
from build_offhand_throw_animation import animation_keys, read_kf, tracks


def max_planted_travel(skin, stride, axis=1):
    """Measure each near-ground vertex through a full plant, including the loop seam."""
    near = skin[:, :, 2] <= 1
    travel = np.concatenate((skin[:, :, axis], skin[:, :, axis] + stride))
    wrapped = np.concatenate((near, near))
    largest = 0.
    for start, vertex in np.argwhere(near & ~np.roll(near, 1, axis=0)):
        end = start + np.flatnonzero(~wrapped[start:, vertex])[0]
        if end - start >= 5:
            largest = max(largest, float(np.ptp(travel[start:end, vertex])))
    return largest


def sample_run(bank, body, group):
    keys = animation_keys(bank)
    start, stop = (keys[group + ': loop ' + key] for key in ('start', 'stop'))
    events = next(value[2] for kind, value in bank if kind == 'NiTextKeyExtraData')
    cues = {name: (t-start)/(stop-start) for t, name in events if start <= t <= stop}
    channels = tracks(bank)
    fk = rig_fk(body['bones'])
    phases = np.linspace(0., 1., 241)
    poses = [fk(sample_pose(channels, start + (stop-start)*p)) for p in phases]
    matrices = {bone: np.array([pose[bone] for pose in poses]) for bone in body['bones']}
    positions = {bone: values[:, :3, 3] for bone, values in matrices.items()}
    rotations = {bone: values[:, :3, :3] for bone, values in matrices.items()}
    feet = list(skinned_feet(body, rotations, positions))
    skins = {side: np.concatenate([posed[:, vertices[:, 0]*sign > 0] for vertices, posed in feet], axis=1)
             for side, sign in [('L', -1), ('R', 1)]}
    return phases, positions, skins, cues, stop-start


def check_landing(bank, body):
    phases, positions, skins, cues, duration = sample_run(bank, body, 'requiemcrouchrunforward')
    stride = positions['Bip01'][-1, 1] - positions['Bip01'][0, 1]
    assert abs(stride - 210) < .2 and abs(duration - 26/30) < .001
    soles = []
    for side, event, load in [('L', 'SoundGen: Left', .4), ('R', 'SoundGen: Right', .9)]:
        skin = skins[side]
        assert np.allclose(skin[-1] - skin[0], [0, stride, 0], atol=.02)
        skin = skin[:-1]
        height = skin[:, :, 2].min(axis=1)
        soles.append(height)
        crossings = np.flatnonzero((height <= 1) & (np.roll(height, 1) > 1))
        assert len(crossings) == 1, (side, crossings)
        touchdown = phases[crossings[0]]
        assert abs(touchdown - cues[event]) < .01, (side, touchdown, cues[event])
        assert .09 < load - touchdown < .13, (side, touchdown)
        hip, knee, foot = (positions[f'Bip01 {side} {bone}'] for bone in ('Thigh', 'Calf', 'Foot'))
        thigh, shin = knee-hip, foot-knee
        cosine = (thigh*shin).sum(axis=1) / (np.linalg.norm(thigh, axis=1)*np.linalg.norm(shin, axis=1))
        flex = np.degrees(np.arccos(np.clip(cosine, -1, 1)))
        assert flex[round(load*240)] > 63 and flex[round(load*240)] > flex[crossings[0]] + 15
        drift = max_planted_travel(skin, stride)
        assert drift < 1, (side, drift)
    clearance = np.minimum(*soles)
    assert clearance.min() >= -.15 and 8 <= clearance.max() <= 10, (clearance.min(), clearance.max())
    assert .1 < (clearance > 3).mean() < .3


def check_side_support(bank, body, direction):
    group = 'requiemcrouchrun' + direction
    phases, positions, skins, cues, duration = sample_run(bank, body, group)
    stride = positions['Bip01'][-1] - positions['Bip01'][0]
    sign = 1 if direction == 'right' else -1
    assert abs(stride[0]*sign - 195.14) < .02 and abs(duration - 23/30) < .001
    for side, event in [('L', 'SoundGen: Left'), ('R', 'SoundGen: Right')]:
        skin = skins[side]
        assert np.allclose(skin[-1]-skin[0], stride, atol=.02)
        height = skin[:, :, 2].min(axis=1)
        crossings = np.flatnonzero((height[:-1] > 1) & (height[1:] <= 1))
        assert len(crossings) == 1, (group, side, crossings)
        i = crossings[0]
        touchdown = np.interp(1., [height[i+1], height[i]], [phases[i+1], phases[i]])
        assert abs(touchdown-cues[event]) < .003, (group, event, touchdown, cues[event])
        for axis in (0, 1):
            drift = max_planted_travel(skin[:-1], stride[axis], axis)
            assert drift < 1, (group, side, axis, drift)
    clearance = np.minimum(*(skin[:, :, 2].min(axis=1) for skin in skins.values()))
    assert 6 < clearance.max() < 7 and clearance.min() > -.15


if __name__ == '__main__':
    bank = read_kf(OUTPUT.read_bytes())
    for path in [REFERENCE, ROOT / 'docs/assets/run_baseline_robert_20261119/male_body.json']:
        body = json.loads(path.read_text())
        check_landing(bank, body)
        for direction in ('left', 'right'):
            check_side_support(bank, body, direction)
    print('PASS both Robert bodies: forward and lateral sole contact, support travel, stride and loop')
