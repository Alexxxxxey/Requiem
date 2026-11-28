"""Build Requiem's original casting gestures from vanilla skeleton proportions.

Usage: python3 tools/build_casting_animation.py EXTRACTED_MESHES [--check]
The input directory contains xbase_anim.kf, xbase_animkna.kf, xbase_anim_female.kf,
xbase_anim.1st.kf/nif and xbase_animkna.1st.kf/nif. Idle axes, proportions
and native weapon grips inform our authored arm motion. Native parent curves
are exported separately as emission references; our clips never own the body
or camera lanes. Derived left-arm variants compensate native weapon stances
through the same IK and gesture authoring.
"""
import argparse
import base64
import hashlib
import math
import struct
from pathlib import Path

from build_bed_animation import (SOURCES, add, aim, animation_keys, axis,
    boundary_value, dot, encode_sequence, inverse, length, mul, parent,
    read_kf, scale, sub, tracks, turn, unit)
from build_offhand_throw_animation import matrix_quaternion,node_transform_offset,SKELETON_SHA256,HEADER,block,string,i32,u32
from build_casting_glow import settings as glow_settings

RIGS = {'xbase_anim':'xbase_anim.kf', 'xbase_animkna':'xbase_animkna.kf',
        'xbase_anim_female':'xbase_anim.kf', 'xbase_anim.1st':'xbase_anim.1st.kf',
        'xbase_animkna.1st':'xbase_anim.1st.kf'}
FAMILIES = ('self','aimed','bound','ward','ritual')
BASE_VARIANTS = ('left','right','rightweapon','both')
STANCE_VARIANTS = {'left1h':'idle1h','left2c':'idle2c','left2w':'idle2w','leftcrossbow':'idlecrossbow'}
VARIANTS = BASE_VARIANTS+tuple(STANCE_VARIANTS)
STYLES = ('release','channel')
CLIPS = tuple((s,f,v) for s in STYLES for f in FAMILIES for v in BASE_VARIANTS)+tuple(
    (s,f,v) for s in STYLES for f in FAMILIES for v in STANCE_VARIANTS)
FINGER_HOLD_PERIOD = 2.8
FINGER_HOLD_STEPS = 84
HOLD_EMITTER_STEPS = FINGER_HOLD_STEPS
FINGER_HOLD_CLIPS = CLIPS
BEAST_FP_SHA256='f86af81e1b2e11367056a4b1fb6bb1a02c8fc507065afd04a68bd49a27f981ba'
BEAST_FP_SKELETON_SHA256='f0fed0845f93a2466240d4262349f0b731e8e28c05a07ba8c5d722e8aedd0e68'
FEMALE_SHA256='c28ba221780a0733fe9dcd87423b9387d5d1acc37da576f36cae882d5e910619'
MARKERS = ((0,'start'),(.65,'ready'),(.92,'release'),(1.08,'recovery'),(1.6,'stop'))
CHANNEL_MARKERS = ((0,'start'),(.65,'charge'),(.92,'ready'),(.94,'release'),(1.08,'recovery'),(1.6,'stop'))
BLEND_RULES = '''blending_rules:
  - from: "*"
    to: "requiemcast*"
    easing: sineInOut
    duration: 0.12
'''


def bone_parent(name):
    if 'Finger' in name:
        stem,suffix = name.split('Finger')
        if len(suffix)==1:
            return stem+'Hand'
        joint=int(suffix[1:])
        return stem+'Finger'+suffix[0]+(str(joint-1) if joint>1 else '')
    return parent(name)


def mix(a,b,t):
    if isinstance(a,tuple):
        return tuple(x+(y-x)*t for x,y in zip(a,b))
    return a+(b-a)*t


def palm_rotation(lean,yaw=0,bank=0):
    angle=math.radians(lean)
    fingers=(0,math.sin(angle),math.cos(angle))
    normal=(0,math.cos(angle),-math.sin(angle))
    across=(-1,0,0)
    q=matrix_quaternion(tuple(v[i] for i in range(3) for v in (fingers,normal,across)))
    return mul(axis((0,0,1),yaw),mul(axis((0,1,0),bank),q))


def thumb_rotation(rest,segment,side,flex,spread):
    # The thumb opposes the fingers: open it in the hand's plane, rather than
    # rolling its own tilted local Y axis and leaving it along the palm edge.
    closed=max(0,min(1,flex/68))
    if len(segment)==1:
        sign=-1 if side=='L' else 1
        opening=mix(24+spread*.55,-10,closed)
        return mul(axis((0,1,0),-sign*opening),rest)
    bend=mix(10,35,closed)
    if int(segment[1:])>1:
        bend*=.8
    return axis((0,0,1),-bend)


def self_both_thumb_rotation(rest,segment,side,time,flex,spread,first_person):
    # Fold across the palm early, beneath the curled fingers. Thumb flexion is
    # local to its opposed joint frame, not a backward roll of the whole digit.
    root=len(segment)==1
    sign=-1 if side=='L' else 1
    def thumb_frame(direction):
        forward=unit((direction[0],direction[1],-sign*direction[2]))
        if first_person:
            # Keep the native skin's roll instead of twisting the thumb base
            # to manufacture its curl plane. Bone lengths/scales stay native.
            return mul(aim(turn(rest,(1,0,0)),forward),rest)
        across=unit(sub((1,0,0),scale(forward,forward[0])))
        normal=tuple(forward[(i+1)%3]*across[(i+2)%3]-forward[(i+2)%3]*across[(i+1)%3] for i in range(3))
        return matrix_quaternion(tuple(v[i] for i in range(3) for v in (forward,across,normal)))
    frame=thumb_frame((.85,.65,.35) if first_person else (.48,.20,.85))
    prepared=frame if root else axis((0,0,1),-(35 if first_person else 55)*(.8 if int(segment[1:])>1 else 1))
    if time<=.65:
        # Curl the tip before carrying the base across the palm, including
        # beast TP thumbs whose native relaxed plane differs from the human.
        neutral=thumb_rotation(rest,segment,side,20,0)
        poses=((0,neutral),(.08,mul(axis((0,0,1),50),neutral)),(.24,prepared)) if root else (
            (0,neutral),(.10,prepared))
        for (start,a),(stop,b) in zip(poses,poses[1:]):
            if time<=stop:
                weight=max(0,min(1,(time-start)/(stop-start)))
                weight=weight*weight*(3-2*weight)
                return boundary_value((1,[(0,a,()),(1,b,())]),weight,None)
        return prepared
    if time<.92:
        # Let the other fingers open, then lift the still-forward thumb out of
        # the palm. Its joints only extend; there is no wristward tuck/roll.
        opened=thumb_rotation(rest,segment,side,4.5,22)
        poses=((.73,prepared),(.84,thumb_frame((.9,.95,.15))),(.92,opened)) if root else (
            (.73,prepared),(.92,opened))
        for (start,a),(stop,b) in zip(poses,poses[1:]):
            if time<=stop:
                weight=max(0,min(1,(time-start)/(stop-start)))
                weight=weight*weight*(3-2*weight)
                return boundary_value((1,[(0,a,()),(1,b,())]),weight,None)
        return opened
    return thumb_rotation(rest,segment,side,flex,spread)


