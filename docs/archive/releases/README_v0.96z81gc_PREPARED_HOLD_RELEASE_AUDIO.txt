Morrowind Requiem v0.96z81gc — Prepared Hold + Release Audio

Base: v0.96z81gb PREPARATION CAST AUDIO

Changes:
- Prepared-spell looped school cast sound now continues through READY for as long as the cast button remains held.
- READY no longer stops preparation audio.
- Releasing a prepared spell stops the loop first, then plays a distinct school hit one-shot on the same release path.
- Early cancellation / spell change / reset stops the loop without playing the release sound.
- Quick Cast and Ready/Empowered use the same audio lifecycle.
- Release sound mapping: alteration hit / conjuration hit / destruction hit / illusion hit / mysticism hit / restoration hit.

Expected Conjuration behavior:
1. Press and hold: `conjuration cast` loops.
2. Reach READY: loop keeps playing while held.
3. Release: loop stops and `conjuration hit` plays once; summon releases immediately.
4. Cancel before READY: loop stops; no hit/release sound.
