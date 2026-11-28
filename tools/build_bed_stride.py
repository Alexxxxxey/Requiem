"""Build shared furniture alignment strides; preserve non-profile consumers."""
import argparse
import hashlib
import math
import json
import re
from functools import lru_cache
from pathlib import Path

from build_bed_animation import (SOURCES, ZERO, add, axis, animation_keys, boundary_value, dot,
                                 encode_sequence, inverse, make_pose, mul, parent, read_kf, scale, tracks, turn, unit, cycle_periods)

# The Lua selector uses the same elevation rings and rounds azimuth within each ring.
ELEVATIONS = (-90, -75, -60, -45, -30, -20, -10, -5, 0, 5, 10, 20, 30, 45, 60, 75, 90)
ENDPOINTS = {'bed': (0,75,48), 'ground': (0,54,11), 'high': (0,75,88),
             'climb': (0,75,142), 'floor': (0,0,0),
             'chairfront': (0,28,0), 'chairleft': (-52,-20,0), 'chairright': (52,-20,0)}

BLEND_RULES = """blending_rules:
  - from: "*"
    to: "requiemstride*"
    easing: linear
    duration: 0
  - from: "requiemchairstep*"
    to: "requiemstride*"
    easing: sineInOut
    duration: 0.1
"""

LEAD_BLEND_RULES = """blending_rules:
  - from: "*"
    to: "requiembedlead"
    easing: sineInOut
    duration: 0.32
"""

FLOOR_BLEND_RULES = BLEND_RULES + """  - from: "requiemchairstepbed*"
    to: "requiemstridefloor0"
    easing: sineInOut
    duration: 0.22
  - from: "requiembednorth*"
    to: "requiemstridefloor0"
    easing: sineInOut
    duration: 0.22
  - from: "requiembedsouth*"
    to: "requiemstridefloor0"
    easing: sineInOut
    duration: 0.22
""" + ''.join(f'''  - from: "{source}"
    to: "requiemstridefloor0"
    easing: sineInOut
    duration: 0.16
''' for source in (*(f'requiemchair{height}*' for height in range(20, 81, 5)),
                   'requiemchairleft*', 'requiemchairright*', 'requiemcushion*'))


def bed_walk_lead(floor_bank):
    """Same near-ray joint clocks as the floor/bed stride, while physics still moves the actor."""
    blocks = read_kf(floor_bank)
    rows = {name: [samples for _, samples in channels] for name, channels in tracks(blocks).items()}
    root = inverse(unit(rows['Bip01'][0][0][1]))
    pelvis = []
    for t, _, extra in rows['Bip01 Pelvis'][1]:
        phase = t % 2 or 2
        distance = (2-phase)*64 if phase >= 1 else 64+(1-phase)*448/(1-1/64)
        drop = hip_motion(None, distance)[2]
        pelvis.append((t, turn(root, (0, 0, 76-drop)), extra))
    rows['Bip01 Pelvis'][1] = pelvis
    for side in ('L','R'):
        for part in ('Thigh','Calf','Foot'):
            channels = rows[f'Bip01 {side} {part}']
            channels[0] = [key for key in channels[0] if key[0] % 2 == 0 or key[0] % 2 >= 1]
    keys = sorted((time, key.replace('requiemstridefloor0','requiembedlead'))
                  for key,time in animation_keys(blocks).items())
    return encode_sequence(rows, keys, cycle_periods(blocks))


def directions():
    for degrees in ELEVATIONS:
        tilt = math.radians(degrees)
        count = max(1, math.floor(64*math.cos(tilt)+.5))
        for i in range(count):
            yaw = i*2*math.pi/count
            yield math.cos(tilt)*math.cos(yaw), math.cos(tilt)*math.sin(yaw), math.sin(tilt)


STEP_LENGTH=48
STEP_LIFT=8
HIP_DROP=6

def ease(x):return x*x*x*(x*(x*6-15)+10)

