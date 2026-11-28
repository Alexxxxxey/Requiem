"""Structural/native-loader checks; visual in-game appearance is not certified.

Source directory also needs vanilla xbase_anim.nif for an independent check of
the actual arm pair's reflection basis, rather than merely testing our formula.
"""
import argparse
import bisect
import hashlib
import math
import re
import struct
from pathlib import Path
import subprocess

import build_offhand_throw_animation as build

# Accepted arm payloads before adding the socket. Controller record indices
# necessarily move, but no accepted joint/finger key, tangent or FP correction
# may change while extending the same animation with one owned attachment.
ACCEPTED_ARM_HASHES = {
    'xbase_anim.1st.kf': '9f86c616cde7f5b227887b4fc3d01f18b019ac3f358dd1fae7b6a734e454996d',
    'xbase_anim.kf': '0210bcf69bc24f7db5727094e7b367da659cef7137329f13d4849be313fc33cf',
    'xbase_animkna.kf': 'b70477d656ee22d4a5f2ddc9be38f0430753014e2cf3c42679d90411b6efb21a',
}


def matrix(q):
    w, x, y, z = q
    return ((1 - 2*y*y - 2*z*z, 2*x*y - 2*z*w, 2*x*z + 2*y*w),
            (2*x*y + 2*z*w, 1 - 2*x*x - 2*z*z, 2*y*z - 2*x*w),
            (2*x*z - 2*y*w, 2*y*z + 2*x*w, 1 - 2*x*x - 2*y*y))


def sampled(channel, time, fallback):
    """Independent native channel evaluator for the world-pose regression."""
    interpolation, rows = channel
    if not rows:
        return fallback
    high = bisect.bisect_left([row[0] for row in rows], time)
    if high == 0:
        return rows[0][1]
    if high == len(rows):
        return rows[-1][1]
    right, left = rows[high], rows[high - 1]
    if right[0] == time:
        return right[1]
    fraction = (time - left[0]) / (right[0] - left[0])
    if len(left[1]) == 4:
        # OpenMW 0.51 uses OSG SLERP even for quaternion TCB keys.
        end = right[1]
        dot = sum(a*b for a, b in zip(left[1], end))
        if dot < 0:
            dot, end = -dot, tuple(-v for v in end)
        if 1 - dot > 1e-5:
            angle = math.acos(min(1, dot))
            weights = math.sin((1-fraction)*angle)/math.sin(angle), math.sin(fraction*angle)/math.sin(angle)
        else:
            weights = 1-fraction, fraction
        return tuple(weights[0]*a+weights[1]*b for a, b in zip(left[1], end))
    if interpolation == 1:
        return tuple((1-fraction)*a+fraction*b for a, b in zip(left[1], right[1]))
    assert interpolation == 2, 'World fixture supports the actual vanilla Linear/Quadratic vector channels'
    t2, t3 = fraction*fraction, fraction*fraction*fraction
    coefficients = 2*t3-3*t2+1, -2*t3+3*t2, t3-2*t2+fraction, t3-t2
    width = len(left[1])
    return tuple(coefficients[0]*left[1][i]+coefficients[1]*right[1][i]
                 +coefficients[2]*left[2][width+i]+coefficients[3]*right[2][i] for i in range(width))


def matmul(a, b):
    return tuple(tuple(sum(a[i][k]*b[k][j] for k in range(4)) for j in range(4)) for i in range(4))


def source_skeleton_nodes(data):
    """Read real vanilla node links, independent of the builder's named chain.

    Exact record markers are unambiguous in this hash-locked source. Reading
    their declared child indices also verifies Camera's actual attachment; a
    guessed Neck origin or an assumed list of parents cannot pass this proof.
    """
    reference_counts = {
        '3083d7afb213c07c989eb8241a7ad7b72a525f9e069cef6d008e1b4517836b27': 154,
        '64c358a5984c4bc753f844c38d57f9778b4d104a661aeb95c394331689c8ac3a': 130,
        '23d3d89fe70cb224fe5cb1ff88b7b6d11f2c31a47ef8db28b2501f2788b9513f': 140,
    }
    digest = hashlib.sha256(data).hexdigest()
    assert digest in reference_counts, 'Expected an unchanged vanilla reference skeleton'
    kinds = ('NiNode', 'NiTriShape', 'NiMaterialProperty', 'NiTriShapeData',
             'NiCamera', 'NiWireframeProperty', 'NiAlphaProperty', 'NiVertexColorProperty',
             'NiSkinInstance', 'NiSkinData')
    records = []
    for kind in kinds:
        encoded = kind.encode('ascii')
        marker = struct.pack('<I', len(encoded)) + encoded
        records.extend((match.start(), kind) for match in re.finditer(re.escape(marker), data))
    records.sort()
    assert len(records) == struct.unpack_from('<I', data, len(build.HEADER))[0] == reference_counts[digest]
    nodes, names, parents = {}, {}, {}
    for index, (offset, kind) in enumerate(records):
        if kind != 'NiNode':
            continue
        cursor = offset + 4 + len(kind)
        length = struct.unpack_from('<I', data, cursor)[0]
        name = data[cursor+4:cursor+4+length].decode('ascii')
        cursor += 4 + length + 10  # NiObjectNET extra/controller and AV flags.
        transform = struct.unpack_from('<13f', data, cursor)
        cursor += 52 + 12  # Local transform and velocity.
        properties = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4 + 4*properties
        bounded = struct.unpack_from('<I', data, cursor)[0]
        cursor += 4
        if bounded:
            assert name == 'Bounding Box', 'Only the unrelated vanilla bound node is omitted'
            continue
        count = struct.unpack_from('<I', data, cursor)[0]
        children = struct.unpack_from('<'+'i'*count, data, cursor+4)
        assert name not in names
        nodes[index], names[name] = (name, transform), index
        for child in children:
            if child >= 0:
                assert child not in parents
                parents[child] = index
    if digest == '3083d7afb213c07c989eb8241a7ad7b72a525f9e069cef6d008e1b4517836b27':
        assert parents[names['Camera']] == names['Bip01 Head']
        for name in ('FileRoot', 'ModelRoot'):
            values = nodes[names[name]][1]
            assert values == (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1), name+' must preserve the source model frame'
    return nodes, names, parents


