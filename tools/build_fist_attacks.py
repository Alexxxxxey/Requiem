"""Fit the two Kimodo punches to the empty-hand idle and native attack clock."""
import argparse
from pathlib import Path

import numpy as np

from build_bed_animation import aim, inverse, mul, turn
from build_casting_animation import RIGS, arm_pose, bone_parent, reference_pose
from build_ground_carry import CHAIN, ROOT, Z, append_frame, bank_for
from build_ground_chops import ease, mix_pose
from build_guard_animation import fist_finger_rotation
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, rotate_joint, sample, tracks

SOURCE = ROOT/'tools/animation_assets/fist_attacks/arms.npz'
# Native release/recovery restarts the overlay, whose authored seams already match.
BLENDING = '''blending_rules:
  - from: "*"
    to: "requiemfistpunch*"
    easing: sineOut
    duration: 0.025
  - from: "requiemfistpunch*"
    to: "requiemfistpunch*"
    easing: linear
    duration: 0
'''



def poses(meshes, rig, capture, side):
    view = rig.endswith('.1st')
    stock = (meshes / RIGS[rig]).read_bytes()
    rest, _, _ = reference_pose(stock)
    path = meshes/(rig+'.kf') if view else ROOT/'Animations'/rig/'requiem_boxing_idle.kf'
    bank = bank_for(path)
    stamp = animation_keys(bank)['idlehh: start']
    neutral = {n:sample(c, stamp) for n,c in tracks(bank).items()}
    arms = [n for n in rest if ' R ' in n or ' L ' in n]
    names = arms if view else [*arms, 'Bip01 Spine1', 'Bip01 Spine2']
    for n in arms:
        if n not in neutral:
            neutral[n] = [rest[n][1], rest[n][0], (1.,)]
        if view and 'Finger' in n:
            neutral[n][0] = fist_finger_rotation(rest, n, n.split()[1])
    sign = 1 if side=='right' else -1

    across = capture[:,0] - capture[:,3]
    yaw = np.unwrap(np.arctan2(across[:,1], across[:,0]))

    def fit(frame, pull=0., support_arm=None, extra_turn=0.):
        pose = {n:list(v) for n,v in neutral.items()}
        # Keep the source shoulder turn as the arm unfolds. The power accent
        # adds a readable silhouette on both cameras, even with no legs visible.
        twist = np.clip(yaw[frame]-yaw[0], -.6, .6) - sign*(pull*.38 + extra_turn)
        basis = np.eye(4)
        for n in CHAIN[:-1]:
            if not view and n in ('Bip01 Spine1','Bip01 Spine2'):
                rotate_joint(pose[n],basis,Z,twist*.5)
            basis = basis @ local_matrix(pose[n])
        for hand, offset, side_sign in [('R',0,1),('L',3,-1)]:
            prefix = 'Bip01 '+hand+' '
            clav, upper, fore, wrist = [prefix+j for j in ('Clavicle','UpperArm','Forearm','Hand')]
            if support_arm is not None and hand == 'L':
                for joint in (upper, fore, wrist):
                    pose[joint][0] = support_arm[joint][0]
                continue
            parent = basis
            reference = {}
            for n in (clav, upper, fore, wrist):
                parent = parent @ local_matrix(pose[n])
                reference[n] = (parent[:3,3], matrix_quaternion(parent[:3,:3].ravel()))
            sh, el, wr = capture[frame,offset:offset+3]
            span = np.linalg.norm(sh-el)+np.linalg.norm(el-wr)
            length = np.linalg.norm(rest[fore][0])+np.linalg.norm(rest[wrist][0])
            dest = (wr-sh)*(length/span)
            pole = (el-sh)/span
            if sign == side_sign:
                # Preserve the reach of a captured cross after narrowing its
                # lateral path to fit the Morrowind stance.
                forward_length = np.hypot(dest[0], dest[1])
                dest[0] = np.clip(dest[0], -7, 7)
                dest[1] = np.sqrt(max(0., forward_length**2-dest[0]**2))
                dest[0] += side_sign*pull*7
                dest[1] -= pull*(11 if view else 15)
                dest[2] += pull*3
                pole += np.array((side_sign*.23*pull, -.5*pull, 0.))
            else:
                dest[0] = np.clip(dest[0], -4, 4)
                dest[1] = max(dest[1], 12.)
            if not view:
                # The lead shoulder in the sword-derived stance sits well ahead
                # of the other. Fit both wrists around the chest in body space.
                shoulder = reference[upper][0]
                back = pull if sign == side_sign else 0.
                dest[1] = max(dest[1], basis[1,3]+(17 if sign==side_sign else 19)-shoulder[1]-back*21)
                lateral = side_sign*(shoulder[0]+dest[0]-basis[0,3])
                clearance = 4+back*16 if sign==side_sign else 8
                if hand == 'L' and side == 'right':
                    # Build the support pose at the start of the right-hand clip.
                    clearance = 16
                    dest[2] = -9.
                    pole = np.array((-.8, 0., -1.))
                if rig == 'xbase_anim_female':
                    # Give the forearm room beside the Robert chest during retraction.
                    front = shoulder[1]+dest[1]-basis[1,3]
                    clearance += 7*np.clip((30-front)/10, 0, 1)
                    pole[0] += side_sign*.20
                dest[0] += side_sign*max(0., clearance-lateral)
            if sign == side_sign:
                # The last source frames already draw the left wrist back.
                # Preserve the arc, but bring either elbow to 175 degrees at contact.
                progress = frame/(len(capture)-1)
                finish = ease(np.clip((progress-.38)/.46, 0., 1.))
                upper_len = np.linalg.norm(rest[fore][0])
                fore_len = np.linalg.norm(rest[wrist][0])
                contact_reach = np.sqrt(upper_len**2 + fore_len**2
                                        - 2*upper_len*fore_len*np.cos(np.deg2rad(175.)))
                dest *= 1 + finish*(contact_reach/np.linalg.norm(dest)-1)
            elbow_clearance = None
            if not view and hand == 'L' and side == 'left':
                # Guide the bent left elbow around the ribs during its own
                # preparation and release the constraint as the arm straightens.
                shoulder_width = side_sign*(reference[upper][0][0]-basis[0,3])
                bent = ease(np.clip((.97-np.linalg.norm(dest)/length)/.17, 0., 1.))
                if bent > 0:
                    elbow_clearance = bent*(18-shoulder_width)/np.linalg.norm(rest[fore][0])
            solved = arm_pose(rest, reference, hand, dest, 0, elbow_pole=tuple(pole),
                              elbow_clearance=elbow_clearance)
            for n in (upper, fore):
                pose[n][0] = mul(inverse(solved[bone_parent(n)]), solved[n])
            # Continue the forearm through the closed fist on both bone layouts.
            neutral_wrist = rest[wrist][1]
            pose[wrist][0] = mul(aim(turn(neutral_wrist,(1,0,0)),rest[wrist][0]),neutral_wrist)
        return {n:pose[n] for n in names}

    compact = fit(0)
    # Anchor the off-hand guard to the rotating chest. Its captured compact
    # pose already places the bent forearm in front of the ribs.
    support_arm = compact if side == 'right' and not view else None
    strike = [compact] + [fit(i, support_arm=support_arm) for i in range(1,len(capture))]
    return ({n:neutral[n] for n in names}, strike,
            fit(0,.55,support_arm), fit(0,1.,support_arm,extra_turn=np.deg2rad(22)))


