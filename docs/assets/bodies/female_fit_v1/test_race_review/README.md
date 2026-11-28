# Playable body-test race — native review, 2026-11-17

PARTIAL TESTED: delivered RU addon loaded alongside Morrowind.esm in the existing
isolated body-review fixture. Its fit probe reuses the delivered RACE/BODY and
NPC fields, changing only the private NPC ID. No duplicate fit registration in
the fixture. [NPC assembly](test_npc.png), [female RaceDialog selection](race_menu_female.png),
[hash/scope receipt](verification.json). Selection/confirmation and the bare
`PlaceAtPC "req_visual_fit_npc" 1 120 0` command were accepted natively.

Five record suites and existing unknown-race presentation checks pass. Native
full Requiem chargen quest flow, all head/hair combinations, first-person and
complete clothing/armor/animation acceptance remain UNTESTED. Body appearance
retains its known prototype surface/material limits. No existing NPC/race or
external dependency resources were changed. The test addons contain new records
only and have Morrowind.esm as their sole master.
