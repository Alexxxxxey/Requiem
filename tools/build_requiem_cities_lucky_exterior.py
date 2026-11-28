"""Wrap the original Lucky Lockup entrance and Hlaalu wall section around the modular plan."""
from collections import Counter, defaultdict
from math import atan2

import numpy as np

from build_requiem_cities_inn_hall import box, fan
from build_requiem_cities_side_room import cut, encode_model, surfaces
from requiem_cities_facades import (BASE, EDGE, WALL, REVEAL, Elevation, ROOF,
                                   CORNER_TRIM, CORNER_REPEAT, fit_corner_trims)
from requiem_cities_lucky_study import (DOOR_X, FLOOR as MODULE, FRONT, GUEST_WINDOW_CENTER, TURN,
                                       UPPER_WINDOW_BAYS, WALL_ALLOWANCE, shape_outline,
                                       window_layout, window_pose, straight)

DEPTH = 3
PROFILE_X = 160.25
PORTAL = (154., 399.)
PORTAL_TOP = 351.
# Flat plaster face and top of the lower cornice on native house 26.
STOCK_WALL_Y = -342.2052001953125
PLASTER_FOOT = 176.45605
PLASTER_TILE = 232.
PLASTER_BAND = .61
ROOF_SEAM = -300.
ROOF_Z = 373.3


def footprint():
    """Interior wall lines in local mesh coordinates, starting on the bent street face."""
    return np.array(shape_outline())

def directions(points):
    edges = np.roll(points, -1, axis=0)-points
    edges /= np.linalg.norm(edges, axis=1)[:, None]
    inward = edges[:, ::-1]*[-1, 1]
    bisector = inward+np.roll(inward, 1, axis=0)
    return edges, inward, bisector / (bisector*inward).sum(axis=1)[:, None]


def wall_outline(inner=None, allowance=WALL_ALLOWANCE):
    if inner is None:
        inner = footprint()
    outer = inner - allowance * directions(inner)[2]
    # Right-angle corners carry native-width timber. The wider plaster turns
    # keep their two shallow bevels, and the courtyard's inside bend is mitred.
    edges = directions(outer)[0]
    rim = []
    for i, point in enumerate(outer):
        prev, nxt = edges[i-1], edges[i]
        turn = prev[0]*nxt[1]-prev[1]*nxt[0]
        if turn>.999 and abs(prev@nxt)<.001:
            rim.extend((point-CORNER_TRIM*prev,point+CORNER_TRIM*nxt))
        elif turn > .10:
            rim.extend((point-64*prev, point+15*(nxt-prev), point+64*nxt))
        else:
            rim.append(point)
    return np.array(rim)


def crop(face, limits):
    poly = face
    for axis, plane, lower in limits:
        if not len(poly):
            break
        poly = cut(poly, axis, plane, lower)
    return poly


def sweep_lower_walls(elevation, original, points, offsets, span_start, portal_spans, trims):
    # Sample the native plinth and middle cornice up to the flat upper plaster.
    for tex, verts, faces in original:
        if not tex:
            continue
        for face in verts[faces]:
            sample = [a+(b-a)*(PROFILE_X-a[0])/(b[0]-a[0])
                      for a,b in zip(face,np.roll(face,1,axis=0))
                      if (a[0]<PROFILE_X) != (b[0]<PROFILE_X)]
            if len(sample)!=2:
                continue
            a,b = sample
            if min(a[1], b[1]) >= ROOF_SEAM:
                continue
            if max(a[1], b[1]) > ROOF_SEAM:
                hit = a+(b-a)*(ROOF_SEAM-a[1])/(b[1]-a[1])
                a,b = (hit,b) if a[1]>ROOF_SEAM else (a,hit)
            if np.linalg.norm(b[1:3]-a[1:3])<1e-5:
                continue
            # The cross-section winds inward over the roof, up on the walls.
            if np.dot([0, -(b[2]-a[2]), b[1]-a[1]], (a[3:6]+b[3:6]))<0:
                a,b = b,a
            if (a[2]+b[2])/2 >= PLASTER_FOOT:
                continue
            for i,p in enumerate(points):
                if portal_spans[i]:
                    continue
                j=(i+1)%len(points)
                ids=[i,j]
                length=np.linalg.norm(points[j]-p)
                rows=[]; uv=[]
                for v in (a,b):
                    xy=points[ids]+(v[1]-STOCK_WALL_Y)*offsets[ids]
                    rows.append(np.column_stack((xy,[v[2],v[2]])))
                    uv.append([[v[6]+(span_start[i]+dist)/256,v[7]] for dist in (0.,length)])
                material = tex
                if i in trims and (tex==BASE or tex==WALL and max(a[2],b[2])<0):
                    material = REVEAL
                    uv = [np.column_stack((np.full(2,v[2]/CORNER_REPEAT),trims[i]))
                          for v in (a,b)]
                elevation.grid(material,rows,uv=uv)


