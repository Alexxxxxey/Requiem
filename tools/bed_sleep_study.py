"""Fit supplied sleep sources to the existing mattress-space bed owner."""
import argparse,json,math,copy,hashlib,re
from bisect import bisect_left
from pathlib import Path
from functools import lru_cache
import numpy as np
from scipy.spatial.transform import Rotation
from build_bed_animation import encode_sequence,cycle_periods
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose

ROOT=Path(__file__).resolve().parents[1]

def rig_reference(vanilla,normal):
    """Native bind for retargeting; weighted Robert proxy for beast floor fit.

    The proxy is authoring data only, never an installed body or visual proof.
    """
    ch=tracks(read_kf(vanilla));idle=animation_keys(read_kf(vanilla))['idle: start']
    bind={n:np.array(b['world'])for n,b in normal['bones'].items()}
    w=world_pose(ch,idle,normal['bones'],bind);body=copy.deepcopy(normal)
    for n in body['bones']:body['bones'][n]['world']=w[n].tolist()
    for row in body['meshes']:
        v=np.column_stack([row['vertices'],np.ones(len(row['vertices']))]);posed=np.zeros((len(v),3))
        for n,weights in row['weights'].items():
            e=np.array(weights);ids=e[:,0].astype(int);posed[ids]+=(v[ids]@(w[n]@np.linalg.inv(bind[n])).T)[:,:3]*e[:,1,None]
        row['vertices']=posed.tolist()
    return body

def prepare(profile,meshes,support_names=None):
    from build_kimodo_run_animation import build
    normal=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    pending=[];retargeted={};rest_bases={}
    for rig in ['xbase_anim','xbase_animkna']:
        vanilla=(meshes/(rig+'.kf')).read_bytes();body=normal if rig=='xbase_anim'else rig_reference(vanilla,normal)
        refs=ROOT/profile['rigReferenceDirectory'];refs.mkdir(exist_ok=True)
        (refs/(rig+'.json')).write_text(json.dumps({'bones':body['bones'],'scope':'Native bind only; beast appearance is not certified by the Robert floor proxy'})+'\n')
        for original_source in profile['sources']:
          for support in profile['supportProfiles']:
            if support_names and support['name'] not in support_names:continue
            source=copy.deepcopy(original_source);source['suffix']+=support['suffix'];source['supportProfile']=support['name']
            active=dict(profile,**{k:v for k,v in support.items()if k not in ['name','suffix','referenceModels']},supportProfile=support['name'])
            rest_fit=source.get('restFit',{})
            if support['name'] in rest_fit.get('supportProfiles',[]):
                active['headTargetXY']=rest_fit['headTargetXY']
                active['restSupport']=dict(active['restSupport'],**rest_fit['restSupport'])
            p=ROOT/source['directory'];motion=np.load(p/'motion.npz');skeleton=json.loads((p/'skeleton.json').read_text())
            art=json.loads((ROOT/'tools/animation_assets/mixamo_fast_run_trial.json').read_text());art.update(motionKind='furniture',animationGroup='requiemstudy'+source['name'],firstFrame=0,lastFrame=len(motion['posed_joints'])-1,targetRig=rig,status=profile['status'])
            art['kneePoleOutwardUnits']=source.get('kneePoleOutwardUnits',0)
            art['legLaneOffsetUnits']=source.get('legLaneOffsetUnits',0)
            art['legLaneHorizontalOnly']=source.get('legLaneHorizontalOnly',True)
            art['legLaneSides']=source.get('legLaneSides',['L','R'])
            art['thighTwistDegrees']=source.get('thighTwistDegrees',{})
            key=(rig,source['name'])
            if key not in retargeted:
                raw,retarget=build(motion,skeleton,body,vanilla,art=art);fitted,receipt=normalize(raw,body,profile['mattressClearance']);retargeted[key]=(fitted,receipt,retarget)
            fitted,receipt,retarget=copy.deepcopy(retargeted[key])
            fitted,support_receipt=support_sleep(fitted,body,dict(active,loopLegLaneOffsetUnits=source.get('loopLegLaneOffsetUnits',0),restFootExtensionUnits=source.get('restFootExtensionUnits',0),restHandsOnTorso=source.get('restHandsOnTorso',False),restHipLaneUnits=source.get('restHipLaneUnits',0),freezeRestArmContacts=source.get('freezeRestArmContacts',False)),rig=='xbase_anim');receipt['support']=support_receipt
            baseline=fitted;rest_bases[(rig,support['name'],source['name'])]=baseline
            refinement=source.get('restRefinement',{})
            if support['name'] in refinement.get('supportProfiles',[]):
                fitted,receipt['rest_refinement']=refine_sleep_rest(fitted,body,active,refinement,rig=='xbase_anim')
            if support['name']in profile.get('entryRestReference',{}).get('supportProfiles',[]):
                rest_bases[(rig,support['name'],source['name'])]=fitted
            out=p/rig/support['name'];out.mkdir(parents=True,exist_ok=True)
            pending.append((source,body,vanilla,rig,fitted,baseline,out,active))
            (out/'sleep.kf').write_bytes(fitted);receipt.update(retarget=retarget,body_scope='Original Robert'if rig=='xbase_anim'else'Native beast bind / Robert floor proxy; native beast appearance pending')
            (out/'normalization.json').write_text(json.dumps(receipt,indent=2)+'\n');print(rig,source['name'],receipt['vertical_shift'],flush=True)
    # All rest goals exist before entry fitting reads the common supine waypoint.
    for source,body,vanilla,rig,fitted,baseline,out,active in pending:
        reference=rest_bases[(rig,active['supportProfile'],'laying_sleeping')]
        transition,receipt=prepare_transition(source,body,vanilla,rig,baseline,active,reference)
        refinement=source.get('restRefinement',{})
        if active['supportProfile'] in refinement.get('supportProfiles',[]):
            transition=settle_sleep_rest(transition,fitted,body,active,refinement,rig=='xbase_anim')
            receipt['rest_refinement_settle_seconds']=refinement['entrySettleSeconds']
        (out/'entry.kf').write_bytes(transition);(out/'entry.json').write_text(json.dumps(receipt,indent=2)+'\n')
        if active['supportProfile']=='flat':
            for name in ['sleep.kf','normalization.json','entry.kf','entry.json']:(out.parent/name).write_bytes((out/name).read_bytes())
        print(rig,source['name'],active['supportProfile'],'supported entry',flush=True)

def skin(world,body,bind):
    result=[]
    for row in body['meshes']:
        v=np.column_stack([row['vertices'],np.ones(len(row['vertices']))]);posed=np.zeros((len(v),3))
        for n,weights in row['weights'].items():
            e=np.array(weights);ids=e[:,0].astype(int)
            posed[ids]+=(v[ids]@(world[n]@np.linalg.inv(bind[n])).T)[:,:3]*e[:,1,None]
        result.append(posed)
    return np.concatenate(result)

def normalize(raw,body,clearance=.6):
    parsed=read_kf(raw);ch=tracks(parsed);keys=animation_keys(parsed);duration=max(keys.values())
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};w=world_pose(ch,0,rig,bind)
    long=w['Bip01 Head'][:3,3]-(w['Bip01 L Foot'][:3,3]+w['Bip01 R Foot'][:3,3])/2
    yaw=math.pi-math.atan2(long[1],long[0]);rotate=Rotation.from_euler('z',yaw).as_matrix()
    root=w['Bip01'][:3,:3];pivot=w['Bip01 Pelvis'][:3,3].copy();pivot[2]=0
    samples=np.linspace(0,duration,math.ceil(duration*30)+1);poses=[];lowest=1e9
    for stamp in samples:
        pose={n:[boundary_value(chs[c],stamp,None)for c in (0,1)]for n,chs in ch.items()}
        q=Rotation.from_quat(np.array(pose['Bip01 Pelvis'][0])[[1,2,3,0]]).as_matrix()
        pose['Bip01 Pelvis'][0]=Rotation.from_matrix(root.T@rotate@root@q).as_quat()[[3,0,1,2]]
        pose['Bip01 Pelvis'][1]=root.T@(rotate@(root@np.array(pose['Bip01 Pelvis'][1])-pivot))
        pose['Bip01'][1]=np.zeros(3)
        sampled={n:[(1,[(0,v,())])if v is not None else(1,[])for v in values]+[(1,[])]for n,values in pose.items()}
        lowest=min(lowest,float(skin(world_pose(sampled,0,rig,bind),body,bind)[:,2].min()));poses.append(pose)
    shift=clearance-lowest;rows={n:[[],[],[]]for n in ch}
    for i,(stamp,pose)in enumerate(zip(samples,poses)):
        pose['Bip01 Pelvis'][1]=np.array(pose['Bip01 Pelvis'][1])+root.T@np.array([0,0,shift])
        # Source endpoints describe the same breathing phase. Close the tiny
        # retarget rounding residue over the last quarter second.
        blend=np.clip((stamp-duration+.25)/.25,0,1);blend=blend*blend*(3-2*blend)
        for n,values in pose.items():
            for c,v in enumerate(values):
                if v is None:continue
                v=np.array(v)
                if i and blend>0:
                    first=np.array(rows[n][c][0][1]);v=-v if c==0 and first@v<0 else v
                    v=(1-blend)*v+blend*first
                    if c==0:v/=np.linalg.norm(v)
                rows[n][c].append((float(stamp),tuple(v),()))
    group='requiemsleepstudy';text=[(0,group+': start'),(0,group+': loop start'),(duration,group+': loop stop'),(duration,group+': stop')]
    return encode_sequence(rows,text),dict(duration=duration,yaw_degrees=math.degrees(yaw),vertical_shift=shift,minimum_visible_body_clearance=clearance,scope='Original Robert visible body above a flat mattress; head/outfits/native acceptance separate')

def sample_pose(ch,t):
    return {n:[boundary_value(cs[c],t,None)for c in (0,1)]for n,cs in ch.items()}

def ease(v):
    v=np.clip(v,0,1);return v*v*v*(v*(v*6-15)+10)

def mix(a,b,w,quaternion=False):
    a,b=np.array(a),np.array(b)
    if quaternion and a@b<0:b=-b
    v=(1-w)*a+w*b
    return v/np.linalg.norm(v)if quaternion else v

def mix_pose(a,b,w):
    return {n:[mix(v,b[n][c],w,c==0)if v is not None and n in b and b[n][c]is not None else v for c,v in enumerate(vs)]for n,vs in a.items()}

def encode_pose_clip(poses,duration):
    rows={n:[[],[],[]]for n in poses[0][1]}
    for stamp,p in poses:
        for n,vs in p.items():
            for c,v in enumerate(vs):
                if v is not None:rows[n][c].append((float(stamp),tuple(v),()))
    return encode_sequence(rows,[(0,'requiemsleepstudy: start'),(0,'requiemsleepstudy: loop start'),(duration,'requiemsleepstudy: loop stop'),(duration,'requiemsleepstudy: stop')])

def attach_head(body,reference,sex='f'):
    """Offline only: ordinary Robert plus a separately attached vanilla NPC head."""
    b=copy.deepcopy(body);head=next(h for h in reference['heads']if h['sex']==sex);bind_head=np.array(b['bones']['Bip01 Head']['world']);attachment=np.array(reference['attachments']['xbase_anim']['local']);matrix=bind_head@attachment;vertices=[];faces=[]
    for part in head['parts']:
        faces.extend((np.array(part['faces'])+len(vertices)).tolist());points=np.c_[part['vertices'],np.ones(len(part['vertices']))];vertices.extend((points@matrix.T)[:,:3].tolist())
    b['meshes'].append(dict(name='Vanilla NPC head support reference',vertices=vertices,faces=faces,weights={'Bip01 Head':[[i,1]for i in range(len(vertices))]}))
    return b

@lru_cache(maxsize=4)
def pillow_surface(path):
    data=json.loads((ROOT/path).read_text());return np.array(data['upperPlanes']),np.array(data['bounds'])

def support_gap(vertices,cfg):
    """Continuous mattress/pillow surface field in the common actor frame."""
    pillow=cfg.get('pillow')
    height=np.zeros(len(vertices))
    if pillow:
      if pillow.get('meshSurface'):
        planes,(lo,hi)=pillow_surface(pillow['meshSurface'])
        inside=((vertices[:,:2]>=lo)&(vertices[:,:2]<=hi)).all(axis=1)
        points=vertices[inside,:2]
        top=(-(points@planes[:,:2].T+planes[:,3])/planes[:,2]).min(axis=1)
        height[inside]=np.maximum(0,top)
      else:
        lo,hi=np.array(pillow['bounds']);toplo,tophi=np.array(pillow['topBounds'])
        ramp=np.minimum((vertices[:,:2]-lo)/(toplo-lo),(hi-vertices[:,:2])/(hi-tophi))
        height=pillow['height']*np.clip(ramp.min(axis=1),0,1)
    return float(np.min(vertices[:,2]-height))


