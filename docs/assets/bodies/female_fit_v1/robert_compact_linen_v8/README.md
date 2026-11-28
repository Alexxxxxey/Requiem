# Actual linen strips V8 / Нижняя повязка из настоящих полос

2026-11-21. DECIDED / IMPLEMENTED / INSTALLED TRIAL. Bounded offline TESTED;
native standing PARTIAL TESTED. Native continuous gameplay and final user
appearance acceptance remain UNTESTED.

Нижняя повязка теперь состоит из трёх настоящих полос ткани с толщиной,
краями и нахлёстом, как верхняя. Закрытая основа под ними сохранена, чтобы
между полосами не появлялись просветы. Тело, весь верх и текстуры прежние.
Перезапустите OpenMW полностью, чтобы увидеть установленную модель.

- [Current lower front/back](lower_front_back.png), [before/after](lower_comparison.png),
  [full front/back](front_back.png).
- [Editable packed Blender model](model_review/compact_linen_review.blend).
  The actual native lower is one object containing the base and three separate
  solid mesh islands; each strip can be selected as a linked island in Edit Mode.
- [Standing/sitting views](model_review/contact_standing.jpg),
  [bed entry](model_review/contact_prone_side_entry65.jpg),
  [bed loop](model_review/contact_prone_side_loop_mid.jpg),
  [bed rise](model_review/contact_prone_side_rise65.jpg).
- [Native PLAYER front](native/player_front.png), [back](native/player_back.png),
  [hip closeup](native/player_hip_front.png), [native scope](native_review_receipt.json).
- [Checks](checks_status.json), [geometry](actual_strip_geometry.json),
  [posed strip orientations](actual_strip_pose_orientation.json),
  [saved scene readback](model_review/saved_scene_readback.json),
  [visual review](model_review/visual_review.json), [installation](installation_receipt.json).

## Construction and preservation

The user's explicit request supersedes V7's relief-only lower construction.
All four V7 pieces remain byte-identical as authored, including the approved
upper and opaque paired pelvic base. Three strips are cut from that base's
material triangles, interpolating its complete bone field onto both thickness
lanes and real rim walls. No separate nearest-body binding is used for final
strip deformation. Raw skin transfers remain independently auditable.

Every strip is a closed positive-volume surface with no open/nonmanifold/
inconsistently oriented edges or degenerate authoring faces. Centres are
Z78.35/80.45/82.35, widths2.6/2.65/2.1, front slope1.6/rear−0.55,
clearances0.045/0.125/0.205, thickness0.055 native units. The lowest strip
ends at Z77 above the front hip fold. The first trial extended to Z76.13;
two small faces inverted during prone-side rise65. That candidate is rejected:
[diagnosis](rejected_initial_strip/strip_initial_pose_failure.json).
The corrected candidate has no inverted/collapsed outer facets in12 poses;
no faces are skipped by the final orientation check.

[All art parameters](../../../../../tools/body_assets/robert_compact_linen_v8.json)
remain centralized. The existing authoring/native builder concatenates seven
pieces into the same two clothing slots. Only Groin1 geometry, skin-instance
and weight records change in eight TP NIFs. All other native records, including
entire upper,15 skin sets, rig, shared properties/textures,21 DDS,8 FP NIFs,
96-record BODY addon and unrelated installed resources remain unchanged.
Source Robert/Moranar assets are read-only and retain their credits.
No gameplay, balance, save-format or migration change. No commit or ZIP made.

The actual lower has43904 vertices/64280 faces, within the native16-bit limits;
all cloth has66842 vertices. This is intentionally denser than V7 for real
rims. More layers require attention to the per-shape index budget; crowd
performance has not been measured.

## Verification and limits

26 focused checks PASS:14 garment,6 component,3 skin,3 FP. The stricter
all-facet strip pose gate also passes separately. Eight changed NIFs parse.
All four V7 authoring pieces are exact; all eight native uppers and other
non-lower records are exact. Whole15-part skin, UV/full weights/rig and30
DDS/FP/addon assets remain exact. Closed base parity/three logical openings,
alpha/culling, full native concatenation/weights and historical side facets
retain their prior strict gates.

Retain44 current-KF poses,54 lower depth views/6 historical side witnesses,
18 upper posterior views with66 fixed skin attachments and144 upper core
clearance samples per checked pose. Inspect every outer strip facet in seven
actual bed/fold moments plus five standard poses: no inversion or collapse;
minimum normal cosine0.6995. This is a bounded orientation check, not a global
surface-intersection test.

61 final renders preserve24 before/after bed camera pairs. Seven contact
sheets were visually inspected. Saved Blender readback verifies17 current
native parts,16 unchanged skin/upper parts,39 bones, exact posed float32
coordinates, UVs, original custom-normal encoding, packed textures and two
hidden current bed snapshots. Only the exact paired base's reverse faces
are substituted by an equivalent two-sided Cycles sheet. All actual solid
strip faces and native culling remain active; full native faces and proof
are retained in the saved scene.

Native: unretouched F12 standing front/back and hip closeup of an ordinary
female Dark Elf PLAYER use the production BODY records in a private fixture.
The test app exited peacefully; no normal profile/save changed and no test
RACE/NPC/player record is shipped. Native continuous bed transitions, all
races/gear/mattress placements, crowd performance and final art acceptance
remain UNTESTED. Source Robert joint/UV artifacts, small overlap shadows
and near-opening source-normal contact diagnostic misses remain. No global
collision-free claim.

The direct art reference is [previous V7 native assembly](previous_v7_native_body.json).
V4 before-native/garments remain the historical cleft/coverage negative control;
V6 remains the upper-back failure control. They are not relabelled as V8's
immediate predecessor. The installed-before resource and non-lower-block
snapshots were taken from actual V7 before any V8 installation.
