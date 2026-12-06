"""Compare empty-hand body and event tracks to the one-handed sources."""
import argparse
import json
from pathlib import Path
from bisect import bisect_left
from operator import itemgetter

import numpy as np

from bake_furniture_contacts import rig_fk
from bed_sleep_study import ContactSkin
from test_kimodo_run_animation import intersecting_triangles
from build_fist_gaits import ANIMATIONS, BODIES, DIRECTIONS, bank_path, gaits, source
from build_bed_animation import inverse, turn
from build_offhand_throw_animation import boundary_value, multiply_quaternion


def sample(channel, stamp):
    kind, rows = channel
    index = bisect_left(rows, stamp, key=itemgetter(0))
    return boundary_value((kind, rows[max(0, index-1):index+1]), stamp, None)


def pose_at(channels, stamp):
    return {name: [sample(ch, stamp) for ch in track[:2]] for name, track in channels.items()}


def check_side_reversal(keys, channels):
    def hips(stamp):
        return [sample(channels[n][0], stamp) for n in ('Bip01', 'Bip01 Pelvis')]

    forward = multiply_quaternion(*hips(keys['runforwardhh: loop start']))
    axis = turn(inverse(forward), (0, 1, 0))

    def yaw(rotations):
        x, y, _ = turn(multiply_quaternion(*rotations), axis)
        return np.degrees(np.arctan2(-x, y))

    def phases(group):
        return [hips(t) for t in np.linspace(keys[group + ': start'], keys[group + ': stop'], 21)]

    for left in phases('runlefthh'):
        for right in phases('runrighthh'):
            # Both blend directions traverse the same shorter joint arcs.
            bound = max(abs(yaw(left)), abs(yaw(right))) + 5
            for weight in (.25, .5, .75):
                blended = [boundary_value((1, [(0, a, ()), (1, b, ())]), weight, None)
                           for a, b in zip(left, right)]
                assert abs(yaw(blended)) < min(100, bound), (weight, yaw(blended), bound)


def skin_surface(body, words):
    meshes = [m for m in body['meshes'] if any(w in m['name'].lower() for w in words)]
    skin = ContactSkin(meshes, {n: np.array(b['world']) for n, b in body['bones'].items()})
    offset, faces = 0, []
    for mesh in meshes:
        faces.extend(np.asarray(mesh['faces']) + offset)
        offset += len(mesh['vertices'])
    indices = np.asarray(faces)
    return lambda world: skin(world)[indices]


def check_standing_idle(root, keys, channels, fk, body, guard_keys, guard):
    donor_keys, donor, _ = source(root / 'requiem_ground_carry.kf')
    first = donor_keys['requiemgroundidle: loop start']
    duration = donor_keys['requiemgroundidle: loop stop'] - first
    assert keys['idlehh: start'] == keys['idlehh: loop start'] == 0
    assert keys['idlehh: stop'] == keys['idlehh: loop stop'] == duration
    assert set(channels) == {n for n in donor if n.startswith('Bip01')}
    base = pose_at(channels, 0)
    reference = fk(base)
    if body.get('meshes'):
        arms = skin_surface(body, ('wrist', 'hand', 'forearm'))
        legs = skin_surface(body, ('upper leg', 'knee', 'groin'))(reference)
        fists = skin_surface(body, ('wrist', 'hand'))
        torso = skin_surface(body, ('chest', 'groin'))
    start, held = (guard_keys['requiemguardunarmed: ' + k] for k in ('start', 'stop'))
    guard_poses = [pose_at(guard, t) for t in np.linspace(start, held, 13)]
    travel = []
    for frame, stamp in enumerate(np.linspace(0, duration, 91)):
        pose = pose_at(channels, stamp)
        world = fk(pose)
        for name, (q, p) in pose.items():
            source_q, source_p = [sample(ch, first + stamp) for ch in donor[name][:2]]
            assert np.allclose(p, source_p, atol=1e-5), (name, stamp)
            expected_q = base[name][0] if 'Finger' in name else source_q
            if name not in ('Bip01 R UpperArm', 'Bip01 R Forearm'):
                assert abs(np.dot(q, expected_q)) > .99999, (name, stamp)
        hands = []
        for side in ('L', 'R'):
            foot, hand = ('Bip01 ' + side + part for part in (' Foot', ' Hand'))
            assert np.allclose(world[foot], reference[foot], atol=1e-5)
            hands.append(np.linalg.norm(world[hand][:3, 3] - reference[hand][:3, 3]))
        travel.append(hands)
        if body.get('meshes'):
            abdomen = torso(world)
            assert not intersecting_triangles(fists(world), abdomen), ('fists at abdomen', stamp)
            assert not intersecting_triangles(arms(world), legs), ('standing idle', stamp)
            if frame % 10 == 0:
                for overlay in guard_poses:
                    lifted = fk({**pose, **overlay})
                    assert not intersecting_triangles(fists(lifted), abdomen), ('fists to block', stamp)
                    assert not intersecting_triangles(arms(lifted), legs), ('idle to block', stamp)
    peaks = np.max(travel, axis=0)
    assert peaks.max() > .15, peaks
    print('Standing idle peak wrist travel:', peaks.round(2))


