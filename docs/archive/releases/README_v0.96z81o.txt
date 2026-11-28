Morrowind Requiem v0.96z81o — Enchanting first-row hover hitbox fix

Based on v0.96z81n.

Fix:
- Enchanting list body and range counter are now arranged inside one vertical Flex.
- Previously they were sibling children of a plain Container and therefore shared the same origin; the counter hit-area overlapped the upper part of the first row.
- First-row hover/click/tooltip now has a continuous hit area across the whole row.
- Alchemy already used a vertical Flex; crafting/tempering list areas contain only one child and were not affected.
