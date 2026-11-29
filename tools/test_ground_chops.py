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
        assert [marks[name+': '+k]-start for k in ('join','ready','reach','poised','relax','carry','entryguard','raised','stop')]==[.5,1,2,2.5,2.875,3.5,4,4.5,5.5]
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
        # While the blade rises for the reverse, the grip stays across the body.
        assert np.min(sign*hand[:31,0])>4, (rig,side,'wrong-side rearm')
        assert hand[15,2]>hand[0,2]+12 and hand[15,2]<hand[30,2]-5
        other = 'left' if side=='right' else 'right'
        after = marks['requiemgroundchop'+other+': start']
        def transform(channel, at):
            return local_matrix(sample(channel,at))
        # Every joint (including fingers and weapon) is continuous, for a tap
        # anywhere in the follow, side hold or gradual return to carry.
        for n, channel in channels.items():
            for u in np.linspace(0,1,19):
                pairs = [(start+2+.5*u, after+.5*u),
                         (start+2.875+.625*u, after+4-.5*u),
                         (start+4+.5*u, start+.5+.5*u),
                         (start+4.5+u, start+1+u)]
                for outgoing,incoming in pairs:
                    assert np.allclose(transform(channel,outgoing),transform(channel,incoming),atol=2e-4), (rig,n,side,outgoing,incoming)
            assert np.allclose(transform(channel,start+3.5),idle[n],atol=1e-4)
        print(rig,side,'wrist X from previous contact through rearm',hand[:31,0].min().round(1),hand[:31,0].max().round(1))
    assert set(marks)=={f'requiemgroundchop{s}: {key}' for s in ('left','right')
                        for key in ('start','join','ready','reach','poised','relax','carry','entryguard','raised','stop')}



if __name__=='__main__':
    for rig in ('xbase_anim','xbase_animkna'):
        check(rig)
