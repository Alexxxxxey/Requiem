"""Build the four native Dodge clips and their physical movement curves."""
import argparse
import json
import re
from pathlib import Path

import numpy as np

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_directional_run import mirrored_motion
from build_female_locomotion_pack import compose
from build_ground_carry import BODIES as SHIELD_BODIES, CHAIN, append_frame, bank_for
from shield_spine import SPINE, between, fit_gait, heading
from build_kimodo_run_animation import ROOT, build, straight_wrist
import standing_dodge_strafe
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, read_kf, sample, tracks

SOURCE = ROOT/'docs/assets/standing_dodge_20261130'
AXES = {'forward': (1, 1), 'backward': (1, -1), 'left': (0, -1), 'right': (0, 1)}
BODIES = {'xbase_anim': 'run_baseline_robert_20261119/male_body.json',
          'xbase_animkna': 'sleep_motion_20261120/rigs/xbase_animkna.json'}


def view_clip(clip, native, body_native):
    """Transfer both shoulders into the view rig; the camera keeps its native pose."""
    def idle(bank):
        t = animation_keys(bank)['idle1h: start']
        return {n: sample(track, t) for n, track in tracks(bank).items()}

    def neck(pose):
        matrix = np.eye(4)
        for n in CHAIN[:-1]:
            matrix = matrix @ local_matrix(pose[n])
        return matrix

    view = idle(native)
    baseline = neck(idle(body_native))
    view_neck = neck(view)
    placement = np.eye(4)
    placement[:3,3] = view_neck[:3,3] - baseline[:3,3]
    to_view = np.linalg.solve(view_neck, placement)
    parsed = read_kf(clip)
    channels = tracks(parsed)
    rows = {}
    for t, position, _ in channels['Bip01'][1][1]:
        frame = {n: sample(track,t) for n,track in channels.items()}
        # World travel is owned by the actor. Exclude it from shoulder FK.
        frame['Bip01'][1] = (0.,0.,position[2])
        parent = to_view @ neck(frame)
        pose = {}
        for side in ('L','R'):
            clav = 'Bip01 '+side+' Clavicle'
            shoulder = parent @ local_matrix(frame[clav])
            pose[clav] = [matrix_quaternion(shoulder[:3,:3].ravel()), shoulder[:3,3], view[clav][2]]
            for limb in ('UpperArm','Forearm','Hand'):
                n = 'Bip01 '+side+' '+limb
                pose[n] = [frame[n][0], *view[n][1:]]
        append_frame(rows,t,pose)
    return encode_sequence(rows, sorted((t,k) for k,t in animation_keys(parsed).items()))


def keep_leading_foot_ahead(clip, body, lead):
    """Retain the FBX tuck without letting the trailing foot pass the leading foot."""
    bones = body['bones']
    fk = rig_fk(bones)
    bank = read_kf(clip)
    channels = tracks(bank)
    rows = {n:[list(keys) for _,keys in lanes] for n,lanes in channels.items()}
    sides = ('L','R') if lead=='R' else ('R','L')
    feet = tuple(f'Bip01 {s} Foot' for s in sides)
    toes = tuple(f'Bip01 {s} Toe0' for s in sides)
    soles = [standing_dodge_strafe.sole_points(body,foot,toe) for foot,toe in zip(feet,toes)]
    for i,(t,_,_) in enumerate(rows['Bip01'][0]):
        pose = {n:sample(track,t)[:2] for n,track in channels.items() if n in bones}
        world = fk(pose)
        gap = min(world[front][1,3]-world[rear][1,3] for rear,front in (feet,toes))
        # Ease in over the last foot-width of separation. Choose which ankle
        # moves by the height of its sole, preserving the planted support.
        shortfall = 14.-gap
        if shortfall<=0:
            continue
        shift = shortfall**2/(shortfall+5.)
        heights = [max(0.,world[n][2,3]+min(p @ world[n][2,:3])) for n,p in zip(feet,soles)]
        share = heights[0]/sum(heights) if sum(heights)>0 else .5
        targets = {n:world[n][:3,3]+(0.,weight*shift,0.) for n,weight in zip(feet,(-share,1-share))}
        fitted, limited = fit_pose_targets(pose,bones,fk,targets)
        assert not limited, 'Dodge ankle outside native leg reach'
        for side in ('L','R'):
            for part in ('Thigh','Calf','Foot'):
                n = f'Bip01 {side} {part}'
                q = np.asarray(fitted[n][0])
                if q @ pose[n][0]<0:
                    q = -q
                rows[n][0][i] = (t,tuple(q),())
    return encode_sequence(rows,sorted((t,k) for k,t in animation_keys(bank).items()))


