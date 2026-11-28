"""Opaque linen garments fitted to the frozen authoring surface.

No source mesh/UV/weight/rig is changed. Cross-section convex envelopes bridge
cleavage and the space between the thighs as tensioned cloth. Actual cloth
thickness, overlapping edges, a side knot, UVs and source-triangle barycentric
skin transfers are delivered as separate meshes. The optional full-coverage
pelvic shell derives credited skin topology without modifying the body.
Native delivery is handled by the existing Visuals builder.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BODY = ROOT/'docs/assets/bodies/female_fit_v1/form_study_v7/body.json'
DEFAULT_PROFILE = ROOT/'tools/body_assets/body3_linen_wraps_v1.json'
DEFAULT_OUTPUT = ROOT/'docs/assets/bodies/female_fit_v1/surface_study_v8/garments.json'


def convex_hull(points):
    """Monotonic-chain hull of an actual skin section, not a fitted ellipse."""
    points = np.unique(np.asarray(points), axis=0)
    points = points[np.lexsort((points[:, 1], points[:, 0]))]
    def half(rows):
        output = []
        for point in rows:
            while len(output) >= 2:
                a, b = output[-2], output[-1]
                if (b[0]-a[0])*(point[1]-b[1])-(b[1]-a[1])*(point[0]-b[0]) > 0:
                    break
                output.pop()
            output.append(point)
        return output
    return np.asarray(half(points)[:-1]+half(points[::-1])[:-1])


class SkinSurface:
    def __init__(self, body, profile):
        self.body, self.profile = body, profile
        self.rows = [row for row in body['meshes'] if row['name'] in profile['skinParts']]
        assert {r['name'] for r in self.rows} == set(profile['skinParts'])
        triangles, sources = [], []
        self.vertex_weights = {}
        for row in self.rows:
            points, faces = np.asarray(row['vertices']), np.asarray(row['faces'])
            triangles.extend(points[faces])
            sources.extend((row['name'], i) for i in range(len(faces)))
            weights = [{} for _ in points]
            for bone, entries in row['weights'].items():
                for index, weight in entries:
                    weights[index][bone] = weight
            self.vertex_weights[row['name']] = weights
        self.triangles = np.asarray(triangles)
        self.sources = sources
        self.minimum = self.triangles.min(1)
        self.maximum = self.triangles.max(1)
        self.centers = self.triangles.mean(1)
        self.hulls = {}

    def section(self, z):
        key = round(float(z), 8)
        if key not in self.hulls:
            points = []
            for i, j in ((0, 1), (1, 2), (2, 0)):
                a, b = self.triangles[:, i], self.triangles[:, j]
                dz = b[:, 2]-a[:, 2]
                valid = (abs(dz) > 1e-12) & ((a[:, 2]-z)*(b[:, 2]-z) <= 0)
                t = (z-a[valid, 2])/dz[valid]
                points.extend(a[valid, :2]+t[:, None]*(b[valid, :2]-a[valid, :2]))
            assert len(points) >= 3, ('Missing skin section', z)
            self.hulls[key] = convex_hull(points)
        return self.hulls[key]

    def radius(self, theta, z):
        step = self.profile['sectionStep']
        low = np.floor(z/step)*step
        blend = (z-low)/step
        return ((1-blend)*self.section_radius(theta, low)
                +blend*self.section_radius(theta, low+step))

    def section_radius(self, theta, z):
        hull = self.section(z)
        origin = np.asarray((0., self.profile['sectionAxisY']))
        direction = np.asarray((np.sin(theta), np.cos(theta)))
        a, edge = hull, np.roll(hull, -1, axis=0)-hull
        cross = lambda x, y: x[..., 0]*y[..., 1]-x[..., 1]*y[..., 0]
        determinant = cross(np.broadcast_to(direction, edge.shape), edge)
        valid = abs(determinant) > 1e-12
        distance = cross(a-origin, edge)/np.where(valid, determinant, 1)
        u = cross(a-origin, np.broadcast_to(direction, edge.shape))/np.where(valid, determinant, 1)
        valid &= (distance > 0) & (u >= -1e-9) & (u <= 1+1e-9)
        assert np.any(valid), ('No convex envelope ray', theta, z)
        return float(distance[valid].max())

    @staticmethod
    def closest_on_triangles(point, triangles):
        a, b, c = triangles[:, 0], triangles[:, 1], triangles[:, 2]
        ab, ac, ap = b-a, c-a, point-a
        aa, bb, cc = (ab*ab).sum(1), (ab*ac).sum(1), (ac*ac).sum(1)
        d, e = (ap*ab).sum(1), (ap*ac).sum(1)
        denominator = aa*cc-bb*bb
        v = (cc*d-bb*e)/np.maximum(denominator, 1e-20)
        w = (aa*e-bb*d)/np.maximum(denominator, 1e-20)
        bary = np.stack((1-v-w, v, w), axis=1)
        projected = np.einsum('ni,nij->nj', bary, triangles)
        inside = (bary >= 0).all(1) & (denominator > 1e-20)
        candidates, coefficients = [projected], [bary]
        for i, j in ((0, 1), (1, 2), (2, 0)):
            start, delta = triangles[:, i], triangles[:, j]-triangles[:, i]
            t = np.clip(((point-start)*delta).sum(1)/np.maximum((delta*delta).sum(1), 1e-20), 0, 1)
            bc = np.zeros((len(triangles), 3))
            bc[:, i], bc[:, j] = 1-t, t
            candidates.append(start+t[:, None]*delta)
            coefficients.append(bc)
        candidates, coefficients = np.stack(candidates, axis=1), np.stack(coefficients, axis=1)
        distance = ((candidates-point)**2).sum(2)
        distance[~inside, 0] = np.inf
        chosen = distance.argmin(1)
        return (candidates[np.arange(len(triangles)), chosen],
                coefficients[np.arange(len(triangles)), chosen], distance.min(1))

    def transfer(self, point):
        count = min(self.profile['transferCandidateCount'], len(self.triangles))
        centers = ((self.centers-point)**2).sum(1)
        first = np.argpartition(centers, count-1)[:count]
        _, _, distances = self.closest_on_triangles(point, self.triangles[first])
        # Refine every triangle whose AABB could beat the preliminary answer.
        # This makes the barycentric projection exact, not just nearest-centroid.
        box = np.maximum(np.maximum(self.minimum-point, point-self.maximum), 0)
        candidates = np.flatnonzero((box*box).sum(1) <= distances.min()+1e-12)
        points, barycentrics, distances = self.closest_on_triangles(point, self.triangles[candidates])
        best = int(np.argmin(distances))
        part, face = self.sources[candidates[best]]
        bary = barycentrics[best]
        row = next(row for row in self.rows if row['name'] == part)
        indices = row['faces'][face]
        weights = {}
        for vertex, coefficient in zip(indices, bary):
            for bone, weight in self.vertex_weights[part][vertex].items():
                weights[bone] = weights.get(bone, 0.)+coefficient*weight
        total = sum(weights.values())
        weights = {bone: float(weight/total) for bone, weight in weights.items() if weight > 1e-12}
        return weights, {'bodyMesh': part, 'face': face, 'barycentric': bary.tolist(),
                         'sourcePoint': points[best].tolist(), 'distance': float(np.sqrt(distances[best]))}


def vertex_normals(vertices, faces, epsilon):
    points, faces = np.asarray(vertices), np.asarray(faces)
    tri = points[faces]
    cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    area = np.linalg.norm(cross, axis=1)
    assert area.min() > epsilon, ('Degenerate cloth face', float(area.min()))
    normal = cross/area[:, None]
    result = np.zeros_like(points)
    for corner in range(3):
        a, b = tri[:, (corner+1)%3]-tri[:, corner], tri[:, (corner+2)%3]-tri[:, corner]
        cosine = (a*b).sum(1)/np.maximum(np.linalg.norm(a, axis=1)*np.linalg.norm(b, axis=1), epsilon)
        np.add.at(result, faces[:, corner], normal*np.arccos(np.clip(cosine, -1, 1))[:, None])
    return result/np.maximum(np.linalg.norm(result, axis=1)[:, None], epsilon)


def physical_grid_uv(points, tile_extent):
    """Rest cloth arc lengths; a repeated linen tile has one physical scale."""
    rows, columns = points.shape[:2]
    uv = np.zeros((rows, columns, 2))
    uv[:, 1:, 0] = np.cumsum(np.linalg.norm(np.diff(points, axis=1), axis=2), axis=1)/tile_extent
    uv[1:, :, 1] = np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=2), axis=0)/tile_extent
    return uv.reshape(-1, 2)


def shell(name, group, outer, inner, uv, columns, rows, surface, profile, closed=True, anchors=None):
    """Two cloth surfaces and real thickness edges, with separate wall UVs."""
    count = len(outer)
    vertices = [point.copy() for points in (outer, inner) for point in points]
    uv = physical_grid_uv(outer.reshape(rows, columns, 3), profile['tileExtentNative'])
    texture_coordinates = np.concatenate((uv, uv)).tolist()
    source_indices = list(range(count))*2
    faces, outer_faces = [], []
    for row in range(rows-1):
        for column in range(columns-1):
            a = row*columns+column
            b, c, d = a+1, a+columns+1, a+columns
            outer_faces.extend(((a, d, c), (a, c, b)))
    faces.extend(outer_faces)
    faces.extend(tuple(count+i for i in tri[::-1]) for tri in outer_faces)
    boundaries = [(i, i+1) for i in range(columns-1)]
    boundaries += [((rows-1)*columns+i+1, (rows-1)*columns+i) for i in range(columns-1)]
    if not closed:
        boundaries += [((row+1)*columns, row*columns) for row in range(rows-1)]
        boundaries += [(row*columns+columns-1, (row+1)*columns+columns-1) for row in range(rows-1)]
    for a, b in boundaries:
        wall = (a, b, count+b, count+a)
        first = len(vertices)
        vertices.extend(vertices[index].copy() for index in wall)
        source_indices.extend(index % count for index in wall)
        length = np.linalg.norm(outer[b]-outer[a])/profile['tileExtentNative']
        thickness = np.linalg.norm(outer[a]-inner[a])/profile['tileExtentNative']
        texture_coordinates.extend(((0, 0), (length, 0), (length, thickness), (0, thickness)))
        faces.extend(((first, first+1, first+2), (first, first+2, first+3)))
    values, references = [], []
    for index,point in enumerate((outer+inner)/2):
        weights, transfer = anchors[index] if anchors is not None else surface.transfer(point)
        values.append(weights)
        references.append(transfer)
    weights, transfers = {}, []
    for index, source_index in enumerate(source_indices):
        for bone, weight in values[source_index].items():
            weights.setdefault(bone, []).append([index, weight])
        transfer = references[source_index]
        transfers.append(dict(transfer, distance=float(np.linalg.norm(vertices[index]-transfer['sourcePoint']))))
    normals = vertex_normals(vertices, faces, profile['normalEpsilon'])
    return {'name': name, 'garmentGroup': group, 'material': 'linen',
            'vertices': np.asarray(vertices).tolist(), 'normals': normals.tolist(),
            'uv': texture_coordinates, 'faces': [list(face) for face in faces],
            'weights': weights, 'skinTransfer': transfers,
            'outerFaceCount': len(outer_faces), 'thicknessGeometry': True,
            'uvTileExtentNative': profile['tileExtentNative'],
            'midSurfacePoints': ((outer+inner)/2).tolist(), 'midSurfaceIndices': source_indices,
            'midSurfaceGridShape': [rows, columns], 'closedCircumference': closed,
            'renderState': {'oneSided': True, 'faceDrawMode': 1}}


def band_heights(shape, theta):
    front = max(0., np.cos(theta))**2
    low = shape['bottomZ']-shape['frontBottomDrop']*front
    top = shape['topZ']
    if 'sideTopDrop' in shape:
        top -= shape['sideTopDrop']*np.sin(theta)**shape['sideTopPower']
    top+=shape['frontTopRise']*front
    if shape.get('topHeightOffsets'):
        offsets=shape['topHeightOffsets']
        top+=float(np.interp(theta,offsets['theta'],offsets['nativeZ']))
    return low,top


def fit_neutral_chest_top(surface, body, profile):
    """Fit the rest cut to the existing neutral pose, retaining skin motion.

    Only the garment's upper boundary changes. Every emitted point, UV and
    skin transfer is subsequently rebuilt from the resolved rest shape.
    """
    import copy
    from review_requiem_linen_wraps import recipe_matrices
    original=profile['chest'];config=original['neutralTopFit']
    recipes=json.loads((ROOT/profile['compactFit']['poseRecipes']).read_text())
    recipe=next(r['recipe'] for r in recipes['formStudy']['poses'] if r['pose']==config['pose'])
    matrices=recipe_matrices(body,recipe)
    angles=np.linspace(-np.pi,np.pi,original['thetaSegments']+1)
    offsets=[]
    def posed_height(theta,drop):
        trial=dict(original);trial['topZ']=original['topZ']-drop
        inner,direction=band_point(surface,trial,theta,1.)
        mid=inner+.5*trial['thickness']*direction
        values,_=surface.transfer(mid)
        mesh={'vertices':[inner+trial['thickness']*direction],
              'midSurfacePoints':[mid],'midSurfaceIndices':[0],
              'weights':{bone:[[0,value]] for bone,value in values.items()}}
        stabilize_chest_binding(mesh,body,profile['chestBinding'],profile['sectionAxisY'])
        point=mesh['vertices'][0]
        return sum(entries[0][1]*(matrix[:3,:3]@point+matrix[:3,3])[2]
                   for bone,entries in mesh['weights'].items() if entries
                   for matrix in [matrices[bone]])
    for angle in angles:
        a,b=config['frontCosineFade'];front=np.clip((np.cos(angle)-a)/(b-a),0,1)
        mask=1-front*front*(3-2*front)
        if mask<1e-10:
            offsets.append(0.);continue
        target=band_heights(original,angle)[1]
        low,high=0.,config['maximumDropNative']
        assert posed_height(angle,high)<=target+config['toleranceNative'],('Neutral top fit bracket',angle)
        if posed_height(angle,0.)<=target:
            offsets.append(0.);continue
        for _ in range(config['iterations']):
            middle=(low+high)*.5
            if posed_height(angle,middle)>target:low=middle
            else:high=middle
        offsets.append(-mask*(low+high)*.5)
    offsets=(np.asarray(offsets)+np.asarray(offsets)[::-1])*.5
    resolved=copy.deepcopy(original)
    resolved['topHeightOffsets']={'theta':angles.tolist(),'nativeZ':offsets.tolist(),
        'scope':'Static rest cut fitted to neutral A pose; normal source arm-follow remains.'}
    return resolved


def band_point(surface, shape, theta, v):
    low, high = band_heights(shape, theta)
    z = low+(high-low)*v
    hem = shape['hemLift']*(np.exp(-(v/shape['hemWidth'])**2)+np.exp(-((1-v)/shape['hemWidth'])**2))
    wrinkle = shape['wrinkleAmplitude']*(1+np.sin(theta*shape['wrinkleTurns']+v*np.pi*shape['wrinkleRows']))*.5*np.sin(np.pi*v)**2
    center = shape['foldCenter']+shape['foldSlant']*np.sin(theta)
    fold = shape['foldAmplitude']*np.exp(-((v-center)/shape['foldWidth'])**2)
    for crease in shape.get('tensionFolds', []):
        center = crease['center']+crease['slant']*np.sin(theta+crease['phase'])
        fold += crease['amplitude']*np.exp(-((v-center)/crease['width'])**2)
    if shape.get('gatheredFolds'):
        gathered=shape['gatheredFolds']
        distance=np.arctan2(np.sin(theta-gathered['anchorTheta']),np.cos(theta-gathered['anchorTheta']))
        spread=(1-np.cos(distance))*.5
        for near,far,width,amplitude in zip(gathered['nearFractions'],gathered['farFractions'],
                                          gathered['widths'],gathered['amplitudes']):
            center=near+(far-near)*spread
            width*=.35+.65*np.sqrt(spread)
            fold+=amplitude*np.exp(-((v-center)/width)**2)
        fold+=gathered['gatherAmplitude']*np.exp(-(distance/gathered['gatherAngularWidth'])**2)*np.sin(
            np.pi*v)**2*(1+np.sin(2*np.pi*v*gathered['gatherTurns']))*.5
    if shape.get('edgeTurn'):
        edge=shape['edgeTurn']
        for center in edge['centers']:
            fold+=edge['amplitude']*np.exp(-((v-center)/edge['width'])**2)
    for ease in [shape['drapeEase']] if 'drapeEase' in shape else []:
        a, b = ease['frontCosineGate']
        t = np.clip((np.cos(theta)-a)/(b-a), 0, 1)
        fold += ease['amount']*max(0., 1-((z-ease['centerZ'])/ease['radiusZ'])**2)**2*t*t*(3-2*t)
    if shape.get('motionHemEase'):
        ease=shape['motionHemEase'];a,b=ease['fractionFade']
        f=np.clip((v-a)/(b-a),0,1);f=1-f*f*(3-2*f)
        a,b=ease['frontCosineGate'];g=np.clip((np.cos(theta)-a)/(b-a),0,1)
        fold+=ease['amount']*f*g*g*(3-2*g)
    clearance=shape['clearance']
    if shape.get('lowerClearance'):
        lower=shape['lowerClearance'];a,b=lower['fadeFractions']
        t=np.clip((v-a)/(b-a),0,1);t=t*t*(3-2*t)
        clearance=lower['amount']*(1-t)+clearance*t
    radius = surface.radius(theta, z)+clearance+hem+wrinkle+fold
    direction = np.asarray((np.sin(theta), np.cos(theta), 0.))
    return np.asarray((0., surface.profile['sectionAxisY'], z))+radius*direction, direction


def make_band(surface, shape, group, profile):
    theta = np.linspace(-np.pi, np.pi, shape['thetaSegments']+1)
    vs = np.linspace(0, 1, shape['verticalSegments']+1)
    inner, outer, uv = [], [], []
    for v in vs:
        for i, angle in enumerate(theta):
            point, direction = band_point(surface, shape, angle, v)
            inner.append(point)
            outer.append(point+shape['thickness']*direction)
            uv.append((i/(len(theta)-1), v))
    return shell(group.title()+' linen continuous wrap', group, np.asarray(outer), np.asarray(inner),
                 np.asarray(uv), len(theta), len(vs), surface, profile)


def make_overlap(surface, shape, overlay, group, profile):
    count = round(shape['thetaSegments']*(overlay['thetaEnd']-overlay['thetaStart'])/(2*np.pi))
    theta = np.linspace(overlay['thetaStart'], overlay['thetaEnd'], count+1)
    vs = np.linspace(0, 1, overlay['verticalSegments']+1)
    inner, outer, uv = [], [], []
    for v in vs:
        for i, angle in enumerate(theta):
            slant=overlay['slant']
            if 'backSlant' in overlay:
                front=(1+np.cos(angle))*.5
                slant=overlay['backSlant']+(slant-overlay['backSlant'])*front
            fraction = overlay['center']+slant*np.sin(angle+overlay.get('phase', 0.))+(v-.5)*overlay['width']
            if overlay.get('gatherAtAnchor'):
                gather=overlay['gatherAtAnchor'];spread=(1-np.cos(angle-gather['theta']))*.5
                centre=gather['nearCenter']+(gather['farCenter']-gather['nearCenter'])*spread
                width=gather['nearWidth']+(gather['farWidth']-gather['nearWidth'])*spread
                fraction=centre+(v-.5)*width
            assert 0 < fraction < 1
            point, direction = band_point(surface, shape, angle, fraction)
            point += (shape['thickness']+overlay['clearance'])*direction
            inner.append(point)
            outer.append(point+overlay['thickness']*direction)
            uv.append((i/(len(theta)-1), v))
    closed = abs((overlay['thetaEnd']-overlay['thetaStart'])-2*np.pi) < 1e-9
    return shell(overlay['name'], group, np.asarray(outer), np.asarray(inner), np.asarray(uv),
                 len(theta), len(vs), surface, profile, closed=closed)


def make_knot(surface, profile):
    shape, knot = profile['hips'], profile['knot']
    theta, z = knot['theta'], knot['z']
    radial = np.asarray((np.sin(theta), np.cos(theta), 0.))
    tangent = np.asarray((np.cos(theta), -np.sin(theta), 0.))
    up = np.asarray((0., 0., 1.))
    center = np.asarray((0., profile['sectionAxisY'], z))
    low,high=band_heights(shape,theta)
    anchor, _ = band_point(surface, shape, theta, (z-low)/(high-low))
    center += (np.linalg.norm(anchor[:2]-[0., profile['sectionAxisY']])+shape['thickness']+knot['radialLift'])*radial
    result = []
    for index, angle in enumerate((0., knot['secondLoopAngle'])):
        along = np.cos(angle)*tangent+np.sin(angle)*up
        across = -np.sin(angle)*tangent+np.cos(angle)*up
        vertices, uv = [], []
        for i, u in enumerate(np.linspace(0, 2*np.pi, knot['loopSegments']+1)):
            for j, v in enumerate(np.linspace(0, 2*np.pi, knot['crossSegments']+1)):
                offset = (knot['loopLength']+knot['loopDepth']*np.cos(v))*np.cos(u)*along
                offset += (knot['loopWidth']+knot['loopDepth']*np.cos(v))*np.sin(u)*across
                offset += knot['loopDepth']*np.sin(v)*radial
                vertices.append(center+offset+(index*knot['secondLoopRadialOffset'])*radial)
                uv.append((i/knot['loopSegments'], j/knot['crossSegments']))
        faces, columns = [], knot['crossSegments']+1
        for i in range(knot['loopSegments']):
            for j in range(knot['crossSegments']):
                a = i*columns+j
                faces.extend(((a, a+columns+1, a+columns), (a, a+1, a+columns+1)))
        points = np.asarray(vertices)
        weights, transfers = {}, []
        for i, point in enumerate(points):
            values, transfer = surface.transfer(point)
            transfers.append(transfer)
            for bone, value in values.items():
                weights.setdefault(bone, []).append([i, value])
        result.append({'name': 'Hips linen knot fold '+str(index+1), 'garmentGroup': 'knot',
            'material': 'linen', 'vertices': points.tolist(), 'normals': vertex_normals(points, faces, profile['normalEpsilon']).tolist(),
            'uv': physical_grid_uv(points.reshape(knot['loopSegments']+1, columns, 3), profile['tileExtentNative']).tolist(),
            'uvTileExtentNative': profile['tileExtentNative'], 'faces': faces, 'weights': weights, 'skinTransfer': transfers,
            'thicknessGeometry': True, 'renderState': {'oneSided': True, 'faceDrawMode': 1}})
    for index, length in enumerate(knot['tailLengths']):
        inner, outer, uv = [], [], []
        rows, columns = knot['tailSegments']+1, knot['tailWidthSegments']+1
        for v in np.linspace(0, 1, rows):
            twist = knot['tailTwist']*np.sin(np.pi*v)*(1 if index else -1)
            width_axis = np.cos(twist)*tangent+np.sin(twist)*radial
            for u in np.linspace(0, 1, columns):
                point = center+(index-.5)*knot['tailRootSeparation']*tangent-length*v*up
                point += knot['tailLean'][index]*length*v*tangent
                point += knot['tailRadialDrop']*np.sin(np.pi*v)*radial
                point += (u-.5)*knot['tailWidth']*(1-knot['tailTipTaper']*v)*width_axis
                angle = np.arctan2(point[0], point[1]-profile['sectionAxisY'])
                low,high=band_heights(shape,angle)
                base_point, outward = band_point(surface, shape, angle, (point[2]-low)/(high-low))
                base_radius = np.linalg.norm(base_point[:2]-[0., profile['sectionAxisY']])
                radius = np.linalg.norm(point[:2]-[0., profile['sectionAxisY']])
                minimum = base_radius+shape['thickness']+knot['tailSurfaceClearance']
                point += max(0., minimum-radius)*outward
                inner.append(point)
                outer.append(point+knot['tailThickness']*outward)
                uv.append((u, v))
        # The parametric shell winding assumes increasing rows point upward.
        result.append(shell('Hips linen tie end '+str(index+1), 'knot',
            np.asarray(outer).reshape(rows, columns, 3)[::-1].reshape(-1, 3),
            np.asarray(inner).reshape(rows, columns, 3)[::-1].reshape(-1, 3),
            np.asarray(uv).reshape(rows, columns, 2)[::-1].reshape(-1, 2), columns, rows, surface, profile, closed=False))
    return result


def pelvic_wrap_relief(points, profile):
    """Small outward cloth folds; keep the lower front's reviewed fit intact."""
    config = profile['lowerLoincloth']['wrapRelief']
    points = np.asarray(points)
    radial = points[:, :2]-[0., profile['sectionAxisY']]
    radius = np.linalg.norm(radial, axis=1)
    unit = radial/np.maximum(radius[:, None], 1e-12)
    front = unit[:, 1]
    cross = unit[:, 0]
    z = points[:, 2]
    low, high = config['lowerFadeZ']
    assert high > low
    t = np.clip((z-low)/(high-low), 0., 1.)
    gate = t*t*(3-2*t)
    amount = np.full(len(points), config.get('loftNative', 0.))
    for fold in config['folds']:
        assert fold['width'] > 0 and fold['heightNative'] >= 0
        skew = fold['frontSlant']*np.maximum(front, 0.)+fold['rearSlant']*np.maximum(-front, 0.)
        centre = fold['height']+skew*cross
        distance = (z-centre)/fold['width']
        if fold.get('kind') == 'lap':
            # One continuous raised winding, with a short turned-down edge.
            # It is not a second sheet that could cross the base in a pose.
            t = np.clip(distance+.5, 0., 1.)
            amount += fold['heightNative']*t*t*(3-2*t)
        else:
            amount += fold['heightNative']*np.exp(-.5*distance*distance)*(1+.25*np.tanh(distance))
    waist = profile['lowerLoincloth']['waistTopZ']-profile['lowerLoincloth']['frontDip']*np.maximum(front, 0.)**2
    roll = config['waistRoll']
    assert roll['width'] > 0 and roll['heightNative'] >= 0
    distance = (waist-z-roll['belowTop'])/roll['width']
    amount += roll['heightNative']*np.exp(-.5*distance*distance)
    amount *= gate
    if config.get('lateralFadeX'):
        low, high = config['lateralFadeX']
        t = np.clip((abs(points[:, 0])-low)/(high-low), 0., 1.)
        amount *= 1-t*t*(3-2*t)
    result = np.zeros_like(points)
    result[:, :2] = unit*amount[:, None]
    return result


