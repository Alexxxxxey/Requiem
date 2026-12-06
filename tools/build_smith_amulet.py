"""Assemble smith amulets using one set of body and clothing fits."""
import json
from math import tau
from pathlib import Path
from struct import pack

import numpy as np
from PIL import Image
from scipy.spatial import Delaunay

from build_light_wisp import block, named, object_data, refs
from build_offhand_throw_animation import HEADER
from build_requiem_cities_side_room import encode
from finish_loose_gems import source
from requiem_robert_texture_detail import encode_dds

ROOT = Path(__file__).resolve().parents[1]
FITS = ROOT / 'tools/body_assets/amulet_clothing_fits.json'
MODELS = ROOT / 'meshes/Requiem/smith_amulets'


def normalize(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def tube(path, radius):
    tangent = normalize(np.roll(path, -1, axis=0) - np.roll(path, 1, axis=0))
    axis = np.eye(3)[np.argmin(np.max(np.abs(tangent), axis=0))]
    side = normalize(np.cross(tangent, axis))
    up = np.cross(tangent, side)
    steps = 10
    angle = np.arange(steps) * tau / steps
    offset = side[:, None] * np.cos(angle)[:, None] + up[:, None] * np.sin(angle)[:, None]
    points = (path[:, None] + radius * offset).reshape(-1, 3)
    faces, uv = [], []
    for i in range(len(path)):
        for j in range(steps):
            a = i * steps + j
            b = i * steps + (j + 1) % steps
            c = ((i + 1) * steps + (j + 1) % steps) % len(points)
            d = ((i + 1) * steps + j) % len(points)
            faces.extend(((a, b, c), (a, c, d)))
            uv.append((i / len(path), j / steps))
    return points, np.array(faces), np.array(uv)


def crescent():
    # Two circular arcs meet at the horns. The small inner loop is a punched eye.
    radius, shift = 1.58, 1.30
    angle = np.deg2rad(63)
    tip_x, tip_z = radius * np.cos(angle), radius * np.sin(angle)
    inner = np.hypot(tip_x - shift, tip_z)
    start = np.arctan2(-tip_z, tip_x - shift)
    outer_arc = np.linspace(angle, tau - angle, 48)
    inner_arc = np.linspace(start, -tau - start, 32)[1:-1]
    outline = np.vstack((radius * np.column_stack((np.cos(outer_arc), np.sin(outer_arc))),
                         [shift, 0] + inner * np.column_stack((np.cos(inner_arc), np.sin(inner_arc)))))
    eye = np.array([-.57, 1.04])
    angle = -np.arange(24) * tau / 24
    hole = eye + .21 * np.column_stack((np.cos(angle), np.sin(angle)))
    vertices = np.vstack((outline, hole))
    middle = vertices[Delaunay(vertices).simplices].mean(axis=1)
    def inside(polygon):
        x, y = middle.T
        mask = np.zeros(len(x), bool)
        for (x1,y1),(x2,y2) in zip(polygon,np.roll(polygon,-1,axis=0)):
            if y1 != y2:
                mask ^= ((y1 > y) != (y2 > y)) & (x < x1 + (y-y1)*(x2-x1)/(y2-y1))
        return mask
    tris = Delaunay(vertices).simplices[inside(outline) & ~inside(hole)]
    contours = [np.arange(len(outline)), np.arange(len(outline),len(vertices))]
    edges, counts = np.unique(np.sort(tris[:, [0,1,1,2,2,0]].reshape(-1,2),axis=1),axis=0,return_counts=True)
    boundary = {tuple(sorted((i,j))) for loop in contours for i,j in zip(loop,np.roll(loop,-1))}
    assert set(map(tuple,edges[counts==1])) == boundary
    # Gravity places the centre of mass directly below the suspension hole.
    t = vertices[tris]
    area = np.abs(np.linalg.det(t[:,1:] - t[:,:1]))
    cx, cz = np.average(t.mean(1),axis=0,weights=area)-eye
    down = normalize(np.array([cx,cz]))
    vertices = (vertices-eye) @ np.array([[-down[1],-down[0]],[down[0],-down[1]]])
    x,z = vertices.T
    halves = [np.column_stack((x, np.full(len(x), y), z)) for y in (0.,.20)]
    faces = [*tris, *(tris[:,::-1]+len(x))]
    for loop in contours:
        for i,j in zip(loop,np.roll(loop,-1)):
            faces.extend(((i,j+len(x),j),(i,i+len(x),j+len(x))))
    return np.vstack(halves), np.asarray(faces), np.tile(vertices*.27+.5,(2,1))


def rounded_outline(points, passes=1):
    points = np.asarray(points, dtype=float)
    for _ in range(passes):
        following = np.roll(points, -1, axis=0)
        points = np.stack((.80*points + .20*following, .20*points + .80*following), axis=1).reshape(-1, 2)
    return points


def inside_loop(points, loop):
    x, z = points.T
    result = np.zeros(len(x), bool)
    for (x1,z1),(x2,z2) in zip(loop,np.roll(loop,-1,axis=0)):
        if z1 != z2:
            result ^= ((z1>z) != (z2>z)) & (x < x1+(z-z1)*(x2-x1)/(z2-z1))
    return result


def punched_plate(outline, thickness, relief, ridge=()):
    """Two solid faces, a modelled edge and a pierced eye at the suspension point."""
    outline = np.asarray(outline)
    area = np.sum(outline[:,0]*np.roll(outline[:,1],-1)-outline[:,1]*np.roll(outline[:,0],-1))
    if area < 0:
        outline = outline[::-1]
    angle = -np.arange(24)*tau/24
    hole = .208*np.column_stack((np.cos(angle),np.sin(angle)))
    loops = [outline, hole]
    x,z = np.mgrid[outline[:,0].min():outline[:,0].max():.14,
                   outline[:,1].min():outline[:,1].max():.14]
    interior = np.column_stack((x.ravel(),z.ravel()))
    interior = interior[inside_loop(interior,outline) & ~inside_loop(interior,hole)]
    if len(ridge):
        interior = np.vstack((interior,ridge))
    # Boundary samples already describe the edge; keep the relief grid clear of it.
    for loop in loops:
        for a,b in zip(loop,np.roll(loop,-1,axis=0)):
            edge=b-a
            fraction=np.clip(((interior-a)@edge)/(edge@edge),0,1)
            distance=np.linalg.norm(interior-a-fraction[:,None]*edge,axis=1)
            interior=interior[distance>.028]
    # Recover concave silhouette segments by subdividing any missing constrained edge.
    for _ in range(10):
        vertices = np.vstack((*loops,interior))
        faces = Delaunay(vertices).simplices
        mid = vertices[faces].mean(1)
        faces = faces[inside_loop(mid,loops[0]) & ~inside_loop(mid,loops[1])]
        edges, counts = np.unique(np.sort(faces[:,[0,1,1,2,2,0]].reshape(-1,2),axis=1),
                                  axis=0,return_counts=True)
        boundary = {tuple(edge) for edge in edges[counts==1]}
        offset = 0
        refined = []
        expected = set()
        for loop in loops:
            points = []
            for i,point in enumerate(loop):
                j=(i+1)%len(loop)
                edge=tuple(sorted((offset+i,offset+j)))
                expected.add(edge)
                points.append(point)
                if edge not in boundary:
                    points.append((point+loop[j])/2)
            offset += len(loop)
            refined.append(np.array(points))
        if expected == boundary:
            break
        loops = refined
    else:
        raise ValueError('Could not triangulate pierced silhouette')
    x,z = vertices.T
    back = np.column_stack((x,np.full(len(x),.025),z))
    front = back.copy()
    front[:,1] += thickness+relief(x,z)
    count=len(vertices)
    tris=[*faces, *(faces[:,::-1]+count)]
    base=0
    for loop in loops:
        for i in range(base,base+len(loop)):
            j=base+(i-base+1)%len(loop)
            tris.extend(((i,j+count,j),(i,i+count,j+count)))
        base+=len(loop)
    p=np.vstack((back,front));f=np.array(tris)
    used, f = np.unique(f,return_inverse=True)
    return p[used],f.reshape(-1,3),np.tile(vertices*.25+.5,(2,1))[used]


def silver_feather():
    outline=rounded_outline([(0,.34),(.26,.26),(.46,-.20),(.58,-.78),(.53,-1.48),
                             (.22,-1.21),(.49,-1.63),(.29,-2.16),(0,-2.63),
                             (-.27,-2.17),(-.39,-1.84),(-.17,-1.53),(-.45,-1.72),
                             (-.58,-1.05),(-.28,-.73),(-.58,-.91),(-.51,-.37),(-.26,.24)])
    def ridge(x,z):
        taper=np.clip((-z-.15)*3,0,1)*np.clip((z+2.6)*2,0,1)
        return (.075+.16*np.exp(-(x/.065)**2)-.08*np.abs(x))*taper
    spine=[(0,z) for z in np.arange(-2.48,-.3,.12)]
    return punched_plate(outline,.095,ridge,spine)


def steel_fork():
    outline=rounded_outline([(0,.35),(.26,.27),(.34,.06),(.29,-.18),(.15,-.38),
                             (.15,-.84),(.23,-.99),(.58,-1.24),(.81,-1.58),(.97,-2.20),
                             (.96,-2.34),(.83,-2.43),(.69,-2.36),(.53,-1.85),(.36,-1.56),
                             (0,-1.31),(-.36,-1.56),(-.53,-1.85),(-.69,-2.36),(-.83,-2.43),
                             (-.96,-2.34),(-.97,-2.20),(-.81,-1.58),(-.58,-1.24),(-.23,-.99),
                             (-.15,-.84),(-.15,-.38),(-.29,-.18),(-.34,.06),(-.26,.27)],2)
    def rounded_tines(x,z):
        center=np.interp(-z,[.90,1.34,1.75,2.38],[0,.44,.66,.84])
        return .105*np.exp(-((np.abs(x)-center)/.145)**2)
    return punched_plate(outline,.14,rounded_tines)


def ebony_drop():
    outline=rounded_outline([(0,.37),(.22,.31),(.34,.04),(.44,-.38),(.75,-1.05),
                             (.88,-1.54),(.83,-1.91),(.62,-2.23),(.3,-2.4),(0,-2.44),
                             (-.3,-2.4),(-.62,-2.23),(-.83,-1.91),(-.88,-1.54),
                             (-.75,-1.05),(-.44,-.38),(-.34,.04),(-.22,.31)],3)
    def crown(x,z):
        return .24*np.maximum(0,1-(x/.9)**2-((z+1.35)/1.20)**2)
    return punched_plate(outline,.14,crown)


def iron_link():
    angle=np.arange(48)*tau/48
    # A bent length of stock with long, straight sides and rounded ends.
    x=.52*np.cos(angle)
    z=.52*np.sin(angle)+np.where(np.sin(angle)>=0,-.17,-1.81)
    path=np.column_stack((x,np.full(len(x),.19),z))
    # Space sections evenly along the straight parts and the bends.
    points=[]
    for a,b in zip(path,np.roll(path,-1,axis=0)):
        count=int(np.ceil(np.linalg.norm(b-a)/.10))
        points.extend(a+(b-a)*t/count for t in range(count))
    path=np.array(points)
    p,f,uv=tube(path,.16)
    # Hammer flats break up the round stock while preserving the open bore.
    centers=np.repeat(path,10,axis=0)
    flats=1+.085*np.sin(tau*(11*uv[:,0]+uv[:,1]))+.045*np.cos(tau*19*uv[:,0])
    return centers+(p-centers)*flats[:,None],f,uv


def copper_tube():
    # A narrow strip rolled around a mandrel, with an open bore and a visible seam.
    angle=np.linspace(.13,tau+.035,48)
    widths=(-1.12,-1.085,1.085,1.12,1.12,-1.12)
    radii=(.345,.375,.375,.345,.268,.268)
    verts=[];uv=[];faces=[]
    for i,t in enumerate(angle):
        for j,(x,r) in enumerate(zip(widths,radii)):
            verts.append((x,.4+r*np.cos(t),-.65+r*np.sin(t)))
            uv.append((x*.3+.5,t/tau))
            if i:
                a=(i-1)*len(radii)+j;b=(i-1)*len(radii)+(j+1)%len(radii)
                faces.extend(((a,a+len(radii),b),(b,a+len(radii),b+len(radii))))
    for end,reverse in [(0,False),((len(angle)-1)*len(radii),True)]:
        for t in [(0,1,5),(1,2,5),(2,4,5),(2,3,4)]:
            faces.append(tuple(end+i for i in (t[::-1] if reverse else t)))
    # Orient every outer wall toward the viewer at the seam.
    faces=np.array(faces)
    verts=np.array(verts)
    if np.cross(verts[faces[0,1]]-verts[faces[0,0]],verts[faces[0,2]]-verts[faces[0,0]])[1]<0:
        faces=faces[:,::-1]
    lug=rounded_outline([(-.21,-.67),(.21,-.67),(.27,-.18),(.3,.08),(.20,.26),(0,.31),
                         (-.20,.26),(-.3,.08),(-.27,-.18)],2)
    p,f,tex=punched_plate(lug,.135,lambda x,z:0.)
    # Curl the base of the tab onto the rear wall without closing the bore.
    p[:,1]+=.15*np.clip((-p[:,2]-.16)/.5,0,1)
    return np.vstack((verts,p)),np.vstack((faces,f+len(verts))),np.vstack((uv,tex))


# Each pendant is authored once, with its suspension eye at the origin.
# Designs receive no clothing data. The shared assembly places the pendant.
PENDANTS = {
    'crescent': ('Copper crescent', crescent),
    'iron_link': ('Iron link', iron_link),
    'silver_feather': ('Silver feather', silver_feather),
    'copper_tube': ('Copper tube', copper_tube),
    'steel_fork': ('Steel fork', steel_fork),
    'ebony_drop': ('Ebony drop', ebony_drop),
}


def geometry(fit, ground=False, design='crescent'):
    path = np.array(fit['cord'])
    theta = np.arange(len(path))*tau/len(path)
    anchor, slope = fit['anchor'], fit['slope']
    if ground:
        # Undone from the neck and laid on a surface; keep the eye at z=104.4
        # in this working frame before rotating the entire necklace flat.
        path = np.column_stack((4.9*np.sin(theta),np.full(len(theta),.44),113-8*np.cos(theta)))
        anchor, slope = 0., 0.
        if design != 'crescent':
            # The bail props up the eye while the rest of the loose cord lies flat.
            anchor, slope = .25, .09
            path[:,1]=.115+.505*np.maximum(0,np.cos(theta))**20
    cord = tube(path,.115)
    label, make_pendant = PENDANTS[design]
    p,f,uv = make_pendant()
    eye_height = 104.4 if ground else fit.get('eye_height', 104.4)
    p[:,1] += anchor + slope*p[:,2]
    p[:,2] += eye_height
    angle = np.arange(36)*tau/36
    # Bail in the sagittal plane, through the eye and around the horizontal cord.
    z = eye_height + .44*(1+np.cos(angle))
    y = anchor + .10 + (path[0,1]-anchor-.10)*(1+np.cos(angle))/2 + .34*np.sin(angle)
    link = tube(np.column_stack((np.zeros(len(z)), y, z)),.065)
    return [('Leather',cord),(label,(p,f,uv)),(label.split()[0]+' bail' if design!='crescent' else 'Copper link',link)]


def native(groups, fit, ground):
    rows = [None]
    shapes = []
    inv = np.linalg.inv(fit['bind'])
    crescent_model = groups[1][0] == 'Copper crescent'
    for label,(p,faces,uv) in groups:
        if ground:
            if crescent_model:
                p = np.column_stack((p[:,0],p[:,2]-112,-p[:,1]+.68))
            else:
                p = np.column_stack((p[:,0],112-p[:,2],p[:,1]))
        else:
            p = p@inv[:3,:3].T + inv[:3,3]
        a,b,c = p[faces].transpose(1,0,2)
        n = np.zeros_like(p)
        for col in faces.T:
            np.add.at(n,col,np.cross(b-a,c-a))
        verts = np.column_stack((p,normalize(n),uv,np.ones((len(p),4))))
        metal = label != 'Leather'
        metal_name = label.split()[0].lower()
        shine = {'iron':.37, 'ebony':.62}.get(metal_name,.72) if metal else .06
        material = named(label)+pack('<H14f',0,1,1,1,1,1,1,shine,shine,shine,0,0,0,36 if metal else 5,1)
        ix = len(rows)
        shapes.append(ix)
        texture = metal_name if metal else 'cord'
        if label == 'Silver feather':
            texture = 'feather'
        tex = 'smith_amulets\\' + texture + '.dds'
        rows += [block('NiTriShape',object_data(label,(ix+2,ix+3,ix+5))+pack('<ii',ix+1,-1)),
                 block('NiTriShapeData',encode([(verts,faces)],False)),
                 block('NiMaterialProperty',material),
                 block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,ix+4,3,2,0)+bytes(24)),
                 source('textures\\Requiem\\'+tex),block('NiSpecularProperty',named('')+pack('<H',int(metal)))]
    rows[0] = block('NiNode',object_data('Crescent amulet' if crescent_model else groups[1][0]+' amulet')+refs(shapes)+refs(()))
    return HEADER+pack('<I',len(rows))+b''.join(rows)+refs((0,))


