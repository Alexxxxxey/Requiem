Morrowind Requiem v0.96z80zw — Generic Active Ability Framework

UNTESTED build (part of the post-"пока не могу тестить" backlog).

Core ability rules:
- abilities are selected through the ordinary Magic-window spell list;
- a separate bindable Ability action activates the selected Requiem ability;
- activation is Lua-authoritative: 0 Magicka cost and no native spell-cast animation;
- every ability owns an independent cooldown in seconds; cooldown 0 means no cooldown;
- cooldown counts only while world time is running and is preserved through save/load;
- native Use/Cast is suppressed while a Requiem selector ability is selected in Spell stance, so selector records cannot accidentally cast as normal spells;
- framework exposes I.RequiemAbilities for future perk/vampire/Corprus/etc. abilities; event-backed and direct toggle-effect abilities are both supported.

Test fixture (automatic startup Lua; no console setup):
1. Stamina Pulse [TEST]
   - 5.0 s cooldown;
   - instantly restores up to 25 Fatigue;
   - press again during cooldown to see remaining cooldown.
2. Night Vision [TEST]
   - no cooldown;
   - toggles native Night Eye magnitude 50 directly through Lua;
   - repeated Ability-key presses switch it on/off instantly.

Setup:
- Settings -> Scripts -> Morrowind Requiem -> Abilities -> bind Ability key.
- The startup test script automatically grants both [TEST] selector spells and selects the first one.
- Select either [TEST] entry in the normal Magic window, then press Ability key.
- Verify Magicka does not change and no spell-cast animation plays.

Existing Power of the Combatant is intentionally NOT migrated in this build. Its future custom cooldown is a balance decision; z80zw tests only the shared infrastructure.