def contact(remaining,lead,length=STEP_LENGTH,lift=STEP_LIFT):
    """Foot plant in destination space, and clearance during its swing.

    The leading foot advances first, the other follows, and both finish in
    the exact neutral stance. Direction chooses the leading anatomical side:
    a lateral step opens the feet rather than crossing them.
    """
    cycle=math.floor(remaining/length)
    phase=remaining/length-cycle
    low,high=(.55,1)if lead else(.05,.45)
    if phase<=low:return cycle*length,0,True
    if phase>=high:return (cycle+1)*length,0,True
    progress=(phase-low)/(high-low)
    return (cycle+ease(progress))*length,lift*math.sin(math.pi*progress)**2,False

def hip_motion(direction,remaining,profile=None):
    if not profile:return 0,0,HIP_DROP*ease(min(1,remaining/8))*ease(min(1,remaining/4))
    envelope=ease(min(1,remaining/profile['settleDistance']))*ease(min(1,remaining/profile['neutralDistance']))
    phase=2*math.pi*remaining/profile['stepLength']
    lateral=profile['hipSway']*math.sin(phase)*envelope
    bob=(profile['hipDrop']+profile['hipBob']*math.sin(phase)**2)*envelope
    return -direction[1]*lateral,direction[0]*lateral,bob

def ray_time(remaining):
    return 2-remaining/64 if remaining<=64 else 1-(remaining-64)/448*(1-1/64)

@lru_cache(maxsize=4)
def gait(source,profile_json=''):
    """One set of contact-IK rotations, shared by all existing KF families."""
    profile=json.loads(profile_json) if profile_json else None
    original = read_kf(source)
    idle = animation_keys(original)['idle: start']
    bones = tracks(original)
    rows={}
    for name in bones:
        if not name.startswith('Bip01'):
            continue
        rot, pos, _ = bones[name]
        q, p = boundary_value(rot,idle,None), boundary_value(pos,idle,None)
        rows[name] = [[(0,q,())] if q else [], [(0,p,())] if p else [], []]
    rows['Bip01'][1] = [(0,ZERO,())]
    root = inverse(unit(rows['Bip01'][0][0][1]))
    names=['Bip01','Bip01 Pelvis']+['Bip01 '+b for b in ('Spine','Spine1','Spine2','Neck','Head')]
    for side in ('L','R'):
        names+=['Bip01 '+side+' '+b for b in ('Clavicle','UpperArm','Forearm','Hand','Thigh','Calf','Foot')]
    rest,reference={},{}
    for name in names:
        p,q=rows[name][1][0][1],unit(rows[name][0][0][1]);rest[name]=p,q
        par=parent(name)
        if par:
            pp,pq=reference[par];reference[name]=add(pp,turn(pq,p)),mul(pq,q)
        else:reference[name]=p,q
    neutral=make_pose('stand',rest,reference,False,{'stand':((0,0,76),0,0,None,None)})
    world={}
    for name,(p,q)in neutral.items():
        par=parent(name)
        if par:
            pp,pq=world[par];world[name]=add(pp,turn(pq,p)),mul(pq,q)
        else:world[name]=p,q
    feet=[world['Bip01 '+side+' Foot'][0]for side in ('L','R')]
    legs=['Bip01 '+side+' '+part for side in ('L','R')for part in ('Thigh','Calf','Foot')]
    moving=legs+(['Bip01 '+side+' '+part for side in ('L','R')for part in ('UpperArm','Forearm','Hand')]if profile else [])
    rays = list(directions())
    period = 2*len(rays)
    cycles={name:period for name in moving}
    for name in moving:rows[name][0]=[(0,neutral[name][1],())]
    # Short contacts need dense samples. Far connections use the same planted
    # gait at a coarser distance grid; no far/near phase reset is introduced.
    distances=[*range(512,64,-4),*range(64,-1,-1)]
    for index,direction in enumerate(rays):
        left_leads=direction[0]>=0
        for remaining in distances:
            ankle=[]
            for side,foot in enumerate(feet):
                plant,lift,_=contact(remaining,left_leads if side==0 else not left_leads,
                                     profile['stepLength']if profile else STEP_LENGTH,profile['stepLift']if profile else STEP_LIFT)
                ankle.append(add(add(foot,scale(direction,plant)),(0,0,lift)))
            sway_x,sway_y,bob=hip_motion(direction,remaining,profile)
            hip=add(scale(direction,remaining),(sway_x,sway_y,76-bob))if profile else add(scale(direction,remaining),(0,0,76-HIP_DROP*ease(min(1,remaining/8))))
            pose=make_pose('gait',rest,reference,False,{'gait':(hip,0,0,ankle,None)})
            if profile:
                weight=ease(min(1,remaining/profile['settleDistance']))
                wave=math.sin(2*math.pi*remaining/profile['stepLength'])*(.4+.6*abs(direction[1]))
                for side,sign in [('L',1),('R',-1)]:
                    pref='Bip01 '+side+' ';swing=sign*profile['armSwingDegrees']*wave*weight
                    bend=profile['elbowBendDegrees']*weight
                    upper=mul(axis((1,0,0),swing),reference[pref+'UpperArm'][1])
                    fore=mul(axis((1,0,0),swing-bend),reference[pref+'Forearm'][1])
                    hand=mul(axis((1,0,0),swing-bend),reference[pref+'Hand'][1])
                    for n,q,parq in [('UpperArm',upper,reference[pref+'Clavicle'][1]),('Forearm',fore,upper),('Hand',hand,fore)]:
                        pose[pref+n]=(pose[pref+n][0],mul(inverse(parq),q))
            for name in moving:
                q=pose[name][1]
                if remaining<4:
                    base=neutral[name][1]
                    if dot(q,base)<0:q=scale(q,-1)
                    w=ease(remaining/4);q=unit(add(scale(base,1-w),scale(q,w)))
                keys=rows[name][0]
                if dot(keys[-1][1],q)<0:q=scale(q,-1)
                keys.append((2*index+ray_time(remaining),q,()))
    return rows,root,cycles

