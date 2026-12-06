"""Author the optional Cities whistle from the stock rig dimensions and a synthesized breath tone."""
import argparse
import hashlib
import io
import math
from pathlib import Path
import struct
import wave

from build_casting_animation import RIGS, SOURCES, arm_pose, bone_parent, reference_pose, mix
from build_guard_animation import fist_finger_rotation, qmix
from build_bed_animation import add, aim, axis, dot, encode_sequence, inverse, mul, scale, sub, turn, unit

ROOT = Path(__file__).resolve().parents[1]/'optional/requiem_cities_lite'
GROUP = 'rqcitywhistle'


def cross(left, right):
    return (left[1]*right[2]-left[2]*right[1],
        left[2]*right[0]-left[0]*right[2], left[0]*right[1]-left[1]*right[0])


# Authored joint angles. Third-person middle joints cover the stock paired
# phalanges. The first-person rig has separate proximal/middle/distal bones.
FINGER_POSES = {
    'human': {
        'index': dict(fan=7.8, base=16.0, middle=99.9, tip=0, roll=15),
        'thumb': dict(spread=37.3, base=9.1, middle=58.4, tip=0, roll=-30.8),
    },
    'beast': {
        'index': dict(fan=10.8, base=5.7, middle=105.9, tip=0, roll=15),
        'thumb': dict(spread=17.6, base=14.5, middle=56.7, tip=0, roll=-43.3),
    },
    'first': {
        'index': dict(fan=17.0, base=21.7, middle=55.4, tip=54.8, roll=15),
        'thumb': dict(spread=45.2, base=8.9, middle=25.5, tip=25.0, roll=-29.9),
    },
}

# Distal pad centers measured on the read-only body meshes used for review.
# They locate skin contact; the missing end joint is not another bone length.
PAD_POINTS = {
    False: {0: (1.54, -.11, -.37), 1: (3.64, .40, .15)},
    True: {0: (1.94, .13, -.34), 1: (1.99, -.16, .02)},
}


def finger_pad(rest, rotations, digit, offset):
    position, rotation = (0, 0, 0), (1, 0, 0, 0)
    for name in sorted(n for n in rest if n.startswith('Bip01 R Finger'+str(digit))):
        position = add(position, turn(rotation, rest[name][0]))
        rotation = mul(rotation, rotations[name])
    return add(position, turn(rotation, offset))


def closed_fingers(rest, first):
    rotations = {name: fist_finger_rotation(rest, name, 'R') for name in rest
        if name.startswith('Bip01 R Finger')}
    for name in rotations:
        segment = name.split('Finger')[1]
        if segment[0] != '0' and len(segment) > 1:
            # TP combines two phalanges. Its closing angle must include their
            # distal curl so the pads return to the palm instead of hovering.
            bend = (100 if segment[1:] == '1' else 65) if first else 120
            rotations[name] = axis((0, 0, 1), bend)
    return rotations


def whistle_fingers(rest, beast, first):
    """Open two digits with bounded base turns and single-axis joint flexion."""
    pose = FINGER_POSES['first' if first else 'beast' if beast else 'human']
    index, thumb = pose['index'], pose['thumb']
    rotations = {
        'Bip01 R Finger1': mul(axis((1, 0, 0), index['roll']),
            mul(axis((0, 1, 0), -index['fan']), axis((0, 0, 1), index['base']))),
        'Bip01 R Finger11': axis((0, 0, 1), index['middle']),
        'Bip01 R Finger0': mul(axis((1, 0, 0), thumb['roll']),
            mul(axis((0, 1, 0), -thumb['spread']),
                mul(axis((0, 0, 1), thumb['base']), rest['Bip01 R Finger0'][1]))),
        'Bip01 R Finger01': axis((0, 0, 1), -thumb['middle']),
    }
    if first:
        rotations['Bip01 R Finger12'] = axis((0, 0, 1), index['tip'])
        rotations['Bip01 R Finger02'] = axis((0, 0, 1), -thumb['tip'])
    thumb_pad = finger_pad(rest, rotations, 0, PAD_POINTS[first][0])
    index_pad = finger_pad(rest, rotations, 1, PAD_POINTS[first][1])
    return rotations, scale(add(thumb_pad, index_pad), .5)


