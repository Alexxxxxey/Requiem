"""Rebuild the 13 bespoke GOTY ring meshes and their two-camera attachments.

Pass a directory containing the original thirteen NIFs extracted from the game
archives (flat, lowercase filenames). Original materials resolve from game data.
"""
import argparse
from pathlib import Path
from struct import pack

import numpy as np

from build_light_wisp import block, named, node, object_data, refs
from build_offhand_throw_animation import HEADER
from build_plain_smith_rings import ROOT, fitted
from build_requiem_cities_side_room import encode, surfaces
from finish_loose_gems import source


# Sine of the finger-axis tilt, centre of the bore in the untilted YZ plane.
FRAMES = {
    'c_ring_moonnstar': (.24, .08, -.24),
    'c_ring_hircine': (0, -.05, -.90),
    'artifact_bloodring_01': (0, -1.12, .06),
    'artifact_ring_soul_01': (0, -1.10, 0),
    'artifact_amulet_hring_01': (0, -2.63, .02),
}
for name in ('denstagmer', 'mentor', 'vampiric', 'warlock'):
    FRAMES['c_art_ring_'+name] = (.733, 1.48, -.64)
for name in ('khajiit', 'phynaster', 'surrounding', 'wind'):
    FRAMES['c_art_ring_'+name] = (.511, 1.48, -.64)

WORN = ROOT/'meshes/Requiem/smith_rings/artifacts'
WORLD = ROOT/'meshes/c'
# Narrow optional overlay for profiles that load a loose mesh optimizer after Requiem.
OVERLAY = ROOT/'optional/requiem_artifact_rings/meshes/c'
ART_METAL = 'textures\\Requiem\\smith_rings\\'
STONE = 'textures\\Requiem\\gems\\'


def unit(v):
    return v / np.maximum(1e-12, np.linalg.norm(v, axis=-1, keepdims=True))


def frame(name):
    sine, y, z = FRAMES[name]
    cosine = np.sqrt(1-sine*sine)
    basis = np.array([[1,0,0],[0,-cosine,sine],[0,-sine,-cosine]])
    if name == 'artifact_amulet_hring_01':
        basis = np.eye(3)
    return basis, np.array([0,y,z])


def section_radius(parts):
    """Interior wall at mid-finger. Interpolate through the two open-backed bands."""
    tri = np.concatenate([v[f,:3] for _,v,f in parts])
    lines = []
    for i in range(3):
        a,b = tri[:,i],tri[:,(i+1)%3]
        mask = (a[:,2]>0)!=(b[:,2]>0)
        x = np.full((len(tri),2), np.nan)
        x[mask] = a[mask,:2]+(b[mask,:2]-a[mask,:2])*(-a[mask,2]/(b[mask,2]-a[mask,2]))[:,None]
        lines.append(x)
    lines = np.stack(lines,axis=1)
    a,b = lines[np.isfinite(lines).all(axis=2)].reshape(-1,2,2).transpose(1,0,2)
    e = b-a
    def cross(a,b):
        return a[...,0]*b[...,1]-a[...,1]*b[...,0]
    angles = np.arange(128)*np.pi/64
    radius = []
    for theta in angles:
        direction = np.array([np.cos(theta),np.sin(theta)])
        den = cross(direction,e)
        den[np.abs(den)<1e-10] = np.nan
        r,s = cross(a,e)/den,cross(a,direction)/den
        hits = r[(s>=0)&(s<=1)&(r>0)]
        radius.append(min(hits, default=np.nan))
    radius = np.array(radius)
    valid = np.isfinite(radius)
    return np.interp(angles, angles[valid], radius[valid], period=2*np.pi)


