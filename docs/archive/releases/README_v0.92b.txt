Morrowind Requiem v0.92b — Inventory Extender Barter API Probe

Purpose
=======
Determine the exact Inventory Extender 1.1.0 hook/context used to control live
barter prices on OpenMW 0.51.0 before implementing Requiem's custom economy.

Test
====
1. Start/load the game normally.
2. Open Barter with any merchant.
3. If convenient, click/move one item from the merchant and one from the player.
4. Close Barter.
5. Send openmw.log.

Expected log markers
====================
[Requiem:EconomyTest] READY | v0.92b ...
[Requiem:EconomyProbe] INTERFACE_BEGIN ...
[Requiem:EconomyProbe] CONTEXT_CHANGE ...
[Requiem:EconomyProbe] WINDOW_CHANGE ...

This build is read-only for economy. It does not change prices or item records.
