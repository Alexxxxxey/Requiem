MORROWIND REQUIEM v0.90i — SPEECHCRAFT PILOT

This is deliberately a 3-barrier vertical slice, not the final mass conversion.

START TEST
1. Start a new game / load into the test character.
2. Wait for:
   [Requiem:SpeechcraftTest] READY | v0.90i
3. Three NPC copies are spawned next to the player:
   - Adaves Therayn — topic Addhiranirr / Аддхиранирр
   - Sottilde — topic code book / кодовая книга
   - Meril Hlaano — topic slander / клевета
4. Open those topics. Their current disposition is deliberately below the original threshold.

EXPECTED
- Instead of the vanilla low-Disposition line you should see a Requiem gate and native clickable Choices.
- Adaves: Persuade / Bribe / Intimidate / Leave.
- Sottilde: Persuade / Bribe / Intimidate / Leave.
- Meril: Persuade / Intimidate / Leave (no Bribe by design).
- The debug HUD/log shows the deterministic numbers before you choose.
- Successful Code Book resolution must physically transfer bk_sottildescodebook and set FG_Sottilde to 50.
- Successful Addhiranirr resolution must run Journal A1_6_AddhiranirrInformant 5.
- Successful Slander resolution must run Journal HR_HlaanoSlanders 50.
- Successful Bribe must subtract the computed gold cost.
- Speechcraft XP is granted once per barrier, never on failure and never again on repeats.

IMPORTANT
If the player naturally reaches the original required Disposition (70/70/75), the original Bethesda INFO remains authoritative and no Requiem Speechcraft XP is awarded.