def world_pose(skeleton, original_tracks, override_tracks, native_time, own_time):
    nodes, names, parents = skeleton
    cache = {}

    def node_world(index):
        if index in cache:
            return cache[index]
        name, values = nodes[index]
        position, rotation, scale = values[:3], tuple(tuple(values[3+i*3+j] for j in range(3)) for i in range(3)), values[12]
        track, time = original_tracks.get(name), native_time
        if name in override_tracks:
            track, time = override_tracks[name], own_time
        if track is not None:
            quaternion = sampled(track[0], time, None)
            if quaternion is not None:
                rotation = matrix(quaternion)
            position = sampled(track[1], time, position)
            scale = sampled(track[2], time, (scale,))[0]
        local = tuple(tuple(rotation[i][j]*scale if j < 3 else position[i] for j in range(4))
                      for i in range(3)) + ((0, 0, 0, 1),)
        cache[index] = matmul(node_world(parents[index]), local) if index in parents else local
        return cache[index]

    return {name: node_world(index) for name, index in names.items()}


def read_socket_fragment(data):
    """Read the actual extension and emulate the supported BONE selection.

    OpenMW loads the source NIF first (including record-zero reset), then
    copies only nodes carrying BONE metadata below the actor node whose name
    matches their source parent. Merely encoding a named node is insufficient.
    """
    assert data.startswith(build.HEADER)
    reader = build.Reader(data)
    reader.pos = len(build.HEADER)
    assert reader.take('I') == 4
    identity = (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1)
    nodes = []
    for index in range(3):
        assert reader.string() == 'NiNode'
        name = reader.string()
        extra, controller, flags = reader.take('iiH')
        values = reader.take('f'*13)
        assert controller == -1 and flags == 0x000c, 'The actor KF, not a free VFX clock, must own the socket'
        assert reader.take('fffII') == (0, 0, 0, 0, 0)
        children = tuple(reader.take('i') for _ in range(reader.take('I')))
        assert reader.take('I') == 0
        effective = identity if index == 0 and name.lower() != 'bip01' else values
        nodes.append({'name': name, 'extra': extra, 'authored': values,
                      'effective': effective, 'children': children})
    assert reader.string() == 'NiStringExtraData'
    assert reader.take('iI') == (-1, 8)
    assert reader.string() == 'BONE', 'OpenMW injects only a node carrying the BONE marker'
    assert reader.take('Ii') == (1, 0) and reader.pos == len(data)
    assert nodes[0]['name'] == 'RequiemOffhandSocketRoot' and nodes[0]['children'] == (1,)
    assert nodes[0]['authored'] == identity and nodes[0]['extra'] == -1
    assert nodes[1]['name'] == 'Bip01 L Hand' and nodes[1]['children'] == (2,)
    assert nodes[1]['authored'] == identity and nodes[1]['extra'] == -1
    assert nodes[2]['name'] == 'Bip01 L Requiem Throw' and nodes[2]['children'] == ()
    assert nodes[2]['extra'] == 3, 'BONE metadata must belong to the copied socket'
    return nodes


