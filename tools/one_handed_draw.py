"""Fit the player’s one-handed equip to the belt, hand and grounded ready pose."""
import json
import math

import numpy as np
from scipy.optimize import least_squares

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_dive_swim_transition import interpolate
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, rotate_joint, sample, tracks, unit
from build_swim_thrust import axis_rotation, without_wrist_roll
from build_ground_carry import ARM, BODIES, ROOT, Z, append_frame, bank_for


# Common one-handed hip attachment, measured in the pelvis frame on the three
# Weapon Sheathing skeletons. The held and sheathed meshes use the same origin.
ONE_HAND_SHEATH = np.array([
    [-.622598,-.770273, .138025, 9.777295],
    [ .772901,-.632888,-.045568, 6.011143],
    [ .122454, .078309, .989380,11.123575],
    [0.,0.,0.,1.],
])


SHEATH_BONES = tuple('Bip01 '+kind+'OneHand' for kind in ('LongBlade','ShortBlade','Blunt','Axe'))


def sheath_tracks(pose, mount):
    values = [matrix_quaternion(mount[:3,:3].ravel()),mount[:3,3],(1.,)]
    for n in SHEATH_BONES:
        pose[n] = values


def build_draw_belt(rig, draw):
    """Use the equip clock for the scabbard and the original gait clock for the legs."""
    carry = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
    period = math.ceil(max(animation_keys(carry).values()))+1
    rows = {}
    for n,channels in tracks(carry).items():
        if n in ('Bip01','Bip01 Pelvis','Bip01 Spine') or any(part in n for part in ('Thigh','Calf','Foot','Toe','Tail')):
            rows[n] = [list(keys) for _,keys in channels]
    # OpenMW's per-controller cycle repeats the complete gait bank for every
    # belt position. The lower-body keys are stored once, as in the furniture banks.
    cycles = {n:period for n in rows}
    keys = []
    channels = tracks(draw)
    duration = animation_keys(draw)['requiemsworddraw: stop']
    for percent in range(101):
        time = period*percent
        pose = {n:sample(channels[n],duration*percent/100.) for n in SHEATH_BONES}
        append_frame(rows,time,pose)
        append_frame(rows,time+period-.01,pose)
        group = 'rqdrawbelt'+str(percent)
        keys.extend(((time,group+': start'),(time+period,group+': stop')))
    return encode_sequence(rows,keys,cycles)


def fit_draw_arm(pose, world, palm, frame, neutral, grip, contact, pull, previous):
    """Two-bone reach with the palm wrapped around the shaft and the elbow free to swivel."""
    upper,lower,hand = ARM[1:]
    a,k,f = [world[n][:3,3] for n in (upper,lower,hand)]
    l1,l2 = np.linalg.norm(k-a),np.linalg.norm(f-k)
    axis = unit(pose[hand][1])
    forward = unit(.25*(neutral.T @ axis)+.75*palm)

    hint = math.radians(-130.+190.*pull)*contact
    def solve(angles):
        roll,orbit = angles
        rot = frame[:3,:3] @ axis_rotation(np.array((0.,1.,0.)),roll) @ grip[:3,:3].T
        wrist = frame[:3,3]-rot @ grip[:3,3]
        delta = wrist-a
        u = unit(delta)
        d = np.clip(np.linalg.norm(delta),abs(l1-l2)+.03,l1+l2-.03)
        along = (l1*l1-l2*l2+d*d)/(2.*d)
        radial = unit(np.cross(u,Z))
        radial = math.cos(orbit)*radial+math.sin(orbit)*np.cross(u,radial)
        elbow = a+u*along+radial*math.sqrt(max(0.,l1*l1-along*along))
        return rot,wrist,elbow, np.linalg.norm(delta)-d
    chest = world['Bip01 Spine2'][:3,3]
    across = unit((a-world['Bip01 L UpperArm'][:3,3])[:2])
    ahead = np.array((-across[1],across[0]))
    def clearance(point):
        ray = point[:2]-chest[:2]
        return max(0.,1.-math.hypot((ray@across)/12.5,(ray@ahead)/11.5))
    def residual(angles):
        rot,wrist,elbow,over = solve(angles)
        direction = unit(wrist-elbow)
        return np.r_[direction-rot@forward, .22*over,
                      .16*max(0.,elbow[2]-a[2]+5.),
                     .18*max(0.,12.-elbow[1]),.16*max(0.,a[0]-elbow[0]),
                     2.*clearance(.7*elbow+.3*a),2.*clearance(.6*elbow+.4*wrist),
                     .014*(elbow-(a+np.array((10.,12.,-9.)))),
                     .12*(angles[0]-hint), .18*(angles-previous)]
    width = .20+.26*pull
    lo,hi = hint-width,hint+width
    seed = np.array((np.clip(previous[0],lo+.001,hi-.001),previous[1]))
    angles = least_squares(residual,seed,bounds=([lo,-np.inf],[hi,np.inf]),max_nfev=32).x
    rot,wrist,elbow,_ = solve(angles)
    return rot,wrist,elbow,angles


