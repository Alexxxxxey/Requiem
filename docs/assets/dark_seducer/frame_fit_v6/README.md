# Dark Seducer V6 — armor construction / конструкция доспеха

DECIDED / IMPLEMENTED authoring candidate. The existing V5 body, head and
39-bone reference skeleton are retained. Native delivery, complete animation
contact and final user art acceptance remain UNTESTED.

Открыть [полную модель в Blender](armor_full_body_view.blend).

- [Доспехи с четырёх сторон](armor_turnaround.png)
- [Общий вид до и после](armor_before_after.png)
- [Все крупные планы](armor_details.png)
- [Кираса до и после](detail_armor_chest_before_after.png)
- [Наплечник до и после](detail_armor_shoulder_before_after.png)
- [Юбка и пояс до и после](detail_armor_waist_before_after.png)
- [Сапог до и после](detail_armor_boot_before_after.png)
- [Проверочные позы](armor_poses.png)
- [Все двенадцать видов поз](armor_pose_gallery.png)
- [Восемь ракурсов доспеха](armor_all_angles.png)

## Design and implementation

Continue the approved Б4 silhouette and dark-grey metal/dark-green cloth
palette. Keep compact forward shoulders, closed chest/open abdomen, open
central back, leather fingers/feet and bare knees. No new anatomy direction.

The cuirass gains actual formed leaf panels and a separate curved underbust
band over its unchanged opaque backing. The crescent and pendant follow the
new outer surface. Pauldrons gain a continuous domed profile and turned-down
edges, with a slightly smaller XY footprint than V5.

The skirt gains twelve cloth panels with outward folds on free rear/hem
regions, narrow sewn seams and a faced hem with a small front/back drop.
Keep the old cloth grid and zero added folds under the plates; extend only
the bottom edge rather than moving every row/weight. Cloth remains continuous
and uses the existing bounded Pelvis/Thigh owner. The belt gains a leather tongue,
keepers and engaged buckle pin. Hip attachment review is recorded separately
below; a plausible still render alone is insufficient for pose acceptance.
The original V5 hip-plate footprint is retained to preserve hand clearance.

The leather shoes gain a rounded rear last, a closed heel derived from the
same sole outline and a welt. Calf and forearm closures gain actual leather
tails, keepers and buckle pins. Metal stays off fingers, feet and knees.
Surface roughness and small procedural detail are adjusted within the agreed
palette; these are Blender authoring materials, not final baked game maps.

All art numbers live in
[the V6 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v6.json).
Body input remains `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.
The original Robert and Westly installations are read-only. No Oblivion or
Fullrest mesh/texture is copied. Historical V1–V5 profiles remain explicit
inputs to the same renderer; no parallel asset pipeline is introduced.

## Evidence and limitations

Final build/check receipts and the actual-image comparison recipe live in
this directory. Before/after images use the same cameras and crops; only
uniform display resize and labels are applied. The drawn concept remains an
approximate design reference, not geometric proof.

TESTED / bounded final authoring review:

- [Six saved scenes](scene_verification.json): original BODY geometry/UV/full
  weights and actual39-bone rig; armor bindings/materials and rest coverage.
- [Six rest groups](geometry_fit_review.json) and
  [six posed cloth ROIs](pose_cloth_fit_review.json): existing finite probes.
- [Upper construction](upper_fit_review.json): opaque backing exactly V5;
  five new plate bodies closed, no measured BODY crossings, gap≥0.507433
  native; shoulder XY smaller than V5. Raw UpperArm contacts remain separate.
- [Shoe construction](construction_fit_review.json): closed components,
  positive heel/sole overlap and bilateral source-foot coverage in T/step/sit.
- [Head/neck regression](neck_geometric_audit.json), four Head poses and
  [upper](upper_hair_actual_check.json)/[lower hair](hair_drape_actual_check.json),
  [roots](hair_root_gap_review.json)/[crown](crown_clearance_review.json).
  Upper exposed skin/helmet crossings0; intended buried roots remain explicit.
- [Exact V5 hip geometry](hip_geometry_baseline_v5_comparison.json): all21
  objects and evaluated triangles match in five poses, maximum difference0.0.
  [Known pose contacts](hip_pose_known_issue.json) and their
  [baseline comparison](hip_pose_baseline_comparison.json) are not PASS.
- Forty actual gallery images,15 sheets, seven editable scenes and the
  [final visual review](visual_review.json); input/image hashes retained.

The preserved Hip/body and Hip/continuous-cloth transverse crossing witnesses
equal V5: T/A/cast0/0, step627/34, sit366/2752 triangle pairs. Pair counts are
diagnostic witnesses, not numbers of independent defects or penetration depth.
Directional first-hit cloth depth changes with the new free hem; that metric
does not prove solid penetration or swept collision clearance.

Known unfinished production work: head/BODY rings are not welded production
topology; final skin/face/hair/armor maps and native equipment/animation binding
are pending. Existing segmented arm-cap contacts require their own review;
bounded rest/pose probes do not certify all-surface clearance.

Hip articulation is a KNOWN ISSUE. The side leaves retain the V5 analytic
cloth field and bend with it; the central shield retains its rigid reference
owner. Rigid single-bone, constant DQ and local cloth-frame experiments made
seated contact worse and are not shipped. Historical failed measurements and
their exact profile are retained in [negative controls](qa_negative_controls/README.md).
The final candidate keeps the original hip geometry and cloth grid under
the metal; compare the actual five-pose witnesses with V5 rather than claiming
zero contact. In particular, simplified stride hands can cross the plates,
and seated cloth/shield/side-leaf contact remains unfinished production work.

No installed NIF, race/creature/global replacement, gameplay balance, save
format, migration, commit or ZIP is produced by this authoring task.

[Reproduction commands](../../../DEVELOPMENT.md#dark-seducer-concept-fit-and-head-on-minimal-robert--2026-11-19).
