# Transmute Muscles / Трансмутация мускулов

DECIDED / IMPLEMENTED; gameplay UNTESTED. 2026-09-27.

## Permanent architecture

Temporary spells that conceptually overlap with attribute-derived effects do not have to modify the underlying attribute. When predictable magnitude is required, add an independent source to the canonical final resolver. Requiem Strength-derived effects use nonlinear square-root scaling; this spell deliberately does not modify Strength or feed a fake attribute into that formula.

`requiem_alt_transmute_muscles`: Apprentice Alteration, `lifetime=timed`, `tags.pureBuff=true`. One public spell record. Existing rank/mastery/cost framework; no new perk. `balance.magicCasting.spells` explicitly selects `self-buff-direct`, `animationProfile=default` (OSSC quickbuff), Quick allowed and existing Empowered Alterations required for empowerment. Prepared Empowered retains shared native two-handed READY freeze/resume/release pipeline. No native second cast, no animation-specific spell branch.

TEST / NOT FINAL values in `balance.magic.alteration.spells.requiem_alt_transmute_muscles`: cost40 before existing discounts; duration60; normal maxHealth25/carryWeight30/handToHandDamage10; empowered40/50/15. TEST prepareTime0.30 in casting profile. Existing empowered Magicka multiplier1.5; empowerment changes magnitudes only. Cost40 and preparation0.30 were implementation defaults for unspecified test parameters, not final balance.

## Effect records and state

`timed_self_buff.lua` builds/selects pure bonus payloads. The one public record contains four mutually exclusive triples: normal indices0–2, empowered3–5, Stability normal6–8, Stability empowered9–11. Only one triple is ever applied by the direct executor. No empowered spell record, no hidden Strength value and no separately saved timer. All tables are built before writing LOAD record setters; no copying read-only engine records (regression from previous task remains fixed).

Each triple uses spell-owned Alteration-school aliases of the existing `pureBonuses.effects.maxHealth`, `carryWeight`, `handToHandDamage` effects. The shared pure resolver adds these aliases to the same bonus keys; generic Restoration sources retain their original school. Native ActiveSpells owns expiry, dispel and save/load. The ordinary attribute/resource/UI systems consume those effects, including other valid sources. Normal and empowered duration60s; shared Stability policy (`alteration_perks`) makes both90s, with unchanged potency. Mastery affects cost, not this spell's duration; Mage Armor-only mastery duration rule is not generalized.

Recast policy follows the existing strongest-effect policy: weaker normal on empowered is ignored (paid cast, one noise, no XP); equal refreshes, stronger replaces. Before replacement, remove only this spell's active instances and enqueue the selected triple in the same release. This is necessary because OpenMW may merge disjoint effect indices even when stackable=false. The shared resource update reads the resulting net source change; no custom health adjustments are made by the spell. Original engine behavior reference: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/activespells.cpp (`merge`, `addToSpells`).

## Canonical derived-stat integration

- Health: `pure_bonuses.get.maxHealth` → `attribute_effects.applyMaximumResourceBonus`. Existing modifier ownership adds the same delta to maximum/current HP and removes it on expiry.80/100→105/125→80/100; normal→empowered adds only15, equal refresh adds0. Preserve unrelated resource modifiers. Current HP is capped to maximum; removal alone floors a living actor at1, never resurrects dead actors. The spell writes no base Health, Endurance or Strength. Existing resource update cadence/save bookkeeping are unchanged.
- Carry: `pure_bonuses.get.carryWeight` → existing `applyCarryReplacement`: Strength-derived capacity + independent carry sources. Inventory mass/EAW/Mobility Load are not modified. Existing engine carry adapter may represent the capacity correction through its owned native Feather/Burden contribution; this is not a Mobility Load spell or alteration of their gameplay. Expiry restores ordinary overload threshold; no inventory changes.
- H2H: `combat.getHandToHandFlatBonus` adds `pure.get(actor).handToHandDamage` to the unchanged Strength-derived flat bonus. The source is +10/+15 before later combat multipliers/mitigation, not a guarantee that every hit loses exactly10/15more target HP.
- Weapon damage/short blade/spear/ranged, physical mass, Impact Resistance, armor weight, jump/fall/speed and all other pure bonuses receive no new source.

