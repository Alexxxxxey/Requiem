"""Fit a one-hand carry to the installed sheathed Sneak bank, including the dress stride."""
import argparse
from bisect import bisect_left, bisect_right
from operator import itemgetter
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_crouch_walk import gait_blending_rules
from build_female_locomotion_pack import compose
from build_ground_carry import ARM, CHAIN, ROOT, Z, bank_for
from build_offhand_throw_animation import animation_keys, boundary_value, tracks
from build_surface_swim import encode_sequence, local_matrix, matrix_quaternion, sample, unit
from build_swim_thrust import axis_rotation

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


def fit_grip(pose, socket, heading=None):
    # Level a long weapon without changing the authored elbow or wrist path.
    forearm = np.eye(3)
    for bone in (*CHAIN[:-1], *ARM[:3]):
        forearm = forearm @ local_matrix(pose[bone])[:3,:3]
    hand = local_matrix(pose[ARM[3]])[:3,:3]
    axis = unit(forearm @ hand @ socket)
    pitch = np.arcsin(np.clip(axis[2],-1.,1.))
    tilt = np.radians(8)*np.tanh(pitch/np.radians(8))
    correction = axis_rotation(unit(np.cross(axis, (0.,0.,1.))),tilt-pitch)
    if heading is not None:
        direction = heading(pose,axis)
        yaw = np.arctan2(axis[0]*direction[1]-axis[1]*direction[0],axis[:2]@direction)
        correction = axis_rotation(Z,yaw) @ correction
    local = forearm.T @ correction @ forearm
    # Apply the twist component at the forearm. The wrist supplies the bend.
    shaft = unit(pose[ARM[3]][1])
    q = Rotation.from_matrix(local).as_quat()
    twist = Rotation.from_quat(np.r_[shaft*(shaft@q[:3]),q[3]]).as_matrix()
    elbow = local_matrix(pose[ARM[2]])[:3,:3] @ twist
    wrist = twist.T @ local @ hand
    return matrix_quaternion(elbow.ravel()), matrix_quaternion(wrist.ravel())


def armed_clip(bank, name, grip, heading=None):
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
                        keys.append((t-start,line.replace(name+':',name+'armed:',1)))
                    elif line.startswith(('soundgen:', 'sound:')):
                        keys.append((t-start,line))
    # Preserve every authored position, every support-foot cue and the free arm.
    source = {n:[(1,channel) for channel in rows[n]] for n in (*CHAIN[:-1], *ARM)}
    socket = local_matrix(grip['Weapon Bone'])[:3,1]
    count = max(2,round((end-start)*60)+1)
    for n in ARM[2:]:
        rows[n][0] = []
    stamps = set(np.linspace(0.,end-start,count))
    # Include donor knots: the short native entrance can turn the wrist between
    # otherwise adjacent 60 Hz samples.
    stamps.update(t for track in source.values() for _,channel in track for t,_,_ in channel)
    for t in sorted(stamps):
        pose = {n:sample(track,t) for n,track in source.items()}
        for n,q in zip(ARM[2:],fit_grip(pose,socket,heading)):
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
    clips = [armed_clip(bank,'requiemcrouch'+suffix,grip) for suffix in GAITS]
    dress = bank_for(FOLDER/'requiemcrouchforwarddress.kf')
    clips.append(armed_clip(dress,'requiemcrouchforwarddress',grip))
    return compose(clips,.1)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    data=build(args.meshes)
    target=FOLDER/'requiem_crouch_armed.kf'
    for path,content in ((target,data),(target.with_suffix('.yaml'),gait_blending_rules().encode())):
        if args.check:
            assert content==path.read_bytes(),path
        else:
            path.write_bytes(content)
    print(target.name,len(data))
