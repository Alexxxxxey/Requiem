"""Fit a one-handed grip to the existing jumps and author lateral takeoffs from the armed gaits."""
import argparse
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from build_armed_crouch import armed_clip
from build_female_locomotion_pack import compose
from build_ground_carry import ARM, CHAIN, ROOT, append_frame, bank_for
from build_shield_strafe import BODIES as SHIELD_BODIES
from build_swim_thrust import axis_rotation
from shield_spine import SPINE, fit_gait, heading
from build_standing_dodge import BODIES
from build_surface_swim import animation_keys, direction_frame, encode_sequence, local_matrix, matrix_quaternion, read_kf, sample, tracks, unit
from standing_dodge_strafe import (LEGS, PELVIS, fitted_take, pitch, sample_pose,
                                    sole_points, source_samples)

DONORS = {'standing':'standing', 'walk':'walking', 'forward':'running', 'back':'backward'}
MARKERS = ('start','apex','land','stop')


def gait_jump(bank, name, carry, gait, direction, body, tuck, tuck_name='requiemjumpstanding', shield=None):
    fk = rig_fk(body['bones'])
    soles = {s:sole_points(body,foot,toe) for s,(_,_,foot,toe) in LEGS.items()}
    keys = animation_keys(carry)
    channels = tracks(carry)
    start, end = (keys[gait+': loop '+marker] for marker in ('start','stop'))
    # Start in double support, retaining the actual foot bearings and the
    # lead of this gait. Drop the ground loop's accumulated horizontal travel.
    def reference(t):
        pose,_ = sample_pose(channels,t,fk)
        pose['Bip01'][1] = (0.,0.,pose['Bip01'][1][2])
        return pose,fk({n:v[:2] for n,v in pose.items()})

    phases = np.linspace(start,end,48,endpoint=False)
    cycle = [reference(t) for t in phases]
    def offsets(world):
        return {s:world[foot][:3,3]-world[PELVIS][:3,3] for s,(_,_,foot,_) in LEGS.items()}

    centers = {s:np.mean([offsets(w)[s][:2] for _,w in cycle],axis=0) for s in LEGS}
    def support_cost(ref):
        _,w = ref
        floor = [w[foot][2,3]+min(soles[s] @ w[foot][2,:3]) for s,(_,_,foot,_) in LEGS.items()]
        spread = sum(np.linalg.norm(offsets(w)[s][:2]-centers[s]) for s in LEGS)
        return abs(floor[0]-floor[1])+.25*spread

    support = min(range(len(cycle)),key=lambda i:support_cost(cycle[i]))
    ref = cycle[support]
    landing_offsets = {}
    if direction in ('left','right'):
        # Remove the gait's accumulated root travel. Reach the footprint that
        # will carry the character on the first grounded locomotion update.
        _, plant = reference(keys[gait+': '+direction+' plant'])
        for side,(_,_,foot,_) in LEGS.items():
            landing_offsets[side] = plant[foot][:2,3]-ref[1][PELVIS][:2,3]-centers[side]
    rest = {s:pitch(ref[1][toe][:3,3]-ref[1][foot][:3,3]) for s,(_,_,foot,toe) in LEGS.items()}
    # Preserve the standing jump's compression and both feet's vertical
    # timing. Open the leading foot slightly in the direction of travel.
    # No planar root displacement is baked into the airborne take.
    beats = animation_keys(bank)
    times = [beats[name+': '+key] for key in MARKERS]
    tuck_beats = animation_keys(tuck)
    tuck_times = [tuck_beats[tuck_name+': '+key] for key in MARKERS]
    # Walking compresses the donor clock. Sample the reaching knees finely
    # enough to preserve their bearing between the baked IK solutions.
    fps = 120 if landing_offsets else 60
    if name=='requiemjumpwalk' and landing_offsets and shield is None:
        # The reaching knee nearly straightens as the mirrored walk lands.
        fps = 240
    data = source_samples(tuck,tuck_name,fk,soles,fps)
    flight = []
    lateral = -1 if direction=='left' else 1
    for t,root,hips,legs,trunk in data:
        stamp = np.interp(t,tuck_times,times)
        opening = np.sin(np.pi*np.clip(t/tuck_times[2],0,1))**2
        feet = {}
        for side in LEGS:
            if direction in ('left','right'):
                # The standing donor lands on the left. Lead toward the destination.
                leading = side==direction[0].upper()
                _,height,angle = legs['L' if leading else 'R']
                xy = np.array([lateral*(4 if leading else -2)*opening,0.])
                progress = np.clip((t-tuck_times[1])/(tuck_times[2]-tuck_times[1]),0.,1.)
                xy += landing_offsets[side]*progress**2*(3-2*progress)
            else:
                xy,height,angle = legs[side]
                # Keep the sagittal stride of the take while retaining the
                # shield gait's stance width. The capsule supplies travel.
                xy = np.array([0., .65*(xy[1]-data[0][3][side][0][1])])
            feet[side] = (xy,height,angle)
        flight.append((stamp,np.array([0.,0.,root[2]]),np.array([0.,0.,hips[2]]),feet,trunk))
    fitted = {}
    fitted_take(fitted,0.,ref,centers,ref[1][PELVIS][2,3],rest,flight,soles)
    if shield is not None:
        group = name+(direction if direction in ('left','right') or name=='requiemjumpwalk' and direction=='back' else '')+'shield'
        return shield_pose(fitted,shield,gait,phases[support]-start,body,flight,times,group)
    rows = {n:[list(channel) for _,channel in track] for n,track in tracks(bank).items()}
    rows.update(fitted)
    group = name+direction
    return read_kf(encode_sequence(rows,[(t,group+': '+k) for t,k in zip(times,MARKERS)]))