def gesture(family,time,first_person,release_time=.92,channel=False):
    # Wrist offset from its shoulder, finger curl, palm tilt and finger spread.
    # First person lifts the wrist into the rendered eye's field of view.
    lift=6 if first_person else 0
    rest=((2,19,-13+lift),20,35,0)
    gather=((-2,16,-7+lift),55,45,0)
    ready=((3,21,-2+lift),32,25,4)
    release=((0,35,-3+lift),3,5,15)
    if family=='bound':
        ready=((3,20,-5+lift),35,35,4)
        release=((1,32,1+lift),8,5,5)
    elif family=='ritual':
        gather=((12,16,-7+lift),30,55,10)
        ready=((5,21,-4+lift),40,35,4)
        release=((3,38,6+lift),0,0,20)
    # Channel curves share the same charge and stroke as release spells. Their
    # READY key is at the end of the stroke, so they pass charge without a stop.
    poses=((0,rest),(.22,gather),(.65,ready),(release_time,release),(1.08,release),(1.6,rest))
    return sample_poses(poses,time)


def sample_poses(poses,time):
    for (start,left),(stop,right) in zip(poses,poses[1:]):
        if time<=stop:
            t=max(0,min(1,(time-start)/(stop-start)))
            t=t*t*(3-2*t)
            return tuple(mix(a,b,t) for a,b in zip(left,right))
    return poses[-1][1]


def gesture_weight(time):
    weight=max(0,min(1,time/.65)) if time<=.65 else 1 if time<=1.08 else max(0,(1.6-time)/.52)
    return weight*weight*(3-2*weight)


def cupped_pose(family,time,first_person,variant,side):
    # Authored shoulder-relative key poses. Palm yaw turns toward the volume
    # between the hands; Self does not mean a flat palm toward the camera.
    sign=-1 if side=='L' else 1
    lift=6 if first_person else 0
    rest=((sign*2,19,-13+lift),20,35,0,0,0)
    gather=((-sign*2,18,-6+lift),48,10,5,sign*35,sign*6)
    ready=((sign,22,-1+lift),46,0,14,sign*35,-sign*8)
    release=((0,33,-3+lift),4,12,17,sign*10,-sign*12)
    if family=='self':
        ready=((-sign*3,22,3+(5 if first_person else 0)),42,-10,14,sign*100,sign*12)
        release=((-sign*3,29,4+(4 if first_person else 0)),5,-8,16,sign*115,sign*16)
    elif family=='ward':
        release=((sign,33,-2+lift),2,8,23,sign*10,-sign*13)
    if variant=='both':
        if family=='aimed':
            ready=((-sign*6,22+(2 if side=='R' else 0),-2+lift+(1 if side=='R' else 0)),
                # Let the right preparation cup open slightly toward the caster.
                48 if side=='L' else 52,-10 if side=='L' else -30,15,sign*(60 if side=='L' else 90),-sign*10)
            release=((-sign*3,33,-2+lift),6,10,15,sign*40,sign*5) if side=='L' else (
                (-sign*4,31,-3+lift),9,-65,15,120,-10)
        elif family=='self':
            ready=((-sign*2,26,lift),58,-25,8,sign*130,sign*12)
            release=((-sign*2,29,lift),5,-8,22,sign*115,sign*16)
        else:
            ready=((-sign*6,22,-2+lift),48,-10,10,sign*60,-sign*10)
            release=((sign,31,1+lift),14,-10,16,sign*110,sign*14)
    pose=sample_poses(((0,rest),(.22,gather),(.65,ready),(.92,release),
        (1.08,release),(1.6,rest)),time)
    if family=='self' and variant=='both' and time<.65:
        # Reach, palm turn and wrist lean share one preparation stroke. Keep
        # the existing finger closure, but omit the separate arm-gather detour.
        moving=sample_poses(((0,rest),(.65,ready)),time)
        return moving[0],pose[1],moving[2],pose[3],moving[4],moving[5]
    if family=='ward' and variant=='both' and time<.92:
        # Raise both palms directly into the maintained Ward pose, without
        # gathering at the centre and then making a separate outward stroke.
        moving=sample_poses(((0,rest),(.92,release)),time)
        return moving[0],pose[1],moving[2],pose[3],moving[4],moving[5]
    return pose


def finger_angles(family,time,flex,spread,digit,last_digit,segment,side,variant):
    sign=-1 if side=='L' else 1
    fraction=(digit-1)/max(1,last_digit-1)
    fan=(2*fraction-1)*spread*sign
    bend=flex*(.65 if segment==0 else .8)
    if family in ('self','aimed','ward'):
        # Four distinct FP digits: leave the proximal phalanx raised and curl
        # mainly at the next joints. TP samples the same shape on its two groups.
        opened=((0,5,5),(3,9,7),(8,15,9),(13,23,12)) if family=='self' else (
            (2,4,3),(3,5,3),(6,8,5),(9,12,7))
        cupped=((12,50,25),(18,58,30),(24,68,35),(30,72,38))
        if family=='self' and variant=='both':
            cupped=((40,65,30),(44,70,34),(48,76,36),(52,80,38)) if time<=.92 else (
                (30,58,28),(34,64,32),(38,70,35),(42,74,38))
        index=min(2,int(fraction*3));part=fraction*3-index
        open_joint=mix(opened[index],opened[index+1],part)
        cup_joint=mix(cupped[index],cupped[index+1],part)
        closed=max(0,min(1,(flex-5)/45))
        angles=mix(open_joint,cup_joint,closed)
        authored=angles[segment] if last_digit>2 else angles[0] if segment==0 else angles[1]+angles[2]*.5
        weight=gesture_weight(time)
        bend=mix(bend,authored,weight)
        # Keep the full open fan at release; the narrower charge fan would
        # otherwise leave the extended digits visually bundled together.
        shaped_fan=mix(2*fraction-1,mix(-.55,.65,fraction),closed)*spread*sign
        fan=mix(fan,shaped_fan,weight)
    return fan if segment==0 else 0,bend


