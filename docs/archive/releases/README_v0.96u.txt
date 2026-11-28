Morrowind Requiem v0.96u — Sneak Eye / Awareness HUD test

Automatic test setup:
- Disposable Kunthar spawns ~1500 units in front of the player, facing away.
- Enter Sneak: the native crosshair should be replaced by the Requiem eye.

Expected:
1. Nobody aware -> CLOSED eye (dash-dot-dash).
2. Approach/noise from behind -> eye starts opening as awareness grows.
3. SEARCHING -> half-open eye; it gradually closes as the search is close to giving up.
4. Move into Kunthar's view and let detection confirm -> fully OPEN eye.
5. Nearby neutral NPCs can also open the eye by visually detecting the sneaking player, but must not create Threat/Combat.
6. Leave Sneak -> Requiem eye disappears and native crosshair returns.

Threat semantics retained from v0.96t:
- SUSPICIOUS: inCombat=false
- WARNING: inCombat=false
- SEARCHING: inCombat=true
- COMBAT: inCombat=true
