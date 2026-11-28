#!/usr/bin/env python3
"""Read-only, bounded triangle-fit review of a saved Dark Seducer T scene.

Run with Blender, for example:
  blender --background --python tools/check_dark_seducer_fit.py -- \
    --study-dir docs/assets/dark_seducer/frame_fit_v1 \
    --profile tools/body_assets/dark_seducer_frame_fit_v1.json

The only output is geometry_fit_review.json. This is a directional surface
probe, not a watertight-body collision solver or animation certification.
"""
import argparse
from collections import Counter, deque
import hashlib
import json
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from blender_dark_seducer_blockout import S
import dark_seducer_body_input_checks as body_input_checks


ROOT = Path(__file__).resolve().parents[1]
UNDERWEAR = ('Tri Chest 1', 'Tri Groin 1')
_SOURCE_CLOTH_REFERENCES = {}


def visible_skirt_body_sources(source, profile):
    """Exclude only explicitly covered original underwear, never hidden skin."""
    covered=profile['geometry']['skirt'].get('coveredSourceUnderwearParts',[])
    assert len(set(covered))==len(covered) and set(covered)<=set(UNDERWEAR)
    for part in covered:
        rows=[row for row in source if row['sourcePart']==part]
        assert len(rows)==1 and rows[0]['hiddenRender'],(part,'Covered original underwear must actually be hidden')
    # Chest 1 was always excluded. Groin 1 remains in historical coverage
    # unless explicitly replaced by the owned closed garment.
    return [row for row in source if row['sourcePart']!='Tri Chest 1' and row['sourcePart'] not in covered]


def actual_lining_row_levels():
    """Read topological rows from the real open-cylinder lining mesh."""
    name='Skirt / continuous opaque cloth'
    key=('lining_topological_rows',str(bpy.data.filepath),name)
    if key in _SOURCE_CLOTH_REFERENCES:
        return _SOURCE_CLOTH_REFERENCES[key]
    source=bpy.data.objects[name]
    incidence=Counter()
    for face in source.data.polygons:
        indices=list(face.vertices)
        incidence.update(tuple(sorted((a,b))) for a,b in zip(indices,indices[1:]+indices[:1]))
    boundary={}
    for (a,b),count in incidence.items():
        if count==1:boundary.setdefault(a,set()).add(b);boundary.setdefault(b,set()).add(a)
    assert boundary and all(len(neighbors)==2 for neighbors in boundary.values())
    pending=set(boundary);components=[]
    while pending:
        found=set();stack=[next(iter(pending))]
        while stack:
            index=stack.pop()
            if index in found:continue
            found.add(index);stack.extend(boundary[index]-found)
        pending-=found;components.append(found)
    assert len(components)==2,('Actual lining must have only waist and hem boundary loops',len(components))
    points=np.asarray([source.matrix_world@vertex.co for vertex in source.data.vertices])/S
    upper=max(components,key=lambda indices:float(points[list(indices),2].mean()))
    adjacency=[set() for _ in source.data.vertices]
    for edge in source.data.edges:
        a,b=edge.vertices;adjacency[a].add(b);adjacency[b].add(a)
    levels=np.full(len(points),-1,dtype=int);levels[list(upper)]=0;queue=deque(upper)
    while queue:
        index=queue.popleft()
        for neighbor in adjacency[index]:
            if levels[neighbor]<0:levels[neighbor]=levels[index]+1;queue.append(neighbor)
    assert np.all(levels>=0),'Disconnected actual lining surface'
    _SOURCE_CLOTH_REFERENCES[key]=levels
    return levels


def source_cloth_vertex_map(obj, reference, bones):
    """Audit actual panel facets and complete stored lining-vertex weights."""
    declaration = obj.get('sourceClothVertexMap')
    if declaration is None:
        return None, None
    assert reference == 'Skirt / continuous opaque cloth', (obj.name, reference)
    mapping = json.loads(declaration) if isinstance(declaration, str) else list(declaration)
    assert len(mapping) == len(obj.data.vertices) and all(type(index) is int for index in mapping)
    source = bpy.data.objects[reference]
    assert source.type == 'MESH' and source.get('sourceClothReference') == 'BODY'
    source_explicit=all(len(face.vertices)==3 for face in source.data.polygons)
    assert mapping and min(mapping) >= 0 and max(mapping) < len(source.data.vertices)
    assert len(set(mapping)) == len(mapping), (obj.name, 'Repeated lining vertex in panel map')
    key = ('lining_vertex_map', str(bpy.data.filepath), reference, tuple(bones))
    if key not in _SOURCE_CLOTH_REFERENCES:
        source.data.calc_loop_triangles()
        def oriented(triangle):
            triangle = tuple(int(index) for index in triangle)
            start = triangle.index(min(triangle))
            return triangle[start:] + triangle[:start]
        triangles = {oriented(face.vertices) for face in source.data.loop_triangles}
        evaluated=source.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh=evaluated.to_mesh()
        try:
            mesh.calc_loop_triangles()
            posed_triangles={oriented(face.vertices) for face in mesh.loop_triangles
                             if max(face.vertices)<len(source.data.vertices)}
        finally:
            evaluated.to_mesh_clear()
        values = np.zeros((len(source.data.vertices), len(bones)))
        lookup = {name: index for index, name in enumerate(bones)}
        palette = {group.index: group.name for group in source.vertex_groups}
        for vertex in source.data.vertices:
            for group in vertex.groups:
                values[vertex.index, lookup[palette[group.group]]] = group.weight
        _SOURCE_CLOTH_REFERENCES[key] = values, triangles, posed_triangles
    values, source_triangles, posed_source_triangles = _SOURCE_CLOTH_REFERENCES[key]
    obj.data.calc_loop_triangles()
    unmatched, examples, mapped_faces = 0, [], []
    for face in obj.data.loop_triangles:
        triangle = tuple(mapping[index] for index in face.vertices)
        start = triangle.index(min(triangle)); triangle = triangle[start:] + triangle[:start]
        mapped_faces.append(triangle)
        if triangle not in source_triangles:
            unmatched += 1
            if len(examples) < 8:
                examples.append(dict(panelTriangle=face.index, mappedSourceVertices=list(triangle)))
    explicit = all(len(face.vertices) == 3 for face in obj.data.polygons)
    duplicates = len(mapped_faces) - len(set(mapped_faces))
    evaluated=obj.evaluated_get(bpy.context.evaluated_depsgraph_get());mesh=evaluated.to_mesh()
    try:
        mesh.calc_loop_triangles();posed_target=[]
        for face in mesh.loop_triangles:
            if max(face.vertices)>=len(mapping):continue
            triangle=tuple(mapping[index] for index in face.vertices)
            start=triangle.index(min(triangle));posed_target.append(triangle[start:]+triangle[:start])
    finally:
        evaluated.to_mesh_clear()
    posed_unmatched=sum(triangle not in posed_source_triangles for triangle in posed_target)
    source_diagonal_changes=len(source_triangles-posed_source_triangles)
    passed = bool(mapped_faces) and not unmatched and not duplicates and explicit \
        and source_explicit and not posed_unmatched and not source_diagonal_changes and set(posed_target)==set(mapped_faces)
    return values[np.asarray(mapping, dtype=int)], dict(
        status='PASS exact actual lining facets and vertex map' if passed else 'FAIL lining topology correspondence',
        source=reference, mappedVertices=len(mapping), actualPanelTriangles=len(mapped_faces),
        explicitTrianglePolygons=explicit, unmatchedOrReversedSourceTriangles=unmatched,
        sourceExplicitTrianglePolygons=source_explicit,
        actualEvaluatedOuterTriangles=len(posed_target),
        actualEvaluatedUnmatchedSourceTriangles=posed_unmatched,
        sourceEvaluatedFacetDiagonalChanges=source_diagonal_changes,
        duplicateMappedTriangles=duplicates, examples=examples,
        scope='Stored and evaluated outer panel facets match the same oriented actual lining triangles, including fixed diagonals. All mapped full weights are read from actual lining vertices. No nearest-point approximation.')


