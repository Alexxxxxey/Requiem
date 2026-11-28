"""Fit the native Eight Plates facade to the installed hall, gallery and entrances."""
import argparse
from collections import defaultdict
from pathlib import Path

import numpy as np

from build_requiem_cities_side_room import cut, encode_model, surfaces
from requiem_cities_eight_plates import ADVANCE, HALL_WINDOWS, MESH, SHELL_OFFSET
from build_requiem_cities_inn_hall import fan
from build_requiem_cities_lucky_exterior import crop, directions
from requiem_cities_facades import (BASE, EDGE, REVEAL, WALL, Elevation, ROOF,
                                   CORNER_TRIM, CORNER_REPEAT, fit_corner_trims)

OUTPUT = Path(__file__).resolve().parents[1]/'optional/requiem_cities/meshes'/MESH.replace('\\','/')


def extend(groups, axis, plane, low, high):
    """Keep both native ends; tile an inserted strip across each cut face."""
    result=defaultdict(list)
    for texture,parts in groups.items():
        triangles=[]
        def fan(poly):
            for i in range(1,len(poly)-1):
                triangle=poly[[0,i,i+1]]
                if np.linalg.norm(np.cross(triangle[1,:3]-triangle[0,:3],
                                           triangle[2,:3]-triangle[0,:3]))>1e-6:
                    triangles.append(triangle)
        for vertices,faces in parts:
            for tri in vertices[faces]:
                for lower,shift in ((True,low),(False,high)):
                    poly=cut(tri,axis,plane,lower)
                    if len(poly):
                        poly[:,axis]+=shift
                        fan(poly)
                ends={}
                for a,b in zip(tri,np.roll(tri,-1,axis=0)):
                    if (a[axis]<plane)!=(b[axis]<plane):
                        ends[a[axis]<plane]=a+(b-a)*((plane-a[axis])/(b[axis]-a[axis]))
                if len(ends)!=2: continue
                foot=np.array([ends[False],ends[True]])
                top=foot.copy()
                foot[:,axis]+=low
                top[:,axis]+=high
                normal=np.cross(foot[1,:3]-foot[0,:3],top[1,:3]-foot[0,:3])
                size=np.linalg.norm(normal)
                if size<1e-6: continue
                if axis != 2:
                    foot[:,3:6]=top[:,3:6]=normal/size
                # Integer repeats meet the original UVs at both seams.
                if texture:
                    along=np.eye(3)[axis]
                    tri_axis=tri[1:,:3]-tri[0,:3]
                    grad=np.linalg.lstsq(tri_axis,tri[1:,6:8]-tri[0,6:8],rcond=None)[0]
                    uv_direction=along@grad
                    if axis == 2:
                        top[:,6:8] += np.rint((high-low)*uv_direction)
                    else:
                        # Exterior trim is a painted horizontal band. Preserve
                        # its V coordinate around the perimeter, even on bevels.
                        uv_axis=int(np.argmax(np.abs(uv_direction))) if texture.lower()==ROOF.lower() else 0
                        count=round((high-low)/240)
                        top[:,6+uv_axis]+=np.sign(uv_direction[uv_axis])*count
                fan(np.vstack((foot,top[::-1])))
        v,f=np.unique(np.concatenate(triangles),axis=0,return_inverse=True)
        result[texture].append((v,f.reshape(-1,3)))
    return result


# Local height chosen above the upper door hood, with the kitchen chimney base
# inside the roof and its mouth exposed. All three use the same shell origin.
DECK_Z = 382.
RIM_RISE = 10.
STREET_Y = -342.205 - ADVANCE
PLINTH_Z = -128.
FOUNDATION_BOTTOM = -384.
FOUNDATION_TOP = -156.30
FOUNDATION_OFFSET = -23.756
PORTAL_TOP = 351.
PORTAL_SPAN = (154.,399.)
BUILDING_CORNERS = np.array([(-148,STREET_Y), (698,STREET_Y), (698,342),
                            (-388,342), (-544,-11), (-544,-139),
                            (-401,-427), (-401,-735)], dtype=float)


