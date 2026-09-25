Morrowind Requiem v0.93b - BARTER UI CRASH FIX

Fixes the v0.93a trade-window crash: syncBaseOffer called getMerchantMemory before its local declaration, so Lua resolved it as a nil global.
Merchant inventory/restock data was captured correctly; the Inventory Extender UI update aborted before it could render.

Changes:
- forward-declare getMerchantMemory and purgeExpiredAcquiredGoods;
- add pcall fail-safe around buyback cleanup during barter UI synchronization;
- keep v0.93a restock behavior unchanged (mass 3d / equipment 7d / rare 14d / buyback 3d / native gold 24h);
- keep Speechcraft tree edge fix.

Test: open Uulernil barter. His normal inventory must render and the window must remain responsive.
