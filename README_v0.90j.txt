MORROWIND REQUIEM v0.90j — SPEECHCRAFT PILOT HOTFIX

This keeps the same three pilot barriers as v0.90i and fixes issues found in the first test log.

START TEST
1. Start a new game / load into the test character.
2. Wait for:
   [Requiem:SpeechcraftTest] READY | v0.90j
3. Three NPC copies spawn next to the player:
   - Adaves Therayn — Addhiranirr / Аддхиранирр
   - Sottilde — code book / кодовая книга
   - Meril Hlaano — slander / клевета
4. Open those topics while their Disposition is below the original threshold.

WHAT TO TEST
- Persuade: deterministic success/failure from Speechcraft vs requirement.
- Intimidate: must now return an explicit true/false result; score is normalized to a sane 0..100 combat-threat scale.
- Bribe: subtracts the computed gold on success.
- Native Persuasion modal is considered disabled by Requiem:
  - native Speechcraft XP is suppressed;
  - any base-Disposition change produced by a vanilla Persuasion response is rolled back on the next frame.
  - OpenMW 0.51 still renders the native Persuasion button/modal; this hotfix neutralizes its gameplay effect rather than reimplementing the whole Dialogue UI.
- Requiem Speechcraft XP is granted once per successfully resolved barrier and never again for that barrier.

EXPECTED QUEST RESULTS
- Addhiranirr success: original Bethesda result script runs (Journal A1_6_AddhiranirrInformant 5).
- Code book success: original script transfers bk_sottildescodebook and sets FG_Sottilde 50.
- Slander success: original script runs Journal HR_HlaanoSlanders 50.

LOG MARKERS
[Requiem:Speechcraft] GATE
[Requiem:Speechcraft] RESOLVED
[Requiem:Speechcraft] VANILLA PERSUASION BLOCK
[Requiem:SpeechcraftGlobal] VANILLA RESET
[Requiem:SpeechcraftXP] native Speechcraft XP suppressed
