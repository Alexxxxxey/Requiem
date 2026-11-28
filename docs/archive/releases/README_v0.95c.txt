# Morrowind Requiem v0.95c — Equipment Support Policy

This is a focused content-policy build on top of confirmed v0.95b. Economy/barter/restock behavior is unchanged.

## What to test

The startup harness automatically grants representative items and materials.

1. **Steel Longsword** — must appear in Craft and Temper.
2. **Ancient Steel Cuirass** (`steel_cuirass_ancient`) — must be temperable but must NOT appear in Craft.
3. **Iron Arrow** — must be craftable but must NOT appear in Temper.
4. **OAAB Chitin Longbow** (`ab_w_chitinlongbow`) — remains selected/supported.
5. **TD Orcish Crossbow** (`t_orc_regular_crossbow_01`) — remains selected/supported.

Expected startup log:
`[Requiem:EquipmentPolicyTest] AUDIT|selected=387|craftable=378|upgradeable=365|missingRecord=0|missingCatalog=0|badFields=0|plannedWep=7`

Then:
`[Requiem:EquipmentPolicyTest] READY|v0.95c|...`

## Canonical policy

Every selected ordinary item now explicitly has:
- `supported`
- `material`
- `upgradeable`
- `craftable`
- `kind`
- `family`

The complete generated Equipment DB is still kept for provenance/native baselines, but simply existing in OAAB/Tamriel Data no longer makes an ordinary record temperable.

## WEP

Imperial Longbow, Nordic Longbow and Orcish Longbow are selected in principle, but this build does not invent their IDs or bundle their files. Their real WEP 2.0.2 records/assets must be audited before integration.
