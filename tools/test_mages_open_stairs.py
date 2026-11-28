"""Focused assembly checks for the installed open Mages stair chain.

Uses the actual rendered surfaces and explicit NIF collision when supplied.
Native movement/visual acceptance remains separate. Dependencies are read-only.
"""
from pathlib import Path
import math
import struct
import numpy as np
from build_requiem_cities_side_room import surfaces
from test_requiem_cities_placements import crossings, ray_height
from requiem_cities_mages_guild import GUILD_STAIR_BASE, GUILD_STAIR_CEILING, GUILD_STAIR_FLIGHTS, GUILD_STAIR_RAIL, OPEN_STAIR_BASES, OPEN_STAIR_SIDE_WALLS


def architecture(name):
    return name.startswith(('in_hlaalu_', 'rqcity_mages_bay')) or name in OPEN_STAIR_BASES


def mesh(scene, index, collision=False):
    scene.model(index)  # Resolve/extract read-only native assets through Scene.
    base=scene.name(index)
    model=dict(scene.defs[base][1])['MODL'].rstrip(b'\0').decode('cp1251').replace('\\','/')
    path=next((r/'meshes'/model for r in reversed(scene.roots) if (r/'meshes'/model).is_file()),None)
    if path is None:path=scene.cache/model.split('/')[-1]
    source=list(surfaces(path,allow_untextured=True))
    solid=[(v[:,:3],f) for t,v,f in source if t is None]
    visible=[(v[:,:3],f) for t,v,f in source if t]
    saved=scene.models[base]
    try:
        scene.models[base]=solid if collision and solid else visible
        return np.concatenate([v[f] for v,f in scene.transformed(index)])
    finally:scene.models[base]=saved


def local_point(pose,x,y,z):
    px,py,pz,_,_,yaw=pose;c,s=math.cos(yaw),math.sin(yaw)
    return np.array([px+c*x+s*y,py-s*x+c*y,pz+z])


