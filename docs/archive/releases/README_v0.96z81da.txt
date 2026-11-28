Morrowind Requiem v0.96z81da — STATIC WEAPON CLASSIFICATION EXPORT

Purpose
-------
v81cz proved exact model+weapon-type matching for ordinary enchanted base-game
weapons, but performed that inference during gameplay. v81da removes that
runtime inference completely.

New architecture
----------------
1. Gameplay reads only explicit metadata:
   equipment_catalog.lua
   -> equipment_static_classification.lua
   -> equipment_database.lua
   -> equipment_set_manifest.lua
2. equipment_static_classification.lua is a generated, reviewable repository
   file. An enchanted variant will explicitly show material, temper material,
   perk, source base record, model and weapon type.
3. The one-shot development exporter equipment_static_classifier_export_global.lua
   compares exact OpenMW WeaponRecord model + type and prints candidate rows only.
   It does NOT grant tempering support at runtime.
4. tools/generate_static_weapon_classification.py converts those MATCH rows into
   the static Lua database for the next build.

Current capture build
---------------------
The generated classification table is intentionally empty in v81da. Start the
game once and provide openmw.log. Look for:
  [Requiem:StaticWeaponClassify] BEGIN
  [Requiem:StaticWeaponClassify] MATCH|...
  [Requiem:StaticWeaponClassify] END|...

Until the generated table is populated in the next build, enchanted variants
that relied only on v81cz's runtime fallback are intentionally not temperable.
All manually classified ordinary equipment from v81cz remains unchanged.
