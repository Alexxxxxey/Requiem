"""Author Requiem Guard and shield motions on the official humanoid rigs.

Usage: python3 tools/build_guard_animation.py EXTRACTED_MESHES [--check]
Uses hash-checked vanilla rigs and the shipped third-person ground carry.
No N'Garde motion, resources, skeleton nodes, root or camera tracks are used.
"""
import argparse
import hashlib
import json
import math
import tempfile
from pathlib import Path

from build_bed_animation import (SOURCES, add, aim, animation_keys, axis,
    boundary_value, dot, encode_sequence, inverse, length, mul, read_kf,
    scale, sub, tracks, turn, unit)
from build_casting_animation import RIGS, arm_pose, bone_parent, palm_rotation, reference_pose
from check_project import library_runner

FAMILIES = ('shield', 'unarmed', 'supported', 'sword', 'greatsword', 'axe', 'polearm')
# Native Shield Bone's outward (+Z) and top (+Y) axes in the left hand.
SHIELD_FACE = (-.0524583,-.9986228,-.0007440)
SHIELD_TOP = (.033599,-.001020,-.999435)
SHIELD_REACH = (6,27,-9)  # Third-person wrist target relative to the left shoulder.
SHIELD_ELBOW_LEAD = 14  # Keep the braced upper arm forward in held Guard.
# Middle of the forearm opening on the native iron, steel and tower shields,
# transformed from Shield Bone (4.25, 0, .4) into the left wrist's frame.
SHIELD_BRACE = unit((-9.32, .134, -1.42))
BEAST_FP_FILE='xbase_animkna.1st.kf'
BEAST_FP_SHA256='f86af81e1b2e11367056a4b1fb6bb1a02c8fc507065afd04a68bd49a27f981ba'
def read_timing():
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='requiem-guard-timing-') as directory:
        script, output = Path(directory)/'export.lua', Path(directory)/'timing.tsv'
        script.write_text("package.path="+json.dumps(str(root))+"..'/?.lua;'..package.path\n"
            "local a=require('scripts.Requiem.balance_config').combat.guard.animation\n"
            "local out=assert(io.open("+json.dumps(str(output))+",'wb'))\n"
            "for key,value in pairs(a) do out:write(key,'\\t',string.format('%.17g',value),'\\n') end\n"
            "out:close()\n")
        library_runner()(script, True)
        return {key:float(value) for key,value in (line.split('\t') for line in output.read_text().splitlines())}


TIMING = read_timing()
RAISE_SECONDS = {f: TIMING['shieldRaiseSeconds' if f=='shield' else 'unarmedRaiseSeconds' if f=='unarmed'
    else 'oneHandRaiseSeconds' if f in ('supported','sword') else 'twoHandRaiseSeconds'] for f in FAMILIES}
LOWER_SECONDS = TIMING['lowerSeconds']
BASH_SECONDS = TIMING['shieldBashSeconds']
HIT_SECONDS = TIMING['shieldHitSeconds']
BLEND_RULES = '''blending_rules:
  - from: "*"
    to: "requiemguard*"
    easing: sineInOut
    duration: %g
''' % TIMING['blendSeconds']


def mix(a, b, t):
    return tuple(x + (y-x)*t for x, y in zip(a, b))


def qmix(a, b, t):
    if dot(a, b) < 0:
        b = scale(b, -1)
    return unit(mix(a, b, t))


def braced_wrist(rotation, wrist_offset):
    return mul(aim(turn(rotation,SHIELD_BRACE),scale(wrist_offset,-1)),rotation)


def shield_transition(resting, raised):
    """Keep the face between its two endpoint directions while the elbow bends."""
    wrist = 'Bip01 L Hand'
    def forearm(pose):
        return mul(mul(pose['Bip01 L Clavicle'],pose['Bip01 L UpperArm']),pose['Bip01 L Forearm'])
    held_hand = mul(forearm(raised),raised[wrist])
    high, top = turn(held_hand,SHIELD_FACE), turn(held_hand,SHIELD_TOP)
    low = turn(mul(forearm(resting),resting[wrist]),SHIELD_FACE)
    # At the hip the carried plate faces slightly upward. Keep that opening
    # angle until the arm brings the face level, including on a leaning gait.
    horizontal = unit(sub(low,scale(top,dot(low,top))))
    low_angle = math.radians(10)
    low = add(scale(horizontal,math.cos(low_angle)),scale(top,math.sin(low_angle)))
    def sample_pose(phase):
        pose = {n:qmix(q,raised[n],phase) for n,q in resting.items()}
        # Both wrists have the same brace axis in forearm space. Adjust the
        # whole arm at the shoulder to steer the plate while it rises.
        target = unit(mix(low,high,phase))
        correction = aim(turn(mul(forearm(pose),pose[wrist]),SHIELD_FACE),target)
        clav = pose['Bip01 L Clavicle']
        upper = 'Bip01 L UpperArm'
        pose[upper] = mul(mul(inverse(clav),mul(correction,clav)),pose[upper])
        return pose
    return sample_pose