def directional_config(field):
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    block = re.search(r'^        dodge = \{(.*?)^        \},', config, re.M|re.S)[1]
    table = re.search(r'\b' + re.escape(field) + r'\s*=\s*\{([^}]+)\}', block)[1]
    return {name: float(value) for name,value in re.findall(r'(\w+)\s*=\s*([.\d]+)', table)}


def source_clip(name, rig, skeleton, native, distance, *, shield=False):
    axis,sign = AXES[name]
    folder = SOURCE/name
    motion = np.load(folder/'motion.npz')
    src = json.loads((folder/'skeleton.json').read_text())
    straight = name in ('forward','backward')
    if straight and not shield:
        motion = mirrored_motion(motion,src)
    hips = motion['root_positions']
    assert src['fps'] == 30
    group = ('requiemdodgeshield' if shield else 'requiemdodge')+name
    profile = dict(motionKind='dodge',animationGroup=group,targetRig=rig,
        timingMode='source',sampleFps=60,firstFrame=0,lastFrame=len(hips)-1,poseRefinementsEnabled=False,
        trunkLeanDegrees=0,neckLeanDegrees=0,headLeanDegrees=0,footOutwardDegrees=0,
        footYawCorrectionStrength=0,footYawCorrectionMaxDegrees=0,groundPercentile=5,
        staticFingerPose=True,fingerReferenceGroup='idle1h',travelAxis=axis,signedDistance=sign*distance)
    clip,_ = build(motion,src,skeleton,native,art=profile)
    if straight:
        clip = keep_leading_foot_ahead(clip,skeleton,'L' if shield else 'R')
    return clip,hips


def shield_clips(meshes):
    distances = directional_config('distance')
    for rig,body in SHIELD_BODIES.items():
        folder = ROOT/'Animations'/rig
        skeleton = json.loads((ROOT/'docs/assets'/body).read_text())
        fk = rig_fk(skeleton['bones'])
        bind = {n:np.array(skeleton['bones'][n]['world'])[:3,:3] for n in SPINE}
        stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
        native = (meshes/(stock+'.kf')).read_bytes()
        def idle_layer(file,group):
            bank = bank_for(folder/f'requiem_shield_{file}.kf')
            t = animation_keys(bank)[group+': loop start']
            return {n:sample(c,t) for n,c in tracks(bank).items()}

        ground = idle_layer('ground','requiemgroundshieldidle')
        front = idle_layer('front','requiemshieldfrontidle')
        carry = {n:v for n,v in front.items() if n not in SPINE}
        rest = fk({n:v[:2] for n,v in (ground|front).items()})
        chest = 'Bip01 Spine2'
        rest_ribs = rest[chest][:3,:3] @ bind[chest].T
        clips = []
        for name in ('forward','backward'):
            clip,_ = source_clip(name,stock,skeleton,native,distances[name],shield=True)
            bank = read_kf(clip)
            ch = tracks(bank)
            moving = {n:local_matrix(sample(ch[n],0.))[:3,:3] for n in carry if n.endswith((' UpperArm',' Forearm'))}
            rows = {}
            for t,_,_ in ch['Bip01'][1][1]:
                pose = {n:sample(c,t) for n,c in ch.items()}
                world = fk({n:v[:2] for n,v in pose.items()})
                ribs,neck = fit_gait(pose,world,bind,heading(rest_ribs))
                # Carry both hands in the stance's rib-cage frame while the
                # lower body performs the step and the neck steadies the gaze.
                shoulders = neck.T @ ribs @ rest_ribs.T @ rest['Bip01 Neck'][:3,:3]
                for n,v in carry.items():
                    local = local_matrix(v)[:3,:3]
                    if n in moving:
                        # Keep a share of the captured arm swing about the
                        # shield stance, with the original wrist-to-strap fit.
                        delta = moving[n].T @ local_matrix(pose[n])[:3,:3]
                        local = local @ between(np.eye(3),delta,.3)
                    pose[n] = list(v)
                    if n.endswith(' Clavicle'):
                        local = shoulders @ local
                        pose[n][1] = shoulders @ v[1]
                    if n in moving or n.endswith(' Clavicle'):
                        pose[n][0] = matrix_quaternion(local.ravel())
                append_frame(rows,t,pose)
            fitted = encode_sequence(rows,sorted((t,k) for k,t in animation_keys(bank).items()))
            clips.append(fitted)
        yield folder/'requiem_dodge_shield_straight.kf', compose(clips,.1)


