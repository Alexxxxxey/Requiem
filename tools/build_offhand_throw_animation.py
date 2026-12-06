"""Build a left-arm throw and its owned model socket from vanilla animation data.

Usage: python3 tools/build_offhand_throw_animation.py EXTRACTED_MESHES_DIRECTORY
Extract xbase_anim.1st.kf, xbase_anim.kf, xbase_animkna.kf, xbase_anim.1st.nif
and meshes/w/w_dagger_dragon.nif (without hierarchy) with bsatool first. Held
knife variants also need xbase_anim.nif and xbase_animkna.nif reference skeletons.
No Blender, third-party animation, skeleton, weapon bone or installed asset is
modified. This is an asset prototype: native visual acceptance remains required.

Vanilla Bip01 arm pairs use reflected local Z coordinates. Reflection S=diag
(1,1,-1) conjugates rotations (w,x,y,z)->(w,-x,-y,z), mirrors translation Z,
and preserves scale and TCB parameters. Finger/controller names change R->L.
Clavicle/arm/hand/finger tracks stay isolated from right, torso, camera and root
bones. The source Weapon Bone curve is renamed to a unique owned socket under
the left Hand, never the native/right Weapon Bone. A tiny BONE-marked skeleton
extension injects that socket through OpenMW's supported additional-animation
sources. Any selected original weapon model can attach there without copied
model variants or a separate VFX motion clock. Two surrounding keys are retained
at each boundary so native linear/TCB interpolation remains available.
FP additionally composes a source-derived rigid correction into the left
clavicle: its native parent frame is tilted, so local-Z reflection alone does
not mirror the hand around the eye. No parent or right-hand track is changed.
"""

import argparse
import bisect
import hashlib
import json
import math
import struct
import tempfile
from pathlib import Path

from check_project import library_runner

HEADER = b"NetImmerse File Format, Version 4.0.0.2\n" + struct.pack("<I", 0x04000002)
GROUP = "requiemoffhandthrow"
SOCKET_NAME = "Bip01 L Requiem Throw"
SOCKET_PARENT = "Bip01 L Hand"
SOCKET_FILE = "requiem_offhand_throw_socket.nif"
SOURCES = {
    "xbase_anim.1st.kf": "0d3b4b29797879d0491fd3d061db7a71094d2f7154470678f3096cf235f6bb15",
    "xbase_anim.kf": "be084c4814b951f50d34c0e41787dd920cb945ad4da149c9a64390d989ec635b",
    "xbase_animkna.kf": "3b767078b91c5dfc48367d98e862d371653a749b34d959f65da509d6e77efd68",
}
OUTPUTS = {
    "xbase_anim.1st": "xbase_anim.1st.kf",
    "xbase_animkna.1st": "xbase_anim.1st.kf",
    "xbase_anim": "xbase_anim.kf",
    "xbase_anim_female": "xbase_anim.kf",
    "xbase_animkna": "xbase_animkna.kf",
}
# Female TP and beast FP vanilla files have no ThrowWeapon group. Their arm
# names match these existing humanoid sources; appearance needs native review.
KNIFE_SHA256 = "1f0372774f5e698357ffa8398e9f72bcdd4d170dd1ac45fe4a02399cfb56f7be"
SKELETON_SHA256 = "3083d7afb213c07c989eb8241a7ad7b72a525f9e069cef6d008e1b4517836b27"
REFERENCES = {
    "xbase_anim.1st.kf": ("xbase_anim.1st.nif", SKELETON_SHA256),
    "xbase_anim.kf": ("xbase_anim.nif", "64c358a5984c4bc753f844c38d57f9778b4d104a661aeb95c394331689c8ac3a"),
    "xbase_animkna.kf": ("xbase_animkna.nif", "23d3d89fe70cb224fe5cb1ff88b7b6d11f2c31a47ef8db28b2501f2788b9513f"),
}
KNIFE_MODEL = "meshes/requiem/offhand_throw_knife.nif"
KNIFE_MODELS = {
    KNIFE_MODEL: ("xbase_anim.1st.kf", "xbase_anim.1st.nif", SKELETON_SHA256),
    "meshes/requiem/offhand_throw_knife_third_person.nif": (
        "xbase_anim.kf", "xbase_anim.nif", "64c358a5984c4bc753f844c38d57f9778b4d104a661aeb95c394331689c8ac3a"),
    "meshes/requiem/offhand_throw_knife_beast.nif": (
        "xbase_animkna.kf", "xbase_animkna.nif", "23d3d89fe70cb224fe5cb1ff88b7b6d11f2c31a47ef8db28b2501f2788b9513f"),
}
KNIFE_RELEASE_MODELS = {model.replace("offhand_throw_knife", "offhand_throw_knife_release"): value
                        for model, value in KNIFE_MODELS.items()}
