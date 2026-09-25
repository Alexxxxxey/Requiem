Morrowind Requiem v0.96z81fb
OpenMW 0.51 vanilla projectile Reflect fallback probe

Changes:
- Hidden short-lived channel guard changed from native Spell Absorption 100% to native Reflect 100%.
- This allows ordinary engine/vanilla magic projectiles (e.g. Flame Atronach spells) to actually bounce on OpenMW 0.51.
- SFP projectiles keep using the existing explicit Requiem WardPower collision/veto/reflect path.
- Added a global diagnostic probe for newly reflected active spells on actors. It logs:
  VANILLA REFLECT OBSERVED | target=... | spell=... | power=...
- This probe intentionally does not yet subtract WardPower for the vanilla fallback. First we need one real atronach test log to verify how OpenMW 0.51 exposes the reflected spell/caster metadata.

Unchanged:
- Shalidor's Mirror strength 200
- Mysticism school
- HUD
- VFX
- magicka drain
- SFP WardPower accounting
- break stagger/lockout/sound