def slerp(a,b,t):
    cosine=dot(a,b)
    if cosine<0:
        b=scale(b,-1);cosine=-cosine
    if cosine>.9995:
        return qmix(a,b,t)
    angle=math.acos(min(1,cosine))
    return unit(add(scale(a,math.sin((1-t)*angle)/math.sin(angle)),
                    scale(b,math.sin(t*angle)/math.sin(angle))))


def ease(t):
    t = max(0, min(1, t))
    return t*t*(3-2*t)


def guard_ease(t, ramp=.2):
    # A short eased acceleration/deceleration keeps large protective turns
    # smooth without speeding up their middle beyond the existing raise time.
    t=max(0,min(1,t));speed=1/(1-ramp)
    if t>1-ramp:
        return 1-guard_ease(1-t, ramp)
    if t<ramp:
        return speed*(t/2-ramp*math.sin(math.pi*t/ramp)/(2*math.pi))
    return speed*(t-ramp/2)


def one_hand_guard(idle, world, weapon_axis):
    """Bring the closed grip in front of the ribs with the blade almost upright."""
    upper, fore, hand = ('Bip01 R '+joint for joint in ('UpperArm','Forearm','Hand'))
    shoulder, elbow, wrist = (world[n][0] for n in (upper,fore,hand))
    blade = unit((-.095,.27,.96))
    lift = aim(sub(elbow,shoulder),(.12,.48,-.87))
    raised_upper = mul(lift,world[upper][1])
    local_upper = mul(inverse(world['Bip01 R Clavicle'][1]),raised_upper)

    # Align the shaft, then use the remaining rotation around it to bring
    # the forearm forward before fitting its height to the elbow.
    tip = aim(turn(world[hand][1],weapon_axis),blade)
    reach = turn(tip,unit(sub(wrist,elbow)))
    projected = unit(sub(reach,scale(blade,dot(reach,blade))))
    forward = unit(sub((0,1,0),scale(blade,blade[1])))
    tangent = turn(axis(blade,90),projected)
    roll = math.degrees(math.atan2(dot(tangent,forward),dot(projected,forward)))
    fore_world = mul(axis(blade,roll),mul(tip,world[fore][1]))
    # Level the elbow-to-wrist segment and keep the already fitted weapon
    # orientation in world space. Only the wrist pitch needs to follow up.
    weapon_hand = mul(fore_world,idle[hand])
    segment = turn(mul(fore_world,inverse(world[fore][1])),sub(wrist,elbow))
    fore_world = mul(aim(segment,(0,1,0)),fore_world)
    local_hand = mul(inverse(fore_world),weapon_hand)
    local_fore = mul(inverse(raised_upper),fore_world)
    return lambda phase: {**idle,upper:slerp(idle[upper],local_upper,phase),
                          fore:slerp(idle[fore],local_fore,phase),
                          hand:slerp(idle[hand],local_hand,phase)}


def native_pose(native, time, names, positions=None):
    local = {n: (positions[n][0] if positions else boundary_value(native[n][1], time, None),
                 unit(boundary_value(native[n][0], time, None))) for n in names}
    world = {}
    def fk(n):
        if n not in world:
            p, q = local[n]
            parent = bone_parent(n)
            if parent:
                pp, pq = fk(parent)
                p, q = add(pp, turn(pq, p)), mul(pq, q)
            world[n] = p, q
        return world[n]
    for n in names:
        fk(n)
    return local, world


def solve(rest, reference, side, position, rotation, pole=None, align_brace=False):
    prefix = 'Bip01 '+side+' '
    offset = sub(position, reference[prefix+'UpperArm'][0])
    rotations = arm_pose(rest, reference, side,
        offset, 0, elbow_pole=pole)
    hand, forearm = prefix+'Hand', prefix+'Forearm'
    if align_brace:
        toward_elbow = scale(turn(rotations[forearm],rest[hand][0]),-1)
        rotation = mul(aim(turn(rotation,SHIELD_BRACE),toward_elbow),rotation)
    rotations[hand] = rotation
    # Keep axial palm turn in forearm pronation for smooth body replacers.
    relative = mul(mul(inverse(rotations[forearm]), rotation), inverse(rest[hand][1]))
    along = unit(rest[hand][0])
    twist = (relative[0], *scale(along, dot(relative[1:], along)))
    if length(twist) > 1e-8:
        rotations[forearm] = unit(mul(rotations[forearm], unit(twist)))
    return rotations


