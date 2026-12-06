"""Bake the axe and mace grip into the existing third-person equipment timeline."""
import json

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_female_locomotion_pack import compose
from build_kimodo_run_animation import align
from build_ground_carry import ARM, BODIES, ROOT, append_frame, bank_for
from build_shield_transfer import SOURCES, smooth
from build_surface_swim import animation_keys, encode_sequence, local_matrix, sample, tracks
from one_handed_draw import ONE_HAND_SHEATH, SHEATH_BONES, blend_track, matrix_track


PELVIS = 'Bip01 Pelvis'
HAND = ARM[-1]
SOCKET = {'axe': 'Bip01 LongBladeOneHand', 'mace': 'Bip01 BluntOneHand'}
# Iron war axe: the wield socket is near the butt. Carry it high on the haft
# so the head rests against the belt. The hand slides to the wield grip on lift.
AXE_BELT_ON_HAFT = 22.
# The iron axe head meets the haft at +19.2. Leave space below the socket
# for the thumb and curled fingers, including during the belt handoff.
AXE_HAND_ON_HAFT = 15.


def shift_along_haft(frame, distance):
    result = frame.copy()
    result[:3, 3] -= distance * result[:3, 1]
    return result


def hip_mount(kind):
    # Pelvis X is up, Y is forward, -Z is the actor's right. Both reference
    # meshes point along local +Y from the hand to the head.
    if kind == 'axe':
        # The poll sits against the right side of the belt. The beard projects in front
        # of the hip, and the butt of the haft clears the outer thigh.
        head = np.array([1., -.08, .20])
        head /= np.linalg.norm(head)
        edge = np.array([0., .84, .54])
        edge -= head * np.dot(head, edge)
        edge /= np.linalg.norm(edge)
        anchor = [10., 4., -11.]
    else:
        tilt = np.deg2rad(22 if kind == 'club' else 9)
        head = np.array([-np.cos(tilt), -np.sin(tilt), 0])
        edge = np.array([-np.sin(tilt), np.cos(tilt), 0])
        if kind == 'mace':
            edge = -edge  # Match the flange facing in the armed pose.
        anchor = [13., -8., -14.] if kind == 'club' else [9., -1., -12.]

    frame = np.eye(4)
    frame[:3, :3] = np.column_stack((edge, head, np.cross(edge, head)))
    frame[:3, 3] = anchor
    return shift_along_haft(frame, AXE_BELT_ON_HAFT) if kind == 'axe' else frame


def reach_with_clavicle(pose, world, bones, target, weight):
    # Lower the shoulder only when the belt grip would straighten the elbow.
    # Rotate the clavicle by the minimum angle that leaves room for the bend.
    clavicle, upper, forearm, hand = ARM
    origin = world[clavicle][:3, 3]
    shoulder = world[upper][:3, 3] - origin
    reach = np.linalg.norm(pose[forearm][1]) + np.linalg.norm(pose[hand][1]) - .35
    direction = target - origin
    if np.linalg.norm(direction - shoulder) <= reach:
        return
    distance, length = np.linalg.norm(direction), np.linalg.norm(shoulder)
    direction = direction / distance
    cosine = np.clip((length**2 + distance**2 - reach**2) / (2 * length * distance), -1., 1.)
    side = shoulder - np.dot(shoulder, direction) * direction
    side /= np.linalg.norm(side)
    aimed = cosine * direction + np.sqrt(1. - cosine**2) * side
    rotation = align(shoulder, aimed) @ world[clavicle][:3, :3]
    local = local_matrix(pose[clavicle])
    local[:3, :3] = world[bones[clavicle]['parent']][:3, :3].T @ rotation
    pose[clavicle] = blend_track(pose[clavicle], matrix_track(local), weight)


def portion(channels, first, last):
    rows = {}
    for bone, track in channels.items():
        a,b = sample(track,first),sample(track,last)
        rows[bone] = [[(0.,a[i],()), *((t-first,v,e) for t,v,e in keys if first<t<last),
                       (last-first,b[i],())] for i,(_,keys) in enumerate(track)]
    return rows


