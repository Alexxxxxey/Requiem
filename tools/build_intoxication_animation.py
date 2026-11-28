"""Build third-person intoxication banks from the reviewed, hash-pinned native KFs."""
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from build_bed_animation import encode_sequence
from build_female_locomotion_pack import compose
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks

ROOT = Path(__file__).resolve().parents[1]
STUDY = ROOT / 'docs/assets/intoxication_motion_trial_20261128'
RIGS = ROOT / 'docs/assets/sleep_motion_20261120/rigs'
PELVIS = 'Bip01 Pelvis'
BASE = 'Bip01'
REFLECT = np.diag([-1., 1., 1.])


def load_rig(name):
    bones = json.loads((RIGS / (name+'.json')).read_text())['bones']
    return {n: np.array(b['world']) for n, b in bones.items()}, {n: b['parent'] for n,b in bones.items()}


def other(n):
    if ' L ' in n:
        return n.replace(' L ', ' R ')
    return n.replace(' R ', ' L ')


def walking_offset_at_step_exit():
    data = (STUDY / 'clips/drunk_walk.kf').read_bytes()
    channels = tracks(read_kf(data))
    rotation = boundary_value(channels[BASE][0], 5/30, None)
    position = boundary_value(channels[PELVIS][1], 5/30, None)
    return Rotation.from_quat(np.roll(rotation, -1)).apply(position)[:2]


