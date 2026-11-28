Morrowind Requiem v0.96z80u — Context/Alchemy UI + Probe Gating

Changes from v0.96z80t:

1. Context F prompt now follows the Sun's Dusk colouring method more closely:
   - action text uses Morrowind's fontColor_color_normal;
   - the framed F icon is tinted with fontColor_color_normal_over;
   - the icon is no longer displayed as an untinted white frame.

2. Alchemy selection styling now matches the lockpick selector:
   - selected entries use a slim muted-gold vertical accent on the left;
   - selected text becomes lighter;
   - the old full rectangular selection frame is removed.
   This applies to selected ingredients/effects and existing highlighted apparatus limiters.

3. Trap-inspection context prompts are shown only while the player has at least one usable Probe in inventory.

4. Doors are now valid contextual probe-inspection targets in addition to containers.

5. Added Requiem setting:
   Settings -> Morrowind Requiem -> Locks and traps -> Offer trap inspection
   RU: Настройки -> Morrowind Requiem -> Взлом и ловушки -> Предлагать проверку ловушек
   Default: enabled.
   This controls only the contextual prompt/action, not the underlying trap system.

6. Borderless Requiem flat panels are less transparent.
   Shared alpha changed from 0.50 to 0.68 and is centralized in balance_config.lua under uiPresentation.flatPanelAlpha.

Technical notes:
- Probe inventory enumeration accepts OpenMW's userdata-backed inventory collections.
- Probe availability is cached briefly (0.20 s) to avoid rescanning the inventory on every 0.05 s contextual raycast.
- Lockpicking mechanics, 3D scene placement, knife/wrench placement, trap detection/disarm rules, and alchemy crafting balance were not changed.