def build_draw(meshes, rig):
    """Bake the native equip interval from the hip socket into the low guard."""
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    native = bank_for(meshes/(stock+'.kf'))
    carry = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
    keys = animation_keys(native)
    start,attach,end = (keys['weapononehand: equip '+k] for k in ('start','attach','stop'))
    ch = tracks(native)
    idle_time = animation_keys(carry)['requiemgroundidle: start']
    ready = {n:sample(c,idle_time) for n,c in tracks(carry).items()}
    bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    fk = rig_fk(bones)
    hand_bind = np.array(bones[ARM[-1]]['world'])
    knuckle = np.array(bones['Bip01 R Finger1']['world'])[:3,3]
    palm_local = hand_bind[:3,:3].T @ unit(knuckle-hand_bind[:3,3])
    initial = fk({n:sample(c,start)[:2] for n,c in ch.items()})
    final = fk({n:v[:2] for n,v in ready.items()})
    feet = ('Bip01 R Foot','Bip01 L Foot')
    knee_directions = {}
    for foot in feet:
        calf = bones[foot]['parent']
        thigh = bones[calf]['parent']
        directions = []
        for standing in (initial,final):
            h,k,f = [standing[n][:3,3] for n in (thigh,calf,foot)]
            axis = unit(f-h)
            directions.append(unit(k-h-axis*((k-h)@axis)))
        knee_directions[foot] = directions

    def smooth(u):
        u = np.clip(u,0.,1.)
        return u*u*(3.-2.*u)

    rest = dict(ready)
    sheath_tracks(rest,ONE_HAND_SHEATH)
    arm_tracks = (*ARM,'Bip01 Spine1','Bip01 L UpperArm','Weapon Bone',*SHEATH_BONES,
                  *(n for n in ready if n.startswith('Bip01 R Finger')))
    rows = {}
    previous_angles = np.zeros(2)
    times = np.linspace(start,end,round((end-start)*120)+1)
    times[np.argmin(abs(times-attach))] = attach
    for t in times:
        if t==start:
            first = {n:sample(ch[n],start) for n in ready}
            sheath_tracks(first,ONE_HAND_SHEATH)
            append_frame(rows,0.,first)
            continue
        weight = smooth((t-attach)/(end-attach))
        pose = {n:[interpolate(x,y,weight,quaternion=i==0)
                   for i,(x,y) in enumerate(zip(sample(ch[n],t),target))]
                for n,target in ready.items()}
        # Keep the captured hip sway on the pelvis so drawing has no root travel.
        root = local_matrix(pose['Bip01'])
        shift = np.r_[root[:2,3]-initial['Bip01'][:2,3],0.]
        pose['Bip01'][1] = root[:3,3]-shift
        pose['Bip01'][1][2] -= np.sin(np.pi*(t-start)/(end-start))**2
        pose['Bip01 Pelvis'][1] += root[:3,:3].T @ shift

        # The right foot steps up to the hilt, then supports the left foot
        # as it opens back. The two soles never slide together into the idle.
        targets = {}
        sole_rotations = {}
        for foot,u in zip(feet,((t-start)/(attach-start),(t-attach)/(end-attach))):
            phase = smooth(u)
            targets[foot] = (1.-phase)*initial[foot][:3,3]+phase*final[foot][:3,3]
            targets[foot][2] += 3.*np.sin(np.pi*phase)**2
            q0,q1 = [matrix_quaternion(w[foot][:3,:3].ravel()) for w in (initial,final)]
            sole_rotations[foot] = local_matrix([interpolate(q0,q1,phase,True),(0.,0.,0.)])[:3,:3]
        # Fix each knee's bend plane from the two standing poses. The native
        # equip puts its right foot behind the hip and bends the wrong way
        # when its unmodified bend plane is reused for this forward step.
        source_pose = {n:v[:2] for n,v in pose.items()}
        world = fk(source_pose)
        poles = {}
        for foot,(before,after) in knee_directions.items():
            thigh = bones[bones[foot]['parent']]['parent']
            poles[foot] = world[thigh][:3,3]+(1.-weight)*before+weight*after
        legs,limited = fit_pose_targets(source_pose,bones,fk,targets,poles=poles)
        world = fk(legs)
        assert not limited,(rig,t-start,'unreachable footprint')
        for foot in feet:
            calf = bones[foot]['parent']
            thigh = bones[calf]['parent']
            for n in (calf,thigh):
                pose[n][0] = legs[n][0]
            pose[foot][0] = matrix_quaternion((world[calf][:3,:3].T @ sole_rotations[foot]).ravel())
        # Reach the hilt ahead of the engine's attachment event. Keep the two
        # weapon frames coincident while the engine transfers the mesh.
        elapsed = t-start
        grab = attach-start
        pull = smooth((elapsed-grab-.010)/.128)
        clear_time = .142
        release = smooth((elapsed-grab-clear_time)/(end-attach-clear_time))
        if release>0:
            # Once the tip clears the mouth, finish from that exact arm pose.
            # The wrist settles with the forearm instead of chasing a new aim.
            for n,values in drawn.items():
                pose[n] = [interpolate(a,b,release,quaternion=i==0)
                           for i,(a,b) in enumerate(zip(values,rest[n]))]
            append_frame(rows,t-start,pose)
            continue
        contact = smooth(elapsed/(grab-.036))
        fingers_closed = smooth((elapsed-grab+.055)/.045)
        for n in ready:
            if n.startswith('Bip01 R Finger'):
                pose[n][0] = interpolate(pose[n][0],ready[n][0],fingers_closed,True)
        sheath = world['Bip01 Pelvis'] @ ONE_HAND_SHEATH
        tilt = smooth((elapsed-grab-.010)/.105)
        sheath[:3,:3] = axis_rotation(np.array((0.,1.,0.)),math.radians(72)*tilt) @ sheath[:3,:3]
        sheath[:3,3] += (12.*sheath[:3,1]+np.array((0.,2.,0.)))*pull
        mounted = sheath.copy()
        mounted[:3,3] -= 51.5*pull*sheath[:3,1]

        reach = contact*(1.-pull)
        rotate_joint(pose['Bip01 Spine1'],world['Bip01 Spine'],Z,math.radians(26)*reach)
        rotate_joint(pose['Bip01 L UpperArm'],world['Bip01 L Clavicle'],
                     np.array((0.,1.,0.)),math.radians(22)*contact)
        world = fk({n:v[:2] for n,v in pose.items()})
        rotate_joint(pose[ARM[0]],world['Bip01 Neck'],Z,math.radians(34)*reach+math.radians(12)*pull)
        world = fk({n:v[:2] for n,v in pose.items()})
        hand = ARM[-1]
        grip = local_matrix(pose['Weapon Bone'])
        grip[:3,3] += 3.*contact*grip[:3,1]
        pose['Weapon Bone'][1] = grip[:3,3].copy()
        carried = world[hand] @ grip
        qa,qb = [matrix_quaternion(r[:3,:3].ravel()) for r in (carried,mounted)]
        frame = local_matrix([interpolate(qa,qb,contact,True),
                              (1.-contact)*carried[:3,3]+contact*mounted[:3,3]])
        frame[1,3] += 11.*math.sin(math.pi*contact)*(1.-pull)
        neutral = local_matrix([interpolate(sample(ch[hand],start)[0],ready[hand][0],weight,True),(0.,0.,0.)])[:3,:3]
        rotation,position,pole,previous_angles = fit_draw_arm(
            pose,world,palm_local,frame,neutral,grip,contact,pull,previous_angles)
        # Ease the elbow and wrist off the first native frame.
        fit = smooth(elapsed/.10)
        position = (1.-fit)*world[hand][:3,3]+fit*position
        pole = (1.-fit)*world[ARM[2]][:3,3]+fit*pole
        rotation = local_matrix([interpolate(matrix_quaternion(world[hand][:3,:3].ravel()),
                                             matrix_quaternion(rotation.ravel()),fit,True),(0.,0.,0.)])[:3,:3]
        fitted,_ = fit_pose_targets({n:v[:2] for n,v in pose.items()},bones,fk,{hand:position},poles={hand:pole})
        for n in ARM[1:3]:
            pose[n][0] = fitted[n][0]
        arm = fk(fitted)
        relative = arm[ARM[-2]][:3,:3].T @ rotation
        relaxed = without_wrist_roll(relative,neutral,unit(pose[hand][1]))
        forearm = rotation @ relaxed.T
        pose[ARM[-2]][0] = matrix_quaternion((arm[ARM[1]][:3,:3].T @ forearm).ravel())
        pose[hand][0] = matrix_quaternion(relaxed.ravel())

        # The grip seats at the original belt orientation at the handoff.
        # Let the belt swivel with the blade while the point is still inside.
        if elapsed<=grab:
            seat_roll = previous_angles[0]
        twist = previous_angles[0]-seat_roll if elapsed>grab else 0.
        sheath[:3,:3] = sheath[:3,:3] @ axis_rotation(np.array((0.,1.,0.)),twist)
        sheath_tracks(pose,np.linalg.inv(world['Bip01 Pelvis']) @ sheath)
        grip[:3,:3] = grip[:3,:3] @ axis_rotation(np.array((0.,1.,0.)),-(previous_angles[0]-twist)*fit)
        pose['Weapon Bone'][0] = matrix_quaternion(grip[:3,:3].ravel())
        drawn = {n:pose[n] for n in arm_tracks}
        append_frame(rows,t-start,pose)
    return encode_sequence(rows,[(0.,'requiemsworddraw: start'),(end-start,'requiemsworddraw: stop')])