def support_sleep(raw,body,cfg,human):
    from bake_furniture_contacts import rig_fk,hinge_pose,fit_pose_targets
    from scipy.optimize import least_squares
    from build_kimodo_run_animation import align
    rig=body['bones'];bind={n:np.array(v['world'])for n,v in rig.items()};fk=rig_fk(rig);root=bind['Bip01'][:3,:3]
    ch=tracks(read_kf(raw));duration=max(animation_keys(read_kf(raw)).values());times=np.linspace(0,duration,round(duration*cfg['sampleFps'])+1)
    poses=[hinge_pose(sample_pose(ch,t),rig,fk)for t in times];root=fk(poses[0])['Bip01'][:3,:3];art=cfg['restSupport']
    geometry=list(body['meshes']);heads=[]
    if human:
        male=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text());geometry+=male['meshes']
        reference=json.loads((ROOT/cfg['headReference']).read_text())
        heads=[contact_surface([attach_head(body,reference,sex)['meshes'][-1]],bind)for sex in ['f','m']]
    skins={key:ContactSkin([m for m in geometry if key in m['name']],bind)for key in ['Groin','Chest']}
    upper_back=[]
    for m in geometry:
        if human and cfg.get('restHandsOnTorso')and 'Chest'in m['name']:
            v=np.array(m['vertices']);upper_back.append(skin_patch(m,(v[:,2]>=np.quantile(v[:,2],art['upperBackFraction']))&(v[:,1]<0)))
    if upper_back:skins['Chest']=ContactSkin(upper_back,bind)
    torso_skin=ContactSkin([m for m in geometry if any(k in m['name']for k in ['Chest','Groin'])],bind)
    all_body=ContactSkin(geometry,bind)
    hands={side:ContactSkin([m for m in geometry if label in m['name'].lower()and 'hand'in m['name'].lower()],bind)for side,label in [('L','left'),('R','right')]}
    feet={side:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in geometry if any(k in m['name']for k in ['Ankle','Foot'])],bind)for side,negative in [('L',True),('R',False)]}
    legs={side:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in geometry if any(k in m['name']for k in ['Upper Leg','Knee','Ankle','Foot'])],bind)for side,negative in [('L',True),('R',False)]}
    arms={side:contact_surface([m for m in geometry if label in m['name'].lower()and any(k in m['name']for k in ['Upper Arm','Forearm','Wrist'])],bind)for side,label in [('L','left'),('R','right')]}
    def adjust(p,values):
        p=copy.deepcopy(p);prior=fk(p);p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+root.T@np.array([0,0,values[0]])
        for name,angle in zip(['Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head'],values[1:]):
            w=fk(p);rotation=Rotation.from_euler('y',angle,degrees=True).as_matrix()@w[name][:3,:3]
            p[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
        w=fk(p);xy=np.array(cfg['headTargetXY'])-w['Bip01 Head'][:2,3]
        p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+root.T@np.r_[xy,0]
        # Native thighs are parented to Spine. A lumbar adjustment must not
        # rotate the resting legs or pull their hip anchors across one another.
        w=fk(p);delta=w['Bip01 Pelvis'][:3,3]-prior['Bip01 Pelvis'][:3,3]
        for side in ['L','R']:
            name='Bip01 '+side+' Thigh';desired=prior[name].copy();lateral=prior['Bip01 L Thigh'][:3,3]-prior['Bip01 R Thigh'][:3,3];lateral/=np.linalg.norm(lateral);desired[:3,3]+=delta+lateral*(1 if side=='L'else -1)*cfg.get('restHipLaneUnits',0)
            local=np.linalg.inv(w[rig[name]['parent']])@desired;p[name]=[Rotation.from_matrix(local[:3,:3]).as_quat()[[3,0,1,2]],local[:3,3]]
        return p
    def objective(values):
        w=fk(adjust(poses[0],values));gaps=[support_gap(sk(w),cfg)for sk in skins.values()]
        if heads:gaps.append(min(support_gap(sk(w),cfg)for sk in heads))
        return np.r_[(np.array(gaps)-cfg['mattressClearance'])*art['contactWeight'],min(0,support_gap(torso_skin(w),cfg)-cfg['bodyFloorMargin'])*art['bodyPenetrationWeight'],np.array(values[1:])*art['angleRegularization'],sum(values[1:])*art['headFacingRegularization']]
    values=least_squares(objective,art['fitStart'],bounds=(art['fitLower'],art['fitUpper']),max_nfev=art['fitEvaluations']).x
    result=[];gaps=[];floors=[];bearing=[];rest_poles={};rest_arms=None
    # Seed one fixed rest bend plane. Per-frame pole switching can flip an
    # elbow during a breathing loop even though every keyed pose clears cloth.
    for index,(t,p)in enumerate([(times[0],poses[0]),*zip(times,poses)]):
        p=adjust(p,values);w=fk(p);targets={};poles={}
        if cfg.get('restHandsOnTorso'):
            for side in ['L','R']:
                name='Bip01 '+side+' Hand';v=hands[side](w);normal=np.linalg.svd(v-v.mean(0))[2][-1];normal*=1 if normal[2]>0 else -1
                rotation=align(normal,np.array([0.,0.,1.]))@w[name][:3,:3]
                p[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
            w=fk(p)
        lateral=w['Bip01 L Thigh'][:3,3]-w['Bip01 R Thigh'][:3,3];lateral/=np.linalg.norm(lateral)
        for side,sign in [('L',1),('R',-1)]:
            n='Bip01 '+side+' Foot';targets[n]=w[n][:3,3]+lateral*sign*cfg['loopLegLaneOffsetUnits']+np.array([cfg.get('restFootExtensionUnits',0),0,0]);poles[n]=w['Bip01 '+side+' Calf'][:3,3]+lateral*sign*cfg['loopLegLaneOffsetUnits']
            n='Bip01 '+side+' Hand';targets[n]=w[n][:3,3]+np.array(art.get('handOffsets',{}).get(side,[0,0,0]));poles[n]=w['Bip01 '+side+' UpperArm'][:3,3]+rest_poles[side]if rest_poles else w['Bip01 '+side+' Forearm'][:3,3]+np.array(art.get('elbowOffsets',{}).get(side,[0,0,0]))
        if cfg.get('restHandsOnTorso'):
            torso=torso_skin(w)
            for side in ['L','R']:
                n='Bip01 '+side+' Hand';verts=hands[side](w);center=(verts.min(0)+verts.max(0))/2;near=np.linalg.norm(torso[:,:2]-center[:2],axis=1)<art['handSupportRadius']
                if near.any():targets[n][2]+=np.percentile(torso[near,2],art['handSupportPercentile'])+art['palmClearance']-verts[:,2].min()
        for _ in range(art['iterations']):
            w=fk(p)
            for side in ['L','R']:
                n='Bip01 '+side+' Foot';targets[n][2]+=cfg['mattressClearance']-support_gap(feet[side](w),cfg)
                leg_gap=support_gap(legs[side](w),cfg)
                if leg_gap<cfg['mattressClearance']:poles[n][2]+=(cfg['mattressClearance']-leg_gap)*art['contactCorrectionWeight']
                n='Bip01 '+side+' Hand';correction=art['palmClearance']-support_gap(hands[side](w),cfg)
                targets[n][2]+=correction if art.get('plantHands') else max(0,correction)
                if not rest_poles and support_gap(arms[side](w),cfg)<cfg['bodyFloorMargin']:
                    shoulder=w['Bip01 '+side+' UpperArm'][:3,3];desired=shoulder+np.array([art['elbowFootwardUnits'],art['elbowLateralUnits']*(1 if side=='L'else -1),0]);desired[2]=max(art['minimumElbowZ'],desired[2])
                    poles[n]=mix(poles[n],desired,art['contactCorrectionWeight'])
            p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True)
        for _ in range(0 if rest_poles else art['armCorrectionSteps']):
            w=fk(p);changed=False
            for side in ['L','R']:
                n='Bip01 '+side+' Hand';gap=support_gap(arms[side](w),cfg)
                if gap<cfg['bodyFloorMargin']:
                    poles[n][2]+=cfg['mattressClearance']-gap;changed=True
            if not changed:break
            p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True)
        for side in ['L','R']:
            for _ in range(art['clavicleIterations']):
                w=fk(p);gap=support_gap(arms[side](w),cfg)
                if gap>=cfg['bodyFloorMargin']:break
                clavicle,upper,hand=['Bip01 '+side+' '+n for n in ['Clavicle','UpperArm','Hand']]
                direction=w[upper][:3,3]-w[clavicle][:3,3];axis=np.cross(direction,[0.,0.,1.]);lever=np.linalg.norm(axis)
                if lever<1e-6:break
                angle=min(np.deg2rad(cfg['bedSupport']['maximumClavicleLiftDegrees']),(cfg['mattressClearance']-gap)/lever)
                rotation=Rotation.from_rotvec(axis/lever*angle).as_matrix()@w[clavicle][:3,:3]
                p[clavicle][0]=Rotation.from_matrix(w[rig[clavicle]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
                p[upper][0]=Rotation.from_matrix(rotation.T@w[upper][:3,:3]).as_quat()[[3,0,1,2]]
                p,_=fit_pose_targets(p,rig,fk,{hand:w[hand][:3,3]},{hand:w['Bip01 '+side+' Forearm'][:3,3]}, {},True)
        w=fk(p)
        if index==0:
            rest_poles={side:w['Bip01 '+side+' Forearm'][:3,3]-w['Bip01 '+side+' UpperArm'][:3,3]for side in ['L','R']}
            continue
        if cfg.get('freezeRestArmContacts'):
            if rest_arms is None:rest_arms=(copy.deepcopy(p),{side:w['Bip01 '+side+' Clavicle'].copy()for side in ['L','R']})
            else:
                reference,clavicles=rest_arms
                for side in ['L','R']:
                    name='Bip01 '+side+' Clavicle';local=np.linalg.inv(w[rig[name]['parent']])@clavicles[side];p[name]=[Rotation.from_matrix(local[:3,:3]).as_quat()[[3,0,1,2]],local[:3,3]]
                for name in p:
                    if any(k in name for k in ['UpperArm','Forearm','Hand','Finger']):p[name]=copy.deepcopy(reference[name])
                w=fk(p)
        if heads:gaps.append(min(support_gap(sk(w),cfg)for sk in heads))
        floors.append(support_gap(all_body(w),cfg));bearing.append({k:support_gap(sk(w),cfg)for k,sk in skins.items()});result.append((float(t),p))
    return encode_pose_clip(result,duration),dict(support_profile=cfg.get('supportProfile','flat'),support_fit=values.tolist(),head_clearance=[min(gaps),max(gaps)]if gaps else None,body_floor=min(floors),bearing_start=bearing[0],scope='Original Robert hip/chest/lower-leg bearing with measured pillow; native art acceptance pending')


def rest_contact_geometry(body,human):
    bind={n:np.array(b['world'])for n,b in body['bones'].items()};geometry=list(body['meshes'])
    if human:geometry+=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())['meshes']
    meshes=[m for m in geometry if any(s in m['name']for s in ['Chest','Groin'])]
    torso=ContactSkin(meshes,bind);faces=np.concatenate([np.array(m['faces'])+sum(len(n['vertices'])for n in meshes[:i])for i,m in enumerate(meshes)])
    hands={s:ContactSkin([m for m in geometry if label in m['name'].lower()and 'hand'in m['name'].lower()],bind)for s,label in [('L','left'),('R','right')]}
    return geometry,torso,faces,hands


def torso_surface_height(points,vertices,faces):
    """Actual torso triangles under each palm sample; omit unrelated peaks."""
    tri=vertices[faces];lo=points.min(axis=0);hi=points.max(axis=0)
    nearby=((tri[:,:,:2].max(axis=1)>=lo)&(tri[:,:,:2].min(axis=1)<=hi)).all(axis=1);tri=tri[nearby]
    if not len(tri):return np.full(len(points),-np.inf)
    a=tri[:,0];b=tri[:,1]-a;c=tri[:,2]-a
    det=b[:,0]*c[:,1]-b[:,1]*c[:,0];valid=abs(det)>1e-8;det=np.where(valid,det,1)
    dx=points[:,None,0]-a[None,:,0];dy=points[:,None,1]-a[None,:,1]
    u=(dx*c[None,:,1]-dy*c[None,:,0])/det;v=(b[None,:,0]*dy-b[None,:,1]*dx)/det
    inside=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)&valid
    return np.where(inside,a[None,:,2]+u*b[None,:,2]+v*c[None,:,2],-np.inf).max(axis=1)


