Morrowind Requiem v0.96z64 — LOCKPICKING MINIGAME VERTICAL SLICE

Purpose
=======
This is the first technical slice of Requiem's own Skyrim/Modern-Lockpicking-inspired minigame.
It intentionally uses only vanilla Morrowind assets for the temporary 3D lock scene; no model,
texture, sound, or Lua asset from the reference mods is redistributed.

What changed
============
1. Removed the z60-z63 bottom-screen hover tier experiment completely.
2. Native world tooltip now keeps only the localized label "Lock" / "Замок" visible.
   OpenMW's C++-appended numeric suffix (: 100) is camouflaged after that label.
3. Normal Activate on a locked door/container now starts Requiem lock handling even if no
   lockpick is equipped.
4. Keys still bypass the minigame and use normal native activation.
5. Native traps still take priority. z49 hidden-trap inspection/reveal behavior is retained.
   Trap minigame integration is NOT enabled in z64 yet.
6. Requiem checks perk/tool gates before the minigame. Skeleton Key keeps its bypass behavior.
7. Lockpick is selected automatically from inventory. Requiem chooses the weakest sufficient
   normal grade first (preserves rare better picks), then the healthiest item of that grade.
   Skeleton Key is used only when normal gating cannot be satisfied or for special locks.
8. Minigame:
   - move mouse across upper semicircle to position the pick;
   - hold mouse button to rotate the cylinder;
   - sweet spot permits full 90-degree rotation;
   - partial zone permits only proportional rotation;
   - release lets the cylinder return;
   - Esc exits without consuming condition;
   - success consumes the already-approved deterministic Requiem wear and unlocks the object.
9. 3D technical placeholder scene uses vanilla misc_dwrv_gear00 for case/cylinder and a visual
   duplicate of the actually selected lockpick record. This is temporary artwork.
10. Old equipped-lockpick PickProbe RNG is suppressed; normal Activate is now the supported path.

Dedicated startup test bootstrap
================================
A new script scripts/Requiem/security_minigame_test_bootstrap_global.lua runs for this build.
After initialization it spawns two temporary vanilla crates roughly in front of the player:
- left: lock level 20 (Novice)
- right: lock level 100 (Master)

The existing Security test bootstrap still sets Security=100, grants representative lockpicks /
probes, grants perk points, and grants a Skeleton Key. Perks are still bought manually so gates
can be tested. With no perks bought the Skeleton Key can still open the test locks and therefore
lets the minigame itself be tested immediately.

Known z64 limitations
=====================
- Visual lock is a technical vanilla Dwemer-gear placeholder, not the final Requiem model.
- No pick shaking, damage-on-pressure, sounds, lighting, or break animation yet.
- Trap disarming still uses stable z49 behavior; trap minigame and the requested player setting
  for automatic trap interception come next after the lock scene/input is proven stable.
- The native "Lock" label-only tooltip hack must be visually verified in the user's UI stack.
