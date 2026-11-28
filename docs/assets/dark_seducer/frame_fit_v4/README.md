# Dark Seducer V4 — head proportions / пропорции головы

HISTORICAL: its neck length remains artistically unaccepted. The user approves
[V5's bounded local neck shortening](../frame_fit_v5/README.md), preserving
this model as the same-camera before/reference input.

IMPLEMENTED / authoring candidate. Body/rest/cloth/neck/head-pose checks TESTED
in their bounded scopes; native OpenMW delivery and final user art acceptance
remain UNTESTED.

Latest user review — KNOWN ISSUE: the neck still looks too long/slender in
the full figure. The head-count and clavicle-proxy bounds do not settle that
art question. A further local neck shortening is proposed, not implemented;
this candidate is not artistically accepted. Current model/profile stay unchanged.

Открыть [полную модель](armor_full_body_view.blend) или
[голову без шлема](head_review.blend) в Blender.

- [Полная фигура до и после](proportions_before_after.png)
- [Профиль головы и шеи до и после](neck_profile_before_after.png)
- [Голова с четырёх сторон](head_turnaround.png)
- [Модель в доспехах](armor_turnaround.png)
- [Шлем и лицо](armor_helmet_details.png)
- [Наклоны и повороты головы](neck_head_poses.png)

## Change and preserved inputs

The user approves correcting the small/narrow head and excessive neck span
identified in the [V3 full-figure audit](../frame_fit_v3/proportion_audit/README.md).
The existing renderer now defaults to the separate
[V4 art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v4.json).
The frozen reusable Robert BODY/rig remains exactly the same input
`6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`.
No new body sculpt, outfit coverage/palette change or skeleton variant.

Head source scale changes6/7/7→8.5/8.5/8.5: approximately21.4% more height/depth
and41.7% more width, restoring the foundation's transverse proportions.
Chin anchor125.33→123.168 native, front offset−0.31→−1.0. These are selected
authoring fit values, not universal anatomical norms. Eyes/iris and the
head-relative helmet controls follow the new size/placement.

The same pinned CC0 facial foundation is [re-cut separately as V2](../../../../tools/body_assets/seducer_head_v2/README.md)
at sourceY5.720271444177964, retaining source-face/per-corner UV provenance:
4233 vertices,4208 polygons and one48-node open boundary. The original V1
head source and V1–V3 studies are preserved. Westly remains a read-only style
reference; none of its assets is copied.

The existing boundary fitting now continues through the throat/nape to
sourceY6.30 with a smooth frontal protection gate0.85–1.15. The chin/anterior
face at source-front≥1.15 stays outside that fit. This avoids squeezing the
whole size mismatch into the half-unit strip below the chin. Head-only normal
transfer ends at sourceY5.755; shading is not a geometry substitute. The old
V3 posterior displacement patch is absent. The two rings still overlap,
rather than forming a welded production surface; no exact C1 claim.

Existing35 hair clusters retain their BODY-relative lower paths/length and
V3 thickness. Thin roots return to that thickness below the helmet edge;
one fitted root control and no covered-control inset avoid skin/metal
crossings caused by the previous root placement. The closed root cap is set
0.04 native under the scalp to remove a visible floating gap. This intentional
short root ingress is recorded separately from exposed-strand errors; it must
not be described as zero hair/skin intersections everywhere. No new hair simulation.

## Measurements and evidence

[Actual neutral front/profile and measurements](proportion_review/measurements.json)
use the same orthographic cameras/canvas as V3. Only fixed crops, uniform
display resize and labels compose the [comparison recipe](comparison_recipe.json);
model contours are not redrawn or retouched.

The source chin anchor and nearest evaluated skin point are both reported by
[the independent neck/proportion check](neck_geometric_audit.json). Their
slightly different numbers reflect Subdivision, not a change of definition
hidden between versions. Clavicle height is a bone proxy, not clinical neck
length. Head-size bounds describe this asset direction.

V4's wider/deeper skull changes the eye-height posterior chord. The checker
therefore bounds *additional fitting excess* over an independently affine-
placed unfitted CC0 mesh, retaining the old0.60-native allowance. Raw chord
is advisory; V3 retains its historical absolute guard. The independent
[full-source witness](proportion_review/source_posterior_comparison.json)
and [read-only reproduction](proportion_review/source_posterior_comparison.py)
show why the original source itself exceeds the old absolute value at this
larger scale. Forward return, lower-ridge and other existing limits remain.
The current neck is not straightened merely to remove natural nape curvature.

Final [saved-scene readback](scene_verification.json),
[six rest-coverage groups](geometry_fit_review.json),
[six posed-cloth cases](pose_cloth_fit_review.json) and
[independent neck/proportion regression](neck_geometric_audit.json) PASS.
Evaluated skin/chin gives stature/head8.0346 and clavicle proxy/head0.5232;
the retained cage chin gives8.0260 in the neutral-image receipt. The difference
is explicitly reported. Maximum sampled longitudinal tangent is19.943°,
median3.155°; attachment distance0.0751 native. V3 negative control fails all
three new proportion bounds while its previous geometry checks remain valid.
[Protected-face audit](head_face_preservation.json) retains2013 vertices and
the chin exactly from the initial V4 affine fit.

[Four actual Head poses](neck_pose_diagnostic.json), nod±15° and turn±30°,
retain sampled attachment drift≤7.46e−6. All eight PNGs were inspected; no
evident skin crossing at the collar rim. Unsigned sampled collar distances
are≥0.381, not a complete collision certificate. One turn shows a small
under-jaw fold/shadow; this is not a no-self-intersection guarantee. UV/finite
geometry success alone does not establish realistic anatomy or user acceptance.

[Upper hair/helmet review](upper_hair_actual_check.json) reports35 actual hair
meshes, zero exposed-skin crossings/penetration meshes and zero crossings with
all20 helmet meshes. The declared buried-root section is the closed cap plus
its first two short triangle strips (maximum0.491 native):2310 candidate
root/skin crossings and3102 negative root probes are explicitly recorded,
not erased or described as zero intersections. All35 closed caps are
[inside the scalp](hair_root_gap_review.json), eliminating the floating root
gap. [Hanging-hair review](hair_drape_actual_check.json) checks the five saved
poses separately: minimum sampled gap0.219993 native and zero detected lower
crossings. [Crown clearance](crown_clearance_review.json) measures20753 nodes/
face-centroids against the actual evaluated head, minimum radial gap0.173051
native. These finite authoring checks are not native hair
simulation, all head-turn/pose clearance or final hair-style acceptance.
[Twelve-view visual review](head_helmet_visual_review.json) records the actual
PNGs/receipts. The four read-only [reproduction helpers](reproduce_checks/)
accept the study directory/profile; their hashes match the executed receipts.

## Reproduce

Use the V4 commands in [DEVELOPMENT](../../../DEVELOPMENT.md#dark-seducer-concept-fit-and-head-on-minimal-robert--2026-11-19).
The [neutral review helper](proportion_review/reproduce_measurements.py) accepts
`--scene`, `--profile` and `--output`; it
reads saved geometry and checks the source BLEND hash without saving it.
Generate its two PNGs/measurements before composing the V4 sheets. The
historical V3 comparison and original BODY must remain unchanged.

KNOWN ISSUE / unfinished: production neck/facial skinning/welding, full motion
and equipment/hair clearance, final UV/baked texture maps and native animation/
lighting acceptance remain UNTESTED. No new NIF, creature/race/global NPC
replacement, installation, gameplay, balance or save-format change.

[Historical V3](../frame_fit_v3/README.md).
