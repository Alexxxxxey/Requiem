"""Generate Requiem's sit, seated idle and rise on the two vanilla third-person rigs."""
import argparse
import hashlib
import math
from pathlib import Path

from build_bed_animation import (SOURCES, ZERO, animation_keys, axis, boundary_value,
                                 build, dot, encode_sequence, inverse, mul, parent, read_kf,
                                 scale, sub, tracks, turn, unit)

# OpenMW loads blend rules from the destination KF's own sidecar. Every
# neutral slab needs this file: a rule beside slab0 does not apply to slabs1-3.
# Interpolating a transfer compensation after the collision-root move exposes
# the root jump before the matching pelvis translation has taken effect.
ALIGNMENT_BLEND_RULES = '''blending_rules:
  - from: "*"
    to: "requiemchairstep*"
    easing: linear
    duration: 0
'''

SEAT_BLEND_RULES = '''blending_rules:
  - from: "*"
    to: "requiemchair*"
    easing: linear
    duration: 0
  - from: "requiemstridechairfront*"
    to: "requiemchair*"
    easing: sineInOut
    duration: 0.16
  - from: "requiemstridechairleft*"
    to: "requiemchairleft*"
    easing: sineInOut
    duration: 0.08
  - from: "requiemstridechairright*"
    to: "requiemchairright*"
    easing: sineInOut
    duration: 0.08
'''

# Actor space, +Y faces out of the chair. The collision root is 14 units
# in front of the seat centre. Ankle and wrist targets keep feet planted
# and hands on the thighs while the pelvis settles toward the backrest.
TIMES = [(0,'stand'),(.28,'bend'),(.79,'lower'),(1.2,'sit'),(1.55,'rest'),
         (2.75,'breathe'),(3.95,'rest'),(4.28,'lean'),(4.72,'lower'),(5.16,'bend'),(5.47,'stand')]
KEYS = [(0,'start'),(1.55,'loop start'),(3.95,'loop stop'),(5.47,'stop')]
# Give weight transfer and the supporting leg time to settle. Keep the idle
# breathing period unchanged; both entry and rise are20% less hurried.
def timing(t):return t*1.2 if t<=1.55 else t+.31 if t<=3.95 else 4.26+(t-3.95)*1.2
TIMES=[(timing(t),name) for t,name in TIMES]
KEYS=[(timing(t),name) for t,name in KEYS]