def building_outline():
    # The two inner bends are the starts of the gallery and the dining bay.
    # The street bevel keeps the crates and stair approach outside the wall.
    corners = BUILDING_CORNERS
    edges, inward, _ = directions(corners)
    outline = []
    for i,p in enumerate(corners):
        entry,leave = edges[i-1],edges[i]
        turn = np.arctan2(entry[0]*leave[1]-entry[1]*leave[0],entry@leave)
        if abs(turn-np.pi/2)<.001:
            outline.extend((p-CORNER_TRIM*entry,p+CORNER_TRIM*leave))
            continue
        radius = 42.
        trim = radius*np.tan(abs(turn)/2)
        start = p-trim*entry
        center = start+np.sign(turn)*radius*inward[i-1]
        a = start-center
        for angle in np.linspace(0,turn,1+int(np.ceil(abs(turn)/np.radians(12)))):
            c,s = np.cos(angle),np.sin(angle)
            outline.append(center+[c*a[0]-s*a[1],s*a[0]+c*a[1]])
        # At the street wall split the mesh at the doorway and at the ends of
        # its moulding. The floor line disappears before the wall turns away.
        if i==0:
            outline.extend([[x,STREET_Y] for x in (60.,102.,*PORTAL_SPAN,448.,490.)])
    return np.asarray(outline)


def plaster_v(z):
    return .16+.70*np.abs(np.asarray(z)/128 % 2-1)


def foundation_v(z):
    # House 26 uses essentially the full wall sheet between the ground and
    # the lower trim. The small margins keep the native atlas edge off the wall.
    return .002+.996*(FOUNDATION_TOP-np.asarray(z))/(FOUNDATION_TOP-FOUNDATION_BOTTOM)


def foundation_u(outline,insets):
    edge = outline+FOUNDATION_OFFSET*insets
    distance = np.r_[0,np.cumsum(np.linalg.norm(np.roll(edge,-1,axis=0)-edge,axis=1))]
    # A long straight foundation wall on house 26 repeats about every 233 units.
    # Close on a whole repeat so the first and last corner meet on the same texel.
    return distance*(round(distance[-1]/233)/distance[-1])


def original_entrances(shell,original,outline,base_u):
    # Keep both reveals at their in-game size in one strip of vanilla house 26.
    # The adjacent facade profile comes from the same straight street wall.
    left,right = PORTAL_SPAN
    portal = np.flatnonzero(np.isclose(outline[:,0],left) & np.isclose(outline[:,1],STREET_Y)).item()
    u_origin = np.linalg.norm(np.diff(outline[:portal+1],axis=0),axis=1).sum()-left
    # Match the plaster on the native door panel to its neighbouring wall.
    # The reveal, door sill, rounded jamb and their UVs come from the original.
    grouped = defaultdict(list)
    for tex,v,f in original:
        if not tex:
            continue
        for tri in v[f]:
            poly = crop(tri,[(0,left,False),(0,right,True),(1,-195,True),(2,PORTAL_TOP,True)])
            if len(poly)<3:
                continue
            height = poly[:,2].mean()
            flat_plaster = tex in (BASE,WALL) and np.ptp(poly[:,1])<.01
            if flat_plaster and (height>176.46 or height<128):
                pieces = [poly]
                for z in (-256.,0.,256.):
                    pieces = [part for q in pieces for part in
                              ((cut(q,2,z,True),cut(q,2,z,False)) if q[:,2].min()<z<q[:,2].max() else (q,))]
                material = BASE if height>PLINTH_Z else WALL
                for piece in pieces:
                    if material==WALL:
                        piece[:,6]=np.interp(piece[:,0],(left,right),base_u[portal:portal+2])
                        piece[:,7]=foundation_v(piece[:,2])
                    else:
                        piece[:,6]=(u_origin+piece[:,0])/256
                        piece[:,7]=plaster_v(piece[:,2])
                    piece[:,3:6]=(0,-1,0)
                    piece[:,8:11]=1
                    grouped[material].extend(fan(piece))
            else:
                grouped[tex].extend(fan(poly))
    for tex,triangles in grouped.items():
        vertices,indices = np.unique(np.concatenate(triangles),axis=0,return_inverse=True)
        vertices[:,1] -= ADVANCE
        part = (vertices,indices.reshape(-1,3))
        shell[tex].append(part)
        shell[None].append(part)


