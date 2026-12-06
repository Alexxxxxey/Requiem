"""Bake the single forward one-handed Power step on its native hit clock."""
import json
import re

import numpy as np

from build_ground_chops import (ROOT, FORWARD, Z, append_frame, ease, encode_sequence,
                                fit_pose_targets, matrix_quaternion, rig_fk, standing_pose)


def build(rig):
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    distance = float(re.search(r'^\s*forwardPowerLungeDistance\s*=\s*([\d.]+)',config,re.M)[1])
    unshielded, _ = standing_pose(rig)
    flat = fk({n:v[:2] for n,v in unshielded.items()})
    rows, labels = {}, []
    for shield, offset in [(False,0.), (True,3.)]:
        name = 'requiemforwardlunge'+('shield' if shield else '')
        labels.extend((offset+t,name+': '+key) for t,key in [(0,'start'),(1,'plant'),(2,'stop')])
        stance = standing_pose(rig, True)[0] if shield else unshielded
        base = {n:v[:2] for n,v in stance.items()}
        rest = fk(base)
        lead = 'Bip01 L Foot' if shield else 'Bip01 R Foot'
        rear = 'Bip01 R Foot' if shield else 'Bip01 L Foot'
        feet = {n:rest[n][:3,3].copy() for n in (lead,rear)}
        if shield:
            for foot in feet:
                # The stationary shield guard points both feet down. Settle the
                # moving guard on the same flat soles as the unshielded stride.
                calf = bones[foot]['parent']
                base[foot] = [matrix_quaternion((rest[calf][:3,:3].T @ flat[foot][:3,:3]).ravel()), base[foot][1]]
                feet[foot][2] = flat[foot][2,3]
        # Enter from a moving stride. The stationary shield guard has a much wider split.
        feet[lead][1], feet[rear][1] = (9., -16.) if shield else (-4., -10.)
        travel = {n:distance+rest[n][1,3]-feet[n][1] for n in feet}
        pelvis = 'Bip01 Pelvis'
        basis = rest[bones[pelvis]['parent']][:3,:3]
        lower = [n for n in base if n.endswith((' Thigh',' Calf',' Foot',' Toe0'))]
        poles = {foot:rest[foot.replace('Foot','Calf')][:3,3]+FORWARD*8 for foot in feet}
        for t in np.linspace(0,2,81):
            push = min(t,1.)
            gather = max(t-1.,0.)
            swing = min(push/.90,1.)
            drop = (4+(10 if shield else 4)*ease(push))*(1-ease(gather)) + (4 if shield else 0)
            targets = {lead:feet[lead]+FORWARD*(travel[lead]*ease(swing)-distance*push)+Z*8*np.sin(np.pi*swing)**2,
                       rear:feet[rear]-FORWARD*(distance*push-travel[rear]*ease(gather))+Z*5*np.sin(np.pi*gather)**2}
            pose = dict(base)
            q, pos = base[pelvis]
            pose[pelvis] = [q,pos-basis.T@Z*drop]
            solved, limited = fit_pose_targets(pose,bones,fk,targets,poles,anatomical=True)
            assert not limited, (rig,name,t)
            # Verify FK including the capsule trajectory. Rear foot anchors the push,
            # then the lead foot anchors recovery at the new world position.
            world = fk(solved)
            for foot in feet:
                assert np.allclose(world[foot][:3,3],targets[foot],atol=.02), (rig,foot,t)
            frame = {n:[*solved[n],stance[n][2]] for n in [pelvis,'Bip01 Spine',*lower]}
            q, pos, scale = stance['Bip01']
            frame['Bip01'] = [q,pos+FORWARD*distance*push,scale]
            append_frame(rows,offset+t,frame)
    return encode_sequence(rows,labels)


if __name__ == '__main__':
    for rig in ('xbase_anim','xbase_animkna'):
        path = ROOT/'Animations'/rig/'requiem_forward_lunge.kf'
        path.write_bytes(build(rig))
        path.with_suffix('.yaml').write_text('''blending_rules:
  - from: "*"
    to: "requiemforwardlunge*"
    easing: sineOut
    duration: 0.045
  - from: "requiemforwardlunge*"
    to: "requiemforwardlunge*"
    easing: linear
    duration: 0
''')
