# Current Work

Этот файл должен оставаться коротким и отражать именно текущее состояние разработки.

## Stable / important checkpoints

v0.35:
- Willpower / magicka regen base system;
- custom level-up menu;
- class/race starts adjustments;
- initial Stats Window Extender.

v0.36:
- rename to Requiem;
- race start consolidation;
- class selection UI improvements.

v0.37:
- race baseline used for subsequent derived attribute work.

v0.38:
- derived attributes pass:
  STR / END / AGI / Speed;
- carry/feather;
- H2H flat bonus;
- disease/poison resist;
- fatigue rework;
- ranged and Short Blade via Agility.

v0.39:
- sprint and movement-speed pass;
- armor-weight effects;
- inventory displays;
- swimming/stamina adjustments.

v0.47j:
- stable NPC movement adapter / activation cache.

v0.47l:
- accepted land mobility balance.

v0.95b:
- confirmed working economy/trade checkpoint.

v0.96z77a:
- working pickpocket checkpoint; current pass closed.

## Current development branch

Current development is in the v0.96... series.

Do not assume every experimental v0.96 build is a stable baseline.

## Active / recent areas

Current or recently active development includes:

- Conjuration / bound weapons — IN PROGRESS;
- magic school redesign — IN PROGRESS;
- spell casting systems;
- continuous / quick spell casting compatibility, including NPC usage — PLANNED / future work;
- perk UI — separate configurable perk menu hotkey is a current UI requirement;
- stealth awareness / search — IN PROGRESS;
- lockpicking / traps;
- canonical alchemy / potion systems exist; further design questions remain, with some changes UNTESTED;
- food and alcohol — main current pass closed;
- magic effects and UI presentation;
- equipment balancing;
- equipment physical material audit — incomplete;
- macOS / Interface Reimagined UI compatibility — verification required; see KNOWN_ISSUES.md.

Exact immediate task should come from the user's current instruction,
not from this list.

## Documentation audit

Static audit of `762b63c` completed on 2026-09-26: see [Documentation Status](DOCUMENTATION_STATUS.md).
Manual user review reconciled D1, I1, I2, I3, I4 and I7 at documentation/design-status level.
I6 is resolved after static path verification of `a448627` and explicit user acceptance:
Adamantium crafting/tempering requires Complex Metals (`requiem.smithing.dwemer`), not Fundamentals alone.
I6 is `DECIDED` + `IMPLEMENTED`; runtime remains `UNTESTED` in this review.
I5 remains open; I8 remains a possible smelting XP regression.
Other unresolved audit items are unchanged. No gameplay fixes or new runtime tests were performed.

## Testing rule

A feature is not TESTED just because it was implemented.

Only mark TESTED after explicit user confirmation or an actual documented test result.
