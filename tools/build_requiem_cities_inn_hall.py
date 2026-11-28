"""Build the double-height Eight Plates bays from the standard Hlaalu room kit."""
import argparse
from collections import defaultdict
from pathlib import Path

import numpy as np

from build_requiem_cities_side_room import cut, encode_model, surfaces
from requiem_cities_eight_plates import HALL_MESH, FLIGHT_MESH, HEARTH

OUTPUT = Path(__file__).resolve().parents[1]/'optional/requiem_cities/meshes'/HALL_MESH.replace('\\','/')


def flue_ring():
    """The hearth's native eight-sided top, in hall coordinates."""
    ring=np.array(((65.8447,-16.3213),(69.7120,-20.2144),(99.8554,-20.4152),(103.7226,-16.5737),
                   (103.7225,16.5474),(99.8553,20.3890),(69.7118,20.1881),(65.8446,16.2951)))
    yaw=np.radians(HEARTH[3]);rotation=np.array(((np.cos(yaw),-np.sin(yaw)),(np.sin(yaw),np.cos(yaw))))
    return ring@rotation+HEARTH[:2]


def passage_bounds():
    ring=flue_ring()
    return np.array((HEARTH[0]-38,ring[:,1].min()-18,174.)),np.array((HEARTH[0]+38,ring[:,1].max()+8,248.))


def without_passage(groups):
    """Trim the owned wall/ceiling and timber flush with the masonry passage."""
    lo,hi=passage_bounds();result=defaultdict(list)
    for tex,parts in groups.items():
        for v,f in parts:
            triangles=[]
            for tri in v[f]:
                if (tri[:,:3].max(0)<=lo).any() or (tri[:,:3].min(0)>=hi).any():
                    triangles.append(tri);continue
                inside=tri
                for axis in range(3):
                    if len(inside)<3:break
                    triangles.extend(fan(cut(inside,axis,lo[axis],True)))
                    inside=cut(inside,axis,lo[axis],False)
                    if len(inside)<3:break
                    triangles.extend(fan(cut(inside,axis,hi[axis],False)))
                    inside=cut(inside,axis,hi[axis],True)
            if triangles:
                points,indices=np.unique(np.concatenate(triangles),axis=0,return_inverse=True)
                result[tex].append((points,indices.reshape(-1,3)))
    return result


def flue_passage():
    """A closed plaster collar with a real octagonal opening for the shaft."""
    lo,hi=passage_bounds();centre=(lo+hi)/2
    outer=np.array(((hi[0],lo[1]),(hi[0],centre[1]),(hi[0],hi[1]),(centre[0],hi[1]),
                    (lo[0],hi[1]),(lo[0],centre[1]),(lo[0],lo[1]),(centre[0],lo[1])))
    inner=flue_ring();c=inner.mean(0)
    inner+=np.sign(inner-c)*.4  # reveal around the pipe; avoid coincident faces
    parts=[]
    def quad(points):
        p=np.array(points);normal=np.cross(p[1]-p[0],p[2]-p[0]);normal/=np.linalg.norm(normal)
        axes=np.argsort(abs(normal))[:2]
        v=np.column_stack((p,np.tile(normal,(4,1)),p[:,axes]/128,np.ones((4,4))))
        parts.append((v,np.array(((0,1,2),(0,2,3)))))
    for i in range(8):
        j=(i+1)%8;a,b=outer[i],outer[j];c,d=inner[i],inner[j]
        low,high=lo[2],hi[2]
        quad(((*a,low),(*b,low),(*b,high),(*a,high)))
        quad(((*d,low),(*c,low),(*c,high),(*d,high)))
        quad(((*a,low),(*c,low),(*d,low),(*b,low)))
        quad(((*a,high),(*b,high),(*d,high),(*c,high)))
    return parts


def fan(poly):
    for i in range(1,len(poly)-1):
        tri=poly[[0,i,i+1]]
        if np.linalg.norm(np.cross(tri[1,:3]-tri[0,:3],tri[2,:3]-tri[0,:3]))>1e-5:
            yield tri