BLEND_RULES = ('blending_rules:\n'
    '  - from: "*"\n    to: "requiemoffhandthrow:start"\n    duration: 0\n    easing: "linear"\n'
    '  - from: "*"\n    to: "requiemoffhandthrow:ready"\n    duration: 0\n    easing: "linear"\n')
TYPES = ("NiSequenceStreamHelper", "NiTextKeyExtraData", "NiStringExtraData",
         "NiKeyframeController", "NiKeyframeData")
ARM_PARTS = ("Clavicle", "UpperArm", "Forearm", "Hand", "Finger")


def u32(value):
    return struct.pack("<I", value)


def i32(value):
    return struct.pack("<i", value)


def string(value):
    data = value.encode("ascii")
    return u32(len(data)) + data


def block(kind, payload):
    return string(kind) + payload


class Reader:
    def __init__(self, data):
        self.data, self.pos = data, 0

    def take(self, fmt):
        values = struct.unpack_from("<" + fmt, self.data, self.pos)
        self.pos += struct.calcsize("<" + fmt)
        return values[0] if len(values) == 1 else values

    def string(self):
        count = self.take("I")
        value = self.data[self.pos:self.pos + count].decode("ascii")
        self.pos += count
        return value


def read_keyframe_data(reader):
    value = []
    for width in (4, 3, 1):
        num = reader.take("I")
        interpolation = reader.take("I") if num else 1
        assert interpolation in (1, 2, 3), (width, interpolation)
        extras = 3 if interpolation == 3 else width * 2 if interpolation == 2 and width != 4 else 0
        keys = []
        for _key in range(num):
            row = reader.take("f" * (1 + width + extras))
            keys.append((row[0], tuple(row[1:1 + width]), tuple(row[1 + width:])))
        value.append((interpolation, keys))
    return value


def read_kf(data):
    """Strict parser for the five block types used by vanilla 4.0.0.2 KF."""
    assert data.startswith(HEADER), "Expected NetImmerse 4.0.0.2"
    reader = Reader(data)
    reader.pos = len(HEADER)
    count = reader.take("I")
    result = []
    for _ in range(count):
        kind = reader.string()
        assert kind in TYPES, kind
        if kind == "NiSequenceStreamHelper":
            value = (reader.string(), reader.take("i"), reader.take("i"))
        elif kind == "NiTextKeyExtraData":
            next_ref, size, key_count = reader.take("iiI")
            value = (next_ref, size, [(reader.take("f"), reader.string()) for _ in range(key_count)])
        elif kind == "NiStringExtraData":
            value = (reader.take("i"), reader.take("I"), reader.string())
        elif kind == "NiKeyframeController":
            value = reader.take("iHffffii")
        else:
            value = read_keyframe_data(reader)
        result.append((kind, value))
    roots = [reader.take("i") for _ in range(reader.take("I"))]
    assert reader.pos == len(data), (reader.pos, len(data))
    assert roots == [0]
    return result


def animation_keys(blocks):
    output = {}
    for kind, value in blocks:
        if kind == "NiTextKeyExtraData":
            for time, text in value[2]:
                for row in text.splitlines():
                    output[row.strip().lower()] = time
    return output


