"""Reproduce this cut through the existing offline untangle/quality owner."""
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'tools'))
from dark_seducer_plate_chart import (
    boundary_grid, chart_signed_triangle_areas, cut_definition,
    cut_definition_sha256, cut_progress, validate_chart_data,
)
from bake_dark_seducer_plate_chart import untangle_fixed_boundary, improve_chart_quality

profile_path = ROOT / 'tools/body_assets/dark_seducer_frame_fit_v20.json'
profile_bytes = profile_path.read_bytes()
profile = json.loads(profile_bytes)
definition = cut_definition(profile['geometry']['skirt']['sculptedPlates'], 1)
progress = cut_progress(definition)
raw = boundary_grid(definition, progress)
previous = Path('tools/body_assets/dark_seducer_frame_fit_v19_lower_chart.json')
previous_bytes = (ROOT / previous).read_bytes()
assert hashlib.sha256(previous_bytes).hexdigest() == 'e0970acf3db8ccf161703293d9b9620703b4b559156ee72701ccd7da98ea8c96'
old = np.asarray(json.loads(previous_bytes)['relativeAngleZNative'])
u = np.linspace(0., 1., old.shape[1])[None, :, None]
warm = old + (1-u)*(raw[:, 0]-old[:, 0])[:, None] + u*(raw[:, -1]-old[:, -1])[:, None]
warm[0], warm[-1] = raw[0], raw[-1]
warm[:, 0], warm[:, -1] = raw[:, 0], raw[:, -1]
initial = chart_signed_triangle_areas(warm)
warm[:, :, 0] *= 10.
chart, stages = untangle_fixed_boundary(warm, 4000)
chart, quality = improve_chart_quality(chart, 2000)
chart[:, :, 0] /= 10.
chart[0], chart[-1] = raw[0], raw[-1]
chart[:, 0], chart[:, -1] = raw[:, 0], raw[:, -1]
data = dict(format='requiem-formed-plate-chart-v1',
    sourceCutDigest=cut_definition_sha256(definition), sourceCutDefinition=definition,
    progress=progress.tolist(), relativeAngleZNative=chart.tolist(),
    bake=dict(method='V19 pinned positive grid warm-start with linear side-boundary displacement; existing fixed-boundary signed-area untangle and quality owner',
        warmStartFile=str(previous), warmStartSha256=hashlib.sha256(previous_bytes).hexdigest(),
        initialNonPositiveTriangles=int((initial <= 0.).sum()), angleMetricNative=10.,
        stages=stages, qualityStages=quality,
        scope='Only interior2D chart coordinates change; actual3D/art/contact checks remain separate.'))
_, data['validation'] = validate_chart_data(data, definition, progress)
assert profile_path.read_bytes() == profile_bytes, 'Profile changed while baking'
output = ROOT / 'tools/body_assets/dark_seducer_frame_fit_v20_lower_chart.json'
output.write_text(json.dumps(data, indent=2)+'\n')
profile['geometry']['skirt']['sculptedPlates']['tiers'][1]['authoredChart'] = dict(
    file=str(output.relative_to(ROOT)), sha256=hashlib.sha256(output.read_bytes()).hexdigest())
profile_path.write_text(json.dumps(profile, indent=2)+'\n')
print('AUTHORED_CHART_READY', data['validation'])