def check_socket_attachment(fragment, reference, original_tracks, owned_tracks,
                            source_keys, own_keys, knife_source, first_person):
    """Independent skeleton injection, clock, FK and selected-model proof."""
    fragment_nodes = read_socket_fragment(fragment)
    socket = fragment_nodes[2]
    base = source_skeleton_nodes(reference)
    nodes, names, parents = (dict(part) for part in base)
    source_parent = fragment_nodes[1]['name']
    assert source_parent in names
    index = max((*nodes, *parents)) + 1
    nodes[index] = (socket['name'], socket['effective'])
    names[socket['name']] = index
    parents[index] = names[source_parent]
    injected = nodes, names, parents
    # detectBlendMask walks the real ancestors, so a unique socket inherits
    # LeftArm without naming or targeting the right/native Weapon Bone.
    ancestor = index
    while nodes[ancestor][0] != 'Bip01 L Clavicle':
        assert ancestor in parents, 'Injected socket escaped the LeftArm blend mask'
        ancestor = parents[ancestor]
    assert 'Weapon Bone' not in owned_tracks
    native_track = original_tracks['Weapon Bone']
    native_start = source_keys['throwweapon: shoot start']
    native_stop = source_keys['throwweapon: shoot follow stop']
    fallback = nodes[names['Weapon Bone']][1]

    def mirrored_native(time):
        q = sampled(native_track[0], time, None)
        r = matrix(q) if q else tuple(tuple(fallback[3+i*3+j] for j in range(3)) for i in range(3))
        p = sampled(native_track[1], time, fallback[:3])
        scale = sampled(native_track[2], time, (fallback[12],))[0]
        signs = (1, 1, -1)
        return tuple(p[i]*signs[i] for i in range(3)) + tuple(r[i][j]*signs[i]*signs[j]
                for i in range(3) for j in range(3)) + (scale,)

    assert max(abs(a-b) for a, b in zip(socket['effective'], mirrored_native(native_start))) < 1e-6, 'Injected default pose must match the source first frame after the actual root reset'
    # addVfx supplies no T/R of its own. Attach every actual original model
    # vertex directly to the injected animated socket, with the source model's
    # real child transforms and MW root semantics already applied.
    _, shape_points, _ = knife_render_pose(knife_source)
    model_points = [point for points in shape_points.values() for point in points]
    markers = {source_keys['throwweapon: '+key] for key in
               ('shoot start', 'shoot max attack', 'shoot release', 'shoot follow start', 'shoot follow stop')}
    native_times = sorted(markers | {time for _, rows in native_track for time, _, _ in rows
                                     if native_start <= time <= native_stop})
    native_times = sorted(set(native_times) | {(a+b)/2 for a, b in zip(native_times, native_times[1:])})
    right_tracks = {name: track for name, track in original_tracks.items()
                    if name.startswith('Bip01 R ') and name[8:].startswith(build.ARM_PARTS)}
    right_tracks['Weapon Bone'] = native_track
    maximum_error = 0
    for time in native_times:
        own_time = time-native_start
        parent_time = 8.8 if first_person else time
        actual = world_pose(injected, original_tracks, owned_tracks, parent_time, own_time)
        wanted = matmul(actual[source_parent], nif_transform(mirrored_native(time)))
        actual_socket = actual[socket['name']]
        assert max(abs(actual_socket[i][j]-wanted[i][j]) for i in range(4) for j in range(4)) < 1e-5
        for point in model_points:
            placed = transform_point(actual_socket, point)
            expected = transform_point(wanted, point)
            error = max(abs(a-b) for a, b in zip(placed, expected))
            maximum_error = max(maximum_error, error)
            assert error < 1e-4, 'Original selected model did not follow the source Weapon Bone on the same timeline'
        if first_person:
            native = world_pose(base, original_tracks, right_tracks, parent_time, time)
            right = native['Weapon Bone']
            eye = native['Camera']
            target_position = 2*eye[0][3]-right[0][3], right[1][3], right[2][3]
            assert max(abs(actual_socket[i][3]-target_position[i]) for i in range(3)) < 1e-4
            assert max(abs(actual_socket[i][j]-(-1 if i == 0 else 1)*right[i][j]*(-1 if j == 2 else 1))
                       for i in range(3) for j in range(3)) < 1e-5, 'FP socket orientation is not the native mirrored weapon frame'
        # No extension or extra track may modify any pre-existing right bone.
        untouched = world_pose(base, original_tracks, {}, parent_time, 0)
        for name in names:
            if name.startswith('Bip01 R ') or name == 'Weapon Bone':
                assert actual[name] == untouched[name], 'Socket changed the native right weapon/arm: '+name
    for marker in ('start', 'ready', 'release'):
        assert any(abs(time-native_start-own_keys[build.GROUP+': '+marker]) < 2e-5
                   for time in native_times), 'Exact first/READY/release attachment sample is missing'
    print(f'PASS supported BONE injection and source/socket FK: {len(native_times)} phases, {len(model_points)} original vertices each; max placement error {maximum_error:.8f}')