def check_fist_guard(root, body, keys, channels, ready_pose, fk):
    guard_keys, guard, _ = source(root / 'requiem_guard.kf')
    held = guard_keys['requiemguardunarmed: stop']
    for group, marker in [('requiemguardunarmed', 'start'), ('requiemguardunarmedlower', 'stop')]:
        for name, (q, p) in pose_at(guard, guard_keys[group + ': ' + marker]).items():
            low_q, low_p = ready_pose[name]
            assert abs(np.dot(q, low_q)) > .99999 and np.allclose(p, low_p, atol=1e-5), (group, name)
    high = fk({**ready_pose, **pose_at(guard, held)})
    low = fk(ready_pose)
    for side in ('L', 'R'):
        hand = 'Bip01 ' + side + ' Hand'
        assert high[hand][2, 3] > low[hand][2, 3] + 8, (root.name, side, 'raised guard')
    if not body.get('meshes'):
        return
    arms = skin_surface(body, ('wrist', 'hand', 'forearm'))
    thighs = skin_surface(body, ('upper leg', 'knee', 'groin'))
    still_legs = thighs(low)
    start = guard_keys['requiemguardunarmed: start']
    for stamp in np.linspace(start, held, 35):
        pose = fk({**ready_pose, **pose_at(guard, stamp)})
        assert not intersecting_triangles(arms(pose), still_legs), (root.name, 'idle Guard', stamp)
    for group in ('walklefthh', 'requiemcrouchlefthh', 'requiemcrouchrighthh',
                  'requiemcrouchturnlefthh', 'requiemcrouchturnrighthh', 'requiemcrouchrunbackhh'):
        guard_group = 'requiemguardunarmedcrouch' if group.startswith('requiemcrouch') else 'requiemguardunarmedstride'
        first, held = (guard_keys[guard_group + ': ' + key] for key in ('start', 'stop'))
        guard_poses = [pose_at(guard, t) for t in np.linspace(first, held, 13)]
        for t in np.linspace(keys[group + ': start'], keys[group + ': stop'], 41):
            pose = pose_at(channels, t)
            legs = thighs(fk(pose))
            for overlay in guard_poses:
                arm = arms(fk({**pose, **overlay}))
                # Crop triangle candidates before the exact surface check.
                near = np.all((legs.max(axis=1) >= arm.min(axis=(0, 1))) &
                              (legs.min(axis=1) <= arm.max(axis=(0, 1))), axis=1)
                assert not near.any() or not intersecting_triangles(arm, legs[near]), (root.name, group, t)


