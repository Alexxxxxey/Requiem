# Direction handoff and continuous kneeling body — 2026-11-21

IMPLEMENTED / scoped TESTED. Side input could cancel a Walk/Run source turn
while leaving the engine in the same logical movement group, without another
native event to restart its visible loop. The existing turn owner now resumes
that captured gait on a free direction-only exit. New native direction/action
lanes keep authority, as do pause/view/cell/Jump/water/ground checks.

At the user's additional request the kneeling body now has one continuous
minimum-jerk half-turn over phases0.10–0.96. Foot placement/lift plans and the
1.50s duration remain; the body carries across each foot plant without a
separately eased stop. The accepted one-knee idle and arm pose are unchanged.

- [Native smooth kneeling turn on both ordinary Robert bodies](kneeling.gif)
- [Contact sheet](kneeling-contact.png)
- [Native cases, negative control, hashes and scope](openmw-check.json)
- [Full source-bank geometry](geometry-check.json)
- [Preserved clips and actual prior footstep/body-speed comparison](pose-comparison.json)
- [Both Robert support surfaces and continuous body rotation](kneeling-support.json)
- [Pre-fix female log](before-female.log.gz) · [Fixed female](female.log.gz) · [Fixed male](male.log.gz)

The negative control reproduces idle throughout Walk/Run left input. Fixed
native coverage has20 exits per original Robert body: left, right, forward
diagonal, backward and backward diagonal from standing, Walk, Run and kneeling.
Stable movement clocks advance and stopping returns to rest. The fixture uses
ordinary Robert0.3/common clothes and the real Requiem movement owner in an
isolated flat OpenMW0.51 profile. Standard settings/saves and external mod
files are untouched. Geometry measurements use actual KF/body FK and skin,
rather than native bone readback.

Lua models include56 no-refresh handoffs, native replacement/higher-action
priority, existing Sprint handoff and lifecycle regressions. Body support,
knee unloading, foot planting and accepted idle endpoints pass offline.
The pose comparison records all322 preserved non-kneeling clips and the unchanged
footstep trajectory separately from the intentional torso change.

UNTESTED: normal-play acceptance, slopes and current-save replay. Restart
OpenMW for the changed Lua and KF. No balance, save schema or registration
change; no migration, new localization strings, dependency edit, ZIP or commit.
