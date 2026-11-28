# Shared female body / Body3 form study

**Current ordinary-character game resource,2026-11-20:**
[Requiem Visuals Robert frame replacer](../../../../optional/requiem_visuals/README.md).
The minimal frame6158 is installed for eight ordinary female races, with
original racial textures and underwear. The failed native9/test race is
removed; archived authoring studies below remain historical evidence.

**Current Dark Seducer authoring input:** [bounded neck-only derivative](robert_neck_study_v1/README.md)
of the minimal Robert frame. The user approves local neck shortening while
retaining the current head size, all other body geometry and the standard rig.
This remains a reusable, uninstalled candidate; the original frame and native9
are preserved. See [V5 model and review](../../dark_seducer/frame_fit_v5/README.md).

**Current authoring direction:** [minimal Robert frame trial](robert_frame_study_v1/README.md).
Clean Robert with only modest shoulder/pelvis widening; original underwear,
weights, UVs and rig retained. Actual matched comparison and editable model
are linked there. This is separate and uninstalled; native9 below remains the
current in-game preview while the new trial awaits user review.

2026-11-18. **WORKING STUDY, not final character art.** The current surface pass
adds the selected linen wraps and own skin/fabric textures to the frozen form7
figure. It is now available in the optional test race as native revision9;
[actual game review](surface_study_v8/native_review/README.md). Head work remains deferred. Robert/Moranar topology,
UVs and rig remain derived and credited; new materials do not change that.
[Credits](../../../../optional/requiem_visuals/THIRD_PARTY_LICENSES/RobertBodyDerived.txt).

- **[Current surface study8 and textured whole-body Blender model](surface_study_v8/README.md)**:
  own linen underwear, skin atlas and cloth material on unchanged form7;
  see its explicit fit, material and pose review status. Native revision9 is
  installed in the optional Requiem Visuals test resource.
- [Frozen form study7 and editable whole-body Blender model](form_study_v7/README.md):
  new breast volume, knee alignment and owned joint binding; actual all-angle,
  contour and weighted-pose evidence. Native delivery now uses this frozen
  figure with surface8; see its explicit
  review status and limitations.
- [Previous pelvic study6 and whole-body Blender model](pelvis_study_v6/README.md):
  roughly10% more sagittal pelvic depth, smooth abdomen/thigh transitions;
  frontal width/rig/weights unchanged, breast construction deferred.
- [Previous profile study5 and whole-body Blender model](profile_study_v5/README.md):
  modest abdomen/thigh depth refinement, unchanged frontal width/rig/weights;
  new breast volume explicitly deferred. No native installation.
- [Previous proportion study4 and whole-body Blender model](proportion_study_v4/README.md):
  gentle waist refinement with prior shoulder/body work retained; source arm
  length, skeleton/bind and weights unchanged. No native installation.
- [Previous shoulder study3 and complete Blender model](shoulder_study_v3/README.md):
  rounded root and owned pose-aware skin weights; native weight export not yet
  implemented. Distant study2 body/leg changes are retained.
- [Earlier whole-body study2 and Blender viewer](anatomy_study_v2/README.md): back/waist, pelvis/thigh and calf/knee geometry corrections; source shoulder joints remain unfinished.
- [Earlier ribcage-only study and four views](ribcage_study/README.md):
  old breast contour disabled, anterior surface reconstructed, no final new
  breast volume. Separate direct-mesh BLEND; no native installation.
- `body.json`, `profile.json` and `review/` still hold historical
  **revision8, shape REJECTED**; the optional test-race NIF has been superseded
  by native revision9. Technical parser/pose checks do not accept oldR8's
  anatomy. [R8 native views/limits](native_review/README.md).
- [R8 snapshots](revision8_reference/README.md), [R7 baseline](revision7_reference/README.md).
  Earlier torso/shoulder sheets below are historical; some use the old gray
  review band. They must not be treated as current ribcage evidence.

- [Shoulder surface before/after](review/surface_before_after.png): revision6
  left/current right, identical cameras/light, unchanged positions.
- [Torso before/after](review/torso_before_after.png): revision5 left, revision6
  right; actual front/profile geometry with identical cameras/light/scale.
- [Shoulders before/after](review/shoulders_before_after.png): revision4 left,
  current right, identical cameras/light; seven current detail views.
- [Actual three-view render](review/body_three_views.png), [three-quarter](review/body_threequarter.png),
  [front comparison](review/comparison_front.png), [side comparison](review/comparison_side.png),
  [rear comparison](review/comparison_back.png). Actual and drawn figures are
  uniformly scaled to equal height. Poses, clothing and head placeholders differ;
this is not an exact metric match. Those historical native views retain their
  source underwear; the selected linen wraps are implemented separately in
  surface study8 above.
- [Editable body scene](review/female_fit_v1.blend), [static review GLB](review/female_fit_v1_review.glb).
  Source Basis/Fit keys, source UV/weights, reference rig and proxy head. This
  authoring rig is not a native KF export. No Dark Seducer armor in this scene.
