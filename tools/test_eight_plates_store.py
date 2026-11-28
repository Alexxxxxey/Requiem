"""Check the bar-facing Eight Plates store and its closed former stair opening.

Uses actual shipped render/collision meshes. Native walking/visual acceptance
is separate; this check cannot certify a staircase from a centre-line ray.
"""
import argparse,json,math,struct
from pathlib import Path
import numpy as np
from build_requiem_cities_side_room import surfaces
from build_requiem_cities_eight_plates import ray
from test_requiem_cities_placements import Scene

ROOT=Path(__file__).resolve().parents[1]

def architecture(scene,physical):
    chunks=[]
    for i in scene.live:
        if not scene.name(i).startswith(('in_hlaalu_','rqcity_eight_plates_hall','rqcity_eight_plates_stair')):continue
        scene.model(i) # resolve/extract the same read-only native asset
        model=dict(scene.defs[scene.name(i)][1]).get('MODL',b'').rstrip(b'\0').decode('cp1251').replace('\\','/')
        path=next((root/'meshes'/model for root in reversed(scene.roots)if(root/'meshes'/model).is_file()),None)
        if path is None:path=scene.cache/scene.index[('meshes/'+model).replace('/','\\').lower()].split('\\')[-1]
        x,y,z,rx,ry,rz=scene.pose(i);assert abs(rx)+abs(ry)<1e-5
        c,s=math.cos(rz),math.sin(rz);rotation=np.array(((c,s,0),(-s,c,0),(0,0,1)))
        for tex,v,f in surfaces(path,allow_untextured=True):
            if (tex is None)==physical:chunks.append((v[:,:3]@rotation.T+[x,y,z])[f])
    return np.concatenate(chunks)

def check(scene):
    assert scene.name(0x2094)=='in_hlaalu_hallway_end'and scene.name(0x2095)=='in_hlaalu_hall_corner_01'
    count=0
    for physical in(False,True):
        tris=architecture(scene,physical)
        def probe(a,b,blocked):
            nonlocal count
            a,b=np.array(a,dtype=float),np.array(b,dtype=float);delta=b-a;length=np.linalg.norm(delta)
            hits=[h for h in ray(tris,a,delta/length)if .01<h[0]<length-.01]
            assert bool(hits)==blocked,(physical,a,b,blocked,hits[:2])
            if blocked and not physical:
                assert any(np.cross(tris[i,1]-tris[i,0],tris[i,2]-tris[i,0])@delta<0 for d,i in hits),('culled closure',a,b)
            count+=1
        # A body-sized standing doorway from the kitchen, clear in both directions.
        for y in(1272,1300,1328):
            for z in(-232,-185,-135):
                probe((220,y,z),(305,y,z),False);probe((305,y,z),(220,y,z),False)
        # The former stair mouth is solid from each side, not a culled back face.
        for x in(355,391,427):
            for z in(-232,-185,-135):
                probe((x,1100,z),(x,1210,z),True);probe((x,1210,z),(x,1100,z),True)
        # Preserve the north wall and its corner through the native entry splice.
        for x in(180,210,230):
            for z in(-232,-160,-50,70,180):probe((x,1375,z),(x,1440,z),True)
        # Both stair flights and the complete existing floor chain retain support.
        for x,y,z in((200,1300,-263),(270,1300,-263),(300,1300,-263),(391,1044,-263),
                       (391,620,-7),(391,575,-263),(391,1044,-519)):
            origin=np.array((x,y,z+8.));hits=ray(tris,origin,np.array((0.,0.,-1.)))
            assert hits and abs(hits[0][0]-8)<1,(physical,'floor',x,y,z,hits[:1]);count+=1
    return dict(renderAndCollisionProbes=count,barFacingDoor=True,oldStairDoorClosedBothSides=True,northWallPreserved=True)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg');p.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon');p.add_argument('--cache',type=Path,required=True);p.add_argument('--receipt',type=Path);a=p.parse_args();a.cache.mkdir(parents=True,exist_ok=True)
    result=check(Scene(a.config,a.plugin,a.cache,cell='Balmora, Eight Plates'));print('PASS',result)
    if a.receipt:a.receipt.write_text(json.dumps(result,indent=2)+'\n')
if __name__=='__main__':main()
