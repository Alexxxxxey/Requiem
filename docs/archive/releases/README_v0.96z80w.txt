Morrowind Requiem v0.96z80w — Trap Convenience / Lockpick Animation / Tempering UI / Alchemy Entry

Base: v0.96z80v.

Changes:
1. Contextual "Check for traps" is offered only when Cheap Tricks is learned and at least one usable Probe of any quality is in inventory. Settlement-door suppression still applies when enabled.
2. Temporary Probe restoration no longer leaves an empty-handed player in Weapon stance (raised fists).
3. Opened/disarmed lockables are remembered as a sparse persistent save set. Contextual trap inspection is never offered again for those references.
4. Each lockpicking tension press plays the player's blended upper-body pickprobe attack gesture while the selected lockpick is equipped.
5. Added a separate "Trap conveniences" settings group, all enabled by default:
   - Offer trap inspection
   - Offer detected-trap disarming
   - Hide inspection prompts on settlement doors
   - Automatically equip a probe
6. Equipment tempering window now uses the same borderless flat Requiem/Sun's-Dusk-style panel as the current lockpick selector.
7. Using ANY alchemical apparatus from inventory opens Requiem Alchemy. The built-in inventory Interface is replaced/closed before the custom laboratory appears.

Notes:
- Disabling auto-equip keeps contextual inspection available, but requires the player to equip a Probe manually before using it.
- Disabling contextual trap conveniences never removes the underlying manual Probe/Lockpick mechanics.
- Existing lockpicking 3D scene placement and fixed knife/wrench positions are unchanged.