def inspect(scene, negative_controls=True):
    ids=[i for i in scene.live if scene.kind(i)=='STAT' and architecture(scene.name(i))]
    visible={i:mesh(scene,i) for i in ids};solid={i:mesh(scene,i,True) for i in ids}
    rendered=np.concatenate(list(visible.values()));collision=np.concatenate(list(solid.values()))
    # Recreate the former stair enclosure as a comparison, with identical
    # surrounding architecture. This does not certify old holes as acceptable.
    native=[]
    for i in range(0x540,0x543):
        saved=scene.live[i]
        try:
            scene.live[i]={**saved,'NAME':b'in_hlaalu_hall_stairsl\0'}
            native.append((mesh(scene,i),mesh(scene,i,True)))
        finally:scene.live[i]=saved
    other=[i for i in ids if i not in {*range(0x540,0x543),*range(0x3590,0x3596)}]
    previous=[np.concatenate([*(visible[i] for i in other),*(m[0] for m in native)]),
              np.concatenate([*(solid[i] for i in other),*(m[1] for m in native)])]
    report=dict(flights=3,roofSamples=0,portSamples=0,walkingWidthSamples=0,envelopeSamples=0,minimumHeadroom=9999.,maximumVisibleCollisionStep=0.)
    failures=[]
    assert not OPEN_STAIR_SIDE_WALLS & scene.live.keys()
    for n,flight in enumerate(GUILD_STAIR_FLIGHTS):
        i=0x540+n;roof=0x3590+n;pose=scene.pose(i)
        assert scene.name(i)==GUILD_STAIR_BASE and scene.name(roof)==GUILD_STAIR_CEILING
        assert all(abs(a-b)<1e-4 for a,b in zip(pose[:3],flight[:3]))
        assert 'XSCL'not in scene.live[i] and 'XSCL'not in scene.live[roof]
        # Reported L01 wall is one-sided but intersects these rays from either
        # direction. The open M01 must have no tall panel above either edge.
        for x in (-96,-64,-32,0):
            for side in (-1,1):
                a=local_point(pose,x,side*80,x-123+80)
                b=local_point(pose,x,side*140,x-123+80)
                for tris in (visible[i],solid[i]):
                    if len(crossings([(a,b)],tris)):failures.append(('tall stair side panel',n,x,side))
        # Remaining sloping infill has outward-facing surfaces on both sides.
        # A two-sided ray/triangle test alone missed the previous backface bug.
        for side in (-1,1):
            for x in (-64,0,64):
                a=local_point(pose,x,side*140,-220)
                b=local_point(pose,x,side*108,-220)
                tris=visible[i];normals=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
                faces=tris[normals@(b-a)<-1e-6]
                if not len(crossings([(a,b)],faces)):failures.append(('one-sided stair infill',n,x,side))
        # Every roof, including edges/beam corners, must close its entire bay.
        for x in range(-120,121,24):
            for y in range(-120,121,24):
                p=local_point(pose,x,y,5)
                for group in (visible,solid):
                    z=ray_height(group[roof],*p[:2],p[2]+2,True)
                    if z is None or not 180<=z-p[2]<=250:failures.append(('roof',n,x,y,z))
                    report['roofSamples']+=1
        # Full 96-unit tread band, not just the former player centre line.
        for x in range(-112,113,16):
            for y in range(-48,49,16):
                # Probe near the actual rising ramp, not from above the upper
                # landing: its opening-frame deck legitimately overhangs the foot.
                p=local_point(pose,x,y,x-123+2)
                a=ray_height(collision,*p[:2],p[2],False)
                v=ray_height(rendered,*p[:2],p[2],False)
                if a is None or v is None:failures.append(('tread support',n,x,y,a,v));continue
                delta=abs(a-v);report['maximumVisibleCollisionStep']=max(report['maximumVisibleCollisionStep'],float(delta))
                if delta>32.1:failures.append(('visible/collision',n,x,y,delta))
                ceiling=ray_height(collision,*p[:2],a+34,True)
                if ceiling is None or ceiling-a<150:failures.append(('headroom',n,x,y,a,ceiling))
                else:report['minimumHeadroom']=min(report['minimumHeadroom'],float(ceiling-a))
                report['walkingWidthSamples']+=1
        # Both ends join neighbouring complete floor bays at their real levels.
        for side,floor in ((-1,-251),(1,5)):
            for y in range(-48,49,16):
                for x in (side*120,side*127,side*129,side*144):
                    p=local_point(pose,x,y,floor)
                    for tris in (rendered,collision):
                        z=ray_height(tris,*p[:2],p[2]+34,False)
                        if z is None or abs(z-p[2])>32.1:failures.append(('port join',n,x,y,z,float(p[2])))
                        report['portSamples']+=1
    # The removed upper side walls must not turn into exterior openings.
    for floor in (-507,-251,5,261):
        for z in (floor+48,floor+112,floor+184):
            rays=[]
            for x in range(-616,361,32):
                rays.extend([(np.array([x,-616,z]),np.array([x,-664,z])),(np.array([x,104,z]),np.array([x,152,z]))])
            for y in range(-616,105,32):
                rays.extend([(np.array([-616,y,z]),np.array([-664,y,z])),(np.array([360,y,z]),np.array([408,y,z]))])
            for old,new in zip(previous,(rendered,collision)):
                for a,b in rays:
                    if len(crossings([(a,b)],old)) and not len(crossings([(a,b)],new)):failures.append(('new exterior opening',a.tolist(),b.tolist()))
                    report['envelopeSamples']+=1
    # Native rail sits on the first-floor deck, spans between corner posts and
    # blocks the exposed side at shin/waist level, without crossing the entry.
    rail=0x3596
    assert scene.name(rail)==GUILD_STAIR_RAIL and 'XSCL'not in scene.live[rail]
    assert tuple(scene.pose(rail)[:3])==(-256,-128,-128)
    report['railSamples']=0
    for x in range(-352,-159,24):
        for z in (-232,-210):
            for tris in (visible[rail],solid[rail]):
                if not len(crossings([(np.array([x,-176,z]),np.array([x,-80,z]))],tris)):
                    failures.append(('rail gap',x,z))
                report['railSamples']+=1
            # Rendering is one-sided: verify the actual front-facing triangles
            # from both sides, rather than accepting a backface-only surface.
            for a,b in (([x,-176,z],[x,-80,z]),([x,-80,z],[x,-176,z])):
                a,b=np.array(a),np.array(b);tris=visible[rail]
                normals=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
                faces=tris[normals@(b-a)<-1e-6]
                if not len(crossings([(a,b)],faces)):failures.append(('one-sided rail',x,z))
    assert abs(visible[rail][:,:,2].min()-(-251))<.1
    assert not failures,failures[:20]
    if negative_controls:
        saved=scene.live[0x540]
        try:
            scene.live[0x540]={**saved,'NAME':b't_de_sethla_i_stairs_l_01\0'}
            old=mesh(scene,0x540)
            a=local_point(scene.pose(0x540),-64,80,-107)
            b=local_point(scene.pose(0x540),-64,140,-107)
            assert len(crossings([(a,b)],old)), 'old tall side panel must fail'
        finally:scene.live[0x540]=saved
        report['oldTallPanelNegativeControl']='PASS'
        # A naked substitution lacking its cap must fail the same roof probe.
        p=local_point(scene.pose(0x540),0,0,5)
        without=np.concatenate([visible[i] for i in ids if i!=0x3590])
        hit=ray_height(without,*p[:2],p[2]+2,True)
        assert hit is None or not 180<=hit-p[2]<=250,('roof negative control',hit)
        report['missingRoofNegativeControl']='PASS'
        # The TD flight alone omits its lowest visible tread/entry deck.
        p=local_point(scene.pose(0x540),-120,0,-240)
        naked=ray_height(visible[0x540],*p[:2],p[2],False)
        assert naked is None,('floor negative control',naked)
        report['missingLowerFloorNegativeControl']='PASS'
    return report
