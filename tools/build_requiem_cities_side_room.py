"""Rebuild the Balmora guild facades and interior bay and check their geometry (requires NumPy)."""
import argparse
from collections import Counter, defaultdict
from pathlib import Path
import re
from struct import pack, unpack

import numpy as np

from build_light_wisp import block, named, node, object_data, refs, string
from build_offhand_throw_animation import Reader
from build_requiem_cities_bay import make_bay_tile
from requiem_cities_bay import BAY_MESHES, BAY_TILES
from requiem_cities_mages_guild import STOREY_RISE, SHELL_MESH, FRONT_DEPTH, MAIN_DOOR


def surfaces(path, *, allow_untextured=False):
    """Flatten vanilla static shapes into root space, retaining their texture, UVs and vertex colours."""
    data = path.read_bytes()
    reader = Reader(data)
    if allow_untextured:
        # Geometry-only consumers also inspect imported props with accented
        # node names. Keep the strict asset rebuild reader unchanged.
        class GeometryReader(Reader):
            def string(self):
                count=self.take('I');value=self.data[self.pos:self.pos+count].decode('cp1252')
                self.pos+=count
                return value
        reader=GeometryReader(data)
    blocks = list(re.finditer(rb'[\x06-\x40]\x00\x00\x00(?:Ni[A-Z][A-Za-z0-9]+|RootCollisionNode)', data))
    transforms, parents, shapes, geometry, textures, sources = {}, {}, {}, {}, {}, {}
    collision = set()
    for index, match in enumerate(blocks):
        reader.pos = match.start()
        kind = reader.string()
        if kind in ('NiNode', 'NiTriShape', 'RootCollisionNode'):
            reader.string()
            reader.take('iiH')
            values = reader.take('13f')
            matrix = np.eye(4)
            matrix[:3, :3] = np.reshape(values[3:12], (3, 3)) * values[12]
            matrix[:3, 3] = values[:3]
            transforms[index] = matrix
            reader.take('3f')
            props = [reader.take('i') for _ in range(reader.take('I'))]
            if reader.take('I'):
                raise ValueError(f'Unexpected bounding box in {path.name}')
            if kind == 'NiTriShape':
                shapes[index] = (reader.take('i'), props)
            else:
                if kind == 'RootCollisionNode':
                    collision.add(index)
                for _ in range(reader.take('I')):
                    parents[reader.take('i')] = index
        elif kind == 'NiTexturingProperty':
            reader.string()
            reader.take('iiHII')
            if not reader.take('I'):
                raise ValueError(f'Missing base texture in {path.name}')
            textures[index] = reader.take('i')
        elif kind == 'NiSourceTexture':
            reader.string()
            reader.take('ii')
            if not reader.take('B'):
                raise ValueError(f'Embedded texture in {path.name}')
            sources[index] = reader.string()
        elif kind == 'NiTriShapeData':
            count = reader.take('H')
            def array(width):
                return np.array([reader.take(f'{width}f') for _ in range(count)])
            if not reader.take('I'):
                raise ValueError(f'Missing vertices in {path.name}')
            xyz = array(3)
            normals = array(3) if reader.take('I') else np.zeros_like(xyz)
            reader.take('4f')
            colours = array(4) if reader.take('I') else np.ones((count, 4))
            uv_sets = reader.take('H') & 63
            has_uv = reader.take('I')
            if uv_sets > 1 and not allow_untextured:
                raise ValueError(f'Unexpected UV set in {path.name}')
            uv = array(2) if has_uv and uv_sets else np.zeros((count, 2))
            if has_uv:
                for _ in range(1,uv_sets):array(2) # geometry audit retains base UV only
            triangles = reader.take('H')
            reader.take('I')
            faces = np.array([reader.take('3H') for _ in range(triangles)])
            geometry[index] = (xyz, normals, uv, colours, faces)
    for index, (shape, props) in shapes.items():
        matrix = transforms[index]
        parent = parents.get(index)
        solid = False
        while parent is not None:
            solid |= parent in collision
            matrix = transforms[parent] @ matrix
            parent = parents.get(parent)
        if solid:
            texture = None
        elif allow_untextured:
            texture = next((sources[textures[p]] for p in props if p in textures), '')
        else:
            texture = next(sources[textures[p]] for p in props if p in textures)
        xyz, normals, uv, colours, faces = geometry[shape]
        vertices = np.column_stack((xyz @ matrix[:3, :3].T + matrix[:3, 3],
                                    normals @ np.linalg.inv(matrix[:3, :3]), uv, colours))
        yield texture, vertices, faces


