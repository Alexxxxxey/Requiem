Morrowind Requiem v0.96z74b
PROBE DETECTION + LOCKPICK TRAP DISARM

Flow
----
1. Probe = detect a hidden trap.
2. Lockpick = disarm a detected trap.
3. Disarming uses the exact existing Requiem lockpicking minigame: same 3D scene, controls, selector, durability, anti-bruteforce wear and Security sweet-spot scaling.

Probe-quality gate
------------------
Trap complexity currently derives from native trap spell cost:
  cost <= 5  : Novice
  cost <= 15 : Apprentice
  cost <= 30 : Adept
  cost <= 60 : Expert
  cost > 60  : Master

Probe thresholds remain:
  0.50 / 0.75 / 1.00 / 1.25 / 1.50

A probe below the required tier deliberately reports the same “No trap detected” message as a safe object. Inspection wear is still consumed. If the player trusts that false negative and opens the object, Requiem restores the original native trap before activation and OpenMW fires it normally.

Detected-trap disarm
--------------------
A sufficient probe reveals the trap. After releasing Use, either a fresh second probe-use or ordinary activation requests lockpick disarming. The lockpick subsystem applies the player's existing auto-selection mode and uses a real Lockpick.

Trap tiers reuse the same knowledge/tool gates as locks:
  Novice/Apprentice -> Cheap Tricks
  Adept/Expert      -> Locksmithing Lore
  Master            -> Masterly Lockpicking

Success removes ONLY the trap. A locked chest remains locked and can be picked normally afterward. Successful trap disarming awards the same tier-based Security use-XP curve with a separate source tag.

Test harness
------------
The temporary test crate now tries to use an actual loaded Tier-3 trap spell. Weak probes should miss it; Tier-3+ probes should reveal it. The second use then opens the normal lockpick minigame. If no Tier-3 trap spell exists, the harness falls back to trap_fire00.

The old horizontal 2D probe minigame is disabled and unreachable but left in code temporarily as rollback material. No 3D lock visuals were changed.
