"""Continuous torso/pelvis corrections for the uninstalled anatomy study.

The field acts on coordinates, including coincident skin/garment parts. It
does not choose mesh names, alter skeletal transforms, or add breast volume.
All art parameters belong to the caller's centralized study configuration.
"""
import copy

import numpy as np

from requiem_body import lobe, smoothstep


def _curve(knots, values, heights):
    """C1 piecewise cubic interpolation, with zero endpoint tangents."""
    z = np.asarray(knots, dtype=float)
    y = np.asarray(values, dtype=float)
    assert len(z) == len(y) and np.all(np.diff(z) > 0)
    h = np.diff(z)
    d = np.diff(y)/h
    m = np.r_[0., (d[:-1]+d[1:])*.5, 0.]
    for i, slope in enumerate(d):
        if slope == 0:
            m[i] = m[i+1] = 0
        else:
            if m[i]/slope < 0:
                m[i] = 0
            if m[i+1]/slope < 0:
                m[i+1] = 0
            length = (m[i]/slope)**2+(m[i+1]/slope)**2
            if length > 9:
                m[i] *= 3/np.sqrt(length)
                m[i+1] *= 3/np.sqrt(length)
    i = np.clip(np.searchsorted(z, heights)-1, 0, len(z)-2)
    t = np.clip((heights-z[i])/h[i], 0, 1)
    out = ((2*t**3-3*t*t+1)*y[i]+(t**3-2*t*t+t)*h[i]*m[i]
           +(-2*t**3+3*t*t)*y[i+1]+(t**3-t*t)*h[i]*m[i+1])
    return np.where((heights >= z[0]) & (heights <= z[-1]), out, 0.)


def torso_pelvis(points, config):
    """Fill the waist/lumbar bridge and soften the isolated gluteal peak.

    Positive Y is anterior. The two posterior lobes reduce the upper rounded
    peak and extend its lower tail into the existing upper thigh, rather than
    uniformly shrinking the pelvis. The native shoulder girdle at Z>=112,
    head ring, hands, lower legs and feet stay outside the support.
    """
    p = np.asarray(points, dtype=float)
    if not config.get('enabled', True):
        return p.copy()
    x, y, z = p.T
    ax = abs(x)
    delta = np.zeros_like(p)
    waist = config['torsoWidth']
    gain = _curve(waist['z'], waist['gain'], z)
    gain *= 1-smoothstep(*waist['lateralFade'], ax)
    delta[:, 0] = x*gain
    for shape in config['posteriorContours']:
        weight = lobe(ax, *shape['xLobe'])*lobe(z, *shape['zLobe'])
        weight *= 1-smoothstep(*shape['posteriorGate'], y)
        delta[:, 1] += shape['amount']*weight
    return p+delta


def jacobian(points, config, epsilon=0.001):
    """Numerical field derivative for the caller's normal transport/checks."""
    points = np.asarray(points, dtype=float)
    columns = []
    for axis in range(3):
        shift = np.zeros(3)
        shift[axis] = epsilon
        columns.append((torso_pelvis(points+shift, config)
                        -torso_pelvis(points-shift, config))/(2*epsilon))
    return np.stack(columns, axis=2)


def proportion_coordinates(points, config):
    """Optional final shared waist field; no pose/bone or vertical translation.

    Apply after the existing reconstructed surfaces and shoulder joint fit, so
    the front prescription cannot overwrite a later silhouette refinement.
    The bounded C1 gain acts on every coincident skin/garment coordinate alike.
    """
    p = np.asarray(points, dtype=float)
    if not config.get('enabled', False):
        return p.copy()
    waist = config['waist']
    gain = _curve(waist['z'], waist['gainX'], p[:, 2])
    gain *= 1-smoothstep(*waist['lateralFade'], abs(p[:, 0]))
    out = p.copy()
    out[:, 0] += p[:, 0]*gain
    return out


