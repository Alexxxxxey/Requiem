"""Check owned spell clips, palm pose and weapon grip on every shipped rig."""
from pathlib import Path
import math
from build_bed_animation import add,aim,animation_keys,boundary_value,dot,inverse,mul,read_kf,scale as vector_scale,sub,tracks,turn
from build_casting_animation import FAMILIES,VARIANTS,RIGS,STYLES,ASIDE_GROUP,ASIDE_GROUPS,FINGER_HOLD_CLIPS,FINGER_HOLD_PERIOD,FINGER_HOLD_STEPS,SOCKET_NAME,bone_parent,length,unit

root=Path(__file__).resolve().parents[1]/'Animations'
assert bone_parent('Bip01 L Finger02')=='Bip01 L Finger01'


def last_joint(name):
    suffix=name.split('Finger')[1]
    return int(suffix[1:] or 0)


def hand_frame(bones,side,time):
    pos,q=(0,0,0),(1,0,0,0)
    for part in ('Clavicle','UpperArm','Forearm','Hand'):
        rot,position,_=bones['Bip01 '+side+' '+part]
        pos=add(pos,turn(q,position[1][0][1]))
        q=mul(q,boundary_value(rot,time,None))
    return pos,q


def arm_points(bones,side,time):
    points=[];p,q=(0,0,0),(1,0,0,0)
    for part in ('Clavicle','UpperArm','Forearm','Hand'):
        rotation,position,_=bones['Bip01 '+side+' '+part]
        p=add(p,turn(q,position[1][0][1]));q=mul(q,boundary_value(rotation,time,None));points.append(p)
    return points


def elbow_outward(bones,side,time):
    _,shoulder,elbow,_=arm_points(bones,side,time)
    return (abs(elbow[2])-abs(shoulder[2]))/length(sub(elbow,shoulder))


def wrist_alignment(bones,side,time):
    _,_,elbow,wrist=arm_points(bones,side,time)
    _,q=hand_frame(bones,side,time)
    return math.degrees(math.acos(max(-1,min(1,dot(unit(sub(wrist,elbow)),turn(q,(1,0,0)))))))


def finger_rotation(bones,side,digit,time):
    """Full digit orientation relative to the hand, independent of arm motion."""
    q=(1,0,0,0)
    prefix='Bip01 '+side+' Finger'+str(digit)
    for name in sorted((n for n in bones if n.startswith(prefix)),key=last_joint):
        rotation,_,_=bones[name]
        q=mul(q,boundary_value(rotation,time,None))
    return unit(q)


def finger_chain(bones,side,digit,time):
    """Joint-centre proxy, with a last-phalange-length terminal extension."""
    pos,q=(0,0,0),(1,0,0,0)
    points=[];prefix='Bip01 '+side+' Finger'+str(digit)
    for name in sorted((n for n in bones if n.startswith(prefix)),key=last_joint):
        rotation,position,_=bones[name]
        segment=position[1][0][1]
        pos=add(pos,turn(q,segment));q=mul(q,boundary_value(rotation,time,None))
        points.append(pos)
    points.append(add(pos,turn(q,(length(segment),0,0))))
    return points


def segment_distance(a,b,c,d):
    u,v,w=sub(b,a),sub(d,c),sub(a,c)
    aa,bb,cc,dd,ee=dot(u,u),dot(u,v),dot(v,v),dot(u,w),dot(v,w)
    clamp=lambda x:max(0,min(1,x))
    pairs=[(0,clamp(ee/cc)),(1,clamp((ee+bb)/cc)),(clamp(-dd/aa),0),(clamp((bb-dd)/aa),1)]
    determinant=aa*cc-bb*bb
    if determinant>1e-12:
        s,t=(bb*ee-cc*dd)/determinant,(aa*ee-bb*dd)/determinant
        if 0<=s<=1 and 0<=t<=1:pairs.append((s,t))
    return min(length(sub(add(w,vector_scale(u,s)),vector_scale(v,t)))for s,t in pairs)


