# Rearward Sprint and directional lifecycle fix — 2026-11-20

DECIDED / IMPLEMENTED / PARTIAL native TESTED. User requests no backward or
rear-diagonal Sprint, then reports a running pose left on a standing actor/
inventory and periodic bent/straight arm changes during diagonal running.
The [reported inventory screenshot](reported_inventory.png) is user evidence,
not an automated reproduction of the exact full-profile failure.

## Runtime changes

- `movement.lua`: reject negative forward input for custom/Run-fallback Sprint;
  repeat the final gate after Power/Guard overrides before speed, Fatigue and
  training. The existing Speed adapter also rejects rear Sprint and removes
  its braking tail immediately. Ordinary backward Run and its penalty remain.
- `sprint_animation.lua`: use actual motion to witness/settle initial diagonal
  entry, then keep that live direction until input/mode/stance changes. Missing
  position samples no longer switch it back to native Slow Run. Companion Idle
  events do not remove the ongoing custom movement clip.
- Stop cancels owned movement and recovers low-priority native standing Idle;
  it does not restore the old moving Run. Stale callbacks cannot restart our
  group with released live controls. Only standing `idle` is cached, excluding
  swim/sneak/weather poses. Existing PLAYER onFrame handles stop/pause cleanup;
  no Speed/payment/jump simulation runs on real time. Active presentation stays
  on the existing simulation fast path until released.

Forward/forward-diagonal and prior side Sprint permissions, Dodge, NPC axes,
camera/jump ownership and all numeric speed/cost/config values remain. No KF,
body, source FBX, dependency, registration, localization or save schema changes.
No legacy migration, commit or archive. Full OpenMW restart loads the Lua fix.

## Model reproduction and checks

[Initial failing test](reproduction.txt): unchanged diagonal input plus a frame
without a new physics-position sample discarded the custom clip. That negative
case now passes with sparse samples, tiny direction corrections and companion
Idle. This establishes the switching mechanism; exact full-profile screenshot
reproduction is not claimed.

[Ten scoped model suites and syntax](regressions.txt) pass. The standing-Idle
restriction and [final stop tests](final_stop.txt) also pass. Coverage includes
zero axes while Run mode remains enabled, stale native Run callbacks, paused/
unpaused presentation, source masks and stable clocks, camera/exhaustion/forward
jump regressions, rear custom/fallback admission, reversal tail, final speed/
Fatigue/training permission, Charge override, ordinary Run, ramps, flight,
Slowfall, Power and alcohol falls. [Final standing check](standing_idle.txt).

## Native scope and observed limit

The original Robert female Dark Elf PLAYER fixture loads actual current
movement/presenter, with unchanged native head/underwear. Its private Sprint
input/resource boundary isolates playback, not full-profile payment. The three
rear directions and return-from-FP deliberately hold Sprint input throughout.

[Native validator](native_validation.json) and [bounded log](native.log) pass:
five custom groups with advancing clocks and signed travel; no custom replay
count changes during settled diagonals; held rear Sprint denied with zero
Sprint momentum; forward Fast/diagonal/tail preserved; FP/TP backward recovery,
armed fallback and Idle. No Lua errors. [Visible stopped Idle](stopped_idle.png)
was captured through native F12 and inspected in the game. Private wrapper/
input/resource scripts are retained here; base fixture configuration/addon are
in [the original native evidence](../native_validation/).

Inventory opened during an active run retained the paused world's last rendered
running pose. After closing it and choosing Stop, visible standing Idle returned.
Do not claim that cancelling a group immediately reevaluates its rendered bones
inside an already-paused menu. OpenMW supplies zero frame duration while paused
([official0.51 Lua manager](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwlua/luamanagerimp.cpp)).
The final inventory-after-stop capture was interrupted when CUA became
unavailable. That visual pass, exact full-profile/custom-inventory behavior,
other bodies/gear/terrain, native current-save replay and user confirmation
remain UNTESTED. This is a bounded gameplay fix, not complete visual acceptance.

Revalidate the retained log with:

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_directional_native_probe.py docs/assets/directional_jog_20261120/lifecycle_fix/native.log --lifecycle --output docs/assets/directional_jog_20261120/lifecycle_fix/native_validation.json
```

[Current runtime hashes](current_hashes.json); all original KF/source hashes
remain in [the original manifest](../hashes.json). The last code refinement
limits cached Idle to standing `idle`; the native fixture used that same Idle,
and its targeted model checks passed afterward. No native re-run is claimed
after that one-line cache restriction.