def refine_sleep_rest(raw,body,cfg,art,human):
    """Relax an already supported rest, retaining its hip/back/pillow bearing."""
    from bake_furniture_contacts import rig_fk,fit_pose_targets
    rig=body['bones'];fk=rig_fk(rig);bind={n:np.array(b['world'])for n,b in rig.items()}
    ch=tracks(read_kf(raw));source_duration=max(animation_keys(read_kf(raw)).values())
    first=sample_pose(ch,0);first_world=fk(first);duration=art['loopSeconds']
    geometry,torso,torso_faces,hands=rest_contact_geometry(body,human)
    feet={s:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in geometry if any(k in m['name']for k in ['Ankle','Foot'])],bind)for s,negative in [('L',True),('R',False)]}
    frame=first_world['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T
    elbow_refs={s:frame.T@(first_world['Bip01 '+s+' Forearm'][:3,3]-first_world['Bip01 '+s+' UpperArm'][:3,3])for s in ['L','R']}
    knee_normals={}
    ankle_rotations={}
    for side in ['L','R']:
        h,k,f=[first_world['Bip01 '+side+' '+n][:3,3]for n in ['Thigh','Calf','Foot']]
        normal=np.cross(k-h,f-k);normal/=np.linalg.norm(normal)
        knee_normals[side]=first_world['Bip01 Pelvis'][:3,:3].T@normal
        calf,foot=['Bip01 '+side+' '+n for n in ['Calf','Foot']]
        # A relaxed ankle bends around its anatomical hinge. Retaining the
        # imported world foot orientation after narrowing the legs adds axial
        # twist and sideways ankle bend, most visible on Robert's ankle seam.
        axis=bind[calf][:3,:3].T@np.array([-1.,0,0])
        ankle_rotations[side]=Rotation.from_rotvec(axis*np.deg2rad(art['anklePlantarFlexDegrees'])).as_matrix()@bind[calf][:3,:3].T@bind[foot][:3,:3]
    result=[];widths=[];knees=[]
    for t in np.linspace(0,duration,round(duration*cfg['sampleFps'])+1):
        p=mix_pose(first,sample_pose(ch,float(t/duration*source_duration)),art['breathingAmplitude']);w=fk(p)
        lateral=w['Bip01 L Thigh'][:3,3]-w['Bip01 R Thigh'][:3,3];lateral[2]=0;lateral/=np.linalg.norm(lateral)
        frame=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T
        targets={};poles={};orientations={};lengths={}
        for side,sign in [('L',1),('R',-1)]:
            foot='Bip01 '+side+' Foot';hip,knee=[w['Bip01 '+side+' '+n][:3,3]for n in ['Thigh','Calf']]
            lengths[side]=(np.linalg.norm(knee-hip),np.linalg.norm(w[foot][:3,3]-knee))
            targets[foot]=w[foot][:3,3]-lateral*sign*art['footNarrowingUnits'];poles[foot]=knee.copy()
            hand='Bip01 '+side+' Hand';targets[hand]=w[hand][:3,3]+np.r_[art['handOffsets'][side],0]
            poles[hand]=w['Bip01 '+side+' UpperArm'][:3,3]+frame@elbow_refs[side]
            axis=w[hand][:3,3]-w['Bip01 '+side+' Forearm'][:3,3];axis/=np.linalg.norm(axis)
            orientations[hand]=Rotation.from_euler('y',art['handPitchDegrees'][side],degrees=True).as_matrix()@Rotation.from_rotvec(axis*np.deg2rad(art['wristRelaxDegrees'][side])).as_matrix()@w[hand][:3,:3]
        for _ in range(art['contactIterations']):
            prior_targets={n:v.copy()for n,v in targets.items()}
            w=fk(p)
            for side in ['L','R']:orientations['Bip01 '+side+' Foot']=w['Bip01 '+side+' Calf'][:3,:3]@ankle_rotations[side]
            for name,rotation in orientations.items():p[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
            w=fk(p);body_vertices=torso(w)
            for side in ['L','R']:
                name='Bip01 '+side+' Foot';targets[name][2]+=cfg['mattressClearance']-support_gap(feet[side](w),cfg)
                hip=w['Bip01 '+side+' Thigh'][:3,3];a,b=lengths[side];distance2=a*a+b*b+2*a*b*math.cos(np.deg2rad(art['kneeFlexDegrees']))
                # Reach along the bed while narrowing: simply pulling the feet
                # inward would flex the knees far more than the desired soft bend.
                delta=targets[name]-hip;targets[name][0]=hip[0]+math.sqrt(max(0,distance2-delta[1]**2-delta[2]**2))
                # A prior knee point becomes a lateral pole after narrowing
                # nearly straight legs. Preserve its anatomical plane instead
                # of twisting the thigh around its long axis to reach that point.
                axis=targets[name]-hip;axis/=np.linalg.norm(axis)
                normal=w['Bip01 Pelvis'][:3,:3]@knee_normals[side]
                direction=np.cross(axis,normal);direction/=np.linalg.norm(direction)
                poles[name]=hip+direction*art['kneePoleDistanceUnits']
                name='Bip01 '+side+' Hand';v=hands[side](w);query=v[:,:2]+targets[name][:2]-w[name][:2,3];height=torso_surface_height(query,body_vertices,torso_faces);inside=np.isfinite(height)
                if inside.any():targets[name][2]=float(np.max(height[inside]+art['palmClearance']-(v[inside,2]-w[name][2,3])))
            p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True)
            if max(float(np.max(abs(targets[n]-v)))for n,v in prior_targets.items())<art['fitToleranceUnits']:break
        w=fk(p)
        for side in ['L','R']:orientations['Bip01 '+side+' Foot']=w['Bip01 '+side+' Calf'][:3,:3]@ankle_rotations[side]
        for name,rotation in orientations.items():p[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
        # Head is a leaf. Stabilise it locally without moving Neck's clavicle
        # children or lifting the supported upper back to clear the pillow.
        w=fk(p);name='Bip01 Head';point=mix(first_world[name][:3,3],w[name][:3,3],art['headMotionAmplitude'])
        qa,qb=[Rotation.from_matrix(m[:3,:3]).as_quat()[[3,0,1,2]]for m in [first_world[name],w[name]]]
        rotation=Rotation.from_quat(mix(qa,qb,art['headMotionAmplitude'],True)[[1,2,3,0]]).as_matrix()
        p[name]=[Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]],(np.linalg.inv(w[rig[name]['parent']])@np.r_[point,1])[:3]]
        w=fk(p);widths.append(float(np.linalg.norm(w['Bip01 L Foot'][:2,3]-w['Bip01 R Foot'][:2,3])))
        for side in ['L','R']:
            h,k,f=[w['Bip01 '+side+' '+n][:3,3]for n in ['Thigh','Calf','Foot']];knees.append(float(np.degrees(np.arccos(np.clip((k-h)@(f-k)/np.linalg.norm(k-h)/np.linalg.norm(f-k),-1,1)))))
        result.append((float(t),p))
    result[-1]=(duration,copy.deepcopy(result[0][1]))
    return encode_pose_clip(result,duration),dict(source_seconds=source_duration,loop_seconds=duration,foot_separation_units=[min(widths),max(widths)],knee_flex_degrees=[min(knees),max(knees)],scope='Fitted rest refinement; geometric/native acceptance separate')


def settle_sleep_rest(entry,rest,body,cfg,art,human=True):
    """Join only the final ordinary supine entry segment to its new rest goal."""
    from bake_furniture_contacts import rig_fk,fit_pose_targets
    from scipy.ndimage import gaussian_filter1d
    ch=tracks(read_kf(entry));duration=max(animation_keys(read_kf(entry)).values());goal=sample_pose(tracks(read_kf(rest)),0)
    fk=rig_fk(body['bones']);state={};result=[]
    for t in np.linspace(0,duration,round(duration*cfg['sampleFps'])+1):
        p=sample_pose(ch,float(t));weight=ease((t-duration+art['entrySettleSeconds'])/art['entrySettleSeconds'])
        if weight>0:p=blend_anatomical(p,goal,weight,body['bones'],fk,cfg,state)
        result.append((float(t),p))
    return encode_pose_clip(clear_entry_hands(result,body,cfg,art,human),duration)


def finish_supine_entry(poses, goal, window, rig, fk, cfg):
    """Once both heels land, slide them into rest during the same recline."""
    start,stop=window
    kept=[(t,p) for t,p in poses if t<=start+1e-6]
    first=kept[-1][1]
    state={}
    for t,_ in poses[len(kept):]:
        if t>=stop-1e-6:break
        weight=ease((t-start)/(stop-start))
        pose=blend_anatomical(first,goal,weight,rig,fk,cfg,state,heels_supported=True)
        kept.append((t,pose))
    kept.append((stop,goal))
    return kept

