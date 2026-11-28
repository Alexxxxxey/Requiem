"""Check the exported ground gait and weapon geometry on all three player banks."""
import argparse
import json
import math
from pathlib import Path

import numpy as np
from bake_furniture_contacts import rig_fk
from build_ground_carry import ARM, CHAIN, DIRECTIONS, ROOT, bank_for, cycle
from build_surface_swim import animation_keys, local_matrix, matrix_quaternion, sample, tracks, unit


def check_stance(bank, native, rig):
    base_rig = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(base_rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    start, length, _ = cycle(bank, 'requiemgroundidle')
    assert cycle(bank, 'requiemcarryidle')[:2] == (start, length)
    channels, stock = tracks(bank), tracks(native)
    cues = animation_keys(native)
    assert abs(length-(cues['idle1h: stop']-cues['idle1h: start'])) < .0001
    rest = fk({n: sample(ch,cues['idle: start'])[:2] for n,ch in stock.items()})
    grip = local_matrix(sample(stock['Weapon Bone'], cues['idle1h: start']))
    footprints, wrists = {}, []
    for t in np.linspace(start, start+length, 33):
        pose = {n: sample(ch,t) for n,ch in channels.items()}
        world = fk({n:v[:2] for n,v in pose.items()})
        for side in ('L','R'):
            hip,knee,ankle,toe = (world['Bip01 '+side+' '+n][:3,3] for n in ('Thigh','Calf','Foot','Toe0'))
            facing = unit((toe-ankle)[:2])
            bend = math.degrees(math.acos(np.clip(unit(knee-hip) @ unit(ankle-knee),-1,1)))
            expected = (55,76) if rig=='xbase_animkna' else (15,35)
            assert expected[0]<bend<expected[1] and (knee-hip)[:2] @ facing > 3, (rig,side,'knee')
            yaw = math.degrees(math.atan2(-facing[0], facing[1]))
            assert abs(yaw-(22 if side=='L' else -3)) < 1, (rig,side,'toe direction')
            assert abs(toe[2]-rest['Bip01 '+side+' Toe0'][2,3]) < .02, (rig,side,'sole height')
            points = np.stack((ankle,toe))
            assert np.allclose(points, footprints.setdefault(side,points), atol=.01), (rig,side,'foot drift')
        lead = footprints['R'][0,1] - footprints['L'][0,1]
        assert 12<lead<16, (rig,'right foot lead')
        wrist = world[ARM[-1]]
        wrists.append(wrist[:3,3])
        mount = local_matrix(pose['Weapon Bone'])
        assert np.allclose(mount,grip,atol=.00001)
        blade = (wrist @ mount)[:3,1]
        assert blade[1]>.95 and abs(blade[2])<.06 and world[ARM[1]][2,3]-wrist[2,3]>30, (rig,'low carry')
    assert np.linalg.norm(wrists[0]-wrists[-1])<.02 and np.ptp(wrists,axis=0).max()>.4, (rig,'idle breathing')


def check(meshes, rig):
    folder = ROOT/'Animations'/rig
    shared = ROOT/'Animations/xbase_anim'
    beast = rig == 'xbase_animkna'
    native = bank_for(meshes/('xbase_animkna.kf' if beast else 'xbase_anim.kf'))
    stock, cues = tracks(native), animation_keys(native)
    bank = bank_for(folder/'requiem_ground_carry.kf')
    check_stance(bank, native, rig)
    arm, keys = tracks(bank), animation_keys(bank)
    neutral_hand = local_matrix(sample(stock[ARM[3]],cues['idle: start']))[:3,:3]
    original_grip = local_matrix(sample(stock['Weapon Bone'], cues['idle1h: start']))
    stock_elbow = local_matrix(sample(stock[ARM[2]],cues['weapontwowide: thrust max attack']))
    fore_axis = unit(sample(stock[ARM[3]],cues['idle: start'])[1])
    upper_axis = unit(stock_elbow[:3,3])
    hinge = unit(np.cross(upper_axis,stock_elbow[:3,:3] @ fore_axis))
    donors = {'walkforward':bank_for(folder/'zz_requiem_walk.kf') if rig=='xbase_anim_female' else native,
              'walkback':native if beast else bank_for(shared/'zz_requiem_walkback.kf'),
              'runforward':native if beast else bank_for(shared/'zz_requiem_kimodo_run.kf'),
              'runback':bank_for(shared/'zz_requiem_directional_run.kf')}
    max_tilt = 0.
    for mode in ('walk','run'):
        cases = [(mode, direction) for direction in DIRECTIONS]
        if mode == 'run':
            cases.extend(('jog', direction) for direction in ('back','backleft','backright'))
        for prefix, direction in cases:
            source = mode+('back' if direction.startswith('back') else 'forward')
            fixed = direction.startswith('strafe')
            if fixed:
                source=mode+direction.removeprefix('strafe')
            donor = donors.get(source,native)
            group = 'requiemjogback' if source=='runback' else source
            carrier = mode+direction+'1h' if direction in ('left','right') else source+'1h'
            name = 'requiemground'+prefix+direction
            _,b,feet = cycle(donor,group) if prefix=='jog' else cycle(native,carrier)
            start,period,_ = cycle(bank,name)
            assert abs(period-b)<.0001 and keys[name.replace('ground','carry')+': start']==start
            # Resolve forward in the authored torso plane, including the rotated side gaits.
            yaw = math.radians(DIRECTIONS[direction] * (.5 if direction in ('left','right') else .25))
            forward = np.array((-math.sin(yaw), math.cos(yaw), 0.))
            upper_angles, wrist_reach, elbow_angles = [], [], []
            for t in np.linspace(start,start+period,65):
                shoulder=np.eye(4)
                for bone in (*CHAIN[:-1],ARM[0]):
                    shoulder=shoulder@local_matrix(sample(arm[bone],t))
                upper,elbow,hand=[local_matrix(sample(arm[n],t)) for n in ARM[1:]]
                local_fore=elbow[:3,:3]@fore_axis
                assert abs(hinge@local_fore)<.005 and np.cross(hinge,upper_axis)@local_fore>0, (rig,name,'elbow')
                upper_world = shoulder @ upper
                elbow_world = upper_world @ elbow
                wrist = elbow_world @ hand
                upper_vector = elbow_world[:3,3] - upper_world[:3,3]
                upper_angles.append(math.degrees(math.atan2(forward @ upper_vector, -upper_vector[2])))
                wrist_reach.append(forward @ (wrist[:3,3] - upper_world[:3,3]))
                elbow_angles.append(math.degrees(math.acos(np.clip(upper_axis @ local_fore, -1., 1.))))
                knuckle = unit(sample(arm['Bip01 R Finger1'], t)[1])
                assert fore_axis @ hand[:3,:3] @ knuckle > math.cos(math.radians(23)), (rig,name,'folded wrist')
                delta = matrix_quaternion((hand[:3,:3] @ neutral_hand.T).ravel())
                roll = 2*math.atan2(abs(delta[1:] @ fore_axis), abs(delta[0]))
                assert math.degrees(roll) < .2, (rig,name,'twisted wrist')
                mount=local_matrix(sample(arm['Weapon Bone'],t))
                assert np.allclose(mount,original_grip,atol=1e-5), (rig,name,'grip moved')
                shaft=(wrist@mount)[:3,1]
                tilt=abs(math.degrees(math.asin(np.clip(shaft[2],-1.,1.))))
                max_tilt=max(max_tilt,tilt)
                assert tilt < 8 and (shoulder@upper)[2,3]-wrist[2,3]>28, (rig,name,'raised arm or weapon',tilt)
            # A moving torso can disguise a hand pinned to the hip. Measure the
            # upper arm and hand relative to their own shoulder over the entire loop.
            assert np.ptp(upper_angles) > (46 if mode=='run' else 30), (rig,name,'fixed shoulder')
            assert np.ptp(wrist_reach) > (20 if mode=='run' else 14), (rig,name,'fixed grip')
            assert np.ptp(elbow_angles) > (20 if mode=='run' else 12), (rig,name,'rigid elbow')
            assert abs(wrist_reach[-1]-wrist_reach[0]) < .02, (rig,name,'open carry loop')
            # Compare the same foot contacts on the actual source, independently of
            # the builder's time remapping. Head/twist and the grip may differ.
            original=tracks(donor)
            base,length,contacts=cycle(donor,group)
            for foot, phase in feet.items():
                for bone in ('Bip01 L Thigh','Bip01 R Calf','Bip01 L UpperArm','Bip01 L Hand'):
                    q=unit(sample(arm[bone],start+phase*period)[0])
                    q0=unit(sample(original[bone],base+contacts[foot]*length)[0])
                    assert abs(q@q0)>math.cos(math.radians(4)/2), (rig,name,foot,bone)
    assert not any('sound' in label.lower() for n,data in bank if n=='NiTextKeyExtraData' for _,label in data[2])
    print(f'PASS {rig}: planted stance, foot contacts, shoulder swing, wrist travel, grip and elbow. Maximum gait blade tilt {max_tilt:.1f} degrees.')


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    args=parser.parse_args()
    for rig in ('xbase_anim','xbase_anim_female','xbase_animkna'):
        check(args.meshes,rig)
