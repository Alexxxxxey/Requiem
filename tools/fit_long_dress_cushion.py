"""Author the low-knee cushion trial in the same pad space as the other seats."""
import json
import math
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import hinge_rotations, rig_fk
from fit_cushion_pose import blend_rotation, ease, quat


TIMELINE = [
    (0, 'stand'), (.32, 'open'), (.55, 'gather'), (1.30, 'lower'), (1.98, 'reach'),
    (2.62, 'settle'), (3.12, 'shift'), (3.70, 'rest'), (4.90, 'breathe'),
    (6.10, 'rest'), (6.72, 'brace'), (7.48, 'lean'), (8.18, 'press'),
    (8.94, 'lift'), (9.72, 'balance'), (10.32, 'release'), (10.65, 'stand'),
]


def poses(height, ankle_height, stance):
    floor = ankle_height - height
    planted = tuple((x, y, floor) for x, y in stance)
    left_x, left_y = stance[0]
    shifting = ((left_x+3, left_y-.5, floor+2.6), planted[1])
    seated = ((left_x+5, left_y-1, floor), planted[1])
    hip = (-3, -35, 11)
    support = (-19, -41, 7)
    # Hips, heading, lean, ankles, wrists and forearm rotation. Move the hips
    # back before lowering. The right heel carries the small left-foot step.
    contacts = {
        'stand':   ((0, 28, 76-height), 0, 0, None, None, 0),
        'open':    ((0, 25, 73-height), 0, -4, planted, ((-28, 24, 68-height), (26, 28, 69-height)), .15),
        'gather':  ((0, 18, 69-height), 0, -10, planted, ((-29, 22, 44-height), (27, 31, 49-height)), .25),
        'lower':   ((0, -6, 48-.36*height), 0, -13, planted, ((-29, 0, 25-.30*height), (26, 27, 44-.35*height)), .60),
        'reach':   ((-1, -23, 29-.12*height), 1, -8, planted, ((-28, -16, 8), (24, 10, 32)), .75),
        'settle':  ((-2, -31, 17), 3, 2, planted, ((-25, -35, 7), (19, -5, 31)), .9),
        'shift':   ((-3, -34, 12), 4, 7, shifting, ((-21, -40, 7), (17, -13, 31)), 1),
        'rest':    (hip, 4, 9, seated, (support, (12.5, -15, 27.6)), 1),
        'breathe': (hip, 4, 8, seated, (support, (12.5, -15, 27.9)), 1),
        'brace':   ((-3, -34, 11), 3, 2, seated, (support, (25, -31, 14)), 1),
        'lean':    ((-2, -31, 17), 2, -8, shifting, ((-25, -30, 8), (27, -11, 18)), .9),
        'press':   ((-1, -26, 25), 1, -12, planted, ((-29, -16, 10), (27, 9, 27)), .75),
        'lift':    ((0, -13, 45-.23*height), 0, -15, planted, ((-30, 1, 23-.25*height), (28, 24, 40-.3*height)), .6),
        'balance': ((0, 15, 66-.67*height), 0, -10, planted, ((-29, 19, 42-.6*height), (27, 33, 48-.65*height)), .3),
        'release': ((0, 25, 73-height), 0, -4, planted, ((-28, 24, 68-height), (26, 28, 69-height)), .15),
    }
    result = {}
    for key, (hips, yaw, lean, feet, hands, wrist_turn) in contacts.items():
        x, y, z = hips
        # Sit nearer the lip of a tall pad to keep the feet on the floor.
        forward = max(height-20, 0) * .98 * ease((28-y)/63)
        drop = 0
        if height > 20 and feet:
            # Leave some knee flexion when transferring weight to or from a
            # high pad. Horizontal reach and vertical rise share one leg length.
            for (fx, fy, fz), hip_offset in zip(feet, (-6.6, 6.6)):
                span2 = (fx-x-hip_offset)**2 + (fy-y-forward)**2
                ceiling = fz + math.sqrt(max(0, 65**2-span2))
                drop = max(drop, z-ceiling)
        if hands:
            hands = tuple((hx, hy+forward, hz-drop) for hx, hy, hz in hands)
        result[key] = ((x, y+forward, z-drop), yaw, lean, feet, hands, wrist_turn, 0, 0)
    return result


class LongDressCushionPose:
    def __init__(self, rig):
        root = Path(__file__).resolve().parents[1]
        rig_file = root / 'docs/assets/sleep_motion_20261120/rigs' / (rig+'.json')
        self.bones = json.loads(rig_file.read_text())['bones']
        self.fk = rig_fk(self.bones)
        self.ankle_height = 18 if rig == 'xbase_animkna' else 7
        self.stance = ((-13, 24.8), (13, 24.8)) if rig == 'xbase_animkna' else ((-6, 27), (11, 31))

    def targets(self, height, ankle_height):
        return poses(height, ankle_height, self.stance)

    def fit_cycle(self, group, frames):
        pelvis, spine = 'Bip01 Pelvis', 'Bip01 Spine'
        neutral = self.fk({n: (rot, pos) for n, (pos, rot) in frames[0][1].items()})
        end = frames[-1][0]
        output = []
        for time, local in frames:
            if time == 0 or time == end:
                output.append((time, local))
                continue
            pose = {n: [rot, pos] for n, (pos, rot) in local.items()}
            world = self.fk(pose)
            boundary = ease(min(time, end-time)/.2)
            thighs = []
            for side in ('L', 'R'):
                thigh, calf, foot = ['Bip01 '+side+' '+n for n in ('Thigh', 'Calf', 'Foot')]
                knee = world[calf][:3, 3]
                thighs.append(knee - world[thigh][:3, 3])
                upper, lower = hinge_rotations(world, self.bones, pose, thigh, calf, foot,
                                               knee.copy(), world[foot][:3, 3].copy())
                upper = blend_rotation(world[thigh][:3, :3], upper, boundary)
                lower = blend_rotation(world[calf][:3, :3], lower, boundary)
                parent = world[self.bones[thigh]['parent']][:3, :3]
                pose[thigh][0] = quat(parent.T @ upper)
                pose[calf][0] = quat(upper.T @ lower)
                pose[foot][0] = quat(lower.T @ world[foot][:3, :3])

            # Follow the thighs with the pelvis beyond 44 degrees of hip flexion.
            # Pivot at the base of the spine so the torso, hands and planted
            # feet keep their authored contacts while the waistband rolls back.
            leg = np.mean(thighs, axis=0)
            hip_angle = np.degrees(np.arctan2(leg[1], -leg[2]))
            relative = world[pelvis][:3, :3] @ neutral[pelvis][:3, :3].T
            pitch = np.degrees(np.arctan2(relative[2, 1], relative[2, 2]))
            tilt = max(0, hip_angle - 44 - pitch) * boundary
            rotation = Rotation.from_rotvec([np.deg2rad(tilt), 0, 0]).as_matrix() @ world[pelvis][:3, :3]
            origin = world[spine][:3, 3] - rotation @ pose[spine][1]
            parent = world[self.bones[pelvis]['parent']]
            pose[pelvis] = [quat(parent[:3, :3].T @ rotation), parent[:3, :3].T @ (origin-parent[:3, 3])]
            pose[spine][0] = quat(rotation.T @ world[spine][:3, :3])
            output.append((time, {n: (pos, rot) for n, (rot, pos) in pose.items()}))
        return output
