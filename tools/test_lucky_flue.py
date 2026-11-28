"""Keep Lucky's restored chimney at the rear wall rather than in the upper aisle.

The user explicitly accepts its existing timber overlap. This check does not
certify a timber opening or a newly built hearth-neck join.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import numpy as np
from build_requiem_cities_side_room import surfaces
from test_cities_interior_refit import Scene
from requiem_cities_lucky_study import FLOOR,MESH,SHELL_MESH,straight

ROOT=Path(__file__).resolve().parents[1]

def check(scene):
    x,y=straight(.88,-1);lo=np.array((x-18,y-39,FLOOR));hi=np.array((x+18,y-8,3*FLOOR-10))
    path=scene.roots[-1]/'meshes'/MESH.replace('\\','/')
    counts=[]
    for collision in(False,True):
        tris=np.concatenate([v[f,:3]for tex,v,f in surfaces(path)if(tex is None)==collision])
        selected=tris[(tris.min(1)>=lo-.002).all(1)&(tris.max(1)<=hi+.002).all(1)]
        assert len(selected)==12,('missing rear-wall chase',collision,len(selected))
        assert np.allclose(selected.min((0,1)),lo,atol=.002)and np.allclose(selected.max((0,1)),hi,atol=.002)
        _,weld=np.unique(np.round(selected.reshape(-1,3),3),axis=0,return_inverse=True)
        directed=Counter((int(a),int(b))for f in weld.reshape(-1,3)for a,b in zip(f,np.roll(f,-1)))
        assert all(n==1 and directed[(b,a)]==1 for(a,b),n in directed.items()),('open/inverted chase',collision)
        counts.append(len(selected))
    exterior=scene.roots[-1]/'meshes'/SHELL_MESH.replace('\\','/')
    v=np.concatenate([v[:,:3]for tex,v,f in surfaces(exterior)if tex]);cap=v[v[:,2]>v[:,2].max()-.002];axis=(cap[:,:2].min(0)+cap[:,:2].max(0))/2
    assert (axis>lo[:2]).all()and(axis<hi[:2]).all(),('outlet outside rear-wall chase',axis)
    return dict(layout='restored rear-wall square chase',renderTriangles=counts[0],collisionTriangles=counts[1],bounds=[lo.tolist(),hi.tolist()],roofAxis=axis.tolist(),timberClearanceRequired=False)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg');p.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon');p.add_argument('--cache',type=Path,required=True);p.add_argument('--receipt',type=Path);a=p.parse_args();r=check(Scene(a.config,a.plugin,a.cache,cell='Balmora, Lucky Lockup'));print('PASS',r)
    if a.receipt:a.receipt.write_text(json.dumps(r,indent=2)+'\n')
if __name__=='__main__':main()
