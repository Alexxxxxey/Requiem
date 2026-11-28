"""Audit live Eight Plates furnishings, door sweeps, kitchen route and mounts.
Uses actual active meshes, with read-only extraction of vanilla BSA assets.
Requires NumPy. Native walking/appearance acceptance is a separate check.
"""
import argparse
from collections import Counter
import math
from pathlib import Path
import struct
import subprocess
import tempfile
import numpy as np
from build_property_catalog import config_files, records
from build_requiem_cities import MASTERS, source_data
from build_ore_placement import split_reference_fields
from build_requiem_cities_side_room import surfaces
from requiem_cities_eight_plates import CELL


def hull(points):
    points=sorted(set(map(tuple,points)))
    def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    def half(rows):
        out=[]
        for p in rows:
            while len(out)>1 and cross(out[-2],out[-1],p)<=0:out.pop()
            out.append(p)
        return out
    return np.array(half(points)[:-1]+half(points[::-1])[:-1])


def overlap(a,b,margin=0):
    for poly in (a,b):
        edges=np.roll(poly,-1,axis=0)-poly
        for edge in edges:
            axis=np.array([-edge[1],edge[0]]);axis/=np.linalg.norm(axis)
            x,y=a@axis,b@axis
            if x.max()+margin<y.min() or y.max()+margin<x.min():return False
    return True


class Scene:
    def __init__(self,config,plugin,cache,cell=CELL):
        files,_=config_files(config);paths={p.name.lower():p for p in files}
        self.defs,*_=source_data([paths[n.lower()] for n in MASTERS])
        self.live={};self.origins={};self.cache=cache;self.models={};self.vertices={}
        for file in (paths['morrowind.esm'],plugin):
            for kind,fields,_ in records(file):
                if kind in ('APPA','WEAP','CLOT','LOCK','PROB','INGR'):
                    self.defs[dict(fields)['NAME'].rstrip(b'\0').decode('cp1251').lower()]=(kind,fields)
                if kind in ('DOOR','STAT','LIGH','CONT','BOOK','ACTI') and file==plugin:
                    self.defs[dict(fields)['NAME'].rstrip(b'\0').decode().lower()]=(kind,fields)
                if kind!='CELL':continue
                header,refs=split_reference_fields(fields)
                if dict(header)['NAME'].rstrip(b'\0').decode('cp1251')!=cell:continue
                for ref in refs:
                    row=dict(ref);raw=int.from_bytes(row['FRMR'],'little')
                    i=raw&0xffffff if raw>>24 else raw
                    if 'DELE' in row:
                        self.live.pop(i,None);self.origins.pop(i,None)
                    else:
                        self.live[i]=row
                        self.origins[i]=MASTERS[(raw>>24)-1] if raw>>24 else file.name
        self.roots=[Path(s[5:].strip('"')) for s in config.read_text().splitlines() if s.startswith('data=')]
        self.roots.append(plugin.parent)
        self.tool=Path('/Applications/OpenMW.app/Contents/MacOS/bsatool')
        self.bsa=paths['morrowind.esm'].parent/'Morrowind.bsa'
        self.index={s.lower():s for s in subprocess.check_output([self.tool,'list',self.bsa],text=True).splitlines()}

    def name(self,i):return self.live[i]['NAME'].rstrip(b'\0').decode().lower()
    def kind(self,i):return self.defs[self.name(i)][0]
    def pose(self,i):return struct.unpack('<6f',self.live[i]['DATA'])

    def model(self,i):
        base=self.name(i)
        if base not in self.models:
            model=dict(self.defs[base][1]).get('MODL',b'').rstrip(b'\0')
            if not model:
                self.models[base]=[] # native light without a visible model
                return []
            rel='meshes/'+model.decode('cp1251').replace('\\','/')
            path=next((root/rel for root in reversed(self.roots) if (root/rel).is_file()),None)
            if path is None:
                arc=self.index[rel.replace('/','\\').lower()];path=self.cache/arc.split('\\')[-1]
                if not path.is_file():subprocess.run([self.tool,'extract',self.bsa,arc,self.cache],check=True,stdout=subprocess.DEVNULL)
            self.models[base]=[(v[:,:3],f) for tex,v,f in surfaces(path,allow_untextured=True) if tex]
        return self.models[base]

    def transformed(self,i,extra=0):
        x,y,z,rx,ry,rz=self.pose(i);rz+=extra
        cx,sx,cy,sy,cz,sz=math.cos(rx),math.sin(rx),math.cos(ry),math.sin(ry),math.cos(rz),math.sin(rz)
        # OpenMW applies TES3 object rotations about Z, then Y, then X.
        around_x=np.array([[1,0,0],[0,cx,sx],[0,-sx,cx]])
        around_y=np.array([[cy,0,-sy],[0,1,0],[sy,0,cy]])
        around_z=np.array([[cz,sz,0],[-sz,cz,0],[0,0,1]])
        rot=around_x@around_y@around_z
        scale=struct.unpack('<f',self.live[i].get('XSCL',struct.pack('<f',1)))[0]
        return [(v*scale@rot.T+[x,y,z],f) for v,f in self.model(i)]

    def verts(self,i):
        if i not in self.vertices:self.vertices[i]=np.concatenate([v for v,f in self.transformed(i)])
        return self.vertices[i]


