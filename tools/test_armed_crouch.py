"""Check the exported carry against the actual sheathed gait and the native closed hand."""
import argparse
from pathlib import Path

import numpy as np

from build_armed_crouch import ARM, CHAIN, FOLDER, GAITS, crop
from build_ground_carry import bank_for
from build_surface_swim import animation_keys, local_matrix, sample, tracks, unit


def cues(bank, first, last):
    events = next(data[2] for kind,data in bank if kind=='NiTextKeyExtraData')
    return [(t-first,line.lower()) for t,lines in events if first<=t<=last
            for line in lines.splitlines() if line.lower().startswith(('soundgen:', 'sound:'))]


def check_group(name, donor, armed, grip):
    exported = name+'armed'
    old, new = animation_keys(donor), animation_keys(armed)
    start, end = (old[name+': '+k] for k in ('start','stop'))
    a, b = (new[exported+': '+k] for k in ('start','stop'))
    for key in ('start','loop start','loop stop','stop'):
        if name+': '+key in old:
            assert abs((new[exported+': '+key]-a)-(old[name+': '+key]-start))<.00001, (name,key)
    old_cues, new_cues = cues(donor,start,end), cues(armed,a,b)
    assert [key for _,key in old_cues]==[key for _,key in new_cues], (name,'footfalls')
    assert np.allclose([t for t,_ in old_cues],[t for t,_ in new_cues],atol=.00001)

    def channels(bank, left, right):
        return {n:[(1,rows) for rows in crop(ch,left,right)] for n,ch in tracks(bank).items()}

    src, dest = channels(donor,start,end), channels(armed,a,b)
    worst_pitch, min_separation = 0., float('inf')
    for t in np.linspace(0,end-start,61):
        old_pose = {n:sample(ch,t) for n,ch in src.items()}
        pose = {n:sample(ch,t) for n,ch in dest.items()}
        for n in old_pose:
            if n in grip:
                assert np.allclose(local_matrix(pose[n]),local_matrix(grip[n]),atol=.0001), (name,n,'grip')
            elif n not in ARM[2:]:
                assert np.allclose(local_matrix(pose[n]),local_matrix(old_pose[n]),atol=.00012), (name,n,'gait')
            else:
                assert np.allclose(pose[n][1],old_pose[n][1],atol=.0001), (name,n,'arm length')
        def hand(p,side):
            m = np.eye(4)
            for n in (*CHAIN[:-1],*(b.replace(' R ',' '+side+' ') for b in ARM)):
                m = m @ local_matrix(p[n])
            return m
        wrist = hand(pose,'R')
        assert np.linalg.norm(wrist[:3,3]-hand(old_pose,'R')[:3,3])<.09, (name,'wrist path')
        blade = unit((wrist @ local_matrix(pose['Weapon Bone']))[:3,1])
        worst_pitch = max(worst_pitch,abs(np.degrees(np.arcsin(blade[2]))))
        min_separation = min(min_separation,np.linalg.norm(wrist[:3,3]-hand(pose,'L')[:3,3]))
    assert worst_pitch<8.5 and min_separation>10, (name,worst_pitch,min_separation)
    print(name,'blade pitch <= %.1f deg, hands >= %.1f units apart'%(worst_pitch,min_separation))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    args=parser.parse_args()
    stock=bank_for(args.meshes/'xbase_anim.kf')
    t=animation_keys(stock)['idle1h: start']
    grip={n:sample(ch,t) for n,ch in tracks(stock).items() if n=='Weapon Bone' or n.startswith('Bip01 R Finger')}
    armed=bank_for(FOLDER/'requiem_crouch_armed.kf')
    base=bank_for(FOLDER/'zz_requiem_crouch_walk.kf')
    for suffix in GAITS:
        check_group('requiemcrouch'+suffix,base,armed,grip)
    check_group('requiemcrouchforwarddress',bank_for(FOLDER/'requiemcrouchforwarddress.kf'),armed,grip)
