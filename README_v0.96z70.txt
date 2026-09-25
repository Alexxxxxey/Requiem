Morrowind Requiem v0.96z70

Lockpicking selection:
1) Explicitly equipped lockpick (CarriedRight) always wins.
2) If no lockpick is equipped, Skeleton Key wins whenever present.
3) Otherwise use the weakest sufficient ordinary lockpick.

An explicitly equipped ordinary lockpick does not silently fall back to Skeleton Key when it is too weak or the Security perk gate is missing.

Durability:
- z69 pressure damage retained.
- Success still costs 0 condition.
- On break the visual pick disappears for 0.45s and the break message is shown before the replacement appears.
- Replacement uses the same priority policy.

The z69 log confirmed that picks were already reaching 0 condition and being removed; immediate same-model replacement made the break visually easy to miss.