def ray_height(tris,x,y,limit,up):
    a=tris[:,0];u=tris[:,1]-a;v=tris[:,2]-a;det=u[:,0]*v[:,1]-u[:,1]*v[:,0]
    with np.errstate(divide='ignore',invalid='ignore'):
        d=np.array([x,y])-a[:,:2];p=(d[:,0]*v[:,1]-d[:,1]*v[:,0])/det;q=(u[:,0]*d[:,1]-u[:,1]*d[:,0])/det
        z=a[:,2]+p*u[:,2]+q*v[:,2]
        hit=(abs(det)>1e-6)&(p>=-1e-5)&(q>=-1e-5)&(p+q<=1+1e-5)&((z>=limit) if up else (z<=limit))
    if not hit.any():return None
    return float(z[hit].min() if up else z[hit].max())


def crossings(edges,tris):
    """Finite edge/triangle crossings, excluding shared ends and surface contact."""
    a=tris[:,0];u=tris[:,1]-a;v=tris[:,2]-a;found=[]
    for src,dst in edges:
        direction=dst-src;p=np.cross(direction,v);det=np.einsum('ij,ij->i',u,p)
        with np.errstate(divide='ignore',invalid='ignore'):
            t=src-a;bu=np.einsum('ij,ij->i',t,p)/det;q=np.cross(t,u)
            bv=q@direction/det;along=np.einsum('ij,ij->i',v,q)/det
            hit=(abs(det)>1e-7)&(bu>=-1e-5)&(bv>=-1e-5)&(bu+bv<=1+1e-5)&(along>.015)&(along<.985)
        if hit.any():found.extend(src+along[hit,None]*direction)
    return np.array(found)


def edges(tris):
    return np.concatenate([tris[:,[j,(j+1)%3],:] for j in range(3)])


# Every table setting, including native counter clutter left behind by a rigid
# furniture move. Floor drinkware, display shelves and the eight wall plates
# have different supports and are audited separately.
TABLE_SETTINGS={
    0xdcab:(0xdcb6,0xdcba,0xdcbd,0xdcc1,0xdcc2,0xdce7,0x2128,0x2129,0x2136),
    0xdcac:(0xdcb7,0xdcbf,0xdcc7,0xdce6),
    0xdcad:(0xdcb9,0xdcbc,0xdcc3,0xdcc4),
    0xdcea:(0xdd41,0xdd43,0xdd45,0xdd46,0xdd47,0xdd48,0xdd49,0xdd4b,0xdd4d,0x4f78e),
    0x200c:(0xdd40,0xdd42,0xdd44,0xdd4a,0xdd4c,0xdd51,0xdd52,0xdd53,
            0x200d,0x200e,0x200f,0x2010,0x218c,0x218d),
    0x2120:(0x2137,*range(0x2180,0x2189)),
    0xdd82:(0xdd83,0xdd84,*range(0x2189,0x218c)),
    0x2122:tuple(range(0x2123,0x2127)),
    0xdd5e:(0xdd5f,0xdd60,0xdd61,0x218e),
    0x212a:tuple(range(0x212c,0x2130)),
    0x2049:(0x204a,0x204b,0x204c),
}