def _source_reference_weights(point, reference, radius=0., power=2.):
    """Read an independently assembled triangle field, optionally regularized."""
    tree, triangles, fields = reference
    nearest = tree.find_nearest(tuple(point))
    assert nearest[0] is not None and nearest[2] is not None
    hits = tree.find_nearest_range(tuple(point), nearest[3]+radius) if radius > 0 else [nearest]
    assert hits
    ids = np.asarray([row[2] for row in hits], dtype=int)
    points = np.asarray([row[0] for row in hits]); tri = triangles[ids]
    a, b, delta = tri[:,1]-tri[:,0], tri[:,2]-tri[:,0], points-tri[:,0]
    dot = lambda x,y: np.einsum('ij,ij->i',x,y)
    d00,d01,d11,d20,d21 = dot(a,a),dot(a,b),dot(b,b),dot(delta,a),dot(delta,b)
    denominator=d00*d11-d01*d01
    # Frozen segmented BODY sources can contain effectively collinear faces.
    # They carry no defined barycentric surface; never include a singular
    # field contribution merely because a range query reports that face.
    valid=abs(denominator)>1e-14
    assert valid.any()
    denominator,d00,d01,d11,d20,d21=[value[valid] for value in (denominator,d00,d01,d11,d20,d21)]
    ids=ids[valid]
    v,w=(d11*d20-d01*d21)/denominator,(d00*d21-d01*d20)/denominator
    bary=np.maximum(0.,np.column_stack((1-v-w,v,w)));bary/=bary.sum(axis=1)[:,None]
    values=np.einsum('ni,nij->nj',bary,fields[ids])
    if radius > 0:
        distances=np.asarray([row[3] for row in hits])[valid]
        kernel=np.maximum(0.,1-(distances-nearest[3])/radius)**power
        assert kernel.sum()>0
        value=(values*kernel[:,None]).sum(axis=0)/kernel.sum()
    else:value=values[0]
    return value/value.sum()