def braced_joints(rest, reference, wrist_guide, grip, extension=0., down=(0,0,-1)):
    shoulder = reference['Bip01 L UpperArm'][0]
    upper, fore = (length(rest['Bip01 L '+part][0]) for part in ('Forearm','Hand'))
    brace = turn(grip,SHIELD_BRACE)
    arm = unit(sub(add(wrist_guide,scale(brace,fore)),shoulder))
    if extension:
        # Keep five degrees of bend at impact. Both links then swing with
        # the plate and the elbow stays on its anatomical side of the joint.
        bend = unit(sub(down,scale(brace,dot(down,brace))))
        angle = math.radians(5)
        straight = add(scale(brace,-math.cos(angle)),scale(bend,math.sin(angle)))
        arm = unit(mix(arm,straight,extension))
    elbow = add(shoulder,scale(arm,upper))
    wrist = sub(elbow,scale(brace,fore))
    return wrist,arm


def braced_arm(rest, reference, wrist_guide, grip, extension=0., down=(0,0,-1)):
    wrist,arm = braced_joints(rest,reference,wrist_guide,grip,extension,down)
    return solve(rest,reference,'L',wrist,grip,pole=arm)


def braced_bash(rest, reference, ready, grip, time, first_person):
    forward, up = (unit(turn(grip,v)) for v in (SHIELD_FACE,SHIELD_TOP))
    right = turn(axis(up,-90),forward)
    windup, hit, follow = (TIMING['shieldBash'+k+'Seconds'] for k in ('Windup','Hit','Recovery'))
    shoulder = reference['Bip01 L UpperArm'][0]
    resting = sub(ready,shoulder)
    held = ((0,0,0),(dot(resting,right),dot(resting,forward)+SHIELD_ELBOW_LEAD,dot(resting,up)),0)
    # Both views gather toward the sword. Use a smaller, lower arc by the camera.
    gathered = ((15,3,0),(22,18,-20),0) if first_person else ((24,4,0),(25.6,6.6,-6.7),0)
    # The eye sits to one side of the shield shoulder. Correct the FP strike
    # heading so the same finish reads near the reticle in both views.
    strike_yaw = -56 if first_person else -72
    finish_guide = (13,31,-1) if first_person else (4,34,-1)
    keys = ((0.,held), (windup,gathered),
            (hit,((strike_yaw,9,-7),(10,27,-9),1)),
            (follow,((strike_yaw+26,8,-5),finish_guide,.25)),
            (BASH_SECONDS,held))
    for (start,a),(stop,b) in zip(keys,keys[1:]):
        if time<=stop:
            break
    phase = guard_ease((time-start)/(stop-start))
    def plate_rotation(angles):
        yaw,pitch,roll = angles
        return mul(axis(up,-yaw),mul(axis(right,pitch),mul(axis(forward,roll),grip)))
    def joints(key):
        angles,offset,extension = key
        across,depth,height = offset
        guide = add(shoulder,add(scale(right,across),add(scale(forward,depth),scale(up,height))))
        return braced_joints(rest,reference,guide,plate_rotation(angles),extension,scale(up,-1))
    rotation = plate_rotation(mix(a[0],b[0],phase))
    first_wrist,first_arm = joints(a)
    last_wrist,last_arm = joints(b)
    if start==0.:
        # Pull the hand back from the first frame. Turning the plate about a
        # fixed elbow would push the hand forward before the wind-up.
        wrist = mix(first_wrist,last_wrist,phase)
        # Fold the elbow before carrying the grip across the chest.
        arc = add(scale(right,-8.5),scale(up,6))
        wrist = add(wrist,scale(arc,phase*(1-phase)))
        fore = rest['Bip01 L Hand'][0]
        brace = turn(rotation,SHIELD_BRACE)
        pole = sub(add(wrist,scale(brace,length(fore))),reference['Bip01 L UpperArm'][0])
        return solve(rest,reference,'L',wrist,rotation,pole=pole,align_brace=True)
    # As the plate turns back toward the opponent, the elbow folds beneath
    # it. Interpolate the upper arm so the rim stays on the contact line.
    arm = unit(mix(first_arm,last_arm,phase))
    elbow = add(shoulder,scale(arm,length(rest['Bip01 L Forearm'][0])))
    wrist = sub(elbow,scale(turn(rotation,SHIELD_BRACE),length(rest['Bip01 L Hand'][0])))
    return solve(rest,reference,'L',wrist,rotation,pole=arm)


def weapon_rotation(hand,local_axis,direction):
    rotation=aim(turn(hand,local_axis),direction)
    fingers=turn(mul(rotation,hand),(1,0,0))
    fingers=unit(sub(fingers,scale(direction,dot(fingers,direction))))
    forward=(0,math.cos(math.radians(35)),math.copysign(math.sin(math.radians(35)),direction[0]))
    forward=unit(sub(forward,scale(direction,dot(forward,direction))))
    cross=tuple(fingers[(i+1)%3]*forward[(i+2)%3]-fingers[(i+2)%3]*forward[(i+1)%3] for i in range(3))
    roll=math.degrees(math.atan2(dot(direction,cross),dot(fingers,forward)))
    return mul(axis(direction,roll),rotation)


