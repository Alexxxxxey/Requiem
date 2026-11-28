# Dark Seducer V12 — tailored cloth, worked leather and swept metal leaves

IMPLEMENTED authoring candidate. The user finds V11 insufficiently close to
the approved2D construction, including the cloth, belt and plates. V12 makes
substantial changes to all three through the existing owner. User visual and
native acceptance remain UNTESTED; bounded final receipts are listed below.

[Открыть модель целиком в Blender](armor_full_body_view.blend).

- [Юбка со всех сторон](skirt_turnaround.png)
- [Сравнение с2D](skirt_concept_comparison.png)
- [Крой, пряжка и пластины крупно](skirt_construction_details.png)
- [V11 / V12](detail_armor_waist_before_after.png)
- [Вся фигура](armor_turnaround.png)
- [Сохранённые позы](armor_pose_gallery.png)

## Construction and references

The primary construction reference remains
[C1, right panel3](../b4_construction_c1.png), with
[colour detail panels5–6](../../character_visuals/body3_b4_reference_v1/color/armor_details.png).
Preserve dark-grey steel, dark-green textile, silver edges and black leather;
C1's original violet/brass colours remain superseded. These are drawings,
not calibrated projections of the current body.

Broad straight-sided front/rear textile pieces replace V11's narrow rounded
tongues. Their sharp V ends and sewn facings are defined in the actual cut
chart; facing-edge vertices form a continuous mitered band rather than a
staircase material mask. Gentle longitudinal bend, broad pleat faces, narrow
turn-under channels and real angular layered hem cuts make the skirt read as
sewn cloth. Additional shared lining rows supply the actual cut and facing
boundaries: outer panels retain exact original source corners, explicit
triangle diagonals and complete source weights. The continuous underlay
remains opaque. No body part is hidden to obtain fit.

The independent tabard chart keeps its physical X and sagged Z ordered, with
stand-off along the front/rear axis. Actual underlying textile and the closed
band's inner face constrain the root layers. This replaces normal offsets
that displaced the dense root grid sideways/upward and caused fold-over.

The belt has a real closed beveled rectangular frame, raised circular ring,
short pin, domed fasteners, deliberate dark hole groups, bowed sewn keepers
and bound edges. Its tongue and folded attachment follow the actual curved
band at32 height samples instead of bridging it with a two-row chord. Fine
leather grain and its metal hardware use their own scoped materials; original
upper armor/boot Metal/Edge/Leather graphs remain unchanged. Hole wells are
visual inset details, not boolean perforations of the closed main band.

A compact0.065-native rear allowance gives the sewn stack room below the
band. The original independently measured skin-fit limits remain unchanged;
this is garment ease, not a BODY morph or a weaker acceptance threshold.

Two unequal swept formed leaves per side have convex crowns, concave free
contours, pointed ends, broader flat silver borders and dark inner reveals.
Each upper/lower leaf carries distinct eight/seven-part curling vine work.
The existing physical nesting owner reserves the entire core/trim envelope;
the concealed lower cusp may move below the upper shell instead of retaining
an incompatible historical depth. The wall remains0.16 native (about2 mm);
stack clearance is0.24 native. Current source palettes and upper fastener
attachments remain. No new skeleton or independent cloth/plate delivery owner.

The V12 core shell disables even-offset corner amplification: an acute cusp
otherwise produced an inward spike of almost7 native despite its0.16 wall.
All front/inner vertex pairs, including boundary corners, are now checked in
the canonical construction owner against the new1.1-times nominal maximum.
The separate interior thickness rays remain a different measurement. Existing
fit/contact thresholds stay fixed; this adds a stricter shell gate.

The own woven green textile, matte fine-grain leather and fine satin steel are
Blender authoring materials. Baked maps and native NIF/KF delivery are separate.
Art settings are centralized in
[the V12 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v12.json).
The rig/BODY6bf1/head/upper armor/boots remain frozen against V11; historical
V11 artifacts/profile are preserved.

## Verification and limits

Final scene, rest, construction, source, material and thickness receipts are
separate from artistic resemblance and complete movement acceptance.

TESTED / bounded final: six saved scenes, six rest groups, selected pose ROIs
and the frozen five-pose guard pass. The latter preserves17 BODY/11 head/222
non-skirt armor objects plus the actual39-bone rig against V11, coordinate
difference0.0. All148 binding/map records and23 material records pass per
stored pose. T/A/cast full construction has zero transverse BODY, cloth, arm,
belt and plate contacts; all four attachments pass. Every shell corner is
included in11,172 paired offsets per pose; all-five maximum0.1600202 native
is below0.176. Separate1024 opposite-face rays all hit, with plate medians
0.159676–0.159948; their full0.013340–0.255245 distribution is reported rather
than described as uniform wall thickness. Seven regression suites and eleven
body-input negative cases pass. Fifty-two raw views, thirteen sheets and seven
editable scenes are retained.

TESTED FAIL / KNOWN ISSUE: full stride/sit fabric contacts and moving waistband
fit remain; seated attachments also fail. The all-pose receipt deliberately
retains FAIL. Native rendering, baked maps and full motion are not accepted.

- [Source/scene readback](scene_verification.json)
- [Pinned body input/eleven negative cases](body_input_regression.json)
- [Rest geometry/source coverage](geometry_fit_review.json)
- [Selected posed cloth probes](pose_cloth_fit_review.json)
- [Full construction/stored-pose contacts](skirt_construction_review.json)
- [Five-pose frozen BODY/head/rig/non-skirt guard](skirt_revision_review.json)
- [Material graphs/negative controls](material_graph_review.json)
- [Actual plate wall thickness](plate_thickness_review.json)
- [Every-vertex shell/corner regression and rejected fixture](shell_offset_regression.json)
- [Full source-weight/diagonal controls](source_binding_regression.json)
- [Actual waist/hole controls](waist_probe_regression.json)
- [Strict ray precision and real-hole regression](strict_ray_regression.json)
- [Measured lower-hem scope and above-cut/hole controls](hem_scope_regression.json)
- [Actual render review](fabric_visual_review.json)
- [Image recipe](comparison_recipe.json)

QA precision is distinct from geometry correction. One original closed-shell
coverage ray missed Blender's BVH although strict float64 intersections hit
the original triangle interior. The skirt coverage owner now opts into a
strict on-miss fallback using unchanged actual triangles and AABB filtering;
no jitter, expanded barycentric tolerance or ignored sample. Other ray
consumers retain default BVH behavior. A real removed-front-face hole and
strict outside/behind/parallel/nonfinite/zero-direction controls remain tests.

Directional skirt coverage measures the actual lower boundary loop in the
current view. Points below the shaped cut are exposed thigh, rather than an
uncovered region inside the skirt. The old flat64.5-native lower ROI remains
unchanged; actual geometry supplies this additional scope. Above-cut samples
and real interior holes retain coverage demands. No coverage epsilon or
acceptance value is relaxed.

Final profile SHA256:
`2c1c0526507d65357996024915c55d734f3c6955a86e91feadefd8bdd1ccfdb7`.
Renderer SHA256:
`7723e43fff45856114c5f55ef917c1cf2ffcee29710f32e690b582907a105c43`.
The default is activated before the final build; reproduction commands pass
the same profile explicitly.

Full moving cloth/contact, arbitrary animation, native DQ/material parity and
user visual acceptance are separate gates. Retain any failing stored pose as
FAIL; do not infer native acceptance from neutral fit, bindings or a rendered
image. No installed resource, dependency, gameplay/balance, save/migration,
commit or ZIP change. Reproduction is in [Development](../../../DEVELOPMENT.md).
