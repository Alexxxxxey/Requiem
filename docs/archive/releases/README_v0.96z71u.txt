Morrowind Requiem v0.96z71u

FIX for z71t visual update:
- The lockpicking runtime uses meshes/Requiem/security/lock_cylinder_safe.dae.
- z71t accidentally changed lock_rotor.dae only, so the circular keyhole was not used in-game.
- z71u copies the improved circular-keyhole rotor into lock_cylinder_safe.dae.
- Lua READY markers bumped to z71u and include CLASSIC CIRCULAR KEYHOLE ACTIVE for unambiguous log verification.
- No gameplay changes.
