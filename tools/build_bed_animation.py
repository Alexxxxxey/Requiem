"""Build Requiem's bed choreography on the vanilla third-person rigs.

Usage: python3 tools/build_bed_animation.py EXTRACTED_MESHES [--check]
Reads xbase_anim.kf and xbase_animkna.kf. The idle frame supplies the bone
axes and proportions. The contact points and all movement below are authored
in mattress space (+Y toward the aisle, -X toward the pillow).
"""
import argparse
import hashlib
import math
import struct
from pathlib import Path

from build_offhand_throw_animation import (
    HEADER, SOURCES, animation_keys, block, boundary_value, encode_track, i32,
    multiply_quaternion as mul, read_kf, string, tracks, u32,
)

IDENTITY = (1, 0, 0, 0)
ZERO = (0, 0, 0)
# Hip, torso turn/lean, left/right ankles, left/right wrists. The supporting
# hand slides toward the hip as the shoulders settle onto the mattress.
RESTING_WRISTS = ((0,14,5), (0,-14,5))
POSES = {
    'stand': ((0, 75, 28), 0, 0, None, None),
    'bend': ((0, 61, 21), 0, -14, ((-7,75,-41),(9,80,-41)), ((-17,66,22),(17,71,20))),
    'sit': ((0, 35, 9), -4, -6, ((-7,73,-41),(10,77,-41)), ((-19,40,8),(14,51,19))),
    'brace': ((-1, 30, 9), -26, 18, ((-4,61,-27),(17,70,-32)), ((-23,20,5),(14,47,17))),
    'elbow': ((-1, 15, 9), -65, 51, ((36,49,3),(30,24,10)), ((-25,26,7),(2,-1,12))),
    'settle': ((0, 2, 9), -87, 84, ((62,17,7),(61,-1,8)), ((-3,16,5),(0,-14,6))),
    'sleep': ((0, 0, 9), -90, 88, ((64,10,6),(65,-6,6)), RESTING_WRISTS),
    'breathe': ((0, 0, 9), -90, 87, ((64,10,6),(65,-6,6)), RESTING_WRISTS),
    'push': ((-1, 17, 10), -61, 47, ((30,54,-2),(34,35,8)), ((-22,27,5),(3,2,12))),
    'upright': ((0, 36, 9), -7, -9, ((-7,73,-41),(11,76,-41)), ((-17,34,6),(13,54,16))),
    'lift': ((0, 58, 17), -2, -17, ((-7,75,-41),(9,80,-41)), ((-15,61,19),(15,66,16))),
}
# Low bedding has no seat edge. Lower one knee, support the hip with a hand,
# then roll the shoulders back. The same grounded contacts lead the way up.
GROUND = dict(POSES, **{
    'stand': ((0,54,65),0,0,None,None),
    'bend': ((0,46,49),-8,-24,((-8,60,-4),(12,31,-4)),((-18,48,24),(17,38,30))),
    'sit': ((0,32,27),-22,-15,((-9,58,-4),(14,25,-4)),((-19,32,8),(16,36,21))),
    'brace': ((-2,20,15),-43,17,((-15,52,4),(25,31,4)),((-24,23,5),(6,17,15))),
    'elbow': ((-1,10,10),-68,52,((38,44,7),(48,15,6)),((-26,21,6),(2,-1,12))),
    'push': ((-1,10,11),-64,49,((35,29,7),(44,15,6)),((-23,22,5),(4,4,13))),
    'upright': ((0,32,27),-24,-13,((-9,58,-4),(14,25,-4)),((-18,29,6),(14,35,20))),
    'lift': ((0,45,47),-10,-22,((-8,60,-4),(12,31,-4)),((-16,43,21),(14,36,29))),
})
HAMMOCK = dict(POSES, **{
    'sleep': ((0,0,9),-90,76,((61,10,20),(61,-6,20)),RESTING_WRISTS),
    'breathe': ((0,0,9),-90,75,((61,10,20),(61,-6,20)),RESTING_WRISTS),
    'settle': ((0,2,9),-87,74,((59,17,18),(59,-1,18)),((-3,16,6),(0,-14,7))),
})
def climb_poses(height, resting):
    # Reach the edge from the floor, pull the hips up, then hook a leg over.
    floor = -height
    standing = ((0,75,76-height),0,0,None,None)
    reach = ((0,62,77-height),-4,-9,((-8,72,floor+6),(10,76,floor+7)),
             ((-14,42,6),(15,43,6)))
    lifted = ((0,43,48-height*.43),-15,5,((-8,63,8-height*.70),(13,42,9-height*.44)),
              ((-18,35,6),(15,35,6)))
    return dict(resting, stand=standing, bend=reach, sit=lifted, upright=lifted, lift=reach)