if __name__ == '__main__':
    fits = json.loads(FITS.read_text())
    for design in PENDANTS:
        worn_dir = MODELS/design
        worn_dir.mkdir(parents=True, exist_ok=True)
        for key,fit in fits.items():
            (worn_dir/(key+'.nif')).write_bytes(native(geometry(fit,design=design),fit,False))
        fit = fits['bare_f']
        (MODELS/(design+'.nif')).write_bytes(native(geometry(fit,ground=True,design=design),fit,True))
    texture_dir = ROOT / 'textures/Requiem/smith_amulets'
    y,x = np.mgrid[:64,:128]
    leather = np.sin(x*tau/16+y*tau/32) + .36*np.cos(x*tau/8)
    hammer = np.cos(x*tau/32+.8*np.sin(y*tau/32)) * np.sin(y*tau/16+.6*np.cos(x*tau/64))
    for name,color,relief,depth in [('cord',(72,45,33),leather,.21),
                                   ('copper',(169,91,62),hammer,.11),
                                   ('iron',(92,86,79),hammer,.26),
                                   ('silver',(193,194,187),hammer,.075),
                                   ('steel',(137,148,151),hammer,.13),
                                   ('ebony',(47,44,52),hammer,.035)]:
        grain = 1 + (.08 if name == 'cord' else .025)*relief
        diffuse = Image.fromarray((grain[:,:,None]*color).astype('uint8'))
        dx = (np.roll(relief,-1,1)-np.roll(relief,1,1))*depth
        dy = (np.roll(relief,-1,0)-np.roll(relief,1,0))*depth
        normals = normalize(np.stack((-dx,dy,np.ones_like(dx)),axis=-1))
        normal = Image.fromarray(np.uint8((normals+1)*127.5))
        (texture_dir/(name+'.dds')).write_bytes(encode_dds(diffuse))
        (texture_dir/(name+'_n.dds')).write_bytes(encode_dds(normal))

    # Two chased lines catch light beside the raised shaft of the silver feather.
    v,u=np.mgrid[:256,:256]/256
    across=(u-.5)*4
    down=(np.where(v>.70,v-1,v)-.5)*4
    mask=np.clip((-down-.17)*5,0,1)*np.clip((down+2.55)*5,0,1)
    grooves=np.exp(-((np.abs(across)-.047)/.021)**2)
    for start in [-.79,-1.62,-2.14]:
        grooves+=.54*np.exp(-((down-start-.67*np.abs(across))/.024)**2)*np.clip(np.abs(across)*9,0,1)
    height=-mask*grooves
    brushed=.014*np.sin(138*across+92*down)+.013*np.cos(56*down-23*across)
    color=(1+brushed+height*.31)[:,:,None]*[193,194,187]
    diffuse=Image.fromarray(np.uint8(color.clip(0,255)))
    dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.32
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.32
    normals=normalize(np.stack((-dx,dy,np.ones_like(dx)),axis=-1))
    normal=Image.fromarray(np.uint8((normals+1)*127.5))
    (texture_dir/'feather.dds').write_bytes(encode_dds(diffuse))
    (texture_dir/'feather_n.dds').write_bytes(encode_dds(normal))
