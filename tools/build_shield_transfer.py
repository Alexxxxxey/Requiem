"""Fit shield transfers to the shipped hip draw and the equipped shield stance.

Usage: python tools/build_shield_transfer.py WEAPON_SHEATHING_DATA_FILES
The skeleton is only read to locate its two attachment frames.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_female_locomotion_pack import compose
from build_ground_carry import BODIES, ROOT, append_frame, bank_for
from build_surface_swim import animation_keys, encode_sequence, local_matrix, sample, tracks
from one_handed_draw import blend_track, build_draw_belt, matrix_track
from test_guard_skin_contact import read_mesh

BACK, HELD = 'Bip01 AttachShield', 'Shield Bone'
CHEST, HAND = 'Bip01 Spine2', 'Bip01 L Hand'
SOURCES = {
    'requiem_sword_draw': ['requiemsworddraw'],
    'requiem_sword_sheath': ['requiemswordsheath'],
    'requiem_crouch_draw': ['rqcrouchdraw','rqcrouchdrawarmed'],
    'requiem_crouch_sheath': ['rqcrouchsheath','rqcrouchsheathright','rqcrouchsheathleft'],
}


def smooth(value, start, end):
    u = np.clip((value-start)/(end-start), 0., 1.)
    return u*u*(3.-2.*u)


def attachment_frames(path):
    nodes, parents, *_ = read_mesh(path)
    result = {}
    for i, (name, transform) in nodes.items():
        if name in (BACK, HELD):
            assert nodes[parents[i]][0] == {BACK: CHEST, HELD: HAND}[name]
            m = np.eye(4)
            m[:3, 3] = transform[:3]
            m[:3, :3] = np.reshape(transform[3:12], (3, 3))
            result[name] = m
    return result


def group_pose(folder, file, group):
    bank = bank_for(folder/(file+'.kf'))
    start = animation_keys(bank)[group+': start']
    return {n:sample(c, start) for n,c in tracks(bank).items()}


def plant_standing_feet(pose, phase, endpoints, bones, fk):
    # Step onto the shield-side foot, then set the sword-side foot behind it.
    # Both soles follow the same contacts in reverse on the return to idle.
    first, last = endpoints
    targets, rotations, poles = {}, {}, {}
    world = fk({n:v[:2] for n,v in pose.items()})
    lower_by = 0.
    for side, window in [('L',(.02,.51)), ('R',(.52,.98))]:
        thigh,calf,foot = ['Bip01 '+side+' '+part for part in ('Thigh','Calf','Foot')]
        u = smooth(phase,*window)
        step = local_matrix(blend_track(matrix_track(first[foot]),matrix_track(last[foot]),u))
        target = step[:3,3].copy()
        target[2] += 3.*np.sin(np.pi*u)**2
        targets[foot], rotations[foot] = target, step[:3,:3]
        hip = world[thigh][:3,3]
        reach = sum(np.linalg.norm(pose[n][1]) for n in (calf,foot))-.02
        horizontal = np.linalg.norm((hip-target)[:2])
        lower_by = max(lower_by,hip[2]-target[2]-np.sqrt(max(0.,reach**2-horizontal**2)))
        directions = []
        for reference in endpoints:
            h,k,f = [reference[n][:3,3] for n in (thigh,calf,foot)]
            axis = (f-h)/np.linalg.norm(f-h)
            knee = k-h-axis*((k-h)@axis)
            directions.append(knee/np.linalg.norm(knee))
        poles[foot] = hip + (1.-u)*directions[0] + u*directions[1]
    pose['Bip01'][1] = np.asarray(pose['Bip01'][1])-np.array([0.,0.,lower_by])
    for pole in poles.values():
        pole[2] -= lower_by
    solved,_ = fit_pose_targets({n:v[:2] for n,v in pose.items()},bones,fk,targets,poles=poles)
    fixed = fk(solved)
    for foot in targets:
        calf = bones[foot]['parent']
        for n in (bones[calf]['parent'],calf):
            pose[n][0] = solved[n][0]
        rotation = np.eye(4)
        rotation[:3,:3] = fixed[calf][:3,:3].T @ rotations[foot]
        pose[foot][0] = matrix_track(rotation)[0]


# Draw the blade first, keeping the native hilt handoff; reverse for stow.
SWORD_END = .70
SHIELD_START = .73


def sword_phase(phase, grip):
    return float(np.interp(phase, (0., grip, SWORD_END), (0., grip, 1.)))


def build_clip(bank, group, ready, bones, fk, mounts, grip):
    keys, channels = animation_keys(bank), tracks(bank)
    first, last = (keys[group+': '+mark] for mark in ('start','stop'))
    drawing = 'draw' in group
    dest = group+'shield'
    labels = [(t-first, k.replace(group+':', dest+':')) for k,t in keys.items() if k.startswith(group+':')]
    relaxed = {n:sample(c,first if drawing else last)[:2] for n,c in channels.items()}
    endpoints = fk(relaxed),fk({n:v[:2] for n,v in ready.items()})
    rows = {}
    duration = last-first
    for name,value in [('grip phase',grip),('blade end',SWORD_END)]:
        labels.append((duration*(value if drawing else 1.-value), dest+': '+name))
    stamps = set(np.linspace(0.,1.,round(duration*480)+1)) | {SWORD_END,SHIELD_START,grip}
    source_times = {t for c in channels.values() for _,keys in c for t,_,_ in keys if first<=t<=last}
    for t in source_times:
        weapon = (t-first)/duration if drawing else (last-t)/duration
        stamps.add(float(np.interp(weapon,(0.,grip,1.),(0.,grip,SWORD_END))))
    # Sample the shorter shield-only segment densely enough for both sockets
    # to agree even when the renderer interpolates between authored frames.
    stamps.update(np.linspace(SHIELD_START,1.,151))
    for phase in sorted(stamps,reverse=not drawing):
        weapon = sword_phase(phase,grip)
        shield = max(0.,(phase-SHIELD_START)/(1.-SHIELD_START))
        t = first + duration*(weapon if drawing else 1.-weapon)
        pose = {n:sample(c,t) for n,c in channels.items()}
        for n in ready.keys() & pose.keys():
            left_arm = n.startswith('Bip01 L ') and any(part in n for part in
                ('Clavicle','UpperArm','Forearm','Hand','Finger'))
            amount = smooth(shield, .02, .44) if left_arm else smooth(weapon,.72,1.)
            pose[n] = blend_track(pose[n],ready[n],amount)

        if 'crouch' not in group and 0. < weapon < 1.:
            plant_standing_feet(pose,weapon,endpoints,bones,fk)
        base_pose = {n:v[:2] for n,v in pose.items()}
        world = fk(base_pose)
        back = world[CHEST] @ mounts[BACK]
        # Back mount X points right, Y up, Z behind the actor. Swing around
        # the ribs and leave room below the front rim for the sword hand.
        travel = smooth(shield,.14,.44)
        side = back.copy()
        side[:3,3] += back[:3,:3] @ np.array((-29.,-4.,-10.))
        side[:3,:3] = back[:3,:3] @ Rotation.from_euler('y',-105,degrees=True).as_matrix()
        plate = local_matrix(blend_track(matrix_track(back),matrix_track(side),travel))
        plate[:3,3] += back[:3,2]*(5.*np.sin(np.pi*travel))
        carry = world[HAND] @ mounts[HELD]
        settle = smooth(shield,.49,.90)
        plate = local_matrix(blend_track(matrix_track(plate),matrix_track(carry),settle))

        # Reach for the exposed lower left rim, then slide the palm inside.
        rim = plate[:3,:3] @ np.array((-13.,-9.,2.))
        wrist = plate @ np.linalg.inv(mounts[HELD])
        wrist[:3,3] += rim*(1.-smooth(shield,.24,.46))
        reach = smooth(shield,0.,.14)*(1.-smooth(shield,.76,.90))
        if reach > 0:
            elbow = world['Bip01 L UpperArm'][:3,3] + back[:3,:3] @ np.array((-18.,-12.,10.))
            solved,_ = fit_pose_targets(base_pose,bones,fk,{HAND:wrist[:3,3]},poles={HAND:elbow},anatomical=True)
            fixed = fk(solved)
            solved[HAND][0] = matrix_track(np.linalg.inv(fixed['Bip01 L Forearm']) @ wrist)[0]
            for n in ('Bip01 L UpperArm','Bip01 L Forearm',HAND):
                pose[n] = blend_track(pose[n],[*solved[n],(1.,)],reach)
            world = fk({n:v[:2] for n,v in pose.items()})
        # At full grip the forearm carries the actual shield, including
        # reach-limited poses. Both engine attachments trace the same plate.
        hand_weight = smooth(shield,.37,.49)
        plate = local_matrix(blend_track(matrix_track(plate), matrix_track(world[HAND] @ mounts[HELD]), hand_weight))
        pose[BACK] = matrix_track(np.linalg.inv(world[CHEST]) @ plate)
        pose[HELD] = matrix_track(np.linalg.inv(world[HAND]) @ plate)
        # Keep both render attachments coincident through the very last
        # sample. Only the separate release clip restores their bind poses.
        append_frame(rows,duration*(phase if drawing else 1.-phase),pose)
    # A reset with only attachment tracks steals the torso/arm lanes and
    # briefly exposes a different arm pose. Hold the outgoing pose while
    # restoring the hidden mount after the engine completes the handoff.
    rest = dest+'rest'
    for socket in (BACK,HELD):
        pose[socket] = matrix_track(mounts[socket])
    for offset,mark in ((.05,'start'),(.10,'stop')):
        append_frame(rows,duration+offset,pose)
        labels.append((duration+offset,rest+': '+mark))
    return encode_sequence(rows,sorted(labels))


def build(rig, skeleton):
    folder = ROOT/'Animations'/rig
    bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    fk = rig_fk(bones)
    mounts = attachment_frames(skeleton)
    standing = group_pose(folder,'requiem_shield_ground','requiemgroundshieldidle')
    standing.update(group_pose(folder,'requiem_shield_front','requiemshieldfrontidle'))
    stow = animation_keys(bank_for(folder/'requiem_sword_sheath.kf'))
    grip = 1.-(stow['requiemswordsheath: seated']-stow['requiemswordsheath: start'])/(
        stow['requiemswordsheath: stop']-stow['requiemswordsheath: start'])
    crouch_folder = ROOT/'Animations/xbase_anim' if rig=='xbase_anim_female' else folder
    crouch = group_pose(crouch_folder,'requiem_shield_crouch','requiemcrouchidlearmedshield')
    clips = []
    for file, groups in SOURCES.items():
        bank = bank_for(folder/(file+'.kf'))
        for group in groups:
            clips.append(build_clip(bank,group,crouch if 'crouch' in group else standing,bones,fk,mounts,grip))
    return compose(clips,.10)


def socket_rest(skeleton):
    pose = {n:matrix_track(m) for n,m in attachment_frames(skeleton).items()}
    rows = {}
    for t in (0.,.05):
        append_frame(rows,t,pose)
    return encode_sequence(rows,[(0.,'rqshieldmountrest: start'),(.05,'rqshieldmountrest: stop')])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sheathing_data',type=Path)
    args = parser.parse_args()
    for rig in BODIES:
        folder = ROOT/'Animations'/rig
        skeleton = args.sheathing_data/'Animations'/rig/'xbase_anim_sh.nif'
        asset = build(rig,skeleton)
        (folder/'requiem_shield_transfer.kf').write_bytes(asset)
        (folder/'requiem_shield_transfer.yaml').write_bytes((folder/'requiem_sword_draw.yaml').read_bytes())
        (folder/'requiem_shield_mount_rest.kf').write_bytes(socket_rest(skeleton))
        (folder/'requiem_shield_mount_rest.yaml').write_bytes((folder/'requiem_sword_draw.yaml').read_bytes())
        draw = bank_for(folder/'requiem_sword_draw.kf')
        (folder/'requiem_shield_transfer_stride.kf').write_bytes(build_draw_belt(rig,draw,shield_strafe=True))
        (folder/'requiem_shield_transfer_stride.yaml').write_bytes((folder/'requiem_sword_draw.yaml').read_bytes())
        print(rig,len(asset),flush=True)