def plaster_v(z):
    # Use the plain body of the house plaster. Its painted ground edge belongs
    # at street level, not halfway up the raised wing.
    return .07+abs(((z-PLASTER_FOOT)/PLASTER_TILE)%(2*PLASTER_BAND)-PLASTER_BAND)


def plaster_levels(top):
    return np.arange(PLASTER_FOOT, top, PLASTER_TILE*PLASTER_BAND)[1:]


def upper_plaster(elevation, points, crown, portal_spans, wall_u, trims):
    # Build every span from the cornice to the roof. Corners and neighbouring
    # spans have identical edges at every band, including the ends of the slope.
    levels=plaster_levels(max(crown))
    for i in range(len(points)):
        j=(i+1)%len(points)
        foot=PORTAL_TOP if portal_spans[i] else PLASTER_FOOT
        tops=crown[[i,j]]
        heights=[np.full(2,foot)]
        heights.extend(np.minimum(z,tops) for z in levels if foot<z<max(tops))
        heights.append(tops)
        xy=points[[i,j]]
        normal=(xy[1]-xy[0])[::-1]*[1,-1]
        normal/=np.linalg.norm(normal)
        vertices=[]
        for z in heights:
            for k in range(2):
                uv = (z[k]/CORNER_REPEAT,trims[i][k]) if i in trims else (wall_u[i+k],plaster_v(z[k]))
                vertices.append([*xy[k],z[k],*normal,0,*uv,1,1,1,1])
        verts=np.asarray(vertices)
        faces=[]
        for k in range(0,len(verts)-2,2):
            if verts[k+3,2]>verts[k+1,2]:
                faces.append([k,k+1,k+3])
            if verts[k+2,2]>verts[k,2]:
                faces.append([k,k+3,k+2])
        part=(verts,np.asarray(faces))
        elevation.groups[REVEAL if i in trims else BASE].append(part)
        elevation.groups[None].append(part)


def outfitter_roof_profiles(source):
    """Read the street and courtyard edges of the sloping deck on vanilla house 27."""
    file = source/'ex_hlaalu_b_27.nif'
    deck = np.concatenate([v[:,:3] for tex,v,_ in surfaces(file) if tex==ROOF])
    angle = np.deg2rad(TURN)
    along = deck[:,0]*np.cos(angle)-deck[:,1]*np.sin(angle)
    across = deck[:,0]*np.sin(angle)+deck[:,1]*np.cos(angle)
    profiles = []
    for edge in (-286.5,165.5):
        # These two rows follow the inner cornice. Omit the extended flat deck
        # beyond its first and last bends, and the separate hood over the door.
        selected = (np.abs(across-edge)<.6) & (along>-155) & (along<116) & (deck[:,2]>220)
        row = np.unique(np.column_stack((along[selected],deck[selected,2])),axis=0)
        if len(row)!=9 or not np.all(np.diff(row[:,1])>0):
            raise ValueError(f'Expected the nine stock roof stations on {file.name} at {edge}')
        scale = MODULE/(row[-1,1]-row[0,1])
        profiles.append(np.column_stack((DOOR_X-MODULE/2+(row[:,0]-row[-1,0])*scale,
                                        ROOF_Z+24+(row[:,1]-row[0,1])*scale)))
    return profiles


