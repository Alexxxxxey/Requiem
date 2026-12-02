"""Fit the lateral dodge to the outgoing armed gait while keeping its ground trajectory."""
import math

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import rig_fk
from build_ground_carry import append_frame, cycle, foot_phase
from build_kimodo_run_animation import align, solve_leg_target
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, sample, tracks, unit

PHASES = 64
ENTRY_INTERVALS = 8
ROOT, PELVIS, SPINE = 'Bip01', 'Bip01 Pelvis', 'Bip01 Spine'
SIDES = ('L', 'R')
LEGS = {side: tuple(f'Bip01 {side} {part}' for part in ('Thigh','Calf','Foot','Toe0')) for side in SIDES}
LOWER = (ROOT, PELVIS, SPINE, *(n for chain in LEGS.values() for n in chain[:3]))
TRUNK = ('Bip01 Spine1', 'Bip01 Spine2', 'Bip01 Neck', 'Bip01 Head')


def sample_pose(channels, time, fk):
    pose = {n:sample(channels[n],time) for n in LOWER+TRUNK}
    world = fk({n:v[:2] for n,v in pose.items()})
    return pose, world


def sole_points(body, foot, toe):
    bind = np.array(body['bones'][foot]['world'])
    local = np.linalg.inv(bind)
    points = []
    for mesh in body.get('meshes',[]):
        if 'foot' in mesh['name'].lower():
            for index, weight in mesh['weights'].get(foot, []):
                if weight>.5:
                    points.append((local @ np.r_[mesh['vertices'][index],1])[:3])
    if not points:
        points.append((local @ np.array(body['bones'][toe]['world'])[:,3])[:3])
    return np.array(points)


def pitch(vector):
    return math.atan2(vector[2],np.linalg.norm(vector[:2]))


def smooth(value):
    t = np.clip(value,0,1)
    return t*t*(3-2*t)


def source_samples(dodge, group, fk, soles, fps=60):
    keys, ch = animation_keys(dodge), tracks(dodge)
    a,b = (keys[group+': '+key] for key in ('start','stop'))
    frames = []
    initial = {n:local_matrix(sample(ch[n],a))[:3,:3] for n in TRUNK}
    for t in np.linspace(a,b,round((b-a)*fps)+1):
        pose,w = sample_pose(ch,t,fk)
        trunk = {n:initial[n].T @ local_matrix(pose[n])[:3,:3] for n in TRUNK}
        legs = {}
        for side,(_,_,foot,toe) in LEGS.items():
            ankle = w[foot][:3,3]
            floor = ankle[2]+np.min(soles[side]@w[foot][2,:3])
            legs[side] = (ankle[:2]-w[PELVIS][:2,3],floor,pitch(w[toe][:3,3]-ankle))
        frames.append((t-a,w[ROOT][:3,3],w[PELVIS][:3,3],legs,trunk))
    return frames


def fitted_take(rows, offset, ref, foot_centers, hip_height, rest_pitch, source, soles):
    pose,world = ref
    h0 = world[PELVIS][:3,3]
    root_rot = world[ROOT][:3,:3]
    trunk_start = {n:local_matrix(pose[n])[:3,:3] for n in TRUNK}
    legs = {}
    for side,(thigh,calf,foot,toe) in LEGS.items():
        h,k,f,pad = (world[n][:3,3] for n in (thigh,calf,foot,toe))
        # The horizontal bend direction at knee height remains well defined
        # even when the ankle has crossed behind the other foot.
        bend = k-h-(f-h)*((k[2]-h[2])/(f[2]-h[2]))
        heading = unit(np.r_[bend[:2],0.])
        pad_dir = pad-f
        pitch_axis = unit(np.cross(pad_dir,[0.,0.,1.]))
        lift = np.array([frame[3][side][1] for frame in source])
        lift = np.maximum(0,lift-lift[0])
        release = smooth(np.maximum.accumulate(lift)/max(1e-6,lift.max()))
        legs[side] = (h,k,f,heading,pitch(pad_dir),pitch_axis,lift,release)
    for index,(t,root,hips,feet,trunk) in enumerate(source):
        frame = {n:list(v) for n,v in pose.items()}
        if index==0:
            frame[ROOT][1] = (0.,0.,world[ROOT][2,3])
            append_frame(rows,offset,frame)
            continue
        # Keep FBX root travel independent from leg facing and from the
        # particular foot that was lifted on the last running frame.
        settle = smooth(t/(source[-1][0]*.4))
        shift = hips-source[0][2]-(root-source[0][1])
        dz = hips[2]-source[0][2][2]+settle*(hip_height-h0[2])
        shift[2] = dz
        targets,rotations = {},{}
        for side,(thigh,calf,foot,toe) in LEGS.items():
            h,k,f,bend,p0,axis,lift,release = legs[side]
            xy,floor,angle = feet[side]
            first_xy,_,first_angle = source[0][3][side]
            p = p0 + settle*(rest_pitch[side]-p0) + angle-first_angle
            # Keep the horizontal toe vector on its original bearing at the
            # steepest part of the FBX toe-off.
            p = np.clip(p,-math.radians(82),math.radians(82))
            rotation = Rotation.from_rotvec(axis*(p-p0)).as_matrix()@world[foot][:3,:3]
            initial_floor = f[2]+np.min(soles[side]@world[foot][2,:3])
            z = lift[index]+(1-settle)*initial_floor-np.min(soles[side]@rotation[2,:])
            local_xy = f[:2]-h0[:2]
            # Preserve the supporting foot's offset until it leaves the floor.
            local_xy += release[index]*(foot_centers[side]-local_xy)+xy-first_xy
            target = np.r_[h0[:2]+shift[:2]+local_xy,z]
            # Leave a little flexion so interpolation through full extension
            # cannot flip the knee plane between two baked frames.
            reach = np.linalg.norm(h-k)+np.linalg.norm(k-f)-.25*smooth(t/.10)
            horizontal_sq = np.sum((target[:2]-h[:2]-shift[:2])**2)
            shift[2] = min(shift[2],z+math.sqrt(max(0,reach**2-horizontal_sq))-h[2])
            targets[side],rotations[side] = target,rotation
        frame[ROOT][1] = (*root[:2],world[ROOT][2,3]+shift[2])
        frame[PELVIS][1] = pose[PELVIS][1]+root_rot.T@np.r_[shift[:2],0.]
        for side,(thigh,calf,foot,_) in LEGS.items():
            h,k,f,bend = legs[side][:4]
            hip = h+shift
            knee,ankle,_ = solve_leg_target(hip,k+shift,f+shift,targets[side],1e-6,
                                            targets[side]+bend-(k+shift))
            parent = world[SPINE][:3,:3]
            for bone,rotation in (
                    (thigh,align(k-h,knee-hip)@world[thigh][:3,:3]),
                    (calf,align(f-k,ankle-knee)@world[calf][:3,:3]),
                    (foot,rotations[side])):
                frame[bone][0] = matrix_quaternion((parent.T@rotation).ravel())
                parent = rotation
        for n in TRUNK:
            frame[n][0] = matrix_quaternion((trunk_start[n] @ trunk[n]).ravel())
        append_frame(rows,offset+t,frame)