def tracks(blocks):
    """Sequence helpers pair their string and controller chains in order."""
    root = blocks[0][1]
    extra = blocks[root[1]][1][0]
    controller = root[2]
    output = {}
    while extra != -1:
        name_row = blocks[extra]
        ctrl_row = blocks[controller]
        assert name_row[0] == "NiStringExtraData" and ctrl_row[0] == "NiKeyframeController"
        data_ref = ctrl_row[1][-1]
        assert blocks[data_ref][0] == "NiKeyframeData"
        output[name_row[1][2]] = blocks[data_ref][1]
        extra, controller = name_row[1][0], ctrl_row[1][0]
    assert controller == -1
    return output


def mirror_value(value, width):
    if width == 4:
        w, x, y, z = value
        return w, -x, -y, z
    if width == 3:
        x, y, z = value
        return x, y, -z
    return value


def mirror_track(track, start, stop):
    output = []
    for width, (interpolation, rows) in zip((4, 3, 1), track):
        times = [row[0] for row in rows]
        left = max(0, bisect.bisect_left(times, start) - 2)
        right = min(len(rows), bisect.bisect_right(times, stop) + 2)
        mirrored = []
        for time, value, extra in rows[left:right]:
            if width == 4:
                norm = math.sqrt(sum(v * v for v in value))
                assert abs(norm - 1) < 0.001
            if interpolation == 2 and width == 3:
                extra = mirror_value(extra[:3], 3) + mirror_value(extra[3:], 3)
            mirrored.append((time - start, mirror_value(value, width), extra))
        output.append((interpolation, mirrored))
    return output


def encode_track(track):
    data = bytearray()
    for interpolation, rows in track:
        data += u32(len(rows))
        if rows:
            data += u32(interpolation)
        for time, value, extra in rows:
            data += struct.pack("<" + "f" * (1 + len(value) + len(extra)), time, *value, *extra)
    return data


def build(source, source_name, reference_skeleton=None):
    assert hashlib.sha256(source).hexdigest() == SOURCES[source_name], "Expected unchanged vanilla source KF"
    original = read_kf(source)
    text = animation_keys(original)
    start = text["throwweapon: shoot start"]
    release = text["throwweapon: shoot release"]
    ready = text["throwweapon: shoot max attack"]
    recovery = text["throwweapon: shoot follow start"]
    stop = text["throwweapon: shoot follow stop"]
    arm = [(name.replace(" R ", " L ", 1), mirror_track(track, start, stop))
           for name, track in tracks(original).items()
           if name.startswith("Bip01 R ") and name[8:].startswith(ARM_PARTS)]
    if source_name == "xbase_anim.1st.kf":
        assert reference_skeleton is not None, "FP screen mirroring needs the native reference skeleton"
        rotation, translation = fp_mirror_correction(source, reference_skeleton)
        arm = [(name, transform_track(track, rotation, translation)
                if name == "Bip01 L Clavicle" else track) for name, track in arm]
    assert 10 <= len(arm) <= 19, [name for name, _ in arm]
    # The socket shares the actual LeftArm animation clock, including the
    # engine-clamped READY hold and resumed release. No actor weapon bone is
    # targeted, and the already accepted arm/finger curves remain untouched.
    arm.append((SOCKET_NAME, mirror_track(tracks(original)["Weapon Bone"], start, stop)))
    count = len(arm)
    first_controller, first_data = 2 + count, 2 + count * 2
    data = bytearray(HEADER + u32(2 + count * 3))
    data += block("NiSequenceStreamHelper", string("") + i32(1) + i32(first_controller))
    keys = [(0.0, "start"), (ready - start, "ready"), (release - start, "release"),
            (recovery - start, "recovery"), (stop - start, "stop")]
    payload = i32(2) + u32(0) + u32(len(keys))
    for time, key in keys:
        payload += struct.pack("<f", time) + string(f"{GROUP}: {key}")
    data += block("NiTextKeyExtraData", payload)
    for index, (name, _track) in enumerate(arm):
        data += block("NiStringExtraData", i32(3 + index if index + 1 < count else -1)
                      + u32(len(name) + 4) + string(name))
    for index in range(count):
        data += block("NiKeyframeController", struct.pack("<iHffffii",
            first_controller + index + 1 if index + 1 < count else -1,
            0x000c, 1.0, 0.0, 0.0, stop - start, -1, first_data + index))
    for _name, track in arm:
        data += block("NiKeyframeData", encode_track(track))
    data += u32(1) + i32(0)
    read_kf(data)
    return bytes(data)


