Morrowind Requiem v0.96z80m — SHARED UI STYLE + ALCHEMY/LOCKPICKING REIMAGINED PASS

Base: v0.96z80l.

New player setting:
  Morrowind Requiem -> Requiem Interface -> Interface style
    - Standard
    - Interface Reimagined

The setting is shared by Requiem-owned Lua windows. In this build it is wired into:
  - Alchemy workbench
  - Lockpicking minigame, lockpick selector and lockpicking help panels
  - Requiem chargen/post-chargen editor
  - Class profile compatibility UI
  - Requiem level-up window
  - Requiem smithing hub / tempering window

Reimagined mode:
  - reduces heavy/double borders to thin frames;
  - removes idle row boxes from Alchemy and the lockpick selector;
  - keeps selection as a fixed overlay stroke;
  - does not depend on or redistribute Interface Reimagined assets.

Lockpick selector layout fix:
  - selected/unselected rows now have identical widget trees and fixed sizes;
  - the selected state only changes alpha of four pre-existing selection strips;
  - no MWUI template is swapped when a lockpick is selected;
  - therefore rows below should not move when selection changes.

Alchemy logic, potion catalog, quality caps and lockpicking mechanics are unchanged from v0.96z80l / v0.96z80d branch.
