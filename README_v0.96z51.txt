# Morrowind Requiem v0.96z54 — Security Tier HUD + Skeleton Key

Built on the working v0.96z50 deterministic Security slice.

## Changes

- Closed doors/containers keep their native numeric `lockLevel` internally, but Requiem now shows a named tier at the aimed object: Novice / Apprentice / Adept / Expert / Master. Values above 100 are shown as Special.
- OpenMW 0.51 hardcodes the native `sLockLevel: <number>` tooltip in C++; this build uses a load-stage `journal_topic` (black in the standard OpenMW palette) colour camouflage for that numeric line and a player HUD label for the named Requiem tier.
- Skeleton Key (`skeleton_key`) is a true bypass artifact, not a sixth quality tier. It ignores Security perks, normal minimum tool quality, and the >100 special-lock restriction.
- Skeleton Key wear is exactly 1 condition per opened lock. The current loaded record already has `maxCondition=50`, so a fresh key opens 50 locks.
- Skeleton Key does not disarm traps; it only unlocks. Existing hidden-trap behavior remains intact.
- Normal lockpicks retain z50 deterministic wear and 5/45/90 perk gates.

## Test

The Security test bootstrap now grants one Skeleton Key in addition to the representative lockpicks/probes. Try `lock 10`, `lock 50`, `lock 90`, and a `lock 120` special lock. Skeleton Key should open all four without buying any Security perk, consuming exactly 1 use each time.

Expected debug lines include `SKELETON ATTEMPT`, `SKELETON OPENED`, and `SecurityTierHUD READY`.
