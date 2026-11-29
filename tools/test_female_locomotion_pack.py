"""Independent native FK/skin checks for the female-only locomotion resource."""
import argparse,json,hashlib
from pathlib import Path
import numpy as np
from build_female_locomotion_pack import build_pack,PROFILE
from build_kimodo_run_animation import ROOT
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose,intersecting_triangles

def check_skin(data,body,count=241,time_range=None,reference_pose=None):
    bank=read_kf(data);channels=tracks(bank);rig=body['bones']
    if time_range is None:
        keys=animation_keys(bank);time_range=(min(keys.values()),max(keys.values()))
    bind={n:np.array(b['world'])for n,b in rig.items()};inverse={n:np.linalg.inv(m)for n,m in bind.items()};meshes=[]
    reference=bind if reference_pose is None else reference_pose
    for row in body['meshes']:
        if not any(k in row['name']for k in ['Upper Leg','Knee','Ankle','Foot']):continue
        v=np.array(row['vertices']);f=np.array(row['faces']);left=v[:,0]<0
        meshes.append((row,np.column_stack([v,np.ones(len(v))]),left,f[left[f].all(axis=1)],f[(~left[f]).all(axis=1)]))
    hits=[];exact=0;gaps=[]
    for stamp in np.linspace(*time_range,count):
        world=world_pose(channels,stamp,rig,bind);le=[];re=[];lt=[];rt=[]
        for side in ['L','R']:
            for a,b in [('Thigh','Calf'),('Calf','Foot')]:
                a,b='Bip01 '+side+' '+a,'Bip01 '+side+' '+b
                assert abs(np.linalg.norm(world[a][:3,3]-world[b][:3,3])-np.linalg.norm(reference[a][:3,3]-reference[b][:3,3]))<1e-4
        for row,v,left,lf,rf in meshes:
            p=np.zeros((len(v),3))
            for bone,entries in row['weights'].items():
                e=np.array(entries);ids=e[:,0].astype(int);w=e[:,1]
                p[ids]+=(v[ids]@(world[bone]@inverse[bone]).T)[:,:3]*w[:,None]
            le.append(p[left,0].max());re.append(p[~left,0].min());lt.append(p[lf]);rt.append(p[rf])
        gap=min(re)-max(le);gaps.append(gap)
        if gap<=0:
            exact+=1;collision=intersecting_triangles(np.concatenate(lt),np.concatenate(rt))
            if collision:hits.append(dict(time=float(stamp),triangles=len(collision)))
    return dict(poses=count,exact_sat_poses=exact,min_x_gap=min(gaps),intersections=hits)

def main(vanilla):
    cfg=json.loads(PROFILE.read_text());data,receipt=build_pack(vanilla.read_bytes());asset=ROOT/cfg['output']
    assert data==asset.read_bytes(),'offline female candidate differs from deterministic build'
    keys=animation_keys(read_kf(data));groups={key.split(':')[0]for key in keys if key.endswith(': start')}
    expected={row['profile']['animationGroup']for row in cfg['clips']}|{'jump'}
    assert groups==expected,(groups,expected)
    nt=tracks(read_kf(data));assert not any('Toe' in n for n in nt)
    for name,ch in nt.items():
        for c in ch:
            assert np.isfinite(np.array([v for t,v,e in c[1]])).all(),name
        q=np.array([v for t,v,e in ch[0][1]])
        assert np.max(abs(np.linalg.norm(q,axis=1)-1))<1e-5,name
    for g in groups-{'requiemfemalejump'}:
        a,b=[keys[g+': '+k]for k in ['loop start','loop stop']];assert b>a,g
        for name,ch in nt.items():
            for ci,c in enumerate(ch[:2]):
                if name=='Bip01'and ci==1:continue
                assert np.allclose(boundary_value(c,a,()),boundary_value(c,b,()),atol=1e-4),(g,name)
    # The shared male/first-person sources are not modified by this builder.
    assert cfg.get('installed') is False
    assert not (ROOT/'Animations/xbase_anim_female/zz_requiem_female_locomotion.kf').exists()
    body_path=ROOT/cfg['bodyReference']
    assert hashlib.sha256(body_path.read_bytes()).hexdigest()=='2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56'
    body=json.loads(body_path.read_text());results={}
    for row,record in zip(cfg['clips'],receipt['clips']):
        folder=ROOT/cfg['sourceDirectory']/row['source'];result=check_skin((folder/'clip.kf').read_bytes(),body)
        results[row['source']]=result
        print(row['source'],json.dumps({k:v for k,v in result.items()if k!='intersections'}),'collision poses',len(result['intersections']),flush=True)
        group=row['profile']['animationGroup'];v=record.get('native_ground_velocity')
        if v and group in ['walkforward','runforward']:assert v[1]>0 and abs(v[0])<.1,v
        if v and group in ['walkleft','runleft']:assert v[0]<0 and abs(v[1])<3,v
        if v and group in ['walkright','runright']:assert v[0]>0 and abs(v[1])<3,v
    output=dict(kf_sha256=hashlib.sha256(data).hexdigest(),groups=sorted(groups),clips=results)
    report=ROOT/cfg['sourceDirectory']/'geometry_validation.json';report.write_text(json.dumps(output,indent=2)+'\n')
    assert not any(v['intersections']for v in results.values()),'Robert leg-skin intersections; see geometry_validation.json'
    print('PASS deterministic female-only bank, native markers and held Jump loop, closed poses, normalized finite channels, signed travel and original Robert leg surfaces')

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);main(p.parse_args().vanilla)
