Morrowind Requiem v0.96z73p
FIVE-TIER LOCKPICKING BALANCE HARNESS

Purpose:
Fast final balance pass for ordinary lockpicking only.
Traps and probes remain deferred.

Startup setup:
- Security = 90
- 8 Requiem perk points
- 10 representative ordinary lockpicks of each of the five tiers
- no Skeleton Key granted
- no probes granted/audited for this harness
- five temporary crates spawned in one row in front of the player

Crates, left -> right:
1. Novice      lock 20
2. Apprentice  lock 40
3. Adept       lock 60
4. Expert      lock 80
5. Master      lock 100

For the cleanest tier-to-tier comparison:
Requiem Settings -> Lockpicking -> Automatic lockpick selection
choose "Weakest sufficient".

That makes each lock use the representative pick for its own minimum tier.

Current correct-position base widths:
Novice      34 deg
Apprentice  27 deg
Adept       20 deg
Expert      14 deg
Master       9 deg

Security bonus:
up to +50% sweet-spot width at Security 100.

Current mistake-pressure balance:
0.60 sec free reaction window, then raw damage/sec:
Novice 10 / Apprentice 14 / Adept 18 / Expert 24 / Master 32
Damage is divided by native lockpick quality.

Approximate continuous wrong-pressure time to destroy a fresh representative
25-condition pick, including the 0.60 sec grace:
Novice q1.00      ~3.10 sec
Apprentice q1.10  ~2.56 sec
Adept q1.30       ~2.41 sec
Expert q1.40      ~2.06 sec
Master q1.50      ~1.77 sec

No 3D visual, UI, XP, auto-selection setting, or live lock mechanics were
changed beyond this dedicated test harness.
