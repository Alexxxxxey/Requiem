"""Fit the player’s one-handed equip to the belt, hand and grounded ready pose."""
import json
from functools import lru_cache
import math

import numpy as np

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_dive_swim_transition import interpolate
from build_surface_swim import CHAIN, rotate_joint, animation_keys, encode_sequence, local_matrix, matrix_quaternion, sample, tracks, unit
from build_kimodo_run_animation import align
from build_ground_carry import ARM, BODIES, ROOT, append_frame, bank_for


# Common one-handed hip attachment, measured in the pelvis frame on the three
# Weapon Sheathing skeletons. The held and sheathed meshes use the same origin.
ONE_HAND_SHEATH = np.array([
    [-.622598,-.770273, .138025, 9.777295],
    [ .772901,-.632888,-.045568, 6.011143],
    [ .122454, .078309, .989380,11.123575],
    [0.,0.,0.,1.],
])


SHEATH_BONES = tuple('Bip01 '+kind+'OneHand' for kind in ('LongBlade','ShortBlade','Blunt','Axe'))
# Steel reference mesh, along the local weapon axis. The socket is inside
# the grip. The casing begins 9.17 units beyond it and the tip is at 59.86.
DRAW_TRAVEL = 51.5
# Fixed hip suspension, expressed in the sheathed weapon's local frame.
BELT_LOOP = np.array((-3.,1.,6.))


def sheath_tracks(pose, mount):
    values = [matrix_quaternion(mount[:3,:3].ravel()),mount[:3,3],(1.,)]
    for n in SHEATH_BONES:
        pose[n] = values


def build_sheath(draw, native):
    """Return along the fitted draw path, seating the blade at native detach."""
    keys = animation_keys(native)
    equip, attach, end = [keys['weapononehand: equip '+k] for k in ('start','attach','stop')]
    start, detach, stop = [keys['weapononehand: unequip '+k] for k in ('start','detach','stop')]
    def stamp(t):
        return float(np.interp(t,(0,attach-equip,end-equip),(stop-start,detach-start,0)))
    rows = {n:[[(stamp(t),v,()) for t,v,_ in reversed(channel)] for _,channel in channels]
            for n,channels in tracks(draw).items()}
    return encode_sequence(rows,[(0.,'requiemswordsheath: start'),(detach-start,'requiemswordsheath: seated'),
                                 (stop-start,'requiemswordsheath: stop')])


@lru_cache(maxsize=3)
def crouch_idle(suffix):
    folder = ROOT/'Animations/xbase_anim'
    file = 'requiem_crouch_'+suffix+'.kf' if suffix else 'zz_requiem_crouch_walk.kf'
    bank = bank_for(folder/file)
    t = animation_keys(bank)['requiemcrouchidle'+suffix+': loop start']
    return {n:sample(c,t) for n,c in tracks(bank).items()}


def stow_turn_weight(progress):
    # The sheathed sideways carrier turns in over the start of native unequip.
    return min(1.,progress/.20)


def crouch_transfer(bank, group, contact, end, *, drawing, grip='sword', turn=0):
    """Fit either direction of the hip transfer between the two kneeling poses."""
    relaxed,armed = crouch_idle(''),crouch_idle(grip)
    first,last = (relaxed,armed) if drawing else (armed,relaxed)
    reach,release = (.80,.48) if drawing else (.48,.80)
    channels = tracks(bank)
    rows = {}
    for t in sorted({t for c in channels.values() for _,keys in c for t,_,_ in keys}):
        pose = {n:sample(c,t) for n,c in channels.items()}
        # Spine also parents the thighs. Rebase the upper torso above that joint
        # so the hilt meets the moving sheath while the planted knee stays down.
        spine,chest = 'Bip01 Spine','Bip01 Spine1'
        pose[chest] = matrix_track(np.linalg.inv(local_matrix(relaxed[spine])) @ local_matrix(pose[spine]) @ local_matrix(pose[chest]))
        u = np.clip(min(t/(contact*reach),(end-t)/((end-contact)*release)),0.,1.)
        weight = u*u*(3.-2.*u)
        for n in pose:
            if n in SHEATH_BONES: continue
            if lower_body_bone(n):
                if n in relaxed: pose[n]=relaxed[n]
            else:
                rest = first if t<contact else last
                if n in rest: pose[n] = blend_track(rest[n],pose[n],weight)
        if turn:
            # Match the spine and head correction in the sheathed lateral gait.
            parent = np.eye(4)
            for n in CHAIN:
                world = parent @ local_matrix(pose[n])
                if n in (chest,'Bip01 Head'):
                    rotate_joint(pose[n],parent,np.array((0.,0.,1.)),math.radians(turn/2)*stow_turn_weight(t/end))
                parent = world
        append_frame(rows,t,pose)
    marker = 'attach' if drawing else 'seated'
    return encode_sequence(rows,[(0.,group+': start'),(contact,group+': '+marker),(end,group+': stop')])


