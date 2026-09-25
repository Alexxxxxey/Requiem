Morrowind Requiem v0.96z75c — MERCHANT PURCHASE OWNERSHIP

- After a successful finalized barter, every record sold by the player to an NPC merchant is assigned to that merchant as owner.
- Assignment runs after Inventory Extender confirms the barter actually finalized; canceled/rejected baskets never receive ownership.
- OpenMW clears ownership automatically when an item is transferred into another inventory, so a legitimate buyback removes the merchant owner without custom cleanup.
- Creature merchants are intentionally ignored: ObjectOwner.recordId is NPC ownership, and creatures cannot be pickpocketed.
- Debug harness grants common_ring_01. Sell it to any NPC merchant and check [Requiem:MerchantOwnership] OWNERSHIP_ASSIGNED in openmw.log.

Important for future deterministic Pickpocket:
Ownership identifies whose property the item is, but the custom pickpocket transfer must still register the theft through the crime/stolen-item path so selling it back to the same NPC triggers OpenMW's stolen-from-owner protection.
