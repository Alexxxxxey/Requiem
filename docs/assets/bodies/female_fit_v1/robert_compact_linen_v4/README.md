# Simple full-coverage linen V4 — 2026-11-21

IMPLEMENTED / INSTALLED trial in the existing optional Requiem Visuals component. Native
appearance and user acceptance remain UNTESTED. Frozen Robert6158 skin,
native rig, all DDS, first-person models, BODY addon and gameplay are unchanged.

The user rejected copying Robert’s string-like underwear. The replacement
has broad sides and full front/rear/crotch coverage, one waist and two leg
openings. Remove the old skirt, knot, loose overlaps and hidden liner. Lower
cloth goes from7 pieces/18,716 vertices to1/1,042; the whole garment assembly
from10/41,654 to4/23,980 vertices.

[Front/back comparison](front_back.png) · [bed comparisons](bed_comparison.png) ·
[Blender scene](model_review/compact_linen_review.blend) ·
[all37 actual-mesh renders and provenance](model_review/recipe.json).
These are **Blender renders, not game screenshots**.

## Diagnosis and chosen construction

V3 was opaque: no NiAlphaProperty, material alpha1, DDS alpha255. Its closed
skirts nevertheless collapse during actual bed animation. A tight full-body
shell trial then exposed a large skin triangle: a small negative plane gap
can reveal a large area. Closed topology and a source-relative orientation
PASS alone did not establish visible coverage.

After a small own-cloth binding correction, the offset inner sheet still
emerged above the outer sheet under LBS. It produced a black self-shadowing
cavity. Native normal-only changes and stronger binding did not solve that
cavity; the body's skin was not the main occluder. Those trials were rejected.

The final lower is a thin paired surface:521 front vertices and521 exactly
coincident back vertices,850 triangles per side, reverse winding/opposite
normals, identical UV and weights. No offset inner sheet or opening walls.
Native one-sided culling properties stay unchanged, including the shared
upper cloth properties. One face is visible from each side. Coincidence is
preserved in every pose by identical bind points and weights; no volumetric
thickness or global collision PASS is claimed.

The fit/UV charts/source weights derive from credited Robert/Moranar Groin0,
not the high-cut Groin1 underwear. Waist83.0, front dip0.7; surface clearance
0.022 native units, zero thickness, additional0.09 waist allowance over Z80–82.
The existing hip-binding owner retains99% of source thigh weight in a smooth
front-crotch region (cosine0.1–0.7, absX5–9, upper fadeZ78–81), moving only the
removed cloth mass to Pelvis. Original source transfers remain auditable.
The body’s positions, normals, UVs, weights and rig are untouched.

Exact fine-grid results matter:0.020/0.021 left4/2 dense-view misses;
0.022 had0 in all12 views and0 relative face inversions in the bounded60Hz
sample.0.023/0.024 caused one tiny relative rear-crotch fold. Keep the selected
central art profile rather than restoring an arbitrary larger clearance.

The accepted upper style/rear neutral-A cut remains. Anterior source arm-follow
plus front rise2.1→2.35 (centre top107.15; rear104.8) correct inherited bed
exposure, including the unchanged38-point upper ROI. Upper cloth retains real
thickness. No body, animation, texture, first-person or addon change.

## Checks and practical limits

22 focused checks pass (10 garment,6 component,3 skin,3 FP), plus all16 native
NIF parses. Current bed KF is7698fc47…bf0f;44 posed guards and12 dense views
have zero guarded exposure.3729 sampled poses have zero source-relative flips.
The old35e7… fixture remains historical source-point provenance; the test uses
one stable current-bank snapshot rather than demanding the old animation.

- [Geometry/UV/source transfers and explicit paired construction](garment_geometry_review.json)
- [Native-resource/source preservation and garment tests](test_log.txt)
- [Actual KF coverage, dense12-view guard and negative controls](actual_bed_kf.json)
- [Fine fit grid](thin_fit_fine_grid.json)
- [60Hz bed orientation](lower_bed_orientation_60hz.json)
- [Native parsing](native_parse.json)
- [Installed files and preservation](installation_receipt.json)
- [Full-owner byte-identical reproduction](full_owner_reproduction.json)
- [Historical V1–V3 rebuilds](historical_rebuilds.json)
- [Rejected close shell and visible defect](candidate_close_fit/README.md)

Tests separate interior/modesty and proven visible camera coverage from all850
source-facet contact diagnostics. Remaining near-opening/body-seam contact
samples are retained with their identities; no all-surface containment claim.
Original Robert joint/UV artifacts remain. Full native gameplay, every frame,
mattress placement, race/equipment combination and user art acceptance remain
UNTESTED. Restart OpenMW fully to inspect the updated resources.

The reviewer first proves the actual native paired positions/UV/weights,
reverse faces and opposite normals. Cycles cannot depth-cull coplanar reverse
faces like native raster culling, so it displays the mathematically equivalent
single front surface with two-sided shading. Complete native face data and
proof remain in scene properties/recipe. No posed coordinates or native outer
normals are changed to improve the preview. The saved scene opens on current
A-pose and includes two hidden17-part bed-loop snapshots with packed textures.

Reproduction uses the existing owner and delivery builder documented in
[DEVELOPMENT](../../../../DEVELOPMENT.md). Additional audit scripts in this
folder use the repository’s existing KF sampler/FK/skinning with
`PYTHONPATH=tools` and the NumPy/SciPy asset Python. No parallel runtime system.

Original Robert/Moranar files and dependencies remain read-only. Retain
[credits](../../../../../THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
No balance or save-format change; no migration, ZIP or commit.

Implementation files: [garment owner](../../../../../tools/body_study_wraps.py),
[native writer](../../../../../tools/requiem_body.py),
[V4 art profile](../../../../../tools/body_assets/robert_compact_linen_v4.json),
[delivery pin](../../../../../tools/body_assets/robert_frame_delivery_v1.json),
[Blender reviewer](../../../../../tools/review_robert_textures_blender.py),
[garment tests](../../../../../tools/test_robert_underwear.py),
[installed component](../../../../../optional/requiem_visuals/README.md).