def make_pelvic_linen_shell(body, profile):
    """Full pelvic coverage on the frozen skin, with declared cloth construction.

    The source skin is read only. Cloth uses source UV seams by default or
    its own optional wrap chart; geometric seam identities share positions,
    normals and transferred weights. Clipping creates an open waist, never
    an internal torso cap.
    """
    from collections import Counter, defaultdict

    config = profile['lowerLoincloth']
    mode = config.get('mode', 'thick_shell')
    assert mode in ('thick_shell', 'thin_paired')
    thin = mode == 'thin_paired'
    source_name = config['sourceMesh']
    source = next(row for row in body['meshes'] if row['name'] == source_name)
    points = np.asarray(source['vertices'], dtype=float)
    source_normals = np.asarray(source['normals'], dtype=float)
    source_uv = np.asarray(source['uv'], dtype=float)
    source_faces = np.asarray(source['faces'], dtype=int)
    epsilon = float(config.get('seamTolerance', 1e-5))
    assert epsilon > 0 and config['clearance'] > 0
    assert (config['thickness'] == 0) if thin else (config['thickness'] > 0)
    axis_y = float(profile['sectionAxisY'])
    wrap_uv = config.get('wrapUV')
    if wrap_uv:
        assert wrap_uv['radiusNative'] > 0 and wrap_uv['seam'] == 'left'

    def wrap_coordinates(point, face_index):
        # The new cloth has one continuous chart around the front and rear.
        # Unwrap each source triangle at the left flank, duplicating only the
        # needed own UV vertices rather than inheriting mirrored skin charts.
        phi = float(np.mod(np.arctan2(point[0], point[1]-axis_y)+np.pi*.5, np.pi*2))
        triangle = points[source_faces[face_index]]
        angles = np.mod(np.arctan2(triangle[:, 0], triangle[:, 1]-axis_y)+np.pi*.5, np.pi*2)
        if np.ptp(angles) > np.pi and phi < np.pi:
            phi += np.pi*2
        vertical = config['waistTopZ']-point[2]
        if wrap_uv.get('windingDirection'):
            winding = wrap_uv['windingDirection']
            radius = max(float(np.hypot(point[0], point[1]-axis_y)), epsilon)
            front, cross = (point[1]-axis_y)/radius, point[0]/radius
            skew = (winding['frontSlant']*max(front, 0.)
                    +winding['rearSlant']*max(-front, 0.))*cross
            low, high = winding['lowerFadeZ']
            assert high > low
            t = float(np.clip((point[2]-low)/(high-low), 0., 1.))
            vertical += skew*t*t*(3-2*t)
        return np.asarray((phi*wrap_uv['radiusNative'], vertical))

    def cut_distance(point):
        x, y, z = point
        radius = np.hypot(x, y-axis_y)
        front = max(0., (y-axis_y)/radius)**2 if radius > epsilon else 0.
        return z-(config['waistTopZ']-config['frontDip']*front)

    # A spatial seam weld, rather than rounded coordinate keys which can split
    # points lying on opposite sides of a quantization-cell boundary.
    buckets, representatives, geometry_ids = defaultdict(list), [], []
    for index, point in enumerate(points):
        cell = tuple(np.floor(point/epsilon).astype(int))
        found = None
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for candidate in buckets[(cell[0]+dx, cell[1]+dy, cell[2]+dz)]:
                        if np.linalg.norm(point-points[representatives[candidate]]) <= epsilon:
                            found = candidate
                            break
                    if found is not None:
                        break
                if found is not None:
                    break
            if found is not None:
                break
        if found is None:
            found = len(representatives)
            representatives.append(index)
            buckets[cell].append(found)
        geometry_ids.append(found)
    geometry_ids = np.asarray(geometry_ids, dtype=int)
    duplicate_faces = defaultdict(list)
    for face_index, face in enumerate(source_faces):
        duplicate_faces[tuple(sorted(map(int, geometry_ids[face])))].append(face_index)
    removed_flaps = set()
    for indices in duplicate_faces.values():
        if len(indices) != 2:
            continue
        first, second = points[source_faces[indices]]
        a = np.cross(first[1]-first[0], first[2]-first[0])
        b = np.cross(second[1]-second[0], second[2]-second[0])
        if np.dot(a, b) < 0:
            # Robert's tiny centre-crotch seam includes one opposite-winding
            # duplicate pair: a zero-volume flap, not part of the skin envelope.
            # Omit it from the own cloth only; never repair the frozen body.
            removed_flaps.update(indices)
    vertex_face = {}
    for face_index, face in enumerate(source_faces):
        for corner, index in enumerate(face):
            vertex_face.setdefault(int(index), (face_index, corner))
    welded_normals = np.zeros((len(representatives), 3))
    np.add.at(welded_normals, geometry_ids, source_normals)
    welded_normals /= np.maximum(np.linalg.norm(welded_normals, axis=1)[:, None], 1e-12)
    geometry_points, geometry_normals, geometry_references = [], [], []
    for identity, index in enumerate(representatives):
        face_index, corner = vertex_face[index]
        bary = np.eye(3)[corner]
        geometry_points.append(points[index].copy())
        geometry_normals.append(welded_normals[identity].copy())
        geometry_references.append({'bodyMesh': source_name, 'face': face_index,
            'barycentric': bary.tolist(), 'sourcePoint': points[index].tolist(),
            'sourceVertexIndex': index})

    cuts = {}

    def intersect(first, second, face_index):
        # Cache by geometric edge so duplicated UV seams cannot develop cracks.
        first_id, first_bary = first
        second_id, second_bary = second
        key = tuple(sorted((first_id, second_id)))
        if key not in cuts:
            triangle = points[source_faces[face_index]]
            a, b = first_bary@triangle, second_bary@triangle
            da, db = cut_distance(a), cut_distance(b)
            if abs(da) <= 1e-12:
                cuts[key] = (first_id, 0., first_id)
            elif abs(db) <= 1e-12:
                cuts[key] = (second_id, 1., first_id)
            else:
                low, high = 0., 1.
                for _ in range(48):
                    fraction = (low+high)*.5
                    value = cut_distance(a+(b-a)*fraction)
                    if (value <= 0) == (da <= 0):
                        low = fraction
                    else:
                        high = fraction
                fraction = (low+high)*.5
                bary = first_bary*(1-fraction)+second_bary*fraction
                position = bary@triangle
                normal = geometry_normals[first_id]*(1-fraction)+geometry_normals[second_id]*fraction
                normal /= np.linalg.norm(normal)
                identity = len(geometry_points)
                geometry_points.append(position)
                geometry_normals.append(normal)
                geometry_references.append({'bodyMesh': source_name, 'face': face_index,
                    'barycentric': bary.tolist(), 'sourcePoint': position.tolist()})
                cuts[key] = (identity, fraction, first_id)
        identity, fraction, orientation = cuts[key]
        if orientation != first_id:
            fraction = 1-fraction
        return identity, first_bary*(1-fraction)+second_bary*fraction

    # Preserve source UV charts, including their seam duplicates, but build
    # only one geometric wall for each true waist/leg-opening boundary.
    base_ids, base_uv, surface_faces, surface_source_faces, uv_vertices = [], [], [], [], {}

    def output_vertex(value, face_index):
        identity, bary = value
        uv = (wrap_coordinates(geometry_points[identity], face_index) if wrap_uv
              else bary@source_uv[source_faces[face_index]])
        key = (identity, *np.round(uv, 12))
        if key not in uv_vertices:
            uv_vertices[key] = len(base_ids)
            base_ids.append(identity)
            base_uv.append(uv)
        return uv_vertices[key]

    pending_triangles = []
    for face_index, face in enumerate(source_faces):
        if face_index in removed_flaps:
            continue
        polygon = [(int(geometry_ids[index]), np.eye(3)[corner])
                   for corner, index in enumerate(face)]
        clipped = []
        for previous, current in zip(polygon[-1:]+polygon[:-1], polygon):
            before = cut_distance(geometry_points[previous[0]]) <= 1e-10
            after = cut_distance(geometry_points[current[0]]) <= 1e-10
            if before != after:
                clipped.append(intersect(previous, current, face_index))
            if after:
                clipped.append(current)
        clean = []
        for value in clipped:
            if not clean or clean[-1][0] != value[0]:
                clean.append(value)
        if len(clean) > 1 and clean[0][0] == clean[-1][0]:
            clean.pop()
        for index in range(1, len(clean)-1):
            triangle = [clean[0], clean[index], clean[index+1]]
            p = np.asarray([geometry_points[value[0]] for value in triangle])
            if np.linalg.norm(np.cross(p[1]-p[0], p[2]-p[0])) <= profile['normalEpsilon']:
                continue
            pending_triangles.append((face_index, triangle))

    refine = config.get('refine')
    refinement_levels = []
    if refine:
        assert refine['maxEdge'] > 0 and int(refine['levels']) == refine['levels'] and refine['levels'] >= 0
        if 'maxAbsX' in refine:
            assert refine['maxAbsX'] > 0
        midpoint_ids = {}

        def midpoint(first, second, face_index):
            first_id, first_bary = first
            second_id, second_bary = second
            key = tuple(sorted((first_id, second_id)))
            bary = (first_bary+second_bary)*.5
            if key not in midpoint_ids:
                position = (geometry_points[first_id]+geometry_points[second_id])*.5
                normal = geometry_normals[first_id]+geometry_normals[second_id]
                normal /= np.linalg.norm(normal)
                identity = len(geometry_points)
                geometry_points.append(position)
                geometry_normals.append(normal)
                geometry_references.append({'bodyMesh': source_name, 'face': face_index,
                    'barycentric': bary.tolist(), 'sourcePoint': position.tolist()})
                midpoint_ids[key] = identity
            return midpoint_ids[key], bary

        for level in range(int(refine['levels'])):
            selected = set()
            for _, triangle in pending_triangles:
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    first, second = triangle[a][0], triangle[b][0]
                    p, q = geometry_points[first], geometry_points[second]
                    if (min(p[2], q[2]) >= refine['aboveZ']
                            and max(abs(p[0]), abs(q[0])) <= refine.get('maxAbsX', np.inf)
                            and np.linalg.norm(p-q) > refine['maxEdge']):
                        selected.add(tuple(sorted((first, second))))
            if not selected:
                break
            refined = []
            for face_index, triangle in pending_triangles:
                mids = [midpoint(triangle[a], triangle[b], face_index)
                        if tuple(sorted((triangle[a][0], triangle[b][0]))) in selected else None
                        for a, b in ((0, 1), (1, 2), (2, 0))]
                active = [i for i, value in enumerate(mids) if value is not None]
                if not active:
                    children = [triangle]
                elif len(active) == 1:
                    edge = active[0]
                    a, b, c = [triangle[(edge+i)%3] for i in range(3)]
                    middle = mids[edge]
                    children = [(a, middle, c), (middle, b, c)]
                elif len(active) == 2:
                    # Rotate so AB is the unsplit edge; BC/CA are shared by
                    # the cut corner. Choose the shorter remaining quad diagonal.
                    missing = next(i for i in range(3) if mids[i] is None)
                    a, b, c = [triangle[(missing+i)%3] for i in range(3)]
                    bc, ca = mids[(missing+1)%3], mids[(missing+2)%3]
                    ac_distance = np.linalg.norm(geometry_points[a[0]]-geometry_points[bc[0]])
                    ba_distance = np.linalg.norm(geometry_points[b[0]]-geometry_points[ca[0]])
                    children = ([(a, b, bc), (a, bc, ca), (ca, bc, c)] if ac_distance <= ba_distance
                                else [(a, b, ca), (b, bc, ca), (ca, bc, c)])
                else:
                    a, b, c = triangle
                    ab, bc, ca = mids
                    children = [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
                refined.extend((face_index, list(child)) for child in children)
            refinement_levels.append({'level': level+1, 'splitGeometricEdges': len(selected),
                                      'trianglesBefore': len(pending_triangles), 'trianglesAfter': len(refined)})
            pending_triangles = refined

    for face_index, triangle in pending_triangles:
        surface_faces.append([output_vertex(value, face_index) for value in triangle])
        surface_source_faces.append(face_index)

    assert surface_faces, 'Waist clipping removed the whole pelvic surface'
    base_ids = np.asarray(base_ids, dtype=int)
    base = np.asarray(geometry_points)[base_ids]
    direction = np.asarray(geometry_normals)[base_ids]
    surface_faces = np.asarray(surface_faces, dtype=int)
    edge_count, edge_representative = Counter(), {}
    for face in surface_faces:
        for a, b in zip(face, np.roll(face, -1)):
            key = tuple(sorted((int(base_ids[a]), int(base_ids[b]))))
            edge_count[key] += 1
            edge_representative.setdefault(key, (int(a), int(b)))
    assert all(count <= 2 for count in edge_count.values()), 'Nonmanifold source pelvic surface'
    boundaries = [edge_representative[key] for key, count in edge_count.items() if count == 1]
    graph = defaultdict(set)
    for a, b in boundaries:
        first, second = int(base_ids[a]), int(base_ids[b])
        graph[first].add(second)
        graph[second].add(first)
    assert all(len(neighbours) == 2 for neighbours in graph.values()), 'Broken waist/leg boundary loop'
    first_uv_vertex = {}
    for index, identity in enumerate(base_ids):
        first_uv_vertex.setdefault(int(identity), index)
    loops, visited = [], set()
    for start in graph:
        if start in visited:
            continue
        cycle, previous, current = [], None, start
        while current not in visited:
            visited.add(current)
            cycle.append(current)
            following = [value for value in graph[current] if value != previous]
            previous, current = current, following[0]
        assert current == start
        indices = [first_uv_vertex[identity] for identity in cycle]
        positions = base[indices]
        waist = positions[:, 2].min() > config['waistTopZ']-config['frontDip']-epsilon*2
        kind = 'waist' if waist else 'left_leg' if positions[:, 0].mean() < 0 else 'right_leg'
        loops.append({'kind': kind, 'baseVertexIndices': indices,
                      'baseSourcePoints': positions.tolist()})
    assert sorted(loop['kind'] for loop in loops) == ['left_leg', 'right_leg', 'waist'], loops

    # A robust physical scale for the existing source UV charts; wall UVs use
    # actual arc length and thickness at the same linen repeat density.
    ratios = []
    for face in surface_faces:
        for a, b in zip(face, np.roll(face, -1)):
            distance = np.linalg.norm(base[b]-base[a])
            uv_distance = np.linalg.norm(base_uv[b]-base_uv[a])
            if distance > epsilon and uv_distance > 1e-10:
                ratios.append(distance/uv_distance)
    uv_scale = (1./profile['tileExtentNative'] if wrap_uv
                else float(np.median(ratios)/profile['tileExtentNative']))
    uv = np.asarray(base_uv)*uv_scale
    clearance = np.full(len(base), float(config['clearance']))
    if config.get('waistClearance'):
        waist = config['waistClearance']
        assert waist['endZ'] > waist['startZ'] and waist['amount'] >= 0
        height = np.clip((base[:, 2]-waist['startZ'])/(waist['endZ']-waist['startZ']), 0., 1.)
        clearance += waist['amount']*height*height*(3-2*height)
    fitted = base+direction*clearance[:, None]
    rear_bridge = config.get('rearBridge')
    rear_displacement = np.zeros(len(base))
    if rear_bridge:
        assert 0 <= rear_bridge['strength'] <= 1 and rear_bridge['loft'] >= 0
        for key in ('lowerFadeZ', 'upperFadeZ', 'lateralFadeX', 'rearGateCosine'):
            assert rear_bridge[key][1] > rear_bridge[key][0]
        support = SkinSurface(body, dict(profile, skinParts=[source_name]))

        def rear_section_y(x, z):
            # A vertical line through the actual convex skin section gives
            # a taut rear cloth envelope without changing source X or Z.
            hull = support.section(z)
            edge = np.roll(hull, -1, axis=0)-hull
            valid = abs(edge[:, 0]) > 1e-12
            fraction = (x-hull[:, 0])/np.where(valid, edge[:, 0], 1.)
            valid &= (fraction >= -1e-9) & (fraction <= 1+1e-9)
            assert np.any(valid), ('Rear envelope misses skin section', x, z)
            return float((hull[:, 1]+fraction*edge[:, 1])[valid].min())

        def fade(pair, value):
            t = np.clip((value-pair[0])/(pair[1]-pair[0]), 0., 1.)
            return t*t*(3-2*t)

        for index, (x, y, z) in enumerate(base):
            radius = np.hypot(x, y-axis_y)
            rear = (axis_y-y)/max(radius, epsilon)
            gate = (fade(rear_bridge['rearGateCosine'], rear)
                    *fade(rear_bridge['lowerFadeZ'], z)
                    *(1-fade(rear_bridge['upperFadeZ'], z))
                    *(1-fade(rear_bridge['lateralFadeX'], abs(x))))
            if gate <= 0:
                continue
            step = profile['sectionStep']
            low = np.floor(z/step)*step
            blend = (z-low)/step
            target = ((1-blend)*rear_section_y(x, low)
                      +blend*rear_section_y(x, low+step))
            rear_displacement[index] = gate*(rear_bridge['strength']*max(y-target, 0.)+rear_bridge['loft'])
        fitted[:, 1] -= rear_displacement
    if config.get('wrapRelief'):
        fitted += pelvic_wrap_relief(base, profile)
    edge_roll = config.get('openingEdgeRoll')
    edge_amount = np.zeros(len(base))
    if edge_roll:
        assert edge_roll['heightNative'] >= 0 and edge_roll['widthNative'] > 0
        distance_squared = np.full(len(base), np.inf)
        for loop in loops:
            if loop['kind'] == 'waist':
                continue
            rim = np.asarray(loop['baseSourcePoints'])
            for a, b in zip(rim, np.roll(rim, -1, axis=0)):
                edge = b-a
                t = np.clip(((base-a)*edge).sum(1)/float(edge@edge), 0., 1.)
                nearest = a+t[:, None]*edge
                distance_squared = np.minimum(distance_squared, ((base-nearest)**2).sum(1))
        low, high = edge_roll['lateralFadeX']
        assert high > low
        t = np.clip((abs(base[:, 0])-low)/(high-low), 0., 1.)
        edge_amount = (edge_roll['heightNative']
                       *np.exp(-distance_squared/edge_roll['widthNative']**2)
                       *(1-t*t*(3-2*t)))
        if edge_roll.get('rearCosineFade'):
            low, high = edge_roll['rearCosineFade']
            assert high > low
            radius = np.maximum(np.linalg.norm(base[:, :2]-[0., axis_y], axis=1), epsilon)
            rear = (axis_y-base[:, 1])/radius
            t = np.clip((rear-low)/(high-low), 0., 1.)
            edge_amount *= t*t*(3-2*t)
        # A small turn in the same paired sheet, never a displaced inner lip.
        fitted += direction*edge_amount[:, None]
    inner = fitted
    outer = inner+direction*config['thickness']
    count = len(base)
    vertices = np.concatenate((outer, inner)).tolist()
    texture_coordinates = np.concatenate((uv, uv)).tolist()
    source_indices = list(range(count))*2
    faces = surface_faces.tolist()+((surface_faces[:, ::-1]+count).tolist())
    for a, b in ([] if thin else boundaries):
        first = len(vertices)
        vertices.extend([outer[a].tolist(), outer[b].tolist(), inner[b].tolist(), inner[a].tolist()])
        source_indices.extend((a, b, b, a))
        length = np.linalg.norm(outer[b]-outer[a])/profile['tileExtentNative']
        depth = config['thickness']/profile['tileExtentNative']
        texture_coordinates.extend(((0., 0.), (length, 0.), (length, depth), (0., depth)))
        faces.extend(((first, first+2, first+1), (first, first+3, first+2)))

    normals = vertex_normals(vertices, faces, profile['normalEpsilon'])
    # Smooth only the skin-derived outer/inner surfaces across UV seams; keep
    # duplicated opening-wall normals separate for a clean, thin turned edge.
    used, inverse = np.unique(base_ids, return_inverse=True)
    representatives = np.asarray([first_uv_vertex[int(identity)] for identity in used])
    for start, p, f in ((0, outer, surface_faces), (count, inner, surface_faces[:, ::-1])):
        welded = vertex_normals(p[representatives], inverse[f], profile['normalEpsilon'])
        normals[start:start+count] = welded[inverse]
    if thin:
        # The two native-cull lanes describe one zero-thickness cloth surface.
        # Identical positions/UV/weights stay coincident under every LBS pose;
        # there is no displaced inner ceiling that can invert or cast a fold.
        assert np.array_equal(outer, inner)
        normals[count:count*2] = -normals[:count]

    dense = [{} for _ in points]
    for bone, entries in source['weights'].items():
        for index, weight in entries:
            dense[index][bone] = weight
    base_weights, references = [], []
    for identity in base_ids:
        reference = geometry_references[int(identity)]
        face = source_faces[reference['face']]
        values = {}
        for index, fraction in zip(face, reference['barycentric']):
            for bone, weight in dense[index].items():
                values[bone] = values.get(bone, 0.)+fraction*weight
        total = sum(values.values())
        base_weights.append({bone: float(weight/total) for bone, weight in values.items() if weight > 1e-12})
        references.append(reference)
    weights, transfers = {}, []
    for index, source_index in enumerate(source_indices):
        for bone, weight in base_weights[source_index].items():
            weights.setdefault(bone, []).append([index, weight])
        reference = references[source_index]
        transfers.append(dict(reference,
            distance=float(np.linalg.norm(np.asarray(vertices[index])-reference['sourcePoint']))))
    result = {'name': 'Pelvic linen full coverage', 'garmentGroup': 'hips',
        'constructionRole': 'pelvic_linen_shell', 'material': 'linen',
        'vertices': vertices, 'normals': normals.tolist(), 'uv': texture_coordinates,
        'faces': [list(face) for face in faces], 'weights': weights, 'skinTransfer': transfers,
        'outerFaceCount': len(surface_faces), 'thicknessGeometry': not thin,
        'surfaceMode': mode, 'pairedBackfaces': thin,
        'renderState': {'oneSided': True, 'faceDrawMode': 1},
        'sourceSkinMesh': source_name, 'sourceSurfaceVertexCount': count,
        'sourceSurfaceFaceCount': len(surface_faces), 'sourceSurfaceLineage': references,
        'sourceSurfaceFaceIndices': surface_source_faces,
        'sourceSurfaceClearance': clearance.tolist(),
        'clearanceRangeNative': [float(clearance.min()), float(clearance.max())],
        'outerVertexStart': 0, 'innerVertexStart': count, 'wallVertexStart': count*2,
        'backVertexStart': count if thin else None,
        'wallVertexCount': 0 if thin else len(boundaries)*4,
        'openingLoops': loops, 'midSurfacePoints': ((outer+inner)*.5).tolist(),
        'midSurfaceIndices': source_indices, 'uvTileExtentNative': profile['tileExtentNative'],
        'sourceUvMetricScale': uv_scale, 'sourceSkinUnchanged': True,
        'sourceTopologyCleanup': {'removedOppositeDuplicateFlapFaces': sorted(removed_flaps),
            'scope': 'Own cloth only; frozen source skin is unchanged'},
        'waistDefinition': {'topZ': config['waistTopZ'], 'frontDip': config['frontDip'],
                            'upperCapRemoved': True},
        'garmentAuthorship': ('Requiem linen panel derived from credited Robert/Moranar pelvic skin topology; own waist clipping, exact paired backfaces and UV scaling.'
            if thin else 'Requiem linen shell derived from credited Robert/Moranar pelvic skin topology; own waist clipping, thickness, boundary walls and UV scaling.')}
    if config.get('binding'):
        stabilize_hip_binding(result, config['binding'], axis_y)
    if rear_bridge:
        result['rearBridge'] = {'parameters': dict(rear_bridge),
            'maximumRearwardDisplacement': float(rear_displacement.max()),
            'affectedSurfaceVertices': int((rear_displacement > 0).sum()),
            'rearwardDisplacement': rear_displacement.tolist(),
            'sourceSkinUnchanged': True}
    if wrap_uv:
        result.pop('sourceUvMetricScale')
        result['uvMapping'] = {'mode': 'continuous_cylindrical_wrap', 'seam': 'left',
            'radiusNative': wrap_uv['radiusNative'], 'physicalScale': uv_scale,
            'sourceSkinUvUnchanged': True}
        if wrap_uv.get('windingDirection'):
            result['uvMapping']['windingDirection'] = dict(wrap_uv['windingDirection'])
    if edge_roll:
        result['openingEdgeRoll'] = {'parameters': dict(edge_roll),
            'maximumNativeRelief': float(edge_amount.max()),
            'extremeLateralFitPreserved': True}
    if refine:
        result['surfaceRefinement'] = {'parameters': dict(refine), 'levels': refinement_levels,
            'sourceParentFacesRetained': True, 'midpointsSharedAcrossGeometricEdges': True}
    return result


def make_inner_liner(body, surface, profile):
    """A separate broad loin strip under the short outer wrap, without shorts."""
    import copy
    shape = profile['innerLiner']
    fit_profile = copy.deepcopy(profile)
    fit_profile['skinParts'] = shape['skinParts']
    support = SkinSurface(body, fit_profile)
    inner, uv = [], []
    rows, columns = shape['lengthSegments']+1, shape['widthSegments']+1
    for v, angle in zip(np.linspace(0, 1, rows), np.linspace(np.pi, 0, rows)):
        front = max(np.cos(angle), 0.)
        back = max(-np.cos(angle), 0.)
        # Interpolate top endpoints in the actual front/back direction.
        top = shape['backTopZ']*(1-v)+shape['frontTopZ']*v
        z = top-(top-shape['bottomZ'])*np.sin(angle)
        y = profile['sectionAxisY']+(shape['frontY']-profile['sectionAxisY'])*front
        y += (shape['backY']-profile['sectionAxisY'])*back
        width = shape['crotchWidth']+(shape['frontWidth']-shape['crotchWidth'])*front**2
        width += (shape['backWidth']-shape['crotchWidth'])*back**2
        for u in np.linspace(0, 1, columns):
            point = np.asarray(((u-.5)*width, y, z))
            _, reference = support.transfer(point)
            source = next(row for row in support.rows if row['name'] == reference['bodyMesh'])
            tri = np.asarray(source['vertices'])[source['faces'][reference['face']]]
            normal = np.cross(tri[1]-tri[0], tri[2]-tri[0])
            normal /= np.linalg.norm(normal)
            distance = np.dot(point-reference['sourcePoint'], normal)
            point += max(0., shape['clearance']-distance)*normal
            inner.append(point)
            uv.append((u, v))
    grid = np.asarray(inner).reshape(rows, columns, 3)
    normal = np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1))
    normal /= np.maximum(np.linalg.norm(normal, axis=2)[:, :, None], profile['normalEpsilon'])
    outer = grid+shape['thickness']*normal
    result = shell('Hips linen inner loin panel', 'hips', outer.reshape(-1, 3), grid.reshape(-1, 3),
                   np.asarray(uv), columns, rows, support, profile, closed=False)
    result['constructionRole'] = 'inner_liner'
    result['coveragePurpose'] = shape['reason']
    if shape.get('anchorBone'):
        bone=shape['anchorBone'];assert bone in body['bones']
        result['sourceTransferredWeights']=result['weights']
        result['weights']={bone:[[i,1.] for i in range(len(result['vertices']))]}
        result['bindingAdjustment']={'targetBone':bone,'reason':'The hidden loin strip stays pelvis-held while the outer wrap follows the thighs.'}
    return result


