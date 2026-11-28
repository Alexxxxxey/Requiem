"""Actual Robert skin self/contact checks for the new bed transitions.

The flat mattress fixture is a bounded authoring test, not all placed beds.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from bed_sleep_study import skin,attach_head
from test_kimodo_run_animation import intersecting_triangles
from test_sleep_variants import sampler
from bake_furniture_contacts import rig_fk
ROOT=Path(__file__).resolve().parents[1]

def audit(assets,sexes,frames,families=('bed',),support_offset=0):
    # active_com_bed_03 mattress minus its measured owner anchor (24,0).
    v=np.array([[-61,-35,-12],[110,-35,-12],[110,35,-12],[-61,35,-12],[-61,-35,0],[110,-35,0],[110,35,0],[-61,35,0]])
    f=np.array([[0,2,1],[0,3,2],[4,5,6],[4,6,7],[0,1,5],[0,5,4],[1,2,6],[1,6,5],[2,3,7],[2,7,6],[3,0,4],[3,4,7]])
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text());v[:,2]-=cfg['nativeGroundOffsetUnits']
    mattress=v[f];result=[]
    bank=(assets/'xbase_anim/requiem_bed.kf').read_bytes();ch,keys,at=sampler(bank)
    for sex in sexes:
        path=ROOT/('docs/assets/run_baseline_robert_20261119/male_body.json'if sex=='male'else'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')
        body=attach_head(json.loads(path.read_text()),json.loads((ROOT/'docs/assets/sleep_motion_20261120/head_support_reference.json').read_text()),'m'if sex=='male'else'f');rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
        for side in [kind+direction for kind in families for direction in ['south','north']]:
            for suffix in ['','sleep2','pillow','sleep2pillow']:
                if support_offset and 'pillow'not in suffix:continue
                group='requiem'+side+suffix+('up'+str(support_offset)if support_offset else'');start=keys[group+': start'];entry=keys[group+': loop start']-start;end=keys[group+': loop stop']-start
                contact_triangles=mattress
                if 'pillow'in suffix:
                    pillow=cfg['supportProfiles'][1]['pillow'];lo,hi=np.array(pillow['bounds']);tl,th=np.array(pillow['topBounds']);z=-cfg['nativeGroundOffsetUnits']
                    cushion=np.array([[lo[0],lo[1],z],[hi[0],lo[1],z],[hi[0],hi[1],z],[lo[0],hi[1],z],[tl[0],tl[1],z+pillow['height']],[th[0],tl[1],z+pillow['height']],[th[0],th[1],z+pillow['height']],[tl[0],th[1],z+pillow['height']]])
                    contact_triangles=np.concatenate([mattress,cushion[f]])
                contact_triangles=contact_triangles+np.array([0,0,support_offset])
                mattress_hits=[];leg_hits=[];minimum=1e9
                for stamp in sorted(set(np.linspace(0,entry,frames).tolist()+np.linspace(entry,end,25).tolist())):
                    w=fk({n:[at(n,c,start+stamp)for c in [0,1]]for n in ch});tri=[];left=[];right=[]
                    for row in body['meshes']:
                        vv=np.column_stack([row['vertices'],np.ones(len(row['vertices']))]);ff=np.array(row['faces']);posed=np.zeros((len(vv),3))
                        for n,weights in row['weights'].items():
                            e=np.array(weights);ids=e[:,0].astype(int);posed[ids]+=(vv[ids]@(w[n]@np.linalg.inv(bind[n])).T)[:,:3]*e[:,1,None]
                        tri.append(posed[ff])
                        if any(n in row['name']for n in ['Upper Leg','Knee','Ankle','Foot']):
                            m=vv[:,0]<0;left.append(posed[ff[m[ff].all(axis=1)]]);right.append(posed[ff[(~m[ff]).all(axis=1)]])
                    pairs=intersecting_triangles(np.concatenate(tri),contact_triangles*np.array([-1,1,1])if side.endswith('north')else contact_triangles)
                    if pairs:mattress_hits.append({'time':float(stamp),'pairs':len(pairs)})
                    pairs=intersecting_triangles(np.concatenate(left),np.concatenate(right))
                    if pairs:leg_hits.append({'time':float(stamp),'pairs':len(pairs)})
                row=dict(body=sex,group=group,mattress_intersections=mattress_hits,leg_self_intersections=leg_hits);result.append(row)
                print(sex,group,'mattress',len(mattress_hits),'legs',len(leg_hits),flush=True)
    return result
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--report',type=Path,required=True);p.add_argument('--body',action='append',choices=['male','female']);p.add_argument('--frames',type=int,default=73);p.add_argument('--support-offset',type=int,default=0);p.add_argument('--family',action='append',choices=['bed','ground','highbed','climbbed']);a=p.parse_args();rows=audit(a.assets,a.body or['male','female'],a.frames,a.family or['bed'],a.support_offset);a.report.write_text(json.dumps(rows,indent=2)+'\n');assert not any(r['mattress_intersections']or r['leg_self_intersections']for r in rows),'contact defect remains; see report'