def lower_body_bone(n):
    return n in ('Bip01','Bip01 Pelvis','Bip01 Spine') or any(part in n for part in ('Thigh','Calf','Foot','Toe','Tail'))


@lru_cache(maxsize=1)
def crouch_belt_gaits():
    folder = ROOT/'Animations/xbase_anim'
    base = bank_for(folder/'zz_requiem_crouch_walk.kf')
    dress = bank_for(folder/'requiemcrouchforwarddress.kf')
    base_end = animation_keys(base)['requiemcrouchturnright: stop']
    dress_end = animation_keys(dress)['requiemcrouchforwarddress: stop']
    dress_start = math.ceil(base_end)+1
    period = dress_start+math.ceil(dress_end)+1
    rows = {}
    spine = 'Bip01 Spine'
    reference = sample(tracks(base)[spine],animation_keys(base)['requiemcrouchidle: loop start'])
    inverse = np.linalg.inv(local_matrix(reference))
    for bank,offset,end in ((base,0.,base_end),(dress,dress_start,dress_end)):
        channels = {n:[(mode,[key for key in ks if key[0]<=end]) for mode,ks in c]
                    for n,c in tracks(bank).items() if lower_body_bone(n)}
        children = [n for n in ('Bip01 R Thigh','Bip01 L Thigh','Bip01 Tail') if n in channels]
        for n,c in channels.items():
            if n==spine or n in children: continue
            out = rows.setdefault(n,[[],[],[]])
            for dest,(_,keys) in zip(out,c):
                dest.extend((t+offset,v,e) for t,v,e in keys if t<=end)
        # Keep the upper-body origin fixed in pelvis space on every gait.
        # Redistribute the spine's original motion into its leg children so
        # both feet retain their world paths during the hand-to-hip transfer.
        stamps = set(np.linspace(0.,end,round(end*120)+1))
        stamps.update(t for n in (spine,*children) for _,ks in channels[n] for t,_,_ in ks if t<=end)
        for t in sorted(stamps):
            correction = inverse @ local_matrix(sample(channels[spine],t))
            pose = {n:matrix_track(correction @ local_matrix(sample(channels[n],t))) for n in children}
            pose[spine] = reference
            append_frame(rows,offset+t,pose)
    return rows,period,[(dress_start,'rqcrouchbeltdress: start'),(period,'rqcrouchbeltdress: stop')]


def repeat_root_travel(keys, period, count):
    """OpenMW extracts displacement at absolute KF time, outside the visual cycle."""
    times = np.array([t for t,_,_ in keys])
    points = np.array([p for _,p,_ in keys])
    # Keep linear segments within 0.01 mesh units of the original path.
    keep = {0,len(keys)-1}
    spans = [(0,len(keys)-1)]
    while spans:
        a,b = spans.pop()
        if b<=a+1: continue
        fraction = (times[a+1:b]-times[a])/(times[b]-times[a])
        line = points[a]+fraction[:,None]*(points[b]-points[a])
        error = np.linalg.norm(points[a+1:b]-line,axis=1)
        if error.max()>.01:
            split = a+1+int(error.argmax())
            keep.add(split)
            spans.extend(((a,split),(split,b)))
    knots = [keys[i] for i in sorted(keep)]
    return list(keys)+[(cycle*period+t,p,e) for cycle in range(1,count) for t,p,e in knots]


def repeat_root_facing(keys, period, count):
    # The root is fixed within a Sneak gait. Only the compensated lateral
    # banks change its yaw; preserve the two keys either side of each change.
    rotations = np.array([q for _,q,_ in keys])
    changes = np.flatnonzero(np.max(np.abs(np.diff(rotations,axis=0)),axis=1)>1.e-6)
    indices = sorted({0,len(keys)-1,*changes,*(changes+1)})
    forward = keys[0][1]
    result = []
    for percent in range(count):
        weight = stow_turn_weight(1-percent/(count-1))
        for i in indices:
            t,q,e = keys[i]
            value = interpolate(forward,q,weight,quaternion=True) if weight<1 else q
            result.append((percent*period+t,value,e))
    return result


