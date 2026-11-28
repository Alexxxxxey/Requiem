Morrowind Requiem v0.93c - TYPE-FIRST MERCHANT RESTOCK

Recommended test setup:
- Disable the standalone Delayed Restock mod. Requiem is the restock authority.
- New game is the cleanest test, but v0.93b merchant state is reclassified lazily on next merchant processing.

Expected startup log:
[Requiem:Restock] READY|v0.93c|classifier=TYPE_FIRST|value=SECONDARY|artifacts=FINITE|...

Expected classifier smoke tests:
hammer_repair -> mass / 3d
iron bolt -> mass / 3d
steel longsword -> equipment / 7d
ingred_raw_ebony_01 -> rare / 14d
mace of molag bal_unique -> finite / 0d

Core policy:
- Only records that were native restocking stacks can become Requiem Base Stock.
- Ordinary positive/unique stock remains finite.
- Player-sold goods remain separate Buyback stock for 3 days and never increase Base Stock.
- Artifacts and explicit unique records are converted from native restocking stacks to ordinary finite stacks rather than being allowed to instant-restock.
