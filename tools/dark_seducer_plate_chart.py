"""Pinned authoring charts for the existing formed hip-plate grid.

This module has no Blender or SciPy dependency.  The separate offline baker
untangles the interior; runtime only verifies and consumes the fixed chart.
"""
import hashlib
import json
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parents[1]
_FILE_CACHE = {}


def get_plate_grid_shape(detail, tier, support_reference=False):
    cuts = (detail['supportReferenceTiers'] if support_reference and detail.get('supportReferenceTiers')
            else detail['tiers'])
    cut = cuts[tier]
    rows, columns = cut.get('rows', detail['rows']), cut.get('columns', detail['columns'])
    assert all(isinstance(value, int) and not isinstance(value, bool) and value >= 3
               for value in (rows, columns)), 'Plate grid dimensions must be integers of at least three'
    return rows, columns


def cut_definition(detail, tier):
    cut = detail['tiers'][tier]
    rows, columns = get_plate_grid_shape(detail, tier)
    forming = detail.get('smoothRestNesting', {}).get('tiers', [])
    trim = forming[tier].get('trimHiddenRoot') if len(forming) > tier else None
    return {
        'rows': rows, 'columns': columns,
        'endHalfAngle': detail['endHalfAngle'], 'tier': tier,
        'sideSweep': cut['sideSweep'],
        'leftBoundary': cut['leftBoundary'],
        'rightBoundary': cut['rightBoundary'],
        'freeContour': cut.get('freeContour'), 'trimHiddenRoot': trim,
    }


def cut_definition_sha256(definition):
    return hashlib.sha256(json.dumps(
        definition, sort_keys=True, separators=(',', ':'),
        allow_nan=False).encode()).hexdigest()


def cut_progress(definition):
    progress = np.linspace(0., 1., definition['rows'])
    trim = definition.get('trimHiddenRoot')
    if trim:
        start, end = trim['startProgress'], trim['unchangedAfterProgress']
        assert 0. <= start < end <= 1. and 1.5 * start < end
        u = np.clip(progress / end, 0., 1.)
        progress += start * (1. - u * u * (3. - 2. * u))
    return progress


def boundary_bezier(progress, controls):
    controls = np.asarray(controls, dtype=float)
    assert controls.ndim == 2 and controls.shape[1] == 2
    assert len(controls) >= 4 and (len(controls) - 1) % 3 == 0
    segments = (len(controls) - 1) // 3
    scaled = np.asarray(progress, dtype=float) * segments
    segment = np.minimum(np.floor(scaled).astype(int), segments - 1)
    u = scaled - segment
    i = segment * 3
    v = 1. - u
    return (controls[i] * v[:, None] ** 3
            + 3. * controls[i + 1] * v[:, None] ** 2 * u[:, None]
            + 3. * controls[i + 2] * v[:, None] * u[:, None] ** 2
            + controls[i + 3] * u[:, None] ** 3)


def boundary_grid(definition, progress=None):
    progress = cut_progress(definition) if progress is None else np.asarray(progress, float)
    assert progress.shape == (definition['rows'],)
    assert np.isfinite(progress).all() and np.all(np.diff(progress) > 0.)
    assert progress.min() >= 0. and progress.max() <= 1.
    left = boundary_bezier(progress, definition['leftBoundary'])
    right = boundary_bezier(progress, definition['rightBoundary'])
    sculpt = definition.get('freeContour')
    if sculpt:
        lo, hi = sculpt['rootFadeProgress']
        blend = np.clip((progress - lo) / (hi - lo), 0., 1.)
        blend = (blend * blend * (3. - 2. * blend))[:, None]
        left += boundary_bezier(progress, sculpt['leftDelta']) * blend
        right += boundary_bezier(progress, sculpt['rightDelta']) * blend
    cap = np.flatnonzero((progress == 0.) | (progress == 1.))
    left[cap, 0] -= definition['endHalfAngle']
    right[cap, 0] += definition['endHalfAngle']
    q = np.linspace(0., 1., definition['columns'])
    return left[:, None] * (1. - q[None, :, None]) + right[:, None] * q[None, :, None]


def chart_signed_triangle_areas(chart):
    """Twice signed area of the two existing triangles of every grid cell."""
    a, b = chart[:-1, :-1], chart[1:, :-1]
    c, d = chart[1:, 1:], chart[:-1, 1:]
    def cross(u, v):
        return u[..., 0] * v[..., 1] - u[..., 1] * v[..., 0]
    return np.stack((cross(b - a, c - a), cross(c - a, d - a)), axis=-1)


def validate_chart_data(data, definition, progress=None):
    assert data['format'] == 'requiem-formed-plate-chart-v1'
    digest = cut_definition_sha256(definition)
    assert data['sourceCutDigest'] == digest, 'Authored hip chart has a stale cut definition'
    assert data['sourceCutDefinition'] == definition, 'Authored hip chart cut metadata differs'
    expected_progress = cut_progress(definition) if progress is None else np.asarray(progress, float)
    actual_progress = np.asarray(data['progress'], float)
    assert actual_progress.shape == expected_progress.shape
    assert np.array_equal(actual_progress, expected_progress), 'Authored hip chart progress schedule differs'
    chart = np.asarray(data['relativeAngleZNative'], float)
    assert chart.shape == (definition['rows'], definition['columns'], 2)
    assert np.isfinite(chart).all(), 'Non-finite authored hip chart'
    expected = boundary_grid(definition, expected_progress)
    boundary = np.concatenate((chart[0], chart[1:, -1], chart[-1, -2::-1], chart[-2:0:-1, 0]))
    target = np.concatenate((expected[0], expected[1:, -1], expected[-1, -2::-1], expected[-2:0:-1, 0]))
    error = float(np.max(np.abs(boundary - target)))
    assert error <= 1e-10, ('Authored hip chart changed its fixed contour', error)
    areas = chart_signed_triangle_areas(chart)
    assert np.isfinite(areas).all() and np.all(areas > 0.), 'Authored hip chart has a folded or collapsed grid cell'
    return chart, {
        'sourceCutDigest': digest, 'maximumBoundaryError': error,
        'minimumSignedDoubleTriangleArea': float(areas.min()),
        'maximumSignedDoubleTriangleArea': float(areas.max()),
        'positiveTriangles': int(areas.size),
        'scope': 'Pinned finite 2D cut chart, fixed boundary and positive existing grid triangles; not 3D shell/contact/art/native acceptance',
    }


def load_authored_chart(detail, tier, progress=None):
    cut = detail['tiers'][tier]
    setting = cut['authoredChart']
    relative = Path(setting['file'])
    assert not relative.is_absolute()
    path = (ROOT / relative).resolve()
    assert path.is_relative_to(ROOT), 'Authored hip chart must remain inside the project'
    key = (str(path), setting['sha256'])
    payload = path.read_bytes()
    assert hashlib.sha256(payload).hexdigest() == setting['sha256'], 'Authored hip chart file hash differs'
    if key not in _FILE_CACHE:
        _FILE_CACHE[key] = json.loads(payload)
    definition = cut_definition(detail, tier)
    return validate_chart_data(_FILE_CACHE[key], definition, progress)