def fire_ritual_keys(first_person,side):
    # Grounded Fire Storm: free, slightly abducted TP arms gather at the chest.
    sign=-1 if side=='L' else 1
    rest=((sign*2,19,-7),20,35,0,0,0) if first_person else (
        (sign*10,2,-33),20,176,0,-sign*66,0)
    ready=((-sign*(1.5 if first_person else 4.5),23 if first_person else 12.5,8 if first_person else -3),48,-8,11,sign*179,sign*4)
    release=((sign*8,28,-14),12,85,19,sign*35,-sign*8) if first_person else (
        (sign*12,9,-30),12,-150,19,sign*179,-sign*8)
    return ((0,rest),(.65,ready),(.92,release),(1.08,release),(1.6,rest))


def fire_ritual_elbow(time,first_person,side):
    sign=-1 if side=='L' else 1
    if first_person:return (sign*.65,-.3,-.85)
    rest=(sign*.2,-.3,-.85)
    # Leave more space beside the torso and carry READY elbows farther forward.
    ready=(sign*.2,.6,-.85)
    return sample_poses(((0,rest),(.65,ready),(.82,rest),(1.6,rest)),time)


def fire_ritual_palm(time,first_person,side):
    poses=fire_ritual_keys(first_person,side)
    for (start,left),(stop,right) in zip(poses,poses[1:]):
        if time<=stop:
            weight=max(0,min(1,(time-start)/(stop-start)))
            weight=weight*weight*(3-2*weight)
            if not first_person and start==0:
                # The reference keeps the lowered palms relaxed until the
                # elbows bend, then turns them inward during the chest gather.
                weight=weight*weight*(2-weight)
            # Rotate the palm as one frame. Euler lean/yaw interpolation can
            # pass through an opposite forearm direction and snap its twist.
            a,b=(palm_rotation(pose[2],pose[4],pose[5])for pose in(left,right))
            return unit(boundary_value((1,[(0,a,()),(1,b,())]),weight,None))
    last=poses[-1][1]
    return palm_rotation(last[2],last[4],last[5])


def casting_pose(family,time,first_person,variant,side,channel=False):
    if family=='ritual' and variant=='both' and channel:
        # Lightning Storm: gather the same cupped energy as an empowered
        # aimed channel, draw it back, then drive directly into its held pose.
        rest=cupped_pose('aimed',0,first_person,variant,side)
        gather=cupped_pose('aimed',.22,first_person,variant,side)
        charge=cupped_pose('aimed',.65,first_person,variant,side)
        final=cupped_pose('aimed',.92,first_person,variant,side)
        sign=-1 if side=='L' else 1
        backswing=(add(charge[0],(sign*1.5,-5,3)),charge[1]+4,
                   charge[2]-5,charge[3],charge[4],charge[5])
        return sample_poses(((0,rest),(.22,gather),(.45,charge),(.65,backswing),
            (.92,final),(1.08,final),(1.6,rest)),time)
    if family=='ritual' and variant=='both' and not channel:
        poses=fire_ritual_keys(first_person,side)
        pose=sample_poses(poses,time)
        if not first_person and time<.65:
            # One smooth raise: stay wide while low, then gather at the chest.
            # Interior control points shape the arc without extra READY pauses.
            sign=-1 if side=='L' else 1
            t=max(0,time/.65);t=t*t*(3-2*t)
            points=(poses[0][1][0],(sign*15,7,-28),(sign*6,15.5,-9.5),poses[1][1][0])
            weights=((1-t)**3,3*(1-t)**2*t,3*(1-t)*t*t,t**3)
            offset=tuple(sum(p[i]*w for p,w in zip(points,weights))for i in range(3))
            return (offset,*pose[1:])
        return pose
    if family in ('self','aimed','ward'):
        return cupped_pose(family,time,first_person,variant,side)
    offset,flex,lean,spread=gesture(family,time,first_person)
    sign=-1 if side=='L' else 1
    offset=(sign*offset[0],offset[1],offset[2])
    # Ease the bilateral gathering adjustment in during windup and out during
    # recovery; both groups must still begin/end at the same relaxed pose.
    gather=gesture_weight(time)
    yaw,bank=0,0
    if variant=='both':
        target=(-sign*3,offset[1]-1,offset[2])
        offset=mix(offset,target,gather)
    if family!='self':
        yaw*=gather
    bank*=gather
    return offset,flex,lean,spread,yaw,bank


def reference_pose(source):
    native=tracks(read_kf(source))
    idle=animation_keys(read_kf(source))['idle: start']
    rest={name:(boundary_value(pos,idle,None),unit(boundary_value(rot,idle,None)))
          for name,(rot,pos,_) in native.items() if name.startswith('Bip01')
          and not any(part in name for part in ('Toe','Tail','Thigh','Calf','Foot'))}
    reference={}
    def world(name):
        if name not in reference:
            position,rotation=rest[name]
            par=bone_parent(name)
            if par:
                p,q=world(par)
                position,rotation=add(p,turn(q,position)),mul(q,rotation)
            reference[name]=(position,rotation)
        return reference[name]
    for name in rest:
        world(name)
    # Ordinary right-hand casting keeps the vanilla one-hand weapon grip.
    keys=animation_keys(read_kf(source))
    grip_time=keys['idle1h: start']
    grip={name:unit(boundary_value(native[name][0],grip_time,None)) for name in rest
          if ' R ' in name and ('Finger' in name or name.endswith(' Hand'))}
    return rest,reference,grip


def bounded_wrist(local_hand,neutral,offset,limits):
    deviation=mul(local_hand,inverse(neutral))
    along=unit(offset)
    normal=turn(neutral,(0,1,0))
    normal=unit(sub(normal,scale(along,dot(normal,along))))
    across=tuple(along[(i+1)%3]*normal[(i+2)%3]-along[(i+2)%3]*normal[(i+1)%3] for i in range(3))
    finger=turn(deviation,along)
    forward,up,sideways=(dot(finger,v) for v in (along,normal,across))
    flex=math.degrees(math.atan2(up,forward))
    lateral=math.degrees(math.atan2(sideways,math.hypot(forward,up)))
    flex=math.radians(max(-limits[0],min(limits[0],flex)))
    lateral=math.radians(max(-limits[1],min(limits[1],lateral)))
    direction=add(scale(along,math.cos(lateral)*math.cos(flex)),
        add(scale(normal,math.cos(lateral)*math.sin(flex)),scale(across,math.sin(lateral))))
    swing=aim(along,direction)
    return mul(swing,neutral)


