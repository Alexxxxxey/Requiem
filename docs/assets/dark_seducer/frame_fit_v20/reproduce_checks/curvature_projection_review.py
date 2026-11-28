"""Read-only camera projection of the three corrected V20 cut boundaries.

This is an analytic curve diagnostic, not a rendered-pixel, contact, artistic,
or native game acceptance test. It does not rebuild or modify any mesh.
"""
import ast
import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[5]
OUT = ROOT / 'docs/assets/dark_seducer/frame_fit_v20'
PINS = {
    'tools/body_assets/dark_seducer_frame_fit_v19.json': 'd2d69c2b6c20fcd5d224ce6189e113098454582c41ab0a5da3d755cf8c3f6c22',
    'tools/body_assets/dark_seducer_frame_fit_v20.json': '2c0fd6609ad4bdf6ec0ff852873e1cac9046404a7dacd23024ae98d8c7790de6',
    'tools/blender_dark_seducer_blockout.py': '90944aab520ac4c45214a2f61a104cf88edd214a14f1e2ac48a8ed62b35262b8',
    'tools/body_assets/dark_seducer_frame_fit_v20_lower_chart.json': '63763c8cae6ee09f67518b2f42b1ae0457829a873dedd55d6a030b8d9d4ea03a',
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def assert_pins():
    for path, expected in PINS.items():
        assert sha(ROOT / path) == expected, ('Frozen projection input changed', path)


def main():
    assert_pins()
    old = json.loads((ROOT / 'tools/body_assets/dark_seducer_frame_fit_v19.json').read_text())
    new = json.loads((ROOT / 'tools/body_assets/dark_seducer_frame_fit_v20.json').read_text())
    source = (ROOT / 'tools/blender_dark_seducer_blockout.py').read_text()
    api = {'np': np, 'math': math}
    nodes = [node for node in ast.parse(source).body if isinstance(node, ast.FunctionDef)
             and node.name in ('hip_fair_body_rows', 'hip_leaf_bezier')]
    exec(compile(ast.Module(body=nodes, type_ignores=[]), 'frozen production curve owners', 'exec'), api)

    def project(profile, controls, eye, samples=1001):
        detail = profile['geometry']['skirt']['sculptedPlates']
        coordinates = np.array([api['hip_leaf_bezier'](u, controls) for u in np.linspace(0., 1., samples)])
        chart = np.zeros((len(coordinates), 1, 4))
        chart[:, 0, 0] = math.pi / 2 - detail['tiers'][1]['sideSweep'] + coordinates[:, 0]
        chart[:, 0, 1] = coordinates[:, 1]
        points = api['hip_fair_body_rows'](chart, detail, 1)[0][:, 0]
        forward = np.array([0., 0., 76.]) - np.array(eye)
        forward /= np.linalg.norm(forward)
        right = np.cross(forward, [0., 0., 1.]); right /= np.linalg.norm(right)
        up = np.cross(right, forward)
        return np.column_stack((points @ right, -points @ up))

    configs = [
        ('Front neck', 'leftBoundary', slice(0, 4), [0., 220., 79.], 'RIGHT to cloth'),
        ('Rear root', 'rightBoundary', slice(3, 7), [0., -220., 79.], 'LEFT to cloth'),
        ('Rear long edge', 'rightBoundary', slice(9, 16), [0., -220., 79.], 'RIGHT monotone, S curve'),
    ]
    image = Image.new('RGB', (1500, 900), '#f5f5f5')
    draw = ImageDraw.Draw(image); font = ImageFont.load_default(size=16)
    draw.text((25, 15), 'Actual fair-surface camera projections: V19 gray / V20 red. Overall cut endpoints and raised teeth fixed.', fill='black', font=font)
    draw.text((25, 40), 'Analytic curves only; full roots include hidden portions. Actual rendered visibility is checked separately.', fill='black', font=font)
    records = []
    for index, (name, key, section, eye, target) in enumerate(configs):
        values = {}; record = {'name': name, 'cameraEyeNative': eye, 'expected': target}
        left, top, width, height = 35 + index * 500, 110, 420, 650
        xmin, xmax = (-1.2, .2) if index == 1 else (-.15, 1.15)

        def pixel(points):
            return [(left + float((x - xmin) / (xmax - xmin)) * width,
                     top + float(y) * height) for x, y in points]

        for x in np.linspace(xmin, xmax, 8):
            px = left + (x - xmin) / (xmax - xmin) * width
            draw.line([(px, top), (px, top + height)], fill='#dddddd')
        for y in np.linspace(0., 1., 11):
            draw.line([(left, top + y * height), (left + width, top + y * height)], fill='#dddddd')
        draw.text((left, 78), name + ' / ' + target, fill='black', font=font)
        for label, profile, color in [('V19', old, '#777777'), ('V20', new, '#d53927')]:
            controls = profile['geometry']['skirt']['sculptedPlates']['tiers'][1][key][section]
            points = project(profile, controls, eye); span = points[-1] - points[0]
            normalized = (points - points[0]) / np.array([abs(span[0]), span[1]])
            values[label] = normalized
            chord = points[0, 0] + span[0] * (points[:, 1] - points[0, 1]) / span[1]
            bow = points[:, 0] - chord
            record[label] = {
                'controlsRelativeAngleZNative': controls,
                'minimumSignedScreenXBowNative': float(bow.min()),
                'maximumSignedScreenXBowNative': float(bow.max()),
                'screenXEndpointDeltaNative': float(span[0]),
                'screenYEndpointDeltaNative': float(span[1]),
                'minimumScreenXStepNative': float(np.diff(points[:, 0]).min()),
                'minimumScreenYStepNative': float(np.diff(points[:, 1]).min()),
            }
            draw.line(pixel(normalized), fill=color, width=4)
        draw.line(pixel([[0., 0.], [np.sign(span[0]), 1.]]), fill='#222222', width=1)
        if index == 2:
            yy = np.array([0., .154, .413, .676, .858, 1.])
            xx = np.array([0., .087, .391, .739, .913, 1.])
            current = values['V20']; fitted = np.interp(yy, current[:, 1], current[:, 0])
            slope = np.gradient(current[:, 0]) / np.gradient(current[:, 1])
            record['conceptTraceNormalized'] = {
                'source': 'User-marked rear-long-edge sheet samples, endpoint normalized; drawing is not a calibrated projection',
                'x': xx.tolist(), 'y': yy.tolist(), 'V20XAtSameY': fitted.tolist(),
                'maximumNormalizedXDifference': float(abs(fitted - xx).max()),
            }
            record['V20'].update(
                normalizedDxDyAtY={str(y): float(np.interp(y, current[:, 1], slope))
                                  for y in [.01, .1, .25, .35, .5, .65, .8, .95, .99]},
                monotoneScreenX=bool(np.all(np.diff(current[:, 0]) >= 0.)),
                monotoneScreenY=bool(np.all(np.diff(current[:, 1]) > 0.)),
                earlyChordDeviation=float(np.interp(.2, current[:, 1], current[:, 0]) - .2),
                lateChordDeviation=float(np.interp(.8, current[:, 1], current[:, 0]) - .8),
            )
            for x, y in pixel(zip(xx, yy)):
                draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill='#278450')
        draw.text((left, 780), 'Y increases down; endpoint span normalized.', fill='black', font=font)
        records.append(record)

    first, rear, long = records
    assert first['V20']['maximumSignedScreenXBowNative'] > 0. and first['V20']['minimumSignedScreenXBowNative'] >= -1e-12
    assert rear['V20']['minimumSignedScreenXBowNative'] < rear['V19']['minimumSignedScreenXBowNative']
    assert long['V20']['monotoneScreenX'] and long['V20']['monotoneScreenY']
    assert long['V20']['earlyChordDeviation'] < 0. < long['V20']['lateChordDeviation']
    old_detail = old['geometry']['skirt']['sculptedPlates']; new_detail = new['geometry']['skirt']['sculptedPlates']
    assert old_detail['fairBodySurface'] == new_detail['fairBodySurface']
    assert old_detail['tiers'][0] == new_detail['tiers'][0]
    assert old_detail['thicknessNative'] == new_detail['thicknessNative']
    for key in ('leftBoundary', 'rightBoundary'):
        assert old_detail['tiers'][1][key][0] == new_detail['tiers'][1][key][0]
        assert old_detail['tiers'][1][key][-1] == new_detail['tiers'][1][key][-1]
    for key, tooth_index in [('leftBoundary', 6), ('rightBoundary', 9)]:
        assert old_detail['tiers'][1][key][tooth_index] == new_detail['tiers'][1][key][tooth_index]
    root_monotonicity = []
    rejected_hook = [[.78, 81.15], [1.25, 81.15], [1.20, 79.70], [1.10, 78.80],
                     [1.09, 78.71], [1.18, 79.10], [1.22, 79.50]]
    for name, eye in [('back', [0., -220., 79.]), ('rear_oblique', [115., -180., 95.])]:
        for portion, section in [('root_only', slice(3, 7)), ('root_through_tooth', slice(3, 10))]:
            controls = new_detail['tiers'][1]['rightBoundary'][section]
            points = project(new, controls, eye, samples=10001)
            steps = np.diff(points[:, 0])
            assert np.all(steps < 0.), ('Rear root hooks back in actual camera projection', name, portion, float(steps.max()))
            old_controls = rejected_hook[:4] if portion == 'root_only' else rejected_hook
            old_points = project(new, old_controls, eye, samples=10001)
            old_steps = np.diff(old_points[:, 0])
            assert np.any(old_steps >= 0.), ('Rejected-hook negative fixture failed to exercise this predicate', name, portion)
            root_monotonicity.append(dict(
                camera=name, cameraEyeNative=eye, portion=portion, samples=len(points),
                actualControlsRelativeAngleZNative=controls,
                strictScreenXDecreasing=True, positiveScreenXStepCount=int(np.count_nonzero(steps > 0.)),
                maximumScreenXStepNative=float(steps.max()), minimumScreenXStepNative=float(steps.min()),
                rejectedHookNegative=dict(status='PASS rejected', controlsRelativeAngleZNative=old_controls,
                    nonDecreasingScreenXStepCount=int(np.count_nonzero(old_steps >= 0.)),
                    maximumScreenXStepNative=float(old_steps.max())),
                scope='Finite analytic projection samples in this stated camera. Actual rendered visibility, shell contacts and native game behavior remain separate.'))
    notch_reviews = []
    for name, key, index in [('Front notch', 'leftBoundary', 3), ('Rear notch', 'rightBoundary', 6)]:
        controls = np.asarray(new_detail['tiers'][1][key], float)
        point = controls[index]
        incoming = point - controls[index - 1]
        outgoing = controls[index + 1] - point
        lengths = np.linalg.norm([incoming, outgoing], axis=1)
        assert np.all(lengths > 0.), ('Zero notch tangent', name)
        units = np.asarray([incoming, outgoing]) / lengths[:, None]
        dot = float(units[0] @ units[1])
        cross = float(abs(np.linalg.det(units)))
        assert dot > 0. and abs(dot - 1.) < 1e-12 and cross < 1e-12, ('Notch directions are not positive parallel', name)
        # The same differential maps both positive parallel cut-space
        # tangents onto the physical fair surface. Check that mapping too.
        def fair_at(coordinate):
            chart = np.zeros((1, 1, 4))
            chart[0, 0, 0] = math.pi / 2 - new_detail['tiers'][1]['sideSweep'] + coordinate[0]
            chart[0, 0, 1] = coordinate[1]
            return api['hip_fair_body_rows'](chart, new_detail, 1)[0][0, 0]
        da, dz = np.array([1e-4, 0.]), np.array([0., 1e-3])
        jacobian = np.column_stack(((fair_at(point + da) - fair_at(point - da)) / (2. * da[0]),
                                    (fair_at(point + dz) - fair_at(point - dz)) / (2. * dz[1])))
        mapped = np.asarray([jacobian @ incoming, jacobian @ outgoing])
        mapped_lengths = np.linalg.norm(mapped, axis=1)
        mapped_units = mapped / mapped_lengths[:, None]
        physical_dot = float(mapped_units[0] @ mapped_units[1])
        physical_cross = float(np.linalg.norm(np.cross(mapped_units[0], mapped_units[1])))
        assert physical_dot > 0. and abs(physical_dot - 1.) < 1e-12 and physical_cross < 1e-12
        notch_reviews.append(dict(
            name=name, pointRelativeAngleZNative=point.tolist(),
            incomingCutTangent=incoming.tolist(), outgoingCutTangent=outgoing.tolist(),
            unitCutTangentDot=dot, unitCutTangentCrossMagnitude=cross,
            unitPhysicalTangentDot=physical_dot, unitPhysicalTangentCrossMagnitude=physical_cross,
            outgoingToIncomingParameterSpeedRatio=float(lengths[1] / lengths[0]),
            geometricG1PositiveParallel=True, equalParametricSpeedC1=bool(np.array_equal(incoming, outgoing)),
            scope='G1 geometric direction continuity. Incoming/outgoing parameter speeds intentionally differ; C1 speed equality is not claimed.'))
    rear_span_x = long['V20']['screenXEndpointDeltaNative']
    rear_span_y = long['V20']['screenYEndpointDeltaNative']
    aspect_review = dict(
        markedConceptEndpointSpanPixels=[230, 247],
        markedConceptHorizontalToVerticalAspect=230. / 247.,
        actualRearCameraEndpointSpanNative=[rear_span_x, rear_span_y],
        actualRearHorizontalToVerticalAspect=abs(rear_span_x / rear_span_y),
        normalizedEarlySagV20=float(long['conceptTraceNormalized']['V20XAtSameY'][1] - .154),
        normalizedEarlySagMarkedConcept=.087 - .154,
        scope='The illustration and actual rear camera have different endpoint aspect ratios. Endpoint-normalized curvature direction is checked separately; no calibrated pixel-contour or amplitude identity is claimed.')
    draw.text((25, 810), 'Internal rear cavity moved; root-only plot endpoints differ. Both cameras reject the former hooked root.', fill='black', font=font)
    draw.text((25, 838), 'Notches: positive parallel tangents (G1); equal parameter speeds (C1) are not claimed.', fill='black', font=font)
    draw.text((25, 866), 'Rear S aspect: concept 0.93 / actual 0.42. Green = normalized concept trace; visibility checked separately.', fill='black', font=font)
    assert_pins()
    image_path = OUT / 'curvature_projection_review.png'; image.save(image_path)
    result = {
        'status': 'PASS projected curvature-direction controls only',
        'scope': 'Analytic projected curves including hidden roots; not actual rendered-pixel, 3D wall/contact, artistic or native-game acceptance.',
        'inputSha256': PINS, 'reproductionScriptSha256': sha(Path(__file__)),
        'image': str(image_path.relative_to(ROOT)), 'imageSha256': sha(image_path),
        'unchanged': ['shared fair body envelope', 'entire upper tier', 'nominal wall thickness', 'both complete lower-boundary first/last endpoints', 'both raised teeth'],
        'internalRearCavityMoved': {
            'V19RelativeAngleZNative': old_detail['tiers'][1]['rightBoundary'][6],
            'V20RelativeAngleZNative': new_detail['tiers'][1]['rightBoundary'][6],
            'scope': 'This internal knot intentionally moves to remove the reentrant hook; it is not a preserved overall cut endpoint.',
        },
        'records': records, 'notchG1DirectionContinuity': notch_reviews,
        'rearSAspectAndProjection': aspect_review, 'rearRootMonotonicity': root_monotonicity,
    }
    (OUT / 'curvature_projection_review.json').write_text(json.dumps(result, indent=2) + '\n')
    print(result['status'], image_path)


if __name__ == '__main__':
    main()