def build_draw_belt(rig, draw, crouched=False, shield_strafe=False):
    """Use the transfer clock for the scabbard and the original gait clock for the legs."""
    if crouched:
        gait_rows,period,gait_keys = crouch_belt_gaits()
        rows,keys = dict(gait_rows),list(gait_keys)
    else:
        carry = bank_for(ROOT/'Animations'/rig/('requiem_shield_strafe.kf' if shield_strafe else 'requiem_ground_carry.kf'))
        period = math.ceil(max(animation_keys(carry).values()))+1
        rows = {n:[list(ks) for _,ks in c] for n,c in tracks(carry).items() if lower_body_bone(n)}
        keys = []
    # OpenMW's per-controller cycle repeats the complete gait bank for every
    # belt position. The lower-body keys are stored once, as in the furniture banks.
    cycles = {n:period for n in rows}
    if shield_strafe or crouched:
        rotation,travel,scale = rows['Bip01']
        del cycles['Bip01']
        facing = repeat_root_facing(rotation,period,101) if crouched else [
            (t+cycle*period,v,e) for cycle in range(101) for t,v,e in rotation]
        rows['Bip01'] = (facing,repeat_root_travel(travel,period,101),scale)
    channels = tracks(draw)
    duration = animation_keys(draw)['requiemsworddraw: stop']
    for percent in range(101):
        time = period*percent
        pose = {n:sample(channels[n],duration*percent/100.) for n in SHEATH_BONES}
        append_frame(rows,time,pose)
        append_frame(rows,time+period-.01,pose)
        group = ('rqcrouchbelt' if crouched else 'rqshieldbelt' if shield_strafe else 'rqdrawbelt')+str(percent)
        keys.extend(((time,group+': start'),(time+period,group+': stop')))
    return encode_sequence(rows,keys,cycles)


# Resting arm orientation at contact and at clearance, before the free hand
# follows the casing. The beast shoulder has different local axes.
LEFT_ARM_KEYS = {
    'xbase_anim': ((.9201812,.1135709,.3284388,.1802668),(.9320122,.2199837,.2548996,.1341141)),
    'xbase_animkna': ((0.9259559, -0.0738358, 0.3461168, 0.1317461), (0.9527608, 0.04853, 0.1636742, 0.2512019)),
}


def blend_track(start, end, amount):
    return [interpolate(a,b,amount,quaternion=i==0) for i,(a,b) in enumerate(zip(start,end))]


def matrix_track(matrix):
    return [matrix_quaternion(matrix[:3,:3].ravel()),matrix[:3,3].copy(),(1.,)]


def fit_anchored_arm(pose, world, anchor, extraction):
    """Solve the shoulder and elbow around the belt loop and the gripped hilt."""
    clav,upper,fore,hand = ARM
    grip = local_matrix(pose['Weapon Bone'])
    wrist = local_matrix(pose[hand])[:3,:3]
    shoulder = world[upper][:3,3]
    upper_base = world[upper][:3,:3]
    fore_base = world[fore][:3,:3]
    loop_in_weapon = BELT_LOOP+np.array((0.,DRAW_TRAVEL*extraction,0.))
    loop_in_hand = grip[:3,3]+grip[:3,:3]@loop_in_weapon
    fore_axis = pose[hand][1]+wrist@loop_in_hand
    a,b = np.linalg.norm(pose[fore][1]),np.linalg.norm(fore_axis)
    reach = np.linalg.norm(anchor-shoulder)
    ray = (anchor-shoulder)/reach
    along = np.clip((a*a+reach*reach-b*b)/(2.*reach),-a+.001,a-.001)
    natural = upper_base@pose[fore][1]
    elbow = shoulder+along*ray+unit(natural-ray*(ray@natural))*math.sqrt(a*a-along*along)
    upper_rot = align(natural,elbow-shoulder)@upper_base
    fore_rot = align(fore_base@fore_axis,anchor-elbow)@fore_base
    for bone,rot in ((upper,world[clav][:3,:3].T@upper_rot),(fore,upper_rot.T@fore_rot)):
        pose[bone][0] = matrix_quaternion(rot.ravel())


