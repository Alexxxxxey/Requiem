Morrowind Requiem v0.92q quick test

Fixes v0.92p rejected-offer state.

Test without Haggling:
1. Put an item into barter.
2. Improve the price by +1 in your favor.
3. Press Offer: message says Haggling is required.
4. The improved player offer MUST remain visible.
5. Press Offer again without changing it: the same offer MUST be rejected again.
6. Manually restore the merchant price: normal non-haggled trade may complete.

Expected log after each blocked click:
[Requiem:EconomyHaggle] OFFER|...|outcome=requires_perk
[Requiem:EconomyHaggle] BLOCK_KEEP_OFFER|reason=requires_perk|playerOffer=...|merchantOffer=...
