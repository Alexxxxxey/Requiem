"""Fit a one-hand carry to the installed sheathed Sneak bank, including the dress stride."""
import argparse
from bisect import bisect_left, bisect_right
from operator import itemgetter
from pathlib import Path

import numpy as np

from build_crouch_walk import gait_blending_rules
from build_female_locomotion_pack import compose
from build_ground_carry import ARM, CHAIN, ROOT, bank_for
from build_kimodo_run_animation import straight_wrist
from build_offhand_throw_animation import animation_keys, boundary_value, tracks
from build_swim_thrust import axis_rotation
from build_surface_swim import direction_frame, encode_sequence, local_matrix, matrix_quaternion, sample, unit

FOLDER = ROOT/'Animations/xbase_anim'
GAITS = ['idle','turnleft','turnright'] + [
    speed+direction for speed in ('','run') for direction in ('forward','back','left','right')]


def crop(track, start, stop):
    result = []
    for mode, keys in track:
        if not keys:
            result.append([])
            continue
        if mode != 1:
            raise ValueError('Expected linear exported Sneak tracks')
        lo = bisect_left(keys, start, key=itemgetter(0))
        hi = bisect_right(keys, stop, key=itemgetter(0))
        window = (mode, keys[max(0,lo-1):hi+1])
        result.append([(0., boundary_value(window,start,None), ())]
                      + [(t-start,v,()) for t,v,_ in keys[lo:hi] if start<t<stop]
                      + [(stop-start, boundary_value(window,stop,None), ())])
    return result


def fit_grip(pose, socket, knuckles):
    # With a straight wrist the angle between blade and forearm is fixed.
    # Of the two level bearings choose the outside of the right arm, including
    # at a jump reversal. This keeps the blade on one side of the body.
    forearm = np.eye(3)
    for bone in (*CHAIN[:-1], *ARM[:3]):
        forearm = forearm @ local_matrix(pose[bone])[:3,:3]
    shaft = unit(pose[ARM[3]][1])
    hand = straight_wrist(local_matrix(pose[ARM[3]])[:3,:3],shaft,knuckles)
    blade = hand @ socket
    axis = forearm @ shaft
    z = np.sin(np.radians(5))
    radius = np.sqrt(1-z*z)
    horizontal = np.linalg.norm(axis[:2])
    if horizontal < 1e-6:
        bearing = unit((forearm @ blade)[:2])
    else:
        along = np.clip((shaft@blade-axis[2]*z)/(horizontal*radius),-1.,1.)
        forward = axis[:2]/horizontal
        outward = np.array((forward[1],-forward[0]))
        bearing = along*forward + np.sqrt(1-along*along)*outward
    target = np.r_[radius*bearing,z]
    fitted = direction_frame(axis,target) @ direction_frame(shaft,blade).T
    elbow = local_matrix(pose[ARM[2]])[:3,:3] @ forearm.T @ fitted
    return matrix_quaternion(elbow.ravel()), matrix_quaternion(hand.ravel())


def crouched_sword_arm(ready):
    """Use the low guard's elbow hinge and straight grip beside the bent knee."""
    shoulder = np.eye(3)
    for bone in (*CHAIN[:-1],*ARM[:2]):
        shoulder = shoulder @ local_matrix(ready[bone])[:3,:3]
    elbow = local_matrix(ready[ARM[2]])[:3,:3]
    wrist = local_matrix(ready[ARM[3]])[:3,:3]
    blade = shoulder @ elbow @ wrist @ local_matrix(ready['Weapon Bone'])[:3,1]
    yaw = np.arctan2(blade[0],blade[1])-np.radians(9)
    facing = axis_rotation(np.array((0.,0.,1.)),yaw)
    guard, blade = facing @ shoulder, facing @ blade

    def fit(pose,name):
        parent = np.eye(4)
        for bone in (*CHAIN[:-1],ARM[0]):
            parent = parent @ local_matrix(pose[bone])
        shoulder = parent @ local_matrix(pose[ARM[1]])
        parent = parent[:3,:3]
        donor_arm = parent @ local_matrix(pose[ARM[1]])[:3,:3] @ unit(pose[ARM[2]][1])
        # A small pitch follows the original arm swing through each footfall.
        # As the hips rise to stride height, clear the advancing thigh. The
        # leftward run crosses the right knee furthest under the sword hand.
        rise = np.clip((shoulder[2,3]-61.)/18.,0.,1.)
        lift = (22. if name=='requiemcrouchrunleft' else 13.)*rise
        swing = axis_rotation(np.array((1.,0.,0.)),np.radians(lift+5*donor_arm[1]))
        open_arm = axis_rotation(blade,np.radians(-14.-8.*rise))
        return [matrix_quaternion((parent.T @ swing @ open_arm @ guard).ravel()),ready[ARM[2]][0],ready[ARM[3]][0]]
    return fit


