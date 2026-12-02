"""Check the alternating silhouettes and silent phase markers on the exported one-hand KFs."""
import argparse
import json
from pathlib import Path

import numpy as np
from bake_furniture_contacts import rig_fk
from build_ground_carry import ARM, CHAIN, ROOT, bank_for
from build_surface_swim import animation_keys, local_matrix, sample, tracks, unit


def check_links(rig,side,start,after,channels,idle,entry=3.5,home=3.5):
    def transform(channel, at):
        matrix=local_matrix(sample(channel,at))
        if n=='Bip01':  # OpenMW extracts horizontal travel before rendering.
            matrix[:2,3]=idle[n][:2,3]
        return matrix
    # Every joint (including fingers and weapon) is continuous, for a tap
    # anywhere in the follow or gradual return to carry.
    for n, channel in channels.items():
        for u in np.linspace(0,1,19):
            pairs = [(start+2+.5*u, after+.5*u),
                     (start+2.5+u, after+entry+.5-.5*u),
                     (start+entry+.5+.5*u, start+.5+.5*u),
                     (start+entry+1+u, start+1+u)]
            for outgoing,incoming in pairs:
                assert np.allclose(transform(channel,outgoing),transform(channel,incoming),atol=2e-4), (rig,n,side,outgoing,incoming)
        assert np.allclose(transform(channel,start+home),idle[n],atol=1e-4)


def check(rig):
    folder = ROOT/'Animations'/rig
    carry = bank_for(folder/'requiem_ground_carry.kf')
    keys, rest = animation_keys(carry), tracks(carry)
    idle = {n:local_matrix(sample(ch,keys['requiemgroundidle: start'])) for n,ch in rest.items()}
    bank = bank_for(folder/'requiem_ground_chops.kf')
    marks, channels = animation_keys(bank), tracks(bank)
    stamps = [t for kind,block in bank if kind=='NiTextKeyExtraData' for t,_ in block[2]]
    for kind,ctrl in bank:
        if kind=='NiKeyframeController':
            assert ctrl[4]<=min(stamps) and ctrl[5]>=max(stamps), (rig,'truncated controller',ctrl[5],max(stamps))
    assert stamps==sorted(stamps), (rig,'KF text marker order')
    for side,sign in [('right',1),('left',-1)]:
        name = 'requiemgroundchop'+side
        start = marks[name+': start']
        assert [marks[name+': '+k]-start for k in ('join','ready','reach','poised','relax','carry','entryguard','raised','stop')]==[.5,1,2,2.5,2.5,3.5,7.5,8,9]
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
        # The raised Mixamo blade initially points behind the opposite shoulder.
        # Check its actual cutting arc as it turns forward.
        assert np.max(sign*tip[30:61,0])>12 and sign*tip[60,0]<-8 and tip[30,2]-tip[60,2]>16, (rig,side,'blade path',tip[[30,60]])
        assert np.max(np.linalg.norm(np.diff(tip,axis=0),axis=1))<26, (rig,side,'blade discontinuity')
        # While the blade rises for the reverse, the grip stays across the body.
        assert np.min(sign*hand[:31,0])>4, (rig,side,'wrong-side rearm')
        assert hand[15,2]>hand[0,2]+12 and hand[15,2]<hand[30,2]-5
        for i in range(73,88):
            assert np.linalg.norm(hand[i+3]-hand[i])>.2, (rig,side,'stationary wrist in side recovery',i/30)
        other = 'left' if side=='right' else 'right'
        after = marks['requiemgroundchop'+other+': start']
        check_links(rig,side,start,after,channels,idle,entry=7,home=4)
        print(rig,side,'wrist X from previous contact through rearm',hand[:31,0].min().round(1),hand[:31,0].max().round(1))
    assert set(marks)=={f'requiemgroundchop{s}: {key}' for s in ('left','right')
                        for key in ('start','join','ready','foot plant','reach','poised','relax','carry','home','entry','entryguard','raised','stop')} | {
        'requiemgroundchopright: replant ready','requiemgroundchopright: replant reach'}