def check_fp_world_reflection(reference, original_tracks, arm_tracks, source_keys, own_keys):
    skeleton = source_skeleton_nodes(reference)
    _, names, parents = skeleton

    def below(name, ancestor):
        index = names[name]
        while index != names[ancestor]:
            if index not in parents:
                return False
            index = parents[index]
        return True

    # Derive the complete joint/controller roster from the source hierarchy,
    # independently of the builder's arm-name filter. Missing finger tracks
    # must fail even if a changed builder reproduces that incomplete asset.
    right_joints = {name for name in names if name.startswith('Bip01 R ')
                    and below(name, 'Bip01 R Clavicle')}
    left_joints = {name for name in names if name.startswith('Bip01 L ')
                   and below(name, 'Bip01 L Clavicle')}
    assert left_joints == {name.replace(' R ', ' L ', 1) for name in right_joints}
    right_tracks = {name: original_tracks[name] for name in right_joints if name in original_tracks}
    assert set(arm_tracks) == {name.replace(' R ', ' L ', 1) for name in right_tracks}, 'Every source arm/finger curve must survive'
    native_start = source_keys['throwweapon: shoot start']
    # These are the held one-hand stance's real parent poses, not the throw
    # parent's copied tracks. They stay active because our mask is LeftArm only.
    idle = world_pose(skeleton, original_tracks, {}, 8.8, 0)
    expected_camera = (-1.680472737, -2.564295956, 124.672507826)
    maximum_error = 0
    for marker, native_marker in (('start', 'shoot start'), ('ready', 'shoot max attack'),
                                  ('release', 'shoot release'), ('recovery', 'shoot follow start'),
                                  ('stop', 'shoot follow stop')):
        native_time = source_keys['throwweapon: '+native_marker]
        own_time = own_keys[build.GROUP+': '+marker]
        assert abs(own_time-(native_time-native_start)) < 2e-5
        # After READY, the full native throw adds parent/camera bob. This
        # left-only preview deliberately retains the one-hand idle parents so
        # the right weapon stays still. Compare both arm clips in that SAME
        # retained frame, rather than incorrectly importing native torso bob.
        native = world_pose(skeleton, original_tracks, right_tracks, 8.8, native_time)
        owned = world_pose(skeleton, original_tracks, arm_tracks, 8.8, own_time)
        camera = tuple(native['Camera'][i][3] for i in range(3))
        assert max(abs(a-b) for a, b in zip(camera, expected_camera)) < 1e-6
        assert abs(camera[0]) > 1, 'The screen symmetry plane must not silently become actor X=0'
        if marker in ('start', 'ready'):
            full_native = world_pose(skeleton, original_tracks, {}, native_time, 0)
            for name in ('Bip01', 'Bip01 Pelvis', 'Bip01 Spine', 'Bip01 Spine1',
                         'Bip01 Spine2', 'Bip01 Neck', 'Bip01 Head', 'Camera'):
                assert max(abs(full_native[name][i][j]-idle[name][i][j]) for i in range(4) for j in range(4)) < 1e-6
        for name in left_joints:
            source_name = name.replace(' L ', ' R ', 1)
            right, left = native[source_name], owned[name]
            expected_position = 2*camera[0]-right[0][3], right[1][3], right[2][3]
            error = max(abs(left[i][3]-expected_position[i]) for i in range(3))
            maximum_error = max(maximum_error, error)
            assert error < 1e-4, f'{marker} {name}: eye-plane world reflection error {error:.8f}; actual {tuple(left[i][3] for i in range(3))}, expected {expected_position}'
            # Joint orientation includes the child's local-Z basis reflection,
            # keeping every KF rotation proper rather than inserting a scale -1.
            assert max(abs(left[i][j]-(-1 if i == 0 else 1)*right[i][j]*(-1 if j == 2 else 1))
                       for i in range(3) for j in range(3)) < 1e-5
        # The physical right-hand model, camera and torso keep their real idle
        # transforms; this proof must never be satisfied by moving both arms.
        for name in idle:
            if not below(name, 'Bip01 L Clavicle'):
                assert owned[name] == idle[name], 'Offhand KF changed unrelated node '+name
    print(f'PASS independent FP camera/world FK: all {len(arm_tracks)} left joints at start/READY/release/follow/stop; max position error {maximum_error:.8f}')


def check_grip_node(reader, grip, children):
    assert reader.string()=='NiNode'
    assert reader.string()=='RequiemOffhandGrip'
    assert reader.take('iiH')==(-1,-1,0x000c)
    values=reader.take('f'*13)
    position,rotation=values[:3],values[3:12]
    assert values[12]==1
    angle=math.radians(grip[0])
    length=math.sqrt(sum(v*v for v in grip[1:4]))
    axis=tuple(v/length for v in grip[1:4])
    cross=((0,-axis[2],axis[1]),(axis[2],0,-axis[0]),(-axis[1],axis[0],0))
    # Independent Rodrigues check: config angle/axis must actually be encoded,
    # not silently replaced with an identity transform that also fixes pivot.
    assert max(abs(rotation[i*3+j]-(math.cos(angle)*(1 if i==j else 0)
               +(1-math.cos(angle))*axis[i]*axis[j]+math.sin(angle)*cross[i][j]))
               for i in range(3) for j in range(3))<1e-6
    # A rotation around the selected point must preserve its actual contact
    # position, not orbit the whole handle about the model origin.
    pivot=grip[4:7]
    assert max(abs(position[i]+sum(rotation[i*3+j]*pivot[j] for j in range(3))-pivot[i])
               for i in range(3))<1e-6
    assert reader.take('fffII')==(0.0,0.0,0.0,0,0)
    assert reader.take('I')==len(children)
    assert reader.take('i'*len(children))==children
    assert reader.take('I')==0


def check_boundary_interpolation():
    # Independent analytic samples catch nearest-key/linear-vector substitutes.
    # OpenMW 0.51 SLERPs even TCB quaternion keys and ignores their TCB extras.
    channel=(3,[(2.0,(1,0,0,0),(1,-1,1)),(6.0,(math.sqrt(.5),0,0,math.sqrt(.5)),(-1,1,-1))])
    q=build.boundary_value(channel,4.0,None)
    expected=(math.cos(math.pi/8),0,0,math.sin(math.pi/8))
    assert max(abs(a-b) for a,b in zip(q,expected))<1e-12
    # Equal endpoints with nonzero tangents still move. Midpoint Hermite
    # contribution is OutTan/8 - InTan/8, without a second time-span factor.
    channel=(2,[(2.0,(10,20,30),(0,0,0,8,16,24)),
                (6.0,(10,20,30),(4,8,12,0,0,0))])
    assert build.boundary_value(channel,4.0,None)==(10.5,21,31.5)
    assert build.boundary_value((1,[]),4.0,(1,))==(1,)
    print('PASS native READY sampling: quaternion SLERP and quadratic Hermite, no nearest-key fallback')


def transform_point(transform, point):
    return tuple(sum(transform[i][j]*point[j] for j in range(3))+transform[i][3] for i in range(3))


def nif_transform(values):
    return tuple(tuple(values[3+i*3+j]*values[12] if j < 3 else values[i] for j in range(4))
                 for i in range(3)) + ((0, 0, 0, 1),)