def stride(source, family,profile=None):
    common,root,cycles=gait(source,json.dumps(profile,sort_keys=True)if profile else '')
    rows={name:[*channels]for name,channels in common.items()}
    cycles=dict(cycles)
    rays=list(directions());period=2*len(rays)
    cycles['Bip01 Pelvis']=period
    pelvis = rows['Bip01 Pelvis'][1] = []
    heights = rows['Bip01'][1] = []
    keys = []
    x, y, drop = ENDPOINTS[family]
    # An exact cycle boundary is also the end of the vertical approach.
    pelvis.append((0,turn(root,(x,y,76)),()))
    for index, direction in enumerate(rays):
        for distance in ([*range(512,64,-4),*range(64,-1,-1)]if profile else (512,64,8,7,6,5,4,3,2,1,0)):
            # Returning the neutral joint rotations also lengthens the legs.
            # Raise the pelvis with that same blend, rather than burying the
            # planted soles for the last few units of the stopping step.
            sx,sy,bob=hip_motion(direction,distance,profile)
            p=add((x+sx,y+sy,76-bob),scale(direction,distance))
            pelvis.append((2*index+ray_time(distance),turn(root,p),()))
    # The pelvis repeats the same paths for every support height. OpenMW
    # extracts horizontal movement from Bip01 but retains its vertical offset.
    offsets = (0,) if family=='floor' else range(-160,61,5) if family.startswith('chair') else range(-80,81,5)
    for tier, offset in enumerate(offsets):
        start = tier*period
        z = offset-drop
        group = 'requiemstride'+family+str(tier)
        heights.extend(((start+1/64,(0,0,z),()),(start+period,(0,0,z),())))
        keys.append((start,group+': start'))
        for index in range(len(rays)):
            keys.append((start+2*(index+1),group+': e%03d'%index))
        keys.append((start+period,group+': stop'))
    return encode_sequence(rows,keys,cycles)


