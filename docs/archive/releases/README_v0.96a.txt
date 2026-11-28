Morrowind Requiem v0.96a — Threat State / Stealth Prototype

Purpose of this build:
- Validate the first Requiem-owned awareness state machine before we make it
  authoritative over NPC stealth/search/aggro behavior.

Important gameplay rule implemented now:
- SUSPICIOUS or higher => RequiemThreat.isInCombat() == true.
- Actual OpenMW Combat target => COMBAT / engineCombat == true.

Test setup is automatic. A passive Rat is spawned by a dedicated Lua bootstrap.
No manual console setup is required for the first pass.