def round_casting(vertices, faces, radius):
    """Resolve polygonal arcs without rounding the ends, pointed ornaments or engravings."""
    v=vertices.copy()
    for _ in range(2):
        a,b,c=faces.T
        edges,idx=np.unique(np.sort(np.vstack((np.column_stack((a,b)),np.column_stack((b,c)),
                                               np.column_stack((c,a)))),axis=1),axis=0,return_inverse=True)
        left,right=v[edges[:,0]],v[edges[:,1]]
        mid=(left+right)*.5
        r1,r2=[np.linalg.norm(q[:,:2],axis=1) for q in (left,right)]
        direction=unit(mid[:,:2])
        # Only circular edges on the hoop. Box faces and Sixth House spikes stay straight.
        around=(unit(left[:,:2])*unit(right[:,:2])).sum(axis=1)
        arc=(around>.70)&(around<.99999)&(abs(r1-r2)<.16*radius)&(np.maximum(r1,r2)<radius*1.35)
        mid[arc,:2]=direction[arc]*((r1[arc]+r2[arc])*.5)[:,None]
        mid[:,3:6]=unit(mid[:,3:6])
        ab,bc,ca=(idx.ravel()+len(v)).reshape(3,-1)
        faces=np.vstack([np.column_stack(t) for t in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))])
        v=np.vstack((v,mid))
    return v,faces


def surface(texture, points, faces, smooth=True):
    p,f = np.asarray(points,dtype=float),np.asarray(faces,dtype=int)
    if not smooth:
        p=p[f.ravel()]
        f=np.arange(len(p)).reshape(-1,3)
    n=np.zeros_like(p)
    cross=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
    for indices in f.T:
        np.add.at(n,indices,cross)
    uv=np.column_stack((p[:,0]*.5+.5,p[:,2]*.5+.5))
    return texture,np.column_stack((p,unit(n),uv,np.ones((len(p),4)))),f


def strip_faces(count, sides, closed=False):
    faces=[]
    for i in range(count if closed else count-1):
        for j in range(sides):
            a=i*sides+j
            b=((i+1)%count)*sides+j
            c=((i+1)%count)*sides+(j+1)%sides
            d=i*sides+(j+1)%sides
            faces.extend(((a,b,c),(a,c,d)))
    if not closed:
        for j in range(1,sides-1):
            faces.extend(((0,j,j+1),((count-1)*sides,(count-1)*sides+j+1,(count-1)*sides+j)))
    return np.array(faces)


def moon_and_star():
    # Open silver shank, tapering to both tips behind the finger.
    points=[]
    angles=np.linspace(-np.pi/2+.38,1.5*np.pi-.38,89)
    for i,t in enumerate(angles):
        taper=.39+.61*min(1,min(i,len(angles)-1-i)/9)
        for h,z in ((0,-.7),(.18,-1),(.72,-1),(1,-.60),(1,.60),(.72,1),(.18,1),(0,.7)):
            r=.84+.102*h*taper
            points.append((r*np.cos(t),r*np.sin(t),z*.145*taper))
    parts=[surface(ART_METAL+'silver.png',points,strip_faces(len(angles),8))]
    # A crescent of variable width has two sharp tips, a convex outer edge and a chased ridge.
    points=[]
    count=59
    for i,t in enumerate(np.linspace(.67,2*np.pi-.67,count)):
        width=.008+.215*np.sin(np.pi*i/(count-1))**.8
        for frac,h in ((0,.0),(1,.0),(1,.038),(.64,.103),(.16,.075),(0,.040)):
            radius=.52-width*frac
            points.append((.36+radius*np.cos(t),.904+h,-radius*np.sin(t)))
    # The crescent is wound around the face in the XZ plane.
    parts.append(surface(ART_METAL+'silver.png',points,strip_faces(count,6)[:,::-1]))
    # Five ridged gold rays, a small dark cabochon and five metal-set dots.
    cx=-.14
    outline=[]
    for j in range(10):
        theta=np.pi+j*np.pi/5
        r=.505 if j%2==0 else .19
        outline.append((cx+r*np.cos(theta),-r*np.sin(theta)))
    points=[(x,1.002,z) for x,z in outline]+[(x,1.035,z) for x,z in outline]+[(cx,1.135,0),(cx,1.002,0)]
    faces=[]
    for j in range(10):
        k=(j+1)%10
        faces.extend(((10+j,10+k,20),(j,21,k),(j,k,10+k),(j,10+k,10+j)))
    parts.append(surface(ART_METAL+'gold.png',points,faces,False))
    for j in range(6):
        theta=np.pi+(j-1)*2*np.pi/5
        x,z=(cx,0) if j==0 else (cx+.17*np.cos(theta),-.17*np.sin(theta))
        r,h=(.076,1.122) if j==0 else (.030,1.095)
        points=[(x,h+.044, z)]
        for rr,dy in ((.61,.033),(1.,0),(.88,-.025)):
            for a in range(12):
                t=a*np.pi/6
                points.append((x+r*rr*np.cos(t),h+dy,z-r*rr*np.sin(t)))
        faces=[(0,1+a,1+(a+1)%12) for a in range(12)]
        for start in (1,13):
            for a in range(12):
                b=(a+1)%12
                faces.extend(((start+a,start+12+a,start+b),(start+b,start+12+a,start+12+b)))
        parts.append(surface(STONE+'blackpearl_regular.png' if j==0 else ART_METAL+'ebony.png',points,faces))
    return parts


