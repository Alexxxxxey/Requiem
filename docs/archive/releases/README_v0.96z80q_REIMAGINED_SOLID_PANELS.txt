Morrowind Requiem v0.96z80q — Interface Reimagined solid panels

UI-only patch over v0.96z80p.

Changed:
- Requiem UI style helper now uses MWUI boxSolid for framed panels in Interface Reimagined mode.
- Keeps the thin/single-border Reimagined look, but removes the excessive transparency.
- Standard UI mode is unchanged.
- Selection rows remain invariant/borderless in Reimagined mode, so alchemy and lockpick lists keep their no-shift behavior.
- No Alchemy knowledge/quality/apparatus mechanics changed.
- Full-UV lock assets from z80o/p are preserved.

Test:
1. Settings -> Morrowind Requiem -> UI style -> Interface Reimagined.
2. Open Alchemy and Lockpicking.
3. Main window and section panels should have a much denser dark background while keeping thin borders.
4. Switch back to Standard to verify it is unchanged.
