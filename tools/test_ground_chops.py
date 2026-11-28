"""Check the alternating silhouettes and silent phase markers on the exported one-hand KFs."""
import numpy as np
from build_ground_carry import ARM, CHAIN, ROOT, bank_for
from build_surface_swim import animation_keys, local_matrix, sample, tracks


def check(rig):
    folder = ROOT/'Animations'/rig
    carry = bank_for(folder/'requiem_ground_carry.kf')
    keys, rest = animation_keys(carry), tracks(carry)
    idle = {n:local_matrix(sample(ch,keys['requiemgroundidle: start'])) for n,ch in rest.items()}
    bank = bank_for(folder/'requiem_ground_chops.kf')
    marks, channels = animation_keys(bank), tracks(bank)
    assert not any(n in channels for n in (*CHAIN[:3],'Bip01 L Foot','Bip01 R Foot'))
    for side,sign in [('right',1),('left',-1)]:
        name = 'requiemgroundchop'+side
        start = marks[name+': start']
        assert [marks[name+': '+k]-start for k in ('ready','reach','stop')]==[1,2,3]
        hand_paths, tip_paths = [], []
        for dt in np.linspace(0,3,91):
            world = np.eye(4)
            for n in (*CHAIN[:-1],*ARM,'Weapon Bone'):
                transform = local_matrix(sample(channels[n],start+dt)) if n in channels else idle[n]
                world = world @ transform
                if n==ARM[-1]: hand_paths.append(world[:3,3].copy())
            tip_paths.append(world[:3,3]+50*world[:3,1])
        hand,tip = np.array(hand_paths),np.array(tip_paths)
        assert sign*(hand[30,0]-hand[60,0])>22 and hand[30,2]-hand[60,2]>14, (rig,side,'hand path',hand[[30,60]])
        assert sign*tip[30,0]>12 and sign*tip[60,0]<-8 and tip[30,2]-tip[60,2]>16, (rig,side,'blade path',tip[[30,60]])
        assert np.max(np.linalg.norm(np.diff(tip,axis=0),axis=1))<26, (rig,side,'blade discontinuity')
        for n, channel in channels.items():
            for dt in (0,3):
                assert np.allclose(local_matrix(sample(channel,start+dt)),idle[n],atol=1e-4), (rig,side,n,'carry seam')
        print(rig,side,'blade tip at ready and reach',tip[[30,60]].round(1).tolist())
    assert set(marks)=={f'requiemgroundchop{s}: {key}' for s in ('left','right') for key in ('start','ready','reach','stop')}


if __name__=='__main__':
    for rig in ('xbase_anim','xbase_animkna'):
        check(rig)