def check_free_arm(keys, channels, fk, group):
    a, b = [keys[group + ': loop ' + mark] for mark in ('start', 'stop')]
    flex = []
    displacement = []
    for t in np.linspace(a, b, 48, endpoint=False):
        frame = fk(pose_at(channels, t))
        bends, offsets = [], []
        for side in ('L', 'R'):
            shoulder, elbow, wrist = [frame['Bip01 ' + side + ' ' + n][:3, 3]
                                     for n in ('UpperArm', 'Forearm', 'Hand')]
            u, f = elbow - shoulder, wrist - elbow
            bends.append(np.degrees(np.arccos(np.clip(u @ f / np.linalg.norm(u) / np.linalg.norm(f), -1, 1))))
            offsets.append(wrist - shoulder)
        flex.append(bends)
        displacement.append(offsets)
    left, right = np.array(flex).T
    if group == 'idlehh':
        assert np.all((right > 33) & (right < 49)), (group, right)
        assert np.max(np.array(displacement)[:, 1, 0]) < 8, group
    else:
        expected = np.maximum(36., np.roll(left, len(left)//2))
        assert np.max(np.abs(right - expected)) < 5, (group, right, expected)
        assert np.ptp(right) > 18 and np.linalg.norm(np.ptp(np.array(displacement)[:, 1], axis=0)) > 12, group


def check(rig, meshes):
    root = ANIMATIONS / rig
    keys, tracks, events = source(root / 'requiem_fist_gaits.kf')
    ready, stance, _ = source(root / 'requiem_boxing_idle.kf')
    expected = {mode + d + 'hh' for d in DIRECTIONS for mode in ('walk', 'run', 'sneak', 'requiemcrouch', 'requiemcrouchrun')}
    expected.update(base + 'hh' for base in ('turnleft', 'turnright', 'requiemcrouchturnleft',
                    'requiemcrouchturnright', 'requiemcrouchidle', 'requiemcrouchforwarddress',
                    'requiemjogback', 'requiemsprintforward', 'requiemsprintforwarddress'))
    expected.update('requiemground'+speed+d+'hh' for speed in ('walk','run') for d in
                    ('strafeleft','straferight','forwardleft','forwardright','backleft','backright'))
    expected.update(g.replace('requiemground','requiemcarry') for g in list(expected) if g.startswith('requiemground'))
    expected.update(('requiemgroundjogbacklefthh','requiemgroundjogbackrighthh','requiemcarryjogbacklefthh','requiemcarryjogbackrighthh','requiemswimfistcarry','jumphh'))
    expected.update('requiemdodgehh'+d for d in ('forward','backward','left','right'))
    expected.update('requiemjump'+d+'hh' for d in ('standing','walk','walkleft','walkright','forward','forwardleft','forwardright','back'))
    assert expected == {k.split(':')[0] for k in keys if k.endswith(': start')}
    assert not any('Weapon' in n or 'Shield' in n for n in tracks)
    assert all(a[0] < b[0] for track in tracks.values() for _, rows in track for a,b in zip(rows, rows[1:]))
    body = json.loads((ANIMATIONS.parent/'docs/assets'/BODIES[rig]).read_text())
    fk = rig_fk(body['bones'])
    low_pose = pose_at(stance, ready['idlehh: start'])
    check_free_arm(ready, stance, fk, 'idlehh')
    for group in ('runforwardhh', 'runbackhh', 'runlefthh', 'runrighthh', 'requiemsprintforwardhh'):
        check_free_arm(keys, tracks, fk, group)
    if body.get('meshes'):
        right_arm = skin_surface(body, ('right wrist', 'right hand', 'right forearm'))
        body_surface = skin_surface(body, ('chest', 'groin', 'upper leg', 'knee'))
        for group in ('runforwardhh', 'runlefthh', 'turnrighthh', 'requiemcrouchidlehh', 'requiemcrouchrunlefthh'):
            for t in np.linspace(keys[group + ': start'], keys[group + ': stop'], 31):
                world = fk(pose_at(tracks, t))
                assert not intersecting_triangles(right_arm(world), body_surface(world)), (rig, group, t)
    check_fist_guard(root, body, keys, tracks, low_pose, fk)
    guard_keys, guard, _ = source(root / 'requiem_guard.kf')
    check_standing_idle(root, ready, stance, fk, body, guard_keys, guard)
    check_side_reversal(keys, tracks)
    error = 0.
    for bank, group, targets in gaits():
        if bank=='native' and meshes is None:
            continue
        ref, donor, cues = source(bank_path(root, bank, meshes))
        a, b = ref[group + ': start'], ref[group + ': stop']
        x, y = keys[targets[0] + ': start'], keys[targets[0] + ': stop']
        for target in targets:
            for marker, t in ref.items():
                if marker.startswith(group + ': '):
                    assert abs(keys[target + marker[len(group):]] - x - (t-a)) < .00002
        want = {(round(t-a, 4), label.lower()) for t, lines in cues if a<=t<=b
                for label in lines.splitlines() if label.lower().startswith(('sound:', 'soundgen:'))}
        for foot in ('left', 'right'):
            marker = group + ': ' + foot + ' plant'
            if marker in ref:
                want.add((round(ref[marker]-a, 4), 'soundgen: ' + foot))
        if group.startswith('requiemgroundturn'):
            first = group.removeprefix('requiemgroundturn')
            other = 'left' if first=='right' else 'right'
            want.update([(round((b-a)/2, 4), 'soundgen: ' + first), (round(b-a, 4), 'soundgen: ' + other)])
        if targets[0].startswith('requiemground'):
            want.clear()
        actual = [(t-x, label) for t, label in events if x<=t<=y and label.startswith(('sound:', 'soundgen:'))]
        assert len(want)==len(actual) and all(any(label==other and abs(t-u)<.0001 for u,other in want)
                                              for t,label in actual), (group, want, actual)
        for f in np.linspace(0, 1, 41):
            t = a + (b-a)*f
            pose = pose_at(tracks, x + (y-x)*f)
            for name in set(pose).intersection(donor):
                q, p = pose[name]
                expected_q = low_pose[name][0] if 'Finger' in name else sample(donor[name][0], t)
                if expected_q is not None and name not in ('Bip01 R UpperArm', 'Bip01 R Forearm'):
                    assert abs(np.dot(q, expected_q)) > .99995, (rig, group, name, f, 'rotation')
                pos = sample(donor[name][1], t)
                if pos is not None:
                    delta = np.linalg.norm(np.asarray(p)-pos)
                    error = max(error,delta)
                    assert delta < .025, (rig, group, name, f, delta)
    print(f'{rig}: {len(expected)} groups, maximum joint offset error {error:.4f}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--meshes', type=Path, help='Also verify the native jump fallback')
    args = parser.parse_args()
    for rig in BODIES:
        check(rig, args.meshes)