def source_cloth_binding_review(obj, profile, body=None):
    """Independently read the declared source-derived garment weight field.

    Main cloth/belts refer to the pinned body. Outer cloth refers to actual
    stored lining vertices or triangles; querying BODY again would define a
    different field and could split the textile stack during motion.
    """
    cfg = profile['geometry']['skirt']['clothBinding']
    tolerance = float(profile['fitChecks']['sourceClothWeightTolerance'])
    assert cfg.get('mode') == 'source_surface' and 0 < tolerance < 1e-3
    binding_label=('Exact actual lining vertex/full original weights' if obj.get('sourceClothVertexMap') is not None else
                   'Nearest actual source garment-region triangle/full original weights')
    assert obj.type == 'MESH' and obj.get('sourceClothBinding') == binding_label, (obj.name,obj.get('sourceClothBinding'))
    reference = obj.get('sourceClothReference')
    assert reference in ('BODY', 'Skirt / continuous opaque cloth'), (obj.name, reference)
    if body is None:
        body_path = resolve(profile['bodyJson'])
        body_key = ('body_json', str(body_path), profile['bodyJsonSha256'])
        if body_key not in _SOURCE_CLOTH_REFERENCES:
            assert sha256(body_path) == profile['bodyJsonSha256']
            _SOURCE_CLOTH_REFERENCES[body_key] = json.loads(body_path.read_text())
        body = _SOURCE_CLOTH_REFERENCES[body_key]
    bones = tuple(body['bones'])
    bone_index = {name: index for index, name in enumerate(bones)}
    mapped_fields, mapped_review = source_cloth_vertex_map(obj, reference, bones)
    integrated = profile['geometry']['skirt'].get('tailoredDrape', {}).get('facingConstruction') == 'integrated'
    if integrated and re.fullmatch(r'Skirt / overlapping outer panel \d+', obj.name):
        assert mapped_fields is not None, (obj.name, 'Integrated panel must use actual lining-vertex correspondence')
    drape=cfg.get('drapeField')
    key = (str(bpy.data.filepath), reference, profile['bodyJsonSha256'], tuple(cfg['sourceParts']),bool(drape))
    if key not in _SOURCE_CLOTH_REFERENCES:
        triangles, fields = [], []
        if reference == 'BODY':
            source_rows = [row for row in body['meshes'] if row['name'] in cfg['sourceParts']]
            assert source_rows, 'No declared source garment body surfaces'
            for row in source_rows:
                points = np.asarray(row['vertices'], dtype=float)
                faces = np.asarray(row['faces'], dtype=int)
                weights = np.zeros((len(points), len(bones)))
                for name, entries in row['weights'].items():
                    for index, value in entries:
                        weights[index, bone_index[name]] = value
                triangles.append(points[faces]); fields.append(weights[faces])
        else:
            source = bpy.data.objects[reference]
            assert source.type == 'MESH' and source.get('sourceClothReference') == 'BODY'
            source.data.calc_loop_triangles()
            points = np.asarray([source.matrix_world @ vertex.co for vertex in source.data.vertices]) / S
            faces = np.asarray([tuple(face.vertices) for face in source.data.loop_triangles], dtype=int)
            weights = np.zeros((len(points), len(bones)))
            palette = {group.index: group.name for group in source.vertex_groups}
            for vertex in source.data.vertices:
                for group in vertex.groups:
                    weights[vertex.index, bone_index[palette[group.group]]] = group.weight
            triangles.append(points[faces]); fields.append(weights[faces])
        triangles, fields = np.concatenate(triangles), np.concatenate(fields)
        flat = triangles.reshape((-1, 3))
        faces = np.arange(len(flat)).reshape((-1, 3))
        tree = BVHTree.FromPolygons(flat.tolist(), faces.tolist(), all_triangles=True)
        halves={}
        if reference=='BODY' and drape:
            for sign in (-1,1):
                mask=triangles[:,:,0].mean(axis=1)*sign>=0
                half_tri,half_fields=triangles[mask],fields[mask]
                half_flat=half_tri.reshape((-1,3));half_faces=np.arange(len(half_flat)).reshape((-1,3))
                halves[sign]=(BVHTree.FromPolygons(half_flat.tolist(),half_faces.tolist(),all_triangles=True),half_tri,half_fields)
        _SOURCE_CLOTH_REFERENCES[key] = ((tree, triangles, fields),halves)
    source_reference,halves = _SOURCE_CLOTH_REFERENCES[key]
    palette = {group.index: group.name for group in obj.vertex_groups}
    maximum, examples, active, bad = 0., [], set(), 0
    for vertex in obj.data.vertices:
        point = np.asarray(obj.matrix_world @ vertex.co) / S
        radius=float(cfg.get('sourceSmoothingNative',0.)) if reference=='BODY' else 0.
        power=float(cfg.get('sourceSmoothingPower',2.))
        expected=mapped_fields[vertex.index].copy() if mapped_fields is not None else _source_reference_weights(point,source_reference,radius,power)
        if mapped_fields is None and reference=='BODY' and drape:
            x,y,z=point;low,high=drape['fadeZ']
            depth=float(np.clip((high-z)/(high-low),0,1));depth=depth*depth*(3-2*depth)
            half=drape['midlineHalfWidthNative'];right=float(np.clip((x+half)/(2*half),0,1));right=right*right*(3-2*right)
            if depth>0 and abs(x)<half:
                left_field=_source_reference_weights(point,halves[-1],radius,power)
                right_field=_source_reference_weights(point,halves[1],radius,power)
                expected=expected*(1-depth)+(left_field*(1-right)+right_field*right)*depth
            skirt=profile['geometry']['skirt']
            center=skirt['centerY']*np.exp(-skirt['taperRate']*max(0.,(skirt['z'][1]-z)/skirt['depthSpan']))
            length=np.hypot(x,y-center);cosine=(y-center)/length if length>0 else 0.
            low,high=drape['frontCosRange'];front=float(np.clip((cosine-low)/(high-low),0,1));front=front*front*(3-2*front)
            thighs=[bone_index['Bip01 L Thigh'],bone_index['Bip01 R Thigh']]
            total=expected[thighs].sum();minimum=drape['minimumFrontThighWeight']*depth*front
            if total<minimum:
                expected*= (1-minimum)/(1-total)
                expected[thighs[0]]=minimum*(1-right);expected[thighs[1]]=minimum*right
            total=float(expected[thighs].sum())
            maximum=1-(1-drape['maximumFrontThighWeight'])*depth*front
            if total>maximum:
                waist=expected.copy()
                if 1-total<=1e-8:
                    waist_point=point.copy();waist_point[2]=drape['waistReferenceZ']
                    # The declared reference lies above the drape fade: read
                    # the actual BODY field there, without applying a second
                    # front/Thigh adjustment or querying posed geometry.
                    assert waist_point[2]>=drape['fadeZ'][1]
                    waist=_source_reference_weights(waist_point,source_reference,radius,power)
                waist[thighs]=0.
                assert waist.sum()>1e-8
                waist/=waist.sum()
                side_weights=expected[thighs].copy()*maximum/total
                expected=waist*(1-maximum)
                expected[thighs]=side_weights
            expected/=expected.sum()
        actual = np.zeros(len(bones)); orphan = False
        for group in vertex.groups:
            name = palette[group.group]
            if name not in bone_index:
                orphan = True
            else:
                actual[bone_index[name]] = group.weight
                if group.weight: active.add(name)
        error = float(abs(actual - expected).max()); maximum = max(maximum, error)
        valid = not orphan and np.isfinite(actual).all() and np.all(actual >= 0.) \
            and abs(actual.sum()-1.) <= 1e-6 and error <= tolerance
        if not valid:
            bad += 1
            if len(examples) < profile['fitChecks']['maxExamples']:
                examples.append(dict(vertex=vertex.index, maximumFullWeightError=error,
                    actual={name:float(actual[i]) for name,i in bone_index.items() if actual[i]},
                    expected={name:float(expected[i]) for name,i in bone_index.items() if expected[i]}))
    return dict(status='PASS' if not bad and len(obj.data.vertices)
                    and (mapped_review is None or mapped_review['status'].startswith('PASS')) else 'FAIL',
        reference=reference, checkedVertices=len(obj.data.vertices), activeSourceBones=sorted(active),
        maximumFullWeightError=maximum, allowedFullWeightError=tolerance,
        failingVertices=bad, examples=examples,
        sourceSmoothingNative=cfg.get('sourceSmoothingNative',0.) if reference=='BODY' else 0.,
        declaredDrapeRegularization=drape if reference=='BODY' else None,
        actualLiningVertexMap=mapped_review,
        scope='Actual complete stored weights versus independently assembled pinned BODY triangle field with declared spatial smoothing/drape regularization, or actual stored lining vertices/triangles according to the declared correspondence. No source weights or bones modified; garment-specific regularization is explicit.')


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resolve(value):
    path = Path(value)
    return path.resolve() if path.is_absolute() else (ROOT / path).resolve()


def material_base(name):
    return re.sub(r'\.\d{3}$', '', name)


def evaluated_surface(obj, depsgraph):
    """Copy actual modifier output, including bevelled curve rims, in native units."""
    evaluated = obj.evaluated_get(depsgraph)
    data = evaluated.to_mesh()
    try:
        data.calc_loop_triangles()
        vertices = np.asarray([evaluated.matrix_world @ v.co for v in data.vertices], dtype=float) / S
        faces = np.asarray([tuple(face.vertices) for face in data.loop_triangles], dtype=int).reshape((-1, 3))
        materials = []
        one_sided = []
        for face in data.loop_triangles:
            mat = data.materials[face.material_index] if face.material_index < len(data.materials) else None
            materials.append(material_base(mat.name) if mat else None)
            one_sided.append(bool(mat and (mat.get('nativeOneSided', False) or mat.use_backface_culling)))
        triangles = vertices[faces]
        cross = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
        lengths = np.linalg.norm(cross, axis=1)
        normals = np.divide(cross, lengths[:, None], out=np.zeros_like(cross), where=lengths[:, None] > 0)
        return dict(name=obj.name, sourcePart=obj.name.split(' / ')[-1], vertices=vertices,
            faces=faces, triangles=triangles, normals=normals, areas=lengths / 2,
            materials=materials, oneSided=np.asarray(one_sided), hiddenRender=bool(obj.hide_render),
            modifiers=[dict(name=m.name, type=m.type, viewport=bool(m.show_viewport), render=bool(m.show_render)) for m in obj.modifiers])
    finally:
        evaluated.to_mesh_clear()


