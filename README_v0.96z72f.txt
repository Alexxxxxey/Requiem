Morrowind Requiem v0.96z72f

Bugfix build after z72e.

What was wrong:
- The new Secret Master scale-selection code in security_lockpicking_global.lua called a local helper `lower()` before that helper had been defined.
- In Lua, local function values are not available before their assignment, so this caused repeated runtime errors during scene pose updates whenever a non-Skeleton pick was used.
- Because of that, ordinary lockpick visuals could fail to update or disappear, which is exactly what the screenshots/log showed.

What changed:
- Moved the `lower()` helper above `pickVisualScale()` so the global scene-pose handler no longer errors.
- Updated the global/player READY version strings to `v0.96z72f` so the log reflects the real build.
- No new visual retune yet: this build is meant to restore correct execution first so we can judge positions reliably.
