# Bed trunk, first-leg transfer, arms and pillow — 2026-11-22

DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded. Final user visual acceptance
remains pending. Earlier previews in this chat were rejected, not installed.
The final six owned lowpillow files match the tested staged banks.

![Corrected mount](entry_front.gif)

[Top view](entry_top.gif), [settled front](female_front_staging.png),
[settled top](female_top_staging.png), [trunk comparison](mount_comparison.jpg),
[arms comparison](arm_comparison.jpg), [prone comparison](prone_comparison.jpg).

## What changed

Recline Pelvis and the whole local spine on one orientation clock while its
translation stays near the seat edge. Advancing the rib cage against an upright
pelvis caused the rejected torso fold. Route the first foot toward the foot end,
resolve its knee circle with minimal axial femur turn, plant the palm behind/
beside the torso and carry the braced elbow outward. Retain the last floor foot
until2.4s; palm/floor-foot bearing overlaps for0.233s in the fixture.

Reuse the existing triangle support fitter for free/released hands in the torso
frame while reclining. Keep world-space support for the supine rest settle.
The old unrefined supine waypoint left Head raised and staging arms awkward;
use the actual refined supported supine pose instead, settling during2.7–3.1s.
Hands then leave the brace toward the abdomen and Head reaches its pillow.
The later roll retains the requested delayed headward hand movement.

For prone lowpillow rest, shift Head target6 units footward (-42→-36) so pillow
height does not lift the upper chest. Limit/regularise the spinal fitting angles,
plant palms, include wrist skin in arm bearing, keep the right forearm outside
Head, clear palm/pillow contact and separate the crossing feet during the roll.
Body, pillow and bed geometry, group IDs, durations and runtime/save owners remain.

## Evidence and limits

- [Regression](regression.json): actual packed KF, both ordinary Robert bodies/
  sides/choices,60Hz geometry. First-leg axial turn95.93→2.03°, maximum trunk
  chain bend83.26→28.40° (the remaining maximum is upper-back curvature), prone
  spinal segment slope30.07→13.00°. Staging Head gap at3.1s is0.602 unit versus
  11.303 before. Prone full-skin minimum bedding gap remains0.135 unit. These
  are geometric diagnostics, not force or anatomical acceptance claims.
- [Full entry](entry_contacts/audit.json) / [triangles](entry_contacts/contacts.json)
  and [complete prone loop](rest_contacts/audit.json) /
  [triangles](rest_contacts/contacts.json):60Hz FK both sexes/sides;30Hz rendered-
  side hands/forearms versus torso/Head/Neck and opposing-hand/leg triangles.
  No tested intersections. Adjacent skin seams, clothing and all outfits are
  outside those checks. [Later roll regression](roll_check/receipt.json) passes.
- [First-leg frame sheets](final_mount/sheets/female_front_1.jpg):49 rendered
  poses per sex and front/top view at30Hz over1.5–3.1s, examined across the
  iterations; final changed settling frames were rechecked. Other sheets are
  alongside this file. [First-leg FK](final_mount/audit.json),
  [whole-entry FK](entry_contacts/audit.json). Final staging was also viewed at
  full resolution, and the hidden arm was checked from the reverse side.
- [Structure](bank.json), [80 support tiers](tiers.json),
  [rest support](support.json), [OpenMW parsers](niftest.json):1552 finite groups
  per rig, original standing endpoints, closed loops and fixed root. Clocks
  remain unchanged: ordinary entry/rise6.4s prone and4.8s supine; rest6.867/5.6s.
  Scoped preservation retains582 complete other groups per rig and all supine
  rest intervals.970 groups may change. Both main/hammock banks are byte-identical.
- [Native receipt](native.json), [log](native.log), [staging screenshot](native_staging.jpg),
  [fixture](native_fixture/openmw.cfg): four normal-speed actual night-rest-owner
  NPC cycles on original female/male Robert and both choices, with2.2s rest then
  complete rise/return. All PASS. Known accessible side of an unowned clone of
  the installed Shenk’s Shovel bed; selection/duration are QA controls. This
  final native test does not exercise a complete breathing-loop wrap, PLAYER
  menus/current-save replay, every route/placement or native beast appearance.
  [Female prone](native_case_1.jpg), [male prone](native_case_2.jpg),
  [female supine](native_case_3.jpg), [male supine](native_case_4.jpg).
- [Installed hashes](installed.json), [preserved geometry](preserved.json):47
  owned bed NIFs and two Robert references unchanged. Requiem-only art/profile/
  tool changes; no external dependency, gameplay balance, localization, save
  schema/migration, ZIP or commit changes.

Full route checks remain deferred until the user’s manual visual review.
Approach-turn/last-step refinement remains proposed, not implemented here.

## Important implementation files

- `tools/bed_sleep_study.py`: existing sleep fitter, shared palm support and
  supported staging/entry/roll. `tools/test_bed_prone_mount.py`: current regression.
- `tools/animation_assets/furniture_study/sleep_variants_v1.json`: scoped art.
- `Animations/{xbase_anim,xbase_animkna}/requiem_bed_lowpillow.{kf,yaml,trial.json}`:
  six installed owned files. Authoring inputs remain under
  `docs/assets/sleep_motion_20261120/{sleeping_idle,laying_sleeping}/{rig}/lowpillow/`.
- `docs/DESIGN/NPC_AI.md`, `docs/KNOWN_ISSUES.md`, `docs/CHANGELOG_DEV.md` and
  `docs/DEVELOPMENT.md`: current status, limits and commands.

No commit created; HEAD at completion: `3c597cd`. Next: user restarts OpenMW for
fresh KF resources and reviews the new acting; complete route/placement checks
only after that manual review. No implementation questions remain open.
