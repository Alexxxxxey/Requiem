Morrowind Requiem v0.96z73o

Player-facing lockpick auto-selection setting.

New Requiem Settings -> Lockpicking option:
Automatic lockpick selection

Modes:
1. Best available (default)
   - Explicitly equipped pick always wins.
   - Otherwise selects the strongest sufficient normal pick.
   - Skeleton Key counts as the strongest automatic choice and is selected if owned.
   - This mode favors durability and minimizes break risk.

2. Weakest sufficient
   - Explicitly equipped pick always wins.
   - Otherwise selects the lowest-grade normal pick that can open the lock.
   - Within the same grade, lower quality is spent first.
   - Skeleton Key is only a fallback when no ordinary sufficient pick exists.
   - This mode preserves rare/high-grade lockpicks.

3. Equipped only
   - No automatic selection at all.
   - The player must equip the desired lockpick before activating the lock.
   - This applies to the Skeleton Key too.

The setting is permanent player storage and can be changed from the normal
Morrowind Requiem settings page.

No changes to lock difficulty, XP, strain balance, lock visuals, traps, or probes.