def profile_coordinates(points, config):
    """Bounded sagittal depth refinement, independent of drawing translation.

    Each region expands around its existing approximate section center. No
    forward torso displacement, rest-pose change or breast volume is implied.
    X/Z remain exact; the same field reaches coincident skin/garment points.
    """
    p = np.asarray(points, dtype=float)
    out = p.copy()
    if not config.get('enabled', False):
        return out
    for region in config['regions']:
        gain = _curve(region['z'], region['gainY'], p[:, 2])
        gain *= 1-smoothstep(*region['lateralFade'], abs(p[:, 0]))
        if 'interiorRadiusFade' in region:
            # A monotone radial Y fade protects deep crotch/cleft points;
            # both exterior poles keep the gain without a local X/Z notch.
            radius_fade = smoothstep(*region['interiorRadiusFade'],
                                     abs(p[:, 1]-region['centerY']))
            if 'interiorProtectionSideFade' in region:
                # Keep posterior gluteal skin outside anterior crotch protection.
                anterior = smoothstep(*region['interiorProtectionSideFade'],
                                      p[:, 1]-region['centerY'])
                radius_fade = 1-anterior*(1-radius_fade)
            gain *= radius_fade
        out[:, 1] += (p[:, 1]-region['centerY'])*gain
    return out


def breast_coordinates(points, config):
    """New paired anterior volumes on the reviewed ribcage, not the old mounds.

    The compact C1 footprint has a longer upper slope and a shorter rounded
    lower pole. Its height field leaves X/Z, the sternum, back and axilla
    attachments intact. The same field reaches overlapping skin/cloth points.
    """
    p = np.asarray(points, dtype=float)
    out = p.copy()
    if not config.get('enabled', False):
        return out
    x, y, z = p.T
    shape = config['volume']
    # Blend the upper/lower footprint radii smoothly across the apex height.
    transition = smoothstep(-shape['apexBlend'], shape['apexBlend'],
                            z-shape['centerZ'])
    radius_z = shape['lowerRadiusZ']+(shape['upperRadiusZ']-
                                    shape['lowerRadiusZ'])*transition
    volume = np.zeros(len(p))
    for sign in (-1, 1):
        u = (x-sign*shape['centerX'])/shape['radiusX']
        v = (z-shape['centerZ'])/radius_z
        footprint = np.maximum(0., 1-u*u-v*v)
        dome = footprint**shape['edgePower']
        dome *= 1+shape.get('apexBroadening', 0.)*(1-footprint)
        volume += shape['projection']*dome
    volume *= smoothstep(*config['anteriorFade'], y)
    out[:, 1] += volume
    return out


def finish_breast_normals(before, target, config):
    """Use actual final triangles for the new volume's smooth shading.

    Jacobian normals describe an ideal continuous field; coarse source rings
    can depart visibly from that surface at the lower pole. Angle-weighted
    geometric normals keep the authoring mesh and its shading consistent.
    Only the new volume is blended; source cap/cloth shading lanes stay apart.
    """
    shape = config.get('geometricNormals', {})
    if not shape.get('enabled', False):
        return None
    maximum = 0.
    changed_count = 0
    for old, row in zip(before['meshes'], target['meshes']):
        if row['name'] not in shape['parts']:
            continue
        p, q = np.asarray(old['vertices']), np.asarray(row['vertices'])
        blend = smoothstep(*shape['blendDepth'], np.linalg.norm(q-p, axis=1))
        if not np.any(blend > 0):
            continue
        n = np.asarray(row['normals'])
        f = np.asarray(row['faces'])
        tri = q[f]
        cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
        normal = cross/np.maximum(np.linalg.norm(cross, axis=1)[:, None], 1e-15)
        accumulated = np.zeros_like(q)
        for corner in range(3):
            a = tri[:, (corner+1)%3]-tri[:, corner]
            b = tri[:, (corner+2)%3]-tri[:, corner]
            angle = np.arccos(np.clip((a*b).sum(1)/np.maximum(
                np.linalg.norm(a, axis=1)*np.linalg.norm(b, axis=1), 1e-15), -1, 1))
            np.add.at(accumulated, f[:, corner], normal*angle[:, None])
        groups = {}
        for i, point in enumerate(np.round(q, shape['weldDecimals'])):
            groups.setdefault(tuple(point), []).append(i)
        geometric = n.copy()
        cosine = np.cos(np.radians(shape['hardSplitDegrees']))
        for ids in groups.values():
            ids = np.asarray(ids)
            for i in ids:
                if blend[i] == 0:
                    continue
                compatible = ids[n[ids]@n[i] > cosine]
                value = accumulated[compatible].sum(0)
                if np.linalg.norm(value) > 1e-12:
                    geometric[i] = value/np.linalg.norm(value)
        out = n*(1-blend[:, None])+geometric*blend[:, None]
        out /= np.maximum(np.linalg.norm(out, axis=1)[:, None], 1e-15)
        out[blend == 0] = n[blend == 0]
        angle = np.degrees(np.arccos(np.clip((out*n).sum(1), -1, 1)))
        maximum = max(maximum, float(angle.max()))
        changed_count += int((angle > .001).sum())
        row['normals'] = out.tolist()
    return {'method': 'Angle-weighted actual final triangles, compatible coincident lanes',
            'verticesAdjusted': changed_count, 'maximumAngleFromTransportedNormalsDegrees': maximum,
            'geometryWeightsOrUnchangedNormalsModified': False}


