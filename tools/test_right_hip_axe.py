"""Measure torso turn and weapon contact in the exported right-hip axe transfers."""
import json

import numpy as np

from build_right_hip_transfer import (BODIES, HAND, PELVIS, ROOT, SOCKET, SOURCES,
                                      animation_keys, bank_for, local_matrix, rig_fk, sample, tracks)


def check(rig, reference):
    bones = json.loads((ROOT / 'docs/assets' / reference).read_text())['bones']
    fk = rig_fk(bones)
    folder = ROOT / 'Animations' / rig
    timing = animation_keys(bank_for(folder / 'requiem_shield_transfer.kf'))
    mounts = bank_for(folder / 'requiem_hip_mounts.kf')
    socket = SOCKET['axe']
    belt = local_matrix(sample(tracks(mounts)[socket], animation_keys(mounts)['rqhipaxe: start']))
    for shield in ('', 'shield'):
        suffix = '_shield' if shield else ''
        bank = bank_for(folder / ('requiem_hip_axe' + suffix + '_transfer.kf'))
        keys, channels = animation_keys(bank), tracks(bank)
        for group in (g for groups in SOURCES.values() for g in groups if g != 'rqcrouchdraw'):
            prefix = group + 'axe' + shield + ': '
            ref = group + 'shield: '
            a, b = [keys[prefix + mark] for mark in ('start', 'stop')]
            grip = (timing[ref + 'grip phase'] - timing[ref + 'start']) / (timing[ref + 'stop'] - timing[ref + 'start'])
            blade_end = (keys[prefix + 'blade end'] - a) / (b - a) if shield else None
            first, last = 0., 1.
            if shield and 'draw' in group:
                last = blade_end
            elif shield:
                first = blade_end
            shoulder_angles = []
            for phase in sorted(set(np.linspace(first, last, 49)) | {grip}):
                t = a + phase * (b - a)
                pose = {n:sample(c,t) for n,c in channels.items() if n in bones}
                world = fk({n:v[:2] for n,v in pose.items()})
                shoulders = world['Bip01 L UpperArm'][:3,3] - world['Bip01 R UpperArm'][:3,3]
                shoulder_angles.append(np.arctan2(shoulders[1], shoulders[0]))
                if abs(phase - grip) <= .06:
                    held = phase >= grip if 'draw' in group else phase <= grip
                    axe = (world[HAND] @ local_matrix(sample(channels['Weapon Bone'], t))
                           if held else world[PELVIS] @ belt)
                    # On the iron axe the metal socket begins at +19.2 along the
                    # haft. Leave space above the finger joints for their skin.
                    for name, joint in world.items():
                        if name.startswith('Bip01 R Finger'):
                            height = axe[:3,1] @ (joint[:3,3] - axe[:3,3])
                            assert height < 18., (rig, prefix, name, 'blade clearance', height)
                if phase == grip:
                    wrist = world[HAND][:3,3]
                    forearm = wrist - world['Bip01 R Forearm'][:3,3]
                    knuckles = (world['Bip01 R Finger1'][:3,3] + world['Bip01 R Finger2'][:3,3]) / 2
                    palm = knuckles - wrist
                    cosine = forearm @ palm / (np.linalg.norm(forearm) * np.linalg.norm(palm))
                    assert cosine > np.cos(np.deg2rad(65)), (rig, prefix, 'wrist bend')
                    hand = world[HAND] @ local_matrix(sample(channels['Weapon Bone'], t))
                    assert np.allclose(local_matrix(sample(channels[socket], t)), belt, atol=.001), prefix
                    assert np.allclose(hand, world[PELVIS] @ belt, atol=.001), (rig, prefix, 'contact')
            angles = np.rad2deg(np.unwrap(shoulder_angles))
            # The shoulders may turn into the armed stance. They should never
            # swing past it to reach an item on the same side as the hand.
            extra_turn = np.ptp(angles) - abs(angles[-1] - angles[0])
            assert extra_turn < 3, (rig, prefix, extra_turn)
    print(rig, 'PASS axe contact, belt socket and shoulder turn in 12 transfers')


if __name__ == '__main__':
    for rig, reference in BODIES.items():
        check(rig, reference)