- `body.json`, `profile.json`: generated snapshots. Single profile owner is
  `tools/body_assets/female_fit_v1.json`; authoring values, not gameplay balance.
- [Native resource boundary](../../../../optional/requiem_visuals/README.md):
  own-path NIF/PNG basecolor, no Robert ESP dependency or enabled record overrides.
  [Current OpenMW evidence](surface_study_v8/native_review/README.md).
  [Playable test-race setup](../../../../optional/requiem_visuals/README.md) and
  [race/NPC/menu evidence](test_race_review/README.md) provide ordinary-game access.
- `build_report.json`, `asset_verification.json`, `scene_verification.json`:
  bounded source/native/BLEND/static GLB checks, not complete game acceptance.

Revision2 broadens the shoulder frame by up to3 native units per side and the
pelvis by25% with8% depth gain. Waist lobe gain0.24 (previously0.14). Revision3
fills the knee/calf/ankle joint and arms/elbows. [Rest-band measurements](proportion_review.json)
retain knee width+26.2%, calf+29.3% and lower ankle transition+10.5% versus
revision2. Revision4 adds patella/tibial/calf-head/Achilles/elbow/clavicle/back
landmarks; its [historical receipt](revision4_reference/anatomy_review.json)
records Y-only changes up to0.4121 versus revision3. [Landmark comparison](review/anatomy_before_after.png)
shows those leg/elbow regions, unchanged since revision4; [leg comparison](review/legs_before_after.png)
remains valid because revision5 does not change leg geometry.

Revision5 flares the lower neck and softens the shoulder slope/caps through
`upperTransition` in the same continuous field. The entire Neck part is no
longer fixed: only its upper head-attachment ring at original Z>=122.5 is exact.
Coincident Chest/Neck points retain their shared coordinates. Hands/feet,
39 bones/bind transforms,17 meshes/10730 vertices, source UV/topology/weights
and native scale stay intact. [Historical geometry delta versus revision4](revision5_reference/upper_transition_review.json)
is at most0.7511 native units; maximum displacement versus Robert3.2434,
minimum then-current sampled native-vertex field Jacobian0.6496. These are field measurements, not final anatomy.

Revision6 adds a compact front-arm fold (volume0.95) and anterior chest
contour: lowering1.5 native units, excess projection scale0.84 about Y6.5,
midline setback0.60, with smooth regional fades. Skin and overlapping source
underwear receive the same field. Source cut, bones, UVs/weights, hands/feet and
lower body stay intact. [Revision6 native delta versus revision5](revision6_reference/torso_review.json)
is at most1.9584 native units. Anatomical/art acceptance remains pending.

Revision7 uses local angle-weighted shoulder normals with0.65 blending and
45-degree complete-link hard splits. Maximum normal rotation6.1933 degrees.
[Historical native comparison](revision7_reference/surface_review.json) verifies only normal-array bytes change:
all coordinates/UV/topology/weights/bones remain exact versus revision6.
[Archived cap probes](revision6_reference/cap_probe.json) did not expose the
highlighted closure surfaces in two offline views; native tiny overlaps remain
unresolved, with no closure-face removal/insetting.

TESTED for revision8:14 asset suites plus native NIF parser; BLEND/source/Fit/UV/
weights/sidedness and static GLB/bounds; four actual views and shoulder details.
Revision8 delivered test-race native assembly: front/profile and held Self cast
with raised arms, no Lua errors. These are selected views, not a full motion
matrix. Timed walk/cast evidence remains in [revision6 native review](native_review_revision6/README.md).
Historical [revision2](native_review_revision2/README.md), [revision3](native_review_revision3/README.md),
[revision4](native_review_revision4/README.md), [revision5](native_review_revision5/README.md)
and [revision6 geometry](revision6_reference/README.md) keep their actual revisions.

Preview corrections: native skin is one-sided, underwear two-sided. Cycles uses
backface transparency/64 bounces and renders the reopened saved BLEND. Offline
silhouette review disables body shadow rays because overlapping source BODY
caps produce shadow acne; the native fixture also has no shadows. The misleading horizontal source-height gray band is removed in revision8;
its main views show actual native underwear. Native underwear design is retained;
geometry follows the field. Ribcage studies use direct candidate geometry/normals
instead of re-deforming target normals through a source Basis shape key.
These settings do not prove manifold/PBR quality. The native reversed duplicate
pelvis face remains in NIF/BLEND; static glTF removes that one duplicate.

KNOWN ISSUE / UNTESTED: coarse inherited arm-cap/joint contours, tiny source underwear/cap overlaps,
final skin/head/hair, cap/self-shadow behavior under final lighting, all-race/
clothing and full animation/combat/casting/furniture matrix. Б4 armor consumer
is STALE for fit; refit after body review. No global NPC/creature replacement.
The user's RU profile separately enables the optional test-race addon;
existing characters remain unchanged. [Contract](../../../DESIGN/CHARACTER_VISUALS.md).