def arm_pose(rest,reference,side,offset,lean,align_wrist=False,yaw=0,bank=0,elbow_pole=None,wrist_limits=None,palm_override=None,elbow_clearance=None):
    prefix='Bip01 '+side+' '
    clavicle,upper,lower,hand=[prefix+part for part in ('Clavicle','UpperArm','Forearm','Hand')]
    shoulder=reference[upper][0]
    direction=unit(offset)
    upper_length,lower_length=length(rest[lower][0]),length(rest[hand][0])
    reach=min(length(offset),upper_length+lower_length-.025)
    pole=elbow_pole or (-.85 if side=='L' else .85,-.35,-.65)
    perpendicular=unit(sub(pole,scale(direction,dot(pole,direction))))
    along=(upper_length**2-lower_length**2+reach**2)/(2*reach)
    center=scale(direction,along)
    radius=math.sqrt(max(0,upper_length**2-along**2))
    if elbow_clearance is not None:
        outward=(-1 if side=='L' else 1,0,0)
        current=dot(outward,add(center,scale(perpendicular,radius)))
        minimum=upper_length*elbow_clearance
        if current<minimum:
            # Move on the existing two-bone IK circle, keeping the wrist fixed
            # and choosing the closest elbow plane with enough lateral space.
            lateral=sub(outward,scale(direction,dot(outward,direction)))
            width=length(lateral);lateral=unit(lateral)
            cosine=max(-1,min(1,(minimum-dot(outward,center))/(radius*width)))
            tangent=sub(perpendicular,scale(lateral,dot(perpendicular,lateral)))
            if length(tangent)<1e-8:
                tangent=tuple(direction[(i+1)%3]*lateral[(i+2)%3]-direction[(i+2)%3]*lateral[(i+1)%3]for i in range(3))
                if tangent[2]>0:tangent=scale(tangent,-1)
            perpendicular=add(scale(lateral,cosine),scale(unit(tangent),math.sqrt(max(0,1-cosine*cosine))))
    elbow=add(shoulder,add(center,scale(perpendicular,radius)))
    wrist=add(shoulder,scale(direction,reach))
    rotations={clavicle:reference[clavicle][1],hand:palm_override or palm_rotation(lean,yaw,bank)}
    for bone,child,vector in ((upper,lower,sub(elbow,shoulder)),(lower,hand,sub(wrist,elbow))):
        baseline=reference[bone][1]
        rotations[bone]=mul(aim(turn(baseline,rest[child][0]),vector),baseline)
    if align_wrist:
        # Pronation belongs in the forearm, not a roll at the wrist seam.
        # Rotate around the forearm's own long axis: elbow/wrist positions and
        # the authored world-space palm stay fixed, while smooth skinned bodies
        # no longer absorb the whole palm turn in the Hand joint.
        relative=mul(mul(inverse(rotations[lower]),rotations[hand]),inverse(rest[hand][1]))
        along=unit(rest[hand][0])
        projection=dot(relative[1:],along)
        twist=(relative[0],*scale(along,projection))
        if length(twist)>1e-8:
            rotations[lower]=unit(mul(rotations[lower],unit(twist)))
    if wrist_limits:
        local_hand=mul(inverse(rotations[lower]),rotations[hand])
        local_hand=bounded_wrist(local_hand,rest[hand][1],rest[hand][0],wrist_limits)
        rotations[hand]=unit(mul(rotations[lower],local_hand))
    return rotations


ASIDE_GROUP='requiemcastweaponaside'
ASIDE_GROUPS=(ASIDE_GROUP,'requiemcastfreerightaside','requiemcastfreeleftaside')


def stance_parent_frame(source,group,camera_local=None,overlay=None):
    """Native Neck orientation and eye offset at a stance's reference key."""
    base=tracks(read_kf(source));keys=animation_keys(read_kf(source))
    extra=tracks(read_kf(overlay)) if overlay else {}
    extra_keys=animation_keys(read_kf(overlay)) if overlay else {}
    def sample(name):
        own=name in extra and group+': start' in extra_keys
        rotation,position,_=(extra if own else base)[name]
        time=(extra_keys if own else keys)[group+': start']
        return boundary_value(position,time,None),boundary_value(rotation,time,None)
    q=(1,0,0,0)
    for name in ('Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck'):
        _,rotation=sample(name);q=mul(q,rotation)
    head,rotation=sample('Bip01 Head')
    eye=add(head,turn(rotation,camera_local)) if camera_local is not None else (0,0,0)
    return q,eye