def stabilize_chest_binding(mesh, body, config, axis_y=None):
    """Own strapless-cloth anchor; leave the transferred skin weights auditable."""
    def follows_root(bone):
        while bone:
            if bone in config['redirectRoots']:
                return True
            bone = body['bones'][bone]['parent']
        return False
    target = config['targetBone']
    assert target in body['bones']
    original = mesh['weights']
    masses = np.zeros(len(mesh['vertices']))
    retained = np.zeros_like(masses)
    retention = np.zeros_like(masses)
    if 'sideArmRetentionSine' in config:
        assert axis_y is not None
        points = np.asarray(mesh['midSurfacePoints'])[mesh['midSurfaceIndices']]
        sine = abs(points[:, 0])/np.maximum(np.linalg.norm(points[:, :2]-[0., axis_y], axis=1), 1e-12)
        low, high = config['sideArmRetentionSine']
        t = np.clip((sine-low)/(high-low), 0, 1)
        retention = t*t*(3-2*t)
    for field, sign in (('anteriorArmRetention', 1.), ('posteriorArmRetention', -1.)):
        if not config.get(field):
            continue
        assert axis_y is not None
        points=np.asarray(mesh['midSurfacePoints'])[mesh['midSurfaceIndices']]
        radius=np.maximum(np.linalg.norm(points[:,:2]-[0.,axis_y],axis=1),1e-12)
        cosine=sign*(points[:,1]-axis_y)/radius
        anterior=config[field];low,high=anterior['cosineFade']
        t=np.clip((cosine-low)/(high-low),0,1);front=t*t*(3-2*t)*anterior['strength']
        retention=retention+(1-retention)*front
    weights = {}
    for bone, entries in original.items():
        if follows_root(bone):
            values = np.asarray(entries)
            ids, value = values[:, 0].astype(int), values[:, 1]
            np.add.at(masses, ids, value*(1-retention[ids]))
            if np.any(retention[ids] > 0):
                keep = value*retention[ids]
                weights[bone] = [[int(index), float(weight)] for index, weight in zip(ids, keep) if weight > 1e-12]
                np.add.at(retained, ids, keep)
        else:
            weights[bone] = entries
    existing = np.zeros(len(masses))
    for index, weight in weights.get(target, []):
        existing[index] = weight
    weights[target] = [[index, float(weight)] for index, weight in enumerate(existing+masses) if weight > 1e-12]
    mesh['sourceTransferredWeights'] = original
    mesh['weights'] = weights
    mesh['bindingAdjustment'] = dict(config, maximumRedirectedMass=float(masses.max()),
                                     maximumRetainedArmMass=float(retained.max()))
    return mesh


