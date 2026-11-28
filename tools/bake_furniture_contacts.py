"""Requiem-side fixed-length contact polish for an offline furniture KF."""
import json
import numpy as np
from scipy.spatial.transform import Rotation
from build_kimodo_run_animation import solve_leg_target,align
from build_bed_animation import encode_sequence
from build_offhand_throw_animation import read_kf,tracks,animation_keys
from test_kimodo_run_animation import world_pose

def rig_fk(rig):
    bind={n:np.array(b['world'])for n,b in rig.items()}
    local={n:np.linalg.inv(bind[b['parent']])@bind[n]if b['parent']else bind[n]for n,b in rig.items()}
    def fk(pose):
        world={}
        def joint(n):
            if n not in world:
                m=local[n].copy()
                if n in pose:
                    q,p=pose[n]
                    if q is not None:m[:3,:3]=Rotation.from_quat(np.array(q)[[1,2,3,0]]).as_matrix()
                    if p is not None:m[:3,3]=p
                par=rig[n]['parent'];world[n]=joint(par)@m if par else m
            return world[n]
        for n in rig:joint(n)
        return world
    return fk

def hinge_rotations(world,rig,pose,upper,lower,end,knee,target):
    """Fit endpoints using the native knee/elbow hinge, not two unrelated swings.

    Independently aligning upper/lower world rotations preserves endpoints but
    can leave a twisted joint. Put axial rotation in the upper limb and give
    the lower limb exactly one anatomical flexion axis.
    """
    bind={n:np.array(rig[n]['world'])for n in [upper,lower]}
    a=np.array(pose[lower][1],dtype=float);a/=np.linalg.norm(a)
    b=np.array(pose[end][1],dtype=float);b/=np.linalg.norm(b)
    expected=np.array([0.,0.,-1. if ' L 'in upper else 1.])if end.endswith('Hand')else np.array([-1.,0.,0.])
    axis=bind[upper][:3,:3].T@expected;axis-=a*(axis@a);axis/=np.linalg.norm(axis)
    rest=bind[upper][:3,:3].T@bind[lower][:3,:3]
    straight=align(rest@b,a)@rest
    h=world[upper][:3,3];u=knee-h;u/=np.linalg.norm(u);v=target-knee;v/=np.linalg.norm(v)
    normal=np.cross(u,v)
    if np.linalg.norm(normal)<1e-6:normal=world[upper][:3,:3]@axis
    normal-=u*(normal@u);normal/=np.linalg.norm(normal)
    native=np.column_stack([a,axis,np.cross(a,axis)])
    desired=np.column_stack([u,normal,np.cross(u,normal)])
    upper_r=desired@native.T
    bend=np.arccos(np.clip(u@v,-1,1))
    local_lower=Rotation.from_rotvec(axis*bend).as_matrix()@straight
    return upper_r,upper_r@local_lower

def hinge_pose(pose,rig,fk):
    pose={n:list(v)for n,v in pose.items()};world=fk(pose)
    for side in ['L','R']:
        pref='Bip01 '+side+' '
        for names in [('UpperArm','Forearm','Hand'),('Thigh','Calf','Foot')]:
            upper,lower,end=[pref+n for n in names]
            rh,rk=hinge_rotations(world,rig,pose,upper,lower,end,world[lower][:3,3],world[end][:3,3])
            for n,r,pr in [(upper,rh,world[rig[upper]['parent']][:3,:3]),(lower,rk,rh),(end,world[end][:3,:3],rk)]:
                pose[n][0]=Rotation.from_matrix(pr.T@r).as_quat()[[3,0,1,2]]
    return pose

