"""Build the player crouch clips from read-only Mixamo imports on the Robert skeleton."""
import argparse
import copy
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from audit_kimodo_run_width import REFERENCE
from bake_furniture_contacts import fit_pose_targets, rig_fk
from bed_sleep_study import sample_pose
from build_directional_run import compensate_native_turn, mirrored_motion
from build_female_locomotion_pack import compose
from build_kimodo_run_animation import ROOT, build
from build_movement_transitions import crouch_entrance, grounded_recovery, pivot, prepend, pose_rows, source_turn_clips
from build_bed_animation import encode_sequence
from build_offhand_throw_animation import animation_keys, read_kf, tracks

SOURCE = ROOT / 'docs/assets/crouch_walk_20261120'
OUTPUT = ROOT / 'Animations/xbase_anim/zz_requiem_crouch_walk.kf'


TURN_BLENDING_RULES = '''blending_rules:
  - from: "*"
    to: "requiemstandturn*"
    easing: sineInOut
    duration: 0.08
  - from: "*"
    to: "requiemwalkturn*"
    easing: sineInOut
    duration: 0.08
  - from: "*"
    to: "requiemjogturn*"
    easing: sineInOut
    duration: 0.08
  - from: "*"
    to: "requiemkneelturn*"
    easing: sineInOut
    duration: 0.08
  - from: "*"
    to: "requiemsneakwalkturn*"
    easing: sineInOut
    duration: 0.14
  - from: "*"
    to: "requiemsneakrunturn*"
    easing: sineInOut
    duration: 0.10
  - from: "requiemsneakwalkturn*"
    to: "requiemcrouch*"
    easing: sineInOut
    duration: 0.18
  - from: "requiemsneakrunturn*"
    to: "requiemcrouch*"
    easing: sineInOut
    duration: 0.14
  - from: "requiemwalkturn*"
    to: "requiemcrouch*"
    easing: sineInOut
    duration: 0.18
  - from: "requiemjogturn*"
    to: "requiemcrouch*"
    easing: sineInOut
    duration: 0.14
  - from: "requiemlowwalkturn*"
    to: "requiemcrouch*"
    easing: sineInOut
    duration: 0.18
  - from: "requiemsneakwalkturn*"
    to: "requiemsneakwalkturn*"
    easing: linear
    duration: 0
  - from: "requiemsneakrunturn*"
    to: "requiemsneakrunturn*"
    easing: linear
    duration: 0
  - from: "requiemstandturn*"
    to: "requiemstandturn*"
    easing: linear
    duration: 0
  - from: "requiemwalkturn*"
    to: "requiemwalkturn*"
    easing: linear
    duration: 0
  - from: "requiemjogturn*"
    to: "requiemjogturn*"
    easing: linear
    duration: 0
  - from: "requiemkneelturn*"
    to: "requiemkneelturn*"
    easing: linear
    duration: 0
'''


def gait_blending_rules():
    """Shared start and settle timings for both sheathed and armed Sneak."""
    art=json.loads((ROOT/'tools/animation_assets/crouch_kneeling_trial.json').read_text())
    rows=['blending_rules:']
    moving=['requiemcrouch'+suffix+'*' for suffix in ('forward','back','left','right','run')]
    for source in ('requiemcrouchidle*','idlesneak*','sneak*'):
        for target in moving:
            rows.extend([f'  - from: "{source}"',f'    to: "{target}"',
                '    easing: sineInOut',f"    duration: {art['locomotionBlendSeconds']}"])
    rows.extend(['  - from: "*"','    to: "requiemcrouchidle*"',
        '    easing: sineInOut',f"    duration: {art['settleBlendSeconds']}"])
    return '\n'.join(rows)+'\n'


def blending_rules():
    return gait_blending_rules()+TURN_BLENDING_RULES.removeprefix('blending_rules:\n')


