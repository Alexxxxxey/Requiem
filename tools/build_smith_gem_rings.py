"""Build the nine stone-set smith's rings from the approved jewelry sheets."""
from math import tau
from struct import pack

import numpy as np
from scipy.spatial import ConvexHull

from build_light_wisp import block, named, object_data, refs
from build_offhand_throw_animation import HEADER
from build_plain_smith_rings import MODEL, ROOT, geometry as band_geometry, fitted
from build_requiem_cities_side_room import encode, surfaces
from finish_loose_gems import CABOCHONS, OPACITY, source

# Band, stone, mount, setting metal, half-width of stone across/along finger.
DESIGNS = {
    'copper_garnet': ('copper','garnet','bezel','copper',.225,.226),
    'silver_moonstone': ('silver','moonstone','bezel','silver',.252,.196),
    'gold_onyx': ('gold','onyx','bezel','gold',.248,.226),
    'copper_jade': ('copper','jade','tabs','copper',.295,.215),
    'silver_garnet': ('silver','garnet','tabs','silver',.278,.208),
    'copper_onyx': ('copper','onyx','tabs','copper',.29,.21),
    'gold_diamond': ('gold','diamond','bezel','gold',.208,.197),
    'silver_sapphire': ('silver','sapphire','tabs','silver',.275,.209),
    'ebony_garnet': ('ebony','garnet','bezel','copper',.244,.238),
}

# Width along the palm, width across the head, and relief of the complete mount.
# Both hands use the same design. A signet flares more than a strap-set stone.
PROFILES = {
    'copper_garnet': (.32, .54, .67),
    'silver_moonstone': (.27, .49, .62),
    'gold_onyx': (.33, .60, .65),
    'copper_jade': (.30, .47, .75),
    'silver_garnet': (.27, .45, .74),
    'copper_onyx': (.32, .48, .72),
    'gold_diamond': (.27, .55, .60),
    'silver_sapphire': (.28, .46, .74),
    'ebony_garnet': (.37, .61, .68),
}


def bezel(rx, rz):
    # Rolled lip turns over the girdle. The sloped foot follows the shoulder.
    section = [(.76,.925),(1.05,.925),(1.15,.967),(1.15,1.052),
               (1.11,1.078),(.965,1.087),(.925,1.072),(.925,1.014),(.76,.984)]
    count=48
    points=[];uv=[];faces=[]
    for i in range(count):
        theta=i*tau/count
        for j,(r,h) in enumerate(section):
            points.append((rx*r*np.cos(theta),h,-rz*r*np.sin(theta)))
            uv.append((i/count,j/len(section)))
            a=i*len(section)+j
            b=((i+1)%count)*len(section)+j
            c=((i+1)%count)*len(section)+(j+1)%len(section)
            d=i*len(section)+(j+1)%len(section)
            faces.extend(((a,b,c),(a,c,d)))
    return np.array(points),np.array(faces),np.array(uv)


def tabs(rx, rz):
    # Two short straps are forged up from the shoulders and fold over the stone.
    section=[(.77,1.068),(.83,1.097),(.96,1.096),(1.13,1.052),
             (1.30,.962),(1.54,.903),(1.62,.889),(1.45,.861),
             (1.15,.895),(.99,.961),(.92,1.036),(.80,1.047)]
    points=[];uv=[];faces=[]
    for sign in (-1,1):
        offset=len(points)
        for side in (-1,1):
            for i,(r,h) in enumerate(section):
                width=rz*(.70 if r<1.17 else .70-(r-1.17)*.40)
                points.append((sign*rx*r,h,side*width))
                uv.append((r,side*.4+.5))
        n=len(section)
        # Fill the concave strap profile with triangles from its upper and lower edges.
        end=[(0,1,11),(1,10,11),(1,2,10),(2,9,10),(2,3,9),(3,8,9),
             (3,4,8),(4,7,8),(4,5,7),(5,6,7)]
        local=end+[(a+n,c+n,b+n) for a,b,c in end]
        for j in range(n):
            k=(j+1)%n
            local.extend(((j,k+n,k),(j,j+n,k+n)))
        faces.extend(tuple(offset+i for i in (f if sign==1 else f[::-1])) for f in local)
    return np.array(points),np.array(faces),np.array(uv)


