"""Exact native side-facet winding/shading/visibility diagnostics; no waivers."""
import hashlib
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from build_dark_seducer_blockout import export_body
from review_requiem_linen_wraps import pose_points
from test_robert_underwear import camera_facet_coverage, external_vertex_coverage, panel_support, posed_normals, ray_hits
from test_sleep_variants import sampler

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v5'
model = Path('/private/tmp/requiem-linen-v5-final/meshes/Requiem/bodies/robert_frame/im_f.nif')
model_raw = model.read_bytes()
native = export_body(model)
garments_raw = (evidence / 'garments.json').read_bytes()
panel = next(row for row in json.loads(garments_raw)['meshes'] if row.get('constructionRole') == 'pelvic_linen_shell')
cloth = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 1')
skin = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 0')
count, face_count = panel['sourceSurfaceVertexCount'], panel['outerFaceCount']
faces = np.asarray(cloth['faces'])[:face_count]
parents = np.asarray(panel['sourceSurfaceFaceIndices'])
skin_faces = np.asarray(skin['faces'])
rest_skin = np.asarray(skin['vertices'])
_, identities = np.unique(np.round(np.asarray(cloth['vertices'])[:count], 5), axis=0, return_inverse=True)
welded_faces = identities[faces]
bank = root / 'Animations/xbase_anim/requiem_bed.kf'
bank_raw = bank.read_bytes()
channels, keys, at = sampler(bank_raw)
fk = rig_fk(native['bones'])
inverse = {name: np.linalg.inv(np.asarray(row['world'])) for name, row in native['bones'].items()}
cases = [row for row in json.loads((evidence / 'actual_bed_kf.json').read_text())['poses']
         if row.get('sourceRelativeFlipsOutsideRearBridge')]


def segment_hits(start, end, candidates):
    """Broadcast one segment/many triangles or many segments/one triangle."""
    direction = end-start
    a = candidates[:, 0]
    edge1, edge2 = candidates[:, 1]-a, candidates[:, 2]-a
    p = np.cross(direction, edge2)
    det = (edge1*p).sum(1)
    safe = np.where(abs(det) > 1e-12, det, 1.)
    delta = start-a
    u = (delta*p).sum(1)/safe
    q = np.cross(delta, edge1)
    v = (q*direction).sum(1)/safe
    t = (edge2*q).sum(1)/safe
    return ((abs(det) > 1e-12) & (u > 1e-7) & (v > 1e-7)
            & (u+v < 1-1e-7) & (t > 1e-7) & (t < 1-1e-7))


def first_actor_occluders(points, direction, actor_triangles):
    result = []
    for point in points:
        nearest, part = 500., None
        for name, triangles in actor_triangles:
            a = triangles[:, 0]
            edge1, edge2 = triangles[:, 1]-a, triangles[:, 2]-a
            p = np.cross(direction, edge2)
            det = (edge1*p).sum(1)
            safe = np.where(abs(det) > 1e-10, det, 1.)
            delta = point-a
            u = (delta*p).sum(1)/safe
            q = np.cross(delta, edge1)
            v = (q*direction).sum(1)/safe
            t = (edge2*q).sum(1)/safe
            valid = (det < -1e-10) & (u >= -1e-6) & (v >= -1e-6) & (u+v <= 1+1e-6) & (t > 1e-5) & (t < nearest)
            if valid.any():
                nearest, part = float(t[valid].min()), name
        result.append({'part': part, 'distance': nearest if part else None})
    return result


