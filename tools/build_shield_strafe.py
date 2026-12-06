"""Fit shield stance and gait captures to the three OpenMW third-person rigs."""
import argparse
import json
import re
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_armed_crouch import crop
from build_dive_swim_transition import interpolate
from build_ground_carry import ARM, BODIES, CHAIN, ROOT, STRAIGHT_GAITS, append_frame, append_standing_turn, bank_for, cycle, foot_phase, strafe_entry
from build_kimodo_run_animation import CHANGE, align, build
from build_surface_swim import animation_keys, direction_frame, encode_sequence, local_matrix, matrix_quaternion, read_kf, rotate_joint, sample, tracks
from shield_spine import SPINE, fit_gait, heading, upright, wrapped
from standing_dodge_strafe import build as build_dodge, sole_points

SOURCE = ROOT/'docs/assets/shield_strafe_20261130'
# First support frames in the supplied 30 Hz cycles, zero-based.
CONTACTS = {'walkleft': (4,20), 'walkright': (17,32), 'runleft': (10,2), 'runright': (8,18)}
GROUND_SOURCE = ROOT/'docs/assets/shield_ground_20261201'


def gait_contacts(bank, group):
    start, length, audible = cycle(bank, group)
    if audible:
        return audible
    keys = animation_keys(bank)
    return {side: (keys[group+': '+side+' plant']-start)/length for side in ('left','right')}


def footprints(motion, skeleton, side, scale, travel, axis):
    names = skeleton['names']
    joints = motion['posed_joints'] @ CHANGE.T
    ankle = joints[:,names.index(side+'Foot')].copy()
    toe = joints[:,names.index(side+'ToeBase')]
    # Toe and heel can take turns bearing weight. Retain the capture's flight
    # height at a run and its rolling contact at a walk.
    floor = np.minimum(ankle[:,2]-min(ankle[:,2]), toe[:,2]-min(toe[:,2]))
    ankle[:,:2] -= joints[0,names.index('Hips'),:2]
    ankle *= scale
    if travel:
        ankle[:,axis] *= travel/(ankle[-1,axis]-ankle[0,axis])
    ankle[:,2] = floor*scale
    ankle[-1] = ankle[0]
    ankle[-1,axis] += travel
    return PchipInterpolator(np.linspace(0,1,len(ankle)),ankle,axis=0)


def lowered_shield_arm(meshes, rig, body):
    from build_guard_animation import braced_wrist
    # The relaxed native arm supplies the hanging elbow and the shield uses
    # the closed one-hand fingers. The plate rides outside the left thigh.
    source = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    bank = bank_for(meshes/(source+'.kf'))
    channels, keys = tracks(bank), animation_keys(bank)
    rest = {n:sample(ch,keys['idle: start']) for n,ch in channels.items()}
    names = [n for n in rest if n.startswith('Bip01 L ') and
             (n.split()[-1] in ('Clavicle','UpperArm','Forearm','Hand') or 'Finger' in n)]
    for n in names:
        if 'Finger' in n: rest[n] = sample(channels[n],keys['idle1h: start'])
    fk = rig_fk(body['bones'])
    world = fk({n:v[:2] for n,v in rest.items()})
    upper = 'Bip01 L UpperArm'
    shoulder = world['Bip01 L Clavicle']
    forearm = 'Bip01 L Forearm'
    wrist = 'Bip01 L Hand'
    fore_axis = world[wrist][:3,3] - world[forearm][:3,3]
    fore_axis /= np.linalg.norm(fore_axis)
    carry = {n:list(rest[n]) for n in names}
    # Turn the forearm about its long axis so the plate clears the thigh.
    carry[wrist][0] = braced_wrist(carry[wrist][0], carry[wrist][1])
    rotate_joint(carry[forearm],world[upper],fore_axis,np.deg2rad(-55))
    rotate_joint(carry[upper],shoulder,np.array([0.,1.,0.]),np.deg2rad(17))
    rows, labels = {}, []
    for index,(kind,amplitude) in enumerate((('idle',0),('walk',7),('run',12))):
        start = 2.*index
        group = 'requiemshieldcarry'+kind
        for t in np.linspace(0,1,33):
            arm = {**carry,upper:list(carry[upper])}
            rotate_joint(arm[upper],shoulder,np.array([1.,0.,0.]),
                         np.deg2rad(4-amplitude*np.cos(2*np.pi*t)))
            append_frame(rows,start+t,arm)
        for t,key in ((0,'start'),(0,'loop start'),(1,'loop stop'),(1,'stop')):
            labels.append((start+t,group+': '+key))
    return encode_sequence(rows,labels)


