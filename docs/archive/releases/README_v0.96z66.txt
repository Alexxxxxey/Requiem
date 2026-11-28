Morrowind Requiem v0.96z66 — 2D LOCK VISUAL SLICE

Purpose
-------
Replace the hard-to-read temporary Dwemer-gear world scene from z65 with a readable UI lock while preserving the proven minigame mechanics.

Changes
-------
- Uses the accepted Requiem lock artwork as the centered lock plate.
- Removes temporary world-space Dwemer gear / lockpick scene rendering from the active minigame path.
- Adds a darkened full-screen backdrop for readability.
- The central cylinder is a separate animated UI layer and visually rotates from 0 to 90 degrees.
- The lockpick is a separate UI sprite controlled by mouse position over the upper semicircle.
- Cylinder/pick animation uses 5-degree sprite frames for OpenMW UI compatibility.
- Lock access gates, inventory auto-selection, sweet-spot math, Security x1.0..x1.5 sweet-spot scaling, success resolution and current z65 wear behavior are unchanged in this build.
- Hidden traps remain on the stable z49 flow.

Test
----
1. Start a new game/debug test as before; the two temporary Novice/Master crates are spawned automatically.
2. Buy the required Security perks or use Skeleton Key bypass.
3. Activate a locked crate normally; no equipped pick is required.
4. The screen should darken and show the new brass lock centered on screen.
5. Move the mouse across the upper half of the lock: the lockpick sprite should follow in 5-degree steps.
6. Hold a mouse button: the central key cylinder should rotate until the angle allowed by the current pick position.
7. Find the sweet spot and reach 90 degrees to open.
8. Esc / leaving Interface mode should cancel and clean up all UI layers.

Note
----
The agreed new durability model (damage only from sustained incorrect pressure, quality/Fortify durability, no fixed success wear) is intentionally NOT implemented yet. z66 isolates the visual/UI conversion first.
