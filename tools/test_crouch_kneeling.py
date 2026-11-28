"""Check the actual Robert contact surfaces and the reported rear-ankle fold."""
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_crouch_walk import OUTPUT, REFERENCE
from build_offhand_throw_animation import animation_keys, read_kf, tracks


def posed_surface(mesh, bones, world):
    vertices = np.asarray(mesh['vertices'])
    homogeneous = np.column_stack([vertices, np.ones(len(vertices))])
    posed = np.zeros_like(vertices)
    for bone, weights in mesh['weights'].items():
        weights = np.asarray(weights)
        ids = weights[:, 0].astype(int)
        delta = world[bone] @ np.linalg.inv(np.asarray(bones[bone]['world']))
        posed[ids] += (homogeneous[ids] @ delta.T)[:, :3] * weights[:, 1, None]
    return vertices, posed


def check(body, channels, keys):
    fk = rig_fk(body['bones'])
    result = {}
    for group in ('requiemcrouchidle', 'requiemcrouchturnleft', 'requiemcrouchturnright',
                  'requiemcrouchreversalleft', 'requiemcrouchreversalright'):
        start, stop = keys[group+': start'], keys[group+': stop']
        initial = sample_pose(channels, start)
        minimum = {'frontFoot': [], 'rearFoot': [], 'rearKnee': []}
        for stamp in np.linspace(start, stop, 57):
            pose = sample_pose(channels, stamp)
            for rotation, position in pose.values():
                assert np.isfinite(rotation).all() and np.isfinite(position).all()
                assert abs(np.linalg.norm(rotation)-1) < 1e-4
            if 'reversal' in group:
                assert np.allclose(pose['Bip01'][1][:2], [0, 0], atol=1e-5)
                assert abs(np.dot(pose['Bip01'][0], initial['Bip01'][0])) > 1-1e-6
            world = fk(pose)
            for mesh in body['meshes']:
                name = mesh['name'].lower()
                if 'foot' not in name and 'knee' not in name:
                    continue
                vertices, posed = posed_surface(mesh, body['bones'], world)
                right = vertices[:, 0] > 0
                if 'foot' in name:
                    minimum['frontFoot'].append(float(posed[~right, 2].min()))
                    minimum['rearFoot'].append(float(posed[right, 2].min()))
                else:
                    minimum['rearKnee'].append(float(posed[right, 2].min()))
            ankle = world['Bip01 R Foot'][:3, 3]
            shank = ankle-world['Bip01 R Calf'][:3, 3]
            toe = world['Bip01 R Toe0'][:3, 3]-ankle
            # An inward-folded foot points back toward the knee.
            assert shank@toe/(np.linalg.norm(shank)*np.linalg.norm(toe)) > .2, group
            for side, inward in (('L', 1), ('R', -1)):
                prefix = f'Bip01 {side} '
                wrist = world[prefix+'Hand'][:3, 3]
                middle = world[prefix+'Finger2'][:3, 3]
                index = world[prefix+'Finger1'][:3, 3]
                palm = np.cross(middle-wrist, index-middle)*inward
                palm /= np.linalg.norm(palm)
                assert palm[0]*inward > .8, (group, side, palm)
            assert world['Bip01 R Forearm'][1, 3] < world['Bip01 R UpperArm'][1, 3], group
        for part, heights in minimum.items():
            assert min(heights) > -.1, (group, part, min(heights))
        if group == 'requiemcrouchidle':
            for part, heights in minimum.items():
                assert max(heights) < .8 and np.ptp(heights) < .01, (part, heights)
        else:
            assert max(minimum['frontFoot']) > 4 and max(minimum['rearFoot']) > 3
            for stamp in (start, stop):
                pose = sample_pose(channels, stamp)
                idle = sample_pose(channels, keys['requiemcrouchidle: start'])
                for bone in pose:
                    for index in (0, 1):
                        a, b = np.array(pose[bone][index]), np.array(idle[bone][index])
                        error = np.linalg.norm(a-b)
                        if index == 0:
                            error = min(error, np.linalg.norm(a+b))
                        assert error < 2e-4, (group, bone, index, error)
        result[group] = {part: [round(min(v), 3), round(max(v), 3)] for part, v in minimum.items()}
    return result


def check_standing_turns(body, channels, keys):
    fk = rig_fk(body['bones'])
    for group in ('requiemstandingreversalleft', 'requiemstandingreversalright'):
        start, stop = keys[group+': start'], keys[group+': stop']
        first = sample_pose(channels, start)
        last = sample_pose(channels, stop)
        for stamp in np.linspace(start, stop, 57):
            pose = sample_pose(channels, stamp)
            for rotation, position in pose.values():
                assert np.isfinite(rotation).all() and np.isfinite(position).all()
                assert abs(np.linalg.norm(rotation)-1) < 1e-4
            assert np.allclose(pose['Bip01'][1][:2], first['Bip01'][1][:2], atol=1e-5)
            assert abs(np.dot(pose['Bip01'][0], first['Bip01'][0])) > 1-1e-6, group
            world = fk(pose)
            for mesh in body['meshes']:
                if 'foot' in mesh['name'].lower():
                    _, surface = posed_surface(mesh, body['bones'], world)
                    assert surface[:, 2].min() > -.1, (group, stamp)
        for bone in first:
            for a, b in zip(first[bone], last[bone]):
                assert np.allclose(a, b, atol=2e-4), (group, bone)


if __name__ == '__main__':
    bank = read_kf(OUTPUT.read_bytes())
    channels, keys = tracks(bank), animation_keys(bank)
    bodies = {'female': REFERENCE, 'male': Path('docs/assets/run_baseline_robert_20261119/male_body.json')}
    for sex, path in bodies.items():
        body = json.loads(path.read_text())
        check(body, channels, keys)
        check_standing_turns(body, channels, keys)
    print('PASS both Robert bodies: planted idle, small/rapid turns, palms/elbows, support clearance, fixed heading and matching endpoints')
