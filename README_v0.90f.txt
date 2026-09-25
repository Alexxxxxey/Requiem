Morrowind Requiem v0.90f — Dialogue / Disposition Audit

Purpose
-------
Inventory/NPC/creature changes are NOT the purpose of this build. This build only audits
all active official Bethesda dialogue INFO entries that require positive Disposition.
It is the data-gathering step before replacing vanilla persuasion with Requiem's
[Persuade] / [Bribe] / [Intimidate] social checks.

How to test
-----------
1. Launch or load the game normally.
2. No console commands are needed. The dedicated startup Lua bootstrap starts the audit.
3. Wait until openmw.log contains:
   [Requiem:DialogueAudit] READY
4. Upload that openmw.log.

What is captured
----------------
- only INFO records originating in Morrowind.esm / Tribunal.esm / Bloodmoon.esm;
- final resolved values from the current load order;
- Topic, Greeting, Persuasion and Voice records when Disposition > 0;
- full speaker/player filters;
- all additional conditions (Journal, Global, Local, Choice, player stats, etc.);
- response text and result script;
- two neighbouring INFO entries before and after the target for context.

Tamriel Data / OAAB
-------------------
New dialogue INFOs added by Tamriel Data, OAAB or unrelated mods are excluded even if
inserted into an original topic. Overrides of an original Bethesda INFO keep their
original identity and are therefore included using the final resolved value.