def knife_render_pose(data, time=0):
    """Actual graph geometry after OpenMW 0.51's NiNode root reset.

    components/nif/node.cpp:159-178 resets record-zero NiNode's transform
    (unless named Bip01), before nifosg sees it. Native loading success alone
    does not check that our authored static transform survives that rule.
    """
    kinds = ('NiNode', 'NiTriShape', 'NiTriShapeData', 'NiTexturingProperty',
             'NiSourceTexture', 'NiMaterialProperty', 'NiAlphaProperty',
             'NiKeyframeController', 'NiKeyframeData')
    records = []
    for kind in kinds:
        marker = struct.pack('<I', len(kind)) + kind.encode('ascii')
        records.extend((match.start(), kind) for match in re.finditer(re.escape(marker), data))
    records.sort()
    assert len(records) == struct.unpack_from('<I', data, len(build.HEADER))[0]
    assert struct.unpack_from('<Ii', data, len(data)-8) == (1, 0)
    nodes, parents, shapes = {}, {}, {}
    identity = (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1)
    for index, (offset, kind) in enumerate(records):
        if kind not in ('NiNode', 'NiTriShape'):
            continue
        reader = build.Reader(data)
        reader.pos = offset
        assert reader.string() == kind
        name = reader.string()
        extra, controller, flags = reader.take('iiH')
        values = reader.take('f'*13)
        assert reader.take('fff') == (0, 0, 0)
        properties = reader.take('I')
        reader.pos += 4*properties
        assert reader.take('I') == 0, 'No bounds in the knife fixture'
        effective = identity if index == 0 and kind == 'NiNode' and name.lower() != 'bip01' else values
        if controller >= 0:
            ctrl_reader = build.Reader(data)
            ctrl_reader.pos = records[controller][0]
            assert ctrl_reader.string() == 'NiKeyframeController'
            next_ref, ctrl_flags, frequency, phase, first, last, target, payload = ctrl_reader.take('iHffffii')
            assert target == index and ctrl_flags == 0x000c
            assert records[payload][1] == 'NiKeyframeData'
            ctrl_reader.pos = records[payload][0]
            assert ctrl_reader.string() == 'NiKeyframeData'
            track = build.read_keyframe_data(ctrl_reader)
            clock = min(last, max(first, time*frequency+phase))
            quaternion = sampled(track[0], clock, None)
            rotation = matrix(quaternion) if quaternion else tuple(tuple(effective[3+i*3+j] for j in range(3)) for i in range(3))
            position = sampled(track[1], clock, effective[:3])
            scale = sampled(track[2], clock, (effective[12],))[0]
            effective = position + tuple(rotation[i][j] for i in range(3) for j in range(3)) + (scale,)
        children = ()
        if kind == 'NiNode':
            count = reader.take('I')
            children = reader.take('i'*count)
            if count == 1:
                children = (children,)
            assert reader.take('I') == 0
            for child in children:
                assert child not in parents
                parents[child] = index
        else:
            payload, skin = reader.take('ii')
            assert skin == -1 and records[payload][1] == 'NiTriShapeData'
            vertex_reader = build.Reader(data)
            vertex_reader.pos = records[payload][0]
            assert vertex_reader.string() == 'NiTriShapeData'
            count = vertex_reader.take('H')
            # Legacy NIF bool is a nonzero int32, not necessarily literal 1.
            assert vertex_reader.take('I') != 0
            shapes[index] = tuple(vertex_reader.take('fff') for _ in range(count))
        nodes[index] = {'name': name, 'authored': values, 'effective': nif_transform(effective),
                        'controller': controller, 'children': children}
    cache = {}

    def world(index):
        if index not in cache:
            local = nodes[index]['effective']
            cache[index] = matmul(world(parents[index]), local) if index in parents else local
        return cache[index]

    points = {index: tuple(transform_point(world(index), point) for point in vertices)
              for index, vertices in shapes.items()}
    return nodes, points, world


