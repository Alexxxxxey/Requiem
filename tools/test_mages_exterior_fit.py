"""Check the built Mages envelope, entrance, street graph and shared lane.

Reads the requested addon and its winning meshes. Native walking and appearance
remain separate acceptance evidence; dependencies are never modified.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import tempfile

import numpy as np

from audit_balmora_building_fit import Audit,exterior,rotation,structural,terrain,vertical
from build_property_catalog import records
from build_requiem_cities_side_room import surfaces
from test_requiem_cities_placements import Scene,crossings,edges
from test_mages_open_stairs import inspect as inspect_stairs
from test_fighters_exterior_fit import inspect as inspect_fighters
import requiem_cities_mages_guild as mages


def inspect(config,cache,plugin):
    assert plugin.name=='Requiem_Cities.omwaddon'
    bound=cache/'fit-artifact.cfg'
    bound.write_text(config.read_text()+f'\ndata="{plugin.parent.resolve()}"\n')
    a=Audit(bound,cache/'assets');result=a.run(32,[mages.GUILD.lower()]);row=result['cells'][0]
    assert 'error'not in row,row
    assert len(row['floors'])==4 and row['roofMissSamples']==row['roofHighSamples']==0,row
    by={r['refId']:r for refs in a.groups.values()for r in refs}
    shell=by['morrowind.esm:004a5a'];body=a.tris(shell)
    rot=np.array(row['registration']['rotation']);offset=np.array(row['registration']['offset']);dz=row['registration']['dz']
    vertices=np.unique(np.round(np.concatenate([v for r in a.groups[mages.GUILD.lower()]
        if structural(a.objects.get(r['recordId'],{}))for _,v,_ in a.placed(r)]),4),axis=0)
    xy=vertices[:,:2]@rot.T+offset;roof=vertical(body,xy,np.full(len(xy),-1e6),True)
    assert np.isfinite(roof).all(),('architecture outside exterior',vertices[~np.isfinite(roof)][:10].tolist())
    assert np.all(vertices[:,2]+dz<=roof+.1),('architecture above roof',float(np.max(vertices[:,2]+dz-roof)))

    # The advanced native leaf must still open into an actual shell reveal.
    door=by['morrowind.esm:00a0bb'];inside=by['morrowind.esm:00a3b6']
    centre,along,foot=a.door(door);normal=np.array([-along[1],along[0]])
    if normal@(np.array(inside['destinationPosition'][:2])-centre[:2])>0:normal=-normal
    height=a.tris(door)[:,:,2].max()-foot;rays=[]
    for x in (-24,0,24):
        for fraction in (.2,.5,.8):
            q=centre[:2]+along*x
            rays.append((np.r_[q-normal*100,foot+height*fraction],np.r_[q+normal*96,foot+height*fraction]))
    root=rotation(shell['position']);model=plugin.parent/'meshes'/mages.SHELL_MESH.replace('\\','/')
    source=list(surfaces(model,allow_untextured=True))
    solid=np.concatenate([v[f,:3]for t,v,f in source if t is None])
    glass=np.concatenate([v[:,:3]for t,v,_ in source if t and 'glass'in t.lower()])
    old_window=(glass[:,0]>=480)&(glass[:,0]<=575)&(glass[:,1]<-545)&(glass[:,1]>-600)&(glass[:,2]>20)&(glass[:,2]<200)
    assert not old_window.any(),'Retired parent window protrudes through the curved bay'
    solid=solid@root.T+shell['position'][:3]
    for label,tris in (('visible',body),('collision',solid)):
        assert not len(crossings(rays,tris)),('entrance reveal obstructed',label)

    # Check every street node and every link against the actual new body.
    graph_nodes=0;graph_samples=0
    for k,f,_ in records(plugin):
        if k!='PGRD':continue
        d=dict(f)
        if d.get('NAME')!=b'Balmora\0'or struct.unpack_from('<ii',d['DATA'])!=(-3,-2):continue
        nodes=list(struct.iter_unpack('<iiiBBH',d['PGRP']));stream=iter(x[0]for x in struct.iter_unpack('<I',d['PGRC']))
        links=[[next(stream)for _ in range(n[4])]for n in nodes]
        world=np.array([n[:3]for n in nodes],float)+[-3*8192,-2*8192,0]
        assert not np.isfinite(vertical(body,world[:,:2],world[:,2]+1,True)).any(),'street nodes under exterior'
        points=[]
        for i,js in enumerate(links):
            for j in js:
                if j<=i:continue
                assert i in links[j],('asymmetric street edge',i,j)
                count=max(2,int(np.linalg.norm(world[i,:2]-world[j,:2])/32)+2)
                points.extend(np.linspace(world[i,:2],world[j,:2],count))
        xy=np.array(points);ground=terrain(a.lands,xy);covered=vertical(body,xy,ground+1,True)
        assert not np.isfinite(covered).any(),('street edge under exterior',xy[np.isfinite(covered)][:10].tolist())
        graph_nodes=len(nodes);graph_samples=len(points)
    assert graph_nodes and graph_samples

    # No newly enlarged wall/roof/footing may cross another building.
    lo,hi=body.reshape(-1,3).min(0),body.reshape(-1,3).max(0);pairs=0
    for refs in a.groups.values():
        for r in refs:
            if r['refId']==shell['refId']or not exterior(a.objects.get(r['recordId'],{})):continue
            other=a.tris(r);ol,oh=other.reshape(-1,3).min(0),other.reshape(-1,3).max(0)
            if not((hi>=ol)&(oh>=lo)).all():continue
            b=body[(body.max(1)>=ol).all(1)&(body.min(1)<=oh).all(1)]
            t=other[(other.max(1)>=lo).all(1)&(other.min(1)<=hi).all(1)]
            assert not len(crossings(edges(b),t))and not len(crossings(edges(t),b)),('neighbour intersection',r['refId'])
            pairs+=1
    scene=Scene(config,plugin,cache/'scene',mages.GUILD);stairs=inspect_stairs(scene)
    shared=cache/'shared';shared.mkdir();fighter=inspect_fighters(bound,shared,plugin)
    return dict(status='TESTED geometry only',floorSamples=sum(f['samples']for f in row['floors']),
        architectureVertices=len(vertices),outside=0,aboveRoof=0,entryRenderCollisionChecks=2*len(rays),
        streetNodes=graph_nodes,streetEdgeSamples=graph_samples,neighbourCrossingPairs=pairs,retiredWindowVertices=0,
        minimumAlleyWidth=fighter['minimumAlleyWidth'],minimumStandingAlleyWidth=fighter['minimumStandingAlleyWidth'],
        stairs=stairs,fightersEnvelope='PASS',nativeWalking='separate evidence',
        selectedPlugin={'path':str(plugin.resolve()),'sha256':hashlib.sha256(plugin.read_bytes()).hexdigest()},
        sourceConfig={'path':str(config.resolve()),'sha256':hashlib.sha256(config.read_bytes()).hexdigest()},
        content=result['content'],assets={**result['assets'],**fighter['assets']})


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    ap.add_argument('--plugin',type=Path,default=Path(__file__).resolve().parents[1]/'optional/requiem_cities/Requiem_Cities.omwaddon')
    ap.add_argument('--receipt',type=Path);args=ap.parse_args()
    with tempfile.TemporaryDirectory(prefix='mages-fit-check-')as tmp:
        r=inspect(args.config,Path(tmp),args.plugin)
    if args.receipt:args.receipt.write_text(json.dumps(r,indent=2)+'\n')
    print({k:v for k,v in r.items()if k not in('assets','content')})


if __name__=='__main__':main()
