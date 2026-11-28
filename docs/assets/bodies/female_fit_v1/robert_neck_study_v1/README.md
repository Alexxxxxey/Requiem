# Robert neck study V1 / локальное укорочение шеи

DECIDED / IMPLEMENTED, bounded input checks TESTED. Native delivery and user
art acceptance remain UNTESTED. This is the separately authorized neck-only
exception to the minimal Robert frame; the original6158 input stays read-only.

## Scope

[Body JSON](body.json), SHA256
`6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`,
derives from [the minimal frame](../robert_frame_study_v1/README.md), SHA256
`6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`.
The current consumer is [Dark Seducer V5](../../../dark_seducer/frame_fit_v5/README.md).
Robert/Moranar source credits and the earlier frame adjustment are retained.
No external asset, installed NIF, creature/race record or global body is changed.

Only588 existing positions (294 in `Tri Neck`,294 in the overlapping neck
region of `Tri Chest 0`) change, only downward in Z. Both parts receive the
same source-coordinate field, preserving their existing common seams.
Shoulder base, arms, chest outside that small neck region and all lower body
positions stay unchanged. The same588 normals are updated by the existing
inverse-Jacobian normal owner; no normal painting substitutes for geometry.

The [art profile](../../../../../tools/body_assets/robert_neck_study_v1.json)
owns a1.5-native upper-neck lowering, smoothly increasing from sourceZ115.0
to122.55 with quintic endpoints. An elliptical XY support centered atY1.062898,
radii5.5/5.0 and fade radius0.85–1.0 protects the rest of the model; every
actually moved vertex lies in its constant inner region. The upper attachment
therefore translates rigidly−1.5. The same-size V4 head follows by−1.5; the
visible shoulder-to-chin span is about18% shorter, depending on the selected
surface landmark. This is an art fit, not a clinical anatomy standard.

Topology, UVs, full skin weights, original `sourceVertices`, nativeLayout/
inverse binds, all39 bone hierarchies/rest matrices and every unrelated mesh
field remain exact. The reusable body and own head/armor remain separate.

## Independent checks

[Positive input verification](body_input_verification.json) checks the declared
delta from6158 independently of the quintic implementation: permitted ROI,
Z-only downward motion≤1.5, unchanged other fields, actual common-Z monotonic
compression and rigid cap shift.1012 actual levels remain ordered with minimum
compression ratio0.627486.1052 affected triangles retain orientation (minimum
cosine0.99215) and positive area (minimum relative area0.63071).428 existing
near-coincident seam pairs (396 exact) show no increased gap or delta mismatch.
These are bounded witnesses, not a general watertight/native skin certificate.

[Eleven invalid-input regressions](body_input_negative_checks.json) reject
changes to a foot, UV, full weight, native inverse bind, rest bone, source
provenance, approved ROI, neck X/upward displacement, duplicate seam or Z-order.
Only in-memory JSON copies are corrupted. The original minimal frame morph
also reproduced its entire original BODY dictionary exactly after extending
the shared owner. No native round-trip is claimed for this JSON derivative.

## Reproduce

From the repository root with NumPy available:

```sh
python3 tools/requiem_body.py --body-json docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_neck_study_v1.json --output docs/assets/bodies/female_fit_v1/robert_neck_study_v1
python3 tools/test_dark_seducer_body_input.py --profile tools/body_assets/dark_seducer_frame_fit_v5.json
```

This extends the existing morph owner; `--body-json` is restricted to the
declared neck-only authoring derivative and writes no native resources.
The existing NIF-input morph routes remain available with their own profiles.
Never overwrite the frozen parent body or the historical studies.

RU: укорочена только шейная область и её дубли в основной части тела.
Размер головы, плечи и стандартный скелет сохранены. Игровой экспорт,
все возможные движения/контакты и художественное принятие ещё не подтверждены.
