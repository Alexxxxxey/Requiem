Morrowind Requiem v0.96z81dc — PHYSICAL MATERIAL MODEL AUDIT

Purpose
- Physical material is now treated conceptually as independent from Smithing policy.
- A real weapon/armor item should eventually have a physical material even when
  craftable=false and upgradeable=false.
- Technical/VFX helper records remain eligible for materialState=not_required.

This DEBUG build DOES NOT change gameplay material assignments yet.
It adds a one-shot global audit at player load:
  [Requiem:MaterialModelAudit]

For every record whose material is still Basic/unresolved (including old
materialState=not_required exclusions), the audit prints:
- record id and visible name
- exact WeaponRecord/ArmorRecord model from the active OpenMW load order
- record type
- current material/materialState/smithingPolicy
- craftable / upgradeable
- technical=true/false
- an automatic suggestion when the exact model (+ native stat snapshot when
  available) uniquely matches already-classified equipment
- candidate base record IDs used for the suggestion

No runtime material guessing is used by gameplay. Suggestions are audit output
only and will be reviewed before being committed as static metadata.