class SurfaceRays:
    def __init__(self, surfaces, camera_y_sign=None, materials=None, strict_on_miss=False):
        points, faces, self.receipts = [], [], []
        for surface in surfaces:
            mask = np.ones(len(surface['faces']), dtype=bool)
            if materials is not None:
                mask &= np.isin(surface['materials'], tuple(materials))
            if camera_y_sign is not None:
                mask &= ~surface['oneSided'] | (surface['normals'][:, 1] * camera_y_sign > 0)
            for index in np.flatnonzero(mask):
                start = len(points)
                points.extend(surface['triangles'][index].tolist())
                faces.append((start, start + 1, start + 2))
                self.receipts.append(dict(object=surface['name'], evaluatedTriangle=int(index)))
        if not faces:
            raise AssertionError('No evaluated faces in requested ray surface')
        self.bvh = BVHTree.FromPolygons(points, faces, all_triangles=True)
        self.strict_on_miss = strict_on_miss
        if strict_on_miss:
            # Retain original evaluated coordinates in float64. A float32 BVH
            # can miss both triangles beside a shared edge despite the ray
            # lying strictly inside one of those actual triangles.
            self.strict_triangles = np.asarray(points, dtype=np.float64).reshape((-1, 3, 3))
            self.strict_min = self.strict_triangles.min(axis=1)
            self.strict_max = self.strict_triangles.max(axis=1)
            self.strict_receipt = dict(enabled=True, rayQueries=0, bvhMisses=0,
                broadPhaseCandidates=0, fallbackHits=0, fallbackMisses=0,
                method='On BVH miss only: original triangle AABB slabs and strict float64 Moller-Trumbore; no ray jitter or expanded triangle/coverage tolerance')

    def _strict_hit(self, origin, direction):
        """Nearest positive actual-triangle hit, with inclusive exact edges.

        This optional miss path never widens barycentric or AABB bounds. A
        real opening remains a miss or exposes the farther back surface.
        """
        origin = np.asarray(origin, dtype=np.float64)
        direction = np.asarray(direction, dtype=np.float64)
        if origin.shape != (3,) or direction.shape != (3,) \
                or not np.isfinite(origin).all() or not np.isfinite(direction).all():
            return None
        length = float(np.linalg.norm(direction))
        if not np.isfinite(length) or length == 0.:
            return None
        direction = direction / length
        keep = np.isfinite(self.strict_min).all(axis=1) & np.isfinite(self.strict_max).all(axis=1)
        near = np.full(len(keep), -np.inf)
        far = np.full(len(keep), np.inf)
        for axis in range(3):
            if direction[axis] == 0.:
                keep &= (origin[axis] >= self.strict_min[:, axis]) & (origin[axis] <= self.strict_max[:, axis])
            else:
                a = (self.strict_min[:, axis] - origin[axis]) / direction[axis]
                b = (self.strict_max[:, axis] - origin[axis]) / direction[axis]
                near = np.maximum(near, np.minimum(a, b))
                far = np.minimum(far, np.maximum(a, b))
        indices = np.flatnonzero(keep & (far >= np.maximum(near, 0.)) & (far > 0.))
        self.strict_receipt['broadPhaseCandidates'] += int(len(indices))
        if not len(indices):
            return None
        triangles = self.strict_triangles[indices]
        first, second = triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
        cross = np.cross(np.broadcast_to(direction, second.shape), second)
        determinant = np.einsum('ij,ij->i', first, cross)
        nonparallel = np.isfinite(determinant) & (determinant != 0.)
        inverse = np.divide(1., determinant, out=np.zeros_like(determinant), where=nonparallel)
        delta = origin - triangles[:, 0]
        u = inverse * np.einsum('ij,ij->i', delta, cross)
        q = np.cross(delta, first)
        v = inverse * np.einsum('j,ij->i', direction, q)
        distance = inverse * np.einsum('ij,ij->i', second, q)
        accepted = nonparallel & np.isfinite(u) & np.isfinite(v) & np.isfinite(distance) \
            & (u >= 0.) & (v >= 0.) & (u + v <= 1.) & (distance > 0.)
        hits = np.flatnonzero(accepted)
        if not len(hits):
            return None
        local = int(hits[np.argmin(distance[hits])])
        index = int(indices[local]); value = float(distance[local])
        return dict(point=(origin + direction * value).tolist(), distance=value, **self.receipts[index],
            rayMethod='strictFloat64TriangleFallback',
            strictBarycentric=[float(1. - (u[local] + v[local])), float(u[local]), float(v[local])])

    def hit(self, origin, direction):
        if self.strict_on_miss:
            self.strict_receipt['rayQueries'] += 1
        point, normal, index, distance = self.bvh.ray_cast(Vector(origin), Vector(direction))
        if index is None:
            if self.strict_on_miss:
                self.strict_receipt['bvhMisses'] += 1
                hit = self._strict_hit(origin, direction)
                self.strict_receipt['fallbackHits' if hit is not None else 'fallbackMisses'] += 1
                return hit
            return None
        return dict(point=list(point), distance=float(distance), **self.receipts[index])


def bary_grid(denominator):
    assert denominator >= 3
    return np.asarray([(i / denominator, j / denominator, (denominator - i - j) / denominator)
        for i in range(1, denominator - 1) for j in range(1, denominator - i)])


def samples(surface, grid):
    for index, point in enumerate(surface['vertices']):
        yield point, dict(object=surface['name'], kind='node', vertex=index)
    for face_index, triangle in enumerate(surface['triangles']):
        for bary in grid:
            yield bary @ triangle, dict(object=surface['name'], kind='triangleInterior',
                evaluatedTriangle=face_index, barycentric=bary.tolist())


def in_roi(point, roi):
    x, y, z = point
    return (abs(x) <= roi['maxAbsX'] and roi['z'][0] <= z <= roi['z'][1]
        and ('minY' not in roi or y >= roi['minY']) and ('maxY' not in roi or y <= roi['maxY']))


def opening_review(chest, skin_rays, armor_rays, grid, roi, front, must_cover, settings):
    sign = 1 if front else -1
    direction = np.array([0., -sign, 0.])
    pad = settings['rayPadNative']
    tolerance = settings['visibilityDepthToleranceNative']
    epsilon = settings['rayEpsilonNative']
    counts = dict(selectedNodes=0, selectedTriangleInteriors=0, visibleNodes=0,
        visibleTriangleInteriors=0, hiddenOrInteriorSamples=0, failures=0)
    gaps, examples, hit_objects = [], [], {}
    for point, receipt in samples(chest, grid):
        if not in_roi(point, roi):
            continue
        if receipt['kind'] == 'triangleInterior':
            normal = chest['normals'][receipt['evaluatedTriangle']]
            if normal[1] * sign < settings['minimumNormalAxisDot']:
                continue
        counts['selectedNodes' if receipt['kind'] == 'node' else 'selectedTriangleInteriors'] += 1
        origin = point + np.array([0., sign * pad, 0.])
        body_hit = skin_rays.hit(origin, direction)
        if body_hit is None or abs(body_hit['distance'] - pad) > tolerance:
            counts['hiddenOrInteriorSamples'] += 1
            continue
        counts['visibleNodes' if receipt['kind'] == 'node' else 'visibleTriangleInteriors'] += 1
        armor_hit = armor_rays.hit(origin, direction)
        ahead = armor_hit is not None and armor_hit['distance'] < pad - epsilon
        if armor_hit:
            gap = pad - armor_hit['distance']
            gaps.append(gap)
            hit_objects[armor_hit['object']] = hit_objects.get(armor_hit['object'], 0) + 1
        failed = (not ahead) if must_cover else ahead
        if failed:
            counts['failures'] += 1
            if len(examples) < settings['maxExamples']:
                examples.append(dict(**receipt, pointNative=point.tolist(), armorHit=armor_hit,
                    aheadOfSkinNative=None if armor_hit is None else pad - armor_hit['distance']))
    nonempty = counts['visibleNodes'] > 0 and counts['visibleTriangleInteriors'] > 0
    return dict(status='PASS' if nonempty and not counts['failures'] else 'FAIL', roi=roi,
        expectation='armor in front of visible skin' if must_cover else 'visible skin opening',
        direction='front +Y' if front else 'back -Y', counts=counts,
        minimumArmorAheadOfSkinNative=min(gaps) if gaps else None,
        maximumArmorAheadOfSkinNative=max(gaps) if gaps else None,
        firstHitObjects=hit_objects, examples=examples,
        scope='Orthographic directional rays at actual nodes and triangle interiors; source caps hidden by the visible skin union are excluded')


