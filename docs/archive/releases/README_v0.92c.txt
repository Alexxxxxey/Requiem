Morrowind Requiem v0.92c — Inventory Extender Deep Barter Probe

Purpose
=======
Follow-up to v0.92b. The first probe confirmed that Inventory Extender 1.1.0
owns a barterState with buying, selling, currentBalance and
currentMerchantOffer. v0.92c expands only the relevant nested structures:
barterState, modeArgs/windowArgs, handlers, modifiers, overrides and drag state.

Test
====
1. Start/load normally.
2. Open Barter with any merchant.
3. Add at least one merchant item to the deal.
4. Add at least one player item to the deal if possible.
5. Close Barter and send openmw.log.

Expected markers
================
[Requiem:EconomyTest] READY | v0.92c ...
[Requiem:EconomyDeepProbe] INTERFACE_BEGIN ...
[Requiem:EconomyDeepProbe] STATE_CHANGE ...
[Requiem:EconomyDeepProbe] context.barterState ...

Read-only
=========
This build does not modify prices, item records, inventories, gold, skills,
merchant stats or quest state. It only logs Inventory Extender runtime state.
