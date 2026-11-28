"""Read-only integrated Fighters fit/entry/alley regression on winning geometry.

This checks the actual built plugin and meshes, not generator constants alone.
Native full-size walking and appearance remain separate acceptance evidence.
"""
import argparse
import hashlib
import json
import struct
from pathlib import Path
import tempfile

import numpy as np

from audit_balmora_building_fit import Audit, rotation, section, structural, terrain, vertical
from test_requiem_cities_placements import Scene, crossings
from test_mages_open_stairs import mesh
from build_property_catalog import records
import requiem_cities_fighters_guild as fighters


def inspect(config, cache, plugin):
    assert plugin.name=='Requiem_Cities.omwaddon','Use the canonical built addon filename'
    # Pin record AND mesh resolution to the requested artifact. A staged
    # --plugin must never silently be checked against the active old exterior.
    audit_config=cache/'fit-artifact.cfg'
    audit_config.write_text(config.read_text()+f'\ndata="{plugin.parent.resolve()}"\n')
    a=Audit(audit_config,cache)
    result=a.run(32,[fighters.GUILD.lower()])
    assert len(result['cells'])==1
    row=result['cells'][0]
    assert 'error'not in row,row
    assert len(row['floors'])==4
    assert row['roofMissSamples']==row['roofHighSamples']==0,row
    by={r['refId']:r for rows in a.groups.values()for r in rows}
    shell=by['morrowind.esm:001ae3'];body=a.tris(shell)
    rot=np.array(row['registration']['rotation']);offset=np.array(row['registration']['offset']);dz=row['registration']['dz']
    # Check the entire visible architectural vertex envelope as well as floor
    # samples, including the new corner, posts and complete stair enclosures.
    vertices=np.concatenate([v for ref in a.groups[fighters.GUILD.lower()]
        if structural(a.objects.get(ref['recordId'],{}))
        for _,v,_ in a.placed(ref)])
    vertices=np.unique(np.round(vertices,4),axis=0)
    xy=vertices[:,:2]@rot.T+offset
    roof=vertical(body,xy,np.full(len(xy),-100000.),True)
    assert np.isfinite(roof).all(),('architectural vertices outside shell',vertices[~np.isfinite(roof)][:10].tolist())
    assert np.all(vertices[:,2]+dz<=roof+.1),('architecture above roof',float(np.max(vertices[:,2]+dz-roof)))

    scene=Scene(config,plugin,cache/'scene',fighters.GUILD)
    ids=[i for i in scene.live if scene.kind(i)=='STAT' and
         (scene.name(i).startswith('in_hlaalu_') or scene.name(i)in(fighters.ENTRY_CORNER,fighters.WALL_POST))]
    entry_checks=0
    for collision in (False,True):
        triangles=np.concatenate([mesh(scene,i,collision)for i in ids])
        for y in (-88,-64,-40):
            for z in (-90,-24,48):
                assert not len(crossings([(np.array([128,y,z]),np.array([220,y,z]))],triangles)),('entry blocked',collision,y,z)
                entry_checks+=1
        for x in (212,296,380):
            for z in (-72,24,72):
                assert len(crossings([(np.array([x,-140,z]),np.array([x,-224,z]))],triangles)),('corner side hole',collision,x,z)
                entry_checks+=1
        for z in (-90,-24,48):
            assert len(crossings([(np.array([128,192,z]),np.array([220,192,z]))],triangles)),('old entry remains open',collision,z)
            entry_checks+=1

    # The lane must fit a full56-unit actor across the terrain-following body
    # height; roof-only bounding rectangles cannot establish this clearance.
    root_rot=rotation(shell['position'])
    local=(body-shell['position'][:3])@root_rot
    mage=(a.tris(by['morrowind.esm:004a5a'])-shell['position'][:3])@root_rot
    gaps=[];standing=[]
    for y in np.linspace(-440,230,24):
        world=np.array([[423.,y]])@root_rot[:2,:2].T+np.array(shell['position'][:2])
        ground=float(terrain(a.lands,world)[0])-shell['position'][2]
        left=[];right=[]
        for height in (20,60,100,140,180):
            borders=[]
            for triangles,upper in ((local,True),(mage,False)):
                hits=[]
                for u,v in section(triangles,ground+height):
                    if (u[1]<=y<v[1])or(v[1]<=y<u[1]):
                        hits.append(u[0]+(v[0]-u[0])*(y-u[1])/(v[1]-u[1]))
                if hits:borders.append(max(hits)if upper else min(hits))
            if len(borders)==2:
                gaps.append(float(borders[1]-borders[0]))
                left.append(float(borders[0]));right.append(float(borders[1]))
        if left:standing.append(min(right)-max(left))
    assert gaps and min(gaps)>=56,('alley narrowed below full actor',min(gaps))
    assert standing and min(standing)>=56,('standing actor envelope narrowed',min(standing))
    graph_checks=0
    for kind,fields,_ in records(plugin):
        if kind!='PGRD':continue
        d=dict(fields);name=d['NAME'].rstrip(b'\0').decode('cp1251')
        if 'PGRP'not in d:continue
        pts=list(struct.iter_unpack('<iiiBBH',d['PGRP']))
        if name==fighters.GUILD:
            for n in pts:
                if n[2]!=-123:continue
                for i in (0x3600,0x916):
                    v=scene.verts(i);lo,hi=v.min(0),v.max(0)
                    assert not (lo[0]-28<n[0]<hi[0]+28 and lo[1]-28<n[1]<hi[1]+28),('pathgrid inside writing group',n,i)
                    graph_checks+=1
        elif name.lower()=='balmora'and struct.unpack_from('<ii',d['DATA'])==(-3,-2):
            world=np.array([p[:3]for p in pts],float)+np.array([-3*8192,-2*8192,0])
            covered=vertical(body,world[:,:2],world[:,2]+1,True)
            assert not np.isfinite(covered).any(),('street nodes under guild',world[np.isfinite(covered)][:8].tolist())
            graph_checks+=len(pts)
    return dict(status='TESTED geometry only',floorSamples=sum(f['samples']for f in row['floors']),
        architectureVertices=len(vertices),outside=0,aboveRoof=0,
        entryRenderCollisionChecks=entry_checks,alleySamples=len(gaps),minimumAlleyWidth=min(gaps),
        minimumStandingAlleyWidth=min(standing),
        pathgridClearanceChecks=graph_checks,
        selectedPlugin={'path':str(plugin.resolve()),'sha256':hashlib.sha256(plugin.read_bytes()).hexdigest()},
        sourceConfig={'path':str(config.resolve()),'sha256':hashlib.sha256(config.read_bytes()).hexdigest()},
        nativeWalking='separate evidence',content=result['content'],assets=result['assets'])


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    ap.add_argument('--plugin',type=Path,default=Path(__file__).resolve().parents[1]/'optional/requiem_cities/Requiem_Cities.omwaddon')
    ap.add_argument('--receipt',type=Path)
    args=ap.parse_args()
    with tempfile.TemporaryDirectory(prefix='fighters-fit-check-') as tmp:
        result=inspect(args.config,Path(tmp),args.plugin)
    if args.receipt:args.receipt.write_text(json.dumps(result,indent=2)+'\n')
    print({k:v for k,v in result.items()if k not in ('content','assets')})


if __name__=='__main__':main()