def append_pillow_support(bank,family,step):
    """Add height-only tiers; retain every existing gait key and group."""
    assert family in ('bed','ground','high','climb') and step>0
    parsed=read_kf(bank);channels=tracks(parsed);keys=animation_keys(parsed);cycles=cycle_periods(parsed)
    assert all(channel[0]==1 for chs in channels.values()for channel in chs)
    assert not any('pillow'in name for name in keys),'support tiers already exist'
    period=cycles['Bip01 Pelvis'];rays=len(list(directions()));assert abs(period-2*rays)<1e-6
    rows={n:[list(channel[1])for channel in chs]for n,chs in channels.items()};text=[(time,key)for key,time in keys.items()]
    old_stop=max(keys.values());added=[];drop=ENDPOINTS[family][2]
    # One unused period keeps old terminal values and all old text clocks intact.
    start=old_stop+period
    for offset in range(step,81,step):
        if offset%5==0:continue
        group='requiemstride'+family+'pillow'+str(offset);z=offset-drop
        rows['Bip01'][1].extend([(start+1/64,(0,0,z),()),(start+period,(0,0,z),())])
        text.append((start,group+': start'))
        text.extend((start+2*(index+1),group+': e%03d'%index)for index in range(rays))
        text.append((start+period,group+': stop'));added.append(group);start+=period
    output=encode_sequence(rows,text,cycles)
    return output,dict(family=family,added_groups=added,prior_sha256=hashlib.sha256(bank).hexdigest(),output_sha256=hashlib.sha256(output).hexdigest(),scope='Height/text-key extension only; original gait/controller cycles retained')


def pillow_support_step():
    config=(Path(__file__).resolve().parents[1]/'scripts/Requiem/balance_config.lua').read_text()
    return int(re.search(r'pillowContactStepUnits\s*=\s*(\d+)',config).group(1))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--rig',action='append',choices=['xbase_anim','xbase_animkna'])
    parser.add_argument('--family',action='append',choices=list(ENDPOINTS))
    parser.add_argument('--output-root',type=Path)
    parser.add_argument('--profile',type=Path,default=Path(__file__).parent/'animation_assets/furniture_study/chair_approach_v1.json')
    parser.add_argument('--baseline',action='store_true',help='Reproduce the prior gait, preferably into a private output root')
    args=parser.parse_args()
    profile=None if args.baseline else json.loads(args.profile.read_text())
    for rig in args.rig or ('xbase_anim','xbase_animkna'):
        source=(args.meshes/(rig+'.kf')).read_bytes()
        assert hashlib.sha256(source).hexdigest()==SOURCES[rig+'.kf']
        for family in args.family or ENDPOINTS:
            path=(args.output_root or Path(__file__).resolve().parents[1]/'Animations')/rig/('requiem_stride_'+family+'.kf')
            data=stride(source,family,profile if profile and rig in profile['rigs']and family in profile['families']else None)
            if not args.baseline and family in ('bed','ground','high','climb'):
                data,_=append_pillow_support(data,family,pillow_support_step())
            blend = path.with_suffix('.yaml')
            rules=FLOOR_BLEND_RULES if family=='floor' and not args.baseline else BLEND_RULES
            if args.check:
                assert data==path.read_bytes(),path
                assert blend.read_text()==rules,blend
            else:
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(data)
                blend.write_text(rules)
            if family=='floor' and not args.baseline:
                lead=path.with_name('requiem_bed_lead.kf')
                if args.check:
                    assert lead.read_bytes()==bed_walk_lead(data),lead
                    assert lead.with_suffix('.yaml').read_text()==LEAD_BLEND_RULES,lead
                else:
                    lead.write_bytes(bed_walk_lead(data))
                    lead.with_suffix('.yaml').write_text(LEAD_BLEND_RULES)
