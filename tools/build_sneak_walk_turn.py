"""Derive a bent Sneak Walk turn without rebuilding the accepted shared bank."""
import copy
import hashlib
import json
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from animation_test_support import clip_channels
from audit_kimodo_run_width import REFERENCE
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_bed_animation import encode_sequence
from build_female_locomotion_pack import compose
from build_kimodo_run_animation import ROOT,row_foot_floor
from build_movement_transitions import fit_forward_lean,pose_rows,write_turn_metadata
from build_offhand_throw_animation import animation_keys,read_kf,tracks

MAIN=ROOT/'Animations/xbase_anim/zz_requiem_crouch_walk.kf'
OUTPUT=ROOT/'Animations/xbase_anim/zz_requiem_sneak_walk_turn.kf'
SUMMARY=ROOT/'docs/assets/crouch_walk_20261120/build.json'
REPORT=ROOT/'docs/assets/movement_transitions_20261122/walk_lumbar/build.json'
SPINE_CHAIN=('Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck')


def sagittal_segments(world):
    """Bone-position inclinations in the actor's own sagittal plane."""
    right=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
    right[2]=0;right/=np.linalg.norm(right);forward=np.cross([0,0,1],right)
    return {bone:float(np.degrees(np.arctan2((world[end][:3,3]-world[bone][:3,3])@forward,
        (world[end][:3,3]-world[bone][:3,3])[2])))for bone,end in zip(SPINE_CHAIN,SPINE_CHAIN[1:])}


def sagittal_curve(world):
    segments=sagittal_segments(world)
    return {bone:(segments[bone]-segments[parent]+180)%360-180
        for parent,bone in zip(SPINE_CHAIN,SPINE_CHAIN[1:-1])}


def fit_spine_curve(rig,poses,fk,target):
    """Copy sagittal curvature only; keep the source turn's yaw and side bend.

    Matching overall lean alone rotates an upright walking back at the hips.
    Fit each inter-segment bend before the common total-lean/contact fit.
    """
    for pose in poses:
        for bone in SPINE_CHAIN[1:-1]:
            world=fk(pose);current=sagittal_curve(world)[bone]
            right=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
            right[2]=0;right/=np.linalg.norm(right)
            tilt=Rotation.from_rotvec(right*np.radians(current-target[bone])).as_matrix()
            parent=world[rig['bones'][bone]['parent']][:3,:3]
            pose[bone][0]=Rotation.from_matrix(parent.T@tilt@world[bone][:3,:3]).as_quat(scalar_first=True)
    return poses


def forward_lean(world):
    right=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
    right[2]=0;right/=np.linalg.norm(right)
    trunk=world['Bip01 Neck'][:3,3]-world['Bip01 Pelvis'][:3,3]
    return float(np.degrees(np.arctan2(trunk@np.cross([0,0,1],right),trunk[2])))