def guide_sheath(pose, world, socket, amount, extracted, wrist_rotation, fingers):
    """Fit the empty hand to the sheath with its wrist and palm on the same chain."""
    if amount<=0:
        return
    upper, fore, hand = ('Bip01 L '+part for part in ('UpperArm','Forearm','Hand'))
    shoulder = world[upper][:3,3]
    rail = socket[:3,1]
    outside = np.array((-1.,-.12,.15))
    outside = unit(outside-rail*(rail@outside))
    target = socket[:3,3]+(6.+5.*extracted)*rail+(7.+extracted)*outside
    index, middle = (np.array(pose['Bip01 L Finger'+i][1]) for i in ('1','2'))
    center = (index+middle)/2.
    spread = unit(index-middle)
    center += 1.1*unit(np.cross(center,spread))

    # Solve up to the palm. Treating the wrist as the end of the chain
    # leaves the fingers hanging below the scabbard when the arm extends.
    fore_to_palm = pose[hand][1]+wrist_rotation@center
    reach = unit(target-shoulder)
    a, b = np.linalg.norm(pose[fore][1]), np.linalg.norm(fore_to_palm)
    distance = np.clip(np.linalg.norm(target-shoulder),abs(a-b)+.05,a+b-.08)
    along = (a*a-b*b+distance*distance)/(2*distance)
    pole = world[fore][:3,3]-shoulder+np.array((-7.,-7.,2.))
    elbow = shoulder+along*reach+unit(pole-reach*(reach@pole))*math.sqrt(max(0.,a*a-along*along))
    upper_rotation = align(world[fore][:3,3]-shoulder,elbow-shoulder)@world[upper][:3,:3]
    fore_base = upper_rotation@local_matrix(pose[fore])[:3,:3]
    fore_rotation = align(fore_base@fore_to_palm,shoulder+reach*distance-elbow)@fore_base
    rotations = {upper:world['Bip01 L Clavicle'][:3,:3].T@upper_rotation,
                 fore:upper_rotation.T@fore_rotation, hand:wrist_rotation}
    for name,rotation in rotations.items():
        pose[name][0] = interpolate(pose[name][0],matrix_quaternion(rotation.ravel()),amount,True)
    for name,rotation in fingers.items():
        pose[name][0] = interpolate(pose[name][0],rotation,.68*amount,True)