def build(body, families, dodge):
    fk = rig_fk(body['bones'])
    soles = {s:sole_points(body,foot,toe) for s,(_,_,foot,toe) in LEGS.items()}
    rest_pitch = {}
    for side,(_,_,foot,toe) in LEGS.items():
        rest_pitch[side] = pitch(np.array(body['bones'][toe]['world'])[:3,3]-
                                 np.array(body['bones'][foot]['world'])[:3,3])
    rows,keys = {},[]
    offset = 0.
    for direction in ('left','right'):
        source = source_samples(dodge,'requiemdodge'+direction,fk,soles)
        for kind, bank, pattern in families:
            group = pattern.format(direction)
            times,channels = animation_keys(bank),tracks(bank)
            start,a,b = (times[group+': '+key] for key in ('start','loop start','loop stop'))
            def reference(time):
                return sample_pose(channels,time,fk)
            loop = [reference(a+(b-a)*i/PHASES) for i in range(PHASES)]
            foot_centers = {side:np.mean([w[foot][:2,3]-w[PELVIS][:2,3] for _,w in loop],axis=0)
                      for side,(_,_,foot,_) in LEGS.items()}
            hip_height = np.median([w[PELVIS][2,3] for _,w in loop])
            label = 'requiemdodgestep'+kind+direction+': '
            keys.append((offset,label+'start'))
            entry = [reference(start+(a-start)*i/ENTRY_INTERVALS) for i in range(ENTRY_INTERVALS)]
            if kind=='carry':
                ready = reference(times['requiemgroundidle: start'])
                fitted_take(rows,offset,ready,foot_centers,hip_height,rest_pitch,source,soles)
                keys.extend([(offset,label+'stance'),(offset+source[-1][0],label+'endstance')])
                offset += source[-1][0]+.04
            for stage,poses in [('entry',entry),('phase',loop)]:
                for i,ref in enumerate(poses):
                    fitted_take(rows,offset,ref,foot_centers,hip_height,rest_pitch,source,soles)
                    keys.extend([(offset,label+f'{stage}{i:02d}'),
                                 (offset+source[-1][0],label+f'end{stage}{i:02d}')])
                    offset += source[-1][0]+.04
            # A Walk marker names exactly the same take as its supporting
            # foot's Run phase. Both speeds play the same motion from time zero.
            if kind.startswith('shield'):
                # Shield Walk and Run are independent captures with their own poses.
                keys.append((offset-.04,label+'stop'))
                continue
            walk = group.replace('run','walk')
            _,_,walk_plants = cycle(bank,walk)
            _,_,run_plants = cycle(bank,group)
            markers = {key:stamp for stamp,key in keys}
            for i in range(PHASES):
                phase = foot_phase(i/PHASES,walk_plants,run_plants)
                take = math.floor(phase*PHASES+.5)%PHASES
                for edge in ('','end'):
                    stamp = markers[label+f'{edge}phase{take:02d}']
                    keys.append((stamp,label+f'{edge}walkphase{i:02d}'))
            keys.append((offset-.04,label+'stop'))
    return encode_sequence(rows,sorted(keys))
