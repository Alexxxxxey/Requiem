# Mixamo forward running jump trial — 2026-11-19

This records the original November 19 cut. The active profile now uses frames
16–43 with apex24/contact31. [Current in-game previews and measurements](../mixamo_standing_jump_20261121/openmw-check.json).

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. User requests
`Standing Jump Running To Run Forward.fbx` when jumping from forward Run or
Sprint. Ordinary original Robert is the body reference, not the Fit study.

The unchanged user FBX is pinned by SHA256 in `import_receipt.json`. The
existing importer samples62 poses at30fps. The shared native retarget builder
uses source indices16–38 (FBX frames17–39), without periodic closure:
start16 → apex23 → landing30 → recovery end38. Segment source durations are
7/30,7/30 and8/30 seconds. Keep source limb directions and native Robert bone
lengths. Horizontal root travel is removed; airborne hip rise is replaced by
the takeoff/landing baseline, so native physics supplies the actual flight
arc. Grounded landing crouch remains. No custom footstep/SoundGen events.

`running_jump_animation.lua` is a presentation helper called by the existing
PLAYER movement owner. It observes confirmed native Acrobatics_Jump without
consuming XP or payment, latches straight forward Run/Sprint at takeoff, and
leaves native Jump active at priority4 for CharacterController lifecycle.
Own body presentation uses normal Movement5; higher combat/death lanes stay
above. Native vertical motion switches rising to falling; actual contact
starts landing. Temporarily defer native Movement during the finite landing
and resume its live loop afterward. Keep native companion Idle from erasing
that deferred movement. Capture Run arriving during a camera-bank rebuild
before replacing its body lane. No repeated per-frame animation restart.

First person retains its native arms. Retain flight phase through camera
switches; source body marker duration is cached before its resource bank is
replaced. Missing resources and first-person-only flights finish safely.
The adapter is transient and resets on current-version load/inactivity;
there is no save migration or additional engine-script registration.

## Checks and limits

- Deterministic KF rebuild, finite normalized channels, non-cyclic markers,
  no root horizontal drift, unwrapped source direction comparison PASS.
- Real original Robert leg skin:241 full-clip poses; independent exact
  triangle SAT finds no leg intersections. X projections overlap, so a
  positive separating-gap assertion alone would be invalid for this clip.
- Existing Slow Run, Fast Run and historical Kimodo V4 deterministic/geometry
  regressions PASS. Existing two KF files and Requiem.omwscripts hashes match.
- Nine scoped Lua suites PASS, including real jump/Sprint adapters, previous
  camera/Fatigue fixes, ramp, movement modes, Jump/Slowfall and alcohol's
  confirmed-jump observer. Final missing-key/first-person/blocked-landing
  safeguards have expanded model confirmation.
- Native original Robert female Dunmer private flat-floor fixture:3946
  samples, zero Lua errors. Forward Run/Sprint select the custom pose; actual
  landing resumes advancing Slow/Fast clocks. Midair first/third return and
  first-person landing/third return recover. Standing, walking and sideways
  jumps select no custom pose. No custom pose in first-person samples.
- During development the first native run found an Idle-companion landing
  freeze; the second found camera return during landing. Saved logs preserve
  both failures and the third passing probe. Final bounded cleanup safeguards
  were added afterward and are model-tested, not a new native run.

Native probe uses the actual movement owner and real native jump input,
physics and default SkillProgression. Private input/readiness/Fatigue boundary
isolation is explicit in `validation/validation.json`; it is not a full
Requiem-profile gameplay acceptance. Uneven ground, equipment, male/beast
bodies, consecutive jumps, all jump-enhancement combinations and subjective
visual acceptance remain UNTESTED. Existing physics/costs/speeds were not
changed. The native fixture and its setup are never part of game bootstrap.

`side/preview.gif` and `side/contact.png` are OFFLINE original Robert pose
previews, without the engine flight trajectory; they are not game footage.
See `validation/validation.json`, compressed before/after logs, model outputs
and the private reproducible fixture. No FBX character mesh or source FBX is
copied into runtime. Source authoring samples remain under this docs directory.
