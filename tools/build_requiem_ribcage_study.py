"""Build reproducible, uninstalled body anatomy studies.

This reconstructs the anterior torso onto independently prescribed symmetric
elliptic sections, with optional new breast and whole-form refinement. It does
not claim final anatomy, export a NIF, or install a Visuals resource. Topology/UV/bones remain source-derived; optional
shoulder fitting owns new skin weights and preserves the source as metadata.
The surface projection is intentionally not an invertible volume field.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

import numpy as np

from build_dark_seducer_blockout import export_body
from requiem_body import DEFAULT_PROFILE, ROOT, morph_body, smoothstep

DEFAULT_STUDY = ROOT / 'tools/body_assets/female_fit_ribcage_study_v1.json'


def anatomy_coordinates(points, profile):
    """Optional whole-figure art refinement shared by every source BODY part."""
    config = profile.get('wholeBody')
    out = np.asarray(points, float).copy()
    if config is None:
        return out
    from body_study_anatomy import torso_pelvis
    from body_study_legs import leg_transition
    out = torso_pelvis(out, config['torsoPelvis'])
    out = leg_transition(out, config['legs'])
    if 'shoulders' in config:
        from body_study_shoulders import shoulder_transition
        out = shoulder_transition(out, config['shoulders'])
    return out


def refine_anatomy(base, profile):
    """Transform positions/normals before the separate ribcage projection.

    This bounded coordinate field is invertible at the sampled source points;
    that statement does not apply to the subsequent surface projection.
    """
    config = profile.get('wholeBody')
    if config is None:
        return base, None
    target = copy.deepcopy(base)
    epsilon = config['validation']['derivativeEpsilon']
    determinants, parts = [], {}
    for old, new in zip(base['meshes'], target['meshes']):
        p = np.asarray(old['vertices'], float)
        q = anatomy_coordinates(p, profile)
        jac = np.empty((len(p), 3, 3))
        for axis in range(3):
            offset = np.zeros_like(p)
            offset[:, axis] = epsilon
            jac[:, :, axis] = (anatomy_coordinates(p+offset, profile)
                               - anatomy_coordinates(p-offset, profile))/(2*epsilon)
        det = np.linalg.det(jac)
        assert np.isfinite(q).all() and np.isfinite(det).all()
        assert det.min() > config['validation']['minimumSampledJacobian'], new['name']
        n = np.linalg.solve(np.swapaxes(jac, 1, 2),
                            np.asarray(old['normals'])[:, :, None])[:, :, 0]
        n /= np.maximum(np.linalg.norm(n, axis=1)[:, None], 1e-12)
        delta = np.linalg.norm(q-p, axis=1)
        new['vertices'], new['normals'] = q.tolist(), n.tolist()
        determinants.extend(det)
        parts[new['name']] = {'verticesChanged': int(np.count_nonzero(delta > 1e-8)),
                             'maximumDisplacementNativeUnits': float(delta.max())}
    return target, {'status': 'TESTED / sampled field only, not anatomical or native acceptance',
                    'minimumSampledJacobian': float(min(determinants)),
                    'parts': parts,
                    'scope': 'Whole-body refinement before anterior ribcage projection'}


def hermite(profile, key, z):
    """C1 section interpolation with a monotonicity-limited slope."""
    xs, ys = np.asarray(profile['z'], float), np.asarray(profile[key], float)
    h = np.diff(xs)
    d = np.diff(ys)/h
    m = np.r_[d[0], (d[:-1]+d[1:])*.5, d[-1]]
    for i, slope in enumerate(d):
        if slope == 0:
            m[i] = m[i+1] = 0
            continue
        if m[i]/slope < 0:
            m[i] = 0
        if m[i+1]/slope < 0:
            m[i+1] = 0
        length = (m[i]/slope)**2+(m[i+1]/slope)**2
        if length > 9:
            m[i] *= 3/np.sqrt(length)
            m[i+1] *= 3/np.sqrt(length)
    i = np.clip(np.searchsorted(xs, z)-1, 0, len(xs)-2)
    t = np.clip((z-xs[i])/h[i], 0, 1)
    return ((2*t**3-3*t*t+1)*ys[i]+(t**3-2*t*t+t)*h[i]*m[i]
            +(-2*t**3+3*t*t)*ys[i+1]+(t**3-t*t)*h[i]*m[i+1])


def surface_coordinates(points, profile):
    p = np.asarray(points, float)
    x, y, z = p.T
    w = hermite(profile, 'width', z)
    c = hermite(profile, 'sideY', z)
    a = hermite(profile, 'frontY', z)
    theta = np.arctan2(x/w, (y-c)/(a-c))
    a0, b0, c0, d0 = profile['verticalBlend']
    fa, fb = profile['frontBlendOffset']
    mask = smoothstep(a0, b0, z)*(1-smoothstep(c0, d0, z))
    mask *= smoothstep(c+fa, c+fb, y)
    mask *= 1-smoothstep(*profile['lateralRatioFade'], abs(x)/w)
    target = np.column_stack([w*np.sin(theta), c+(a-c)*np.cos(theta), z])
    return p+(target-p)*mask[:, None], mask


def analytic_normals(points, profile):
    """Exact cross(dS/dz,dS/dtheta), including section profile derivatives."""
    x, y, z = np.asarray(points).T
    w = hermite(profile, 'width', z)
    c = hermite(profile, 'sideY', z)
    a = hermite(profile, 'frontY', z)
    d = a-c
    theta = np.arctan2(x/w, (y-c)/d)
    h = profile['normalEstimation']['derivativeEpsilon']
    wp = (hermite(profile, 'width', z+h)-hermite(profile, 'width', z-h))/(2*h)
    cp = (hermite(profile, 'sideY', z+h)-hermite(profile, 'sideY', z-h))/(2*h)
    ap = (hermite(profile, 'frontY', z+h)-hermite(profile, 'frontY', z-h))/(2*h)
    sn, cs = np.sin(theta), np.cos(theta)
    n = np.column_stack([d*sn, w*cs, -w*cs*(cp+(ap-cp)*cs)-d*wp*sn**2])
    return n/np.maximum(np.linalg.norm(n, axis=1)[:, None], 1e-15)


def rebuild_normals(base, target, profile):
    """Geometric core normals and welded affected-transition normals only.

    Separate cap lanes at coincident coordinates remain separate; points outside
    the reconstruction retain their exact baseline normals.
    """
    p = np.concatenate([m['vertices'] for m in target['meshes']])
    original = np.concatenate([m['vertices'] for m in base['meshes']])
    old = np.concatenate([m['normals'] for m in base['meshes']])
    _, mask = surface_coordinates(original, profile)
    tol = profile['validation']['changedTolerance']
    changed = np.linalg.norm(p-original, axis=1) > tol
    accumulated = np.zeros_like(p)
    offset = 0
    for row in target['meshes']:
        q, f = np.asarray(row['vertices']), np.asarray(row['faces'])
        tri = q[f]
        cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
        length = np.linalg.norm(cross, axis=1)
        normal = cross/np.maximum(length[:, None], 1e-15)
        valid = (normal*old[offset+f].mean(1)).sum(1) > 0
        for corner in range(3):
            a = tri[:, (corner+1)%3]-tri[:, corner]
            b = tri[:, (corner+2)%3]-tri[:, corner]
            denominator = np.linalg.norm(a, axis=1)*np.linalg.norm(b, axis=1)
            angle = np.arccos(np.clip((a*b).sum(1)/np.maximum(denominator, 1e-15), -1, 1))
            np.add.at(accumulated, offset+f[:, corner], normal*(angle*valid)[:, None])
        offset += len(q)
    shape = profile['normalEstimation']
    cells = np.round(p/shape['positionWeldTolerance']).astype(np.int64)
    groups = {}
    for i, key in enumerate(cells):
        groups.setdefault(tuple(key), []).append(i)
    result = old.copy()
    cosine = np.cos(np.radians(shape['hardSplitDegrees']))
    for ids in groups.values():
        ids = np.asarray(ids)
        for i in ids:
            compatible = ids[old[ids]@old[i] > cosine]
            value = accumulated[compatible].sum(0)
            length = np.linalg.norm(value)
            if length > 1e-10:
                result[i] = value/length
    core = (mask >= 1-profile['validation']['geometricEpsilon']) & (old[:, 1] > 0)
    result[core] = analytic_normals(p, profile)[core]
    result[~changed] = old[~changed]
    assert np.array_equal(result[~changed], old[~changed])
    offset = 0
    for row in target['meshes']:
        count = len(row['vertices'])
        row['normals'] = result[offset:offset+count].tolist()
        offset += count
    return {'analyticCoreVertices': int(core.sum()),
            'unaffectedNormalsRetainedExactly': True,
            'method': 'analytic actual elliptic surface core; welded angleweighted affected transition'}


def cross2(a, b):
    return a[..., 0]*b[..., 1]-a[..., 1]*b[..., 0]


def triangles_overlap(a, b):
    def inside(p, tri):
        signs = np.asarray([cross2(tri[(i+1)%3]-tri[i], p-tri[i]) for i in range(3)])
        return np.all(signs > 1e-8) or np.all(signs < -1e-8)
    for i in range(3):
        for j in range(3):
            u, v, w, x = a[i], a[(i+1)%3], b[j], b[(j+1)%3]
            if (cross2(v-u, w-u)*cross2(v-u, x-u) < -1e-12
                    and cross2(x-w, u-w)*cross2(x-w, v-w) < -1e-12):
                return True
    return any(inside(p, b) for p in a) or any(inside(p, a) for p in b)


def review_geometry(source, base, target, profile):
    report = {'meshes': {}, 'topologyUVWeightsBonesPreserved': True,
              'topologyUVBonesPreserved': True, 'sourceWeightsPreserved': True}
    assert source['bones'] == target['bones']
    unchanged_normals = True
    for src, before, after in zip(source['meshes'], base['meshes'], target['meshes']):
        for key in ('faces', 'uv', 'nativeLayout'):
            assert src[key] == after[key], (src['name'], key)
        assert src['weights'] == after.get('sourceWeights', after['weights']), (src['name'], 'sourceWeights')
        if src['weights'] != after['weights']:
            report['topologyUVWeightsBonesPreserved'] = False
            report['sourceWeightsPreserved'] = False
        assert src['vertices'] == after['sourceVertices']
        p, q = np.asarray(before['vertices']), np.asarray(after['vertices'])
        f = np.asarray(after['faces'])
        delta = np.linalg.norm(q-p, axis=1)
        changed = delta > profile['validation']['changedTolerance']
        old_cross = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
        new_cross = np.cross(q[f[:, 1]]-q[f[:, 0]], q[f[:, 2]]-q[f[:, 0]])
        old_area, new_area = np.linalg.norm(old_cross, axis=1), np.linalg.norm(new_cross, axis=1)
        affected = np.any(changed[f], axis=1)
        assert np.all(new_area > profile['validation']['triangleAreaTolerance'])
        unchanged_normals &= np.array_equal(np.asarray(before['normals'])[~changed], np.asarray(after['normals'])[~changed])
        report['meshes'][src['name']] = {
            'verticesChangedFromNonChestBase': int(changed.sum()),
            'maximumDisplacementNativeUnits': float(delta.max()),
            'minimumAffectedTriangleAreaRatio': float((new_area/old_area)[affected].min()) if affected.any() else 1.0}
    old = next(m for m in base['meshes'] if m['name'] == 'Tri Chest 0')
    new = next(m for m in target['meshes'] if m['name'] == 'Tri Chest 0')
    p, q, f = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(new['faces'])
    _, mask = surface_coordinates(p, profile)
    core = mask >= 1-profile['validation']['geometricEpsilon']
    chosen = np.all(core[f], axis=1)
    z = q[:, 2]
    w, c, a = [hermite(profile, key, z) for key in ('width', 'sideY', 'frontY')]
    theta = np.arctan2(q[:, 0]/w, (q[:, 1]-c)/(a-c))
    tri = np.column_stack([theta, z])[f[chosen]]
    signed = cross2(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    assert np.all(signed < -profile['validation']['geometricEpsilon']), 'Folded surface chart'
    lo, hi = tri.min(1), tri.max(1)
    pairs, overlaps = 0, 0
    for i in range(len(tri)):
        ids = np.flatnonzero(np.all(hi[i] > lo+1e-9, axis=1) & np.all(hi > lo[i]+1e-9, axis=1) & (np.arange(len(tri)) > i))
        for j in ids:
            pairs += 1
            overlaps += bool(triangles_overlap(tri[i], tri[j]))
    assert overlaps == 0, 'Overlapping surface chart'
    centroid = q[f[chosen]].mean(1)
    x, y, z = centroid.T
    w, c, a = [hermite(profile, key, z) for key in ('width', 'sideY', 'frontY')]
    implicit = (x/w)**2+((y-c)/(a-c))**2-1
    distance = abs(implicit)/np.sqrt((2*x/w**2)**2+(2*(y-c)/(a-c)**2)**2)
    region = q[core & (q[:, 1] > 4)]
    left, right = region[region[:, 0] < 0].copy(), region[region[:, 0] >= 0]
    left[:, 0] *= -1
    symmetry = float(np.linalg.norm(right[None]-left[:, None], axis=2).min(1).max())
    assert symmetry < profile['validation']['mirrorMatchTolerance']
    all_before = np.concatenate([m['vertices'] for m in base['meshes']])
    all_after = np.concatenate([m['vertices'] for m in target['meshes']])
    groups = {}
    for i, point in enumerate(np.round(all_before, 5)):
        groups.setdefault(tuple(point), []).append(i)
    seam_spread = max((float(np.ptp(all_after[ids], axis=0).max())
                       for ids in groups.values() if len(ids) > 1), default=0.0)
    assert seam_spread < profile['validation']['seamSpreadTolerance']
    report['coincidentSourceSeamSpreadMaximum'] = seam_spread
    report.update(unaffectedNormalsRetainedExactly=bool(unchanged_normals),
                  fullCoreTriangles=int(chosen.sum()), strictChartOverlaps=overlaps,
                  broadPhaseChartPairs=pairs, anteriorMirroredVertexError=symmetry,
                  centroidEllipseDeviationNativeUnits={'maximum': float(distance.max()), 'p95': float(np.quantile(distance, .95)), 'median': float(np.median(distance))},
                  status='TESTED / static geometry checks only; visual acceptance and native animation UNTESTED',
                  fieldJacobian='Not applicable to surface reconstruction; normal-direction volume is deliberately projected',
                  installedGameModified=False, nativeResourcesWritten=False)
    return report


def guard_output(output, source):
    output, source = output.resolve(), source.resolve()
    live = ROOT/'docs/assets/bodies/female_fit_v1'
    assert not output.is_relative_to(ROOT/'optional'), 'Study cannot write delivered mod resources'
    assert not output.is_relative_to(ROOT/'tools'), 'Study cannot overwrite authoring tools'
    assert not output.is_relative_to(source.parent), 'External source dependencies are read-only'
    if output.is_relative_to(live):
        assert output != live and output.relative_to(live).parts[0] in ('ribcage_study', 'anatomy_study_v2', 'shoulder_study_v3', 'proportion_study_v4', 'profile_study_v5', 'pelvis_study_v6', 'form_study_v7'), 'Use a separate study artifact directory'
    return output


def build(source_path, base_profile, profile):
    source = export_body(source_path)
    clean = copy.deepcopy(base_profile)
    for section, overrides in profile['baseOverrides'].items():
        if isinstance(clean[section], dict):
            clean[section].update(overrides)
        else:
            # Owned study overrides can refine a landmark list without editing
            # the source/base profile or changing earlier study recipes.
            clean[section] = copy.deepcopy(overrides)
    non_chest_base = morph_body(source, clean)
    base, anatomy_review = refine_anatomy(non_chest_base, profile)
    target = copy.deepcopy(base)
    posterior_review = None
    posterior = profile.get('wholeBody', {}).get('posteriorSurface')
    if posterior is not None:
        from body_study_anatomy import posterior_surface
        parts = {}
        for row in target['meshes']:
            old = np.asarray(row['vertices'])
            points, mask = posterior_surface(old, posterior, return_mask=True)
            delta = np.linalg.norm(points-old, axis=1)
            row['vertices'] = points.tolist()
            parts[row['name']] = {'verticesChanged': int(np.count_nonzero(delta > 1e-8)),
                                 'maximumDisplacementNativeUnits': float(delta.max()),
                                 'fullSurfaceCoreVertices': int(np.count_nonzero(mask > 1-1e-8))}
        posterior_review = {'method': 'Shared prescribed posterior surface with exterior-envelope gate',
                            'parts': parts, 'scope': 'Surface reconstruction; no volume-field Jacobian claim'}
    for row in target['meshes']:
        row['vertices'] = surface_coordinates(row['vertices'], profile)[0].tolist()
    normal_review = rebuild_normals(base, target, profile)
    joint_review = None
    if profile.get('jointFit', {}).get('enabled', False):
        from body_study_shoulders import fit_shoulder_joints
        target, joint_review = fit_shoulder_joints(target, profile['jointFit'])
    review = review_geometry(source, base, target, profile)
    if posterior is not None:
        from body_study_anatomy import review_posterior_surface
        review['posteriorSurfaceValidation'] = review_posterior_surface(base, target, posterior)
    proportion_review = None
    if profile.get('proportionFit', {}).get('enabled', False):
        from body_study_anatomy import fit_proportions
        target, proportion_review = fit_proportions(target, profile['proportionFit'])
        review['surfaceReviewScope'] = 'Reconstruction/joint metrics above are measured before the separately validated final proportion field'
        review['proportionFit'] = proportion_review
    profile_review = None
    if profile.get('profileFit', {}).get('enabled', False):
        from body_study_anatomy import fit_proportions, profile_coordinates
        target, profile_review = fit_proportions(target, profile['profileFit'], profile_coordinates)
        review['profileFit'] = profile_review
    breast_review = None
    if profile.get('breastFit', {}).get('enabled', False):
        from body_study_anatomy import fit_proportions, breast_coordinates, finish_breast_normals
        before_breast = target
        target, breast_review = fit_proportions(target, profile['breastFit'], breast_coordinates)
        normal_finish = finish_breast_normals(before_breast, target, profile['breastFit'])
        if normal_finish is not None:
            breast_review['normalFinish'] = normal_finish
        review['breastFit'] = breast_review
        review['surfaceReviewScope'] = 'Anterior/posterior reconstruction and joint metrics precede the separately reviewed final waist/profile/breast/knee fields'
    knee_review = None
    if profile.get('kneeFit', {}).get('enabled', False):
        from body_study_anatomy import fit_proportions
        from body_study_legs import knee_coordinates
        target, knee_review = fit_proportions(target, profile['kneeFit'], knee_coordinates)
        review['kneeFit'] = knee_review
    leg_joint_review = None
    if profile.get('legJointFit', {}).get('enabled', False):
        from body_study_legs import fit_knee_joints
        target, leg_joint_review = fit_knee_joints(target, profile['legJointFit'])
        review['legJointFit'] = leg_joint_review
    digest = lambda p: hashlib.sha256(json.dumps(p, sort_keys=True).encode()).hexdigest()
    marker = {'stage': 'ribcage-only-study', 'production': False, 'nativeInstalled': False,
              'geometry': 'independently prescribed symmetric elliptic anterior sections; no breast mounds',
              'sourceSha256': source['sha256'], 'baseProfileSha256': digest(base_profile),
              'effectiveNonChestBaseProfileSha256': digest(clean), 'studyProfileSha256': digest(profile),
              'normalRevision': 2, 'normalEstimation': normal_review,
              'studyRenderDirectGeometry': True, 'finalBreastCreated': False}
    if anatomy_review is not None:
        marker['stage'] = 'whole-body-anatomy-study'
        marker['wholeBodyRefinement'] = anatomy_review
        review['wholeBodyRefinement'] = anatomy_review
    if posterior_review is not None:
        marker['posteriorReconstruction'] = posterior_review
        review['posteriorReconstruction'] = posterior_review
    if joint_review is not None:
        marker['stage'] = 'shoulder-joint-study'
        marker['shoulderJointFit'] = joint_review
        review['shoulderJointFit'] = joint_review
    if proportion_review is not None:
        marker['stage'] = 'proportion-study'
        marker['proportionFit'] = proportion_review
    if profile_review is not None:
        marker['stage'] = 'profile-study'
        marker['profileFit'] = profile_review
    if breast_review is not None:
        marker['stage'] = 'whole-figure-form-study'
        marker['geometry'] = 'reviewed ribcage with new paired smooth anterior volumes; whole-body form review'
        marker['breastVolumeCreated'] = True
        marker['finalBreastCreated'] = False
        marker['breastFit'] = breast_review
        if breast_review.get('normalFinish'):
            marker['normalRevision'] = 3
    if knee_review is not None:
        marker['stage'] = 'whole-figure-form-study'
        marker['kneeFit'] = knee_review
    if leg_joint_review is not None:
        marker['stage'] = 'whole-figure-form-study'
        marker['legJointFit'] = leg_joint_review
    # morph_body metrics certify only the non-chest baseline. Keep them under
    # an explicit label rather than imply an invertible final surface field.
    marker['nonChestBaseMetrics'] = {key: target['bodyAsset'].pop(key) for key in
        ('movedVerticesByPart', 'maxDisplacementNativeUnits',
         'minimumFieldJacobianDeterminant', 'surfaceNormals')}
    target['bodyAsset']['id'] = profile['id']
    target['bodyAsset']['status'] = 'STUDY / not a delivered native resource'
    if not review['sourceWeightsPreserved']:
        target['bodyAsset']['unchanged'].remove('skin weights')
        target['bodyAsset']['nativeWeightExport'] = 'UNIMPLEMENTED / native_copy refuses to discard owned joint weights'
    target['bodyAsset']['ribcageStudy'] = marker
    review['provenance'] = marker
    return target, review


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True, help='Read-only Robert female body NIF')
    parser.add_argument('--base-profile', type=Path, default=DEFAULT_PROFILE)
    parser.add_argument('--profile', type=Path, default=DEFAULT_STUDY)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--disable-stage', action='append', default=[],
                        choices=('kneeFit', 'legJointFit'),
                        help='Generate an explicitly labelled authoring diagnostic with selected final joint stages disabled')
    args = parser.parse_args()
    output = guard_output(args.output, args.source)
    base_profile = json.loads(args.base_profile.read_text())
    profile = json.loads(args.profile.read_text())
    if args.disable_stage:
        for stage in args.disable_stage:
            assert stage in profile, ('Missing diagnostic stage', stage)
            profile[stage]['enabled'] = False
        profile['diagnosticStagesDisabled'] = args.disable_stage
    body, review = build(args.source, base_profile, profile)
    output.mkdir(parents=True, exist_ok=True)
    for name, value in [('body.json', body), ('profile.json', profile), ('geometry_review.json', review)]:
        (output/name).write_text(json.dumps(value, indent=2 if name != 'body.json' else None)+'\n')
    label = 'Whole-body form study' if profile.get('breastFit', {}).get('enabled', False) else 'Ribcage study only'
    print(label+':', output, '; static geometry checks passed; native not installed')


if __name__ == '__main__':
    main()
