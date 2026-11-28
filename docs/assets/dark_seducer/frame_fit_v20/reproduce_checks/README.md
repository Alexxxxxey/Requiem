# V20 checks — final results using the shared V19 owner

**TESTED: all 11 focused positive receipts PASS on the first final run of this pinned candidate.**
The primary, plates, construction and finite processes completed and closed.
Canonical full motion remains **FAIL**; native/OpenMW delivery and user
artistic acceptance remain **UNTESTED**. The parent study records the separate
visual review. Historical V19 models, profiles, charts, images and receipts
remain unchanged.

## Frozen final inputs

| Input | SHA256 |
| --- | --- |
| `tools/body_assets/dark_seducer_frame_fit_v20.json` | `2c0fd6609ad4bdf6ec0ff852873e1cac9046404a7dacd23024ae98d8c7790de6` |
| `tools/blender_dark_seducer_blockout.py` | `90944aab520ac4c45214a2f61a104cf88edd214a14f1e2ac48a8ed62b35262b8` |
| `tools/body_assets/dark_seducer_frame_fit_v20_lower_chart.json` | `63763c8cae6ee09f67518b2f42b1ae0457829a873dedd55d6a030b8d9d4ea03a` |
| `tools/dark_seducer_plate_chart.py` | `f885d4e9736fdcec1370f2a50d4b3fa2db347ab3f12ba97d7e3e245fd611f036` |
| `tools/bake_dark_seducer_plate_chart.py` | `42bd28c11080401eb504e876b87cd4629edaeeb112ec78a1b648599dc1ae0166` |

## Actual completed evidence

The 11 positive receipts in the parent V20 study directory are
`profile_scope_review.json`, `scene_verification.json`,
`fit_revision_review.json`, `upper_plate_preservation_review.json`,
`authored_chart_regression.json`, `source_binding_regression.json`,
`plate_thickness_review.json`, `shell_offset_regression.json`,
`plate_finish_regression.json`, `plate_nesting_regression.json` and
`finite_mesh_review.json`. All four `qa_*_execution.json` group gates pass.

The numeric BODY/head/upper/Belt/other-armor/39-bone-rig baseline remains V17;
all five saved poses preserve exact coordinates **0.0**, topology/UV/shading
and complete bindings. The additional V19 delta witness passes: only lower
left/right boundary controls, the pinned authored chart, rear inlay curve6
controls0/1 and identity/status metadata changed. The renderer is byte-exact V19 after normalizing its single
default-profile path. The explicitly authorized lower-inlay exception changes
only rear curve6 controls0/1 to `[1.2195,79.45]` and `[1.22,78.4]`; every other
lower curve, every width/layer/material setting and all other controls remain
exactly V19. This refits the existing rear return to the revised cut, with no
clamp or weakened inside-cut predicate. No suspension exception was used.
Materials, offsets and cloth settings are exactly V19. Actual cloth may refit
only through its existing SOURCE owner; complete actual maps, weights and
negative controls pass. The visual comparison baseline is V19.

All four closed cores pass actual wall/finish/nesting checks. Upper grids stay
57×49, lower grids 101×81; **21,948 paired vertices** are measured at nominal
**0.40 native / 5 mm**, with actual pair lengths
**0.3999966066–0.4000030678 native**. The existing 1.1 maximum-offset factor
and original rejected V12/V14 fixtures are unchanged. Actual opposite-surface
ray medians are 0.39983–0.39996 native.

The authored-chart guard passes its 17 loader/inverse negative controls,
legacy leaf equality, multi-knot/C1, six wall and fourteen projection controls.
Both saved lower cores match the exact canonical rest-bake: outer and inner
coordinate errors are **0.0**. Each side checks 896 physical centres and 360
exact boundary vertices. Maximum independent triangle distance is
**6.05949e-6 native**, below the unchanged 8-ULP / 6.10352e-5 bound. Existing
material ownership/leak and full wall/face-finish controls also pass.

The finite scan covers **7 BLEND files**, **4,428,088 evaluated vertices** and
**0 nonfinite scalars**. T/A/cast full cloth/contact gates are all 0. All five
plate stacks, the protected stride BODY/arms/new-garment witnesses, four
stride attachments, all twenty rivet axes and actual Belt T/stride contacts
pass; Belt crossings are 0.

## Retained full-motion failures

These are measured V20 crossing-pair counts. Canonical motion is not upgraded
to PASS or described as numerically unchanged from V19/V17.

| Witness | Stride | Sit |
| --- | ---: | ---: |
| Hip to BODY | 0 | 1,213 |
| Hip to primary cloth | 3,312 | 7,301 |
| Hip to all cloth layers | 7,876 | 15,724 |
| Hip to arm armor | 0 | 0 |
| New garment to BODY | 0 | 1,545 |
| Continuous lining to BODY | 0 | 678 |
| New attachment to lining | 12 | 12,040 |
| Outer-panel laps | 0 | 1,741 |
| Waistband fit | FAIL | FAIL |

## Reproduction

Reuse the scripts in
`docs/assets/dark_seducer/frame_fit_v19/reproduce_checks`; V20 does not copy the
QA system. Run `final_authoring_qa.py` in Blender for each existing group:
`primary`, `plates`, `construction`, `finite`. Use the final pins above, V20
study/profile paths and `--cloth-scope refit --allow-tier-offsets`. Add:

```text
--revision 20
--prior-profile tools/body_assets/dark_seducer_frame_fit_v19.json
--prior-profile-sha d2d69c2b6c20fcd5d224ce6189e113098454582c41ab0a5da3d755cf8c3f6c22
--prior-renderer-sha a9fb1e1651310fec228301cf73c72807ef7db79d1a409115dd8fb202d23dc171
--prior-allow-lower-inlay-curves
```

Place arguments after Blender's `--` separator. The lower-inlay flag covers
only the exact rear curve6 controls0/1 exception recorded above. Omit
`--allow-suspension-progress`.
The unchanged construction checker retains exit 1 for full-motion FAIL;
only the separately recorded protected completion witnesses are accepted.
The shared authored guard writes temporary fixtures below this V20 folder;
the immutable V17 source fixture and all existing test limits remain shared.

For `render_matched_contours.py`, pass the actual V20 study/profile plus:

```text
--revision 20
--baseline-revision 19
--baseline-dir docs/assets/dark_seducer/frame_fit_v19
--baseline-profile tools/body_assets/dark_seducer_frame_fit_v19.json
```

This preserves cameras, crop, lighting and current filenames; baseline renders
are written below V20 as `review_baseline/v19_contour_*.png`. Baseline scenes
remain read-only. Pass `--revision 20 --visual-baseline-revision 19` to both
`write_visual_review.py` and `write_qa_manifest.py`. Generate the manifest only
after all QA processes have closed and actual inspected image hashes exist.
Numeric receipts, canonical motion, visual inspection, native testing and
user acceptance remain separate.