TIMELINE = [(0,'stand'),(.45,'bend'),(1.05,'sit'),(1.36,'sit'),(1.82,'brace'),
            (2.43,'elbow'),(3.03,'settle'),(3.38,'sleep'),(4.28,'breathe'),
            (5.18,'sleep'),(5.57,'settle'),(6.23,'push'),(6.91,'upright'),
            (7.16,'upright'),(7.66,'lift'),(8.13,'stand')]
MARKERS = [(0,'start'),(3.38,'loop start'),(5.18,'loop stop'),(8.13,'stop')]

# Give reaching, weight transfer and the rise more time; keep the resting
# breathing period unchanged. Runtime still follows the KF's own markers.
def bed_time(t):
    return t*1.2 if t<=3.38 else t+.676 if t<=5.18 else 5.856+(t-5.18)*1.2
TIMELINE=[(bed_time(t),name)for t,name in TIMELINE]
MARKERS=[(bed_time(t),name)for t,name in MARKERS]


def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def scale(a,k): return tuple(x*k for x in a)
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def length(a): return math.sqrt(dot(a,a))
def unit(a): return scale(a,1/length(a))
def inverse(q): return (q[0],-q[1],-q[2],-q[3])
def turn(q,v): return mul(mul(q,(0,*v)),inverse(q))[1:]


def axis(v, degrees):
    a=math.radians(degrees)/2
    return (math.cos(a),*scale(v,math.sin(a)))


