"""Check the exported ground gait and weapon geometry on all three player banks."""
import argparse
import json
import math
import re
from pathlib import Path

import numpy as np
from bake_furniture_contacts import rig_fk
from standing_dodge_strafe import sole_points
from build_ground_carry import ARM, BODIES, CHAIN, DIRECTIONS, ROOT, bank_for, cycle
from one_handed_draw import BELT_LOOP, ONE_HAND_SHEATH, SHEATH_BONES
from build_dive_swim_transition import interpolate
from build_surface_swim import animation_keys, local_matrix, matrix_quaternion, sample, tracks, unit
from test_female_locomotion_pack import check_skin
from test_kimodo_run_animation import intersecting_triangles, world_pose


def check_arm_clearance(body, channels, times):
    rig = body['bones']
    bind = {n:np.array(b['world']) for n,b in rig.items()}
    worlds = ((t,world_pose(channels,t,rig,bind)) for t in times)
    check_posed_arm_clearance(body,worlds)


def check_posed_arm_clearance(body, worlds, sides=('R','L'), sword=None, blade=None, check_body_from=0.):
    """Compare the unclothed arm surfaces against chest, pelvis and thighs."""
    rig = body['bones']
    bind = {n:np.array(b['world']) for n,b in rig.items()}
    geometry = []
    for row in body['meshes']:
        name = row['name'].lower()
        vertices = np.asarray(row['vertices'])
        faces = np.asarray(row['faces'])
        if any(part in name for part in ('chest','groin','upper leg')):
            group = 'body'
        elif any(part in name for part in ('hand','wrist','forearm','upper arm')):
            group = 'L' if 'left' in name else 'R'
            if group not in sides:
                continue
            if 'upper arm' in name:
                # The shoulder seam shares vertices with the chest by design.
                shoulder, elbow = (bind['Bip01 '+group+' '+j][:3,3] for j in ('UpperArm','Forearm'))
                axis = elbow-shoulder
                distal = (vertices-shoulder)@axis > .45*(axis@axis)
                faces = faces[distal[faces].all(axis=1)]
        else:
            continue
        points = np.column_stack((vertices,np.ones(len(vertices))))
        weights = []
        for n,entries in row['weights'].items():
            indices,weight = np.array(entries).T
            indices = indices.astype(int)
            weights.append((n,indices,points[indices]@np.linalg.inv(bind[n]).T*weight[:,None]))
        geometry.append((group,faces,weights,len(points)))
    for t,world in worlds:
        surfaces = {'L':[], 'R':[], 'body':[]}
        for group,faces,weights,size in geometry:
            posed = np.zeros((size,3))
            for n,indices,points in weights:
                posed[indices] += points@world[n][:3].T
            surfaces[group].append(posed[faces])
        torso = np.concatenate(surfaces['body'])
        if sword is not None:
            socket = world['Weapon Bone']
            metal = sword @ socket[:3,:3].T + socket[:3,3]
            hits = intersecting_triangles(metal,torso) if t>=check_body_from else []
            assert not hits, ('sword intersects bare body',round(t,4),len(hits))
        for side in sides:
            arm = np.concatenate(surfaces[side])
            if blade is not None:
                edge = blade @ world['Weapon Bone'][:3,:3].T + world['Weapon Bone'][:3,3]
                assert not intersecting_triangles(edge,arm),(side,'blade intersects arm',round(t,4))
            hits = intersecting_triangles(arm,torso) if t>=check_body_from else []
            assert not hits, (side,'arm intersects bare body',round(t,4),len(hits))