def fist_finger_rotation(rest,name,side):
    position,rotation=rest[name]
    segment=name.split('Finger')[1]
    if segment.startswith('0'):
        # Fold the thumb across the outside of the curled index/middle. Merely
        # opening its base leaves a thumbs-up; tucking it traps it in the fist.
        detailed='Bip01 '+side+' Finger02' in rest
        if len(segment)==1:
            across=1 if side=='L' else -1
            direction=unit((.65,1,.75*across))
            return mul(aim(turn(rotation,(1,0,0)),direction),rotation)
        # Lay the distal phalanx against the finger pile instead of letting
        # its tip project away from the fist's outer surface.
        bend=0 if detailed and int(segment[1:])==1 else 50
        return axis((0,0,1),-bend)
    if len(segment)==1:
        # Curl and adduct together: the outer digits meet the inner ones
        # instead of leaving the relaxed hand's finger spacing in the fist.
        return mul(axis((1,0,0),-position[2]*8),axis((0,0,1),85))
    last_digit=max(n.split('Finger')[1][0] for n in rest if n.startswith('Bip01 '+side+' Finger'))
    outer=segment[0]==last_digit
    bend=(85 if outer else 100) if int(segment[1:])==1 else (35 if outer else 45)
    return axis((0,0,1),bend)


def support_finger_rotation(name, armed_rotation, family):
    # Reflect the armed grip, then redistribute its curl around the haft:
    # open the middle joint where it crosses wood and return the fingertip
    # toward the palm. Merely opening all joints leaves a hovering hand.
    rotation=(armed_rotation[0],-armed_rotation[1],-armed_rotation[2],armed_rotation[3])
    segment=name.split('Finger')[1]
    opening=({'1':(13,-51,38),'2':(1,-36,25),
              '3':(-12,2,-10),'4':(-5,-29,5)} if family=='greatsword' else
             {'1':(3,-61,37),'2':(-4,-44,16),
              '3':(-10,-13,-13),'4':(-15,-45,1)})
    if segment[0] in opening:
        rotation=mul(axis((0,0,1),opening[segment[0]][int(segment[1:] or 0)]),rotation)
    return rotation


def targets(family, reference, idle_world, shield_world, first_person, weapon_axis, weapon_offset):
    result = {}
    lift = 12 if first_person else 0
    if family in ('greatsword', 'axe', 'polearm'):
        # Place the weapon and both contact points together, then let the
        # supporting grip roll around the shaft so its elbow can stay below it.
        center = scale(add(idle_world['Bip01 L Hand'][0], idle_world['Bip01 R Hand'][0]), .5)
        direction = unit((1 if family == 'polearm' else -1, .08, .15))
        rotation = weapon_rotation(idle_world['Bip01 R Hand'][1],weapon_axis,direction)
        if family == 'polearm':
            rotation = mul(axis(direction,15),rotation)
        shoulders = scale(add(reference['Bip01 L UpperArm'][0],reference['Bip01 R UpperArm'][0]),.5)
        target = add(shoulders,(0 if family == 'polearm' else 7,22,-6+lift))
        for side in ('L', 'R'):
            n = 'Bip01 '+side+' Hand'
            result[side] = (add(target, turn(rotation, sub(idle_world[n][0], center))),
                            mul(rotation, idle_world[n][1]))
        right_p,right_q=result['R']
        origin=add(right_p,turn(right_q,weapon_offset))
        left_p,left_q=result['L']
        pivot=add(origin,scale(direction,dot(sub(left_p,origin),direction)))
        roll=axis(direction,(120 if first_person else 60) if family=='polearm' else 15)
        result['L']=(add(pivot,turn(roll,sub(left_p,pivot))),mul(roll,left_q))
        if family in ('greatsword','axe'):
            # Roll the armed palm about the actual shaft, not the wrist.
            # Keep the weapon origin/axis and supporting hand fixed while
            # bringing the right forearm below the grip instead of the face.
            roll=axis(direction,-90 if first_person else -60)
            result['R']=(add(origin,turn(roll,sub(right_p,origin))),mul(roll,right_q))
            if first_person:
                # Run the haft across the knuckle row without the armed
                # hand's axial tilt, which strands the shorter little finger.
                # The coupled finger curves must enclose it as well as clear it.
                p,q=result['L'];axial=dot(sub(p,origin),direction)
                grip_axis=(0,0,-1)
                radial=(5.72,2.12,0)
                q=mul(aim(turn(q,grip_axis),direction),q)
                p=sub(add(origin,scale(direction,axial)),turn(q,radial))
                # Carry the enclosing palm around the haft with the forearm;
                # the distal pads return down its front instead of hovering above.
                pivot=add(origin,scale(direction,axial))
                roll=axis(direction,-35)
                p,q=add(pivot,turn(roll,sub(p,pivot))),mul(roll,q)
                result['L']=p,q
            else:
                # The native torso is turned. Place the whole grip in its
                # chest frame, with room in front of the breast/body meshes.
                right=sub(reference['Bip01 R UpperArm'][0],reference['Bip01 L UpperArm'][0])
                right=unit((right[0],right[1],0));front=(-right[1],right[0],0)
                facing=axis((0,0,1),math.degrees(math.atan2(right[1],right[0]))+15)
                old_center=add(shoulders,(7,22,0))
                chest_center=add(shoulders,add(scale(front,27),(0,0,6)))
                for side,(p,q) in result.items():
                    result[side]=(add(chest_center,turn(facing,sub(p,old_center))),mul(facing,q))
        return result
    for side in ('L','R'):
        prefix = 'Bip01 '+side+' '
        shoulder = reference[prefix+'UpperArm'][0]
        if family == 'shield':
            # Bring the plate out in front of the chest while keeping enough
            # bend in the elbow for the forward stroke and its recoil.
            position, rotation = idle_world[prefix+'Hand']
            if side=='L':
                rotation = shield_world[prefix+'Hand'][1]
                if first_person:
                    # The stock FP plate tilts up into the camera. Level its
                    # face in the actual viewing stance, leaving sight over the rim.
                    forward = turn(axis((0,0,1),12),(0,1,0))
                    level = mul(aim(turn(rotation,SHIELD_FACE),forward),rotation)
                    upright = mul(aim(turn(level,SHIELD_TOP),(0,0,1)),level)
                    view_to_reference = mul(reference['Bip01 Neck'][1],inverse(idle_world['Bip01 Neck'][1]))
                    rotation = mul(view_to_reference,upright)
                forward, up = (turn(rotation,v) for v in (SHIELD_FACE,SHIELD_TOP))
                right = turn(axis(up,-90),forward)
                x,y,z = (6,27,-21) if first_person else SHIELD_REACH
                position = add(shoulder,add(scale(right,x),add(scale(forward,y),scale(up,z))))
        elif family == 'unarmed':
            height = 6 if first_person else 8
            inset = 4.5 if first_person else 2
            offset = (inset,22,height) if side == 'L' else (-inset,24,height-1)
            position = add(shoulder,offset)
            # Raised fists protect the face with the palm sides toward the
            # actor. The lowered elbow is solved separately from palm facing.
            rotation = palm_rotation(-8,192 if side == 'L' else 168)
        result[side] = position, rotation
    return result