def write_standing_blends():
    """OpenMW looks up a blend in the incoming idle's KF sidecar."""
    art = json.loads((ROOT/'tools/animation_assets/crouch_kneeling_trial.json').read_text())
    duration = art['settleBlendSeconds']
    native = ('idle', 'idle1h', 'idle2c', 'idle2w', 'idlehh', 'idlecrossbow', 'idlespell')
    sources = ('requiemcrouch*', 'requiemkneelturn*', 'idlesneak')
    banks = {ROOT/'meshes'/name: native for name in ('xbase_anim.yaml', 'xbase_animkna.yaml')}
    # The female retail bank inherits ordinary idle from the common KF.
    for rig in ('xbase_anim', 'xbase_anim_female', 'xbase_animkna'):
        folder = ROOT/'Animations'/rig
        banks[folder/'requiem_bow.yaml'] = ('idlebow',)
        banks[folder/'requiem_ground_carry.yaml'] = ('requiemgroundidle', 'requiemcarryidle')
        banks[folder/'requiem_shield_ground.yaml'] = ('requiemgroundshieldidle',)
        banks[folder/'requiem_shield_front.yaml'] = ('requiemshieldfrontidle*',)
    begin = '  # Begin generated Sneak exit rules\n'
    end = '  # End generated Sneak exit rules\n'
    for path, targets in banks.items():
        rules = ''.join(f'  - from: "{source}"\n    to: "{target}"\n'
                        f'    easing: sineInOut\n    duration: {duration}\n'
                        for source in sources for target in targets)
        content = path.read_text() if path.exists() else 'blending_rules:\n'
        before, found, rest = content.partition(begin)
        after = rest.split(end, 1)[1] if found else ''
        path.write_text(before.rstrip()+'\n'+begin+rules+end+after)



def contact_phases(motion, names):
    root = motion['root_positions']
    travel = root[-1] - root[0]
    travel[1] = 0  # Mixamo Y is up; this also handles backward and lateral travel.
    distance = np.linalg.norm(travel)
    assert distance > .01
    contacts = {}
    for key, side in [('L', 'Left'), ('R', 'Right')]:
        foot = motion['posed_joints'][:, names.index(side+'Foot')]
        relative = ((foot - root) @ (travel/distance))[:-1]
        slope = (np.roll(relative, -1) - np.roll(relative, 1)) * len(relative)/2
        planted = slope <= -.5*distance
        starts = np.flatnonzero(planted & ~np.roll(planted, 1))
        assert len(starts) == 1, (side, starts)
        contacts[key] = float(starts[0]/len(relative))
    return contacts


def renamed(data, group, new_group):
    parsed = read_kf(data)
    rows = {name: [channel[1] for channel in channels] for name, channels in tracks(parsed).items()}
    keys = next(value[2] for kind, value in parsed if kind == 'NiTextKeyExtraData')
    return encode_sequence(rows, [(t, text.replace(group + ':', new_group + ':')) for t, text in keys])