def box(groups,lo,hi,texture,repeat=128):
    lo,hi=np.array(lo),np.array(hi)
    for axis in range(3):
        a,b=(axis+1)%3,(axis+2)%3
        for side in (0,1):
            normal=np.zeros(3);normal[axis]=2*side-1
            rows=[]
            for u,v in ((0,0),(1,0),(1,1),(0,1)):
                pos=lo.copy()
                if side: pos[axis]=hi[axis]
                if u: pos[a]=hi[a]
                if v: pos[b]=hi[b]
                rows.append([*pos,*normal,u*(hi[a]-lo[a])/repeat,v*(hi[b]-lo[b])/repeat,1,1,1,1])
            points=np.array(rows,dtype=float)
            faces=np.array([(0,1,2),(0,2,3)])
            if not side: faces=faces[:,::-1]
            for tex in (texture,None):
                groups[tex].append((points,faces))


def placed(source, name, x, y, z, yaw):
    turn = np.radians(yaw)
    rotation = np.rint([[np.cos(turn),-np.sin(turn)],[np.sin(turn),np.cos(turn)]])
    for tex,vertices,faces in surfaces(source / ('in_hlaalu_room_'+name+'.nif')):
        vertices = vertices.copy()
        vertices[:,:2] = vertices[:,:2] @ rotation + (x,y)
        vertices[:,3:5] = vertices[:,3:5] @ rotation
        vertices[:,2] += z
        yield tex,vertices,faces


def tall(shapes, plane):
    from build_requiem_cities_eight_plates import extend
    for texture,vertices,faces in shapes:
        parts = extend({texture:[(vertices,faces)]},2,plane,0,256)[texture]
        for v,f in parts:
            if texture and 'wall2' in texture.lower() and vertices[:,2].min()<plane<vertices[:,2].max():
                # The dark cornice is part of the stock plaster texture.
                v[:,7] = np.interp(v[:,2],(v[:,2].min(),v[:,2].max()),(1,0))
            yield texture,v,f


def bend_west(vertices, faces):
    from requiem_cities_eight_plates import FRONT_Y, WEST
    turns=(FRONT_Y+288,FRONT_Y+576,FRONT_Y+704,FRONT_Y+1024)
    deformed=[]
    for tri in vertices[faces]:
        pieces=[tri]
        for y_cut in turns[:-1]:
            pieces=[q for poly in pieces for q in
                ((cut(poly,1,y_cut,True),cut(poly,1,y_cut,False))
                 if poly[:,1].min()<y_cut<poly[:,1].max() else (poly,)) if len(q)>=3]
        for poly in pieces:
            poly=poly.copy()
            weight=np.clip((WEST+256-poly[:,0])/256,0,1)
            ys=poly[:,1]
            bend=np.interp(ys,turns,(0,148,148,0))
            slopes=np.select([(ys>turns[0])&(ys<turns[1]),(ys>turns[2])&(ys<turns[3])],
                             [148/(turns[1]-turns[0]),-148/(turns[3]-turns[2])],0.)
            poly[:,3]/=1+bend/256
            poly[:,4]+=poly[:,3]*weight*slopes
            norms=np.linalg.norm(poly[:,3:6],axis=1)
            poly[:,3:6]/=np.where(norms>0,norms,1)[:,None]
            poly[:,0]-=weight*bend
            deformed.extend(fan(poly))
    verts,indices=np.unique(np.concatenate(deformed),axis=0,return_inverse=True)
    return verts,indices.reshape(-1,3)