def unarmed_guard_paths(source, carry_source, rig, rest, arms):
    from build_boxing_idle import raised_boxing_guard
    from build_dive_swim_transition import sample
    from build_fist_gaits import ANIMATIONS, source as gait_source

    carry = read_kf(carry_source)
    channels = tracks(carry)
    start = animation_keys(carry)['requiemgroundidle: loop start']
    standing = {n: sample(track, start) for n, track in channels.items() if n.startswith('Bip01')}
    high = raised_boxing_guard(source, rig, rest, standing)
    high.update({n: fist_finger_rotation(rest, n, n.split()[1]) for n in arms if 'Finger' in n})
    _, world = native_pose(channels, start, list(rest), rest)
    swing_axes = {}
    for side, sign in [('L', 1), ('R', -1)]:
        clavicle = world['Bip01 ' + side + ' Clavicle'][1]
        swing_axes['Bip01 ' + side + ' UpperArm'] = turn(inverse(clavicle), (0, sign, 0))

    def transition(low, rest_phase=0.):
        rotations = {n: high[n] if 'Finger' in n else low[n][0] for n in arms}
        if rest_phase:
            for hand in ('Bip01 L Hand', 'Bip01 R Hand'):
                rotations[hand] = high[hand]

        def at(progress):
            phase = rest_phase + (1 - rest_phase) * progress
            pose = {n: slerp(rotations[n], high[n], phase) for n in arms}
            # Open the elbows slightly as the fists pass the hips.
            swing = 14 * math.sin(math.pi * phase)
            for arm, direction in swing_axes.items():
                pose[arm] = mul(axis(direction, swing), pose[arm])
            return pose
        return at

    gait_keys, gait_tracks, _ = gait_source(ANIMATIONS / rig / 'requiem_fist_gaits.kf')
    moving = {}
    # Start farther into the lift where the moving thighs can reach the forearms.
    for suffix, gait, phase in [('stride', 'walkforwardhh', .2), ('crouch', 'requiemcrouchidlehh', .78)]:
        stamp = gait_keys[gait + ': start']
        moving[suffix] = transition({n: sample(gait_tracks[n], stamp) for n in arms}, phase)
    _, fists, _ = gait_source(ANIMATIONS / rig / 'requiem_boxing_idle.kf')
    return transition({n: sample(fists[n], 0.) for n in arms}), moving


