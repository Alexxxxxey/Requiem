"""Verify directional Jog assets and the engine-yaw round trip on original Robert."""
import argparse,json,hashlib,re
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from build_directional_run import build_trial,PROFILE
from build_kimodo_run_animation import ROOT
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose
from test_female_locomotion_pack import check_skin


def native_world(ch,t,rig,bind,theta,upper_fraction):
    """Forward engine controllers, independently of inverse authoring helper."""
    world={};angles={'Bip01':theta,'Bip01 Spine1':theta*(upper_fraction-1),
                     'Bip01 Head':-theta*upper_fraction}
    for name,row in rig.items():
        parent=row['parent'];local=np.linalg.inv(bind[parent])@bind[name] if parent else bind[name].copy()
        if name in ch:
            q,p,_=ch[name]
            if q[1]:local[:3,:3]=Rotation.from_quat(np.array(boundary_value(q,t,None))[[1,2,3,0]]).as_matrix()
            if p[1]:local[:3,3]=boundary_value(p,t,None)
        value=world[parent]@local if parent else local
        if name in angles:value[:3,:3]=Rotation.from_rotvec([0,0,angles[name]]).as_matrix()@value[:3,:3]
        world[name]=value
    return world


def main(vanilla):
    cfg=json.loads(PROFILE.read_text());base=ROOT/cfg['sourceDirectory']
    female=json.loads((ROOT/cfg['bodyReference']).read_text())
    male=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())
    assert female['bones']==male['bones'];rig=female['bones'];bind={n:np.array(v['world'])for n,v in rig.items()}
    data,receipt=build_trial(vanilla.read_bytes())
    assert data==(base/'directional_run.kf').read_bytes()
    assert data==(ROOT/cfg['output']).read_bytes(), 'installed directional bank is stale'
    runtime=(ROOT/'scripts/Requiem/balance_config.lua').read_text().split('directionalRunAnimation = {',1)[1]
    bank=animation_keys(read_kf(data));expected={r['profile']['animationGroup'] for r in cfg['clips']}
    assert {k.split(':')[0]for k in bank if k.endswith(': start')}==expected
    results={}
    for row,record in zip(cfg['clips'],receipt['clips']):
        profile=re.search(r'\b'+row['key']+r'\s*=\s*\{([^}]+)\}',runtime).group(1)
        assert re.search(r"group\s*=\s*'([^']+)'",profile).group(1)==row['profile']['animationGroup']
        assert abs(float(re.search(r'nativeVelocity\s*=\s*([\d.]+)',profile).group(1))-record['native_velocity'])<1e-6
        folder=base/'native'/row['key'];raw=(folder/'clip.kf').read_bytes();kf=read_kf(raw);channels=tracks(kf)
        source=tracks(read_kf((folder/'source_pose.kf').read_bytes()));keys=animation_keys(kf);group=row['profile']['animationGroup']
        a,b=[keys[group+': '+s]for s in ('loop start','loop stop')]
        assert a==0 and b>0
        start=np.array(boundary_value(channels['Bip01'][1],a,()))
        stop=np.array(boundary_value(channels['Bip01'][1],b,()))
        assert abs(stop[0]-start[0])<1e-5 and (stop[1]-start[1])*(-1 if row['backward'] else 1)>0
        assert abs(np.linalg.norm((stop-start)[:2])/(b-a)-record['native_velocity'])<1e-5
        for name,chs in channels.items():
            for ci,ch in enumerate(chs):
                for _,v,_ in ch[1]:
                    assert np.isfinite(v).all()
                    if ci==0:assert abs(np.linalg.norm(v)-1)<1e-6
                if name!='Bip01'and ch[1]:assert np.allclose(boundary_value(ch,a,()),boundary_value(ch,b,()),atol=1e-5),name
        error=0.;negative=0.
        for t in np.linspace(a,b,121):
            authored=world_pose(source,float(t),rig,bind)
            restored=native_world(channels,float(t),rig,bind,np.radians(row['engineYawDegrees']),cfg['engineUpperBodyFraction'])
            wrong=native_world(channels,float(t),rig,bind,0,cfg['engineUpperBodyFraction'])
            for name in authored:
                pa=authored[name][:3,3]-authored['Bip01'][:3,3];pb=restored[name][:3,3]-restored['Bip01'][:3,3]
                error=max(error,float(np.max(abs(pa-pb))),float(np.max(abs(authored[name][:3,:3]-restored[name][:3,:3]))))
                negative=max(negative,float(np.max(abs(authored[name][:3,:3]-wrong[name][:3,:3]))))
        assert error<.002,(row['key'],error)
        if row['engineYawDegrees']:assert negative>.4,'negative control did not detect omitted native yaw'
        skin={sex:check_skin((folder/'source_pose.kf').read_bytes(),body,241)for sex,body in [('male',male),('female',female)]}
        assert not any(v['intersections']for v in skin.values()),(row['key'],skin)
        results[row['key']]=dict(native_velocity=record['native_velocity'],cycle_seconds=b-a,
            steady_yaw_roundtrip_max_native_units_or_matrix_error=error,
            wrong_yaw_negative_control_error=negative,leg_skin=skin,
            kf_sha256=hashlib.sha256(raw).hexdigest())
        print('PASS',row['key'],'signed native-axis travel, finite/closed KF, engine-yaw inverse and both original Robert leg surfaces',flush=True)
    preserved={'Animations/xbase_anim/zz_requiem_kimodo_run.kf':'cc4931d49616d89919dbfb557d361d0349db90cfe13188aa0cf278db8250e729',
        'Animations/xbase_anim/zz_requiem_sprint.kf':'62c3f583dda76be6a77cb0d06c678d161f1b0e866586807b8cc41517e2aff796',
        'Animations/xbase_anim/zz_requiem_running_jump.kf':'100fbf6adbaa844043165bdf5c88387856bd8e27b391fdc68bc8c58255b8b198',
        'Requiem.omwscripts':'197a99fcc16c91954fc353ffa889426c15c6fbacace430f7c7f00649df854703'}
    for p,want in preserved.items():assert hashlib.sha256((ROOT/p).read_bytes()).hexdigest()==want,p
    for body in (male,female):assert hashlib.sha256(Path(body['source']).read_bytes()).hexdigest()==body['sha256']
    for source in {r['source']for r in cfg['clips']}:
        r=json.loads((base/source/'import_receipt.json').read_text());assert hashlib.sha256((Path('/Users/aleksey/Downloads')/r['source_file']).read_bytes()).hexdigest()==r['source_sha256']
    assert not(ROOT/'Animations/xbase_anim_female/zz_requiem_female_locomotion.kf').exists()
    report=dict(status='PASS SCOPED OFFLINE DIRECTIONAL ASSET CONTRACT',clips=results,preserved_hashes=preserved,
        native_gameplay='Separate native_validation/validation.json; this suite is offline only',limits=['Steady +/-45-degree native turn, unarmed stance for diagonals',
            'Raw Robert body/leg skin; not full-head/equipment/terrain acceptance','Gameplay speeds remain existing; clock scales by actual speed/source velocity'])
    (base/'validation.json').write_text(json.dumps(report,indent=2)+'\n')
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);main(p.parse_args().vanilla)