def lap_arms(side, pose, forearm, direction, idle_forearm):
    # In the hanging idle the thumb faces forward. Turn the forearm about
    # its own long axis until the thumb faces in across the thigh.
    thumb=turn(mul(forearm,inverse(idle_forearm)),(0,1,0))
    inward=(1 if side=='L' else -1,0,0)
    a=unit(sub(thumb,scale(direction,dot(thumb,direction))))
    b=unit(sub(inward,scale(direction,dot(inward,direction))))
    cross=(a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
    twist=math.degrees(math.atan2(dot(direction,cross),dot(a,b)))
    weight=pose if isinstance(pose,(int,float)) else {'stand':0,'bend':.25,'lower':.65}.get(pose,1)
    return mul(axis(direction,weight*twist),forearm)


def side_poses(front,height):
    # Approach from the actor's right, keeping the shoulders behind the table
    # edge. The near foot rounds the front corner first; the far foot follows
    # as the pelvis settles. Mirroring swaps both the limbs and the approach.
    floor=7-height
    bend=((43,-20,67-height),12,-5,((30,-5,floor),(57,-18,floor)),
          ((31,-12,48-height),(55,-13,47-height)))
    lower=((23,-19,(67-height+10)/2),16,-5,((10,16,floor),(48,-3,floor)),
           ((11,-9,21),(33,-6,21)))
    sit=((4,-17,10),8,-3,((-8,23,floor),(28,13,floor)),
         ((-6,0,18),(15,3,18)))
    return dict(front,stand=((52,-20,76-height),0,0,None,None),
                bend=bend,lower=lower,sit=sit,lean=sit)


def clips():
    for height in range(20,81,5):
        feet=((-9,24,7-height),(10,30,7-height))
        definitions={
            'stand': ((0,28,76-height),0,0,None,None),
            'bend': ((0,19,67-height),0,-12,feet,((-15,24,47-height),(16,26,47-height))),
            'lower': ((0,3,(67-height+10)/2),0,-18,feet,((-13,15,20),(13,17,20))),
            'sit': ((0,-12,10),0,-7,feet,((-11,5,18),(11,7,18))),
            'rest': ((0,-14,10),0,2,feet,((-10,3,18),(11,5,18))),
            'breathe': ((0,-14,10),0,1,feet,((-10,3,18),(11,5,18))),
            'lean': ((0,-10,10),0,-14,feet,((-12,8,18),(12,11,18))),
        }
        side=side_poses(definitions,height)
        for name,poses,mirror in (('',definitions,False),('right',side,False),('left',side,True)):
            for correction in range(-80,81,5):
                yield 'requiemchair'+name+str(height),poses,mirror,correction


def alignment(source,slab=0):
    """Sampleable neutral stances for the deferred collision transfer.

    OpenMW exposes KF playback but no per-actor bone translation. Each pair
    of pelvis keys spans the possible floor heights at one horizontal offset.
    All the other bones need just two keys per posture, regardless of room
    layout. The Lua sampler in chair_step.lua uses the same asset layout.
    """
    blocks=read_kf(source)
    idle=animation_keys(blocks)['idle: start']
    native=tracks(blocks)
    names=['Bip01','Bip01 Pelvis']+['Bip01 '+part for part in ('Spine','Spine1','Spine2','Neck','Head')]
    for side in ('L','R'):
        names+=['Bip01 '+side+' '+part for part in ('Clavicle','UpperArm','Forearm','Hand','Thigh','Calf','Foot')]
    rest,world={},{}
    for name in names:
        rot,pos,_=native[name]
        q=unit(boundary_value(rot,idle,None))
        rest[name]=boundary_value(pos,idle,None),q
        par=parent(name)
        world[name]=mul(world[par],q) if par else q
    extras=[name for name in native if any(part in name for part in ('Finger','Toe','Tail'))]
    rows={name:[[],[],[]] for name in names+extras}
    for name in extras:
        for i in (0,1):
            val=boundary_value(native[name][i],idle,None)
            if val is not None: rows[name][i].append((0,val,()))
    # The gait varies slowly; the position varies independently at every
    # sample. Root stays at zero so physics cannot extract the visual offset.
    pelvis=rows['Bip01 Pelvis'][1]
    inv_root=inverse(world['Bip01'])
    keys=[]
    # Only neutral alignment is frozen. Four short slabs retain float precision
    # for sub-unit height matching; locomotion uses the continuous stride.
    for level in (0,):
        start=len(pelvis)
        for x in range(-160+82*slab,min(161,-160+82*(slab+1)),2):
            for y in range(-128,129,2):
                for z in (-256,96):  # includes tall hammock/bunk floor offsets
                    pelvis.append((len(pelvis),turn(inv_root,(x,y,76+z)),()))
        stop=len(pelvis)-1
        group='requiemchairstep'+str(slab+4)
        keys.extend(((start,group+': start'),(stop,group+': stop')))
        rotation={}
        for name in names:
            par=parent(name)
            side=1 if ' L ' in name else -1
            lift=max(0,side*level/4)
            angle={'Thigh':24*lift,'Calf':-32*lift,'UpperArm':-7*side*level/4,
                   'Forearm':-7*side*level/4}.get(name.split()[-1],0)
            rotation[name]=mul(axis((1,0,0),angle),world[name])
            q=mul(inverse(rotation[par]),rotation[name]) if par else rotation[name]
            rows[name][0].extend(((start,q,()),(stop,q,())))
            if name!='Bip01 Pelvis' and not rows[name][1]:
                rows[name][1].append((0,ZERO if not par else rest[name][0],()))
    return encode_sequence(rows,keys)


def bed_entry_alignment(standing_bank):
    """Use the same offset grid without writing a standing pose over the last footfall."""
    blocks = read_kf(standing_bank)
    bones = tracks(blocks)
    rows = {name: [samples for _, samples in bones[name]] for name in ('Bip01', 'Bip01 Pelvis')}
    keys = sorted((time, key.replace('requiemchairstep', 'requiemchairstepbed'))
                  for key, time in animation_keys(blocks).items())
    return encode_sequence(rows, keys)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--rig', choices=('xbase_anim','xbase_animkna'), action='append', help='Limit the authoring run; default builds both rigs')
    parser.add_argument('--side-study', type=Path, help='Explicit offline-study trial profile; only its configured rig/tier entries change')
    parser.add_argument('--output-root', type=Path, help='Stage animation banks without installing them')
    args=parser.parse_args()
    for rig in args.rig or ('xbase_anim','xbase_animkna'):
        src=(args.meshes/(rig+'.kf')).read_bytes()
        assert hashlib.sha256(src).hexdigest()==SOURCES[rig+'.kf']
        data=build(src,clips(),TIMES,KEYS,lap_arms)
        receipt=None
        if args.side_study:
            import json
            from chair_side_study import apply
            if json.loads(args.side_study.read_text())['rig']==rig:
                data,receipt=apply(data,args.side_study)
        path=(args.output_root or Path(__file__).resolve().parents[1]/'Animations')/rig/'requiem_chair.kf'
        path.parent.mkdir(parents=True,exist_ok=True)
        if args.check:
            assert data==path.read_bytes(),path
            assert path.with_suffix('.yaml').read_text()==SEAT_BLEND_RULES,path
        else:
            path.write_bytes(data)
            path.with_suffix('.yaml').write_text(SEAT_BLEND_RULES)
        if receipt and not args.check:
            path.with_suffix('.trial.json').write_text(json.dumps(receipt,indent=2)+'\n')
        for slab in range(4):
            step_path=path.with_name('requiem_chair_step'+(('_'+str(slab)) if slab else '')+'.kf')
            step_data=alignment(src,slab)
            bed_path=step_path.with_name(step_path.name.replace('chair_step','bed_transfer'))
            for bank,data in ((step_path,step_data),(bed_path,bed_entry_alignment(step_data))):
                blend_path=bank.with_suffix('.yaml')
                if args.check:
                    assert data==bank.read_bytes(),bank
                    assert blend_path.read_text()==ALIGNMENT_BLEND_RULES,blend_path
                else:
                    bank.write_bytes(data)
                    blend_path.write_text(ALIGNMENT_BLEND_RULES)