def carry_mace(pose, bones, fk, mount, ready_mount, wield, lift, weight):
    # The reference clears the thigh backwards, then swings the head forwards.
    # Aim the shaft explicitly so the asymmetric flanges never spiral sideways
    # when the shortest quaternion path also includes a roll about the handle.
    sweep = smooth(lift, .18, 1.)
    frame = local_matrix(blend_track(matrix_track(mount), ready_mount, sweep))
    head = (1.-sweep)*mount[:3,1] + sweep*local_matrix(ready_mount)[:3,1]
    frame[:3,:3] = align(frame[:3,1], head) @ frame[:3,:3]
    frame[:3,3] += np.sin(np.pi*lift)*np.array([2.,-8.,-5.])

    world = fk({n:v[:2] for n,v in pose.items()})
    target = world[PELVIS] @ frame
    pole = world[ARM[1]][:3,3] + world[PELVIS][:3,:3] @ np.array([-6.,-19.,-9.])
    # Solve up to the middle of the closed palm. The elbow hinge and the
    # existing relaxed-to-ready wrist rotation carry the grip together.
    virtual = {n:list(v[:2]) for n,v in pose.items()}
    virtual[HAND][1] = pose[HAND][1] + local_matrix(pose[HAND])[:3,:3] @ wield[:3,3]
    solved, _ = fit_pose_targets(virtual, bones, fk, {HAND:target[:3,3]}, poles={HAND:pole}, anatomical=True)
    for n in ARM[1:3]:
        pose[n] = blend_track(pose[n], [*solved[n], (1.,)], weight)
    hand = fk({n:v[:2] for n,v in pose.items()})[HAND]
    # Pivot the head about the grasp while settling into the normal wield pose.
    # The translation in the hand is fixed for the entire transfer.
    carried = wield.copy()
    carried[:3,:3] = hand[:3,:3].T @ target[:3,:3]
    return blend_track(matrix_track(wield), matrix_track(carried), 1. if lift > 0 else weight)


def regrip(channels, keys, group, kind, bones, fk, grip_fraction):
    first,last = [keys[group+': '+mark] for mark in ('start','stop')]
    duration = last-first
    draw = 'draw' in group
    shield = group.endswith('shield')
    dest = group.removesuffix('shield')+kind+('shield' if shield else '')
    labels = [(t-first,k.replace(group+':',dest+':')) for k,t in keys.items() if k.startswith(group+':')]
    rows = portion(channels, first,last)
    mount = hip_mount(kind)
    for socket in SHEATH_BONES:
        rows.pop(socket,None)
    modified = {}
    mount_track = matrix_track(mount)
    def stamp(phase):
        return first+duration*(phase if draw else 1-phase)
    finish = abs(keys[group+': blade end']-stamp(0))/duration if shield else 1.
    contact = abs(keys[group+': grip phase']-stamp(0))/duration if shield else grip_fraction
    rest = {n:sample(channels[n],stamp(0)) for n in ARM}
    ready = {n:sample(channels[n],stamp(finish)) for n in ARM}
    wield = local_matrix(sample(channels['Weapon Bone'],stamp(finish)))
    left = [n for n in channels if n.startswith('Bip01 L ') and any(part in n for part in ('Clavicle','UpperArm','Forearm','Hand','Finger'))]
    # The source sword crosses the body to the opposite hip. For right-hip weapons,
    # move directly between the relaxed and armed torso orientations, letting
    # the wrist lead into contact. Spine also parents the legs, so compensate
    # above it in Spine1 and preserve the original footwork.
    chest = 'Bip01 Spine1'
    upper = [n for n in ('Bip01 Spine2', 'Bip01 Neck', 'Bip01 Head') if n in channels]
    endpoints = [{n:sample(channels[n],stamp(p)) for n in channels if n in bones or n in upper}
                     for p in (0.,finish)]
    chest_frames = [matrix_track(fk({n:v[:2] for n,v in end.items()})[chest]) for end in endpoints]
    if kind == 'mace':
        final = fk({n:v[:2] for n,v in endpoints[1].items()})
        ready_mount = matrix_track(np.linalg.inv(final[PELVIS]) @ final[HAND] @ wield)
    phases = sorted(set(np.linspace(0,1,73)) | {contact,finish},reverse=not draw)
    for phase in phases:
        t = stamp(phase)
        pose = {n:sample(channels[n],t) for n in bones if n in channels}
        u = smooth(phase,0.,finish)
        if phase < finish:
            turn = smooth(phase, .8*contact, finish)
            spine = fk({n:v[:2] for n,v in pose.items()})[bones[chest]['parent']]
            facing = local_matrix(blend_track(*chest_frames, turn))
            pose[chest][0] = matrix_track(np.linalg.inv(spine) @ facing)[0]
            for n in upper:
                pose[n] = blend_track(endpoints[0][n], endpoints[1][n], turn)
        for n in ARM:
            pose[n] = blend_track(rest[n],ready[n],u) if phase<finish else sample(channels[n],t)
        if not shield:
            for n in left:
                pose[n] = blend_track(sample(channels[n],stamp(0)),sample(channels[n],stamp(1)),u)
        contact_weight = smooth(phase,0.,contact)*(1-smooth(phase,contact+.07,finish))
        lift = smooth(phase,contact,finish)
        grip_frame = wield
        if kind == 'axe':
            # Pivot about the grasp on the haft so the knuckles can slope down
            # from the wrist while the belt and hand sockets still coincide.
            belt_weight = 1. - lift
            grip_frame = wield.copy()
            # The leftward crouch stow brings the right shoulder forward across
            # the hip, so the wrist must start higher around the same grasp.
            tilt = 45. if group.startswith('rqcrouchsheathleft') else 24.
            grip_frame[:3,:3] = wield[:3,:3] @ Rotation.from_euler('z', tilt*belt_weight, degrees=True).as_matrix()
            grip_frame = shift_along_haft(grip_frame, AXE_HAND_ON_HAFT*belt_weight)
        grip = matrix_track(grip_frame)
        if kind == 'mace' and contact_weight > 0:
            grip = carry_mace(pose, bones, fk, mount, ready_mount, wield, lift, contact_weight)
        elif contact_weight > 0:
            world = fk({n:v[:2] for n,v in pose.items()})
            lifted = mount.copy()
            lifted[:3,3] += lift*np.array([17.,12.,-10.])
            wrist = world[PELVIS] @ lifted @ np.linalg.inv(local_matrix(grip))
            reach_with_clavicle(pose, world, bones, wrist[:3,3], contact_weight)
            world = fk({n:v[:2] for n,v in pose.items()})
            pole = world[ARM[1]][:3,3] + world[PELVIS][:3,:3] @ np.array([-6.,-26.,-8.])
            solved,_ = fit_pose_targets({n:v[:2] for n,v in pose.items()},bones,fk,
                                        {HAND:wrist[:3,3]},poles={HAND:pole},anatomical=True)
            fixed = fk(solved)
            solved[HAND][0] = matrix_track(np.linalg.inv(fixed[ARM[2]]) @ wrist)[0]
            for n in ARM[1:]:
                pose[n] = blend_track(pose[n],[*solved[n],(1.,)],contact_weight)
            if phase==contact:
                gap = np.linalg.norm(fixed[HAND][:3,3]-wrist[:3,3])
                assert gap<.02, (group,kind,'grip out of reach',gap)
        out = {n:pose[n] for n in ARM}
        for n in [chest, *upper]:
            out[n] = pose[n] if phase < finish else sample(channels[n], t)
        if not shield: out.update({n:pose[n] for n in left})
        out.update({'Weapon Bone':grip, SOCKET[kind]:mount_track})
        append_frame(modified,t-first,out)
    rows.update(modified)
    if shield:
        rest_group = group+'rest'
        a,b = (keys[rest_group+': '+mark] for mark in ('start','stop'))
        for name,track in rows.items():
            value = mount_track if name==SOCKET[kind] else sample(channels[name],b)
            for i,ch in enumerate(track):
                ch.extend(((a-first,value[i],()),(b-first,value[i],())))
        labels.extend([(a-first,dest+'rest: start'),(b-first,dest+'rest: stop')])
    return encode_sequence(rows,sorted(labels))