def build_draw(meshes, rig):
    """Bake the native equip interval from the hip socket into the low guard."""
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    native = bank_for(meshes/(stock+'.kf'))
    carry = bank_for(ROOT/'Animations'/rig/('requiem_shield_strafe.kf' if shield_strafe else 'requiem_ground_carry.kf'))
    keys = animation_keys(native)
    start,attach,end = (keys['weapononehand: equip '+k] for k in ('start','attach','stop'))
    ch = tracks(native)
    idle_time = animation_keys(carry)['requiemgroundidle: start']
    ready = {n:sample(c,idle_time) for n,c in tracks(carry).items()}
    bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    fk = rig_fk(bones)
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

    first = {n:sample(ch[n],start) for n in ready}
    grab = attach-start
    duration = end-start
    clear = grab+(duration-grab)*7/16
    bind = {n:np.asarray(bone['world'])[:3,:3] for n,bone in bones.items()}
    hand = ARM[-1]
    belt = ONE_HAND_SHEATH[:3,3]+ONE_HAND_SHEATH[:3,:3]@BELT_LOOP
    # Equally spaced local-quaternion poses from hilt contact to tip clearance.
    arcs = json.loads((ROOT/'tools/one_handed_draw_keys.json').read_text())[stock]
    left_wrist = bind['Bip01 L Forearm'].T@bind['Bip01 L Hand']
    mirror = np.diag((-1.,1.,1.))
    fingers = {}
    for digit in ('0','01','1','11','2','21'):
        left, right = ('Bip01 '+side+' Finger'+digit for side in ('L','R'))
        lp,rp = (bones[n]['parent'] for n in (left,right))
        rotation = bind[lp].T@mirror@bind[rp]@local_matrix(ready[right])[:3,:3]@bind[right].T@mirror@bind[left]
        fingers[left] = matrix_quaternion(rotation.ravel())

    samples = np.linspace(0,duration,round(duration*120)+1)
    for cue in (grab, clear):
        samples[np.argmin(abs(samples-cue))] = cue
    frames = []
    for elapsed in samples:
        t = start+elapsed
        if elapsed==0:
            frames.append((elapsed,dict(first)))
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
        # These keys only steer the upper body. Both thighs are children of
        # Bip01 Spine, so rotating it here would also lift the planted feet.
        left = 'Bip01 L UpperArm'
        contact,left_clear = LEFT_ARM_KEYS[stock]
        if elapsed<=grab:
            pose[left][0] = interpolate(first[left][0],contact,smooth(elapsed/grab),True)
        elif elapsed<=clear:
            pose[left][0] = interpolate(contact,left_clear,smooth((elapsed-grab)/(clear-grab)),True)
        else:
            pose[left][0] = interpolate(left_clear,ready[left][0],smooth((elapsed-clear)/(duration-clear)),True)
        phase = np.clip((elapsed-grab)/(clear-grab),0.,1.)*(len(arcs)-1)
        index = min(int(phase),len(arcs)-2)
        for n in arcs[0]:
            if elapsed<grab:
                pose[n][0] = interpolate(first[n][0],arcs[0][n],smooth(elapsed/grab),True)
            elif elapsed>clear:
                pose[n][0] = interpolate(arcs[-1][n],ready[n][0],smooth((elapsed-clear)/(duration-clear)),True)
            else:
                pose[n][0] = interpolate(arcs[index][n],arcs[index+1][n],phase-index,True)
        pose['Weapon Bone'] = blend_track(first['Weapon Bone'],ready['Weapon Bone'],smooth(elapsed/(grab-.055)))
        if grab<=elapsed<=clear:
            world = fk({n:v[:2] for n,v in pose.items()})
            pelvis = world['Bip01 Pelvis']
            anchor = pelvis[:3,3]+pelvis[:3,:3]@belt
            fit_anchored_arm(pose,world,anchor,smooth((elapsed-grab)/(clear-grab)))
        frames.append((elapsed,pose))

    def weapon_in_pelvis(pose,world):
        return np.linalg.inv(world['Bip01 Pelvis'])@world[hand]@local_matrix(pose['Weapon Bone'])
    mounts = {}
    for elapsed,pose in frames:
        if elapsed==grab or elapsed==clear:
            world = fk({n:v[:2] for n,v in pose.items()})
            mount = weapon_in_pelvis(pose,world)
            mounts[elapsed] = matrix_track(mount)

    rows = {}
    stock_mount = matrix_track(ONE_HAND_SHEATH)
    previous_mount = None
    for elapsed,pose in frames:
        world = fk({n:v[:2] for n,v in pose.items()})
        weapon = weapon_in_pelvis(pose,world)
        if elapsed<=grab:
            mount = local_matrix(blend_track(stock_mount,mounts[grab],smooth((elapsed-.05)/(grab-.05))))
        elif elapsed<clear:
            mount = weapon.copy()
        else:
            mount = local_matrix(blend_track(mounts[clear],stock_mount,smooth((elapsed-clear)/(duration-clear))))
        mount[:3,3] = belt-mount[:3,:3]@BELT_LOOP
        # KF translations interpolate along a chord. Preserve the pivot halfway
        # through a turn when that chord would pull it away from the belt.
        current_mount = matrix_track(mount)
        if previous_mount is not None:
            mid = local_matrix(blend_track(previous_mount,current_mount,.5))
            pinned = belt-mid[:3,:3]@BELT_LOOP
            if np.linalg.norm(mid[:3,3]-pinned)>.02:
                mid[:3,3] = pinned
                casing = {}
                sheath_tracks(casing,mid)
                append_frame(rows,(previous_time+elapsed)/2.,casing)
        previous_time,previous_mount = elapsed,current_mount
        # Let the fingers close when the knuckles arrive at the visible hilt.
        distance = np.linalg.norm(weapon[:3,3]-mount[:3,3])
        closed = smooth(1.-distance/8.) if elapsed<grab else 1.
        for n in ready:
            if n.startswith('Bip01 R Finger'):
                pose[n][0] = interpolate(first[n][0],ready[n][0],closed,True)
        guide_sheath(pose,world,world['Bip01 Pelvis']@mount,
                     smooth(elapsed/.10)*(1.-smooth((elapsed-clear)/(duration-clear))),
                     smooth((elapsed-grab)/(clear-grab)),left_wrist,fingers)
        sheath_tracks(pose,mount)
        append_frame(rows,elapsed,pose)
    return encode_sequence(rows,[(0.,'requiemsworddraw: start'),(duration,'requiemsworddraw: stop')])