def build():
    profile=json.loads((ROOT/'tools/animation_assets/full_turns.json').read_text())
    spec=profile['sneakWalkingBent'];summary=json.loads(SUMMARY.read_text());metadata=summary['source_turns']
    raw=MAIN.read_bytes();main_sha=hashlib.sha256(raw).hexdigest()
    assert main_sha==summary['sha256'],'shared-bank receipt is stale; rebuild it first'
    bank=read_kf(raw);keys=animation_keys(bank);channels=tracks(bank)
    rig=json.loads(REFERENCE.read_text());male=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())
    fk=rig_fk(rig['bones']);a,b=keys[spec['referenceGroup']+': loop start'],keys[spec['referenceGroup']+': loop stop']
    reference=clip_channels(channels,a,b)
    reference_worlds=[fk(sample_pose(reference,t))for t in np.linspace(a,b,round((b-a)*spec['sampleFps'])+1)]
    leans=[forward_lean(w)for w in reference_worlds]
    assert spec['spineShape']=='referenceMeanSagittalCurve'
    curves=[sagittal_curve(w)for w in reference_worlds]
    target_curve={bone:float(np.mean([c[bone]for c in curves]))for bone in SPINE_CHAIN[1:-1]}
    target=float(np.mean(leans));assets=[];result={};details={}
    for side,sign in [('right',-1),('left',1)]:
        source=metadata[spec['deriveFrom']][side];group=source['prefix']+'0'
        a,b=keys[group+': start'],keys[group+': stop'];ch=clip_channels(channels,a,b);duration=source['duration']
        times=np.linspace(0,duration,round(duration*spec['sampleFps'])+1)
        poses=[sample_pose(ch,a+t/duration*(b-a))for t in times]
        before=[forward_lean(fk(p))for p in poses]
        source_worlds=[fk(p)for p in poses]
        poses=fit_spine_curve(rig,poses,fk,target_curve)
        poses,limited=fit_forward_lean(rig,poses,fk,target,source_worlds=source_worlds)
        assert limited==0,(side,'torso bend exceeded anatomical leg reach')
        after=[forward_lean(fk(p))for p in poses]
        rows=pose_rows(list(zip(map(float,times),poses)))
        support=np.linspace(0,duration,round(duration*profile['supportFps'])+1)
        floor=np.minimum(row_foot_floor(rig,rows,support),row_foot_floor(male,rows,support))
        height=np.interp(support,times,[p['Bip01'][1][2]for p in poses])
        lift=np.maximum(0.,profile['soleClearance']-floor)
        rows['Bip01'][1]=[(float(t),(0.,0.,float(z+dz)),())for t,z,dz in zip(support,height,lift)]
        prefix=spec['prefix']+side
        for index in range(metadata['maximum']//metadata['step']+1):
            fitted=copy.deepcopy(rows);rotation=Rotation.from_euler('z',-sign*index*metadata['step'],degrees=True)
            fitted['Bip01'][0]=[(t,tuple((rotation*Rotation.from_quat(q,scalar_first=True)).as_quat(scalar_first=True)),e)
                for t,q,e in fitted['Bip01'][0]]
            name=prefix+str(index)
            assets.append(encode_sequence(fitted,[(0,name+': start'),(duration,name+': stop')]))
        result[side]=dict(copy.deepcopy(source),prefix=prefix,derivedFrom=spec['deriveFrom'],
            referenceGroup=spec['referenceGroup'],forwardLeanDegrees=target,
            spineCurveDegrees={bone.removeprefix('Bip01 ').lower():angle for bone,angle in target_curve.items()})
        details[side]={'source_prefix':source['prefix'],'seconds':duration,'original_lean_min':min(before),
            'original_lean_mean':float(np.mean(before)),'original_lean_max':max(before),
            'new_lean_min':min(after),'new_lean_max':max(after),'leg_reach_clamps':limited,'maximum_sole_lift':float(lift.max())}
    output=compose(assets,.1);OUTPUT.write_bytes(output)
    OUTPUT.with_suffix('.yaml').write_text('''blending_rules:
  - from: "*"
    to: "requiemlowwalkturn*"
    easing: sineInOut
    duration: 0.08
  - from: "requiemlowwalkturn*"
    to: "requiemlowwalkturn*"
    easing: linear
    duration: 0
''')
    sha=hashlib.sha256(output).hexdigest();metadata['sneakWalkingBent']=result
    summary.setdefault('derived_turns',{})['sneakWalkingBent']={'asset':str(OUTPUT.relative_to(ROOT)),'sha256':sha}
    SUMMARY.write_text(json.dumps(summary,indent=2)+'\n');write_turn_metadata(metadata)
    REPORT.parent.mkdir(parents=True,exist_ok=True)
    report={'status':'IMPLEMENTED / authoring receipt; verification is separate','reference_group':spec['referenceGroup'],
        'reference_lean_min':min(leans),'reference_lean_mean':target,'reference_lean_max':max(leans),
        'reference_spine_curve_degrees':target_curve,
        'main_bank_sha256':main_sha,'derived_bank_sha256':sha,'sides':details}
    REPORT.write_text(json.dumps(report,indent=2)+'\n')
    print('Built bent Sneak Walk turn:',round(target,3),'degrees;',len(assets),'heading groups; accepted bank unchanged')


if __name__=='__main__':build()
