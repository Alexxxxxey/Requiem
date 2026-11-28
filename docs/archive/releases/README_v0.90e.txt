Morrowind Requiem v0.90e ACTOR DATABASE DUMP — test instructions

Purpose
=======
Create one inspectable canonical snapshot of every official Morrowind/Tribunal/Bloodmoon
NPC and creature, including engine-owned stats and empty Requiem-owned extension fields.

Test
====
1. Install v0.90e over the same base as v0.90c.
2. Start or load a game. No console setup is needed: this build has a dedicated startup
   Lua bootstrap which requests the dump automatically when the player is added.
3. Let the game run until openmw.log contains:
       [Requiem:ActorDB] READY
4. Send that openmw.log back for inspection, or run:
       python tools/extract_actor_dump.py /path/to/openmw.log

Filtering
=========
The script first scans Morrowind.esm, Tribunal.esm and Bloodmoon.esm and reads only the
record IDs of NPC_ and CREA records. Those IDs are the membership whitelist. It then
looks up each whitelisted ID in OpenMW's final resolved record database, so Requiem
patches to an original actor remain visible while new actors from Tamriel_Data/OAAB do
not enter the canonical actor database.

Inventory warning
=================
Reading an actor inventory can resolve levelled inventory. The dump records
resolvedBefore/resolvedAfter/status. Entries marked resolved-snapshot must be reviewed
before treating them as authored canonical inventory.

Future Requiem fields
=====================
Both NPC and creature entries already contain:
    perks = {}
    tags = {}
    combat = {}
    custom = {}
These are deliberately in the same actor sheet so future custom perks, creature combat
profiles, boss abilities and social rules do not live in a separate database.
