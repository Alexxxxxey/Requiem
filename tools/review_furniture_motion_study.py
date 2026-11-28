"""Retarget and measure one offline Kimodo furniture sample on original Robert."""
import argparse,json
from pathlib import Path
import numpy as np
from build_kimodo_run_animation import MAPPING,build,ROOT
from build_offhand_throw_animation import tracks,read_kf
from test_kimodo_run_animation import world_pose,intersecting_triangles

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--study',type=Path,required=True);parser.add_argument('--vanilla',type=Path,required=True);a=parser.parse_args()
    p=a.study;g=p/'generated';target=json.loads((p/'targets.json').read_text());m=np.load(g/'motion.npz');s=json.loads((g/'skeleton.json').read_text());s['native_bone_map']=MAPPING
    children={}
    for b in MAPPING:
        child={'Pelvis':'Spine','Spine':'Spine1','Spine1':'Spine2','Spine2':'Neck','Neck':'Head','Clavicle':'UpperArm','UpperArm':'Forearm','Forearm':'Hand','Thigh':'Calf','Calf':'Foot','Foot':'Toe0'}.get(b.split()[-1])
        if child:
            n=' '.join(b.split()[:-1]+[child])
            if n in MAPPING:children[b]=n
    s['direction_children']=children;(g/'skeleton.json').write_text(json.dumps(s,indent=2)+'\n')
    art=json.loads((ROOT/'tools/animation_assets/mixamo_fast_run_trial.json').read_text());art.update(status='KIMODO OFFLINE STUDY / NOT INSTALLED',motionKind='furniture',animationGroup='requiemstudy'+p.name,firstFrame=0,lastFrame=len(m['posed_joints'])-1)
    (g/'art_profile.json').write_text(json.dumps(art,indent=2)+'\n');body=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text());raw,receipt=build(m,s,body,a.vanilla.read_bytes(),art=art)
    if target['profile'].get('contactBake'):
        from bake_furniture_contacts import bake
        (g/'robert_raw.kf').write_bytes(raw)
        raw,polish=bake(raw,body,target['profile']['contactBake'])
        receipt['contact_bake']=polish
    (g/'robert.kf').write_bytes(raw);(g/'robert.json').write_text(json.dumps(receipt,indent=2)+'\n')
    scale=receipt['source_to_native_scale'];h=target['profile']['seatHeight'];center=np.array(target['seat_center_soma'])
    seat=np.array([-center[0]*scale+receipt['lateral_origin_units'],center[2]*scale,center[1]*scale-receipt['ground_offset']])
    scene=[];kind=target['profile']['kind'];dims=target['profile'].get('scene',{});width=dims.get('benchWidth',42);depth=dims.get('benchDepth',36)
    def box(name,c,size,color):scene.append(dict(name=name,center=(np.array(c)*.0125).tolist(),size=(np.array(size)*.0125).tolist(),color=color))
    box('Seat plank',seat-[0,0,2.5],[width,depth,5],[.45,.29,.12,1])
    for x in [-width*.35,width*.35]:box('Seat leg',seat+[x,0,-seat[2]/2],[5,depth*.65,seat[2]-5],[.32,.20,.10,1])
    if kind=='bench':
        edge=dims['tableInnerEdge'];top=dims['tableHeight']-receipt['ground_offset'];box('Tabletop',[seat[0],seat[1]+edge+35,top-3],[160,70,6],[.34,.36,.37,1])
        for x in [-60,60]:box('Table leg',[seat[0]+x,seat[1]+edge+60,top/2],[6,6,top-6],[.24,.25,.26,1])
    else:box('Chair back',seat+[0,-depth/2,24],[width,5,48],[.32,.20,.10,1])
    (g/'scene.json').write_text(json.dumps(dict(boxes=scene,note='Offline test furniture, not a loaded game scene'),indent=2)+'\n')
    errors=[]
    ids={n:s['names'].index(n)for n in ['Hips','LeftFoot','RightFoot','LeftHand','RightHand']}
    for k in target['keys']:
        for n,xyz in k['joints'].items():errors.append(np.linalg.norm(m['posed_joints'][k['frame'],ids[n]]-xyz))
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};inv={n:np.linalg.inv(v)for n,v in bind.items()};channels=tracks(read_kf(raw));meshes=[]
    for row in body['meshes']:
        if not any(part in row['name']for part in ['Upper Leg','Knee','Ankle','Foot']):continue
        v=np.array(row['vertices']);f=np.array(row['faces']);left=v[:,0]<0
        meshes.append((row,np.column_stack([v,np.ones(len(v))]),f[left[f].all(axis=1)],f[(~left[f]).all(axis=1)]))
    collisions=[];plank_intrusions=[]
    lower=seat-np.array([width/2,depth/2,5]);upper=seat+np.array([width/2,depth/2,0])
    for stamp in np.linspace(0,receipt['duration'],121):
        w=world_pose(channels,stamp,rig,bind);lt=[];rt=[]
        for row,v,lf,rf in meshes:
            posed=np.zeros((len(v),3))
            for n,entries in row['weights'].items():
                e=np.array(entries);idx=e[:,0].astype(int);weights=e[:,1];posed[idx]+=(v[idx]@(w[n]@inv[n]).T)[:,:3]*weights[:,None]
            lt.append(posed[lf]);rt.append(posed[rf])
            if kind=='bench' and any(part in row['name']for part in ['Ankle','Foot']):
                inside=((posed>lower+.2)&(posed<upper-.2)).all(axis=1)
                if inside.any():plank_intrusions.append(dict(time=float(stamp),mesh=row['name'],vertices=int(inside.sum())))
        hit=intersecting_triangles(np.concatenate(lt),np.concatenate(rt))
        if hit:collisions.append(dict(time=float(stamp),triangle_pairs=len(hit)))
    result=dict(status='GENERATED / RETARGETED / OFFLINE CHECK; NOT INSTALLED',frames=len(m['posed_joints']),source_key_joint_error_max_m=float(max(errors)),source_key_joint_error_mean_m=float(np.mean(errors)),skin_poses=121,leg_intersection_poses=len(collisions),leg_intersections=collisions,ankle_foot_intrusion_records=len(plank_intrusions),ankle_foot_intruding_vertices=sum(x['vertices']for x in plank_intrusions),bench_intrusions=plank_intrusions,foot_table_clearance='NOT CERTIFIED: boxes and point containment are bounded diagnostics',post_processing=False,requiem_contact_bake='contact_bake'in receipt)
    (g/'validation.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:v for k,v in result.items()if k not in ['leg_intersections','bench_intrusions']},indent=2))
if __name__=='__main__':main()