# Adjacent gesture samples are normally 1–3 frames apart. A long default
# transition would make the rendered shield trail the physical Guard.
SHIELD_ARM_BLEND = """blending_rules:
  - from: "*"
    to: "requiemguardshieldpose*"
    easing: sineOut
    duration: 0.08
  - from: "requiemguardshieldpose*"
    to: "requiemguardshieldpose*"
    easing: linear
    duration: 0.03
"""


def carry_arm(channels, time, chest_axis):
    # Carry the elbow swing in the donor rib cage's frame. The right arm
    # and sword then turn together with the actual shield-side stance.
    pose = {n:sample(c,time) for n,c in channels.items()}
    chest = np.eye(3)
    for n in CHAIN[:5]:
        chest = chest @ local_matrix(pose[n])[:3,:3]
    right = chest @ chest_axis
    heading = np.arctan2(right[1],right[0])
    upper = Rotation.from_euler('z',-heading).as_matrix() @ chest
    for n in ('Bip01 Neck',*ARM[:2]):
        upper = upper @ local_matrix(pose[n])[:3,:3]
    pose[ARM[1]][0] = matrix_quaternion(upper.ravel())
    return {n:v for n,v in pose.items() if n not in (*CHAIN[:-1],ARM[0])}


def shield_facing(meshes, rig, body):
    from build_guard_animation import SHIELD_FACE, SHIELD_TOP
    folder = ROOT/'Animations'/rig
    native = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    guard = bank_for(folder/'requiem_guard.kf')
    ready = animation_keys(guard)['requiemguardshield: stop']
    left = {n:sample(c,ready)[:2] for n,c in tracks(guard).items() if n.startswith('Bip01 L ')}
    fk = rig_fk(body['bones'])
    torso = ('Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head')
    trunk = ('Bip01','Bip01 Pelvis','Bip01 Spine',*torso)
    bind = {n:np.array(body['bones'][n]['world'])[:3,:3] for n in SPINE}
    chest_axis = bind['Bip01 Spine2'][0]

    def chest_heading(world):
        chest = world['Bip01 Spine2'][:3,:3] @ chest_axis
        return np.arctan2(chest[1],chest[0])

    carry = bank_for(folder/'requiem_shield_carry.kf')
    carry_channels, carry_keys = tracks(carry), animation_keys(carry)
    right_arm = [n.replace(' L ',' R ') for n in carry_channels]
    # The approved shield swing has its own donor so later sword-only pose
    # changes cannot feed back into the shield bake.
    sword = bank_for(GROUND_SOURCE/'sword_arm_reference'/(rig+'.kf'))
    sword_keys = animation_keys(sword)
    sword_channels = {n:c for n,c in tracks(sword).items() if n in (*CHAIN[:-1],*right_arm,'Weapon Bone')}
    resting_arm = carry_arm(sword_channels,sword_keys['requiemgroundidle: loop start'],chest_axis)
    standing = bank_for(folder/'requiem_shield_ground.kf')
    standing_channels = tracks(standing)
    idle_time = animation_keys(standing)['requiemgroundshieldidle: loop start']
    idle = fk({**{n:sample(c,idle_time)[:2] for n,c in standing_channels.items()},**left})
    standing_yaw = chest_heading(idle)
    standing_pose = {n:sample(standing_channels[n],idle_time) for n in trunk}
    stance_ribs, _ = fit_gait(standing_pose,idle,bind,.72*standing_yaw)
    standing_clavicle = sample(standing_channels[ARM[0]],idle_time)
    # The four Guard gestures are authored relative to this shield-facing
    # arm frame. Fit the arm to each gait's shoulder, away from the neck.
    hand = idle['Bip01 L Hand'][:3,:3]
    plate = direction_frame(hand @ SHIELD_FACE,hand @ SHIELD_TOP)
    front_plate = direction_frame(np.array([0.,1.,0.]),np.array([0.,0.,1.]))
    guard_basis = front_plate @ plate.T @ idle['Bip01 Neck'][:3,:3]
    ready_arm = idle['Bip01 L Hand'][:3,3] - idle['Bip01 L UpperArm'][:3,3]
    ready_depth = (front_plate @ plate.T @ ready_arm)[1]
    guard_channels = {n:c for n,c in tracks(guard).items() if n.startswith('Bip01 L ')}
    guard_keys = animation_keys(guard)
    # Sample the Guard clock separately from the gait clock. Each arm pose is
    # a gait-length clip. Holding READY therefore follows every frame of the
    # moving shoulder, even while the gameplay Guard is frozen at its stop key.
    gestures = {}
    for kind,ending in (('lift',''),('bash','bash'),('hit','hit')):
        action = 'requiemguardshield'+ending
        start, stop = guard_keys[action+': start'], guard_keys[action+': stop']
        stamps = np.linspace(start,stop,17)
        if kind=='bash':
            # Guard rounds its continuous clock to the nearest gait pose.
            # Keep each authored turning point, including full reach at hit.
            for marker in ('windup','hit','recovery'):
                stamp = guard_keys[action+': '+marker]
                index = int((stamp-start)/(stop-start)*(len(stamps)-1)+.5)
                stamps[index] = stamp
        for index,t in enumerate(stamps):
            gestures[kind+str(index)] = {n:sample(c,t) for n,c in guard_channels.items()}
    arm_rows, arm_labels, arm_offset = {}, [], 0.

    stock = ['idle1h','turnleft1h','turnright1h'] + [
        gait+side+'1h' for gait in ('walk','run') for side in ('forward','back','left','right')]
    sources = [(folder/'requiem_shield_ground.kf',['requiemgroundshieldidle']),
               (folder/'requiem_ground_carry.kf',['requiemgroundshield'+g for g in STRAIGHT_GAITS]),
               (folder/'requiem_shield_strafe.kf',['requiemgroundshield'+g for g in CONTACTS]),
               (meshes/(native+'.kf'),stock),
               (ROOT/'Animations/xbase_anim/zz_requiem_directional_run.kf',['requiemjogback']),
               (folder/'requiem_shield_ground.kf',['requiemgroundshieldturnleft','requiemgroundshieldturnright'])]
    rows, labels, offset = {}, [], 0.
    for path, groups in sources:
        bank = bank_for(path)
        keys, channels = animation_keys(bank), tracks(bank)
        for group in groups:
            start = keys[group+': start']
            loop = keys.get(group+': loop start',start)
            end = keys.get(group+': loop stop',keys[group+': stop'])
            name = 'requiemshieldfront'+group.removeprefix('requiemgroundshield')
            times = np.unique(np.r_[np.linspace(start,end,round((end-start)*60)+1),loop])
            kind = 'walk' if 'walk' in group else 'run' if 'run' in group or 'jog' in group else 'idle'
            carry_start = carry_keys['requiemshieldcarry'+kind+': loop start']
            plant = keys.get(group+': left plant',loop)
            gait = group.removeprefix('requiemgroundshield').removesuffix('1h').removeprefix('requiem')
            donor = 'requiemground'+gait
            donor_start = sword_keys[donor+': loop start']
            donor_end = sword_keys[donor+': loop stop']
            donor_length = donor_end-donor_start
            donor_clip = {n:[(1,k) for k in crop(c,donor_start,donor_end)] for n,c in sword_channels.items()}
            if kind!='idle':
                contacts = gait_contacts(bank,group)
                donor_feet = {side:(sword_keys[donor+': '+side+' plant']-donor_start)/donor_length
                              for side in ('left','right')}
            stance_run = gait in ('runforward', 'runback', 'jogback')
            side_step = gait in CONTACTS
            frames = []
            for t in times:
                pose = {n:sample(channels[n],t) for n in (*trunk,*ARM[:2])}
                if stance_run:
                    pose[ARM[0]] = list(standing_clavicle)
                phase = (t-plant)/(end-loop)%1 if kind!='idle' else 0
                pose.update({n:sample(c,carry_start+phase) for n,c in carry_channels.items()})
                frames.append((pose,fk({n:v[:2] for n,v in pose.items()})))
            longitudinal = 'forward' in group or 'back' in group
            if longitudinal and not stance_run:
                loop_angles = [chest_heading(w) for t,(_,w) in zip(times,frames) if t>=loop]
                mean_yaw = np.mean(np.unwrap(loop_angles))
            shoulder_frames = []
            for t,(pose,world) in zip(times,frames):
                chest_yaw = chest_heading(world)
                if stance_run or side_step:
                    wanted = .72*standing_yaw
                elif longitudinal:
                    wanted = .72*standing_yaw + .25*wrapped(chest_yaw-mean_yaw)
                else:
                    wanted = .72*chest_yaw
                target_ribs = stance_ribs if stance_run else None
                if side_step:
                    # Keep the lateral weight transfer. Turn the tilted frame
                    # about vertical to the actual heading of the shield idle.
                    moving_ribs = upright(world['Bip01 Spine2'][:3,:3] @ bind['Bip01 Spine2'].T,
                                          wanted,10,19)
                    turn = heading(stance_ribs) - heading(moving_ribs)
                    target_ribs = Rotation.from_euler('z',turn).as_matrix() @ moving_ribs
                ribs, neck = fit_gait(pose,world,bind,wanted,stance_ribs=target_ribs)
                # The clavicles are children of the neck in Morrowind. Attach
                # their line to the rib cage while the head turns independently.
                shoulder_frame = ribs @ bind['Bip01 Neck']
                if longitudinal or side_step or group in ('requiemgroundshieldidle','requiemgroundshieldturnleft','requiemgroundshieldturnright'):
                    across = world['Bip01 R UpperArm'][:3,3] - world['Bip01 L UpperArm'][:3,3]
                    across = shoulder_frame @ world['Bip01 Neck'][:3,:3].T @ across
                    arm_yaw = np.arctan2(across[1],across[0])
                    lead = np.deg2rad(3) if rig=='xbase_animkna' else 0.
                    shoulder_frame = Rotation.from_euler('z',wrapped(wanted-lead-arm_yaw)).as_matrix() @ shoulder_frame
                shoulder = neck.T @ shoulder_frame
                for n in ('Bip01 L Clavicle','Bip01 R Clavicle'):
                    local = local_matrix(pose[n])
                    pose[n][0] = matrix_quaternion((shoulder @ local[:3,:3]).ravel())
                    pose[n][1] = shoulder @ local[:3,3]
                phase = (t-loop)/(end-loop)
                if kind!='idle':
                    phase = foot_phase(phase,contacts,donor_feet)
                arm = carry_arm(donor_clip,donor_length*(phase%1),chest_axis)
                if t<loop:
                    # Enter from the low idle and meet the moving cycle at
                    # its actual support foot, including on a diagonal.
                    u = (t-start)/(loop-start)
                    weight = u*u*(3-2*u)
                    arm = {n:[interpolate(a,b,weight,quaternion=i==0)
                              for i,(a,b) in enumerate(zip(resting_arm[n],values))]
                           for n,values in arm.items()}
                pivot = neck @ local_matrix(pose[ARM[0]])[:3,:3]
                # Gravity keeps the arm below the shoulder as the body leans.
                # Turn its entire swing plane with the ribs on the lateral gait.
                swing_yaw = np.arctan2(ribs[1,0],ribs[0,0])
                # The common-body forward run brings the passing thigh
                # closest to the sword hand at the rear of its swing.
                clearance = 6.25 if rig == 'xbase_anim' and group == 'requiemgroundshieldrunforward' else 5
                # The native lateral carriers bring the thigh under the grip
                # as the chest turns into the shield stance.
                if rig != 'xbase_animkna':
                    clearance += {'walkright1h': 6., 'walkleft1h': 2., 'runleft1h': 2.}.get(group, 0.)
                swing = Rotation.from_euler('z',swing_yaw) * Rotation.from_euler('y',-clearance,degrees=True)
                upper = swing.as_matrix() @ local_matrix(arm[ARM[1]])[:3,:3]
                arm[ARM[1]][0] = matrix_quaternion((pivot.T @ upper).ravel())
                pose.update(arm)
                # Clear the knee as the trailing foot crosses under a tower shield.
                if group == 'requiemgroundshieldwalkright':
                    upper = 'Bip01 L UpperArm'
                    clavicle = neck @ local_matrix(pose['Bip01 L Clavicle'])[:3,:3]
                    rotate_joint(pose[upper],clavicle,np.array([0.,1.,0.]),np.deg2rad(9))
                # When the gait draws the left shoulder back, protract its
                # clavicle enough to keep room in front of the chest. Apply
                # this to both carry and Guard so raising the arm never turns
                # the body. Keep the two links and their lengths intact.
                clav, upper = 'Bip01 L Clavicle','Bip01 L UpperArm'
                posed = fk({n:v[:2] for n,v in pose.items()})
                joint = posed[clav][:3,:3]
                ray = posed[upper][:3,3]-posed[clav][:3,3]
                clearance = posed[upper][1,3]+ready_depth-posed['Bip01 Spine1'][1,3]
                advance = max(0.,21.-clearance)
                correction = np.eye(3)
                if advance:
                    y = min(ray[1]+advance,np.linalg.norm(ray)*.98)
                    target = ray.copy()
                    target[[0,2]] *= np.sqrt((ray@ray-y*y)/(ray[[0,2]]@ray[[0,2]]))
                    target[1] = y
                    correction = joint.T @ align(ray,target) @ joint
                    pose[clav][0] = matrix_quaternion((local_matrix(pose[clav])[:3,:3] @ correction).ravel())
                    pose[upper][0] = matrix_quaternion((correction.T @ local_matrix(pose[upper])[:3,:3]).ravel())
                shoulder_frames.append((shoulder,shoulder_frame.T @ guard_basis,correction))
                append_frame(rows,offset+t-start,{n:pose[n] for n in (*torso,*right_arm,*carry_channels,'Weapon Bone')})

            for stage,original in gestures.items():
                action = name.replace('requiemshieldfront','requiemguardshieldpose')+stage
                clav, upper = 'Bip01 L Clavicle','Bip01 L UpperArm'
                cl, arm = local_matrix(original[clav]), local_matrix(original[upper])
                # Constant forearm, wrist and fingers need just two keys to
                # hold this sample over the full stride, including the entry.
                fixed = {n:v for n,v in original.items() if n not in (clav,upper)}
                append_frame(arm_rows,arm_offset,fixed)
                append_frame(arm_rows,arm_offset+end-start,fixed)
                for stamp,(shoulder,aim,correction) in zip(times,shoulder_frames):
                    cq = matrix_quaternion((shoulder @ cl[:3,:3] @ correction).ravel())
                    uq = matrix_quaternion((correction.T @ cl[:3,:3].T @ aim @ cl[:3,:3] @ arm[:3,:3]).ravel())
                    append_frame(arm_rows,arm_offset+stamp-start,{
                        clav:(cq,shoulder @ cl[:3,3],original[clav][2]),
                        upper:(uq,original[upper][1],original[upper][2])})
                for t,key in ((start,'start'),(loop,'loop start'),(end,'loop stop'),(end,'stop')):
                    arm_labels.append((arm_offset+t-start,action+': '+key))
                arm_offset += end-start+.25
            for t,key in ((start,'start'),(loop,'loop start'),(end,'loop stop'),(end,'stop')):
                labels.append((offset+t-start,name+': '+key))
            offset += end-start+.25
    return encode_sequence(rows,labels), encode_sequence(arm_rows,arm_labels)


