"""Check the 3×1 guest room boundary, open stair port and preserved personal chest."""
import argparse,json
from pathlib import Path
import numpy as np
from build_requiem_cities_eight_plates import ray
from test_cities_interior_refit import Scene
from requiem_cities_lucky_study import angled,HOST
ROOT=Path(__file__).resolve().parents[1]

def check(s):
    assert 0x2485 not in s.live and 0x2704 not in s.live
    architecture=np.concatenate([v[f]for i in s.live if s.kind(i)=='STAT'and s.name(i).startswith(('in_hlaalu_','rqcity_lucky_lockup_hall'))for v,f in s.transformed(i)])
    probes=0
    def passage(a,b,blocked):
        nonlocal probes
        a,b=np.asarray(a),np.asarray(b);d=b-a;hits=ray(architecture,a,d/np.linalg.norm(d));near=[h for h in hits if h[0]<np.linalg.norm(d)]
        assert bool(near)==blocked,('blocked opening'if not blocked else'open bedroom boundary',a.tolist(),b.tolist(),near[:2]);probes+=1
    for x in(470,534.5,599):
        for z in(322,390,450):passage((x,220,z),(x,170,z),False)
    # The former cross-wall is open; the complete rear bay closes on the hall side.
    for z in(326,400):
        for u in(-.75,-.5,-.25):passage((*angled(u,-.12),z),(*angled(u,.12),z),False)
        for v in(-.75,-.5,-.25):passage((*angled(-.12,v),z),(*angled(.12,v),z),True)
    for i in(0xa4a9,0x2490):
        assert s.live[i]['BNAM'].lower()==b'rent_balmora_lucky\0'
        assert s.live[i]['ANAM'].rstrip(b'\0').decode()==HOST
    assert s.pose(0xa4a3)[:3]==(740,360,529.5)and s.live[0xa4a3]['ANAM'].rstrip(b'\0').decode()==HOST
    assert not any(t=='NPCO'for t,v in s.defs[s.name(0xa4a3)][1])
    assert 0x24b0 not in s.live
    return dict(architecturalSightlines=probes,guestBeds=2,sharedRentalPermission=True,openStairPort=True,nativePersonalChestPreserved=True)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg');p.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon');p.add_argument('--cache',type=Path,required=True);p.add_argument('--receipt',type=Path);a=p.parse_args();r=check(Scene(a.config,a.plugin,a.cache,cell='Balmora, Lucky Lockup'));print('PASS',r)
    if a.receipt:a.receipt.write_text(json.dumps(r,indent=2)+'\n')
if __name__=='__main__':main()