def audit_table_settings(s):
    failures=[];samples=0
    for table,props in TABLE_SETTINGS.items():
        supports=(0xdcea,0xdced,0xdcee,0xdcef,0xdcf0,0xdcf1,0x4ba40) if table==0xdcea else (table,)
        top=np.concatenate([v[f] for i in supports for v,f in s.transformed(i)])
        dishes=[v[f] for i in props if any(word in s.name(i) for word in ('plate','platter','bowl','cuttingboard')) for v,f in s.transformed(i)]
        for i in props:
            v=s.verts(i);foot=hull(v[:,:2]);bottom=v[:,2].min();bad=0
            # Sample the whole outline, with a four-unit safety margin, rather
            # than only the origin. A rim overhang also fails this test.
            for a,b in zip(foot,np.roll(foot,-1,axis=0)):
                for fraction in np.linspace(0,1,max(2,math.ceil(np.linalg.norm(b-a)/4))):
                    point=a*(1-fraction)+b*fraction
                    for angle in np.linspace(0,math.tau,9)[:-1]:
                        xy=point+4*np.array([math.cos(angle),math.sin(angle)])
                        height=ray_height(top,*xy,bottom+7,False);samples+=1
                        if height is None or height<bottom-7:bad+=1
            if bad:failures.append(('table edge clearance',hex(i),bad))
            support=np.concatenate(dishes) if s.kind(i)=='INGR' else top
            height=ray_height(support,*s.pose(i)[:2],s.pose(i)[2]+15,False)
            if height is None or not -.3<=bottom-height<=.8:
                failures.append(('tabletop contact',hex(i),height))
        for a,i in enumerate(props):
            if s.kind(i)=='INGR':continue # food rests in its dish/on its board
            v=s.verts(i);lo,hi=v.min(0),v.max(0)
            tris=np.concatenate([v[f] for v,f in s.transformed(i)])
            for j in props[a+1:]:
                if s.kind(j)=='INGR':continue
                v=s.verts(j)
                if (hi<v.min(0)+.2).any() or (v.max(0)<lo+.2).any():continue
                other=np.concatenate([v[f] for v,f in s.transformed(j)])
                if len(crossings(edges(tris),other)) or len(crossings(edges(other),tris)):
                    failures.append(('tableware intersection',hex(i),hex(j)))
    print('Table settings:',sum(map(len,TABLE_SETTINGS.values())),'outline/margin samples:',samples)
    return failures