def stabilize_hip_binding(mesh, config, axis_y):
    """Own continuous front drape; source posterior and waist ratios stay intact."""
    def smoothstep(low, high, values):
        t = np.clip((values-low)/(high-low), 0, 1)
        return t*t*(3-2*t)
    points = np.asarray(mesh['midSurfacePoints'])[mesh['midSurfaceIndices']]
    radius = np.linalg.norm(points[:, :2]-[0., axis_y], axis=1)
    cosine = (points[:, 1]-axis_y)/np.maximum(radius, 1e-12)
    gate = smoothstep(*config['frontGateCosine'], cosine)
    if 'sourceThighScale' in config:
        assert 0 <= config['sourceThighScale'] <= 1
        gate *= 1-smoothstep(*config['lateralFadeX'], abs(points[:, 0]))
        gate *= 1-smoothstep(*config['upperFadeZ'], points[:, 2])
        factor = 1-gate*(1-config['sourceThighScale'])
        original = mesh['weights']
        target = config['targetBone']
        thighs = {config['leftThighBone'], config['rightThighBone']}
        assert target in original and target not in thighs
        mass = np.zeros(len(points))
        output = {}
        for bone, entries in original.items():
            if bone not in thighs:
                output[bone] = [list(pair) for pair in entries]
                continue
            values = np.asarray(entries)
            indices, weight = values[:, 0].astype(int), values[:, 1]
            np.add.at(mass, indices, weight*(1-factor[indices]))
            output[bone] = [[int(index), float(value*factor[index])]
                            for index, value in zip(indices, weight)
                            if value*factor[index] > 1e-12]
        existing = np.zeros(len(points))
        for index, weight in original[target]:
            existing[index] = weight
        output[target] = [[index, float(weight)] for index, weight in enumerate(existing+mass)
                          if weight > 1e-12]
        mesh['sourceTransferredWeights'] = original
        mesh['weights'] = output
        mesh['bindingAdjustment'] = dict(config,
            maximumRedirectedMass=float(mass.max()),
            affectedVertexCount=int(np.count_nonzero(mass > 1e-12)))
        return mesh
    height = config.get('lateralHeightLift', {'rangeX': [0., 1.], 'amount': 0.})
    lift = height['amount']*smoothstep(*height['rangeX'], abs(points[:, 0]))
    low, high = config['frontThighFadeZ']
    desired = 1-smoothstep(low+lift, high+lift, points[:, 2])
    right_share = smoothstep(*config['bilateralBlendX'], points[:, 0])
    left, right = config['leftThighBone'], config['rightThighBone']
    original = mesh['weights']
    values = [{} for _ in points]
    for bone, entries in original.items():
        for index, weight in entries:
            values[index][bone] = weight
    output, maximum_delta = {}, 0.
    for index, current in enumerate(values):
        old_left, old_right = current.get(left, 0.), current.get(right, 0.)
        old = old_left+old_right
        fraction = (1-gate[index])*old+gate[index]*desired[index]
        share = old_right/old if old > 1e-12 else right_share[index]
        share = (1-gate[index])*share+gate[index]*right_share[index]
        changed = {left: fraction*(1-share), right: fraction*share}
        other = sum(weight for bone, weight in current.items() if bone not in (left, right))
        for bone, weight in current.items():
            if bone not in (left, right):
                changed[bone] = weight*(1-fraction)/other if other > 1e-12 else 0.
        if not gate[index]:
            changed = current
        for bone, weight in changed.items():
            if weight > 1e-12:
                output.setdefault(bone, []).append([index, float(weight)])
        maximum_delta = max(maximum_delta, abs(fraction-old))
    mesh['sourceTransferredWeights'] = original
    mesh['weights'] = output
    mesh['bindingAdjustment'] = dict(config, maximumThighFractionChange=float(maximum_delta))
    return mesh