# The tablet, its two shoulder stones, and its engraved toe use the individual
# artifact's original three texture swatches. Model the metalwork and the cuts.
SIGNETS = {
    'denstagmer': ('silver',1.64,False), 'mentor': ('silver',1.64,False),
    'vampiric': ('copper',1.59,False), 'warlock': ('ebony',1.61,False),
    'phynaster': ('gold',1.04,False), 'khajiit': ('silver',1.04,False),
    'surrounding': ('silver',.97,True), 'wind': ('steel',.97,True),
}


def plate(texture, width, length, center, heights, bevel=.24, map_face=False):
    """Octagonal bezel or step cut, measured in the plane of the finger."""
    cycle=np.array([(-1,-1+bevel),(-1+bevel,-1),(1-bevel,-1),(1,-1+bevel),
                    (1,1-bevel),(1-bevel,1),(-1+bevel,1),(-1,1-bevel)])
    xz=cycle*[width,length]
    points=[]
    for scale,y in heights:
        points.extend((x*scale,y,center+z*scale) for x,z in xz)
    faces=[]
    for i in range(len(heights)-1):
        for j in range(8):
            k=(j+1)%8
            a,b=i*8+j,i*8+k
            faces.extend(((a,a+8,b),(b,a+8,b+8)))
    top=(len(heights)-1)*8
    for j in range(1,7):
        faces.extend(((0,j,j+1),(top,top+j+1,top+j)))
    t,v,f=surface(texture,points,faces,False)
    v[:,6]=.5+.49*v[:,0]/width
    v[:,7]=.5+(.31 if map_face else .48)*(v[:,2]-center)/length
    return t,v,f


def signet(name,original):
    key=name.removeprefix('c_art_ring_')
    metal,length,twin=SIGNETS[key]
    band_atlas,gem_atlas,engraving=[t for t,_,_ in original]
    metal_tex=band_atlas if key=='vampiric' else ART_METAL+metal+'.png'
    # Domed shoulders and a shallow chamfer on both lips of the hoop.
    points=[]
    count=72
    for i in range(count):
        a=i*2*np.pi/count
        shoulder=max(0,np.sin(a))**2
        halfwidth=.16+.18*shoulder
        for dr,z in ((0,-.8),(.025,-1),(.098,-1),(.138,-.76),(.151,0),
                     (.138,.76),(.098,1),(.025,1),(0,.8)):
            r=.84+dr*(1+.58*shoulder)
            points.append((r*np.cos(a),r*np.sin(a),z*halfwidth))
    parts=[surface(metal_tex,points,strip_faces(count,9,True))]
    # A long central stone follows the plaque. Two stepped cuts cap the Wind
    # and Surrounding rings; the others terminate in their original cartouche.
    parts.append(plate(metal_tex,.415,length,0,[(.89,.973),(.985,1.008),(1,1.066),(.955,1.108)]))
    lo,hi=-length+.06,length-(.53 if not twin else .70)
    def framed_stone(center,half,width):
        return [plate(metal_tex,width+.028,half+.028,center,[(.96,1.084),(1,1.108),(.972,1.145)]),
                plate(gem_atlas,width,half,center,[(.975,1.111),(1,1.139),(.86,1.193),(.69,1.219)],.32)]
    parts.extend(framed_stone((lo+hi)/2,(hi-lo)/2,.32))
    toe=(hi+length)/2
    if twin:
        parts.extend(framed_stone(toe,(length-hi)/2-.065,.292))
    else:
        parts.append(plate(engraving,.345,(length-hi)/2-.034,toe,
                           [(.97,1.09),(1,1.113),(.92,1.133)],map_face=True))
    for sign in (-1,1):
        t,v,f=plate(gem_atlas,.191,.218,0,[(.86,0),(1,.028),(.79,.089),(.57,.104)],.48)
        angle=sign*.61
        rotation=np.array([[np.cos(angle),np.sin(angle),0],[-np.sin(angle),np.cos(angle),0],[0,0,1]])
        v[:,:3]+=np.array([0,1.006,0])
        v[:,:3]=v[:,:3]@rotation.T
        v[:,3:6]=v[:,3:6]@rotation.T
        parts.append((t,v,f))
    return parts