def walls(elevation,outline,insets,base_u,trims):
    # Native dimensions of the street cross-section at x=160. The ledge of
    # the upper doorway tapers into the plaster on either side of the entrance.
    # Away from the doors the tall dining hall has one continuous plaster face.
    brim = np.clip(np.minimum((outline[:,0]-60)/42,(490-outline[:,0])/42),0,1)
    brim *= np.isclose(outline[:,1],STREET_Y)
    profile = ((FOUNDATION_BOTTOM,FOUNDATION_OFFSET),(FOUNDATION_TOP,FOUNDATION_OFFSET),(PLINTH_Z,0.),
               (0.,0.),(128.,0.),(137.179,-23.756),(148.096,-23.756),
               (157.788,-6.06),(176.456,0.),(256.,0.),(PORTAL_TOP,0.),(DECK_Z,0.))
    distance = np.r_[0,np.cumsum(np.linalg.norm(np.roll(outline,-1,axis=0)-outline,axis=1))]
    for i,p in enumerate(outline):
        j = (i+1)%len(outline)
        arch = np.isclose(p[1],STREET_Y) and np.allclose(outline[[i,j],0],PORTAL_SPAN)
        ids = [i,j]
        for k,((bottom,lo),(top,hi)) in enumerate(zip(profile,profile[1:])):
            if arch and bottom<PORTAL_TOP:
                continue
            width = 1 if top<=PLINTH_Z else brim[ids,None]
            rows = []
            for z,depth in ((bottom,lo),(top,hi)):
                xy = outline[ids]+insets[ids]*depth*width
                rows.append(np.column_stack((xy,[z,z])))
            u = distance[i:i+2]/256
            if k==0:
                tex = WALL
                u = base_u[i:i+2]
                vertical_uv = foundation_v([bottom,top])
            elif k==1 or k in (4,5) and np.any(brim[ids]):
                tex = REVEAL if k==5 else EDGE
                vertical_uv = (1.,0.)
            elif k in (6,7) and np.any(brim[ids]):
                tex = WALL
                vertical_uv = (1-(bottom-148)/256,1-(top-148)/256)
            else:
                tex = BASE
                # Mirror the untrimmed portion of the native plaster atlas at
                # full texture scale.
                vertical_uv = plaster_v([bottom,top])
            if i in trims and tex in (BASE,WALL):
                tex = REVEAL
                uv = [np.column_stack((np.full(2,z/CORNER_REPEAT),trims[i]))
                      for z in (bottom,top)]
            else:
                uv = [np.column_stack((u,[v,v])) for v in vertical_uv]
            elevation.grid(tex,rows,uv)


def level_roof(elevation,outline,insets):
    # The wall, both bevels and the deck share each corner vertex in plan.
    rings = []
    for depth,rise in ((0,0),(9,RIM_RISE),(17,RIM_RISE),(26,0)):
        xy = outline+depth*insets
        row = np.column_stack((xy,np.full(len(xy),DECK_Z+rise)))
        rings.append(np.vstack((row,row[0])))
    distance = np.r_[0,np.cumsum(np.linalg.norm(np.diff(rings[0][:,:2],axis=0),axis=1))]
    uv = [np.column_stack((distance/128,np.full_like(distance,v))) for v in (1.,.66,.34,0.)]
    elevation.grid(EDGE,rings,uv)
    deck = rings[-1][:-1]
    center = deck.mean(axis=0)
    # This hall is star-shaped from the middle. The check also prevents a
    # folded or inverted triangle if someone changes the west bay later.
    a = deck[:,:2]-center[:2]
    b = np.roll(a,-1,axis=0)
    assert np.all(a[:,0]*b[:,1]-a[:,1]*b[:,0]>0)
    pts = np.vstack((center,deck))
    normals = np.tile((0.,0.,1.),(len(pts),1))
    vertices = np.column_stack((pts,normals,pts[:,:2]/256,np.ones((len(pts),4))))
    ids = np.arange(1,len(pts))
    part = (vertices,np.column_stack((np.zeros_like(ids),ids,np.roll(ids,-1))))
    elevation.groups[ROOF].append(part)
    elevation.groups[None].append(part)


