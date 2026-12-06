"""Measure the shipped shield handoff on all three third-person skeletons."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_shield_transfer import (BACK, BODIES, CHEST, HAND, HELD, ROOT, SOURCES,
                                  SHIELD_START, SWORD_END, sword_phase, animation_keys, attachment_frames, bank_for,
                                  local_matrix, rig_fk, sample, tracks)


def hip_grip(world, pose):
    return np.linalg.inv(world['Bip01 Pelvis']) @ world['Bip01 R Hand'] @ local_matrix(pose['Weapon Bone'])


def check(rig, reference, sheathing_data):
    folder = ROOT/'Animations'/rig
    bones = json.loads((ROOT/'docs/assets'/reference).read_text())['bones']
    fk = rig_fk(bones)
    mounts = attachment_frames(sheathing_data/'Animations'/rig/'xbase_anim_sh.nif')
    restore = bank_for(folder/'requiem_shield_mount_rest.kf')
    rest = tracks(restore)
    assert set(rest)==set(mounts)
    for n in rest:
        for t in (0.,.025,.05):
            assert np.max(abs(local_matrix(sample(rest[n],t))-mounts[n]))<.001,(rig,n)
    for bone, suffix in ((HELD, 'hand'), (BACK, 'back')):
        solo = bank_for(folder / ('requiem_shield_' + suffix + '_rest.kf'))
        channel = tracks(solo)
        assert set(channel) == {bone}, (rig, suffix, 'reset also moves another socket')
        marks = animation_keys(solo)
        group = 'rqshield' + suffix + 'rest'
        for t in (marks[group + ': start'], marks[group + ': stop']):
            assert np.max(abs(local_matrix(sample(channel[bone], t)) - mounts[bone])) < .001
    bank = bank_for(folder/'requiem_shield_transfer.kf')
    channels, keys = tracks(bank), animation_keys(bank)
    worst_gap, worst_angle = 0., 0.
    stow = animation_keys(bank_for(folder/'requiem_sword_sheath.kf'))
    grip = 1.-stow['requiemswordsheath: seated']/stow['requiemswordsheath: stop']
    for file, groups in SOURCES.items():
        source = bank_for(folder/(file+'.kf'))
        original, original_keys = tracks(source), animation_keys(source)
        for group in groups:
            clip = group+'shield'
            start, end = [keys[clip+': '+mark] for mark in ('start','stop')]
            first, last = [original_keys[group+': '+mark] for mark in ('start','stop')]
            assert abs((end-start)-(last-first))<1e-5,clip
            rest_start = keys[clip+'rest: start']
            for n,c in channels.items():
                target = mounts[n] if n in mounts else local_matrix(sample(c,end))
                assert np.max(abs(local_matrix(sample(c,rest_start))-target))<.002,(clip,n,'release pop')
            planted = {}
            still = {}
            for u in np.linspace(0.,1.,65):
                phase = u if 'draw' in group else 1.-u
                pose = {n:sample(c,start+(end-start)*u) for n,c in channels.items()}
                world = fk({n:v[:2] for n,v in pose.items()})
                back = world[CHEST] @ local_matrix(pose[BACK])
                hand = world[HAND] @ local_matrix(pose[HELD])
                worst_gap = max(worst_gap,np.linalg.norm(hand[:3,3]-back[:3,3]))
                worst_angle = max(worst_angle,np.degrees(Rotation.from_matrix(hand[:3,:3].T @ back[:3,:3]).magnitude()))
                weapon = sword_phase(phase,grip)
                if phase>=SWORD_END:
                    for n in ('Bip01 R Hand','Bip01 R UpperArm','Bip01 Pelvis','Bip01 R Foot','Bip01 L Foot'):
                        assert np.max(abs(world[n]-still.setdefault(n,world[n])))<.005,(rig,clip,n)
                shield = (phase-SHIELD_START)/(1.-SHIELD_START)
                if shield>=.49:
                    assert np.max(abs(local_matrix(pose[HELD])-mounts[HELD]))<.004,(rig,clip,'wrist strap')
                if phase<=SHIELD_START:
                    # Even if the engine still renders the wrist attachment,
                    # the visible shield must be on the back throughout this hold.
                    expected = world[CHEST] @ mounts[BACK]
                    assert np.linalg.norm(hand[:3,3]-expected[:3,3])<.35,(rig,clip,'shield jumped to wrist',phase)
                    assert np.max(abs(local_matrix(pose[BACK])-mounts[BACK]))<.001,(rig,clip,'shield left back early')
                if .2<weapon<.69:
                    base = {n:sample(c,first+(last-first)*(weapon if 'draw' in group else 1.-weapon)) for n,c in original.items()}
                    previous = fk({n:v[:2] for n,v in base.items()})
                    assert np.max(abs(hip_grip(world,pose)-hip_grip(previous,base)))<.02,clip
                if 'crouch' not in group:
                    foot = 'Bip01 R Foot' if weapon<.51 else 'Bip01 L Foot'
                    position = world[foot][:3,3]
                    assert np.linalg.norm(position-planted.setdefault(foot,position))<.2,(rig,clip,phase,foot)
    assert worst_gap<.35 and worst_angle<.15,(rig,worst_gap,worst_angle)
    print(f'{rig}: seven sequential transfer clips, maximum shield gap {worst_gap:.3f}, rotation {worst_angle:.3f} degrees')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sheathing_data',type=Path)
    args = parser.parse_args()
    for rig,reference in BODIES.items():
        check(rig,reference,args.sheathing_data)