def transfer_core_cloth_binding(mesh, core, shape, axis_y, config):
    """One continuous full-bone field, rather than independent layer branches."""
    mids = np.asarray(mesh['midSurfacePoints'])
    rows, columns = core['midSurfaceGridShape']
    count = len(core['midSurfacePoints'])
    bones = tuple(core['weights'])
    weights = np.zeros((count, len(bones)))
    for column, bone in enumerate(bones):
        for index, weight in core['weights'][bone]:
            if index < count:
                weights[index, column] = weight
    references, transferred = [], []
    for point in mids:
        theta = np.arctan2(point[0], point[1]-axis_y)
        u = (theta+np.pi)/(2*np.pi)*(columns-1)
        low, high = band_heights(shape, theta)
        v = (point[2]-low)/(high-low)*(rows-1)
        i, j = min(columns-2, max(0, int(np.floor(u)))), min(rows-2, max(0, int(np.floor(v))))
        a, b = np.clip(u-i, 0, 1), np.clip(v-j, 0, 1)
        first = j*columns+i
        if a <= b:
            nodes = [first, first+columns, first+columns+1]
            bary = np.asarray((1-b, b-a, a))
        else:
            nodes = [first, first+columns+1, first+1]
            bary = np.asarray((1-a, b, a-b))
        value = bary@weights[nodes]
        transferred.append(value/value.sum())
        references.append({'coreVertices': nodes, 'barycentric': bary.tolist(),
                           'theta': float(theta), 'verticalFraction': float(v/(rows-1))})
    if 'sourceTransferredWeights' not in mesh:
        mesh['sourceTransferredWeights'] = mesh['weights']
    mesh['weights'] = {bone: [[index, float(transferred[source][column])]
                             for index, source in enumerate(mesh['midSurfaceIndices'])
                             if transferred[source][column] > 1e-12]
                       for column, bone in enumerate(bones)}
    mesh['sharedCoreAttachment'] = references
    mesh['bindingAdjustment'] = dict(config,
        status='IMPLEMENTED shared core field; actual posed layer order requires separate review')
    return mesh