def actual_skirt_boundary_loops(skirt):
    """Read the two legitimate source-mesh loops at evaluated outer positions."""
    obj = bpy.data.objects[skirt['name']]
    counts = Counter()
    for polygon in obj.data.polygons:
        vertices = list(polygon.vertices)
        counts.update(tuple(sorted((vertices[i], vertices[(i + 1) % len(vertices)])))
                      for i in range(len(vertices)))
    boundary = {}
    for (a, b), count in counts.items():
        if count == 1:
            boundary.setdefault(a, []).append(b)
            boundary.setdefault(b, []).append(a)
    assert boundary and all(len(neighbors) == 2 for neighbors in boundary.values()), \
        'Expected closed cloth waist/hem boundary loops'
    remaining = set(boundary)
    loops = []
    while remaining:
        first = min(remaining); loop = [first]; previous = None; current = first
        while True:
            candidates = [index for index in boundary[current] if index != previous]
            nxt = candidates[0]
            if nxt == first:
                break
            assert nxt not in loop, 'Malformed actual cloth boundary loop'
            loop.append(nxt); previous, current = current, nxt
        loops.append(loop); remaining.difference_update(loop)
    assert len(loops) == 2, ('Expected actual waist and hem', len(loops))
    count = len(obj.data.vertices)
    assert len(skirt['vertices']) == count * 2, 'Expected existing closed Solidify cloth'
    points = skirt['vertices'][:count]
    return points, loops


def measured_skirt_waist(skirt, config):
    """Read the actual upper boundary, never a copied garment-height formula."""
    points, loops = actual_skirt_boundary_loops(skirt)
    waist_ids = max(loops, key=lambda loop: float(points[loop, 2].mean()))
    waist = points[waist_ids]
    actual_origin = None
    if config.get('bodyFittedWaist'):
        actual_origin = waist[:, :2].mean(axis=0)
        angles = np.arctan2(waist[:, 0]-actual_origin[0], waist[:, 1]-actual_origin[1])
    else:
        center_y = config['centerY'] * np.exp(-config['taperRate'] * (config['z'][1] - waist[:, 2]) / config['depthSpan'])
        angles = np.arctan2(waist[:, 0], waist[:, 1] - center_y)
    order = np.argsort(angles); angles, heights = angles[order], waist[order, 2]
    assert len(angles) >= 4 and np.isfinite(waist).all()
    return dict(angles=np.r_[angles[-1] - 2 * np.pi, angles, angles[0] + 2 * np.pi],
                heights=np.r_[heights[-1], heights, heights[0]],
                actualOriginXY=actual_origin,
                receipt=dict(method='Actual source quad-boundary upper loop with evaluated outer-face positions; cyclic radial interpolation, not the generator sag formula',
                             measuredVertices=len(waist), minimumHeightNative=float(heights.min()), maximumHeightNative=float(heights.max()),
                             measuredOriginXYNative=None if actual_origin is None else actual_origin.tolist()))


def measured_skirt_hem(skirt):
    """Actual lower source loop; interior holes cannot become a hem boundary."""
    points, loops = actual_skirt_boundary_loops(skirt)
    ids = min(loops, key=lambda loop: float(points[loop, 2].mean()))
    hem = points[ids]
    assert np.isfinite(hem).all()
    return dict(points=hem, sourceVertices=ids,
        receipt=dict(method='Actual lower source boundary loop at evaluated outer-face positions; each coverage view projects its real edges onto screen X and selects the foremost camera-side edge. No generator height or global raised minimum-Z ROI.',
            measuredVertices=len(hem), minimumHeightNative=float(hem[:, 2].min()),
            maximumHeightNative=float(hem[:, 2].max()),
            belowRule='Strictly below the interpolated actual camera-side hem only; exact boundary points and every point above remain required coverage. No expanded epsilon.'))


def projected_skirt_hem(hem, point, outward):
    """Intersect actual hem segments with this ray view's screen-X plane.

    The coverage view can face front, back or either side. Choose its foremost
    real lower edge rather than the far edge seen through an exposed thigh.
    An unresolved projection never excuses a missing cloth hit.
    """
    a = hem['points']; b = np.roll(a, -1, axis=0)
    tangent = np.array([outward[1], -outward[0]])
    left = (a[:, :2] - point[:2]) @ tangent
    right = (b[:, :2] - point[:2]) @ tangent
    delta = right - left
    fraction = np.divide(-left, delta, out=np.full_like(left, np.nan), where=delta != 0.)
    indices = np.flatnonzero(np.isfinite(fraction) & (fraction >= 0.) & (fraction <= 1.))
    hits = a[indices] + (b[indices] - a[indices]) * fraction[indices, None]
    # An edge exactly within the view plane contributes its real endpoints.
    # This is exact coincidence, never an epsilon-wide silhouette allowance.
    coincident = np.flatnonzero((delta == 0.) & (left == 0.))
    if len(coincident):
        indices = np.r_[indices, coincident, coincident]
        hits = np.vstack([hits, a[coincident], b[coincident]])
    if not len(indices):
        return None
    depth = (hits[:, :2] - point[:2]) @ outward[:2]
    chosen = int(np.argmax(depth))
    if not np.isfinite(hits[chosen]).all() or depth[chosen] < 0.:
        return None
    edge = int(indices[chosen]); ids = hem['sourceVertices']
    return dict(heightNative=float(hits[chosen, 2]), pointNative=hits[chosen].tolist(),
        cameraSideDepthNative=float(depth[chosen]),
        edgeSourceVertices=[ids[edge], ids[(edge + 1) % len(ids)]])