def encode(parts, solid):
    vertices = np.concatenate([v for v, _ in parts])
    offset, triangles = 0, []
    for v, faces in parts:
        triangles.append(faces + offset)
        offset += len(v)
    faces = np.concatenate(triangles)
    assert offset < 65536 and len(faces) < 65536
    xyz = vertices[:, :3]
    center = (xyz.min(0) + xyz.max(0)) / 2
    radius = np.linalg.norm(xyz - center, axis=1).max()
    def floats(values):
        return values.astype('<f4').tobytes()
    parts = [pack('<HI', len(xyz), 1), floats(xyz), pack('<I', int(not solid))]
    if not solid:
        parts.append(floats(vertices[:, 3:6]))
    parts.append(pack('<4fI', *center, radius, int(not solid)))
    if not solid:
        parts.extend((floats(vertices[:, 8:12]), pack('<HI', 1, 1), floats(vertices[:, 6:8])))
    else:
        parts.append(pack('<HI', 0, 0))
    parts.extend((pack('<HI', len(faces), faces.size), faces.astype('<u2').tobytes(), pack('<H', 0)))
    return b''.join(parts)


def encode_model(groups, label, *, material="Hlaalu", collision_name="Room collision", two_sided=False):
    records = [None, None, block('NiMaterialProperty', named(material) +
                                 pack('<H14f', 0, 1,1,1, 1,1,1, 0,0,0, 0,0,0, 0,1))]
    if two_sided:
        records.append(block('NiStencilProperty', named('') +
                             pack('<HBIiIIIII', 0, 0, 4, 0, 0xffffffff, 0, 0, 3, 3)))
    children = []
    collision = groups.pop(None)
    for texture, parts in groups.items():
        i = len(records)
        children.append(i)
        shape = Path(texture.replace('\\', '/')).stem if two_sided else Path(texture).stem
        properties = (2, i+2, 3) if two_sided else (2, i+2)
        records.extend((block('NiTriShape', object_data(shape, properties) + pack('<ii', i+1, -1)),
                        block('NiTriShapeData', encode(parts, False)),
                        block('NiTexturingProperty', named('') + pack('<HIIIiIII6x', 0,2,7,1,i+3,3,2,0) + bytes(24)),
                        block('NiSourceTexture', named('') + pack('<B', 1) + string(texture) + pack('<IIIB', 6,2,3,1))))
    i = len(records)
    records.extend((block('NiTriShape', object_data(collision_name) + pack('<ii', i+1, -1)),
                    block('NiTriShapeData', encode(collision, True))))
    records[0] = node('NiNode', label, (*children, 1))
    records[1] = node('RootCollisionNode', 'Collision', (i,))
    return b'NetImmerse File Format, Version 4.0.0.2\n' + pack('<II', 0x04000002, len(records)) + b''.join(records) + refs((0,))


def cut(poly, axis, plane, lower):
    out = []
    for before, after in zip(np.roll(poly, 1, axis=0), poly):
        a, b = before[axis]-plane, after[axis]-plane
        if a*b < 0:
            out.append(before+(after-before)*(a/(a-b)))
        if (b <= 0 if lower else b >= 0):
            out.append(after)
    return np.array(out)