def audit_tapestries(s,architecture,furniture):
    failures=[];samples=0
    hangings=[i for i in s.live if 'tapestry' in s.name(i)]
    assert len(hangings)==7
    from requiem_cities_eight_plates import WEST,FRONT_Y
    for i in hangings:
        x,y,z,_,_,yaw=s.pose(i)
        # The model's first textured surface is the cloth, independently of
        # its rods/pegs which deliberately enter the mounting wall.
        assert s.name(i)=='furn_de_tapestry_04'
        points,faces=s.transformed(i)[0];cloth=points[faces]
        lo,hi=points.min(0),points.max(0)
        near=architecture[(architecture.max(1)>=lo-.1).all(1)&(architecture.min(1)<=hi+.1).all(1)]
        if len(crossings(edges(cloth),near)) or len(crossings(edges(near),cloth)):
            failures.append(('tapestry cloth/architecture',hex(i)))
        for j,other in furniture.items():
            v=s.verts(j)
            if (hi<v.min(0)).any() or (v.max(0)<lo).any():continue
            if len(crossings(edges(cloth),other)) or len(crossings(edges(other),cloth)):
                failures.append(('tapestry cloth/furniture',hex(i),hex(j)))
        normal=np.array([math.sin(yaw),math.cos(yaw),0])
        for point in points:
            hits=crossings([(point,point-60*normal)],architecture);samples+=1
            if not len(hits) or np.linalg.norm(hits-point,axis=1).min()>50:
                failures.append(('tapestry lacks wall backing',hex(i)))
                break
        if abs(normal[0])>.999:
            error=abs((y-FRONT_Y)%256-128)
        elif abs(normal[1])>.999:
            error=abs((x-WEST)%256-128)
        else:
            # On the angled west wall, centre at the wall's intersection
            # with the middle of the full north-west bay (Y1300).
            middle_y=FRONT_Y+3.5*256
            hits=crossings([(np.array([-650,middle_y,-100]),np.array([-450,middle_y,-100]))],architecture)
            assert len(hits)
            tangent=np.array([normal[1],-normal[0]])
            error=abs((np.array([x,y])-hits[0,:2])@tangent)
        if error>1:failures.append(('tapestry off wall-bay centre',hex(i),error))
    print('Tapestries:',len(hangings),'cloth backing samples:',samples)
    return failures


