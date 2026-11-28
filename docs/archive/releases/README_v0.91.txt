Morrowind Requiem v0.91 — MASS SPEECHCRAFT (RU DEBUG)

Purpose
This build is intended for a real test playthrough rather than one-NPC-at-a-time testing.
It mass-generates Requiem Speechcraft alternatives for the original Bethesda Topic dialogue disposition gates found by the v0.90h audit.

Install / test
1. Replace the previous Requiem test build with this one.
2. Keep the normal load order: Requiem.omwaddon, Requiem.omwscripts, Requiem_RU.omwaddon.
3. Start a new game or continue a test save.
4. No console setup is needed.
5. Confirm the log contains:
   [Requiem:SpeechcraftMassTest] READY | v0.91
6. Play normally. Whenever a Bethesda Topic response is blocked by a converted Disposition requirement, Requiem should offer social methods.

What to report during playthrough
For any dialogue that feels wrong, send openmw.log and describe the NPC/topic. Debug GATE lines include:
- generated barrier key
- topic
- original Bethesda INFO ID
- classification category
- actor ID
- current / required Disposition
- Persuade threshold
- Intimidate power / resistance
- Bribe cost

This makes a bad conversion fixable by one source INFO ID in tools/speechcraft_mass_overrides.json.

Known policy
- Relationship/reward tiers remain vanilla when already classified as such.
- "пожертвования для бедных" remains vanilla.
- "присвоенные деньги" remains vanilla.
- "недовольство в храме": Persuade only.
- "клевета": Persuade + Intimidate, no Bribe.

Important localization note
The mass dialogue addon is RU-only in v0.91. Requiem_EN.omwaddon is included unchanged, but mass Speechcraft is intentionally inactive without Requiem_RU.omwaddon. A future English mass build should be generated from an English dialogue audit so original English response text can be preserved exactly.
