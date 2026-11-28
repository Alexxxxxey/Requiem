"""Bake a fixed-contour, unfolded grid for the existing hip-plate owner.

SciPy is used offline only.  The Blender renderer consumes pinned JSON through
dark_seducer_plate_chart and has no SciPy dependency.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.optimize import minimize

from dark_seducer_plate_chart import (
    boundary_grid, chart_signed_triangle_areas, cut_definition,
    cut_definition_sha256, cut_progress, validate_chart_data,
)


def cross(a, b, c):
    u, v = b - a, c - a
    return u[..., 0] * v[..., 1] - u[..., 1] * v[..., 0]


def perimeter_indices(nr, nc):
    return ([(0, j) for j in range(nc)]
            + [(i, nc - 1) for i in range(1, nr)]
            + [(nr - 1, j) for j in range(nc - 2, -1, -1)]
            + [(i, 0) for i in range(nr - 2, 0, -1)])


def ear_triangles(poly):
    ids = list(range(len(poly)))
    triangles = []
    while len(ids) > 3:
        found = False
        for n, j in enumerate(ids):
            i, k = ids[n - 1], ids[(n + 1) % len(ids)]
            a, b, c = poly[[i, j, k]]
            area = float(cross(a, b, c))
            if area < 1e-9:
                continue
            others = np.asarray([value for value in ids if value not in (i, j, k)])
            pp = poly[others]
            u0, u1, u2 = b - a, c - a, pp - a
            u = (u2[:, 0] * u1[1] - u2[:, 1] * u1[0]) / area
            v = (u0[0] * u2[:, 1] - u0[1] * u2[:, 0]) / area
            if np.any((u >= -1e-9) & (v >= -1e-9) & (u + v <= 1. + 1e-9)):
                continue
            triangles.append([i, j, k])
            ids.remove(j)
            found = True
            break
        assert found, 'Cannot ear-triangulate the cut; check for self-intersections or duplicate boundary points'
    triangles.append(ids)
    return np.asarray(triangles)


def initial_ear_map(raw):
    """Map a convex lens into the exact cut polygon before local untangling."""
    nr, nc = raw.shape[:2]
    ring = perimeter_indices(nr, nc)
    points = np.asarray([raw[i, j] for i, j in ring])
    signed = sum(cross(points[0], points[i], points[i + 1]) for i in range(1, len(points) - 1))
    if signed < 0.:
        ring.reverse()
        points = points[::-1]
    keep = list(range(len(points)))
    again = True
    while again:
        again = False
        for n, j in enumerate(keep):
            i, k = keep[n - 1], keep[(n + 1) % len(keep)]
            if abs(float(cross(points[i], points[j], points[k]))) < 1e-8:
                keep.remove(j)
                again = True
                break
    target = points[keep]
    triangles = ear_triangles(target)
    u, v = np.linspace(-1., 1., nc), np.linspace(-1., 1., nr)
    uu, vv = np.meshgrid(u, v)
    domain = np.stack((uu * (1. + .25 * (1. - vv * vv)), vv), axis=-1)
    source = np.asarray([domain[ring[k][0], ring[k][1]] for k in keep])
    for n, start in enumerate(keep):
        end = keep[(n + 1) % len(keep)]
        index = (start + 1) % len(ring)
        while index != end:
            edge = points[end] - points[start]
            fraction = np.dot(points[index] - points[start], edge) / np.dot(edge, edge)
            i, j = ring[index]
            domain[i, j] = source[n] * (1. - fraction) + source[(n + 1) % len(source)] * fraction
            index = (index + 1) % len(ring)
    flat = domain.reshape(-1, 2)
    output, owned = np.empty_like(flat), np.zeros(len(flat), bool)
    for i, j, k in triangles:
        a, b, c = source[[i, j, k]]
        inverse = np.linalg.inv(np.stack((b - a, c - a), axis=1))
        uv = (flat - a) @ inverse.T
        mask = (uv[:, 0] >= -1e-8) & (uv[:, 1] >= -1e-8) & (uv.sum(axis=1) <= 1. + 1e-8)
        output[mask] = (target[i] + uv[mask, 0, None] * (target[j] - target[i])
                        + uv[mask, 1, None] * (target[k] - target[i]))
        owned |= mask
    assert owned.all(), ('Initial authoring map omitted grid nodes', int((~owned).sum()))
    return output.reshape(nr, nc, 2)


def untangle_fixed_boundary(initial, maximum_iterations=4000):
    nr, nc = initial.shape[:2]
    coordinates = initial.reshape(-1, 2).copy()
    reference = coordinates.copy()
    indices = np.arange(nr * nc).reshape(nr, nc)
    triangles = np.concatenate((
        np.stack((indices[:-1, :-1], indices[1:, :-1], indices[1:, 1:]), axis=-1).reshape(-1, 3),
        np.stack((indices[:-1, :-1], indices[1:, 1:], indices[:-1, 1:]), axis=-1).reshape(-1, 3)))
    interior = indices[1:-1, 1:-1].reshape(-1)
    positional_weight = 1e-4
    def objective(values, penalty, margin):
        coordinates[interior] = values.reshape(-1, 2)
        a, b, c = (coordinates[triangles[:, i]] for i in range(3))
        signed = cross(a, b, c)
        residual = np.minimum(signed - margin, 0.)
        energy = float(np.sum(residual * residual)) * penalty
        gradient = np.zeros_like(coordinates)
        derivatives = (
            np.stack((b[:, 1] - c[:, 1], c[:, 0] - b[:, 0]), axis=-1),
            np.stack((c[:, 1] - a[:, 1], a[:, 0] - c[:, 0]), axis=-1),
            np.stack((a[:, 1] - b[:, 1], b[:, 0] - a[:, 0]), axis=-1))
        for k, derivative in enumerate(derivatives):
            np.add.at(gradient, triangles[:, k], derivative * (2. * penalty * residual)[:, None])
        delta = coordinates - reference
        energy += float(np.sum(delta * delta)) * positional_weight
        gradient += delta * (2. * positional_weight)
        return energy, gradient[interior].reshape(-1)
    values = coordinates[interior].reshape(-1).copy()
    stages = []
    for penalty, margin in ((1., 1e-4), (100., 1e-4), (10000., 1e-4), (1000000., 1e-5)):
        result = minimize(lambda x: objective(x, penalty, margin), values, jac=True,
                          method='L-BFGS-B', options={'maxiter': maximum_iterations,
                          'ftol': 1e-15, 'gtol': 1e-10, 'maxcor': 20})
        values = result.x
        coordinates[interior] = values.reshape(-1, 2)
        areas = chart_signed_triangle_areas(coordinates.reshape(nr, nc, 2))
        stage = {'penalty': penalty, 'margin': margin, 'iterations': int(result.nit),
                 'minimumSignedDoubleAreaMetric': float(areas.min()),
                 'nonPositiveTriangles': int((areas <= 0.).sum())}
        stages.append(stage)
        print('CHART_UNTANGLE_STAGE', stage, flush=True)
        if np.all(areas > 0.):
            break
    assert np.all(areas > 0.), 'Unable to unfold the fixed contour; no chart may be accepted'
    return coordinates.reshape(nr, nc, 2), stages


def improve_chart_quality(initial, maximum_iterations=2000):
    """Redistribute the valid interior with a positive-area Winslow energy.

    Merely removing inversions can leave very thin, skewed triangles.  Their
    gradients are unsuitable for the existing actual surface/trim owner.
    This stage retains every contour vertex and reduces that distortion.
    """
    nr, nc = initial.shape[:2]
    coordinates = initial.reshape(-1, 2).copy()
    indices = np.arange(nr * nc).reshape(nr, nc)
    triangles = np.concatenate((
        np.stack((indices[:-1, :-1], indices[1:, :-1], indices[1:, 1:]), axis=-1).reshape(-1, 3),
        np.stack((indices[:-1, :-1], indices[1:, 1:], indices[:-1, 1:]), axis=-1).reshape(-1, 3)))
    interior = indices[1:-1, 1:-1].reshape(-1)
    def objective(values, epsilon):
        coordinates[interior] = values.reshape(-1, 2)
        a, b, c = (coordinates[triangles[:, k]] for k in range(3))
        area = cross(a, b, c)
        length = ((b - a) ** 2 + (c - b) ** 2 + (a - c) ** 2).sum(axis=1)
        smooth = np.sqrt(area * area + epsilon * epsilon)
        denominator = np.where(area >= 0., .5 * (area + smooth),
                               .5 * epsilon * epsilon / (smooth - area))
        darea = -length / (denominator * smooth)
        area_derivatives = (
            np.stack((b[:, 1] - c[:, 1], c[:, 0] - b[:, 0]), axis=-1),
            np.stack((c[:, 1] - a[:, 1], a[:, 0] - c[:, 0]), axis=-1),
            np.stack((a[:, 1] - b[:, 1], b[:, 0] - a[:, 0]), axis=-1))
        length_derivatives = (2. * (2. * a - b - c), 2. * (2. * b - a - c),
                              2. * (2. * c - a - b))
        gradient = np.zeros_like(coordinates)
        for k, (da, dl) in enumerate(zip(area_derivatives, length_derivatives)):
            np.add.at(gradient, triangles[:, k],
                      dl / denominator[:, None] + da * darea[:, None])
        return float(np.mean(length / denominator)), gradient[interior].reshape(-1) / len(area)
    values = coordinates[interior].reshape(-1).copy()
    stages = []
    for epsilon in (1e-5, 1e-6):
        result = minimize(lambda x: objective(x, epsilon), values, jac=True,
                          method='L-BFGS-B', options={'maxiter': maximum_iterations,
                          'gtol': 1e-8, 'ftol': 1e-12, 'maxcor': 30})
        values = result.x
        coordinates[interior] = values.reshape(-1, 2)
        areas = chart_signed_triangle_areas(coordinates.reshape(nr, nc, 2))
        stage = {'epsilon': epsilon, 'iterations': int(result.nit),
                 'meanTriangleLengthSquaredOverArea': float(result.fun),
                 'minimumSignedDoubleAreaMetric': float(areas.min()),
                 'nonPositiveTriangles': int((areas <= 0.).sum())}
        stages.append(stage)
        print('CHART_QUALITY_STAGE', stage, flush=True)
        assert np.isfinite(coordinates).all() and np.all(areas > 0.), 'Quality stage folded the chart'
    return coordinates.reshape(nr, nc, 2), stages


def bake_chart(profile, tier=1, angle_metric_native=10., maximum_iterations=4000,
               quality_iterations=2000):
    definition = cut_definition(profile['geometry']['skirt']['sculptedPlates'], tier)
    progress = cut_progress(definition)
    raw = boundary_grid(definition, progress)
    metric = raw.copy()
    metric[:, :, 0] *= angle_metric_native
    initial = initial_ear_map(metric)
    chart, stages = untangle_fixed_boundary(initial, maximum_iterations)
    chart, quality = improve_chart_quality(chart, quality_iterations)
    chart[:, :, 0] /= angle_metric_native
    # Restore the fixed boundary exactly after conversion back from metric.
    chart[0], chart[-1] = raw[0], raw[-1]
    chart[:, 0], chart[:, -1] = raw[:, 0], raw[:, -1]
    data = {
        'format': 'requiem-formed-plate-chart-v1',
        'sourceCutDigest': cut_definition_sha256(definition),
        'sourceCutDefinition': definition, 'progress': progress.tolist(),
        'relativeAngleZNative': chart.tolist(),
        'bake': {'method': 'Ear map from convex lens, fixed-boundary signed-area interior untangling',
                 'angleMetricNative': angle_metric_native, 'stages': stages,
                 'qualityStages': quality,
                 'scope': 'Only interior 2D chart coordinates change. Actual 3D shell, contact, motion and art review remain separate.'},
    }
    _, review = validate_chart_data(data, definition, progress)
    data['validation'] = review
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--tier', type=int, default=1)
    parser.add_argument('--angle-metric-native', type=float, default=10.)
    parser.add_argument('--maximum-iterations', type=int, default=4000)
    parser.add_argument('--quality-iterations', type=int, default=2000)
    args = parser.parse_args()
    assert args.angle_metric_native > 0. and args.maximum_iterations > 0 and args.quality_iterations > 0
    data = bake_chart(json.loads(args.profile.read_text()), args.tier,
                      args.angle_metric_native, args.maximum_iterations, args.quality_iterations)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(data, indent=2) + '\n')
    print('AUTHORED_CHART_READY', args.output,
          hashlib.sha256(args.output.read_bytes()).hexdigest(), data['validation'], flush=True)


if __name__ == '__main__':
    main()