def audit(s):
    furniture={i for i in s.live if s.kind(i) in ('STAT','CONT','ACTI') and
               any(word in s.name(i) for word in ('chair','bench','stool','table','bed','chest','barrel','crate','sack','basket','bookshelf','kegstand','furn_de_bar','fireplace'))}
    shapes={i:hull(s.verts(i)[:,:2]) for i in furniture}
    bounds={i:(s.verts(i).min(0),s.verts(i).max(0)) for i in furniture}
    doors=[i for i in s.live if s.kind(i)=='DOOR' and 'DODT' not in s.live[i]]
    failures=[];samples=0
    for i in furniture:
        if s.kind(i)=='STAT' and any(word in s.name(i) for word in ('chair','bench','stool')):
            if any(abs(a)>1e-5 for a in s.pose(i)[3:5]):
                failures.append(('tilted authored seat',hex(i)))
    for i in doors:
        for deg in range(-90,91,3):
            v=np.concatenate([v for v,f in s.transformed(i,math.radians(deg))]);shape=hull(v[:,:2]);lo,hi=v.min(0),v.max(0)
            for j in furniture:
                a,b=bounds[j]
                if a[2]>=hi[2]-2 or b[2]<=lo[2]+2:continue
                if overlap(shape,shapes[j],margin=1):failures.append(('door',hex(i),deg,hex(j),s.name(j)))
            samples+=1
    print('Door poses:',samples,'intersections:',sum(f[0]=='door' for f in failures))
    routes={'kitchen route':((30,1224),(-290,1224),(-290,1010),(0,1010)),
            'warehouse access':((30,1224),(200,1224),(200,1300),(300,1300))}
    for label,route in routes.items():
        for a,b in zip(route,route[1:]):
            for frac in np.linspace(0,1,math.ceil(math.dist(a,b)/8)+1):
                p=np.array(a)*(1-frac)+np.array(b)*frac
                body=p+np.array([(math.cos(t),math.sin(t)) for t in np.linspace(0,math.tau,17)[:-1]])*32
                for j in furniture:
                    lo,hi=bounds[j]
                    if lo[2]>=-135 or hi[2]<=-260:continue
                    if overlap(body,shapes[j]):failures.append((label,tuple(p.round(1)),hex(j),s.name(j)))
    stock=(0xdd74,0xdd75,0xdd76,0xdd78,0xdd79,*range(0xdd7a,0xdd82),0x5c544,0x5c545)
    for i in stock:
        x,y,*_=s.pose(i)
        if not (280<x<490 and 1075<y<1400):failures.append(('stock outside warehouse',hex(i)))
    # Both native04 ends must close outward, with no overlapping cap panel.
    assert 0x21b0 not in s.live
    for i,sign in ((0x4ba40,-1),(0xdcee,1)):
        assert s.name(i)=='furn_de_bar_04'
        tris=np.concatenate([v[f] for v,f in s.transformed(i)])
        x,y,z,*_=s.pose(i)
        for dy in (-20,0,20):
            for dz in (-20,0,20):
                outside=np.array([x+sign*44,y+dy,z+dz]);centre=np.array([x,y+dy,z+dz])
                if not len(crossings([(outside,centre)],tris)):failures.append(('open counter end',hex(i),dy,dz))
                inside=np.array([x-sign*44,y+dy,z+dz])
                if len(crossings([(inside,centre)],tris)):failures.append(('counter socket faces out',hex(i)))
    # Fallen original drinkware belongs on the floor, not on the raised top.
    for i in (0xdcc0,0xdce8):
        v=s.verts(i);z=ray_height(np.concatenate([v[f] for j in s.live if s.name(j).startswith('rqcity_eight_plates_hall') for v,f in s.transformed(j)]),*s.pose(i)[:2],-260,False)
        if z is None or not -.1<=v[:,2].min()-z<=.5:failures.append(('fallen drinkware support',hex(i),z))
    for i in furniture:
        if i==0x2008:continue
        lo,hi=bounds[i];a,b=bounds[0x2008]
        if lo[2]<b[2]-1 and hi[2]>a[2]+1 and overlap(shapes[i],shapes[0x2008]):
            failures.append(('hearth',hex(i),s.name(i)))
    architecture=[]
    for i in s.live:
        name=s.name(i)
        if name.startswith(('in_hlaalu_','rqcity_eight_plates_hall','rqcity_eight_plates_stair')):
            architecture.extend(v[f] for v,f in s.transformed(i))
    architecture=np.concatenate(architecture)
    normals=np.cross(architecture[:,1]-architecture[:,0],architecture[:,2]-architecture[:,0])
    walls=architecture[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.85]
    shaft=architecture[(abs(architecture[:,:,2].min(1)+18)<.01)&(abs(architecture[:,:,2].max(1)-300)<.01)]
    if len(shaft)!=16:failures.append(('missing continuous flue',len(shaft)))
    else:
        from build_requiem_cities_inn_hall import passage_bounds
        lo,hi=passage_bounds();centre=shaft[:,:,:2].mean((0,1))
        if ray_height(architecture,*centre,0,True) is not None:
            failures.append(('blocked flue passage',))
        for xy in ((lo[0]+3,centre[1]),(hi[0]-3,centre[1]),(centre[0],lo[1]+3),(centre[0],hi[1]-3)):
            height=ray_height(architecture,*xy,lo[2]-5,True)
            if height is None or abs(height-lo[2])>.02:failures.append(('missing plaster passage',xy,height))
    meshes={i:np.concatenate([v[f] for v,f in s.transformed(i)]) for i in furniture}
    for i,tris in meshes.items():
        lo,hi=bounds[i]
        near=walls[(walls.max(1)>=lo+.5).all(1)&(walls.min(1)<=hi-.5).all(1)]
        hits=crossings(edges(tris),near)
        # The flue overlaps the hearth top; its rear is intentionally built into the north wall.
        if i==0x2008 and len(hits):hits=hits[(abs(hits[:,2]+17)>.1)&(hits[:,1]<1380)]
        if len(hits):failures.append(('wall penetration',hex(i),s.name(i)))
        for j,other in meshes.items():
            if j<=i:continue
            a,b=bounds[j]
            if (hi<a+.5).any() or (b<lo+.5).any():continue
            if len(crossings(edges(tris),other)):
                failures.append(('furniture penetration',hex(i),hex(j)))
    # The displayed plates must sit on the board, face the room, and clear
    # one another and the hearth. This checks the exported tilted meshes.
    previous=None
    for i in range(0x2140,0x2148):
        v=s.verts(i);lo,hi=v.min(0),v.max(0)
        z=ray_height(architecture,*s.pose(i)[:2],lo[2]+1,False)
        if z is None or not -.1<=lo[2]-z<=.4:failures.append(('plate support',hex(i),z))
        if lo[0]<-225 or hi[0]>-6 or hi[1]>1411.01 or s.pose(i)[3]>=0:
            failures.append(('plate shelf bounds/facing',hex(i)))
        if previous is not None and lo[0]<=previous:failures.append(('plate overlap',hex(i)))
        previous=hi[0]
    pairs={**dict.fromkeys(range(0xdcae,0xdcb4),0xdcab),0xdcb4:0xdcad,0xdcb5:0xdcad,
           0x2015:0x2122,0x2016:0xdd82,0x2018:0xdd82,0x2019:0x2120,0x2024:0x2120,
           0xdd62:0xdd5e,0x212b:0x212a,0xdca7:0xdcac,0xdcaa:0xdcac}
    for chair,table in pairs.items():
        x,y,_,_,_,yaw=s.pose(chair);direction=np.array(s.pose(table)[:2])-[x,y]
        front=np.array([-math.sin(yaw),-math.cos(yaw)])  # native Dunmer chairs face local -Y
        if front@direction/np.linalg.norm(direction)<.6:failures.append(('chair faces away from table',hex(chair)))
    # A closed tabletop/apron must remain closed from below as well.
    checked=set()
    for i in furniture:
        name=s.name(i)
        if name in checked or not name.startswith(('rqcity_dining_table','rqcity_lucky_','rqcity_eight_plates_round_table')):continue
        checked.add(name)
        parts=s.model(i);v=np.concatenate([v for v,f in parts]);offset=0;fs=[]
        for points,faces in parts:fs.extend(faces+offset);offset+=len(points)
        _,weld=np.unique(np.round(v,4),axis=0,return_inverse=True)
        counts=Counter(tuple(sorted((int(a),int(b)))) for f in weld[np.array(fs)] for a,b in zip(f,np.roll(f,-1)))
        if any(n==1 for n in counts.values()):failures.append(('open table mesh',name))
    for i in range(0x21a0,0x21a7):
        if i not in s.live:
            failures.append(('missing ceiling rope',hex(i)))
            continue
        r=s.verts(i);top=r[:,2].max();ends=r[r[:,2]>top-.1]
        # Each end of the draped rope must meet the visible ceiling/beam.
        for end in (ends[ends[:,0].argmin()],ends[ends[:,0].argmax()],ends[ends[:,1].argmin()],ends[ends[:,1].argmax()]):
            z=ray_height(architecture,*end[:2],end[2]-4,True)
            if z is None or not -2<=z-end[2]<=2:failures.append(('unsupported rope',hex(i),end.round(2).tolist(),z))
    failures.extend(audit_table_settings(s))
    failures.extend(audit_tapestries(s,architecture,meshes))
    if failures:print('Failure classes:',dict(Counter(f[0] for f in failures)))
    for fail in failures[:20]:print('FAIL',fail)
    assert not failures,f'{len(failures)} placement failures'
    print('PASS Eight Plates doors, route, furniture/wall clearance, eight supported plates, closed tables, mounts and prop contacts')


def main():
    p=argparse.ArgumentParser();p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--plugin',type=Path,default=Path(__file__).resolve().parents[1]/'optional/requiem_cities/Requiem_Cities.omwaddon')
    args=p.parse_args()
    with tempfile.TemporaryDirectory(prefix='requiem-placements-') as cache:audit(Scene(args.config,args.plugin,Path(cache)))

if __name__=='__main__':main()