def kneeling_pose(rig, vanilla, art):
    """Fit an original half-kneel at native limb lengths on the Robert bind."""
    bones = rig['bones']
    fk = rig_fk(bones)
    stock = read_kf(vanilla)
    neutral = sample_pose(tracks(stock), animation_keys(stock)['idle: start'])
    reference = fk(neutral)
    pose = copy.deepcopy(neutral)
    pose['Bip01'][1] = np.array([0., 0., art['rootHeight']])
    targets = {'Bip01 L Foot': art['frontAnkle'], 'Bip01 R Foot': art['rearAnkle']}
    poles = {'Bip01 L Foot': art['frontKneePole'], 'Bip01 R Foot': art['rearKneePole']}
    pose, limited = fit_pose_targets(pose, bones, fk, targets, poles, anatomical=True)
    assert not limited
    world = fk(pose)
    for side in ('L', 'R'):
        foot = 'Bip01 '+side+' Foot'
        rotation = reference[foot][:3, :3]
        if side == 'R':
            bind = np.array(bones[foot]['world'])
            forward = np.array(bones['Bip01 R Toe0']['world'])[:3, 3]-bind[:3, 3]
            forward /= np.linalg.norm(forward)
            up = np.array([0., 0., 1.])-forward*forward[2]
            up /= np.linalg.norm(up)
            local_basis = bind[:3, :3].T @ np.column_stack([np.cross(up, forward), up, forward])
            forward = np.array(art['rearFootForward'])
            forward /= np.linalg.norm(forward)
            up = np.array(art['rearFootUp'])
            up -= forward*(up@forward)
            up /= np.linalg.norm(up)
            rotation = np.column_stack([np.cross(up, forward), up, forward]) @ local_basis.T
        pose[foot][0] = Rotation.from_matrix(world[bones[foot]['parent']][:3, :3].T @ rotation).as_quat(scalar_first=True)
    world = fk(pose)
    spine = 'Bip01 Spine1'
    rotation = Rotation.from_euler('x', -art['chestLean'], degrees=True).as_matrix() @ world[spine][:3, :3]
    pose[spine][0] = Rotation.from_matrix(world[bones[spine]['parent']][:3, :3].T @ rotation).as_quat(scalar_first=True)
    world = fk(pose)
    pelvis = world['Bip01 Pelvis'][:3, 3]
    hands = {f'Bip01 {side} Hand': pelvis+settings['wristRelativePelvis']
             for side, settings in art['hands'].items()}
    poles = {f'Bip01 {side} Hand': pelvis+settings['elbowRelativePelvis']
             for side, settings in art['hands'].items()}
    pose, limited = fit_pose_targets(pose, bones, fk, hands, poles, anatomical=True)
    assert not limited
    world = fk(pose)
    for side, settings in art['hands'].items():
        prefix = f'Bip01 {side} '
        hand, forearm = prefix+'Hand', prefix+'Forearm'
        bind = {name: np.array(bones[prefix+name]['world']) for name in ('Hand', 'Finger1', 'Finger2')}
        fingers = bind['Finger2'][:3, 3]-bind['Hand'][:3, 3]
        span = bind['Finger1'][:3, 3]-bind['Finger2'][:3, 3]
        normal = np.cross(fingers, span)*(1 if side == 'L' else -1)
        normal /= np.linalg.norm(normal)
        local_normal = bind['Hand'][:3, :3].T @ normal
        wrist = Rotation.from_quat(neutral[hand][0], scalar_first=True).as_matrix()
        axis = world[hand][:3, 3]-world[forearm][:3, 3]
        axis /= np.linalg.norm(axis)
        current = world[forearm][:3, :3] @ wrist @ local_normal
        desired = np.array(settings['palmFacing'], dtype=float)
        current -= axis*(current@axis)
        desired -= axis*(desired@axis)
        current /= np.linalg.norm(current)
        desired /= np.linalg.norm(desired)
        angle = np.arctan2(axis@np.cross(current, desired), current@desired)
        rotation = Rotation.from_rotvec(axis*angle).as_matrix() @ world[forearm][:3, :3]
        parent = world[bones[forearm]['parent']][:3, :3]
        pose[forearm][0] = Rotation.from_matrix(parent.T @ rotation).as_quat(scalar_first=True)
        # Pronation belongs to the forearm. Retain the native relaxed wrist.
        pose[hand][0] = neutral[hand][0]
    for bone, info in bones.items():
        if 'Finger' not in bone:
            continue
        bind = np.array(info['world'])
        parent = np.array(bones[info['parent']]['world'])
        resting = Rotation.from_matrix((np.linalg.inv(parent) @ bind)[:3, :3])
        curl = Rotation.from_quat(neutral[bone][0], scalar_first=True) * resting.inv()
        relaxed = Rotation.from_rotvec(curl.as_rotvec()*art['fingerCurlScale']) * resting
        pose[bone][0] = relaxed.as_quat(scalar_first=True)
    return pose


