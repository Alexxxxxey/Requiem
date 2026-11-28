Morrowind Requiem v0.96z81fv — CAST PROFILES PART 2 / READY-MAGIC EMPOWERED CONJURATION

Base
====
Built directly on v0.96z81fu CAST PROFILES PART 1 / QUICK-PREPARATION.
PART 1 Quick Cast behaviour remains the baseline and is intentionally preserved.

Implemented in PART 2
=====================
- Ready Magic / normal Use now owns a preparation-and-release path ONLY for
  profiled release spells (the current curated Conjuration summons).
- Release before the spell is READY cancels the cast and does not commit the
  Requiem Magicka transaction.
- Release after READY performs one native cast pulse.
- Quick Cast always casts the NORMAL spell form.
- Added Conjuration perk:
    Empowered Conjuration / Усиленное колдовство
    requirement: Conjuration 25 + Apprentice Conjuration.
- Every current curated summon opts into an empowered profile independently.
  Current first-pass empowerment:
    summon duration x2.0
    final Magicka cost x1.5
- Without Empowered Conjuration, Ready Magic still uses the same preparation
  but casts the normal x1 duration / x1 cost form.
- Added a short-lived cast-context queue. Conjuration consumes the matching
  context when the successful active-spell marker appears, so Quick/Ready and
  empowered/normal variants can coexist without changing the spell record.
- Spell-cost charging now exposes a dedicated RequiemMagicCostTransaction API.
  The existing read-only RequiemMagicCost interface remains untouched, avoiding
  duplicate interface registration.
- The startup Conjuration test fixture now selects Scamp and ensures 20 perk
  points, while still granting all curated summons and the +1000 Magicka test
  effect.

Deliberately NOT in this build
==============================
- Aimed/ranged summon placement and the Summoner perk: deferred to PART 3.
- Ready-Magic migration for Mirror, Ward, Telekinesis or Detection channels:
  their existing behaviour is deliberately untouched.
- New summon creature variants or final creature balance.
- Any change to the PART 1 Quick Cast allow/deny list or preparation times.

Focused test
============
The startup fixture selects Scamp.

A. Normal Quick Cast
1. Hold Scamp Quick Cast for at least 0.45 s until "Spell ready".
2. Release.
3. Expect a normal 60 s summon and normal x1 Magicka cost.
4. Quick Cast must stay normal even after buying Empowered Conjuration.

B. Early Ready-Magic release
1. In spell stance hold the normal Ready Magic / Use control for less than 0.45 s.
2. Release.
3. Expect no summon and no committed Requiem Magicka cost.

C. Ready Magic without the new perk
1. Do NOT buy Empowered Conjuration yet.
2. Hold Ready Magic >=0.45 s and release after READY.
3. Expect the normal 60 s summon and normal x1 Magicka cost.

D. Empowered Ready Magic
1. Buy Novice Conjuration -> Apprentice Conjuration -> Empowered Conjuration.
2. Hold Ready Magic >=0.45 s until "Empowered spell ready" and release.
3. Expect a 120 s Scamp summon and final Requiem Magicka cost x1.5.
4. Repeat with another summon to confirm the multiplier is profile-driven.

E. Regression checks
1. Lich Quick Cast must still be rejected (Quick Cast OFF in PART 1).
2. Mirror/Ward/Telekinesis/Detection Quick Cast channel behaviour must remain
   unchanged from v0.96z81fu.
3. An unprofiled spell must retain the previous OSSC/OpenMW path.

Useful log markers
==================
[Requiem:CastingController] READY DOWN
[Requiem:CastingController] READY PREPARED
[Requiem:CastingController] READY CANCEL EARLY
[Requiem:CastingController] READY RELEASE CAST
[Requiem:CastingController] CONTEXT QUEUE
[Requiem:CastingController] CONTEXT CONSUME
[Requiem:MagicCost] INPUT SKIP
[Requiem:MagicCost] PREPARE ... source=ready-empowered ... cast=x1.500
[Requiem:Conjuration] SUMMON CAST ... empowered=true ... duration=120.0 x2.00

First-test note
===============
The Ready-Magic release uses a one-frame self.controls.use pulse after the
controller has suppressed the initial native Use press. This is the intended
OpenMW 0.51 test path for PART 2; debug logging is kept enabled so any mismatch
between preparation, Magicka transaction and the actual engine cast is visible.