def skirt_review(sources, skirt, body_rays, grid, profile, settings):
    skirt_rays = SurfaceRays([skirt], strict_on_miss=True)
    low, high = profile['geometry']['skirt']['z']
    z_epsilon = settings['rayEpsilonNative']
    config = profile['geometry']['skirt']
    waist = measured_skirt_waist(skirt, config) if config.get('garmentConstruction') else None
    hem = measured_skirt_hem(skirt) if config.get('garmentConstruction') else None
    tolerance = settings['visibilityDepthToleranceNative']
    results = {}
    for kind in ('node', 'triangleInterior'):
        counts = dict(selected=0, visible=0, hiddenOrInterior=0, missingClothHits=0,
            outsideCloth=0, belowWarningClearance=0)
        if waist is not None:
            counts['aboveActualWaistBoundary'] = 0
            counts['belowActualHemBoundary'] = 0
            counts['unresolvedActualHemProjection'] = 0
        gaps, examples = [], []
        for source in sources:
            for point, receipt in samples(source, grid):
                if receipt['kind'] != kind or not low + z_epsilon < point[2] < high - z_epsilon:
                    continue
                t = (high - point[2]) / config['depthSpan']
                center = np.array([0., config['centerY'] * np.exp(-config['taperRate'] * t), point[2]])
                if waist is not None and waist['actualOriginXY'] is not None:
                    center[:2] = waist['actualOriginXY']
                direction = point - center
                direction[2] = 0
                if waist is not None:
                    theta = np.arctan2(direction[0], direction[1])
                    actual_top = float(np.interp(theta, waist['angles'], waist['heights']))
                    if point[2] >= actual_top - z_epsilon:
                        counts['aboveActualWaistBoundary'] += 1
                        continue
                counts['selected'] += 1
                length = np.linalg.norm(direction)
                if length <= z_epsilon:
                    counts['hiddenOrInterior'] += 1
                    continue
                direction /= length
                if hem is not None:
                    actual_bottom = projected_skirt_hem(hem, point, direction)
                    if actual_bottom is None:
                        counts['unresolvedActualHemProjection'] += 1
                    elif point[2] < actual_bottom['heightNative']:
                        counts['belowActualHemBoundary'] += 1
                        counts['selected'] -= 1
                        continue
                origin = point + direction * settings['rayPadNative']
                body_hit = body_rays.hit(origin, -direction)
                if body_hit is None or abs(body_hit['distance'] - settings['rayPadNative']) > tolerance:
                    counts['hiddenOrInterior'] += 1
                    continue
                counts['visible'] += 1
                hit = skirt_rays.hit(origin, -direction)
                gap = None if hit is None else settings['rayPadNative'] - hit['distance']
                if hit is None:
                    counts['missingClothHits'] += 1
                else:
                    gaps.append(gap)
                    counts['outsideCloth'] += gap < -tolerance
                    counts['belowWarningClearance'] += gap < settings['skirtWarningClearanceNative']
                if (gap is None or gap < settings['skirtWarningClearanceNative']) and len(examples) < settings['maxExamples']:
                    examples.append(dict(**receipt, pointNative=point.tolist(), clothAheadNative=gap, clothHit=hit))
        results[kind] = dict(counts=counts, minimumClothAheadNative=min(gaps) if gaps else None,
            maximumClothAheadNative=max(gaps) if gaps else None, examples=examples,
            status='PASS' if counts['visible'] and not counts['missingClothHits'] and not counts['outsideCloth'] else 'FAIL')
    result = dict(status='PASS' if all(row['status'] == 'PASS' for row in results.values()) else 'FAIL',
        zNative=[low, high], warningClearanceNative=settings['skirtWarningClearanceNative'], samples=results,
        clothRayPrecision=dict(skirt_rays.strict_receipt),
        scope='Horizontal radial first hits on evaluated continuous cloth only; nodes and true interior samples on visible source-skin/retained-underwear union, excluding end hems; no signed body winding')
    if profile['geometry']['skirt'].get('coveredSourceUnderwearParts'):
        result['coveredOriginalUnderwear']=profile['geometry']['skirt']['coveredSourceUnderwearParts']
        result['scope']='Horizontal radial first hits on actual continuous cloth, testing visible source skin only. Explicitly hidden original underwear is replaced by the owned closed garment; original geometry/weights remain protected. No skin/thigh exclusion or signed body winding.'
    if waist is not None:
        result['actualWaistBoundary'] = waist['receipt']
        result['scope'] += '; authorised curved-waist opening uses its actual measured upper boundary; selected covered nodes/interiors must remain nonempty'
    if hem is not None:
        result['actualHemBoundary'] = hem['receipt']
        result['scope'] += '; actual camera-side lower hem excludes only strictly lower source samples, while holes above that real cut remain required coverage'
    return result


def metal_review(armor, profile, body, settings):
    tolerance = settings['metalBoundToleranceNative']
    result = {}
    for prefix, key in (('Forearm ', 'forearmMetal'), ('Shin ', 'shinMetal')):
        groups, vertices = [], []
        for row in armor:
            if not row['name'].startswith(prefix):
                continue
            mask = np.asarray([name in ('Metal', 'Edge') for name in row['materials']])
            ids = np.unique(row['faces'][mask])
            if len(ids):
                groups.append(dict(object=row['name'], evaluatedMetalVertices=len(ids),
                    evaluatedMetalTriangles=int(mask.sum()), modifiers=row['modifiers']))
                vertices.extend(row['vertices'][ids].tolist())
        points = np.asarray(vertices)
        assert len(points), ('No evaluated metal vertices', prefix)
        if key == 'forearmMetal':
            maximum = float(abs(points[:, 0]).max())
            limit = profile['geometry']['forearms']['maximumMetalAbsX']
            row = dict(status='PASS' if maximum <= limit + tolerance else 'FAIL',
                maximumAbsXNative=maximum, maximumAllowedAbsXNative=limit)
        else:
            limits = profile['geometry']['boots']['metalZLimits']
            actual = [float(points[:, 2].min()), float(points[:, 2].max())]
            row = dict(status='PASS' if actual[0] >= limits[0] - tolerance and actual[1] <= limits[1] + tolerance else 'FAIL',
                actualZNative=actual, allowedZNative=limits)
        result[key] = dict(**row, objects=groups)
    landmarks = {name:np.asarray(body['bones'][name]['world'])[:3, 3].tolist() for name in
        ('Bip01 R Forearm', 'Bip01 R Hand', 'Bip01 R Calf', 'Bip01 R Foot')}
    foot = next(row for row in body['meshes'] if row['name'] == 'Tri Right Foot')
    return dict(status='PASS' if all(row['status'] == 'PASS' for row in result.values()) else 'FAIL', **result,
        nativeLandmarkContext=landmarks, sourceFootPartMaximumZNative=float(np.asarray(foot['vertices'])[:, 2].max()),
        scope='Metal/Edge evaluated vertices including SOLIDIFY, BEVEL and curve rims; Foot part extends above its anatomical ankle and its bbox alone is not a footplate test')