def check_stance(bank, native, rig):
    base_rig = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(base_rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    start, length, _ = cycle(bank, 'requiemgroundidle')
    assert cycle(bank, 'requiemcarryidle')[:2] == (start, length)
    channels, stock = tracks(bank), tracks(native)
    cues = animation_keys(native)
    assert abs(length-(cues['idle1h: stop']-cues['idle1h: start'])) < .0001
    rest = fk({n: sample(ch,cues['idle: start'])[:2] for n,ch in stock.items()})
    grip = local_matrix(sample(stock['Weapon Bone'], cues['idle1h: start']))
    run,period,_ = cycle(bank,'requiemgroundrunright')
    stride = fk({n:sample(ch,run+.95*period)[:2] for n,ch in channels.items()})
    def knee_angle(hip,knee,ankle):
        return math.degrees(math.acos(np.clip(unit(knee-hip) @ unit(ankle-knee),-1,1)))
    def hip_center(world):
        return (world['Bip01 R Thigh'][:2,3]+world['Bip01 L Thigh'][:2,3])/2
    footprints, wrists = {}, []
    for t in np.linspace(start, start+length, 33):
        pose = {n: sample(ch,t) for n,ch in channels.items()}
        world = fk({n:v[:2] for n,v in pose.items()})
        for side in ('L','R'):
            hip,knee,ankle,toe = (world['Bip01 '+side+' '+n][:3,3] for n in ('Thigh','Calf','Foot','Toe0'))
            facing = unit((toe-ankle)[:2])
            stride_leg = [stride['Bip01 '+side+' '+n][:3,3] for n in ('Thigh','Calf','Foot')]
            assert abs(knee_angle(hip,knee,ankle)-knee_angle(*stride_leg))<3, (rig,side,'stride knee flexion')
            assert np.allclose(ankle[:2]-hip_center(world),stride_leg[2][:2]-hip_center(stride),atol=.1)
            pole = knee-hip-(ankle-hip)*((knee[2]-hip[2])/(ankle[2]-hip[2]))
            for heading in (facing,pole):
                yaw = math.degrees(math.atan2(-heading[0],heading[1]))
                assert abs(yaw-(22 if side=='L' else 0)) < 1, (rig,side,'knee and toe heading',yaw)
            for joint,point in (('Foot',ankle),('Toe0',toe)):
                assert abs(point[2]-rest['Bip01 '+side+' '+joint][2,3]) < .02, (rig,side,'sole height')
            points = np.stack((ankle,toe))
            assert np.allclose(points, footprints.setdefault(side,points), atol=.01), (rig,side,'foot drift')
        lead = footprints['R'][0,1] - footprints['L'][0,1]
        assert 17<lead<20, (rig,'right foot lead')
        hip_axis = world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
        assert abs(math.degrees(math.atan2(hip_axis[1],hip_axis[0])))<15, (rig,'hip heading')
        wrist = world[ARM[-1]]
        wrists.append(wrist[:3,3])
        mount = local_matrix(pose['Weapon Bone'])
        assert np.allclose(mount,grip,atol=.00001)
        blade = (wrist @ mount)[:3,1]
        shoulders = unit((world[ARM[1]][:3,3]-world['Bip01 L UpperArm'][:3,3])[:2])
        assert 32<math.degrees(math.atan2(shoulders[1],shoulders[0]))<41, (rig,'idle shoulder lead')
        assert blade[:2]@shoulders>.25 and .04<blade[2]<.17 and world[ARM[1]][2,3]-wrist[2,3]>30, (rig,'low carry')
    assert np.linalg.norm(wrists[0]-wrists[-1])<.02 and .15<np.ptp(wrists,axis=0).max()<1, (rig,'idle breathing')


def check_standing_turns(fk,channels,keys,rig, idle_group="requiemgroundidle", turn_group="requiemgroundturn{}"):
    sword_only = idle_group == "requiemgroundidle"
    def at(t):
        world = fk({n:sample(ch,t)[:2] for n,ch in channels.items()})
        if sword_only:
            world['Weapon Bone'] = world['Bip01 R Hand']@local_matrix(sample(channels['Weapon Bone'],t))
        return world
    idle = at(keys[idle_group+': start'])
    phases = np.linspace(0.,1.,81)
    poses = {}
    for direction,sign,first in (('right',-1,'R'),('left',1,'L')):
        group = turn_group.format(direction)
        a,b = (keys[group+': loop '+k] for k in ('start','stop'))
        assert abs((b-a)*180-60)<.001
        for key in ('start','loop start','loop stop','stop'):
            marker = a if key.endswith('start') else b
            assert keys[group+': '+key] == marker
            if sword_only:
                assert keys['requiemcarryturn'+direction+': '+key] == marker
        poses[direction] = [at(a+p*(b-a)) for p in phases]
        for w in (poses[direction][0],poses[direction][-1]):
            for n in idle:
                assert np.allclose(w[n],idle[n],atol=.002), (rig,group,n,'guard seam')
        for p,w in zip(phases,poses[direction]):
            assert np.allclose(w['Bip01'],idle['Bip01'],atol=.001), (rig,group,'root')
            angle = math.radians(sign*60*p)
            actor = np.array([[math.cos(angle),-math.sin(angle)],[math.sin(angle),math.cos(angle)]])
            first_half = p<.5
            for side in ('L','R'):
                for joint in ('Foot','Toe0'):
                    n = 'Bip01 '+side+' '+joint
                    if (side==first)!=first_half:
                        # Compare the planted sole in the world's frame while
                        # the actor continues to turn on the native yaw clock.
                        end = math.radians(0 if first_half else sign*60)
                        resting = np.array([[math.cos(end),-math.sin(end)],[math.sin(end),math.cos(end)]])
                        assert np.linalg.norm(actor@w[n][:2,3]-resting@idle[n][:2,3])<.04
                        assert abs(w[n][2,3]-idle[n][2,3])<.02
                    elif p in (.25,.75):
                        assert 4<w[n][2,3]-idle[n][2,3]<5, (rig,group,side,'swing')
            if not sword_only:
                continue
            assert w['Bip01 R Foot'][1,3]>w['Bip01 L Foot'][1,3], (rig,group,'right foot lead')
            blade = w['Weapon Bone'][:3,1]
            across = unit((w[ARM[1]][:3,3]-w['Bip01 L UpperArm'][:3,3])[:2])
            assert blade[:2]@across>.20 and 0.<blade[2]<.24, (rig,group,'low weapon')
    for right,left in zip(poses['right'],reversed(poses['left'])):
        for n in right:
            assert np.allclose(right[n],left[n],atol=.003), (rig,n,'reversal')


def check_mirrored_walk(fk, arm, bank, name, reference):
    opposite = 'right' if name.endswith('left') else 'left'
    a,d,feet = cycle(bank,name)
    b,e,plants = cycle(reference,'requiemgroundshieldwalk'+opposite)
    assert abs(feet['left']-plants['right'])<.00002 and abs(feet['right']-plants['left'])<.00002
    source = tracks(reference)
    flip = np.array((-1,1,1))
    for phase in np.linspace(0,1,65):
        actual = fk({n:sample(ch,a+phase*d)[:2] for n,ch in arm.items()})
        original = fk({n:sample(ch,b+phase*e)[:2] for n,ch in source.items()})
        assert actual['Bip01 R Foot'][1,3]-actual['Bip01 L Foot'][1,3]>19, (name,'right foot lead')
        for side,other in (('L','R'),('R','L')):
            for joint in ('Thigh','Calf','Foot','Toe0'):
                point = actual['Bip01 '+side+' '+joint][:3,3].copy()
                expected = original['Bip01 '+other+' '+joint][:3,3].copy()*flip
                # Origins in the packed banks differ; signed travel and all
                # three components of the ankle and toe paths must match.
                point[:2] -= sample(arm['Bip01'],a)[1][:2]
                expected[:2] -= np.asarray(sample(source['Bip01'],b)[1][:2])*flip[:2]
                tolerance = .65 if joint=='Calf' else .20  # The drawn stance has its own leg lengths.
                assert np.linalg.norm(point-expected)<tolerance,(name,side,joint,phase,point-expected)


def check_sword_strafe(fk, bank, name, native, carrier, rig):
    """Check the two direction-specific fits, planted soles and camera variants."""
    tr = tracks(bank)
    a,d,plants = cycle(bank,name)
    reverse = name.endswith('left')
    alias = name.replace('runstrafe','run') if 'strafe' in name else name.replace('run','runstrafe')
    b,e,_ = cycle(bank,alias)
    keys = animation_keys(bank)
    native_keys = animation_keys(native)
    assert abs((a-keys[name+': start'])-(native_keys[carrier+': loop start']-native_keys[carrier+': start']))<.00002
    expected_plants = {'left':.30,'right':.85} if reverse else {'left':.55,'right':0.}
    assert all(abs(plants[n]-v)<.00002 for n,v in expected_plants.items()), (rig,name,plants)
    sign = -1 if reverse else 1
    def world_at(t):
        return fk({n:sample(ch,t)[:2] for n,ch in tr.items()})
    def feet_at(t):
        w = world_at(t)
        return np.array([[w['Bip01 '+s+' '+j][:3,3] for j in ('Foot','Toe0')] for s in ('L','R')])
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    setting = 'crossoverRunLeftDistance' if reverse else 'crossoverRunRightDistance'
    distance = float(re.search(r'^\s*'+setting+r'\s*=\s*([\d.]+)',config,re.M)[1])
    stride = np.array([sign*distance,0.,0.])
    root = np.array(sample(tr['Bip01'],a)[1])
    for p in np.linspace(0,1,61):
        for n,track in tr.items():
            m = local_matrix(sample(track,a+p*d))
            other_m = local_matrix(sample(track,b+p*e))
            if n=='Bip01':
                assert np.allclose(m[:3,3],root+p*stride,atol=.003), (rig,name,'travel')
            # KF timestamps are absolute float32 values at different bank offsets.
            tolerance = .001 if n=='Bip01' else .00012
            assert np.allclose(m,other_m,atol=tolerance), (rig,name,n,'camera variant')
    def at_phase(phase):
        return feet_at(a+phase%1*d) + math.floor(phase)*stride
    feet = np.array([at_phase(p) for p in np.arange(120)/120])
    diff = feet[:,1,0]-feet[:,0,0]
    assert 13 < diff[:,1].min() and diff[:,1].max()<30 and diff[:,0].min() < -12 and diff[:,0].max()>12
    for i,key in enumerate(('left','right')):
        plant = expected_plants[key]
        locked = at_phase(plant+.02)[i]
        for p in np.linspace(.01,.14,11):
            assert np.max(np.linalg.norm(at_phase(plant+p)[i]-locked,axis=1))<.12,(rig,name,key,'support')
        assert feet[:,i,1,2].min()>=locked[1,2]-.12,(rig,name,key,'toe below floor')
    # Compare both lift curves to the file independently of the IK and cue authoring.
    source = ROOT/'docs/assets/sword_strafe_20261130/source'
    names = json.loads((source/'skeleton.json').read_text())['names']
    with np.load(source/'motion.npz') as motion:
        for side,donor in enumerate(('RightFoot','LeftFoot')):
            frames = np.arange(20)
            phases = ((frames-10)*sign%20)/20
            actual = [at_phase(p)[side,0,2] for p in phases]
            assert np.corrcoef(actual,motion['posed_joints'][frames,names.index(donor),1])[0,1]>.995,(rig,name,donor)
        # Front-view regression: matching foot lifts alone missed the knees
        # running beside a rigid torso. Compare pelvis-relative knee, ankle,
        # and shoulder positions to the mirrored capture in both planes.
        names_game = ('Pelvis','R Calf','L Calf','R Foot','L Foot','R UpperArm','L UpperArm')
        names_fbx = ('Hips','LeftLeg','RightLeg','LeftFoot','RightFoot','LeftArm','RightArm')
        capture = motion['posed_joints'][:20]
        reference = capture[:,[names.index(n) for n in names_fbx]][:,:,[0,2]]
        stamp = world_at(a)
        length = sum(np.linalg.norm(stamp['Bip01 R '+u][:3,3]-stamp['Bip01 R '+v][:3,3])
                     for u,v in (('Thigh','Calf'),('Calf','Foot')))
        donor_length = sum(np.linalg.norm(capture[0,names.index(u)]-capture[0,names.index(v)])
                           for u,v in (('LeftUpLeg','LeftLeg'),('LeftLeg','LeftFoot')))
        reference = (reference-reference[:,:1])*length/donor_length
        angle = math.radians(-15)
        yaw = np.array([[math.cos(angle),math.sin(angle)],[-math.sin(angle),math.cos(angle)]])
        reference[:,5:] = reference[:,5:]@yaw
        poses = [world_at(a+phase*d) for phase in phases]
        actual = np.array([[world['Bip01 '+n][:2,3] for n in names_game] for world in poses])
        actual -= actual[:,:1].copy()
        error = np.sqrt(np.mean((actual-reference)**2,axis=0))
        if reverse:
            assert error[:,0].max()<2.6 and error[[3,5,6],1].max()<2.6,(rig,name,'body over feet',error)
        else:
            left_start,left_length,_ = cycle(bank,'requiemgroundrunleft')
            def measures(world):
                def joint(part):
                    return world['Bip01 '+part][:3,3]
                hips = (joint('R Thigh')+joint('L Thigh'))/2
                shoulders = joint('R UpperArm')-joint('L UpperArm')
                return (joint('R Foot')[0]-hips[0],joint('L Foot')[0]-hips[0],
                        math.degrees(math.atan2(shoulders[1],shoulders[0])),
                        joint('R Hand')[1]-joint('R Thigh')[1])
            phases_right = np.arange(60)/60
            right_pose = np.array([measures(world_at(a+p*d)) for p in phases_right])
            left_pose = np.array([measures(world_at(left_start+(-p%1)*left_length)) for p in phases_right])
            reaching = (phases_right>=.60)&(phases_right<=.85)
            assert right_pose[:,0].max()<.82*left_pose[:,0].max(),(rig,name,'leading foot reach')
            assert right_pose[:,1].max()<.85*left_pose[:,1].max(),(rig,name,'trailing foot reach')
            assert 0<right_pose[0,0]<.60*left_pose[0,0],(rig,name,'hips at right landing')
            assert np.all(right_pose[reaching,2]<left_pose[reaching,2]-15),(rig,name,'shoulder counterturn')
            assert right_pose[9,3]-right_pose[reaching,3].min()>5,(rig,name,'hand by hip then forward')
        left_depth = actual[:,4,1]-reference[:,4,1]
        crossed = actual[:,4,0]>actual[:,3,0]
        assert abs(left_depth[~crossed]).max()<2.6 and -11<left_depth[crossed].min()<-6,(rig,name,'rear footprint')

        def bend_heading(hip,knee,ankle):
            fraction = (knee[:,2]-hip[:,2])/(ankle[:,2]-hip[:,2])
            return (knee-hip-(ankle-hip)*fraction[:,None])[:,:2]

        def check_heading(exported,donor):
            expected = donor@yaw
            cosines = (expected*exported).sum(axis=1)/(np.linalg.norm(expected,axis=1)*np.linalg.norm(exported,axis=1))
            assert cosines.min()>math.cos(math.radians(2)),(rig,name,'forward turn',cosines.min())

        for side,donor,planted in [('L','Right',slice(1,5)),('R','Left',slice(10,14))]:
            def joint(n):
                return np.array([w['Bip01 '+side+' '+n][:3,3] for w in poses])
            h,k,f = (capture[:,names.index(donor+n)][:,[0,2,1]] for n in ('UpLeg','Leg','Foot'))
            bend = bend_heading(h,k,f)
            travel = motion['posed_joints'][-1,names.index('Hips'),0]-capture[0,names.index('Hips'),0]
            bend[:,0] *= (distance/travel)/(length/donor_length)
            check_heading(bend_heading(joint('Thigh'),joint('Calf'),joint('Foot')),bend)
            sole = (joint('Toe0')-joint('Foot'))[planted,:2]
            donor_sole = motion['global_rot_mats'][planted,names.index(donor+'Foot'),:,2][:,[0,2]]
            check_heading(sole,donor_sole)
        idle_head = world_at(keys['requiemgroundidle: start'])['Bip01 Head'][:3,:3]
        for world in poses:
            neck = unit(world['Bip01 Head'][:3,3]-world['Bip01 Neck'][:3,3])
            head_turn = world['Bip01 Head'][:3,:3]@idle_head.T
            assert neck[2]>math.cos(math.radians(20)) and head_turn[2,2]>.999,(rig,name,'head tilt')



def check(meshes, rig):
    folder = ROOT/'Animations'/rig
    shared = ROOT/'Animations/xbase_anim'
    beast = rig == 'xbase_animkna'
    native = bank_for(meshes/('xbase_animkna.kf' if beast else 'xbase_anim.kf'))
    stock, cues = tracks(native), animation_keys(native)
    bank = bank_for(folder/'requiem_ground_carry.kf')
    check_stance(bank, native, rig)
    arm, keys = tracks(bank), animation_keys(bank)
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/
                       (('xbase_animkna' if beast else 'xbase_anim')+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    check_standing_turns(fk,arm,keys,rig)
    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    soles = {'Bip01 '+s+' Foot':sole_points(body,'Bip01 '+s+' Foot','Bip01 '+s+' Toe0') for s in ('L','R')}
    if not beast:
        reference = fk({n:sample(ch,cues['idle: start'])[:2] for n,ch in stock.items()})
        idle = tuple(keys['requiemgroundidle: '+k] for k in ('start','stop'))
        result = check_skin((folder/'requiem_ground_carry.kf').read_bytes(),body,17,idle,reference)
        assert not result['intersections'], (rig,'idle legs',result['intersections'])
        check_arm_clearance(body,arm,np.linspace(*idle,17))
        for direction in ('left','right'):
            group = 'requiemgroundturn'+direction
            interval = tuple(keys[group+': '+k] for k in ('start','stop'))
            result = check_skin((folder/'requiem_ground_carry.kf').read_bytes(),body,61,interval,reference)
            assert not result['intersections'], (rig,group,result['intersections'])
            check_arm_clearance(body,arm,np.linspace(*interval,61))
    neutral_hand = local_matrix(sample(stock[ARM[3]],cues['idle: start']))[:3,:3]
    original_grip = local_matrix(sample(stock['Weapon Bone'], cues['idle1h: start']))
    stock_elbow = local_matrix(sample(stock[ARM[2]],cues['weapontwowide: thrust max attack']))
    fore_axis = unit(sample(stock[ARM[3]],cues['idle: start'])[1])
    upper_axis = unit(stock_elbow[:3,3])
    hinge = unit(np.cross(upper_axis,stock_elbow[:3,:3] @ fore_axis))
    donors = {'walkforward':bank_for(folder/'zz_requiem_walk.kf') if rig=='xbase_anim_female' else native,
              'walkback':native if beast else bank_for(shared/'zz_requiem_walkback.kf'),
              'runforward':native if beast else bank_for(shared/'zz_requiem_kimodo_run.kf'),
              'runback':bank_for(shared/'zz_requiem_directional_run.kf')}
    max_tilt = 0.
    for mode in ('walk','run'):
        cases = [(mode, direction) for direction in DIRECTIONS]
        if mode == 'run':
            cases.extend(('jog', direction) for direction in ('back','backleft','backright'))
        for prefix, direction in cases:
            source = mode+('back' if direction.startswith('back') else 'forward')
            lateral = direction.removeprefix('strafe') in ('left','right')
            if lateral:
                source=mode+direction.removeprefix('strafe')
            donor = donors.get(source,native)
            group = 'requiemjogback' if source=='runback' else source
            carrier = source+'1h'
            name = 'requiemground'+prefix+direction
            _,b,feet = cycle(donor,group) if prefix=='jog' else cycle(native,carrier)
            start,period,sounds = cycle(bank,name)
            assert abs(period-b)<.0001 and keys[name.replace('ground','carry')+': start']==keys[name+': start']
            sword_run = lateral and mode=='run'
            if lateral:
                feet = sounds
            for side, contact in feet.items():
                stamp = keys[name+': '+side+' plant']
                assert abs(stamp-(start+contact*period))<.00001, (rig,name,side,'plant marker')
            if lateral:
                assert set(sounds)=={'left','right'} and all(
                    min(abs(sounds[k]-v),1-abs(sounds[k]-v))<.0001 for k,v in feet.items()), (name,'footstep cues')
                if sword_run:
                    check_sword_strafe(fk,bank,name,native,carrier,rig)
                else:
                    check_mirrored_walk(fk,arm,bank,name,bank_for(folder/'requiem_shield_strafe.kf'))
                entrance = keys[name+': start']
                for bone,track in arm.items():
                    if bone!='Bip01':
                        assert np.allclose(local_matrix(sample(track,entrance)),
                                           local_matrix(sample(track,keys['requiemgroundidle: start'])),atol=.001), (name,bone,'entry')
                toes = ('Bip01 L Toe0','Bip01 R Toe0')
                floor = fk({n:sample(ch,keys['requiemgroundidle: start'])[:2] for n,ch in arm.items()})
                for t in np.linspace(entrance,start,33):
                    world = fk({n:sample(ch,t)[:2] for n,ch in arm.items()})
                    support = min(world[n][2,3]-floor[n][2,3] for n in toes)
                    if mode=='walk':
                        support = min(world[n][2,3]+min(points@world[n][2,:3]) for n,points in soles.items())
                        assert abs(support)<.35,(rig,name,'entrance sole clearance',support)
                    else:
                        assert abs(support)<.15, (rig,name,'entrance support height',support)
                if not beast and direction in ('left','right'):
                    result = check_skin((folder/'requiem_ground_carry.kf').read_bytes(),body,97,
                                        (keys[name+': start'],start+period),reference)
                    assert not result['intersections'], (rig,name,result['intersections'])
                    times = np.linspace(entrance,start,17,endpoint=False)
                    times = np.r_[times,np.linspace(start,start+period,97)]
                    check_arm_clearance(body,arm,times)
            else:
                assert not sounds, (name,'duplicate native footsteps')
            yaw = math.radians(DIRECTIONS[direction] * .25)
            forward = np.array((-math.sin(yaw), math.cos(yaw), 0.))
            upper_angles, wrist_reach, elbow_angles = [], [], []
            left_flexion, blade_axes = [], []
            straight = direction in ('forward','back')
            straight_run = mode=='run' and straight
            shoulder_headings = []
            blade_pitch = []
            times = np.linspace(start,start+period,65)
            if straight_run and prefix!='jog':
                entrance = keys[name+': start']
                native_entry = cues[carrier+': loop start']-cues[carrier+': start']
                assert abs(start-entrance-native_entry)<.0001,(rig,name,'missing run entrance')
                for t in np.linspace(entrance,start,13):
                    world = fk({n:sample(ch,t)[:2] for n,ch in arm.items()})
                    across = world['Bip01 R UpperArm'][:3,3]-world['Bip01 L UpperArm'][:3,3]
                    assert 25<math.degrees(math.atan2(across[1],across[0]))<48,(rig,name,'square shoulders at entry')
            if lateral and mode=='walk':
                standing_root = sample(arm['Bip01'],keys['requiemgroundidle: start'])[0]
                assert all(abs(np.dot(standing_root,sample(arm['Bip01'],t)[0]))>.999 for t in times), (rig,name,'root spins on stop')
            if straight_run and not beast:
                check_arm_clearance(body,arm,times)
            for t in times:
                shoulder=np.eye(4)
                for bone in (*CHAIN[:-1],ARM[0]):
                    shoulder=shoulder@local_matrix(sample(arm[bone],t))
                upper,elbow,hand=[local_matrix(sample(arm[n],t)) for n in ARM[1:]]
                local_fore=elbow[:3,:3]@fore_axis
                assert abs(hinge@local_fore)<.005 and np.cross(hinge,upper_axis)@local_fore>0, (rig,name,'elbow')
                upper_world = shoulder @ upper
                elbow_world = upper_world @ elbow
                wrist = elbow_world @ hand
                if lateral or straight:
                    world = fk({n:sample(ch,t)[:2] for n,ch in arm.items()})
                    across = world['Bip01 R UpperArm'][:3,3]-world['Bip01 L UpperArm'][:3,3]
                    if straight:
                        if straight_run and direction == 'forward':
                            neck = world['Bip01 Head'][:3,3] - world['Bip01 Neck'][:3,3]
                            tilt = math.degrees(math.atan2(neck[0], neck[2]))
                            assert abs(tilt) < (11 if beast else 7), (rig, name, 'neck tilt', tilt)
                            assert abs(across[2]) < 2., (rig, name, 'uneven shoulders')
                        else:
                            assert world[ARM[1]][2,3]-world['Bip01 Neck'][2,3]<-3.1,(rig,name,'raised shoulder')
                        shoulder_headings.append(math.degrees(math.atan2(across[1], across[0])))
                if lateral or straight:
                    forward = unit(np.cross((0.,0.,1.),across))
                    l_shoulder,l_elbow,l_hand = (world['Bip01 L '+j][:3,3] for j in ('UpperArm','Forearm','Hand'))
                    left_flexion.append(math.degrees(math.acos(np.clip(unit(l_elbow-l_shoulder)@unit(l_hand-l_elbow),-1,1))))
                upper_vector = elbow_world[:3,3] - upper_world[:3,3]
                upper_angles.append(math.degrees(math.atan2(forward @ upper_vector, -upper_vector[2])))
                wrist_reach.append(forward @ (wrist[:3,3] - upper_world[:3,3]))
                elbow_angles.append(math.degrees(math.acos(np.clip(upper_axis @ local_fore, -1., 1.))))
                knuckle = unit(np.mean([sample(arm['Bip01 R Finger'+i],t)[1] for i in ('1','2')],axis=0))
                assert fore_axis @ hand[:3,:3] @ knuckle > math.cos(math.radians(1)), (rig,name,'folded wrist')
                delta = matrix_quaternion((hand[:3,:3] @ neutral_hand.T).ravel())
                roll = 2*math.atan2(abs(delta[1:] @ fore_axis), abs(delta[0]))
                assert math.degrees(roll) < 1, (rig,name,'twisted wrist')
                mount=local_matrix(sample(arm['Weapon Bone'],t))
                assert np.allclose(mount,original_grip,atol=1e-5), (rig,name,'grip moved')
                shaft=(wrist@mount)[:3,1]
                pitch=math.degrees(math.asin(np.clip(shaft[2],-1.,1.)))
                tilt=abs(pitch)
                max_tilt=max(max_tilt,tilt)
                if sword_run:
                    blade_axes.append(unit(shaft))
                if straight_run: blade_pitch.append(pitch)
                # With a softer elbow, the hanging wrist sits slightly higher at reversal.
                drop = upper_world[2,3]-wrist[2,3]
                assert -16<pitch<29 and drop>26.5,(rig,name,'raised arm or weapon',pitch,drop)
                # The wrist is free of any target-facing correction as the
                # shoulder swings. The native closed grip travels with it.
                base_hand=local_matrix(sample(arm[ARM[-1]],start))
                assert np.allclose(hand,base_hand,atol=.0002),(rig,name,'steering wrist')
            # A moving torso can disguise a hand pinned to the hip. Measure the
            # upper arm and hand relative to their own shoulder over the entire loop.
            if straight:
                assert 30 < np.mean(shoulder_headings) < 44 and min(shoulder_headings)>20, (rig,name,'shoulder lead')
            if straight_run:
                assert np.ptp(shoulder_headings) > 10, (rig,name,'frozen chest')
                assert 14 < np.ptp(blade_pitch) < 35, (rig,name,'planar weapon swing')
            assert 8 < np.ptp(upper_angles) < 48, (rig,name,'fixed shoulder')
            assert 5 < np.ptp(wrist_reach) < 26, (rig,name,'fixed grip')
            assert 17 < np.mean(elbow_angles) < 36 and 2 < np.ptp(elbow_angles) < 14, (rig,name,'rigid elbow')
            assert abs(wrist_reach[-1]-wrist_reach[0]) < .02, (rig,name,'open carry loop')
            # Compare the same foot contacts on the actual source, independently of
            # the builder's time remapping. Head/twist and the grip may differ.
            if sword_run:
                axes = np.asarray(blade_axes)
                assert np.ptp(left_flexion)>25 and (axes@axes.T).min()<math.cos(math.radians(20)),(rig,name,'static running arm or blade')
                runner = donors['runforward']
                run_start,run_length,run_plants = cycle(runner,'runforward')
                run_tracks = tracks(runner)
                for phase,side in ((0.,'right'),(.55,'left')):
                    clock = (-phase if direction.endswith('left') else phase)%1
                    for joint in ('UpperArm','Forearm','Hand'):
                        bone = 'Bip01 L '+joint
                        q = unit(sample(arm[bone],start+clock*period)[0])
                        donor_q = unit(sample(run_tracks[bone],run_start+run_plants[side]*run_length)[0])
                        assert abs(q@donor_q)>math.cos(math.radians(3)/2),(rig,name,'free arm timing',side,bone)
                continue
            original=tracks(donor)
            base,length,contacts=cycle(donor,group)
            for foot, phase in feet.items():
                donor_joints = ['Bip01 L UpperArm','Bip01 L Hand']
                if not lateral:
                    donor_joints.extend(('Bip01 L Thigh','Bip01 R Calf'))
                for bone in donor_joints:
                    q=unit(sample(arm[bone],start+phase*period)[0])
                    q0=unit(sample(original[bone],base+contacts[foot]*length)[0])
                    if lateral:
                        runner = donors['runforward']
                        rs,rd,plants = cycle(runner,'runforward')
                        target = unit(sample(tracks(runner)[bone],rs+plants[foot]*rd)[0])
                        rest = unit(sample(stock[bone],cues['idle: start'])[0])
                        walk_arm = interpolate(rest,q0,.25,quaternion=True)
                        expected = interpolate(walk_arm,target,.65,quaternion=True)
                        assert abs(q@expected)>math.cos(math.radians(3)/2),(rig,name,foot,'free arm timing')
                        continue
                    if bone=='Bip01 L UpperArm' and mode=='walk' and direction.startswith('back'):
                        assert abs(q@q0)>math.cos(math.radians(7)/2),(rig,name,'free arm clearance')
                        continue
                    assert abs(q@q0)>math.cos(math.radians(4)/2), (rig,name,foot,bone)
    print(f'PASS {rig}: planted stance, foot contacts, shoulder swing, wrist travel, grip and elbow. Maximum gait blade tilt {max_tilt:.1f} degrees.')


def check_draw(meshes, rig, sword=None):
    folder = ROOT/'Animations'/rig
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    native = bank_for(meshes/(stock+'.kf'))
    idle = bank_for(folder/'requiem_ground_carry.kf')
    group = 'requiemsworddraw'
    draw = bank_for(folder/'requiem_sword_draw.kf')
    channels, keys = tracks(draw), animation_keys(draw)
    cues = animation_keys(native)
    start, attach, end = [cues['weapononehand: equip '+k] for k in ('start','attach','stop')]
    duration = end-start
    assert keys=={group+': start':0.,group+': stop':duration}
    assert set(channels)==set(tracks(idle)) | set(SHEATH_BONES)
    for t,bank,marker in ((0.,native,'weapononehand: equip start'),(duration,idle,'requiemgroundidle: start')):
        target = tracks(bank)
        target_time = animation_keys(bank)[marker]
        for n,c in channels.items():
            reference = ONE_HAND_SHEATH if n in SHEATH_BONES else local_matrix(sample(target[n],target_time))
            assert np.allclose(local_matrix(sample(c,t)),reference,atol=1e-5),(rig,t,n)

    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    fk = rig_fk(body['bones'])
    def world(t):
        pose = {n:sample(c,t) for n,c in channels.items()}
        w = fk({n:v[:2] for n,v in pose.items()})
        w['Weapon Bone'] = w[ARM[-1]] @ local_matrix(pose['Weapon Bone'])
        w['sheath'] = w['Bip01 Pelvis'] @ local_matrix(pose[SHEATH_BONES[0]])
        return w

    # The native detach must happen when both meshes occupy the same socket.
    unequip,seated,finish = [cues['weapononehand: unequip '+k] for k in ('start','detach','stop')]
    for file,name in [('requiem_sword_sheath','requiemswordsheath'),('requiem_crouch_sheath','rqcrouchsheath')]:
        bank = bank_for(folder/(file+'.kf'))
        marks,returns = animation_keys(bank),tracks(bank)
        assert np.allclose([marks[name+': '+k] for k in ('start','seated','stop')],
                           [0,seated-unequip,finish-unequip],atol=1.e-5)
        for elapsed in np.unique(np.r_[np.linspace(0,finish-unequip,65),seated-unequip]):
            returning = {n:sample(c,elapsed) for n,c in returns.items()}
            if file=='requiem_sword_sheath':
                draw_time = np.interp(elapsed,[0,seated-unequip,finish-unequip],[duration,attach-start,0])
                for n,ch in channels.items():
                    assert np.allclose(local_matrix(returning[n]),local_matrix(sample(ch,draw_time)),atol=.0002),(rig,n,elapsed)
            if elapsed==seated-unequip:
                w=fk({n:v[:2] for n,v in returning.items()})
                held=w[ARM[-1]] @ local_matrix(returning['Weapon Bone'])
                mounted=w['Bip01 Pelvis'] @ local_matrix(returning[SHEATH_BONES[0]])
                assert np.allclose(held,mounted,atol=.045),(rig,name,'detach jumps at the hip',held-mounted)

    first, last = world(0), world(duration)
    shoulder_at_rest = first[ARM[1]][2,3]-first['Bip01 Neck'][2,3]
    # Sample the packed KF more densely than its 120 Hz authored keys.
    grab = attach-start
    mount_keys = [row[0] for row in channels[SHEATH_BONES[0]][1][1]]
    times = np.unique(np.r_[np.linspace(0,duration,169),mount_keys,grab])
    frames, side_travel, heights = [], [], []
    def angle(rotation):
        return np.degrees(np.arccos(np.clip((np.trace(rotation)-1.)/2.,-1.,1.)))

    previous_wrist = None
    equipped = local_matrix(sample(channels['Weapon Bone'],duration))
    finger_tracks = {n:c for n,c in channels.items() if n.startswith('Bip01 R Finger')}
    tip = float(np.max(sword[:,:,1])) if sword is not None else 59.86
    # Upper rim of the visible steel casing, in socket coordinates.
    sheath_mouth = 9.17
    cleared = False
    pull_angles = []
    belt = ONE_HAND_SHEATH[:3,3]+ONE_HAND_SHEATH[:3,:3]@BELT_LOOP
    bind = fk({})
    neutral = bind[ARM[-2]][:3,:3].T @ bind[ARM[-1]][:3,:3]
    for t in times:
        w = world(t)
        sheath = np.linalg.inv(w['Bip01 Pelvis'])@w['sheath']
        assert np.linalg.norm(sheath[:3,3]+sheath[:3,:3]@BELT_LOOP-belt)<.03,(rig,t,'sheath leaves belt')
        spine = w['Bip01 Neck'][:3,3]-w['Bip01 Spine'][:3,3]
        assert unit(spine)[2]>math.cos(math.radians(13)),(rig,t,'excessive torso lean')
        assert np.allclose(first['Bip01'][:2,3],w['Bip01'][:2,3],atol=.001)
        foot,ref = ('Bip01 L Foot',first) if t<grab else ('Bip01 R Foot',last)
        assert np.allclose(w[foot],ref[foot],atol=.035),(rig,t,foot)
        for side in ('R','L'):
            hip,knee,ankle,toe = [w['Bip01 '+side+' '+part][:3,3] for part in ('Thigh','Calf','Foot','Toe0')]
            bend = knee-hip-(ankle-hip)*((knee[2]-hip[2])/(ankle[2]-hip[2]))
            assert bend[:2]@unit((toe-ankle)[:2])>=-.02,(rig,t,side,'reversed knee')
        upper,fore,hand = [w[n] for n in ARM[1:]]
        shoulder_height = upper[2,3]-w['Bip01 Neck'][2,3]
        assert -4.<shoulder_height-shoulder_at_rest<1.6,(rig,t,'shoulder rises or sinks')
        if abs(t-grab)<1e-6:
            upper_axis = unit(fore[:3,3]-upper[:3,3])
            fore_axis = unit(hand[:3,3]-fore[:3,3])
            assert -upper_axis[2]>math.cos(math.radians(24)),(rig,t,'upper arm flares at the hilt')
            assert abs(fore_axis[2])<math.sin(math.radians(15)),(rig,t,'forearm slopes at the hilt')
        local = fore[:3,:3].T @ hand[:3,:3]
        assert angle(neutral.T@local)<56,(rig,t,'wrist flexion')
        if previous_wrist is not None:
            assert angle(previous_wrist.T@local)<8,(rig,t,'wrist step')
        previous_wrist = local
        palm = w['Bip01 R Finger1'][:3,3]-hand[:3,3]
        assert unit(palm)@unit(hand[:3,3]-fore[:3,3])>math.cos(math.radians(53)),(rig,t,'folded palm')
        knuckles = (w['Bip01 R Finger1'][:3,3]+w['Bip01 R Finger2'][:3,3])/2.
        extension = unit(knuckles-hand[:3,3])@unit(hand[:3,3]-fore[:3,3])
        bend_limit = 20 if t>=grab else 35
        assert extension>math.cos(math.radians(bend_limit)),(rig,t,'wrist breaks forearm line')
        if grab-.04<=t<=grab+.018:
            index, middle = (w['Bip01 R Finger'+i][:3,3] for i in ('1','2'))
            palm_normal = unit(np.cross(index-middle,knuckles-hand[:3,3]))
            toward_waist = unit((w['Bip01 Pelvis'][:3,3]-hand[:3,3])[:2])
            assert palm_normal[:2]@toward_waist>.5,(rig,t,'palm faces away from belt')
        if grab-.008<=t<=grab+.010:
            socket = w['Weapon Bone']
            for digit in ('1','2'):
                joint = 'Bip01 R Finger'+digit
                pad = w[joint+'1'][:3,3]
                distance = np.linalg.norm(np.cross(pad-socket[:3,3],socket[:3,1]))
                assert distance<3.1,(rig,t,joint,'loose grip')
                assert abs((pad-w[joint][:3,3])@socket[:3,1])<1.6,(rig,t,joint,'finger along hilt')
        # The elbow leads out and up while the knuckles stay below the shoulder.
        assert hand[2,3]<upper[2,3]-1 and fore[2,3]<upper[2,3]+10,(rig,t,'raised arm')
        if t>=grab:
            side_travel.append(hand[0,3])
            heights.append(hand[2,3])
        relative = np.linalg.inv(w['sheath']) @ w['Weapon Bone']
        if abs(t-grab)<1e-6:
            assert np.allclose(relative,np.eye(4),atol=.002),(rig,'attachment jump',relative)
        if t>=grab:
            assert np.allclose(local_matrix(sample(channels['Weapon Bone'],t)),equipped,atol=1e-5),(rig,t,'hilt slides in fist')
            for n,c in finger_tracks.items():
                assert np.allclose(local_matrix(sample(c,t)),local_matrix(sample(c,duration)),atol=1e-5),(rig,t,n,'regrip')
        if t>=grab and not cleared:
            assert np.linalg.norm(relative[[0,2],3])<.7 and angle(relative[:3,:3])<1.6,(rig,t,'missed sheath')
            pull_angles.append(np.degrees(np.arccos(np.clip(extension,-1.,1.))))
            cleared = sheath_mouth-relative[1,3]>=tip
            if cleared:
                delta = fore[:3,3]-upper[:3,3]
                assert delta[0]>8 and delta[2]>1,(rig,t,'elbow fails to lead the draw')
        if t<grab:
            w['Weapon Bone'] = w['sheath']
        frames.append((t,w))
    assert cleared,(rig,'blade tip never clears sheath')
    assert sum(abs(np.diff(pull_angles)))<abs(pull_angles[-1]-pull_angles[0])+6.,(rig,'reversing wrist during extraction')
    assert max(side_travel)-side_travel[0]>2*(max(heights)-heights[0]),(rig,'upward draw')
    if body.get('meshes'):
        # The steel grip and guard may touch the grasping fingers. Test the
        # cutting surface separately against both hands, wrists and forearms.
        blade = sword[sword[:,:,1].min(axis=1)>4.] if sword is not None else None
        check_posed_arm_clearance(body,frames,sword=sword,blade=blade,check_body_from=grab)
    from build_bed_animation import cycle_periods
    belt = bank_for(folder/'requiem_sword_draw_stride.kf')
    belt_keys, belt_tracks = animation_keys(belt),tracks(belt)
    repeated = cycle_periods(belt)
    period = belt_keys['rqdrawbelt0: stop']
    gait_tracks=tracks(idle)
    for n in belt_tracks.keys()-set(SHEATH_BONES):
        assert repeated[n]==period and belt_tracks[n]==gait_tracks[n],(rig,n,'gait clock or pose changed')
    assert set(belt_keys)=={f'rqdrawbelt{i}: {k}' for i in range(101) for k in ('start','stop')}
    for i in range(101):
        a,b = (belt_keys[f'rqdrawbelt{i}: '+k] for k in ('start','stop'))
        assert a==i*period and b-a==period
        for n in SHEATH_BONES:
            expected = local_matrix(sample(channels[n],duration*i/100))
            for t in (a+.01,b-.02):
                assert np.allclose(local_matrix(sample(belt_tracks[n],t)),expected,atol=1e-4),(rig,i,n)
    seated_pose = {n:sample(c,seated-unequip) for n,c in tracks(bank_for(folder/'requiem_crouch_sheath.kf')).items()}
    crouch = bank_for(folder/'requiem_crouch_sheath_stride.kf')
    crouch_legs = tracks(crouch)
    offsets = animation_keys(crouch)
    for file,group_name,offset in [('zz_requiem_crouch_walk','requiemcrouchrunleft',0.),
                                   ('requiemcrouchforwarddress','requiemcrouchforwarddress',offsets['rqcrouchbeltdress: start'])]:
        gait = bank_for(ROOT/'Animations/xbase_anim'/(file+'.kf'))
        times,gait_ch = animation_keys(gait),tracks(gait)
        for t in np.linspace(times[group_name+': start'],times[group_name+': stop'],61):
            gait_world = fk({n:sample(c,t)[:2] for n,c in gait_ch.items()})
            legs = {n:sample(c,t+offset)[:2] for n,c in crouch_legs.items() if n not in SHEATH_BONES}
            feet_world = fk(legs)
            for n in ('Bip01 L Foot','Bip01 R Foot'):
                assert np.linalg.norm(gait_world[n][:3,3]-feet_world[n][:3,3])<.10,(rig,group_name,'foot moved',n,t)
                assert np.allclose(gait_world[n][:3,:3],feet_world[n][:3,:3],atol=.003),(rig,group_name,'foot rotated',n,t)
            w = fk({**{n:v[:2] for n,v in seated_pose.items()},**legs})
            held = w[ARM[-1]] @ local_matrix(seated_pose['Weapon Bone'])
            belt = w['Bip01 Pelvis'] @ local_matrix(seated_pose[SHEATH_BONES[0]])
            assert np.allclose(held,belt,atol=.045),(rig,group_name,'moving detach',t)
    print(f'PASS {rig} {group}: inward palm, sheath transfer, blade clearance, wrist, both knees, idle handoff and standing/crouched sheath transfer')


def check_crouch_stow_stride(rig):
    folder = ROOT/'Animations'/rig
    gait_bank = bank_for(ROOT/'Animations/xbase_anim/zz_requiem_crouch_walk.kf')
    gait_times,gait_root = animation_keys(gait_bank),tracks(gait_bank)['Bip01']
    bank = bank_for(folder/'requiem_crouch_sheath_stride.kf')
    belt_times,root = animation_keys(bank),tracks(bank)['Bip01']
    # Root displacement is read at absolute KF time even when the visible
    # limbs repeat. Check every belt slice on both the X and Y travel axes.
    t,xyz,_ = zip(*root[1][1])
    xyz = np.asarray(xyz)
    slices = np.array([belt_times[f'rqcrouchbelt{i}: start'] for i in range(101)])
    for speed in ('','run'):
        for carrier in ('right','rightforward','rightback','left','leftforward','leftback'):
            group = 'requiemcrouch'+speed+carrier
            a,b = [gait_times[group+': loop '+k] for k in ('start','stop')]
            samples = np.linspace(a+.001,b-.001,13)
            expected = [sample(gait_root,u)[1] for u in samples]
            stamps = slices[:,None]+samples
            for axis,values in enumerate(np.array(expected).T):
                got = np.interp(stamps,t,xyz[:,axis])
                assert np.max(abs(got-values))<.06,(rig,group,axis,'missing absolute travel')
            # At the opening the body still faces forward. At seating and
            # through the handoff the legs counter the native carrier's yaw.
            side = 'right' if carrier.startswith('right') else 'left'
            first = sample(gait_root,gait_times['requiemcrouch'+speed+side+': loop start'])[0]
            full = sample(gait_root,samples[4])[0]
            for i,angle in [(100,first),(50,full),(0,full)]:
                got = sample(root,slices[i]+samples[4])[0]
                assert abs(unit(got)@unit(angle))>.99999,(rig,group,i,'wrong heading')
    sheath = bank_for(folder/'requiem_crouch_sheath.kf')
    keys,ch = animation_keys(sheath),tracks(sheath)
    plain = 'rqcrouchsheath'
    for suffix,sign in [('right',-1),('left',1)]:
        group = plain+suffix
        for marker in ('start','seated','stop'):
            u,v = keys[plain+': '+marker],keys[group+': '+marker]
            assert abs((v-keys[group+': start'])-(u-keys[plain+': start']))<1e-5
            parent = np.eye(4)
            for n in CHAIN:
                reference = local_matrix(sample(ch[n],u))
                turned = local_matrix(sample(ch[n],v))
                if n in ('Bip01 Spine1','Bip01 Head'):
                    delta = parent[:3,:3] @ turned[:3,:3] @ reference[:3,:3].T @ parent[:3,:3].T
                    yaw = np.degrees(np.arctan2(delta[1,0],delta[0,0]))
                    assert abs(yaw-(0 if marker=='start' else sign*45))<.02,(rig,group,n,yaw)
                parent = parent @ reference
    print(f'PASS {rig}: lateral stow travel in all 101 belt slices, foot heading, torso and head at seating')


def check_crouch_draw(meshes, rig):
    from one_handed_draw import crouch_idle, lower_body_bone

    folder = ROOT/'Animations'/rig
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    cues = animation_keys(bank_for(meshes/(stock+'.kf')))
    attach = cues['weapononehand: equip attach']-cues['weapononehand: equip start']
    duration = cues['weapononehand: equip stop']-cues['weapononehand: equip start']
    draw = bank_for(folder/'requiem_crouch_draw.kf')
    channels,keys = tracks(draw),animation_keys(draw)
    relaxed = crouch_idle('')
    fk = rig_fk(json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones'])
    for group,grip in [('rqcrouchdraw','sword'),('rqcrouchdrawarmed','armed')]:
        start,contact,end = [keys[group+': '+k] for k in ('start','attach','stop')]
        assert np.allclose([contact-start,end-start],[attach,duration],atol=1.e-5),(rig,group)
        for t,target in [(start,relaxed),(end,crouch_idle(grip))]:
            for n in target.keys() & channels.keys():
                assert np.allclose(local_matrix(sample(channels[n],t)),local_matrix(target[n]),atol=.0002),(rig,group,t,n)
        for t in np.linspace(start,end,65):
            for n in relaxed.keys() & channels.keys():
                if lower_body_bone(n):
                    assert np.allclose(local_matrix(sample(channels[n],t)),local_matrix(relaxed[n]),atol=.0002),(rig,t,n)
        pose = {n:sample(c,contact) for n,c in channels.items()}
        world = fk({n:v[:2] for n,v in pose.items()})
        held = world[ARM[-1]] @ local_matrix(pose['Weapon Bone'])
        mounted = world['Bip01 Pelvis'] @ local_matrix(pose[SHEATH_BONES[0]])
        assert np.allclose(held,mounted,atol=.002),(rig,group,'hilt jumps at attach')
    print(f'PASS {rig}: both crouch draw handoffs, knee pose and native attachment')


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--draw',action='store_true')
    parser.add_argument('--sword',type=Path,help='check a weapon mesh through the exposed draw')
    args=parser.parse_args()
    sword=None
    if args.sword:
        from test_shield_strafe import weapon_surface
        sword=weapon_surface(args.sword)
    for rig in ('xbase_anim','xbase_anim_female','xbase_animkna'):
        if args.draw:
            check_draw(args.meshes,rig,sword)
            check_crouch_draw(args.meshes,rig)
            check_crouch_stow_stride(rig)
        else:
            check(args.meshes,rig)
