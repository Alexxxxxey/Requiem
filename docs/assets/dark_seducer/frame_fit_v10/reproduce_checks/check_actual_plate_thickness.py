#!/usr/bin/env python3
"""Read-only closed-shell and opposite-surface thickness witnesses.

Run through Blender --python with --scene, --profile and --output after --.
No renderer construction helper or generated plate-row data is imported.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# The fixed project authoring unit, independent of a plate generator's shape.
NATIVE_TO_SCENE = .0125


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    paths = [args.scene.resolve(), args.profile.resolve()]
    pins = {str(path): sha256(path) for path in paths}
    profile = json.loads(paths[1].read_text())
    nominal = profile['geometry']['skirt']['sculptedPlates']['thicknessNative']
    bpy.ops.wm.open_mainfile(filepath=str(paths[0]))
    graph = bpy.context.evaluated_depsgraph_get()
    names = [f'Hip {side} / curved leaf {tier}' for side in (-1, 1) for tier in (0, 1)]
    actual_names = sorted(obj.name for obj in bpy.data.collections['Armor'].objects
                          if obj.name.startswith('Hip ') and ' / curved leaf ' in obj.name)
    assert actual_names == sorted(names), actual_names
    rows = []
    for name in names:
        obj = bpy.data.objects[name]
        evaluated = obj.evaluated_get(graph)
        mesh = evaluated.to_mesh()
        try:
            mesh.calc_loop_triangles()
            points = np.asarray([evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]) / NATIVE_TO_SCENE
            faces = np.asarray([face.vertices[:] for face in mesh.loop_triangles])
            triangles = points[faces]
            normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
            double_area = np.linalg.norm(normals, axis=1)
            normals /= np.maximum(double_area[:, None], 1e-30)
            centers = triangles.mean(axis=1)
            radial = centers.copy(); radial[:, 2] = 0.
            radial /= np.maximum(np.linalg.norm(radial, axis=1)[:, None], 1e-30)
            incidence = Counter(tuple(sorted((int(a), int(b)))) for triangle in faces
                                for a, b in ((triangle[0], triangle[1]), (triangle[1], triangle[2]), (triangle[2], triangle[0])))
            assert incidence and all(value == 2 for value in incidence.values()), name
            tree = BVHTree.FromPolygons(points.tolist(), faces.tolist(), all_triangles=True)
            selected = np.flatnonzero((np.sum(normals * radial, axis=1) > .8)
                & (double_area > .01) & (centers[:, 2] > points[:, 2].min() + .4)
                & (centers[:, 2] < points[:, 2].max() - .4))
            assert len(selected) > 100, (name, len(selected))
            selected = selected[np.linspace(0, len(selected) - 1, min(256, len(selected))).astype(int)]
            distances, missing = [], 0
            for index in selected:
                point, normal = centers[index], normals[index]
                hit, _, _, distance = tree.ray_cast(Vector(point - normal * 1e-4), Vector(-normal), 1.)
                if hit is None:
                    missing += 1
                else:
                    distances.append(distance + 1e-4)
            assert not missing and distances and min(distances) > 0., (name, missing)
            rows.append(dict(object=name, closedMeshEdgeIncidence2=True,
                sampledOuterTriangles=len(selected), missingOppositeFace=missing,
                nominalProfileThicknessNative=nominal,
                oppositeSurfaceDistanceNative=dict(min=min(distances), median=float(np.median(distances)), max=max(distances)),
                scope='Actual outward-facing interior triangle centroids and their opposite shell faces. Finite measured distances; no inferred generator thickness or acceptance claim for bevel corners.'))
        finally:
            evaluated.to_mesh_clear()
    assert all(sha256(Path(path)) == digest for path, digest in pins.items())
    result = dict(status='PASS closed actual shells; bounded thickness measured',
        checkerSha256=sha256(Path(__file__)), inputSha256=pins, plates=rows,
        inputFilesUnchanged=True,
        scope='Four evaluated saved-mesh shells, edge-incidence closure and up to 1024 actual opposite-face probes. Thickness distribution is measured, not inferred from metadata; native delivery and other poses are not certified.')
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print('ACTUAL_PLATE_THICKNESS', result['status'], flush=True)


if __name__ == '__main__':
    main()
