Morrowind Requiem v0.96z56 — PROJECTED BOUNDS NATIVE TOOLTIP ANCHOR TEST

Purpose
- Retry named lock tiers without detached/fixed HUD positioning.
- Reconstruct OpenMW's world-tooltip focus Y from the focused object's projected bounding box.

Method
- Player script gets the focused lockable from the normal center rendering ray.
- Calls GameObject:getBoundingBox().vertices.
- Projects all 8 vertices with camera.worldToViewportVector().
- Uses min projected Y as the focused object's screen-space top bound.
- Mirrors native world-tooltip vertical rule: bottom = focusY * screenHeight - 20 px.
- Draws the named lock tier a fixed row offset above that bottom edge.
- Native numeric lock row is colour-camouflaged only in this test build.

Why this should move better than z53/z54
- z53 followed a triangle ray-hit point, which changes over the surface of the mesh.
- z54 used a fixed screen position.
- z56 follows the whole model's projected bounds, matching the renderer strategy OpenMW historically/currently uses for focus-object screen bounds.

Diagnostics
- SHOW log includes bboxViewport min/max, hitY, projected vertex count, overlay pixel position.
- If motion matches perfectly but vertical row offset is slightly wrong, only lockRowFromBottom needs calibration.

Security gameplay
- Unchanged from z55: deterministic lockpicking, perks 5/45/90, tool gates, Security wear, Skeleton Key 50-use bypass, hidden-trap z49 architecture.