def fit_proportions(body, config, coordinates=proportion_coordinates):
    """Transport actual geometry/normals through the final authoring field.

    The determinant check applies only to this final field, not earlier surface
    reconstructions. Skin weights, skeleton/binds, topology and source metadata
    are deliberately untouched. Previous study artifacts are not overwritten.
    """
    target = copy.deepcopy(body)
    epsilon = config['validation']['derivativeEpsilon']
    minimum = float('inf')
    maximum = 0.0
    rows = {}
    for before, after in zip(body['meshes'], target['meshes']):
        p = np.asarray(before['vertices'], float)
        q = coordinates(p, config)
        j = np.empty((len(p), 3, 3))
        for axis in range(3):
            step = np.zeros(3)
            step[axis] = epsilon
            j[:, :, axis] = (coordinates(p+step, config)-
                            coordinates(p-step, config))/(2*epsilon)
        det = np.linalg.det(j)
        assert np.all(np.isfinite(det)) and det.min() > config['validation']['minimumSampledJacobian']
        delta = np.linalg.norm(q-p, axis=1)
        changed = delta > config['validation']['changedTolerance']
        normals = np.asarray(before['normals'], float)
        moved = np.linalg.solve(np.swapaxes(j, 1, 2), normals[:, :, None])[:, :, 0]
        moved /= np.maximum(np.linalg.norm(moved, axis=1)[:, None], 1e-15)
        moved[~changed] = normals[~changed]
        faces = np.asarray(before['faces'])
        old_tri, new_tri = p[faces], q[faces]
        old_cross = np.cross(old_tri[:, 1]-old_tri[:, 0], old_tri[:, 2]-old_tri[:, 0])
        new_cross = np.cross(new_tri[:, 1]-new_tri[:, 0], new_tri[:, 2]-new_tri[:, 0])
        area_ratio = np.linalg.norm(new_cross, axis=1)/np.maximum(np.linalg.norm(old_cross, axis=1), 1e-15)
        assert np.all((old_cross*new_cross).sum(1) > 0), before['name']
        assert np.all(np.linalg.norm(new_cross, axis=1) > 1e-10)
        after['vertices'], after['normals'] = q.tolist(), moved.tolist()
        minimum = min(minimum, float(det.min()))
        maximum = max(maximum, float(delta.max()))
        rows[before['name']] = {'verticesChanged': int(changed.sum()),
            'maximumDisplacementNativeUnits': float(delta.max()),
            'minimumTriangleAreaRatio': float(area_ratio.min())}
    return target, {'status': 'IMPLEMENTED / bounded field and rest-facing checks TESTED; visual/native acceptance pending',
        'minimumSampledJacobian': minimum, 'maximumDisplacementNativeUnits': maximum,
        'coordinateAxesChanged': config.get('coordinateAxesChanged', ['X']), 'skeletonWeightsUVTopologyPreserved': True,
        'scope': config.get('scope', 'Final bounded waist field only; no breast construction or joint/stance changes'),
        'parts': rows}


def _height_grid(points, grid):
    """Bilinear lookup of the frozen pre-reconstruction outer-surface chart."""
    x, z = abs(points[:, 0]), points[:, 2]
    xs, zs = np.asarray(grid['x']), np.asarray(grid['z'])
    values = np.asarray(grid['y'])
    i = np.clip(np.searchsorted(xs, x)-1, 0, len(xs)-2)
    j = np.clip(np.searchsorted(zs, z)-1, 0, len(zs)-2)
    tx = np.clip((x-xs[i])/(xs[i+1]-xs[i]), 0, 1)
    tz = np.clip((z-zs[j])/(zs[j+1]-zs[j]), 0, 1)
    return ((1-tx)*(1-tz)*values[i, j]+tx*(1-tz)*values[i+1, j]
            +(1-tx)*tz*values[i, j+1]+tx*tz*values[i+1, j+1])