def wall_sections(points, profiles):
    # Section the entire roof from street to court. Each station ends on the
    # same bevel as the plaster and cornice, including the bent end of the inn.
    stations = list(points[:,0])+list(PORTAL)
    for profile in profiles:
        stations.extend(profile[:,0])
        for z in plaster_levels(profile[-1,1]):
            if profile[0,1]<z<profile[-1,1]:
                stations.append(np.interp(z,profile[:,1],profile[:,0]))
    stations = np.unique(stations)
    _, _, mitres = directions(points)
    outer, offsets, span_start = [], [], []
    for i,(p,q) in enumerate(zip(points,np.roll(points,-1,axis=0))):
        cuts = stations[(stations>min(p[0],q[0])) & (stations<max(p[0],q[0]))]
        for x in [p[0], *(cuts if q[0]>p[0] else cuts[::-1])]:
            t = (x-p[0])/(q[0]-p[0]) if q[0]!=p[0] else 0.
            outer.append([x,p[1]+t*(q[1]-p[1])])
            offsets.append(mitres[i]+t*(mitres[(i+1)%len(points)]-mitres[i]))
            span_start.append(t*np.linalg.norm(q-p))
    outer,offsets = np.asarray(outer),np.asarray(offsets)
    front,back = [],[]
    crown = np.empty(len(outer))
    for x in stations:
        indices = np.flatnonzero(outer[:,0]==x)
        ys = outer[indices,1]
        front.append(indices[ys.argmin()])
        back.append(indices[ys.argmax()])
        heights = [np.interp(x,profile[:,0],profile[:,1]) for profile in profiles]
        crown[indices] = np.interp(ys,[ys.min(),ys.max()],heights)

    return outer,offsets,crown,front,back,span_start


def roof(elevation, outer, offsets, crown, front, back):
    def ring(inset,z):
        xy = outer+inset*offsets
        row = np.column_stack((xy,np.broadcast_to(z,len(xy))))
        return np.vstack((row,row[:1]))

    # House 27 has a 30-unit lip with two shallow bevels and a flat crown.
    # Its lip stands 9.5 units above the low deck and 6.5 above the high deck.
    rise = 9.5-3*(crown-ROOF_Z-24)/MODULE
    edge_rows = [ring(0,crown),ring(10,crown+rise),ring(20,crown+rise),ring(30,crown)]
    distance = np.r_[0,np.cumsum(np.linalg.norm(np.diff(edge_rows[0],axis=0),axis=1))]/128
    edge_uv = [np.column_stack((distance,np.full_like(distance,f))) for f in (1,2/3,1/3,0)]
    elevation.grid(EDGE,edge_rows,edge_uv)
    deck = edge_rows[-1]
    rows = [deck[front],deck[back]]
    # Preserve texel density up the incline as well as across it.
    uv = [np.column_stack((np.r_[0,np.cumsum(np.linalg.norm(np.diff(row,axis=0),axis=1))],
                           row[:,1]))/256 for row in rows]
    elevation.grid(ROOF,rows,uv=uv)


