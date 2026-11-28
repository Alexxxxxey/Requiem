Morrowind Requiem v0.96z69 — PRESSURE DURABILITY + NATIVE PICK MODEL SCENE

Purpose
-------
This build keeps the z68 3D lockpicking front-end, but makes the scene stable and
switches lockpick durability from fixed success wear to physical pressure damage.

What changed
------------
1. Native in-game lockpick models remain in the 3D minigame.
   - The authoritative condition-bearing pick stays in inventory.
   - A temporary world visual is created from the exact selected recordId.
   - This looks identical to the selected Apprentice/Master/Secret Master/Skeleton
     Key model, but avoids the z68 split->teleport race and REAL PICK TELEPORT FAILED spam.

2. Successful lockpicking has ZERO fixed condition cost.
   - A perfect opening costs 0 condition.
   - Damage already suffered from mistakes remains.

3. Physical pressure damage.
   - When the cylinder reaches the maximum angle allowed by the current pick angle,
     the pick starts shaking.
   - First 0.20 s of blocked pressure is a free warning/grace window.
   - Holding pressure after that continuously damages the pick.
   - Releasing the mouse stops damage immediately.

4. Difficulty and tool quality.
   Raw condition damage/sec at quality 1.0:
     Novice      2.5
     Apprentice  3.5
     Adept       4.5
     Expert      6.0
     Master      8.0
   Actual damage = raw damage / native lockpick quality.
   Security does NOT reduce this damage; Security only widens the sweet spot.

5. Skeleton Key.
   - Uses its native quality=5.0 and maxCondition=50.
   - On a Master lock it takes about 31 s of continuous damaging pressure to break
     from full condition, versus about 4.7 s for a Secret Master pick (25 condition,
     quality 1.5).
   - It is still breakable; it is simply much harder to destroy.

6. Pick break/replacement.
   - At condition 0 the current pick is removed.
   - Normal sessions automatically select the weakest sufficient remaining pick.
   - A Skeleton-Key bypass session can only continue with another Skeleton Key.
   - The 3D visual changes to the replacement pick automatically.

Still intentionally deferred
-----------------------------
- Fortify Lockpick Durability magic effect / enchantments / potions.
- Bespoke final 3D lock model (technical Dwemer gear case/cylinder still used).
- Dedicated break animation and sounds.
- Trap minigame and auto-trap player setting.

Quick test
----------
- Buy the Security perks as needed, then Activate a test lock normally.
- Find the sweet spot and open perfectly: condition should not change.
- Deliberately use a wrong angle and hold the mouse:
  * immediate shake/resistance;
  * no damage for ~0.20 s;
  * then continuous condition loss.
- Keep holding until a normal pick breaks: another sufficient pick should replace it.
- Test Skeleton Key separately: it should survive dramatically longer.

Expected debug lines
--------------------
[Requiem:LockMinigameGlobal] PICK VISUAL SPAWN | ...
[Requiem:LockMinigameGlobal] STRAIN | ... rate=... damage=... condition=...->...
[Requiem:LockMinigameGlobal] PICK BROKE -> REPLACED | ...
[Requiem:LockMinigameGlobal] SUCCESS RESOLVE | ... successWear=0 | strainDamage=...

There should be NO repeating "REAL PICK TELEPORT FAILED" lines from Requiem z69.
