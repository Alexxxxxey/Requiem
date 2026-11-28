"""Author sparse furniture keyframes for the public Kimodo constraints API.

Read-only source assets and SDK. This writes an offline study, never game KFs.
Native chair contacts supply the starting poses; SOMA fixed-length FK supplies
valid full-body constraints. Generated interpolation needs separate clearance
and Robert-skin review before it can replace a runtime furniture clip.
"""
import argparse,json,sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from build_kimodo_run_animation import MAPPING,CHANGE,align
from build_bed_animation import make_pose,tracks,read_kf,animation_keys,boundary_value,parent,add,turn,mul
from build_chair_animation import lap_arms,clips

ROOT=Path(__file__).resolve().parents[1]

def reference(source):
    native=read_kf(source);rows=tracks(native);idle=animation_keys(native)['idle: start'];rest={};world={}
    names=['Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head']
    names += ['Bip01 '+s+' '+b for s in ['L','R']for b in ['Clavicle','UpperArm','Forearm','Hand','Thigh','Calf','Foot']]
    for n in names:
        p=boundary_value(rows[n][1],idle,None);q=boundary_value(rows[n][0],idle,None);rest[n]=(p,q);par=parent(n)
        world[n]=(add(world[par][0],turn(world[par][1],p)),mul(world[par][1],q))if par else(p,q)
    return rest,world

def pose_world(local):
    world={}
    for n,(p,q)in local.items():
        par=parent(n)
        world[n]=(add(world[par][0],turn(world[par][1],p)),mul(world[par][1],q))if par else(p,q)
    return {n:(np.array(p),Rotation.from_quat(np.array(q)[[1,2,3,0]]).as_matrix())for n,(p,q)in world.items()}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--kimodo-root',type=Path,required=True);p.add_argument('--vanilla',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);a=p.parse_args()
    sys.dont_write_bytecode=True
    sys.path.insert(0,str(a.kimodo_root));import torch
    from kimodo.skeleton import SOMASkeleton77
    profile=json.loads(a.profile.read_text());s=SOMASkeleton77();names=s.bone_order_names;neutral=s.neutral_joints.numpy();parents=s.joint_parents.tolist()
    rest,ref=reference(a.vanilla.read_bytes());body=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text());bind={n:np.array(b['world'])for n,b in body['bones'].items()}
    invmap={v:k for k,v in MAPPING.items()if k in ref};child={}
    for n,k in invmap.items():
        children=[c for c in invmap if parents[names.index(c)]==names.index(n)]
        if children:child[n]=children[0]
    native_leg=sum(np.linalg.norm(bind[b][:3,3]-bind[c][:3,3])for c,b in [('Bip01 L Thigh','Bip01 L Calf'),('Bip01 L Calf','Bip01 L Foot')])
    soma_leg=sum(np.linalg.norm(neutral[names.index(b)]-neutral[names.index(c)])for c,b in [('LeftLeg','LeftShin'),('LeftShin','LeftFoot')]);scale=native_leg/soma_leg
    height=profile['seatHeight'];worlds=[]
    if profile['kind']=='side':
        definitions=next(defs for group,defs,mirror,correction in clips()if group=='requiemchairright'+str(height)and correction==0)
        definitions=dict(definitions,**{name:tuple(value)for name,value in profile.get('poses',{}).items()})
        keys=profile['keys'];poses=[make_pose(k['pose'],rest,ref,False,definitions,lap_arms)for k in keys]
    else:
        definitions={k:tuple(v)for k,v in profile['poses'].items()};keys=profile['keys'];poses=[make_pose(k['pose'],rest,ref,False,definitions,lap_arms)for k in keys]
    offsets=[];locals_=[];target_positions=[]
    for local in poses:
        world=pose_world(local);rots=[]
        for i,n in enumerate(names):
            if n in invmap:
                native=invmap[n];r=CHANGE.T@world[native][1]@bind[native][:3,:3].T@CHANGE
                r=Rotation.from_matrix(r).as_matrix()
                if n in child:
                    c=child[n];desired=CHANGE.T@(world[invmap[c]][0]-world[native][0]);before=r@(neutral[names.index(c)]-neutral[i]);r=align(before,desired)@r
            else:r=rots[parents[i]]if parents[i]>=0 else np.eye(3)
            rots.append(r)
        local_r=np.array([rots[i]if par<0 else rots[par].T@rots[i]for i,par in enumerate(parents)])
        hips=CHANGE.T@(world['Bip01 Pelvis'][0]+np.array([0,14,height]))/scale
        offsets.append(hips);locals_.append(local_r)
    offsets=np.array(offsets);origin=offsets[0,[0,2]].copy();offsets[:,[0,2]]-=origin
    local_r=np.array(locals_);_,positions,_=s.fk(torch.tensor(local_r),torch.tensor(offsets))
    constraints=[dict(type='fullbody',frame_indices=[k['frame']for k in keys],local_joints_rot=Rotation.from_matrix(local_r.reshape(-1,3,3)).as_rotvec().reshape(len(keys),77,3).tolist(),root_positions=offsets.tolist())]
    out=a.output;out.mkdir(parents=True,exist_ok=True);(out/'constraints.json').write_text(json.dumps(constraints)+'\n');(out/'prompt.txt').write_text(profile['prompt']+'\n')
    # Readable positions are independent of diffusion and expose dubious targets.
    ids=[names.index(n)for n in ['Hips','LeftFoot','RightFoot','LeftHand','RightHand']]
    receipt=dict(status='AUTHORED CONSTRAINTS / NOT GENERATED OR INSTALLED',profile=profile,frames=profile['frames'],native_units_per_meter=scale,canonical_origin_xz=origin.tolist(),seat_center_soma=[-origin[0],height/scale,-origin[1]],keys=[dict(frame=k['frame'],pose=k['pose'],joints=dict(zip(['Hips','LeftFoot','RightFoot','LeftHand','RightHand'],positions[i,ids].numpy().tolist())))for i,k in enumerate(keys)])
    (out/'targets.json').write_text(json.dumps(receipt,indent=2)+'\n');print(json.dumps(dict(output=str(out),keys=len(keys),scale=scale)))

if __name__=='__main__':main()