def model(source, chimney):
    original = list(surfaces(source/'ex_hlaalu_b_26.nif'))
    groups = defaultdict(list)
    elevation = Elevation(groups, source, surfaces)
    corners = footprint()
    points = wall_outline(corners)
    outer,offsets,crown,front,back,span_start = wall_sections(points,outfitter_roof_profiles(source))
    square_corners = corners-WALL_ALLOWANCE*directions(corners)[2]
    trims = fit_corner_trims(square_corners,outer,offsets)
    ends = np.roll(outer,-1,axis=0)
    mid=(outer+ends)/2
    street = np.isclose(outer[:,1],FRONT) & np.isclose(ends[:,1],FRONT)
    portal_spans = street & (mid[:,0]>PORTAL[0]) & (mid[:,0]<PORTAL[1])
    length=np.r_[0,np.cumsum(np.linalg.norm(ends-outer,axis=1))]
    wall_u=length*round(length[-1]/PLASTER_TILE)/length[-1]
    # UVs of the native plaster around the recessed doors share the street axis.
    portal_i=np.flatnonzero(portal_spans)[0]
    # The actual deep arches come from one undistorted slice of house 26.
    for tex, verts, faces in original:
        if not tex:
            continue
        clipped = defaultdict(list)
        for face in verts[faces]:
            poly = crop(face, [(0, PORTAL[0], False), (0, PORTAL[1], True),
                               (1, -195, True), (2, PORTAL_TOP, True)])
            if len(poly) >= 3:
                material=tex
                pieces=[poly]
                if (tex==WALL and np.allclose(poly[:,1],STOCK_WALL_Y,rtol=0,atol=.001)
                        and poly[:,2].mean()>PLASTER_FOOT):
                    material=BASE
                    for z in plaster_levels(PORTAL_TOP):
                        pieces=[q for part in pieces for q in
                                (cut(part,2,z,True),cut(part,2,z,False)) if len(q)>=3]
                    for part in pieces:
                        part[:,6]=wall_u[portal_i]+(part[:,0]-PORTAL[0])*wall_u[-1]/length[-1]
                        part[:,7]=plaster_v(part[:,2])
                for part in pieces:
                    part[:,1]+=FRONT-STOCK_WALL_Y
                    clipped[material].extend(fan(part))
        for material, triangles in clipped.items():
            if not triangles:
                continue
            v, f = np.unique(np.concatenate(triangles), axis=0, return_inverse=True)
            for key in (material, None):
                groups[key].append((v, f.reshape(-1, 3)))

    # The stock door panel meets the flared plinth perpendicular to the street.
    lower_offsets=offsets.copy()
    lower_offsets[np.isclose(outer[:,1],FRONT) & np.isin(outer[:,0],PORTAL)]=(0,1)
    sweep_lower_walls(elevation, original, outer, lower_offsets, span_start, portal_spans, trims)
    upper_plaster(elevation, outer, crown, portal_spans, wall_u, trims)
    roof(elevation, outer, offsets, crown, front, back)
    # Close the low corners behind the original upper door leaf.
    box(groups,(198,-261,116),(358,-253,186),'Tx_stone_hlaalu_floor.tga')

    for row in window_layout():
        if row['exteriorRef']is not None:
            continue
        x,y,z,yaw=window_pose(row,True)
        # CELL rotations are clockwise; the mesh authoring helper is CCW.
        elevation.fit('ex_hlaalu_win_01',(x,y,z),-np.radians(yaw))
    # The paper plan puts nine bays above the straight wing, starting half
    # a bay to the left of the balcony door. The bent wing keeps its roof.
    left = DOOR_X - MODULE/2
    right, front = corners[2]
    rear = corners[3,1]
    upper = np.array([(left,front),(right,front),(right,rear),(left,rear)])

    # Keep the outlet at the rear wall, matching the original square chase.
    x,y=straight(.88,-1)
    for tex,v,f in surfaces(chimney):
        moved=v.copy()
        moved[:,:3]+=(x,y-10,ROOF_Z+24+MODULE+12)
        groups[tex].append((moved,f))
    return encode_model(groups, 'Lucky Lockup - outfitter roof')