def build(meshes, rig):
    with np.load(SOURCE) as src:
        hands = {side:poses(meshes,rig,src[side],side) for side in ('right','left')}
    rows, labels = {}, []
    for side, other, offset in [('right','left',0.), ('left','right',16.)]:
        idle, strike, charged, wide = hands[side]
        compact, hit = strike[0], strike[-1]
        previous_hit, next_ready = hands[other][1][-1], hands[other][1][0]
        group = 'requiemfistpunch'+side
        marks = {'start':0,'ready':1,'reach':2,'poised':2.5,'relax':2.5,'carry':3.5,
                 'raised':4.5,'power contact':5.5,'quick combo':6,'short combo end':7.5,
                 'quick carry':8,'short opener end':9.5,'quick charged':10,'short charged end':11.5,'stop':11.5}
        labels.extend((offset+t, group+': '+mark) for mark,t in marks.items())

        def section(a,b,frames,first=False):
            for i,pose in enumerate(frames):
                if i or first:
                    append_frame(rows,offset+a+(b-a)*i/(len(frames)-1),pose)

        def blend(a,b,first,last,new=False):
            section(a,b,[mix_pose(first,last,ease(t)) for t in np.linspace(0,1,16)],new)

        def power(a):
            blend(a,a+.26,charged,wide)
            section(a+.26,a+1,[mix_pose(p,wide,(1-i/(len(strike)-1))**2)
                                for i,p in enumerate(strike)])

        blend(0,.5,previous_hit,compact,True)
        blend(.5,1,compact,charged)
        power(1)
        blend(2,2.5,hit,next_ready)
        blend(2.5,3.5,next_ready,idle)
        blend(3.5,4,idle,compact)
        blend(4,4.5,compact,charged)
        power(4.5)
        for a,begin in [(6,previous_hit),(8,idle),(10,charged)]:
            blend(a,a+.5,begin,compact,True)
            section(a+.5,a+1.5,strike)
    return encode_sequence(rows,sorted(labels,key=lambda marker: marker[0]))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    args=parser.parse_args()
    for rig in RIGS:
        path=ROOT/'Animations'/rig/'requiem_fist_attacks.kf'
        path.write_bytes(build(args.meshes,rig))
        path.with_suffix('.yaml').write_text(BLENDING)
        print(rig,path.stat().st_size)