def model(source):
    from requiem_cities_eight_plates import GROUND_Z, tile
    groups=defaultdict(list)
    # Open faces are shared native sockets. The west bend returns to the
    # straight section before the gallery. The east wall opens into Г2.
    bays=(
        (('corner',90), ('side',0),   ('corner',180)),
        (('side',270),  ('center',0), ('entry',180)),
        (('side',270),  ('center',0), ('side',90)),
    )
    z=GROUND_Z+123
    for row,sections in enumerate(bays):
        for col,(name,yaw) in enumerate(sections):
            x,y=tile(col,row)
            shapes=tall(placed(source,name,x,y,z,yaw),z+.37)
            if (row,col)==(0,2):
                # A native east entry plus the native north side's plaster
                # closes this corner without splicing incompatible curved
                # corner/entry cross-sections. The entry retains floor, vault
                # and timber; the side contributes its closed north wall.
                shapes=list(tall(placed(source,'entry',x,y,z,180),z+.37))
                for tex,v,f in tall(placed(source,'side',x,y,z,0),z+.37):
                    if tex and 'wall2' in tex.lower():
                        shapes.append((tex,v,f))
                    elif tex is None:
                        # Side collision floor/vault already belong to entry.
                        # Retain only north-facing wall surfaces, not duplicate
                        # horizontal decks or a second room enclosure.
                        triangles=v[f]
                        normals=np.cross(triangles[:,1,:3]-triangles[:,0,:3],triangles[:,2,:3]-triangles[:,0,:3])
                        keep=(normals[:,1]<-1e-5)&(triangles[:,:,1].mean(1)>y+64)
                        if keep.any():shapes.append((tex,v,f[keep]))
            for tex,v,f in shapes:
                groups[tex].append(bend_west(v,f) if col==0 else (v,f))
    # The stock jamb fills the entry socket. Extend only the plaster above
    # its lintel so the arch and staircase retain their native clearances.
    for row in (0,1):
        x,y=tile(2,row)
        jamb=list(surfaces(source/'in_hlaalu_doorjamb.nif'))
        for _,v,_ in jamb:
            v[:,:3]+=(x+128,y,z)
        for tex,v,f in tall(jamb,z+99):
            groups[tex].append((v,f))
    # One full timber surrounds the three-way joint from floor to roof. The
    # stone footing belongs on the hall floor, with bare timber at rail height.
    x,y=tile(2,3)
    for tex,v,f in tall(placed(source,'post',0,0,z,0),z+.37):
        v[:,:2] *= 1.36  # 34-unit radius encloses the 30-unit open rail ends
        # On the cellar stair the bottom of the stock footing must follow the
        # descending stair cheek. Its other three quarters sit on level floors.
        drop = np.maximum(0, np.minimum(v[:, 1], 1.5 * v[:, 0]))
        weight = np.clip((GROUND_Z + 64 - v[:, 2]) / 64, 0, 1)
        v[:, 2] -= drop * weight
        v[:,:2] += (x+128,y+128)
        groups[tex].append((v,f))
    # Finish the timber at an owned plaster passage rather than intersecting it.
    # Apply the same trim to collision; the shaft and collar are added afterwards.
    groups=without_passage(groups)
    for tex in ('textures\\tx_hlaalu_wall2_01.dds',None):groups[tex].extend(flue_passage())
    # Continue the hearth's actual eight-sided top through the vault and roof.
    # The exterior chimney has its axis aligned to this same shaft.
    ring=flue_ring()
    for a,b in zip(ring,np.roll(ring,-1,axis=0)):
        edge=b-a;normal=np.array((edge[1],-edge[0],0.));normal/=np.linalg.norm(normal)
        rows=np.array([[a[0],a[1],-18,*normal,0,0,1,1,1,1],
                       [b[0],b[1],-18,*normal,np.linalg.norm(edge)/128,0,1,1,1,1],
                       [b[0],b[1],300,*normal,np.linalg.norm(edge)/128,318/128,1,1,1,1],
                       [a[0],a[1],300,*normal,0,318/128,1,1,1,1]])
        faces=np.array(((0,1,2),(0,2,3)))
        for tex in ('textures\\tx_hlaalu_wall2_01.dds',None):groups[tex].append((rows,faces))
    # Eight matching display places, with a retaining lip, back and corbels.
    wood='textures\\tx_wood_weathered_rings_01.dds'
    box(groups,(-225,1378,-126),(-6,1415,-122),wood,64)
    box(groups,(-225,1411,-122),(-6,1415,-106),wood,64)
    box(groups,(-225,1378,-122),(-6,1382,-119),wood,64)
    for x in (-200,-33):
        profile=((1414,-161),(1382,-126),(1414,-126))
        vertices=[]
        for side in (-3,3):
            for y,z in profile:vertices.append([x+side,y,z,0,0,0,y/64,z/64,1,1,1,1])
        faces=((0,2,1),(3,4,5),(0,1,4),(0,4,3),(1,2,5),(1,5,4),(2,0,3),(2,3,5))
        # Separate face vertices retain the timber's sharp bracket edges.
        for f in faces:
            tri=np.array([vertices[j] for j in f]);n=np.cross(tri[1,:3]-tri[0,:3],tri[2,:3]-tri[0,:3]);n/=np.linalg.norm(n)
            tri[:,3:6]=n
            for tex in (wood,None):groups[tex].append((tri,np.array(((0,1,2),))))
    return encode_model(groups,'Eight Plates double-height Hlaalu bays')