def make_pelvic_overlap(base, surface, overlay, profile):
    """Clip a real solid strip from the approved base's material surface.

    Both thickness lanes and edge walls inherit the same barycentric base
    binding. The closed opaque base remains unchanged underneath all strips.
    """
    from collections import Counter
    points=np.asarray(base['vertices'])
    source_faces=np.asarray(base['faces'][:base['outerFaceCount']])
    source_uv=np.asarray(base['uv'])
    source_weights=[{} for _ in points]
    for bone,entries in base['weights'].items():
        for index,value in entries:source_weights[index][bone]=value
    theta=np.arctan2(points[:,0],points[:,1]-profile['sectionAxisY'])
    front=(1+np.cos(theta))*.5
    slope=overlay['rearSlant']+(overlay['frontSlant']-overlay['rearSlant'])*front
    level=points[:,2]-overlay['centerZ']-slope*np.sin(theta)
    if overlay.get('pathWave'):
        wave=overlay['pathWave']
        level-=wave['amplitudeNative']*np.sin(wave['turns']*theta+wave['phase'])
    half=overlay['widthNative']*.5
    mids=[];coordinates=[];references=[];faces=[];index_by_key={}
    for face_index,face in enumerate(source_faces):
        polygon=[(np.eye(3)[i],float(level[index])) for i,index in enumerate(face)]
        constraints=[(level,-half,1),(level,half,-1)]
        if 'minimumZ' in overlay:constraints.append((points[:,2],overlay['minimumZ'],1))
        for field,limit,sign in constraints:
            output=[]
            for a,b in zip(polygon,polygon[1:]+polygon[:1]):
                a_value=float(a[0]@field[face]);b_value=float(b[0]@field[face])
                a_in=sign*(a_value-limit)>=0;b_in=sign*(b_value-limit)>=0
                if a_in:output.append(a)
                if a_in!=b_in:
                    t=(limit-a_value)/(b_value-a_value)
                    intersection=a[0]*(1-t)+b[0]*t
                    snap=profile.get('stripClipSnapNative',0.)
                    if snap:
                        point=intersection@points[face]
                        if np.linalg.norm(point-a[0]@points[face])<snap:intersection=a[0]
                        elif np.linalg.norm(point-b[0]@points[face])<snap:intersection=b[0]
                    output.append((intersection,limit))
            polygon=output
            if len(polygon)<3:break
        if len(polygon)<3:continue
        indices=[]
        for bary,_ in polygon:
            point=bary@points[face];uv=bary@source_uv[face]
            key=tuple(np.round(np.r_[point,uv],9))
            if key not in index_by_key:
                index_by_key[key]=len(mids);mids.append(point);coordinates.append(uv.tolist())
                references.append({'baseFace':face_index,'barycentric':bary.tolist()})
            indices.append(index_by_key[key])
        for i in range(1,len(indices)-1):
            tri=(indices[0],indices[i],indices[i+1])
            xyz=np.asarray([mids[j] for j in tri])
            if np.linalg.norm(np.cross(xyz[1]-xyz[0],xyz[2]-xyz[0]))>profile['normalEpsilon']:
                faces.append(tri)
    if profile.get('stripClipSnapNative'):
        # Endpoint snapping can remove a microscopic cut sliver. Drop unused
        # vertices so every delivered normal and weight belongs to a face.
        used=np.unique(np.asarray(faces,dtype=int));remap=np.full(len(mids),-1,dtype=int)
        remap[used]=np.arange(len(used))
        mids=[mids[i] for i in used];coordinates=[coordinates[i] for i in used]
        references=[references[i] for i in used]
        faces=remap[np.asarray(faces,dtype=int)].tolist()
    mids=np.asarray(mids);count=len(mids)
    radial=mids.copy();radial[:,1]-=profile['sectionAxisY'];radial[:,2]=0
    radial/=np.linalg.norm(radial,axis=1)[:,None]
    outer_faces=list(faces)
    # UV seam duplicates are one geometric edge, not an extra cloth slit.
    _,weld=np.unique(np.round(mids,7),axis=0,return_inverse=True)
    counts=Counter(tuple(sorted((int(weld[a]),int(weld[b]))))
                   for face in outer_faces for a,b in zip(face,np.roll(face,-1)))
    boundary=[(a,b) for face in outer_faces for a,b in zip(face,np.roll(face,-1))
              if counts[tuple(sorted((int(weld[a]),int(weld[b]))))]==1]
    clearance=np.full(count,overlay['clearanceNative'])
    thickness=np.full(count,overlay['thicknessNative'])
    if overlay.get('softEdge'):
        edge=overlay['softEdge'];segments=np.asarray(boundary,dtype=int)
        starts=mids[segments[:,0]];deltas=mids[segments[:,1]]-starts
        squared=(deltas*deltas).sum(1)
        distance=[]
        for point in mids:
            t=np.clip(((point-starts)*deltas).sum(1)/np.maximum(squared,1e-20),0,1)
            distance.append(float(np.linalg.norm(point-(starts+t[:,None]*deltas),axis=1).min()))
        blend=np.clip(np.asarray(distance)/edge['widthNative'],0,1)
        blend=blend*blend*(3-2*blend)
        # A turned, thin contact edge rises gradually to the cloth's crown.
        # Keep both lanes and every rim wall; never fade material opacity.
        clearance=edge['contactClearanceNative']+(clearance-edge['contactClearanceNative'])*blend
        thickness=edge['rimThicknessNative']+(thickness-edge['rimThicknessNative'])*blend
    inner=mids+clearance[:,None]*radial
    outer=inner+thickness[:,None]*radial
    vertices=np.concatenate((outer,inner)).tolist();uv=coordinates+coordinates
    faces=outer_faces+[tuple(count+i for i in tri[::-1]) for tri in outer_faces]
    indices=list(range(count))*2
    for face in outer_faces:
        for a,b in zip(face,np.roll(face,-1)):
            if counts[tuple(sorted((int(weld[a]),int(weld[b]))))]!=1:continue
            first=len(vertices);wall=(a,b,count+b,count+a)
            vertices.extend(vertices[i].copy() for i in wall);indices.extend(i%count for i in wall)
            length=float(np.linalg.norm(mids[b]-mids[a])/profile['tileExtentNative'])
            edge_a=edge_b=overlay['thicknessNative']/profile['tileExtentNative']
            if overlay.get('softEdge'):
                edge_a=float(np.linalg.norm(outer[a]-inner[a])/profile['tileExtentNative'])
                edge_b=float(np.linalg.norm(outer[b]-inner[b])/profile['tileExtentNative'])
            uv.extend(((0,0),(length,0),(length,edge_b),(0,edge_a)))
            # Outward rim orientation reverses the outer surface boundary.
            faces.extend(((first,first+2,first+1),(first,first+3,first+2)))
    raw=[];bound=[];transfers=[]
    for point,ref in zip((outer+inner)*.5,references):
        weights,transfer=surface.transfer(point);raw.append(weights);transfers.append(transfer)
        weights={}
        for vertex,coefficient in zip(source_faces[ref['baseFace']],ref['barycentric']):
            for bone,value in source_weights[vertex].items():
                weights[bone]=weights.get(bone,0.)+coefficient*value
        bound.append({bone:float(value) for bone,value in weights.items() if value>1e-12})
    final_weights={};raw_weights={}
    for i,source in enumerate(indices):
        for target,values in ((final_weights,bound),(raw_weights,raw)):
            for bone,value in values[source].items():target.setdefault(bone,[]).append([i,value])
    return {'name':overlay['name'],'garmentGroup':'hips','material':'linen',
        'constructionRole':'pelvic_overlap_strip','vertices':vertices,
        'normals':vertex_normals(vertices,faces,profile['normalEpsilon']).tolist(),
        'uv':uv,'faces':[[int(i) for i in face] for face in faces],'weights':final_weights,
        'sourceTransferredWeights':raw_weights,'skinTransfer':[transfers[i] for i in indices],
        'outerFaceCount':len(outer_faces),'thicknessGeometry':True,
        'midSurfacePoints':((outer+inner)*.5).tolist(),'midSurfaceIndices':[int(i) for i in indices],
        'baseSurfacePoints':mids.tolist(),'baseSurfaceTransfer':references,
        'baseSurfaceMesh':base['name'],'bindingAdjustment':{'method':'Barycentric interpolation of unchanged pelvic base full bone field'},
        'overlay':overlay,'renderState':{'oneSided':True,'faceDrawMode':1}}