def shield_pose(fitted, front, gait, ground_phase, body, flight, markers, group):
    """Keep both grips in their ground pose and let the shoulders balance the jump."""
    fk = rig_fk(body['bones'])
    bind = {n:np.array(body['bones'][n]['world'])[:3,:3] for n in SPINE}
    front_name = 'requiemshieldfront'+gait.removeprefix('requiemgroundshield')
    takeoff = animation_keys(front)[front_name+': loop start']+ground_phase
    arms = {n:sample(c,takeoff) for n,c in tracks(front).items()}
    channels = {n:[(1,k) for k in row] for n,row in fitted.items()}
    initial = {n:sample(c,0) for n,c in channels.items()}
    start = fk({n:v[:2] for n,v in (initial|arms).items()})
    chest = 'Bip01 Spine2'
    rest_ribs = start[chest][:3,:3] @ bind[chest].T
    lateral_axis, forward_axis = np.eye(3)[:2]
    result = {}
    for t,*_ in flight:
        pose = {n:sample(c,t) for n,c in channels.items()}
        world = fk({n:v[:2] for n,v in pose.items()})
        ribs, neck = fit_gait(pose,world,bind,heading(rest_ribs))
        pose.update({n:list(v) for n,v in arms.items() if n not in SPINE})
        phase = np.interp(t,markers,[0.,.5,1.,1.5])
        swing = np.sin(2*np.pi*phase)
        opening = np.sin(np.pi*min(phase,1.))**2
        # The front knee passes the lowered sword again as it absorbs contact.
        start_time, apex, land, stop = markers
        room = np.interp(t,[start_time,apex,land+.7*(stop-land),stop],[0.,1.,1.,0.])
        room = room*room*(3.-2.*room)
        chest_delta = ribs @ rest_ribs.T
        for side in ('R','L'):
            clav,upper = ('Bip01 '+side+' '+part for part in ('Clavicle','UpperArm'))
            shoulder = chest_delta @ start[clav][:3,:3]
            pose[clav][0] = matrix_quaternion((neck.T @ shoulder).ravel())
            pitch = np.deg2rad(14 if side=='R' else -8)*swing
            spread = np.deg2rad(-10 if side=='R' else 12)*opening
            turn = axis_rotation(lateral_axis,pitch) @ axis_rotation(forward_axis,spread)
            if side=='R':
                clearance = 13*room
                if gait=='requiemgroundshieldwalkleft':
                    # The trailing knee passes the sword as the second foot settles.
                    settle = np.clip((t-land)/(stop-land),0.,1.)
                    clearance += 8*np.sin(np.pi*settle)**2
                turn = axis_rotation(forward_axis,np.deg2rad(-clearance)) @ turn
            arm = turn @ chest_delta @ start[upper][:3,:3]
            pose[upper][0] = matrix_quaternion((shoulder.T @ arm).ravel())
        append_frame(result,t,pose)
    return encode_sequence(result,[(t,group+': '+k) for t,k in zip(markers,MARKERS)])


