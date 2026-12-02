"""Check the attachment and playable bow KF groups against retail input."""
import argparse
import json
import struct
from pathlib import Path

import numpy as np

from build_bow_animation import SOCKET, DIRECTIONS, EQUIP_SAMPLES, QUIVER, TO_NATIVE, retail_arrow_curve, finger_pads
from build_casting_animation import RIGS
from build_ground_carry import CHAIN, ROOT, bank_for, cycle
from build_offhand_throw_animation import node_transform_offset
from build_surface_swim import animation_keys, local_matrix, sample, tracks

REFLECT_X = np.diag([-1., 1., 1., 1.])


def arm(channels, time, side):
    matrix = np.eye(4)
    limb = [f'Bip01 {side} {part}' for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
    for name in (*CHAIN[:-1], *limb):
        matrix = matrix @ local_matrix(sample(channels[name], time))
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
    for label in stock_labels | {'sound: bowpull'}:
        assert abs(keys[label] - origin - own[label]) < .0001, (folder.name, label)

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


def check_gaits(folder, baked):
    output, keys = tracks(baked), animation_keys(baked)
    for name in ('idle','turnleft','turnright','jump',
                 *(mode+d for mode in ('walk','run','sneak') for d in DIRECTIONS)):
        assert keys[name+'bow: start'] < keys[name+'bow: stop']
    if folder.name.endswith('.1st'):
        return
    straight = bank_for(folder/'requiem_shield_ground.kf')
    lateral = bank_for(folder/'requiem_shield_strafe.kf')
    front = bank_for(folder/'requiem_shield_front.kf')
    paths = [CHAIN[:1], CHAIN[:5]]
    paths += [(*CHAIN[:3], *(f'Bip01 {side} {joint}' for joint in ('Thigh','Calf','Foot')))
              for side in ('L','R')]
    paths.append((*CHAIN[:-1], *(f'Bip01 L {joint}' for joint in ('Clavicle','UpperArm','Forearm','Hand'))))
    for gait in (mode+d for mode in ('walk','run') for d in DIRECTIONS):
        donor = lateral if gait.endswith(('left','right')) else straight
        source = 'requiemgroundshield'+gait
        start, duration, feet = cycle(baked, gait+'bow')
        base, length, plants = cycle(donor, source)
        assert abs(length-duration)<.0001 and set(feet)==set(plants)
        for side in feet:
            assert abs((feet[side]-plants[side]+.5)%1-.5)<.0001
        legs = tracks(donor)
        upper = tracks(front)
        top = animation_keys(front)['requiemshieldfront'+gait+': loop start']
        for phase in np.linspace(0, 1, 13):
            for path in paths:
                actual, expected = np.eye(4), np.eye(4)
                for name in path:
                    layer, origin = (upper, top) if name in upper else (legs, base)
                    expected = expected @ local_matrix(sample(layer[name], origin+phase*length))
                    actual = actual @ local_matrix(sample(output[name], start+phase*duration))
                assert np.allclose(actual, expected, atol=.09), (folder.name,gait,path[-1],phase)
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


def check_crouch_clearance(folder, baked):
    if folder.name.endswith('.1st'):
        return
    channels, keys = tracks(baked), animation_keys(baked)
    # Samples on the two limbs and centre of the stock steel longbow, in the
    # already reflected mesh frame. Check the moving mesh against both legs.
    bow = np.array([[8.97,-38.48,-.47,1.], [3.97,-19.2,.80,1.], [-.16,-.76,-.28,1.],
                    [.69,16.98,-.76,1.], [6.26,34.49,.58,1.], [8.89,46.03,.26,1.]])
    for key in keys:
        if not (key.startswith('requiemcrouch') and key.endswith('bow: start')):
            continue
        for t in np.linspace(keys[key], keys[key.removesuffix('start')+'stop'], 33):
            grip = arm(channels,t,'L') @ local_matrix(sample(channels[SOCKET],t))
            points = (bow @ grip.T)[:, :3]
            assert min(points[:, 2])>6, (folder.name,key,'bow below knee stance',t)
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
        check_crouch_clearance(folder, baked)
        print(rig, 'PASS bow markers, string contact, pose transitions and locomotion')