def kneeling_clips(rig, vanilla, art):
    pose = kneeling_pose(rig, vanilla, art)
    fk = rig_fk(rig['bones'])
    reference = fk(pose)
    clips = []
    duration = art['breathingSeconds']
    samples = []
    for stamp in np.linspace(0, duration, 73):
        frame = copy.deepcopy(pose)
        bone = 'Bip01 Spine1'
        breath = art['breathingDegrees']*(1-np.cos(2*np.pi*stamp/duration))/2
        rotation = Rotation.from_euler('x', breath, degrees=True).as_matrix() @ reference[bone][:3, :3]
        parent = reference[rig['bones'][bone]['parent']][:3, :3]
        frame[bone][0] = Rotation.from_matrix(parent.T @ rotation).as_quat(scalar_first=True)
        samples.append((float(stamp), frame))
    name = 'requiemcrouchidle'
    clips.append(encode_sequence(pose_rows(samples), [(0, name+': start'), (0, name+': loop start'),
                 (duration, name+': loop stop'), (duration, name+': stop')]))
    for direction, sign in [('left', 1), ('right', -1)]:
        name = 'requiemcrouchturn'+direction
        duration = art['turnSeconds']
        samples = []
        for progress in np.linspace(0, 1, 57):
            frame = copy.deepcopy(pose)
            frame['Bip01'][1][2] += art['turnPelvisLift']*np.sin(np.pi*progress)**2
            yaw = Rotation.from_euler('z', sign*art['turnDegrees']*progress, degrees=True).as_matrix()
            targets, poles, rotations = {}, {}, {}
            for side, start, stop, height in [('R', .08, .48, art['rearLift']), ('L', .48, .90, art['frontLift'])]:
                foot, knee = f'Bip01 {side} Foot', f'Bip01 {side} Calf'
                phase = np.clip((progress-start)/(stop-start), 0, 1)
                weight = phase*phase*(3-2*phase)
                transfer = Rotation.from_euler('z', sign*art['turnDegrees']*weight, degrees=True).as_matrix()
                target = transfer @ reference[foot][:3, 3]
                target[2] += height*np.sin(np.pi*phase)**2
                targets[foot] = yaw.T @ target
                poles[foot] = yaw.T @ transfer @ reference[knee][:3, 3]
                rotations[foot] = yaw.T @ transfer @ reference[foot][:3, :3]
            frame, limited = fit_pose_targets(frame, rig['bones'], fk, targets, poles, anatomical=True)
            assert not limited
            world = fk(frame)
            for foot, rotation in rotations.items():
                parent = world[rig['bones'][foot]['parent']][:3, :3]
                frame[foot][0] = Rotation.from_matrix(parent.T @ rotation).as_quat(scalar_first=True)
            samples.append((float(progress*duration), frame))
        # Match the idle precisely at both boundaries despite floating-point IK noise.
        samples[0] = (0., copy.deepcopy(pose))
        samples[-1] = (duration, copy.deepcopy(pose))
        clips.append(encode_sequence(pose_rows(samples), [(0, name+': start'), (duration, name+': stop')]))
    return clips


def rapid_stationary_clips(rig, vanilla, art):
    """Wide recovery steps after native heading has already changed."""
    stock = read_kf(vanilla)
    standing = sample_pose(tracks(stock), animation_keys(stock)['idle: start'])
    fk = rig_fk(rig['bones'])
    clips = []
    for stance, profile in art['rapidTurns'].items():
        pose = copy.deepcopy(standing) if stance == 'standing' else kneeling_pose(rig, vanilla, art)
        pose['Bip01'][1] = np.array(pose['Bip01'][1], dtype=float)
        if profile['rootDrop']:
            original = fk(pose)
            pose['Bip01'][1][2] -= profile['rootDrop']
            targets = {f'Bip01 {s} Foot': original[f'Bip01 {s} Foot'][:3, 3] for s in ('L', 'R')}
            poles = {f'Bip01 {s} Foot': original[f'Bip01 {s} Calf'][:3, 3]+[0, 10, 0] for s in ('L', 'R')}
            pose, limited = fit_pose_targets(pose, rig['bones'], fk, targets, poles, anatomical=True)
            assert not limited
        pose['Bip01'][1][:2] = 0
        reference = fk(pose)
        root_rotation = reference['Bip01'][:3, :3]
        for direction, sign in [('left', 1), ('right', -1)]:
            name = 'requiem'+stance+'reversal'+direction
            leading = 'R' if stance == 'crouch' or direction == 'right' else 'L'
            following = 'L' if leading == 'R' else 'R'
            samples = []
            for progress in np.linspace(0, 1, 65):
                frame = copy.deepcopy(pose)
                pulse = np.sin(np.pi*progress)**2
                frame['Bip01'][1][2] += profile['pelvisLift']*pulse
                frame['Bip01 Pelvis'][1] += root_rotation.T @ np.array([-sign*profile['pelvisShift']*pulse, 0, 0])
                yaw = Rotation.from_euler('z', sign*profile['degrees']*progress, degrees=True).as_matrix()
                targets, poles, rotations = {}, {}, {}
                for side, start, stop in [(leading, .04, .50), (following, .42, .94)]:
                    foot, knee = f'Bip01 {side} Foot', f'Bip01 {side} Calf'
                    phase = np.clip((progress-start)/(stop-start), 0, 1)
                    weight = phase*phase*(3-2*phase)
                    transfer = Rotation.from_euler('z', sign*profile['degrees']*weight, degrees=True).as_matrix()
                    target = transfer @ reference[foot][:3, 3]
                    target[2] += profile['footLift']*np.sin(np.pi*phase)**2
                    targets[foot] = yaw.T @ target
                    poles[foot] = yaw.T @ transfer @ reference[knee][:3, 3]
                    rotations[foot] = yaw.T @ transfer @ reference[foot][:3, :3]
                frame, limited = fit_pose_targets(frame, rig['bones'], fk, targets, poles, anatomical=True)
                assert not limited, (name, progress)
                world = fk(frame)
                for foot, rotation in rotations.items():
                    parent = world[rig['bones'][foot]['parent']][:3, :3]
                    frame[foot][0] = Rotation.from_matrix(parent.T @ rotation).as_quat(scalar_first=True)
                spine = 'Bip01 Spine1'
                twist = Rotation.from_euler('z', -sign*profile['chestTwist']*pulse, degrees=True).as_matrix()
                parent = world[rig['bones'][spine]['parent']][:3, :3]
                frame[spine][0] = Rotation.from_matrix(parent.T @ twist @ world[spine][:3, :3]).as_quat(scalar_first=True)
                samples.append((float(progress*profile['seconds']), frame))
            samples[0], samples[-1] = (0., copy.deepcopy(pose)), (profile['seconds'], copy.deepcopy(pose))
            clips.append(encode_sequence(pose_rows(samples),
                         [(0, name+': start'), (profile['seconds'], name+': stop')]))
    return clips