def shield_bank(meshes, rig, body, *, straight=False):
    target = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    vanilla = (meshes/(target+'.kf')).read_bytes()
    native = read_kf(vanilla)
    keys, channels = animation_keys(native), tracks(native)
    ready = {n:sample(ch,keys['idle1h: start']) for n,ch in channels.items()}
    skeleton = json.loads((SOURCE/'skeleton.json').read_text())
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    distances = dict(re.findall(r'(\w+)\s*=\s*([\d.]+)', re.search(r'shieldStrafeDistance\s*=\s*\{([^}]+)',config)[1]))
    bones = body['bones']
    fk = rig_fk(bones)
    standing = fk({n:v[:2] for n,v in ready.items()})
    soles = {s:sole_points(body,'Bip01 '+s+' Foot','Bip01 '+s+' Toe0') for s in ('L','R')}
    rows, labels, offset = {}, [], 0.
    axis = 1 if straight else 0
    directory = GROUND_SOURCE if straight else SOURCE
    for gait, contacts in ({'idle': ()} if straight else CONTACTS).items():
        name = 'requiemgroundshield'+gait
        with np.load(directory/gait/'motion.npz') as motion:
            last = len(motion['root_positions'])-1
            profile = dict(motionKind='locomotion-set', animationGroup=name, targetRig=target,
                timingMode='source', sampleFps=60, firstFrame=0, lastFrame=last, poseRefinementsEnabled=False,
                trunkLeanDegrees=0, neckLeanDegrees=0, headLeanDegrees=0, footOutwardDegrees=0,
                footYawCorrectionStrength=0, footYawCorrectionMaxDegrees=0, groundPercentile=5,
                staticFingerPose=True, fingerReferenceGroup='idle1h', footsteps=False)
            raw, report = build(motion,skeleton,body,vanilla,art=profile)
            distance = 0 if gait=='idle' else float(distances[gait])
            if gait.endswith(('left','back')): distance = -distance
            if distance: assert np.sign(distance) == np.sign(report['native_ground_velocity'][axis])
            paths = {side[0]:footprints(motion,skeleton,side,report['source_to_native_scale'],distance,axis)
                     for side in ('Left','Right')}
        duration = report['duration']
        entry = 0 if gait=='idle' else keys[gait+'1h: loop start']-keys[gait+'1h: start']
        start = offset+entry
        source = tracks(read_kf(raw))
        def travel(t):
            displacement = np.zeros(2)
            displacement[axis] = distance*t/duration
            return displacement
        for t in np.linspace(0,duration,round(duration*60)+1):
            pose = {n:sample(ch,t) for n,ch in source.items()}
            pose['Weapon Bone'] = ready['Weapon Bone']
            pose['Bip01'][1] = (*travel(t),pose['Bip01'][1][2])
            local = {n:v[:2] for n,v in pose.items()}
            world = fk(local)
            targets = {}
            drop = 0.
            for s,path in paths.items():
                thigh,knee,foot = ['Bip01 '+s+' '+part for part in ('Thigh','Calf','Foot')]
                ankle = path(t/duration)
                ankle[2] -= np.min(soles[s]@world[foot][2,:3])
                h,k,f = [world[j][:3,3] for j in (thigh,knee,foot)]
                reach = np.linalg.norm(h-k)+np.linalg.norm(k-f)-.08
                horizontal = np.linalg.norm(ankle[:2]-h[:2])
                drop = min(drop,ankle[2]+np.sqrt(max(0,reach**2-horizontal**2))-h[2])
                targets[foot] = ankle
            pose['Bip01'][1] = (*travel(t),pose['Bip01'][1][2]+drop)
            local['Bip01'] = pose['Bip01'][:2]
            solved, limited = fit_pose_targets(local,bones,fk,targets,anatomical=True)
            assert not limited,(rig,gait,t)
            for n in solved:
                pose[n][:2] = solved[n]
            if t==0 and entry:
                strafe_entry(rows,offset,entry,(bones,fk,None,standing),ready,pose,travel,-entry)
            append_frame(rows,start+t,pose)
            if gait=='idle' and t==0:
                ready = pose
                standing = fk({n:v[:2] for n,v in ready.items()})
        for dt,key in ((-entry,'start'),(0,'loop start'),(duration,'loop stop'),(duration,'stop')):
            labels.append((start+dt,name+': '+key))
        for side,frame in zip(('left','right'),contacts):
            stamp = start+duration*frame/last
            labels.extend(((stamp,name+': '+side+' plant'),(stamp,'soundgen: '+side)))
        offset = start+duration+.25
    if straight:
        for direction in ('left', 'right'):
            group = 'requiemgroundshieldturn'+direction
            length = append_standing_turn(rows, labels, offset, bones, fk, ready, direction, group)
            offset += length + .25
    return encode_sequence(rows,sorted(labels))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--straight',action='store_true',help='build the shield stance and lowered arm')
    mode.add_argument('--guard-facing',action='store_true',help='fit shield Guard to the built ground gaits')
    args = parser.parse_args()
    for rig, body_path in BODIES.items():
        body = json.loads((ROOT/'docs/assets'/body_path).read_text())
        folder = ROOT/'Animations'/rig
        if args.guard_facing:
            for filename,asset in zip(('requiem_shield_front.kf','requiem_shield_guard.kf'),shield_facing(args.meshes,rig,body)):
                path = folder/filename
                if args.check: assert path.read_bytes()==asset,path
                else: path.write_bytes(asset)
                print(path.relative_to(ROOT),flush=True)
            blend = folder/'requiem_shield_guard.yaml'
            if args.check: assert blend.read_text()==SHIELD_ARM_BLEND,blend
            else: blend.write_text(SHIELD_ARM_BLEND)
            continue
        asset = shield_bank(args.meshes,rig,body,straight=args.straight)
        path = folder/('requiem_shield_ground.kf' if args.straight else 'requiem_shield_strafe.kf')
        if args.check: assert path.read_bytes()==asset,path
        else: path.write_bytes(asset)
        print(path.relative_to(ROOT),flush=True)
        if args.straight:
            path = folder/'requiem_shield_carry.kf'
            asset = lowered_shield_arm(args.meshes,rig,body)
            if args.check: assert path.read_bytes()==asset,path
            else: path.write_bytes(asset)
            print(path.relative_to(ROOT),flush=True)
        # Female and male use the same common-body Dodge clips.
        if not args.straight and rig!='xbase_anim_female':
            bank = read_kf(asset)
            families = [('shield'+mode,bank,'requiemgroundshield'+mode+'{}') for mode in ('walk','run')]
            dodge = build_dodge(body,families,bank_for(folder/'requiem_dodge.kf'))
            path = folder/'requiem_dodge_shield_strafe.kf'
            if args.check: assert path.read_bytes()==dodge,path
            else: path.write_bytes(dodge)
            print(path.relative_to(ROOT),flush=True)
