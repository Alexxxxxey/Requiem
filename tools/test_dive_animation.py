"""Non-cyclic Run To Dive on original Robert; native flight owns all travel."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from build_kimodo_run_animation import ROOT, CHANGE, build
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value
from test_kimodo_run_animation import world_pose
from test_female_locomotion_pack import check_skin

BASE=ROOT/'docs/assets/run_to_dive_20261120'


def main(vanilla, installed):
    art=json.loads((ROOT/'tools/animation_assets/mixamo_dive_trial.json').read_text())
    motion=np.load(BASE/'motion.npz');skeleton=json.loads((BASE/'skeleton.json').read_text())
    bodies={sex:json.loads((ROOT/path).read_text()) for sex,path in [
        ('female','docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),
        ('male','docs/assets/run_baseline_robert_20261119/male_body.json')]}
    data,receipt=build(motion,skeleton,bodies['female'],vanilla.read_bytes(),art=art)
    assert data==(BASE/'dive.kf').read_bytes(),'non-deterministic Dive build'
    if installed:assert data==(ROOT/'Animations/xbase_anim/zz_requiem_dive.kf').read_bytes()
    parsed=read_kf(data);channels=tracks(parsed);keys=animation_keys(parsed);g=art['animationGroup']
    assert set(keys)=={g+': '+s for s in ('start','apex','land','stop')}
    assert keys[g+': start']==0 and keys[g+': start']<keys[g+': apex']<keys[g+': land']<keys[g+': stop']
    assert abs(keys[g+': stop']-(art['lastFrame']-art['firstFrame'])/skeleton['fps'])<1e-6
    assert not any('Toe' in n for n in channels)
    root=np.array([v for _,v,_ in channels['Bip01'][1][1]])
    assert np.max(abs(root[:,:2]))<1e-6
    assert np.ptp(root[:,2])<1e-6,'authored gravity/flight duplicates native movement'
    for n,chs in channels.items():
        for ch in chs:
            assert np.isfinite(np.array([v for _,v,_ in ch[1]])).all(),n
        assert max(abs(np.linalg.norm(q)-1)for _,q,_ in chs[0][1])<2e-6,n
    assert not np.allclose(channels['Bip01 Spine2'][0][1][0][1],channels['Bip01 Spine2'][0][1][-1][1]),'Dive closed like a locomotion loop'
    rig=bodies['female']['bones'];bind={n:np.array(v['world'])for n,v in rig.items()}
    errors=[];tilts=[]
    for frame in range(art['firstFrame'],art['lastFrame']+1):
        t=(frame-art['firstFrame'])/skeleton['fps'];w=world_pose(channels,t,rig,bind)
        up=w['Bip01 Neck'][:3,3]-w['Bip01 Pelvis'][:3,3]
        tilts.append(float(np.degrees(np.arccos(np.clip(up[2]/np.linalg.norm(up),-1,1)))))
        for n,child in skeleton['direction_children'].items():
            if child not in channels:continue
            observed=w[child][:3,3]-w[n][:3,3]
            source=(motion['posed_joints'][frame,skeleton['names'].index(skeleton['native_bone_map'][child])]
                -motion['posed_joints'][frame,skeleton['names'].index(skeleton['native_bone_map'][n])])@CHANGE.T
            errors.append(float(np.degrees(np.arccos(np.clip(observed@source/np.linalg.norm(observed)/np.linalg.norm(source),-1,1)))))
    assert max(errors)<1 and tilts[-1]>120,(max(errors),tilts[-1])
    skin={}
    for sex,body in bodies.items():
        skin[sex]=check_skin(data,body,121)
        assert not skin[sex]['intersections'],(sex,skin[sex])
        assert hashlib.sha256(Path(body['source']).read_bytes()).hexdigest()==body['sha256']
    preserved=json.loads((BASE/'preserved_before.json').read_text())
    for p,h in preserved.items():assert hashlib.sha256((ROOT/p).read_bytes()).hexdigest()==h,p
    imported=json.loads((BASE/'import_receipt.json').read_text())
    assert hashlib.sha256((Path('/Users/aleksey/Downloads')/imported['source_file']).read_bytes()).hexdigest()==imported['source_sha256']
    report=dict(status='PASS BOUNDED DIVE ASSET',installed=installed,kf_sha256=hashlib.sha256(data).hexdigest(),
        markers=keys,maximum_source_direction_error_degrees=max(errors),torso_tilt_range_degrees=[min(tilts),max(tilts)],
        root_xyz_constant=True,native_flight_unchanged=True,original_robert_leg_skin=skin,preserved_hashes=preserved,
        limits=['Sampled original-body legs and source pose only; no full-body/equipment/native art acceptance'])
    (BASE/'asset_validation.json').write_text(json.dumps(report,indent=2)+'\n')
    print('PASS deterministic non-cyclic Dive; constant root, source directions/head-first pose, both original Robert leg surfaces and protected locomotion')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);p.add_argument('--installed',action='store_true')
    a=p.parse_args();main(a.vanilla,a.installed)