def bridge_canopy(elevation):
    # A rounded plaster return above the arched bridge entrance. Both ends
    # and the rear of the soffit run into the wall over the original reveal.
    us = np.linspace(-1,1,29)
    xs = 279.3+103*us
    sweep = np.sqrt(np.maximum(0,1-us**2))
    rows = []
    for projection,height in ((0,351),(.88,351),(.98,355),(1,362),(.96,368),(.84,372),(.15,375),(0,365)):
        rows.append(np.column_stack((xs, -835-107*projection*sweep, height+6*sweep)))
    for i,(a,b) in enumerate(zip(rows,rows[1:])):
        tex = EDGE if i in (2,3) else ROOF if i>=4 else WALL
        uv = [[(x/256,.65+(y+855)/256-(z-365)/192) for x,y,z in row] for row in (a,b)]
        elevation.grid(tex,[a,b],uv)
    for x in (216,342):
        elevation.fit('ex_hlaalu_pole_01',(x,-878.,352.),scale=(.55,.64,.55),solid=True)


def pane_centre(vanilla):
    glass = np.concatenate([v[:,:3] for tex,v,_ in surfaces(vanilla/'ex_hlaalu_win_01.nif')
                            if tex and 'glass' in tex.lower()])
    return (glass.max(axis=0)+glass.min(axis=0))/2


def window_axes(vanilla):
    centre = pane_centre(vanilla)
    for x,y,z,yaw in HALL_WINDOWS:
        h = np.radians(yaw)
        outward = np.rint([np.sin(h),np.cos(h),0])
        # OpenMW positive yaw is clockwise. This is the actual interior glass
        # centre, including the small offset in the original NIF.
        pivot = np.array([x,y,z])+SHELL_OFFSET
        yield pivot + [centre[0]*np.cos(h)+centre[1]*np.sin(h),
                       -centre[0]*np.sin(h)+centre[1]*np.cos(h),centre[2]], outward


def mount_windows(elevation,vanilla,shell):
    walls = np.concatenate([v[f,:3] for tex,parts in shell.items() if tex and 'wall2_' in tex.lower()
                            for v,f in parts])
    glass = pane_centre(vanilla)
    for centre,outward in window_axes(vanilla):
        start = centre + 1500*outward
        hits = ray(walls,start,-outward)
        if not hits:
            raise ValueError(f'Missing exterior plaster opposite window {centre}')
        distance,index = hits[0]
        a,b,c = walls[index]
        n = np.cross(b-a,c-a)
        n /= np.linalg.norm(n)
        assert n@outward>.85 and abs(n[2])<.03, (centre,n)
        tangent = np.array([-n[1],n[0],0.])
        # Slide the frame along the actual wall so even the oblique kitchen
        # pane has the same lateral sightline from inside and outside.
        glass_depth = 2.5-glass[1]
        glass_pos = start - distance*outward + outward*(glass_depth/(n@outward))
        anchor = glass_pos - tangent*glass[0]+n*glass[1]-[0,0,glass[2]]
        elevation.fit('ex_hlaalu_win_01',anchor,np.arctan2(n[0],-n[1]))


def model(vanilla):
    shell = defaultdict(list)
    original = list(surfaces(vanilla/'ex_hlaalu_b_26.nif'))
    outline = building_outline()
    insets = directions(outline)[2]
    trims = fit_corner_trims(BUILDING_CORNERS,outline,insets)
    base_u = foundation_u(outline,insets)
    original_entrances(shell,original,outline,base_u)
    elevation = Elevation(shell,vanilla,surfaces)
    walls(elevation,outline,insets,base_u,trims)
    level_roof(elevation,outline,insets)
    mount_windows(elevation,vanilla,shell)
    bridge_canopy(elevation)
    return shell


def ray(tris,origin,direction):
    """Return the forward intersections in distance order, including their face indices."""
    a=tris[:,0]
    u=tris[:,1]-a
    v=tris[:,2]-a
    h=np.cross(direction,v)
    det=(u*h).sum(axis=1)
    inv=np.divide(1,det,out=np.zeros_like(det),where=np.abs(det)>1e-7)
    w=origin-a
    across=np.cross(w,u)
    p=(w*h).sum(axis=1)*inv
    q=across@direction*inv
    t=(v*across).sum(axis=1)*inv
    ids=np.flatnonzero((np.abs(det)>1e-7)&(t>=0)&(p>=-1e-7)&(q>=-1e-7)&(p+q<=1+1e-7))
    return sorted((t[i],i) for i in ids)