def check_footwork(rig, shield=False):
    from build_ground_chops import standing_pose
    folder = ROOT/'Animations'/rig
    stance,_ = standing_pose(rig,shield)
    idle = {n:v[:2] for n,v in stance.items()}
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    rest = fk(idle)
    bank = bank_for(folder/('requiem_shield_chops.kf' if shield else 'requiem_ground_chops.kf'))
    marks = animation_keys(bank)
    channels=tracks(bank)
    legs = {n:ch for n,ch in channels.items() if n in CHAIN[1:3] or n.endswith(('Thigh','Calf','Foot','Toe0'))}
    for side in ('right','left'):
        prefix = 'requiemshieldchop' if shield else 'requiemgroundchop'
        at = marks[prefix+side+': start']
        root=channels['Bip01']
        def travel(t):
            return local_matrix(sample(root,at+t))[:3,3]
        for first,last in ((0,1),(4,5.5),(7,8)):
            assert np.allclose(travel(last)-travel(first),[0,16 if side=='right' else 0,0],atol=.01)
        for first,last in ((1,4),(8,9)):
            assert np.max([np.linalg.norm(travel(t)-travel(first)) for t in np.linspace(first,last,61)])<.01
        def path(dt):
            world = fk({**idle,**{n:sample(ch,at+dt)[:2] for n,ch in legs.items()}})
            assert np.allclose(world['Bip01'],rest['Bip01'],atol=1e-5), (rig,side,'root travel')
            return np.array([world[n][:3,3]-rest[n][:3,3] for n in
                             ('Bip01 R Toe0','Bip01 R Foot','Bip01 L Toe0','Bip01 L Foot')])
        def segment(a,b):
            points = np.array([path(t) for t in np.linspace(a,b,round((b-a)*60)+1)])
            assert np.max(abs(points[:,2:,0]))<.06, (rig,side,'rear foot lateral slip')
            assert points[:,2:,2].min()>-.06, (rig,side,'rear foot below floor')
            assert points[:,0,2].min()>-.05, (rig,side,'toe below the floor')
            return points[:,:2]
        planted = np.array([0,12,0])
        neutral = np.array([rest['Bip01 '+s+' '+part][:3,3] for s in ('R','L') for part in ('Toe0','Foot')])
        for dt in (1.,1.5,2.,8.,8.5,9.):
            feet = neutral+path(dt)
            lead = feet[:2,1]-feet[2:,1]
            if shield:
                assert np.max(lead)<0,(rig,side,dt,'shield stance keeps left foot forward',feet)
            else:
                assert np.min(lead)>19,(rig,side,dt,'right foot must lead',feet)
                assert (feet[0]-feet[1])[1]>.8*np.linalg.norm((feet[0]-feet[1])[:2]),(rig,side,dt,'right toes forward')
        for a,b in ((0,4 if side=='right' else 3.5),(7,9)):
            segment(a,b)
        if side=='right':
            # During the opening step, moving the actor forward must leave the
            # rear sole at its original world location. It then lifts to catch up.
            for t in np.linspace(7.5,8,61):
                f=np.clip((t-7.52)/.46,0,1)
                body=16*f*f*(3-2*f)
                assert np.max(abs(path(t)[2:]+[0,body,0]))<.24, (rig,'rear foot support',t)
            assert np.max(abs(path(2)[2:]-[0,-16,0]))<.06
            assert np.max(abs(path(2.5)[2:]))<.06 and path(2.25)[2,2]>4
            assert (path(8)[0,1]+16)>27 and segment(7.5,8)[:,0,2].max()>6
            assert np.max(abs(segment(8,9)-planted))<.06
            assert np.max(abs(segment(1,3.5)-planted))<.06
            assert np.max(abs(path(7)))<.06 and np.max(abs(path(4)))<.06
            for a,b in ((7.5,8),(3.5,4)):
                assert segment(a,b)[:,0,2].max()>3
            for t in np.linspace(0,.5,31):
                assert np.max(abs(path(3.5+t)-path(4.5-t)))<.002, (rig,'restart step seam')
            assert np.max(abs(segment(4.5,6.5)-planted))<.06
        else:
            assert np.max(abs(segment(0,2)-planted))<.06
            assert np.max(abs(segment(7,9)-planted))<.06
            assert segment(2,2.5)[:,0,2].max()>3
            assert np.max(abs(segment(2.5,3.5)))<.06
        feet = neutral+path(2)
        print(rig,side,'right ankle ahead of left at contact',round(feet[1,1]-feet[3,1],1))


