Morrowind Requiem v0.96z76b — INVENTORY EXTENDER PICKPOCKET

Changes from v0.96z76a:
- Pickpocket still starts from the dedicated Dialogue action «Карманная кража» / “Pickpocket”.
- Requiem's separate custom pocket-list window is retired; the target inventory is now shown through Inventory Extender's Container/pickpocket UI.
- Requiem registers Inventory Extender row-use and row-pickup handlers, so Requiem remains authoritative for perk tier, item class and target-level skill requirements.
- Added a compatibility override for Inventory Extender util/pickpocket.lua: Requiem item visibility is used and IE's random take/close rolls are disabled.
- Fixed the dialogue-facing false detection from v0.96z76a. A deterministic successful theft no longer calls OpenMW's generic witness roll, which previously treated the conversation target as seeing the crime.
- Successful items still keep victim ownership provenance and are written to Inventory Extender's stolen-item ledger.
- Existing same-owner resale protection remains intact.

Expected flow:
Dialogue -> Pickpocket action -> Inventory Extender Container -> click eligible item -> deterministic Requiem transfer -> IE refresh.

Testing:
See PICKPOCKET_TEST_v0.96z76b_RU.txt.