def occupied_ceiling(vanilla):
    from requiem_cities_eight_plates import architecture, HALL_MESH, FLIGHT, FLIGHT_MESH

    def triangles(path):
        return np.concatenate([v[f,:3] for tex,v,f in surfaces(path) if tex])

    hall = OUTPUT.parent / HALL_MESH.split('\\')[-1]
    parts = [triangles(hall)]
    def collect(ref, pose):
        name,x,y,z,yaw = pose
        if not (name.startswith('in_hlaalu_') or name==FLIGHT and ref==0x2091):
            return
        source = OUTPUT.parent/FLIGHT_MESH.split('\\')[-1] if name==FLIGHT else vanilla/(name+'.nif')
        h = np.radians(yaw)
        rotation = np.array([[np.cos(h),-np.sin(h),0],[np.sin(h),np.cos(h),0],[0,0,1]])
        parts.append(triangles(source)@rotation+[x,y,z])
    architecture(collect)
    tris = np.concatenate(parts)
    high = tris[tris[:,:,2].max(axis=1)>155]
    points = np.concatenate([high.reshape(-1,3),high.mean(axis=1)])
    return np.unique(points[points[:,2]>155].round(4),axis=0)+SHELL_OFFSET


def check(vanilla,path):
    shapes = list(surfaces(path))
    assert all(t is None or t.lower().startswith('tx_') for t,_,_ in shapes)
    plaster = np.concatenate([v[f] for t,v,f in shapes if t==WALL])
    footing = plaster[plaster[:,:,2].max(axis=1)<=FOUNDATION_TOP+.01]
    assert len(footing) and np.allclose(footing[:,:,7],foundation_v(footing[:,:,2]),atol=2e-5), 'stretched foundation plaster'
    glass = np.concatenate([v[f,:3] for t,v,f in shapes if t and 'glass' in t.lower()])
    matched = np.zeros(len(glass),dtype=bool)
    for centre,outward in window_axes(vanilla):
        delta = glass.mean(axis=1)-centre
        front = delta@outward
        belongs = ((front>0)&(front<140)&(np.linalg.norm(delta-front[:,None]*outward,axis=1)<75))
        assert belongs.any() and not matched[belongs].any(), ('unpaired glass',centre)
        pane = glass[belongs].reshape(-1,3)
        difference = (pane.min(axis=0)+pane.max(axis=0))/2-centre
        assert np.linalg.norm(difference-outward*(difference@outward))<1, ('window sightline',centre,difference)
        matched |= belongs
    assert matched.all(), 'unexpected exterior window'

    # Verify the shipped contours, not just a few height samples over the hall.
    # A neighbour or an internal rib must not create a second high roof surface.
    roof_faces = np.concatenate([v[f,:3] for t,v,f in shapes if t==ROOF])
    deck_faces = roof_faces[(roof_faces[:,:,1].max(axis=1)>STREET_Y+128) &
                            (roof_faces[:,:,2].max(axis=1)>PORTAL_TOP)]
    assert np.allclose(deck_faces[:,:,2],DECK_Z,rtol=0,atol=.01), 'warped roof deck'
    rim_faces = np.concatenate([v[f,:3] for t,v,f in shapes if t==EDGE])
    rim_faces = rim_faces[rim_faces[:,:,2].max(axis=1)>DECK_Z+1]
    heights = rim_faces[:,:,2]
    assert np.all(np.isclose(heights,DECK_Z)|np.isclose(heights,DECK_Z+RIM_RISE)), 'uneven rim'
    outline = building_outline()
    offsets = directions(outline)[2]
    trims = fit_corner_trims(BUILDING_CORNERS,outline,offsets)
    assert len(trims)==2, 'missing right-angle corner trim'
    deck_outline = outline+26*offsets
    actual_edge = np.unique(deck_faces[:,1:,:2].reshape(-1,2),axis=0)
    assert len(actual_edge)==len(deck_outline)
    assert all(np.linalg.norm(actual_edge-p,axis=1).min()<.01 for p in deck_outline)
    wall_points = np.concatenate([v[:,:3] for t,v,_ in shapes if t==BASE])
    top_points = wall_points[np.isclose(wall_points[:,2],DECK_Z),:2]
    assert all(np.linalg.norm(top_points-p,axis=1).min()<.01 for p in outline), 'wall / roof joint'

    points = occupied_ceiling(vanilla)
    down = np.array([0.,0.,-1.])
    doorparts = list(surfaces(vanilla/'hlaalu_loaddoor_ 02.nif'))
    for collision in (False,True):
        tris = np.concatenate([v[f,:3] for t,v,f in shapes if (t is None)==collision])
        low,high = tris.min(axis=1),tris.max(axis=1)
        bins = defaultdict(list)
        for x,y,z in points:
            bins[(int(x//128),int(y//128))].append((x,y,z))
        minimum = float('inf')
        for (i,j),samples in bins.items():
            nearby = tris[(low[:,0]<=(i+1)*128)&(high[:,0]>=i*128)&
                          (low[:,1]<=(j+1)*128)&(high[:,1]>=j*128)&(high[:,2]>240)]
            for x,y,z in samples:
                hits = ray(nearby,np.array([x,y,800.]),down)
                assert hits, ('missing roof',collision,x,y,z)
                minimum = min(minimum,800-hits[0][0]-z)
        assert minimum >= 12, ('roof clearance',collision,minimum)
        # The centre of every deck triangle must also land on the flat surface
        # in the collision model. The chimney is a separate placed object.
        cap = tris[high[:,2]>=DECK_Z-.01]
        for x,y,z in deck_faces.mean(axis=1):
            hits = ray(cap,np.array([x,y,800.]),down)
            assert hits and abs(800-hits[0][0]-DECK_Z)<.01, ('uneven deck',collision,x,y)
        print(f'{"Collision" if collision else "Visible"} roof: {minimum:.1f} minimum at {len(points)} ceiling samples.')

        leaf = [v[f,:3] for t,v,f in doorparts if (t is None)==collision]
        if not leaf:
            leaf = [v[f,:3] for t,v,f in doorparts if t]
        leaf = np.concatenate(leaf)
        closed = np.concatenate((tris,leaf+(279,-299-ADVANCE,-26),leaf+(279,-301-ADVANCE,240)))
        # Cast from the actual wall line through the shell, including the two
        # doors. At the west the wall follows the bent table bay.
        for y in np.linspace(-713,306,37):
            bend = np.interp(y,(-427,-139,-11,309),(0,148,148,0))
            for x,side in ((-361-bend,-1),(663,1)):
                for z in (-105.,65.,235.):
                    hits = ray(closed,np.array([x,y,z]),np.array([side,0.,0.]))
                    assert hits and 0<hits[0][0]<190, ('side wall',collision,x,y,z,side)
        for x in np.linspace(-356,658,37):
            for y,side in ((-715,-1),(309,1)):
                for z in (-105.,65.,235.):
                    hits = ray(closed,np.array([x,y,z]),np.array([0.,side,0.]))
                    assert hits and 0<hits[0][0]<195, ('end wall',collision,x,y,z)
        # Both arches must still admit the player below the new canopy.
        for z in (-30.,245.):
            for dx in (-28.,0.,28.):
                origin = np.array([279+dx,-954.,z])
                direction = np.array([0.,1.,0.])
                wall_hits = ray(tris,origin,direction)
                door_hits = ray(closed,origin,direction)
                assert door_hits and 130<door_hits[0][0]<155 and wall_hits[0][0]>180


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vanilla',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    if args.check:
        check(args.vanilla,OUTPUT)
    else:
        from tempfile import TemporaryDirectory
        with TemporaryDirectory(dir=OUTPUT.parent) as tmp:
            stage = Path(tmp)/OUTPUT.name
            stage.write_bytes(encode_model(model(args.vanilla),'Eight Plates, Balmora'))
            check(args.vanilla,stage)
            stage.replace(OUTPUT)