def hircine(canonical):
    points=[]
    count=72
    for i in range(count):
        a=i*2*np.pi/count
        shoulder=max(0,np.sin(a))**3
        for dr,z in ((0,-.8),(.024,-1),(.083,-1),(.125,-.86),
                     (.119,-.69),(.143,-.42),(.15,0),(.143,.42),
                     (.119,.69),(.125,.86),(.083,1),(.024,1),(0,.8)):
            r=.84+dr
            points.append((r*np.cos(a),r*np.sin(a),z*(.234+.072*shoulder)))
    band=surface(ART_METAL+'silver.png',points,strip_faces(count,13,True))
    # Keep the wolf's sculpt and UV painting. Round the cheeks and forehead
    # along the authored normals while preserving the sharp tips of the ears.
    texture,v,f=canonical[1]
    v=v.copy()
    for _ in range(2):
        a,b,c=f.T
        edges,idx=np.unique(np.sort(np.vstack([np.column_stack(e) for e in ((a,b),(b,c),(c,a))]),1),
                            axis=0,return_inverse=True)
        p,q=v[edges[:,0]],v[edges[:,1]]
        mid=(p+q)*.5
        delta=q[:,:3]-p[:,:3]
        n,m=unit(p[:,3:6]),unit(q[:,3:6])
        mid[:,:3]+=.105*((delta*m).sum(1)[:,None]*m-(delta*n).sum(1)[:,None]*n)
        mid[:,3:6]=unit(mid[:,3:6])
        ab,bc,ca=(idx.ravel()+len(v)).reshape(3,-1)
        f=np.vstack([np.column_stack(e) for e in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))])
        v=np.vstack((v,mid))
    scale=np.array([.395,.35,.42])
    v[:,:3]=v[:,:3]*scale+[0,.55,0]
    v[:,3:6]=unit(v[:,3:6]/scale)
    seat=plate(ART_METAL+'silver.png',.35,.245,0,[(.95,.934),(1,.985),(.86,1.125)])
    return [band,seat,(texture,v,f)]


def transform(parts, fn):
    """Transport normals by the local inverse transpose, including curved finger fits."""
    result=[]
    for tex,v,f in parts:
        out=v.copy()
        p=v[:,:3]
        out[:,:3]=fn(p)
        jac=np.stack([(fn(p+axis*.0001)-fn(p-axis*.0001))/.0002 for axis in np.eye(3)],axis=1)
        out[:,3:6]=unit(np.einsum('ni,nij->nj',v[:,3:6],np.linalg.inv(jac).transpose(0,2,1)))
        result.append((tex,out,f))
    return result