def lap_section_value(fit, field, angle, z):
    """Sample the fitted pattern from the front meridian around one hip."""
    section = [np.interp(z, fit['heights'], values) for values in fit[field]]
    meridian = np.degrees(np.arccos(np.clip(np.cos(angle), -1, 1)))
    return np.interp(meridian, fit['angles'], section)


def make_short_outer_panel(body, base, surface, config, panel, profile):
    """A short open-sided wrap panel above the unchanged closed underwear.

    Both cuts use the same closed shell and linen UVs. The split pattern
    has independent hip panels. Historical front/back cuts anchor to the base.
    """
    theta=np.linspace(panel['thetaStart'],panel['thetaEnd'],config['thetaSegments']+1)
    vs=np.linspace(0,1,config['verticalSegments']+1)
    outer=[];inner=[];uv=[]
    lap = config.get('splitLap')
    for v in vs:
        for i,pattern_angle in enumerate(theta):
            angle = pattern_angle
            if lap:
                # The two open selvedges cross on the bias. Give the upper
                # edge a wider overlap and let the hem open during a stride.
                across = i / config['thetaSegments']
                angle += lap['waistTwist'] * v + lap['waistLap'] * v * (2 * across - 1)
            underlap = config.get('frontUnderlap')
            corner = 0.
            if underlap and abs(pattern_angle)<underlap['angularWidth'] and v<underlap['heightFraction']:
                # Extend only the free anterior corners. Their sewn upper
                # attachment and both hips retain the previously fitted cut.
                fade = 1-abs(pattern_angle)/underlap['angularWidth']
                vfade = 1-v/underlap['heightFraction']
                corner = fade*fade*(3-2*fade)*vfade*vfade*(3-2*vfade)
                edge = 0 if panel['thetaEnd'] < 0. else 1
                angle += np.radians(underlap['extensionDegrees'][edge])*corner
            side=np.sin(angle)**2
            low=panel['hemCenterZ']+config['hemSideRise']*side
            if lap:
                low += lap['cornerRise'] * abs(2 * across - 1) ** 6
            if corner:
                low -= underlap['cornerDrop'][edge]*corner
            high=config['topZ']+panel['topSlant']*np.sin(angle)
            z=low+(high-low)*v
            direction=np.asarray((np.sin(angle),np.cos(angle),0.))
            clearance=config['hemClearance']+(config['topClearance']-config['hemClearance'])*v
            if corner:
                clearance += underlap['clearance'][edge]*corner
            if lap:
                clearance += lap_section_value(lap['fit'], 'ease', angle, z)
                # Let the outer selvage clear the adjacent fold at both
                # overlaps. Fade the allowance before reaching the flank.
                allowance = panel['lapAllowance']
                cosine = np.cos(angle)
                low_z, high_z = lap['frontLapSpan']
                phase = np.clip((z - low_z) / (high_z - low_z), 0., 1.)
                front_room = allowance['front'] * np.sin(np.pi * phase) ** 2
                clearance += (front_room if cosine > 0 else allowance['back']) * abs(cosine) ** allowance['falloff']
            fold=config['foldAmplitude']*np.sin(config['foldTurns']*angle+config['foldSlant']*v)*np.sin(np.pi*v)**2
            if lap:
                # A turned hem and a shallow bias fold give this short panel
                # readable edges even where its colour matches the underwrap.
                for crease in lap.get('creases', []):
                    centre = crease['height'] + crease['slant'] * np.sin(angle)
                    fold += crease['relief'] * np.exp(-((v - centre) / crease['width']) ** 2)
            point=np.asarray((0.,profile['sectionAxisY'],z))+(surface.radius(angle,z)+clearance+fold+panel['layerOffset'])*direction
            inner.append(point);outer.append(point+config['thicknessNative']*direction)
            uv.append((i/config['thetaSegments'],v))
    mesh=shell(panel['name'],'outer_hips',np.asarray(outer),np.asarray(inner),np.asarray(uv),
        len(theta),len(vs),surface,profile,closed=False)
    # Preserve the raw surface transfer alongside the final cloth binding.
    mesh['sourceTransferredWeights']=mesh['weights']
    if lap:
        # The hem belongs to one hip. Its front and back need different
        # amounts of thigh rotation as the leg folds onto the abdomen.
        # Keep the selvedges independent even where they overlap in bind pose.
        points = np.asarray(mesh['midSurfacePoints'])
        hip_side = np.sign(body['bones'][panel['thighBone']]['world'][0][3])
        # A corner can cross the midline in the overlap. Keep its centre
        # binding there instead of picking up the far hip's rising weight.
        angles = np.arctan2(np.maximum(0, points[:, 0] * hip_side),
                            points[:, 1] - profile['sectionAxisY'])
        fit = lap['fit']
        thigh = np.array([lap_section_value(fit, 'thigh', angle, z)
                          for angle, z in zip(angles, points[:, 2])])
        spine = np.interp(points[:, 2], fit['heights'], fit['spine'])
        fields = {panel['thighBone']: thigh, 'Bip01 Spine1': spine,
                  'Bip01 Pelvis': 1 - thigh - spine}
        mesh['weights'] = {
            bone: [[i, float(values[source])] for i, source in enumerate(mesh['midSurfaceIndices'])
                   if values[source] > 0]
            for bone, values in fields.items()
        }
        mesh['constructionRole'] = 'short_outer_wrap_panel'
        mesh['panel'] = panel
        mesh['bindingAdjustment'] = {'method': 'Independent hip lap with height and section dependent thigh follow'}
        return mesh
    count=base['sourceSurfaceVertexCount'];faces=base['faces'][:base['outerFaceCount']]
    source=dict(base,vertices=base['vertices'][:count],normals=base['normals'][:count],uv=base['uv'][:count],faces=faces,
        weights={bone:[[i,w] for i,w in entries if i<count] for bone,entries in base['weights'].items()})
    field=SkinSurface({'meshes':[source],'bones':body['bones']},dict(profile,skinParts=[base['name']]))
    values=[];references=[]
    for point in mesh['midSurfacePoints']:
        weights,ref=field.transfer(np.asarray(point));values.append(weights);references.append(ref)
    binding=config.get('motionBinding')
    if binding:
        left_x=body['bones'][binding['leftThighBone']]['world'][0][3]
        right_x=body['bones'][binding['rightThighBone']]['world'][0][3]
        sign=1. if left_x>right_x else -1.
        for i,point in enumerate(mesh['midSurfacePoints']):
            v=(i//len(theta))/config['verticalSegments']
            follow=binding['maximumThighFollow']*(1-v)**binding['falloffPower']
            left=.5*(1+np.tanh(sign*point[0]/binding['lateralBlendWidth']))
            result={bone:value*(1-follow) for bone,value in values[i].items()}
            for bone,fraction in ((binding['leftThighBone'],left),(binding['rightThighBone'],1-left)):
                result[bone]=result.get(bone,0.)+follow*fraction
            values[i]={bone:float(value) for bone,value in result.items() if value>1e-12}
    weights={}
    for index,source_index in enumerate(mesh['midSurfaceIndices']):
        for bone,value in values[source_index].items():weights.setdefault(bone,[]).append([index,value])
    mesh['weights']=weights;mesh['constructionRole']='short_outer_wrap_panel'
    mesh['baseSurfaceMesh']=base['name'];mesh['baseSurfaceTransfer']=references
    mesh['panel']=panel;mesh['bindingAdjustment']={'method':'Opaque-base anchors with optional continuous thigh-follow toward hem; full field shared by outer/inner/rim','motionBinding':binding}
    return mesh


def build(body_path, profile_path):
    body_bytes, profile_bytes = body_path.read_bytes(), profile_path.read_bytes()
    profile, body = json.loads(profile_bytes), json.loads(body_bytes)
    body_sha = hashlib.sha256(body_bytes).hexdigest()
    assert body_sha == profile['sourceBodySha256'], 'Wraps require the reviewed frozen Body3'
    upper_baseline=None
    if profile.get('upperBaselineGarments'):
        source=profile['upperBaselineGarments'];raw=(ROOT/source['path']).read_bytes()
        assert hashlib.sha256(raw).hexdigest()==source['sha256']
        upper_baseline=json.loads(raw)
        assert upper_baseline['sourceBodySha256']==body_sha and upper_baseline['bones']==body['bones']
        upper_surface_profile=dict(profile,skinParts=profile['upperSkinParts'])
        surface=SkinSurface(body,upper_surface_profile)
        if profile['chest'].get('neutralTopFit'):
            profile['chest']=fit_neutral_chest_top(surface,body,profile)
        meshes=[make_band(surface,profile['chest'],'chest',profile)]
        meshes.extend(make_overlap(surface,profile['chest'],overlap,'chest',profile)
                      for overlap in profile['chest']['overlaps'])
        stabilize_chest_binding(meshes[0],body,profile['chestBinding'],profile['sectionAxisY'])
        for mesh in meshes[1:]:
            transfer_core_cloth_binding(mesh,meshes[0],profile['chest'],profile['sectionAxisY'],
                                        profile['chestBinding']['sharedOverlayBinding'])
        base=make_pelvic_linen_shell(body,profile)
        meshes.append(base)
        if profile.get('pelvicOverlaps'):
            lower_surface=SkinSurface(body,profile)
            meshes.extend(make_pelvic_overlap(base,lower_surface,overlay,profile)
                          for overlay in profile['pelvicOverlaps'])
        if profile.get('shortOuterWrap'):
            config=profile['shortOuterWrap']
            lower_surface=SkinSurface(body,dict(profile,skinParts=profile['upperSkinParts']))
            meshes.extend(make_short_outer_panel(body,base,lower_surface,config,panel,profile)
                          for panel in config['panels'])
    else:
        surface = SkinSurface(body, profile)
        if profile['chest'].get('neutralTopFit'):
            profile['chest']=fit_neutral_chest_top(surface,body,profile)
        meshes = []
        for group in ('chest', 'hips'):
            shape = profile[group]
            meshes.append(make_band(surface, shape, group, profile))
            meshes.extend(make_overlap(surface, shape, overlap, group, profile) for overlap in shape['overlaps'])
        meshes.extend(make_knot(surface, profile))
        if profile.get('innerLiner', {}).get('enabled', False):
            meshes.append(make_inner_liner(body, surface, profile))
        for mesh in meshes:
            if mesh['garmentGroup'] == 'chest':
                shared = profile['chestBinding'].get('sharedOverlayBinding')
                if shared and mesh['name'] != shared['sourceMesh']:
                    core = next(row for row in meshes if row['name'] == shared['sourceMesh'])
                    transfer_core_cloth_binding(mesh, core, profile['chest'], profile['sectionAxisY'], shared)
                else:
                    stabilize_chest_binding(mesh, body, profile['chestBinding'], profile['sectionAxisY'])
            elif mesh['name'] == profile['hipBinding']['sharedOverlayBinding']['sourceMesh']:
                stabilize_hip_binding(mesh, profile['hipBinding'], profile['sectionAxisY'])
            elif mesh['garmentGroup'] == 'hips' and mesh.get('constructionRole') != 'inner_liner':
                core = next(row for row in meshes if row['name'] == profile['hipBinding']['sharedOverlayBinding']['sourceMesh'])
                transfer_core_cloth_binding(mesh, core, profile['hips'], profile['sectionAxisY'],
                                            profile['hipBinding']['sharedOverlayBinding'])
    native_delivery = bool(profile.get('compactFit'))
    result={'id': profile['id'], 'status': ('IMPLEMENTED garments; native delivery through existing Visuals builder; game art acceptance UNTESTED'
            if native_delivery else 'IMPLEMENTED authoring cloth meshes; bounded checks in receipts; native export unimplemented'),
            'sourceBody': str(body_path.resolve()), 'sourceBodySha256': body_sha,
            'artProfile': str(profile_path.resolve()), 'artProfileSha256': hashlib.sha256(profile_bytes).hexdigest(),
            'coordinateConvention': body['coordinateConvention'], 'bones': body['bones'],
            'sourceBodyUnchanged': True, 'credits': body['credits'],
            'garmentAuthorship': 'Requiem-owned cloth topology/UVs fitted to the credited shared body; no source geometry was copied into the cloth meshes',
            ('sourceUnderwearReplacedInNative' if native_delivery else 'sourceUnderwearHiddenOnlyInNewViewer'): ['Tri Chest 1', 'Tri Groin 1'],
            'clothConstruction': 'Continuous opaque convex-envelope chest and hip wraps, thickness, overlap layers, left side knot and short cloth ends',
            'uvLayout': 'Physical arc-length linen repeats; one tile spans '+str(profile['tileExtentNative'])+' native units, including separate thickness-wall UVs',
            'skinTransferMethod': 'Exact closest actual source triangle at cloth mid-surface; nonnegative barycentric weight transfer shared by both thickness lanes, original bone palette',
            'bindingAdjustments': ({'chest':profile['chestBinding'],'hips':{'method':'Inherited source pelvic skin weights'}} if upper_baseline else
                                   {'chest': profile['chestBinding'], 'hips': profile['hipBinding']}),
            'nativeExport': ('tools/build_requiem_visuals.py; native art acceptance UNTESTED' if native_delivery
                             else 'UNIMPLEMENTED; no game installation'), 'meshes': meshes}
    if upper_baseline:
        result['nativeGarmentLayout']=profile['nativeGarmentLayout']
        if profile.get('nativeAdditionalShapes'):
            result['nativeAdditionalShapes']=profile['nativeAdditionalShapes']
        result['resolvedChestShape']=profile['chest']
        result['upperBaselineGarments']=profile['upperBaselineGarments']
        result['modifiedNativeSlots']=profile.get('modifiedNativeSlots',['Tri Chest 1','Tri Groin 1'])
        result['garmentAuthorship']='Requiem upper wrap; lower is a Robert/Moranar Groin0-derived full-coverage linen panel with auditable source weights, own cloth binding and rescaled UV layout.'
        result['clothConstruction']='One full-coverage pelvic linen garment with broad sides and waist/two leg openings; thin_paired mode uses coincident front/back faces without an offset inner sheet or walls. Upper retains closed thickness; no free skirt hem.'
        result['uvLayout']='Upper retains physical linen repeats; lower uses credited Groin0 UV layout rescaled to the same physical linen density.'
        result['skinTransferMethod']='Upper uses actual source-triangle barycentric transfer; lower preserves auditable Groin0 source weights, barycentrically interpolates new waist intersections, then applies the optional static cloth-only hip binding. Shared thickness lanes use identical weights.'
        result['bindingAdjustments']['hips']={'method':'Source Groin0 barycentric transfer with optional static cloth-only hip binding.',
                                             'configuration':profile['lowerLoincloth'].get('binding')}
        if profile['lowerLoincloth'].get('wrapUV'):
            result['uvLayout']='Upper retains its approved physical linen repeats; lower uses an own continuous around-body cloth chart with a left-flank seam. Source skin UVs are unchanged.'
            result['garmentAuthorship']='Requiem upper wrap; lower derives credited Robert/Moranar topology and source weights, with own rear envelope, raised winding folds and continuous cloth UVs.'
            result['clothConstruction']='Approved thick upper wrap plus one thin paired full-coverage lower winding: taut rear bridge, outward fold/waist relief, no offset inner sheet or free hem.'
        if profile.get('pelvicOverlaps'):
            result['clothConstruction']='Unchanged approved upper and opaque paired lower base, plus separate closed-thickness pelvic strips with real overlap rims; no free skirt hem.'
            result['garmentAuthorship']='Credited Robert/Moranar derived base; Requiem-owned upper and layered lower strip construction, UVs and shared base binding.'
    if profile.get('shortOuterWrap'):
        result['clothConstruction']='All V9 underwear retained, plus separate short closed-thickness front/rear outer wrap panels with side laps.'
    elif profile['chest'].get('neutralTopFit'):
        result['resolvedChestShape']=profile['chest']
    return result


def review_geometry(payload, body):
    """Inspect the emitted mesh data, independently of its fitting parameters."""
    from collections import Counter
    source_rows = {row['name']: row for row in body['meshes']}
    source_weights = {}
    for name, row in source_rows.items():
        values = [{} for _ in row['vertices']]
        for bone, entries in row['weights'].items():
            for index, weight in entries:
                values[index][bone] = weight
        source_weights[name] = values
    output = []
    for row in payload['meshes']:
        points, faces, uv = map(np.asarray, (row['vertices'], row['faces'], row['uv']))
        normals = np.asarray(row['normals'])
        tri = points[faces]
        cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
        areas = np.linalg.norm(cross, axis=1)
        texture = uv[faces]
        a, b = texture[:, 1]-texture[:, 0], texture[:, 2]-texture[:, 0]
        uv_area = abs(a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0])
        volume = np.einsum('ij,ij->i', tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum()/6
        thin = row.get('surfaceMode') == 'thin_paired'
        construction = {}
        if thin:
            count, face_count = row['sourceSurfaceVertexCount'], row['sourceSurfaceFaceCount']
            assert row['pairedBackfaces'] and not row['thicknessGeometry']
            assert len(points) == 2*count and len(faces) == 2*face_count
            assert row['backVertexStart'] == count and row['wallVertexCount'] == 0
            assert np.array_equal(points[:count], points[count:])
            assert np.array_equal(uv[:count], uv[count:])
            assert np.array_equal(normals[:count], -normals[count:])
            assert np.array_equal(faces[face_count:], faces[:face_count, ::-1]+count)
            for weights in (row['weights'], row.get('sourceTransferredWeights', row['weights'])):
                for entries in weights.values():
                    dense = np.zeros(len(points))
                    for index, weight in entries:
                        dense[index] = weight
                    assert np.array_equal(dense[:count], dense[count:])
            _, inverse = np.unique(np.round(points[:count], 6), axis=0, return_inverse=True)
            edges = Counter(tuple(sorted((int(a), int(b)))) for face in inverse[faces[:face_count]]
                            for a, b in zip(face, np.roll(face, -1)))
            assert all(value in (1, 2) for value in edges.values()), ('Nonmanifold thin cloth', row['name'])
            boundary = [edge for edge, value in edges.items() if value == 1]
            neighbors = {}
            for a, b in boundary:
                neighbors.setdefault(a, set()).add(b)
                neighbors.setdefault(b, set()).add(a)
            assert all(len(values) == 2 for values in neighbors.values())
            remaining, loop_count = set(neighbors), 0
            while remaining:
                stack = [remaining.pop()]
                loop_count += 1
                while stack:
                    for adjacent in neighbors[stack.pop()]:
                        if adjacent in remaining:
                            remaining.remove(adjacent)
                            stack.append(adjacent)
            assert loop_count == len(row['openingLoops']) == 3
            assert abs(volume) < 1e-8
            construction = {'surfaceMode': 'thin_paired', 'pairedFaceCount': face_count,
                'exactCoincidentBackfaces': True, 'zeroThicknessIntentional': True,
                'logicalOpeningCount': loop_count, 'logicalBoundaryEdges': len(boundary),
                'signedSurfaceVolume': float(volume)}
        else:
            _, inverse = np.unique(np.round(points, 6), axis=0, return_inverse=True)
            edges = Counter(tuple(sorted((int(a), int(b)))) for face in inverse[faces]
                            for a, b in zip(face, np.roll(face, -1)))
            assert all(count == 2 for count in edges.values()), ('Open/nonmanifold cloth shell', row['name'])
            assert volume > 0
            construction = {'positiveShellVolume': float(volume), 'geometricBoundaryEdges': 0}
        assert areas.min() > 1e-12 and uv_area.min() > 1e-12
        assert np.isfinite(points).all() and np.isfinite(normals).all() and np.isfinite(uv).all()
        assert np.max(abs(np.linalg.norm(normals, axis=1)-1)) < 1e-8
        transferred = row.get('sourceTransferredWeights', row['weights'])
        actual = [{} for _ in points]
        final_total = np.zeros(len(points))
        for bone, entries in row['weights'].items():
            assert bone in body['bones']
            for index, weight in entries:
                assert weight >= 0
                final_total[index] += weight
        assert np.max(abs(final_total-1)) < 1e-8
        for bone, entries in transferred.items():
            for index, weight in entries:
                actual[index][bone] = weight
        maximum_point_error, maximum_weight_error = 0., 0.
        for index, transfer in enumerate(row['skinTransfer']):
            source = source_rows[transfer['bodyMesh']]
            corners = source['faces'][transfer['face']]
            bary = np.asarray(transfer['barycentric'])
            assert bary.min() >= -1e-12 and abs(bary.sum()-1) < 1e-12
            reference = bary@np.asarray(source['vertices'])[corners]
            maximum_point_error = max(maximum_point_error, float(np.linalg.norm(reference-transfer['sourcePoint'])))
            expected = {}
            for corner, coefficient in zip(corners, bary):
                for bone, weight in source_weights[transfer['bodyMesh']][corner].items():
                    expected[bone] = expected.get(bone, 0.)+coefficient*weight
            total = sum(expected.values())
            for bone in set(expected) | set(actual[index]):
                error = abs(expected.get(bone, 0.)/total-actual[index].get(bone, 0.))
                maximum_weight_error = max(maximum_weight_error, error)
        assert maximum_point_error < 1e-8 and maximum_weight_error < 1e-8
        output.append({'mesh': row['name'], 'vertices': len(points), 'faces': len(faces),
            'minimumTriangleDoubleArea': float(areas.min()), 'minimumUVDoubleArea': float(uv_area.min()),
            **construction,
            'maximumSourceBarycentricPointError': maximum_point_error,
            'maximumRawTransferredWeightError': maximum_weight_error,
            'maximumFinalWeightTotalError': float(np.max(abs(final_total-1)))})
    status = ('PASS bounded geometry, UV, declared surface construction and source-transfer checks'
              if any(row.get('surfaceMode') == 'thin_paired' for row in payload['meshes'])
              else 'PASS bounded geometry, UV, closed-thickness and source-transfer checks')
    return {'status': status,
            'scope': 'Own emitted garment geometry only; no assertion of pose clearance, native animation/contact or final visual acceptance',
            'sourceBodySha256': payload['sourceBodySha256'], 'meshes': output}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body', type=Path, default=DEFAULT_BODY)
    parser.add_argument('--profile', type=Path, default=DEFAULT_PROFILE)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument('--review', type=Path, help='Defaults to garment_geometry_review.json beside the generated meshes')
    args = parser.parse_args()
    output = build(args.body, args.profile)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    temporary = args.output.with_suffix('.json.tmp')
    temporary.write_text(json.dumps(output, ensure_ascii=False)+'\n')
    temporary.replace(args.output)
    review = review_geometry(output, json.loads(args.body.read_text()))
    review['garmentSha256'] = hashlib.sha256(args.output.read_bytes()).hexdigest()
    review_path = args.review or args.output.with_name('garment_geometry_review.json')
    review_path.write_text(json.dumps(review, indent=2)+'\n')
    print('Generated', len(output['meshes']), 'owned cloth meshes;', sum(len(m['vertices']) for m in output['meshes']), 'vertices')


if __name__ == '__main__':
    main()
