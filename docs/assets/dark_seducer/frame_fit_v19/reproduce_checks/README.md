# V19 focused authoring QA — final results

**TESTED: all 11 focused positive receipts PASS.** The numeric baseline is
frozen **V17**, not rejected V18. Complete canonical motion remains **FAIL**;
native/OpenMW delivery and user artistic acceptance remain **UNTESTED**.
The final primary, plates, construction and finite processes completed and
closed. The parent study README/manifest records the separate visual review.

## Final frozen inputs

| Input | SHA256 |
| --- | --- |
| `tools/body_assets/dark_seducer_frame_fit_v19.json` | `d2d69c2b6c20fcd5d224ce6189e113098454582c41ab0a5da3d755cf8c3f6c22` |
| `tools/blender_dark_seducer_blockout.py` | `a9fb1e1651310fec228301cf73c72807ef7db79d1a409115dd8fb202d23dc171` |
| `tools/dark_seducer_plate_chart.py` | `f885d4e9736fdcec1370f2a50d4b3fa2db347ab3f12ba97d7e3e245fd611f036` |
| `tools/bake_dark_seducer_plate_chart.py` | `42bd28c11080401eb504e876b87cd4629edaeeb112ec78a1b648599dc1ae0166` |
| `tools/body_assets/dark_seducer_frame_fit_v19_lower_chart.json` | `e0970acf3db8ccf161703293d9b9620703b4b559156ee72701ccd7da98ea8c96` |

`baseline_renderer_v17.py` is an immutable numeric/source comparison fixture,
not another runtime owner. Its SHA256 is
`5acda70e9e2667a0557d7459132b1488d50189414a9b0e5c6fac95a74351754d`.

## Completed evidence

The 11 positive files in the parent study directory are:

- `profile_scope_review.json`
- `scene_verification.json`
- `fit_revision_review.json`
- `upper_plate_preservation_review.json`
- `authored_chart_regression.json`
- `source_binding_regression.json`
- `plate_thickness_review.json`
- `shell_offset_regression.json`
- `plate_finish_regression.json`
- `plate_nesting_regression.json`
- `finite_mesh_review.json`

BODY, head, Belt, other armor, complete bindings/UV/topology and the 39-bone
rig retain exact V17 numeric values across all five saved poses. The separate
upper guard requires exact upper cores and all matching trims/inlays in those
same poses; coordinate error is **0.0**. SOURCE cloth maps and complete weights
pass their actual positive and negative controls despite the authorized refit.

The upper grid remains **57×49**; the authored lower grid is **101×81**.
All four closed cores pass actual paired-wall, face-finish and nesting checks:
**21,948 measured pairs**, nominal thickness **0.40 native / 5 mm**, actual
paired lengths **0.3999966066–0.4000030678 native**. The existing maximum offset
factor **1.1** and original rejected V12/V14 fixtures remain unchanged.

The owned-chart receipt passes 17 loader/inverse negative controls, legacy
leaf equality, multi-knot/C1 and malformed-offset controls, six analytic-wall
negative controls, and fourteen actual-projection controls. Actual saved
lower outer and inner coordinates match the canonical expected rest-bake
**exactly, error 0.0**. Each side also checks 896 physical curve centres and
360 exact boundary vertices. Maximum independent triangle distance is
**3.57594e-6 native**, below the unchanged **8-ULP / 6.10352e-5 native** bound.

The finite scan covers all **7 BLEND files**, **4,428,088 evaluated vertices**
and **0 nonfinite scalars**. All complete T/A/cast construction gates, all five
plate stacks, protected stride BODY/arms, four stride attachments, all twenty
rivet-axis gates and actual Belt T/stride contacts pass. Belt crossings are 0.

## Retained motion limitations

These are actual V19 crossing-pair counts, not an equivalence claim to V17.
The denser lower grid also changes triangle counts. Canonical full motion is
retained as FAIL in `skirt_construction_review.json` and
`qa_construction_execution.json`.