def clear_entry_hands(result,body,cfg,art,human):
    """Shared triangle support for a free hand, optionally in torso space."""
    from bake_furniture_contacts import rig_fk,fit_pose_targets
    from scipy.ndimage import gaussian_filter1d
    rig=body['bones'];fk=rig_fk(rig);bind={n:np.array(v['world'])for n,v in rig.items()}
    _,torso,faces,hands=rest_contact_geometry(body,human);sides=art.get('entryHandSupportSides',['L','R']);lifts={s:np.zeros(len(result))for s in sides}
    def support_frame(w):
        if not art.get('torsoFrame'):return np.eye(3)
        frame=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T
        return frame[:,[0,2,1]]
    for i,(t,p)in enumerate(result):
        if t<art['entryHandSupportStartSeconds']:continue
        w=fk(p);frame=support_frame(w);vertices=torso(w)@frame
        for side in sides:
            v=hands[side](w)@frame;height=torso_surface_height(v[:,:2],vertices,faces);inside=np.isfinite(height)
            if inside.any():lifts[side][i]=max(0,float(np.max(height[inside]+art['palmClearance']-v[inside,2])))
    for side,curve in lifts.items():
        look=cfg['supportAnticipationFrames'];future=np.array([max(curve[i:i+look+1])for i in range(len(curve))])
        lifts[side]=np.maximum(curve,gaussian_filter1d(future,cfg['supportSmoothingSigmaFrames'],mode='nearest'))
    for i,(t,p)in enumerate(result):
        weight=ease((t-art['entryHandSupportStartSeconds'])/art['entryHandSupportBlendSeconds'])
        if art.get('entryHandSupportReleaseSeconds')is not None:weight*=1-ease((t-art['entryHandSupportReleaseSeconds'])/art['entryHandSupportReleaseBlendSeconds'])
        if weight<=0 or t==result[-1][0]:continue
        initial=fk(p);targets={};poles={};orientations={}
        for side in sides:
            n='Bip01 '+side+' Hand';targets[n]=initial[n][:3,3].copy();orientations[n]=initial[n][:3,:3].copy();poles[n]=initial['Bip01 '+side+' Forearm'][:3,3].copy()
        for _ in range(art['contactIterations']):
            w=fk(p)
            for n,rotation in orientations.items():p[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
            w=fk(p);frame=support_frame(w);vertices=torso(w)@frame;prior={n:v.copy()for n,v in targets.items()}
            for side in sides:
                n='Bip01 '+side+' Hand';v=hands[side](w)@frame;height=torso_surface_height(v[:,:2],vertices,faces);inside=np.isfinite(height);base=float(initial[n][:3,3]@frame[:,2])
                required=float(np.max(height[inside]+art['palmClearance']-(v[inside,2]-w[n][:3,3]@frame[:,2])))if inside.any()else base
                height=max(base+weight*lifts[side][i],mix([base],[required],weight)[0]);targets[n]=initial[n][:3,3]+frame[:,2]*(height-base)
            p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True)
            if max(float(np.max(abs(targets[n]-v)))for n,v in prior.items())<art['fitToleranceUnits']:break
        w=fk(p)
        for n,rotation in orientations.items():p[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
        result[i]=(t,p)
    return result


def mirror_pose(p,rig,fk):
    w=fk(p);bind={n:np.array(b['world'])for n,b in rig.items()};flip=np.diag([-1.,1.,1.]);mirrored={}
    for n in rig:
        if n=='Bip01':mirrored[n]=w[n].copy();continue
        source=n.replace(' L ',' @ ').replace(' R ',' L ').replace(' @ ',' R ')
        if source not in w:source=n
        m=np.eye(4);m[:3,:3]=flip@w[source][:3,:3]@bind[source][:3,:3].T@flip@bind[n][:3,:3];m[:3,3]=flip@w[source][:3,3];mirrored[n]=m
    result={}
    for n,vs in p.items():
        parent=rig[n]['parent'];local=np.linalg.inv(mirrored[parent])@mirrored[n]if parent else mirrored[n]
        result[n]=[Rotation.from_matrix(local[:3,:3]).as_quat()[[3,0,1,2]]if vs[0]is not None else None,local[:3,3]if vs[1]is not None else None]
    return result

def correct_start_difference(p,source,target,amount):
    result=copy.deepcopy(p)
    for n,vs in p.items():
        if n not in source or n not in target:continue
        qa,qb=[Rotation.from_quat(np.array(v[n][0])[[1,2,3,0]])for v in [source,target]]
        correction=Rotation.from_rotvec((qb*qa.inv()).as_rotvec()*amount)
        result[n][0]=(correction*Rotation.from_quat(np.array(vs[0])[[1,2,3,0]])).as_quat()[[3,0,1,2]]
        result[n][1]=np.array(vs[1])+(np.array(target[n][1])-source[n][1])*amount
    return result

def blend_world_correction(a,b,amount,rig,fk,state=None):
    # The hinge correction preserves all joint points. Blend its axial turn
    # in world space so parent/counter-rotation never swings the wrist.
    wa,wb=fk(a),fk(b);world={};state={}if state is None else state
    for n in rig:
        qa,qb=[Rotation.from_matrix(w[n][:3,:3]).as_quat()[[3,0,1,2]]for w in [wa,wb]]
        if n+' a'in state and state[n+' a']@qa<0:qa=-qa
        if state.get(n+' b',qa)@qb<0:qb=-qb
        state[n+' a'],state[n+' b']=qa,qb;value=(1-amount)*qa+amount*qb;value/=np.linalg.norm(value)
        m=wa[n].copy();m[:3,:3]=Rotation.from_quat(value[[1,2,3,0]]).as_matrix();world[n]=m
    result={}
    for n,vs in a.items():
        par=rig[n]['parent'];local=np.linalg.inv(world[par])@world[n]if par else world[n]
        result[n]=[Rotation.from_matrix(local[:3,:3]).as_quat()[[3,0,1,2]],local[:3,3]]
    return result

def blend_anatomical(a,b,amount,rig,fk,cfg,state=None,heels_supported=False):
    from bake_furniture_contacts import fit_pose_targets
    if amount<=0:return a
    if amount>=1:return b
    wa,wb=fk(a),fk(b);p=mix_pose(a,b,amount);current=fk(p)
    # Retargeted sources may carry a measured hip-lane offset. Preserve that
    # offset in Pelvis space instead of resetting it to the bind skeleton.
    for side in ['L','R']:
        n='Bip01 '+side+' Thigh';ha=(np.linalg.inv(wa['Bip01 Pelvis'])@wa[n])[:3,3];hb=(np.linalg.inv(wb['Bip01 Pelvis'])@wb[n])[:3,3]
        target=current['Bip01 Pelvis']@np.r_[mix(ha,hb,amount),1];p[n][1]=(np.linalg.inv(current[rig[n]['parent']])@target)[:3]
    targets={};poles={};orientations={};current=fk(p)
    state={}if state is None else state
    for side in ['L','R']:
        limbs=[('Foot','Calf')] if heels_supported else [('Hand','Forearm'),('Foot','Calf')]
        for end,middle in limbs:
            n,k='Bip01 '+side+' '+end,'Bip01 '+side+' '+middle
            targets[n]=mix(wa[n][:3,3],wb[n][:3,3],amount)
            upper='Bip01 '+side+' '+('UpperArm'if end=='Hand'else'Thigh');hip=current[upper][:3,3]
            if heels_supported:
                # Interpolating two stationary soles while the hips settle
                # can shorten a straight leg and lift its knee. Slide the
                # heel along the mattress to keep the intended leg extension.
                reach=mix(np.linalg.norm(wa[n][:3,3]-wa[upper][:3,3]),
                          np.linalg.norm(wb[n][:3,3]-wb[upper][:3,3]),amount)
                delta=targets[n]-hip
                horizontal=np.linalg.norm(delta[:2])
                if horizontal>1e-6:
                    targets[n][:2]=hip[:2]+delta[:2]*math.sqrt(max(0,reach**2-delta[2]**2))/horizontal
            axis=targets[n]-hip;axis/=np.linalg.norm(axis)
            expected=np.array([0.,0.,-1 if side=='L'else 1])if end=='Hand'else np.array([-1.,0.,0.]);native_axis=np.array(rig[upper]['world'])[:3,:3].T@expected
            trunk='Bip01 Spine2'if end=='Hand'else'Bip01 Pelvis'
            if n+' planes'not in state:
                normals=[]
                for original,w in [(a,wa),(b,wb)]:
                    along=np.array(original[k][1],dtype=float);along/=np.linalg.norm(along);normal=native_axis-along*(native_axis@along);normal/=np.linalg.norm(normal)
                    normals.append(w[trunk][:3,:3].T@w[upper][:3,:3]@normal)
                state[n+' planes']=normals
            va,vb=[np.cross(axis,current[trunk][:3,:3]@normal)for normal in state[n+' planes']]
            if np.linalg.norm(va)<1e-5:va=current[k][:3,3]-hip;va-=axis*(va@axis)
            if np.linalg.norm(vb)<1e-5:vb=va.copy()
            va/=np.linalg.norm(va);vb/=np.linalg.norm(vb);angle=math.atan2(axis@np.cross(va,vb),va@vb);key=n+' bend'
            if key in state:angle+=2*math.pi*round((state[key]-angle)/(2*math.pi))
            state[key]=angle;poles[n]=hip+Rotation.from_rotvec(axis*angle*amount).apply(va)*40
            qa,qb=[Rotation.from_matrix(w[n][:3,:3]).as_quat()[[3,0,1,2]]for w in [wa,wb]]
            if n+' qa'in state and state[n+' qa']@qa<0:qa=-qa
            if (state.get(n+' qb',qa)@qb)<0:qb=-qb
            state[n+' qa'],state[n+' qb']=qa,qb;result=(1-amount)*qa+amount*qb;result/=np.linalg.norm(result)
            orientations[n]=Rotation.from_quat(result[[1,2,3,0]]).as_matrix()
    soft=1-ease((amount-cfg['mountReachSettleAmount'])/(1-cfg['mountReachSettleAmount']))
    softening={} if heels_supported else {k:v*soft for k,v in cfg['contactReachSofteningUnits'].items()}
    p,_=fit_pose_targets(p,rig,fk,targets,poles,softening,True);w=fk(p)
    for n,r in orientations.items():p[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@r).as_quat()[[3,0,1,2]]
    return p

def smooth_transition(poses,rig,fk,cfg):
    from scipy.ndimage import gaussian_filter1d
    original=copy.deepcopy(poses);duration=poses[-1][0]
    for n,vs in poses[0][1].items():
        for c,v in enumerate(vs):
            if v is None or not all(n in p and p[n][c]is not None for _,p in poses):continue
            curve=np.array([p[n][c]for _,p in poses])
            if c==0:
                for i in range(1,len(curve)):
                    if curve[i]@curve[i-1]<0:curve[i]*=-1
            smooth=gaussian_filter1d(curve,cfg['rotationSmoothingSigmaFrames'],axis=0,mode='nearest')
            for i,(t,p)in enumerate(poses):p[n][c]=smooth[i]/np.linalg.norm(smooth[i])if c==0 else smooth[i]
    for i,(t,p)in enumerate(poses):
        p=anatomical_hips(p,rig,fk)
        p=mix_pose(original[0][1],p,ease(t/cfg['hingeBlendSeconds']))
        p=mix_pose(p,original[-1][1],ease((t-duration+cfg['hingeBlendSeconds'])/cfg['hingeBlendSeconds']))
        poses[i]=(t,p)
    return poses

def anatomical_hips(p,rig,fk):
    """Native Thigh parent is Spine; anatomical hip belongs to the Pelvis."""
    p=copy.deepcopy(p);w=fk(p);pelvis=np.array(rig['Bip01 Pelvis']['world'])
    for side in ['L','R']:
        n='Bip01 '+side+' Thigh';hip=(w['Bip01 Pelvis']@np.linalg.inv(pelvis)@np.array(rig[n]['world']))[:3,3]
        p[n][1]=(np.linalg.inv(w[rig[n]['parent']])@np.r_[hip,1])[:3]
    return p

def transition_support(p,body,cfg,fk,t,duration,ground=False,north=False):
    from bake_furniture_contacts import hinge_pose,fit_pose_targets
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};p=hinge_pose(anatomical_hips(p,rig,fk),rig,fk);w=fk(p);targets={};poles={}
    lateral=w['Bip01 L Thigh'][:3,3]-w['Bip01 R Thigh'][:3,3];lateral/=np.linalg.norm(lateral);center=(w['Bip01 L Thigh'][:3,3]+w['Bip01 R Thigh'][:3,3])/2
    lane=ease((t-cfg['entryLegLaneStartSeconds'])/cfg['entryLegLaneBlendSeconds'])*ease((duration-t)/cfg['transitionSettleBlendSeconds'])
    for side in ['L','R']:
        n='Bip01 '+side+' Foot';v=w[n][:3,3].copy();y=v[1]
        contact=ease((cfg['footEdgeStartY']-y)/cfg['footEdgeBlendUnits'])*ease((duration-t)/cfg['transitionSettleBlendSeconds'])
        v[2]+=max(0,cfg['footEdgeClearance']-v[2])*contact
        if ground:v[2]=max(cfg['mattressClearance']+6,v[2])
        sign=1 if side=='L'else -1
        v+=lateral*sign*max(0,cfg['entryLegLaneUnits']-(v-center)@lateral*sign)*lane
        pole=w['Bip01 '+side+' Calf'][:3,3].copy();pole+=lateral*sign*max(0,cfg['entryLegLaneUnits']-(pole-center)@lateral*sign)*lane
        targets[n]=v;poles[n]=pole
    p,limited=fit_pose_targets(p,rig,fk,targets,poles,cfg['contactReachSofteningUnits'],True);w=fk(p)
    verts=skin(w,body,bind);lo,hi=np.array(cfg['commonMattressBounds']);xy=verts[:,:2]*np.array([-1,1]if north else[1,1]);within=((xy>lo)&(xy<hi)).all(axis=1)
    lowest=verts[:,2].min()if ground else verts[within,2].min()if within.any()else cfg['transitionBodyClearance']
    lift=max(0,cfg['transitionBodyClearance']-lowest)*(1-ease((t-duration+cfg['transitionSettleBlendSeconds'])/cfg['transitionSettleBlendSeconds']))
    p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+w['Bip01'][:3,:3].T@np.array([0,0,lift])
    return p,limited

def clearance_pass(poses,body,cfg,fk,ground=False,north=False,ground_offset=0):
    """Anticipate support with actual skin; never snap the hip at the edge."""
    from scipy.ndimage import maximum_filter1d,gaussian_filter1d
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};lo,hi=np.array(cfg['commonMattressBounds']);lifts=[]
    for _,p in poses:
        points=skin(fk(p),body,bind);xy=points[:,:2]*np.array([-1,1]if north else[1,1]);inside=((xy>lo)&(xy<hi)).all(axis=1)
        minimum=points[inside,2].min()if inside.any()else cfg['transitionBodyClearance']
        lifts.append(max(0,cfg['transitionBodyClearance']-minimum-ground_offset))
    anticipatory=gaussian_filter1d(maximum_filter1d(lifts,size=cfg['supportAnticipationFrames'],mode='nearest'),cfg['supportSmoothingSigmaFrames'],mode='nearest')
    for i,(t,p)in enumerate(poses):
        if i==0 or i==len(poses)-1:continue
        lift=max(lifts[i],anticipatory[i]);w=fk(p);p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+w['Bip01'][:3,:3].T@np.array([0,0,lift])
    return poses

class ContactSkin:
    """Prebound original skin for offline contact fitting, never a body edit."""
    def __init__(self,meshes,bind):
        self.parts=[];self.size=sum(len(m['vertices'])for m in meshes);offset=0
        for mesh in meshes:
            vertices=np.c_[mesh['vertices'],np.ones(len(mesh['vertices']))]
            for name,weights in mesh['weights'].items():
                if not weights:continue
                rows=np.array(weights);ids=rows[:,0].astype(int)
                self.parts.append((name,ids+offset,(vertices[ids]@np.linalg.inv(bind[name]).T)*rows[:,1,None]))
            offset+=len(vertices)
    def __call__(self,world):
        result=np.zeros((self.size,3))
        for name,ids,points in self.parts:result[ids]+=(points@world[name].T)[:,:3]
        return result


def contact_surface(meshes,bind):
    sk=ContactSkin(meshes,bind);faces=[];offset=0
    for m in meshes:
        faces.extend((np.array(m['faces'])+offset).tolist());offset+=len(m['vertices'])
    faces=np.array(faces,dtype=int)
    def sample(world):
        v=sk(world);tri=v[faces]
        return np.concatenate([v,tri.mean(axis=1),(tri[:,0]+tri[:,1])/2,(tri[:,1]+tri[:,2])/2,(tri[:,2]+tri[:,0])/2])
    return sample


