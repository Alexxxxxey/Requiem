# Supine rest and corrected hip silhouette — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded. Continue the approved rest
refinement on ordinary Robert. The user rejects the first trial's marked hip/
thigh crease; that trial is retained as a negative example, not installed.

![Rejected trial and corrected silhouette](hip_comparison.jpg)

The prior-point knee pole became lateral when nearly straight legs were drawn
closer, twisting the thighs66–80° around their long axes. Keep the knee plane
relative to Pelvis instead. The corrected resting turn is below4.22° and the
visible hip/thigh contour is continuous in the inspected side views. Original
body geometry, bedding and pillow shapes remain unchanged.

Foot separation is about26 units versus38 before. Knees bend6° rather than
locking nearly straight. Hands rest asymmetrically over the abdomen; support
uses actual Chest/Groin triangles beneath palm vertices, avoiding both radius-
peak hovering and percentile-based penetration. The same fit clears the late
entry trajectory with anticipation/smoothing. Settle to the new goal over the
last1.6s, activating hand support during2.7–3.0s.

The loop lasts5.6s versus1.7s. Head vertical motion is about0.067 unit versus
0.67; Chest about0.132 versus0.263. Head is stabilised as a leaf without moving
the clavicle chains. [Female side](female_front.png), [female top](female_top.png),
[male side](male_front.png), [male top](male_top.png).

![Rest loop at normal speed](rest.gif)

## Verification and limits

- [Regression](regression.json): both Robert bodies/sides, supported hip/back/
  heels/head, softer knees, limited thigh turn, quiet breathing and loop seam.
  The prior installed rest fails the width/head/rhythm criteria. The rejected
  hip trial fails the axial-turn check. The preceding palm/floor-foot overlap
  remains valid. All776 prone groups per rig and unrelated knots are retained;
  early ordinary supine entry through2.7s differs by less than0.00001 unit.
  Reverse error is below0.001 unit.776 supine groups per rig may change.
- [Rest FK](rest/audit.json), [entry FK](entry/audit.json):60Hz on both sexes/
  sides; [rest](rest/contacts.json) and [entry](entry/contacts.json) triangles at
  30Hz on the rendered side for both sexes. No tested opposing-leg/hand or
  hand/forearm versus torso/head crossings remain. The checked late-entry
  interval is3.1–4.8s, not the entire approach or earlier body contact history.
  Adjacent skin seams, clothing and forces are outside these triangle checks.
- [Render equivalence](render_equivalence.json): rendered poses match the
  final packed bank within0.00001 unit. Retain169 rest frames for each sex and
  52 female settling frames. Representative views/frames were inspected;
  this is not a claim of manually inspecting every frame at full resolution.
- [Bank checks](bank.json), [tiers](tiers.json), [parsers](niftest.json):1552
  finite groups per rig, original stand endpoints, closed loops, root and all
  80 support tiers. The5.6s loop fits the existing slots; only the supine loop/
  rise markers extend by3.9s. Supine entry/rise stay4.8s, prone6.4s.
- [Native receipt](native.json), [observed wraps](native_loops.json),
  [log](native.log), [fixture](native_fixture): actual night-rest-owner cycles
  on female and male Robert, normal speed, one known accessible side of an
  unowned clone of the installed Shenk's Shovel bed. Each rests about12.2s,
  shows two actual loop-clock wraps and completes rise. Both PASS.
  [Female](native_case_1.jpg), [male](native_case_2.jpg). Disposable configuration/
  world only; pose selection and rest duration are QA controls. Normal saves/
  configuration are untouched. This does not test PLAYER menus or every route.
- [Installed hashes](installed.json); [preserved geometry](preserved.json):47
  bed meshes and both original body references match. Main/hammock banks are
  byte-identical to the pre-task snapshot. Authoring keeps the original fitted
  supine reference for the accepted prone roll. No gameplay owner, random choice,
  balance, localization, save schema, dependency change or migration.

UNTESTED: final user acting approval, PLAYER UI/current-save replay, native beast
appearance, every bed placement, outfit or replacement body. Both rigs are built;
the beast fit is an authoring proxy. Full route checking stays deferred and the
approach-turn/last-step refinement remains proposed. No commit or ZIP.
