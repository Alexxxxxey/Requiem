Morrowind Requiem v0.96z81ac

Changes in this build
- Tempering menu now shows all temperable items, including currently blocked ones.
- Tempering list sorts actionable items first.
- Tempering rows that cannot currently be improved are rendered in gray and keep their reason text.
- Enchanting soul-gem list now sorts usable gems first.
- Soul gems blocked by perk/power cap are rendered in gray while preserving the existing reason text.
- Shared item picker exposes a disabled-row text color for consistent unavailable-state styling.

Focus test
1. Open tempering and confirm items with all requirements met appear above blocked items.
2. Confirm blocked tempering rows are gray and still explain the blocker.
3. Confirm a steel longsword without material is still visible, gray, and shows its reason.
4. Open enchanting -> choose soul gems and confirm unusable gems are below usable ones and shown in gray.