def build(rig, body):
    folder = ROOT/'Animations'/rig
    bones = json.loads((ROOT/'docs/assets'/body).read_text())['bones']
    # The inverse kinematics solve needs only the right arm and its ancestors.
    chain = {}
    n = HAND
    while n:
        chain[n]=bones[n]
        n=bones[n]['parent']
    fk = rig_fk(chain)
    shield = bank_for(folder/'requiem_shield_transfer.kf')
    shield_keys,shield_tracks = animation_keys(shield),tracks(shield)
    transfers = {(kind,shield):[] for kind in SOCKET for shield in (False,True)}
    for file,groups in SOURCES.items():
        bank = bank_for(folder/(file+'.kf'))
        keys,ch = animation_keys(bank),tracks(bank)
        for group in groups:
            if group=='rqcrouchdraw': continue  # Blunt/axe use the armed kneeling grip.
            for with_shield in (False,True):
                src = group+('shield' if with_shield else '')
                skey = group+'shield: '
                first,last = (shield_keys[skey+k] for k in ('start','stop'))
                grip = (shield_keys[skey+'grip phase']-first)/(last-first)
                if 'sheath' in group: grip=1-grip
                for kind in SOCKET:
                    transfers[kind,with_shield].append(regrip(shield_tracks if with_shield else ch,shield_keys if with_shield else keys,
                                        src,kind,chain,fk,grip))
    banks = {'requiem_hip_'+kind+('_shield' if shield else '')+'_transfer':compose(parts,.1)
             for (kind,shield),parts in transfers.items()}
    # Pose both shared sockets atomically when the equipped item changes.
    clips = []
    for selected in ('axe', 'mace', 'reset'):
        pose = {bone: matrix_track(hip_mount(kind) if kind == selected else ONE_HAND_SHEATH)
                for kind, bone in SOCKET.items()}
        rows = {}
        for t in (0., .04):
            append_frame(rows, t, pose)
        group = 'rqhip' + selected
        clips.append(encode_sequence(rows, [(0., group + ': start'), (.04, group + ': stop')]))
    banks['requiem_hip_mounts'] = compose(clips, .1)
    for name,data in banks.items():
        (folder/(name+'.kf')).write_bytes(data)
        (folder/(name+'.yaml')).write_bytes((folder/'requiem_sword_draw.yaml').read_bytes())
    print(rig,flush=True)


if __name__=='__main__':
    for rig,body in BODIES.items(): build(rig,body)
