# Sneak idle/gait transitions and reversal selection — 2026-11-24

DECIDED / IMPLEMENTED / scoped TESTED. Native capture started November23;
inspection and final checks completed November24. The user asks whether fast
Sneak is accelerated Walk, requests no small fast-Sneak pivots, and wants
smoother transitions between the one-knee idle and both moving gaits.

- [Idle → slow step](walk_start.gif) · [Contact sheet](walk_start-contact.png)
- [Slow step → idle](walk_stop.gif) · [Contact sheet](walk_stop-contact.png)
- [Idle → fast Sneak](run_start.gif) · [Contact sheet](run_start-contact.png)
- [Fast Sneak → idle](run_stop.gif) · [Contact sheet](run_stop-contact.png)
- [Native routing, settings, source rates and hashes](openmw-check.json)
- [Runtime checks](runtime-check.txt)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)
- [Retained native fixture](fixture/)

Both ordinary Robert0.3 bodies in private OpenMW0.51 select the separate
`requiemcrouchforward` and `requiemcrouchrunforward` groups. The first uses
Crouched Walking; the second uses Standing Run Forward from its read-only
import carrier. Native slow travel97.5 uses animation rate0.8726; fast204.78
uses0.8453. Source cycles differ1.0333/0.8667s, giving about0.592/0.513s between
steps. It is not the same Walk clip played faster. No gait KF was changed.
Lateral/backward mappings retain their corresponding separate sources.

Fast Sneak now explicitly sets `sourceTurn.sneakRunning.intentAngleDegrees=150`,
matching ordinary Run's near-half-turn gate in the existing0.30s window and
400°/s instantaneous-rate check. Fast90° turns remain in the loop; rapid
left/right near180° still selects the accepted ordinary Run pivot. Slow
moving-Sneak turns stay disabled. Ordinary Walk, stationary turns and Sprint
policies are unchanged.

The existing owner submits the incoming clip before cancelling the outgoing
owned pose. A veto restores the captured native route. Stopping settles directly
into kneeling idle instead of exposing native idlesneak for an intermediate
frame. Idle starts at breath phase0/speed1; moving gait switches preserve foot
phase. Previously disabled crouch-start clips are not re-enabled.

Scoped YAML uses sineInOut0.40s into moving groups from idle/native Sneak and
0.45s into the one-knee idle. Artist timing is centralized in
`tools/animation_assets/crouch_kneeling_trial.json`. The existing builder's
`blending_rules()` helper generates the YAML without a KF rebuild, retaining
all earlier turn rules. Both KF banks and source metadata remain byte-identical.
User and test profiles already have smooth animation transitions enabled;
no ordinary profile or third-party file was edited.

TESTED: two Lua syntax files and six scoped runtime/consumer suites. Models
cover partial/gradual running-turn rejection, retained half-turns, eight
forward/back/left/right slow/fast idle-gait handoffs with outgoing poses live,
correct own-stride playback, direct settle, non-restarting idle and native
veto recovery. Both ordinary Robert bodies pass native forward entries/stops,
live slow/fast switches, Run-held idle,90° non-turns, left/right half-turns and
actual inventory pause/resume. F12 transition sequences are visually inspected.
YAML/generator parity, unchanged turn rules and preserved asset hashes pass.

UNTESTED: user acceptance on normal terrain, native side/back idle transitions,
footstep audio and native save replay. Live bone/blend-time telemetry is not
available:0.40/0.45s are configured rules, not directly measured bone timings.
No gameplay travel/Fatigue, save schema/migration, localization, registration,
dependency, commit or ZIP change. Restart OpenMW for Lua/YAML changes.

GIFs pair native F12 stills at roughly10Hz, male left/female right, with real
sample timing and a250ms end hold; not full-framerate video. Sound is disabled.
Fixture files retain the owned private Review.app paths and original Robert
body fixture dependency; rebase paths to replay. Media uses CoreGraphics/ImageIO
on the unedited native screenshots. No synthetic animation frames.