def footwear_review(foot, skin, boots, grid, settings):
    """Probe the hidden source feet against actual owned leather footwear.

    This catches exposed toes/heel/sole when replacing the old convex lasts;
    the foot part includes the ankle join, so the leather shaft is included.
    As elsewhere, first-visible unions exclude the source's internal caps.
    """
    # Use the whole visible skin union: the retained Foot top closure is an
    # internal ankle join, not an exposed surface that needs a leather lid.
    source_rays, boot_rays = SurfaceRays(skin), SurfaceRays(boots, materials={'Leather'})
    extent = np.ptp(np.concatenate([row['vertices'] for row in skin]), axis=0)
    checks = {}
    for axis, name in enumerate(('X', 'Y', 'Z')):
        for sign in (-1, 1):
            outward = np.zeros(3); outward[axis] = sign
            # Especially for +Z, a short fixed pad can start inside the calf
            # and falsely classify the internal foot/ankle join as visible.
            pad = float(extent[axis]) + settings['rayPadNative']
            counts = dict(selectedNodes=0, selectedTriangleInteriors=0,
                visibleNodes=0, visibleTriangleInteriors=0, hiddenOrInterior=0,
                missingLeatherHits=0, sourceOutsideFootwear=0)
            gaps, examples = [], []
            for point, receipt in samples(foot, grid):
                if receipt['kind'] == 'triangleInterior' and np.dot(
                        foot['normals'][receipt['evaluatedTriangle']], outward) < settings['minimumNormalAxisDot']:
                    continue
                suffix = 'Nodes' if receipt['kind'] == 'node' else 'TriangleInteriors'
                counts['selected' + suffix] += 1
                origin = point + outward * pad
                first_skin = source_rays.hit(origin, -outward)
                if first_skin is None or abs(first_skin['distance'] - pad) > settings['visibilityDepthToleranceNative']:
                    counts['hiddenOrInterior'] += 1
                    continue
                counts['visible' + suffix] += 1
                first_boot = boot_rays.hit(origin, -outward)
                gap = None if first_boot is None else pad - first_boot['distance']
                if gap is None:
                    counts['missingLeatherHits'] += 1
                else:
                    gaps.append(gap)
                    counts['sourceOutsideFootwear'] += gap < -settings['visibilityDepthToleranceNative']
                if (gap is None or gap < -settings['visibilityDepthToleranceNative']) and len(examples) < settings['maxExamples']:
                    examples.append(dict(**receipt, pointNative=point.tolist(), footwearHit=first_boot,
                        leatherAheadOfSourceNative=gap))
            nonempty = counts['visibleNodes'] > 0 and counts['visibleTriangleInteriors'] > 0
            checks[('+' if sign > 0 else '-') + name] = dict(
                status='PASS' if nonempty and not counts['missingLeatherHits'] and not counts['sourceOutsideFootwear'] else 'FAIL',
                counts=counts, rayPadNative=pad, minimumLeatherAheadOfSourceNative=min(gaps) if gaps else None,
                maximumLeatherAheadOfSourceNative=max(gaps) if gaps else None, examples=examples)
    return dict(status='PASS' if all(row['status'] == 'PASS' for row in checks.values()) else 'FAIL',
        directionalProbes=checks, bootObjects=[row['name'] for row in boots],
        testedMaterials=['Leather'], excludedMaterials=['Metal','Edge'],
        scope='Six orthographic directions on hidden source-foot nodes/interiors against evaluated leather shoe/sole/shaft union; finite rest coverage only, not native animation or full contact certification')


