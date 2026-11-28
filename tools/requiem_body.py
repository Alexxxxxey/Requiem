"""Reusable Robert-derived body morph and native NIF copy, without dependency edits.

One continuous base morph operates on every source BODY part, including
overlaps. The optional surface writer serializes already-authored body weights
and owned cloth while preserving source bones/binds and all input assets.
Profile numbers are art parameters, never gameplay balance.
"""
import argparse
import copy
import hashlib
import json
import itertools
from functools import lru_cache
from pathlib import Path
import re
import struct

import numpy as np

from build_dark_seducer_blockout import export_body
from build_offhand_throw_animation import Reader

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_PROFILE = ROOT / 'tools/body_assets/female_fit_v1.json'


def smoothstep(a, b, value):
    t = np.clip((value - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lobe(value, center, radius):
    return np.maximum(0, 1 - ((value - center) / radius)**2)**2


def shorten_neck(points, shape):
    """One bounded source-coordinate field shared by overlapping neck parts.

    Preserve the shoulder base and translate the upper attachment rigidly;
    quintic endpoints retain their original outgoing tangents. The elliptical
    support keeps high arm/torso vertices outside this local neck exception.
    """
    p=np.asarray(points,dtype=float)
    x,y,z=p.T
    lower,upper=shape['verticalFadeZ']
    t=np.clip((z-lower)/(upper-lower),0.,1.)
    vertical=t*t*t*(10+t*(-15+6*t))
    rx,ry=shape['supportRadiiXY']
    radius=np.hypot(x/rx,(y-shape['axisY'])/ry)
    lateral=1-smoothstep(*shape['supportFadeRadius'],radius)
    out=p.copy()
    out[:,2]-=shape['shorteningNative']*vertical*lateral
    return out


def anatomical_displacement(points, profile):
    """Soft anterior/posterior landmarks in the shared rest surface.

    Each compact field reaches all coincident BODY parts. No material/normal
    painting substitutes for geometry; the normal Jacobian sees this field too.
    Positive Y is anterior. Leg coordinates are medial/lateral around the
    existing shin axis, mirrored through abs(X).
    """
    p = np.asarray(points, dtype=float)
    x, y, z = abs(p[:, 0]), p[:, 1], p[:, 2]
    leg = profile['lowerLeg']
    a, b = np.asarray(leg['axisStart']), np.asarray(leg['axisEnd'])
    t = (z - a[2]) / (b[2] - a[2])
    axis_x, axis_y = a[0] + t*(b[0]-a[0]), a[1] + t*(b[1]-a[1])
    delta = np.zeros_like(p)
    for row in profile['anatomy']:
        u = x - axis_x if row['frame'] == 'leg' else x
        v = y - axis_y if row['frame'] == 'leg' else y
        gate = smoothstep(*row['surfaceGate'], v)
        if row['surface'] == 'back':
            gate = 1 - gate
        shape = lobe(u, row['center'][0], row['radius'][0]) * lobe(z, row['center'][1], row['radius'][1])
        delta[:, 1] += row['amount'] * shape * gate
    protection = profile['anatomyProtection']
    neck = smoothstep(*protection['neckFadeZ'], z) * (1-smoothstep(*protection['neckFadeAbsX'], x))
    delta *= (1-neck)[:, None]
    return delta


def upper_body_transition(points, profile):
    """Round the collar/deltoid transition while locking the native head ring."""
    p = np.asarray(points, dtype=float)
    x, y, z = p.T
    ax = abs(x)
    shape = profile['upperTransition']
    delta = np.zeros_like(p)
    neck = shape['neckBase']
    a, b, c, d = neck['verticalFade']
    mask = smoothstep(a,b,z)*(1-smoothstep(c,d,z))*(1-smoothstep(*neck['lateralFade'],ax))
    delta[:,0] += x*neck['widthGain']*mask
    delta[:,1] += (y-neck['axisY'])*neck['depthGain']*mask
    trap = shape['trapezius']
    mask = lobe(ax,*trap['xLobe'])*lobe(z,*trap['zLobe'])
    delta[:,2] += trap['lift']*mask
    cap = shape['deltoid']
    mask = lobe(ax,*cap['xLobe'])*lobe(z,*cap['zLobe'])
    delta[:,2] += cap['lift']*mask
    delta[:,1] += cap['frontVolume']*mask*smoothstep(*cap['frontGate'],y)
    delta[:,1] -= cap['backVolume']*mask*(1-smoothstep(*cap['backGate'],y))
    # Fill the anterior shoulder fold across Chest/UpperArm together. A local
    # Y-only lobe softens the hollow without swelling the whole arm or moving
    # the skeleton; coincident part vertices receive exactly the same field.
    fold = shape['frontArmFold']
    mask = lobe(ax,*fold['xLobe'])*lobe(z,*fold['zLobe'])
    delta[:,1] += fold['volume']*mask*smoothstep(*fold['frontGate'],y)
    delta *= (1-smoothstep(*shape['headJoinFade'],z))[:,None]
    return delta


def chest_contour(points, profile):
    """Lower/soften the inherited raised chest mound in the common body field.

    Acts on skin and overlapping underwear alike. Keep the ribcage/back,
    skeleton and lower torso outside the compact anterior region unchanged.
    """
    p = np.asarray(points, dtype=float)
    x, y, z = p.T
    shape = profile['chestContour']
    a,b,c,d = shape['verticalFade']
    mask = smoothstep(a,b,z)*(1-smoothstep(c,d,z))
    mask *= 1-smoothstep(*shape['lateralFade'],abs(x))
    mask *= smoothstep(*shape['frontGate'],y)
    delta = np.zeros_like(p)
    delta[:,1] -= mask*(y-shape['projectionPlaneY'])*(1-shape['projectionScale'])
    delta[:,1] -= mask*shape['midlineSetback']*lobe(abs(x),0,shape['midlineRadius'])
    delta[:,2] -= mask*shape['lowering']
    return delta


@lru_cache(maxsize=4)
def rounding_guide(filename, expected_hash):
    path = DEFAULT_PROFILE.parent / filename
    assert path.resolve().parent == DEFAULT_PROFILE.parent.resolve()
    raw = path.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == expected_hash, 'Unreviewed chest-rounding guide'
    return json.loads(raw)


def chest_rounding(points, profile):
    """Apply the mesh-faired guide as one smooth field to skin and underwear."""
    p = np.asarray(points,dtype=float)
    config = profile.get('chestRounding')
    if not config or not config['enabled']:
        return np.zeros_like(p)
    shape = rounding_guide(config['guideFile'],config['guideSha256'])
    anchors,values = np.asarray(shape['points']),np.asarray(shape['deltas'])
    out = np.zeros_like(p)
    mask = shape['mask']
    for start in range(0,len(p),512):
        original = p[start:start+512]
        query = original.copy();query[:,0] = abs(query[:,0])
        radius = np.linalg.norm(query[:,None,:]-anchors[None,:,:],axis=2)/shape['radius']
        compact = np.maximum(0,1-radius)
        weights = compact**4*(4*radius+1)
        # Positive zero-background weight makes the field vanish continuously
        # at the outer support, unlike a plain normalized nearest-anchor warp.
        delta = (weights@values)/(shape['backgroundWeight']+weights.sum(1))[:,None]
        delta[:,0] *= np.sign(original[:,0])
        x,y,z = original.T
        a,b,c,d = mask['lateralFade']
        fade = smoothstep(a,b,abs(x))*(1-smoothstep(c,d,abs(x)))
        a,b,c,d = mask['verticalFade']
        fade *= smoothstep(a,b,z)*(1-smoothstep(c,d,z))*smoothstep(*mask['frontGate'],y)
        out[start:start+512] = delta*(fade*shape['strength'])[:,None]
    return out


def apply_frame(out, points, profile):
    """Shared frame field; retain the original sequential += arithmetic.

    The frame-only trial is strictly a symmetric X displacement. The ordinary
    morph keeps its existing depth operation and arithmetic order unchanged.
    """
    p = np.asarray(points, dtype=float)
    x, y, z = p.T
    ax = abs(x)
    # Broaden the actual shoulder girdle and pelvic silhouette, not merely
    # inflate arm muscles. The same smooth field reaches every overlapping
    # BODY part; it fades before the protected upper neck/hands/feet endpoints.
    frame = profile['frame']
    shoulder = frame['shoulders']
    a, b, c, d = shoulder['verticalFade']
    spread = smoothstep(a, b, z) * (1 - smoothstep(c, d, z))
    spread *= smoothstep(*shoulder['medialFade'], ax)
    spread *= 1 - smoothstep(*shoulder['armEndFade'], ax)
    out[:, 0] += np.sign(x) * shoulder['spreadPerSide'] * spread
    pelvis = frame['pelvis']
    a, b, c, d = pelvis['verticalFade']
    spread = smoothstep(a, b, z) * (1 - smoothstep(c, d, z))
    if 'medialFade' in pelvis:
        spread *= smoothstep(*pelvis['medialFade'], ax)
    out[:, 0] += x * pelvis['widthGain'] * spread
    waist = frame.get('waist')
    if waist:
        waist_mask = lobe(z, waist['height'], waist['radius'])
        waist_mask *= 1 - smoothstep(*waist['lateralFade'], ax)
        out[:, 0] += x * waist['widthGain'] * waist_mask
    if profile.get('frameOnly', False):
        assert pelvis['depthGain'] == 0, 'The frame-only trial does not change depth'
    else:
        out[:, 1] += (y - pelvis['axisY']) * pelvis['depthGain'] * spread
    return out


def deform(points, profile):
    p = np.asarray(points, dtype=float)
    out = p.copy()
    if profile.get('neckOnly',False):
        return shorten_neck(p,profile['neckShortening'])
    if profile.get('frameOnly', False):
        return apply_frame(out, p, profile)
    x, y, z = p.T
    ax = abs(x)
    t = profile['torso']
    a, b, c, d = t['verticalFade']
    mask = smoothstep(a, b, z) * (1 - smoothstep(c, d, z))
    mask *= 1 - smoothstep(*t['lateralFade'], ax)
    wx = sum(gain * lobe(z, height, radius) for height, radius, gain in t['widthLobes'])
    wy = sum(gain * lobe(z, height, radius) for height, radius, gain in t['depthLobes'])
    out[:, 0] += mask * x * wx
    out[:, 1] += mask * (y - t['axisY']) * wy
    height, radius, amount = t['frontSoftness']
    out[:, 1] += mask * amount * lobe(z, height, radius) * smoothstep(t['axisY'], 8, y)
    height, radius, amount = t['backVolume']
    out[:, 1] -= mask * amount * lobe(z, height, radius) * (1 - smoothstep(-3, t['axisY'], y))
    apply_frame(out, p, profile)
    # Source T-pose arm axes extend along +/-X; local radial shape changes only.
    for region in profile['arms']:
        a, b = region['range']
        u = np.clip((ax - a) / (b - a), 0, 1)
        weight = np.sin(np.pi * u)**2 * region['radialGain']
        start, end = np.asarray(region['axisStart']), np.asarray(region['axisEnd'])
        f = (ax - start[0]) / (end[0] - start[0])
        center_y = start[1] + f * (end[1] - start[1])
        center_z = start[2] + f * (end[2] - start[2])
        weight *= lobe(z, center_z, 12) * lobe(y, center_y, 12)
        out[:, 1] += (y - center_y) * weight
        out[:, 2] += (z - center_z) * weight
    # Native bone centers/lengths stay untouched. The same field also reaches
    # nearby pelvis pieces, avoiding name-based seams between overlapping parts.
    for region in profile['legs']:
        a, b = region['range']
        u = np.clip((z - a) / (b - a), 0, 1)
        weight = np.sin(np.pi * u)**2 * region['radialGain']
        start, end = np.asarray(region['axisStart']), np.asarray(region['axisEnd'])
        f = (z - start[2]) / (end[2] - start[2])
        center_x = start[0] + f * (end[0] - start[0])
        center_y = start[1] + f * (end[1] - start[1])
        # No sign discontinuity at the centre seam of the combined pelvis.
        side = np.tanh(x / 2.0)
        out[:, 0] += (x - side * center_x) * weight
        out[:, 1] += (y - center_y) * weight
    # Joint-spanning lower-leg volume. The old calf sine field vanishes at
    # the knee; merely increasing it cannot fill the native joint itself.
    leg = profile['lowerLeg']
    a, b, c, d = leg['verticalFade']
    mask = smoothstep(a, b, z) * (1 - smoothstep(c, d, z))
    start, end = np.asarray(leg['axisStart']), np.asarray(leg['axisEnd'])
    f = (z - start[2]) / (end[2] - start[2])
    center_x = start[0] + f * (end[0] - start[0])
    center_y = start[1] + f * (end[1] - start[1])
    wx = sum(gain*lobe(z, height, radius) for height, radius, gain in leg['widthLobes'])
    wy = sum(gain*lobe(z, height, radius) for height, radius, gain in leg['depthLobes'])
    out[:, 0] += (x - np.tanh(x/2)*center_x) * mask * wx
    out[:, 1] += (y - center_y) * mask * wy
    height, radius, amount = leg['backVolume']
    out[:, 1] -= amount*mask*lobe(z, height, radius)*(1-smoothstep(center_y-.5, center_y+1.5, y))
    out += anatomical_displacement(out, profile)
    out += upper_body_transition(out, profile)
    out += chest_contour(out, profile)
    out += chest_rounding(out, profile)
    return out


def jacobian(points, profile):
    columns = []
    for axis in np.eye(3):
        columns.append((deform(points + axis * .001, profile) - deform(points - axis * .001, profile)) / .002)
    return np.stack(columns, axis=2)


def finish_surface_normals(meshes, shape):
    """Angle-weighted shoulder shading, welded only across compatible normals.

    Source closure caps share positions with the outer skin but have different
    normals. Keep those hard splits; never average a cap into the outer surface.
    This pass changes normals only, not the accepted body coordinates.
    """
    if not shape['enabled']:
        return {'status': 'disabled'}
    chosen = [m for m in meshes if m['name'] in shape['parts']]
    points = np.concatenate([m['vertices'] for m in chosen])
    old = np.concatenate([m['normals'] for m in chosen])
    accumulated = np.zeros_like(points)
    offset = 0
    for row in chosen:
        p, f = np.asarray(row['vertices']), np.asarray(row['faces'])
        tri = p[f]
        cross = np.cross(tri[:,1]-tri[:,0], tri[:,2]-tri[:,0])
        length = np.linalg.norm(cross, axis=1)
        normal = cross/np.maximum(length[:,None], 1e-12)
        # Ignore reverse duplicate/cap contributions opposing the source
        # shading lane. Faces remain in NIF/BLEND; this is not mesh deletion.
        normal *= ((normal*np.asarray(row['normals'])[f].mean(1)).sum(1)>0)[:,None]
        for corner in range(3):
            a = tri[:,(corner+1)%3]-tri[:,corner]
            b = tri[:,(corner+2)%3]-tri[:,corner]
            denominator = np.linalg.norm(a,axis=1)*np.linalg.norm(b,axis=1)
            angle = np.arccos(np.clip((a*b).sum(1)/np.maximum(denominator,1e-12),-1,1))
            np.add.at(accumulated, offset+f[:,corner], normal*angle[:,None])
        offset += len(p)
    parents = list(range(len(points)))
    members = {i: [i] for i in range(len(points))}
    def find(index):
        while parents[index] != index:
            parents[index] = parents[parents[index]]
            index = parents[index]
        return index
    grid, tolerance = {}, shape['positionTolerance']
    cosine = np.cos(np.radians(shape['hardSplitDegrees']))
    cells = np.floor(points/tolerance).astype(int)
    neighbours = list(itertools.product((-1,0,1), repeat=3))
    for i, cell in enumerate(cells):
        for shift in neighbours:
            for j in grid.get(tuple(cell+shift), ()):
                if np.linalg.norm(points[i]-points[j]) <= tolerance and np.dot(old[i],old[j]) >= cosine:
                    left,right = find(i),find(j)
                    if left != right:
                        a,b = members[left],members[right]
                        # A chain of individually compatible normals must not
                        # bridge a hard split between its distant endpoints.
                        if np.all(old[a]@old[b].T >= cosine) and np.all(
                            np.linalg.norm(points[a,None,:]-points[None,b,:],axis=2) <= tolerance):
                            parents[left] = right
                            members[right].extend(members.pop(left))
        grid.setdefault(tuple(cell), []).append(i)
    roots = np.array([find(i) for i in range(len(points))])
    sums = np.zeros_like(accumulated)
    np.add.at(sums, roots, accumulated)
    target = sums[roots]
    lengths = np.linalg.norm(target,axis=1)
    target = np.where((lengths>1e-10)[:,None], target/np.maximum(lengths[:,None],1e-10), old)
    x, _, z = points.T
    a,b,c,d = shape['lateralFade']
    blend = smoothstep(a,b,abs(x))*(1-smoothstep(c,d,abs(x)))
    a,b,c,d = shape['verticalFade']
    blend *= smoothstep(a,b,z)*(1-smoothstep(c,d,z))*shape['strength']
    result = old*(1-blend[:,None])+target*blend[:,None]
    result /= np.maximum(np.linalg.norm(result,axis=1)[:,None],1e-12)
    angles = np.degrees(np.arccos(np.clip((old*result).sum(1),-1,1)))
    offset = 0
    for row in chosen:
        count = len(row['vertices'])
        row['normals'] = result[offset:offset+count].tolist()
        offset += count
    return {'status': 'IMPLEMENTED / native review pending',
            'normalVerticesChanged': int(np.count_nonzero(angles>.01)),
            'maximumNormalAngleDegrees': float(angles.max()),
            'coordinatesChanged': False, 'sourceHardSplitsPreserved': True}


def morph_body(source, profile):
    assert source['sha256'] == profile['sourceSha256'], 'Unreviewed Robert source'
    result = copy.deepcopy(source)
    counts, displacement, determinants = {}, [], []
    for row in result['meshes']:
        points = np.asarray(row['vertices'])
        target = deform(points, profile)
        j = jacobian(points, profile)
        normal = np.linalg.solve(np.swapaxes(j, 1, 2), np.asarray(row['normals'])[:, :, None])[:, :, 0]
        normal /= np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-10)
        if profile.get('frameOnly', False) or profile.get('neckOnly',False):
            unmoved = np.all(target==points,axis=1)
            normal[unmoved] = np.asarray(row['normals'])[unmoved]
        if not profile.get('neckOnly',False):
            row['sourceVertices'] = row['vertices']
        row['vertices'], row['normals'] = target.tolist(), normal.tolist()
        delta = np.linalg.norm(target - points, axis=1)
        counts[row['name']] = int(sum(delta > 1e-6))
        displacement.extend(delta)
        determinants.extend(np.linalg.det(j))
    assert min(determinants) > .5 and np.isfinite(displacement).all()
    surface = ({'status': 'BYPASSED neck-only study; inverse-Jacobian normals only'}
               if profile.get('neckOnly',False) else
               {'status': 'BYPASSED frame-only trial; inverse-Jacobian normals only'}
               if profile.get('frameOnly',False) else finish_surface_normals(result['meshes'],profile['surfaceNormals']))
    result['bodyAsset'] = {'id': profile['id'], 'selectedBuild': profile['selectedBuild'],
        'derivativeOf': "Robert's Bodies 0.3 female / Moranar adaptation",
        'profileSha256': hashlib.sha256(json.dumps(profile, sort_keys=True).encode()).hexdigest(),
        'unchanged': ['topology', 'UV', 'skin weights', 'bone hierarchy', 'bind transforms'],
        'movedVerticesByPart': counts, 'maxDisplacementNativeUnits': float(max(displacement)),
        'minimumFieldJacobianDeterminant': float(min(determinants)),
        'surfaceNormals': surface,
        'gameplayStatus': 'UNTESTED', 'nativeScale': 'unchanged',
        'preview': profile['preview']}
    if profile.get('frameOnly', False):
        result['bodyAsset']['frameOnly'] = True
        result['bodyAsset']['comparison'] = copy.deepcopy(profile['comparison'])
        result['bodyAsset']['unchanged'].extend(['Y/Z coordinates', 'source normals where X is unchanged',
                                               'source underwear cut'])
    if profile.get('neckOnly',False):
        result['bodyAsset']['neckOnly']=True
        result['bodyAsset']['neckDerivative']=copy.deepcopy(profile['bodyDerivative'])
        result['bodyAsset']['unchanged'].extend(['X/Y coordinates','source normals outside neck support',
                                               'all mesh provenance/nativeLayout','source underwear cut'])
        result['bodyAsset']['parentBodyAsset']=copy.deepcopy(source['bodyAsset'])
    return result


def build_json_derivative(source_path,profile_path,output):
    """Extend the existing morph owner from a pinned owned body, authoring only."""
    profile=json.loads(profile_path.read_text())
    assert profile.get('neckOnly',False),'Only the declared bounded neck exception uses JSON input'
    source_path=source_path.resolve();output=output.resolve()
    assert not source_path.is_relative_to(output),'Keep the parent authoring body read-only'
    before=hashlib.sha256(source_path.read_bytes()).hexdigest()
    declaration=profile['bodyDerivative']
    assert before==declaration['baseBodyJsonSha256']
    assert source_path==(ROOT/declaration['baseBodyJson']).resolve()
    body=morph_body(json.loads(source_path.read_text()),profile)
    output.mkdir(parents=True,exist_ok=True)
    target=output/'body.json'
    target.write_text(json.dumps(body,separators=(',',':'))+'\n')
    (output/'profile.json').write_text(json.dumps(profile,indent=2)+'\n')
    receipt={'status':'IMPLEMENTED bounded neck-only authoring derivative; independent review pending',
        'bodyJsonSha256':hashlib.sha256(target.read_bytes()).hexdigest(),
        'profileSha256':hashlib.sha256(profile_path.read_bytes()).hexdigest(),
        'parentBodyJsonSha256':before,'sourceUnchanged':hashlib.sha256(source_path.read_bytes()).hexdigest()==before,
        'bodyAsset':body['bodyAsset'],'nativeDelivery':'NOT IMPLEMENTED','installedGameModified':False}
    (output/'build_report.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(json.dumps({k:v for k,v in receipt.items() if k!='bodyAsset'},indent=2))


def sphere(points):
    center = (points.min(0) + points.max(0)) / 2
    radius = np.linalg.norm(points - center, axis=1).max() + .01
    return struct.pack('<4f', *center, radius)


def prepare_native_surface_meshes(body, garments):
    """Keep the 15 skin parts and concatenate owned cloth into BODY slots.

    Concatenation preserves all vertices (including thickness/UV splits), face
    order, supplied normals, UVs and full sparse weights. The range receipt is
    sufficient to reconstruct each approved authoring cloth mesh exactly.
    Neither input dictionary is modified.
    """
    assert body['bones'] == garments['bones'], 'The cloth must use the exact body skeleton'
    assert len(body['meshes']) == 17
    source_names = [row['name'] for row in body['meshes']]
    assert len(set(source_names)) == len(source_names)
    cloth = garments['meshes']
    assert cloth and len({row['name'] for row in cloth}) == len(cloth)
    targets = {
        'Tri Chest 1': [row for row in cloth if row['garmentGroup'] == 'chest'],
        'Tri Groin 1': [row for row in cloth if row['garmentGroup'] in ('hips', 'knot')]}
    if garments.get('nativeGarmentLayout'):
        approved=garments['nativeGarmentLayout']
        assert set(approved)==set(targets)
        for slot,parts in targets.items():
            assert parts and [row['name'] for row in parts]==approved[slot],slot
    else:
        assert len(cloth)==10
        assert len(targets['Tri Chest 1']) == 3 and len(targets['Tri Groin 1']) == 7
    additional=garments.get('nativeAdditionalShapes',{})
    extra_names=[part for parts in additional.values() for part in parts]
    assert len(extra_names)==len(set(extra_names))
    assert set(extra_names)=={row['name'] for row in cloth if row['garmentGroup']=='outer_hips'}
    assert all(len(parts)==1 and name.startswith('Tri Groin 1 Requiem ') for name,parts in additional.items())
    assert sum(map(len, targets.values()))+len(extra_names) == len(cloth)
    merged, groups = {}, {}
    for name, parts in targets.items():
        vertices, normals, uv, faces, weights, ranges = [], [], [], [], {}, []
        for row in parts:
            assert row['renderState']['oneSided']
            if not row['thicknessGeometry']:
                # Thin linen uses explicit coincident reverse faces so the
                # shared native culling properties can remain unchanged.
                assert row.get('surfaceMode') == 'thin_paired' and row.get('pairedBackfaces')
                count, face_count = row['sourceSurfaceVertexCount'], row['outerFaceCount']
                points, directions, coordinates, triangles = map(np.asarray,
                    (row['vertices'], row['normals'], row['uv'], row['faces']))
                assert len(points) == count*2 and len(triangles) == face_count*2
                assert np.array_equal(points[:count], points[count:])
                assert np.array_equal(coordinates[:count], coordinates[count:])
                assert np.array_equal(directions[:count], -directions[count:])
                assert np.array_equal(triangles[face_count:], triangles[:face_count, ::-1]+count)
                for entries in row['weights'].values():
                    front = {i: value for i, value in entries if i < count}
                    back = {i-count: value for i, value in entries if i >= count}
                    assert front == back
            start, face_start = len(vertices), len(faces)
            count = len(row['vertices'])
            assert count == len(row['normals']) == len(row['uv'])
            vertices.extend(copy.deepcopy(row['vertices']))
            normals.extend(copy.deepcopy(row['normals']))
            uv.extend(copy.deepcopy(row['uv']))
            faces.extend([[index+start for index in face] for face in row['faces']])
            for bone, entries in row['weights'].items():
                assert bone in body['bones']
                if entries:
                    weights.setdefault(bone, []).extend([[index+start, value] for index, value in entries])
            ranges.append({'sourceMesh': row['name'], 'vertexStart': start, 'vertexCount': count,
                           'faceStart': face_start, 'faceCount': len(row['faces'])})
        assert len(vertices) < 65536 and len(faces) < 65536
        merged[name] = {'name': name, 'vertices': vertices, 'normals': normals,
                        'uv': uv, 'faces': faces, 'weights': weights,
                        'renderState': {'oneSided': True, 'faceDrawMode': 1}}
        groups[name] = ranges
    meshes = [merged[row['name']] if row['name'] in merged else copy.deepcopy(row)
              for row in body['meshes']]
    metadata = {'groups': groups, 'shapeOrder': source_names,
                'preservedSkinShapes': [name for name in source_names if name not in targets],
                'authoringBodySha256': garments['sourceBodySha256'],
                'operation': 'Concatenation only; no welding, retopology, UV/normal recomputation or weight reduction',
                'vertexCount': sum(len(row['vertices']) for row in meshes),
                'triangleCount': sum(len(row['faces']) for row in meshes)}
    if additional:
        by_name={row['name']:row for row in cloth}
        metadata['additionalShapes']=[dict(by_name[parts[0]],name=name) for name,parts in additional.items()]
    return meshes, metadata


def _native_texture_paths(texture_paths):
    paths = (texture_paths if texture_paths is not None else {
        'skin': 'textures\\Requiem\\bodies\\female_fit_skin_preview.dds',
        'cloth': 'textures\\Requiem\\bodies\\female_fit_cloth_preview.dds'})
    assert set(paths) == {'skin', 'cloth'}
    for value in paths.values():
        assert isinstance(value, str) and value
        value.encode('ascii')
        normalized = value.replace('\\', '/')
        assert not normalized.startswith('/') and '..' not in normalized.split('/'), 'Use a native VFS texture path'
    return paths


def _native_surface_blocks(source, *, allow_duplicate_shapes=False):
    """Decode the known NIF4 block links and exact bind bytes for rewriting.

    The source body has one record-zero root and no skin partitions. Keeping
    every record index lets variable-size geometry/weight payloads be replaced
    without changing skeleton, material or node links.
    """
    assert source.startswith(b'NetImmerse File Format, Version 4.0.0.2\n')
    matches = list(re.finditer(rb'[\x06-\x40]\x00\x00\x00(?:Ni[A-Z][A-Za-z0-9]+|RootCollisionNode)', source))
    header_end = source.index(b'\n')+1
    assert struct.unpack_from('<II', source, header_end) == (0x04000002, len(matches))
    assert source[-8:] == struct.pack('<Ii', 1, 0), 'Expected the unchanged single source root'
    ends = [match.start() for match in matches[1:]]+[len(source)-8]
    records = [source[match.start():end] for match, end in zip(matches, ends)]
    nodes, shapes, instances, skins, kinds = {}, {}, {}, {}, []
    for index, record in enumerate(records):
        reader = Reader(record)
        kind = reader.string()
        kinds.append(kind)
        if kind in ('NiNode', 'NiTriShape'):
            name = reader.string()
            reader.take('iiH')
            reader.take('13f')
            reader.take('3f')
            properties = [reader.take('i') for _ in range(reader.take('I'))]
            assert reader.take('I') == 0, (name, 'unexpected source bounding box')
            nodes[index] = name
            if kind == 'NiTriShape':
                geometry, instance = reader.take('ii')
                # Vanilla furniture may repeat shape names. Body rewriting
                # remains strict; furniture callers explicitly key by block.
                assert allow_duplicate_shapes or name not in shapes
                key=index if allow_duplicate_shapes else name
                shapes[key] = {'shape': index, 'geometry': geometry, 'instance': instance,
                                'properties': properties}
        elif kind == 'NiSkinInstance':
            data, root, count = reader.take('iiI')
            links = [reader.take('i') for _ in range(count)]
            assert reader.pos == len(record)
            instances[index] = {'data': data, 'root': root, 'links': links}
        elif kind == 'NiSkinData':
            start = reader.pos
            transform = reader.take('13f')
            assert np.array_equal(np.asarray(transform), np.asarray((1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)))
            global_bytes = record[start:reader.pos]
            count = reader.take('I')
            partition = reader.take('i')
            assert partition == -1, 'This source does not require a skin partition writer'
            palette = []
            for _ in range(count):
                start = reader.pos
                inverse_bind = reader.take('13f')
                inverse_bytes = record[start:reader.pos]
                reader.take('4f')
                rows = [reader.take('Hf') for _ in range(reader.take('H'))]
                palette.append({'inverseBind': inverse_bind, 'inverseBindBytes': inverse_bytes, 'rows': rows})
            assert reader.pos == len(record)
            skins[index] = {'globalBytes': global_bytes, 'palette': palette}
    inverse_by_bone = {}
    for instance in instances.values():
        skin = skins[instance['data']]
        assert len(instance['links']) == len(skin['palette'])
        assert nodes[instance['root']] == 'Bip01'
        for link, palette in zip(instance['links'], skin['palette']):
            name = nodes[link]
            if name in inverse_by_bone:
                assert inverse_by_bone[name]['inverseBindBytes'] == palette['inverseBindBytes'], name
                assert inverse_by_bone[name]['link'] == link
            else:
                inverse_by_bone[name] = dict(palette, link=link)
    return {'records': records, 'starts': [match.start() for match in matches],
            'header': source[:matches[0].start()], 'footer': source[-8:], 'kinds': kinds,
            'nodes': nodes, 'shapes': shapes, 'instances': instances, 'skins': skins,
            'inverseByBone': inverse_by_bone}


def _native_cloth_geometry(points, normals, uv, faces):
    """NIF4 data with supplied normals/UV, no colours and no match groups."""
    count, triangles = len(points), len(faces)
    assert 0 < count < 65536 and 0 < triangles < 65536
    assert faces.shape == (triangles, 3) and faces.min() >= 0 and faces.max() < count
    assert uv.shape == (count, 2) and normals.shape == (count, 3)
    payload = (struct.pack('<HI', count, 1)+points.astype('<f4').tobytes()
               +struct.pack('<I', 1)+normals.astype('<f4').tobytes()+sphere(points)
               +struct.pack('<IHI', 0, 1, 1)+uv.astype('<f4').tobytes()
               +struct.pack('<HI', triangles, triangles*3)+faces.astype('<u2').tobytes()
               +struct.pack('<H', 0))
    kind = b'NiTriShapeData'
    return struct.pack('<I', len(kind))+kind+payload



def _native_skin_records(layout, instance, points, supplied_weights, skin_index, name):
    """One complete weight/bind encoder for replaced and appended cloth."""
    weights = {bone: entries for bone, entries in supplied_weights.items() if entries}
    assert weights and set(weights).issubset(layout['inverseByBone'])
    sums = np.zeros(len(points))
    for bone, entries in weights.items():
        assert len(entries) < 65536
        seen = set()
        for index, value in entries:
            assert isinstance(index, int) and 0 <= index < len(points) and index not in seen
            assert np.isfinite(value) and 0 <= value <= 1+1e-8
            seen.add(index)
            sums[index] += value
    # Retained source float32 rows already sum with up to 1.16e-7 error.
    # Preserve them exactly; do not renormalize an approved author's skin.
    assert np.max(abs(sums-1)) < 1e-6, (name, 'Own weights must already be normalized')
    old_order = [layout['nodes'][link] for link in instance['links']]
    palette = [bone for bone in old_order if bone in weights]+sorted(set(weights)-set(old_order))
    skin = layout['skins'][instance['data']]
    payload = skin['globalBytes']+struct.pack('<Ii', len(palette), -1)
    links = []
    for bone in palette:
        bind = layout['inverseByBone'][bone]
        links.append(bind['link'])
        indices = np.asarray([index for index, value in weights[bone]], int)
        values = np.asarray(bind['inverseBind'])
        bone_points = points[indices]@(values[:9].reshape(3, 3)*values[12]).T+values[9:12]
        payload += bind['inverseBindBytes']+sphere(bone_points)+struct.pack('<H', len(indices))
        payload += b''.join(struct.pack('<Hf', index, value) for index, value in weights[bone])
    kind = b'NiSkinData'
    skin_record = struct.pack('<I', len(kind))+kind+payload
    kind = b'NiSkinInstance'
    instance_record = (struct.pack('<I', len(kind))+kind
                               +struct.pack('<iiI', skin_index, instance['root'], len(links))
                               +b''.join(struct.pack('<i', link) for link in links))
    return skin_record,instance_record


def _root_child_list(root):
    reader = Reader(root)
    assert reader.string() == 'NiNode'
    reader.string()
    reader.take('iiH')
    reader.take('13f')
    reader.take('3f')
    for _ in range(reader.take('I')):
        reader.take('i')
    assert reader.take('I') == 0
    offset = reader.pos
    children = [reader.take('i') for _ in range(reader.take('I'))]
    return offset, children, reader.pos


def _cloth_record_list(layout, records, root_children):
    root = records[0]
    start, _, end = _root_child_list(root)
    records[0] = root[:start] + struct.pack('<I', len(root_children)) + b''.join(
        struct.pack('<i', child) for child in root_children) + root[end:]
    header = bytearray(layout['header'])
    struct.pack_into('<I', header, header.index(b'\n') + 5, len(records))
    return bytes(header) + b''.join(records) + layout['footer']


def underwrap_base(data, expected_sha, panel_names):
    """Recover the pinned V9 source from a standalone body or its additive fitting."""
    if hashlib.sha256(data).hexdigest() == expected_sha:
        return data
    layout = _native_surface_blocks(data)
    _, children, _ = _root_child_list(layout['records'][0])
    count = len(panel_names)
    start = len(layout['records']) - 4 * count
    for index, name in enumerate(panel_names):
        shape = layout['shapes'].get(name)
        first = start + 4 * index
        if not shape or (shape['shape'], shape['geometry'], shape['instance']) != (first, first + 1, first + 2):
            raise ValueError('Expected appended Requiem wrap panels')
        if layout['instances'][first + 2]['data'] != first + 3 or children[-count + index] != first:
            raise ValueError('Unexpected wrap references')
    base = _cloth_record_list(layout, layout['records'][:start], children[:-count])
    if hashlib.sha256(base).hexdigest() != expected_sha:
        raise ValueError('The retained body differs from the reviewed V9 source')
    return base


def append_owned_cloth_shapes(data, meshes, *, bind_bones=None):
    """Append owned Groin-filtered skinned shapes without touching old pieces.

    Separate geometry records respect NIF4's 16-bit per-shape limits.
    Existing inverse binds are reused. A previously unweighted bone needs
    the target body's bind transform.
    Only the scene-root child list and block count change among old records.
    """
    layout=_native_surface_blocks(data);records=list(layout['records'])
    if bind_bones is not None:
        # A garment may use a real skeleton node absent from every body's
        # skin palette. Its inverse bind belongs to the target's bind pose.
        nodes = {name: index for index, name in layout['nodes'].items()}
        for bone in {bone for mesh in meshes for bone in mesh['weights']} - layout['inverseByBone'].keys():
            matrix = np.linalg.inv(bind_bones[bone]['world'])
            scale = np.cbrt(np.linalg.det(matrix[:3, :3]))
            rotation = matrix[:3, :3] / scale
            if not np.allclose(rotation.T @ rotation, np.eye(3), atol=1e-5):
                raise ValueError(f'Non-uniform bind scale on garment bone {bone}')
            values = (*rotation.ravel(), *matrix[:3, 3], scale)
            layout['inverseByBone'][bone] = dict(link=nodes[bone], inverseBind=values,
                                                  inverseBindBytes=struct.pack('<13f', *values))
    template=layout['shapes']['Tri Groin 1'];instance=layout['instances'][template['instance']]
    added=[]
    for row in meshes:
        name=row['name'];assert name.startswith('Tri Groin 1 Requiem ') and name not in layout['shapes']
        points=np.asarray(row['vertices'])
        shape_index=len(records);geometry_index=shape_index+1;instance_index=shape_index+2;skin_index=shape_index+3
        old=records[template['shape']];reader=Reader(old);assert reader.string()=='NiTriShape'
        start=reader.pos;reader.string();name_end=reader.pos;encoded=name.encode('ascii')
        shape=old[:start]+struct.pack('<I',len(encoded))+encoded+old[name_end:-8]+struct.pack('<ii',geometry_index,instance_index)
        geometry=_native_cloth_geometry(points,np.asarray(row['normals']),np.asarray(row['uv']),np.asarray(row['faces']))
        skin_record,instance_record=_native_skin_records(layout,instance,points,row['weights'],skin_index,name)
        records.extend((shape,geometry,instance_record,skin_record));added.append(shape_index)
    _, children, _ = _root_child_list(records[0])
    return _cloth_record_list(layout, records, children + added)


def _native_surface_copy(source_path, body, garments, texture_paths):
    """Rewrite owned geometry and complete sparse skin weights, keeping links."""
    source = source_path.read_bytes()
    assert hashlib.sha256(source).hexdigest() == body['sha256']
    original = export_body(source_path)
    assert original['bones'] == body['bones'] == garments['bones']
    assert [row['name'] for row in original['meshes']] == [row['name'] for row in body['meshes']]
    meshes, metadata = prepare_native_surface_meshes(body, garments)
    layout = _native_surface_blocks(source)
    records = list(layout['records'])
    originals = {row['name']: row for row in original['meshes']}
    cloth_slots = set(metadata['groups'])
    used_geometry, used_instances, used_skins = set(), set(), set()
    for row in meshes:
        name = row['name']
        shape = layout['shapes'][name]
        geometry, instance_index = shape['geometry'], shape['instance']
        instance = layout['instances'][instance_index]
        skin_index = instance['data']
        assert geometry not in used_geometry and instance_index not in used_instances and skin_index not in used_skins
        used_geometry.add(geometry)
        used_instances.add(instance_index)
        used_skins.add(skin_index)
        native = originals[name]['nativeLayout']
        assert np.array_equal(np.asarray(native['world']), np.eye(4)), 'The reviewed surface uses source-root coordinates'
        points, normals, uv = map(np.asarray, (row['vertices'], row['normals'], row['uv']))
        faces = np.asarray(row['faces'], dtype=np.int64)
        assert points.shape == normals.shape and points.shape[1] == 3
        assert np.isfinite(points).all() and np.isfinite(normals).all() and np.isfinite(uv).all()
        assert np.min(np.linalg.norm(normals, axis=1)) > 0
        same_weights = (set(row['weights']) == set(originals[name]['weights']) and all(
            tuple(map(tuple,values)) == tuple(map(tuple,originals[name]['weights'][bone]))
            for bone,values in row['weights'].items()))
        if name not in cloth_slots and same_weights and all(row[key] == originals[name][key]
                for key in ('vertices','normals','uv','faces','renderState')):
            # A garment-only consumer may use an already approved owned NIF.
            # Keep its complete skin geometry/instance/palette records exact.
            continue
        if name in cloth_slots:
            records[geometry] = _native_cloth_geometry(points, normals, uv, faces)
        else:
            # Retain the original UV/index/match-group payload byte-for-byte.
            assert row['faces'] == originals[name]['faces'] and row['uv'] == originals[name]['uv']
            assert len(points) == len(originals[name]['vertices'])
            replacement = bytearray(records[geometry])
            for key, values in (('vertexOffset', points), ('normalOffset', normals)):
                offset = native[key]-layout['starts'][geometry]
                replacement[offset:offset+12*len(values)] = values.astype('<f4').tobytes()
            offset = native['boundsOffset']-layout['starts'][geometry]
            replacement[offset:offset+16] = sphere(points)
            records[geometry] = bytes(replacement)
        records[skin_index],records[instance_index]=_native_skin_records(layout,instance,points,row['weights'],skin_index,name)
    for index, kind in enumerate(layout['kinds']):
        if kind == 'NiStencilProperty':
            users = {name for name, shape in layout['shapes'].items() if index in shape['properties']}
            if users & cloth_slots:
                assert users.issubset(cloth_slots), 'Do not change another source shape culling policy'
                records[index] = records[index][:-4]+struct.pack('<I', 1)
        elif kind == 'NiSourceTexture':
            record = records[index]
            reader = Reader(record)
            reader.string()
            reader.string()
            reader.take('ii')
            assert reader.take('B') == 1
            offset = reader.pos
            old = reader.string()
            suffix = 'cloth' if 'loincloth' in old.lower() else 'skin'
            value = texture_paths[suffix].encode('ascii')
            records[index] = record[:offset]+struct.pack('<I', len(value))+value+record[reader.pos:]
    assert len(used_geometry) == len(used_instances) == len(used_skins) == 17
    output = layout['header']+b''.join(records)+layout['footer']
    assert b'bbr\\' not in output.lower()
    assert source_path.read_bytes() == source
    if metadata.get('additionalShapes'):
        output=append_owned_cloth_shapes(output,metadata['additionalShapes'])
    return output


def _native_retexture(data, source, paths):
    """Rewrite owned texture links while retaining all other native bytes."""
    data = bytearray(data)
    replacements = []
    for match in re.finditer(rb'\x0f\x00\x00\x00NiSourceTexture', source):
        reader = Reader(source)
        reader.pos = match.start()
        assert reader.string() == 'NiSourceTexture'
        reader.string()
        reader.take('ii')
        assert reader.take('B') == 1
        offset = reader.pos
        old = reader.string()
        suffix = 'cloth' if 'loincloth' in old.lower() else 'skin'
        new = paths[suffix].encode('ascii')
        replacements.append((offset, reader.pos, struct.pack('<I', len(new)) + new))
    assert replacements
    for a, b, replacement in sorted(replacements, reverse=True):
        data[a:b] = replacement
    assert b'bbr\\' not in bytes(data).lower()
    return bytes(data)


def native_texture_copy(source_path, texture_paths):
    """Own-path copy of unchanged native geometry, e.g. first-person hands."""
    source = source_path.read_bytes()
    return _native_retexture(source, source, _native_texture_paths(texture_paths))


def native_copy(source_path, body, profile, *, garments=None, texture_paths=None):
    """Return native bytes; optional cloth mode exports the complete surface."""
    paths = _native_texture_paths(texture_paths)
    if garments is not None:
        assert not profile.get('frameOnly', False), 'The frame-only study retains original source underwear'
        return _native_surface_copy(source_path, body, garments, paths)
    return _native_retexture(native_geometry_copy(source_path, body, profile), source_path.read_bytes(), paths)


def native_geometry_copy(source_path, body, profile):
    """Apply a fixed-topology fit and update bounds, retaining the source materials."""
    # The legacy path intentionally leaves the original NiSkinData unchanged.
    # Refuse a study with owned weights instead of silently exporting old ones.
    for row in body['meshes']:
        assert row.get('sourceWeights', row['weights']) == row['weights'], (
            'Native skin-weight export is required for the owned joint weights', row['name'])
    source = source_path.read_bytes()
    assert hashlib.sha256(source).hexdigest() == body['sha256']
    data = bytearray(source)
    for row in body['meshes']:
        layout = row['nativeLayout']
        matrix = np.asarray(layout['world'])
        points = np.asarray(row['vertices'])
        local = (points - matrix[:3, 3]) @ np.linalg.inv(matrix[:3, :3]).T
        normals = np.asarray(row['normals']) @ matrix[:3, :3]
        if profile.get('frameOnly', False):
            assert np.array_equal(matrix, np.eye(4)), 'The frame-only source uses root-space vertices'
            original = np.asarray(row.get('sourceVertices', row['vertices']))
            assert np.array_equal(points[:, 1:], original[:, 1:]), 'The frame-only trial is X-only'
            changed = points[:, 0] != original[:, 0]
            # Retain every original Y/Z byte and all unaffected normal bytes.
            for index in np.flatnonzero(changed):
                offset = layout['vertexOffset']+12*int(index)
                data[offset:offset+4] = struct.pack('<f', points[index, 0])
                offset = layout['normalOffset']+12*int(index)
                data[offset:offset+12] = normals[index].astype('<f4').tobytes()
            if not changed.any():
                continue
        else:
            normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-10)
            size = len(points) * 12
            data[layout['vertexOffset']:layout['vertexOffset'] + size] = local.astype('<f4').tobytes()
            data[layout['normalOffset']:layout['normalOffset'] + size] = normals.astype('<f4').tobytes()
        offset = layout['boundsOffset']
        data[offset:offset + 16] = sphere(local)
        for bound in layout['boneSpheres']:
            if profile.get('frameOnly', False) and not changed[bound['vertexIndices']].any():
                continue
            bind = bound['inverseBind']
            bone_points = local[bound['vertexIndices']] @ (np.reshape(bind[:9], (3, 3)) * bind[12]).T + bind[9:12]
            offset = bound['offset']
            data[offset:offset + 16] = sphere(bone_points)
    return bytes(data)


def build(source_path, profile_path, output, native_root=None):
    assert not source_path.resolve().is_relative_to(output.resolve()), 'Do not write into the source dependency'
    if native_root is not None:
        assert not source_path.resolve().is_relative_to(native_root.resolve()), 'Native output must be a separate owned data root'
    profile = json.loads(profile_path.read_text())
    source = export_body(source_path)
    body = morph_body(source, profile)
    output.mkdir(parents=True, exist_ok=True)
    (output / 'body.json').write_text(json.dumps(body, separators=(',', ':')) + '\n')
    (output / 'profile.json').write_text(json.dumps(profile, indent=2) + '\n')
    native = native_root if native_root is not None else output / 'native'
    model = native / 'meshes/Requiem/bodies/female_fit_v1.nif'
    model.parent.mkdir(parents=True, exist_ok=True)
    model.write_bytes(native_copy(source_path, body, profile))
    from PIL import Image
    for kind in ('skin', 'cloth'):
        path = native / ('textures/Requiem/bodies/female_fit_' + kind + '_preview.dds')
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.new('RGBA', (32, 32), tuple(profile['preview'][kind + 'RGBA'])).save(path)
    # The existing reader must recover the new native geometry/UV/weights.
    reread = export_body(model)
    errors = []
    for expected, actual in zip(body['meshes'], reread['meshes']):
        assert expected['name'] == actual['name'] and expected['faces'] == actual['faces']
        assert expected['uv'] == actual['uv'] and expected['weights'] == actual['weights']
        errors.append(float(abs(np.asarray(expected['vertices']) - np.asarray(actual['vertices'])).max()))
    assert body['bones'] == reread['bones'] and max(errors) < .0001
    report = dict(body['bodyAsset'], source=str(source_path.resolve()), sourceSha256=source['sha256'],
        nativeModel=str(model.relative_to(ROOT)) if model.is_relative_to(ROOT) else str(model.relative_to(output)),
        nativeSha256=hashlib.sha256(model.read_bytes()).hexdigest(),
        nativeRoundtripMaxPositionError=max(errors), installedGameModified=False,
        sourceUnchanged=hashlib.sha256(source_path.read_bytes()).hexdigest() == source['sha256'])
    (output / 'build_report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    inputs=parser.add_mutually_exclusive_group(required=True)
    inputs.add_argument('--body', type=Path)
    inputs.add_argument('--body-json',type=Path,help='Pinned owned frame body for the bounded authoring-only neck derivative')
    parser.add_argument('--profile', type=Path, default=DEFAULT_PROFILE)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--native-root', type=Path, help='Optional separate mod data root; no records are enabled')
    args = parser.parse_args()
    if args.body_json:
        assert args.native_root is None,'JSON neck derivative does not deliver native resources'
        build_json_derivative(args.body_json,args.profile,args.output)
        return
    # Refuse an output directory containing the external source itself.
    assert not args.body.resolve().is_relative_to(args.output.resolve())
    build(args.body.resolve(), args.profile, args.output.resolve(),
          args.native_root.resolve() if args.native_root is not None else None)


if __name__ == '__main__':
    main()