def node_transform_offset(data, name):
    marker = string(name)
    offset = data.find(marker)
    assert offset >= 0 and data.find(marker, offset + len(marker)) < 0, name
    return offset + len(marker) + 10  # extra-data, controller and flags


def quaternion_matrix(value):
    w, x, y, z = value
    return (1-2*y*y-2*z*z, 2*x*y-2*z*w, 2*x*z+2*y*w,
            2*x*y+2*z*w, 1-2*x*x-2*z*z, 2*y*z-2*x*w,
            2*x*z-2*y*w, 2*y*z+2*x*w, 1-2*x*x-2*y*y)


def boundary_value(channel, time, fallback):
    """Sample a native key group as OpenMW 0.51's ValueInterpolator does.

    components/nifosg/controller.hpp uses shortest-path SLERP for every
    quaternion interpolation type (including TCB), and cubic Hermite for
    Quadratic position/scale. nif/nifkey.hpp stores InTan before OutTan;
    these tangents already include their time span, so do not multiply by dt.
    No approximate/nearest-key READY sampling is used.
    """
    interpolation, rows = channel
    if not rows:
        return fallback
    if time <= rows[0][0] or len(rows) == 1:
        return rows[0][1]
    index = bisect.bisect_left([row[0] for row in rows], time)
    if index == len(rows):
        return rows[-1][1]
    b = rows[index]
    if b[0] == time:
        return b[1]
    a = rows[index-1]
    t = (time-a[0])/(b[0]-a[0])
    if len(a[1]) == 4:
        # osg::Quat::slerp: select the shortest arc, using its linear limit
        # for nearly identical orientations. Quaternion TCB extras are not
        # used by the engine and must not introduce anticipatory rotation.
        cosine = sum(x*y for x,y in zip(a[1],b[1]))
        end = b[1]
        if cosine < 0:
            cosine, end = -cosine, tuple(-v for v in end)
        if 1-cosine > 1e-5:
            angle = math.acos(min(1.0,cosine))
            s0, s1 = math.sin((1-t)*angle)/math.sin(angle), math.sin(t*angle)/math.sin(angle)
        else:
            s0, s1 = 1-t, t
        return tuple(s0*x+s1*y for x,y in zip(a[1],end))
    if interpolation == 1:
        return tuple(x+(y-x)*t for x,y in zip(a[1],b[1]))
    assert interpolation == 2, "Only native Linear/Quadratic vector READY channels are supported"
    width = len(a[1])
    t2, t3 = t*t, t*t*t
    weights = 2*t3-3*t2+1, -2*t3+3*t2, t3-2*t2+t, t3-t2
    return tuple(weights[0]*a[1][i]+weights[1]*b[1][i]
                 +weights[2]*a[2][width+i]+weights[3]*b[2][i] for i in range(width))


def rotate(matrix, vector):
    return tuple(sum(matrix[i*3+j]*vector[j] for j in range(3)) for i in range(3))


def multiply_matrix(a, b):
    return tuple(sum(a[i*3+k]*b[k*3+j] for k in range(3)) for i in range(3) for j in range(3))


def multiply_quaternion(a, b):
    w, x, y, z = a
    v, i, j, k = b
    return (w*v-x*i-y*j-z*k, w*i+x*v+y*k-z*j,
            w*j-x*k+y*v+z*i, w*k+x*j-y*i+z*v)


