# Dark Seducer — neck correction V3 / исправление шеи

HISTORICAL: its small/narrow head and excessive neck span are superseded by
[V4 proportion correction](../frame_fit_v4/README.md). Retained as the measured
before input and a negative proportion control, not current accepted anatomy.

IMPLEMENTED; bounded authoring checks TESTED / PASS.
Native OpenMW delivery and final user art acceptance remain UNTESTED.

**Latest audit — KNOWN ISSUE:** the head is too small/narrow and the neck span
is excessive relative to the full figure. [Measured review and reference
scope](proportion_audit/README.md). Earlier bounded contour/attachment checks
do not establish correct anatomical proportions. No proportion correction is
implemented yet; V3 is an unaccepted candidate.

Открыть [модель целиком](armor_full_body_view.blend) или
[голову отдельно](head_review.blend) в Blender.

- [Шея в профиль: до и после](neck_profile_before_after.png)
- [Отдельное исправление заднего контура после отвергнутой посадки](neck_contour_before_after.png)
- [Шея с воротником: до и после](neck_collar_before_after.png)
- [Спереди, сзади и в три четверти: до и после](neck_views_before_after.png)
- [Текущая голова с четырёх сторон](head_turnaround.png)
- [Наклоны и повороты головы](neck_head_poses.png)
- [Полный доспех](armor_turnaround.png) и [крупные планы](armor_details.png)

## Cause and scope

The user rejects V2's neck, especially its profile. The CC0 head's lower neck
was about3.04 native units behind the frozen BODY attachment and1.03 below it.
Pulling that mismatch into a short transition produced an S-profile and a
pinched front/side neck. The earlier source/UV/eye checks did not certify
the shape of that transition. Normal transfer could not repair its geometry.

V3 corrects the head assembly position by `[0,+3.04,+1.03]` native units.
The placement-only preview still retained a strong rear-neck hollow and was
explicitly rejected by the user. V3 therefore also reshapes the owned posterior
neck through nativeZ131.03 using a smooth section profile with a small gentle
concavity.179 head vertices move only inY, at most1.09544 native units;
X/Z, front face and upper skull outside that support remain unchanged.
The same face basis, eyes, brows and helmet move together. Existing
boundary fitting now handles a small width/edge adjustment rather than the
large misplaced-neck deformation. The head-only normal-transfer fade ends at
sourceY5.50 rather than5.70. No claim of an exact welded or mathematically C1
join is made: the two existing rings still overlap.

Frozen BODY JSON remains
`6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`.
Its vertices/UV/full weights/bone hierarchy/bind transforms stay unchanged;
the shared reusable body is not sculpted again. The CC0 extraction, license,
face topology/UV, existing mouth/ear/color work and selected Б4 coverage/palette
are retained. [Facial provenance](../../../../tools/body_assets/seducer_head_v1/README.md).
Westly remains a read-only style reference.

The helmet follows the corrected head. Free hanging hair follows a posterior
envelope of the actual T/A/cast/stride/sit BODY and armor surfaces, including
ring caps and samples between sections. Its lower lengths return toward the
old body-relative drape while roots stay on the new head. No clipping or flat
tip cutting. The collar gains a t² upper flare:0.40 native at the sides and
1.15 front/back, retaining the lower joint. This is authoring fit, not native
hair simulation or all-animation clearance.

## Evidence and limits

[Build report](armor_study_report.json) pins the current renderer/profile/body.
[Scene readback](scene_verification.json), [rest coverage](geometry_fit_review.json)
and [posed-cloth regression](pose_cloth_fit_review.json) retain the existing
bounded consumers. Actual views and matched-camera comparisons are recorded
in [the image recipe](comparison_recipe.json), without image retouch or redraw.
V2's failed neck is preserved as the before input; rejected shape trials are
not accepted outputs.

[Neck geometry regression](neck_geometric_audit.json) now samples the complete
posterior contour up to eye height, not only the low attachment. V2 and the
placement-only preview are negative controls; both are rejected by the guards.
Against the rejected placement, forward return1.192→0.152 native and low-base
ridge0.269→0.073. These are declared art-regression witnesses, not anatomical
standards or proof of a mathematically C1/welded joint.
[Four actual Head-bone diagnostics](neck_pose_diagnostic.json) and
[their eight PNGs](neck_head_poses.png) show nod±15° and turn±30°;
the sampled attachment drift is at most4.35e−6 native. The previous visible
skin crossing at the collar rim is absent in these views. Unsigned collar
distances0.392–0.485 are samples, not a complete collision certificate.

Six saved-scene readbacks, six rest-geometry groups and six posed-cloth cases
PASS. [All five posed hair checks](hair_drape_actual_check.json) report minimum
gap0.219996 with no sampled/triangle crossings. [Crown probes](crown_clearance_review.json)
retain positive radial clearance. Actual40 renders,14 review sheets and
[unlit silhouettes](silhouette/silhouette_recipe.json) are retained.

KNOWN ISSUE / unfinished: exact ring welding and production neck/facial
skinning, full motion/equipment/hair clearance, final UV/baked maps and native
lighting/animation remain separate acceptance. A small lower attachment step
remains where the two rings overlap. Bounded authoring
checks do not certify every animation or production anatomy.
No new native head/armor NIF, installed creature/global replacement, gameplay,
balance or save-format change. The installed body preview remains native9.

[Previous V2](../frame_fit_v2/README.md) ·
[Current art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v3.json)

