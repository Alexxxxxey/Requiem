Morrowind Requiem v0.96z73s

LOCKPICK SELECTOR LIVE CONDITION + BREAK VISUAL FIX + SMALLER PICK ORBIT

1. Live durability in the lockpick selector
- The active lockpick's condition now refreshes in the right-hand selector
  every time the global durability authority applies wear.
- Display precision is now 0.1 condition, so even small failed-attempt chips
  are visible immediately.
- The selector is updated in place instead of being destroyed/recreated for
  every strain packet.

2. Broken-pick / replacement double-visual fix
Problem:
The global script selected the replacement immediately after breakage. A stale
pending pose from the old pick could then teleport the new pick into the keyway
while the broken old pick was still playing its drop animation. Result: two
visible lockpicks.

Fix:
- clear all stale pending pick poses when the replacement is selected;
- visually lock the replacement while the broken pick is dropping;
- broken pick drops and is hidden/removed first;
- only after the discard event is the replacement allowed to spawn/insert;
- deferred pose processing obeys the same gate.

3. Smaller visual lockpick orbit
pickRadius:
3.65 -> 2.65

This reduces the semicircle along which the visible lockpick moves, making the
current interaction compatible with a smaller keyhole/chamber model.

This is a visual geometry change only. It does not change sweet-spot width,
Security scaling, durability damage, XP, traps, or probes.
