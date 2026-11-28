"""Inspect rear bridge facets where frozen skin folds face another direction."""
import hashlib
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from build_dark_seducer_blockout import export_body
from review_requiem_linen_wraps import pose_points
from test_robert_underwear import camera_facet_coverage, external_vertex_coverage, posed_normals, ray_hits
from test_sleep_variants import sampler

root = Path.cwd()
evidence = root / 'docs/assets/bodies/female_fit_v1/robert_compact_linen_v5'
model = Path('/private/tmp/requiem-linen-v5-stage/meshes/Requiem/bodies/robert_frame/im_f.nif')
raw_model = model.read_bytes()
native = export_body(model)
garments = json.loads((evidence / 'garments.json').read_text())
panel = next(row for row in garments['meshes'] if row.get('constructionRole') == 'pelvic_linen_shell')
cloth = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 1')
skin = next(row for row in native['meshes'] if row['name'] == 'Tri Groin 0')
bank = root / 'Animations/xbase_anim/requiem_bed.kf'
raw_bank = bank.read_bytes()
channels, keys, at = sampler(raw_bank)
stamp = keys['requiembedsouth: start']+149/30
fk = rig_fk(native['bones'])
world = fk({name: [at(name, c, stamp) for c in (0, 1)] for name in channels})
matrices = {name: world[name] @ np.linalg.inv(np.asarray(row['world'])) for name, row in native['bones'].items()}
points, skin_points = pose_points(cloth, matrices), pose_points(skin, matrices)
count, face_count = panel['sourceSurfaceVertexCount'], panel['outerFaceCount']
faces = np.asarray(cloth['faces'])[:face_count]
triangles = points[faces]
skin_faces = np.asarray(skin['faces'])
parents = np.asarray(panel['sourceSurfaceFaceIndices'])
source_triangles = skin_points[skin_faces[parents]]
normal = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
source_normal = np.cross(source_triangles[:, 1]-source_triangles[:, 0], source_triangles[:, 2]-source_triangles[:, 0])
area = np.linalg.norm(normal, axis=1)
source_area = np.linalg.norm(source_normal, axis=1)
cosine = np.einsum('ij,ij->i', normal, source_normal)/(area*source_area)
bad = np.flatnonzero(cosine < 0)
unit_normal = normal/area[:, None]
shader = posed_normals(cloth, matrices)[faces].mean(1)
shader /= np.maximum(np.linalg.norm(shader, axis=1)[:, None], 1e-12)
posterior = -matrices['Bip01 Pelvis'][:3, 1]
posterior /= np.linalg.norm(posterior)
_, identities = np.unique(np.round(np.asarray(cloth['vertices'])[:count], 5), axis=0, return_inverse=True)
welded_faces = identities[faces]


def segment_hits(start, end, candidates):
    """Strict interior segment/triangle intersections, excluding coplanarity."""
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
    return (abs(det) > 1e-12) & (u > 1e-7) & (v > 1e-7) & (u+v < 1-1e-7) & (t > 1e-7) & (t < 1-1e-7)


all_cloth = points[np.asarray(cloth['faces'])]
all_actor = np.concatenate([pose_points(row, matrices)[np.asarray(row['faces'])] for row in native['meshes']])
views = {'back': [0., -1., 0.], 'rear_right': [.55, -.8, .2], 'rear_left': [-.55, -.8, .2]}
results = []
for index in bad:
    shared = np.isin(welded_faces, welded_faces[index]).sum(1)
    adjacent = np.flatnonzero((shared == 2) & (np.arange(face_count) != index))
    candidates = np.flatnonzero(shared == 0)
    intersects = set()
    for a, b in ((0, 1), (1, 2), (2, 0)):
        hit = segment_hits(triangles[index, a], triangles[index, b], triangles[candidates])
        intersects.update(candidates[hit].tolist())
        for candidate in candidates:
            if segment_hits(triangles[candidate, a], triangles[candidate, b], triangles[index:index+1])[0]:
                intersects.add(int(candidate))
    camera_visibility = {}
    centre = triangles[index].mean(0)[None]
    for name, axis in views.items():
        direction = matrices['Bip01 Pelvis'][:3, :3] @ np.asarray(axis)
        direction /= np.linalg.norm(direction)
        camera_visibility[name] = {'centroidOccludedByActualActor': bool(ray_hits(centre, all_actor, direction, maximum=500, front_facing=True)[0]),
            'frontWindingFacesView': bool(unit_normal[index] @ direction > 0)}
    results.append({'ownFace': int(index), 'sourceFace': int(parents[index]),
        'sourceRestCentre': np.asarray(skin['vertices'])[skin_faces[parents[index]]].mean(0).tolist(),
        'sourcePosedDoubleArea': float(source_area[index]), 'clothPosedDoubleArea': float(area[index]),
        'sourcePosedArea': float(source_area[index]*.5), 'clothPosedArea': float(area[index]*.5),
        'sourceRelativeNormalCosine': float(cosine[index]),
        'clothGeometricNormalDotPosterior': float(unit_normal[index] @ posterior),
        'clothGeometricVsNativeShaderNormalCosine': float(unit_normal[index] @ shader[index]),
        'adjacentFaces': [{'ownFace': int(j), 'sourceFace': int(parents[j]),
                           'normalCosine': float(unit_normal[index] @ unit_normal[j])} for j in adjacent],
        'strictNonAdjacentClothIntersections': sorted(intersects), 'centroidCameraVisibility': camera_visibility})

rest_centres = np.asarray(skin['vertices'])[skin_faces].mean(1)
rear_ids = np.flatnonzero((abs(rest_centres[:, 0]) < 3.75) & (rest_centres[:, 1] < -4.)
                         & (rest_centres[:, 2] > 72.) & (rest_centres[:, 2] < 81.))
rear_triangles = skin_points[skin_faces[rear_ids]]
rear_normals = np.cross(rear_triangles[:, 1]-rear_triangles[:, 0], rear_triangles[:, 2]-rear_triangles[:, 0])
rear_normals /= np.maximum(np.linalg.norm(rear_normals, axis=1)[:, None], 1e-12)
accepted, covered, hidden = external_vertex_coverage(native, matrices, rear_triangles.mean(1), rear_normals, all_cloth)
camera_coverage = {name: camera_facet_coverage(native, matrices, rear_ids.tolist(),
    [[1/3]*3, [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]], axis) for name, axis in views.items()}
assert np.array_equal(points[:count], points[count:])
assert np.array_equal(np.asarray(cloth['faces'])[face_count:], faces[:, ::-1]+count)
assert model.read_bytes() == raw_model and bank.read_bytes() == raw_bank
report = {'scope': __doc__+' Actual final native positions/weights and actual bedKF; bounded selected rear facets, no global mesh/contact or final art assertion.',
    'modelSha256': hashlib.sha256(raw_model).hexdigest(), 'bankSha256': hashlib.sha256(raw_bank).hexdigest(),
    'group': 'requiembedsouth', 'secondsFromStart': 149/30, 'facets': results,
    'exactCoincidentPairedPosedCoordinates': True, 'exactOppositeNativeFaceWinding': True,
    'rearNormalSamples': len(accepted), 'rearNormalVisibleMisses': int((~accepted).sum()),
    'rearNormalRawClothMisses': int((~covered).sum()), 'rearNormalActorOccludedMisses': int(hidden.sum()),
    'rearCameraCoverage': camera_coverage}
(evidence / 'rear_fold_diagnostic.json').write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report, indent=2))