def planted_full_turns(rig, pose, settings, motion=None):
    """Common planted half-turn choreography for low standing and kneeling poses."""
    fk=rig_fk(rig['bones']);reference=fk(pose)
    result={};duration=settings['durationSeconds']
    def smooth(p):
        p=np.clip(p,0,1);return p*p*(3-2*p)
    def gait_pose(phase):
        frame=sample_pose(motion['channels'],motion['start']+(phase%1)*motion['period'])
        # OpenMW extracts accumulated native loop travel. Carry its visible
        # in-place pose, never the source's accumulated forward root position.
        frame['Bip01'][1]=np.array([0.,0.,frame['Bip01'][1][2]])
        return frame
    for side,sign in [('right',-1),('left',1)]:
        samples=[]
        count=round(duration*settings['sampleFps'])+1 if motion else 91
        for p in np.linspace(0,1,count):
            frame=copy.deepcopy(pose) if not motion else gait_pose(motion['phase']+p*duration/motion['period'])
            raw=fk(frame) if motion else None
            raw_frame=copy.deepcopy(frame) if motion else None
            if motion:
                for bone in ('Bip01','Bip01 Pelvis'):
                    frame[bone][1]=np.array(frame[bone][1],dtype=float)
            blend=1. if not motion else float(smooth(p*duration/settings['entrySeconds'])*smooth((1-p)*duration/settings['exitSeconds']))
            heading_settings=settings['headingMotion']
            u=np.clip((p-heading_settings['startPhase'])/(heading_settings['endPhase']-heading_settings['startPhase']),0,1)
            # A single minimum-jerk body arc carries across all foot plants.
            # Easing each step separately made the torso stop four times.
            heading=180*(.5-.5*np.cos(np.pi*u)) if settings.get('headingCurve')=='sine' else 180*u**3*(10-15*u+6*u*u)
            yaw=Rotation.from_euler('z',sign*heading,degrees=True).as_matrix()
            if motion and blend<1e-9:
                frame['Bip01'][0]=Rotation.from_matrix(yaw@reference['Bip01'][:3,:3]).as_quat(scalar_first=True)
                samples.append((float(p*duration),frame))
                continue
            weight=smooth(p/.16)*smooth((1-p)/.14)
            if motion:
                target=settings['rootHeight']+(frame['Bip01'][1][2]-motion['meanRoot'])*settings['gaitBobScale']+settings['pelvisLift']*np.sin(2*np.pi*p)**2
                frame['Bip01'][1][2]+=(target-frame['Bip01'][1][2])*blend
                # Weight travels between supporting feet; it no longer holds
                # one offset while four disconnected steps play underneath.
                support=-np.cos(2*np.pi*p)*np.sin(np.pi*p)**2*settings['pelvisShift']*blend
                shift=np.array([support,0.,0.])
                frame['Bip01 Pelvis'][1]+=reference['Bip01'][:3,:3].T@shift
            else:
                frame['Bip01'][1][2]+=settings['pelvisLift']*weight
                frame['Bip01 Pelvis'][1]+=reference['Bip01'][:3,:3].T@np.array([-settings['pelvisShift']*weight,settings['pelvisShift']*weight,0])
            targets,poles,rotations={},{},{}
            for s in ('L','R'):
                angle=0;lift=0
                for start,stop,end in settings['steps'][s]:
                    old=angle
                    if p>=stop:angle=end
                    elif p>start:
                        phase=(p-start)/(stop-start);angle=old+(end-old)*smooth(phase)
                        lift=settings['footLift']*np.sin(np.pi*phase)**2
                        break
                turn=Rotation.from_euler('z',sign*angle,degrees=True).as_matrix()
                foot,knee=f'Bip01 {s} Foot',f'Bip01 {s} Calf'
                targets[foot]=yaw.T@(turn@reference[foot][:3,3]+[0,0,lift])
                pole=Rotation.from_euler('z',sign*(angle+heading)/2,degrees=True).as_matrix()
                poles[foot]=yaw.T@pole@reference[knee][:3,3]
                rotations[foot]=yaw.T@turn@reference[foot][:3,:3]
                if motion:
                    targets[foot]=raw[foot][:3,3]*(1-blend)+targets[foot]*blend
                    first=Rotation.from_matrix(raw[foot][:3,:3]);last=Rotation.from_matrix(rotations[foot])
                    rotations[foot]=(first*Rotation.from_rotvec((first.inv()*last).as_rotvec()*blend)).as_matrix()
                    poles[foot]=raw[knee][:3,3]*(1-blend)+poles[foot]*blend
            if motion:
                world=fk(frame);maximum=float('inf')
                for s in ('L','R'):
                    hip,knee,ankle=[world[f'Bip01 {s} {part}'][:3,3] for part in ('Thigh','Calf','Foot')]
                    reach=np.linalg.norm(knee-hip)+np.linalg.norm(ankle-knee)-.025
                    target=targets[f'Bip01 {s} Foot'];xy=np.linalg.norm(target[:2]-hip[:2])
                    assert xy<reach,(s,p,'horizontal leg reach')
                    allowed=target[2]+np.sqrt(reach*reach-xy*xy)-(hip[2]-frame['Bip01'][1][2])
                    maximum=min(maximum,allowed)
                softness=settings['reachBlendUnits']*blend
                current=frame['Bip01'][1][2]
                frame['Bip01'][1][2]=-softness*np.logaddexp(-current/softness,-maximum/softness)
            frame,limited=fit_pose_targets(frame,rig['bones'],fk,targets,poles,anatomical=True)
            assert not limited,(side,p,limited)
            world=fk(frame)
            for foot,rotation in rotations.items():
                parent=world[rig['bones'][foot]['parent']][:3,:3]
                frame[foot][0]=Rotation.from_matrix(parent.T@rotation).as_quat(scalar_first=True)
            if motion and blend<1:
                for limb in ('Thigh','Calf','Foot'):
                    for s in ('L','R'):
                        bone=f'Bip01 {s} {limb}';first=Rotation.from_quat(raw_frame[bone][0],scalar_first=True)
                        last=Rotation.from_quat(frame[bone][0],scalar_first=True)
                        frame[bone][0]=(first*Rotation.from_rotvec((first.inv()*last).as_rotvec()*blend)).as_quat(scalar_first=True)
            spine='Bip01 Spine1'
            lead=Rotation.from_euler('z',sign*settings['chestLeadDegrees']*np.sin(np.pi*p)**2,degrees=True).as_matrix()
            parent=world[rig['bones'][spine]['parent']][:3,:3]
            frame[spine][0]=Rotation.from_matrix(parent.T@lead@world[spine][:3,:3]).as_quat(scalar_first=True)
            frame['Bip01'][0]=Rotation.from_matrix(yaw@reference['Bip01'][:3,:3]).as_quat(scalar_first=True)
            samples.append((float(p*duration),frame))
        first=copy.deepcopy(pose) if not motion else gait_pose(motion['phase'])
        samples[0]=(0.,first)
        end=copy.deepcopy(pose) if not motion else gait_pose(motion['phase']+duration/motion['period'])
        end['Bip01'][0]=Rotation.from_matrix(Rotation.from_euler('z',sign*180,degrees=True).as_matrix()@reference['Bip01'][:3,:3]).as_quat(scalar_first=True)
        samples[-1]=(duration,end)
        result[side]=samples
    return result