def stair_model(source):
    """Fit the native enclosed half-rise stair to the 256-unit rise in Г3."""
    groups=defaultdict(list)
    for tex,v,f in surfaces(source/'in_hlaalu_hallway_stairs.nif'):
        # In source coordinates the collision ramp runs from (-128,-123)
        # to (128,-251). Add half a rise to the high end, preserving the toe.
        transform=np.array([[1.,0.,-.5],[0.,1.,0.],[0.,0.,1.]])
        offset=64.
        is_tread = tex and 'stone_hlaalu_floor' in tex.lower()
        if is_tread:
            # Turn the stock tread profile end for end about the ramp centre.
            # The nosings now lie above the collision ramp at the lower edge
            # of each step, clear of the ceiling ribs of the storey below.
            # The upper landing meets a tread and the lower landing a riser.
            transform=np.diag([-1.,1.,-2.])
            offset=-497.  # maps source (128,-251) to upper socket (-128,5)
            f=f[:,::-1]
        v=v.copy()
        cheek=np.isclose(np.abs(v[:,1]),87.16,rtol=0,atol=.002)
        v[cheek,1]=np.sign(v[cheek,1])*87.16
        v[:,:3]=v[:,:3]@transform+(0,0,offset)
        v[:,3:6]=v[:,3:6]@np.linalg.inv(transform).T
        if is_tread:
            v[:,3:6]*=-1
        lengths=np.linalg.norm(v[:,3:6],axis=1)
        v[:,3:6]/=np.where(lengths,lengths,1)[:,None]
        groups[tex].append((v,f))
    return encode_model(groups,'Eight Plates stacked Hlaalu stair')


def verify_stack(path):
    from build_requiem_cities_eight_plates import ray
    parts=list(surfaces(path))
    treads=np.concatenate([v[f,:3] for tex,v,f in parts if tex and 'floor' in tex.lower()])
    vault=np.concatenate([v[f,:3] for tex,v,f in parts if tex and
                          ('ceiling' in tex.lower() or 'wood' in tex.lower())])
    collision=np.concatenate([v[f,:3] for tex,v,f in parts if tex is None])
    up=np.array([0.,0.,1.])
    for edge in range(-128,128,32):
        for dx in (.01,8,16,24,31.99):
            x=edge+dx
            for y in (-87.14,-60.,-8.,0.,8.,60.,87.14):
                origin=np.array([x,y,-700.])
                stone=ray(treads,origin,up)
                below=ray(vault,origin,up)
                assert stone and below and stone[0][0]+256>below[-1][0]+1, (x,y,'beam through step')
    for x in (-127.99,127.99):
        hits=ray(collision,np.array([x,0.,-700.]),up)
        assert hits and abs(hits[0][0]-700+123+x)<.02, (x,'landing height')


