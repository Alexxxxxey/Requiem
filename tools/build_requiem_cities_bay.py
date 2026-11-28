"""Fit two adjoining native room modules to the inside of the Balmora oriel."""
from collections import defaultdict
import math

import numpy as np

from requiem_cities_bay import INNER_DEPTH, INNER_RADIUS, ROOM_CENTER, SETBACK, WINDOW_ANGLE, projection


def split_planes(polygon, axis, planes, clip):
    pieces = [polygon]
    for plane in planes:
        split = []
        for poly in pieces:
            if poly[:,axis].min() < plane-1e-7 and poly[:,axis].max() > plane+1e-7:
                split.extend((clip(poly,axis,plane,True),clip(poly,axis,plane,False)))
            else:
                split.append(poly)
        pieces = split
    return pieces


def make_bay_tile(stock, offset, yaw, surfaces, clip):
    # Work in one room coordinate system so both halves share the same seam.
    # Include the three window tangents in the tessellation of the oval.
    end = math.acos(SETBACK/INNER_DEPTH)
    angles = sorted(set([*np.linspace(-end,end,25),0.,*np.radians([-WINDOW_ANGLE,WINDOW_ANGLE])]))
    stations = ROOM_CENTER + INNER_RADIUS*np.sin(angles)
    depth = np.array([projection(x) for x in stations])
    angle = math.radians(yaw)
    c,s = math.cos(angle),math.sin(angle)
    rotation = np.array([[c,-s,0],[s,c,0],[0,0,1]])
    groups = defaultdict(list)
    for texture,verts,faces in surfaces(stock):
        src = verts.copy()
        src[:,:3] = src[:,:3] @ rotation + [offset,0,0]
        src[:,3:6] = src[:,3:6] @ rotation
        triangles = []
        for face in src[faces]:
            x,y = face[:,0],face[:,1]
            # The two half-posts at the original tile joint would cross the
            # central window. The native plaster continues behind both posts.
            if texture=='Tx_wood_wethered.tga' and max(abs(x-128))<17 and max(y)<-103:
                continue
            if min(y)>=-20 or max(x)<=stations[0] or min(x)>=stations[-1]:
                triangles.append(face)
                continue
            floor = texture == 'Tx_stone_hlaalu_floor.tga'
            if floor:
                uv_gradient = np.linalg.solve(face[1:,:2]-face[:1,:2],face[1:,6:8]-face[:1,6:8])
            for band in split_planes(face,0,stations,clip):
                for poly in split_planes(band,1,(-88,-20),clip):
                    v = poly.copy()
                    x,y = v[:,0].copy(),v[:,1].copy()
                    d = np.interp(x,stations,depth,left=0,right=0)
                    weight = np.clip((-20-y)/68,0,1)
                    shift = -d*weight
                    v[:,1] += shift
                    if texture:
                        slope = np.zeros_like(x)
                        inside = (x>stations[0]) & (x<stations[-1])
                        u = (x[inside]-ROOM_CENTER)/INNER_RADIUS
                        slope[inside] = -INNER_DEPTH/INNER_RADIUS*u/np.sqrt(1-u*u)
                        ny = v[:,4]/(1+np.where((y>-88)&(y<-20),d/68,0))
                        v[:,3] += ny*slope*weight
                        v[:,4] = ny
                        v[:,3:6] /= np.maximum(np.linalg.norm(v[:,3:6],axis=1,keepdims=True),1e-10)
                        # The stone floor repeats in both axes. The stock cornice
                        # and beams use individually unwrapped texture strips.
                        if floor:
                            v[:,6:8] += shift[:,None]*uv_gradient[1]
                    for j in range(1,len(v)-1):
                        tri=v[[0,j,j+1]]
                        if np.linalg.norm(np.cross(tri[1,:3]-tri[0,:3],tri[2,:3]-tri[0,:3]))>1e-7:
                            triangles.append(tri)
        if triangles:
            v,idx=np.unique(np.concatenate(triangles),axis=0,return_inverse=True)
            v[:,0]-=offset
            groups[texture].append((v,idx.reshape(-1,3)))
    add_sill(groups,offset)
    return groups


def add_sill(groups,offset):
    """One continuous, shallow bevelled timber sill, split at the native joint."""
    half=INNER_RADIUS*.90
    cuts=np.linspace(ROOM_CENTER-half,ROOM_CENTER+half,31)
    xs=np.unique(np.r_[cuts,128.0])
    xs=xs[xs<=128] if offset==0 else xs[xs>=128]
    ys=np.array([-118-projection(x) for x in xs])
    run=np.r_[0.,np.cumsum(np.hypot(np.diff(xs),np.diff(ys)))]
    # Match U at the mesh seam. Y offsets overlap the plaster at the back.
    if offset:
        west=cuts[cuts<128]
        chain=np.r_[west,128.]
        run+=np.hypot(np.diff(chain),np.diff([projection(x) for x in chain])).sum()
    # From the plaster round the upper lip, front edge and underside.
    section=((-4,-48),(16,-48),(19,-50),(19,-54),(16,-56),(-4,-56))
    groups_for_tex=[]
    def quad(points,uv):
        p=np.array(points)
        normal=np.cross(p[1]-p[0],p[2]-p[0])
        normal/=np.linalg.norm(normal)
        v=np.column_stack((p,np.tile(normal,(4,1)),uv,np.ones((4,4))))
        v[:,0]-=offset
        groups_for_tex.append((v,np.array(((0,1,2),(0,2,3)))))
    for i in range(len(xs)-1):
        for (y0,z0),(y1,z1) in zip(section,section[1:]):
            quad([(xs[i],ys[i]+y0,z0),(xs[i+1],ys[i+1]+y0,z0),
                  (xs[i+1],ys[i+1]+y1,z1),(xs[i],ys[i]+y1,z1)],
                 [(run[i]/128,(y0-z0)/64),(run[i+1]/128,(y0-z0)/64),
                  (run[i+1]/128,(y1-z1)/64),(run[i]/128,(y1-z1)/64)])
    # End grain at the exposed tips only; the intermediate joint is continuous.
    end=-1 if offset else 0
    edge=[(xs[end],ys[end]+y,z) for y,z in section]
    if offset:
        edge.reverse()
    for j in (1,2):
        corners=[edge[0],edge[2*j-1],edge[2*j],edge[2*j+1]]
        quad(corners,[(y/64,z/64) for _,y,z in corners])
    groups['Tx_wood_wethered.tga'].extend(groups_for_tex)
    groups[None].extend(groups_for_tex)