def posterior_surface(points, config, return_mask=False):
    """Reconstruct the posterior glute-to-thigh height surface, not a volume warp.

    A prescribed smooth X/Z chart replaces the sharp inherited under-glute
    ramp. The frozen old outer envelope limits the operation to outer skin;
    internal closure faces do not get pulled out onto the visible surface.
    Coincident exterior points across the Groin/UpperLeg seam receive exactly
    the same target. Normals must be rebuilt geometrically after this operation;
    an invertible 3D field Jacobian is deliberately not claimed.
    """
    p = np.asarray(points, dtype=float)
    if not config.get('enabled', True):
        return (p.copy(), np.zeros(len(p))) if return_mask else p.copy()
    shape = config['target']
    x, y, z = p.T
    # First interpolate each meridian in Z, then interpolate across |X|.
    columns = np.asarray([_curve(shape['z'], row, z) for row in shape['y']])
    target = np.empty(len(p))
    for i in range(len(p)):
        target[i] = _curve(shape['x'], columns[:, i], np.asarray([abs(x[i])]))[0]
    a, b, c, d = config['lateralFade']
    mask = smoothstep(a, b, abs(x))*(1-smoothstep(c, d, abs(x)))
    a, b, c, d = config['verticalFade']
    mask *= smoothstep(a, b, z)*(1-smoothstep(c, d, z))
    mask *= 1-smoothstep(*config['posteriorGate'], y)
    old_envelope = _height_grid(p, config['originalEnvelope'])
    mask *= 1-smoothstep(*config['outerSurfaceDistanceFade'], abs(y-old_envelope))
    out = p.copy()
    out[:, 1] += mask*(target-y)
    return (out, mask) if return_mask else out


def review_posterior_surface(base, target, config):
    """Validate the actual reconstructed outer chart and shared point seams.

    Source BODY parts contain duplicate exterior triangles. Deduplicate those
    only inside this review; the geometry/topology in the output is untouched.
    The later anterior chest projection is outside the chart's vertical range.
    """
    # Reuse the same strict 2D overlap predicate as the anterior ribcage study.
    # Deferred import avoids a module-load cycle when that builder imports us.
    from build_requiem_ribcage_study import triangles_overlap

    faces, seen, duplicate_count = [], set(), 0
    matching = {}
    spread = 0.
    for before, after in zip(base['meshes'], target['meshes']):
        assert before['name'] == after['name']
        p, q = np.asarray(before['vertices']), np.asarray(after['vertices'])
        f = np.asarray(before['faces'])
        assert before['faces'] == after['faces']
        _, mask = posterior_surface(p, config, return_mask=True)
        old_cross = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
        new_cross = np.cross(q[f[:, 1]]-q[f[:, 0]], q[f[:, 2]]-q[f[:, 0]])
        full = (mask[f].min(1) > .9999) & (old_cross[:, 1] < -1e-8)
        assert np.all(new_cross[full, 1] < -1e-8), 'Folded posterior surface chart'
        for tri in q[f[full]]:
            key = tuple(sorted(tuple(v) for v in np.round(tri, 5)))
            if key in seen:
                duplicate_count += 1
                continue
            seen.add(key)
            faces.append(tri[:, [0, 2]])
        for old, new in zip(np.round(p, 5), q):
            key = tuple(old)
            if key in matching:
                spread = max(spread, float(np.max(abs(new-matching[key]))))
            else:
                matching[key] = new
    assert faces, 'Posterior surface chart has no full-core faces'
    tri = np.asarray(faces)
    lo, hi = tri.min(1), tri.max(1)
    overlaps, pairs = 0, 0
    for i in range(len(tri)):
        candidates = np.flatnonzero((np.arange(len(tri)) > i)
            & np.all(hi[i] > lo+1e-8, axis=1)
            & np.all(hi > lo[i]+1e-8, axis=1))
        for j in candidates:
            pairs += 1
            overlaps += bool(triangles_overlap(tri[i], tri[j]))
    assert overlaps == 0, 'Overlapping posterior surface chart'
    assert spread < .0001, 'Reconstruction separated coincident BODY points'
    return {'fullCoreUniquePosteriorFaces': len(tri),
            'fullCorePosteriorOrientationPreserved': True,
            'strictXZChartOverlaps': overlaps,
            'broadPhasePairs': pairs,
            'coincidentPointSpreadMaximum': spread,
            'duplicateTrianglesExcludedFromReviewOnly': duplicate_count,
            'sourceGeometryDeleted': False,
            'scope': 'Actual posterior surface projection, chart and seam checks; '
                     'not a volume-Jacobian or anatomy/animation acceptance claim'}
