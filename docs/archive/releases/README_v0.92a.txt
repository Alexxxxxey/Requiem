Morrowind Requiem v0.92a — EQUIPMENT ECONOMY SOURCE DUMP
==========================================================

Purpose
-------
One-run, read-only source export required to build the real mass economy patch
without recreating or replacing equipment records.

Why this exists
---------------
OpenMW Lua 0.51 exposes ArmorRecord.value / WeaponRecord.value as read-only.
world.createRecord can create a new Generated: record, but cannot override the ID
of an existing Morrowind record. The native barter window reads the record value.

Therefore v0.92a scans the active ESM3 load order through openmw.vfs and exports
the exact final raw WEAP/ARMO records for every item in Requiem's canonical
EquipmentDB. The next build will copy those exact records and change ONLY the
Value field inside AODT/WPDT.

Test
----
Start a new game normally. No NPC, quest, inventory, skill, attribute, or item is
changed. Wait until openmw.log contains:

  [Requiem:EconomySource] READY | send this openmw.log back to build the actual v0.92 economy override addon

Then send openmw.log.

Planned first-pass armor set anchors
------------------------------------
Netch 180; Chitin 250; Iron 400; Steel 650; Bonemold 900; Dwemer 1500;
Orcish 2400; Adamantium 4000; Glass 6000; Stalhrim 7000; Ebony 8000;
Daedric 15000.

These are developer-facing balance anchors, not final immutable numbers.