def build(source,first_person,camera_local=None,parent_overlay=None):
    rest,reference,grip=reference_pose(source)
    spell_q,spell_eye=stance_parent_frame(source,'idlespell',camera_local,parent_overlay)
    neck_position,neck_rotation=reference['Bip01 Neck']
    adjustments={}
    for variant,group in STANCE_VARIANTS.items():
        native_q,native_eye=stance_parent_frame(source,group,camera_local,parent_overlay)
        local_delta=mul(inverse(native_q),spell_q)
        adjustments[variant]=(local_delta,native_eye,mul(neck_rotation,mul(local_delta,inverse(neck_rotation))))
    names=[name for name in rest if any(' '+side+' ' in name for side in ('L','R'))
           and any(part in name for part in ('Clavicle','UpperArm','Forearm','Hand','Finger'))]
    # Missing tracks in a KF source do not provide a per-group exclusion. Keep
    # the weapon hand's neutral local Hand/finger keys for a preserved grip.
    last_digit=max(int(name.split('Finger')[1][0]) for name in names if 'Finger' in name)
    rows={name:[[],[],[]] for name in names}
    keys=[]
    for index,(style,family,variant) in enumerate(CLIPS):
        shift=3*index
        channel=style=='channel'
        fire_ritual=family=='ritual' and variant=='both' and not channel
        group='requiemcast'+family+('channel' if channel else '')+variant
        release_time=(1.02 if variant=='both' or family=='ritual' else .94) if channel else .92
        markers=[(release_time if name=='release' else t,name) for t,name in (CHANNEL_MARKERS if channel else MARKERS)]
        times=sorted({round(i/60,8) for i in range(97)} | {t for t,_ in markers})
        keys.extend((shift+t,group+': '+name) for t,name in markers)
        sides=('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)
        for time in times:
            rotations={}
            fingers={}
            for side in sides:
                offset,flex,lean,spread,yaw,bank=casting_pose(family,time,first_person,variant,side,channel)
                fingers[side]=(flex,spread)
                storm_ritual=family=='ritual' and variant=='both' and channel
                cupped=(family in ('self','aimed','ward') or fire_ritual or storm_ritual) and variant!='rightweapon'
                sign=-1 if side=='L' else 1
                # Put the elbow behind the intended finger direction. A fixed
                # wide pole makes the cupped/underhand poses fold sideways.
                pole=add(scale(turn(palm_rotation(lean,yaw,bank),(1,0,0)),-1),
                    (sign*.12,-.15,-.1)) if cupped else None
                if cupped and (family=='aimed' or storm_ritual) and variant=='both' and side=='R':
                    # The supporting palm rolls upward. Keep its elbow plane
                    # below the wrist through recovery instead of chasing it.
                    pole=(0,-.35,-1)
                elif cupped and family=='self' and variant=='both':
                    # Gather with the elbows outside/below the loose fists.
                    # Let the existing release return to its authored arm plane.
                    preparation=gesture_weight(time)*max(0,min(1,(flex-5)/53)) if time<=.92 else 0
                    pole=mix(pole,(sign*.85,-.35,-1),preparation)
                if fire_ritual:
                    pole=fire_ritual_elbow(time,first_person,side)
                wrist_limits=(0,0) if fire_ritual and not first_person else (40,15) if family=='self' or fire_ritual else (80,25)
                authored=arm_pose(rest,reference,side,offset,lean,
                    align_wrist=variant!='rightweapon',yaw=yaw,bank=bank,
                    elbow_pole=pole,wrist_limits=wrist_limits if cupped else None,
                    palm_override=fire_ritual_palm(time,first_person,side)if fire_ritual else None,
                    elbow_clearance=.24 if fire_ritual and not first_person else None)
                if variant in adjustments:
                    # Counter only the native stance's parent transform. Keep
                    # the shoulder attached and solve the same gesture with IK;
                    # torso, camera, equipment and the other arm keep their owners.
                    local_delta,native_eye,world_delta=adjustments[variant]
                    prefix='Bip01 '+side+' '
                    shoulder=reference[prefix+'UpperArm'][0]
                    reach=min(length(offset),length(rest[prefix+'Forearm'][0])+length(rest[prefix+'Hand'][0])-.025)
                    wrist=add(shoulder,scale(unit(offset),reach))
                    local_wrist=turn(inverse(neck_rotation),sub(wrist,neck_position))
                    target=add(native_eye,turn(local_delta,sub(local_wrist,spell_eye)))
                    adjusted_offset=sub(add(neck_position,turn(neck_rotation,target)),shoulder)
                    authored=arm_pose(rest,reference,side,adjusted_offset,lean,
                        align_wrist=True,elbow_pole=turn(world_delta,pole) if pole else None,
                        wrist_limits=((40,15) if family=='self' else (80,25)) if cupped else None,
                        palm_override=mul(world_delta,authored[prefix+'Hand']))
                rotations.update(authored)
            for name in names:
                position,q=rest[name]
                active=any(' '+side+' ' in name for side in sides)
                weapon=variant=='rightweapon' and ' R ' in name
                if active and 'Finger' in name and not weapon:
                    flex,spread=fingers['L' if ' L ' in name else 'R']
                    suffix=name.split('Finger')[1]
                    if suffix.startswith('0'):
                        if family in ('self','aimed','ward') or fire_ritual or storm_ritual:
                            flex=mix(flex,flex*(.9 if (family=='self' or fire_ritual) and variant=='both' else .45),gesture_weight(time))
                        if (family=='self' and variant=='both') or fire_ritual:
                            q=self_both_thumb_rotation(q,suffix,'L' if ' L ' in name else 'R',time,flex,spread,first_person)
                        else:
                            q=thumb_rotation(q,suffix,'L' if ' L ' in name else 'R',flex,spread)
                    else:
                        fan,bend=finger_angles('self' if fire_ritual else 'aimed' if storm_ritual else family,time,flex,spread,int(suffix[0]),last_digit,
                            int(suffix[1:] or 0),'L' if ' L ' in name else 'R',variant)
                        q=mul(axis((0,1,0),fan),axis((0,0,1),bend))
                elif active and 'Finger' not in name and not (weapon and name.endswith(' Hand')):
                    par=bone_parent(name)
                    parent_q=rotations.get(par,reference[par][1])
                    q=mul(inverse(parent_q),rotations[name])
                if weapon and ('Finger' in name or name.endswith(' Hand')):
                    q=grip[name]
                q=unit(q)
                if rows[name][0] and dot(rows[name][0][-1][1],q)<0:
                    q=scale(q,-1)
                rows[name][0].append((shift+time,q,()))
                if not rows[name][1]:
                    rows[name][1].append((0,position,()))
    # A separate supporting-arm pose cannot collide with a real right-hand
    # spell. Preserve idle1h's local grip while moving the wrist beside the hip.
    for i,group in enumerate(ASIDE_GROUPS):
        shift=3*(len(CLIPS)+i)
        keys.extend(((shift,group+': start'),(shift+1,group+': stop')))
        side='L' if group=='requiemcastfreeleftaside' else 'R'
        sign=-1 if side=='L' else 1
        offset=(sign*20,10,-22) if first_person else (sign*16,8,-30)
        rotations=arm_pose(rest,reference,side,offset,0)
        for name in names:
            _,q=rest[name]
            if ' '+side+' ' in name:
                if group==ASIDE_GROUP and ('Finger' in name or name.endswith(' Hand')):
                    q=grip[name]
                elif 'Finger' not in name:
                    par=bone_parent(name)
                    # A relaxed free hand follows its forearm, without a bent
                    # wrist or a weapon-shaped finger grip.
                    if not name.endswith(' Hand'):
                        q=mul(inverse(rotations.get(par,reference[par][1])),rotations[name])
            q=unit(q)
            if dot(rows[name][0][-1][1],q)<0:
                q=scale(q,-1)
            rows[name][0].extend(((shift,q,()),(shift+1,q,())))
    return encode_sequence(rows,keys)


def hold_wave(fraction,side):
    # The held part of IMG_0938: smooth arm drift, forearm turn and a loose cup.
    # The final flash/thrust in the reference belongs to release, not this loop.
    envelope=math.sin(math.pi*fraction)**2
    arc=envelope*math.sin(2*math.pi*fraction+(.4 if side=='R' else 0))
    return envelope,arc


def finger_hold_rotation(name,rotation,style,family,variant,fraction):
    if 'Finger' not in name or variant=='rightweapon':
        return rotation
    side='L' if ' L ' in name else 'R'
    active=variant=='both' or (side=='L' if variant.startswith('left') else side=='R')
    if not active:
        return rotation
    suffix=name.split('Finger')[1];digit=int(suffix[0]);joint=int(suffix[1:] or 0)
    if digit==0 and joint==0:
        return rotation
    envelope,_=hold_wave(fraction,side)
    wave=envelope*(.8+.2*math.sin(2*math.pi*fraction+digit*.55+joint*.18+(.35 if side=='R' else 0)))
    amplitude=(16.0 if joint==0 else 12.0 if joint==1 else 8.0)
    if family in ('self','ritual') and variant=='both' and style=='release':amplitude*=.45
    if digit==0:amplitude=1.0
    direction=(1 if style=='channel' else -1)*(-1 if digit==0 else 1)
    return mul(rotation,axis((0,0,1),direction*amplitude*wave))


def with_finger_holds(data,first_person):
    """Coordinated arm/palm/finger holds; the original cast clock stays frozen."""
    assert FINGER_HOLD_PERIOD<3
    blocks=read_kf(data);bones=tracks(blocks);markers=animation_keys(blocks)
    rows={name:[list(rotation[1]),list(position[1]),list(scale_keys[1])]
          for name,(rotation,position,scale_keys) in bones.items()}
    keys=[(time,key)for key,time in markers.items()]
    left_strength={}
    for style in STYLES:
        for family in FAMILIES:
            delta=0
            for variant in('left',)+tuple(STANCE_VARIANTS):
                group='requiemcast'+family+('channel'if style=='channel'else'')+variant
                ready=markers[group+': ready'];near=ready+(.10 if style=='release'else -.10)
                for part in('UpperArm','Forearm','Hand'):
                    rotation=bones['Bip01 L '+part][0]
                    a,b=(unit(boundary_value(rotation,time,None))for time in(ready,near))
                    delta=max(delta,math.degrees(2*math.acos(min(1,abs(dot(a,b))))))
            left_strength[style,family]=min(1,12/max(delta,1e-8))
    for index,(style,family,variant) in enumerate(FINGER_HOLD_CLIPS):
        group='requiemcast'+family+('channel' if style=='channel' else '')+variant
        ready=markers[group+': ready'];first,last=(markers[group+': '+key]for key in ('start','stop'))
        shift=3*(len(CLIPS)+len(ASIDE_GROUPS)+index)
        hold=group.replace('requiemcast','requiemcast_hold_',1)
        keys.extend(((shift,hold+': start'),(shift,hold+': loop start'),
            (shift+FINGER_HOLD_PERIOD,hold+': loop stop'),(shift+FINGER_HOLD_PERIOD,hold+': stop')))
        segments={name:(rotation[0],[row for row in rotation[1]if first<=row[0]<=last])
                  for name,(rotation,_,_)in bones.items()}
        prepared={name:unit(boundary_value(segment,ready,None))for name,segment in segments.items()}
        targets={};strength={}
        for side in(('L','R')if variant=='both'else('L',)if variant.startswith('left')else('R',)):
            names=['Bip01 '+side+' '+part for part in('UpperArm','Forearm','Hand')]
            near=ready+(.10 if style=='release'else -.10)
            delta=0
            for name in names:
                q=unit(boundary_value(segments[name],near,None))
                if dot(prepared[name],q)<0:q=scale(q,-1)
                targets[name]=q
                delta=max(delta,math.degrees(2*math.acos(min(1,abs(dot(prepared[name],q))))))
            # Keep the compact TP ritual's elbows forward during its drift.
            limit=4 if family=='ritual' and variant=='both' and style=='release' and not first_person else 12
            strength[side]=left_strength[style,family]if variant.startswith('left')else min(1,limit/max(delta,1e-8))
        for name,(rotation,_,_) in bones.items():
            pose=prepared[name]
            side='L'if ' L 'in name else 'R'
            active=variant=='both' or (side=='L'if variant.startswith('left')else side=='R')
            grip=variant=='rightweapon' and ('Finger'in name or name.endswith(' Hand'))
            moving=active and not grip and not name.endswith((' Clavicle',' Finger0'))
            fractions=[i/FINGER_HOLD_STEPS for i in range(FINGER_HOLD_STEPS+1)]if moving else(0,1)
            for fraction in fractions:
                q=pose
                if active and 'Finger'in name:
                    q=finger_hold_rotation(name,pose,style,family,variant,fraction)
                elif moving:
                    envelope,arc=hold_wave(fraction,side)
                    # Blend a bounded slice of the existing stance-corrected
                    # IK poses. A hold must not inherit a source elbow-pole
                    # turn's transient speed or replay the original windup.
                    q=unit(mix(pose,targets[name],envelope*strength[side]))
                    fire_ritual=family=='ritual' and variant=='both' and style=='release'
                    if name.endswith(' Hand')and (family in('self','aimed','ward') or fire_ritual or (family=='ritual' and variant=='both' and style=='channel')):
                        neutral_group='requiemcastfree'+('left'if side=='L'else'right')+'aside'
                        neutral=unit(boundary_value(rotation,markers[neutral_group+': start'],None))
                        limits=(0,0) if fire_ritual and not first_person else (40,15)if family=='self' or fire_ritual else(80,25)
                        q=bounded_wrist(q,neutral,bones[name][1][1][0][1],limits)
                    if name.endswith(' Forearm'):
                        along=unit(bones['Bip01 '+side+' Hand'][1][1][0][1])
                        q=mul(q,axis(along,(-1 if side=='L'else 1)*5*arc))
                q=unit(q)
                if dot(rows[name][0][-1][1],q)<0:q=scale(q,-1)
                rows[name][0].append((shift+FINGER_HOLD_PERIOD*fraction,q,()))
    return encode_sequence(rows,keys)


SOCKET_NAME='Bip01 L Requiem Cast'
SOCKET_FILE='requiem_casting_socket.nif'

def build_center_socket(position):
    """Use the existing supported BONE extension scheme, below actual LeftArm."""
    identity=(0,0,0,1,0,0,0,1,0,0,0,1,1)
    def node(name,transform,children,extra=-1):
        return block('NiNode',string(name)+i32(extra)+i32(-1)
            +struct.pack('<H13f3f',0x000c,*transform,0,0,0)+u32(0)+u32(0)
            +u32(len(children))+b''.join(i32(child)for child in children)+u32(0))
    transform=(*position,*identity[3:])
    return(HEADER+u32(4)+node('RequiemCastingSocketRoot',identity,(1,))
        +node('Bip01 L Hand',identity,(2,))+node(SOCKET_NAME,transform,(),3)
        +block('NiStringExtraData',i32(-1)+u32(8)+string('BONE'))+u32(1)+i32(0))


def with_center_socket(data,position,gather_fraction):
    """One live particle system follows the same main/hold KF clock as both arms."""
    blocks=read_kf(data);bones=tracks(blocks);keys=animation_keys(blocks)
    rows={name:[list(channel[1])for channel in channels]for name,channels in bones.items()}
    positions=[]
    def hand(side,time):
        p,q=(0,0,0),(1,0,0,0)
        for part in('Clavicle','UpperArm','Forearm','Hand'):
            rotation,translation,_=sampled['Bip01 '+side+' '+part]
            p=add(p,turn(q,boundary_value(translation,time,None)))
            q=unit(mul(q,boundary_value(rotation,time,None)))
        return p,q
    for style,family,variant in CLIPS:
        base='requiemcast'+family+('channel'if style=='channel'else'')+variant
        for group,held in((base,False),(base.replace('requiemcast','requiemcast_hold_',1),True)):
            start,stop=(keys[group+': '+key]for key in('start','stop'))
            if variant!='both':
                positions.extend((time,position,())for time in(start,stop));continue
            # Restrict interpolation to this clip; full KF lists span160 states.
            sampled={name:((rotation[0],[row for row in rotation[1]if start<=row[0]<=stop]),translation,scale_keys)
                for name,(rotation,translation,scale_keys)in bones.items()
                if name.endswith((' Clavicle',' UpperArm',' Forearm',' Hand'))}
            # Sample actual encoded rotations, preserving all accepted arm keys.
            raw_times={time for rotation,_,_ in bones.values()for time,_,_ in rotation[1]if start<=time<=stop}
            # Keep the fast Fire Storm palm turn's attachment accurate between
            # arm keys as well as at their endpoints.
            rate=360 if family=='ritual' and variant=='both' and style=='release' and not held else 120
            steps=math.ceil((stop-start)*rate)
            raw_times.update(start+(stop-start)*i/steps for i in range(steps+1))
            times=sorted({struct.unpack('<f',struct.pack('<f',time))[0]for time in raw_times})
            gather_end=(keys[base+': ready']-keys[base+': start'])*gather_fraction
            for time in times:
                lp,lq=hand('L',time);rp,rq=hand('R',time)
                left,right=add(lp,turn(lq,position)),add(rp,turn(rq,position))
                target=turn(inverse(lq),sub(scale(add(left,right),.5),lp))
                t=1 if held else min(1,max(0,(time-start)/gather_end))
                t=t*t*(3-2*t)
                positions.append((time,mix(position,target,t),()))
    positions.sort(key=lambda row:row[0])
    rows[SOCKET_NAME]=[[(time,(1,0,0,0),())for time,_,_ in positions],positions,[]]
    text=next(value[2]for kind,value in blocks if kind=='NiTextKeyExtraData')
    return encode_sequence(rows,text)


def emitter_frames(data,source,skeleton=None,skeleton_hash=SKELETON_SHA256):
    """Palm frames at the two gameplay emission keys of the actual shipped KF."""
    bones=tracks(read_kf(data));keys=animation_keys(read_kf(data))
    rest,reference,_=reference_pose(source)
    anchor=reference['Bip01 Neck'][0]
    camera_local=None
    if skeleton is not None:
        assert hashlib.sha256(skeleton).hexdigest()==skeleton_hash
        # Vanilla beast FP has no Camera node; OpenMW tracks its Head attachment.
        camera_name='Head' if skeleton_hash==BEAST_FP_SKELETON_SHA256 else 'Camera'
        camera=struct.unpack_from('<13f',skeleton,node_transform_offset(skeleton,camera_name))
        camera_local=camera[:3]
        p,q=reference['Bip01 Head'];anchor=add(p,turn(q,camera[:3]))
    def palms(sampled,time,variant):
        world={}
        def pose(name):
            if name not in world:
                par=bone_parent(name)
                p,q=pose(par)if par in sampled else reference[par]
                rotation,position,_=sampled[name]
                world[name]=(add(p,turn(q,position[1][0][1])),mul(q,boundary_value(rotation,time,None)))
            return world[name]
        frames={}
        for side in (('L','R')if variant=='both'else('L',)if variant.startswith('left')else('R',)):
            p,q=pose('Bip01 '+side+' Hand')
            frames['Left'if side=='L'else'Right']=(p,turn(q,(1,0,0)),turn(q,(0,1,0)))
        return frames
    groups={}
    for family in FAMILIES:
        for variant in VARIANTS:
            group='requiemcast'+family+variant
            frames={key+side:frame for key in ('ready','release')
                for side,frame in palms(bones,keys[group+': '+key],variant).items()}
            groups[group]={'readyTime':keys[group+': ready']-keys[group+': start'],
                'releaseTime':keys[group+': release']-keys[group+': start'],**frames}
    holds={}
    for style,family,variant in FINGER_HOLD_CLIPS:
        hold='requiemcast_hold_'+family+('channel'if style=='channel'else'')+variant
        first,last=(keys[hold+': '+key]for key in ('start','stop'))
        sampled={name:((rotation[0],[row for row in rotation[1]if first<=row[0]<=last]),position,scale_keys)
            for name,(rotation,position,scale_keys)in bones.items()
            if name.endswith((' Clavicle',' UpperArm',' Forearm',' Hand'))}
        series={}
        for i in range(HOLD_EMITTER_STEPS+1):
            time=first+(last-first)*i/HOLD_EMITTER_STEPS
            for side,frame in palms(sampled,time,variant).items():
                series.setdefault(side,[]).append(frame)
        packed={}
        for side,frames in series.items():
            data=bytearray()
            for position,forward,normal in frames:
                values=[round(v*4096)for v in position]
                values.extend(max(-32767,min(32767,round(v*32767)))for vector in(forward,normal)for v in vector)
                data.extend(struct.pack('<3i6h',*values))
            packed[side]={'count':len(frames),'packed':base64.b64encode(data).decode('ascii')}
        holds[hold]={'step':(last-first)/HOLD_EMITTER_STEPS,**packed}
    return {'anchor':anchor,'referenceNeck':reference['Bip01 Neck'],
        'cameraLocal':camera_local or (0,0,0),'groups':groups,'holds':holds}


def encode_emitters(rigs):
    def lua(value):
        if isinstance(value,dict):
            return '{'+','.join("['"+key+"']="+lua(v) for key,v in value.items())+'}'
        if isinstance(value,tuple):return '{'+','.join(lua(v) for v in value)+'}'
        if isinstance(value,str):return "'"+value+"'"
        return format(value,'.8g')
    out='-- GENERATED by tools/build_casting_animation.py; authored palm frames, not engine bone getters.\nlocal rigs={\n'
    out+='\n'.join("['"+rig+"']="+lua(value)+',' for rig,value in rigs.items())
    return out+"\n}\nreturn rigs\n"


def compact_parent_track(channel, boundaries, tolerance):
    """Bounded-error reduction of native reference curves (no motion changes)."""
    rotation=len(channel[1][0][1])==4
    rows=channel[1]
    times=sorted({t for t,_,_ in rows}|{t for t in boundaries if rows[0][0]<t<rows[-1][0]})
    values=[boundary_value(channel,t,None) for t in times]
    protected={0,len(times)-1}|{i for i,t in enumerate(times) if t in boundaries}
    retained=set(protected)
    def error(a,b):
        # Quaternion chord distance is sign-independent and stable near zero.
        if rotation:return min(length(sub(a,b)),length(add(a,b)))
        return length(sub(a,b))
    def reduce(start,stop):
        if stop<=start+1:return
        pair=(channel[0],[(times[start],values[start],()),(times[stop],values[stop],())])
        worst,index=0,None
        for i in range(start+1,stop):
            distance=error(values[i],boundary_value(pair,times[i],None))
            if distance>worst:worst,index=distance,i
        if worst>tolerance:
            retained.add(index);reduce(start,index);reduce(index,stop)
    stops=sorted(protected)
    for a,b in zip(stops,stops[1:]):reduce(a,b)
    return tuple((times[i],*values[i]) for i in sorted(retained))


def encode_parents(source,first_person=False):
    """Native parent lanes remain active underneath our arm-only gestures."""
    blocks=read_kf(source);native=tracks(blocks);keys=animation_keys(blocks)
    names=('Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck')
    if first_person:names+=('Bip01 Head',)
    def array(value):
        if isinstance(value,(tuple,list)):return '{'+','.join(array(v) for v in value)+'}'
        return format(value,'.8g')
    def packed(rows,rotation):
        # Packed references avoid thousands of Lua tables in each actor context.
        # Original float32 time, 1/4096-unit positions, signed16 quaternions.
        data=bytearray()
        for time,*value in rows:
            values=unit(tuple(value)) if rotation else value
            values=[round(v*(32767 if rotation else 4096)) for v in values]
            data.extend(struct.pack('<f4h' if rotation else '<f3i',time,*values))
        return "decode('"+base64.b64encode(data).decode('ascii')+"')"
    lines=['-- GENERATED native parent reference curves; arm clips remain Requiem-authored.',
        '-- Source SHA256: '+hashlib.sha256(source).hexdigest(),
        "local decode=require('scripts.Requiem.casting_curve_codec').decode",'local bones={}']
    for name in names:
        rotation,position,_=native[name]
        # Sub-millimetre position and <0.002-degree local rotation error. This
        # removes repeated native samples without changing the arm animation.
        r=compact_parent_track(rotation,set(),1e-5)
        p=compact_parent_track(position,set(),5e-4)
        lines.append("bones['"+name+"']={rotation="+packed(r,True)+',position='+packed(p,False)+'}')
    groups={key[:-7]:time for key,time in keys.items() if key.endswith(': start')}
    lines.append('local groups={'+','.join("['"+k+"']="+array(v) for k,v in groups.items())+'}')
    reference_time=keys.get('idle: start',keys.get('idlehh: start',min(groups.values())))
    lines.append('return {bones=bones,groups=groups,referenceTime='+array(reference_time)+'}')
    return '\n'.join(lines)+'\n'


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    emitters={}
    _,_,glow_position,glow_bone,gather_fraction=glow_settings()
    assert glow_bone==SOCKET_NAME and 0<gather_fraction<=1
    for rig,filename in RIGS.items():
        source=(args.meshes/filename).read_bytes()
        assert hashlib.sha256(source).hexdigest()==SOURCES[filename],filename
        output=Path(__file__).resolve().parents[1]/'Animations'/rig
        beast_first=rig=='xbase_animkna.1st'
        skeleton=(args.meshes/('xbase_animkna.1st.nif' if beast_first else 'xbase_anim.1st.nif')).read_bytes() if rig.endswith('.1st') else None
        if skeleton:assert hashlib.sha256(skeleton).hexdigest()==(BEAST_FP_SKELETON_SHA256 if beast_first else SKELETON_SHA256)
        camera_local=struct.unpack_from('<3f',skeleton,node_transform_offset(skeleton,'Head' if beast_first else 'Camera')) if skeleton else None
        overlay=(args.meshes/'xbase_animkna.1st.kf').read_bytes() if beast_first else (
            (args.meshes/'xbase_anim_female.kf').read_bytes() if rig=='xbase_anim_female' else None)
        if overlay:assert hashlib.sha256(overlay).hexdigest()==(BEAST_FP_SHA256 if beast_first else FEMALE_SHA256)
        data=with_center_socket(with_finger_holds(build(source,rig.endswith('.1st'),camera_local,overlay),rig.endswith('.1st')),glow_position,gather_fraction)
        emitters[rig]=emitter_frames(data,source,skeleton,BEAST_FP_SKELETON_SHA256 if beast_first else SKELETON_SHA256)
        if rig=='xbase_anim_female':
            parent_source=(args.meshes/'xbase_anim_female.kf').read_bytes()
            assert hashlib.sha256(parent_source).hexdigest()==FEMALE_SHA256
            parent_file=Path(__file__).resolve().parents[1]/'scripts/Requiem/casting_parents_female.lua'
            parent_data=encode_parents(parent_source)
            if args.check:assert parent_file.read_text()==parent_data,parent_file
            else:parent_file.write_text(parent_data)
        if rig!='xbase_anim_female':
            suffix={'xbase_anim':'human','xbase_animkna':'beast','xbase_anim.1st':'first','xbase_animkna.1st':'firstbeast'}[rig]
            parent_source=source
            if beast_first:
                parent_source=(args.meshes/'xbase_animkna.1st.kf').read_bytes()
                assert hashlib.sha256(parent_source).hexdigest()==BEAST_FP_SHA256
            parent_file=Path(__file__).resolve().parents[1]/('scripts/Requiem/casting_parents_'+suffix+'.lua')
            parent_data=encode_parents(parent_source,rig.endswith('.1st'))
            if args.check:assert parent_file.read_text()==parent_data,parent_file
            else:parent_file.write_text(parent_data)
        socket=output/SOCKET_FILE
        socket_data=build_center_socket(glow_position)
        if args.check:assert socket.read_bytes()==socket_data,socket
        else:socket.write_bytes(socket_data)
        kf,blend=output/'requiem_casting.kf',output/'requiem_casting.yaml'
        if args.check:
            assert data==kf.read_bytes(),kf
            assert blend.read_text()==BLEND_RULES,blend
        else:
            kf.write_bytes(data)
            blend.write_text(BLEND_RULES)
    emitter_file=Path(__file__).resolve().parents[1]/'scripts/Requiem/casting_emitters.lua'
    generated=encode_emitters(emitters)
    if args.check:assert emitter_file.read_text()==generated,emitter_file
    else:emitter_file.write_text(generated)


if __name__=='__main__':
    main()