def common_shell(source):
    # The closed (right) upper window bay supplies matching plaster, cornice,
    # window and collision for the former gallery door. Keep the lower reveal.
    shapes = list(surfaces(source))
    vertices = np.concatenate([v[:, 0] for _, v, _ in shapes])
    middle = (vertices.min()+vertices.max())/2
    groups = defaultdict(list)
    for texture, verts, faces in shapes:
        triangles = []
        def append(poly):
            for i in range(1, len(poly)-1):
                face = np.array([poly[0], poly[i], poly[i+1]])
                if np.linalg.norm(np.cross(face[1,:3]-face[0,:3],face[2,:3]-face[0,:3])) > 1e-5:
                    triangles.append(face)
        for triangle in verts[faces]:
            if triangle[:,2].max() <= -32 or triangle[:,1].min() >= -100:
                append(triangle)
                continue
            append(cut(triangle,2,-32,True))
            top = cut(triangle,2,-32,False)
            append(cut(top,1,-100,False))
            front = cut(top,1,-100,True)
            if len(front) < 3:
                continue
            right = cut(front,0,middle,False)
            append(right)
            if len(right) >= 3:
                left = right[::-1].copy()
                left[:,0] = 2*middle-left[:,0]
                left[:,3] *= -1
                append(left)
        if triangles:
            v = np.concatenate(triangles)
            # Translate the entire facade including the recessed lower doorway.
            # The side elevations and roof span the former gallery depth.
            v[:,1] -= FRONT_DEPTH*np.clip((-65-v[:,1])/65, 0, 1)
            unique, indices = np.unique(v, axis=0, return_inverse=True)
            groups[texture].append((unique, indices.reshape(-1,3)))
    return groups


def fighters_entry_corner(source):
    """Own mirror of the full stock doorway corner, with both outside edges."""
    groups=defaultdict(list)
    for texture,vertices,faces in surfaces(source):
        v=vertices.copy();v[:,1]*=-1;v[:,4]*=-1
        groups[texture].append((v,faces[:,::-1]))
    return groups


def fighters_wall_post(source):
    """A stock half-column against the facade, keeping its complete inner face."""
    groups=defaultdict(list);bounds=[]
    for texture,vertices,faces in surfaces(source):
        bounds.append(vertices[:,:3])
        output=[]
        for tri in vertices[faces]:
            poly=cut(tri,0,0,False)
            for i in range(1,len(poly)-1):
                face=poly[[0,i,i+1]]
                if np.linalg.norm(np.cross(face[1,:3]-face[0,:3],face[2,:3]-face[0,:3]))>1e-6:output.append(face)
        if output:
            v,idx=np.unique(np.concatenate(output),axis=0,return_inverse=True)
            groups[texture].append((v,idx.reshape(-1,3)))
    v=np.concatenate(bounds);lo,hi=v.min(0),v.max(0)
    points=np.array([[0,lo[1],lo[2]],[0,lo[1],hi[2]],
                     [0,hi[1],hi[2]],[0,hi[1],lo[2]]])
    attrs=np.column_stack((points,np.tile((-1,0,0),(4,1)),points[:,1:]/256,np.ones((4,4))))
    faces=np.array([[0,1,2],[0,2,3]])
    groups['Tx_hlaalu_wall2_01.tga'].append((attrs,faces))
    groups[None].append((attrs,faces))
    return groups


