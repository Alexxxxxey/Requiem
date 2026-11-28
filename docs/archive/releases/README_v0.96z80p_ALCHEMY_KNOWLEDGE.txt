Morrowind Requiem v0.96z80p

Alchemy ingredient knowledge foundation.

Changes:
- all 79 Requiem alchemy ingredients start with unknown effects per save;
- tasting a supported ingredient consumes one unit and reveals only slot 1;
- knowledge is serialized with the player save, not shared through player_storage.bin;
- Alchemy skill and knowledge are separate: skill 100 does not reveal unknown effects;
- known effects still obey extraction thresholds 0/25/50/75;
- mixture UI only exposes common effects known for both selected ingredients;
- hidden common effects do not leak their names;
- native ingredient use is suppressed for Requiem alchemy-pool ingredients so legacy ESM effects cannot conflict with the custom matrix;
- apparatus quality caps, potion catalog, shared UI style switch, and z80o Full UV lock assets are unchanged.
