"""Build the supplied backward/diagonal Jog trial through the shared retargeter.

Own custom groups only; no native movement override. Diagonal variants undo
the current engine's steady Root/Spine1/Head yaw additions in their KF, not in
engine/mod code. Root travel remains on the native forward/backward axis.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_kimodo_run_animation import ROOT, build
from build_offhand_throw_animation import read_kf, tracks, animation_keys
from build_bed_animation import encode_sequence
from build_female_locomotion_pack import compose
from audit_kimodo_run_width import sample_world, multiply, rigid_inverse

PROFILE = ROOT/'tools/animation_assets/directional_run_trial.json'


def mirrored_motion(motion, skeleton):
    names = skeleton['names']
    def opposite(name):
        return ('Right'+name[4:] if name.startswith('Left') else
                'Left'+name[5:] if name.startswith('Right') else name)
    indices = [names.index(opposite(n)) if opposite(n) in names else i for i,n in enumerate(names)]
    reflection = np.diag([-1.,1.,1.])
    result = {k: np.array(v,copy=True) for k,v in motion.items()}
    result['posed_joints'] = motion['posed_joints'][:,indices]@reflection
    result['global_rot_mats'] = reflection@motion['global_rot_mats'][:,indices]@reflection
    result['root_positions'] = motion['root_positions']@reflection
    return result


def compensate_native_turn(data, rig, degrees, upper_fraction, backward):
    """Inverse the engine yaw presentation at a settled diagonal, preserving physics.

    The matching forward operation is tested independently on actual FK. The
    trial only selects diagonal groups in the unarmed stance, where the native
    upper-body fraction is1/2. No preference or dependency is edited.
    """
    parsed = read_kf(data)
    channels, keys = tracks(parsed), animation_keys(parsed)
    rows = {n:[list(c[1]) for c in ch] for n,ch in channels.items()}
    bind = {n:b['world'] for n,b in rig['bones'].items()}
    local = {n:multiply(rigid_inverse(bind[b['parent']]),bind[n]) if b['parent'] else bind[n]
             for n,b in rig['bones'].items()}
    theta = np.radians(degrees)
    corrections = {'Bip01':-theta, 'Bip01 Spine1':theta*(1-upper_fraction),
                   'Bip01 Head':theta*upper_fraction}
    cache = {}
    for bone, angle in corrections.items():
        if not angle:continue
        delta = Rotation.from_rotvec([0,0,angle]).as_matrix()
        result=[]
        for t,q,extra in rows[bone][0]:
            if t not in cache:
                cache[t]={n:np.array(v) for n,v in sample_world(rig['bones'],local,channels,t,matrices=True).items()}
            world=cache[t];parent=rig['bones'][bone]['parent']
            rotation=delta@world[bone][:3,:3]
            if parent:rotation=world[parent][:3,:3].T@rotation
            value=Rotation.from_matrix(rotation).as_quat()[[3,0,1,2]]
            if value@q<0:value*=-1
            result.append((t,tuple(value),extra))
        rows[bone][0]=result
    # Native CharacterController already rotates root travel towards input.
    # Diagonal authored translation here would rotate physical movement twice.
    root=rows['Bip01'][1]
    a,b=root[0][1],root[-1][1]
    distance=float(np.linalg.norm(np.array(b[:2])-np.array(a[:2])))
    t0,t1=root[0][0],root[-1][0]
    rows['Bip01'][1]=[(t,(0.,(-1 if backward else 1)*distance*(t-t0)/(t1-t0),v[2]),e)
                       for t,v,e in root]
    text=next(v[2] for k,v in parsed if k=='NiTextKeyExtraData')
    return encode_sequence(rows,text),distance/(t1-t0)


def build_trial(vanilla, write=False):
    cfg=json.loads(PROFILE.read_text());base=ROOT/cfg['sourceDirectory']
    rig=json.loads((ROOT/cfg['bodyReference']).read_text())
    assets=[];records=[]
    for row in cfg['clips']:
        folder=base/row['source'];motion=np.load(folder/'motion.npz')
        skeleton=json.loads((folder/'skeleton.json').read_text())
        carrier=mirrored_motion(motion,skeleton) if row.get('mirror') else motion
        art=cfg['defaults']|row['profile']
        authored,receipt=build(carrier,skeleton,rig,vanilla,art=art)
        data,velocity=compensate_native_turn(authored,rig,row['engineYawDegrees'],
            cfg['engineUpperBodyFraction'],row['backward'])
        receipt.update(source=row['source'],mirrored=bool(row.get('mirror')),
            engine_yaw_degrees=row['engineYawDegrees'],engine_upper_body_fraction=cfg['engineUpperBodyFraction'],
            native_velocity=velocity,kf_sha256=hashlib.sha256(data).hexdigest(),
            source_motion_sha256=hashlib.sha256((folder/'motion.npz').read_bytes()).hexdigest())
        assets.append(data);records.append(receipt)
        if write:
            target=base/'native'/row['key'];target.mkdir(parents=True,exist_ok=True)
            (target/'source_pose.kf').write_bytes(authored)
            (target/'clip.kf').write_bytes(data)
            (target/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    output=compose(assets,cfg['clipGapSeconds'])
    receipt=dict(status=cfg['status'],output=cfg['output'],kf_sha256=hashlib.sha256(output).hexdigest(),clips=records,
        scope='PLAYER backward and unarmed settled diagonal Run; steady native turn compensation; no gameplay speed/axis owner',
        forward_sprint_jump_modified=False,external_dependencies_modified=False)
    if write:
        (base/'directional_run.kf').write_bytes(output)
        (base/'build_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    return output,receipt


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--vanilla',type=Path,required=True)
    args=p.parse_args();_,receipt=build_trial(args.vanilla.read_bytes(),write=True)
    print(json.dumps({r['animation_group']:r['native_velocity'] for r in receipt['clips']},indent=2))