def check_stair_views(vanilla, directory, placements, flight_count=3, extra_models=None):
    """Cast against the rendered, front-facing triangles, with local doors open."""
    triangles = []
    models = {}
    flights = []
    for name,pose in placements:
        if name in ('in_hlaalu_hall_stairsl','in_hlaalu_room_stairsl'):
            flights.append(pose)
        if extra_models and name in extra_models:
            model = extra_models[name]
        elif name in BAY_MESHES:
            model = directory/'meshes'/BAY_MESHES[name].replace(chr(92),'/')
        elif name.startswith('in_hlaalu_') and name != 'in_hlaalu_door':
            model = vanilla/(name+'.nif')
        else:
            continue
        if model not in models:
            models[model] = np.concatenate([v[faces,:3] for t,v,faces in surfaces(model) if t])
        c,s = np.cos(pose[5]),np.sin(pose[5])
        triangles.append(models[model] @ np.array([[c,-s,0],[s,c,0],[0,0,1]]) + pose[:3])
    triangles = np.concatenate(triangles)
    a, b, c = triangles[:,0], triangles[:,1], triangles[:,2]
    ab, ac = b-a, c-a
    eyes = []
    for x,y,z,_,_,yaw in flights:
        for offset in (-153,-90,0,90,153):
            for side in (-42,42):
                eye_z = z + np.clip(offset+128,0,256)-251+108
                eyes.append([x+np.cos(yaw)*offset+np.sin(yaw)*side,
                             y-np.sin(yaw)*offset+np.cos(yaw)*side,eye_z])
    assert len(flights)==flight_count
    for angle in np.radians(np.arange(0,360,10)):
        for pitch in np.radians([-85,-42,0,42,85]):
            direction = [np.cos(pitch)*np.cos(angle),np.cos(pitch)*np.sin(angle),np.sin(pitch)]
            cross = np.cross(direction,ac)
            det = (ab*cross).sum(axis=1)
            front = det>1e-7
            for eye in eyes:
                origin = eye-a[front]
                u = (origin*cross[front]).sum(axis=1)
                q = np.cross(origin,ab[front])
                v = q @ direction
                distance = (q*ac[front]).sum(axis=1)
                assert np.any((u>=-1e-6)&(v>=-1e-6)&(u+v<=det[front]+1e-6)&(distance>1e-5)), (
                    f'View into the void from {np.round(eye)} at {np.degrees([angle,pitch])}')


def check_bay_geometry(directory, vanilla):
    """Sample the finished plaster, sill, floor, ceiling and actor collision."""
    from requiem_cities_bay import projection
    parts = {True:[], False:[]}
    for name,(donor,offset,_) in BAY_TILES.items():
        stock = {t for t,_,_ in surfaces(vanilla/(donor+'.nif'))}
        built = list(surfaces(directory/'meshes'/BAY_MESHES[name].replace(chr(92),'/')))
        assert {t for t,_,_ in built} == stock
        for texture,vertices,faces in built:
            assert np.isfinite(vertices).all()
            parts[bool(texture)].append(vertices[faces,:3]+[offset,0,0])

    def distance(triangles, origin, direction):
        # First front-facing intersection along each sightline.
        a = triangles[:,0]
        ab,ac = triangles[:,1]-a,triangles[:,2]-a
        cross = np.cross(direction,ac)
        det = (ab*cross).sum(axis=1)
        relative = origin-a
        u = (relative*cross).sum(axis=1)
        q = np.cross(relative,ab)
        v = q @ direction
        depth = (q*ac).sum(axis=1)
        hits = (det>1e-7)&(u>=-1e-6)&(v>=-1e-6)&(u+v<=det+1e-6)&(depth>0)
        assert hits.any(), (origin,direction)
        return min(depth[hits]/det[hits])

    for visible,segments in parts.items():
        triangles = np.concatenate(segments)
        for x in (40,80,127.99,128.01,151,240,270):
            depth = projection(x)
            y = -88-depth
            wall = distance(triangles,[x,0,0],[0,-1,0])
            assert abs(wall-((118 if visible else 98)+depth))<.5
            assert 121<distance(triangles,[x,y,0],[0,0,-1])<124
            assert 78<distance(triangles,[x,y,0],[0,0,1])<125
            if visible:
                sill = distance(triangles,[x,0,-51],[0,-1,0])
                assert abs(wall-sill-19)<.5