def fit_pose_targets(pose,rig,fk,targets,poles=None,reach_softening=None,anatomical=False):
    """Fixed-length hand/ankle targets, retaining the current bend plane."""
    pose={n:list(v)for n,v in pose.items()};world=fk(pose);limited=0
    for end,target in targets.items():
        pref=end.rsplit(' ',1)[0]+' ';arm=end.endswith('Hand')
        upper,lower=pref+('UpperArm'if arm else'Thigh'),pref+('Forearm'if arm else'Calf')
        h,k,f=[world[n][:3,3]for n in [upper,lower,end]]
        target=np.array(target,dtype=float)
        zone=(reach_softening or {}).get('arms'if arm else'legs',0)
        if zone:
            delta=target-h;distance=np.linalg.norm(delta);maximum=np.linalg.norm(k-h)+np.linalg.norm(f-k)-.02
            if distance>maximum-zone:
                distance_soft=maximum-zone*np.exp(-(distance-(maximum-zone))/zone)
                target=h+delta*(distance_soft/distance)
        bias=np.array(poles[end])-k if poles and end in poles else None
        knee,target,clamp=solve_leg_target(h,k,f,target,.02,bias);limited+=int(clamp)
        if anatomical:rh,rk=hinge_rotations(world,rig,pose,upper,lower,end,knee,target)
        else:rh=align(k-h,knee-h)@world[upper][:3,:3];rk=align(f-k,target-knee)@world[lower][:3,:3]
        for n,r,pr in [(upper,rh,world[rig[upper]['parent']][:3,:3]),(lower,rk,rh),(end,world[end][:3,:3],rk)]:
            pose[n][0]=Rotation.from_matrix(pr.T@r).as_quat()[[3,0,1,2]]
    return pose,limited

def twist_pose(pose,rig,fk,degrees):
    """Femur axial rotation with fixed hip/knee/ankle positions."""
    pose={n:list(v)for n,v in pose.items()};w=fk(pose)
    for side,angle in degrees.items():
        thigh,calf='Bip01 '+side+' Thigh','Bip01 '+side+' Calf'
        axis=w[calf][:3,3]-w[thigh][:3,3];axis/=np.linalg.norm(axis)
        r=Rotation.from_rotvec(axis*np.deg2rad(angle)).as_matrix()@w[thigh][:3,:3]
        for n,rr,pr in [(thigh,r,w[rig[thigh]['parent']][:3,:3]),(calf,w[calf][:3,:3],r)]:
            pose[n][0]=Rotation.from_matrix(pr.T@rr).as_quat()[[3,0,1,2]]
    return pose


def fit_trajectory(sequence,times,rig,recipe,mirror=False):
    """Fit authored seat-frame pelvis/ankles after retargeting/mirroring.

    Reuse the fixed-length leg solver. Diffusion still owns torso/arms;
    explicit furniture contacts cannot depend on approximate joint constraints.
    """
    from scipy.interpolate import PchipInterpolator
    bind={n:np.array(b['world'])for n,b in rig.items()}
    def fk(pose):
        result={}
        def bone(n):
            if n not in result:
                par=rig[n]['parent']
                if n in pose:
                    q,p=pose[n];m=np.eye(4);m[:3,:3]=Rotation.from_quat(np.array(q)[[1,2,3,0]]).as_matrix();m[:3,3]=p
                else:m=np.linalg.inv(bind[par])@bind[n] if par else bind[n]
                result[n]=bone(par)@m if par else m
            return result[n]
        for n in rig:bone(n)
        return result
    stamps=np.array(recipe['frames'])/recipe['fps']
    curves={n:PchipInterpolator(stamps,recipe[n],axis=0)for n in ['hips','left','right']}
    limited=0;limits=[];output=[]
    for stamp,original in zip(times,sequence):
        pose=dict(original);w=fk(pose);hip=curves['hips'](stamp);hip[0]*=-1 if mirror else 1
        par=rig['Bip01 Pelvis']['parent'];p=(np.linalg.inv(w[par])@np.r_[hip,1])[:3]
        pose['Bip01 Pelvis']=(pose['Bip01 Pelvis'][0],p);w=fk(pose)
        for side in ['L','R']:
            which=('right'if side=='L'else'left')if mirror else('left'if side=='L'else'right')
            target=curves[which](stamp);target[0]*=-1 if mirror else 1
            hname,kname,fname=['Bip01 '+side+' '+n for n in ['Thigh','Calf','Foot']]
            h,k,f=[w[n][:3,3]for n in [hname,kname,fname]]
            pole=np.array(recipe['kneePole'])*50-(k-h)
            requested=target.copy()
            knee,target,clamp=solve_leg_target(h,k,f,target,recipe['reachMargin'],pole)
            limited+=int(clamp)
            if clamp:limits.append(dict(time=float(stamp),side=side,error=float(np.linalg.norm(requested-target))))
            rh=align(k-h,knee-h)@w[hname][:3,:3]
            rk=align(f-k,target-knee)@w[kname][:3,:3]
            # Native flat foot orientation; ankle height carries the swing.
            rf=bind[fname][:3,:3]
            for n,r,pr in [(hname,rh,w[rig[hname]['parent']][:3,:3]),(kname,rk,rh),(fname,rf,rk)]:
                q=Rotation.from_matrix(pr.T@r).as_quat()[[3,0,1,2]]
                pose[n]=(q,pose[n][1])
        output.append(pose)
    return output,dict(reach_limited_samples=limited,samples=len(times),mirror=mirror,limits=limits)

