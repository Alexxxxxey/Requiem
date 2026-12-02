"""Retarget the mirrored Mixamo sword strafe to the one-handed standing carry."""
import json
import math

import numpy as np
from scipy.interpolate import PchipInterpolator

from bake_furniture_contacts import fit_pose_targets
from build_kimodo_run_animation import align
from build_surface_swim import CHAIN, ROOT, local_matrix, matrix_quaternion, unit
from build_swim_thrust import axis_rotation

SOURCE = ROOT/'docs/assets/sword_strafe_20261130/source'
# Zero-based source frames with a planted sole; the last sample repeats the first.
SUPPORT = {'L': (1, 4), 'R': (10, 13)}
SEAM = 10
PERIOD = 20
# The mirrored pose faces left of the actor's forward axis.
FORWARD_TURN = math.radians(-15)


def contacts(reverse):
    return {('left' if side=='L' else 'right'):
            ((SEAM-last if reverse else first-SEAM) % PERIOD)/PERIOD
            for side,(first,last) in SUPPORT.items()}


def planted_guard(stance, ready, right_cycle):
    """Settle the last source frame before right touchdown onto both soles."""
    bones,fk,fixed,rest = stance
    take = right_cycle[-round(len(right_cycle)/PERIOD)]
    stride = fk({n:v[:2] for n,v in take.items()})
    pose = {n:list(v[:2]) for n,v in ready.items()}
    standing = fk(pose)
    up = np.array((0.,0.,1.))
    def hip_line(world):
        return world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
    idle_axis, stride_axis = hip_line(standing), hip_line(stride)
    yaw = .2*(math.atan2(stride_axis[1],stride_axis[0])-math.atan2(idle_axis[1],idle_axis[0]))
    # The thighs branch from Spine. Unwind the turn over the two joints
    # above that branch to retain the idle gaze and low weapon carry.
    parent = standing['Bip01'][:3,:3]
    for joint,weight in zip(CHAIN[1:5],(1.,1.,.5,0.)):
        rotation = axis_rotation(up,yaw*weight)@standing[joint][:3,:3]
        pose[joint][0] = matrix_quaternion((parent.T@rotation).ravel())
        parent = rotation
    world = fk(pose)
    hip_shift = np.mean([world['Bip01 '+s+' Thigh'][:3,3]-stride['Bip01 '+s+' Thigh'][:3,3]
                         for s in ('L','R')],axis=0)
    targets,poles,soles = {},{},{}
    heights = []
    for side in ('L','R'):
        thigh,foot,toe = ('Bip01 '+side+' '+j for j in ('Thigh','Foot','Toe0'))
        hip,ankle = (stride[j][:3,3] for j in (thigh,foot))
        target = ankle+hip_shift
        target[2] = rest[foot][2,3]
        targets[foot] = target
        # Keep the front knee and toes facing ahead in guard. The rear foot
        # opens slightly; it need not point along the direction of travel.
        heading = axis_rotation(up,math.radians(22 if side=='L' else 0))[:,1]
        poles[foot] = target+35*heading
        old = rest[toe][:3,3]-rest[foot][:3,3]
        toe_turn = math.atan2(heading[1],heading[0])-math.atan2(old[1],old[0])
        soles[foot] = axis_rotation(up,toe_turn)@rest[foot][:3,:3]
        # With bone lengths fixed, reproducing the stride's hip-to-ankle
        # distance also reproduces its knee angle. Both legs share one pelvis.
        h = world[thigh][:3,3]
        reach = np.linalg.norm(ankle-hip)
        horizontal = np.linalg.norm((target-h)[:2])
        heights.append(target[2]+math.sqrt(reach**2-horizontal**2)-h[2])
    pelvis = 'Bip01 Pelvis'
    pose[pelvis][1] = pose[pelvis][1]+standing['Bip01'][:3,:3].T@(up*np.mean(heights))
    pose,limited = fit_pose_targets(pose,bones,fk,targets,poles,anatomical=True)
    assert not limited, 'stationary strafe stance beyond reach'
    world = fk(pose)
    for foot,rotation in soles.items():
        pose[foot][0] = matrix_quaternion((world[bones[foot]['parent']][:3,:3].T@rotation).ravel())
    # Leave room between the relaxed open fingers and the outside of the thigh.
    arm = 'Bip01 L UpperArm'
    lift = axis_rotation(np.array((0.,1.,0.)),math.radians(11))
    parent = world[bones[arm]['parent']][:3,:3]
    pose[arm][0] = matrix_quaternion((parent.T@lift@world[arm][:3,:3]).ravel())
    return bones,fk,{n:pose[n] for n in (*fixed,*CHAIN[3:5],arm)},fk(pose)


