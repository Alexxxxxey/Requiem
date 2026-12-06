"""Check shield stance, gait contacts and the lateral Dodge handoffs against their sources."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import rig_fk
from build_armed_crouch import crop
from build_ground_carry import ARM, CHAIN, STRAIGHT_GAITS, bank_for, cycle, foot_phase
from build_shield_strafe import BODIES, CONTACTS, SOURCE, GROUND_SOURCE, gait_contacts
from build_surface_swim import ROOT, animation_keys, local_matrix, sample, tracks
from standing_dodge_strafe import LOWER, TRUNK, sole_points
from test_ground_carry import check_arm_clearance, check_posed_arm_clearance, check_standing_turns
from test_guard_skin_contact import read_mesh, static_point
from test_kimodo_run_animation import intersecting_triangles


def weapon_surface(path):
    nodes,parents,_,_,shapes,geometry = read_mesh(path)
    parts = []
    for i,(index,_) in shapes.items():
        vertices,faces = geometry[index]
        points = np.array([static_point(nodes,parents,i,v) for v in vertices])
        parts.append(points[np.array(faces)])
    return np.concatenate(parts)


def check_forearm_in_brace(world, mount):
    # Section through the broad iron/steel forearm loop. A clear arm entirely
    # outside the loop would pass a triangle-intersection test on its own.
    frame = world['Bip01 L Hand'] @ mount
    wrist, elbow = [(world['Bip01 L '+n][:3,3]-frame[:3,3]) @ frame[:3,:3]
                    for n in ('Hand','Forearm')]
    assert wrist[0] < 4.25 < elbow[0], ('arm misses forearm strap',wrist,elbow)
    center = wrist+(elbow-wrist)*(4.25-wrist[0])/(elbow[0]-wrist[0])
    assert abs(center[1])<1. and -.5<center[2]<1.4, ('arm outside strap opening',center)


def check_forearm_surface(body, world, mount, shield):
    frame = world['Bip01 L Hand'] @ mount
    forearm = next(row for row in body['meshes'] if row['name'].lower()=='tri left forearm')
    vertices = np.asarray(forearm['vertices'])
    points = np.column_stack((vertices,np.ones(len(vertices))))
    skin = np.zeros_like(vertices)
    for bone,weights in forearm['weights'].items():
        indices, weight = np.asarray(weights).T
        indices = indices.astype(int)
        transform = world[bone] @ np.linalg.inv(body['bones'][bone]['world'])
        skin[indices] += weight[:,None]*(points[indices] @ transform[:3,:].T)
    triangles = ((skin-frame[:3,3]) @ frame[:3,:3])[forearm['faces']]
    assert not intersecting_triangles(triangles,shield), 'forearm skin crosses the shield or its fittings'


def check_guard_facing(rig, body_path, meshes, sword=None, shield=None):
    folder = ROOT/'Animations'/rig
    front = bank_for(folder/'requiem_shield_front.kf')
    keys, torso = animation_keys(front), tracks(front)
    carry = tracks(bank_for(folder/'requiem_shield_carry.kf'))
    assert set(torso)=={'Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head','Weapon Bone',
                        *carry,*(n.replace(' L ',' R ') for n in carry)}
    guard = bank_for(folder/'requiem_shield_guard.kf')
    guard_keys, guard_channels = animation_keys(guard), tracks(guard)
    assert set(guard_channels)==set(carry)
    nodes, parents, *_ = read_mesh(meshes/(rig.removeprefix('x')+'.nif'))
    i, transform = next((i,v) for i,(name,v) in nodes.items() if name=='Shield Bone')
    assert nodes[parents[i]][0]=='Bip01 L Hand'
    mount = np.eye(4)
    mount[:3,3] = transform[:3]
    mount[:3,:3] = np.reshape(transform[3:12],(3,3))
    normal = mount[:3,2]
    if shield is not None:
        center = (shield.max(axis=(0,1))+shield.min(axis=(0,1)))/2
        plate_center = mount @ np.append(center,1)
    body = json.loads((ROOT/'docs/assets'/body_path).read_text())
    bones = body['bones']
    fk = rig_fk(bones)
    chest_axis = np.array(bones['Bip01 Spine2']['world'])[0,:3]
    def headings(world):
        across = world['Bip01 R UpperArm'][:3,3] - world['Bip01 L UpperArm'][:3,3]
        chest = world['Bip01 Spine2'][:3,:3] @ chest_axis
        return np.degrees(np.arctan2([chest[1],across[1]],[chest[0],across[0]]))
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    sources = [bank_for(path) for path in (folder/'requiem_shield_ground.kf',folder/'requiem_shield_strafe.kf',
               meshes/(stock+'.kf'), ROOT/'Animations/xbase_anim/zz_requiem_directional_run.kf',folder/'requiem_ground_carry.kf')]
    groups = {k.split(':')[0] for k in keys}
    assert len(groups)==len(CONTACTS)+len(STRAIGHT_GAITS)+15
    idle_time = animation_keys(sources[0])['requiemgroundshieldidle: loop start']
    rest = {n:sample(c,idle_time)[:2] for n,c in tracks(sources[0]).items()}
    rest.update({n:sample(c,0)[:2] for n,c in carry.items()})
    front_idle = keys['requiemshieldfrontidle: loop start']
    standing = fk({**rest,**{n:sample(c,front_idle)[:2] for n,c in torso.items()}})
    reference = headings(standing)
    joints = tuple('Bip01 '+n for n in ('Spine','Spine1','Spine2','Neck','Head'))
    rest_rotation = {n:np.array(bones[n]['world'])[:3,:3].T for n in joints}
    across = headings(fk(rest))[0]
    assert abs(reference[0]-.72*across)<3, (rig,'relaxed chest angle')
    assert abs(reference[0]-reference[1])<4,(rig,'ribs and shoulder line')
    sword_reference = bank_for(GROUND_SOURCE/'sword_arm_reference'/(rig+'.kf'))
    sword_keys, sword_channels = animation_keys(sword_reference), tracks(sword_reference)
    arm_bones = (*CHAIN[:-1],*ARM,*(n for n in sword_channels if n.startswith('Bip01 R Finger')),'Weapon Bone')
    for group in groups:
        suffix = group.removeprefix('requiemshieldfront')
        prefix = 'requiemguardshieldpose'+suffix
        native = suffix if suffix.endswith('1h') or suffix=='requiemjogback' else 'requiemgroundshield'+suffix
        bank = next(b for b in sources if native+': start' in animation_keys(b))
        base, bk = tracks(bank), animation_keys(bank)
        start = bk[native+': start']
        loop = bk.get(native+': loop start',start)
        end = bk.get(native+': loop stop',bk[native+': stop'])
        offset = keys[group+': start']-start
        assert abs(keys[group+': loop start']-loop-offset)<.0001
        assert abs(keys[group+': loop stop']-end-offset)<.0001
        gait = suffix.removesuffix('1h').removeprefix('requiem')
        reference_group = 'requiemground'+gait
        ref_start = sword_keys[reference_group+': loop start']
        ref_end = sword_keys[reference_group+': loop stop']
        ref_length = ref_end-ref_start
        ref_channels = {n:[(1,k) for k in crop(sword_channels[n],ref_start,ref_end)] for n in arm_bones}
        moving = gait.startswith(('walk','run','jog'))
        if moving:
            plants = gait_contacts(bank,native)
            ref_plants = {side:(sword_keys[reference_group+': '+side+' plant']-ref_start)/ref_length for side in ('left','right')}
        stages = [prefix+kind+str(i) for kind in ('lift','hit','bash') for i in range(17)]
        stage_channels = {}
        for stage in stages:
            anchor = guard_keys[stage+': start']
            stop = guard_keys[stage+': stop']
            stage_channels[stage] = {n:[(1,k) for k in crop(c,anchor,stop)] for n,c in guard_channels.items()}
            for marker in ('loop start','loop stop'):
                assert abs(guard_keys[stage+': '+marker]-anchor-keys[group+': '+marker]+keys[group+': start'])<.0002
        if shield is not None and body.get('meshes') and suffix=='idle':
            idle = {n:sample(c,start)[:2] for n,c in base.items()}
            idle.update({n:sample(c,offset+start)[:2] for n,c in torso.items()})
            check_forearm_surface(body,fk(idle),mount,shield)
            for channels in stage_channels.values():
                arm = {n:sample(c,0)[:2] for n,c in channels.items()}
                check_forearm_surface(body,fk({**idle,**arm}),mount,shield)
        surface_poses = []
        for t in np.r_[np.linspace(start,loop,17),np.linspace(loop,end,65)]:
            gait = {n:sample(c,t)[:2] for n,c in base.items()}
            corrected = {n:sample(c,t+offset)[:2] for n,c in torso.items()}
            carried = fk({**gait,**corrected})
            carried['Weapon Bone'] = carried[ARM[3]] @ local_matrix(corrected['Weapon Bone'])
            surface_poses.append((t,carried))
            left = {n:sample(c,t-start)[:2] for n,c in stage_channels[prefix+'lift16'].items()}
            world = fk({**gait,**corrected,**left})
            check_forearm_in_brace(carried,mount)
            check_forearm_in_brace(world,mount)
            # These are skin joints. The head and neck must keep their actual
            # local anchors throughout both entry and loop, including Guard.
            for joint in ('Bip01 Neck','Bip01 Head'):
                assert np.allclose(corrected[joint][1],gait[joint][1],atol=.002),(rig,suffix,joint,'detached')
            assert np.allclose(carried['Bip01 L UpperArm'][:3,3],world['Bip01 L UpperArm'][:3,3],atol=.03),(rig,suffix,'shoulder pivot')
            if t>=loop and ('forward' in suffix or 'back' in suffix):
                tolerance = 14 if suffix=='runforward' else 11  # The archived trial has a stronger hip swing.
                assert max(abs(headings(carried)-reference))<tolerance,(rig,suffix,'standing torso angle',headings(carried),reference)
            motion = suffix.removeprefix('requiem').removesuffix('1h')
            if motion in ('runforward', 'runback', 'jogback'):
                spine = 'Bip01 Spine2'
                delta = carried[spine][:3,:3].T @ standing[spine][:3,:3]
                assert np.degrees(Rotation.from_matrix(delta).magnitude()) < .3, (rig,suffix,'standing rib pose')
            elif motion in CONTACTS:
                assert abs(headings(carried)[0] - reference[0]) < .3, (rig,suffix,'standing rib heading')
            # Anatomical rest space is common across differently oriented KF joints.
            frames=[carried[j][:3,:3] @ rest_rotation[j] for j in joints]
            bends=Rotation.from_matrix([a.T@b for a,b in zip(frames,frames[1:])]).magnitude()
            if motion in CONTACTS or motion in ('runforward', 'runback', 'jogback'):
                # The feet can point sideways while the ribs face the shield
                # idle. Share this axial twist evenly across both chest joints.
                inclinations = [np.arccos(np.clip(a[:,2] @ b[:,2], -1, 1))
                                for a,b in zip(frames,frames[1:])]
                assert max(np.degrees(inclinations)) < 24, (rig,suffix,'localized spinal lean')
                assert abs(bends[0] - bends[1]) < np.radians(.4), (rig,suffix,'uneven spinal turn')
                assert max(np.degrees(bends[:2])) < 36, (rig,suffix,'excess spinal twist')
                assert max(np.degrees(bends[2:])) < 24, (rig,suffix,'localized neck bend')
            else:
                assert np.all(np.degrees(bends)<24),(rig,suffix,t,'localized spinal bend',np.degrees(bends))
            gaze=frames[-1][:,2]
            assert gaze[2]>np.cos(np.radians(10)),(rig,suffix,t,'head tipped')
            upper,wrist = ARM[1],ARM[3]
            assert carried[upper][2,3]-carried[wrist][2,3]>26,(rig,suffix,t,'raised sword arm')
            if t>=loop:
                phase=(t-loop)/(end-loop)
                if moving: phase=foot_phase(phase,plants,ref_plants)
                ref_pose={n:sample(c,(phase%1)*ref_length)[:2] for n,c in ref_channels.items()}
                target=fk(ref_pose)
                def level_frame(w):
                    axis=w['Bip01 Spine2'][:3,:3] @ chest_axis
                    return Rotation.from_euler('z',-np.arctan2(axis[1],axis[0])).as_matrix()
                # Compare the hanging swing in the horizontal frame of each
                # chest. The common-body forward run also opens the sword
                # arm by 1.25 degrees to clear the passing thigh.
                for n in (ARM[2],wrist):
                    delta=level_frame(carried) @ (carried[n][:3,3]-carried[upper][:3,3])
                    expected=level_frame(target) @ (target[n][:3,3]-target[upper][:3,3])
                    extra = 1.25 if rig == 'xbase_anim' and suffix == 'runforward' else 0.
                    if rig != 'xbase_animkna':
                        extra += {'walkright1h': 6., 'walkleft1h': 2., 'runleft1h': 2.}.get(suffix, 0.)
                    expected = Rotation.from_euler('y',-extra,degrees=True).apply(expected)
                    assert np.linalg.norm(delta-expected)<3.5,(rig,suffix,t,n,'arm relative to ribs')
                for n in (ARM[2],wrist,'Weapon Bone'):
                    assert np.allclose(local_matrix(corrected[n]),local_matrix(ref_pose[n]),atol=.008),(rig,suffix,n,'grip or elbow')
                for n in arm_bones:
                    if 'Finger' in n:
                        assert abs(np.dot(ref_pose[n][0],corrected[n][0]))>.9999,(rig,suffix,n,'grip')
            if shield is not None:
                weapon = carried['Weapon Bone']
                metal = sword @ weapon[:3,:3].T + weapon[:3,3]
                for left_pose in (carried,world):
                    frame = left_pose['Bip01 L Hand'] @ mount
                    plate = shield @ frame[:3,:3].T + frame[:3,3]
                    assert not intersecting_triangles(metal,plate),(rig,suffix,t,'blade intersects shield')
            hand = world['Bip01 L Hand']
            face = hand[:3,:3] @ normal
            assert face[1]>np.cos(np.deg2rad(2)),(rig,suffix,t,'shield must face level and forward')
            socket = hand[:3,:3] @ transform[:3] + hand[:3,3]
            chest = world['Bip01 Spine1'][:3,3]
            assert socket[1]>chest[1]+20 and abs(socket[0]-chest[0])<12,(rig,suffix,t,'off chest')
        if body.get('meshes'):
            check_posed_arm_clearance(body,surface_poses,sides=('R',),sword=sword)
        for t in np.r_[np.linspace(start,loop,5),np.linspace(loop,end,17)]:
            pose = {n:sample(c,t)[:2] for n,c in base.items()}
            pose.update({n:sample(c,offset+t)[:2] for n,c in torso.items()})
            neck = fk(pose)['Bip01 Neck'][:3,:3]
            def bash_frame(index):
                arm = {n:sample(c,t-start)[:2] for n,c in stage_channels[prefix+'bash'+str(index)].items()}
                return fk({**pose,**arm})
            ready,gather,impact,follow = (bash_frame(index) for index in (0,3,7,9))
            shoulder,elbow,wrist = (impact['Bip01 L '+part][:3,3] for part in ('UpperArm','Forearm','Hand'))
            upper,fore = shoulder-elbow,wrist-elbow
            angle = np.degrees(np.arccos(np.clip(upper@fore/(np.linalg.norm(upper)*np.linalg.norm(fore)),-1,1)))
            assert 173<angle<177,(rig,suffix,t,'bash elbow at contact',angle)
            hand='Bip01 L Hand'
            # Compare the attached shield in the overhead view on this exact
            # stride frame. Wrist roll alone cannot move the whole plate here.
            mount_shift = (gather[hand] @ mount)[:3,3]-(ready[hand] @ mount)[:3,3]
            assert mount_shift[0]>12 and mount_shift[1]<-6,(rig,suffix,'shield did not move right and back',mount_shift)
            travel = wrist-gather[hand][:3,3]
            assert travel[0]<-10 and travel[1]>22 and travel[2]>4,(rig,suffix,'stroke direction',travel)
            gathered,contact,followed = (w[hand][:3,:3]@normal for w in (gather,impact,follow))
            assert .36<gathered[0]<.46 and contact[0]<0 and followed[1]>contact[1],(rig,suffix,'shield angle during gather and impact')
            if shield is not None:
                # Judge the visible disk against the head, not the wrist socket.
                for w in (impact,follow):
                    delta = (w[hand] @ plate_center)[:3]-w['Bip01 Head'][:3,3]
                    assert abs(delta[0])<10 and delta[1]>20,(rig,suffix,t,'off-center finish',delta)
                weapon = ready[ARM[3]] @ local_matrix(pose['Weapon Bone'])
                metal = sword @ weapon[:3,:3].T + weapon[:3,3]
                for step in (2,3,4,5,7,9):
                    frame = (gather if step==3 else bash_frame(step))[hand] @ mount
                    assert not intersecting_triangles((metal-frame[:3,3]) @ frame[:3,:3],shield),(rig,suffix,t,step,'bash clips sword')
            for stage in stages:
                frame = np.eye(4)
                frame[:3,:3] = neck
                for joint in ('Clavicle','UpperArm','Forearm','Hand'):
                    frame = frame @ local_matrix(sample(stage_channels[stage]['Bip01 L '+joint],t-start))
                    if joint=='Forearm': elbow = frame
                check_forearm_in_brace({'Bip01 L Forearm':elbow,'Bip01 L Hand':frame},mount)
                assert (frame[:3,:3] @ normal)[2]>-np.sin(np.deg2rad(1)),(rig,stage,t,'shield dipped')
    print(rig,'standing torso angle, shield facing and arm transitions on',len(groups),'gait clocks PASS',flush=True)


def check_lowered_arm(rig, fk, stance):
    folder = ROOT/'Animations'/rig
    arm = bank_for(folder/'requiem_shield_carry.kf')
    keys, channels = animation_keys(arm), tracks(arm)
    assert all(n.startswith('Bip01 L ') for n in channels)
    assert all('Bip01 L '+n in channels for n in ('Clavicle','UpperArm','Forearm','Hand','Finger0','Finger1'))
    assert set(keys)=={'requiemshieldcarry'+kind+': '+key for kind in ('idle','walk','run')
                       for key in ('start','loop start','loop stop','stop')}
    t = animation_keys(stance)['requiemgroundshieldidle: loop start']
    base = {n:sample(c,t)[:2] for n,c in tracks(stance).items()}
    guard_rig = 'xbase_anim' if rig=='xbase_anim_female' else rig
    guard = bank_for(ROOT/'Animations'/guard_rig/'requiem_guard.kf')
    ready = animation_keys(guard)['requiemguardshield: stop']
    held = fk({**base, **{n:sample(c,ready)[:2] for n,c in tracks(guard).items() if n in channels}})
    wrist = 'Bip01 L Hand'
    for kind in ('idle','walk','run'):
        start,period,feet = cycle(arm,'requiemshieldcarry'+kind)
        assert not feet and abs(period-1)<1e-6
        hands = []
        for phase in np.linspace(0,1,17):
            pose = {n:sample(c,start+phase*period)[:2] for n,c in channels.items()}
            for n,(q,p) in pose.items():
                if phase==1 or 'Finger' in n:
                    oldq,oldp,_ = sample(channels[n],start)
                    assert abs(np.dot(q,oldq))>.99999 and np.allclose(p,oldp)
            world = fk({**base,**pose})
            hip,hand = (world[n][:3,3] for n in ('Bip01 L Thigh',wrist))
            assert hand[0]<hip[0] and hand[2]<held[wrist][2,3]-4,(rig,kind,phase)
            hands.append(hand[1])
        assert (np.ptp(hands)>.1)==(kind!='idle')
    print(rig,'lowered shield placement, grip, lanes and loop seams PASS',flush=True)


def verify(rig, body_path, straight=False):
    body = json.loads((ROOT/'docs/assets'/body_path).read_text())
    fk = rig_fk(body['bones'])
    filename = 'requiem_shield_ground.kf' if straight else 'requiem_shield_strafe.kf'
    bank = bank_for(ROOT/'Animations'/rig/filename)
    channels, keys = tracks(bank), animation_keys(bank)
    if straight:
        check_lowered_arm(rig,fk,bank)
        check_standing_turns(fk,channels,keys,rig,"requiemgroundshieldidle","requiemgroundshieldturn{}")
    if not straight:
        dodge_rig = 'xbase_anim' if rig=='xbase_anim_female' else rig
        dodge = bank_for(ROOT/'Animations'/dodge_rig/'requiem_dodge_shield_strafe.kf')
        dodge_keys, dodge_channels = animation_keys(dodge), tracks(dodge)
    names = json.loads((SOURCE/'skeleton.json').read_text())['names']
    soles = {s:sole_points(body,'Bip01 '+s+' Foot','Bip01 '+s+' Toe0') for s in ('L','R')}
    directory = GROUND_SOURCE if straight else SOURCE
    axis, source_axis = (1,2) if straight else (0,0)
    for gait in (('idle', *STRAIGHT_GAITS) if straight else CONTACTS):
        group = 'requiemgroundshield'+gait
        if straight and gait != 'idle':
            # Group aliases deliberately address the same transforms in the same KF.
            sword = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
            reference = animation_keys(sword)
            for marker in ('start','loop start','left plant','right plant','loop stop','stop'):
                assert reference[group+': '+marker] == reference['requiemground'+gait+': '+marker], (rig,gait,marker)
            assert group+': start' not in keys and not cycle(sword,group)[2], (rig,gait,'duplicate stride or sound')
            print(rig,gait,'PASS shared sword keys and plants',flush=True)
            continue
        start,period,plants = cycle(bank,group)
        with np.load(directory/gait/'motion.npz') as data:
            joints = data['posed_joints']
        last = len(joints)-1
        assert abs(period-last/30)<1e-5 and set(plants)==(set() if gait=='idle' else {'left','right'})
        for side,phase in plants.items():
            assert abs(keys[group+': '+side+' plant']-start-phase*period)<1e-5
        root = channels['Bip01']
        delta = np.subtract(sample(root,start+period)[1],sample(root,start)[1])
        assert np.allclose(np.delete(delta,axis),0,atol=.001)
        if gait=='idle':
            assert np.allclose(delta,0,atol=.001)
        else:
            assert (delta[axis]<0)==gait.endswith(('left','back'))
            scale = delta[axis]/(joints[-1,0,source_axis]-joints[0,0,source_axis])
            assert (scale>0)==straight
        for n,ch in channels.items():
            q,p,_ = sample(ch,start)
            other,end,_ = sample(ch,start+period)
            assert abs(np.dot(q,other))>.99999,(rig,gait,n,'rotation seam')
            if n!='Bip01': assert np.allclose(p,end,atol=.001),(rig,gait,n,'position seam')
        standing_feet = {}
        for i in range(last+1):
            t=start+period*i/last
            world=fk({n:sample(ch,t)[:2] for n,ch in channels.items()})
            for side in ('Left','Right'):
                s=side[0]
                foot=world['Bip01 '+s+' Foot']
                ankle=joints[:,names.index(side+'Foot')]
                # The stance foot should stay at the captured footprint through support.
                if gait=='idle':
                    anchor = standing_feet.setdefault(side,foot[:3,3].copy())
                    assert np.linalg.norm(foot[:3,3]-anchor)<.1,(rig,gait,side,i,'idle foot drift')
                else:
                    expected=(ankle[i,source_axis]-joints[0,0,source_axis])*scale
                    assert abs(foot[axis,3]-expected)<.4,(rig,gait,side,i,'foot drift')
                floor=foot[2,3]+min(soles[s]@foot[2,:3])
                assert floor>-.5,(rig,gait,side,i,'sole below ground')
        if body.get('meshes'):
            check_arm_clearance(body,channels,np.linspace(keys[group+': start'],start+period,33))
        if straight:
            print(rig,gait,'PASS',flush=True)
            continue
        # Sample both planted-foot phases and the entrance on the native Dodge bank.
        for marker, t in [('entry00',keys[group+': start']),('phase00',start),('phase32',start+.5*period)]:
            stamp=dodge_keys['requiemdodgestepshield'+gait+': '+marker]
            for n in LOWER+TRUNK:
                original=sample(channels[n],t)
                fitted=sample(dodge_channels[n],stamp)
                assert abs(np.dot(original[0],fitted[0]))>.9999,(rig,gait,n,marker)
        print(rig,gait,'PASS')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--straight',action='store_true')
    mode.add_argument('--guard-facing',type=Path,metavar='MESHES')
    parser.add_argument('--sword',type=Path,help='also check the fitted blade and guard against the bare body')
    parser.add_argument('--shield',type=Path,help='also check the blade against the raised and lowered shield')
    args=parser.parse_args()
    if args.shield and not args.sword: parser.error('--shield requires --sword')
    shield = weapon_surface(args.shield) if args.shield else None
    if args.sword and not args.guard_facing: parser.error('--sword requires --guard-facing')
    sword = weapon_surface(args.sword) if args.sword else None
    for name,file in BODIES.items():
        if args.guard_facing: check_guard_facing(name,file,args.guard_facing,sword,shield)
        else: verify(name,file,args.straight)
