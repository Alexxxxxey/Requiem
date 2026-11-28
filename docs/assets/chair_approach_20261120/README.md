# Chair approach V1 · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. User asks to improve the
motion approaching the point where sitting starts. Scope is the short final
alignment, after ordinary navigation and floor turn, before the existing sit.
The regular walking/turn owner and installed V3 sit/rise bank are retained.

Extend the existing furniture stride builder and clock owner. Three human
banks (front/left/right, existing support heights) now have a modest weight
shift and counter-moving arms: step length44 versus48, lift6 versus8, mean
hip drop5 versus6, sway1.2, bob0.6, shoulder swing6°, elbow bend5°. Fixed-length
legs retain planted support contacts and exact neutral endpoints. All art
values live in tools/animation_assets/furniture_study/chair_approach_v1.json.
Other families/beast animation files are unchanged. Consumers sharing the
chair-front transport, including cushions, receive the same presentation.

The existing stride clock eases only chair-family groups: smooth velocity
start0.14s and stop0.22s, peak64 units/s unchanged. Short gaps reduce peak
speed; they do not rush a full step into a tiny distance. For44 units, alignment
lasts0.8675s versus0.6875s. Native far/near ray selection and actual clock-debt
compensation remain. Very high float clocks may round to the final pose a
fraction early; retain that pose until the double-precision stop finishes.
Pause does not consume distance. Pace is plain data in the existing bridge
save state; no new owner, registration, migration or dependency edits.

TESTED: deterministic rebuild and OpenMW KF parser on all three installed
banks;16 ordinary/beast eight-family endpoint/continuous-travel checks;
16 directional plant/floor/anatomical-width profiles on chair-left, maximum
support drift0.214 units. Other chair directions share the same limb curves.
48 unchanged floor clock cases and30 chair short/near/far clock cases cover
30/60/240fps, repeated float samples, capped speed, pause and current-state
resume.10 scoped owner/admission/reservation/tavern/cushion Lua models pass.
The unchanged V3 seat bank SHA is in installation.json.

TESTED native, bounded: four actual-owner NPC cycles in Eight Plates, ordinary
Robert male Alvis Teri/female Brara Morvayn, two approach starts, all admitted
on LEFT. Each reaches seated/rise/grounded exit. Re-skin62 actual logged native
alignment frames against real placed chair0xdcb5/table0xdcad: no full visible
Robert body intersections. This is offline contact evaluation of native
played poses, not a native pixel capture or head/outfit certification.

UNTESTED: subjective visual acceptance, native PLAYER/full-profile/current-
save replay, other directions/furniture/races/outfits and complex routes.
CUA still returned a stale shelf view, so native motion screenshots are not
used as acceptance. The GIF is an honest offline original-Robert preview;
left is the old44-unit alignment, right V1, both followed by identical V3 sit.
It illustrates final alignment only, not pathfinding or the floor turn.

Evidence: installation.json, comparison/timing.json, preview/preview.gif,
preview/contact.png, preview/preview_receipt.json, footplants.json,
endpoints.log, lua-checks.log, consumers.log, cushions.log,
native-events.txt, native-step-frames.txt and native-contacts.json.
The large intermediate render frames/mesh cache were removed; they reproduce
from the two compact comparison KFs.

## Reproduce

Use the project's NumPy/SciPy authoring Python and extracted vanilla KFs.

```sh
python tools/build_bed_stride.py /path/to/extracted/meshes --rig xbase_anim --family chairfront --family chairleft --family chairright --check
python tools/test_bed_stride.py
python tools/test_furniture_footplants.py --family chairleft --report /private/tmp/chair-plants.json
python tools/check_project.py --syntax scripts/Requiem/furniture_step.lua scripts/Requiem/balance_config.lua --test tools/test_furniture_bridge.lua tools/test_player_chair_controls.lua tools/test_player_bed_approach.lua tools/test_night_rest.lua tools/test_player_bed_admission.lua tools/test_chair_placement.lua tools/test_seat_clearance.lua tools/test_chair_reservations.lua tools/test_tavern_seats.lua tools/test_cushion_seating.lua
python tools/test_chair_approach_contacts.py --log docs/assets/chair_approach_20261120/native-step-frames.txt --cache /private/tmp/chair-contact-cache --output /private/tmp/chair-contacts.json
```

--output-root stages assets; --baseline reproduces the previous gait into a
private output for comparison. Do not install baseline output over the trial
unless intentionally rolling it back. Both stock sources are still required
when rebuilding both rigs; use --rig for a scoped human build. Full OpenMW
restart required. No commit, ZIP, text localization or gameplay-speed change.
