# Run pivot and kneeling full turn — installed trial, 2026-11-21

DECIDED / IMPLEMENTED / scoped TESTED. Ordinary Run now uses the same imported
pivot carrier as Sprint with0.78 foot-reach/lift and arm-swing variation.
Run retains0.85s, centered hips,16° forward body lean, native Run phase recovery
and its existing speed plant. Sprint's actual KF groups remain unchanged.

Fast stationary Sneak turns now contain the actual visible half-turn, using
the same clock-preserving native-yaw compensation as standing. The1.50s
choreography unloads the rear knee, transfers weight, alternately plants the
feet and returns to the exact accepted one-knee idle. Slow small turns, the
idle itself, relaxed hands and moving Sneak loops remain unchanged.

- [Native Run recording — both ordinary Robert bodies](running.gif)
- [Native kneeling recording — both ordinary Robert bodies](kneeling.gif)
- [Run contact sheet](running-contact.png) · [Kneeling contact sheet](kneeling-contact.png)
- [Native cases, hashes, scope and pending checks](openmw-check.json)
- [Full bank geometry and224 preserved prior groups](geometry-check.json)
- [Actual Robert support and foot planting](kneeling-support.json)
- [Male native log](male.log.gz) · [Female native log](female.log.gz)

Private OpenMW0.51 flat fixture, ordinary Robert0.3 bodies with common clothes;
no Requiem Fit/test body, standard profile/save or third-party modification.
Both directions/gaits preserve live clocks through bin changes and resume
native Run or owned kneeling idle. Slow turns retain small steps. Continuous
spin starts one full clip, movement/FP release it, actual inventory pauses the
world and Run→Sprint remains live. Stationary collision actor XY travel is0.
Original sole/knee skin, unloaded rear knee, planted feet and endpoints pass
offline: maximum planted ankle XY drift0.0223 units. Run ankle span67.04 units
versus unchanged Sprint82.64. These geometry measurements use actual KF/body
data, rather than native bone readback.

Authoring lives in `tools/animation_assets/full_turns.json`,
`tools/build_crouch_walk.py` and `tools/build_movement_transitions.py`.
Runtime extends `scripts/Requiem/crouch_walk_animation.lua` with generated
`source_turn_data.lua` and the existing central source-turn trigger settings.
No speed/cost, save schema, registration or localization change.224 prior
groups retain poses/timing, including standing/Walk, Sprint, idle and Sneak.

UNTESTED: user's normal-play visual acceptance, slopes and current-save replay.
Restart OpenMW to load the updated Lua/KF/YAML. Source FBXs remain read-only.
