"""Check the attachment and playable bow KF groups against retail input."""
import argparse
import json
import struct
from pathlib import Path

import numpy as np

from build_bow_animation import Clip, SOCKET, DIRECTIONS, EQUIP_SAMPLES, QUIVER, TO_NATIVE, retail_arrow_curve, finger_pads
from build_casting_animation import RIGS
from build_ground_carry import BODIES, CHAIN, ROOT, bank_for, cycle
from build_offhand_throw_animation import node_transform_offset
from bake_furniture_contacts import rig_fk
from test_ground_carry import check_standing_turns
from build_surface_swim import animation_keys, local_matrix, sample, tracks

REFLECT_X = np.diag([-1., 1., 1., 1.])
SNEAK_TRAVEL = {prefix + direction + 'bow: start'
                for prefix in ('sneak','requiemcrouch','requiemcrouchrun') for direction in DIRECTIONS}
SNEAK_TRAVEL.add('requiemcrouchforwarddressbow: start')


def arm(channels, time, side, joint='Hand'):
    matrix = np.eye(4)
    limb = [f'Bip01 {side} {part}' for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
    for name in (*CHAIN[:-1], *limb):
        matrix = matrix @ local_matrix(sample(channels[name], time))
        if name==f'Bip01 {side} {joint}':
            break
    return matrix


def check_shot(folder, native, baked):
    stock, output = tracks(native), tracks(baked)
    keys, own = animation_keys(native), animation_keys(baked)
    assert 'Weapon Bone' not in output and SOCKET in output
    socket = (folder / 'requiem_bow_socket.nif').read_bytes()
    if folder.name == 'xbase_anim.1st':
        female_view_socket = folder.parent/'base_anim_female.1st'/'requiem_bow_socket.nif'
        assert female_view_socket.read_bytes() == socket, 'female view missing its left-hand attachment'
    offset = node_transform_offset(socket, SOCKET)
    assert struct.unpack_from('<i', socket, offset - 10)[0] == 3
    assert b'Bip01 L Hand' in socket and socket.count(b'BONE') == 1
    default = struct.unpack_from('<13f', socket, offset)
    socket_matrix = np.eye(4)
    socket_matrix[:3, :3] = np.reshape(default[3:12], (3, 3))
    socket_matrix[:3, 3] = default[:3]
    assert np.allclose(socket_matrix, local_matrix(sample(output[SOCKET], own['idlebow: start'])), atol=.0002)

    stock_labels = {label for label in keys if label.startswith('bowandarrow:')}
    own_labels = {label for label in own if label.startswith('bowandarrow:')}
    assert stock_labels == own_labels
    origin = keys['bowandarrow: equip start']
    retimed = {'bowandarrow: unequip detach','bowandarrow: unequip stop'}
    for label in (stock_labels - retimed) | {'sound: bowpull','sound: bowshoot'}:
        assert abs(keys[label] - origin - own[label]) < .0001, (folder.name, label)

    stow, detach, stop = [own['bowandarrow: unequip '+key] for key in ('start','detach','stop')]
    assert abs(stop-stow-.9)<.0001 and abs(detach-stow-19/30)<.0001, folder.name
    # Follow the same grip up to the handoff. Compare closure at the three
    # distinct poses so a longer clip consisting of a static hold fails.
    for label,stamp in [('equip stop',stow),('equip attach',detach)]:
        for n,ch in output.items():
            assert np.allclose(local_matrix(sample(ch,own['bowandarrow: '+label])),
                               local_matrix(sample(ch,stamp)),atol=.0005), (folder.name,n,label)
    for side in ('L','R'):
        expected = arm(stock,keys['idle: start'],side)
        assert np.allclose(arm(output,stop,side),expected,atol=.003), (folder.name,side,'empty hand')
    for t in np.linspace(stow,detach,17):
        source = np.interp(t,[stow,detach],[own['bowandarrow: equip stop'],own['bowandarrow: equip attach']])
        assert np.linalg.norm(arm(output,t,'L')[:3,3]-arm(output,source,'L')[:3,3])<1., (folder.name,t)

    # From nocking to release, the relative transform of string wrist and
    # attached mesh must match retail. The new stance can move both together.
    for elapsed in np.linspace(own['bowandarrow: shoot min attack'], own['bowandarrow: shoot release'], 41):
        before = elapsed + origin
        bow = arm(output, elapsed, 'L') @ local_matrix(sample(output[SOCKET], elapsed)) @ REFLECT_X
        original = arm(stock, before, 'R') @ local_matrix(sample(stock['Weapon Bone'], before))
        mirrored_string = np.linalg.inv(REFLECT_X @ original) @ REFLECT_X @ arm(stock, before, 'L') @ REFLECT_X
        fitted = np.linalg.inv(bow) @ arm(output, elapsed, 'R')
        assert np.allclose(fitted[:3, 3], mirrored_string[:3, 3], atol=.17), (folder.name, elapsed)
        assert np.allclose(bow[:3, :3], (REFLECT_X @ original)[:3, :3], atol=.009), (folder.name, elapsed)

    idle = own['idlebow: start']
    for label in ('equip stop','shoot start','shoot follow stop','unequip start'):
        for name, channel in output.items():
            rest = local_matrix(sample(channel, idle))
            boundary = local_matrix(sample(channel, own['bowandarrow: '+label]))
            assert np.allclose(rest, boundary, atol=.0005), (folder.name, label, name)
    shot = np.linspace(own['bowandarrow: shoot start'], own['bowandarrow: shoot follow stop'], 117)
    for name, channel in output.items():
        if name.endswith(('UpperArm','Forearm','Hand')):
            q = np.array([sample(channel,t)[0] for t in shot])
            angles = np.degrees(2*np.arccos(np.clip(abs(np.sum(q[1:]*q[:-1],axis=1)), 0, 1)))
            assert max(angles)<35, (folder.name, name, 'discontinuous arm', max(angles))
        if not folder.name.endswith('.1st') and ('Thigh' in name or 'Calf' in name or 'Foot' in name
                                                 or name in CHAIN[:3]):
            assert all(np.allclose(local_matrix(sample(channel,t)),local_matrix(sample(channel,idle)),atol=.0005)
                       for t in shot), (name,'moved planted stance')
    if folder.name.endswith('.1st'):
        hand = arm(output, idle, 'L')[:3, 3]
        assert hand[1]>23 and hand[2]>100, (folder.name,'view grip',hand)


def check_equip_and_quiver(folder, baked, arrow_curve):
    if folder.name.endswith('.1st'):
        return
    c, keys = tracks(baked), animation_keys(baked)
    skeleton = json.loads((EQUIP_SAMPLES/'skeleton.json').read_text())
    names = skeleton['names']
    with np.load(EQUIP_SAMPLES/'motion.npz') as motion:
        source = motion['posed_joints'] @ TO_NATIVE.T
    attach, stop = [keys['bowandarrow: equip '+key] for key in ('attach','stop')]
    for i, frame in enumerate(source):
        t = np.interp(i, [0,8,len(source)-1], [0,attach,stop])
        for side, label in [('L','Left'),('R','Right')]:
            if side == 'L' and 0 < i < 16:
                continue  # These frames fit the grip to the bow worn on the back.
            path = [*CHAIN[:-1], *(f'Bip01 {side} {j}' for j in ('Clavicle','UpperArm','Forearm','Hand'))]
            world = np.eye(4)
            points = []
            for n in path:
                world = world @ local_matrix(sample(c[n],t))
                points.append(world[:3,3])
            capture = frame[[names.index(label+j) for j in ('Arm','ForeArm','Hand')]]
            for a,b in zip(np.diff(points[-3:],axis=0),np.diff(capture,axis=0)):
                assert a@b/(np.linalg.norm(a)*np.linalg.norm(b)) > .995, (folder.name,i,side)

    socket = (folder/'requiem_bow_holster.nif').read_bytes()
    offset = node_transform_offset(socket,QUIVER)
    v = struct.unpack_from('<13f',socket,offset)
    rest = local_matrix(sample(c[QUIVER],0))
    assert np.allclose(v[:3],rest[:3,3]) and np.allclose(np.reshape(v[3:12],(3,3)),rest[:3,:3],atol=2e-6)
    assert b'Bip01 Spine2' in socket and socket.count(b'BONE') == 1
    assert rest[0,1] > .8 and rest[2,1] < -.25 and rest[1,3] < 0  # up, right, behind
    chest = np.linalg.multi_dot([local_matrix(sample(c[n],attach)) for n in CHAIN[:5]])
    grip = arm(c,attach,'L') @ local_matrix(sample(c[SOCKET],attach))
    assert np.linalg.norm(grip[:3,3]-(chest@rest@[3.,1.,-1.,1.])[:3])<1., (folder.name,'missed bow')
    pickup = keys['bowandarrow: shoot attach']
    chest = np.linalg.multi_dot([local_matrix(sample(c[n],pickup)) for n in CHAIN[:5]])
    mount = chest @ rest
    for t in np.linspace(pickup,keys['bowandarrow: shoot min attack']-.12,160):
        bow = arm(c,t,'L') @ local_matrix(sample(c[SOCKET],t)) @ REFLECT_X
        feather, shaft = arrow_curve(t)
        position = (bow @ [*feather,1.])[:3]
        digits = {n:sample(c[n],t) for n in ('Bip01 R Finger0','Bip01 R Finger01','Bip01 R Finger1','Bip01 R Finger11')}
        finger = (arm(c,t,'R') @ finger_pads(digits))[:3]
        assert np.linalg.norm(finger-position)<1., (folder.name,t,'hand missed moving arrow')
        if t == pickup:
            assert np.linalg.norm(position-(mount@[-6.5,28.,0.,1.])[:3])<1., (folder.name,'pickup')
            assert (bow[:3,:3]@shaft) @ mount[:3,1] > .99, (folder.name,'arrow crossed quiver lip')


def check_crouched_strides(bow):
    shared = ROOT/'Animations/xbase_anim'
    ordinary = bank_for(shared/'zz_requiem_crouch_walk.kf')
    dress = bank_for(shared/'requiemcrouchforwarddress.kf')
    for gait in (*DIRECTIONS,*('run'+d for d in DIRECTIONS),'forwarddress'):
        group = 'requiemcrouch'+gait
        source = Clip(dress if gait=='forwarddress' else ordinary,group)
        result = Clip(bow,group+'bow')
        def cues(clip):
            return [(t-clip.start,label.replace(clip.group+':','gait:',1)) for t,label in clip.labels]
        expected, actual = cues(source), cues(result)
        assert [k for _,k in expected]==[k for _,k in actual], (group,'markers')
        assert np.allclose([t for t,_ in expected],[t for t,_ in actual],atol=.00002), (group,'timing')

        for t in np.linspace(0,source.end-source.start,41):
            original, fitted = source.pose(t), result.pose(t)
            # Spine is the lower/upper-body split during a moving shot.
            # Compare its direct children in the original parent frame.
            for n in source.channels:
                if n.startswith('Bip01 L Finger') or n in ('Weapon Bone','Bip01 Spine'):
                    continue
                a,b = local_matrix(original[n]),local_matrix(fitted[n])
                if n in ('Bip01 Spine1','Bip01 L Thigh','Bip01 R Thigh','Bip01 Tail'):
                    a = local_matrix(original['Bip01 Spine']) @ a
                    b = local_matrix(fitted['Bip01 Spine']) @ b
                assert np.allclose(a[:3,:3],b[:3,:3],atol=.008), (group,n,t,'unarmed rotation')
                assert np.linalg.norm(a[:3,3]-b[:3,3])<.08, (group,n,t,'unarmed joint position')


def check_gaits(folder, baked):
    output, keys = tracks(baked), animation_keys(baked)
    for name in ('idle','turnleft','turnright','jump',
                 *(mode+d for mode in ('walk','run','sneak') for d in DIRECTIONS)):
        assert keys[name+'bow: start'] < keys[name+'bow: stop']
    def carry_frame(time):
        chest = np.linalg.multi_dot([local_matrix(sample(output[n],time)) for n in CHAIN[:5]])
        wrist = arm(output,time,'L')
        bow = wrist @ local_matrix(sample(output[SOCKET],time))
        return chest[:3,:3], wrist[:3,3]-chest[:3,3], bow[:3,:3]

    def angle(a, b):
        return np.degrees(np.arccos(np.clip((np.trace(a.T @ b)-1)/2, -1, 1)))

    chest, wrist, bow = carry_frame(keys['idlebow: start'])
    body = not folder.name.endswith('.1st')
    if body:
        _, low_wrist, low_bow = carry_frame(keys['requiemcrouchidlebow: start'])
    for label, start in keys.items():
        if not label.endswith('bow: start') or label.startswith('idle'):
            continue
        end = keys[label.removesuffix('start')+'stop']
        crouch = label.startswith(('sneak','requiemcrouch'))
        positions = []
        for time in np.linspace(start,end,65):
            torso, hand, grip = carry_frame(time)
            stationary_crouch = label.startswith(('requiemcrouchidle','requiemcrouchturn'))
            if not (body and crouch and not stationary_crouch):
                assert angle(torso,chest)<5.5, (folder.name,label,'torso',time)
            ref_hand,ref_grip = (low_wrist,low_bow) if crouch and body else (wrist,bow)
            if not (body and label in SNEAK_TRAVEL):
                assert angle(grip,ref_grip)<(8 if crouch else 5), (folder.name,label,'grip',time)
                assert np.linalg.norm(hand-ref_hand)<(15 if crouch else 3), (folder.name,label,'reach',time)
            positions.append(hand)
        if label.startswith(('walk','run')) and not folder.name.endswith('.1st'):
            assert np.linalg.norm(np.ptp(positions,axis=0))>.35, (folder.name,label,'frozen arm')
    if folder.name.endswith('.1st'):
        return
    bones = json.loads((ROOT/"docs/assets"/BODIES[folder.name]).read_text())["bones"]
    check_standing_turns(rig_fk(bones),output,keys,folder.name,"idlebow","turn{}bow")
    check_crouched_strides(baked)
    straight = bank_for(folder/'requiem_ground_carry.kf')
    lateral = bank_for(folder/'requiem_shield_strafe.kf')
    paths = [CHAIN[:1]]
    paths += [(*CHAIN[:3], *(f'Bip01 {side} {joint}' for joint in ('Thigh','Calf','Foot')))
              for side in ('L','R')]
    for gait in [*(mode+d for mode in ('walk','run') for d in DIRECTIONS), 'jogback']:
        donor = lateral if gait.endswith(('left','right')) else straight
        source = ('requiemgroundshield' if donor is lateral else 'requiemground') + gait
        group = ('requiem' if gait=='jogback' else '')+gait+'bow'
        start, duration, feet = cycle(baked, group)
        base, length, plants = cycle(donor, source)
        marks = animation_keys(donor)
        if donor is straight:
            plants = {side:(marks[source+': '+side+' plant']-base)/length for side in ('left','right')}
        assert abs(length-duration)<.0001 and set(feet)==set(plants)
        for side in feet:
            assert abs((feet[side]-plants[side]+.5)%1-.5)<.0001
        legs = tracks(donor)
        entry = base-marks[source+': start']
        assert abs(entry-(start-keys[group+': start']))<.0001
        phases = np.r_[np.linspace(-entry/length,0,13),np.linspace(0,1,65)] if donor is straight else np.linspace(0,1,13)
        for phase in phases:
            for path in paths:
                actual, expected = np.eye(4), np.eye(4)
                for name in path:
                    expected = expected @ local_matrix(sample(legs[name], base+phase*length))
                    actual = actual @ local_matrix(sample(output[name], start+phase*duration))
                assert np.allclose(actual, expected, atol=.09), (folder.name,gait,path[-1],phase)
    jumps = bank_for(folder/'requiem_shield_jump.kf')
    shield, marks = tracks(jumps), animation_keys(jumps)
    for take in ('walkback','walkleft','walkright','back','forwardleft','forwardright'):
        group = 'requiemjump'+take
        start, base = keys[group+'bow: start'], marks[group+'shield: start']
        for key in ('apex','land','stop'):
            assert abs(keys[group+'bow: '+key]-start-(marks[group+'shield: '+key]-base))<.0001
        for dt in np.linspace(0,marks[group+'shield: stop']-base,97):
            for path in paths[1:]:
                actual, expected = np.eye(4), np.eye(4)
                for bone in path:
                    actual = actual @ local_matrix(sample(output[bone],start+dt))
                    expected = expected @ local_matrix(sample(shield[bone],base+dt))
                assert np.allclose(actual, expected,atol=.04), (folder.name,group,path[-1],dt)
    def foot(channels, time, path):
        return np.linalg.multi_dot([local_matrix(sample(channels[n],time)) for n in path])

    hop='requiemjumpstandingbow: '
    idle=keys['idlebow: start']
    for path in paths[1:]:
        planted=foot(output,idle,path)
        for phase in ('start','land','stop'):
            assert np.allclose(foot(output,keys[hop+phase],path),planted,atol=.025),(folder.name,hop,phase)
        lift=foot(output,keys[hop+'apex'],path)[:3,3]-planted[:3,3]
        assert 10<lift[2]<20 and np.linalg.norm(lift[:2])<5,(folder.name,hop,lift)
    for phase in ('start','stop'):
        for n,ch in output.items():
            assert np.allclose(local_matrix(sample(ch,keys[hop+phase])),
                               local_matrix(sample(ch,idle)),atol=.001),(folder.name,hop,phase,n)

    for straight,sidebase in (('walk','walk'),('walkback','walk'),('forward','forward'),('back','forward')):
        for side in ('left','right'):
            group='requiemjump'+straight+'diagonal'+side+'bow: '
            longitudinal='requiemjump'+straight+'shield: '
            lateral='requiemjump'+sidebase+side+'shield: '
            for phase in ('start','apex','land','stop'):
                assert abs((keys[group+phase]-keys[group+'start']) -
                           (marks[longitudinal+phase]-marks[longitudinal+'start']))<.0001
            for source in (longitudinal,lateral):
                distance=max(np.linalg.norm(foot(output,keys[group+'apex'],path)[:3,3] -
                                            foot(shield,marks[source+'apex'],path)[:3,3]) for path in paths[1:])
                assert distance>.5,(folder.name,group,'copied cardinal apex',source,distance)
            for phase in ('land','stop'):
                for path in paths[1:]:
                    assert np.allclose(foot(output,keys[group+phase],path),
                                       foot(shield,marks[lateral+phase],path),atol=.045),(folder.name,group,phase)

    # Native diagonal yaw is added above Spine1. Track how much of that
    # counterturn moves up the spine, including the unchanged final gaze.
    rig=json.loads((ROOT/'docs/assets'/BODIES[folder.name]).read_text())['bones']
    def bearing(world,bone):
        axes=world @ np.array(rig[bone]['world'])[:3,:3].T
        return np.rad2deg(np.arctan2(axes[1,0],axes[0,0]))
    for gait in ('runforward','runback','jogback'):
        source=('requiem' if gait=='jogback' else '')+gait+'bow: '
        for side in ('left','right'):
            group='requiembowposture'+gait+side+': '
            yaw=(45 if side=='left' else -45)*(1 if gait=='runforward' else -1)
            def trunk(t, base):
                world=foot(output,base,CHAIN[:3])
                for name in ('Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head'):
                    world=world @ local_matrix(sample(output[name],t))
                    yield world[:3,:3]
            for phase in np.linspace(0,1,25):
                a,b=(keys[k+'start']+phase*(keys[k+'stop']-keys[k+'start']) for k in (source,group))
                pelvis=bearing(foot(output,a,CHAIN[:2])[:3,:3],'Bip01 Pelvis')+yaw
                waist,ribs,neck,eyes=trunk(b,a)
                for joint,orient,limit in (('Bip01 Spine1',waist,22),('Bip01 Spine2',ribs,47)):
                    relative=(bearing(orient,joint)+yaw/4-pelvis+180)%360-180
                    assert abs(relative)<limit,(folder.name,group,joint,relative)
                assert np.allclose(eyes,list(trunk(a,a))[-1],atol=.003),(folder.name,group,'gaze')
    # Reproduce the engine's split at Spine/Spine1. Taking the shot's arms
    # over any active gait must point the string and mesh along the standing aim.
    held = keys['bowandarrow: shoot max attack']
    def spine_world(t):
        return np.linalg.multi_dot([local_matrix(sample(output[n],t)) for n in CHAIN[:3]])[:3,:3]
    for label, start in keys.items():
        if label.endswith('bow: start'):
            end = keys[label.removesuffix('start')+'stop']
            for stamp in np.linspace(start,end,17):
                assert np.allclose(spine_world(stamp),spine_world(held),atol=.008), (folder.name,label,stamp)
    for direction in DIRECTIONS:
        for key in ('start','loop start','loop stop','stop'):
            assert keys['sneak'+direction+'bow: '+key]==keys['requiemcrouch'+direction+'bow: '+key]
    for suffix in ('idle','turnleft','turnright','forwarddress',*('run'+d for d in DIRECTIONS)):
        group = 'requiemcrouch'+suffix+'bow'
        assert keys[group+': stop']>keys[group+': start']


def check_leg_clearance(folder, baked):
    if folder.name.endswith('.1st'):
        return
    channels, keys = tracks(baked), animation_keys(baked)
    # Samples on the two limbs and centre of the stock steel longbow, in the
    # already reflected mesh frame. Check the moving mesh against both legs.
    bow = np.array([[8.97,-38.48,-.47,1.], [3.97,-19.2,.80,1.], [-.16,-.76,-.28,1.],
                    [.69,16.98,-.76,1.], [6.26,34.49,.58,1.], [8.89,46.03,.26,1.]])
    bow = np.concatenate([np.linspace(a,b,8) for a,b in zip(bow,bow[1:])])
    for key in keys:
        if not (key.startswith(('turn','requiemcrouch','requiemjump')) and key.endswith('bow: start')):
            continue
        # Travel uses the unarmed source pending a fitted bow carry.
        if key in SNEAK_TRAVEL:
            continue
        for t in np.linspace(keys[key], keys[key.removesuffix('start')+'stop'], 33):
            wrist = arm(channels,t,'L')
            grip = wrist @ local_matrix(sample(channels[SOCKET],t))
            points = (bow @ grip.T)[:, :3]
            if key.startswith('requiemcrouch'):
                chest = np.linalg.multi_dot([local_matrix(sample(channels[n],t)) for n in CHAIN[:5]])[:3,3]
                offset = grip[:3,3]-chest
                assert abs(offset[0])<6 and offset[1]>38, (folder.name,key,'off-centre grip',offset)
                assert min(points[:,1])-chest[1]>25,(folder.name,key,'bow behind knees',t)
                shoulder = arm(channels,t,'L','UpperArm')[:3,3]
                elbow = arm(channels,t,'L','Forearm')[:3,3]
                upper, fore = shoulder-elbow, wrist[:3,3]-elbow
                cosine = upper @ fore / (np.linalg.norm(upper)*np.linalg.norm(fore))
                angle = np.degrees(np.arccos(np.clip(cosine,-1.,1.)))
                assert 110 < angle < 145, (folder.name,key,'bow elbow angle',t,angle)
                # The elbow stays behind the shoulder-to-hand line through
                # reversals as the bow-side knee rises.
                reach = wrist[:3,3]-shoulder
                on_line = shoulder + reach*((elbow-shoulder)@reach)/(reach@reach)
                assert elbow[1]<on_line[1], (folder.name,key,'reversed elbow',t)
            assert min(points[:, 2])>6, (folder.name,key,'bow below ground clearance',t)
            pelvis = np.linalg.multi_dot([local_matrix(sample(channels[n],t)) for n in CHAIN[:3]])
            for side in ('L','R'):
                world = pelvis
                joints = []
                for joint in ('Thigh','Calf','Foot'):
                    world = world @ local_matrix(sample(channels[f'Bip01 {side} {joint}'],t))
                    joints.append(world[:3, 3])
                for a, b in zip(joints,joints[1:]):
                    axis = b-a
                    phase = np.clip((points-a) @ axis / (axis@axis), 0, 1)
                    clearance = np.linalg.norm(points-a-phase[:, None]*axis,axis=1)
                    assert min(clearance)>8., (folder.name,key,side,'bow crosses leg',t)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    arrow_curve = retail_arrow_curve((args.meshes/'w_longbow_steel.nif').read_bytes())
    for rig, filename in RIGS.items():
        native = bank_for(args.meshes / filename)
        folder = ROOT / 'Animations' / rig
        baked = bank_for(folder / 'requiem_bow.kf')
        check_shot(folder, native, baked)
        check_equip_and_quiver(folder, baked, arrow_curve)
        check_gaits(folder, baked)
        check_leg_clearance(folder, baked)
        print(rig, 'PASS bow markers, string contact, pose transitions and locomotion')
