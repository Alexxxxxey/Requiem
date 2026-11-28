# CHAT HANDOFF — Production availability, 2026-10-12

- **Commit:** none; existing dirty working tree preserved. Installed task files
  directly into `/Users/aleksey/Code/Requiem/Requiem` after scoped verification.
- **Goal:** distinguish available and unavailable production entries without
  reading requirements; keep selection independent.
- **Design:** warm light text/full icon/checkmark versus gray text/dim icon/
  prohibited symbol. Gold left bar means selection only. Blocked recipes keep
  inspection; pre-existing consumer selection vetoes remain. Marker gets its
  own space, retaining quantities. Summary placeholders remain unmarked.
- **Implementation:** common `itemRow` and noninteractive `resultCard` accept
  `available=boolean`. Omitted state keeps ordinary selection behavior;
  legacy `disabled=true` also dims the icon. Fix always-gray `and nil or gray`
  in forge/cooking and selection override of gray in forge/cooking/tempering.
  Wire recipe, material, current tool, enchanting, recharge selection and
  disenchant gates. Result/action entries respect pending transactions;
  component availability remains its existing eligibility check. Creation
  preview respects the existing NPC-service gold requirement.
- **Alchemy:** result and button share the existing brew-attempt permission:
  two ingredients, mortar, perk and no pending request. Hidden/known effect
  matches do not decide availability. Unknown mixtures can still be attempted;
  preview information and ingredient rows preserve the knowledge boundary.
- **Important files:** `scripts/Requiem/item_picker_ui.lua`, `balance_config.lua`,
  `smithing_crafting_ui.lua`, `smithing_upgrade.lua`, `cooking_player.lua`,
  `enchanting_player.lua`, `alchemy_mvp_player.lua`; two new Requiem-owned
  `textures/Requiem/{available,unavailable}.png`; focused shared-layout and
  forge regression tests. Canonical UI/Crafting/Alchemy design, known issues
  and development changelog updated.
- **Config:** presentation only, `uiPresentation.itemAvailability`:
  `disabledIconAlpha=0.38`, `markerSize=18`, `markerGap=6`. Gameplay balance,
  recipes, XP, resource costs, prices, grants and inventory remain unchanged.
- **Save compatibility:** no state/schema/migration changes. Restart OpenMW;
  current save may be loaded normally. Source masters and external mods untouched.
- **Tests:** nine unique Lua syntax targets (seven production, two tests) and
  three unique focused models PASS with mocked OpenMW APIs: actual shared
  layout/Alchemy gate, actual forge→global transactions/CF XP, existing Alchemy
  cures and known-only preview. Availability × selection, icon alpha, marker
  shapes/layout, separate quantities, clicks/tooltip lifecycle, unknown
  matching/nonmatching mixtures, brew gates, pending requests and final-input
  depletion covered. Task diff, local documentation links, PNG structure and
  installed-file hashes checked. This does not establish native rendering.
- **Known issues:** actual OpenMW rendering, RU/EN font/UI scales, Interface
  Reimagined appearance and all menu-specific interactions remain UNTESTED.
  See [pending checks](KNOWN_ISSUES.md#production-availability--native-visual-validation-pending).
- **Open questions:** none blocking; brightness/marker sizing may be tuned after
  a real screenshot if needed. No new gameplay question introduced.
- **Recommended next step:** fully restart and inspect an available unselected
  recipe next to an unavailable one, then select the unavailable recipe.
  Check bright/check versus dim/prohibited remains independent of the gold bar;
  quantities, hover, requirements and result metadata fit. Repeat for cooking,
  tempering, enchanting and Alchemy known/unknown mixtures. No archive produced.
