Morrowind Requiem v0.96z81cg — Dialogue: clip native Persuasion row

Base: v0.96z81ce.

Changes:
- Reverted the v0.96z81cf empty sPersuasion GMST workaround completely.
- Interface Reimagined 0.6.7 dialogue layout remains the base.
- OpenMW 0.51 still creates the native Persuasion row internally, but TopicsList is now placed inside a clipping viewport and shifted upward so its first engine-owned row is outside the visible area.
- This is intended to remove both the blank Persuasion slot and its extra horizontal separator without changing NPC-name/caption data.
- The disposition bar remains hidden as in v0.96z81ce.

Test:
1. Open dialogue with a normal NPC.
2. Confirm NPC name behaves as a normal caption and cannot be edited.
3. Confirm there is only one header separator under the NPC name.
4. Confirm Persuasion is absent and the first real topic/service starts directly below the header.
5. Check merchant/trainer/travel NPCs.