def shield_jumps(meshes, rig):
    folder = ROOT/'Animations'/rig
    body = json.loads((ROOT/'docs/assets'/SHIELD_BODIES[rig]).read_text())
    front,straight,sideways = (bank_for(folder/(name+'.kf')) for name in
                              ('requiem_shield_front','requiem_shield_ground','requiem_shield_strafe'))
    sources = {g:bank_for(ROOT/'Animations/xbase_anim'/f'zz_requiem_{f}_jump.kf') for g,f in DONORS.items()}
    native = bank_for(meshes/('xbase_animkna.kf' if rig=='xbase_animkna' else 'xbase_anim.kf'))
    jog = bank_for(ROOT/'Animations/xbase_anim/zz_requiem_directional_run.kf')
    clips = []
    for family,directions in (('standing',('idle',)),('walk',('forward','back','left','right')),
                              ('forward',('forward','left','right')),('back',('back',))):
        for d in directions:
            lateral = d in ('left','right')
            donor = 'standing' if lateral else 'back' if d=='back' else family
            gait = 'requiemgroundshield'+('' if d=='idle' else 'walk' if family=='walk' else 'run')+d
            ground = sideways if lateral else straight
            if family=='forward' and d=='forward':
                ground,gait = native,'runforward1h'
            elif family=='back':
                ground,gait = jog,'requiemjogback'
            clips.append(gait_jump(sources[family],'requiemjump'+family,ground,
                                   gait,d,body,sources[donor],'requiemjump'+donor,front))
    return compose(clips,.1)


def jump_sword_arm(ready):
    """Recover the elbow hinge from the low guard and follow the captured arm swing."""
    upper,elbow,wrist = ARM[1:]
    upper_axis,fore_axis = (unit(ready[n][1]) for n in (elbow,wrist))
    bent = local_matrix(ready[elbow])[:3,:3]
    hinge = unit(np.cross(upper_axis,bent @ fore_axis))
    rest_angle = np.arccos(np.clip(upper_axis @ bent @ fore_axis,-1.,1.))
    straight = axis_rotation(hinge,-rest_angle) @ bent
    bend_plane = direction_frame(upper_axis,bent @ fore_axis)

    def fit(pose,name):
        donor = local_matrix(pose[elbow])[:3,:3]
        lower_axis = donor @ fore_axis
        angle = np.arccos(np.clip(upper_axis @ lower_axis,-1.,1.))
        bend = axis_rotation(hinge,angle) @ straight
        shoulder = direction_frame(upper_axis,lower_axis) @ bend_plane.T
        # Open the running elbow around the shoulder-to-hand line. The back
        # jump brings the hilt across the chest and needs a little pronation.
        back = name=='requiemjumpback'
        swivel = 40 if back else 18 if name.startswith('requiemjumpforward') else 0
        reach = unit(pose[elbow][1]+donor @ pose[wrist][1])
        shoulder = axis_rotation(reach,np.radians(swivel)) @ shoulder
        arm = local_matrix(pose[upper])[:3,:3] @ shoulder
        if swivel:
            bend = bend @ axis_rotation(fore_axis,np.radians(26 if back else 12))
            # Give the bare forearm room beside the ribs as the runner tucks.
            parent = np.eye(3)
            for bone in (*CHAIN[:-1], ARM[0]):
                parent = parent @ local_matrix(pose[bone])[:3,:3]
            outward = axis_rotation(parent.T @ np.array((0.,1.,0.)),np.radians(-9 if back else -11))
            arm = outward @ arm
        return matrix_quaternion(arm.ravel()),matrix_quaternion(bend.ravel()),ready[wrist][0]
    return fit


def build(meshes, rig):
    base = ROOT/'Animations/xbase_anim'
    banks = {g:bank_for(base/f'zz_requiem_{filename}_jump.kf') for g,filename in DONORS.items()}
    stock = bank_for(meshes/(rig+'.kf'))
    t = animation_keys(stock)['idle1h: start']
    grip = {n:sample(track,t) for n,track in tracks(stock).items()
            if n.startswith('Bip01 R Finger') or n=='Weapon Bone'}
    carry = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
    idle = animation_keys(carry)['requiemgroundidle: start']
    fit = jump_sword_arm({n:sample(c,idle) for n,c in tracks(carry).items() if n in ARM})
    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    clips = []
    for group,bank in banks.items():
        name = 'requiemjump'+group
        clips.append(armed_clip(bank,name,grip,fit))
        if group in ('walk','forward'):
            for direction in ('left','right'):
                gait = 'requiemground'+('walk' if group=='walk' else 'run')+direction
                side = gait_jump(bank,name,carry,gait,direction,body,banks['standing'])
                clips.append(armed_clip(side,name+direction,grip,fit))
    return compose(clips,.1)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--shield',action='store_true',help='build directional sword-and-shield jumps')
    args=parser.parse_args()
    for rig in (SHIELD_BODIES if args.shield else BODIES):
        target=ROOT/'Animations'/rig/('requiem_shield_jump.kf' if args.shield else 'requiem_armed_jump.kf')
        data=shield_jumps(args.meshes,rig) if args.shield else build(args.meshes,rig)
        if args.check:
            assert target.read_bytes()==data,target
        else:
            target.write_bytes(data)
        print(target,len(data),flush=True)
