"""Fit the sword-and-shield trunk in anatomical axes, using each rig's rest frames."""
import math

import numpy as np
from scipy.spatial.transform import Rotation

from build_surface_swim import matrix_quaternion

SPINE = tuple('Bip01 '+part for part in ('Spine','Spine1','Spine2','Neck','Head'))
UP = np.array([0.,0.,1.])


def heading(frame):
    return math.atan2(frame[1,0],frame[0,0])


def limited(value, knee, limit):
    """Leave small angles alone; ease large angles into the authored range."""
    start, stop = np.radians([knee,limit])
    excess = abs(value)-start
    return value if excess<=0 else math.copysign(start+(stop-start)*math.tanh(excess/(stop-start)),value)


def between(a, b, weight):
    delta = Rotation.from_matrix(a.T @ b).as_rotvec()
    return a @ Rotation.from_rotvec(weight*delta).as_matrix()


def upright(source, yaw, knee, limit):
    # Keep the direction of the body's lean independently of its heading.
    up = source[:,2]
    axis = np.cross(UP,up)
    length = np.linalg.norm(axis)
    tilt = math.atan2(length,up[2])
    swing = Rotation.from_rotvec(axis*(limited(tilt,knee,limit)/length) if length>1e-8 else axis)
    return swing.as_matrix() @ Rotation.from_euler('z',yaw).as_matrix()


def wrapped(angle):
    return math.atan2(math.sin(angle),math.cos(angle))


def write_joint(pose, name, child_frame, parent_rotation, bind):
    world = child_frame @ bind[name]
    pose[name][0] = matrix_quaternion((parent_rotation.T @ world).ravel())
    return world


def fit_gait(pose, world, bind, chest_yaw, *, stance_ribs=None):
    """Use a continuous arc from the lower spine to the sternum, then to the gaze."""
    spine, thorax, sternum, neck, head = SPINE
    base = world[spine][:3,:3] @ bind[spine].T
    rib = world[sternum][:3,:3] @ bind[sternum].T
    gaze = world[head][:3,:3] @ bind[head].T
    base_yaw = heading(base)
    if stance_ribs is None:
        rib_yaw = base_yaw+limited(wrapped(chest_yaw-base_yaw),24,40)
        ribs = upright(rib,rib_yaw,10,19)
    else:
        ribs = stance_ribs
        rib_yaw = heading(ribs)
    head_yaw = rib_yaw+limited(wrapped(heading(gaze)-rib_yaw),24,37)
    eyes = upright(gaze,head_yaw,4,9)
    cervical = between(ribs,eyes,.52)
    parent = world[spine][:3,:3]
    for joint, frame in ((thorax,between(base,ribs,.50 if stance_ribs is not None else .48)),(sternum,ribs),
                         (neck,cervical),(head,eyes)):
        parent = write_joint(pose,joint,frame,parent,bind)
    return ribs, cervical @ bind[neck]