def check(path, source):
    """Measure each wing normal to its own walls on both the visible and collision meshes."""
    from build_requiem_cities_eight_plates import ray

    corners = footprint()
    _, normals, _ = directions(corners)
    shapes = list(surfaces(path))
    # On the straight courtyard wall, every internal triangle edge must have
    # a mate. The old seam at z=351 had separate, offset rows on the two floors.
    rear_y = corners[3,1] + WALL_ALLOWANCE
    plaster = np.concatenate([v[f] for tex,v,f in shapes if tex==BASE])
    rear = plaster[np.all(np.abs(plaster[:,:,1]-rear_y)<.001,axis=1)
                   & np.all(plaster[:,:,2]>PLASTER_FOOT-.001,axis=1)]
    assert len(rear) and rear[:,:,2].min()<PORTAL_TOP<rear[:,:,2].max()
    np.testing.assert_allclose(rear[:,:,7],plaster_v(rear[:,:,2]),atol=1e-5)
    edges = Counter(tuple(sorted((tuple(a[:3]),tuple(b[:3]))))
                    for face in rear for a,b in zip(face,np.roll(face,1,axis=0)))
    for edge,count in edges.items():
        a,b = np.asarray(edge)
        if min(a[2],b[2])<PORTAL_TOP<max(a[2],b[2]) and abs(a[0]-b[0])>.001:
            assert count==2, ('open rear plaster seam',edge)
        if a[2]==b[2]==PORTAL_TOP:
            assert count==2, ('unmatched edge between storeys',edge)
    for collision in (False, True):
        tris = np.concatenate([v[f,:3] for tex, v, f in shapes if (tex is None) == collision])
        for front, back, fraction in ((0, 4, .65), (1, 3, .81)):
            depth = (corners[back]-corners[front]) @ normals[front]
            assert abs(depth-3*MODULE) < .001
            middle = corners[front]+fraction*(corners[front+1]-corners[front])+depth/2*normals[front]
            for height in (-55., 181.):
                for sign in (1, -1):
                    hits = ray(tris, np.r_[middle, height], np.r_[sign*normals[front], 0.])
                    assert hits and abs(hits[0][0]-(depth/2+WALL_ALLOWANCE))<9, (front, height, collision)
        # Sample both rooms along their exterior corners and the closed courtyard bend.
        for p in corners:
            xy=p*.97+corners.mean(axis=0)*.03
            hit = ray(tris,np.r_[xy,900.],np.array([0.,0.,-1.]))
            assert hit and 900-hit[0][0] >= -128+2*MODULE, (xy, collision)

        # At the joint the roof rises exactly one storey, with all nine upper
        # bays under the same roof. Sample both skins at the shared grid.
        left = DOOR_X-MODULE/2
        front = corners[2,1]
        street, court = outfitter_roof_profiles(source)
        outline = wall_outline(corners)
        for side,profile in enumerate((street,court)):
            for x,expected in profile[1:-1]:
                ys = [p[1]+(x-p[0])*(q[1]-p[1])/(q[0]-p[0])
                      for p,q in zip(outline,np.roll(outline,-1,axis=0))
                      if min(p[0],q[0])<x<max(p[0],q[0])]
                y = min(ys)+46 if side==0 else max(ys)-46
                hits = ray(tris,np.array([x,y,1000.]),np.array([0.,0.,-1.]))
                assert hits and abs(1000-hits[0][0]-expected)<18,(x,y,expected,collision)
        # Through the center the roof skin and collision must rise too; a flat
        # roof hidden behind curved parapets would fail this sequence.
        middle_y = (front+corners[3,1])/2
        heights = []
        for x in np.linspace(street[0,0]-3,left+3,14):
            hits = ray(tris,np.array([x,middle_y,1100.]),np.array([0.,0.,-1.]))
            assert hits
            heights.append(1100-hits[0][0])
        assert np.all(np.diff(heights)>=-.01) and np.all(np.diff(heights[1:-1])>0)
        assert abs(heights[-1]-heights[0]-MODULE)<1
        # Both faces are flush at the former middle cornice of the high wing.
        for z in (365,395,425):
            hits = ray(tris,np.array([700.,FRONT-80,z]),np.array([0.,1.,0.]))
            assert hits and abs(hits[0][0]-80)<.05
        for column in (0, 1, 2):
            for row in range(3):
                xy = [left+(column+.5)*MODULE, front+(row+.5)*MODULE]
                hits = ray(tris, np.r_[xy,1100.], np.array([0.,0.,-1.]))
                expected = ROOF_Z+24+MODULE
                assert hits and abs(1100-hits[0][0]-expected)<.05, (xy, collision)