def bow_clips():
    from build_bow_animation import CARRY_SWAY, QUIVER, SOCKET, Clip, fit_movement_seam, rotation, spine_basis, stance_carry

    for rig in SHIELD_BODIES:
        folder = ROOT/'Animations'/rig
        rest = Clip(bank_for(folder/'requiem_bow.kf'), 'idlebow').pose(0)
        basis = spine_basis(rest)
        steps = bank_for(folder/'requiem_dodge_shield_straight.kf')
        clips = []
        for direction in ('forward', 'backward'):
            step = Clip(steps, 'requiemdodgeshield'+direction)
            duration = step.end - step.start
            rows = {}
            centers = {}
            # The shield step already has the required support and travel.
            # Express it in the bow's spine frame, retaining the archer's grip.
            for t in np.linspace(0, duration, round(60*duration)+1):
                source = step.pose(t)
                pose = {n:v if n in (QUIVER, SOCKET) or 'Finger' in n else source.get(n, v) for n,v in rest.items()}
                fit_movement_seam(pose, basis)
                if not centers:
                    centers = {n:rotation(pose,n) for n in CARRY_SWAY}
                stance_carry(pose, rest, centers)
                append_frame(rows, t, pose)
            group = 'requiemdodgebow'+direction
            clips.append(encode_sequence(rows, [(0., group+': start'), (duration, group+': stop')]))
        yield folder/'requiem_dodge_bow.kf', compose(clips,.1)


def sword_dodge(clip):
    bank = read_kf(clip)
    channels = tracks(bank)
    rows = {n:[list(keys) for _,keys in ch] for n,ch in channels.items()}
    hand = 'Bip01 R Hand'
    rotations = []
    for t,_,_ in rows[hand][0]:
        wrist = sample(channels[hand],t)
        knuckles = np.mean([sample(channels['Bip01 R Finger'+i],t)[1] for i in ('1','2')],axis=0)
        aligned = straight_wrist(local_matrix(wrist)[:3,:3],wrist[1],knuckles)
        rotations.append((t,matrix_quaternion(aligned.ravel()),()))
    rows[hand][0] = rotations
    cues = next(data[2] for kind,data in bank if kind=='NiTextKeyExtraData')
    return encode_sequence(rows,[(t,label.replace('requiemdodge','requiemdodgesword')) for t,label in cues])


def outputs(meshes):
    distances = directional_config('distance')
    curves = ['-- Generated by tools/build_standing_dodge.py from the 30 Hz FBX hip samples.', 'return {', '    fps = 30,',
              f'    strafePhases = {standing_dodge_strafe.PHASES},',
              f'    strafeEntryIntervals = {standing_dodge_strafe.ENTRY_INTERVALS},']
    for rig, body in BODIES.items():
        skeleton = json.loads((ROOT/'docs/assets'/body).read_text())
        data = (meshes/(rig+'.kf')).read_bytes()
        view = bank_for(meshes/'xbase_anim.1st.kf')
        clips, views = [], []
        for name,(axis,sign) in AXES.items():
            clip,hips = source_clip(name,rig,skeleton,data,distances[name])
            clips.append(clip)
            views.append(view_clip(clip,view,read_kf(data)))
            if rig == 'xbase_anim':
                along = (hips[:,2] if axis else -hips[:,0])*sign
                linear = along-along[0]
                assert linear[-1]>0 and distances[name]>0, name
                normalized = linear/linear[-1]
                curves.append('    '+name+' = {')
                for idx in range(0,len(hips),8):
                    curves.append('        '+', '.join(f'{p:.6f}' for p in normalized[idx:idx+8])+',')
                curves.append('    },')
        body_bank = compose(clips+[sword_dodge(clip) for clip in clips],.1)
        folder = ROOT/'Animations'/rig
        yield folder/'requiem_dodge.kf', body_bank
        yield ROOT/'Animations'/(rig+'.1st')/'requiem_dodge.kf', compose(views,.1)
        yield folder/'requiem_dodge_strafe.kf', standing_dodge_strafe.build(
            skeleton, [('carry', bank_for(folder/'requiem_ground_carry.kf'), 'requiemgroundrun{}'),
                       ('native', read_kf(data), 'run{}1h')], read_kf(body_bank))
    curves.append('}')
    yield ROOT/'scripts/Requiem/dodge_curves.lua', ('\n'.join(curves)+'\n').encode()


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('meshes', type=Path)
    p.add_argument('--check',action='store_true')
    mode = p.add_mutually_exclusive_group()
    mode.add_argument('--bow',action='store_true',help='fit forward and backward steps to the drawn bow')
    mode.add_argument('--shield',action='store_true',help='build straight sword-and-shield steps')
    args = p.parse_args()
    assets = bow_clips() if args.bow else (shield_clips if args.shield else outputs)(args.meshes)
    for path, data in assets:
        if args.check:
            assert path.read_bytes() == data, path
        else:
            path.write_bytes(data)
        print(path.relative_to(ROOT))
