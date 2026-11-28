Morrowind Requiem v0.90d — NPC DATABASE DUMP TEST

Purpose
-------
Create one full inspectable NPC character-sheet database from the actual resolved
OpenMW load order. This is developer infrastructure for the future Requiem NPC
system (perks, social traits, combat/magic profiles, etc.).

How to test
-----------
1. Install v0.90d over the current Requiem build.
2. Start OpenMW and load any save (or start a new game).
3. The dedicated startup bootstrap automatically requests the dump.
4. Keep the game running until the log contains:
     [Requiem:NPCDB] READY | upload this openmw.log or run tools/extract_npc_dump.py on it
5. Send that openmw.log back for analysis, or run:
     python tools/extract_npc_dump.py /path/to/openmw.log

Generated files
---------------
- requiem_npc_database.json
- npcs.generated.lua
- requiem_npc_database_summary.txt

The generated npcs.generated.lua is intentionally a single readable file so a
specific NPC can be opened and inspected in one place.

Important inventory note
------------------------
OpenMW 0.51/API 129 exposes full NPC stats/spells only through an actor instance,
not through NpcRecord. The dumper therefore creates a temporary disabled actor for
each record and removes it after inspection.

Inventory can contain levelled entries. Every NPC row records resolvedBefore,
resolvedAfter and status. A status of resolved-snapshot means the inventory shown
is an effective resolved snapshot and must not yet be treated as the authored
canonical source inventory. We will use the first real dump to see how common this
is before deciding whether a second raw-content extraction pass is needed.

Developer controls
------------------
All dump tuning is centralized in scripts/Requiem/balance_config.lua -> debug:
- enableNpcDatabaseDump
- npcDatabaseDumpIncludePlayerRecord
- npcDatabaseDumpBatchSize
- npcDatabaseDumpChunkSize
- npcDatabaseDumpProgressEvery

This test build does not change NPC gameplay data.
