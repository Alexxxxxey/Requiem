# Alteration — Stability and Spell Armor

Status: DECIDED / IMPLEMENTED; gameplay UNTESTED (2026-09-27).

## Permanent spell classification

Every new Alteration catalog profile must specify `lifetime`: `timed`, `channelled`, `instant`, or `special`. This is explicit gameplay policy, not inference from arbitrary record timers. `alteration_perks.lua` applies Stability only to matching school + lifetime + owned perk. No name whitelist.

## Stability

Alteration 50, requires Adept Alteration. Dependency uses ownedPerkRequirement including graph metadata, so Adept → Stability is drawn in the tree. Config `perks.alteration.stability`: minimumBaseSkill=50, durationMultiplier=1.50, channelUpkeepMultiplier=0.75.

Timed spells: Mage Armor I/II/III, Feather and Burden. Mage Armor keeps existing matching-mastery skill scaling and empowerment; order is existing mastery duration (including its rounding), existing empowered duration (including its rounding), then Stability ×1.50. Final native duration is rounded to the nearest whole second because spell records store integer seconds. Preview and records share this policy. E.g. skill100 + matching mastery: Mage Armor I 120→180s, III 60→90s; empowered I 240→360s, III 120→180s. Without mastery I 60→90s, III10→15s. Feather/Burden retain their magnitude and empowered potency; both selectable native payloads have Stability variants at indices2/3 in the same spell record. Choice is captured from caster perk state at release, including projectile travel. Native duration/dispel/reflection and strongest-instance policy remain authoritative. Perk removal does not retrospectively shorten already applied timed spells.

Channels: Levitation, Water Walking, Water Breathing, Slowfall. Existing `magic_cost_rules.getChannelCost` returns `existing finalCostRaw × 0.75`; the existing finalCostRaw already includes Intelligence, rank mastery, armor and other generic cost modifiers. Apply this only at the upkeep API, never in the one-shot cost/reservation/refund path. Drain remains `rate × dt`, with existing combat/grace behavior. Ownership changes are read by subsequent cost queries. No fixed duration is added.

Jump charge lifetime is `special`; Knock I–III are `instant`: neither receives a modifier. Preparation, READY, cooldown, other-school summon duration, Quick/Empowered permissions and all casting animation routes unchanged. Empowered Alterations is unchanged.

MWE shows the actual adjusted duration/upkeep and a localized Stability-only applicable bonus line. Moderate debug logs: duration at cast, upkeep once per spell/rate/modifier combination (avoids repeated OOC/combat tooltip queries spamming every frame).

## Spell Armor

Alteration75 + Improved Mage Armor, connected through `requirements.graph` metadata. No Stability/Empowered prerequisite. Config `perks.alteration.spellArmor`: minimumBaseSkill=75, armoredElementalSpecialProtection=.05, unarmoredElementalSpecialProtection=.15.

`mage_armor_state.lua` is the shared authority for strongest active Mage Armor effect and equipped armor qualification. Both `combat.lua` Improved Mage Armor and Spell Armor use it. Existing nine armor-rating slots (including shield) and actual Armor record type determine qualification. No EAW, armor weight, AR, skill or rank scaling. Clothing does not qualify; armor with zero EAW still qualifies.

`pure_bonuses.effectSourceMagnitudes` contributes one live percentage source to `lessElementalDamage`, only for the local actor with Spell Armor and active Mage Armor. No persistent spell/modifier is created. Rank overlap produces one source; expiry/dispel/perk removal returns zero on next query. Equipment changes update without recasting. State-change diagnostics only.

Existing composition remains `1 - product(1 - each source)`. A20% independent source + Spell Armor15% gives32%, not35%. Fire/Frost/Shock receive this common layer; physical and non-elemental magic layers remain separate. Mage Armor III AR and50% physical layer are unchanged.

Character Sheet already reads the same snapshot via `attribute_effects` and displays `sources.elemental` in «Особая защита». No new section or ordinary resistance entry. The pre-existing engine adapter represents *all* special elemental protection as post-cap native correction; this task does not add separate Resist effects or replace ordinary resistances. Final damage remains `D × (1 - ordinaryResistance) × product(1 - specialSources)`. The existing derived-stat update cadence is0.10s; UI/resolver queries are live, engine correction follows that cadence, with no lingering owned Spell Armor effect.

## Validation and remaining manual checks

Automated, mocked engine: actual LOAD records/previews across all101skill steps and3ranks (1212variants), both stable mobility payloads; actual cost API fourchannels ×.75 with unchanged initial costs; exclusion of Jump/Knock/other school; actual pure resolver5/15/0, shields/clothes, allranks, equipment15→5→15, expiry and source multiplicativity; actual post-cap resolver with ordinary resistance0/50/90 and weakness−25. Actual perk registration verifies thresholds and graph dependency. Existing preparation/empowerment/channel/Jump/mobility/projectile/VFX suites pass;310Lua files parse; RU/EN key uniqueness; diff whitespace check.

No real elemental hits or Character Sheet visual tests performed. For100damage with ordinary50% resistance: Spell Armor5%→47.5damage,15%→42.5damage in resolver tests, for each element. Verify this in game, including Mage Armor III physical layer, expiry/dispel, swapping ranks and equipment. Verify Stability actual measured durations/drain and MWE RU/EN. Restart for new LOAD records.

Bootstrap remains56spells, Alteration100, +1000MaxMagicka/refill, existing8perkpoints and existing equipment fixture. It exposes points rather than a supported named-perk grant API; buy Novice→Improved Mage Armor→Spell Armor plus Adept Alteration → Stability for comparison tests. No Conjuration/NPC fixtures restored. No balance changes outside the new perk values. Existing active effects retain their previously applied duration; no save migration command required.


## 2026-09-27 — Transmute Muscles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Apprentice timed self-buff, one public record, Quick + Prepared Normal + existing native empowered route. Normal +25MaxHealth/+30Carry/+10H2H; empowered+40/+50/+15;60s both,90s with shared Stability. Explicit independent pure sources; no Strength, mass, EAW or Mobility Load modification. Existing safe max-resource lifecycle/carry/H2H/UI resolvers reused. Equal refresh/stronger replacement, weaker ignored. One release noise and cast XP, no periodic effects.

TEST config cost40 before shared modifiers, prepare0.30s, all magnitudes/duration centralized. Native ActiveSpells owns save/expiry; alternate payload indices in same record, no empowered record. Bootstrap57spells,100Alteration,+1000Magicka/refill/8points retained.

Automated lifecycle/low-highSTR/health/carry/H2H/controller/noise/MWE/LOAD and existing related regressions pass;312Lua syntax/RU-EN/diff checks pass. Real gameplay damage/UI/mass checks pending. Restart required; no migration. Architecture: TRANSMUTE_MUSCLES.md; recovery: CHAT_HANDOFF_TRANSMUTE_MUSCLES.md.

## Developer starter update — 2026-09-28

User requested all skills100 and more starting perk points. Current shared cumulative starter now sets all skill_model.activeIds(), including virtual Requiem skills, through existing debugSetSkillBase after chargen readiness. Developer config setAllSkills=100 and grantPerkPoints=100 supersede the earlier selected-skill/8point fixture. No gameplay progression rules change; no perks auto-purchased. Existing63spells, Magicka and inventory fixtures retained. IMPLEMENTED / gameplay UNTESTED.