def matrix_quaternion(r):
    # The correction is a proper rigid rotation (two composed reflections).
    # Branch on the largest component to remain stable near a half-turn.
    if r[0]+r[4]+r[8] > 0:
        s = math.sqrt(1+r[0]+r[4]+r[8])*2
        q = (s/4, (r[7]-r[5])/s, (r[2]-r[6])/s, (r[3]-r[1])/s)
    elif r[0] > r[4] and r[0] > r[8]:
        s = math.sqrt(1+r[0]-r[4]-r[8])*2
        q = ((r[7]-r[5])/s, s/4, (r[1]+r[3])/s, (r[2]+r[6])/s)
    elif r[4] > r[8]:
        s = math.sqrt(1+r[4]-r[0]-r[8])*2
        q = ((r[2]-r[6])/s, (r[1]+r[3])/s, s/4, (r[5]+r[7])/s)
    else:
        s = math.sqrt(1+r[8]-r[0]-r[4])*2
        q = ((r[3]-r[1])/s, (r[2]+r[6])/s, (r[5]+r[7])/s, s/4)
    norm = math.sqrt(sum(v*v for v in q))
    return tuple(v/norm for v in q)


def transform_track(track, rotation, translation):
    """Compose one rigid parent-space correction, preserving interpolation."""
    q = matrix_quaternion(rotation)
    result = []
    for width, (kind, rows) in zip((4, 3, 1), track):
        transformed = []
        for time, value, extra in rows:
            if width == 4:
                value = multiply_quaternion(q, value)
            elif width == 3:
                value = tuple(a+b for a,b in zip(rotate(rotation, value), translation))
                if kind == 2:
                    extra = rotate(rotation, extra[:3])+rotate(rotation, extra[3:])
            transformed.append((time, value, extra))
        result.append((kind, transformed))
    return result


def fp_mirror_correction(source_animation, skeleton):
    """Mirror FP around the native eye, without driving torso/right bones.

    Native clavicle local Z is about 13 degrees away from camera-right. The
    common SRS reflection therefore puts the left hand inward and changes its
    depth. Compose F_camera * F_old into ONLY the clavicle. A rigid transform
    preserves the native SLERP/Hermite curves, their tangents and key times.
    The hash-locked FP parents/eye match idle1h throughout windup and READY.
    The left-only route retains that idle parent frame during release/recovery
    too; native post-READY torso bob is not transferred to either parent.
    """
    assert hashlib.sha256(skeleton).hexdigest() == SKELETON_SHA256
    animation = read_kf(source_animation)
    native = tracks(animation)
    keys = animation_keys(animation)
    first, ready = (keys['throwweapon: shoot '+key] for key in ('start', 'max attack'))
    last = ready
    parent_chain = ('Bip01', 'Bip01 Pelvis', 'Bip01 Spine', 'Bip01 Spine1', 'Bip01 Spine2', 'Bip01 Neck')
    eye_chain = parent_chain+('Bip01 Head', 'Camera')
    identity = (1,0,0,0,1,0,0,0,1)

    def local(name, time):
        values = struct.unpack_from('<13f', skeleton, node_transform_offset(skeleton, name))
        track = native.get(name, ((1,[]),(1,[]),(1,[])))
        q = boundary_value(track[0], time, None)
        if q is None:
            rotation = values[3:12]
        else:
            length = math.sqrt(sum(v*v for v in q))
            rotation = quaternion_matrix(tuple(v/length for v in q))
        position = boundary_value(track[1], time, values[:3])
        scale = boundary_value(track[2], time, (values[12],))[0]
        assert abs(scale-1) < 1e-6, 'Expected unit-scale native FP reference'
        return rotation, position

    def world(chain, time):
        rotation, position = identity, (0,0,0)
        for name in chain:
            r, p = local(name, time)
            position = tuple(a+b for a,b in zip(position, rotate(rotation, p)))
            rotation = multiply_matrix(rotation, r)
        return rotation, position

    parent, _ = world(parent_chain, ready)
    _, eye = world(eye_chain, ready)
    samples = {first, ready, last, keys['idle1h: start'], keys['idle1h: loop stop']}
    for name in eye_chain:
        for _, rows in native.get(name, ()):
            times = sorted({first, last, *(time for time,_,_ in rows if first <= time <= last)})
            samples.update(times)
            samples.update((a+b)/2 for a,b in zip(times,times[1:]))
    reference = (parent, world(parent_chain, ready)[1], eye)
    for time in samples:
        r, p = world(parent_chain, time)
        c = world(eye_chain, time)[1]
        error = max(abs(a-b) for actual, expected in zip((r,p,c),reference)
                    for a,b in zip(actual,expected))
        assert error < 5e-5, f'FP parent/eye reference must remain static: time={time}, error={error}, pose={(r,p,c)}'
    inverse = tuple(parent[j*3+i] for i in range(3) for j in range(3))
    # F_camera in parent coordinates. Its translation comes from the actual
    # Camera node (through Head), not actor origin or the neck joint.
    reflected_parent = tuple((-1 if i == 0 else 1)*parent[i*3+j]
                             for i in range(3) for j in range(3))
    reflection = multiply_matrix(inverse, reflected_parent)
    rotation = tuple(reflection[i*3+j]*(-1 if j == 2 else 1)
                     for i in range(3) for j in range(3))
    parent_position = reference[1]
    shift = (2*(eye[0]-parent_position[0]), 0, 0)
    translation = rotate(inverse, shift)
    # Reject a reflection/scale sneaking into a quaternion correction.
    reconstructed = quaternion_matrix(matrix_quaternion(rotation))
    assert max(abs(a-b) for a,b in zip(rotation,reconstructed)) < 1e-6
    return rotation, translation


