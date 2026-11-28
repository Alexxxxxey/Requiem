Morrowind Requiem v0.96z71q — VANILLA KNIFE TENSION WRENCH

Security lockpicking visual iteration based on v0.96z71p.

Changes:
- Tension wrench remains a separate world visual with its own insertion animation and blocked-position shake.
- Wrench visual resolves vanilla Morrowind record `misc_com_wood_knife` at runtime.
- This is the same vanilla Wooden Knife geometry embedded in Skyrim-Inspired Lockpicking 58747's SL_lock.nif.
- The live record supplies the model path, so installed model/texture replacers remain authoritative.
- The knife is scaled and offset so its metal blade tip enters the lower keyway and its wooden handle stays visible to the left.
- Fixed-zero keyway orientation from z71p is retained.
- Requiem's old tension_wrench.dae remains only as a developer fallback if the vanilla record/model cannot resolve.

Expected log:
READY | v0.96z71q | ... vanilla Wooden Knife tension wrench ...
VISUAL RECORDS ... wrenchSource=misc-record:misc_com_wood_knife ...
