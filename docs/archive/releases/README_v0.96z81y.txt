Morrowind Requiem v0.96z81y — continuous scrollbar drag fix

UI fix only, based on v0.96z81x.

Fixed:
- Smithing/crafting recipe scrollbar can now be dragged continuously while LMB is held.
- Smelting uses the same corrected crafting window lifecycle.
- Tempering/upgrade item scrollbar can now be dragged continuously.

Cause:
Crafting and tempering destroyed/recreated the whole root UI element on every scroll offset change. That dropped mouse capture after the first row. They now update the existing UI root in-place (same lifecycle already used successfully by Alchemy).

No balance or gameplay changes.
