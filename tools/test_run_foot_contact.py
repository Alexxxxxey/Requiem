"""Check that the contact trial changes only visual root height, not gait/time."""
import argparse,json,hashlib
from pathlib import Path
import numpy as np
from build_kimodo_run_animation import build,ROOT
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose

BASE=ROOT/'docs/assets/run_foot_contact_20261119'

def floor_trace(data,body,times):
    channels=tracks(read_kf(data));rig=body['bones'];bind={n:np.array(v['world'])for n,v in rig.items()}
    mesh=next(x for x in body['meshes']if x['name']=='Tri Right Foot')
    vertices=np.column_stack([mesh['vertices'],np.ones(len(mesh['vertices']))]);floors=[]
    for t in times:
        world=world_pose(channels,float(t),rig,bind);posed=np.zeros((len(vertices),3))
        for bone,entries in mesh['weights'].items():
            entries=np.array(entries);ids=entries[:,0].astype(int);weights=entries[:,1]
            posed[ids]+=(vertices[ids]@(world[bone]@np.linalg.inv(bind[bone])).T)[:,:3]*weights[:,None]
        floors.append(posed[:,2].min())
    return np.array(floors)

def main(vanilla):
    profile=json.loads((ROOT/'tools/animation_assets/mixamo_slow_run_ground_contact.json').read_text())
    trial=ROOT/'docs/assets/mixamo_slow_run_20261119';female=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    candidate,receipt=build(np.load(trial/'motion.npz'),json.loads((trial/'skeleton.json').read_text()),female,vanilla.read_bytes(),art=profile)
    assert candidate==(BASE/'candidate.kf').read_bytes()
    before=(BASE/'before_run.kf').read_bytes();assert hashlib.sha256(before).hexdigest()=='8560edd73bee98724b4fa2e5c4e9ed70acd83c89a186f980e00be8e30c55a859'
    old,new=tracks(read_kf(before)),tracks(read_kf(candidate));ok,nk=animation_keys(read_kf(before)),animation_keys(read_kf(candidate))
    assert ok==nk and set(old)==set(new),'markers, footstep timing or bones changed'
    for name in old:
        if name!='Bip01':assert old[name]==new[name],('pose/local bone changed',name)
        else:assert old[name][0]==new[name][0] and old[name][2]==new[name][2]
    a,b=[nk['runforward: '+key]for key in ['loop start','loop stop']]
    shift=receipt['ground_offset']-receipt['virtual_toe_ground_offset']
    for t in np.linspace(nk['runforward: start'],nk['runforward: stop'],601):
        p,q=[np.array(boundary_value(x['Bip01'][1],float(t),None))for x in [old,new]]
        assert np.max(abs(p[:2]-q[:2]))<3e-5,'horizontal stride/root travel changed'
        assert q[2]<=p[2]+1e-4,'new root-height bounce introduced'
        if a+1e-5<t<b-1e-5:assert abs((p[2]-q[2])-shift)<2e-5
    male=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text());results={}
    loop_times=np.linspace(a,b,241);full_times=np.linspace(nk['runforward: start'],nk['runforward: stop'],601)
    for sex,body in [('male',male),('female',female)]:
        original=floor_trace(before,body,loop_times);changed=floor_trace(candidate,body,loop_times)
        assert original.min()>2 and -.001<changed.min()<.001,(sex,changed.min())
        start=floor_trace(before,body,full_times);end=floor_trace(candidate,body,full_times)
        # Existing native entrance/exit contacts remain; do not worsen them.
        assert np.max(np.minimum(start,0)-end)<.02,(sex,'new transition penetration',np.max(np.minimum(start,0)-end))
        results[sex]=dict(loop_skin_floor_before=float(original.min()),loop_skin_floor_after=float(changed.min()),full_clip_minimum_before=float(start.min()),full_clip_minimum_after=float(end.min()))
    r=dict(status='PASS OFFLINE HEIGHT/POSE/TIMING CONTRACT',visual_root_lowering_units=shift,cycle_seconds=b-a,stride_units=receipt['stride_units'],native_root_velocity=receipt['native_root_velocity'],same_pose_channels=True,same_horizontal_travel=True,same_marker_sound_times=True,
        bodies=results,known_issue='Original native entrance/exit still contain below-floor foot poses; this height-only trial preserves those rather than deepening them.',native_gameplay='UNTESTED')
    (BASE/'validation.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);main(p.parse_args().vanilla)