def running_cycle(stance, ready, free_arm, fit_hand, distance, count, *, rightward):
    bones, fk, _, rest = stance
    names = json.loads((SOURCE/'skeleton.json').read_text())['names']
    with np.load(SOURCE/'motion.npz') as motion:
        # In the sampler +X is anatomical left. Swapping sides and retaining
        # that X as game-right mirrors the capture once into a right-leading run.
        points = motion['posed_joints'][:,:,[0,2,1]].copy()
        foot_forward = {donor:(motion['global_rot_mats'][:,names.index(donor+'Foot'),:,2])[:,[0,2,1]].copy()
                        for donor in ('Right','Left')}
    assert len(points)==PERIOD+1
    hips = points[:,names.index('Hips')]
    travel = hips[-1]-hips[0]
    points -= hips[0].copy()
    assert travel[0]>2 and np.linalg.norm(travel[1:])<.001
    points[-1] = points[0]+travel
    scale_x = distance/travel[0]
    by_side = {'L':'Right','R':'Left'}
    contact_heights,foot_heading = {},{}
    for side, donor in by_side.items():
        a,b = SUPPORT[side]
        foot = points[:,names.index(donor+'Foot')]
        foot[a:b+1] = foot[a:b+1].mean(axis=0)
        contact_heights[side] = foot[a,2]
        facing = foot_forward[donor]
        facing[a:b+1] = facing[a:b+1].mean(axis=0)
        foot_heading[side] = PchipInterpolator(np.arange(-2,PERIOD+3),
            np.concatenate((facing[-3:-1],facing,facing[1:3])),axis=0)
    # Interpolate in world space so that flat support intervals stay flat;
    # neighbours from the preceding and following cycles close the seam.
    wrapped = np.concatenate((points[-3:-1]-travel,points,points[1:3]+travel))
    curve = PchipInterpolator(np.arange(-2,PERIOD+3),wrapped,axis=0)
    root_rot = rest['Bip01'][:3,:3]
    base_pose = {n:values[:2] for n,values in ready.items()}
    standing = fk(base_pose)
    native_hip = np.mean([rest['Bip01 '+s+' Thigh'][:3,3] for s in by_side],axis=0)
    native_ground = np.mean([rest['Bip01 '+s+' Foot'][2,3] for s in by_side])
    source_ground = np.mean(list(contact_heights.values()))
    native_length = sum(np.linalg.norm(rest['Bip01 R '+a][:3,3]-rest['Bip01 R '+b][:3,3])
                        for a,b in (('Thigh','Calf'),('Calf','Foot')))
    # The leading leg is in flight at frame zero, with its original bone lengths.
    source_length = sum(np.linalg.norm(points[0,names.index('Left'+a)]-points[0,names.index('Left'+b)])
                        for a,b in (('UpLeg','Leg'),('Leg','Foot')))
    scale = native_length/source_length
    source_spine = ('Hips','Spine','Spine1','Spine2','Neck','Head')
    up = np.array([0.,0.,1.])
    turn_forward = axis_rotation(up,FORWARD_TURN)
    arm_sweep = points[:,names.index('RightForeArm'),1]-points[:,names.index('RightArm'),1]
    mean_sweep = (arm_sweep.max()+arm_sweep.min())/2

    def beat(frame):
        joints = curve(frame % PERIOD)
        sweep = joints[names.index('RightForeArm'),1]-joints[names.index('RightArm'),1]
        return np.clip(2*(sweep-mean_sweep)/np.ptp(arm_sweep),-1,1)

    result = []
    for k in range(count):
        frame = (SEAM+k*PERIOD/count) % PERIOD
        sample = curve(frame)
        p = dict(zip(names,sample))
        linear = frame/PERIOD*travel
        def mapped(point):
            return np.array([(point[0]-linear[0])*scale_x,
                             native_hip[1]+point[1]*scale,
                             native_ground+(point[2]-source_ground)*scale])

        pose = {n:list(v) for n,v in ready.items()}
        hip_line = p['LeftUpLeg']-p['RightUpLeg']
        shoulder_line = p['LeftArm']-p['RightArm']
        hip_yaw = math.atan2(hip_line[1],hip_line[0])+FORWARD_TURN
        chest_yaw = math.atan2(shoulder_line[1],shoulder_line[0])+FORWARD_TURN
        phase = k/count
        if rightward:
            # Open the chest toward travel as the leading foot reaches out.
            chest_yaw -= math.radians(20 + 10*math.cos(math.tau*(phase-.76)))
        parent_rot = root_rot
        for i,(joint,child) in enumerate(zip(CHAIN[1:-1],CHAIN[2:])):
            # Aim each vertebra at the captured next joint. The head, shoulders
            # and pelvis must travel over the planted foot together.
            yaw = hip_yaw if i<2 else chest_yaw
            neutral = axis_rotation(up,yaw)
            bind_segment = standing[child][:3,3]-standing[joint][:3,3]
            segment = turn_forward@(p[source_spine[i+1]]-p[source_spine[i]])
            desired = align(neutral@bind_segment,segment)@neutral@standing[joint][:3,:3]
            if joint=='Bip01 Neck':
                # The crouched donor thrusts the neck sideways. Redistribute
                # the turn up the neck but retain the captured shoulder sockets.
                captured = desired
                turn = axis_rotation(up,.60*chest_yaw)
                rest_axis = turn@unit(bind_segment)
                desired = align(rest_axis,.85*rest_axis+.15*unit(segment))@turn@standing[joint][:3,:3]
                for side in by_side:
                    clavicle = 'Bip01 '+side+' Clavicle'
                    attachment = desired.T@captured@local_matrix(ready[clavicle])[:3]
                    pose[clavicle][:2] = [matrix_quaternion(attachment[:,:3].ravel()),attachment[:,3]]
            pose[joint][0] = matrix_quaternion((parent_rot.T@desired).ravel())
            parent_rot = desired
        head = 'Bip01 Head'
        pose[head][0] = matrix_quaternion((parent_rot.T@axis_rotation(up,.20*chest_yaw)@standing[head][:3,:3]).ravel())
        world = fk({n:v[:2] for n,v in pose.items()})
        socket_center = (world['Bip01 L Thigh'][:3,3]+world['Bip01 R Thigh'][:3,3])/2
        root_delta = mapped((p['LeftUpLeg']+p['RightUpLeg'])/2)-socket_center
        if rightward:
            # Let the hips catch the right foot just before and through landing.
            root_delta[0] += 2.5*(1+math.cos(math.tau*(phase-.96)))
        targets,poles,foot_rotations = {},{},{}
        for side,donor in by_side.items():
            foot = 'Bip01 '+side+' Foot'
            knee,ankle,toe = (p[donor+j] for j in ('Leg','Foot','ToeBase'))
            target = mapped(ankle)
            if side=='R':
                target[1] += 2.
            else:
                # As the rear foot crosses the planted right foot, carry part
                # of that lateral reach behind the more forward-facing hips.
                cross = max(0.,(ankle[0]-p['LeftFoot'][0])*scale_x)
                target[1] += .70*math.sin(FORWARD_TURN)*cross**2/(cross+8.)
            lift = max(0.,(ankle[2]-contact_heights[side])*scale)
            target[2] = rest[foot][2,3]+lift
            heading = turn_forward@foot_heading[side](frame)
            neutral_toes = rest['Bip01 '+side+' Toe0'][:3,3]-rest[foot][:3,3]
            yaw = math.atan2(-heading[0],heading[1])-math.atan2(-neutral_toes[0],neutral_toes[1])
            pitch = math.atan2(toe[2]-ankle[2],np.linalg.norm((toe-ankle)[:2]))
            pitch = np.clip(pitch+math.radians(28),-.30,.30)*min(1,lift/5)
            turn = axis_rotation(up,yaw)@axis_rotation(np.array([1.,0.,0.]),pitch)
            foot_rotations[foot] = turn@rest[foot][:3,:3]
            target[2] += max(0.,neutral_toes[2]-(turn@neutral_toes)[2]-lift)
            targets[foot] = target
            # Turn the knee's bending plane while retaining the captured footprint.
            # At knee height the horizontal offset from the hip–ankle line gives
            # the bend heading even when the leg reaches far out to the side.
            hip = p[donor+'UpLeg']
            fraction = (knee[2]-hip[2])/(ankle[2]-hip[2])
            bend = mapped(knee)-mapped(hip+fraction*(ankle-hip))
            poles[foot] = target+turn_forward@bend
            hip_pos = world['Bip01 '+side+' Thigh'][:3,3]
            horizontal = (target-hip_pos-root_delta)[:2]
            root_delta[2] = min(root_delta[2],target[2]+math.sqrt((native_length-.12)**2-horizontal@horizontal)-hip_pos[2])
        pelvis = 'Bip01 Pelvis'
        pose[pelvis][1] = base_pose[pelvis][1]+root_rot.T@root_delta
        solved,limited = fit_pose_targets({n:v[:2] for n,v in pose.items()},bones,fk,targets,poles,anatomical=True)
        assert not limited, ('sword strafe out of reach',frame)
        legs = fk(solved)
        for side in by_side:
            for joint in ('Thigh','Calf'):
                n = 'Bip01 '+side+' '+joint
                pose[n][0] = solved[n][0]
            foot = 'Bip01 '+side+' Foot'
            pose[foot][0] = matrix_quaternion((legs[bones[foot]['parent']][:3,:3].T@foot_rotations[foot]).ravel())
        if rightward:
            # The sword elbow trails the reaching right leg and comes through on support.
            swing = math.cos(math.tau*(phase-.19))
            follow = math.cos(math.tau*(phase-.27))
        else:
            swing,follow = beat(frame),beat(frame-1.6)
        pose.update(free_arm(k/count))
        fit_hand(pose,world['Bip01 R Clavicle'][:3,:3],swing,follow)
        result.append(pose)
    return result
