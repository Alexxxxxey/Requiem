Morrowind Requiem v0.92f — Inventory Extender Trade UI Price Sync Test

Purpose:
- v0.92e proved that writing Inventory Extender barterState.currentBalance and
  currentMerchantOffer controls the actual committed transaction.
- v0.92f keeps that backend test price at +/-7 drakes and additionally targets
  Inventory Extender's Trade window so the visible total can be rebuilt from the
  same value.

Test:
1. Open Barter.
2. Add exactly one item you are selling. The visible total should become 7 and
   completing the deal should transfer exactly 7 gold.
3. Add exactly one item you are buying. The visible total should become 7 and
   completing the deal should cost exactly 7 gold.
4. Send openmw.log whether or not the visible value changes.

Safety:
- No item record/value/model/icon/enchantment changes.
- No durability/condition economics.
- No permanent NPC/player stat changes.
- Test-only forced price; not the final economy formula.