def build(source, first_person, unarmed_source=None, carry_source=None, boxing_rig=None):
    rest, reference, _ = reference_pose(source)
    native, keys = tracks(read_kf(source)), animation_keys(read_kf(source))
    default_native,default_keys=native,keys
    unarmed_blocks=read_kf(unarmed_source) if unarmed_source else None
    names = list(rest)
    arms = [n for n in names if any(' '+side+' ' in n for side in ('L', 'R'))
            and any(part in n for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand', 'Finger'))]
    rows, text_keys = {n: [[], [], []] for n in arms}, []
    _, shield_world = native_pose(native, keys['shield: block hit'], names, rest)
    profiles = {}
    boxing_path = None
    one_hand_path = None
    for family in FAMILIES:
        if family == 'unarmed' and boxing_rig:
            boxing_path, moving_paths = unarmed_guard_paths(source, carry_source, boxing_rig, rest, arms)
            continue
        if family in ('sword','supported') and one_hand_path is not None:
            continue
        native,keys=(tracks(unarmed_blocks),animation_keys(unarmed_blocks)) if family=='unarmed' and unarmed_blocks else (default_native,default_keys)
        stance = 'idlehh' if family == 'unarmed' else 'idle2c' if family in ('greatsword', 'axe') else 'idle2w' if family == 'polearm' else 'idle1h'
        # All owned clips share static skeleton translations. In particular,
        # beast vanilla stances have different animated clavicle offsets; use
        # the shipped translations for FK as well as encoding, or the paired
        # grips would drift despite a rigid target transformation.
        idle, idle_world = native_pose(native, keys[stance+': start'], names, rest)
        if family=='shield':
            p,q = idle['Bip01 L Hand']
            idle['Bip01 L Hand'] = p,braced_wrist(q,p)
        if family in ('sword','supported'):
            rotations = {n:idle[n][1] for n in arms}
            attachment = boundary_value(native['Weapon Bone'][0],keys[stance+': start'],None)
            if not first_person:
                # The actual ground idle has its own chest heading and lowered grip.
                carry = read_kf(carry_source)
                channels = tracks(carry)
                start = animation_keys(carry)['requiemgroundidle: loop start']
                carried,idle_world = native_pose(channels,start,[n for n in names if n in channels],rest)
                rotations.update({n:carried[n][1] for n in arms if ' R ' in n})
                attachment = boundary_value(channels['Weapon Bone'][0],start,None)
            one_hand_path = one_hand_guard(rotations,idle_world,turn(attachment,(0,1,0)))
            continue
        stance_world = dict(idle_world)
        actual_idle, actual_world = native_pose(native, keys[stance+': start'], names)
        if family in ('greatsword','axe','polearm') and any(
                length(sub(actual_idle['Bip01 '+side+' Clavicle'][0],rest['Bip01 '+side+' Clavicle'][0]))>.01
                for side in ('L','R')):
            # Beast stances move the clavicles. Reconstruct the authentic grip
            # using IK on our static translations, rather than shortening the
            # hand spacing by discarding those source offsets.
            source_p,source_q=actual_world['Bip01 Neck']
            target_p,target_q=reference['Bip01 Neck']
            correction=mul(target_q,inverse(source_q))
            idle_reference=dict(reference)
            for n in arms:
                p,q=idle_world[n]
                idle_reference[n]=(add(target_p,turn(correction,sub(p,source_p))),mul(correction,q))
            grip={}
            for side in ('L','R'):
                prefix='Bip01 '+side+' '
                p,q=actual_world[prefix+'Hand']
                p,q=add(target_p,turn(correction,sub(p,source_p))),mul(correction,q)
                elbow=add(target_p,turn(correction,sub(actual_world[prefix+'Forearm'][0],source_p)))
                grip[side]=(p,q,elbow)
            # Removing animated clavicle translations can put one original
            # wrist just beyond reach. Fit the pair together, preserving its
            # relative position/orientation instead of clamping one hand.
            for _ in range(4):
                for side in ('L','R'):
                    prefix='Bip01 '+side+' '
                    offset=sub(grip[side][0],idle_reference[prefix+'UpperArm'][0])
                    reach=length(rest[prefix+'Forearm'][0])+length(rest[prefix+'Hand'][0])-.05
                    if length(offset)>reach:
                        shift=scale(unit(offset),reach-length(offset))
                        grip={s:(add(p,shift),q,add(elbow,shift)) for s,(p,q,elbow) in grip.items()}
            for side,(p,q,elbow) in grip.items():
                prefix='Bip01 '+side+' '
                solved=solve(rest,idle_reference,side,p,q,pole=sub(elbow,idle_reference[prefix+'UpperArm'][0]))
                idle_world[prefix+'Hand']=(p,q)
                for n in arms:
                    if ' '+side+' ' in n and 'Finger' not in n:
                        par=bone_parent(n)
                        idle[n]=(rest[n][0],mul(inverse(solved.get(par,idle_reference[par][1])),solved[n]))
        pose_reference = reference
        if family != 'shield':
            # Encode against the native stance's actual neck frame. Otherwise
            # its torso turn/tilt would rotate a horizontal weapon upward again
            # in the rendered pose, especially for beast and FP wide grips.
            pose_reference = stance_world
            if family in ('greatsword','axe','polearm') and idle_world != stance_world:
                source_p,source_q=reference['Bip01 Neck']
                target_p,target_q=stance_world['Bip01 Neck']
                correction=mul(target_q,inverse(source_q))
                for side in ('L','R'):
                    n='Bip01 '+side+' Hand';p,q=idle_world[n]
                    idle_world[n]=(add(target_p,turn(correction,sub(p,source_p))),mul(correction,q))
        attachment=boundary_value(native['Weapon Bone'][0],keys[stance+': start'],(1,0,0,0)) if family!='unarmed' else (1,0,0,0)
        weapon_axis=turn(attachment,(0,1,0))
        weapon_offset=boundary_value(native['Weapon Bone'][1],keys[stance+': start'],(0,0,0)) if family!='unarmed' else (0,0,0)
        target = targets(family,pose_reference,idle_world,shield_world,first_person,weapon_axis,weapon_offset)
        support_fingers={}
        if first_person and family in ('greatsword','axe'):
            for n in arms:
                if n.startswith('Bip01 L Finger'):
                    support_fingers[n]=support_finger_rotation(n,idle[n.replace(' L ',' R ')][1],family)
        final = {n:idle[n][1] for n in arms}
        for side, (p, q) in target.items():
            pole=(0,-.25,-1) if family=='unarmed' else None
            if family=='unarmed' and not first_person:
                # The native boxing torso is turned. A world-down elbow can
                # pull the rear upper arm through the chest; open it along the
                # actual shoulder line while retaining a lowered guard.
                right=sub(pose_reference['Bip01 R UpperArm'][0],pose_reference['Bip01 L UpperArm'][0])
                right=unit((right[0],right[1],0))
                sign=1 if side=='R' else -1
                pole=(right[0]*1.2*sign,right[1]*1.2*sign-.1,-1)
            if family in ('greatsword','axe','polearm'):
                prefix='Bip01 '+side+' '
                neutral_forearm=mul(q,inverse(rest[prefix+'Hand'][1]))
                direction=turn(neutral_forearm,unit(rest[prefix+'Hand'][0]))
                elbow=sub(p,scale(direction,length(rest[prefix+'Hand'][0])))
                pole=sub(elbow,pose_reference[prefix+'UpperArm'][0])
                if side=='L':
                    pole=(0,.3,-1)
                if family in ('greatsword','axe') and not first_person:
                    right=sub(pose_reference['Bip01 R UpperArm'][0],pose_reference['Bip01 L UpperArm'][0])
                    right=unit((right[0],right[1],0));sign=1 if side=='R' else -1
                    pole=(right[0]*.6*sign,right[1]*.6*sign,-1)
            if family=='shield' and side=='L':
                solved = braced_arm(rest,pose_reference,add(p,scale(turn(q,SHIELD_FACE),SHIELD_ELBOW_LEAD)),q)
            else:
                solved = solve(rest,pose_reference,side,p,q,pole=pole)
            if family=='unarmed' and not first_person:
                # Let the fist follow the forearm instead of bending the wrist
                # to force a vertical palm. Keep this alignment throughout our
                # raise/hold/lower; native entry/exit retains normal blending.
                prefix='Bip01 '+side+' '
                hand,forearm=prefix+'Hand',prefix+'Forearm'
                straight=unit(mul(aim(turn(rest[hand][1],(1,0,0)),unit(rest[hand][0])),rest[hand][1]))
                solved[hand]=mul(solved[forearm],straight)
                idle[hand]=(idle[hand][0],straight)
            for n in arms:
                if ' '+side+' ' not in n:
                    continue
                if 'Finger' in n:
                    # Native stance finger keys preserve the actual grip.
                    final[n] = idle[n][1]
                    if family=='unarmed':
                        final[n]=fist_finger_rotation(rest,n,side)
                    elif n in support_fingers:
                        final[n]=support_fingers[n]
                else:
                    par = bone_parent(n)
                    final[n] = mul(inverse(solved.get(par, pose_reference[par][1])), solved[n])
        profiles[family] = idle, final, target

    def clip(group, duration, pose, markers):
        shift = len(text_keys)*2.0
        times = sorted({round(min(duration, i/60), 8) for i in range(math.ceil(duration*60)+1)} | {t for t, _ in markers})
        text_keys.extend((shift+t, group+': '+key) for t, key in markers)
        for t in times:
            rotations = pose(t)
            for n in arms:
                q = unit(rotations[n])
                if rows[n][0] and dot(rows[n][0][-1][1], q) < 0:
                    q = scale(q, -1)
                rows[n][0].append((shift+t, q, ()))
                if not rows[n][1]:
                    rows[n][1].append((0, rest[n][0], ()))

    for family in FAMILIES:
        duration = RAISE_SECONDS[family]
        curve=ease if family=='shield' else guard_ease
        if family == 'unarmed' and boxing_path:
            # Ease the ends of the unarmed lift and release.
            curve = lambda t: guard_ease(t, ramp=.15)
            path = boxing_path
        elif family in ('sword','supported'):
            path = one_hand_path
        else:
            idle,final,_ = profiles[family]
            path = shield_transition({n:idle[n][1] for n in arms},final) if family=='shield' else None
        if path:
            up = lambda t: path(curve(t/duration))
            down = lambda t: path(1-curve(t/LOWER_SECONDS))
        else:
            blend=qmix if family=='shield' else slerp
            up = lambda t: {n:blend(idle[n][1],final[n],curve(t/duration)) for n in arms}
            down = lambda t: {n:blend(final[n],idle[n][1],curve(t/LOWER_SECONDS)) for n in arms}
        clip('requiemguard'+family, duration,
             up,
             ((0, 'start'), (duration, 'stop')))
        clip('requiemguard'+family+'lower', LOWER_SECONDS,
             down,
             ((0, 'start'), (LOWER_SECONDS, 'stop')))

    idle, shield, target = profiles['shield']
    ready, grip = target['L']
    def shield_motion(t, bash):
        if bash:
            solved = braced_bash(rest,reference,ready,grip,t,first_person)
        else:
            recoil = HIT_SECONDS*.375
            amount = ease(t/recoil) if t<=recoil else 1-ease((t-recoil)/(HIT_SECONDS-recoil))
            position = add(ready,(0,-4*amount,0))
            guide = add(position,scale(turn(grip,SHIELD_FACE),SHIELD_ELBOW_LEAD-12*amount))
            solved = braced_arm(rest,reference,guide,grip)
        result = dict(shield)
        for n in arms:
            if ' L ' in n and 'Finger' not in n:
                par = bone_parent(n)
                result[n] = mul(inverse(solved.get(par,reference[par][1])), solved[n])
        return result
    clip('requiemguardshieldhit', HIT_SECONDS, lambda t: shield_motion(t,False),
         ((0,'start'),(HIT_SECONDS*.375,'recoil'),(HIT_SECONDS,'stop')))
    clip('requiemguardshieldbash', BASH_SECONDS, lambda t: shield_motion(t,True),
         ((0,'start'),(TIMING['shieldBashWindupSeconds'],'windup'),
          (TIMING['shieldBashHitSeconds'],'hit'),(TIMING['shieldBashRecoverySeconds'],'recovery'),(BASH_SECONDS,'stop')))
    if boxing_path:
        duration = RAISE_SECONDS['unarmed']
        for suffix, from_rest in moving_paths.items():
            group = 'requiemguardunarmed' + suffix
            clip(group, duration,
                 lambda t: from_rest(guard_ease(t/duration, ramp=.15)),
                 ((0, 'start'), (duration, 'stop')))
            clip(group+'lower', LOWER_SECONDS,
                 lambda t: from_rest(1-guard_ease(t/LOWER_SECONDS, ramp=.15)),
                 ((0, 'start'), (LOWER_SECONDS, 'stop')))
    elif first_person:
        # Keep the existing first-person arm tracks on camera changes mid-block.
        aliases = [(t, key.replace('unarmed', 'unarmed'+suffix)) for t, key in text_keys
                   if key.startswith('requiemguardunarmed') for suffix in ('stride', 'crouch')]
        text_keys = sorted(text_keys + aliases, key=lambda event: event[0])
    return encode_sequence(rows, text_keys)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for rig, filename in RIGS.items():
        source = (args.meshes/filename).read_bytes()
        assert hashlib.sha256(source).hexdigest() == SOURCES[filename], filename
        output = Path(__file__).resolve().parents[1]/'Animations'/rig
        unarmed_source=None
        if rig=='xbase_animkna.1st':
            unarmed_source=(args.meshes/BEAST_FP_FILE).read_bytes()
            assert hashlib.sha256(unarmed_source).hexdigest()==BEAST_FP_SHA256,BEAST_FP_FILE
        fp = rig.endswith('.1st')
        data = build(source,fp,unarmed_source,None if fp else (output/'requiem_ground_carry.kf').read_bytes(),
                     boxing_rig=None if fp else rig)
        kf, blend = output/'requiem_guard.kf', output/'requiem_guard.yaml'
        if args.check:
            assert kf.read_bytes() == data, kf
            assert blend.read_text() == BLEND_RULES, blend
        else:
            output.mkdir(parents=True, exist_ok=True)
            kf.write_bytes(data)
            blend.write_text(BLEND_RULES)


if __name__ == '__main__':
    main()
