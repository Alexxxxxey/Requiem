"""Read-only frame audit of installed ordinary-bed entry, rest and rise.

Samples the actual KF including cyclic controller clocks, ordinary Robert
weights and native Head attachment. Reports measurements without declaring
anatomical acceptance. Optional NPZ inputs reuse the existing offline renderer.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from bed_sleep_study import attach_head,ContactSkin,skin_patch,support_gap
from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler
from build_bed_pillows import measured_profiles
from build_requiem_cities_side_room import surfaces
ROOT=Path(__file__).resolve().parents[1]


def thigh_twist(w,bind,side):
    """Signed axial turn relative to Pelvis, separate from femur swing."""
    upper,lower=['Bip01 '+side+' '+part for part in ['Thigh','Calf']]
    frame=bind['Bip01 Pelvis'][:3,:3]
    axis=frame.T@(bind[lower][:3,3]-bind[upper][:3,3]);axis/=np.linalg.norm(axis)
    delta=w['Bip01 Pelvis'][:3,:3].T@w[upper][:3,:3]@bind[upper][:3,:3].T@frame
    q=Rotation.from_matrix(delta).as_quat();angle=np.degrees(2*math.atan2(q[:3]@axis,q[3]))
    return float((angle+180)%360-180)


def audit(assets,out,start=3.2,end=6.4,fps=60,render_fps=30,variant=1,phase='entry',full_bed=False):
    out.mkdir(parents=True,exist_ok=True)
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())
    profile=next(p for p in cfg['supportProfiles']if p['name']=='lowpillow')
    bank=assets/'xbase_anim'/profile['bank'];raw=bank.read_bytes();ch,keys,at=sampler(raw)
    ref=json.loads((ROOT/cfg['headReference']).read_text());cases=[];body_references=[]
    bedpath=ROOT/'meshes/Requiem/furniture/beds/req_bed_pillow_com02.nif'
    row=measured_profiles()['requiem/furniture/beds/req_bed_pillow_com02.nif']['values'];x,y,z=row[:3]
    pillows=[]
    for tex,v,f in surfaces(bedpath,allow_untextured=True):
        if tex and 'pillow' in tex.lower():
            v=v[:,:3].copy();v[:,:2]=(v[:,:2]-[x,y])*-1;v[:,2]-=z
            pillows.append(dict(name='Actual integrated pillow',vertices=(v*.0125).tolist(),faces=f.tolist(),color=[.82,.77,.65,1]))
    # Surface names may use a generic fabric texture: appended geometry is last.
    if not pillows:
        _,v,f=list(surfaces(bedpath,allow_untextured=True))[-1];v=v[:,:3].copy();v[:,:2]=(v[:,:2]-[x,y])*-1;v[:,2]-=z
        pillows=[dict(name='Actual integrated pillow',vertices=(v*.0125).tolist(),faces=f.tolist(),color=[.82,.77,.65,1])]
    scene={'floorHeight':-.10,'boxes':[dict(name='Mattress bearing surface z=0',center=[.25,0,-.05],size=[2.45,1.05,.10],color=[.40,.28,.18,1])],'surfaces':pillows}
    if full_bed:
        scene=dict(floorHeight=(row[5]-z)*.0125,boxes=[],surfaces=[])
        for i,(tex,v,f)in enumerate(surfaces(bedpath,allow_untextured=True)):
            v=v[:,:3].copy();v[:,:2]=(v[:,:2]-[x,y])*-1;v[:,2]-=z
            cloth=tex and any(k in tex.lower()for k in ['fabric','pillow'])
            scene['surfaces'].append(dict(name='Actual bed surface '+str(i),vertices=(v*.0125).tolist(),faces=f.tolist(),color=[.75,.67,.56,1]if cloth else[.35,.23,.14,1]))
    for sex in ['female','male']:
        path=ROOT/('docs/assets/run_baseline_robert_20261119/male_body.json'if sex=='male'else'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')
        body_references.append(dict(sex=sex,path=str(path.relative_to(ROOT)),sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
        body=attach_head(json.loads(path.read_text()),ref,'m'if sex=='male'else'f');bones=body['bones'];bind={n:np.array(b['world'])for n,b in bones.items()};fk=rig_fk(bones)
        patches={k:ContactSkin([m for m in body['meshes']if k.lower()in m['name'].lower()],bind)for k in ['Groin','Chest','head support']}
        for side,negative in [('L',True),('R',False)]:
            for label,names in [('leg',['Upper Leg','Knee','Ankle','Foot']),('lower leg',['Ankle','Foot'])]:
                patches[label+' '+side]=ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in body['meshes']if any(k in m['name']for k in names)],bind)
            label='left'if side=='L'else'right'
            for part in ['Upper Arm','Forearm','Hand']:
                selected=[m for m in body['meshes']if label in m['name'].lower()and part.lower()in m['name'].lower()]
                if selected:patches[part+' '+side]=ContactSkin(selected,bind)
        full=ContactSkin(body['meshes'],bind);faces=np.concatenate([np.array(m['faces'])+sum(len(n['vertices'])for n in body['meshes'][:i])for i,m in enumerate(body['meshes'])])
        for side in ['south','north']:
            group='requiembed'+side+('sleep2'if variant==2 else'')+'lowpillow'
            s,a,b,e=[keys[group+': '+k]for k in ['start','loop start','loop stop','stop']];entry=a-s
            first,stop={'entry':(s,a),'rest':(a,b),'rise':(b,e)}[phase];duration=stop-first
            times=np.linspace(start,min(end,duration),round((min(end,duration)-start)*fps)+1)
            rows=[];prev=None;prevq=None;prevvelocity=None
            for stamp in times:
                pose={n:[at(n,c,first+stamp)for c in [0,1]]for n in ch};w=fk(pose)
                gaps={}
                for name,patch in patches.items():
                    v=patch(w);v[:,0]*=-1 if side=='north'else 1;v[:,2]+=cfg['nativeGroundOffsetUnits'];gaps[name]=float(support_gap(v,profile))
                joints={n:w[n][:3,3]for n in w};q={n:Rotation.from_matrix(w[n][:3,:3]).as_quat()for n in w};steps={};turns={};accel={}
                if prev is not None:
                    steps={n:float(np.linalg.norm(joints[n]-prev[n])*fps)for n in joints}
                    turns={n:float(np.degrees(2*math.acos(min(1,abs(q[n]@prevq[n]))))*fps)for n in q}
                    if prevvelocity is not None:accel={n:float(np.linalg.norm((joints[n]-prev[n])*fps-prevvelocity[n])*fps)for n in joints}
                    prevvelocity={n:(joints[n]-prev[n])*fps for n in joints}
                front=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T@np.array([0.,1.,0.])
                rows.append(dict(time=float(stamp),frame30=int(round(stamp*30)),gaps=gaps,chestAnteriorZ=float(front[2]),thighTwist={s:thigh_twist(w,bind,s)for s in ['L','R']},jointSpeed=steps,jointAngularSpeed=turns,jointAcceleration=accel,joints={n:v.tolist()for n,v in joints.items()}))
                prev,prevq=joints,q
            case=dict(sex=sex,group=group,phase=phase,entrySeconds=entry,frames=rows)
            case['peakAngularSpeed']=sorted([(r['jointAngularSpeed'][n],r['time'],n)for r in rows for n in r['jointAngularSpeed']if any(k in n for k in ['Forearm','Calf','Head','UpperArm','Thigh'])],reverse=True)[:12]
            cases.append(case)
            if side=='south':
                stamps=np.linspace(start,min(end,duration),round((min(end,duration)-start)*render_fps)+1);frames=[]
                for stamp in stamps:
                    w=fk({n:[at(n,c,first+stamp)for c in [0,1]]for n in ch});v=full(w);v[:,2]+=cfg['nativeGroundOffsetUnits'];frames.append(v*.0125)
                for view in ['front','top']:
                    dest=out/(sex+'_'+view);dest.mkdir(exist_ok=True)
                    np.savez_compressed(dest/'preview_mesh.npz',vertices=np.array(frames),faces=faces,native=np.array(True),native_view=np.array(view),study_scene=np.array(json.dumps(scene)))
                    (dest/'times.json').write_text(json.dumps(stamps.tolist()))
    bank_label=str(bank.relative_to(ROOT))if bank.is_relative_to(ROOT)else str(bank)
    report=dict(scope=__doc__,bank=bank_label,bankSha256=hashlib.sha256(raw).hexdigest(),bodyReferences=body_references,headReferenceSha256=hashlib.sha256((ROOT/cfg['headReference']).read_bytes()).hexdigest(),sampleFps=fps,renderFps=render_fps,start=start,end=end,variant=variant,phase=phase,cases=cases)
    (out/'audit.json').write_text(json.dumps(report,indent=2)+'\n')
    for c in cases:print(c['sex'],c['group'],len(c['frames']),'frames; largest turn rates',c['peakAngularSpeed'][:4],flush=True)


def audit_contacts(out,hand_pairs=False):
    """Nonadjacent forearm/torso/head and opposing-leg triangle crossings.

    No adjacent shoulder seams, palms or clothing-contact acceptance claim.
    Reports observed pairs rather than masking known defects with tolerances.
    """
    from test_kimodo_run_animation import intersecting_triangles
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())
    ref=json.loads((ROOT/cfg['headReference']).read_text());result=[]
    for sex in ['female','male']:
        path=ROOT/('docs/assets/run_baseline_robert_20261119/male_body.json'if sex=='male'else'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')
        body=attach_head(json.loads(path.read_text()),ref,'f'if sex=='female'else'm')
        npz=np.load(out/(sex+'_front')/'preview_mesh.npz')
        vertices=npz['vertices']*80
        groups={};index=0
        for mesh in body['meshes']:
            name=mesh['name'].lower();faces=np.array(mesh['faces'])+index
            index+=len(mesh['vertices'])
            selected=[('head','head support'in name),('neck','neck'in name),
                      ('chest','chest'in name),('groin','groin'in name),
                      ('L forearm','left'in name and 'forearm'in name),
                      ('R forearm','right'in name and 'forearm'in name),
                      ('L hand','left'in name and 'hand'in name),
                      ('R hand','right'in name and 'hand'in name)]
            for key,include in selected:
                if include:groups.setdefault(key,[]).append(faces)
            if any(part in name for part in ['upper leg','knee','ankle','foot']):
                for side,negative in [('L',True),('R',False)]:
                    mask=(np.array(mesh['vertices'])[:,0]<0)==negative
                    groups.setdefault(side+' leg',[]).append(faces[mask[np.array(mesh['faces'])].all(axis=1)])
        groups={key:np.concatenate(faces)for key,faces in groups.items()}
        times=json.loads((out/(sex+'_front')/'times.json').read_text())
        pairs=[('L forearm','head'),('R forearm','head'),
                    ('L forearm','neck'),('R forearm','neck'),
                    ('L forearm','chest'),('R forearm','chest'),('L leg','R leg')]
        if hand_pairs:pairs.extend([('L hand','R hand'),('L hand','chest'),('R hand','chest'),('L hand','groin'),('R hand','groin')])
        for a,b in pairs:
            rows=[]
            for i,points in enumerate(vertices):
                hits=intersecting_triangles(points[groups[a]],points[groups[b]])
                if hits:rows.append(dict(time=times[i],frame30=round(times[i]*30),trianglePairs=len(hits)))
            result.append(dict(sex=sex,pair=[a,b],intersections=rows))
            print(sex,a,b,'intersection frames',len(rows),rows[:3],flush=True)
    (out/'contacts.json').write_text(json.dumps(result,indent=2)+'\n')
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--output',type=Path,required=True);p.add_argument('--start',type=float,default=3.2);p.add_argument('--end',type=float,default=6.4);p.add_argument('--fps',type=int,default=60);p.add_argument('--render-fps',type=int,default=30)
    p.add_argument('--contacts-only',action='store_true',help='Check nonadjacent forearm/torso and opposing-leg crossings from the sampled NPZ')
    p.add_argument('--variant',type=int,choices=[1,2],default=1);p.add_argument('--phase',choices=['entry','rest','rise'],default='entry');p.add_argument('--full-bed',action='store_true',help='Render the actual bed frame and its measured room-floor height')
    a=p.parse_args()
    if a.contacts_only:audit_contacts(a.output)
    else:audit(a.assets,a.output,a.start,a.end,a.fps,a.render_fps,a.variant,a.phase,a.full_bed)