def read_grip(root):
    """Read the actual central developer config via the project's Lua runner."""
    with tempfile.TemporaryDirectory(prefix='requiem-offhand-grip-') as directory:
        path = Path(directory)
        output, script = path/'grip.tsv', path/'export.lua'
        script.write_text("""package.path=%s..'/?.lua;'..package.path
local g=assert(require('scripts.Requiem.balance_config').offhandThrowTest.holdGrip)
local out=assert(io.open(%s,'wb'))
out:write(string.format('%%.17g\\t%%.17g\\t%%.17g\\t%%.17g\\t%%.17g\\t%%.17g\\t%%.17g',
g.angleDegrees,g.axis.x,g.axis.y,g.axis.z,g.pivot.x,g.pivot.y,g.pivot.z));out:close()
""" % (json.dumps(str(Path(root).resolve())),json.dumps(str(output))))
        library_runner()(script, True)
        values = tuple(map(float, output.read_text().split('\t')))
    assert len(values)==7 and all(math.isfinite(v) for v in values)
    assert sum(v*v for v in values[1:4])>0
    return values


def grip_transform(grip):
    angle, x, y, z, cx, cy, cz = grip
    length=math.sqrt(x*x+y*y+z*z)
    sine=math.sin(math.radians(angle)*0.5)/length
    rotation=quaternion_matrix((math.cos(math.radians(angle)*0.5),x*sine,y*sine,z*sine))
    pivot=(cx,cy,cz)
    translation=tuple(pivot[i]-sum(rotation[i*3+j]*pivot[j] for j in range(3)) for i in range(3))
    return translation, rotation


def build_socket(source_animation, reference_skeleton, source_name, skeleton_hash):
    """A supported OpenMW skeleton extension, containing no weapon geometry.

    animation.cpp loadBonesFromFile/injectCustomBones copies the BONE-marked
    node below the existing actor node matching its source parent name. The
    node is then in the actor nodemap before additional KFs are loaded; ancestry
    under L Hand assigns its controller to LeftArm. No installed skeleton is
    replaced. Record zero stays identity because the MW reader resets it.
    """
    assert hashlib.sha256(source_animation).hexdigest() == SOURCES[source_name]
    assert hashlib.sha256(reference_skeleton).hexdigest() == skeleton_hash
    animation = read_kf(source_animation)
    first = animation_keys(animation)["throwweapon: shoot start"]
    native = tracks(animation)["Weapon Bone"]
    fallback = struct.unpack_from("<13f", reference_skeleton,
                                node_transform_offset(reference_skeleton, "Weapon Bone"))
    position = boundary_value(native[1], first, fallback[:3])
    rotation = quaternion_matrix(boundary_value(native[0], first, (1, 0, 0, 0)))
    scale = boundary_value(native[2], first, (fallback[12],))[0]
    signs = (1, 1, -1)
    mirrored = tuple(position[i]*signs[i] for i in range(3))
    mirrored += tuple(rotation[i*3+j]*signs[i]*signs[j] for i in range(3) for j in range(3))
    mirrored += (scale,)
    return skeleton_socket("RequiemOffhandSocketRoot", SOCKET_PARENT, SOCKET_NAME, mirrored)


