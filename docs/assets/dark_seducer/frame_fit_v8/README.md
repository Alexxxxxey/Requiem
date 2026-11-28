# Dark Seducer V8 — formed boots and distinct leather/metal

DECIDED / IMPLEMENTED authoring candidate. The user authorizes correcting the
front/rear boot shape and making leather/metal visibly distinct. Bounded
saved-scene/geometry/material checks are TESTED; native export, complete motion
and final user visual acceptance remain UNTESTED.

Открыть [полную модель в Blender](armor_full_body_view.blend).

- [Сапоги спереди и сзади: до / после](boots_before_after.png)
- [Кожа и металл: до / после](materials_before_after.png)
- [Сапоги в четырёх ракурсах](boot_turnaround.png)
- [Вся фигура](armor_turnaround.png)
- [Проверочные позы](armor_pose_gallery.png)

## Design and implementation

The selected [2D front/rear guide](../../character_visuals/dark_seducer_boot_front_rear_v1/README.md)
informs shape, not literal anatomical measurements or every incidental trim.
Retain Б4 coverage/palette, compact toe, thin sole/low heel, natural outward
foot asymmetry and shin-only metal. V7's irregular posterior loft is replaced
by a controlled formed counter and gradual ankle/shaft taper, constrained by
actual source-foot/ankle clearance. A fitted counter facing, arched top seam
and rear construction seam clarify leather footwear construction.

The first shaped trial retained a deep undercut just above the rear sole.
Fill that low rear wall to the formed counter's footprint and fade the support
upward. The shared sole/heel follows the resulting footprint; facing edges
sink into the upper rather than hanging free. All new upper/facing/seam pieces
use the existing nearest-source-triangle/barycentric Foot/Calf binding. Source
BODY, source weights and rest/posed skeleton are not changed.

Leather is matte black with fine pebble grain and variable roughness. Metal
is dark grey with directional brushing and stronger reflections; edge metal
has a sharper highlight. The Skin/head/hair/cloth graphs remain unchanged.
These are procedural Blender authoring materials, not baked OpenMW maps.
Extend the existing renderer/material owner; historical profiles keep their
original numeric/material branch. Central art settings are in
[the V8 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v8.json).

## Evidence

TESTED / bounded final:

- [Six saved scenes](scene_verification.json) and
  [six rest probe groups](geometry_fit_review.json): actual BODY/UV/full source
  weights/39-bone rig and declared source-Ankle binding read back successfully.
- [Footwear construction](construction_fit_review.json): closed upper/sole/heel,
  six-direction bilateral source-foot coverage in T/step/sit, positive overlap.
  Minimum upper/sole overlap0.023186 native. No missing/uncovered witnesses.
- [Actual foot flex](foot_flex_review.json): both feet rotate±15°relative to
  calves; minimum sampled clearance0.035690 native. Four actual PNGs in
  [foot_motion](foot_motion/) inspected, with image hashes retained.
- Actual rear-wall guard clips the mesh in the Z0.08–1.1 support band.
  Maximum undercut excess0.0 on both sides against0.03 native tolerance.
  [Old-shape negative control](qa_negative_controls/heel_wall_old_shape.json)
  rejects the prior0.412 undercut. Historical V7 has no optional wall guard.
- [Five-pose frozen guard](boot_revision_review.json): all17 BODY/11 head/
  236 non-Boot armor objects, including Shin, match V7 with coordinate error0.0;
  topology/UV/full weights/binding and actual rig also match.
- [Material graph regression](material_graph_review.json): six exact legacy
  graph checks, three active material models and six rejected invalid-graph
  controls. [Seventeen protected graphs](protected_material_graph_review.json)
  match V7 exactly ([reproduce](reproduce_checks/check_protected_materials.py)).
  [Final visual material inspection](material_visual_review.json).
  The [material-only trial](../frame_fit_v8_material_trial/material_trial_review.json)
  separately retains equal geometry under the old/new materials.
- Forty-four gallery PNGs,19 actual-image sheets, four foot-flex PNGs and seven
  editable scenes. [Visual review](visual_review.json) and
  [sheet recipe](comparison_recipe.json) pin actual input/image hashes.

Before/after sheets use V7 images with the same cameras, framing and light.
Only crop/uniform resizing/labels are applied; no model contours are painted.
Source profile SHA256: `72f7d6e6501da8b7aaf9885c5e45375be10cb544936774cffdbc9516d1660030`.
BODY remains `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.

## Limits

Finite geometry/foot-flex witnesses are not complete solid containment,
native animation testing or artistic acceptance. Sole arch/profile refinement
is still possible. Grain is fairly even and some existing cuirass faces retain
very glossy/faceted highlights. The inherited hip metal bends with cloth;
hand/hip/seated contacts, head/BODY weld, final UV/maps and production binding
remain unfinished. No global character/anatomy replacement is authorized.

This task writes no installed NIF/texture/creature/race, external dependency,
gameplay balance, save format, migration, commit or ZIP. V8 remains an editable
authoring candidate and has not been installed.