def aim(before, after):
    a,b=unit(before),unit(after)
    cross=(a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
    return unit((1+dot(a,b),*cross))


def parent(name):
    if name=='Bip01': return None
    bone=name.removeprefix('Bip01 ')
    trunk={'Pelvis':'','Spine':'Pelvis','Spine1':'Spine','Spine2':'Spine1','Neck':'Spine2','Head':'Neck'}
    if bone in trunk: return ('Bip01 '+trunk[bone]).strip()
    side,part=bone.split(' ',1)
    chain={'Clavicle':'Neck','UpperArm':side+' Clavicle','Forearm':side+' UpperArm',
           'Hand':side+' Forearm','Thigh':'Spine','Calf':side+' Thigh','Foot':side+' Calf'}
    return 'Bip01 '+chain[part]


def make_pose(name, rest, reference, flip, poses, lap_arms=None):
    hip,yaw,lean,ankles,wrists=poses[name][:5]
    arm_pose=poses[name][5] if len(poses[name])>5 else name
    leg_spread=poses[name][6] if len(poses[name])>6 else 0
    # A floor sitter can hinge forward onto the hands without rolling the
    # knee bend plane through the pad. Other families retain torso-relative IK.
    leg_lean=poses[name][7] if len(poses[name])>7 else lean
    # Mirror authored targets around the bed centre for the opposite approach.
    sign=-1 if flip else 1
    def point(v): return (sign*v[0],v[1],v[2])
    yaw*=sign
    facing=axis((0,0,1),yaw)
    torso=mul(facing,axis((1,0,0),lean))
    knee_frame=torso if leg_lean==lean else mul(facing,axis((1,0,0),leg_lean))
    position,rotation={},{}
    local={}
    def bone(n,world_rotation,world_pos=None):
        p=parent(n)
        pos,q=rest[n]
        if p:
            pt=turn(inverse(rotation[p]),sub(world_pos,position[p])) if world_pos is not None else pos
            position[n]=add(position[p],turn(rotation[p],pt))
            local[n]=(pt,mul(inverse(rotation[p]),world_rotation))
        else:
            position[n]=world_pos
            local[n]=(world_pos,world_rotation)
        rotation[n]=world_rotation
    def orient(n, delta): bone(n,mul(delta,reference[n][1]))
    bone('Bip01',reference['Bip01'][1],ZERO)
    bone('Bip01 Pelvis',mul(torso,reference['Bip01 Pelvis'][1]),point(hip))
    for n in ('Spine','Spine1','Spine2','Neck','Head'):
        tilt=lean-(6 if n in ('Neck','Head') and lean>45 else 0)
        orient('Bip01 '+n,mul(facing,axis((1,0,0),tilt)))
    for i,side in enumerate(('L','R')):
        index=1-i if flip else i
        pref='Bip01 '+side+' '
        orient(pref+'Clavicle',torso)
        for arm in (False,True):
            upper,lower,end=[pref+x for x in (('UpperArm','Forearm','Hand') if arm else ('Thigh','Calf','Foot'))]
            basis=torso if arm else facing
            if name=='stand' or (arm and wrists is None):
                for n in (upper,lower,end): orient(n,IDENTITY)
                continue
            target=point((wrists if arm else ankles)[index])
            a=add(position[parent(upper)],turn(rotation[parent(upper)],rest[upper][0]))
            direction=unit(sub(target,a))
            l1,l2=length(rest[lower][0]),length(rest[end][0])
            maximum=l1+l2-.01
            desired=length(sub(target,a))
            # Ease into extension instead of hitting the IK reach clamp. A
            # hard straight-elbow/knee boundary has an infinite bend derivative.
            zone=4 if arm else .6
            reach=maximum-zone*math.exp(-(desired-(maximum-zone))/zone) if desired>maximum-zone else desired
            reach=max(abs(l1-l2)+.01,reach)
            # Knees point forward while sitting, upward once both legs are on
            # the mattress. Elbows stay outside the torso on the supporting arm.
            # The outward elbow plane stays well defined while pulling up
            # onto an upper bunk. A backward pole becomes parallel to the
            # wrist direction there and flips the elbow to its other side.
            pole=turn(torso,((-1 if i==0 else 1),0,0)) if arm else turn(knee_frame,((-1 if i==0 else 1)*leg_spread,1,.15))
            if arm and lap_arms:
                pole=turn(torso,((-.2 if i==0 else .2),-1,0))
            perp=unit(sub(pole,scale(direction,dot(pole,direction))))
            along=(l1*l1-l2*l2+reach*reach)/(2*reach)
            joint=add(a,add(scale(direction,along),scale(perp,math.sqrt(max(0,l1*l1-along*along)))))
            tip=add(a,scale(direction,reach))
            for n,child,v in ((upper,lower,sub(joint,a)),(lower,end,sub(tip,joint))):
                base=mul(basis,reference[n][1])
                q=mul(aim(turn(base,rest[child][0]),v),base)
                if arm and lap_arms and n==lower:
                    q=lap_arms(side,arm_pose,q,unit(v),reference[lower][1])
                bone(n,q)
            if arm and lap_arms:
                # Preserve the rig's neutral wrist angle as the forearm turns.
                bone(end,mul(rotation[lower],rest[end][1]))
            else:
                feet_facing=mul(facing,axis((0,0,1),(-1 if i==0 else 1)*70*min(1,leg_spread/4))) if leg_spread else facing
                orient(end,torso if arm or lean>50 else feet_facing)
    return local


def cycle_periods(blocks):
    """Controller periods, used by offline FK exactly as native playback does."""
    root=blocks[0][1];extra=blocks[root[1]][1][0];controller=root[2];out={}
    while extra!=-1:
        name=blocks[extra][1];ctrl=blocks[controller][1]
        if ctrl[1]&6==0 and ctrl[5]>ctrl[4]:out[name[2]]=ctrl[5]-ctrl[4]
        extra,controller=name[0],ctrl[0]
    return out


def smooth_frames(definitions,flip,poses,rest,reference,timeline,lap_arms):
    """Interpolate authored CONTACT targets, then solve IK at30Hz.

    Monotone Hermite tangents avoid overshooting a mattress/table/ground and
    keep planted contacts fixed. Tangents continue through movement waypoints;
    a held contact or an actual direction reversal comes to rest naturally.
    """
    def world(local):
        out={}
        for name,(p,q) in local.items():
            par=parent(name)
            if par:
                pp,pq=out[par];out[name]=add(pp,turn(pq,p)),mul(pq,q)
            else:out[name]=p,q
        return out
    values=[]
    for _,name in timeline:
        hip,yaw,lean,ankles,wrists=definitions[name][:5]
        if ankles is None or wrists is None:
            w=world(poses[name])
            def ends(part):
                result=[]
                for side in (('R','L') if flip else ('L','R')):
                    p=w['Bip01 '+side+' '+part][0]
                    result.append((-p[0] if flip else p[0],p[1],p[2]))
                return result
            ankles=ankles or ends('Foot');wrists=wrists or ends('Hand')
        arm={'stand':0,'bend':.25,'lower':.65}.get(name,1)
        arm=definitions[name][5] if len(definitions[name])>5 else arm
        spread=definitions[name][6] if len(definitions[name])>6 else 0
        leg_lean=definitions[name][7] if len(definitions[name])>7 else lean
        values.append((*hip,yaw,lean,*ankles[0],*ankles[1],*wrists[0],*wrists[1],arm,spread,leg_lean))
    times=[t for t,_ in timeline];slopes=[]
    for i,t in enumerate(times):
        slope=[]
        for axis in range(len(values[0])):
            if i==0 or i==len(times)-1:slope.append(0);continue
            a,b=t-times[i-1],times[i+1]-t
            before=(values[i][axis]-values[i-1][axis])/a
            after=(values[i+1][axis]-values[i][axis])/b
            if before*after<=0:slope.append(0)
            else:
                w1,w2=2*b+a,b+2*a
                slope.append((w1+w2)/(w1/before+w2/after))
        slopes.append(slope)
    samples=sorted(set(times)|{min(times[-1],i/30) for i in range(math.ceil(times[-1]*30)+1)})
    frames=[];segment=0
    for t in samples:
        while segment<len(times)-2 and t>times[segment+1]:segment+=1
        if t in times:
            frames.append((t,poses[timeline[times.index(t)][1]]));continue
        a,b=times[segment:segment+2];h=b-a;s=(t-a)/h
        h00,h10,h01,h11=2*s**3-3*s*s+1,s**3-2*s*s+s,-2*s**3+3*s*s,s**3-s*s
        v=[h00*x+h10*h*m+h01*y+h11*h*n for x,m,y,n in zip(values[segment],slopes[segment],values[segment+1],slopes[segment+1])]
        target=(tuple(v[:3]),v[3],v[4],(tuple(v[5:8]),tuple(v[8:11])),(tuple(v[11:14]),tuple(v[14:17])),v[17],v[18],v[19])
        pose=make_pose('sample',rest,reference,flip,{'sample':target},lap_arms)
        def ease(x):return x*x*x*(x*(x*6-15)+10)
        boundary=min(1,(t-times[0])/.2,(times[-1]-t)/.2)
        if boundary<1:
            amount=ease(max(0,boundary));stand=poses['stand']
            for bone,(p,q) in pose.items():
                original=stand[bone][1]
                if dot(q,original)<0:q=scale(q,-1)
                q=unit(add(scale(original,1-amount),scale(q,amount)))
                pose[bone]=p,q
        frames.append((t,pose))
    return frames


def bed_clips():
    clips=[(kind, poses, flip) for kind, poses in (('bed',POSES),('ground',GROUND),('hammock',HAMMOCK),
                                                  ('high',climb_poses(88,HAMMOCK)),('climb',climb_poses(142,HAMMOCK)),
                                                  ('highbed',climb_poses(88,POSES)),('climbbed',climb_poses(142,POSES)))
           for flip in (False,True)]
    # Offset the pelvis when the physical collision surface lies above or below
    # the visible bedding. Race and instance scale are accounted for at playback.
    return [('requiem'+kind+('north' if flip else 'south'),poses,flip,offset) for offset in [0,*range(-80,0,5),*range(5,81,5)]
           for kind,poses,flip in clips]


def build(source, clips=None, timeline=TIMELINE, markers=MARKERS, lap_arms=None, fit_cycle=None):
    native=read_kf(source)
    idle=animation_keys(native)['idle: start']
    original=tracks(native)
    names=['Bip01','Bip01 Pelvis']+['Bip01 '+b for b in ('Spine','Spine1','Spine2','Neck','Head')]
    for side in ('L','R'):
        names+=['Bip01 '+side+' '+b for b in ('Clavicle','UpperArm','Forearm','Hand','Thigh','Calf','Foot')]
    rest,reference={},{}
    for n in names:
        rot,pos,_=original[n]
        pt=boundary_value(pos,idle,None)
        q=unit(boundary_value(rot,idle,None))
        rest[n]=(pt,q)
        par=parent(n)
        if par:
            pp,pq=reference[par]
            reference[n]=(add(pp,turn(pq,pt)),mul(pq,q))
        else: reference[n]=(pt,q)
    extra=[n for n in original if 'Finger' in n or 'Tail' in n or 'Toe' in n]
    rows={n:[[],[],[]] for n in names+extra}
    keys=[]
    if clips is None: clips=bed_clips()
    clips=list(clips)
    # Bone curves repeat across support corrections. Store each limb cycle
    # once; only the translated pelvis needs all absolute support tiers.
    offsets=list(dict.fromkeys(c[3] for c in clips));offsets=[0]+[x for x in offsets if x]
    bases=list(dict.fromkeys(c[0] for c in clips));lookup={(c[0],c[3]):c for c in clips}
    assert len(lookup)==len(bases)*len(offsets)
    clips=[lookup[base,offset] for offset in offsets for base in bases]
    span=max(9,math.ceil(max(timeline[-1][0],markers[-1][0])+.5))
    period=span*len(bases);cycles={n:period for n in names if n!='Bip01 Pelvis'}
    pose_cache={}
    for index,(base,definitions,flip,offset) in enumerate(clips):
        shift=span*index
        group=base
        if offset: group+=('up' if offset>0 else 'down')+str(abs(offset))
        keys += [(shift+t,group+': '+k) for t,k in markers]
        if base not in pose_cache:
            poses={n:make_pose(n,rest,reference,flip,definitions,lap_arms) for n in definitions}
            frames=smooth_frames(definitions,flip,poses,rest,reference,timeline,lap_arms)
            pose_cache[base]=fit_cycle(base,frames) if fit_cycle else frames
        shift_pelvis=turn(inverse(reference['Bip01'][1]),(0,0,offset))
        for time,pose in pose_cache[base]:
            for n,(pt,q) in pose.items():
                if offset and n!='Bip01 Pelvis':continue
                if n=='Bip01 Pelvis': pt=add(pt,shift_pelvis)
                rotations,positions,_=rows[n]
                if rotations and dot(rotations[-1][1],q)<0: q=scale(q,-1)
                rotations.append((shift+time,q,()))
                if n in ('Bip01','Bip01 Pelvis') or not positions: positions.append((shift+time,pt,()))
        for n in extra:
            for channel in range(2):
                val=boundary_value(original[n][channel],idle,None)
                if val is not None and not rows[n][channel]: rows[n][channel].append((0,val,()))
    return encode_sequence(rows,keys,cycles)


def encode_sequence(rows,keys,cycles=None):
    names=list(rows)
    count=len(names)
    ctrl=2+count
    data=bytearray(HEADER + u32(2+3*count))
    data+=block('NiSequenceStreamHelper',string('')+i32(1)+i32(ctrl))
    data+=block('NiTextKeyExtraData',i32(2)+u32(0)+u32(len(keys))+
                b''.join(struct.pack('<f',t)+string(k) for t,k in keys))
    for i,n in enumerate(names):
        data+=block('NiStringExtraData',i32(3+i if i+1<count else -1)+u32(len(n)+4)+string(n))
    for i,name in enumerate(names):
        cycle=(cycles or {}).get(name)
        data+=block('NiKeyframeController',struct.pack('<iHffffii',ctrl+i+1 if i+1<count else -1,
                    0x0008 if cycle else 0x000c,1,0,0,cycle or keys[-1][0],-1,ctrl+count+i))
    for n in names: data+=block('NiKeyframeData',encode_track([(1,ch) for ch in rows[n]]))
    return bytes(data+u32(1)+i32(0))


def bed_blend_rules(families, suffixes):
    lines=['# Match transfers and offscreen rest exactly. Blend a planted step into sitting.',
           'blending_rules:']
    for family in families:
        for suffix in suffixes:
            target='requiem'+family+'*'+(suffix+'*' if suffix else '')
            lines.extend(['  - from: "*"',f'    to: "{target}"','    easing: linear','    duration: 0'])
    for side in ('north','south'):
        for suffix in suffixes:
            target='requiembed'+side+'*'+(suffix+'*' if suffix else '')
            lines.extend(['  - from: "requiemstridebed*"',f'    to: "{target}"','    easing: sineInOut','    duration: 0.22'])
    return '\n'.join(lines)+'\n'


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--rig',action='append',choices=['xbase_anim','xbase_animkna'])
    parser.add_argument('--output-root',type=Path)
    parser.add_argument('--sleep-study',type=Path,default=Path(__file__).parent/'animation_assets/furniture_study/sleep_variants_v1.json')
    parser.add_argument('--baseline',action='store_true')
    parser.add_argument('--bank',default='requiem_bed.kf',help='Owned sleep bank to assemble from its configured support profiles')
    args=parser.parse_args()
    root=args.output_root or Path(__file__).resolve().parents[1]/'Animations'
    for rig in args.rig or ('xbase_anim','xbase_animkna'):
        source=(args.meshes/(rig+'.kf')).read_bytes()
        assert hashlib.sha256(source).hexdigest()==SOURCES[rig+'.kf']
        output=build(source)
        groups=animation_keys(read_kf(output))
        assert len(groups)==56*33
        if not args.baseline:
            from bed_sleep_study import apply
            profile=__import__('json').loads(args.sleep_study.read_text())
            supports=[p['name']for p in profile['supportProfiles']if p.get('bank','requiem_bed.kf')==args.bank]
            if not supports:parser.error('No support profiles for '+args.bank)
            output,receipt=apply(output,rig,args.sleep_study,supports,args.bank!='requiem_bed.kf')
            if args.bank=='requiem_bed.kf':
                rules=bed_blend_rules(('bed','ground','hammock','high','climb'),('',))
            else:
                rules=bed_blend_rules(profile['families'],[p['suffix'] for p in profile['supportProfiles'] if p['name'] in supports])
        path=root/rig/args.bank
        if args.check:
            assert path.read_bytes()==output, path
            if not args.baseline:assert path.with_suffix('.yaml').read_text()==rules,path
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(output)
            if not args.baseline:path.with_suffix('.trial.json').write_text(__import__('json').dumps(receipt,indent=2)+'\n')
            if not args.baseline:path.with_suffix('.yaml').write_text(rules)
