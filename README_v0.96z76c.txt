Morrowind Requiem v0.96z76c — SNEAK-ONLY PICKPOCKET

Changes from v0.96z76b:
- Removed the custom Pickpocket button/action from Dialogue completely.
- Requiem Pickpocket now has a single TES-style entry: Sneak + Activate an NPC.
- Normal non-sneaking activation is untouched and opens ordinary Dialogue.
- Inventory Extender remains the pocket UI once Sneak+Activate starts Pickpocket.
- Deterministic Requiem item tiers, perk/skill requirements, stolen provenance and IE stolen ledger from v0.96z76b are retained.
- No extra front/back requirement was added in this pass: the entry condition is Sneak state, matching the requested TES-style interaction.

Expected flow:
Sneak -> Activate NPC -> Inventory Extender Container -> click eligible item -> deterministic Requiem transfer -> IE refresh.

Testing:
See PICKPOCKET_TEST_v0.96z76c_RU.txt.
