Morrowind Requiem v0.96z45 — HIDDEN TRAPS TOOLTIP + DURABILITY FIX

Fixes from v0.96z44:

1) Probe inspection always consumes one use.
   - The durability change now happens directly in the PLAYER self-context.
   - Safe-container inspection consumes exactly the same one use as trapped-container inspection.
   - When condition reaches zero, the global authority removes the broken probe.

2) Undetected trap tooltip has no blank giveaway row.
   - z44 blanked sTrapped, which hid the word but left OpenMW's newline/row.
   - z45 no longer edits sTrapped at all.
   - Undetected native trap spells are temporarily virtualized (removed from the object while hidden).
   - On probe detection the original trap spell is restored and remains native for normal disarming.
   - If the player activates an undetected trap, the original spell is restored immediately before
     OpenMW's native activation path continues, so the real trap still triggers normally.

3) Persistence:
   - hidden and revealed trap state is saved separately;
   - detected player state remains saved;
   - dynamic traps added to an already-active object are also hidden when the player aims at them.

TEST:
- Add trap_fire00 to a selected container/door in Lua global console.
- Aim at it without a probe: no "Trap" text AND no suspicious empty tooltip line should exist.
- Equip the granted probe and inspect a safe container: probe condition must drop by exactly 1.
- Inspect the trapped container: condition drops by exactly 1 and "Trap detected" appears.
- After detection, the native trap is restored; the next probe use is vanilla OpenMW disarm.
- On another undetected trapped object, activate it without probing: native trap must trigger.

No Security chance/perk/disarm formula changes in this build.
