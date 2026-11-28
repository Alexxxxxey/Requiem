"""Native Head attachment parity and body-relative elbow direction.

An elbow hinge alone cannot detect an inverted upper-arm plane. Head-floor
checks are invalid if the offline mesh omits the native static Head node.
Use the rejected v3 bank and its translation-only head as negative controls.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import numpy as np
from bake_furniture_contacts import rig_fk
from bed_sleep_study import attach_head,ContactSkin
from build_offhand_throw_animation import node_transform_offset
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]


def native_matrix(path):
    data=path.read_bytes();offset=node_transform_offset(data,'Head');v=struct.unpack_from('<13f',data,offset);matrix=np.eye(4)
    matrix[:3,:3]=np.array(v[3:12]).reshape(3,3)*v[12];matrix[:3,3]=v[:3]
    return matrix,hashlib.sha256(data).hexdigest()


def audit(assets,native_skeletons,rejected=None):
    ref=json.loads((ROOT/'docs/assets/sleep_motion_20261120/head_support_reference.json').read_text());native=[]
    for rig,row in ref['attachments'].items():
        actual,digest=native_matrix(native_skeletons/(rig+'.nif'))
        assert digest==row['sha256'] and np.allclose(actual,row['local'],atol=1e-7)
        native.append(dict(rig=rig,source_sha256=digest,attachment_node='Head',parent='Bip01 Head',native_matrix_matches=True))
    body=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text());bones=body['bones'];bind={n:np.array(b['world'])for n,b in bones.items()};fk=rig_fk(bones)
    ch,keys,at=sampler((assets/'xbase_anim/requiem_bed.kf').read_bytes());rows=[]
    for side in ['south','north']:
        for suffix in ['','sleep2']:
            group='requiembed'+side+suffix;a,b=[keys[group+': '+k]for k in ['start','loop start']];head_error=0;face_dots=[];elbows=[]
            for sex in ['f','m']:
                with_head=attach_head(body,ref,sex);mesh=with_head['meshes'][-1];sk=ContactSkin([mesh],bind);raw=np.concatenate([p['vertices']for h in ref['heads']if h['sex']==sex for p in h['parts']]);points=np.c_[raw,np.ones(len(raw))]
                for t in np.linspace(a,b,33):
                    w=fk({n:[at(n,c,t)for c in [0,1]]for n in ch});expected=(points@(w['Bip01 Head']@np.array(ref['attachments']['xbase_anim']['local'])).T)[:,:3]
                    head_error=max(head_error,float(np.abs(sk(w)-expected).max()))
                    face=w['Bip01 Head'][:3,:3]@np.array(ref['attachments']['xbase_anim']['local'])[:3,:3]@np.array([0.,-1.,0.]);front=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T@np.array([0.,1.,0.]);face_dots.append(float(face@front))
            for t in np.linspace(a+2.85,a+3.4,18):
                w=fk({n:[at(n,c,t)for c in [0,1]]for n in ch});frame=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T
                for arm in ['L','R']:
                    outward=frame@np.array([-1. if arm=='L'else 1.,0.,0.]);elbows.append(float((w['Bip01 '+arm+' Forearm'][:3,3]-w['Bip01 '+arm+' UpperArm'][:3,3])@outward))
            row=dict(group=group,max_native_head_vertex_error=head_error,min_head_front_alignment=min(face_dots),minimum_outward_elbow_units=min(elbows))
            assert head_error<1e-5 and min(face_dots)>0 and min(elbows)>3,row
            rows.append(row)
    negative={}
    # Reconstruct the old preview attachment independently of its old renderer.
    raw=np.concatenate([p['vertices']for h in ref['heads']if h['sex']=='f'for p in h['parts']]);old=raw+bind['Bip01 Head'][:3,3];actual=np.c_[raw,np.ones(len(raw))]@(bind['Bip01 Head']@np.array(ref['attachments']['xbase_anim']['local'])).T
    negative['legacy_translation_only_max_vertex_error']=float(np.max(np.linalg.norm(old-actual[:,:3],axis=1)));assert negative['legacy_translation_only_max_vertex_error']>5
    if rejected:
        oc,ok,oa=sampler((rejected/'xbase_anim/requiem_bed.kf').read_bytes());values=[]
        for group in ['requiembedsouth','requiembedsouthsleep2']:
            for t in np.linspace(ok[group+': start']+2.85,ok[group+': start']+3.4,18):
                w=fk({n:[oa(n,c,t)for c in [0,1]]for n in oc});out=w['Bip01 Spine2'][:3,:3]@bind['Bip01 Spine2'][:3,:3].T@np.array([1.,0.,0.]);values.append(float((w['Bip01 R Forearm'][:3,3]-w['Bip01 R UpperArm'][:3,3])@out))
        negative['rejected_v3_minimum_right_elbow_outward_units']=min(values);assert min(values)<1
    return dict(scope=__doc__,native_attachments=native,cases=rows,negative_controls=negative)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--native-skeletons',type=Path,required=True);p.add_argument('--rejected-assets',type=Path);p.add_argument('--report',type=Path,required=True);a=p.parse_args();result=audit(a.assets,a.native_skeletons,a.rejected_assets);a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
