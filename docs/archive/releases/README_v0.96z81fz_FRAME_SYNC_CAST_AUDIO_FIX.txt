Morrowind Requiem v0.96z81fz — FRAME-SYNC CAST + AUDIO FIX

Base: v0.96z81fy.

Fixes from the 2026-09-23 test log:
1. OpenMW 0.51 animation.setSpeed is not sticky across internal animation sequences.
   Requiem now reasserts the required preparation speed every frame.
2. Quick/Ready gameplay READY is no longer a parallel timer when a preparation
   animation is active. READY is accepted only after RequiemChannelAnimation
   reaches its held release pose.
3. Direct Conjuration release bypasses OSSC/SFP launch, which also bypassed the
   normal school cast sound. Requiem now plays the vanilla `conjuration cast`
   sound on the exact direct-release frame. No second cast animation is started.

Expected test:
- Scamp Quick Cast (0.45s): animation must reach READY together with gameplay.
- Golden Saint Ready Magic (1.60s): slow fist phase -> x1 final raise -> READY together.
- Releasing after READY: summon appears immediately and Conjuration cast sound plays.

Debug markers:
- TIMED WINDUP SPEED REASSERT
- TIMED WINDUP PHASE2
- TIMED WINDUP READY HOLD
- PROFILE READY / READY PREPARED ... animationReady=true
- RELEASE SOUND ... sound=conjuration cast | ok=true
- DIRECT RELEASE
