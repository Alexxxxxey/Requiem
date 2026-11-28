Morrowind Requiem v0.96z33 — MARKSMAN QUICK SHOT + RAPID RELOAD

Changes on top of v0.96z32:

1. Quick Shot
   - Requires Marksman 60.
   - Current branch prerequisite: Ranger.
   - Bow draw phase (shoot start -> shoot max attack) speed x1.50.
   - Does NOT modify damage, Fatigue totals, release or follow-through speed.

2. Rapid Reload
   - Requires Marksman 60.
   - Requires Quick Shot.
   - Crossbow reload/follow phase speed x1.50.
   - Does NOT accelerate the firing phase or modify damage/Fatigue.

3. Full-draw stamina synchronization
   - combat_stamina.lua mirrors Quick Shot's x1.50 draw speed.
   - Draw Fatigue reaches its full amount at the new visual full-draw point.
   - Bow hold Fatigue starts at that same point.

Expected debug log examples:
  Heavy Bow without Quick Shot: class x0.800 perk x1.000 (none) => playback x0.800
  Heavy Bow with Quick Shot:    class x0.800 perk x1.500 (QuickShot) => playback x1.200
  Light Bow with Quick Shot:    class x1.100 perk x1.500 (QuickShot) => playback x1.650

For crossbows, Rapid Reload should appear only on shoot-follow/reload segments:
  class x0.750 perk x1.500 (RapidReload) => playback x1.125

The Marksman startup test still sets Marksman to 100 and grants enough perk points for this slice.