def armed_clip(bank, name, grip, arm_fit=None, suffix='armed'):
    times = animation_keys(bank)
    start, end = (times[name+': '+key] for key in ('start','stop'))
    rows = {bone:crop(track,start,end) for bone,track in tracks(bank).items()}
    keys = []
    for kind, block in bank:
        if kind != 'NiTextKeyExtraData':
            continue
        for t, lines in block[2]:
            if start <= t <= end:
                for line in lines.lower().splitlines():
                    if line.startswith(name+':'):
                        keys.append((t-start,line.replace(name+':',name+suffix+':',1)))
                    elif line.startswith(('soundgen:', 'sound:')):
                        keys.append((t-start,line))
    # Preserve every authored position, every support-foot cue and the free arm.
    source = {n:[(1,channel) for channel in rows[n]] for n in (*CHAIN[:-1], *ARM)}
    knuckles = np.mean([grip['Bip01 R Finger'+i][1] for i in ('1','2')],axis=0)
    socket = local_matrix(grip['Weapon Bone'])[:3,1]
    count = max(2,round((end-start)*120)+1)
    fitted_bones = ARM[1:] if arm_fit else ARM[2:]
    for n in fitted_bones:
        rows[n][0] = []
    stamps = set(np.linspace(0.,end-start,count))
    # Include donor knots: the short native entrance can turn the wrist between
    # otherwise adjacent 60 Hz samples.
    stamps.update(t for track in source.values() for _,channel in track for t,_,_ in channel)
    for t in sorted(stamps):
        pose = {n:sample(track,t) for n,track in source.items()}
        rotations = arm_fit(pose,name) if arm_fit else fit_grip(pose,socket,knuckles)
        for n,q in zip(fitted_bones,rotations):
            rows[n][0].append((t,q,()))
    for n,values in grip.items():
        rows[n] = [[(t,v,()) for t in (0.,end-start)] for v in values]
    return encode_sequence(rows,sorted(keys))


def build(meshes):
    stock = bank_for(meshes/'xbase_anim.kf')
    t = animation_keys(stock)['idle1h: start']
    grip = {n:sample(track,t) for n,track in tracks(stock).items()
            if n.startswith('Bip01 R Finger') or n=='Weapon Bone'}
    bank = bank_for(FOLDER/'zz_requiem_crouch_walk.kf')
    dress = bank_for(FOLDER/'requiemcrouchforwarddress.kf')
    groups = [(bank,'requiemcrouch'+suffix) for suffix in GAITS]+[(dress,'requiemcrouchforwarddress')]
    carry = bank_for(FOLDER/'requiem_ground_carry.kf')
    idle = animation_keys(carry)['requiemgroundidle: start']
    sword_arm = crouched_sword_arm({n:sample(c,idle) for n,c in tracks(carry).items()})
    for suffix,fit in (('armed',None),('sword',sword_arm)):
        yield FOLDER/('requiem_crouch_'+suffix+'.kf'), compose([armed_clip(b,n,grip,fit,suffix) for b,n in groups],.1)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    for target,data in build(args.meshes):
        for path,content in ((target,data),(target.with_suffix('.yaml'),gait_blending_rules().encode())):
            if args.check:
                assert content==path.read_bytes(),path
            else:
                path.write_bytes(content)
        print(target.name,len(data))
