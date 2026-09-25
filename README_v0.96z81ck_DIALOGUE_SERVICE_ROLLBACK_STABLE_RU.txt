Morrowind Requiem v0.96z81ck — Dialogue service experiment rollback / stable base

Base: v0.96z81ch.

Changes relative to v0.96z81cj:
- removed the Lua overlay Investment service-button prototype;
- restored the native Investment dialogue topic and the v0.95a investment flow;
- restored the exact working Interface Reimagined dialogue skin/layout state from v0.96z81ch;
- NPC caption remains read-only (EditStatic + no key/mouse focus);
- hidden disposition bar and clipped native Persuasion row remain as in the working v0.96z81ch baseline.

Reason:
OpenMW 0.51 has no API for registering a custom NPC service row in the native DialogueWindow. A free-standing Lua overlay cannot participate in the native MWList layout, so it cannot reliably move the native service/topic separator and ordinary topics only when the service is available.
