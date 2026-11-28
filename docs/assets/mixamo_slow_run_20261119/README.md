# Mixamo Slow Run on original Robert — 2026-11-19

**Current installed revision:** [original source cadence and slower ordinary
Run](source_timing/README.md). The initial KF, installation receipt and previews
on this page are historical; the original source motion/retarget map remains
the authoring input. Current loop is0.733333s, with unchanged poses/travel.

INSTALLED TRIAL / TEST / NOT FINAL. Native acceptance UNTESTED.

The user selected `Slow Run.fbx` after discussing a reference-driven workflow.
This first step transfers the selected clip directly onto the unmodified
Robert bind/skin, before attempting Kimodo-guided variants. The imported
motion carrier is explicitly Mixamo bind-relative data, **not** SOMA data or
new Kimodo inference. The user's subsequent explicit request promotes these
exact candidate bytes to the existing runtime KF path; v4 is archived.
[Installation receipt](installation.json), [installed checks](installed-check.txt)
and [installed niftest](installed-niftest.txt). The active OpenMW profile already
loads the repository; no profile settings were changed. Restart the game and
review forward Run with weapons sheathed/unarmed in third person.

Compare on identical original Robert geometry and cameras:

- [Front comparison,3s GIF](front_preview.gif).
- [Side comparison,3s GIF](side_preview.gif).
- [Front six-phase sheet](front_contact.png), [side six-phase sheet](side_contact.png).

**Left: archived Kimodo v4. Right: installed Mixamo Slow Run.** Both are sampled on the
same real-time clock at30fps for3s; their slightly different cycle periods are
retained. These are offline KF/skin renders, not OpenMW recordings. The GIF
restarts a3s comparison interval; its end/start jump is not the KF loop seam.
The crop focuses on torso/legs; head, equipped gear and game locomotion are
outside this visual review. Original Robert source vertices/weights/rig are
unchanged; no Mixamo/Erika body or Requiem Fit morph is used in these views.

## Source and transfer

Original file: `/Users/aleksey/Downloads/Slow Run.fbx`,25,161,632 bytes.
SHA256 `9cea3fd9c8567c207f9c000ba98aa5c3a0990bf4e770da6b8bcf51332a983d3a`.
The FBX is read-only and is not copied into the repository or runtime. It
contains one Mixamo rig/action, with23 sampled poses at30fps, source frames1–23,
duration0.733333s and forward hip travel2.294552m. First/last mapped rotations
differ by less than0.00007°, making this a clean source cycle.

The existing KF builder accepts source bone names through `native_bone_map`.
Bind-relative global rotation deltas preserve source twist; explicit child
direction alignment corrects differing source/native rest directions. Native
hip anchors and leg lengths remain. `mixamo_slow_run_trial.json` disables the
previous stride/knee/lateral refinements and uses zero added lean/yaw, so this
comparison follows the selected source rather than reapplying the old style.
Native finger grip and entrance/exit curves remain shared with the existing
run exporter. Original input is re-hashed after sampling.

Native scale78.462052 yields180.035226 units per cycle. Maintaining the
existing native root velocity222.856898 units/s retimes the cycle to0.807851s.
This changes the source clip's timing for the native motion contract, without
changing gameplay Run speed or the existing PLAYER ramp.

Candidate [slow_run.kf](slow_run.kf), SHA256:
`0c9a9c3dd1939ba3f5ed2eece575cbb414d396bcb71e18fe6cedbba717c57817`.
Archived [comparison v4](comparison_reference_v4.kf), retained for rollback:
`efdfd1a17fae075b9e44cc43d830cd5050fbcc8eb820935d82b64ea508e5b76a`.

## Validation and limits

[Candidate checks](kf-check.txt), [v4 regression](v4-regression.txt),
[niftest](niftest.txt), [import receipt](import_receipt.json) and
[retarget receipt](retarget.json) preserve the observed results.

- Deterministic written candidate, normalized finite tracks, closed local loop,
  native marker/root/entrance contract and fixed limb lengths PASS.
- Independent source/native joint-direction comparison: maximum0.67157°.
- Maximum knee flex L/R106.81°/101.87°, thigh drive43.90°/47.87°, net trunk
  lean15.72°. Mean simultaneous ankle-center separation3.606 native units,
  minimum0.939; these characterize this clip, not human-running norms.
- All original Robert leg surfaces reconstructed over241 full-clip samples,
  including entrance/exit. The narrower gait overlaps in frontal projection
  (minimum X projection gap−6.974792 units); this alone is not a3D collision.
  188 ambiguous projections receive sphere/AABB broad phase and exact triangle
  SAT including coplanar axes. No left/right surface intersections found.
- Separate contained/coplanar-separated/crossing/parallel-separated triangle
  cases and unchanged installed-v4 checks PASS. Existing v4 thresholds remain;
  the former projection-only certificate is extended, not relaxed.
- Two90-frame comparison sequences rendered; six phases each inspected.
  [Front provenance](front_preview_receipt.json) and
  [side provenance](side_preview_receipt.json) pin the same raw Robert reference
  SHA256 `2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56`.

UNTESTED: user style acceptance, native Slow Run playback, terrain/contacts,
equipment, male/beast variants, runtime overlays and real SOMA/Kimodo import.
The offline triangle check is sampled, not a guarantee for all continuous
native poses. No claim is made that Kimodo has improved this clip.

Only the existing own runtime KF is replaced. No gameplay Lua/balance,
registration/content, external dependency/model, RU/EN strings, save format,
migration, commit or ZIP changes. Default authoring build/check follows
`tools/animation_assets/active_run_trial.json`, which selects this motion
directory and the Mixamo art profile. The selector is not used by game Lua.
Next: evaluate the installed run in OpenMW, including contacts/start/stop,
before further SOMA/constraint-guided Kimodo experiments.
