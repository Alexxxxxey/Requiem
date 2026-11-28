# Flowing moving Sneak turns — 2026-11-22

DECIDED / IMPLEMENTED as a trial. Moving Sneak turns now inherit the current
gait instead of holding a sampled torso/arm pose over a separately fitted
stance. Four quarter-cycle entries per direction/gait select the nearest
incoming step. Arms and upper body keep the accepted gait clock; three
connected steps transfer support through a continuous half-turn. Entry/exit
bridges retain native gait clearance and recovery continues the carried phase.
The existing owner submits the incoming animation before cancelling the old
pose, allowing explicit bank blending. A temporary speed reduction now ramps
in over 0.12 s slow / 0.08 s fast. Prior turn durations, target plants and top
locomotion speeds are unchanged.

Follow-up quality review found two unresolved issues: the support test below
checks feet relative to the character origin, while native actor translation
can still make them slide against the ground. Partial 90° turns cut the
half-turn mid-source and bypass its authored final bridge. Source/native-log
reconstruction quantifies both in the [review audit](review-audit.json).
The partial-turn pose gaps are unblended source differences, not native
visible one-frame jumps. Previous functional playback and full-clip endpoint
checks retain their stated scope. That review changed documentation/evidence
only. The newer [travel-aware support trial](../ground_support/README.md) now
addresses the first proposal; contact-aware quarter-turn finishing remains open.

- [Slow turn](slow.gif) · [Fast turn](fast.gif)
- [Slow 90° turn](slow-quarter.gif) · [Fast 90° turn](fast-quarter.gif)
- [Slow contact sheet](slow-contact.png) · [Fast contact sheet](fast-contact.png)
- [Native cases, hashes, scope and limitations](openmw-check.json)
- [32 phase/body geometry cases and negative control](flow-check.json)
- [Full bank checks and 420 preserved previous groups](geometry-check.json)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)

TESTED: actual Requiem movement owner in private OpenMW 0.51, ordinary Robert
0.3 male/female with common clothes. Both sides, full/90° turns, alternating
yaw, live gait return, side-input interruption and slow/fast toggle pass.
An actual inventory pause during the slow turn initially reproduced a frozen
native idle; the same owner now performs one deferred phase recovery after
unpause. Both bodies then return to advancing owned gait. Fast-turn pause
recovery has Lua-model coverage; the fixture injects one actual menu pause per
body, during the slow case, not another pause in the fast suite.

Offline actual-KF/body FK and skin checks cover all 16 entry variants on both
bodies. Exact authored boundaries differ from the carried gait by at most
0.021 units mean joint position; planted middle-stance ankle XY drift is below
0.078 units. This does not promise an arbitrary runtime entry has zero gap:
the nearest of four phases is selected and the bank blends the remainder.
The old bank's nearest normalized gait gap was 8.16 / 11.43 units and its arms
were held still. All 420 unrelated prior clip poses/timings remain preserved.
There are now 1,204 groups in the existing bank, including 784 phase/heading
variants for the two moving-Sneak families. No parallel animation owner.

The KF parser, source-turn, Sprint, idle, backward/directional Run and movement
ramp checks pass. A separate `test_running_jump_animation.lua:156` assertion
still fails at the final recheck while Jump/movement/config files are changing
in a concurrent task. Jump code was not changed here; the whole adjacent suite
is therefore not reported as passing.

The GIFs pair native F12 captures (male left, female right) at approximately
10 Hz with their measured intervals and a 350 ms end hold. They are sampled
records, not full-framerate video. Contact measurements are offline bone/skin
checks, not native bone readback. The fixture has sound disabled. Normal
terrain/slopes, user visual acceptance, footstep audio and native current-save
replay remain UNTESTED. Standard profile/saves and third-party files were not
modified. No schema/migration, registration, localization, ZIP or commit change.

Authoring: `tools/animation_assets/full_turns.json`, `build_crouch_walk.py` and
`build_movement_transitions.py`. Runtime: the existing `crouch_walk_animation.lua`
and generated `source_turn_data.lua`. Ship owner/config, KF/YAML and metadata
together; restart OpenMW. The [fixture](fixture/) preserves input and camera
scripts/settings, with their original private paths; rebase those paths to
replay using the existing Male/FemaleWalkProbe scene records documented in
`walking_refinement_20261120/native/fixture`. The ordinary Robert dependency
remains read-only.
