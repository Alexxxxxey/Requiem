Morrowind Requiem v0.96z81fu — CAST PROFILES PART 1 / QUICK-CAST PREPARATION

This is deliberately the first isolated slice of the larger casting refactor.
It does NOT contain Ready-Magic empowerment, aimed summons, new Conjuration perks,
or summon creature variants.

Implemented
===========
- New data-driven per-spell casting profiles in balance_config.lua.
- Each current Requiem summon has its own prepareTime.
- Each summon explicitly opts Quick Cast in/out.
- For profiled summons:
    hold Quick Cast until READY -> release -> ordinary cast;
    release before READY -> cancel, no OSSC cast;
    Quick Cast disabled -> message, no cast.
- Existing channel spells (Mirror/Ward/Telekinesis/Detection) are deliberately
  kept on their previously accepted Quick Cast path in this build.
- Unprofiled spells retain the previous tap/hold-power controller behaviour.

Profiled summon preparation times
=================================
Ancestral Ghost 0.40, Skeleton 0.50, Scamp 0.45
Bonewalker 0.65, Clannfear 0.60, Flame Atronach 0.70
Greater Bonewalker 0.90, Dremora 0.85, Frost Atronach 0.95
Hunger 1.05, Daedroth 1.15, Winged Twilight 1.00, Storm Atronach 1.20
Ogrim 1.35 [Quick Cast OFF], Bonelord 1.45 [OFF]
Lich 1.80 [OFF], Golden Saint 1.60 [OFF], Dark Seducer 1.60 [OFF]
Dremora Lord reserved 1.75 [OFF]

Test
====
The existing z81ft Conjuration fixture still grants the curated summons and
selects Lich.
1. With Lich selected press Quick Cast -> it must be rejected and no summon.
2. Select Scamp. Hold Quick Cast <0.45 sec and release -> no summon.
3. Hold Scamp >=0.45 sec until "Spell ready", release -> ordinary summon.
4. Select Storm Atronach and verify ~1.20 sec preparation.
5. Verify Mirror/Ward/Telekinesis still channel exactly as in z81ft.
6. Verify normal Ready Magic was not changed in this build.

Useful log markers
==================
[Requiem:CastingController] PROFILE DOWN
[Requiem:CastingController] PROFILE READY
[Requiem:CastingController] PROFILE CANCEL EARLY
[Requiem:CastingController] PROFILE RELEASE CAST
[Requiem:CastingController] PROFILE QUICK BLOCKED