def geometry(design):
    metal,gem,style,setting,rx,rz=DESIGNS[design]
    # Widen the shoulders continuously into the head while retaining the fitted bore.
    palm, head, relief = PROFILES[design]
    band,faces,uv=band_geometry('gold')
    radius = np.hypot(band[:,0], band[:,1])
    shoulder = np.maximum(0, band[:,1] / radius) ** 4
    band[:,2] *= (palm + (head - palm) * shoulder) / np.ptp(band[:,2])
    setting_points, setting_faces, setting_uv = bezel(rx,rz) if style=='bezel' else tabs(rx,rz)
    # Compress stone and mount about the same seat to preserve contact at the girdle.
    seat = .865 if style == 'tabs' else .945
    setting_points[:,1] = seat + (setting_points[:,1] - seat) * relief
    groups=[(metal,band,faces,uv),(setting,setting_points,setting_faces,setting_uv)]
    quality='flawless' if gem=='diamond' else 'regular'
    (texture,vertices,faces),=surfaces(ROOT/'meshes/Requiem/gems'/f'{gem}_{quality}.nif')
    p=vertices[:,:3]
    xy=p[:,:2]-(p[:,:2].max(0)+p[:,:2].min(0))/2
    # Size each loose cut to the seat along every radial direction.
    hull=ConvexHull(xy).equations
    radial=(xy@hull[:,:2].T/-hull[:,2]).max(1)
    length=np.linalg.norm(xy,axis=1)
    xy*=np.divide(radial,length,out=np.ones_like(radial),where=length>1e-8)[:,None]
    height=(p[:,2]-p[:,2].min())/np.ptp(p[:,2])
    # The brilliant has a deeper pavilion; seat its widest facet row under the lip.
    base_height=.887 if gem=='diamond' else .941
    stone=np.column_stack((xy[:,0]*rx,base_height+height*(.273 if gem in CABOCHONS else .31),-xy[:,1]*rz))
    stone[:,1] = seat + (stone[:,1] - seat) * relief
    groups.append((gem,stone,faces,vertices[:,6:8]))
    return groups


def ground_pose(groups):
    # Find the resting tilt supported by the back of the band and the setting.
    union=np.concatenate([p for _,p,_,_ in groups])
    angles=np.linspace(-.20,.20,241)
    low=(union[:,1,None]*np.sin(angles)+union[:,2,None]*np.cos(angles)).min(0)
    angle=angles[low.argmax()]
    def lay(p):
        x,y,z=p.T
        return np.column_stack((x,y*np.cos(angle)-z*np.sin(angle),
                                y*np.sin(angle)+z*np.cos(angle)-low.max()))
    return lay


def native_ring(design, groups, transform):
    rows=[None];nodes=[]
    gem=DESIGNS[design][1]
    for i,(key,p,faces,uv) in enumerate(groups):
        is_gem=i==2
        quality='flawless' if gem=='diamond' else 'regular'
        opacity=OPACITY.get(key,(1.,1.))[int(quality=='flawless')] if is_gem else 1.
        folder='gems' if is_gem else 'smith_rings'
        texture=key+'_'+quality if is_gem else key
        env=('polish_soft' if key in CABOCHONS else 'polish_cut') if is_gem else 'reflection'
        xyz=transform(p)
        a,b,c=xyz[faces].transpose(1,0,2);cross=np.cross(b-a,c-a)
        n=np.zeros_like(xyz)
        for col in faces.T:np.add.at(n,col,cross)
        if key in CABOCHONS:
            # Weld only the shading of the polished dome across the loose model's UV seams.
            _,ix=np.unique(xyz.round(6),axis=0,return_inverse=True)
            smooth=np.zeros((ix.max()+1,3));np.add.at(smooth,ix,n);n=smooth[ix]
        n/=np.maximum(1e-12,np.linalg.norm(n,axis=1,keepdims=True))
        color=np.ones((len(p),4));color[:,3]=opacity
        data=encode([(np.column_stack((xyz,n,uv,color)),faces)],False)
        start=len(rows);nodes.append(start)
        props=[start+1,start+4,start+6]+([start+9] if opacity<1 else [])
        effect=object_data('')+refs(())+pack('<12f5IB4f3h',1,0,0,0,1,0,0,0,1,0,0,0,
                                            2,3,2,2,start+8,0,1,0,0,0,0,-75,0)
        shine=.94 if is_gem else .74
        rows.extend([block('NiNode',object_data(key)+refs((start+7,start+2))+refs((start+7,))),
                     block('NiMaterialProperty',named(key)+pack('<H14f',0,1,1,1,1,1,1,shine,shine,shine,0,0,0,45,opacity)),
                     block('NiTriShape',object_data(('Band','Setting','Stone')[i],props)+pack('<ii',start+3,-1)),
                     block('NiTriShapeData',data),
                     block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,start+5,3,2,0)+bytes(24)),
                     source(f'textures\\Requiem\\{folder}\\{texture}.png'),
                     block('NiSpecularProperty',named('')+pack('<H',1)),
                     block('NiTextureEffect',effect),source(f'textures\\Requiem\\{folder}\\{env}.png')])
        if opacity<1:rows.append(block('NiAlphaProperty',named('')+pack('<HB',237,0)))
    rows[0]=block('NiNode',object_data(design)+refs(nodes)+refs(()))
    return HEADER+pack('<I',len(rows))+b''.join(rows)+refs((0,))


if __name__=='__main__':
    for design in DESIGNS:
        groups=geometry(design)
        (MODEL/(design+'.nif')).write_bytes(native_ring(design,groups,ground_pose(groups)))
        for view in ('tp','fp'):
            for side in ('l','r'):
                (MODEL/f'{design}_{view}_{side}.nif').write_bytes(
                    native_ring(design,groups,lambda p:fitted(p,view,side)))
