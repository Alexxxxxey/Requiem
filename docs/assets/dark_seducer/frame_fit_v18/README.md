# Dark Seducer V18 — local-root trial and concept comparison

2026-11-21 — IMPLEMENTED authoring trial, **not selected or accepted as a
concept match**. The user rejected the earlier open-neck trial and requested
another explicit comparison. The current saved V18 also has unresolved
artistic differences. V17 remains the selected baseline and renderer default.
No game resources or native replacement changed.

- [Concept versus current actual model](concept_difference_review.png).
- [Front/back concept, V17 and V18 junctions](plate_root_comparison.png).
- [Whole model](armor_full_body_view.blend).
- [Actual current front](contour_front.png), [back](contour_back.png), [profile](contour_profile.png).
- [Comparison findings and image provenance](concept_difference_review.json).

## What the comparison shows

The lower plate must continue upward behind the rounded upper nose; the
visible front point is a side tooth, not the plate's only top endpoint. The
earlier V18 trial mistakenly made a long point and a deep open neck, creating
a large green gap. That trial is rejected and is not the current saved model.

The current trial restores a high hidden lower root and uses additional
cubic segments to avoid folding the surface. It still **does not reproduce
the concept**: the visible front neck is too straight and the lower leaf reads
as a broad triangular spear; the rear root is a long vertical cut with a blunt
upper corner, rather than a compact diagonal arc under the belt. Automatic
ornament mapping stretched its curls into long ovals and triangular loops.
These are artistic defects, not justified by passing contact checks.

Next modeling work should first trace and validate the visible front/rear
leaf contours and their overlap as one assembly. Preserve continuous backing
behind the upper nose, a shallow concave front neck and a short raised tip.
Replace the rear vertical cut with a compact diagonal curved root. Once that
contour is stable, arrange the lower leaf's few broad curls in physical leaf
coordinates instead of stretching the old parameter-space composition. Do
not inflate thickness, enlarge gaps, change BODY or move the belt to hide an
incorrect outline. Exact artistic/user acceptance remains UNTESTED.

## Saved implementation and bounds

The existing renderer and cloth/SOURCE owners were reused. Upper leaf,
convex body envelope, upper curl, full0.40-native walls, materials, BODY, head,
rig, Belt and other armor settings were kept. The lower leaf uses16 left and13
right controls: hidden root Z83.3; front concavity Z80.2, raised front point
Z81.25; rear point Z82.15; bottom Z65.8. Its smooth normal offset is .20→−.05
across Z81.0–83.2. These are trial authoring values, not accepted design or
balance changes. Two joins have unequal tangents; do not claim universal C1.
The curve generator itself was not changed.

Profile SHA256: `ad36a67b23e90a99e7b02213b80535b4f5ef650d17d9fc730e3d0bc5bc1ef425`.
[Profile](../../../../tools/body_assets/dark_seducer_frame_fit_v18.json).
The saved build used renderer SHA256
`ec654ec838b358772221d41108ed7d043b13275b8371627ea83cae924fd8eef5`.
After rejecting promotion, its default profile was restored to V17, yielding
`5acda70e9e2667a0557d7459132b1488d50189414a9b0e5c6fac95a74351754d`;
all algorithm bytes are identical after normalizing that one filename.
Explicitly pass V18 when reproducing the rejected study.

## Verification status

TESTED: [bounded input scope](profile_scope_review.json) PASS for the saved
build; [canonical construction](skirt_construction_review.json) **FAIL**.
T/A/cast each have BODY0, primary cloth0 and arms0, but **all cloth1044**
crossings against the outer overlapping cloth panels. All5 actual plate
stacks,4 stride attachment distances/all20 axes and actual Belt T/stride
checks pass. This does not turn the overall construction into PASS.

Full movement is TESTED FAIL: stride cloth2829/all8098; seated Hip/BODY698,
cloth7204/all15324, new garment/BODY1583, lining/BODY678, panel laps1808 and
all4 seated attachment distances fail. See the actual report for all fields.
[QA execution](qa_construction_execution.json).

Primary/source, shell/finish/nesting regression suites and finite all-scene
suite were **NOT RUN** on this rejected final candidate. Temporary component
checks are not substitutes for them. No positive final QA manifest exists.
Later exploratory lower-root trials were not promoted; zero cloth contacts
in one T trial still coincided with rear trim crossings. Do not use that trial
as acceptance of this saved build or as evidence of finished deformation.
Native NIF/KF, game installation and user art acceptance remain UNTESTED.

[Build arguments](reproduce_checks/build_arguments.json),
[read-only matched render receipt](contour_comparison_render_receipt.json),
[sheet recipe](comparison_recipe.json). QA helpers are prepared for future
completed candidates, with original fixtures and limits retained. Their
presence does not imply they ran or passed. No balance, save/migration,
external dependency, commit or ZIP change.