def check_recorded_cuts(rig):
    """The elbow, forearm and blade retain the FBX pose through both cuts."""
    source = ROOT/'docs/assets/mixamo_sword_combo_20261129'
    names = json.loads((source/'skeleton.json').read_text())['names']
    with np.load(source/'motion.npz') as motion:
        points = dict(zip(names,motion['posed_joints'].swapaxes(0,1)))
    folder = ROOT/'Animations'/rig
    bank = bank_for(folder/'requiem_ground_chops.kf')
    keys,channels = animation_keys(bank),tracks(bank)
    carry = bank_for(folder/'requiem_ground_carry.kf')
    neutral = tracks(carry)
    idle_time = animation_keys(carry)['requiemgroundidle: start']
    ref = local_matrix(sample(neutral[ARM[2]],idle_time))[:3,:3]
    a,b = (unit(sample(neutral[n],idle_time)[1]) for n in ARM[2:])
    hinge = unit(np.cross(a,ref @ b))
    for side,start,end in [('right',25,35),('left',55,63)]:
        # Segment-to-segment dot products and handedness ignore actor heading,
        # root travel and the two rigs' different native arm lengths.
        ready = keys['requiemgroundchop'+side+': ready']
        for frame in range(start,end+1):
            t = ready+(frame-start)/(end-start)
            local = [local_matrix(sample(channels[n],t)) for n in (*ARM[1:],'Weapon Bone')]
            upper = local[0]
            fore = upper @ local[1]
            hand = fore @ local[2]
            socket = hand @ local[3]
            game = np.array([unit(fore[:3,3]-upper[:3,3]),unit(hand[:3,3]-fore[:3,3]),socket[:3,1]])
            donor = np.array([unit((points[c]-points[p])[frame]) for c,p in
                              [('RightForeArm','RightArm'),('RightHand','RightForeArm'),
                               ('RightHandIndex1','RightHandPinky1')]])
            assert np.max(np.abs(game @ game.T-donor @ donor.T))<.09, (rig,side,frame,'FBX pose')
            assert abs(np.linalg.det(game)-np.linalg.det(donor))<.08, (rig,side,frame,'grip roll')
        for t in np.linspace(ready-1,ready+4.5,180):
            fold = local_matrix(sample(channels[ARM[2]],t))[:3,:3] @ b
            assert abs(fold @ hinge)<.045 and np.cross(a,fold) @ hinge>0, (rig,side,t,'elbow hinge')


def check_first_person(rig, meshes):
    bank = bank_for(ROOT/'Animations'/rig/'requiem_ground_chops.kf')
    markers, channels = animation_keys(bank), tracks(bank)
    body = ROOT/'Animations'/rig.removesuffix('.1st')
    third = bank_for(body/'requiem_ground_chops.kf')
    body_keys = animation_keys(third)
    for side in ('right','left'):
        group = 'requiemgroundchop'+side+': '
        for a,b in (('start','join'),('start','ready'),('ready','reach'),('reach','poised'),
                    ('reach','relax'),('relax','carry'),('raised','stop')):
            assert markers[group+b]-markers[group+a]==body_keys[group+b]-body_keys[group+a]
        assert markers[group+'raised']-markers[group+'carry']==body_keys[group+'raised']-body_keys[group+'entry']
    assert set(ARM+['Weapon Bone'])<=channels.keys()
    assert all(n in ARM or n=='Weapon Bone' or n.startswith('Bip01 R Finger') for n in channels)
    for kind,ctrl in bank:
        if kind=='NiKeyframeController':
            assert ctrl[4]<=min(markers.values()) and ctrl[5]>=max(markers.values())
    carry = markers['requiemgroundchopright: carry']
    idle = {n:local_matrix(sample(track,carry)) for n,track in channels.items()}
    for side,other in [('right','left'),('left','right')]:
        check_links(rig,side,markers['requiemgroundchop'+side+': start'],
                    markers['requiemgroundchop'+other+': start'],channels,idle)
    if not meshes:
        return

    chain = [*CHAIN[:-1],*ARM,'Weapon Bone']
    def neutral_pose(bank, key):
        time = animation_keys(bank)[key]
        return {n:local_matrix(sample(track,time)) for n,track in tracks(bank).items()}

    def world_pose(pose):
        joints = {}
        world = np.eye(4)
        for n in chain:
            world = world @ pose[n]
            joints[n] = world
        return joints

    view_idle = neutral_pose(bank_for(meshes/'xbase_anim.1st.kf'),'idle1h: start')
    body_idle = neutral_pose(bank_for(body/'requiem_ground_carry.kf'),'requiemgroundidle: start')
    for n,m in idle.items():
        assert np.allclose(m,view_idle[n],atol=1e-4), (rig,'native idle grip',n)

    body_tracks = {n:v for n,v in tracks(third).items() if n in chain and n!='Bip01'}
    view_tracks = {n:v for n,v in channels.items() if n in chain}
    neck_offset = world_pose(view_idle)[CHAIN[-2]][:3,3] - world_pose(body_idle)[CHAIN[-2]][:3,3]
    for side in ('right','left'):
        start = markers['requiemgroundchop'+side+': start']
        dt = body_keys['requiemgroundchop'+side+': start']-start
        for t in start+np.linspace(0,2.5,151):
            ref = world_pose({**body_idle, **{n:local_matrix(sample(v,t+dt)) for n,v in body_tracks.items()}})
            view = world_pose({**view_idle, **{n:local_matrix(sample(v,t)) for n,v in view_tracks.items()}})
            for n in ARM:
                assert np.linalg.norm(view[n][:3,3]-ref[n][:3,3]-neck_offset)<.05, (rig,side,n,t,'position')
            for n in (ARM[-1],'Weapon Bone'):
                # Match the full orientation, including blade roll.
                assert np.linalg.norm(view[n][:3,:3]-ref[n][:3,:3])<.002, (rig,side,n,t,'rotation')
            # The first-person hilt sits slightly deeper in the closed palm.
            for distance in (0,50):
                a,b = (pose['Weapon Bone'] for pose in (ref,view))
                tip_delta = (b[:3,3]+distance*b[:3,1])-(a[:3,3]+distance*a[:3,1])
                assert np.linalg.norm(tip_delta-neck_offset)<1.5, (rig,side,t,'blade path')


