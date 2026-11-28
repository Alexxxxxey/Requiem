"""Regress full Robert skin against the actual reported Eight Plates tables.

Uses real render triangles, both native sides and ordinary male/female bodies.
This is bounded offline contact verification; native owner/appearance is separate.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np

from chair_side_study import ROOT, extract_group
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from test_kimodo_run_animation import world_pose, intersecting_triangles
from test_requiem_cities_placements import Scene


def audit(bank, scene, frame_count, stop_on_failure=False, obstacle='table'):
    # Both ends of the round dining table reported in screenshots256/257.
    cases = [(0xdcb5,0xdcad), (0xdcb4,0xdcad)]
    bodies = [('male',ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json',1.),
              ('female',ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json',.9)]
    result = []
    for sex, path, width in bodies:
        body = json.loads(path.read_text());rig=body['bones']
        bind={n:np.array(b['world']) for n,b in rig.items()};inv={n:np.linalg.inv(b) for n,b in bind.items()}
        meshes=[];labels=[]
        for row in body['meshes']:
            if obstacle=='chair' and not any(n in row['name'] for n in ['Upper Leg','Knee','Ankle','Foot']): continue
            v=np.array(row['vertices']);f=np.array(row['faces'])
            meshes.append((row,np.column_stack([v,np.ones(len(v))]),f))
            labels.extend([row['name']]*len(f))
        labels=np.array(labels)
        for side in ['right','left']:
            group='requiemchair'+side+'35';kf=read_kf(extract_group(bank,group))
            channels,keys=tracks(kf),animation_keys(kf)
            a,b,stop=[keys[group+': '+key]for key in ['loop start','loop stop','stop']]
            stamps=sorted(set(np.linspace(0,a,frame_count).tolist()+[(a+b)/2]
                              +np.linspace(b,stop,frame_count).tolist()))
            prepared=[]
            for chair,table in cases:
                if obstacle=='chair': table=chair
                x,y,z,_,_,rz=scene.pose(chair)
                c,s=math.cos(rz),math.sin(rz);rotation=np.array([[c,s,0],[-s,c,0],[0,0,1]])
                seat=np.array([x,y,z])+rotation@np.array([0,-5,-3])
                front=rotation@np.array([0,-1,0]);yaw=math.atan2(front[0],front[1])
                c,s=math.cos(yaw),math.sin(yaw);facing=np.array([[c,s,0],[-s,c,0],[0,0,1]])
                anchor=seat+front*14*width
                table_world=np.concatenate([v[f]for v,f in scene.transformed(table)])
                # Dunmer male/female height1; horizontal scale1/.9. This is
                # the same seat-root and race-width contract as chair_motion.
                table_local=(table_world-anchor)@facing/np.array([width,width,1.])
                prepared.append((chair,table,table_local,table_local.min(axis=(0,1)),table_local.max(axis=(0,1))))
            failures={chair:[] for chair,_,_,_,_ in prepared};counts={chair:0 for chair,_,_,_,_ in prepared}
            for stamp in stamps:
                world=world_pose(channels,stamp,rig,bind);triangles=[]
                for row,v,f in meshes:
                    posed=np.zeros((len(v),3))
                    for n,weights in row['weights'].items():
                        e=np.array(weights);idx=e[:,0].astype(int)
                        posed[idx]+=(v[idx]@(world[n]@inv[n]).T)[:,:3]*e[:,1,None]
                    triangles.append(posed[f])
                body_tri=np.concatenate(triangles)
                for chair,table,table_tri,lo,hi in prepared:
                    if stop_on_failure and failures[chair]: continue
                    counts[chair]+=1
                    possible=((body_tri.min(axis=1)<=hi+1e-6)&(body_tri.max(axis=1)>=lo-1e-6)).all(axis=1)
                    ids=np.flatnonzero(possible)
                    hits=intersecting_triangles(body_tri[ids],table_tri) if len(ids) else []
                    if hits:
                        failures[chair].append(dict(time=float(stamp),phase='entry' if stamp<a else 'rise' if stamp>=b else 'seated',
                            meshes=sorted(set(labels[ids[i]]for i,j in hits)),pairs=len(hits)))
            for chair,table,_,_,_ in prepared:
                row=dict(body=sex,body_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),race_height=1.,race_width=width,
                         side=side,chair=hex(chair),table=hex(table),sampled_poses=counts[chair],
                         intersecting_poses=len(failures[chair]),failures=failures[chair][:12])
                if obstacle=='chair': row['failures']=failures[chair]
                result.append(row)
                print(sex,side,hex(chair),'intersection poses',len(failures[chair]),flush=True)
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--before',type=Path);p.add_argument('--after',type=Path,required=True)
    p.add_argument('--before-plugin',type=Path,help='Preserved pre-fix placements for the negative control')
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon')
    p.add_argument('--cache',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--obstacle',choices=['table','chair'],default='table')
    p.add_argument('--frames',type=int,default=61);a=p.parse_args();a.cache.mkdir(parents=True,exist_ok=True)
    scene=Scene(a.config,a.plugin,a.cache)
    report=dict(scope='Exact ordinary Robert skin/'+a.obstacle+' triangle SAT, two real placed chairs; legs only against chair; no clothing/head/native certification',
                plugin_sha256=hashlib.sha256(a.plugin.read_bytes()).hexdigest(),before=[],after=[])
    if a.before:
        before_scene=Scene(a.config,a.before_plugin,a.cache) if a.before_plugin else scene
        report['before']=audit(a.before.read_bytes(),before_scene,a.frames,True,a.obstacle)
        assert any(row['intersecting_poses'] for row in report['before']),'negative control did not reproduce the reported defect'
    report['after']=audit(a.after.read_bytes(),scene,a.frames,False,a.obstacle)
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n')
    assert not any(row['intersecting_poses']for row in report['after']),'furniture/body intersection remains; see receipt'
    print('PASS: corrected entry/seated/rise clears actual '+a.obstacle)
