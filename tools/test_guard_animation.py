"""Check all own Guard assets, directional bash and openly licensed audio."""
import hashlib
import argparse
import json
import math
import struct
from pathlib import Path
from build_bed_animation import SOURCES, add, animation_keys, boundary_value, dot, inverse, length, mul, read_kf, sub, tracks, turn, unit
from build_casting_animation import bone_parent
from build_guard_animation import FAMILIES, RIGS, RAISE_SECONDS, LOWER_SECONDS, BASH_SECONDS, HIT_SECONDS, TIMING, BEAST_FP_FILE, BEAST_FP_SHA256

ROOT = Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--meshes',type=Path,help='Official KF inputs for independent native-stance geometry checks')
args=parser.parse_args()


def frame(bones, side, time, parent=((0,0,0),(1,0,0,0))):
    p, q = parent
    for part in ('Clavicle','UpperArm','Forearm','Hand'):
        rotation, position, _ = bones['Bip01 '+side+' '+part]
        p = add(p, turn(q, position[1][0][1]))
        q = mul(q, boundary_value(rotation,time,None))
    return p, q


def shaft_contact(left,right,attachment,offset):
    # Describe contact in the palm's frame, allowing a roll about the weapon
    # axis while rejecting grip sliding, separation or a change of shaft angle.
    lp,lq=left;rp,rq=right
    origin=add(rp,turn(rq,offset))
    direction=turn(mul(rq,attachment),(0,1,0))
    axial=dot(sub(lp,origin),direction)
    radial=add(sub(origin,lp),tuple(axial*v for v in direction))
    return axial,turn(inverse(lq),direction),turn(inverse(lq),radial)


def finger_frames(bones,side,time):
    prefix='Bip01 '+side+' ';world={}
    def fk(name):
        if name not in world:
            rotation,position,_=bones[name]
            p,q=position[1][0][1],boundary_value(rotation,time,None)
            parent=bone_parent(name)
            if parent!=prefix+'Hand':
                pp,pq=fk(parent);p,q=add(pp,turn(pq,p)),mul(pq,q)
            world[name]=(p,q)
        return world[name]
    for name in bones:
        if name.startswith(prefix+'Finger'):fk(name)
    return world


def check_support_closure(bones,time,source_frame,rig,family):
    # Check authored phalange openings independently of the builder. Actual
    # skinned triangle/haft intersection is covered by test_guard_skin_contact.
    openings=({'1':(13,-51,38),'2':(1,-36,25),'3':(-12,2,-10),'4':(-5,-29,5)} if family=='greatsword' else
              {'1':(3,-61,37),'2':(-4,-44,16),'3':(-10,-13,-13),'4':(-15,-45,1)})
    for name in finger_frames(bones,'L',time):
        source_name=name.replace(' L ',' R ')
        _,source_q=source_frame(source_name);_,parent_q=source_frame(bone_parent(source_name))
        q=mul(inverse(parent_q),source_q);expected=(q[0],-q[1],-q[2],q[3])
        digit=name.split('Finger')[1]
        if digit[0] in openings:
            angle=math.radians(openings[digit[0]][int(digit[1:] or 0)])/2
            expected=mul((math.cos(angle),0,0,math.sin(angle)),expected)
        actual=boundary_value(bones[name][0],time,None)
        assert abs(dot(actual,expected))>.99999,(rig,family,name,'FP support finger loses authored surface clearance')