def pose_cloth_review(study,profile_path):
    """Regression probes for the observed stride waist and seated-buttock leaks."""
    profile=json.loads(profile_path.read_text());body_path=resolve(profile['bodyJson'])
    body=json.loads(body_path.read_text());assert sha256(body_path)==profile['bodyJsonSha256']
    body_review=body_input_checks.review_body_input(profile,body_path,body)
    rest={row['name']:np.asarray(row['vertices'],dtype=float) for row in body['meshes']}
    rest_faces={row['name']:np.asarray(row['faces'],dtype=int) for row in body['meshes']}
    settings=profile['fitChecks'];grid=bary_grid(settings['sampleGridDenominator'])
    rois=settings['poseClothROIs'];checks=[];inputs={str(profile_path):sha256(profile_path),str(body_path):sha256(body_path)}
    for name in [body_input_checks.__file__,*body_review['protectedInputPaths']]:
        inputs[str(Path(name).resolve())]=sha256(Path(name))
    for pose in sorted({roi['pose'] for roi in rois}):
        path=study/('armor_'+pose+'_pose.blend');inputs[str(path)]=sha256(path)
        bpy.ops.wm.open_mainfile(filepath=str(path));graph=bpy.context.evaluated_depsgraph_get()
        source=[evaluated_surface(obj,graph) for obj in bpy.data.collections['Body reference'].objects if obj.type=='MESH']
        source=visible_skirt_body_sources(source,profile)
        skin=source
        cloth=[evaluated_surface(obj,graph) for obj in bpy.data.collections['Armor'].objects if obj.name=='Skirt / continuous opaque cloth']
        assert len(cloth)==1
        body_rays=SurfaceRays(skin);cloth_rays=SurfaceRays(cloth)
        body_points=np.concatenate([row['vertices'] for row in skin+cloth])
        pad=float(np.linalg.norm(body_points.max(0)-body_points.min(0)))+settings['rayPadNative']
        for roi in [row for row in rois if row['pose']==pose]:
            for outward in roi['directions']:
                outward=np.asarray(outward,dtype=float);outward/=np.linalg.norm(outward)
                counts=dict(selectedNodes=0,selectedTriangleInteriors=0,visibleNodes=0,visibleTriangleInteriors=0,
                            hiddenOrInterior=0,missingClothHits=0,sourceOutsideCloth=0)
                gaps=[];examples=[]
                for surface in source:
                    if surface['sourcePart'] not in roi['sourceParts']:continue
                    original=rest[surface['sourcePart']]
                    assert len(original)==len(surface['vertices']),('Body vertex correspondence changed',surface['name'])
                    assert np.array_equal(rest_faces[surface['sourcePart']],surface['faces']),('Body face correspondence changed',surface['name'])
                    for point,receipt in samples(surface,grid):
                        if receipt['kind']=='node':reference=original[receipt['vertex']]
                        else:
                            index=receipt['evaluatedTriangle'];reference=np.asarray(receipt['barycentric'])@original[surface['faces'][index]]
                            if np.dot(surface['normals'][index],outward)<settings['minimumNormalAxisDot']:continue
                        x,y,z=reference
                        if not (roi['restZ'][0]<=z<=roi['restZ'][1] and roi['restAbsX'][0]<=abs(x)<=roi['restAbsX'][1] and roi['restY'][0]<=y<=roi['restY'][1]):continue
                        suffix='Nodes' if receipt['kind']=='node' else 'TriangleInteriors';counts['selected'+suffix]+=1
                        origin=point+outward*pad
                        first=body_rays.hit(origin,-outward)
                        if first is None or abs(first['distance']-pad)>settings['visibilityDepthToleranceNative']:
                            counts['hiddenOrInterior']+=1;continue
                        counts['visible'+suffix]+=1
                        hit=cloth_rays.hit(origin,-outward);gap=None if hit is None else pad-hit['distance']
                        if hit is None:counts['missingClothHits']+=1
                        else:
                            gaps.append(gap)
                            if gap < -settings['visibilityDepthToleranceNative']:counts['sourceOutsideCloth']+=1
                        if (gap is None or gap < -settings['visibilityDepthToleranceNative']) and len(examples)<settings['maxExamples']:
                            examples.append(dict(**receipt,referencePointNative=reference.tolist(),posedPointNative=point.tolist(),clothAheadNative=gap,clothHit=hit))
                nonempty=counts['visibleNodes']>0 and counts['visibleTriangleInteriors']>0
                checks.append(dict(name=roi['name'],pose=pose,outward=outward.tolist(),roi=roi,rayPadNative=pad,counts=counts,
                    status='PASS' if nonempty and not counts['missingClothHits'] and not counts['sourceOutsideCloth'] else 'FAIL',
                    minimumClothAheadNative=min(gaps) if gaps else None,examples=examples))
    unchanged=all(sha256(Path(name))==digest for name,digest in inputs.items());assert unchanged
    return dict(status='PASS bounded posed-cloth ROIs' if all(row['status']=='PASS' for row in checks) else 'FAIL bounded posed-cloth ROIs',
        scope='Only the observed stride upper-front-hip and seated posterior-pelvis regions; actual stored poses, visible source nodes and triangle interiors against continuous cloth only. Not all-animation or complete contact certification.',
        bodyJsonSha256=profile['bodyJsonSha256'],bodyInputReview=body_review,checkerSha256=sha256(Path(__file__)),inputSha256=inputs,
        visibility='First source-skin union hit from beyond full evaluated body+cloth bounds; hidden/interior source caps excluded. Existing visibility tolerance/epsilon unchanged.',
        sampleGridDenominator=settings['sampleGridDenominator'],checks=checks,inputFilesUnchanged=unchanged)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--pose-only',action='store_true',help='Bounded regression probes for stride waist and seated posterior cloth')
    parser.add_argument('--pose-report',type=Path,help='Optional output path for a posed-cloth diagnostic receipt')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    study, profile_path = args.study_dir.resolve(), args.profile.resolve()
    if args.pose_only:
        result=pose_cloth_review(study,profile_path)
        output=args.pose_report.resolve() if args.pose_report else study/'pose_cloth_fit_review.json'
        output.write_text(json.dumps(result,indent=2)+'\n')
        print(json.dumps(dict(status=result['status'],output=str(output),checks=[dict(name=row['name'],pose=row['pose'],outward=row['outward'],status=row['status'],counts=row['counts']) for row in result['checks']]),indent=2))
        raise SystemExit(0 if result['status'].startswith('PASS') else 1)
    scene_path = study / 'armor_t_pose.blend'
    profile = json.loads(profile_path.read_text())
    body_path = resolve(profile['bodyJson'])
    before = dict(scene=sha256(scene_path), profile=sha256(profile_path), body=sha256(body_path))
    assert before['body'] == profile['bodyJsonSha256'], 'Declared BODY input does not match armor profile'
    body = json.loads(body_path.read_text())
    body_review=body_input_checks.review_body_input(profile,body_path,body)
    protected_paths=[Path(name).resolve() for name in [body_input_checks.__file__,*body_review['protectedInputPaths']]]
    before.update({str(path):sha256(path) for path in protected_paths})
    settings = profile['fitChecks']
    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    depsgraph = bpy.context.evaluated_depsgraph_get()
    rigs = [obj for obj in bpy.data.collections['Body reference'].objects if obj.type == 'ARMATURE']
    assert len(rigs) == 1
    maximum_pose_error = max(float(abs(np.asarray(bone.matrix) - np.asarray(bone.bone.matrix_local)).max()) for bone in rigs[0].pose.bones)
    assert maximum_pose_error <= settings['poseRestMatrixTolerance'], ('Expected saved T-pose scene', maximum_pose_error)
    source = [evaluated_surface(obj, depsgraph) for obj in bpy.data.collections['Body reference'].objects if obj.type == 'MESH']
    armor = [evaluated_surface(obj, depsgraph) for obj in bpy.data.collections['Armor'].objects if obj.type in ('MESH', 'CURVE') and not obj.hide_render]
    assert all(np.isfinite(row['vertices']).all() for row in source + armor), 'Non-finite evaluated geometry'
    chest = next(row for row in source if row['sourcePart'] == 'Tri Chest 0')
    skirt = next(row for row in armor if row['name'] == 'Skirt / continuous opaque cloth')
    skin = [row for row in source if row['sourcePart'] not in UNDERWEAR]
    opening_armor = [row for row in armor if not row['name'].startswith('Hair /')]
    cuirass = [row for row in armor if row['name'].startswith('Cuirass')]
    grid = bary_grid(settings['sampleGridDenominator'])
    skin_front, skin_back = SurfaceRays(skin, 1), SurfaceRays(skin, -1)
    checks = dict(
        chestCoverage=opening_review(chest, skin_front, SurfaceRays(cuirass, 1), grid, settings['chestROI'], True, True, settings),
        openBack=opening_review(chest, skin_back, SurfaceRays(opening_armor, -1), grid, settings['backROI'], False, False, settings),
        openAbdomen=opening_review(chest, skin_front, SurfaceRays(opening_armor, 1), grid, settings['abdomenROI'], True, False, settings))
    skirt_body=visible_skirt_body_sources(source,profile)
    skirt_sources = [row for row in skirt_body if row['sourcePart'] in ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg', 'Tri Groin 1')]
    checks['skirtDirectionalClearance'] = skirt_review(skirt_sources, skirt, SurfaceRays(skirt_body), grid, profile, settings)
    checks['evaluatedMetalBounds'] = metal_review(armor, profile, body, settings)
    foot = next(row for row in source if row['sourcePart'] == 'Tri Right Foot')
    boots = [row for row in armor if row['name'].startswith('Boot /')]
    assert boots, 'No actual owned footwear surfaces'
    checks['leatherFootwearCoverage'] = footwear_review(foot, skin, boots, grid, settings)
    after = dict(scene=sha256(scene_path), profile=sha256(profile_path), body=sha256(body_path))
    after.update({str(path):sha256(path) for path in protected_paths})
    assert before == after, 'A read-only geometry review changed an input file'
    known = ['Only the saved T-pose is measured; native/KF/animation and production collision acceptance remain UNTESTED.',
        'Finite directional node/interior grids cannot establish whole-surface or all-direction contact clearance.',
        'Source segmented-body caps and overlapping/internal samples are excluded by first-visible surface rays; no watertight-body assumption.',
        'Head/hair remain provisional. Ornament joins, all plate-layer contacts and cloth dynamics require visual/pose review.']
    if any(row['counts']['belowWarningClearance'] for row in checks['skirtDirectionalClearance']['samples'].values()):
        known.append('Some visible skirt samples have less than the configured warning clearance; see exact counts/minimums.')
    report = dict(status='PASS bounded T-pose probes' if all(row['status'] == 'PASS' for row in checks.values()) else 'FAIL bounded T-pose probes',
        scope='Read-only evaluated geometry only; UV, skin weights, shaders and frozen-body equality are independently reviewed elsewhere.',
        scene=str(scene_path), profile=str(profile_path), body=str(body_path),bodyInputReview=body_review,inputSha256=before,
        checkerSha256=sha256(Path(__file__).resolve()), sceneScaleMetersPerNativeUnit=S,
        pose=dict(maximumRestMatrixError=maximum_pose_error),
        sampleGrid=dict(denominator=settings['sampleGridDenominator'], interiorSamplesPerTriangle=len(grid)),
        evaluatedObjects=dict(body=len(source), armor=len(armor)), checks=checks, knownIssues=known,
        inputFilesUnchanged=before == after)
    output = study / 'geometry_fit_review.json'
    output.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(dict(status=report['status'], output=str(output), checks={key:row['status'] for key,row in checks.items()}), indent=2))
    if any(row['status'] != 'PASS' for row in checks.values()):
        # Keep the diagnostic receipt, but never let a failed geometry group
        # masquerade as a successful command in the build/review workflow.
        raise SystemExit(1)


if __name__ == '__main__':
    main()
