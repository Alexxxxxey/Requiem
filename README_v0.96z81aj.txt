Morrowind Requiem v0.96z81aj

Sequential class skill selection UX

- Removed separate Major/Minor toggles from skill rows.
- Each skill row is now the selector.
- Selecting an unselected skill fills a free Major slot first; if all Major slots are full, it fills a free Minor slot.
- Clicking a selected Major again:
  * if a Minor slot is free, that exact skill changes from Major to Minor;
  * if all Minor slots are full, that skill is deselected.
- Clicking a selected Minor again always deselects it.
- Existing selected skills never auto-change category when another skill is removed.
- The role label at the right remains read-only: Maj/Min (Осн/Доп).
- Applied identically to the normal post-chargen editor and the legacy/debug Character Profile window.
- UI hint updated to explain the click behavior.

Configured counts remain sourced from balance_config.lua (currently 3 Major + 1 Minor).
