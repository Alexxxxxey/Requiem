"""Bake a captured seated pose into the existing contact-fitted cushion cycle."""
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import hinge_rotations, rig_fk
from bed_sleep_study import sample_pose
from build_kimodo_run_animation import build as retarget, solve_leg_target
from build_offhand_throw_animation import read_kf, tracks

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT/'tools/animation_assets/cushion_seats'
# Y relative to the standing capsule, Z above the top of the cushion.
SEAT = {'pose2': (-47, 8), 'pose3': (-60, 9), 'idle': (-58, 9)}
WINDOWS = {'L': (1.38, 2.55, 7.45, 8.55), 'R': (1.95, 3.30, 6.48, 7.60)}


def ease(t):
    u = min(1., max(0., t))
    return u*u*u*(10+u*(-15+6*u))


def window(t, begin, folded, unfold, planted):
    return ease((t-begin)/(folded-begin)) * (1-ease((t-unfold)/(planted-unfold)))


def blend_rotation(a, b, weight):
    if weight == 0:
        return a
    if weight == 1:
        return b
    return Rotation.from_rotvec(weight*Rotation.from_matrix(b@a.T).as_rotvec()).as_matrix()@a


def quat(matrix):
    return tuple(Rotation.from_matrix(matrix).as_quat()[[3, 0, 1, 2]])


def pitch_sole(sole, delta, desired_z, weight=1.):
    """Pitch around the foot's transverse axis, preserving its heading."""
    axis = np.cross(delta,[0.,0.,1.])
    axis_length = np.linalg.norm(axis)
    if axis_length <= 1.e-6:
        return sole
    length = np.linalg.norm(delta)
    desired = np.arcsin(np.clip(desired_z/length,-1,1))
    current = np.arcsin(np.clip(delta[2]/length,-1,1))
    return Rotation.from_rotvec(axis/axis_length*((desired-current)*weight)).as_matrix() @ sole


def clear_toe(sole, ankle, toe_local, height):
    """Rotate the foot just enough to clear the pad edge or the lower floor."""
    delta = sole @ toe_local
    pad = ease((10-ankle[1]-delta[1])/10)
    clearance = 1-height*(1-pad)
    if ankle[2]+delta[2] >= clearance:
        return sole
    return pitch_sole(sole,delta,clearance-ankle[2])


def crossed_entry_paths(height, floor, goals):
    """Plant the left heel first and thread the right foot into the captured pose."""
    # The left heel takes weight at the lip before the right foot leaves
    # the floor. Its final short lift opens space for the low right toes.
    support_x = -18.-max(0.,height-25)*.90
    left = [
        (1.08, (-6,27,floor)), (1.36, (-8,24,floor+2)),
        (1.60, (.58*support_x,18,max(5,floor+3))), (1.82, (.85*support_x,8,max(9,2+.55*floor))),
        (2.04, (support_x,-2,8)), (2.62, (support_x,-2,8)),
        (2.95, (.45*support_x,-3,15)), (3.18, (2,-4,17)), (3.52, goals['L']), (3.70, goals['L']),
    ]
    right = [
        (1.08, (11,31,floor)), (2.15, (11,31,floor)),
        (2.36, (12.5,23,.68*floor+4)), (2.55, (14,13,.20*floor+8)),
        (2.78, (13,-1,10)), (3.00, (8,-14,8)),
        (3.21, (-2,-21,7.5)), (3.40, (-10,-27,7.5)), (3.60, goals['R']), (3.70, goals['R']),
    ]
    curves = {}
    for side, contacts in (('L',left),('R',right)):
        times, positions = zip(*contacts)
        curves[side] = PchipInterpolator(times, positions, axis=0)
    return curves