def check_shield_cuts(rig, meshes, sword, shield):
    from build_ground_chops import standing_pose
    from test_shield_strafe import check_forearm_in_brace, weapon_surface
    from test_guard_skin_contact import read_mesh
    from test_kimodo_run_animation import intersecting_triangles
    folder = ROOT/'Animations'/rig
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    stance,_ = standing_pose(rig,True)
    rest = {n:v[:2] for n,v in stance.items()}
    active = bank_for(folder/'requiem_shield_chops.kf')
    stock = bank_for(folder/'requiem_ground_chops.kf')
    keys,channel = animation_keys(active),tracks(active)
    original,donor = animation_keys(stock),tracks(stock)
    if shield:
        plate,blade = weapon_surface(shield),weapon_surface(sword)
        nodes = read_mesh(meshes/(rig[1:]+'.nif'))[0]
        x = next(values for name,values in nodes.values() if name=='Shield Bone')
        socket = np.eye(4)
        socket[:3,3],socket[:3,:3] = x[:3],np.array(x[3:12]).reshape((3,3))
    for side in ('right','left'):
        name='requiemshieldchop'+side
        start=keys[name+': start']
        ref=original['requiemgroundchop'+side+': start']
        for t in np.linspace(start,keys[name+': stop'],271):
            pose={n:sample(c,t)[:2] for n,c in channel.items()}
            w=fk({**rest,**pose})
            arm=w['Bip01 L Hand'][:3,3]-w['Bip01 L UpperArm'][:3,3]
            assert arm[2]<-22 and arm[0]<-8,(rig,side,t,'low shield beside body',arm)
            if shield:
                check_forearm_in_brace(w,socket)
                m=w['Bip01 L Hand'] @ socket
                grip=w[ARM[-1]] @ local_matrix(pose['Weapon Bone'])
                assert not intersecting_triangles(blade@grip[:3,:3].T+grip[:3,3],
                                                  plate@m[:3,:3].T+m[:3,3]),(rig,side,t,'shield rim')
        # Both authored contacts and the forward strike keep the unshielded right arm.
        for marker in ('ready','reach'):
            t=keys[name+': '+marker]
            for n in ARM[1:]+['Weapon Bone']:
                assert np.allclose(local_matrix(sample(channel[n],t)),
                                   local_matrix(sample(donor[n],ref+t-start)),atol=.002),(rig,side,marker,n)
    print(rig,'shield carry during both attack arcs PASS')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',nargs='?',type=Path,help='Extracted native banks for first-person grip and arc checks')
    parser.add_argument('--sword',type=Path)
    parser.add_argument('--shield',type=Path)
    args = parser.parse_args()
    if bool(args.sword)!=bool(args.shield) or args.shield and not args.meshes:
        parser.error('pass the native mesh directory and both weapon fixtures together')
    for rig in ('xbase_anim','xbase_animkna'):
        check(rig)
        check_recorded_cuts(rig)
        check_footwork(rig)
        check_footwork(rig,shield=True)
        check_shield_cuts(rig,args.meshes,args.sword,args.shield)
        check_first_person(rig+'.1st',args.meshes)
