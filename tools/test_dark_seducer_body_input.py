#!/usr/bin/env python3
"""Regression checks for the explicitly bounded V5 BODY-input exception.

Only copies of parsed JSON are corrupted. The positive source/profile/reference
files remain read-only; the sole output is the requested regression receipt.
"""
import argparse
import copy
import json
from pathlib import Path

import dark_seducer_body_input_checks as checks


def part(data, name):
    return next(row for row in data['meshes'] if row['name'] == name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--profile', type=Path,
        default=checks.ROOT / 'tools/body_assets/dark_seducer_frame_fit_v5.json')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    profile_path = args.profile.resolve()
    profile = json.loads(profile_path.read_text())
    body_path = checks.resolved(profile['bodyJson'])
    body = json.loads(body_path.read_text())
    positive = checks.review_body_input(profile, body_path, body)
    assert positive['kind'] == 'neck-shortening-v1', 'Use the declared neck-derivative profile'
    output = args.output.resolve() if args.output else body_path.parent / 'body_input_negative_checks.json'
    input_paths = [profile_path, body_path, Path(__file__).resolve(), Path(checks.__file__).resolve(),
        *[Path(path) for path in positive['protectedInputPaths']]]
    assert output not in input_paths, 'The regression output must not overwrite an input'
    before = {str(path): checks.digest(path) for path in input_paths}
    original = json.loads(checks.FROZEN_BODY.read_text())
    source_neck, target_neck = part(original, 'Tri Neck'), part(body, 'Tri Neck')
    moved = next(index for index, (a, b) in enumerate(zip(source_neck['vertices'], target_neck['vertices'])) if a != b)
    outcomes = []

    def reject(name, expected_rule, corrupt):
        candidate, declaration = copy.deepcopy(body), copy.deepcopy(profile)
        corrupt(candidate, declaration)
        try:
            checks.review_body_input(declaration, body_path, candidate)
        except AssertionError as error:
            outcomes.append(dict(case=name, expectedRule=expected_rule,
                status='PASS expected rejection', rejection=str(error)))
        else:
            raise AssertionError(('Invalid derivative was accepted', name))

    def foot_position(data, profile):
        part(data, 'Tri Right Foot')['vertices'][0][0] += .01

    def source_uv(data, profile):
        part(data, 'Tri Neck')['uv'][0][0] += .001

    def full_weight(data, profile):
        weights = next(iter(part(data, 'Tri Neck')['weights'].values()))
        weights[0][1] += .01

    def native_bind(data, profile):
        part(data, 'Tri Neck')['nativeLayout']['boneSpheres'][0]['inverseBind'][9] += .01

    def rest_bone(data, profile):
        data['bones']['Bip01 Head']['world'][2][3] += .1

    def provenance_vertices(data, profile):
        part(data, 'Tri Neck')['sourceVertices'][0][0] += .1

    def broaden_roi(data, profile):
        profile['bodyDerivative']['roi']['z'][0] = 110.

    def neck_x(data, profile):
        part(data, 'Tri Neck')['vertices'][moved][0] += .01

    def upward_motion(data, profile):
        part(data, 'Tri Neck')['vertices'][moved][2] = source_neck['vertices'][moved][2] + .01

    def duplicate_seam(data, profile):
        part(data, 'Tri Neck')['vertices'][moved][2] -= .0001

    def reverse_compression(data, profile):
        z = next(point[2] for point in source_neck['vertices'] if 118.2 < point[2] < 119.)
        for name in checks.APPROVED_PARTS:
            old, new = part(original, name), part(data, name)
            for index, point in enumerate(old['vertices']):
                if point[2] == z:
                    new['vertices'][index][2] -= .15

    for name, rule, corrupt in (
        ('unapproved foot position', 'All positions outside the two approved neck parts/ROI are exact', foot_position),
        ('source UV change', 'All original UV values are exact', source_uv),
        ('full skin weight change', 'Full vertex weights and group membership are exact', full_weight),
        ('native bind change', 'All nativeLayout/bind data are exact', native_bind),
        ('rest bone change', 'All bone hierarchy/rest-transform JSON is exact', rest_bone),
        ('source provenance vertices change', 'Original sourceVertices are exact', provenance_vertices),
        ('ROI broadening declaration', 'The profile cannot broaden the independently approved ROI', broaden_roi),
        ('X motion within neck', 'The approved position exception permits only Z motion', neck_x),
        ('upward neck motion', 'The approved translation is downward and bounded', upward_motion),
        ('duplicate seam split', 'Shared source points and Z levels receive the same displacement', duplicate_seam),
        ('non-monotonic compression sample', 'Actual compressed Z ordering remains monotonic', reverse_compression),
    ):
        reject(name, rule, corrupt)
    assert len(outcomes) == 11
    unchanged = before == {str(path): checks.digest(path) for path in input_paths}
    assert unchanged, 'A source/profile/reference file changed during regression checks'
    receipt = dict(status='PASS eleven independent invalid-input negative cases',
        positiveInputStatus=positive['status'], bodyJsonSha256=profile['bodyJsonSha256'],
        cases=outcomes, inputSha256=before, inputFilesUnchanged=unchanged,
        scope='Only copies of parsed JSON were modified; no source/profile/model/reference files changed. This tests the bounded input contract, not native motion or artistic acceptance.')
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(dict(status=receipt['status'], output=str(output), cases=len(outcomes)), indent=2))


if __name__ == '__main__':
    main()