class CushionPose:
    def __init__(self, variant, rig, vanilla):
        self.variant = variant
        self.ankle_height = 18 if rig=='xbase_animkna' else 7
        body = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/f'{rig}.json').read_text())
        self.bones, self.fk = body['bones'], rig_fk(body['bones'])
        skeleton = json.loads((ART/'skeleton.json').read_text())
        with np.load(ART/f'{variant}.npz') as motion:
            last = len(motion['root_positions'])-1
            self.duration = last/skeleton['fps']
            self.loop_seconds = self.duration if variant == 'idle' else 2.4
            art = json.loads((ROOT/'tools/animation_assets/mixamo_fast_run_trial.json').read_text())
            art.update(motionKind='furniture', animationGroup='requiemcushionreference',
                       firstFrame=0, lastFrame=last, targetRig=rig, sampleFps=30)
            raw, _ = retarget(motion, skeleton, body, vanilla, art=art)
        self.channels = tracks(read_kf(raw))
        self.samples = {}

    def seated(self, t):
        # The two stills each contain two identical FBX frames. The idle uses
        # its full clock and eases the small end drift back to the first pose.
        t = round(t, 6) if self.variant == 'idle' else 0.
        if t not in self.samples:
            w = self.fk(sample_pose(self.channels, t))
            if self.variant == 'idle' and t > self.duration-.55:
                first = self.seated(0.)
                amount = ease((t-self.duration+.55)/.55)
                for n in w:
                    w[n][:3,:3] = blend_rotation(w[n][:3,:3], first[n][:3,:3], amount)
                    w[n][:3,3] += (first[n][:3,3]-w[n][:3,3])*amount
            self.samples[t] = w
        return self.samples[t]

    def fit_cycle(self, group, frames):
        height = int(group.removeprefix('requiemcushion'))
        seat = np.array((0., *SEAT[self.variant]))
        shift = seat-np.array([0.,-36.,18.])
        if self.variant == 'pose2':
            reference = self.seated(0.)
            goals = {side: seat+reference['Bip01 '+side+' Foot'][:3,3]-reference['Bip01 Pelvis'][:3,3]+offset
                     for side,offset in (('L',[0.,8.,0.]),('R',[0.,-5.,1.]))}
            entry_paths = crossed_entry_paths(height,self.ankle_height-height,goals)
        fitted = []
        for stamp, local in frames:
            p = {n:[q,pos] for n,(pos,q) in local.items()}
            w = self.fk(p)
            if stamp == 0:
                standing = w
            # Keep native entry/exit keys exact, including the beast stance.
            if stamp == 0 or stamp == frames[-1][0]:
                fitted.append((stamp,local))
                continue
            loop = min(self.loop_seconds, max(0., stamp-3.7))
            t = stamp-max(0., loop-2.4)
            target = self.seated(loop)
            target_hip = target['Bip01 Pelvis'][:3,3]
            body_weight = window(t, 1.95, 3.7, 6.1, 7.45)
            hip_weight = window(t, 1.50, 3.7, 7.6, 9.45)
            hip_shift = shift*hip_weight
            if self.variant=='pose2' and height>25 and t<3.7:
                # At a tall pad keep the supporting leg within its reach
                # until the first heel is down and the weight can transfer.
                hip_shift[1] += (height-25)*.72*window(t,1.30,1.98,2.18,2.85)
            if self.variant=='pose3' and height>25:
                # Keep the pelvis within reach of the planted foot while
                # stepping onto or down from a high cushion.
                high = (height-25)/15
                hip_shift[1] = shift[1]*window(t,1.50+.6*high,3.7,7.6-.8*high,9.45-.6*high)
            root = w['Bip01'][:3,:3]
            p['Bip01 Pelvis'][1] = np.asarray(p['Bip01 Pelvis'][1])+root.T@hip_shift
            # A static reference breathes with the original subtle ribcage
            # movement. Animated references carry their own torso and arms.
            for n in local:
                if n=='Bip01' or n.endswith(('Thigh','Calf','Foot')):
                    continue
                parent=self.bones[n]['parent']
                dest=target[parent][:3,:3].T@target[n][:3,:3]
                if self.variant!='idle' and n=='Bip01 Spine1':
                    dest=dest@Rotation.from_rotvec([0.,0.,np.deg2rad(.9)*np.sin(np.pi*loop/2.4)**2]).as_matrix()
                p[n][0]=quat(blend_rotation(w[parent][:3,:3].T@w[n][:3,:3],dest,body_weight))
            current = self.fk(p)
            for side in ('L','R'):
                h,k,f,toe=['Bip01 '+side+' '+s for s in ('Thigh','Calf','Foot','Toe0')]
                weight=window(t,*WINDOWS[side])
                hip,knee,ankle=[current[n][:3,3] for n in (h,k,f)]
                goal=seat+target[f][:3,3]-target_hip
                # Layer the crossed ankles in depth, preserving the captured
                # knee direction on bodies with longer native shins.
                if self.variant=='pose2':
                    goal=goals[side]
                foot=(1-weight)*w[f][:3,3]+weight*goal
                if self.variant=='pose2' and side=='R' and t>=6.1:
                    # On the independent rise the right foot releases first.
                    foot += np.array([16.,-12.,6.]) * (4*weight*(1-weight))
                pole=(1-weight)*(w[k][:3,3]-w[h][:3,3])+weight*(target[k][:3,3]-target[h][:3,3])
                if self.variant=='pose2' and 1.08 <= t < 3.7:
                    entry_weight = ease((t-1.08)/.22)
                    foot += entry_weight * (entry_paths[side](t)-foot)
                    begin, folded = (1.35,3.35) if side=='L' else (2.15,3.58)
                    weight = ease((t-begin)/(folded-begin))
                    # Turn the femur towards the seated knee gradually. Its
                    # pole stays in front of the body as the foot comes in.
                    forward = np.array([-10. if side=='L' else 20.,28.,6.])
                    captured = target[k][:3,3]-target[h][:3,3]
                    guide = (1-weight)*forward + weight*captured
                    pole += entry_weight * (guide-pole)
                joint,tip,_=solve_leg_target(hip,knee,ankle,foot,.01,pole-(knee-hip))
                thigh,calf=hinge_rotations(current,self.bones,p,h,k,f,joint,tip)
                # Articulate the actual sole with the calf as it folds. While
                # bearing weight on the floor it keeps the standing orientation.
                _,src_calf=hinge_rotations(target,self.bones,p,h,k,f,target[k][:3,3],target[f][:3,3])
                free=calf@src_calf.T@target[f][:3,:3]
                sole=blend_rotation(standing[f][:3,:3],free,weight)
                # Keep the long native toe above the surface as the ball of
                # the foot crosses the front edge of the pad.
                toe_local=standing[f][:3,:3].T@(standing[toe][:3,3]-standing[f][:3,3])
                if self.variant=='pose2' and side=='R' and 2.50<t<3.67:
                    # Slide the toes below the raised left shin, then relax
                    # the ankle back to the captured seated orientation.
                    active = window(t,2.50,2.83,3.42,3.67)
                    sole = pitch_sole(sole,sole@toe_local,2.5-tip[2],active)
                sole = clear_toe(sole,tip,toe_local,height)
                # The shipped neutral keys may have a very small native twist.
                # Fade into the hinge over the same boundary as the contact IK.
                blend=ease(min(t,10.65-t)/.20)
                parent=current[self.bones[h]['parent']][:3,:3]
                thigh=blend_rotation(w[h][:3,:3],thigh,blend)
                calf=blend_rotation(w[k][:3,:3],calf,blend)
                sole=blend_rotation(w[f][:3,:3],sole,blend)
                for n,r,pr in ((h,thigh,parent),(k,calf,thigh),(f,sole,calf)):
                    p[n][0]=quat(pr.T@r)
            fitted.append((stamp,{n:(pos,q) for n,(q,pos) in p.items()}))
        return fitted