def check_closed_portal(shapes):
    """Find the complete portal in the exported render/collision, then test it."""
    from requiem_cities_facades import Elevation, fighters_portal_body
    body=defaultdict(list)
    fighters_portal_body(Elevation(body,None,None))

    def key(triangle):
        triangle=np.asarray(triangle,dtype=np.float32).astype(float)
        points=[tuple(p) for p in np.rint(triangle*1000).astype(np.int64)]
        return min(tuple(points[i:]+points[:i]) for i in range(3))

    for collision in (False,True):
        exported={}
        for texture,vertices,faces in shapes:
            if (texture is None)!=collision:
                continue
            for triangle in vertices[faces,:3]:
                exported[(texture,key(triangle))]=triangle
        triangles=[]
        for texture,parts in body.items():
            if (texture is None)!=collision:
                continue
            for vertices,faces in parts:
                expected=vertices[faces[:,::-1],:3].copy();expected[:,:,0]*=-1
                for triangle in expected:
                    found=exported.get((texture,key(triangle)))
                    assert found is not None, 'Portal surface missing/reversed in exported NIF'
                    triangles.append(found)
        triangles=np.array(triangles)
        _,indices=np.unique(np.rint(triangles*1000).astype(np.int64).reshape(-1,3),axis=0,return_inverse=True)
        edges,winding=Counter(),Counter()
        for face in indices.reshape(-1,3):
            for a,b in zip(face,np.roll(face,-1)):
                edge=tuple(sorted((int(a),int(b))))
                edges[edge]+=1;winding[edge]+=1 if a<b else -1
        assert all(n==2 for n in edges.values()), 'Open/nonmanifold portal boundary'
        assert all(n==0 for n in winding.values()), 'Inconsistent portal face winding'
        a=triangles[:,0];ab=triangles[:,1]-a;ac=triangles[:,2]-a
        normals=np.cross(ab,ac)
        assert (np.linalg.norm(normals,axis=1)>1e-5).all(), 'Degenerate portal face'
        assert np.einsum('ij,ij->i',a,np.cross(triangles[:,1],triangles[:,2])).sum()>0, 'Inward portal volume'

        # Probe all six sides of the real exported body. Entry/exit crossings
        # must alternate; this also catches folded/self-overlapping closures.
        low=triangles.min(axis=(0,1));high=triangles.max(axis=(0,1))
        stock=np.concatenate([vertices[:,:3] for texture,vertices,_ in shapes if texture])
        stock=stock[((stock[:,0]<low[0]-1)|(stock[:,0]>high[0]+1))&(stock[:,1]<-460)&(stock[:,2]<-300)]
        assert len(stock)>0 and low[2]<=stock[:,2].min()+.001, 'Portal feet float above the native foundation footing'
        for axis in range(3):
            others=[i for i in range(3) if i!=axis]
            for sign in (-1,1):
                direction=np.eye(3)[axis]*sign
                cross=np.cross(direction,ac);det=(ab*cross).sum(axis=1)
                valid=abs(det)>1e-7
                for u in np.linspace(.031,.967,9):
                    for v in np.linspace(.027,.973,9):
                        eye=low+(high-low)*.5
                        eye[axis]=(low[axis]-200) if sign>0 else (high[axis]+200)
                        eye[others]=low[others]+(high-low)[others]*[u,v]
                        origin=eye-a;q=np.cross(origin,ab)
                        with np.errstate(divide='ignore',invalid='ignore'):
                            bu=(origin*cross).sum(axis=1)/det
                            bv=q@direction/det;distance=(q*ac).sum(axis=1)/det
                            hit=valid&(bu>=0)&(bv>=0)&(bu+bv<=1)&(distance>0)
                        order=np.flatnonzero(hit)[np.argsort(distance[hit])]
                        # A shared triangle edge represents one boundary crossing.
                        order=order[np.r_[True,np.diff(distance[order])>.001]] if len(order) else order
                        entries=(normals[order]@direction)<0
                        assert len(entries)%2==0 and np.array_equal(entries,np.arange(len(entries))%2==0), 'Portal ray escapes through a gap/fold'
        # The closed plaster volume must still leave the original 140-wide,
        # 255-high doorway open throughout its depth.
        direction=np.array([0,1,0]);cross=np.cross(direction,ac);det=(ab*cross).sum(axis=1)
        for x in (-69,-45,-20,0,20,45,69):
            for z in (-300,-240,-180,-120,-49):
                origin=np.array([271+x,-700,z])-a;q=np.cross(origin,ab)
                with np.errstate(divide='ignore',invalid='ignore'):
                    u=(origin*cross).sum(axis=1)/det;v=q@direction/det
                    hit=(abs(det)>1e-7)&(u>=0)&(v>=0)&(u+v<=1)&((q*ac).sum(axis=1)/det>0)
                assert not hit.any(), 'Portal closure blocks the original doorway'