def bake(data, name, skeleton, mirrored, arm_reference=None):
    parsed = read_kf(data)
    channels = tracks(parsed)
    keys = next(value[2] for kind, value in parsed if kind == 'NiTextKeyExtraData')
    old_group = next(k.split(':')[0] for k in animation_keys(parsed) if k.endswith(': start'))
    group = old_group + ('mirror' if mirrored else '')
    src, parents = load_rig('xbase_anim')
    dst, target_parents = load_rig(skeleton)
    times = np.array([key[0] for key in channels[PELVIS][0][1]])
    root_ch = channels[BASE]
    # Preserve dense sub-frame grounding samples from the walk/idle bank.
    times = np.unique(np.r_[times, [k[0] for k in root_ch[1][1]]])
    phase = times / times[-1]
    source_world = {}
    def source(n):
        if n in source_world:
            return source_world[n]
        par = parents[n]
        rest = np.linalg.solve(src[par], src[n]) if par else src[n]
        local = np.tile(rest,(len(times),1,1))
        if n in channels:
            rot, pos, _ = channels[n]
            if rot[1]:
                q = np.array([boundary_value(rot, t, None) for t in times])
                local[:,:3,:3] = Rotation.from_quat(q[:,[1,2,3,0]]).as_matrix()
            if pos[1]:
                local[:,:3,3] = [boundary_value(pos,t,None) for t in times]
        source_world[n] = source(par) @ local if par else local
        return source_world[n]

    hips = source(PELVIS)[:,:3,3].copy()
    turn = 'turn' in name or 'arc' in name
    traveling = turn and name != 'drunk_turn'
    travel = source(BASE)[:,:3,3].copy()
    yaw = np.tile(np.eye(3),(len(times),1,1))
    if name == 'first_step':
        # Keep Kimodo's planted-foot correction and match the pelvis relative
        # to the engine carrier at the exact exit frame of the captured gait.
        offset = hips[-1, :2] - walking_offset_at_step_exit()
        travel[:, :2] = phase[:, None] * offset
    if turn:
        # The engine has already rotated the actor. Keep the captured local
        # weight shifts and footwork, stripping the authored trajectory once.
        planar = hips[:,:2].copy()
        smooth = gaussian_filter1d(planar, max(1, len(times)*.09), axis=0, mode='nearest')
        residual = planar - smooth
        residual -= np.linspace(residual[0], residual[-1], len(times))
        distance = np.linalg.norm(planar[-1]-planar[0]) if traveling else 0
        travel[:,0] = 0
        travel[:,1] = (-1 if 'back' in name else 1)*distance*phase
        hips[:,:2] = residual + travel[:,:2] + src[PELVIS][:2,3]
        forward = (source(PELVIS)[:, :3, :3] @ np.linalg.inv(src[PELVIS][:3, :3]))[:, :, 1]
        heading = np.unwrap(np.arctan2(-forward[:, 0], forward[:, 1]))
        yaw = Rotation.from_euler('z', -(heading[-1] - heading[0]) * phase[:, None]).as_matrix()
    posed = {}
    rows = {}
    def target(n):
        if n in posed:
            return posed[n]
        counterpart = other(n) if mirrored else n
        par = target_parents[n]
        rotation = source(counterpart)[:,:3,:3] @ np.linalg.inv(src[counterpart][:3,:3])
        if n != BASE:
            rotation = yaw @ rotation
        if mirrored:
            rotation = REFLECT @ rotation @ REFLECT
        rotation = rotation @ dst[n][:3,:3]
        if n == BASE:
            # Preserve the source carrier; beast bind root is elevated in its NIF.
            rotation = source(BASE)[:,:3,:3]
            pos = travel.copy()
        elif n == PELVIS:
            pos = hips.copy()
            if mirrored:
                pos[:,0] *= -1
            pos[:,2] += dst[n][2,3] - src[n][2,3]
        else:
            # Preserve animated local translation relative to the recipient bind.
            pw, pp = target(par)
            source_parent = parents[counterpart]
            pr = source(source_parent)[:,:3,:3]
            rel = source(counterpart)[:,:3,3] - source(source_parent)[:,:3,3]
            delta = np.einsum('tji,tj->ti',pr,rel) @ src[source_parent][:3,:3].T
            delta -= src[counterpart][:3,3] - src[source_parent][:3,3]
            if mirrored:
                delta = delta @ REFLECT
            rest = dst[n][:3,3] - dst[par][:3,3]
            pos = pp + np.einsum('tij,tj->ti',pw,(delta+rest) @ np.linalg.inv(dst[par][:3,:3]).T)
        posed[n] = rotation, pos
        return posed[n]
    available = [n for n in channels if n in dst and (not mirrored or other(n) in channels)]
    # Both rigs share arm joint axes and local segment lengths. The beast
    # reference is a posed idle. Adding that pose to a captured arm folds
    # the wrist across the chest. Use the finished (possibly mirrored)
    # local arm tracks under the beast's own animated neck.
    shared_arms = {n for n in available if arm_reference is not None
                   and n.split()[-1].startswith(('Clavicle', 'UpperArm', 'Forearm', 'Hand', 'Finger'))}
    for n in available:
        if n not in shared_arms:
            target(n)
    # Preserve the human clip's lowest toe height on the digitigrade rig.
    if skeleton != 'xbase_anim':
        toes = ['Bip01 L Toe0', 'Bip01 R Toe0']
        human_height = np.min([source(n)[:, 2, 3] for n in toes], axis=0)
        beast_height = np.min([target(n)[1][:, 2] for n in toes], axis=0)
        correction = human_height - beast_height
        for n, (_, pos) in posed.items():
            if n != BASE:
                pos[:,2] += correction
    for n in available:
        if n in shared_arms:
            rows[n] = [samples for _, samples in arm_reference[n]]
            continue
        rot, pos = posed[n]
        if target_parents[n]:
            pr, pp = target(target_parents[n])
            rot = pr.transpose(0,2,1) @ rot
            pos = np.einsum('tji,tj->ti',pr,pos-pp)
        q = Rotation.from_matrix(rot).as_quat()[:,[3,0,1,2]]
        for i in range(1,len(q)):
            if q[i]@q[i-1] < 0:
                q[i] *= -1
        rows[n] = [[(float(t), tuple(v), ()) for t,v in zip(times,values)] for values in (q,pos)] + [[]]
    return encode_sequence(rows,[(t,k.replace(old_group+':',group+':')) for t,k in keys])


def main():
    manifest = json.loads((STUDY/'clips.json').read_text())
    banks = {'xbase_anim': [], 'xbase_animkna': []}
    for row in manifest:
        path = STUDY/'clips'/row['kf']
        data = path.read_bytes()
        assert hashlib.sha256(data).hexdigest() == row['sha256']
        turn = 'turn' in path.stem or 'arc' in path.stem
        for mirrored in ((False, True) if turn else (False,)):
            human = bake(data, path.stem, 'xbase_anim', mirrored) if turn or path.stem == 'first_step' else data
            banks['xbase_anim'].append(human)
            banks['xbase_animkna'].append(bake(data, path.stem, 'xbase_animkna', mirrored, tracks(read_kf(human))))
    for rig, assets in banks.items():
        output = ROOT/'Animations'/rig/'requiem_intoxication.kf'
        output.write_bytes(compose(assets,.125))
        keys = animation_keys(read_kf(output.read_bytes()))
        assert len([k for k in keys if k.endswith(': start')]) == 19
        print(rig, output.stat().st_size, 'bytes, 19 groups')


if __name__ == '__main__':
    main()