| Witness | Stride | Sit |
| --- | ---: | ---: |
| Hip to BODY | 0 | 1,289 |
| Hip to primary cloth | 3,234 | 7,234 |
| Hip to all cloth layers | 7,788 | 15,644 |
| Hip to arm armor | 0 | 0 |
| New garment to BODY | 0 | 1,545 |
| Continuous lining to BODY | 0 | 678 |
| New attachment to lining | 12 | 12,007 |
| Outer-panel laps | 0 | 1,759 |
| Waistband fit | FAIL | FAIL |

## Scope and checker corrections

`scope_audit.py` records exact protected module AST, explicitly declares nine
changed functions, five new functions and two empty caches, and pins both
owned chart-loader/baker sources. It does **not** claim byte-identical
algorithms. Allowed runtime changes remain limited to the authored lower
chart, physical rim/inlay, analytic lower wall, per-tier count and normal-offset
routes. Upper geometry/materials/inlays/global dimensions remain protected.

The profile additionally authorizes only the reviewed lower cut/boundaries,
chart/dimensions, lower rim/root/curves/normal-offset settings, three existing
front/rear tabard half-width entries and the existing outer-panel base lift.
Other panel/root/seam/overlap settings, SOURCE topology and full weights stay
protected. Upper rim lift is exactly 0.045; legacy flat-rim lift 0.033 and crown
0.018 remain exact. No suspension-progress change is authorized.

The lower INNER wall intentionally differs from V17. A component first proves
unchanged outer coordinates/topology/materials/UV/full seeded groups and an
exact correctly rounded **outer minus analytic normal × 0.40** at every inner
vertex. The saved-scene comparison then invokes unchanged
`skin_hip_attachments` on the protected V17 rig to reproduce the actual Pelvis
reference-modifier rest-bake. Comparing pre-bake coordinates directly to saved
post-bake coordinates was an incorrect expectation; no tolerance was widened.

Projection acceptance uses independent float64 point-to-actual-triangle
arithmetic. Float32 BVH nearest-distance values are recorded as unused
advisories because they lose precision on acute dense triangles. The BVH only
selects a candidate actual face. The previous 8-ULP bound, normal-ray/drift
rules and detached-point negative remain unchanged; on-surface, normal-offset
and coplanar outside-edge/vertex controls exercise the independent witness.

`verify_requiem_body_scene.py` now recognizes only exact profile-declared,
authored physical lower inlay layers with `Hip steel` and that sole material
on every actual polygon. Core crown/inner/wall checks remain unchanged.
Four actual in-memory negatives still reject unrelated equipment, an
undeclared curve, a missing authored declaration and a wrong actual material.
The initial failed expectation/classifier attempts remain in
`qa_primary_execution_first_attempt.json` and nested `priorAttempts` records;
only failed checks were rerun after these corrections.

## Reproduction

Run `final_authoring_qa.py` in Blender once for each `--group`:
`primary`, `plates`, `construction`, `finite`. All calls require:

```text
--study-dir docs/assets/dark_seducer/frame_fit_v19
--profile tools/body_assets/dark_seducer_frame_fit_v19.json
--profile-sha d2d69c2b6c20fcd5d224ce6189e113098454582c41ab0a5da3d755cf8c3f6c22
--renderer-sha a9fb1e1651310fec228301cf73c72807ef7db79d1a409115dd8fb202d23dc171
--chart-helper-sha f885d4e9736fdcec1370f2a50d4b3fa2db347ab3f12ba97d7e3e245fd611f036
--chart-baker-sha 42bd28c11080401eb504e876b87cd4629edaeeb112ec78a1b648599dc1ae0166
--cloth-scope refit
--allow-tier-offsets
```

Place these arguments after Blender's `--` separator. Omit
`--allow-suspension-progress`. Full canonical construction exit 1 remains
recorded; the runner accepts only the explicit protected completion witnesses
and never upgrades the canonical motion result. Do not mutate pinned inputs
during checks or count smoke/component-only chart runs as final evidence.

For future candidates, first run the actual canonical T trial including
**allClothLayers0**, then inspect the exact front/rear concept junctions before
the five-pose build. Contact counts alone cannot establish concept similarity.
Matched V17/current renders must share actual cameras/crops. Only individually
inspected image hashes count as visual evidence. Generate the final manifest
only after all relevant processes close, with `--qa-processes-closed`; native,
visual and user acceptance remain distinct from the numeric receipts.