def check_crown_geometry(shapes, fighters):
    """Check the exported surfaces at the two reported exterior defects."""
    from requiem_cities_facades import EDGE, ROOF
    visible=[(t,v,f) for t,v,f in shapes if t]
    assert all(np.isfinite(v).all() for _,v,_ in shapes)
    if fighters:
        check_closed_portal(shapes)
        for texture,vertices,faces in visible:
            if texture!=ROOF:
                continue
            triangles=vertices[faces]
            selected=(triangles[:,:,1].max(1)<-489)&(triangles[:,:,2].min(1)>580)
            uv=triangles[selected,:,6:8]
            a,b=uv[:,1]-uv[:,0],uv[:,2]-uv[:,0]
            assert (abs(a[:,0]*b[:,1]-a[:,1]*b[:,0])>1e-7).all(), 'Collapsed portal roof UV'
    else:
        walls=np.concatenate([v[f,:3] for t,v,f in visible if t=='Tx_hlaalu_wall2_01.tga'])
        def clip_front(segment):
            points=np.array(segment,dtype=float)
            # The fitted plain frontage ends at about-560. Only the exposed
            # ellipse belongs to this profile comparison, not that wall.
            plane=-561
            if points[:,1].min()>=plane:
                return None
            if points[:,1].max()>plane:
                outside=int(np.argmax(points[:,1]));inside=1-outside
                a,b=points[inside],points[outside]
                points[outside]=a+(b-a)*((plane-a[1])/(b[1]-a[1]))
            return points
        def section(height):
            segments=[]
            for triangle in walls[(walls[:,:,2].min(1)<height)&(walls[:,:,2].max(1)>height)]:
                points=[]
                for a,b in zip(triangle,np.roll(triangle,-1,axis=0)):
                    if (a[2]-height)*(b[2]-height)<0:
                        points.append((a+(b-a)*((height-a[2])/(b[2]-a[2])))[:2])
                if len(points)==2:
                    clipped=clip_front(points)
                    if clipped is not None:
                        segments.append(clipped)
            assert segments, 'Missing bay wall section'
            return np.array(segments)
        from requiem_cities_facades import BAY_X
        from requiem_cities_bay import OUTER_RADIUS, OUTER_DEPTH, SETBACK
        angles=np.linspace(-np.pi/2,np.pi/2,25)
        outline=np.column_stack((BAY_X+128+OUTER_RADIUS*np.sin(angles),-511+SETBACK-OUTER_DEPTH*np.cos(angles)))
        reference=[]
        for segment in np.stack((outline[:-1],outline[1:]),axis=1):
            clipped=clip_front(segment)
            if clipped is not None:
                reference.append(clipped)
        reference=np.array(reference)
        for height in (100,300,450):
            other=section(height)
            for first,second in ((reference,other),(other,reference)):
                a=second[:,0];edge=second[:,1]-a
                points=first.reshape(-1,2)
                t=np.clip(((points[:,None]-a)*edge).sum(2)/(edge*edge).sum(1),0,1)
                drift=np.linalg.norm(points[:,None]-(a+t[:,:,None]*edge),axis=2).min(1).max()
                assert drift<.001, f'Bay differs from original outline at height{height}: {drift:.3f} units'
        vertices=np.concatenate([v for t,v,_ in visible if t==EDGE])
        crown=vertices[(vertices[:,1]<-565)&(vertices[:,2]>550)]
        levels=np.array([.9995,.6665,.3335,.0005])
        assert len(crown)>0 and np.min(abs(crown[:,7,None]-levels),axis=1).max()<1e-6, 'Cornice courses turn with world height'