def kneeling_full_turns(rig, vanilla, art):
    settings=json.loads((ROOT/'tools/animation_assets/full_turns.json').read_text())['kneeling']
    return planted_full_turns(rig,kneeling_pose(rig,vanilla,art),settings)


def moving_sneak_turns(rig, vanilla, forward_loops):
    """Phase-aware moving pivots: live gait above a flowing three-step plant."""
    profile=json.loads((ROOT/'tools/animation_assets/full_turns.json').read_text())
    fk=rig_fk(rig['bones']);stock=read_kf(vanilla)
    neutral=fk(sample_pose(tracks(stock),animation_keys(stock)['idle: start']))
    result={}
    for mode,(loop,offset) in forward_loops.items():
        spec=profile[mode];source=read_kf(loop);keys=animation_keys(source);channels=tracks(source)
        group=spec['referenceGroup'];a,b=keys[group+': loop start'],keys[group+': loop stop']
        mean_root=float(np.mean([sample_pose(channels,t)['Bip01'][1][2] for t in np.linspace(a,b,61)]))
        variants={side:[] for side in ('left','right')}
        for entry in spec['entryPhases']:
            raw=sample_pose(channels,a+(b-a)*entry);original=fk(raw);pose=copy.deepcopy(raw)
            pose['Bip01'][1]=np.array([0.,0.,spec['rootHeight']]);world=fk(pose)
            pose['Bip01 Pelvis'][1]-=world['Bip01'][:3,:3].T@(world['Bip01 Pelvis'][:3,3]*[1,1,0])
            front='L' if original['Bip01 L Foot'][1,3]>=original['Bip01 R Foot'][1,3] else 'R'
            leading='L' if original['Bip01 L Foot'][2,3]>original['Bip01 R Foot'][2,3] else 'R'
            art=copy.deepcopy(spec)
            if leading=='L':art['steps']={s:spec['steps']['L' if s=='R' else 'R'] for s in ('L','R')}
            targets={f'Bip01 {s} Foot':np.array([(-1 if s=='L' else 1)*spec['footWidth'],
                (1 if s==front else -1)*spec['footForward'],spec['ankleHeight']]) for s in ('L','R')}
            poles={f'Bip01 {s} Foot':np.array([(-1 if s=='L' else 1)*spec['footWidth'],40,35]) for s in ('L','R')}
            pose,limited=fit_pose_targets(pose,rig['bones'],fk,targets,poles,anatomical=True)
            assert not limited,(mode,'pivot stance reach',limited)
            world=fk(pose)
            for foot in targets:
                parent=world[rig['bones'][foot]['parent']][:3,:3]
                pose[foot][0]=Rotation.from_matrix(parent.T@neutral[foot][:3,:3]).as_quat(scalar_first=True)
            motion=dict(channels=channels,start=a,period=b-a,phase=entry,meanRoot=mean_root)
            for side,samples in planted_full_turns(rig,pose,art,motion).items():
                variants[side].append(dict(samples=samples,entryPhase=entry,
                    exitLoopPhase=float((entry+spec['durationSeconds']/(b-a))%1),
                    loopPeriod=b-a,leadingLeg=leading,steps=art['steps']))
        result[mode]=(variants,loop,offset)
    return result


