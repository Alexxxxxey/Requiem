Morrowind Requiem v0.96z81db — EXPLICIT CLASSIFICATION STATE + STATIC WEAPON DATA

Purpose
-------
Make equipment audit state explicit so an intentional "no smithing" decision is
never confused with an item that simply has not been classified yet.

Classification metadata
-----------------------
Resolved equipment entries now expose:
  policyReviewed = true
      A human-reviewed Requiem equipment policy exists.

  materialState = 'known'
      Physical/combat material has been classified.

  materialState = 'pending'
      Smithing policy is already reviewed, but physical material still needs a
      later classification decision. Current example: vanilla Short/Long Bow.

  materialState = 'not_required'
      The record was deliberately excluded from both crafting and tempering, so
      material is intentionally not required for the current smithing policy.
      This is NOT an unclassified record.

  materialState = 'unknown'
      No reviewed material classification exists yet.

  smithingPolicy = 'craft_and_temper' | 'craft_only' | 'temper_only' |
                    'excluded' | 'unclassified'

Reviewed exclusions
-------------------
81 current manifest records with material='basic' + craftable=false +
upgradeable=false are explicitly marked:
  policyReviewed = true
  materialState = 'not_required'
  smithingPolicy = 'excluded'

This includes the already-decided Dark Brotherhood / Royal Guard / Her Hand /
Velothian / Morag Tong / Goblin / Slave / Riekling / Huntsman / Tribunal dart /
wood-staff / corkbulb-ammo and related no-smithing groups.

Static enchanted-weapon classification
--------------------------------------
The v81da capture log was consumed. 279 exact model+weapon-type MATCH rows are
now committed to equipment_static_classification.lua as explicit per-record
metadata. They are temper-only and never craftable.

The one-shot exporter is no longer registered in Requiem.omwscripts, so normal
v81db gameplay performs no model matching or classification inference.
