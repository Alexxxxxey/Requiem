"""Pinned non-cyclic Mixamo jump on original Robert; native physics unchanged."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from build_kimodo_run_animation import build, ROOT, CHANGE
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose,intersecting_triangles

def check(vanilla, kind, trial):
    art=json.loads((ROOT/f'tools/animation_assets/mixamo_{kind}_jump_trial.json').read_text())
    body_path=ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
    assert hashlib.sha256(body_path.read_bytes()).hexdigest()=='2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56'
    body=json.loads(body_path.read_text());rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()}
    motion=np.load(trial/'motion.npz');skel=json.loads((trial/'skeleton.json').read_text())
    output,receipt=build(motion,skel,body,vanilla.read_bytes(),art=art)
    assert output==(ROOT/f'Animations/xbase_anim/zz_requiem_{kind}_jump.kf').read_bytes()
    nt=tracks(read_kf(output));nk=animation_keys(read_kf(output));g=art['animationGroup']
    assert set(nk)=={g+': '+k for k in ('start','apex','land','stop')}
    assert nk[g+': start']<nk[g+': apex']<nk[g+': land']<nk[g+': stop']
    assert not any('Toe' in n for n in nt)
    for n,channels in nt.items():
        for channel in channels:
            if not channel[1]:continue
            values=np.array([v for t,v,e in channel[1]])
            assert np.isfinite(values).all(),n
        q=np.array([v for t,v,e in channels[0][1]])
        if len(q):assert np.max(abs(np.linalg.norm(q,axis=1)-1))<1e-5,n
    root=nt['Bip01'][1]
    assert np.max(abs(np.array([v[:2]for t,v,e in root[1]])))<1e-6,'authored root drift'
    if kind=='backward':
        from build_kimodo_run_animation import row_foot_floor
        assert motion['root_positions'][art['landingFrame'],2] < motion['root_positions'][art['firstFrame'],2]
        stamps=np.r_[0.,np.linspace(nk[g+': land'],nk[g+': stop'],81)]
        soles=row_foot_floor(body,{n:[c[1] for c in channels] for n,channels in nt.items()},stamps)
        assert np.max(abs(soles))<.20,'unsupported foot at push-off or during recovery'
    pelvis=nt['Bip01 L Calf'][0]
    assert not np.allclose(pelvis[1][0][1],pelvis[1][-1][1]),'non-cyclic jump was closed like Run'
    # Independent source direction comparison at actual unwrapped source time.
    errors=[]
    for f in range(art['firstFrame'],art['lastFrame']+1):
        stamp=(f-art['firstFrame'])/skel['fps'];world=world_pose(nt,stamp,rig,bind)
        for bone,child in skel['direction_children'].items():
            if child not in nt:continue
            observed=world[child][:3,3]-world[bone][:3,3]
            source=(motion['posed_joints'][f,skel['names'].index(skel['native_bone_map'][child])]
                    -motion['posed_joints'][f,skel['names'].index(skel['native_bone_map'][bone])])@CHANGE.T
            errors.append(np.degrees(np.arccos(np.clip(observed@source/np.linalg.norm(observed)/np.linalg.norm(source),-1,1))))
    assert max(errors)<2, max(errors)
    # Exact original leg skin surfaces, not an idealized skeleton or a Fit body.
    inverse={n:np.linalg.inv(m)for n,m in bind.items()};meshes=[]
    for row in body['meshes']:
        if not any(p in row['name']for p in ['Upper Leg','Knee','Ankle','Foot']):continue
        v=np.array(row['vertices']);faces=np.array(row['faces']);left=v[:,0]<0
        meshes.append((row,np.column_stack([v,np.ones(len(v))]),left,faces[left[faces].all(axis=1)],faces[(~left[faces]).all(axis=1)]))
    gaps=[];exact=0
    for stamp in np.linspace(0,receipt['duration'],241):
        world=world_pose(nt,stamp,rig,bind);le=[];re=[];lt=[];rt=[]
        for row,vertices,left,lf,rf in meshes:
            posed=np.zeros((len(vertices),3))
            for bone,entries in row['weights'].items():
                e=np.array(entries);ids=e[:,0].astype(int);w=e[:,1]
                posed[ids]+=(vertices[ids]@(world[bone]@inverse[bone]).T)[:,:3]*w[:,None]
            le.append(posed[left,0].max());re.append(posed[~left,0].min());lt.append(posed[lf]);rt.append(posed[rf])
        gap=min(re)-max(le);gaps.append(gap)
        if gap<=0:
            exact+=1;assert not intersecting_triangles(np.concatenate(lt),np.concatenate(rt)),stamp
    result=dict(status='PASS',group=g,deterministic_kf=True,non_cyclic=True,source_direction_error_max_degrees=max(errors),
                original_robert_leg_skin_poses=241,min_x_gap_units=min(gaps),triangle_sat_poses=exact,
                kf_sha256=hashlib.sha256(output).hexdigest(),native_gameplay='separate native probe')
    print(json.dumps(result,indent=2))

def check_walk_contacts():
    from build_kimodo_run_animation import row_foot_floor

    body=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    rig=body['bones']
    bind={name:np.array(bone['world']) for name,bone in rig.items()}
    bank=ROOT/'Animations/xbase_anim'

    def load(name):
        blocks=read_kf((bank/f'zz_requiem_{name}.kf').read_bytes())
        return tracks(blocks),animation_keys(blocks)

    walk,keys=load('walking_jump')
    marks=[keys['requiemjumpwalk: '+key] for key in ('start','apex','land','stop')]
    assert len(keys)==4 and np.all(np.diff(marks)>0)
    run,run_keys=load('running_jump')
    walk_apex=world_pose(walk,marks[1],rig,bind)
    run_apex=world_pose(run,run_keys['requiemjumpforward: apex'],rig,bind)
    for s in ('L','R'):
        hand,shoulder=f'Bip01 {s} Hand',f'Bip01 {s} Clavicle'
        assert walk_apex[hand][2,3]-walk_apex[shoulder][2,3] < run_apex[hand][2,3]-run_apex[shoulder][2,3]
    walk_floor=row_foot_floor(body,{n:[c[1] for c in channels] for n,channels in walk.items()},marks)
    assert max(abs(walk_floor[[0,2,3]]))<.01 and walk_floor[1]>1

    light,keys=load('light_landing')
    times=np.linspace(keys['rqlandlight: start'],keys['rqlandlight: stop'],161)
    for clip in (walk,light):
        assert all(np.allclose(position[:2],0) for _,position,_ in clip['Bip01'][1][1])
    soles=row_foot_floor(body,{n:[c[1] for c in channels] for n,channels in light.items()},times)
    assert np.max(np.abs(soles))<.2
    for side in ('L','R'):
        # Both ankles have arrived by 0.16s on the unscaled source clock.
        foot=f'Bip01 {side} Foot'
        xy=np.array([world_pose(light,t,rig,bind)[foot][:2,3] for t in times if side=='L' or t>=.16])
        assert np.max(np.linalg.norm(xy-xy[0],axis=1))<.03
    print('PASS walking jump contacts, relaxed arms vs Run, light landing sole clearance and fixed footprints on Robert')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);args=p.parse_args()
    check(args.vanilla,'running',ROOT/'docs/assets/mixamo_running_jump_20261119')
    check(args.vanilla,'standing',ROOT/'docs/assets/mixamo_standing_jump_20261121')
    check(args.vanilla,'backward',ROOT/'docs/assets/mixamo_backward_jump_20261124')
    check_walk_contacts()
