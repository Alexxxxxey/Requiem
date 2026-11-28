"""Author Requiem Guard and shield motions on the official humanoid rigs.

Usage: python3 tools/build_guard_animation.py EXTRACTED_MESHES [--check]
Uses hash-checked vanilla proportions, idle grips and attachment axes only.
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


def guard_ease(t):
    # A short eased acceleration/deceleration keeps large protective turns
    # smooth without speeding up their middle beyond the existing raise time.
    t=max(0,min(1,t));ramp=.2;speed=1/(1-ramp)
    if t>1-ramp:
        return 1-guard_ease(1-t)
    if t<ramp:
        return speed*(t/2-ramp*math.sin(math.pi*t/ramp)/(2*math.pi))
    return speed*(t-ramp/2)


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


def solve(rest, reference, side, position, rotation, pole=None, soft_reach=False):
    prefix = 'Bip01 '+side+' '
    offset = sub(position, reference[prefix+'UpperArm'][0])
    if soft_reach:
        maximum = length(rest[prefix+'Forearm'][0])+length(rest[prefix+'Hand'][0])-1.5
        if length(offset)>maximum:
            offset=scale(unit(offset),maximum)
    rotations = arm_pose(rest, reference, side,
        offset, 0, elbow_pole=pole)
    hand, forearm = prefix+'Hand', prefix+'Forearm'
    rotations[hand] = rotation
    # Keep axial palm turn in forearm pronation for smooth body replacers.
    relative = mul(mul(inverse(rotations[forearm]), rotation), inverse(rest[hand][1]))
    along = unit(rest[hand][0])
    twist = (relative[0], *scale(along, dot(relative[1:], along)))
    if length(twist) > 1e-8:
        rotations[forearm] = unit(mul(rotations[forearm], unit(twist)))
    return rotations


def weapon_rotation(hand,local_axis,direction,two_hands=False):
    rotation=aim(turn(hand,local_axis),direction)
    fingers=turn(mul(rotation,hand),(1,0,0))
    fingers=unit(sub(fingers,scale(direction,dot(fingers,direction))))
    forward=(0,math.cos(math.radians(35)),math.copysign(math.sin(math.radians(35)),direction[0])) if two_hands else (0,1,0)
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
        rotation = weapon_rotation(idle_world['Bip01 R Hand'][1],weapon_axis,direction,two_hands=True)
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
    # One-hand Guard changes only the armed side. Its free arm keeps the
    # complete native idle1h pose instead of raising/re-aiming the idle wrist.
    sides=('R',) if family in ('supported','sword') else ('L','R')
    for side in sides:
        prefix = 'Bip01 '+side+' '
        shoulder = reference[prefix+'UpperArm'][0]
        if family == 'shield':
            offset = (-3, 24, -13) if first_person else (8, 23, -13)
            position = add(shoulder, offset) if side == 'L' else idle_world[prefix+'Hand'][0]
            rotation = shield_world[prefix+'Hand'][1] if side == 'L' else idle_world[prefix+'Hand'][1]
        elif family == 'unarmed':
            height = 6 if first_person else 8
            inset = 4.5 if first_person else 2
            offset = (inset,22,height) if side == 'L' else (-inset,24,height-1)
            position = add(shoulder,offset)
            # Raised fists protect the face with the palm sides toward the
            # actor. The lowered elbow is solved separately from palm facing.
            rotation = palm_rotation(-8,192 if side == 'L' else 168)
        elif side == 'R':
            # Lower the FP guard in view; lift TP protection toward the face.
            height=5 if first_person else 3
            position = add(shoulder, (-5 if family == 'supported' else -1, 25, height))
            direction = unit((-1,.08,.15))
            grip_rotation = weapon_rotation(idle_world[prefix+'Hand'][1],weapon_axis,direction)
            if first_person:
                # Roll around the unchanged blade axis so the armed elbow can
                # remain below the hand instead of filling the camera view.
                grip_rotation = mul(axis(direction,-60),grip_rotation)
            else:
                # Let the grip roll with the outward elbow without changing
                # the blade's horizontal direction or folding the wrist.
                grip_rotation = mul(axis(direction,-30),grip_rotation)
            rotation = mul(grip_rotation,idle_world[prefix+'Hand'][1])
        result[side] = position, rotation
    return result


def build(source, first_person, unarmed_source=None):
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
    for family in FAMILIES:
        native,keys=(tracks(unarmed_blocks),animation_keys(unarmed_blocks)) if family=='unarmed' and unarmed_blocks else (default_native,default_keys)
        stance = 'idlehh' if family == 'unarmed' else 'idle2c' if family in ('greatsword', 'axe') else 'idle2w' if family == 'polearm' else 'idle1h'
        # All owned clips share static skeleton translations. In particular,
        # beast vanilla stances have different animated clavicle offsets; use
        # the shipped translations for FK as well as encoding, or the paired
        # grips would drift despite a rigid target transformation.
        idle, idle_world = native_pose(native, keys[stance+': start'], names, rest)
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
            if family in ('greatsword','axe','polearm') or (family in ('sword','supported') and side=='R'):
                prefix='Bip01 '+side+' '
                neutral_forearm=mul(q,inverse(rest[prefix+'Hand'][1]))
                direction=turn(neutral_forearm,unit(rest[prefix+'Hand'][0]))
                elbow=sub(p,scale(direction,length(rest[prefix+'Hand'][0])))
                pole=sub(elbow,pose_reference[prefix+'UpperArm'][0])
                if side=='L' and family in ('greatsword','axe','polearm'):
                    pole=(0,.3,-1)
                if family in ('greatsword','axe') and not first_person:
                    right=sub(pose_reference['Bip01 R UpperArm'][0],pose_reference['Bip01 L UpperArm'][0])
                    right=unit((right[0],right[1],0));sign=1 if side=='R' else -1
                    pole=(right[0]*.6*sign,right[1]*.6*sign,-1)
                if family in ('sword','supported') and not first_person:
                    right=sub(pose_reference['Bip01 R UpperArm'][0],pose_reference['Bip01 L UpperArm'][0])
                    right=unit((right[0],right[1],0))
                    pole=(right[0],right[1],-1.1)
            solved = solve(rest,pose_reference,side,p,q,
                pole=pole,
                soft_reach=family=='shield' and side=='L')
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

    for family, (idle, final, _) in profiles.items():
        duration = RAISE_SECONDS[family]
        blend=qmix if family=='shield' else slerp
        curve=ease if family=='shield' else guard_ease
        clip('requiemguard'+family, duration,
             lambda t, idle=idle, final=final, d=duration, blend=blend, curve=curve: {n:blend(idle[n][1],final[n],curve(t/d)) for n in arms},
             ((0, 'start'), (duration, 'stop')))
        clip('requiemguard'+family+'lower', LOWER_SECONDS,
             lambda t, idle=idle, final=final, blend=blend, curve=curve: {n:blend(final[n],idle[n][1],curve(t/LOWER_SECONDS)) for n in arms},
             ((0, 'start'), (LOWER_SECONDS, 'stop')))

    idle, shield, target = profiles['shield']
    def shield_motion(t, bash):
        # Horizontal travel is deliberate: the shield face drives forward,
        # keeping the same height and facing, rather than rising beside us.
        windup, hit, recovery = (TIMING['shieldBash'+key+'Seconds'] for key in ('Windup','Hit','Recovery'))
        timeline = ((0,0),(windup,-4),(hit,13),(recovery,13),(BASH_SECONDS,0)) if bash else ((0,0),(HIT_SECONDS*.375,-4),(HIT_SECONDS,0))
        for (a, left), (b, right) in zip(timeline, timeline[1:]):
            if t <= b+1e-8:
                travel = left+(right-left)*ease((t-a)/(b-a))
                break
        else:
            travel = 0
        p, q = target['L']
        solved = solve(rest, reference, 'L', add(p, (0, travel, 0)), q, soft_reach=True)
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
        data = build(source,rig.endswith('.1st'),unarmed_source)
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