for rig in RIGS:
    blocks=read_kf((ROOT/'Animations'/rig/'requiem_guard.kf').read_bytes())
    keys, bones=animation_keys(blocks), tracks(blocks)
    assert len(keys)==44, (rig,len(keys))
    assert not any(part in name for name in bones for part in ('Camera','Weapon','Shield','Spine','Head','Pelvis','Parry'))
    assert all(any(part in name for part in ('Clavicle','UpperArm','Forearm','Hand','Finger')) for name in bones)
    groups={name.split(':')[0] for name in keys}
    assert len(groups)==20
    for name,(rotation,position,scaling) in bones.items():
        assert len(position[1])==1 and not scaling[1]
        assert all(abs(dot(q,q)-1)<1e-5 for _,q,_ in rotation[1])
        assert all(a[0]<b[0] for a,b in zip(rotation[1],rotation[1][1:]))
        for group in groups:
            start,stop=(keys[group+': '+key]for key in ('start','stop'))
            samples=[q for t,q,_ in rotation[1] if start<=t<=stop]
            assert all(dot(a,b)>.98 for a,b in zip(samples,samples[1:])),(rig,group,name,'rotation step')
    for side in ('L','R'):
        if not rig.endswith('.1st'):
            hand=bones['Bip01 '+side+' Hand'];along=unit(hand[1][1][0][1])
            held=keys['requiemguardunarmed: stop']
            times=[held]+[t for t,q,_ in hand[0][1] if any(keys[group+': start']<=t<=keys[group+': stop'] for group in ('requiemguardunarmedstride','requiemguardunarmedstridelower',
                              'requiemguardunarmedcrouch','requiemguardunarmedcrouchlower'))]
            for time in times:
                direction=turn(boundary_value(hand[0],time,None),(1,0,0))
                assert dot(unit(direction),along)>.999999,(rig,side,'bent TP unarmed wrist',time)
        prefix='Bip01 '+side+' Finger'
        fingers=finger_frames(bones,side,keys['requiemguardunarmed: stop'])
        digits=sorted({name[len(prefix)] for name in fingers if not name.startswith(prefix+'0')})
        for digit in digits:
            tip=max((name for name in fingers if name.startswith(prefix+digit)),key=lambda name:int(name[len(prefix)+1:] or 0))
            assert turn(fingers[tip][1],(1,0,0))[0]<-.55,(rig,side,digit,'finger not folded into the fist')
        for a,b in zip(digits,digits[1:]):
            base=fingers[prefix+b][0][2]-fingers[prefix+a][0][2]
            closed=fingers[prefix+b+'1'][0][2]-fingers[prefix+a+'1'][0][2]
            assert .45<closed/base<.8,(rig,side,a,b,'spread or crossed fist fingers',closed/base)
        if len(digits)==4:
            pinky=turn(fingers[prefix+'42'][1],(1,0,0))
            ring=turn(fingers[prefix+'32'][1],(1,0,0))
            assert pinky[1]>ring[1]+.2,(rig,side,'pinky overfolds behind the other fingers')
        thumb=max((name for name in fingers if name.startswith(prefix+'0')),key=lambda name:int(name[len(prefix)+1:] or 0))
        p,q=fingers[thumb]
        folded_surface=max(p[1] for name,(p,q) in fingers.items() if not name.startswith(prefix+'0'))
        # Permit near-contact while keeping the thumb outside the folded chain.
        assert p[1]>folded_surface+.3,(rig,side,'thumb intersects the folded finger surface')
        # A tight thumb can cover the middle phalanx below the knuckle row.
        assert p[0]<fingers[prefix+digits[0]][0][0],(rig,side,'thumb extended instead of folded outside')
        assert turn(fingers[prefix+'0'][1],(1,0,0))[2]*(1 if side=='L' else -1)>.5,(rig,side,'thumb base splays away from the curled fingers')
        assert turn(q,(1,0,0))[2]*(1 if side=='L' else -1)>.8,(rig,side,'thumb does not cross the curled digits')
        assert abs(turn(q,(1,0,0))[1])<.2,(rig,side,'thumb tip projects away from the closed fingers')
    for family in (*FAMILIES, 'unarmedstride', 'unarmedcrouch'):
        group='requiemguard'+family
        start,stop=(keys[group+': '+key]for key in ('start','stop'))
        lower_start,lower_stop=(keys[group+'lower: '+key]for key in ('start','stop'))
        assert abs(stop-start-RAISE_SECONDS['unarmed' if family.startswith('unarmed') else family])<1e-5
        assert abs(lower_stop-lower_start-LOWER_SECONDS)<1e-5
        for rotation,_,_ in bones.values():
            assert abs(dot(boundary_value(rotation,start,None),boundary_value(rotation,lower_stop,None)))>.99999
            assert abs(dot(boundary_value(rotation,stop,None),boundary_value(rotation,lower_start,None)))>.99999
    for rotation, _, _ in bones.values():
        for key in ('start', 'stop'):
            if key == 'start' and not rig.endswith('.1st'):
                continue
            standing = boundary_value(rotation, keys['requiemguardunarmed: '+key], None)
            for suffix in ('stride', 'crouch'):
                other = boundary_value(rotation, keys['requiemguardunarmed'+suffix+': '+key], None)
                assert abs(dot(standing, other)) > .99999, (rig, key, suffix)
    if args.meshes:
        data=(args.meshes/RIGS[rig]).read_bytes()
        assert hashlib.sha256(data).hexdigest()==SOURCES[RIGS[rig]]
        native_blocks=read_kf(data);native=tracks(native_blocks);native_keys=animation_keys(native_blocks)
        neutral_native,neutral_keys=native,native_keys
        for family in FAMILIES:
            if family=='shield':continue
            native,native_keys=neutral_native,neutral_keys
            if rig=='xbase_animkna.1st' and family=='unarmed':
                data=(args.meshes/BEAST_FP_FILE).read_bytes()
                assert hashlib.sha256(data).hexdigest()==BEAST_FP_SHA256
                blocks=read_kf(data);native,native_keys=tracks(blocks),animation_keys(blocks)
            stance='idlehh' if family=='unarmed' else 'idle2c' if family in ('greatsword','axe') else 'idle2w' if family=='polearm' else 'idle1h'
            source_time=native_keys[stance+': start'];source_world={}
            def source_frame(name):
                if name not in source_world:
                    rotation,position,_=native[name]
                    p,q=boundary_value(position,source_time,None),boundary_value(rotation,source_time,None)
                    parent=bone_parent(name)
                    if parent:
                        pp,pq=source_frame(parent);p,q=add(pp,turn(pq,p)),mul(pq,q)
                    source_world[name]=(p,q)
                return source_world[name]
            parent_p,parent_q=source_frame('Bip01 Neck')
            one_hand = family in ('sword','supported')
            grip_track,grip_time = native,source_time
            if (one_hand or family == 'unarmed') and not rig.endswith('.1st'):
                carry=read_kf((ROOT/'Animations'/rig/'requiem_ground_carry.kf').read_bytes())
                grip_track,grip_time=tracks(carry),animation_keys(carry)['requiemgroundidle: loop start']
                parent_p,parent_q=(0,0,0),(1,0,0,0)
                for n in ('Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck'):
                    rotation,position,_=grip_track[n]
                    parent_p=add(parent_p,turn(parent_q,boundary_value(position,grip_time,None)))
                    parent_q=mul(parent_q,boundary_value(rotation,grip_time,None))
                if family == 'unarmed':
                    head=add(parent_p,turn(parent_q,boundary_value(grip_track['Bip01 Head'][1],grip_time,None)))
            held=keys['requiemguard'+family+': stop'];owned={}
            for side in ('L','R'):
                p,q=parent_p,parent_q
                for part in ('Clavicle','UpperArm','Forearm','Hand'):
                    name='Bip01 '+side+' '+part;rotation,position,_=bones[name]
                    p,q=add(p,turn(q,position[1][0][1])),mul(q,boundary_value(rotation,held,None))
                    owned[name]=(p,q)
            if family=='unarmed':
                for side in ('L','R'):
                    prefix='Bip01 '+side+' '
                    shoulder=owned[prefix+'UpperArm'][0];elbow=owned[prefix+'Forearm'][0];wrist,q=owned[prefix+'Hand']
                    normal,fingers=turn(q,(0,1,0)),turn(q,(1,0,0))
                    inward,up=(.9,.95) if rig.endswith('.1st') else (.6,.4)
                    assert normal[1]<-inward and fingers[2]>up,(rig,side,'fist does not face the actor',normal,fingers)
                    assert elbow[2]<shoulder[2]-2 and elbow[2]<wrist[2]-10,(rig,side,'raised elbow',shoulder,elbow,wrist)
                    if not rig.endswith('.1st'):
                        # The lead wrist covers the center, the rear protects its own side.
                        relative=sub(wrist,head)
                        assert relative[1] > 8 and -16 < relative[2] < 2, (rig,side,relative)
                        assert (-16 < relative[0] < -4 if side=='L' else -3 < relative[0] < 7), (rig,side,relative)
                        left=owned['Bip01 L UpperArm'][0];right=owned['Bip01 R UpperArm'][0]
                        across=sub(right,left);width=math.hypot(across[0],across[1]);across=(across[0]/width,across[1]/width,0)
                        center=tuple((a+b)*.5 for a,b in zip(left,right))
                        lateral=dot(sub(elbow,center),across)*(1 if side=='R' else -1)
                        assert lateral>width*.25,(rig,side,'upper arm crosses the turned chest',lateral,width)
                    local_hand=boundary_value(bones[prefix+'Hand'][0],held,None)
                    rest_hand=boundary_value(neutral_native[prefix+'Hand'][0],neutral_keys['idle: start'],None)
                    deviation=mul(local_hand,inverse(rest_hand));along=unit(bones[prefix+'Hand'][1][1][0][1])
                    assert dot(unit(turn(deviation,along)),along)>math.cos(math.radians(60)),(rig,side,'folded fist wrist')
            else:
                attachment=boundary_value(grip_track['Weapon Bone'][0],grip_time,(1,0,0,0))
                if family in ('greatsword','axe','polearm'):
                    offset=boundary_value(native['Weapon Bone'][1],source_time,(0,0,0))
                    expected=shaft_contact(source_frame('Bip01 L Hand'),source_frame('Bip01 R Hand'),attachment,offset)
                    for time in (keys['requiemguard'+family+': start'],held):
                        actual=shaft_contact(frame(bones,'L',time,(parent_p,parent_q)),frame(bones,'R',time,(parent_p,parent_q)),attachment,offset)
                        assert abs(actual[0]-expected[0])<.05,(rig,family,'support grip slides along the shaft')
                        if rig.endswith('.1st') and family in ('greatsword','axe') and time==held:
                            d,p=actual[1:]
                            check_support_closure(bones,held,source_frame,rig,family)
                            assert length(sub(d,(0,0,-1)))<1e-4,(rig,family,'FP shaft tilts away from the supporting knuckle row',d)
                            assert length(sub(p,(5.72,2.12,0)))<.01,(rig,family,'FP shaft misses the enclosing supporting palm',p)
                        else:
                            assert length(sub(actual[1],expected[1]))<1e-4,(rig,family,'support grip turns off the shaft')
                            assert length(sub(actual[2],expected[2]))<.05,(rig,family,'support palm loses shaft contact')
                    for side in ('L','R'):
                        elbow=owned['Bip01 '+side+' Forearm'][0]
                        wrist_margin=5 if side=='L' else 3
                        assert elbow[2]<owned['Bip01 '+side+' UpperArm'][0][2]-3 and elbow[2]<owned['Bip01 '+side+' Hand'][0][2]-wrist_margin,(rig,family,side,'two-hand elbow rises toward the face or above the grip')
                    if family in ('greatsword','axe') and not rig.endswith('.1st'):
                        left=owned['Bip01 L UpperArm'][0];right=owned['Bip01 R UpperArm'][0]
                        across=sub(right,left);across=unit((across[0],across[1],0));front=(-across[1],across[0],0)
                        center=tuple((a+b)*.5 for a,b in zip(left,right));half_width=dot(sub(right,center),across)
                        # Sample both complete limb segments against a chest
                        # envelope, including forearm crossings before the fist.
                        # Native mesh inspection remains necessary for replacers.
                        for side in ('L','R'):
                            points=[owned['Bip01 '+side+' '+part][0] for part in ('UpperArm','Forearm','Hand')]
                            for a,b in zip(points,points[1:]):
                                for t in (.2,.4,.6,.8,1):
                                    point=tuple(x+(y-x)*t for x,y in zip(a,b));offset=sub(point,center)
                                    lateral=dot(offset,across);depth=dot(offset,front);height=offset[2]+8
                                    clearance=(lateral/(half_width*.8+2))**2+(depth/12)**2+(height/14)**2
                                    assert clearance>1,(rig,family,side,'arm intersects the chest envelope',t,clearance)
                direction=turn(mul(owned['Bip01 R Hand'][1],attachment),(0,1,0))
                if not one_hand:
                    sign=1 if family=='polearm' else -1
                    transverse=-dot(direction,across) if family in ('greatsword','axe') and not rig.endswith('.1st') else direction[0]*sign
                    assert abs(direction[2])<.2 and transverse>.95,(rig,family,'two-hand grip',direction)
                else:
                    assert .23<direction[1]<.32 and -.13<direction[0]<-.065 and .94<direction[2]<.98,(rig,family,'upright blade ahead of the body',direction)
                    elbow_bone = 'Bip01 R Forearm'
                    for g in ('requiemguard'+family,'requiemguard'+family+'lower'):
                        start,end=(keys[g+': '+k] for k in ('start','stop'))
                        samples=[t for t,_,_ in bones[elbow_bone][0][1] if start<=t<=end]
                        for name in bones:
                            if ' R ' not in name or name in (elbow_bone,'Bip01 R UpperArm','Bip01 R Hand'): continue
                            original = boundary_value(grip_track[name][0],grip_time,None)
                            assert all(abs(dot(boundary_value(bones[name][0],t,None),original))>.99999 for t in samples),(rig,g,name,'shoulder lift or change of grip')
                        rest_time = end if g.endswith('lower') else start
                        original = boundary_value(grip_track[elbow_bone][0],grip_time,None)
                        assert abs(dot(boundary_value(bones[elbow_bone][0],rest_time,None),original))>.99999,(rig,g,'elbow does not meet carry')
                    shoulder,elbow,wrist=(owned['Bip01 R '+n][0] for n in ('UpperArm','Forearm','Hand'))
                    bend=math.degrees(math.acos(dot(unit(sub(shoulder,elbow)),unit(sub(wrist,elbow)))))
                    assert 65<bend<135 and abs(elbow[2]-wrist[2])<.15 and wrist[2]<shoulder[2]-3,(rig,family,'bent guard',bend,wrist)
                    assert wrist[1]-shoulder[1]>21 and abs(wrist[0]-shoulder[0])<6,(rig,family,'grip must be in front',wrist)
                    # Retain native rest rather than prescribing a universal
                    # height: the beast idle has its own hunched proportions.
                    for name,(rotation,position,scaling) in bones.items():
                        if ' L ' not in name:continue
                        expected=unit(boundary_value(native[name][0],source_time,None))
                        for group in ('requiemguard'+family,'requiemguard'+family+'lower'):
                            for time,q,tangent in rotation[1]:
                                if keys[group+': start']<=time<=keys[group+': stop']:
                                    assert abs(dot(q,expected))>.999999,(rig,family,name,'free arm left its native idle pose',time)
                    if not rig.endswith('.1st'):
                        left=owned['Bip01 L UpperArm'][0];right=owned['Bip01 R UpperArm'][0]
                        across=sub(right,left);width=math.hypot(across[0],across[1]);across=(across[0]/width,across[1]/width,0)
                        center=tuple((a+b)*.5 for a,b in zip(left,right))
                        # The beast's native free wrist sits closer to shoulder height on the ground-carry torso.
                        wrist_drop=5 if rig=='xbase_animkna' else 10
                        for part,drop in (('Forearm',8),('Hand',wrist_drop)):
                            point=owned['Bip01 L '+part][0]
                            assert point[2]<left[2]-drop,(rig,family,part,'free arm is raised')
                            lateral=-dot(sub(point,center),across)
                            assert lateral>width*.5,(rig,family,part,'free arm crosses the turned chest',lateral,width)
                        elbow=owned['Bip01 R Forearm'][0]
                        lateral=dot(sub(elbow,center),across)
                        assert lateral>width*.35,(rig,family,'armed elbow folds inward against the torso',lateral,width)
                        assert elbow[2]<right[2]-4,(rig,family,'armed elbow is raised above its outward guard')
                        hand='Bip01 R Hand'
                        local_hand=boundary_value(bones[hand][0],held,None)
                        rest_hand=boundary_value(neutral_native[hand][0],neutral_keys['idle: start'],None)
                        deviation=mul(local_hand,inverse(rest_hand));along=unit(bones[hand][1][1][0][1])
                        assert dot(unit(turn(deviation,along)),along)>math.cos(math.radians(45)),(rig,family,'outward armed elbow folds the wrist')
                for side in ('L','R') if family in ('greatsword','axe','polearm') else ('R',):
                    name='Bip01 '+side+' Hand'
                    local_hand=boundary_value(bones[name][0],held,None)
                    rest_hand=boundary_value(neutral_native[name][0],neutral_keys['idle: start'],None)
                    along=unit(bones[name][1][1][0][1]);deviation=mul(local_hand,inverse(rest_hand))
                    assert dot(unit(turn(deviation,along)),along)>math.cos(math.radians(60)),(rig,family,side,'folded weapon wrist')
    held=keys['requiemguardshield: stop']
    for kind,duration in (('hit',HIT_SECONDS),('bash',BASH_SECONDS)):
        group='requiemguardshield'+kind
        start,stop=(keys[group+': '+key] for key in ('start','stop'))
        assert abs(stop-start-duration)<1e-5
        for rotation,_,_ in bones.values():
            expected=boundary_value(rotation,held,None)
            for t in (start,stop):
                assert abs(dot(expected,boundary_value(rotation,t,None)))>.99999,(rig,kind,'handover mismatch')
    start,windup,hit,recovery,stop=(keys['requiemguardshieldbash: '+key]for key in ('start','windup','hit','recovery','stop'))
    assert start<windup<hit<recovery<stop
    assert abs(hit-start-TIMING['shieldBashHitSeconds'])<1e-5
    left_start,left_hit=frame(bones,'L',start),frame(bones,'L',hit)
    left_windup=frame(bones,'L',windup)
    a,b=(length(bones['Bip01 L '+part][1][1][0][1]) for part in ('Forearm','Hand'))
    p,q=(0,0,0),(1,0,0,0)
    for part in ('Clavicle','UpperArm'):
        rot,pos,_=bones['Bip01 L '+part]
        p=add(p,turn(q,pos[1][0][1]));q=mul(q,boundary_value(rot,hit,None))
    distance=length(sub(left_hit[0],p))
    angle=math.degrees(math.acos((a*a+b*b-distance*distance)/(2*a*b)))
    assert 173<angle<177,(rig,'bash elbow angle at contact',angle)
    face_local=(-.0524583,-.9986228,-.0007440)
    top_local=(.033599,-.001020,-.999435)
    facing,up = turn(left_start[1],face_local),turn(left_start[1],top_local)
    across=(facing[1]*up[2]-facing[2]*up[1],facing[2]*up[0]-facing[0]*up[2],facing[0]*up[1]-facing[1]*up[0])
    sweep = sub(left_hit[0],left_windup[0])
    windup_face,hit_face = (turn(q,face_local) for _,q in (left_windup,left_hit))
    gather = [frame(bones,'L',start+(windup-start)*i/12)[0] for i in range(13)]
    gather_depth = [dot(hand,facing) for hand in gather]
    assert all(b<=a+.03 for a,b in zip(gather_depth,gather_depth[1:])),(rig,'hand moved forward during windup')
    assert min(length(sub(hand,p)) for hand in gather)<length(sub(gather[0],p))-.5,(rig,'elbow did not fold at entry')
    if rig.endswith('.1st'):
        assert 5<dot(sub(gather[-1],gather[0]),across)<10 and gather_depth[0]-gather_depth[-1]>5,(rig,'compact sword-side windup')
        assert .19<dot(windup_face,across)<.32 and dot(hit_face,across)<-.75,(rig,'plate does not turn across the view')
        assert dot(sweep,facing)>16 and dot(sweep,up)>9,(rig,'missing forward rise')
    else:
        assert dot(sub(gather[-1],gather[0]),across)>12 and gather_depth[0]-gather_depth[-1]>9,(rig,'missing sword-side windup')
        assert .36<dot(windup_face,across)<.46 and dot(hit_face,across)<0,(rig,'plate angle in overhead view')
        assert dot(sweep,facing)>22 and dot(sweep,up)>4 and dot(sweep,across)<-10,(rig,'missing forward return from the sword side',sweep)
    mid=frame(bones,'L',(windup+hit)/2)[0]
    assert length(sub(sub(mid,left_windup[0]),tuple(.5*v for v in sweep)))>2,(rig,'straight-line wrist path')
    follow=frame(bones,'L',recovery)
    assert -4<dot(sub(follow[0],left_hit[0]),across)<0,(rig,'follow-through drifted off the contact line')
    assert dot(turn(follow[1],face_local),facing)>dot(hit_face,facing)+.25,(rig,'plate stayed edge-on')
    assert dot(sub(follow[0],left_start[0]),facing)>8,(rig,'shield already retracted at the finish')
    for t,q,_ in bones['Bip01 R Hand'][0][1]:
        if start<=t<=stop:
            for name,(rotation,_,_) in bones.items():
                if ' R ' in name:
                    assert abs(dot(boundary_value(rotation,held,None),boundary_value(rotation,t,None)))>.99999

sources=json.loads((ROOT/'THIRD_PARTY_LICENSES/KenneyImpactSounds.sources.json').read_text())
assert sources['license']=='CC0-1.0' and 'CC0' in (ROOT/sources['licenseFile']).read_text()
for row in sources['files']:
    data=(ROOT/row['file']).read_bytes()
    assert hashlib.sha256(data).hexdigest()==row['sha256']
    offset=data.index(b'\x01vorbis')+7
    version,channels,rate=struct.unpack_from('<IBI',data,offset)
    assert version==0 and 1<=channels<=2 and rate==44100
    assert struct.unpack_from('<Q',data,data.rfind(b'OggS')+6)[0]>0
print('PASS: five own Guard rigs, compact fists with exterior folded thumbs, exact raise/lower/hold boundaries, diagonal shield bash, isolated arms, and five licensed CC0 sounds.')
if args.meshes:
    print('PASS: upright one-handed Guard with level forearm, inward blade lean and forward reach, horizontal two-handed grips and nearly extended bash on all five rigs.')