def skeleton_socket(root_name, parent_name, socket_name, transform):
    """Write a BONE-tagged OpenMW attachment under an existing skeleton node."""
    return skeleton_sockets(root_name, parent_name, [(socket_name, transform)])


def skeleton_sockets(root_name, parent_name, sockets):
    """Attach independent BONE-tagged sockets directly to the same parent."""
    identity = (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1)

    def node(name, transform, children, extra=-1):
        return block("NiNode", string(name)+i32(extra)+i32(-1)
                     +struct.pack("<H13f3f", 0x000c, *transform, 0, 0, 0)
                     +u32(0)+u32(0)+u32(len(children))
                     +b"".join(i32(child) for child in children)+u32(0))

    data = HEADER+u32(2+2*len(sockets))
    data += node(root_name, identity, (1,))
    data += node(parent_name, identity, range(2, 2+2*len(sockets), 2))
    for index, (socket_name, transform) in enumerate(sockets):
        data += node(socket_name, transform, (), extra=3+2*index)
        data += block("NiStringExtraData", i32(-1)+u32(8)+string("BONE"))
    return data+u32(1)+i32(0)


def build_knife(source, reference_skeleton, source_animation, source_name, skeleton_hash, grip, animated=False):
    """Static READY grip, or an owned clamped Weapon Bone RELEASE controller.

    Source root transform and existing geometry records remain unchanged. Only
    its child link and header count differ; owned records are appended before
    the original footer. The native hand-relative Weapon Bone animation
    plays inside this VFX, never on the actor's actual/right Weapon Bone.
    Static grip has no controller and can remain indefinitely during READY.
    The release VFX's fresh clock starts when the held body KF resumes at READY.

    OpenMW's NiNode reader discards record-zero transforms for these MW models.
    Keep that root at identity and put placement/controller on a non-root pose
    node, so both static and animated states survive the actual loader.
    Static placement starts at native READY. A separate child node applies the
    explicit central TEST grip calibration about the chosen handle pivot,
    preserving that contact point and all original native motion curves.
    """
    assert hashlib.sha256(source).hexdigest() == KNIFE_SHA256
    assert hashlib.sha256(reference_skeleton).hexdigest() == skeleton_hash
    assert hashlib.sha256(source_animation).hexdigest() == SOURCES[source_name]
    animation = read_kf(source_animation)
    text = animation_keys(animation)
    ready, stop = text["throwweapon: shoot max attack"], text["throwweapon: shoot follow stop"]
    native_track = tracks(animation)["Weapon Bone"]
    track = mirror_track(native_track, ready, stop)
    offset = node_transform_offset(reference_skeleton, "Weapon Bone")
    values = struct.unpack_from("<13f", reference_skeleton, offset)
    translation = boundary_value(native_track[1], ready, values[:3])
    rotation = quaternion_matrix(boundary_value(native_track[0], ready, (1,0,0,0)))
    scale = boundary_value(native_track[2], ready, (values[12],))[0]
    signs = (1, 1, -1)
    mirrored = tuple(translation[i] * signs[i] for i in range(3))
    mirrored += tuple(rotation[i*3+j] * signs[i] * signs[j] for i in range(3) for j in range(3))
    mirrored += (scale,)
    data = bytearray(source)
    root = node_transform_offset(source, "W_Dagger_dragon")
    assert struct.unpack_from('<13f', source, root) == (0,0,0,1,0,0,0,1,0,0,0,1,1)
    old_count = struct.unpack_from("<I", source, len(HEADER))[0]
    assert struct.unpack_from("<i", source, root - 6)[0] == -1
    assert source[-8:] == u32(1) + i32(0)
    # Root -> owned pose -> owned grip -> original shapes. The root cannot
    # carry placement: NiNode::read resets record zero before nifosg sees it.
    children_offset = root + 52 + 12
    assert struct.unpack_from('<II',source,children_offset)==(0,0), 'Expected no root properties/bounds'
    children_offset += 8
    child_count = struct.unpack_from('<I',source,children_offset)[0]
    children = struct.unpack_from('<'+'i'*child_count,source,children_offset+4)
    children_end = children_offset+4+4*child_count
    assert child_count==3 and struct.unpack_from('<I',source,children_end)[0]==0
    pose_id = old_count
    controller_id = old_count+1 if animated else -1
    grip_id = old_count+(3 if animated else 1)
    struct.pack_into("<I", data, len(HEADER), old_count + (4 if animated else 2))
    data=data[:children_offset]+u32(1)+i32(pose_id)+u32(0)+data[children_end+4:]
    pose_node=block('NiNode',string('RequiemOffhandPose')+i32(-1)+i32(controller_id)
        +struct.pack('<H13f3f',0x000c,*mirrored,0.0,0.0,0.0)
        +u32(0)+u32(0)+u32(1)+i32(grip_id)+u32(0))
    translation,rotation=grip_transform(grip)
    grip_node=block('NiNode',string('RequiemOffhandGrip')+i32(-1)+i32(-1)
        +struct.pack('<H13f3f',0x000c,*translation,*rotation,1.0,0.0,0.0,0.0)
        +u32(0)+u32(0)+u32(len(children))+b''.join(i32(i) for i in children)+u32(0))
    if not animated:
        return bytes(data[:-8])+pose_node+grip_node+bytes(data[-8:])
    controller = block("NiKeyframeController", struct.pack("<iHffffii",
        -1, 0x000c, 1.0, 0.0, 0.0, stop - ready, pose_id, old_count + 2))
    return bytes(data[:-8]) + pose_node + controller + block("NiKeyframeData", encode_track(track)) + grip_node + bytes(data[-8:])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_directory", type=Path)
    parser.add_argument("--output-root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    grip=read_grip(Path(__file__).resolve().parents[1])
    fp_skeleton = (args.source_directory / 'xbase_anim.1st.nif').read_bytes()
    for skeleton, source_name in OUTPUTS.items():
        source = (args.source_directory / source_name).read_bytes()
        reference_name, reference_hash = REFERENCES[source_name]
        reference = (args.source_directory / reference_name).read_bytes()
        path = args.output_root / "Animations" / skeleton / "requiem_offhand_throw.kf"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(build(source, source_name, fp_skeleton if source_name == 'xbase_anim.1st.kf' else None))
        path.with_suffix('.yaml').write_text(BLEND_RULES)
        print(f"{path}: {path.stat().st_size} bytes; vanilla {source_name}")
        socket = path.with_name(SOCKET_FILE)
        socket.write_bytes(build_socket(source, reference, source_name, reference_hash))
        print(f"{socket}: {socket.stat().st_size} bytes; supported BONE socket under {SOCKET_PARENT}")
    for model, (source_name, skeleton_name, skeleton_hash) in (KNIFE_MODELS | KNIFE_RELEASE_MODELS).items():
        knife = args.output_root / model
        knife.parent.mkdir(parents=True, exist_ok=True)
        knife.write_bytes(build_knife((args.source_directory / "w_dagger_dragon.nif").read_bytes(),
                                     (args.source_directory / skeleton_name).read_bytes(),
                                     (args.source_directory / source_name).read_bytes(), source_name, skeleton_hash,grip,
                                     animated=model in KNIFE_RELEASE_MODELS))
        kind = 'release-motion' if model in KNIFE_RELEASE_MODELS else 'static-ready-grip'
        print(f"{knife}: {knife.stat().st_size} bytes; {kind} from vanilla {source_name}")


if __name__ == "__main__":
    main()