def check_guild_geometry(directory, vanilla, config):
    """Check the stair sightlines, street elevations and their replacer bindings."""
    from build_ore_placement import split_reference_fields
    from build_property_catalog import records
    from requiem_cities_facades import BAY_X
    from requiem_cities_fighters_guild import SHELL_MESH as fighter_mesh
    from requiem_cities_outfitter import SHOP

    entrance = None
    placements = []
    fighter_pieces = []
    shop_pieces = []
    for kind,fields,_ in records(directory/'Requiem_Cities.omwaddon'):
        if kind != 'CELL':
            continue
        header, blocks = split_reference_fields(fields)
        guild = dict(header)['NAME'].rstrip(b'\0').lower() == b'balmora, guild of mages'
        fighters = dict(header)['NAME'].rstrip(b'\0').lower() == b'balmora, guild of fighters'
        shop = dict(header)['NAME'].rstrip(b'\0') == SHOP.encode()
        if not (guild or fighters or shop):
            continue
        for ref in map(dict,blocks):
            if 'DELE' in ref:
                continue
            index, = unpack('<I',ref['FRMR'])
            pose = np.array(unpack('<6f',ref['DATA']))
            if index == (0x01000000 | MAIN_DOOR):
                entrance = tuple(pose[:3])
            if fighters and index >> 24 and (index & 0xffffff) not in (0xdd8d,0x5c57c):
                continue
            target = shop_pieces if shop else fighter_pieces if fighters else placements
            target.append((ref['NAME'].rstrip(b'\0').decode().lower(),pose))
    check_stair_views(vanilla,directory,placements)
    check_stair_views(vanilla,directory,fighter_pieces)
    from build_property_catalog import config_files
    oaab = next(p for p in config_files(config)[0] if p.name.lower()=='oaab_data.esm')
    dirs = [Path(line[5:].strip('"')) for line in config.read_text().splitlines() if line.startswith('data=')]
    shop_models = {}
    for kind,fields,_ in records(oaab):
        if kind != 'STAT':
            continue
        row = dict(fields)
        name = row['NAME'].rstrip(bytes(1)).decode().lower()
        if name in ('ab_in_hlaroombuild26','ab_in_hlahallledgepost'):
            mesh = row['MODL'].rstrip(bytes(1)).decode().replace(chr(92),'/')
            shop_models[name] = next(root/'meshes'/mesh for root in reversed(dirs) if (root/'meshes'/mesh).is_file())
    assert len(shop_models)==2
    check_stair_views(vanilla,directory,shop_pieces,flight_count=2,extra_models=shop_models)
    assert entrance == (-512,-640,-128)
    vanilla_textures={t for donor in ('ex_hlaalu_b_11','ex_hlaalu_win_01','ex_hlaalu_pole_01')
                      for t,_,_ in surfaces(vanilla/(donor+'.nif')) if t}
    for fighters,mesh in ((False,SHELL_MESH),(True,fighter_mesh)):
        shapes=list(surfaces(directory/'meshes'/mesh.replace(chr(92),'/')))
        check_crown_geometry(shapes,fighters)
        textures={t for t,_,_ in shapes if t}
        assert textures<=vanilla_textures, 'Guild facade still requires a custom banner texture'
        glass=np.concatenate([v[:,:3] for t,v,_ in shapes if t and 'glass' in t.lower()])
        assert all(np.any((glass[:,2]>low)&(glass[:,2]<high)) for low,high in
                   ((-200,-80),(40,175),(296,440)))
        solid=np.concatenate([v[:,:3] for t,v,_ in shapes if not t])
        ground=solid[solid[:,2]<-115]
        # Both corrected shoulders need terrain/standing-height clearance;
        # an absolute footing-X threshold cannot establish the real lane.
        if not fighters:
            top=glass[(glass[:,1]<-535)&(glass[:,2]>290)]
            for x in (BAY_X+13,BAY_X+128,BAY_X+243):
                assert np.count_nonzero(abs(top[:,0]-x)<36)>=5
            # The projecting underside leaves the full ground-level walkway outside it.
            assert solid[solid[:,1]<-580,2].min()>-55


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='directory containing lowercase vanilla Hlaalu interior NIFs')
    parser.add_argument('--check', action='store_true')
    scope=parser.add_mutually_exclusive_group()
    scope.add_argument('--fighters-only', action='store_true',
                        help='rebuild only the Fighters shell and its entry corner')
    scope.add_argument('--mages-only',action='store_true',
                       help='rebuild only the Mages shell and its existing bay tiles')
    parser.add_argument('--output',type=Path,
                        default=Path(__file__).resolve().parents[1]/'optional/requiem_cities')
    parser.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    facade = root/'extras/requiem_cities_prototypes/balmora_mages_closed_wing.nif'
    from requiem_cities_facades import guild_elevation
    from requiem_cities_fighters_guild import SHELL_MESH as fighter_mesh

    common = common_shell(facade)
    directory = args.output
    def emit(model, groups, label):
        result = encode_model(groups,label)
        destination = directory/'meshes'/model.replace(chr(92), '/')
        if args.check:
            if destination.read_bytes() != result:
                raise SystemExit(f'Packaged mesh differs from rebuild: {destination}')
        else:
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(result)
    for is_fighters, model in ((False,SHELL_MESH),(True,fighter_mesh)):
        if args.fighters_only and not is_fighters:continue
        if args.mages_only and is_fighters:continue
        groups = guild_elevation(common, args.directory, is_fighters, surfaces, cut)
        emit(model,groups,'Balmora Fighters Guild' if is_fighters else 'Balmora Mages Guild')
    from requiem_cities_fighters_guild import ENTRY_CORNER_MESH,WALL_POST_MESH
    if not args.mages_only:
        emit(ENTRY_CORNER_MESH,fighters_entry_corner(args.directory/'in_hlaalu_room_door1.nif'),
             'Fighters Guild complete entrance corner')
        emit(WALL_POST_MESH,fighters_wall_post(args.directory/'in_hlaalu_room_post.nif'),
             'Fighters Guild facade half-column')
    for name,(donor,offset,yaw) in BAY_TILES.items():
        if args.fighters_only:continue
        groups = make_bay_tile(args.directory/(donor+'.nif'),offset,yaw,surfaces,cut)
        emit(BAY_MESHES[name],groups,'Hlaalu bay '+str(offset))
    if args.check:
        if args.fighters_only:
            import tempfile
            from test_fighters_exterior_fit import inspect as check_fighters_fit
            with tempfile.TemporaryDirectory(prefix='fighters-built-fit-') as cache:
                print(check_fighters_fit(args.config,Path(cache),directory/'Requiem_Cities.omwaddon')['status'])
        elif args.mages_only:
            import tempfile
            from test_mages_exterior_fit import inspect as check_mages_fit
            check_bay_geometry(directory,args.directory)
            check_crown_geometry(list(surfaces(directory/'meshes'/SHELL_MESH.replace(chr(92),'/'))),False)
            with tempfile.TemporaryDirectory(prefix='mages-built-fit-')as cache:
                print(check_mages_fit(args.config,Path(cache),directory/'Requiem_Cities.omwaddon')['status'])
        else:
            check_bay_geometry(directory,args.directory)
            check_guild_geometry(directory,args.directory,args.config)