def skin_patch(mesh,mask):
    mesh=copy.deepcopy(mesh);ids=np.flatnonzero(mask);remap={int(j):i for i,j in enumerate(ids)}
    mesh['vertices']=np.array(mesh['vertices'])[ids].tolist()
    mesh['weights']={n:[[remap[int(i)],weight]for i,weight in rows if int(i)in remap]for n,rows in mesh['weights'].items()}
    return mesh


def supported_bed_entry(poses,body,cfg,source,rest_reference,rig_name):
    """Fit the bearing body first; solve limbs locally without lifting it.

    Floor feet -> seated hip/thigh -> palm/back -> heels/mattress. These are
    geometric authoring constraints, not a claim of simulated biomechanics.
    """
    from scipy.interpolate import PchipInterpolator
    from scipy.optimize import least_squares,minimize_scalar
    from scipy.spatial.transform import Slerp
    from bake_furniture_contacts import rig_fk,fit_pose_targets
    from build_kimodo_run_animation import align
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
    art=dict(cfg['bedSupport']);duration=poses[-1][0];phase=source['support'];clearance=cfg['mattressClearance']
    leg=cfg.get('entryLegSupport',{})
    leg=leg if cfg.get('supportProfile') in leg.get('supportProfiles',[]) else {}
    edge=cfg.get('edgeEntry',{})
    edge=edge if cfg.get('supportProfile') in edge.get('supportProfiles',[]) else {}
    art.update(edge.get('supportOverrides',{}))
    baseline_receipt=None
    if edge:
        # Use the already supported motion as the acting reference. Advancing
        # the uncorrected retarget would advance its original floating torso.
        poses,baseline_receipt=supported_bed_entry(poses,body,dict(cfg,edgeEntry={}),source,rest_reference,rig_name)
    geometry=list(body['meshes'])
    if rig_name=='xbase_anim':geometry+=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())['meshes']
    proximal=[]
    for mesh in geometry:
        if 'Groin'in mesh['name']or'Upper Leg'in mesh['name']:
            mask=np.ones(len(mesh['vertices']),dtype=bool)
            proximal.append(skin_patch(mesh,mask))
    hip=ContactSkin(proximal,bind)
    trunk=ContactSkin(proximal+[m for m in geometry if any(k in m['name']for k in ['Chest','Neck'])],bind)
    chest=ContactSkin([m for m in geometry if 'Chest'in m['name']],bind)
    def contact_gap(vertices):
        lo,hi=np.array(cfg['commonMattressBounds']);outside=np.maximum(lo-vertices[:,:2],0)+np.maximum(vertices[:,:2]-hi,0)
        # Continuous edge field anticipates contact before a new vertex crosses
        # the boundary. A hard inside mask gives the body a one-frame impulse.
        shifted=vertices.copy();shifted[:,2]+=np.linalg.norm(outside,axis=1)*art['contactBorderSlope']
        return support_gap(shifted,cfg)
    hands={side:contact_surface([m for m in body['meshes']if 'hand'in m['name'].lower()and label in m['name'].lower()],bind)for side,label in [('L','left'),('R','right')]}
    feet={side:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in geometry if any(k in m['name']for k in ['Upper Leg','Knee','Ankle','Foot'])],bind)for side,negative in [('L',True),('R',False)]}
    hand_pose=sample_pose(tracks(read_kf((ROOT/art['handReference']).read_bytes())),0);hand_world=fk(hand_pose)
    hand_name='Bip01 L Hand';vertices=hands['L'](hand_world);normal=np.linalg.svd(vertices-vertices.mean(0))[2][-1];normal*=1 if normal[2]>0 else -1
    palm_rotation=align(normal,np.array([0.,0.,1.]))@hand_world[hand_name][:3,:3]
    arms={side:contact_surface([m for m in geometry if label in m['name'].lower()and any(k in m['name']for k in ['Upper Arm','Forearm'])],bind)for side,label in [('L','left'),('R','right')]}
    start_world=fk(poses[0][1]);rest_world=fk(rest_reference)
    knee_refs={}
    if leg:
        for side in ['L','R']:
            upper,lower=['Bip01 '+side+' '+n for n in ['Thigh','Calf']]
            along=np.array(poses[0][1][lower][1],dtype=float);along/=np.linalg.norm(along)
            normal=bind[upper][:3,:3].T@np.array([-1.,0.,0.]);normal-=along*(normal@along);normal/=np.linalg.norm(normal)
            frame=bind['Bip01 Pelvis'][:3,:3].T
            axis=frame@(bind[lower][:3,3]-bind[upper][:3,3]);axis/=np.linalg.norm(axis)
            knee_refs[side]=(axis,frame@bind[upper][:3,:3]@normal,np.column_stack([along,normal,np.cross(along,normal)]))
    def rotation_mix(a,b,weight):
        return Slerp([0,1],Rotation.concatenate([Rotation.from_matrix(a),Rotation.from_matrix(b)]))([weight])[0].as_matrix()
    def restore_orientations(p,orientations):
        world=fk(p)
        for name,rotation in orientations.items():p[name][0]=Rotation.from_matrix(world[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
    head_skins=[]
    if rig_name=='xbase_anim':
        head_reference=json.loads((ROOT/cfg['headReference']).read_text())
        head_skins=[contact_surface([attach_head(body,head_reference,sex)['meshes'][-1]],bind)for sex in ['f','m']]
    result=[];limited=0;plane_state={};floor_targets={}
    if edge:
        reference_stamps=np.array([t for t,_ in poses]);lead=edge['upperBodyLead']
        upper_clock=PchipInterpolator(lead['times'],lead['sourceTimes'])
        seat=edge['pelvisClock'];seat_clock=PchipInterpolator(seat['times'],seat['sourceTimes'])
        def reference(clock):
            i=max(0,min(len(poses)-2,bisect_left(reference_stamps,clock)-1));a,b=poses[i:i+2]
            assert a[0]-1e-7<=clock<=b[0]+1e-7,'Entry reference clock escaped its interval'
            return mix_pose(a[1],b[1],(clock-a[0])/(b[0]-a[0]))
    for t,original in poses:
        if edge and t>=edge['restoreBaseline']['startSeconds']+edge['restoreBaseline']['seconds']:
            result.append((t,original));continue
        p=copy.deepcopy(original);world=fk(p);root=world['Bip01'][:3,:3]
        if edge:
            # Stay on the edge while the last foot still bears on the floor.
            # Moving the hips inward first traps the hanging thigh in the rim.
            p=reference(float(seat_clock(t)));world=fk(p)
            leg_rotations={n:world[n][:3,:3].copy()for n in ['Bip01 L Thigh','Bip01 R Thigh']}
            # Bring the upper body's recline ahead of the second foot lift,
            # keeping the pelvis and planted-foot constraints on their clock.
            clock=float(upper_clock(min(t,lead['times'][-1]))) if t<lead['times'][-1] else t
            upper=reference(clock)
            # Retiming only the rib cage against the seated pelvis folds the
            # lumbar chain by nearly 90 degrees. Keep the seat translation,
            # but recline Pelvis and the whole local spine on one clock.
            for name in ['Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head']:
                p[name][0]=copy.deepcopy(upper[name][0])
            # The free arm follows the recline rather than retaining the
            # upright waist gesture and turning it into a raised palm.
            for name in p:
                if name.startswith('Bip01 R ')and any(part in name for part in ['Clavicle','UpperArm','Forearm','Hand','Finger']):
                    p[name]=copy.deepcopy(upper[name])
            world=fk(p)
            # Counter the hips moving toward the seat before reclining. Keep
            # the anatomical hips in Pelvis space; native Thigh parents Spine.
            lean=edge['forwardLean'];weight=ease((t-lean['startSeconds'])/lean['inSeconds'])*(1-ease((t-lean['releaseSeconds'])/lean['outSeconds']))
            name='Bip01 Spine1';rotation=Rotation.from_rotvec(np.array([-1.,0.,0.])*np.deg2rad(lean['degrees'])*weight).as_matrix()@world[name][:3,:3]
            p[name][0]=Rotation.from_matrix(world[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
            p=anatomical_hips(p,rig,fk);world=fk(p)
            for name,rotation in leg_rotations.items():
                p[name][0]=Rotation.from_matrix(world[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
            world=fk(p)
        bearing=ease((t-art['contactStartSeconds'])/art['contactBlendSeconds'])
        p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+root.T@np.array([0,0,bearing*(clearance-contact_gap(trunk(world)))]);world=fk(p)
        fit_weight=ease((t-art['torsoFitStartSeconds'])/art['torsoFitBlendSeconds'])*(1-ease((t-phase['torsoReleaseStartSeconds'])/art['torsoFitReleaseSeconds']))
        # The second pass keeps the fitted seat; it only re-times the upper
        # back and refits limbs. Re-solving the whole torso would undo that.
        if edge:fit_weight=0
        if fit_weight>0:
            prior=copy.deepcopy(p);axis=world['Bip01 L Thigh'][:3,3]-world['Bip01 R Thigh'][:3,3];axis[2]=0;axis/=np.linalg.norm(axis)
            def adjusted(values):
                pose=copy.deepcopy(prior);pose['Bip01 Pelvis'][1]=np.array(pose['Bip01 Pelvis'][1])+root.T@np.array([0,0,values[0]])
                w=fk(pose);name='Bip01 Spine';rotation=Rotation.from_rotvec(axis*np.deg2rad(values[1])).as_matrix()@w[name][:3,:3]
                pose[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
                pose=anatomical_hips(pose,rig,fk)
                return pose
            def objective(values):
                w=fk(adjusted(values))
                return np.r_[(contact_gap(hip(w))-clearance)*art['fitWeight'],(contact_gap(chest(w))-clearance)*art['fitWeight'],np.array(values)*art['fitRegularization']]
            solution=least_squares(objective,[0,0],bounds=art['fitBounds'],max_nfev=art['fitEvaluations']).x
            p=adjusted(solution*fit_weight);world=fk(p)
        targets={};poles={};orientations={};roll=ease((t-phase['sourceLegBlendStartSeconds'])/phase['sourceLegBlendSeconds'])
        for side,(release,land)in art['footPhases'].items():
            name='Bip01 '+side+' Foot';a=floor_targets.get(side,start_world[name][:3,3]).copy()if t>release else start_world[name][:3,3].copy();b=rest_world[name][:3,3]
            if t<=release:a[1]-=art['floorApproachUnits']*ease((t-art['floorApproachStartSeconds'])/art['floorApproachSeconds'])
            through=np.array(leg['swingThroughBySide'][side]if leg else art['swingThrough'],dtype=float);through[0]+=a[0]
            stamps=[0,release,release+art['swingThroughSeconds'],land-art['landingLeadSeconds'],land,duration]
            points=[a,a,through,[b[0]-art['landingAdvanceUnits'],b[1],art['preLandingZ']],b,b]
            targets[name]=mix(PchipInterpolator(stamps,points,axis=0)(t),world[name][:3,3],roll)
            if t<=release:
                h,k,f=[world['Bip01 '+side+' '+part][:3,3]for part in ['Thigh','Calf','Foot']];maximum=np.linalg.norm(k-h)+np.linalg.norm(f-k)-art['floorReachMarginUnits']*ease(t/art['floorReachBlendSeconds'])-.04
                horizontal=targets[name][:2]-h[:2];reach=math.sqrt(max(0,maximum**2-(targets[name][2]-h[2])**2))
                if np.linalg.norm(horizontal)>reach:targets[name][:2]=h[:2]+horizontal*reach/np.linalg.norm(horizontal)
                floor_targets[side]=targets[name].copy()
            pole=world['Bip01 '+side+' Calf'][:3,3].copy();height=max(art['minimumKneePoleZ'],pole[2],targets[name][2]+art['swingKneeLiftUnits']*(1-roll));pole[2]=mix([height],[pole[2]],roll)[0];poles[name]=pole
            if leg:
                # A knee point is not a stable pole after the ankle crosses
                # the bed rim. Carry the hinge plane in Pelvis space instead.
                hip_point=world['Bip01 '+side+' Thigh'][:3,3];axis=targets[name]-hip_point;axis/=np.linalg.norm(axis)
                neutral_axis,neutral_normal,native=knee_refs[side];frame=world['Bip01 Pelvis'][:3,:3]
                normal=align(frame@neutral_axis,axis)@frame@neutral_normal
                direction=np.cross(axis,normal);direction/=np.linalg.norm(direction)
                # A fixed plane can become singular when a tucked ankle
                # passes through it. Resolve the knee circle with minimal
                # femur axial turn, preserving the requested ankle path.
                upper,lower=['Bip01 '+side+' '+n for n in ['Thigh','Calf']]
                first=np.linalg.norm(world[lower][:3,3]-hip_point);second=np.linalg.norm(world[name][:3,3]-world[lower][:3,3])
                distance=min(np.linalg.norm(targets[name]-hip_point),first+second-.02)
                along=(first*first-second*second+distance*distance)/(2*distance);radius=math.sqrt(max(0,first*first-along*along));other=np.cross(axis,direction)
                def axial_error(angle):
                    bend=direction*math.cos(angle)+other*math.sin(angle)
                    femur=axis*along+bend*radius;femur/=np.linalg.norm(femur)
                    hinge=-np.cross(axis,bend);rotation=np.column_stack([femur,hinge,np.cross(femur,hinge)])@native.T
                    delta=frame.T@rotation@bind[upper][:3,:3].T@bind['Bip01 Pelvis'][:3,:3]
                    q=Rotation.from_matrix(delta).as_quat();turn=math.degrees(2*math.atan2(q[:3]@neutral_axis,q[3]))
                    error=(turn-leg['thighTwistDegrees']+180)%360-180
                    return error*error
                step=2*math.pi/leg['twistSearchSteps'];seed=min(np.linspace(-math.pi,math.pi,leg['twistSearchSteps']+1),key=axial_error)
                angle=minimize_scalar(axial_error,bounds=(seed-step,seed+step),method='bounded').x
                direction=direction*math.cos(angle)+other*math.sin(angle)
                poles[name]=hip_point+direction*leg['poleDistanceUnits']
            rotation=rotation_mix(start_world[name][:3,:3],rest_world[name][:3,:3],ease((t-release)/(land-release)))
            orientations[name]=rotation_mix(rotation,world[name][:3,:3],roll)
        hold=ease((t-art['palmStartSeconds'])/art['palmApproachSeconds'])*(1-ease((t-art['palmReleaseSeconds'])/art['palmReleaseBlendSeconds']))
        if hold>0:
            # Determine the wrist from actual palm thickness, not a joint-height guess.
            p[hand_name][0]=Rotation.from_matrix(world[rig[hand_name]['parent']][:3,:3].T@palm_rotation).as_quat()[[3,0,1,2]];w=fk(p)
            palm=np.r_[art['palmXY'],w[hand_name][2,3]+clearance-hands['L'](w)[:,2].min()]
            targets[hand_name]=mix(world[hand_name][:3,3],palm,hold)
            poles[hand_name]=world['Bip01 L Forearm'][:3,3]+np.array([0,art['palmPoleLateralUnits'],0])
            orientations[hand_name]=rotation_mix(world[hand_name][:3,:3],palm_rotation,hold)
        for side in ['L','R']:
            name='Bip01 '+side+' Hand';target=targets.get(name,world[name][:3,3].copy());target[2]+=max(0,clearance-contact_gap(hands[side](world)));targets[name]=target
            frame=world['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T
            outward=frame@np.array([-1. if side=='L'else 1.,0.,0.]);front=frame@np.array([0.,1.,0.])
            forward=art['elbowForwardUnits']*(1-hold)+art['bracedElbowForwardUnits']*hold if side=='L'else art['elbowForwardUnits']
            body_pole=world['Bip01 '+side+' UpperArm'][:3,3]+outward*art['elbowOutwardUnits']+front*forward
            if side in art.get('bracedElbowPoles',{}):body_pole=mix(body_pole,np.array(art['bracedElbowPoles'][side]),hold)
            poles[name]=mix(body_pole,world['Bip01 '+side+' Forearm'][:3,3],roll)
        # Keep a preferred body-side bend, raising the elbow only as far as
        # the mattress requires. A high world-Z pole changes arm orientation.
        for side in ['L','R']:
            name='Bip01 '+side+' Hand';upper='Bip01 '+side+' UpperArm';lower='Bip01 '+side+' Forearm'
            h,k,f=[world[n][:3,3]for n in [upper,lower,name]];target=targets[name];axis=target-h;distance=np.linalg.norm(axis);axis/=distance
            first=np.linalg.norm(k-h);second=np.linalg.norm(f-k);along=(first*first-second*second+distance*distance)/(2*distance);radius=math.sqrt(max(0,first*first-along*along));center=h+axis*along
            direction=poles[name]-h;direction-=axis*(direction@axis);direction/=np.linalg.norm(direction)
            vertical=np.array([0.,0.,1.])-axis*axis[2];vertical_size=np.linalg.norm(vertical)
            if radius>1e-4 and vertical_size>1e-4 and center[2]+radius*direction[2]<art['minimumElbowContactZ']:
                vertical/=vertical_size;needed=np.clip((art['minimumElbowContactZ']-center[2])/(radius*vertical_size),-1,1)
                other=direction-vertical*(direction@vertical)
                if np.linalg.norm(other)>1e-5:
                    other/=np.linalg.norm(other);direction=vertical*needed+other*math.sqrt(max(0,1-needed*needed));poles[name]=h+direction*40
        # Transport the bend plane through straight limbs without a pole flip.
        for name,target in targets.items():
            arm=name.endswith('Hand');upper=name.rsplit(' ',1)[0]+(' UpperArm'if arm else' Thigh');origin=world[upper][:3,3]
            axis=target-origin;axis/=np.linalg.norm(axis);direction=poles[name]-origin;direction-=axis*(direction@axis)
            if np.linalg.norm(direction)<1e-7:direction=plane_state.get(name,np.array([0.,0.,1.]))
            direction/=np.linalg.norm(direction)
            if name in plane_state:
                prior=plane_state[name]-axis*(plane_state[name]@axis);prior/=np.linalg.norm(prior)
                angle=math.atan2(axis@np.cross(prior,direction),prior@direction);limit=np.deg2rad(art['bendPlaneDegreesPerFrame'])
                direction=Rotation.from_rotvec(axis*np.clip(angle,-limit,limit)).apply(prior)
            plane_state[name]=direction;poles[name]=origin+direction*40
        p,count=fit_pose_targets(p,rig,fk,targets,poles,{},True);limited+=count;restore_orientations(p,orientations)
        for _ in range(art['contactIterations']):
            w=fk(p);p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+root.T@np.array([0,0,bearing*(clearance-contact_gap(trunk(w)))]);w=fk(p)
            for side,(_,land)in art['footPhases'].items():
                name='Bip01 '+side+' Foot';weight=ease((t-land+art['heelPlantBlendSeconds'])/art['heelPlantBlendSeconds'])*(1-ease((t-phase['heelReleaseStartSeconds'][side])/art['heelReleaseBlendSeconds']))
                targets[name][2]+=weight*(clearance-contact_gap(feet[side](w)))
            p,count=fit_pose_targets(p,rig,fk,targets,poles,{},True);limited+=count;restore_orientations(p,orientations)
        p=mix_pose(p,original,ease((t-duration+art['endpointBlendSeconds'])/art['endpointBlendSeconds']))
        arm_weight=ease((t-art['armFitStartSeconds'])/art['armFitBlendSeconds'])
        for name in p:
            if any(part in name for part in ['UpperArm','Forearm','Hand','Finger']):
                p[name]=[mix(original[name][c],value,arm_weight,c==0)if value is not None else None for c,value in enumerate(p[name])]
        p=mix_pose(original,p,ease(t/cfg['hingeBlendSeconds']))
        # A thick shoulder can touch before the trunk does. Lift through its
        # clavicle locally; do not raise the supported pelvis to clear an arm.
        for side in ['L','R']:
            for _ in range(art['contactIterations']):
                w=fk(p);gap=contact_gap(arms[side](w))
                if gap>=art['shoulderContactClearance']or t==0 or t==duration:break
                clavicle,upper,hand=['Bip01 '+side+' '+n for n in ['Clavicle','UpperArm','Hand']]
                direction=w[upper][:3,3]-w[clavicle][:3,3];axis=np.cross(direction,[0.,0.,1.]);lever=np.linalg.norm(axis)
                if lever<1e-6:break
                angle=min(np.deg2rad(art['maximumClavicleLiftDegrees']),(art['shoulderContactClearance']-gap)/lever)
                rotation=Rotation.from_rotvec(axis/lever*angle).as_matrix()@w[clavicle][:3,:3]
                p[clavicle][0]=Rotation.from_matrix(w[rig[clavicle]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
                p[upper][0]=Rotation.from_matrix(rotation.T@w[upper][:3,:3]).as_quat()[[3,0,1,2]]
                p,_=fit_pose_targets(p,rig,fk,{hand:w[hand][:3,3]},{hand:w['Bip01 '+side+' Forearm'][:3,3]}, {},True)
        if rig_name=='xbase_anim'and 0<t<duration:
            def head_adjust(prior_pose,axis,angle):
                pose=copy.deepcopy(prior_pose);prior=fk(pose);head_rotation=prior['Bip01 Head'][:3,:3].copy()
                for name,share in [('Bip01 Spine2',art['headContactUpperBackShare']),('Bip01 Neck',1-art['headContactUpperBackShare'])]:
                    w=fk(pose);rotation=Rotation.from_rotvec(axis*angle*share).as_matrix()@w[name][:3,:3]
                    pose[name][0]=Rotation.from_matrix(w[rig[name]['parent']][:3,:3].T@rotation).as_quat()[[3,0,1,2]]
                w=fk(pose);pose['Bip01 Head'][0]=Rotation.from_matrix(w['Bip01 Neck'][:3,:3].T@head_rotation).as_quat()[[3,0,1,2]]
                for name in ['Bip01 L Clavicle','Bip01 R Clavicle']:
                    local=np.linalg.inv(w[rig[name]['parent']])@prior[name];pose[name]=[Rotation.from_matrix(local[:3,:3]).as_quat()[[3,0,1,2]],local[:3,3]]
                return pose
            for _ in range(art['headContactIterations']):
                w=fk(p);gap=min(contact_gap(mesh(w))for mesh in head_skins)
                if gap>=art['headContactClearance']:break
                step=np.deg2rad(art['headContactStepDegrees']);candidates=[]
                # A world-Y-only lift loses its lever as the actor rolls.
                # Measure the actual clearance response, preserving head facing
                # and the planted shoulder/arm chains in each candidate.
                for axis in [np.array([1.,0.,0.]),np.array([-1.,0.,0.]),np.array([0.,1.,0.]),np.array([0.,-1.,0.])]:
                    trial=head_adjust(p,axis,step);tw=fk(trial);candidate=min(contact_gap(mesh(tw))for mesh in head_skins);candidates.append((candidate,axis))
                best,axis=max(candidates,key=lambda value:value[0])
                if best<=gap+1e-6:break
                angle=step*min(1,(art['headContactClearance']-gap)/(best-gap));p=head_adjust(p,axis,angle)
        if edge:
            settle=edge['restoreBaseline']
            p=mix_pose(p,original,ease((t-settle['startSeconds'])/settle['seconds']))
        result.append((t,original if t==0 or t==duration else p))
    roll_receipt=None
    roll_cfg=cfg.get('proneRoll',{})
    staging=cfg.get('entryRestReference',{})
    if not edge and cfg.get('supportProfile')in staging.get('supportProfiles',[]):
        # Settle onto the actual supported rest before rolling. The old
        # source waypoint retained raised Head and inverted-looking arms.
        until=roll_cfg['startSeconds']+roll_cfg['settleSeconds']if source['name']=='sleeping_idle'else duration
        state={};staged=[]
        for t,p in result:
            if staging['settleStartSeconds']<=t<=until:
                weight=ease((t-staging['settleStartSeconds'])/(staging['settleStopSeconds']-staging['settleStartSeconds']))
                p=blend_anatomical(p,rest_reference,weight,rig,fk,cfg,state)
            staged.append((t,p))
        result=staged
    if not edge and roll_cfg.get('enabled') and source['name']=='sleeping_idle' and cfg.get('supportProfile') in roll_cfg['supportProfiles']:
        result,roll_receipt=supported_prone_roll(result,body,cfg,rest_reference,rig_name)
    if edge.get('handSupport'):result=clear_entry_hands(result,body,cfg,edge['handSupport'],rig_name=='xbase_anim')
    released=edge.get('releasedHandSupport',{})
    if source['name']in released.get('sources',[]):result=clear_entry_hands(result,body,cfg,dict(edge['handSupport'],**released),rig_name=='xbase_anim')
    return result,dict(order='floor feet -> seated hip/thigh -> palm/back -> heels/mattress',reach_limited_targets=limited,prone_roll=roll_receipt,edge_entry=bool(edge),baseline=baseline_receipt,scope='Geometric support fitting; offline Robert review; native visual acceptance pending')


def supported_prone_roll(poses,body,cfg,rest_reference,rig_name):
    """Reauthor the ordinary roll through supported rest goals and body-relative knees.

    Keep the earlier mount and both rest loops. Limb planes are interpolated
    in the pelvis frame instead of accumulating a world-space pole rotation.
    """
    from scipy.interpolate import PchipInterpolator
    from scipy.optimize import least_squares
    from scipy.spatial.transform import Slerp
    from bake_furniture_contacts import rig_fk,fit_pose_targets
    from build_kimodo_run_animation import align
    art=cfg['proneRoll'];rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
    supine=copy.deepcopy(rest_reference);prone=copy.deepcopy(poses[-1][1]);wa,wb=fk(supine),fk(prone)
    geometry=list(body['meshes'])
    if rig_name=='xbase_anim':geometry+=json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())['meshes']
    hip=ContactSkin([m for m in geometry if 'Groin'in m['name']],bind)
    chest=ContactSkin([m for m in geometry if 'Chest'in m['name']],bind)
    feet={side:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in geometry if any(k in m['name']for k in ['Ankle','Foot'])],bind)for side,negative in [('L',True),('R',False)]}
    arms={side:contact_surface([m for m in geometry if label in m['name'].lower()and any(k in m['name'].lower()for k in ['upper arm','forearm','wrist','hand'])],bind)for side,label in [('L','left'),('R','right')]}
    hands={side:contact_surface([m for m in geometry if label in m['name'].lower()and 'hand'in m['name'].lower()],bind)for side,label in [('L','left'),('R','right')]}
    head_skins=[]
    if rig_name=='xbase_anim':
        head_ref=json.loads((ROOT/cfg['headReference']).read_text())
        head_skins=[contact_surface([attach_head(body,head_ref,sex)['meshes'][-1]],bind)for sex in ['f','m']]
    hip_offsets={side:[(np.linalg.inv(w['Bip01 Pelvis'])@w['Bip01 '+side+' Thigh'])[:3,3]for w in [wa,wb]]for side in ['L','R']}
    normal_refs={}
    for side in ['L','R']:
        upper='Bip01 '+side+' Thigh';lower='Bip01 '+side+' Calf';direction=np.array(supine[lower][1]);direction/=np.linalg.norm(direction)
        axis=bind[upper][:3,:3].T@np.array([-1.,0.,0.]);axis-=direction*(axis@direction);axis/=np.linalg.norm(axis)
        normal_refs[side]=[w['Bip01 Pelvis'][:3,:3].T@w[upper][:3,:3]@axis for w in [wa,wb]]
    def rotations(a,b,weight):
        return Slerp([0,1],Rotation.concatenate([Rotation.from_matrix(a),Rotation.from_matrix(b)]))([weight])[0].as_matrix()
    def hips(p,weight):
        w=fk(p)
        for side in ['L','R']:
            n='Bip01 '+side+' Thigh';point=w['Bip01 Pelvis']@np.r_[mix(*hip_offsets[side],weight),1]
            p[n][1]=(np.linalg.inv(w[rig[n]['parent']])@point)[:3]
        return p
    def oriented(p,targets):
        w=fk(p)
        for n,r in targets.items():p[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@r).as_quat()[[3,0,1,2]]
        return p
    def path(name,a,b):
        row=art['paths'][name]
        return PchipInterpolator(row['times'],[a,*row['points'],b],axis=0)
    paths={
        'L foot':path('leftFoot',wa['Bip01 L Foot'][:3,3],wb['Bip01 L Foot'][:3,3]),
        'R foot':path('rightFoot',wa['Bip01 R Foot'][:3,3],wb['Bip01 R Foot'][:3,3]),
    }
    prior_fit=np.zeros(2);result=[];fits=[]
    for t,original in poses:
        if t<=art['startSeconds'] or t==poses[-1][0]:result.append((t,original));continue
        weight=ease((t-art['turnStartSeconds'])/(art['turnStopSeconds']-art['turnStartSeconds']))
        p=hips(mix_pose(supine,prone,weight),weight)
        arm_weight=ease((t-art['armStartSeconds'])/(art['armStopSeconds']-art['armStartSeconds']))
        for name in p:
            if any(part in name for part in ['Clavicle','UpperArm','Forearm','Hand','Finger']):
                p[name]=[mix(supine[name][c],prone[name][c],arm_weight,c==0)if value is not None else None for c,value in enumerate(p[name])]
        root=fk(p)['Bip01'][:3,:3];prior=copy.deepcopy(p)
        def adjusted(values):
            pose=copy.deepcopy(prior);pose['Bip01 Pelvis'][1]=np.array(pose['Bip01 Pelvis'][1])+root.T@np.array([0,0,values[0]])
            w=fk(pose);n='Bip01 Spine';r=Rotation.from_rotvec(np.array([0.,np.deg2rad(values[1]),0.])).as_matrix()@w[n][:3,:3]
            pose[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@r).as_quat()[[3,0,1,2]]
            return hips(pose,weight)
        def objective(values):
            w=fk(adjusted(values));gaps=np.array([support_gap(hip(w),cfg),support_gap(chest(w),cfg)])-cfg['mattressClearance']
            return np.r_[gaps*art['bearingWeight'],np.array(values)*art['bearingRegularization']]
        solution=least_squares(objective,prior_fit,bounds=[art['fitLower'],art['fitUpper']],max_nfev=art['fitEvaluations']).x
        prior_fit=solution;p=adjusted(solution);w=fk(p);targets={};poles={};orients={}
        for side in ['L','R']:
            name='Bip01 '+side+' Foot';targets[name]=paths[side+' foot'](t)
            a,b=normal_refs[side];normal=Rotation.from_rotvec(Rotation.from_matrix(align(a,b)).as_rotvec()*weight).apply(a)
            normal=w['Bip01 Pelvis'][:3,:3]@normal;axis=targets[name]-w['Bip01 '+side+' Thigh'][:3,3];axis/=np.linalg.norm(axis)
            direction=np.cross(axis,normal);direction/=np.linalg.norm(direction)
            poles[name]=w['Bip01 '+side+' Thigh'][:3,3]+direction*art['poleDistance']
            orients[name]=rotations(wa[name][:3,:3],wb[name][:3,:3],weight)
        for _ in range(art['contactIterations']):
            p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True);p=oriented(p,orients);w=fk(p)
            for side in ['L','R']:
                n='Bip01 '+side+' Foot';targets[n][2]+=cfg['mattressClearance']-support_gap(feet[side](w),cfg)
        p,_=fit_pose_targets(p,rig,fk,targets,poles,{},True);p=oriented(p,orients)
        handoff=ease((t-art['startSeconds'])/art['settleSeconds'])
        p=mix_pose(original,p,handoff)
        # Clearance applies to the final blended skin, including male Robert.
        for side in ['L','R']:
            for _ in range(art['armContactIterations']):
                w=fk(p);gap=support_gap(arms[side](w),cfg)
                if gap>=art['armClearance']:break
                clavicle,upper=['Bip01 '+side+' '+n for n in ['Clavicle','UpperArm']]
                direction=w[upper][:3,3]-w[clavicle][:3,3];axis=np.cross(direction,[0.,0.,1.]);lever=np.linalg.norm(axis)
                if lever<1e-6:break
                angle=min(np.deg2rad(art['clavicleStepDegrees']),(art['armClearance']-gap)/max(lever,art['minimumClavicleLever']))
                r=Rotation.from_rotvec(axis/lever*angle).as_matrix()@w[clavicle][:3,:3]
                p[clavicle][0]=Rotation.from_matrix(w[rig[clavicle]['parent']][:3,:3].T@r).as_quat()[[3,0,1,2]]
            for _ in range(art.get('palmContactIterations',0)):
                w=fk(p);hand='Bip01 '+side+' Hand';gap=support_gap(hands[side](w),cfg)
                if gap>=art['armClearance']:break
                target=w[hand][:3,3]+np.array([0,0,art['armClearance']-gap]);orientation=w[hand][:3,:3].copy()
                p,_=fit_pose_targets(p,rig,fk,{hand:target},{hand:w['Bip01 '+side+' Forearm'][:3,3]}, {},True)
                w=fk(p);p[hand][0]=Rotation.from_matrix(w[rig[hand]['parent']][:3,:3].T@orientation).as_quat()[[3,0,1,2]]
        # Correct Head locally: rotating Neck also moves chest skin/arm children.
        for _ in range(art['headIterations']):
            w=fk(p);gap=min((support_gap(m(w),cfg)for m in head_skins),default=art['headClearance'])
            if gap>=art['headClearance']:break
            candidates=[]
            for axis in [np.array([1.,0.,0.]),np.array([-1.,0.,0.]),np.array([0.,1.,0.]),np.array([0.,-1.,0.])]:
                trial=copy.deepcopy(p);n='Bip01 Head';r=Rotation.from_rotvec(axis*np.deg2rad(art['headStepDegrees'])).as_matrix()@w[n][:3,:3]
                trial[n][0]=Rotation.from_matrix(w[rig[n]['parent']][:3,:3].T@r).as_quat()[[3,0,1,2]]
                tw=fk(trial)
                candidates.append((min(support_gap(m(tw),cfg)for m in head_skins),trial))
            best,trial=max(candidates,key=lambda row:row[0])
            if best<=gap:break
            p=trial
        result.append((t,p));fits.append(dict(time=t,bearingCorrection=solution.tolist()))
    return result,dict(scope='Body-relative anatomical knee planes, coupled hip/chest bearing and local arm preparation; existing rest goals retained',bearingFits=fits)


def prepare_transition(source,body,vanilla,rig,goal_raw,cfg,rest_reference_raw=None):
    from build_kimodo_run_animation import MAPPING,build
    from build_bed_animation import build as baseline,POSES
    from bake_furniture_contacts import rig_fk
    g=ROOT/cfg['sharedEntrySource']['directory'];motion=np.load(g/'motion.npz');skeleton=json.loads((g/'skeleton.json').read_text());skeleton['native_bone_map']=MAPPING
    children={}
    for b in MAPPING:
        child={'Pelvis':'Spine','Spine':'Spine1','Spine1':'Spine2','Spine2':'Neck','Neck':'Head','Clavicle':'UpperArm','UpperArm':'Forearm','Forearm':'Hand','Thigh':'Calf','Calf':'Foot','Foot':'Toe0'}.get(b.split()[-1]);n=' '.join(b.split()[:-1]+[child])if child else ''
        if n in MAPPING:children[b]=n
    skeleton['direction_children']=children
    art=json.loads((ROOT/'tools/animation_assets/mixamo_fast_run_trial.json').read_text());art.update(motionKind='furniture',animationGroup='requiemsleepstudy',firstFrame=0,lastFrame=len(motion['posed_joints'])-1,targetRig=rig)
    raw,receipt=build(motion,skeleton,body,vanilla,art=art);ch=tracks(read_kf(raw));source_duration=max(animation_keys(read_kf(raw)).values());duration=source.get('entrySeconds',cfg['entrySeconds']);fk=rig_fk(body['bones'])
    start=sample_pose(tracks(read_kf(baseline(vanilla,clips=[('requiembedsouth',POSES,False,0)]))),0);goal=sample_pose(tracks(read_kf(goal_raw)),0)
    w=fk(sample_pose(ch,0));delta=fk(start)['Bip01 Pelvis'][:3,3]-w['Bip01 Pelvis'][:3,3];root=w['Bip01'][:3,:3];poses=[];limits=0
    support_body=attach_head(body,json.loads((ROOT/cfg['headReference']).read_text()))if rig=='xbase_anim'else body
    for t in np.linspace(0,duration,round(duration*cfg['sampleFps'])+1):
        clock=min(t,source.get('sourceEntryStopSeconds',duration));p=sample_pose(ch,clock*source_duration/cfg['sharedEntrySource']['seconds']);p['Bip01 Pelvis'][1]=np.array(p['Bip01 Pelvis'][1])+root.T@delta
        p=mix_pose(mix_pose(start,p,ease(t/cfg['transitionAnchorBlendSeconds'])),goal,ease((t-duration+source.get('goalBlendSeconds',cfg['transitionSettleBlendSeconds']))/source.get('goalBlendSeconds',cfg['transitionSettleBlendSeconds'])))
        p,limited=transition_support(p,support_body,cfg,fk,t,duration);limits+=limited
        poses.append((float(t),start if t==0 else goal if t==duration else p))
    poses=smooth_transition(poses,body['bones'],fk,cfg)
    poses=clearance_pass(poses,support_body,cfg,fk)
    rest_path=next(s for s in cfg['sources']if s['name']=='laying_sleeping')['directory']
    rest=sample_pose(tracks(read_kf(rest_reference_raw if rest_reference_raw is not None else (ROOT/rest_path/rig/cfg['supportProfile']/'sleep.kf').read_bytes())),0)
    poses,support=supported_bed_entry(poses,body,cfg,source,rest,rig)
    receipt['weight_transfer']=support
    return encode_pose_clip(poses,duration),dict(retarget=receipt,source_sha256=hashlib.sha256((g/'motion.npz').read_bytes()).hexdigest(),reach_limited_targets=limits,anatomical_hinges=True,whole_body_timing=True)


def apply(bank,rig,profile_path,support_names=None,selected_only=False):
    """Extend the existing bank; retain hammock choreography and all origins."""
    cfg=json.loads(profile_path.read_text());parsed=read_kf(bank);original=tracks(parsed);keys=animation_keys(parsed);periods=cycle_periods(parsed)
    from bake_furniture_contacts import rig_fk,hinge_pose
    skeleton=json.loads((ROOT/cfg['rigReferenceDirectory']/(rig+'.json')).read_text())['bones'];fk=rig_fk(skeleton)
    bases=[k[:-7]for k in keys if k.endswith(': start')and not any(x in k for x in ['up','down'])]
    selected=[b for b in bases if any(b=='requiem'+kind+side for kind in cfg['families']for side in ['north','south'])]
    rootq=boundary_value(original['Bip01'][0],0,None);root=Rotation.from_quat(np.array(rootq)[[1,2,3,0]]).as_matrix()
    loops=[]
    for original_source in cfg['sources']:
      for support in cfg['supportProfiles']:
        if support_names and support['name'] not in support_names:continue
        source=copy.deepcopy(original_source);source['variantSuffix']=source['suffix'];source['suffix']+=support['suffix'];source['supportProfile']=support['name']
        p=ROOT/source['directory']/rig/support['name']/'sleep.kf';raw=p.read_bytes();blocks=read_kf(raw)
        loops.append((source,tracks(blocks),max(animation_keys(blocks).values()),hashlib.sha256(raw).hexdigest()))
    sample_cache={}
    def sample(ch,stamp,cycles=None):
        result={}
        for n,chs in ch.items():
            time=stamp%cycles[n]if cycles and n in cycles else stamp;values=[]
            for c in [0,1]:
                channel=chs[c];ident=id(channel)
                if ident not in sample_cache:sample_cache[ident]=(channel,[r[0]for r in channel[1]])
                # Retain the channel as well as its times; temporary entry
                # tracks otherwise allow Python to reuse an already cached id.
                i=bisect_left(sample_cache[ident][1],time);window=channel[1][max(0,i-1):i+1]or channel[1][-1:]
                values.append(boundary_value((channel[0],window),time,None))
            result[n]=values
        return result
    def loop_pose(ch,stamp,north,rest_weight=1):
        pose=sample(ch,stamp)
        if north:pose=mirror_pose(pose,skeleton,fk)
        pose['Bip01 Pelvis'][1]=np.array(pose['Bip01 Pelvis'][1])+root.T@np.array([0,0,-cfg['nativeGroundOffsetUnits']*rest_weight])
        return pose
    mount_root=ROOT/cfg['mountReferenceDirectory'];mount_data=np.load(mount_root/(rig+'.npz'));mount_spec=json.loads((mount_root/(rig+'.json')).read_text())
    def mount_pose(group,t):
        row=mount_data[group];phase=np.clip(t/cfg['entrySeconds']*(len(row)-1),0,len(row)-1);i=min(int(phase),len(row)-2);fraction=phase-i
        return {n:[mix(row[i,j,:4],row[i+1,j,:4],fraction,True),mix(row[i,j,4:],row[i+1,j,4:],fraction)]for j,n in enumerate(mount_spec['names'])}
    prepared=[]
    for base in bases:
        start,old_a,old_b,old_stop=[keys[base+': '+m]for m in ['start','loop start','loop stop','stop']]
        if base not in selected:
            if selected_only:continue
            stamps=sorted({start,old_a,old_b,old_stop}|{t for chs in original.values()for ch in chs[:2]for t,_,_ in ch[1]if start<=t<=old_stop})
            stamps=sorted(set(stamps)|set(np.linspace(start,old_stop,math.ceil((old_stop-start)*60)+1)))
            prepared.append((base,[(t-start,sample(original,t,periods))for t in stamps],(old_a-start,old_b-start,old_stop-start)))
            continue
        for source,ch,duration,_ in loops:
            north=base.endswith('north');goal=loop_pose(ch,0,north);entry=source.get('entrySeconds',cfg['entrySeconds']);rise=source.get('entrySeconds',cfg['riseSeconds']);poses=[];bend_state={};hinge_state={}
            entry_raw=(ROOT/source['directory']/rig/source['supportProfile']/'entry.kf').read_bytes();entry_ch=tracks(read_kf(entry_raw))
            family=next(k for k in cfg['families']if base=='requiem'+k+('north'if north else'south'))
            if family!='bed':entry=cfg['entrySeconds'];rise=cfg['riseSeconds']
            body_reference=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
            if rig!='xbase_anim':
                old_bind={n:np.array(b['world'])for n,b in body_reference['bones'].items()};new_bind={n:np.array(b['world'])for n,b in skeleton.items()}
                for mesh in body_reference['meshes']:
                    v=np.column_stack([mesh['vertices'],np.ones(len(mesh['vertices']))]);posed=np.zeros((len(v),3))
                    for n,weights in mesh['weights'].items():
                        e=np.array(weights);ids=e[:,0].astype(int);posed[ids]+=(v[ids]@(new_bind[n]@np.linalg.inv(old_bind[n])).T)[:,:3]*e[:,1,None]
                    mesh['vertices']=posed.tolist()
            body_reference['bones']=skeleton
            if rig=='xbase_anim':body_reference=attach_head(body_reference,json.loads((ROOT/cfg['headReference']).read_text()))
            start_reference=mount_pose(base.replace('north','south')+source['variantSuffix'],0)if family!='bed'else None
            if north and start_reference is not None:start_reference=mirror_pose(start_reference,skeleton,fk)
            for stamp in np.linspace(0,entry,round(entry*cfg['sampleFps'])+1):
                prior=sample(original,start+(old_a-start)*stamp/entry,periods)
                pose=loop_pose(entry_ch,float(stamp),north,ease((stamp-cfg['entryLegLaneStartSeconds'])/cfg['entryLegLaneBlendSeconds']))
                if family!='bed':
                    prior=mount_pose(base.replace('north','south')+source['variantSuffix'],float(stamp))
                    if north:prior=mirror_pose(prior,skeleton,fk)
                    pose=blend_world_correction(prior,hinge_pose(prior,skeleton,fk),ease(stamp/cfg['hingeBlendSeconds']),skeleton,fk,hinge_state)
                    # The measured climbing/kneeling path remains its own source;
                    # do not squeeze a floor approach into a normal bed entry.
                    pose=blend_anatomical(pose,goal,ease((stamp-entry+cfg['mountGoalBlendSeconds'])/cfg['mountGoalBlendSeconds']),skeleton,fk,cfg,bend_state)
                if north:
                    if family=='bed':pose=mix_pose(sample(original,start,periods),pose,ease(stamp/cfg['hingeBlendSeconds']))
                    else:pose=correct_start_difference(pose,start_reference,sample(original,start,periods),1-ease(stamp/cfg['hingeBlendSeconds']))
                poses.append((float(stamp),sample(original,start,periods)if stamp==0 else goal if stamp==entry else pose))
            if family!='bed':poses=clearance_pass(poses,body_reference,cfg,fk,family=='ground',north,cfg['nativeGroundOffsetUnits'])
            window=source.get('heelSettleSeconds',{}).get(source['supportProfile'])
            if family=='bed' and window:
                poses=finish_supine_entry(poses,goal,window,skeleton,fk,cfg)
                entry=rise=poses[-1][0]
            frames=list(poses)
            # Preserve fitted loop knots: ceil(float32 duration * FPS) adds an
            # extra interval and can re-interpolate a planted limb through bedding.
            loop_stamps=sorted({0.,duration}|{float(t)for cs in ch.values()for curve in cs[:2]for t,_,_ in curve[1]if 0<=t<=duration})
            for stamp in loop_stamps[1:]:
                frames.append((entry+float(stamp),loop_pose(ch,stamp,base.endswith('north'))))
            frames += [(entry+duration+(entry-t)*rise/entry,pose)for t,pose in reversed(poses[:-1])]
            prepared.append((base+source['suffix'],frames,(entry,entry+duration,entry+duration+rise)))
    # Native high-clock float32 markers can fall a few milliseconds to either
    # side of the authored key. Hold exact contact/neutral poses around cues,
    # without moving the markers or altering retained hammock choreography.
    held=[]
    for base,frames,markers in prepared:
        if 'pillow'in base:
            hold=cfg['bankCueHoldSeconds'];intervals=[];extra=[]
            for cue in [0,*markers]:
                pose=min(frames,key=lambda row:abs(row[0]-cue))[1];lo=max(0,cue-hold);hi=min(markers[-1],cue+hold)
                intervals.append((lo,hi));extra.extend([(lo,pose),(cue,pose),(hi,pose)])
            values={t:p for t,p in frames if not any(lo<=t<=hi for lo,hi in intervals)}
            values.update(dict(extra));frames=sorted(values.items())
        held.append((base,frames,markers))
    prepared=held
    span=math.ceil(max(markers[-1]for _,_,markers in prepared)+1);period=span*len(prepared)
    rows={n:[[],[],[]]for n in original};text=[]
    balance_text=(ROOT/'scripts/Requiem/balance_config.lua').read_text()
    pillow_step=int(re.search(r'pillowContactStepUnits\s*=\s*(\d+)',balance_text).group(1))
    # Keep every existing tier in its old slot; append only the new fine tiers.
    extra=[n for n in range(pillow_step,81,pillow_step)if n%5]
    offsets=[0,*range(-80,0,5),*range(5,81,5),*extra]
    pelvis_curves={}
    for index,(base,frames,_)in enumerate(prepared):
        first=span*index;curves=[]
        for component in [0,1]:
            curve=[(float(np.float32(first+t))-first,tuple(np.array(p['Bip01 Pelvis'][component],dtype=np.float32)),())for t,p in frames]
            curves.append((1,curve))
        pelvis_curves[base]={'Bip01 Pelvis':curves+[(1,[])]}
    count=0
    for tier,offset in enumerate(offsets):
        for index,(base,frames,markers)in enumerate(prepared):
            if offset>0 and offset%5 and 'pillow'not in base:continue
            if offset>0 and 'pillow'in base and offset%pillow_step:continue
            count+=1;shift=span*index+period*tier
            suffix=('up'if offset>0 else'down')+str(abs(offset))if offset else''
            text += [(shift+t,base+suffix+': '+m)for t,m in zip((0,*markers),['start','loop start','loop stop','stop'])]
            for t,pose in frames:
                aligned=None
                if offset>0 and 'pillow'in base:
                    local_clock=float(np.float32(shift+t))-shift;aligned=sample(pelvis_curves[base],local_clock)['Bip01 Pelvis']
                for n,values in pose.items():
                    if n=='Bip01 Pelvis'and aligned is not None:values=aligned
                    if offset and n!='Bip01 Pelvis':continue
                    for c,v in enumerate(values):
                        if v is None:continue
                        v=np.array(v)
                        if c==0:v=v/np.linalg.norm(v)
                        if n=='Bip01 Pelvis'and c==1:v=v+root.T@np.array([0,0,offset])
                        curve=rows[n][c]
                        if c==0 and curve and np.dot(curve[-1][1],v)<0:v=-v
                        curve.append((shift+t,tuple(v),()))
    for n,chs in rows.items():
        if n=='Bip01 Pelvis':continue
        for c,ch in enumerate(chs[:2]):
            if ch and np.max(np.abs(np.array([v for _,v,_ in ch])-ch[0][1]))<1e-7:chs[c]=[ch[0]]
    output=encode_sequence(rows,text,{n:period for n in rows if n!='Bip01 Pelvis'})
    settle={s['supportProfile']:s['heelSettleSeconds'][s['supportProfile']] for s,_,_,_ in loops if 'heelSettleSeconds' in s}
    return output,dict(status=cfg['status'],rig=rig,groups=count,pillow_contact_step_units=pillow_step,slot_seconds=span,default_entry_seconds=cfg['entrySeconds'],ordinary_supine_heel_settle_seconds=settle,maximum_rise_seconds=max(s.get('entrySeconds',cfg['riseSeconds'])for s,_,_,_ in loops),native_ground_offset_units=cfg['nativeGroundOffsetUnits'],sources=[{'name':s['name'],'duration':d,'entry_seconds':s.get('entrySeconds',cfg['entrySeconds']),'sha256':h}for s,_,d,h in loops],hammocks='prior curves sampled at their exact key times; no added variants',output_sha256=hashlib.sha256(output).hexdigest())

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--prepare',action='store_true',help='Retarget both imported sleep sources to both native rigs')
    p.add_argument('--meshes',type=Path,required=True,help='Read-only extracted vanilla xbase_anim.kf / xbase_animkna.kf directory')
    p.add_argument('--profile',type=Path,default=ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json')
    p.add_argument('--support',action='append',help='Refresh only the named support profile; other fitted sources stay unchanged')
    a=p.parse_args()
    if not a.prepare:p.error('Use --prepare to refresh the imported source loops; build_bed_animation.py assembles the installed bank')
    profile=json.loads(a.profile.read_text())
    if a.support and not set(a.support)<={s['name']for s in profile['supportProfiles']}:p.error('Unknown support profile')
    prepare(profile,a.meshes,a.support)
