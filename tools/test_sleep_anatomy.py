"""Check real-head pillow support and native elbow/knee hinge motion.

Offline original Robert geometry; this does not certify every head replacement,
placed bed, outfit, beast skin, or native animation-controller blend.
"""
import argparse,json
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from bake_furniture_contacts import rig_fk
from bed_sleep_study import attach_head,skin
from build_kimodo_run_animation import align
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]

def audit(assets):
    body=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text());ground_offset=cfg['nativeGroundOffsetUnits']
    reference=json.loads((ROOT/'docs/assets/sleep_motion_20261120/head_support_reference.json').read_text())
    rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
    ch,keys,at=sampler((assets/'xbase_anim/requiem_bed.kf').read_bytes());rows=[]
    for side in ['south','north']:
        for suffix in ['','sleep2']:
            group='requiembed'+side+suffix;start,a,b=[keys[group+': '+m]for m in ['start','loop start','loop stop']];head_gaps=[];floor=[];hinge_error=[];flexion=[]
            for t in np.linspace(a,b,31):
                p={n:[at(n,c,t)for c in (0,1)]for n in ch};w=fk(p)
                for sex in ['f','m']:
                    with_head=attach_head(body,reference,sex);head=with_head['meshes'][-1];temp=dict(with_head,meshes=[head]);verts=skin(w,temp,bind)
                    head_gaps.append(float(verts[:,2].min()+ground_offset))
                    center=w['Bip01 Head'][:3,3]*np.array([-1 if side=='north'else 1,1,1])
                    assert -61<center[0]<-19 and abs(center[1])<35,'head outside the measured painted pillow'
                floor.append(float(skin(w,body,bind)[:,2].min()+ground_offset))
            for t in np.linspace(start+.6,a,127):
                p={n:[at(n,c,t)for c in (0,1)]for n in ch}
                for s in ['L','R']:
                    for upper,lower,end in [('UpperArm','Forearm','Hand'),('Thigh','Calf','Foot')]:
                        u,l,e=['Bip01 '+s+' '+n for n in [upper,lower,end]]
                        direction=np.array(p[l][1]);direction/=np.linalg.norm(direction);tip=np.array(p[e][1]);tip/=np.linalg.norm(tip)
                        axis=bind[u][:3,:3].T@(np.array([0.,0.,-1 if s=='L'else 1])if end=='Hand'else np.array([-1.,0.,0.]))
                        axis-=direction*(axis@direction);axis/=np.linalg.norm(axis)
                        rest=bind[u][:3,:3].T@bind[l][:3,:3];straight=align(rest@tip,direction)@rest
                        rotation=Rotation.from_quat(np.array(p[l][0])[[1,2,3,0]]).as_matrix();v=Rotation.from_matrix(rotation@straight.T).as_rotvec()
                        hinge_error.append(float(np.linalg.norm(v-axis*(v@axis))));flexion.append(float(np.degrees(v@axis)))
            row=dict(group=group,head_support_gap_units=[min(head_gaps),max(head_gaps)],body_minimum_clearance=min(floor),max_off_axis_flexion_degrees=float(np.degrees(max(hinge_error))),signed_flexion_degrees=[min(flexion),max(flexion)],scope='Common bed 03 flat painted pillow; actual vanilla female/male head meshes on ordinary Robert')
            rows.append(row);print(row,flush=True)
    return rows
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--report',type=Path,required=True);a=p.parse_args();rows=audit(a.assets);a.report.write_text(json.dumps(rows,indent=2)+'\n')
    assert all(r['head_support_gap_units'][0]>=.2 and r['head_support_gap_units'][1]<2.1 and r['body_minimum_clearance']>=.1 for r in rows),'unsupported head/body contact'
    assert all(r['max_off_axis_flexion_degrees']<2 and r['signed_flexion_degrees'][0]>-3 and r['signed_flexion_degrees'][1]<170 for r in rows),'twisted/hyperextended elbow or knee'