def gesture(source, beast, first):
    rest, rig, _ = reference_pose(source)
    prefix = 'Bip01 R '
    hand, upper, lower = prefix+'Hand', prefix+'UpperArm', prefix+'Forearm'
    fist = closed_fingers(rest, first)
    # Vertical means the four knuckles are stacked bottom to top, with the
    # thumb uppermost. Local Z follows that row, and local Y faces the mouth.
    # Opening the two digits never moves or rolls the fixed fist.
    palm = axis((0, 0, 1), 180)
    fingers, contact = whistle_fingers(rest, beast, first)
    mouth = add(rig['Bip01 Head'][0], (0, 13 if beast else 7, 0))
    # Fit the arm to the finished finger pose. Finger joints never reach for
    # an arbitrary point by twisting sideways or bending backwards.
    wrist = sub(mouth, turn(palm, contact))
    if first:
        # Keep the fist low on the separate camera rig, independently of the
        # height of the natural thumb/index pad contact above the wrist.
        clearance = (0, 7, contact[2]-3.5)
        mouth = add(mouth, clearance)
        wrist = add(wrist, clearance)
    idle_wrist, idle_palm = rig[hand]
    idle_elbow = sub(rig[prefix+'Forearm'][0], rig[upper][0])
    bend_normal = unit(cross(sub(idle_wrist, rig[upper][0]), idle_elbow))
    rows = {name: [[], [(0, position, ())], []] for name, (position, _) in rest.items()
        if name.startswith(prefix)}
    frames = []
    transported = {upper: rig[upper][1], lower: rig[lower][1]}
    for frame in range(69):
        time = min(1.13, frame/60)
        if time < .34:
            fraction = time/.34
        elif time <= .76:
            fraction = 1
        else:
            fraction = (1.13-time)/.37
        weight = fraction*fraction*(3-2*fraction)
        # Sample the wrist's short Cartesian path through IK. Interpolating
        # just the final shoulder rotations would swing the hand in a wide arc.
        point = mix(idle_wrist, wrist, weight)
        offset = sub(point, rig[upper][0])
        # A bend-plane normal stays well defined as the hand passes shoulder
        # height. Blending elbow poles can collapse toward the reach direction.
        pole = cross(mix(bend_normal, (-1, .4, 0), weight), offset)
        target = arm_pose(rest, rig, 'R', offset, 0,
            palm_override=qmix(idle_palm, palm, weight),
            elbow_pole=pole, elbow_clearance=.32*weight)
        # Carry each bone's roll from the preceding sample. A fresh shortest
        # rotation from idle becomes ambiguous when a forearm turns 180 degrees.
        for name, child in ((upper, lower), (lower, hand)):
            direction = turn(target[name], rest[child][0])
            previous = transported[name]
            transported[name] = mul(aim(turn(previous, rest[child][0]), direction), previous)
            target[name] = transported[name]
        frames.append((time, weight, target))
    held = next(target for _, weight, target in frames if weight == 1)
    relative = mul(mul(inverse(held[lower]), palm), inverse(rest[hand][1]))
    along = unit(rest[hand][0])
    pronation = unit((relative[0], *scale(along, dot(relative[1:], along))))
    for time, weight, target in frames:
        target[lower] = mul(target[lower], qmix((1, 0, 0, 0), pronation, weight))
        if time == 1.13:
            target.update({upper: rig[upper][1], lower: rig[lower][1]})
        for name, channels in rows.items():
            neutral = rest[name][1]
            if name in target:
                parent = bone_parent(name)
                rotation = mul(inverse(target.get(parent, rig[parent][1])), target[name])
            else:
                rotation = qmix(neutral, fist[name], min(1, weight*2))
                if name in fingers:
                    # Form the fist before opposing just the thumb and index.
                    opening = max(0, min(1, (weight-.65)/.35))
                    rotation = qmix(rotation, fingers[name], opening)
            if channels[0] and dot(channels[0][-1][1], rotation) < 0:
                rotation = scale(rotation, -1)
            channels[0].append((time, rotation, ()))
    return encode_sequence(rows, [(0, GROUP+': start'), (1.13, GROUP+': stop')])


def whistle():
    rate = 32000
    buf = io.BytesIO()
    samples = bytearray()
    phase = 0
    for i in range(rate):
        t = i/rate-.32
        envelope = 0
        if 0 < t < .45:
            envelope = min(1,t/.034,(.45-t)/.07)
        hz = 1540 + 330*math.sin(math.pi*max(0,min(1,t/.45))) + 16*math.sin(2*math.pi*6*t)
        phase += 2*math.pi*hz/rate
        tone = math.sin(phase)+.045*math.sin(2*phase)
        samples.extend(struct.pack('<h',round(12500*envelope*tone)))
    with wave.open(buf,'wb') as out:
        out.setparams((1,2,rate,0,'NONE','not compressed'))
        out.writeframes(samples)
    return buf.getvalue()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    assets = {ROOT/'Sound/RequiemCitiesLite/guar_whistle.wav':whistle()}
    for rig, filename in RIGS.items():
        data = (args.meshes/filename).read_bytes()
        assert hashlib.sha256(data).hexdigest() == SOURCES[filename], filename
        assets[ROOT/'Animations'/rig/'rqcity_whistle.kf'] = gesture(data,'kna' in rig,rig.endswith('.1st'))
    for path,data in assets.items():
        if args.check:
            assert path.read_bytes() == data,path
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(data)