def check_renderer_root_reset(knife, source, native_track, reference, time, grip):
    nodes, actual_points, world = knife_render_pose(knife)
    _, source_points, _ = knife_render_pose(source)
    fallback = struct.unpack_from('<13f', reference, build.node_transform_offset(reference, 'Weapon Bone'))
    q = sampled(native_track[0], time, None)
    rotation = matrix(q) if q else tuple(tuple(fallback[3+i*3+j] for j in range(3)) for i in range(3))
    translation = sampled(native_track[1], time, fallback[:3])
    scale = sampled(native_track[2], time, (fallback[12],))[0]
    signs = (1, 1, -1)
    pose = tuple(translation[i]*signs[i] for i in range(3))
    pose += tuple(rotation[i][j]*signs[i]*signs[j] for i in range(3) for j in range(3)) + (scale,)
    # Grip is independently checked against central Rodrigues/pivot below.
    # Reading its effective graph transform here isolates the placement loss
    # at record zero without assuming the new Pose node already exists.
    grip_index = next(index for index, node in nodes.items() if node['name'] == 'RequiemOffhandGrip')
    intended = matmul(nif_transform(pose), nodes[grip_index]['effective'])
    assert actual_points.keys() == source_points.keys()
    for shape, points in source_points.items():
        for vertex, point in enumerate(points):
            desired = transform_point(intended, point)
            actual = actual_points[shape][vertex]
            error = max(abs(a-b) for a, b in zip(actual, desired))
            assert error < 1e-5, f'OpenMW root-reset geometry: shape {shape} vertex {vertex} placement error {error:.8f}; pose must survive on a non-root NiNode'
    # This central handle pivot follows that same non-root pose. All actual
    # blade/handle mesh vertices above are checked, including their child T/R.
    handle = transform_point(world(grip_index), grip[4:7])
    desired_handle = transform_point(intended, grip[4:7])
    assert max(abs(a-b) for a, b in zip(handle, desired_handle)) < 1e-5
    return nodes, actual_points, handle


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_directory", type=Path)
    parser.add_argument("--niftest", type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    grip=build.read_grip(root)
    check_boundary_interpolation()
    paths = []
    skeleton = (args.source_directory / "xbase_anim.nif").read_bytes()
    assert hashlib.sha256(skeleton).hexdigest() == "64c358a5984c4bc753f844c38d57f9778b4d104a661aeb95c394331689c8ac3a"
    # The stock third-person clavicle pair independently establishes which
    # local axis is reflected. Do not guess world X for Bip01 local tracks.
    right = struct.unpack_from("<12f", skeleton, build.node_transform_offset(skeleton, "Bip01 R Clavicle"))
    left = struct.unpack_from("<12f", skeleton, build.node_transform_offset(skeleton, "Bip01 L Clavicle"))
    signs = (1, 1, -1)
    assert max(abs(left[i] - right[i] * signs[i]) for i in range(3)) < 1e-5
    assert max(abs(left[3+i*3+j] - right[3+i*3+j] * signs[i] * signs[j])
               for i in range(3) for j in range(3)) < 1e-5
    print("PASS independent vanilla skeleton: Bip01 arm pair uses local Z reflection")
    fp_reference = (args.source_directory / 'xbase_anim.1st.nif').read_bytes()
    knife_source = (args.source_directory / "w_dagger_dragon.nif").read_bytes()
    for skeleton, source_name in build.OUTPUTS.items():
        first_person = source_name == 'xbase_anim.1st.kf'
        source = (args.source_directory / source_name).read_bytes()
        assert hashlib.sha256(source).hexdigest() == build.SOURCES[source_name]
        original = build.read_kf(source)
        original_tracks = build.tracks(original)
        source_keys = build.animation_keys(original)
        start = source_keys["throwweapon: shoot start"]
        stop = source_keys["throwweapon: shoot follow stop"]
        path = root / "Animations" / skeleton / "requiem_offhand_throw.kf"
        data = path.read_bytes()
        parsed = build.read_kf(data)
        keys = build.animation_keys(parsed)
        assert set(keys) == {f"{build.GROUP}: {k}" for k in ("start", "ready", "release", "recovery", "stop")}
        assert keys[f"{build.GROUP}: start"] == 0
        assert abs(keys[f"{build.GROUP}: release"] - (source_keys["throwweapon: shoot release"] - start)) < 1e-5
        ready=source_keys['throwweapon: shoot max attack']
        old_forward=source_keys['throwweapon: shoot min hit']
        assert abs(keys[f"{build.GROUP}: ready"] - (ready-start)) < 1e-6, 'READY must be the maximum native windup, before the forward Min Hit pose'
        assert abs(keys[f"{build.GROUP}: ready"]-(old_forward-start))>.06
        assert 0 < keys[f"{build.GROUP}: ready"] < keys[f"{build.GROUP}: release"] < keys[f"{build.GROUP}: recovery"] < keys[f"{build.GROUP}: stop"]
        assert path.with_suffix('.yaml').read_text() == build.BLEND_RULES
        assert 'to: "*"' not in build.BLEND_RULES, "Zero blend applies only at own entry"
        owned_tracks = build.tracks(parsed)
        assert build.SOCKET_NAME in owned_tracks, 'The existing throw clock must own its model socket'
        arm_tracks = {name: track for name, track in owned_tracks.items() if name != build.SOCKET_NAME}
        arm_payload = b''.join(build.string(name)+build.encode_track(track)
                               for name, track in sorted(arm_tracks.items()))
        assert hashlib.sha256(arm_payload).hexdigest() == ACCEPTED_ARM_HASHES[source_name], 'Accepted arm/finger tracks changed while adding the socket'
        assert "Bip01 L Clavicle" in arm_tracks and "Bip01 L Hand" in arm_tracks
        assert all(name.startswith("Bip01 L ") and name[8:].startswith(build.ARM_PARTS) for name in arm_tracks)
        if first_person:
            # Run before reproducibility: the former local-only mirror must
            # fail the independent geometry assertion, not merely a new API.
            check_fp_world_reflection(fp_reference, original_tracks, arm_tracks, source_keys, keys)
        assert data == build.build(source, source_name, fp_reference if first_person else None), "Reproducible vanilla provenance"
        reference_name, reference_hash = build.REFERENCES[source_name]
        reference = (args.source_directory/reference_name).read_bytes()
        fragment_path = path.with_name(build.SOCKET_FILE)
        fragment = fragment_path.read_bytes()
        check_socket_attachment(fragment, reference, original_tracks, owned_tracks,
                                source_keys, keys, knife_source, first_person)
        assert fragment == build.build_socket(source, reference, source_name, reference_hash), 'Reproducible supported socket fragment'
        paths.append(fragment_path)
        # Exact source arm keys independently prove READY's actual pose. The
        # old Min Hit and full-windup matrices differ substantially in all rigs.
        for part in ('UpperArm','Forearm','Hand'):
            source_rows=original_tracks['Bip01 R '+part][0][1]
            max_pose=min(source_rows,key=lambda row:abs(row[0]-ready))
            min_hit=min(source_rows,key=lambda row:abs(row[0]-old_forward))
            assert abs(max_pose[0]-ready)<1e-5 and abs(min_hit[0]-old_forward)<1e-5
            left_pose=min(arm_tracks['Bip01 L '+part][0][1],key=lambda row:abs(row[0]-(ready-start)))
            assert abs(left_pose[0]-(ready-start))<1e-5
            right_matrix,left_matrix=matrix(max_pose[1]),matrix(left_pose[1])
            assert max(abs(left_matrix[i][j]-signs[i]*right_matrix[i][j]*signs[j])
                       for i in range(3) for j in range(3))<1e-6
            assert max(abs(matrix(min_hit[1])[i][j]-right_matrix[i][j])
                       for i in range(3) for j in range(3))>.2
        for name, track in owned_tracks.items():
            original_name = 'Weapon Bone' if name == build.SOCKET_NAME else name.replace(" L ", " R ", 1)
            source_track = original_tracks[original_name]
            corrected_clavicle = first_person and name == 'Bip01 L Clavicle'
            if not corrected_clavicle:
                expected = []
                for width, (kind, source_rows) in zip((4, 3, 1), source_track):
                    times = [row[0] for row in source_rows]
                    low = max(0, bisect.bisect_left(times, start)-2)
                    high = min(len(times), bisect.bisect_right(times, stop)+2)
                    expected_rows = []
                    for t, values, extras in source_rows[low:high]:
                        if width == 4:
                            values = values[0], -values[1], -values[2], values[3]
                        elif width == 3:
                            values = values[0], values[1], -values[2]
                            if kind == 2:
                                extras = tuple(-v if i % 3 == 2 else v for i, v in enumerate(extras))
                        expected_rows.append((t-start, values, extras))
                    expected.append((kind, expected_rows))
                assert build.encode_track(track) == build.encode_track(expected), 'Unchanged source-derived curve bytes: '+name
            for width, (kind, rows), (source_kind, source_rows) in zip((4, 3, 1), track, source_track):
                assert kind == source_kind
                if len(source_rows) > 1:
                    assert rows[0][0] <= 0 <= rows[-1][0]
                    assert rows[0][0] <= stop - start <= rows[-1][0]
                elif source_rows:
                    assert len(rows) == 1, 'A native constant channel must remain constant across the whole throw'
                for time, values, extras in rows:
                    match = min(source_rows, key=lambda row: abs(row[0] - start - time))
                    assert abs(match[0] - start - time) < 2e-5
                    if width == 4:
                        assert abs(math.sqrt(sum(v*v for v in values)) - 1) < 0.001
                        old_matrix, new_matrix = matrix(match[1]), matrix(values)
                        # Independent check: quaternion operation equals S R S.
                        signs = (1, 1, -1)
                        if not corrected_clavicle:
                            assert max(abs(new_matrix[i][j] - signs[i] * old_matrix[i][j] * signs[j])
                                       for i in range(3) for j in range(3)) < 1e-6
                    elif width == 3 and not corrected_clavicle:
                        assert max(abs(a-b) for a,b in zip(values,(match[1][0],match[1][1],-match[1][2]))) < 1e-6
                    elif width == 1:
                        assert values == match[1]
                    if kind == 3:
                        assert extras == match[2], "TCB interpolation parameters must survive reflection"
        assert len(data) < len(source) / 5, "No unrelated source animation tracks"
        paths.append(path)
        print(f"PASS {skeleton}: {len(arm_tracks)} unchanged left-only tracks + one owned socket, release {keys[f'{build.GROUP}: release']:.6f}s")
    for model, (source_name, skeleton_name, skeleton_hash) in (build.KNIFE_MODELS | build.KNIFE_RELEASE_MODELS).items():
        animated = model in build.KNIFE_RELEASE_MODELS
        reference = (args.source_directory / skeleton_name).read_bytes()
        animation_source = (args.source_directory / source_name).read_bytes()
        animation = build.read_kf(animation_source)
        keys = build.animation_keys(animation)
        start, stop = keys['throwweapon: shoot max attack'], keys['throwweapon: shoot follow stop']
        knife_path = root / model
        knife = knife_path.read_bytes()
        native_track = build.tracks(animation)['Weapon Bone']
        render_nodes, rendered_points, rendered_handle = check_renderer_root_reset(
            knife, knife_source, native_track, reference, start, grip)
        assert knife == build.build_knife(knife_source, reference, animation_source, source_name, skeleton_hash,grip,animated=animated), "Rebuild static/release knife from native READY pose"
        offset = build.node_transform_offset(knife_source, "W_Dagger_dragon")
        count = struct.unpack_from('<I', knife_source, len(build.HEADER))[0]
        assert struct.unpack_from('<I', knife, len(build.HEADER))[0] == count + (4 if animated else 2)
        assert struct.unpack_from('<i', knife, offset - 6)[0] == -1, 'Record-zero root must never carry the pose controller'
        assert render_nodes[0]['authored'] == (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1)
        assert render_nodes[0]['children'] == (count,)
        pose = render_nodes[count]
        assert pose['name'] == 'RequiemOffhandPose'
        assert pose['controller'] == (count+1 if animated else -1)
        assert pose['children'] == (count+(3 if animated else 1),)
        children_offset=offset+72
        child_count=struct.unpack_from('<I',knife_source,children_offset)[0]
        children=struct.unpack_from('<'+'i'*child_count,knife_source,children_offset+4)
        original_root_end=children_offset+8+4*child_count
        assert struct.unpack_from('<IiI',knife,children_offset)==(1,count,0)
        assert knife[original_root_end-8:len(knife_source)-16] == knife_source[original_root_end:-8], "Every original geometry/material record must be byte-identical"
        original = build.boundary_value(native_track[1], start, None)
        transformed = pose['authored']
        assert max(abs(a-b) for a,b in zip(transformed[:3],(original[0],original[1],-original[2])))<1e-6
        r = transformed[3:12]
        determinant = r[0]*(r[4]*r[8]-r[5]*r[7])-r[1]*(r[3]*r[8]-r[5]*r[6])+r[2]*(r[3]*r[7]-r[4]*r[6])
        assert abs(determinant - 1) < 1e-5, "No negative-scale/mirrored triangle winding"
        paths.append(knife_path)
        reader = build.Reader(knife)
        reader.pos = len(knife_source)-16
        assert reader.string() == 'NiNode' and reader.string() == 'RequiemOffhandPose'
        assert reader.take('iiH') == (-1,count+1 if animated else -1,0x000c)
        assert reader.take('f'*13) == transformed
        assert reader.take('fffII') == (0,0,0,0,0)
        assert reader.take('IiI') == (1,count+(3 if animated else 1),0)
        if not animated:
            assert build.string('NiKeyframeController') not in knife, "Unlimited hold must have no free-running clock"
            check_grip_node(reader,grip,children)
            assert reader.take('Ii')==(1,0) and reader.pos==len(knife)
            print(f"PASS {knife_path.name}: root-reset-safe non-root static READY pose, all blade/handle vertices preserved")
            continue
        # Read actual appended controller references, timing and data; they must
        # animate only the non-root pose and have active+CLAMP (not CYCLE) flags.
        assert reader.string() == 'NiKeyframeController'
        next_ref, flags, frequency, phase, t0, t1, target, data_ref = reader.take('iHffffii')
        assert (next_ref, flags, frequency, phase, t0, target, data_ref) == (-1, 0x000c, 1.0, 0.0, 0.0, count, count+2), 'Controller must target the non-root Pose record'
        assert abs(t1 - (stop-start)) < 1e-6
        assert reader.string() == 'NiKeyframeData'
        track = build.read_keyframe_data(reader)
        check_grip_node(reader,grip,children)
        assert reader.take('Ii') == (1, 0) and reader.pos == len(knife)
        original_track = native_track
        for width, (kind, rows), (original_kind, original_rows) in zip((4,3,1), track, original_track):
            assert kind == original_kind
            for time, values, extras in rows:
                source_row = min(original_rows, key=lambda row: abs(row[0]-start-time))
                assert abs(source_row[0]-start-time) < 2e-5
                if width == 4:
                    native, owned = matrix(source_row[1]), matrix(values)
                    signs = (1,1,-1)
                    assert max(abs(owned[i][j]-signs[i]*native[i][j]*signs[j]) for i in range(3) for j in range(3)) < 1e-6
                elif width == 3:
                    assert values == (source_row[1][0],source_row[1][1],-source_row[1][2])
                    if kind == 2:
                        assert extras == tuple(v*(-1 if i%3==2 else 1) for i,v in enumerate(source_row[2]))
                else:
                    assert values == source_row[1]
                if kind == 3:
                    assert extras == source_row[2]
        q0 = build.boundary_value(track[0],0,None)
        p0 = build.boundary_value(track[1],0,None)
        assert max(abs(a-b) for a,b in zip(p0,transformed[:3]))<1e-6
        assert max(abs(a-b) for a,b in zip(build.quaternion_matrix(q0),transformed[3:12]))<1e-6, 'Sampled animated frame zero must match the static non-root READY pose without a pop'
        qr = min(track[0][1], key=lambda row: abs(row[0]-(keys['throwweapon: shoot release']-start)))[1]
        assert abs(sum(a*b for a,b in zip(q0,qr))) < 0.8, "Real substantial relative motion must replace static grip"
        static_model = model.replace('offhand_throw_knife_release','offhand_throw_knife')
        static_bytes = (root/static_model).read_bytes()
        static_nodes, static_points, static_handle = check_renderer_root_reset(
            static_bytes, knife_source, native_track, reference, start, grip)
        assert pose['authored'] == static_nodes[count]['authored'], "Swap starts at precisely the same non-root READY pose"
        for shape in rendered_points:
            assert max(abs(a-b) for current,held in zip(rendered_points[shape],static_points[shape])
                       for a,b in zip(current,held)) < 1e-5, 'Actual root-reset static/release frame-zero geometry must agree'
        assert max(abs(a-b) for a,b in zip(rendered_handle,static_handle)) < 1e-5
        print(f"PASS {knife_path.name}: clamped non-root READY→stop controller, root-reset frame-zero continuity, original geometry unchanged")
    if args.niftest:
        subprocess.run([str(args.niftest), *map(str, paths)], check=True)
        print("PASS actual OpenMW niftest for five actor KFs, five supported socket fragments and six retained static/release knives")
    print("Visual pose/FP/TP/beast appearance: UNTESTED in-game")


if __name__ == "__main__":
    main()