results = []
for case in cases:
    stamp = case['nativeTime']
    world = fk({name: [at(name, c, stamp) for c in (0, 1)] for name in channels})
    matrices = {name: world[name] @ inverse[name] for name in inverse}
    points, skin_points = pose_points(cloth, matrices), pose_points(skin, matrices)
    support, _ = panel_support(native, panel, matrices)
    triangles = points[faces]
    normal = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
    area = np.linalg.norm(normal, axis=1)
    unit = normal/area[:, None]
    shader = posed_normals(cloth, matrices)[faces].mean(1)
    shader /= np.maximum(np.linalg.norm(shader, axis=1)[:, None], 1e-12)
    actor_triangles = [(row['name'], pose_points(row, matrices)[np.asarray(row['faces'])]) for row in native['meshes']]
    all_actor = np.concatenate([triangles for _, triangles in actor_triangles])
    all_cloth = points[np.asarray(cloth['faces'])]
    row = {'group': case['group'], 'phase': case['phase'], 'nativeTime': stamp, 'facets': []}
    for index in case['sourceRelativeFlippedOwnFaces']:
        parent = int(parents[index])
        if parent not in (413, 844):
            continue
        source = skin_points[skin_faces[parent]]
        child_source = support[faces[index]]
        source_normal = np.cross(source[1]-source[0], source[2]-source[0])
        source_child_normal = np.cross(child_source[1]-child_source[0], child_source[2]-child_source[0])
        shared = np.isin(welded_faces, welded_faces[index]).sum(1)
        adjacent = np.flatnonzero((shared == 2) & (np.arange(face_count) != index))
        candidates = np.flatnonzero(shared == 0)
        intersects = set()
        for a, b in ((0, 1), (1, 2), (2, 0)):
            hits = segment_hits(triangles[index, a], triangles[index, b], triangles[candidates])
            intersects.update(candidates[hits].tolist())
            reverse = segment_hits(triangles[candidates, a], triangles[candidates, b], triangles[index:index+1])
            intersects.update(candidates[reverse].tolist())
        source_vertices = skin_faces[parent]
        region_ids = np.flatnonzero(np.isin(skin_faces, source_vertices).any(1)).tolist()
        side = np.sign(rest_skin[source_vertices, 0].mean())
        views = {'side': [side, 0., 0.], 'side_front': [side, .6, .2],
                 'side_back': [side, -.6, .2], 'side_under': [side, 0., -.5]}
        camera_visibility = {}
        for name, axis in views.items():
            direction = matrices['Bip01 Pelvis'][:3, :3] @ np.asarray(axis)
            direction /= np.linalg.norm(direction)
            samples = np.asarray([[1/3]*3, [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]]) @ triangles[index]
            hidden = ray_hits(samples, all_actor, direction, maximum=500, front_facing=True)
            camera_visibility[name] = {'clothSamples': len(samples), 'clothVisibleSamples': int((~hidden).sum()),
                'frontWindingFacesView': bool(unit[index] @ direction > 0),
                'localSourceRegionCoverage': camera_facet_coverage(native, matrices, region_ids,
                    [[1/3]*3, [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]], axis)}
            if unit[index] @ shader[index] < 0:
                camera_visibility[name]['firstActorOccluders'] = first_actor_occluders(samples, direction, actor_triangles)
        region_triangles = skin_points[skin_faces[region_ids]]
        region_normal = np.cross(region_triangles[:, 1]-region_triangles[:, 0], region_triangles[:, 2]-region_triangles[:, 0])
        region_normal /= np.maximum(np.linalg.norm(region_normal, axis=1)[:, None], 1e-12)
        accepted, covered, hidden = external_vertex_coverage(native, matrices, region_triangles.mean(1), region_normal, all_cloth)
        facet = {'ownFace': int(index), 'sourceFace': parent,
            'sourceRestTriangle': rest_skin[source_vertices].tolist(),
            'parentPosedArea': float(np.linalg.norm(source_normal)*.5),
            'sourceChildPosedArea': float(np.linalg.norm(source_child_normal)*.5),
            'clothChildPosedArea': float(area[index]*.5),
            'sourceRelativeNormalCosine': float(unit[index] @ source_normal/np.linalg.norm(source_normal)),
            'shaderGeometricNormalCosine': float(unit[index] @ shader[index]),
            'adjacentFaces': [{'ownFace': int(j), 'sourceFace': int(parents[j]),
                               'normalCosine': float(unit[index] @ unit[j])} for j in adjacent],
            'strictNonAdjacentClothIntersections': sorted(intersects),
            'oneRingSourceFaces': region_ids, 'oneRingNormalSamples': len(accepted),
            'oneRingNormalVisibleMisses': int((~accepted).sum()),
            'oneRingNormalRawClothMisses': int((~covered).sum()),
            'oneRingNormalActorOccludedMisses': int(hidden.sum()), 'views': camera_visibility}
        row['facets'].append(facet)
    assert np.array_equal(points[:count], points[count:])
    results.append(row)
    print(json.dumps({'group': row['group'], 'phase': row['phase'], 'facets': [
        {'ownFace': f['ownFace'], 'sourceFace': f['sourceFace'], 'shaderCosine': f['shaderGeometricNormalCosine'],
         'selfIntersections': f['strictNonAdjacentClothIntersections'], 'ringNormalMisses': f['oneRingNormalVisibleMisses'],
         'views': {name: {'visibleOwn': v['clothVisibleSamples'], 'sourceMisses': v['localSourceRegionCoverage']['visibleUncoveredSamples']}
                   for name, v in f['views'].items()}} for f in row['facets']]}), flush=True)

assert model.read_bytes() == model_raw and bank.read_bytes() == bank_raw
assert (evidence / 'garments.json').read_bytes() == garments_raw
report = {'scope': __doc__+' Exact final native model, all8reported outside-region pose failures, one-ring actor-skin coverage plus4targeted sideviews. Strict triangle-edge intersection audit excludes coplanar pairs and topological neighbors; no global contact or final shading acceptance.',
    'modelSha256': hashlib.sha256(model_raw).hexdigest(), 'bankSha256': hashlib.sha256(bank_raw).hexdigest(),
    'garmentsSha256': hashlib.sha256(garments_raw).hexdigest(), 'exactCoincidentPosedPairs': True, 'poses': results}
(evidence / 'refined_side_fold_diagnostic.json').write_text(json.dumps(report, indent=2)+'\n')