def bake(raw,body,recipe,fps=30):
    parsed=read_kf(raw);nt=tracks(parsed);keys=animation_keys(parsed);rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()}
    times=np.array([t for t,v,e in nt['Bip01 Pelvis'][0][1]])
    rows={n:[list(ch[1])for ch in channels]for n,channels in nt.items()}
    anchors={};clamps=0
    for side in ['L','R']:
        spec=recipe['left'if side=='L'else'right'];stamp=spec['anchorFrame']/fps;w=world_pose(nt,stamp,rig,bind);foot='Bip01 '+side+' Foot';toe='Bip01 '+side+' Toe0'
        r=w[foot][:3,:3];direction=r@(np.linalg.inv(bind[foot])@bind[toe])[:3,3];flat=direction.copy();flat[2]=0;r=align(direction,flat)@r
        p=w[foot][:3,3].copy();offsets=[]
        for mesh in body['meshes']:
            if mesh['name']!='Tri '+('Left'if side=='L'else'Right')+' Foot':continue
            vertices=np.array(mesh['vertices'])
            # Robert's named leg parts contain both actual legs.
            vertices=vertices[(vertices[:,0]<0)if side=='L'else(vertices[:,0]>=0)]
            v=np.column_stack([vertices,np.ones(len(vertices))]);local=(v@np.linalg.inv(bind[foot]).T)[:,:3];offsets.extend((local@r.T)[:,2].tolist())
        if offsets:p[2]=-min(offsets)
        anchors[side]=(p,r)
    for side in ['L','R']:
        spec=recipe['left'if side=='L'else'right'];start,end=np.array(spec['blendFrames'])/fps
        hip,knee,foot=['Bip01 '+side+' '+n for n in ['Thigh','Calf','Foot']];curves={n:[]for n in [hip,knee,foot]}
        for stamp in times:
            w=world_pose(nt,stamp,rig,bind);h,k,f=[w[n][:3,3]for n in [hip,knee,foot]];target=f.copy();foot_r=w[foot][:3,:3]
            amount=np.clip((stamp-start)/(end-start),0,1);amount=amount*amount*(3-2*amount)
            if amount>0:
                target=(1-amount)*target+amount*anchors[side][0]
                delta=Rotation.from_matrix(anchors[side][1]@foot_r.T).as_rotvec()*amount;foot_r=Rotation.from_rotvec(delta).as_matrix()@foot_r
            if 'liftFrames'in spec:
                a,b=np.array(spec['liftFrames'])/fps;p=(stamp-a)/(b-a)
                if 0<p<1:
                    bump=np.sin(np.pi*p)**2
                    target[2]+=spec['liftUnits']*bump
            solved,target,limited=solve_leg_target(h,k,f,target,.02);clamps+=int(limited)
            rh=align(k-h,solved-h)@w[hip][:3,:3];rk=align(f-k,target-solved)@w[knee][:3,:3]
            for n,r,parent_r in [(hip,rh,w[rig[hip]['parent']][:3,:3]),(knee,rk,rh),(foot,foot_r,rk)]:
                q=Rotation.from_matrix(parent_r.T@r).as_quat()[[3,0,1,2]]
                if curves[n]and np.dot(curves[n][-1][1],q)<0:q=-q
                curves[n].append((float(stamp),tuple(q),()))
        for n in curves:rows[n][0]=curves[n]
    result=encode_sequence(rows,sorted((t,k)for k,t in keys.items()))
    return result,dict(recipe=recipe,reach_limited_samples=clamps,anchors={side:p.tolist()for side,(p,r)in anchors.items()},scope='Offline fixed-length leg IK and planted feet; no runtime movement or dependency edits')