Character Sheet uses the existing maximum resource/carry/H2H integrations. Strength remains unchanged. MWE replaces the native twelve-effect list with real normal/empowered triples and actual60/90duration, plus the existing Stability note. RU/EN localized. No new Character Sheet section.

Noise: profile `releaseOwnsNoise=true` suppresses preparation input pulse; direct release emits one normal/empowered noise event. Successful application calls existing SkillProgression Spellcast_Success once; ignored weaker cast gives no XP. No periodic noise/XP. APPLY/REPLACE logs on cast, EXPIRE observer is diagnostic-only and stores no gameplay state.

## Bootstrap, compatibility and scope

Cumulative catalog starter automatically includes this entry: now57spells. Preserve Alteration100, +1000MaxMagicka/refill, existing8perkpoints and all previous spells/equipment test state. No old Conjuration/Fargoth/NPC fixtures. Restart OpenMW for LOAD registration; no save migration command. Buff state is native active spells and existing max-resource ownership save data.

No changes to Strength/Endurance formulas, shared health policy, general melee damage, mass/impact, Feather/Burden, Jump/Slowfall, Mage Armor, Mysticism, potions, ingredients, scrolls, enchantments or NPC spell lists.

## Validation

Automated actual Lua functions under mocked OpenMW boundaries (not gameplay tests):

-12pure payloads, one record,60/90both modes; immutable LOAD getter test includes new record;57spell bootstrap.
-Actual pure/resource/carry/H2H resolvers atSTR30/100 yield fixed normal25/30/10 and empowered40/50/15; unrelated pure weapon bonuses remain0. Existing square-root derived functions unchanged.
-Recast normal→normal, normal→empowered, empowered→normal ignored, empowered→empowered; selected source replaced without duplicate triples.
-Health full/injured cast, damage/healing during effect, expiry, safe living floor1 and dead0; equal recast no healing, normal→empowered net15.
-Carry overload threshold returns after expiry; actual H2H flat bonus delta10/15. Actual weapon Strength multiplier unchanged.
-Actual self-buff direct controller: one payment/noise/XP, ignored weaker noXP, explicit input noise suppression; existing prepared timeline matrix extended with Transmute including empowerment, READY hold/cancel, one release.
-Actual MWE block shows correct values and removes native alternatives; native load/animation/appearance still require gameplay test.
-Existing Stability, MageArmor, channels, mobility, Jump, charge mass regression suites pass.312Lua syntax, RU/EN key uniqueness, diff check pass.

Manual pending: real hit damage, temporary HP replacement timing, save/load/dispel during buff, all camera/input routes, actual overencumbrance recovery and UI. Record baselineSTR/HP/carry/H2H/EAW/mass, cast normal/empowered atSTR30/100, exercise damage/healing/expiry/recasts, then compare weapon and charge behavior with independent Feather/Burden active. Do not mark TESTED until confirmed in game.


## 2026-09-27 — Transmute native school correction

IMPLEMENTED / gameplay UNTESTED. The catalog already classified Transmute as Apprentice Alteration, but shared pure-effect records belonged to Restoration. Transmute now uses three spell-owned effect aliases cloned from the existing pure effects with native school=alteration. Shared generic Restoration records remain unchanged. pure_bonuses sums aliases into the same canonical Health/Carry/H2H keys. No new stat resolver or magnitude change. Stronger-recast detection recognizes both new aliases and legacy shared IDs for active saves.

Actual LOAD regression asserts Alteration school on every selected effect. Existing Transmute resource/carry/H2H/recast/MWE and Alteration tests pass;312Lua syntax/diff pass. Restart and recast to verify native UI school. Old active effects expire normally; no migration command.