def nif(name, parts, collision, original):
    rows=[None]
    children=[]
    polished_shapes=[]
    for i,(tex,v,f) in enumerate(parts):
        start=len(rows)
        polished=not any(word in tex.lower() for word in ('rusty','stone_6th','corpusmeat','wood_6th'))
        (polished_shapes if polished else children).append(start)
        shine=.51 if polished else .14
        props=[start+2,start+3,start+5]
        rows.extend([block('NiTriShape',object_data(f'{name} {i}',props)+pack('<ii',start+1,-1)),
                     block('NiTriShapeData',encode([(v,f)],False)),
                     block('NiMaterialProperty',named('')+pack('<H14f',0,1,1,1,1,1,1,shine,shine,shine,0,0,0,38 if polished else 12,1)),
                     block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,start+4,3,2,0)+bytes(24)),
                     source(tex),block('NiSpecularProperty',named('')+pack('<H',1))])
    if polished_shapes:
        i=len(rows)
        children.append(i)
        env=object_data('')+refs(())+pack('<12f5IB4f3h',1,0,0,0,1,0,0,0,1,0,0,0,
                                          2,3,2,2,i+2,0,1,0,0,0,0,-75,0)
        rows.extend([block('NiNode',object_data('Polished surfaces')+refs([*polished_shapes,i+1])+refs((i+1,))),
                     block('NiTextureEffect',env),source(ART_METAL+'reflection.png')])
    if original:
        # Keep the original pickup/collision shape and origin, even on the new Moon-and-Star.
        stock=collision or [(v,f) for _,v,f in original]
        i=len(rows)
        children.append(i)
        rows.extend([node('RootCollisionNode','Collision',(i+1,)),
                     block('NiTriShape',object_data('Collision shape')+pack('<ii',i+2,-1)),
                     block('NiTriShapeData',encode(stock,True))])
    rows[0]=node('NiNode',name,children)
    return HEADER+pack('<I',len(rows))+b''.join(rows)+refs((0,))


def build(name,path):
    basis,offset=frame(name)
    src=list(surfaces(path,allow_untextured=True))
    original=[(t,v,f) for t,v,f in src if t]
    collision=[(v,f) for t,v,f in src if t is None]
    canonical=transform(original,lambda p:p@basis.T-offset)
    radii=section_radius(canonical)
    radius=np.median(radii)
    handmade=name in ('c_ring_moonnstar','c_ring_hircine') or name.startswith('c_art_ring_')
    if handmade:
        if name=='c_ring_moonnstar':
            canonical=moon_and_star()
        elif name=='c_ring_hircine':
            canonical=hircine(canonical)
        else:
            canonical=signet(name,original)
        world=transform(canonical,lambda p:(p*(radius/.84)+offset)@basis)
    else:
        canonical=[(t,*round_casting(v,f,radius)) for t,v,f in canonical]
        world=transform(canonical,lambda p:(p+offset)@basis)
        radii=section_radius(canonical)
    world_bytes=nif(name,world,collision,original)
    for directory in (WORLD,OVERLAY):
        (directory/(name+'.nif')).write_bytes(world_bytes)
    for view in ('tp','fp'):
        for side in ('r','l'):
            def finger(p):
                if handmade:
                    q=p*[-1,1,-1]
                    if name.startswith('c_art_ring_'):
                        q[:,2]=.44*np.arcsinh(q[:,2]/.46)
                    return fitted(q,view,side)
                angle=np.arctan2(p[:,1],p[:,0])
                inner=np.interp(angle,np.arange(len(radii))*2*np.pi/len(radii),radii,period=2*np.pi)
                r=np.linalg.norm(p[:,:2],axis=1)
                q=p.copy()
                q[:,:2]*=((.84+(r-inner)*.84/radius)/np.maximum(r,1e-8))[:,None]
                # Long plaques run along the finger. Compress their ends to clear the knuckles.
                q[:,2]=.84*np.arcsinh(p[:,2]/radius)
                return fitted(q,view,side)
            worn=transform(canonical,finger)
            (WORN/f'{name}_{view}_{side}.nif').write_bytes(nif(name,worn,[],[]))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    args=parser.parse_args()
    WORLD.mkdir(parents=True,exist_ok=True)
    OVERLAY.mkdir(parents=True,exist_ok=True)
    WORN.mkdir(parents=True,exist_ok=True)
    for ring in FRAMES:
        build(ring,args.source/(ring+'.nif'))