def build_bank(vanilla):
    rig = json.loads(REFERENCE.read_text())
    defaults = json.loads((ROOT / 'tools/animation_assets/mixamo_walking_backward_trial.json').read_text())
    kneeling_art = json.loads((ROOT / 'tools/animation_assets/crouch_kneeling_trial.json').read_text())
    kneeling = kneeling_clips(rig, vanilla, kneeling_art)
    clips, summary = [], {}
    forward_loops={}
    directions = ('forward', 'back', 'right', 'left')
    inputs = [(direction, False) for direction in ('idle', *directions)]
    inputs.extend((direction, True) for direction in directions)
    for direction, running in inputs:
        mirror = direction == 'left'
        folder = SOURCE / 'run' if running else SOURCE
        source = folder / ('right' if mirror else direction)
        motion = np.load(source / 'motion.npz')
        skeleton = json.loads((source / 'skeleton.json').read_text())
        idle = direction == 'idle'
        if mirror:
            motion = mirrored_motion(motion, skeleton)
        if idle:
            assert np.allclose(motion['posed_joints'][0], motion['posed_joints'][-1])
            skeleton['fps'] = 1  # The source contains two identical poses. Hold for one second.
        clip = ('run' if running else '') + direction
        name = 'requiemcrouch' + clip
        art = dict(defaults, animationGroup=name, lastFrame=len(motion['root_positions'])-1,
                   fingerReferenceGroup='idle' if idle else 'sneak' + direction,
                   footPlant={'enabled': False}, stationary=idle, footsteps=not idle,
                   staticFingerPose=idle, sampleFps=60, groundSupportSampleFps=240)
        if not idle:
            art['footstepPhases'] = contact_phases(motion, skeleton['names'])
        if running:
            # A running stride has an airborne interval. Use one floor correction
            # for the cycle instead of pinning the lowest sole on every frame.
            art.pop('groundSupport')
            # Lift the chest above the hips; the neck absorbs most of the change in gaze.
            art.update(hipLeanDegrees=0, trunkLeanDegrees=-13, neckLeanDegrees=-6, headLeanDegrees=-3)
            if direction == 'forward':
                art['strideScale'] = 0.85
                art['softLanding'] = dict(advancePhase=.04, approachHeightScale=.54, pelvisDrop=4.)
            elif direction in ('left', 'right'):
                art['plantRunSoles'] = True
        data, report = build(motion, skeleton, rig, vanilla, art=art)
        if idle:
            data = kneeling[0]
            report['duration'] = kneeling_art['breathingSeconds']
        if direction=='forward':
            offset=(report['art_config']['footstepPhases']['L']-summary['forward']['footstep_phases']['L']) if running else 0
            forward_loops['sneakRunning' if running else 'sneakWalking']=(data,offset)
        velocity = report['native_ground_velocity']
        entrance = None
        if idle:
            idle_data = data
        elif direction in ('left', 'right') or (running and direction == 'back'):
            entrance = crouch_entrance(rig, vanilla, direction, running, idle_data, data, velocity)
        clips.append(prepend(entrance, data) if entrance else data)
        summary[clip] = dict(duration=report['duration'], velocity=velocity,
                             speed=float(np.linalg.norm(velocity)),
                             source='tools/animation_assets/crouch_kneeling_trial.json' if idle else source.relative_to(SOURCE).as_posix(),
                             footstep_phases=report['art_config'].get('footstepPhases', {}))
        if mirror:
            summary[clip]['mirrored'] = True
        if running:
            summary[clip]['walk_to_run_phase_offset'] = (
                summary[clip]['footstep_phases']['L'] - summary[direction]['footstep_phases']['L'])
        if direction in ('left', 'right'):
            # Sheathed third-person movement can use native forward/back even on pure A/D.
            # Counter the engine yaw only for those groups. Native strafing uses the raw clip.
            for base, sign in [('forward', 1), ('back', -1)]:
                yaw = (90 if direction == 'left' else -90) * sign
                turned, speed = compensate_native_turn(data, rig, yaw, .5, base == 'back')
                assert np.isclose(speed, summary[clip]['speed'])
                if entrance:
                    turned_intro, _ = compensate_native_turn(entrance, rig, yaw, .5, base == 'back')
                    turned = prepend(turned_intro, turned)
                clips.append(renamed(turned, name, name + base))
    clips.extend(kneeling[1:])
    clips.extend(rapid_stationary_clips(rig, vanilla, kneeling_art))
    clips.extend(pivot(rig, vanilla, side) for side in ('left', 'right'))
    clips.append(grounded_recovery(rig, vanilla, 'stop', 'requiemsprintstop', 4, 24, .60))
    # Console auditions start at ground contact; the installed Jump is independent.
    clips.append(grounded_recovery(rig, vanilla, 'landing-soft', 'rqlandsoft', 9, 33, 24/30))
    clips.append(grounded_recovery(rig, vanilla, 'landing-hard', 'rqlandhard', 17, 75, 58/30))
    full_turns, turn_metadata = source_turn_clips(rig, vanilla, kneeling_full_turns(rig,vanilla,kneeling_art), moving_sneak_turns(rig,vanilla,forward_loops))
    clips.extend(full_turns)
    result = compose(clips, .1)
    OUTPUT.write_bytes(result)
    OUTPUT.with_suffix('.yaml').write_text(blending_rules())
    write_standing_blends()
    (SOURCE / 'build.json').write_text(json.dumps(dict(clips=summary,
        source_turns=turn_metadata,
        sha256=hashlib.sha256(result).hexdigest()), indent=2)+'\n')
    from build_sneak_walk_turn import build as build_bent_walk_turn
    build_bent_walk_turn()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vanilla', required=True, type=Path)
    build_bank(parser.parse_args().vanilla.read_bytes())