def verify_flue_passage(path):
    from collections import Counter
    from build_requiem_cities_eight_plates import ray
    parts=list(surfaces(path));lo,hi=passage_bounds()
    wood=[v[f] for tex,v,f in parts if tex and 'wood' in tex.lower()]
    for tri in np.concatenate(wood):
        inside=tri
        for axis in range(3):
            if len(inside)<3:break
            inside=cut(inside,axis,lo[axis]+.02,False)
            if len(inside)<3:break
            inside=cut(inside,axis,hi[axis]-.02,True)
        assert not any(True for _ in fan(inside)),'Timber still crosses the plaster passage'
    # Closed solid collar, with opposite winding on each shared boundary.
    collar=flue_passage();v=np.concatenate([v[:,:3] for v,f in collar]);fs=[];offset=0
    for points,faces in collar:fs.extend(faces+offset);offset+=len(points)
    _,weld=np.unique(np.round(v,4),axis=0,return_inverse=True)
    directed=Counter((int(a),int(b)) for f in weld[np.array(fs)] for a,b in zip(f,np.roll(f,-1)))
    assert all(n==1 and directed[(b,a)]==1 for (a,b),n in directed.items()),'Open/inverted passage collar'
    centre=flue_ring().mean(0)
    for physical in (False,True):
        tris=np.concatenate([v[f,:3] for tex,v,f in parts if (tex is None)==physical])
        for xy in ((lo[0]+3,centre[1]),(hi[0]-3,centre[1]),(centre[0],lo[1]+3),(centre[0],hi[1]-3)):
            hits=ray(tris,np.array((*xy,lo[2]-5)),np.array((0.,0.,1.)))
            assert hits and abs(hits[0][0]-5)<.02,('Missing passage underside',physical,xy)
            t=tris[hits[0][1]]
            assert np.cross(t[1]-t[0],t[2]-t[0])[2]<0,('Inward passage underside',physical,xy)
        assert not ray(tris,np.array((*centre,lo[2]-5)),np.array((0.,0.,1.))),'Blocked flue opening'


def verify(path):
    from build_requiem_cities_eight_plates import OUTPUT as shell, ray
    from requiem_cities_eight_plates import WEST, FRONT_Y, GROUND_Z, SHELL_OFFSET, tile
    parts=list(surfaces(path))
    for physical in (False,True):
        tris=np.concatenate([v[f,:3] for t,v,f in parts if (t is None)==physical])
        for x,y in ((WEST+72,FRONT_Y+360),(WEST+500,FRONT_Y+640),(WEST-30,FRONT_Y+640)):
            hits=ray(tris,np.array([x+.2,y+.2,GROUND_Z-25]),np.array([0.,0.,1.]))
            assert hits and abs(hits[0][0]-25)<1
        # Look towards the stair from the hall. The east wall spans both floors.
        # Only the centred arch in the middle bay is open at standing height.
        east=np.array([1.,0.,0.])
        for y in (FRONT_Y+338,FRONT_Y+485,FRONT_Y+640,FRONT_Y+805,FRONT_Y+896):
            for h in (70,254,260,391):
                hits=ray(tris,np.array([WEST+700.3,y+.2,GROUND_Z+h]),east)
                if y in (FRONT_Y+640,FRONT_Y+896) and h==70:
                    assert not hits, (y,h,'stair arch blocked')
                else:
                    assert hits and hits[0][0]<90, (y,h,'missing stair wall')
        # At the cellar mouth a ray through the old gap hit the lit tavern.
        # Require the near side of the footing to block each ray below floor level.
        for dy in (6, 13, 19, 25, 32):
            eye = np.array([WEST+845., FRONT_Y+256+dy, GROUND_Z-dy*.55])
            hits = ray(tris, eye, -east)
            assert hits and 16 < hits[0][0] < 52, (dy, 'open cellar stair footing')
            a, b, c = tris[hits[0][1]]
            assert np.cross(b-a, c-a) @ east > 0, (dy, 'inward footing face')
    roof=np.concatenate([v[f,:3] for t,v,f in surfaces(shell) if t])
    # The gallery is set back behind the old street reveals. The exterior
    # and its two arrival points keep their installed position.
    for x in range(WEST+12,WEST+1020,20):
        for y in range(FRONT_Y+15,FRONT_Y+256,24):
            hits=ray(roof,np.array([x,y,715.])+SHELL_OFFSET,np.array([0.,0.,-1.]))
            assert hits and 715-hits[0][0]>=GROUND_Z+502-1, (x,y,'gallery roof')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    stair_path=OUTPUT.parent/Path(FLIGHT_MESH.replace(chr(92),'/')).name
    for path,build in ((OUTPUT,model),(stair_path,stair_model)):
        data=build(args.source)
        if args.check:
            if path.read_bytes()!=data:
                raise SystemExit(f'Shipped model differs from rebuild: {path.name}')
        else:
            path.write_bytes(data)
    verify(OUTPUT)
    verify_flue_passage(OUTPUT)
    verify_stack(stair_path)
