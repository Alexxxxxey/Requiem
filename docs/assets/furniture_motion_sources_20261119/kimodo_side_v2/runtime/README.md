# Human side seating V2 — historical in-game trial

SUPERSEDED2026-11-20 by the [V3 table/chair contact correction](../../kimodo_side_table_v3/README.md).
The installed/current wording below describes the historical V2 trial.

DECIDED / IMPLEMENTED / TESTED within the checks below; TEST / NOT FINAL.
User accepts the offline movement and asks to try it in Morrowind. The existing
human chair bank now uses fitted V2 entries for `requiemchairright35` and
`requiemchairleft35`, including their32 support-height variants each (66 groups
total). This affects chairs/benches choosing those existing side groups.
Other heights, front entries and the beast bank keep prior motion.

## Native review

The isolated **Chair Side V2 Native** window uses unmodified ordinary Robert
from `Robert's Bodies.ESP`. Brara Morvayn is an NPC fixture using the actual
shared chair actor/global owner, not a surrogate animation player. She approaches
real compact dining chairs0x3210/0x3212 in Council Club, enters, sits, rises and
returns to grounded standing. No forced source KF playback or controller bypass.

Both cycles PASS. The recorded entry groups are right35/left35, with native
simulation durations2.3799/2.3667s. [Trace](native-events.txt),
[native validation](native-validation.json). The complete-cycle trace precedes
the camera-only adjustment; final phase shots use the same bank/owner and
the corrected direct-launch app. [Phase trace](native-phase-review.txt).

Native phase images (screenshots, not rendered model previews):

- [Lead step](native-step.png).
- [Following foot and weight transfer](native-weight-transfer.png).
- [Lowering onto the chair](native-lowering.png).

These views partly hide front-leg contacts behind the actual chair/table.
They do not certify all skinned contacts, outfits or replacement furniture.
This native review tests NPC use; PLAYER/full-profile/current-save replay
and subjective user acceptance remain UNTESTED.

Demo app on this Mac:
`/private/tmp/requiem-chair-side-v2-20261119/Chair Side V2 Native.app`.
At final audit it is held at an entry checkpoint for manual inspection.
Press **F7** to disable phase stops, then **F6** to continue. F6 pauses/resumes;
After a completed cycle, R repeats; J,1,Enter / J,2,Enter select cases.
The global fixture otherwise alternates the two approaches. Close the demo
normally when finished. Ordinary gameplay also needs a complete OpenMW restart
to reload the installed human KF; the compact chairs at the large Council Club
table are a convenient trial location.

The final app contains byte-identical official OpenMW0.51 executable code,
read-only framework/resource links and its own resource config pointing directly
at the disposable profile. A shell-launcher bundle was discarded because it
did not provide a stable native app target. No installed engine/mod code or
normal profile/settings/saves are changed. Final fixture snapshots are retained
here as `fixture_*.lua`; they are never registered in gameplay.

## Authoring and integration

The central profile is
`tools/animation_assets/furniture_study/side_confident_v2_runtime_trial.json`.
The existing `build_chair_animation.py --side-study PROFILE --rig xbase_anim`
invokes the authoring-only fitter; `--output-root` stages without installation.
No additional runtime animation bank, group choice, input or state owner.

Normalize the raw study's mean/floor origin to the game's seat-root frame,
with rootForward14. Mirror global motion deltas around actor X using each
native side's neutral bone frames; preserve the fixed native limbs. Match
the original standing key over0.16s and settle into the existing seated key
over the last0.48s. Keep the old breathing loop and complete rise curve.
Entry2.366667s replaces the old installed1.86s entry; the old offline V1 preview
was3.966667s, a separate comparison. The change is the more upright approach
and decisive weight transfer, not a faster installed entry.

The fitter retains all native cyclic controller periods and the nine-second
group slots. It changes only the selected entries and retimes their original
loop/rise within those slots. All66 boundary poses match the previous bank.
The collision-root translation stays zero and original support correction
offsets remain in Pelvis. [Build receipt/hashes](build.json).

## Validation

- [Scoped validation](validation.json): deterministic bank, unchanged
  non-trial curve keys/markers,66 groups, boundary poses, finite/normalized
  channels, root zero and preserved controller periods.
- 181 real Robert leg-skin poses per side (362 total) have zero sampled
  cross-leg intersections. Extracted `right.kf`/`left.kf` flatten the bank's
  cyclic controllers for analysis; they are not separate installed sources.
- [Existing pose audit](pose-check.txt): both rigs, standing/seated/rise and
  transfer compensation. Its V2 check tests the higher early approach rather
  than requiring the superseded early squat.
- [58 furniture continuity profiles](curve-check.json) PASS, including both
  revised human side entries and existing beast/bed/cushion consumers.
- [Five scoped Lua model suites](models.txt) PASS: placement/admission,
  clearance, reservations/current state, actual PLAYER controls/exit and tavern
  seat choice. No runtime Lua changed. OpenMW `niftest` accepts the installed KF.

No gameplay balance, RU/EN strings, registration, reservations or current-save
schema changes; no legacy migration, commit or ZIP. Other-height/beast V2
adaptation and full native PLAYER/outfit/contact acceptance remain pending.
The rejected bench-overstep source is not installed.