for rig in RIGS:
    blocks=read_kf((root/rig/'requiem_casting.kf').read_bytes())
    bones,keys=tracks(blocks),animation_keys(blocks)
    assert SOCKET_NAME in bones
    bones.pop(SOCKET_NAME) # The separately validated attachment is not an arm joint.
    assert len(keys)==len(FAMILIES)*len(VARIANTS)*11+len(ASIDE_GROUPS)*2+len(FINGER_HOLD_CLIPS)*4
    assert all(any(part in n for part in ('Clavicle','UpperArm','Forearm','Hand','Finger')) for n in bones)
    assert not any(part in n for n in bones for part in ('Camera','Weapon','Pelvis','Spine','Head'))
    for name,(rotation,position,scale) in bones.items():
        assert len(position[1])==1 and not scale[1]
        assert all(abs(dot(value,value)-1)<1e-5 for _,value,_ in rotation[1])
        assert all(a[0]<b[0] for a,b in zip(rotation[1],rotation[1][1:]))
    for style in STYLES:
        for family in FAMILIES:
            for variant in VARIANTS:
                group='requiemcast'+family+('channel' if style=='channel' else '')+variant
                start,ready,release,stop=(keys[group+': '+name] for name in ('start','ready','release','stop'))
                assert start<ready<release<stop
                for name,(rotation,_,_) in bones.items():
                    first=boundary_value(rotation,start,None)
                    last=boundary_value(rotation,stop,None)
                    assert abs(dot(first,last))>.99999,(rig,group,name)
                    if variant=='rightweapon' and ' R ' in name and ('Finger' in name or name.endswith(' Hand')):
                        assert abs(dot(first,boundary_value(rotation,ready,None)))>.99999,(rig,group,name)
                # All ordinary channels have an explicit stable READY. Ward's palms
                # stay in the same pose through the release marker as well.
                if style=='channel':
                    charge=keys[group+': charge']
                    ordinary='requiemcast'+family+variant
                    assert start<charge<ready<release<stop
                    for name,(rotation,_,_) in bones.items():
                        assert abs(dot(boundary_value(rotation,ready,None),boundary_value(rotation,release,None)))>.99999
                        if not (family=='ritual' and variant=='both'):
                            assert abs(dot(boundary_value(rotation,charge,None),boundary_value(rotation,keys[ordinary+': ready'],None)))>.99999
                            assert abs(dot(boundary_value(rotation,ready,None),boundary_value(rotation,keys[ordinary+': release'],None)))>.99999
                if style=='release':
                    for side in (('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)):
                        wrist_move=length(sub(hand_frame(bones,side,ready)[0],hand_frame(bones,side,release)[0]))
                        if family=='self' and variant=='both':
                            # The reference opens compact fists. Validate actual
                            # finger motion without forcing an oversized arm thrust.
                            assert wrist_move>2,(rig,group,'static Self wrist')
                            digits={int(n.split('Finger')[1][0])for n in bones if n.startswith('Bip01 '+side+' Finger')} - {0}
                            opening=[math.degrees(2*math.acos(min(1,abs(dot(finger_rotation(bones,side,d,ready),
                                finger_rotation(bones,side,d,release))))))for d in digits]
                            assert min(opening)>45,(rig,group,'Self fist does not open into an active gesture')
                        elif family=='ward' and variant=='both':
                            # The maintained Ward raises directly into its
                            # working pose, rather than a separate release thrust.
                            assert length(sub(hand_frame(bones,side,start)[0],hand_frame(bones,side,release)[0]))>6,(rig,group,'no Ward raise')
                        else:
                            assert wrist_move>6,(rig,group,'no release stroke')
                if variant=='both':
                    lateral=unit(sub(hand_frame(bones,'R',start)[0],hand_frame(bones,'L',start)[0]))
                    for t,_,_ in bones['Bip01 L Hand'][0][1]:
                        if start<=t<=stop:
                            separation=sub(hand_frame(bones,'R',t)[0],hand_frame(bones,'L',t)[0])
                            assert dot(separation,lateral)>8,(rig,group,'gathered wrists cross or overlap')
                if family=='self' and variant!='rightweapon':
                    for side in (('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)):
                        rot,position,_=bones['Bip01 '+side+' Hand']
                        for t in (ready,release):
                            finger=turn(boundary_value(rot,t,None),(1,0,0))
                            assert dot(unit(position[1][0][1]),unit(finger))>.5,(rig,group,'hyperextended Self wrist')
                        # A Self hand is oblique to the outward ordinary Ward,
                        # rather than the earlier flat palm toward the camera.
                        self_q=hand_frame(bones,side,release)[1]
                        ward='requiemcastward'+(variant if variant.startswith('left') else 'left' if side=='L' else 'right')
                        outward=hand_frame(bones,side,keys[ward+': release'])[1]
                        facing=dot(turn(self_q,(0,1,0)),turn(outward,(0,1,0)))
                        assert -.85<facing<.97,(rig,group,'frontal or unturned Self palm')
                if family in ('self','aimed','ward'):
                    for name,(rotation,_,_) in bones.items():
                        if not name.endswith(('UpperArm','Forearm','Hand')):
                            continue
                        points=[p for p in rotation[1] if start<=p[0]<=stop]
                        for a,b in zip(points,points[1:]):
                            cosine=abs(dot(a[1],b[1]))/math.sqrt(dot(a[1],a[1])*dot(b[1],b[1]))
                            step=math.degrees(2*math.acos(min(1,cosine)))
                            assert step<12,(rig,group,name,a[0]-start,'abrupt arm rotation')
                    if variant=='both':
                        left=hand_frame(bones,'L',release)[1]
                        right=hand_frame(bones,'R',release)[1]
                        separation=dot(turn(left,(0,1,0)),turn(right,(0,1,0)))
                        if family=='aimed':
                            assert separation<.1,(rig,group,'missing lower supporting palm')
                        if family=='ward':
                            assert separation<.65,(rig,group,'flat parallel Ward palms')
                    if rig.endswith('.1st') and variant!='rightweapon' and style=='release':
                        for side in (('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)):
                            curls=[]
                            for digit in range(1,5):
                                rotation=bones['Bip01 '+side+' Finger'+str(digit)+'1'][0]
                                q=boundary_value(rotation,ready,None)
                                curls.append(math.degrees(2*math.atan2(q[3],q[0])))
                            assert max(curls)-min(curls)>10,(rig,group,side,'identical finger curls')
                if variant!='rightweapon':
                    # Axial pronation belongs in the forearm. Bound any wrist
                    # flexion/fold relative to the relaxed native hand retained
                    # by the support pose; Fire Storm TP retains that neutral.
                    for side in (('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)):
                        rot,position,_=bones['Bip01 '+side+' Hand']
                        neutral=keys['requiemcastfree'+('left' if side=='L' else 'right')+'aside: start']
                        rest=boundary_value(rot,neutral,None)
                        direction=unit(position[1][0][1])
                        for t,q,_ in rot[1]:
                            if start<=t<=stop:
                                deviation=mul(q,inverse(rest))
                                assert abs(dot(deviation[1:],direction))<1e-5,(rig,group,side,'axial wrist twist')
                                fire_ritual=family=='ritual' and variant=='both' and style=='release'
                                if family in ('self','aimed','ward') or fire_ritual:
                                    normal=turn(rest,(0,1,0))
                                    normal=unit(sub(normal,tuple(v*dot(normal,direction) for v in direction)))
                                    across=tuple(direction[(i+1)%3]*normal[(i+2)%3]-direction[(i+2)%3]*normal[(i+1)%3] for i in range(3))
                                    finger=turn(deviation,direction)
                                    forward,up,sideways=(dot(finger,v) for v in (direction,normal,across))
                                    bend=math.degrees(math.atan2(up,forward))
                                    lateral=math.degrees(math.atan2(sideways,math.hypot(forward,up)))
                                    max_bend,max_lateral=(0,0) if fire_ritual and not rig.endswith('.1st') else (40,15) if family=='self' or fire_ritual else (80,25)
                                    assert abs(bend)<=max_bend+.001,(rig,group,side,t,'excessive wrist flexion')
                                    assert abs(lateral)<=max_lateral+.001,(rig,group,side,t,'sideways wrist fold')
    # Smooth whole-arm holds retain the frozen cast and weapon grip.
    for style,family,variant in FINGER_HOLD_CLIPS:
        main='requiemcast'+family+('channel'if style=='channel'else'')+variant
        hold=main.replace('requiemcast','requiemcast_hold_',1)
        first,last=(keys[hold+': '+key]for key in('start','stop'))
        assert hold<main and abs(last-first-FINGER_HOLD_PERIOD)<.0001
        assert keys[hold+': loop start']==first and keys[hold+': loop stop']==last
        assert {k.split(': ')[1]for k in keys if k.startswith(hold+': ')}=={'start','stop','loop start','loop stop'}
        loop={name:((rotation[0],[row for row in rotation[1]if first<=row[0]<=last]),position,scale_keys)
              for name,(rotation,position,scale_keys)in bones.items()}
        for name,(rotation,_,_)in loop.items():
            rest=unit(boundary_value(bones[name][0],keys[main+': ready'],None))
            points=[(t,unit(q))for t,q,_ in rotation[1]]
            assert points and abs(dot(rest,points[0][1]))>.999999 and abs(dot(rest,points[-1][1]))>.999999
            active=variant=='both' or (' L 'in name if variant.startswith('left')else' R 'in name)
            grip=variant=='rightweapon' and ('Finger'in name or name.endswith(' Hand'))
            angles=[math.degrees(2*math.acos(min(1,abs(dot(rest,q)))))for _,q in points]
            static=not active or grip or name.endswith((' Clavicle',' Finger0'))
            if static:
                assert max(angles)<.001,(rig,hold,name,'inactive lane, shoulder or grip moved')
            elif 'Finger'in name:
                assert .01<max(angles)<16.1,(rig,hold,name,'missing/excessive finger motion')
                if name.split('Finger')[1]in('1','2','3','4'):
                    assert max(angles)>(3 if family in('self','ritual')and variant=='both'and style=='release'else 8)
                assert max(abs(a-b)for a,b in zip(angles,angles[1:]))<1.2,(rig,hold,name,'sharp finger impulse')
            else:
                assert max(angles)<35,(rig,hold,name,'excessive arm drift')
                if name.endswith((' UpperArm',' Forearm')):
                    assert max(angles)>.005,(rig,hold,name,'whole arm remained frozen')
                if name.endswith(' Hand'):
                    side='L'if ' L 'in name else'R'
                    neutral=keys['requiemcastfree'+('left'if side=='L'else'right')+'aside: start']
                    relaxed=boundary_value(bones[name][0],neutral,None)
                    along=unit(bones[name][1][1][0][1])
                    normal=turn(relaxed,(0,1,0));normal=unit(sub(normal,vector_scale(along,dot(normal,along))))
                    across=tuple(along[(i+1)%3]*normal[(i+2)%3]-along[(i+2)%3]*normal[(i+1)%3]for i in range(3))
                    for _,q in points:
                        delta=mul(q,inverse(relaxed))
                        assert abs(dot(delta[1:],along))<1e-5,(rig,hold,name,'axial wrist twist')
                        finger=turn(delta,along)
                        bend=math.degrees(math.atan2(dot(finger,normal),dot(finger,along)))
                        lateral=math.degrees(math.atan2(dot(finger,across),math.hypot(dot(finger,along),dot(finger,normal))))
                        limit=(40,15)if family=='self'else(80,25)
                        if family in('self','aimed','ward'):
                            assert abs(bend)<=limit[0]+.05 and abs(lateral)<=limit[1]+.05,(rig,hold,name,'wrist bound',bend,lateral)
            if len(points)>2:
                assert angles[1]<.04 and angles[-2]<.04,(rig,hold,name,'loop seam')
                steps=[math.degrees(2*math.acos(min(1,abs(dot(a[1],b[1])))))for a,b in zip(points,points[1:])]
                assert max(steps)<2,(rig,hold,name,'abrupt arm/finger key')
        for side in (('L','R')if variant=='both'else('L',)if variant.startswith('left')else('R',)):
            start=hand_frame(loop,side,first)[0]
            travel=max(length(sub(hand_frame(loop,side,first+(last-first)*i/FINGER_HOLD_STEPS)[0],start))
                       for i in range(FINGER_HOLD_STEPS+1))
            assert .15<travel<8,(rig,hold,side,'missing/excessive palm travel',travel)
        if family=='self'and variant=='both':
            for time in(first+(last-first)*i/FINGER_HOLD_STEPS for i in range(FINGER_HOLD_STEPS+1)):
                for side in('L','R'):
                    thumb=finger_chain(loop,side,0,time)
                    digits={int(n.split('Finger')[1][0])for n in loop if n.startswith('Bip01 '+side+' Finger')}-{0}
                    for digit in digits:
                        other=finger_chain(loop,side,digit,time)
                        clearance=min(segment_distance(a,b,c,d)for a,b in zip(thumb,thumb[1:])for c,d in zip(other,other[1:]))
                        assert clearance>1.5,(rig,hold,side,digit,'thumb clearance',clearance)
    # Open palms must fan apart instead of crossing the two vanilla finger groups.
    for variant in ('left','right','both'):
        ready=keys['requiemcastwardchannel'+variant+': ready']
        for side in (('L','R') if variant=='both' else ('L',) if variant.startswith('left') else ('R',)):
            prefix='Bip01 '+side+' '
            points={prefix+'Hand':((0,0,0),(1,0,0,0))}
            def finger(name):
                if name not in points:
                    rot,pos,_=bones[name]
                    p,q=finger(bone_parent(name))
                    points[name]=(add(p,turn(q,pos[1][0][1])),mul(q,boundary_value(rot,ready,None)))
                return points[name]
            base=sub(finger(prefix+'Finger2')[0],finger(prefix+'Finger1')[0])
            tip1=max((n for n in bones if n.startswith(prefix+'Finger1')),key=last_joint)
            tip2=max((n for n in bones if n.startswith(prefix+'Finger2')),key=last_joint)
            tips=sub(finger(tip2)[0],finger(tip1)[0])
            assert dot(base,tips)>0,(rig,variant,side,'crossed fingers')
            # A projecting open thumb must leave the palm edge, while its
            # phalanges keep a small bend rather than a reversed joint.
            sign=-1 if side=='L' else 1
            thumb=prefix+'Finger0'
            pos,q=finger(thumb)
            direction=turn(q,(1,0,0))
            assert sign*direction[2]>.6,(rig,variant,side,'thumb pressed along palm')
            tip=max((n for n in bones if n.startswith(thumb)),key=last_joint)
            end,tip_q=finger(tip)
            assert sign*(end[2]-pos[2])>.5,(rig,variant,side,'thumb failed to open')
            assert dot(direction,turn(tip_q,(1,0,0)))>.8,(rig,variant,side,'thumb joint folded back')
            if variant!='both':
                closed=keys['requiemcastself'+variant+': ready']
                root_rot=bones[thumb][0]
                tucked=turn(boundary_value(root_rot,closed,None),(1,0,0))
                assert sign*tucked[2]<sign*direction[2]-.1,(rig,variant,side,'charged thumb left fully spread')
            # Empowered Self folds across the palm in its own opposed frame.
            # Check the whole digit below rather than a root-axis comparison.
    for group in ASIDE_GROUPS:
        start,stop=(keys[group+': '+k] for k in ('start','stop'))
        assert start<stop and not any(k.startswith(group+': ') and k.rsplit(': ',1)[1] not in ('start','stop') for k in keys)
        for name,(rotation,_,_) in bones.items():
            a=boundary_value(rotation,start,None)
            assert abs(dot(a,boundary_value(rotation,stop,None)))>.99999
            if group==ASIDE_GROUP and ' R ' in name and ('Finger' in name or name.endswith(' Hand')):
                assert abs(dot(a,boundary_value(rotation,keys['requiemcastselfrightweapon: start'],None)))>.99999
    # Both Ward palms must follow one direct path into the maintained pose.
    for style in ('','channel'):
        start=keys['requiemcastward'+style+'both: start']
        for side in ('L','R'):
            a,b=(hand_frame(bones,side,start+t)[0]for t in (0,.92))
            travel=sub(b,a);previous=-1
            for i in range(93):
                point=hand_frame(bones,side,start+i*.01)[0]
                progress=dot(sub(point,a),travel)/dot(travel,travel)
                offset=sub(sub(point,a),vector_scale(travel,progress))
                assert length(offset)<.25,(rig,style,side,'Ward centre-gather detour',i,length(offset))
                assert -.001<=progress<=1.001 and progress>=previous-.001,(rig,style,side,'Ward raise reverses',i)
                previous=progress
    # Self reach and palm turn begin together, without a backward gather.
    for style in ('','channel'):
        start=keys['requiemcastself'+style+'both: start']
        for side in ('L','R'):
            frames=[hand_frame(bones,side,start+t)for t in (0,.10,.22,.45,.65)]
            assert all(a[0][1]<b[0][1]for a,b in zip(frames,frames[1:])),(rig,style,side,'separate arm-gather detour')
            turn_angle=math.degrees(2*math.acos(min(1,abs(dot(frames[0][1],frames[1][1])))))
            assert turn_angle>5,(rig,style,side,'palm turn starts after reaching')
    # A held fist must release without sweeping the thumb through other digits.
    # This is a centre-line clearance proxy; native skin checks remain necessary.
    for style in ('','channel'):
        start=keys['requiemcastself'+style+'both: start']
        previous_bends={}
        if rig.endswith('.1st'):
            for side in ('L','R'):
                rotation=bones['Bip01 '+side+' Finger0'][0]
                neutral=boundary_value(rotation,start,None)
                ready=boundary_value(rotation,start+.65,None)
                swing=mul(aim(turn(neutral,(1,0,0)),turn(ready,(1,0,0))),neutral)
                roll=math.degrees(2*math.acos(min(1,abs(dot(ready,swing)))))
                assert roll<10,(rig,style,side,'twisted FP thumb base',roll)
        for i in range(185):
            time=start+.005*i
            for side in ('L','R'):
                thumb=finger_chain(bones,side,0,time)
                digits={int(n.split('Finger')[1][0])for n in bones if n.startswith('Bip01 '+side+' Finger')}-{0}
                if i in (20,130):
                    segments=[unit(sub(b,a))for a,b in zip(thumb,thumb[1:])]
                    bends=[math.degrees(math.acos(max(-1,min(1,dot(a,b)))))for a,b in zip(segments,segments[1:])]
                    low,high=(22,40)if rig.endswith('.1st')else(40,60)
                    assert all(low<angle<high for angle in bends),(rig,style,side,'late, straight or hooked thumb curl',bends)
                if i in (48,130):
                    near,far=(finger_chain(bones,side,d,time)[0]for d in (1,max(digits)))
                    across=unit(sub(far,near))
                    assert 0<dot(sub(thumb[-1],near),across)<length(sub(far,near))+1,(rig,style,side,'thumb outside curled fingers')
                    assert thumb[-1][1]>1.5,(rig,style,side,'thumb bent behind the palm')
                if i>=130:
                    prefix='Bip01 '+side+' Finger0'
                    direction=turn(boundary_value(bones[prefix][0],time,None),(1,0,0))
                    assert direction[0]>.4 and thumb[-1][0]>thumb[0][0],(rig,style,side,'thumb withdraws toward wrist',i)
                    for name,(rotation,_,_)in bones.items():
                        if name.startswith(prefix)and name!=prefix:
                            angle=math.degrees(2*math.acos(min(1,abs(boundary_value(rotation,time,None)[0]))))
                            assert angle<=previous_bends.get(name,angle)+.001,(rig,style,name,'thumb curls before extending',i)
                            previous_bends[name]=angle
                for digit in digits:
                    finger=finger_chain(bones,side,digit,time)
                    clearance=min(segment_distance(a,b,c,d)for a,b in zip(thumb,thumb[1:])for c,d in zip(finger,finger[1:]))
                    assert clearance>1.5,(rig,style,side,time-start,'thumb/finger overlap',digit,clearance)
    fire_start=keys['requiemcastritualboth: start']
    fire_ready=keys['requiemcastritualboth: ready']
    fire_release=keys['requiemcastritualboth: release']
    fire_stop=keys['requiemcastritualboth: stop']
    for name,(rotation,_,_)in bones.items():
        if not name.endswith((' UpperArm',' Forearm',' Hand')):continue
        previous=unit(boundary_value(rotation,fire_start,None))
        for i in range(1,385):
            time=fire_start+(fire_stop-fire_start)*i/384
            current=unit(boundary_value(rotation,time,None))
            step=math.degrees(2*math.acos(min(1,abs(dot(previous,current)))))
            assert step<6,(rig,name,'Fire Storm palm turn snaps',time-fire_start,step)
            previous=current
    for side in ('L','R'):
        low=hand_frame(bones,side,fire_start)[0]
        high=hand_frame(bones,side,fire_ready)[0]
        down=hand_frame(bones,side,fire_release)[0]
        ready_normal=turn(hand_frame(bones,side,fire_ready)[1],(0,1,0))
        assert ready_normal[1]<-.65,(rig,side,'Fire Storm READY palm must face the caster',ready_normal)
        # The native Clavicle-parent frame uses X for up and Z for lateral.
        assert high[0]-low[0]>(13 if rig.endswith('.1st')else 24),(rig,side,'Fire Storm did not lift both arms')
        assert high[0]-down[0]>20,(rig,side,'Fire Storm release must drive down')
        if not rig.endswith('.1st'):
            assert -10<high[0]<-2,(rig,side,'Fire Storm must stop at the chest')
            _,ready_shoulder,ready_elbow,_=arm_points(bones,side,fire_ready)
            assert 11<high[1]-ready_shoulder[1]<15,(rig,side,'Fire Storm TP READY hands must stay close to the chest',high[1]-ready_shoulder[1])
            assert 9<ready_elbow[1]-ready_shoulder[1]<13,(rig,side,'Fire Storm TP READY elbows must reach forward',ready_elbow[1]-ready_shoulder[1])
            assert .2<elbow_outward(bones,side,fire_ready)<.34,(rig,side,'Fire Storm TP READY elbows need space beside the torso',elbow_outward(bones,side,fire_ready))
            points=arm_points(bones,side,fire_start)
            upper=unit(sub(points[2],points[1]));lower=unit(sub(points[3],points[2]))
            bend=math.degrees(math.acos(max(-1,min(1,dot(upper,lower)))))
            span=length(sub(points[2],points[1]))+length(sub(points[3],points[2]))
            down=(points[1][0]-points[3][0])/span
            outward=(abs(points[3][2])-abs(points[1][2]))/span
            assert bend<25 and down>.88,(rig,side,'Fire Storm must start nearly straight down with slight abduction',bend,down)
            assert outward>.24,(rig,side,'Fire Storm starting arms press against the hips',outward)
            # Check interpolated poses too: the original pole pinched midway
            # through the lift and again just before the downward release.
            entire=[elbow_outward(bones,side,fire_start+(fire_stop-fire_start)*i/384)for i in range(385)]
            assert min(entire)>.2,(rig,side,'Fire Storm TP elbows press against the torso',min(entire))
            assert max(entire)<.36,(rig,side,'Fire Storm TP elbows flare too far',max(entire))
            # Native neutral palm axes differ from the forearm by2.5–5.5deg.
            # The authored clip must add no wrist flexion or sideways fold.
            alignment=[wrist_alignment(bones,side,fire_start+(fire_stop-fire_start)*i/120)for i in range(121)]
            assert max(alignment)<6,(rig,side,'Fire Storm TP hand must follow the forearm',max(alignment))
        lift=[hand_frame(bones,side,fire_start+(fire_ready-fire_start)*i/30)[0][0]for i in range(31)]
        drop=[hand_frame(bones,side,fire_ready+(fire_release-fire_ready)*i/30)[0][0]for i in range(31)]
        assert all(b>=a-.002 for a,b in zip(lift,lift[1:])),(rig,side,'interrupted ritual lift')
        assert all(b<=a+.002 for a,b in zip(drop,drop[1:])),(rig,side,'ritual release rises again')
    before=abs(hand_frame(bones,'L',fire_start)[0][2]-hand_frame(bones,'R',fire_start)[0][2])
    gathered=abs(hand_frame(bones,'L',fire_ready)[0][2]-hand_frame(bones,'R',fire_ready)[0][2])
    assert gathered<before-6,(rig,'Fire Storm hands must gather')
    if rig.endswith('.1st'):
        assert 17<gathered<24,(rig,'Fire Storm FP hands must leave room around the glow',gathered)
    else:
        assert gathered<14,(rig,'Fire Storm TP palms remain too far apart')
        separation=[abs(hand_frame(bones,'L',fire_start+(fire_ready-fire_start)*i/30)[0][2]
            -hand_frame(bones,'R',fire_start+(fire_ready-fire_start)*i/30)[0][2])for i in range(31)]
        assert separation[12]>before*.9,(rig,'Fire Storm gathers before the wide lower raise',separation[12],before)
        assert all(b<=a+.002 for a,b in zip(separation[12:],separation[13:])),(rig,'Fire Storm late gather reverses')
    held_start,held_stop=(keys['requiemcast_hold_ritualboth: '+key]for key in ('start','stop'))
    hand_clearance=float('inf')
    for i in range(22):
        t=held_start+(held_stop-held_start)*i/21
        segments={}
        for side in ('L','R'):
            pos,q=hand_frame(bones,side,t)
            if not rig.endswith('.1st'):
                assert .2<elbow_outward(bones,side,t)<.34,(rig,side,'Fire Storm TP held elbow spacing',t-held_start)
                assert wrist_alignment(bones,side,t)<6,(rig,side,'Fire Storm TP held wrist bends',t-held_start)
                _,shoulder,elbow,_=arm_points(bones,side,t)
                assert 10<pos[1]-shoulder[1]<17,(rig,side,'Fire Storm TP held hands drift from the chest',pos[1]-shoulder[1])
                assert 8<elbow[1]-shoulder[1]<13.5,(rig,side,'Fire Storm TP held elbows lose their forward pose',elbow[1]-shoulder[1])
            assert turn(q,(0,1,0))[1]<-.55,(rig,side,'Fire Storm held palm turns away from the caster')
            digits={int(n.split('Finger')[1][0])for n in bones if n.startswith('Bip01 '+side+' Finger')}
            segments[side]=[]
            for digit in digits:
                points=[add(pos,turn(q,p))for p in finger_chain(bones,side,digit,t)]
                segments[side].extend(zip(points,points[1:]))
        if rig.endswith('.1st'):
            spread=abs(hand_frame(bones,'L',t)[0][2]-hand_frame(bones,'R',t)[0][2])
            assert spread>16,(rig,'Fire Storm FP held hands drift into the glow',spread)
        hand_clearance=min(hand_clearance,min(segment_distance(a,b,c,d)
            for a,b in segments['L']for c,d in segments['R']))
    assert hand_clearance>.5,(rig,'Fire Storm hands intersect while holding',hand_clearance)
    print('PASS:',rig,str(len(FAMILIES)*len(VARIANTS)*len(STYLES))+' gestures, Fire Storm lift/gather/downstroke, safe tracks/grip, palms/fingers/wrists and continuous holds')
