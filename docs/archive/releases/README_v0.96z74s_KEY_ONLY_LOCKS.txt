Morrowind Requiem v0.96z74s — EXPLICIT KEY-ONLY LOCKS

Security design correction after v0.96z74r.

Changes
-------
* Lock Level no longer implies Key Only. Any positive numeric level above the configured 1..100 range saturates at Master tier and remains pickable.
* Added explicit developer-facing Key Only markers in balance_config.lua:
  - specialLocks.keyOnlyRecordIds
  - specialLocks.keyOnlyKeyRecordIds
* A Key Only lock never starts the Requiem lockpick minigame and the Skeleton Key cannot bypass it.
* Possessing the lock's actual assigned key still lets normal OpenMW activation handle the lock.
* Bloodmoon compatibility: key_nuncius marks Antonius Nuncius' liquor closet as Key Only. key_nuncius2 is deliberately NOT marked because his level-50 desk is an ordinary pickable lock.
* Enabled Security lock test bootstrap now adds a second lock row behind the trap fixture:
  - Lock 125 without special marker: must behave as Master and remain pickable.
  - Lock 50 assigned key_nuncius: must refuse lockpicking.
  - A loose key_nuncius is spawned nearby so native key opening can be tested after the refusal.

Unchanged
---------
* Five Security perk/tool gates.
* Trap flow: Probe detects, Lockpick minigame disarms.
* 0.75 s pressure grace.
* Accepted lock model, knife transform, axial insertion and anchored pick handle.
