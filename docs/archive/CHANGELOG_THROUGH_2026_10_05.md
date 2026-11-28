# Archived development history through 2026-10-05

Historical snapshots, not a current task list. Newer decisions and entries take precedence.
Relative link targets were adjusted for the archive location; historical text and statuses are preserved.

## Former development changelog

# Development Changelog

## 2026-10-05 — Read-only interior PROPERTY DEBUG

Added a temporary OpenMW 0.51 global interior survey, an optional `lua rqproperty` refresh command, pure name/furniture/property inference rules, centralized developer config, RU/EN console acknowledgement and a focused LuaJIT model. The report keeps owner read errors distinct from truly unowned references and labels furniture identification and all PRIVATE/PUBLIC_BUSINESS/FACTION/MIXED/UNKNOWN results as heuristics. Registered both scripts in `Requiem.omwscripts`; no SHOP AI, crime/trespass action, stealth observer or third-party mod was changed. **63/63 LuaJIT tests pass, 426/426 Lua files parse, and all 167 active omwscripts paths resolve without duplicates.** OpenMW gameplay/console behavior **UNTESTED**; see `docs/DESIGN/PROPERTY_DEBUG.md`.

## 2026-10-05 — Avoid malformed first render of spell-shop description

The first shop render in `screenshot037.png` displayed the detail text without its generated line breaks, while reselecting the same spell rendered those breaks correctly in `screenshot038.png`. The window now opens with no selected spell; choosing a row triggers the existing live-layout update that displayed the description correctly in the screenshot. Updated focused UI model coverage; **62/62 LuaJIT scripts pass and 422/422 Lua files parse**. No changes to offers, prices, purchases, MWE or other dependencies. OpenMW verification of the workaround is **UNTESTED**.

## 2026-10-05 — Spell-shop description stays inside its window

Removed the nested MWE tooltip card that visibly overflowed the right side of the Requiem spell shop in `screenshot036.png`. The shop still calls MWE's public spell-tooltip builder, but extracts only the Requiem-owned information lines and renders them as wrapped text in its own bounded detail column with an independent scrollbar. Added a pure UTF-8 text/paging helper and coverage for long RU text, no nested tooltip, and detail scrolling. **62/62 LuaJIT scripts pass; 421/421 Lua files parse.** No stock, price, transaction, external dependency or starter-spell change. New OpenMW appearance **UNTESTED**.

## 2026-10-05 — Requiem spell sales and Arrille test stock

Replaced the built-in SpellBuying presentation through OpenMW's public UI override with a Requiem window that embeds MWE's public spell tooltip layout. Offers require both public implemented `requiem_` catalog membership and the individual merchant's actual spell list; vanilla spells and unstocked Requiem spells are absent. Reused Requiem buy-side trade pricing with TEST rank base floors, and added a global purchase transaction with merchant/price/ownership/gold checks. Added four explicit Novice spells to Arrille on activation, preserving the all-spells test starter and all third-party files. Known offers remain previewable but cannot be repurchased. RU/EN strings and a focused LuaJIT test added. **62/62 LuaJIT scripts pass; 420/420 Lua files parse.** Actual OpenMW UI, fixture and purchases remain **UNTESTED**.

## 2026-10-05 — Empowered Restoration spells and Healing Aura II rebalance

Enabled the existing Empowered Restoration perk for all ten current non-cure Restoration spells: seven healing spells, Protection from Poison I, Sunfire and Sunburst. Disease and Poison cures remain non-empowerable. The shared TEST / NOT FINAL profile doubles magnitude for ×1.5 Magicka cost or channel upkeep, without extending timed effects. Existing healing channel, Self/Touch release, Aura snapshot/family, poison-protection native source and Sun projectile/defense routes now carry the Empowered state; no parallel cast, duplicate hit, XP/noise tick or external-mod edit was added. Protection from Poison uses one private +30 pp empowered source in place of its +15 pp normal source. Healing Aura II Self/Touch base fell from 4 to **2 Health/s**, so Improved Healing at base Restoration 100 yields **2.5 normal / 5 Empowered Health/s**. RU/EN and MWE explain the mode and common multiplier. **61/61 LuaJIT model/regression scripts pass**; actual OpenMW gameplay, animation, audio/VFX, cost, resistance and UI are **UNTESTED**. No old-save migration was added.

## 2026-10-04 — Restoration perk prerequisites and Healing Aura II rate

Moved Improved Healing to Apprentice Restoration + base skill 25; made Improved Healing the sole prerequisite of Respite; changed Exorcism's perk prerequisite to Apprentice Restoration while retaining its base skill 75 threshold. Updated registration, visible graph metadata and requirement tests. Raised the shared Healing Aura II Self/Touch TEST base rate from 0.4 to 4 Health/s, yielding 5 Health/s with Improved Healing at base Restoration 100. Aura I, duration, cost, strength rank and underlying healing formulas are unchanged. Updated balance/model/UI tests and current design/handoff documentation; 61/61 LuaJIT model/regression scripts and 411/411 syntax parses pass. OpenMW gameplay and perk-tree appearance remain **UNTESTED**.

## 2026-10-04 — Focused Mind, Improved Healing, Respite, Exorcism

Extended the existing Restoration mastery constellation with four special perks and graph-linked skill/perk requirements. Focused Mind multiplies the resolved percentage Magicka regeneration by 1.50 without touching flat restoration, Max Magicka or costs. Improved Healing multiplies all seven catalog-tagged healing magnitudes/rates by `1 + 0.0025 × caster base Restoration`; Respite restores Stamina from that full magnitude independently of actual Health gain, including full-Health and Touch/Aura cases. Healing Aura snapshots caster power and Respite into its saved target-owned instance. Exorcism scales tagged Sunfire/Sunburst damage before the existing single victim-local defense resolution against Undead/Daedra. Shared MWE previews and RU/EN perk descriptions updated. **61/61 LuaJIT model/regression scripts pass; 411/411 Lua files parse.** OpenMW gameplay/perk UI **UNTESTED**. No new Empowered Restoration capability, old-save migration or third-party edit.

## 2026-10-04 — Cure Poison gameplay test setup

Added a temporary, developer-gated native Poison Self test spell to the cumulative fresh-start grant and a poisoned living target in front of the player for the Touch test. The initial bull netch was too high for Touch; the fixture now spawns a grounded copy of Arrille 100 units away. Its local test script sets 300 Health, suppresses combat aggression and applies native Poison. The existing starter stores the target reference across current-version save/load and requires no console command. TEST magnitude/duration, target Health and spawn distance live in `restorationPoisonCure.testFixture`; disable it after the focused test. RU/EN test-spell names added. **Gameplay UNTESTED**; the earlier 60/60 model-test result applies to the Cure Poison implementation, not this live fixture. No potion, scroll, vanilla record or external dependency changed.

## 2026-10-04 — Native Cure Poison for Self and Touch

Added Apprentice Self `requiem_rest_cure_poison` (TEST base 25 Magicka, 0.30s preparation) and Adept Touch `requiem_rest_cure_poison_touch` (TEST base 75 Magicka, 0.45s preparation) to the canonical Restoration catalog and 111-spell cumulative starter. Both apply only the native zero-duration `curepoison` effect through the existing beneficial Self/Touch release routes and ranked cost; the Touch version reuses the 192-unit actor ray and refundable target reservation. Canonical living-only eligibility rejects vampires/other undead, daedra, constructs and dead targets. Quick/Prepared Normal are enabled, Empowered disabled; successful casts use one XP/noise outcome. Cure Poison adds no healing or resistance, and neither changes Protection from Poison I nor Common/Blight/Corprus cures. Reused native Cure Poison VFX, added RU/EN/MWE mechanics and expanded Cure/player/casting/catalog regressions. **60/60 LuaJIT tests pass**; actual OpenMW poison removal, audio/VFX and tooltip remain **UNTESTED**. External dependencies, OpenMW files, vanilla spells, potions, ingredients and scrolls are unchanged.

## 2026-10-04 — Two Healing Aura Touch releases and shared recipient-owned family

Added Apprentice Healing Aura I on Touch (`requiem_rest_healing_aura_1_touch`, TEST 0.2 Health/s for 1200s, base 50 Magicka, 0.30s preparation) and Expert Healing Aura II on Touch (`requiem_rest_healing_aura_2_touch`, TEST 0.4 Health/s for 1200s, base 125 Magicka, 0.60s preparation). Both use the common 192-unit Touch release and ranked one-shot cost, allow Quick/Prepared Normal, disable Empowered and grant one successful-cast XP/noise outcome. Extracted the existing Self Aura timer into one target-owned resolver used by player and NPC/creature local scripts, so Self/Touch and multiple casters share a nonstacking strength-1/2 family with equal refresh, stronger replacement and weaker rejection/refund. Existing living-only classification, fractional frame-independent clamped healing, native timed source, Restoration impact/loop VFX, RU/EN and MWE are reused. Cumulative starter coverage rises to 109 public spells. Added model tests for family/cross-form/multiple-caster behavior, living and nonliving targets, range, save/load, FPS, pause, refund and XP; **60/60 LuaJIT regressions pass**. OpenMW gameplay/visuals/audio/UI/cross-cell persistence remain **UNTESTED**. No external mod, OpenMW, vanilla spell, potion, scroll or old-save migration changed.

## 2026-10-04 — Health-number grouping increased to 1.0s

Raised the shared temporary red damage/green healing number aggregation window from TEST 0.60s to TEST 1.0s. The setting applies to player, NPC and creature Health changes. Updated timing tests and UI/handoff documentation; rendering style and damage/healing mechanics are unchanged. OpenMW appearance remains UNTESTED.

## 2026-10-04 — Health-number grouping increased to 0.60s

Raised the shared floating damage/healing number aggregation window from TEST 0.18s to TEST 0.60s in developer config. NPC, creature and player numbers of either sign now group over the same longer interval; actual Health sampling, color, position and gameplay formulas are unchanged. Updated timing regressions and UI/handoff documentation. OpenMW appearance remains UNTESTED.

## 2026-10-04 — Actual healing and player damage numbers

Extended the existing temporary Health-number HUD to show green `+` numbers for actual Health gains on NPCs, creatures and the player, and red `-` numbers for actual Health loss on the player as well as other actors. A shared sampler aggregates fractional positive and negative changes independently, ignores maximum-Health changes, and observes final current Health rather than requested hit/heal magnitudes. Player numbers reuse the same renderer; first-person self numbers have visible configured anchors, and third-person self numbers follow the actor. The NPC/creature global relay, nearby filter, HUD cap/cleanup and bounded diagnostic logging remain. Added focused sampler/HUD tests and documented TEST / NOT FINAL visual settings in `balance_config.damageNumbers`. OpenMW visual behavior is UNTESTED. No gameplay damage/healing formula, external dependency or native UI file changed.

## 2026-10-04 — Adept Restoration Heal Self II and Healing Aura II

Added two Requiem-owned Adept Self release spells through the existing ranked cost, `self-buff-direct` and healing callback. Heal Self II instantly restores TEST 40 Health up to modified maximum for TEST base 40 Magicka. Healing Aura II restores TEST 0.4 Health/s for 1200s at TEST base cost 100; its configured strength 2 joins Aura I strength 1 in one nonstacking family with stronger replacement, weaker prepayment rejection and same-rank refresh. Both are living-only, prepare for 0.45s, support Quick/Prepared Normal and disable Empowered. Shared noise/XP fire once per accepted release, never per Aura tick. Existing Restore Health VFX, RU/EN, MWE and cumulative 107-spell starter are reused/updated. Added focused record, category, Health cap, 30/60/144 FPS, pause/save/load, family and Poison coexistence tests; all **59/59 LuaJIT regressions pass**. OpenMW gameplay/audio/visuals/UI/save-load are **UNTESTED**. No external mod, OpenMW, vanilla spell, potion, scroll or old-save migration changed.

## 2026-10-04 — Apprentice Restoration Healing Touch and Protection from Poison

Added two Requiem-owned public Apprentice spells through existing casting routes. Healing Touch I holds one other living Touch target, applies 5 Health/s at 192 world units through a victim-local receiver, costs TEST 2 base Magicka/s before the shared channel modifiers, and stops when target/channel validity ends. Protection from Poison I applies one native +15 pp Poison Resistance source for 3600s at TEST base cost 200; same-rank recasts refresh, future stronger/weaker same-family sources follow the common rank policy, and Healing Aura remains independent. Both prepare for 0.30s, support Quick/Prepared Normal, reject nonliving actors, disable Empowered and use one noise/XP outcome rather than per-frame progression. Added RU/EN/MWE, target particles using existing native Restore Health VFX, 105-spell cumulative starter coverage, and focused channel/actor/record/family tests. All 58 LuaJIT regressions pass; actual OpenMW gameplay, resistance totals, save/load, sound, animation and UI are UNTESTED. No third-party mod, OpenMW file, vanilla spell, potion, scroll or old-save migration was changed.

## 2026-10-04 — Sunburst area flash matches Fireball's VFX scale

Raised only Sunburst's vanilla Restoration area collision visual to Fireball's current 2.5 impact scale × 3.0 shared area multiplier = 7.5 effective VFX scale. The values reference Fireball/shared config so the two paths stay aligned. The visual size does not change Sunburst's 15ft damage radius, damage, cost, projectile or target hit statics. Focused transport and visual-model regressions pass; apparent in-game radius is UNTESTED. No external mod or asset was edited.

## 2026-10-04 — Restoration Sunfire and Sunburst

Added two Requiem-owned offensive Restoration spells with inert school/cost selectors, ranked Quick/Prepared release and no Empowered: Apprentice Sunfire (TEST 50 Sun Health, base 30 Magicka) and Adept Sunburst (TEST 100 Sun Health per eligible visible target in 15ft, base 70). Extended the existing owned bolt, AoE, victim-local Ward/Mirror/Spell Absorption, Magic Resistance and attributed Combat hit route with a non-elemental Sun payload and a canonical undead/daedra category gate before defenses. Reused vanilla Restoration bolt/hit/area statics read-only; added RU/EN/MWE presentation and cumulative 103-spell starter coverage. Updated focused transport/visual/Ward/resolver tests and catalog-count checks. LuaJIT model/regression scripts pass; OpenMW gameplay, visuals, sounds, costs and kill attribution are UNTESTED. No third-party mod, vanilla spell, potion, ingredient or scroll was changed, and no old-save migration was added.

## 2026-10-04 — Aimed casting pose for Restoration Touch cures

Changed only the visual profiles of Cure Common Disease on Touch and Cure Blight Disease on Touch from `default`/quickbuff to the established `boundWeapon`/OSSC `eqcastr` on-target animation used by Knock. Both Quick and Prepared Normal resolve to the aimed pose. The Self cures remain quickbuff; Touch effect, 192-unit range, preparation, cost, XP/noise and permissions are unchanged. Focused route/casting checks pass; first-/third-person animation remains OpenMW UNTESTED. No external dependency files changed.

## 2026-10-04 — Four native Common/Blight disease-cure spells

Added Apprentice Cure Common Disease (Self/Touch) and Adept Cure Blight Disease (Self/Touch) as Requiem-owned public spell records using OpenMW's native `curecommondisease`/`cureblightdisease` effects. TEST base costs are 15/15 and 100/100 Magicka, preparation 0.30s and shared Touch reach 192 world units. Existing ranked Restoration cost and Quick/Prepared release, targeted-direct Touch ray, living-only classifier, XP/noise and MWE presentation are reused; Empowered is disabled. A generic targeted-profile option defers Magicka reservation commit until Touch validation succeeds and refunds rejected casts, with timeout/load cleanup. Native Cure impact presentation, RU/EN and cumulative 101-spell starter were added. All 54 LuaJIT model/regression scripts pass; old catalog-count assertions and stale Levitation fixture bindings were updated. Common/Blight remain separate and Corprus is excluded by native effect choice. Vanilla spells, quest scripts, external dependencies, potions and scrolls were not changed. IMPLEMENTED; real OpenMW gameplay/quest/VFX behavior UNTESTED.

## 2026-10-04 — Magic Window Extender Cloak school filtering

Fixed the remaining Fire/Frost/Lightning Cloak listing under Restoration in MWE. Its school filter tests every native effect, so the Cloaks' intentional native Resist source continued to match Restoration after their effective OpenMW school was corrected. A Requiem-side call to MWE's supported Spells.registerSpell API now presents only each Cloak's Destruction selector to that UI filter, and the duplicate stock school tooltip line is removed for these spells. No gameplay spell effects, cost, defense, damage or third-party files changed. Focused model tests pass; live MWE appearance is UNTESTED.

## 2026-10-04 — Cloak school, Aura duration and healing visuals

Raised the inert Destruction selector's school-selection weight for all three elemental Cloaks so their native defensive Resist effect does not classify the public spell as Restoration. The non-autocalculated 60-Magicka spell price and defensive magnitude are unchanged. Rebalanced Healing Aura I from 1 Health/s for 120s to TEST 0.2 Health/s for 1200s (20 min), retaining its 40-Magicka upfront cost. Heal Self I and Aura now share a single looping actor-centred native Restore Health particle effect while active, with stop/load/source-loss cleanup. Updated RU/EN Aura mechanics, MWE duration and model tests. IMPLEMENTED; live OpenMW school, healing and VFX behavior UNTESTED. No third-party dependency was edited.

## 2026-10-04 — First Restoration healing slice and base perks

Added Novice Heal Self I (10 Health/s channel, 5 base Magicka/s) and Healing Aura I (1 Health/s, 120s, 40 base Magicka one-shot), each with 0.30s preparation and explicit no-Empowered profiles. Reused the canonical channel and self-buff release owners, common cost/XP/noise and MWE, with one shared Detection-category healing helper. Living actors alone can receive ordinary healing; vampire casts fail before payment, and active healing stops after a category change. Aura refreshes without stacking and saves its current-version timer. Added five Restoration mastery perks and an Apprentice-linked Empowered perk with visible graph prerequisites, plus RU/EN localization and cumulative starter coverage. Focused LuaJIT models and presentation regressions pass; OpenMW gameplay/visuals and perk UI are UNTESTED. All new balance is TEST / NOT FINAL; no third-party files changed.

## 2026-10-04 — Light duration and recast toggle

Doubled Apprentice Alteration Light's TEST base duration from 120s to 240s; effective Normal/Empowered and Stability combinations are now 240/480/360/720s. A completed repeat cast while a Requiem Light variant is active removes it instead of replacing it. The standard cast cost and one noise event remain; toggle-off adds no active spell and grants no XP. Vanilla/other Light effects remain untouched. The common self-buff controller uses a profile option for this behavior, so other self-buffs continue refreshing/replacing normally. Updated RU/EN descriptions, MWE duration assertions, focused on/off/on tests and design/handoff docs. IMPLEMENTED; OpenMW behavior UNTESTED.

## 2026-10-04 — Apprentice Alteration Light

Added a public Apprentice Alteration Light spell to the catalog and cumulative test starter. The existing prepared self-buff release applies an exclusive private native Light effect after preparation, with no second native/OSSC cast. Normal, Empowered and Stability durations use four private records; vanilla Light sources and external mods remain unchanged. TEST / NOT FINAL values: 25 base Magicka, magnitude 30, 120s normal duration, 0.30s preparation, Empowered ×2 duration for common ×1.5 cost, Stability ×1.5 duration. Updated RU/EN and Magic Window Extender mechanics; added focused registration/release and catalog/UI regressions. IMPLEMENTED; OpenMW lighting, sound, animation, expiry and dispel UNTESTED.

## 2026-10-04 — Elemental Destruction branches no longer require Adept/Master rank perks

Removed Adept Destruction from Cremation, Deep Freeze and Electrostatic Discharge requirements, and Master Destruction from Fire/Frost/Lightning Mastery. They retain Destruction skill thresholds 50/100 and the preceding elemental perk as their sole perk prerequisite. First-tier perks still require Apprentice Destruction. Each remaining prerequisite keeps its visual graph edge; the focused model test asserts the exact three-entry requirement lists and actual parent gating. IMPLEMENTED; OpenMW perk UI UNTESTED. No spell balance, external dependency or save migration changed.

## 2026-10-04 — First elemental Destruction perk prerequisites

Fixed Lua's `condition and nil or fallback` evaluation in the three elemental branches: Pyromancy, Cryomancy and Electromancy now require only Destruction 25 and Apprentice Destruction, with no accidental Master Destruction requirement. Their Apprentice graph edges were already correct. The focused perk-tree model test now asserts each first-tier perk has exactly those requirements plus its perk point. IMPLEMENTED; OpenMW perk UI UNTESTED.

## 2026-10-04 — Destruction elemental perk branches and control gates

Implemented nine Fire/Frost/Shock perks on the existing Destruction tree with graph requirements (the original multi-parent gates were later simplified above), caster-side +0.25%/base-skill elemental power (+5% additive Mastery), matching Mastery ×0.90 common spell cost and +25 pp ordinary resistance. Canonical Fire Burning now requires its rank-appropriate perk. Added victim-local raw pre-cap Resistance snapshots and successful-hit-gated Freeze (2s/5s) and Shock reaction (0.45s/5s), with safe stop/load/death cleanup. Existing Ward/absorption/reflect, Burning, Jolt, native impact suppression, projectile and channel routes remain shared. Updated RU/EN and MWE status, plus focused LuaJIT model tests. All balance values are TEST / NOT FINAL; OpenMW gameplay and UI appearance UNTESTED. No third-party mod changed.


## 2026-10-04 — Fire casting audio parity with Fireball

DECIDED / IMPLEMENTED; OpenMW sound UNTESTED. Incinerate, Firenova and Fire Storm now explicitly select Fireball's effective `destruction cast` preparation and `destruction hit` release SOUND IDs in the shared Quick/Prepared casting audio maps. Fire Storm keeps its one-shot preparation playback for the 2s ritual. Fireball, other spells, impact audio, mechanics, animation, numerical balance and external dependencies are unchanged. Audio-profile and actual controller mock tests pass; live listening remains required. This replaces the previous Fire-specific cue pair for these three spells.

## 2026-10-04 — Frost Storm movement and Fire Storm friendly fire/audio

DECIDED / IMPLEMENTED; OpenMW gameplay/audio UNTESTED. Frost Storm's 2s Master Ritual no longer disables walking or jumping before activation; it already allowed movement while channeling. Fire Storm now shares Firenova's all-visible-actors target rule (caster excluded, walls respected), applying the same 150 Fire Health and canonical Burning to allies/neutral actors. The user's follow-up keeps Fire Storm a release spell: after preparation it waits at READY for button-up, then the animation release marker triggers one explosion; Frost/Lightning channels still activate automatically while held. Fire Storm's two sound IDs already matched Firenova; its long ritual now plays the shared short preparation cue once rather than looping it repeatedly, and still uses the same Fire release cue. Updated RU/EN and MWE text, focused casting/transport/audio configuration tests and docs. No cost, range, animation asset, external dependency or asset changes.


## 2026-10-04 — Shock cues for Chain Lightning; Firenova area visual ×1.5

Chain Lightning now uses `shock cast` during preparation and one `shock bolt` on release through the existing shared cast-audio maps. Firenova's Fire area VFX scale increases from 6.0 to 9.0 without changing the damage radius. Firenova was already mapped to the exact same Fire cast/release aliases as Incinerate; the current OpenMW log confirms both sound calls succeed, so no second audio source was added. Added profile assertions for both sound choices and updated the visual model assertions. OpenMW sound perception and visual size after this edit remain UNTESTED; no third-party file or asset changed.

## 2026-10-04 — Larger Firenova and elemental collision bursts

The Requiem-side Firenova Fire area VFX scale increases from 3.0 to 6.0 (×2). The vanilla elemental area/collision VFX for Fireball, Icesphere, Chain Lightning, Incinerate, Icy Lance and Lightning Strike gain a shared TEST ×3 presentation multiplier in developer-facing `destructionProjectiles.areaCollisionVisualScaleMultiplier`; their existing per-spell impact bases remain 2.5/1/1/1.5/1.5/1.5. The victim-local `hitStatic` VFX and flying projectile scale stay unchanged. No damage, radius, cost, timing or defense behavior changes. Focused mock assertions updated but could not run without `luajit`; OpenMW appearance remains UNTESTED.

## 2026-10-04 — Elemental area collision visuals and Firenova target policy

Lightning Ray's sampled visual switched from the offset vanilla Shock hit mesh to the existing centred Requiem bolt mesh with Shock particles. Firenova now affects allied and neutral actors as well as enemies within its existing radius and visibility rules, while excluding the caster; its burst uses the vanilla Fire area VFX. Fireball, Icesphere, Chain Lightning, Incinerate, Icy Lance and Lightning Strike now show the installed elemental area/collision VFX on physical contact in addition to the accepted-hit actor VFX. No damage magnitude, range, cost, defense, or cast timing changed. RU/EN Firenova descriptions and focused visual/transport model tests were updated. Original Morrowind.esm VFX references were verified read-only. `luajit` is absent locally, so updated mock tests could not run; OpenMW gameplay and appearance remain UNTESTED.

## 2026-10-04 — Firenova and three Expert long-range Destruction channels

Added Firenova as one hostile-only, visibility-checked 28ft Fire release AoE and Fireshock, Iceshock and Lightning Ray as 100ft maintained hitscan channels through the existing casting, upkeep, owned elemental defender and Ward/Mirror pipeline. All four have 0.60s Quick/Normal/Empowered preparation; accepted earlier Expert bolts stay at 0.90s. Channel ticks are 0.10s with 20/40 base Magicka/s normal/Empowered before common discounts. Fire and Frost strike the first actor; Shock pierces distinct actors until geometry. Added Fire burst, sampled Shock beam cleanup, RU/EN/MWE and four automatic catalog starter grants (91 unique). LuaJIT tests cover profiles, FPS-independent upkeep/ticks, transport, hostility/geometry, resolver, Ward/Mirror, visual cleanup and existing Destruction/casting regressions. OpenMW gameplay and appearance remain UNTESTED. No walls, new perks/assets or third-party edits.

## 2026-10-04 — Three Expert elemental bolts and longer cast preparation

Added Incinerate, Icy Lance and Lightning Strike as data-driven upgrades of the existing Firebolt, Icy Shard and Lightning Bolt transport/defense path. Their TEST payloads are 65 Fire, 35 Frost + 35 physical + 35 Fatigue, and 65 Shock + 32.5 Magicka; base costs are 90/100/90. Expert profiles use 0.90s preparation (Apprentice 0.45s) for Quick/Prepared/Empowered. Projectile and impact VFX use 1.5× the parent visual scale, while the shared 12-unit collision radius and parent speeds remain unchanged. Reused the canonical ×2 Empowered damage and ×1.5 final cost, added RU/EN/MWE and three catalog startup grants (87 total). Expanded LuaJIT projectile/defense/visual/casting/presentation tests; live OpenMW gameplay is UNTESTED. No third-party files or external assets changed.

## 2026-10-04 — Fixed missing Lightning Cloak VFX

Changed Lightning Cloak's visual effect lookup from invalid `shockshield` to OpenMW's `lightningshield`. The prior ID produced `VFX_UNAVAILABLE | static=nil` on every update in the live log. Updated the Cloak model test to assert the Lightning Shield static is spawned. Focused LuaJIT regressions pass; the corrected effect still needs an in-game visual check.

## 2026-10-04 — Elemental casting sounds for Adept Cloaks

Fire, Frost and Lightning Cloak now select their own preparation and release sounds through the existing per-spell audio maps, without adding an aura loop or tick audio. Frost uses native `frost_cast`/`frost_hit`; Lightning uses native `shock cast`/`shock hit`. The installed game has `fireC.wav` and `fireH.wav` but no vanilla SOUND records for them, so Requiem registers two sound aliases pointing to those files. No audio asset or third-party file changed. Existing casting/cost/damage behavior is unchanged; live sound suitability is UNTESTED.

## 2026-10-04 — Three Adept elemental Cloaks

Added Fire, Frost and Lightning Cloak to the Destruction catalog as 60-second timed Self buffs. Extended the existing direct self-buff release profile with a generic exclusive-ID family and applied-provider callback, so normal/empowered recasts replace the previous source without a second cast. One player aura scans only canonical hostile observers every 0.25s and sends Fire, Frost/Fatigue or Shock/Magicka ticks into the existing owned elemental Ward/Mirror/absorption/no-stagger receiver. The vanilla elemental Shield effects are read only for actor-attached VFX; gameplay grants just one ordinary +10 elemental Resistance source. Added current-version timed state save/load, cleanup on expiry/death/source loss, RU/EN text, MWE mechanics and startup grants (84 unique spells). TEST values are in `balance_config.destructionCloaks`; no external assets or dependencies changed. Focused LuaJIT model and shared Destruction/casting/UI regressions pass; OpenMW gameplay remains UNTESTED.

## 2026-10-04 — Frost cue, Chain transition VFX removal and larger Fireball

Icesphere now overrides the common Destruction preparation/release sounds with native `frost_cast`/`frost_bolt` through the existing casting audio maps. Removed Chain Lightning's between-target Shock VFX event and global renderer without changing its initial bolt, hit visuals or chained gameplay hits. Increased only Fireball's flying projectile visual scale from 1.25 to 3.0 (TEST); its collision and explosion radius remain unchanged. Updated focused model/visual checks and Adept handoff. OpenMW presentation remains UNTESTED; third-party files were not edited.

## 2026-10-04 — Adept Destruction group spells

Added Fireball (impact AoE and canonical Burning), Icesphere (piercing moving Frost Health/Fatigue zone) and Chain Lightning (deterministic nearest-target jumps, including geometry start) as Adept Destruction spells. All hits reuse the existing Requiem-owned elemental defender/Combat path; Quick/Prepared/Empowered, cost, noise, XP, Ward/Mirror, spell catalog, starter grant and MWE stay on their shared owners. TEST values are centralized in `balance_config.destructionAdept`; RU/EN descriptions and mechanics added. LuaJIT model regressions cover transport, fixed-rate ticks, one hit per target/tick, occlusion, protection, Burning, VFX selection and 81-spell startup layout. Gameplay and visual results remain UNTESTED. No third-party mod or external asset was changed.

## 2026-10-04 — Included Lightning Jolt in Shock casting cues

The user identified the omitted second Shock projectile. `requiem_lightning_jolt` now uses the same native `shock cast` preparation and `shock bolt` release sound as Lightning Bolt through the existing per-spell audio overrides. No impact/flight loop, balance, visuals, projectile behavior or external mod changed. The sound ID was already verified in Morrowind.esm; in-game audio is UNTESTED.

## 2026-10-04 — Element-specific casting sounds for Icy Shard and Lightning Bolt

The user confirmed the earlier aim correction in game and asked about more suitable sounds for the Frost and Shock Apprentice bolts. Local Morrowind.esm provides `frost_cast`, `frost_bolt`, `shock cast` and `shock bolt`; the previous shared release cue was `destruction hit`. Added a per-spell override in the existing preparation/release audio config and controller, with school fallback for all other spells. Icy Shard and Lightning Bolt now use native element-specific preparation and one-shot bolt-release cues in Quick, Prepared Normal and Empowered routes. No impact/flight loop, VFX, balance, projectile behavior or third-party file changed. Morrowind.esm IDs and focused casting tests verified; audio perception in game is UNTESTED.

## 2026-10-04 — Corrected Prepared Normal first-person bolt aim

The user's follow-up distinguishes the remaining miss from Quick and Empowered casts, which fly correctly. In the OpenMW log, Quick Icy Shard launch projects near screen centre, while Prepared Normal launch and early flight project tens of pixels away (one sample much farther). The straight-flight and Frost-core corrections therefore could not fix the launch direction. OpenMW 0.51 builds `viewportToWorldVector` with the inverse view matrix and subtracts `camera.getPosition()`; those can temporarily disagree during prepared animation. The owned Apprentice bolt first-person aim now derives both eye and forward axis from `camera.getViewTransform():inverse()`, keeping launch on the view matrix centre used for rendering. A focused mock reproduces mismatched camera origins; aim, casting animation, VFX and catalog suites pass. Third-person delivery, accepted speeds, damage and external mods are unchanged. New gameplay alignment is UNTESTED.

## 2026-10-04 — Icy Shard visual centre and bounded flight diagnostics

The user confirmed the new speeds feel right but reported that the projectile still travels away from the reticle. The latest OpenMW log contains repeated `requiem_icy_shard` releases; the previous centred particle asset had changed Fire/Shock only, leaving Icy Shard on its original offset Frost mesh. A Requiem-owned, hash-checked copy of vanilla `magic_target_frost.nif` now moves its root so the `GeoSphere01` crystal core is at the VFX spawn origin. Icy Shard selects this model without changing its texture, hit ray, damage or accepted 3200 speed. Bounded `AIM` and first three `FLIGHT` lines project the Requiem-owned hit ray to viewport coordinates for the next game run; this distinguishes camera/physical-ray drift from remaining model presentation offset. `niftest` and focused aim, VFX, catalog and hit regressions pass. In-game alignment after this correction is UNTESTED; the user confirmed speed only. No external files were modified.

## 2026-10-04 — Centred Apprentice bolt particles and faster flight

Screenshots 024–027 show the visible Shock-like bolt pulling away from the first-person reticle after a centred launch. The hit ray already keeps a fixed direction, but the vanilla Destruction bolt NIF has offset emitter nodes and sideways initial/emitted particle velocities; Requiem was re-spawning that world VFX each frame. Firebolt and both Shock bolts now select a Requiem-owned copy with centred nodes and zero particle velocities, retaining the original particle texture override and scale. Icy Shard keeps its existing Frost mesh. TEST speeds rise to Firebolt/Icy Shard 3200 and Lightning Bolt/Jolt 6400 world units/s. The copy is generated from a hash-checked vanilla asset; `niftest`, visual selection, catalog, aim and hit regressions pass. On-screen centring/continuity and speed feel are UNTESTED. Novice streams, hit resolution and third-party mods are unchanged.

## 2026-10-04 — First-person Apprentice bolt reticle alignment and speed

Screenshots 019–023 show Firebolt flying consistently below the first-person crosshair after the native-style torso launch. These four owned bolts now start 35 units ahead on the camera's central ray and travel along that same ray in first person, so there is no finite convergence distance or spell range cap. A short eye-to-origin ray prevents spawning through a nearby wall. Third-person bolts keep actor-centred native-style launch; ordinary release projectiles and Novice streams are unchanged. TEST speeds rise from 1250→1600 Firebolt, 800→1100 Icy Shard, and 1000→3200 Lightning Bolt/Jolt. Model tests cover pitched camera aim, blocked muzzle, first/third-person release and owned collision/long flight; OpenMW visual alignment and speed feel are UNTESTED. No external dependency changed.

## 2026-10-03 — Native-style centred Apprentice bolts and visible flight

The user superseded the previous hand launch/75ft range experiment. All four owned Apprentice Destruction bolts now start at the same actor torso centre and direction as Requiem's native-style release projectiles. Removed their 75ft gameplay travel cap; first actor/geometry still stops them, and the same 72000-unit distant cleanup as OpenMW prevents abandoned offscreen bolts. Local Morrowind.esm records show Fire Damage uses `VFX_DestructBolt` and `vfx_firealpha00A.tga`, already selected by Requiem, but Requiem rendered the model at 0.45 scale instead of native 1.0. OpenMW 0.51 calculates target spell speed as `fTargetSpellMaxSpeed` (1000 in Morrowind.esm) times the magic effect's speed (Fire 1.25, Frost 0.8, Shock 1.0). The bolts now use 1250/800/1000/1000 units/s and native-size visual scale 1.0. Their VFX position updates every frame instead of every 0.05s, and Shock bolts no longer need an artificial 0.12s visual delay after a fast hit. The shared owned hit resolver and novice streams are unchanged. LuaJIT centered-launch, no-75ft-cap, per-frame visual and regression checks pass. OpenMW visual cohesion remains UNTESTED. External dependencies were not modified.

## 2026-10-03 — Shared muzzle and reticle convergence for elemental bolts

The user's screenshot018 showed a Firebolt visibly right and below the first-person reticle. Streams and Apprentice bolts now call one Requiem-owned muzzle/aim calculation, including the same eye-to-hand and shoulder-to-hand obstruction checks. A bolt still checks the reticle for a real hit over its full 75ft range; when the ray hits nothing, its flight converges at the stream's 25ft aim distance instead of 75ft. Third-person actor-facing aim and projectile collision/damage are unchanged. Added focused first/third-person geometry and obstruction tests; OpenMW visual alignment after this correction is UNTESTED. No external dependency changed.

## 2026-10-03 — Apprentice Destruction projectiles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Added Firebolt, Icy Shard, Lightning Bolt and Lightning Jolt through one owned non-piercing bolt extension of the existing elemental stream transport/resolver. The current release controller supplies Quick/Prepared/Empowered, cost/noise/XP and the established animation route; no SFP gameplay damage or external-mod change. Firebolt shares the refreshable Burning state. Icy Shard uses canonical physical mitigation only after one magic-defense outcome. Lightning Bolt shares one Shock multiplier across Health/Magicka. Jolt snapshots Shock, refreshes per caster, saves/loads and ticks without additional defense rolls. Added four catalog/record/startup entries, RU/EN and MWE lines, TEST config and focused LuaJIT hit/Ward regressions. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_APPRENTICE.md`.

## 2026-10-03 — Corrected Lightning Sparks bolt model

The user's three screenshots showed the `VFX_LightningHit` asset floating above the aimed path. Its record was loading correctly but is a hit visual, unsuitable as a traveling bolt. Changed only Shock's visual profile to reuse Fire's working vanilla `VFX_DestructBolt` mesh with Shock particle texture; kept the dedicated lightning hit visual and all damage/cost/timing behavior. Updated the visual regression to model vanilla Shock's absent Bolt Static and the weapon-record fallback. The new alignment is gameplay UNTESTED; external mods were not edited.

## 2026-10-03 — Visible Shock projectile and restored target resource readout

The latest OpenMW log found the exact missing-bolt cause: Shock Damage has no native Bolt Static, so the shared visual owner had no model, although Lightning Sparks successfully dealt Health and Magicka damage. The Shock profile now explicitly uses vanilla `VFX_LightningHit`/`Lightningbolts.NIF`, with its own textures and a short visual flight independent of the unchanged fast damage ray. Reintroduced a temporary Requiem target panel for owned streams, expanded from the earlier Health-only experiment to live Health/Magicka/Fatigue bars and values. Player damage and Fire Burning refresh it; Ward/absorption do not. Added RU/EN labels and focused tests. The NIF parses in OpenMW's `niftest`; actual Shock appearance and HUD layout are gameplay UNTESTED. External dependencies remain read-only.

## 2026-10-03 — Unified target-stream delivery for Fire, Frost and Shock

Migrated Firesparks and Lightning Sparks from SFP/native segment application to the existing Requiem-owned Icewind ray, generalized as `elemental_stream_player/actor/visual_global.lua`. Channel input, paid 10 Hz emission, Quick/Empowered preparation and upkeep remain in the existing provider. Victim-local resolution now applies Fire Health + one refreshable Burning state, Frost Health/Fatigue, or Shock Health/Magicka through one elemental resistance and Spell Absorption outcome. Ward uses the existing owner and a combined base magnitude; all three use the same target-attached absorption particles. The inactive SFP stream backend and native Target segment records were removed from Requiem; segment IDs now serve as event tokens only. Added per-element bolt/impact VFX, one continuous Burning VFX, short fast-bolt visibility, RU/EN descriptions and MWE secondary mechanics. Model/regression tests pass; OpenMW gameplay and visuals remain UNTESTED. The target-stream template is now a permanent project rule. No external dependency was modified.

## 2026-10-03 — Spell Absorption visual on the affected actor

Successful Requiem-owned Icewind absorption now plays OpenMW's `VFX_Absorb` static on the absorbing player, NPC or creature. Native/SFP spell absorption already uses that visual through OpenMW; Requiem adds feedback only to its owned Icewind result, without a second spell or defense roll. The pulse is limited to once per target per 0.30s via developer config. Mocked LuaJIT checks cover positive outcomes, Ward/non-absorb exclusions, throttling and each actor type. In-game appearance is UNTESTED; external dependencies remain read-only.

## 2026-10-03 — Verified Icewind absorption in OpenMW log

The 21:16–21:17 game log confirms the corrected `absorb80` Dremora had 80.0 custom source and 80.0 effective Spell Absorption. Four of its first five logged Icewind segments were absorbed; one passed and removed 2.00 Health as expected. This validates the current Requiem-owned Icewind absorption path for that creature, not a statistical 80% rate or native/SFP absorption for every spell. No code or balance values changed. The previous locomotion fix still needs visual confirmation.

## 2026-10-03 — Icewind locomotion and Spell Absorption follow-up

The latest OpenMW log still showed `absorb80` at `confirmed=false | absorb=0.0`; its Icewind hits dealt ordinary damage, so absorption was not working for that test target. The creature defense branch now feeds the existing `requiem_spell_absorption` pool into one native Spell Absorption magnitude, capped by the shared 80% config. The fixture grants that custom source explicitly and logs both source and effective magnitudes. No second incoming-spell roll or interceptor was added.

The previous hit-animation skip left targets sliding: OpenMW 0.51 sets internal HitRecovery on every damaging `Combat.onHit` with an attacker. The owned Icewind adapter now sends an attributed zero-damage contact to trigger hostility, followed by an unattributed nonlethal damage hit; the predicted lethal hit retains the attacker for engine kill bookkeeping. A victim-local pending-Health ledger handles multiple queued segments before the engine updates Health. Removed the ineffective `STREAM_NO_STAGGER` animation skip. Physical hits, SFP Lightning Sparks, spell cost and third-party files are unchanged. Focused LuaJIT models pass; moving animation, fixture readiness, actual absorption frequency, aggression and kill credit remain gameplay UNTESTED.

## 2026-10-03 — Suppressed Icewind stream recoil

The owned Icewind ray uses `Combat.onHit` for each 0.1s segment, which also triggered native hit recovery and could repeatedly stagger-lock targets; SFP Lightning Sparks does not use that route. Added a tagged-hit branch in the existing Combat Impact/animation owner: Requiem skips only the matching native `hit*`/`swimhit*` animation. Damage, hostility/kill handling, physical Impact, native magic and stream economy remain unchanged. Focused LuaJIT callbacks and Icewind delivery/prototype tests pass; OpenMW gameplay is UNTESTED. No external dependency edited.

## 2026-10-03 — Follow-up for invisible damage numbers and repeated hit sounds

The 20:31–20:32 log loaded all three HUD scripts and confirmed real Icewind Health damage, while the player saw no numbers. Corrected the HUD's projection to calibrate 0..1 coordinates against the camera-centre ray (as Detect already does) and removed unreliable UI-mode/visibility event filtering. Added bounded diagnostics at actor sample, global relay and HUD display. The installed OpenMW bundled Combat handler plays `Health Damage` separately from Requiem's removed `frost hit`; tagged Requiem elemental delivery now stops that victim-only sound after the native hit handler while retaining damage/aggression/kill handling. Focused LuaJIT models pass; actual in-game UI/audio behavior is UNTESTED. No external mod changed.

## 2026-10-03 — Silent Icewind impact and debug damage numbers

Audited the 20:16–20:17 OpenMW log: six targets appeared; normal/Resist90/Weak50 Icewind Health deltas were 2.00/0.20/3.00, and the fragile target died on its fourth 2-damage hit. Absorb80 still had effective magnitude 0, making its defense test invalid. The explicit Icewind `frost hit` playback was present in the log. Removed that Requiem-owned sound to match the silent-hit stream configuration, retaining impact VFX. Added a test-only NPC/CREATURE Health-loss sampler, global relay and player HUD for rising red numbers near damaged targets. It uses measured Health deltas after native processing, aggregates 0.18s, excludes heals/maximum changes, hides in menus, and clears on load. LuaJIT model tests pass; new UI/audio gameplay is UNTESTED. External mods were not changed.

## 2026-10-03 — Removed native Reflect fallback and capped creature elemental resistance

Per user direction, made native Morrowind Reflect forbidden for Requiem gameplay and tests. Mirror content no longer creates a 100% native Reflect guard, the player channel never re-adds it, and the global native-probe/hook path was deleted. Owned Icewind no longer reads native Reflect from its victim; the `reflect100` test creature/ability was removed, leaving six starter targets. The existing local actor script now neutralizes native Reflect sources on PLAYER/NPC/CREATURE at the next 0.1s update without editing external records. SFP Ward/Mirror and the owned player Ward check stay in place. The same script now applies its ordinary Magic/Fire/Frost/Shock cap to CREATURE, fixing the 100% Frost Resist Dremora bypass without changing the 90% cap value. Added focused content/policy and creature-cap tests; existing Icewind, Ward and Mysticism models pass. Gameplay is UNTESTED; ordinary engine magic projectile reflection, the immediate post-native-effect window and NPC-owned Mirror remain known gaps. No external dependency changed.

## 2026-10-03 — Corrected Icewind full-Frost-resistance fixture

The 16:33–16:34 log explains the invulnerable Dremora: the third test target had effective 100% Frost Resist and therefore took 0 Health/Fatigue, while the sixth reflected hits. Requiem's ordinary elemental-resistance cap is 90% for PLAYER/NPC, so the direct native 100% Dremora Ability was an invalid cap-aligned test. Renamed that temporary scenario and RU/EN label to `resist90`, set its ability to 90%, and changed the resolver model expectation to 0.2 damage from a 2-damage segment. LuaJIT fixture/resolver regressions pass; corrected gameplay is UNTESTED. The latest log also shows `absorb80` remains ineffective (magnitude 0) and reflected returns sample 0 player Health loss; these are separate unresolved issues. No external mod changed.

## 2026-10-03 — Corrected Icewind absorption test target to the 80% cap

The temporary Icewind lineup previously labeled a Dremora `absorb100` and attempted a direct 100% native Spell Absorption ability. Requiem's pooled absorption cap is 80%, so this was an invalid maximum-protection test. Renamed the scenario/ability/RU-EN label to `absorb80`, set the requested magnitude to 80, and updated the model tests and design notes. This CREATURE fixture does not exercise the PLAYER/NPC pooled-cap runtime; it only tests owned hit handling if the native effect becomes effective. The previous 100% fixture reported effective magnitude 0, and the corrected 80% variant has not been game-tested. No damage formula or third-party mod changed.

## 2026-10-03 — Removed experimental target Health HUD; audited latest Icewind run

Per user direction, removed the substitute Health bar, its player script/manifest entry, post-hit event, test and balance config. Native OpenMW target-bar selection remains unavailable from this Requiem-owned `Combat.onHit` route through the installed public Lua API. No damage or other casting behavior changed. The 14:46–14:48 log confirms seven targets, 2/1/3/0 Health loss on normal/Resist 50/Weakness 50/Resist 100 single-hit samples and death of the fragile 8-Health target. Absorb 100 remained ineffective (`confirmed=false`, magnitude 0); four Reflect events returned but player Health delta sampled 0, so reflected damage is a KNOWN ISSUE pending investigation. One two-hit batch sampled 2 rather than 4 Health; later Fatigue samples are not reliable proof of delivered damage because resources changed between asynchronous samples. LuaJIT owned-hit and nearby regressions pass; no external mod file changed.

## 2026-10-03 — Show enemy Health after Requiem-owned Icewind hits

The latest screenshot and 14:32 log show a missing target Health bar despite actual Icewind damage (1 Health per segment against the Frost Resist 50 Dremora). OpenMW's native spellcast target selection is bypassed by the Requiem-owned `Combat.onHit` path. Added a Requiem player HUD fed by victim-local post-`HitAction` Health samples; it shows name and current/max Health for 2 seconds after a player-owned hit, hides with the HUD/in menus, and creates no secondary spell or damage. HUD geometry/timer are TEST config. LuaJIT HUD, delayed-hit, fixture, visual, delivery, stream and Ward suites pass; in-game HUD appearance is UNTESTED. The same live log confirms seven spawned fixtures and bolt/sound initialization, but the Spell Absorption 100 fixture had effective absorption 0 and is a known test-fixture issue. No third-party files changed.

## 2026-10-03 — Fixed Icewind fixture registration and added provisional bolt/impact presentation

Fresh OpenMW log showed `SPAWN_FAILED | slot=1 | stage=attach-script | Unknown script`, explaining the single visible Dremora. Declared the actor-local fixture script `CUSTOM` as OpenMW requires; the starter regression now checks the manifest. Added a Requiem visual adapter that tracks the owned ray with the vanilla Frost bolt VFX, cleans it on stop/load, and spawns a Frost impact VFX. Added a low-volume, per-target throttled `frost hit` sound. These visuals never apply a spell, so they do not create another absorption roll or change damage delivery. LuaJIT fixture, ray, VFX, stream, Ward and elemental delivery regressions pass; seven live targets and the new presentation are gameplay UNTESTED. Native OpenMW on-hit pain dialogue may remain audible at 10 Hz, so audio quality requires an in-game check. No external dependency edited.

## 2026-10-03 — Replaced Icewind console commands with automatic starter targets

The user chose automatic test provisioning after OpenMW rejected both attempted console command forms. Removed the unused console handler, global command fixture and runtime storage gate. Extended the existing Alteration starter to spawn seven test-only Dremora in a left-to-right defense lineup (normal, Frost Resist 50/100, Frost Weakness 50, Spell Absorption 100, Reflect 100, fragile). Actor-local setup grants native Requiem test abilities, neutralizes AI and sets test resources; spawn/READY logs identify each slot. Current-version save/load retains fixture refs without duplicating a complete lineup. Temporarily enabled the owned Icewind ray for this focused game test. LuaJIT starter/resolver/Ward/stream regressions pass; gameplay remains UNTESTED after this change. No external dependency edited.

## 2026-10-03 — Fixed first Icewind fixture invocation

Audited the user's OpenMW log. `lua rqice on` triggered OpenMW's built-in Lua usage; Requiem's handler did receive it, but its console reply raised a missing-color error. Spawn failed on global-context AI stat assignment. Changed the documented command form to `rqice ...`, required a console color, moved all AI stat writes to the actor-local script, and added a spawn-stage diagnostic. Model regressions pass; corrected commands and spawning await live retest. No external mod was changed.

## 2026-10-03 — Added opt-in Icewind defense test fixture

Added `rqice` developer commands for explicitly enabling the Requiem-owned Icewind prototype and creating/removing neutralized test targets. Native test abilities exercise effective Frost resistance/weakness, absorption and reflection, while `line` sets up piercing and `incoming` sends one delayed owned hit through the existing player Ward path. The switch resets off after load; fixture references survive current-version save/load and queued test hits do not. Default Icewind remains SFP/native, and no enemy appears automatically. Added RU/EN console feedback, balance-config fixture values, and mocked regression coverage. Model/syntax tests PASS; gameplay behavior UNTESTED. External mods remain unchanged.

## 2026-10-03 — Audited Icewind damage and restored production SFP route

The second OpenMW run confirmed owned Icewind Health/Fatigue damage on a creature and NPC: early hits removed 2.00 Health and approximately 1.97–1.98 Fatigue; a scrib died on the fourth 2.00-Health hit. The previous synchronous-zero diagnosis was a logging artifact. Near-zero Fatigue produced smaller observed losses because the resource was exhausted and Requiem's regeneration correction clamps it; the dormant diagnostic now marks such samples `fatigueLimited` instead of treating them as delivery failures. Model tests cover the limit. Restored `icewindPrototype.enabled=false` after the focused test, returning production Icewind to SFP/native Health-only damage. Player kill credit, defenses, visuals and save/load remain UNTESTED. No external dependency edited.

## 2026-10-03 — Corrected Icewind live damage measurement

Audited the first controlled OpenMW log: four owned Icewind channels started/stopped, actor collisions reached NPCs, and hits provoked two NPCs into combat. The old immediate 0/0 Health/Fatigue `RESULT` readings were premature because OpenMW's `_onHit` schedules a native `HitAction`. Replaced them with batched `APPLIED` diagnostics after two actor updates and added a mocked delayed-action regression. Exact live damage, kill credit and defense behavior remain UNTESTED; the temporary Icewind flag stays enabled for one short follow-up run, then should be restored to false. An unrelated Lua Physics Engine startup error was observed. No external dependency changed.

## 2026-10-03 — Icewind controlled live-test build

Temporarily enabled the Requiem-owned Icewind probe for a focused manual game test: `destructionStreams.icewindPrototype.enabled=true`. Icewind still uses its existing preparation, upkeep, animation, sustain sound and XP owner; its segment delivery is the owned ray rather than SFP. The ray now uses a five-point cross with configurable 12-unit radius, matching the installed SFP stream's centre priority and symmetric doorway-gap rule. Victim-local diagnostics compare intended and observed Health/Fatigue deltas for the first four hits per target, logging a mismatch if Combat or another handler changes them. Model tests cover side targets, centre priority, symmetric gaps, NPC/creature damage, Ward and existing SFP streams. This is a temporary test build, not a production promotion: no moving Icewind bolt or reflected return projectile yet, and gameplay remains UNTESTED until the user performs the test and we audit logs. No third-party file changed.

## 2026-10-03 — Icewind prototype: attributed hit and canonical Ward handoff

The disabled Requiem-owned Icewind probe now sends its resolved Health/Fatigue damage through victim-local `Combat.onHit` with attacker and Magic source. The existing Requiem Combat interface bypasses armor and difficulty only for this tagged hit; other attacks keep their previous behavior. OpenMW's on-hit tail is expected to own hostility, response and kill bookkeeping, subject to live verification. PLAYER, NPC and CREATURE receivers are registered. Incoming player hits consult the existing global Ward owner: Ward blocks, Mirror returns an immediate actor event, and break passes the hit without its lingering native Reflect guard. Model tests cover bypass, ordinary-hit regression, Ward/dedup/break, victim delivery and stream cadence. Gameplay is UNTESTED; no projectile VFX/volume parity or reflected return projectile yet. `icewindPrototype.enabled=false` remains the production default. No third-party file changed.

## 2026-10-03 — Added disabled Icewind hit prototype

Added an isolated developer-only Icewind ray transport and victim-side Health/Fatigue resolver, gated by `destructionStreams.icewindPrototype.enabled=false`. The existing Icewind/SFP path and all other streams remain active by default. The prototype sends no SFP spell or native active spell and uses one Frost multiplier after reflect/absorb rolls, avoiding a duplicate native absorption roll. An NPC Reflect result returns one actor event to the caster with reflection disabled on that return. Direct stat writes are provisional: OpenMW 0.51's default `Combat.onHit` modifies even Magic Health damage with armor/difficulty, while direct writes lack validated attribution, hostility and hit presentation. No Ward or projectile VFX yet. New model test and existing stream regression PASS; gameplay UNTESTED. No external dependency files changed.

## 2026-10-01 — Audited SFP effect-applied lifecycle for secondary stream damage

Investigated the installed SFP `onEffectApplied` interface hook and `MagExp_OnEffectApplied` global event without changing gameplay or SFP. Both report SFP's queued `activeSpells:add`, not OpenMW's post-absorption/reflect/resistance result. The payload identifies spell/effect/caster/target and raw or SFP-scaled magnitude, but no projectile/active-spell instance or success outcome. Source-order assertions and the existing installed-SFP piercing model test PASS; no live absorption/Ward game test was possible from the existing log. Documented the newly found Ward/Mirror pierce-path gap as KNOWN ISSUE / gameplay UNTESTED. Frost/Shock secondary damage remains disabled.

## 2026-10-01 — Audited SFP boundary for Requiem-owned stream damage

KNOWN ISSUE / BLOCKED. Confirmed in installed SFP and OpenMW 0.51 source that a zero-magnitude SFP Target carrier still calls `activeSpells:add`, creating a temporary spell subject to native Spell Absorption before SFP's public pierce callback. Public `addTargetFilter(target)` has no spell/projectile context, so it cannot selectively suppress the native application for Requiem streams. Documented the limitation and safe alternatives; added a guard comment in the Requiem stream backend. Gameplay, balance, spell records and dependencies are unchanged. Existing stream model regression PASS; in-game migration UNTESTED and not enabled.

## 2026-10-01 — Design direction: Requiem-owned spell damage

DECIDED / UNIMPLEMENTED. User clarified that Requiem should calculate final damage for its spells. Investigated existing native SFP stream path and the Requiem inert projectile carrier pattern. Recorded a staged migration plan in DECISIONS.md and DESIGN/DESTRUCTION.md. No damage code, balance or third-party mod changed in this design step; current Fire native Burning and inactive Frost/Shock resource secondaries remain as described below.

## 2026-10-01 — Requiem-only Firesparks Burning; resource secondaries remain blocked

IMPLEMENTED / gameplay UNTESTED. Added native 5 Fire Damage/s for 3s to normal and empowered Firesparks SFP segments, alongside existing 20/40 direct Fire Health DPS. Nonstackable recasts refresh the burn; the Requiem pierce observer removes the previous same-caster normal/empowered variant when the current mode's native active spell is visible, preserving unrelated casters. Enabled RU/EN Burning descriptions and mechanics tooltip. No external dependency edited. Model tests cover LOAD payload, cross-mode cleanup, common channel behavior, piercing and presentation. The observer's event-order/absorption edge remains unverified in game.

KNOWN ISSUE: Frost Stamina and Shock Magicka secondaries remain off. Public SFP callbacks lack confirmed post-native-resistance/absorption/reflection results, while native resource damage has its own resistance behavior. `resourceSecondaryEnabled=false`; enabling it fails closed. No gameplay TESTED status assigned. Full limitation and Requiem-side alternatives: DESIGN/DESTRUCTION.md.

## 2026-10-01 — External dependencies permanently READ-ONLY

FINAL policy recorded in AGENTS.md and DECISIONS.md. Explicit task-specific approval is required for any external mod/library code/data/assets edit. Supported public API/hooks and Requiem-owned adapters remain allowed. Current SFP patch proposal is cancelled, not awaiting approval.

Audit: installed SFP magexp_global.lua SHA256 e9630fdc3fdd3f59fa61a1e1c80cefd6fab26da3536d9315fb6850650924c547 exactly matches the pre-experiment copy. No external mod file was successfully changed; nothing external to revert. Only /tmp review copy was patched. Removed own new patch installer, patch-dependent stream_payload prototype/test, and invented API integration from backend. Resource secondaries remain disabled and fail closed pending a supported Requiem-side resolver. Current streams/empowerment/speed changes preserved. See CHAT_HANDOFF_EXTERNAL_READ_ONLY.md.


## 2026-10-01 — Elemental secondary payloads WIP (historical attempt)

This attempt proposed an external SFP application-transform hook. The proposal was cancelled under the permanent read-only dependency rule; no installed SFP file changed. Current partial state is recorded above. No external patch approval is pending.


## 2026-10-01 — Fire VFX experiment rejected; original appearance restored

User screenshot013.png and feedback: still discrete round projectiles, smaller size judged worse. KNOWN ISSUE: experiment did not produce convincing continuous stream. experimentalFireVfx=false restores automatic SFP visuals; custom asset/builder retained for development only. No damage/cost/audio/animation changes. Restored appearance UNTESTED in this run; stream regression PASS. See CHAT_HANDOFF_FIRE_VFX_REVERT.md.


## 2026-10-01 — Experimental fire stream VFX

IMPLEMENTED / gameplay UNTESTED. Isolated meshes/requiem/fire_stream.nif derived from vanilla magic_target_dst.nif: smaller/dimmer body and tail, tail lifetime.22s, body.28s with.04/.22grow/fade. Native textures retained. SFP boltModel override only Firesparks normal/empowered; destructionStreams.experimentalFireVfx=true enables it (false restores automatic vanilla/mod VFX). niftest PASS, stream model regression PASS. See CHAT_HANDOFF_FIRE_VFX.md.


## 2026-10-01 — Destruction mastery and empowered streams

DECIDED / IMPLEMENTED; gameplay UNTESTED. User selected empowered40DPS/20base Magicka/s. Six-node Destruction tree: mastery0/25/50/75/100, matching-rank cost×.45; empowerment25 + Apprentice, with graph edges. Quick remains normal20/10; Ready+perk adopts existing prepared native two-hand hold and starts after preparation. Internal empowered segment4damage/.1s; common cost/noise/XP/cleanup retained. RU/EN/MWE shows empowered damage and modified upkeep. Prior TP/audio accepted by user «нормально сойдет» (limited visual/audio confirmation, not full stream gameplay validation). Details: CHAT_HANDOFF_DESTRUCTION_EMPOWERED.md.


## 2026-10-01 — Third-person stream hand origin and sustain audio

IMPLEMENTED / gameplay UNTESTED. TP/Preview/Vanity muzzle смещён от прежней точки actor-space forward30/right12/down8 (TEST); направление персонажа сохранено, ray до muzzle запрещает появление за стеной. Вместо наложения bolt/impact sounds десяти сегментов в секунду — один loop на персонаже: Fire/wind_lt/mystT для fire/frost/shock, volume.2. Preparation audio сохранено; SFP segment boltSound и impactSound пустые. Stop/reset очищают loop. Stream model tests PASS; см. CHAT_HANDOFF_STREAM_AUDIO_TP.md.


## 2026-09-30 — Stream muzzle near first-person hand

IMPLEMENTED / gameplay UNTESTED. По запросу пользователя FP origin вынесен из камеры к приблизительной позиции руки: camera-space forward35/right8/down12 units (TEST config). Направление сходится с crosshair ray hit либо точкой на предельной дальности. Physics ray от камеры до muzzle запрещает emission через препятствие. TP не изменён. Model stream tests PASS; см. CHAT_HANDOFF_STREAM_HAND.md.


## 2026-09-30 — First-person stream aim

IMPLEMENTED / gameplay UNTESTED. По screenshot012.png исправлено смещение потоков ниже прицела: FirstPerson использует camera.getPosition + центральный viewportToWorldVector; остальные режимы сохраняют actor origin/direction. Баланс не менялся. Проверка FP pitch/origin и TP/Preview, stream regression PASS. См. CHAT_HANDOFF_STREAM_AIM.md.


## 2026-09-30 — Destruction Novice streams

DECIDED / IMPLEMENTED, gameplay UNTESTED. Firesparks/Icewind/Lightning Sparks: common maintained provider+SFP piercing,20DPS/10base upkeep/25ft/.10s TEST. Только native fire/frost/shock Health damage, без secondary effects и empowerment. SFP finite straight motionPath adapter ограничивает дальность без новой collision/hit-set системы. Common cost/noise/XP, cleanup и starter74, RU/EN/MWE. Model/regression tests PASS; подробный отчёт и ручная матрица: DESIGN/DESTRUCTION.md, CHAT_HANDOFF_DESTRUCTION_STREAMS.md. Предыдущий этап channel costs/mastery принят пользователем «отлично»; это не подтверждение новых streams.


## 2026-09-30 — Общая стоимость всех channel spells и связи mastery

IMPLEMENTED / gameplay UNTESTED: прежние flat Ward/Telekinesis/legacy Detect теперь используют magic_cost_rules.getChannelCost для расхода и MWE preview. Все общие источники удешевления применяются, dt без округления; ward-specific perks/mode snapshot, общие модификаторы live. Дремора отключён enemyTest.enabled=false. MR I требует Apprentice, Thesis требуетExpert, graph edges и проверки обновлены; прочие цепочки сохранены. Channel/UI/perk/model regressions PASS. См. CHAT_HANDOFF_CHANNEL_COSTS.md.


## 2026-09-30 — Magical Absorption scope уточнён

Подтверждена уже реализованная additive source contribution +30pp без incoming interceptor/SFP/engine изменений. RU/EN tooltip уточнён до percentage points. Отменено требование приоритета перед wards; Improved Wards оставлен отдельным refund. Обновлены design/decision/current/handoff; source/perk/ward model tests PASS, gameplay UNTESTED.


## 2026-09-30 — Mysticism defense/metamagic WIP

Добавлены5перков и owned sources общего MR/cost/absorption; graph requirements/RU/EN/config, model tests PASS. Весь запрос НЕ завершён: required absorption-before-ward не реализован. Current SFP collision blocks before native absorption; native engine priority зависит от active-effect order. Не добавлен второй Lua resolver/roll. Ожидается ответ на вопрос о допустимости расширения интеграции SFP/движка. См. DESIGN/MYSTICISM_METAMAGIC.md и CHAT_HANDOFF_MYSTICISM_METAMAGIC_WIP.md. Gameplay UNTESTED. Пользователь принял предыдущий ward проход «все ок»; старый native health rollback issue автоматически не закрыт.


## 2026-09-28 — Ward log audit, local refund, Novice dependency

Лог подтверждает блок15WP и Mirror return launched=true, но содержит ошибки global stat writes: refund с Improved Wards и настройка test enemy. Refund перенесён в local player event, enemy stats в attached local script. Improved Wards теперь требует Novice с graph edge, skill50 сохранён. Model tests/syntax PASS; исправления gameplay UNTESTED. KNOWN ISSUE: прежний native health rollback restored=false, небольшая утечка урона на original caster требует отдельной проверки. См. CHAT_HANDOFF_WARD_LOG_AUDIT.md.


## 2026-09-28 — Исправлено создание тестового дреморы

IMPLEMENTED / gameplay UNTESTED. openmw.log22:27:40: SPAWN FAILED из-за отсутствующего setSaveState. Удалён вызов; обычные onSave/onLoad сохраняют actor reference и pending Combat, предотвращая дубликат. Spawn850units перед персонажем после chargen, обновление ждёт выхода из paused меню. Mock без setSaveState проверяет spawn, combat, pause/load. См. CHAT_HANDOFF_WARD_ENEMY_FIX.md.


## 2026-09-28 — Возврат зарядки WP и враг для теста

DECIDED / IMPLEMENTED; gameplay UNTESTED. Новое указание отменяет полный START/no-regen: старт0, charge/regen20/60/200WP/s, задержка после блока0.75s, FPS-independent. Improved/empowered/refund/reflection сохранены. В актуальном starter временный враждебный dremora с единственным test bolt15WP, без оружия; native Combat после задержки, старые fixtures выключены. Настройки reflectChannel.enemyTest. test_wards и test_ward_enemy PASS. См. DESIGN/WARDS.md и CHAT_HANDOFF_WARD_REGEN.md.


## 2026-09-28 — Ward II, Improved Wards, empowered wards

Расширен существующий reflect_channel framework: WardII Adept, ранги I Novice/Mirror Master, полный нерегенерирующий WP, start snapshot, successful-block refund с MaxMagicka cap, skill-scaled perk, empowered native hold adoption и physical DR cap80. Общие RU/EN/MWE previews и стартовая библиотека71. Balance в reflectChannel; старые charge/regen knobs удалены. Тесты формул, upkeep, break/refund, profiles/UI/perks/channel PASS; игровой статус UNTESTED. Подробности: DESIGN/WARDS.md.


## 2026-09-28 — Обнаружение завершено и принято

IMPLEMENTED / TESTED (пользовательское игровое подтверждение): «отлично думаю обнаружение мы сделали все работает». Текущий объём обеих веток обнаружения и последних исправлений принят; задача закрыта. Это подтверждение работы в проверенном пользователем сценарии, не сертификация всех комбинаций модов/сохранений или замер производительности. Предыдущие UNTESTED записи отражают состояние на момент реализации. Тестовые значения баланса остаются TEST / NOT FINAL. Код не менялся. См. CHAT_HANDOFF_DETECTION_COMPLETE.md.


## 2026-09-28 — Organic никогда не является обычным Container

DECIDED / IMPLEMENTED / gameplay UNTESTED: по новому указанию пользователя любой ContainerRecord.isOrganic исключён из категории container независимо от содержимого и состояния resolve. Применяется к Detect Container и общей категории Detect Objects. После сбора растение/жила не получает золотой маркер. Ingredient/Ore и вторичные Key/Enchantment tags сохраняют прежние правила; неорганические сундуки/бочки остаются Container даже пустыми. Обновлены существующие регрессии на пустые/обычный loot organic и реальный scan после depletion. Без изменения добычи, resolve, баланса или сохранений.


## 2026-09-28 — Неоткрытые растения и жилы

DECIDED / IMPLEMENTED / gameplay UNTESTED. Пользователь подтвердил: read-only getAll до активации не показывает ресурсы; жилы ошибочно попадали в Container. Добавлен generated detection_content_index из фактического активного load order:1610organic CONT и555достижимых LEVI. harvestable_preview проходит ссылки содержимого через тот же canonical ingredient/resource resolver, без списков vein IDs по названию. Используется ТОЛЬКО для isOrganic + isResolved()==false. После resolve читаются исключительно текущие предметы, без fallback к исходной записи; добытые пустые источники не оживают. Никаких inventory:resolve/мутаций/изменений Simply Mining. До генерации определяется потенциальная категория источника (не обещание конкретного случайного drop);100% chance-none исключён. Индекс пересобирать при изменении content set. Регрессии теперь моделируют реальный пустой getAll до активации: ebony/SM coal/plant видны правильным detector и исключены из Container; после depletion нет ресурса; mining eligibility не меняется. Model tests/syntax PASS, игровой тест нужен. См. CHAT_HANDOFF_HARVESTABLE_PREVIEW.md.


## 2026-09-28 — Исправлен конфликт обнаружения с Simply Mining

KNOWN ISSUE identified / IMPLEMENTED fix / gameplay UNTESTED. В логе последнего запуска есть удары miner’s pick, ошибок Simply Mining нет. Найдена конкретная несовместимость: новый detection inventory:resolve() выставлял постоянный resolved flag, а SM_mineOre_swing.handleHitWithRay требует not Container.content(vein):isResolved(). Удалены вызов/global event handler и регистрация; detector читает getAll без resolve, как исходные Key/Enchantment. Модельная проверка повторных сканов сохраняет mining eligibility; depleted contents остаются пустыми. Файлы Simply Mining и добыча не менялись; ранее разрешённое содержимое не сбрасывается (без refill/migration). Для живой проверки использовать свежую жилу в состоянии до обнаружения предыдущей версией. См. CHAT_HANDOFF_DETECTION_MINING_FIX.md.


## 2026-09-28 — Расширение обнаружений Мистицизма

DECIDED / IMPLEMENTED / gameplay UNTESTED: добавлены Ingredients/Ore(Novice3/s), Objects(Adept8/s), Undead/Daedra/Constructs(Adept4/s), Presence(Expert10/s),150ft,0.35s preparation, no empowerment. Новые каналы используют общий modified upkeep; старые четыре сохраняют flat upkeep. Все значения TEST / NOT FINAL.70стартовых заклинаний. Общие object/harvestable и actor resolvers; цвета central theme; существующие два HUD расширены без LOS. Organic current contents, Simple Mining190organic CONT audit, canonical ingredient matrix excludes food/gems/resources. Native Undead/Daedra + vampire state/abilities + audited construct compatibility, fabricants included; ash/corprus living. Один scan с категориями, сохранены secondary key/enchantment inventory markers. Новые проверки PASS, игровой тест не выполнялся. Детали/точные ore IDs/цвета/формулы/ограничения/список файлов: DESIGN/DETECTION.md. Контекст: CHAT_HANDOFF_DETECTION.md.


## 2026-09-28 — Ранги телепортации и обнаружений

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя в spell_catalog добавлены десять существующих записей Мистицизма. Novice: Random Teleport, Detect Key, Detect Container. Apprentice: Directed Teleport, Detect Enchantment. Adept: Almsivi/Divine Intervention, Detect Life. Expert: Mark/Recall. MWE берёт ранги из того же каталога. Новых записей заклинаний/локализаций не создаётся; существующие RU/EN названия рангов используются. Стартовая библиотека остаётся63 уникальных заклинания: десять записей теперь выдаются из каталога, удалены только их дубликаты из additionalSpellIds.

Телепортации теперь проходят общий ranked magic_cost_rules вместо unranked native-cost fallback: существующие Intelligence/armor/mastery модификаторы и округление, matching Mysticism mastery×0.45; empowered multiplier остаётся1.5. Hard mastery gate не добавлен (в текущем дизайне мастерство снижает стоимость). У legacy Detect остаётся прежний фиксированный upkeep; ранги не меняют его формулу. MWE не выводит неиспользуемые cost modifiers для legacy channel. Это уточнение заменяет прежние записи о rankless телепортации; прочие механики не менялись.

Проверки: точные десять рангов в catalog/presentation; все63RU/EN tooltips, starter library, preparation, Mysticism perks, teleport regressions PASS;345Lua parse PASS. Реального игрового теста новых рангов нет.


## 2026-09-28 — Телепортация завершена и принята

Пользователь подтвердил: «ок давай считать что телепортацию доделали». Текущий объём Mark/Recall/Interventions, Random/Directed Teleport, Mystic Dodge, связанных перков и меню выбора закрыт: IMPLEMENTED / принят пользователем. Дополнительные изменения не требуются до нового задания. Это подтверждение завершения, а не отчёт о прохождении каждого ручного сценария: прежние результаты проверок и ограничения сохраняются, общий статус TESTED для всех сценариев не присваивается. Тестовые балансные значения остаются TEST / NOT FINAL; закрытие задачи не делает их окончательным балансом. Код не изменён. См. CHAT_HANDOFF_TELEPORT_COMPLETE.md.


## 2026-09-28 — Вертикальное выравнивание списка телепортации

IMPLEMENTED / visual UNTESTED: по screenshot011 текст строк общего меню Mark/Recall/Intervention выровнен вертикально по центру через textAlignV=Center. Сохранены размеры строки, перенос текста, выделение и подтверждение. Проверка существующего teleport regression проходит; в игре после изменения не проверено.


## 2026-09-28 — Spatial Mastery и общая перезарядка телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED. Directed Teleport: базовый предел 5600units (~80м), округлённый из 5587.586units в сохранённой диагностике попыток 02:28:29/02:28:33 рядом со screenshot010 (02:28:36). Новый «Мастер пространства» / Spatial Mastery (`requiem.mysticism.spatial_mastery`) требует Мистицизм90 + «Усиленная телепортация», с graph-линией. Возвращает Directed предел40000units (~572м), умножает дистанцию Mystic Dodge на2 и сокращает общий cooldown с3 до0.6с. TEST / NOT FINAL, всё в balance_config; raw skill сам бонусов не даёт.

Один PLAYER interface RequiemSpatialTeleport обслуживает Directed/Random/Mystic Dodge: общий pending lock исключает одновременные запросы; cooldown начинается при успешном global result, отказ освобождает lock без cooldown. Значение фиксируется при запросе; смена режима/заклинания/перка не сбрасывает текущий таймер. Отсчёт dt при неприостановленном мире, сохранение остатка; сохранённый pending восстанавливается как cooldown без повторного перемещения. Prepared release preflight проверяет доступность до оплаты/возвращает reservation. Обычный физический dodge, Mark/Recall/Interventions не входят в этот cooldown. Mystic Dodge расход25Magicka сохранён. Посадка всё ещё ограничена safety/collision: Directed без route, Random normal/Mystic с route; удвоенная дистанция может быть обрезана препятствием. RU/EN perk и динамические MWE строки дальности/cooldown добавлены.

Проверки: spatial cooldown/rules, spatial safety/continuation, Mystic Dodge, Mysticism perks, Mark/Recall/Interventions, 63 spell tooltips RU/EN проходят; 345Lua parse и git diff --check проходят. Реального игрового теста нет. Старые сохранения не мигрируются. См. CHAT_HANDOFF_SPATIAL_MASTERY.md.


## 2026-09-28 — Directed Teleport без проверки маршрута

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя только Directed отключает WALK/SWIM route requirement через safety.directed(...,{requirePath=false}). Сохраняются дальность, видимая поверхность, navmesh посадки, safe floor/footprint/clearance, exterior enclosure и прямой collision segment. Усиленный phase не изменён; обычный fallback тоже без route. Mystic Dodge и обычный Random сохраняют reachability. Автотест с запрещённым вызовом findPath проходит для обоих Directed режимов; shell/no-floor/low-ceiling отклоняются. Абсолютная защита от любых сложных/открытых mesh-полостей не заявляется: прежний enclosure heuristic сохранён. См. CHAT_HANDOFF_DIRECTED_NO_PATH.md.


## 2026-09-28 — Маршрут телепортации с плаванием

DECIDED / IMPLEMENTED / gameplay UNTESTED: пользователь разрешил учитывать плавание в достижимости после screenshot010 (противоположный берег) и PartialPath в логе. Общий teleport_safety.reachable использует Walk+Swim вместо Walk. Посадка остаётся WALK-only, сухая, с прежними проверками пола/свободного места/препятствий. OpenDoor/UsePathgrid не включались; PartialPath по-прежнему отклоняется. Изменение применяется к общей проверке Random/Directed/Mystic Dodge; запрет активации Dodge во время плавания сохранён. Spatial regression проходит. Ошибки path-segment-obstructed могут оставаться — эта проверка не менялась. См. CHAT_HANDOFF_TELEPORT_SWIM_ROUTE.md.


## 2026-09-28 — Диагностика отказов Directed Teleport

Лог02:22:29–02:22:43:12обычных попыток,11unreachable и1успех. На отказавших попытках уже пройдены дальность, landing safety и прямой collision segment; причина внутри WALK path gate. Старый лог не различает status/empty/end-gap/blocked-segment. IMPLEMENTED / gameplay UNTESTED: добавлены эти подпричины и distance/pathStatus/pathPoints/pathEndGap/blockedSegment в существующий RESOLVE лог. Правила допуска и баланс не менялись. Для точного диагноза повторить отказ после перезапуска.


## 2026-09-28 — Дальность направленного телепорта ×2

DECIDED / IMPLEMENTED / gameplay UNTESTED: по запросу пользователя aimedTeleport.maxDistance увеличена20000→40000units. Общий предел направленного поиска удвоен; отдельные параметры прохода усиленного варианта сквозь преграду не менялись. Проверки достижимости/безопасности сохранены. Изменение только в balance_config; миграций нет.


## 2026-09-28 — Отдельное усиление телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED: «Усиленная телепортация» / Empowered Teleportation (`requiem.mysticism.empowered_teleportation`) требует Мистицизм75 и Эксперта Мистицизма, с graph-линией. Шесть профилей Mark/Recall/Almsivi/Divine/Random/Directed переведены на новый requiredPerk. Общий «Усиленный мистицизм» сохранён для остальных поддерживающих усиление заклинаний; описания RU/EN уточнены. Стоимость/эффекты усилений и Mystic Dodge не менялись. Perk/teleport regressions проходят; визуальная игровая проверка ещё UNTESTED. См. CHAT_HANDOFF_TELEPORT_EMPOWERMENT.md.


## 2026-09-28 — Mystic Dodge: достижимая телепортация и общие частицы

DECIDED / IMPLEMENTED / gameplay UNTESTED: новое указание пользователя заменяет burst-концепцию Mystic Dodge на короткий телепорт. Перк требует Адепта Мистицизма (graph-линия добавлена). Дальность TEST:1.30× расчётная дистанция обычного уклонения без брони; input-direction, общий safety.directed (safe floor/clearance + clear segment + WALK reachability), без phasing. При препятствии ближе целевой точки дистанция сокращается.25Magicka/2s сохранены, нет второго burst после перемещения; прежний physical iframe выдаётся при подтверждении. Shared teleport_destination отправляет arrival event; один Mystic hit VFX после фактического прибытия для скачка/Random/Directed/Recall/Interventions. Mark не перемещает и не запускает VFX. Модельные проверки проходят; реальные виды/коллизии/дальность UNTESTED. См. CHAT_HANDOFF_MYSTIC_DODGE_TELEPORT.md.


## 2026-09-28 — Mystic Dodge / Мистический скачок

DECIDED / IMPLEMENTED / gameplay UNTESTED: новый независимый перк Мистицизма50 открывает бесплатный toggle в существующей системе active abilities. Режим сохраняется; используется прежний Dodge input, без нового bind. Mystic:25Magicka,2s cooldown TEST, без штрафа веса брони для burst и без запрета medium/heavy. Physical:15Fatigue/.35s/.18s burst/.16s iframe/×1.85 без ребаланса. Общий movement/collision/contact-iframe backend, no fallback. Оба cooldown сохраняются и не сбрасываются при pause/inactive/toggle. Модельные тесты режимов/ресурсов/ограничений/save-load и регрессия Levitation проходят; реальные коллизии/бой ещё UNTESTED. См. CHAT_HANDOFF_MYSTIC_DODGE.md.


## 2026-09-28 — Подтверждение общего окна профиля

TESTED (подтверждение пользователя «все ок»): общее окно профиля после объединения обычного и debug путей принято пользователем. Конкретный охват обоих путей, RU/EN и save/load не уточнён; подтверждение не распространяется автоматически на эти отдельные сценарии.


## 2026-09-28 — Единый редактор профиля для обычного/debug старта

DECIDED / IMPLEMENTED / gameplay UNTESTED: пользователь выявил истинную причину прошлых неудачных правок — debug открывал class_profile_ui, обычный старт chargen_post_editor. Debug dispatcher теперь отправляет Requiem_OpenCharacterProfile общему редактору; второй buildLayout при этом больше не вызывается. Один layout/выбор навыков/страницы/host. Режим profileOnly сохраняет исходные выборы, подтверждает без пересчёта стартовых статов и без повторного Birthsign; обычный путь не изменён. Режим сохраняется в текущем onSave/onLoad. test_profile_entry проходит;337Lua syntax проходит. См. CHAT_HANDOFF_SHARED_PROFILE.md.


## 2026-09-28 — Повторное исправление заголовков навыков

IMPLEMENTED / gameplay UNTESTED: screenshot008 подтвердил, что предыдущее Flex-выравнивание не устранило смещение «Магии». Блок выбора навыков теперь единый Container с явными координатами: все заголовки y=0, первые навыки y=30, шаг28. Высота общей сетки определяется максимальным числом навыков. Сохранены callbacks выбора, маркеры Основной/Дополнительный и RU/EN. Синтаксис336Lua проходит; визуально после перезапуска ещё не проверено. См. CHAT_HANDOFF_CHARGEN_ALIGNMENT.md.


## 2026-09-28 — Специализации и ряды деревьев перков

DECIDED / IMPLEMENTED / gameplay UNTESTED: Алхимия и Уклонение → stealth, Меткость → combat. Общий skill_model используется для списка навыков, обучения и стартового бонуса специализации (leveling больше не читает vanilla specialization при старте напрямую). Заголовки колонок chargen выровнены сверху после проверки screenshot007. Деревья передают category.layoutRow: combat1/magic2/stealth3 и стабильный layoutOrder=tree.id. Установленный ErnPerkFramework поддерживает эти необязательные поля; без них прежняя упаковка. Повторяемый патч tools/patch_perk_specialization_rows.py. Синтаксис336Lua+framework и проверки специализаций/metadata проходят. См. CHAT_HANDOFF_SKILL_SPECIALIZATIONS.md.


## 2026-09-28 — Все навыки100 и стартовые очки перков

IMPLEMENTED / gameplay UNTESTED: текущий cumulative starter выставляет все активные native/virtual навыки Requiem минимум100 через RequiemLeveling.debugSetSkillBase после готовности chargen; исторический максимум фиксируется без level XP. Config magic.alteration.testBootstrap.setAllSkills=100; grantPerkPoints увеличен8→100 (минимум свободных очков, без автоматической покупки перков). Набор63заклинаний, Magicka и предметы сохранены. Миграций нет. test_knock проходит; игровой старт проверить. См. CHAT_HANDOFF_TEST_SKILLS.md.


## 2026-09-28 — Random Teleport: без минимальной дистанции в помещениях

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя в интерьерах обычный и усиленный Random Teleport не имеют нижнего предела дистанции (`interiorMinDistance=0`). Верхний радиус3200 сохранён. Усиленный поиск дополнен5 проходами по уменьшающимся дискам (масштаб0.5) и существующим reachable fallback; проверки пола/места для персонажа сохраняются. На улице прежние1500–3200 и fallback минимум300 не изменены. Диагностика SEARCH сообщает число проб и причины отказа. Автотесты: близкая недоступная пешком точка<220 для empowered, обычная точка100 в помещении, отказ100/допуск400 снаружи; весь spatial suite и336Lua syntax проходят. Пользователь подтвердил работоспособность направленного телепорта до этой правки; новый Random требует игрового подтверждения. См. CHAT_HANDOFF_RANDOM_INTERIOR.md.


## 2026-09-28 — Наружные границы и посадка на склонах

DECIDED / IMPLEMENTED / gameplay UNTESTED: по новому указанию пользователя Random/Directed могут пересекать exterior grid boundaries в том же worldspace. Global resolver выбирает целевую exterior cell; интерьеры/loading doors по-прежнему не пересекаются. В последнем логе5no-local-fit,3unsupported-footprint,2different-cell: допуск высоты navmesh отделён (96units) от горизонтального12; опора следует плоскости склона, clearance получает slope lift. Автотесты проходят. См. CHAT_HANDOFF_SPATIAL_LANDING_FIX.md.


## 2026-09-28 — Смягчение exterior-фильтра телепорта

IMPLEMENTED / gameplay UNTESTED: пользователь сообщил о массовых отказах; лог подтвердил covered-exterior. Запрет любого перекрытия заменён проверкой крыши + минимум7из8 закрытых горизонтальных направлений (радиус1200). Верхний луч начинается над головой в центре, не у земли по краям footprint. Навесы/мосты/открытая местность допускаются. Прочие причины отказа (no-local-fit, obstructed, too-close) в логе также встречаются; их проверки не менялись. См. CHAT_HANDOFF_EXTERIOR_TELEPORT.md.


## 2026-09-28 — Exterior teleport shell guard

User reported safe terrain inside hollow exterior house meshes. Shared placement now requires uncovered exterior columns (physics + rendering, bidirectional to catch one-sided roofs). Five footprint samples; TEST probe height8192 in config. Applies to both local spells/modes; interiors unchanged. Regression covers visual-only roof, collision roof, open sky, rooftop, interiors and missing query.336Lua parse/diff pass; gameplay UNTESTED.


## 2026-09-28 — Empowered local teleport spells

IMPLEMENTED / gameplay UNTESTED. Existing Random/Directed profiles now ability-direct with Mysticism empowerment perk, shared preparation/cost; no new records. Separate physical floor/actor-clearance/local-nav-fit safety and Walk reachability. Random empowered samples disconnected islands; Directed probes nearest nearby obstacle, capped exit and immediate safe landing (TEST1m/3.5m). Global same-cell/teleport-disabled/origin guard and duplicate tokens; one noise/successXP. RU/EN MWE; geometry fixtures/63spell/cost/prior-teleport regressions pass;336Lua parse/diff. Startup test mock now includes existing Mysticism100. See CHAT_HANDOFF_SPATIAL_TELEPORT.md for limitations/manual tests.


## 2026-09-27 — Teleport choice confirmation

User confirmed interventions working. Selection dialogs now reuse item_picker_ui.selectionSlot and selectedTextColor (Alchemy style); click selects/rebuilds in place, explicit RU/EN Confirm submits. Initially disabled, Cancel/Escape discard selection; repeated confirmation cannot resubmit. Teleport/UI regressions pass; new visual behavior gameplay UNTESTED. No balance/state changes.


## 2026-09-27 — Intervention hidden marker fix

Replaced incorrect Static enumeration with generated TES3 reference identity index + live FormId resolution after cell registration. Confirmed engine filtering explains logged count0 for both networks.14 references generated; added per-cast lookup diagnostics and accurate hidden-marker regression. Teleport tests/331Lua parse/diff pass; gameplay UNTESTED. No balance, save migration or plugin record edits. See CHAT_HANDOFF_INTERVENTION_FIX.md.


## 2026-09-27 — Mysticism100 startup fixture

Added `setMysticismSkill=100` to the existing bootstrap config and applied it in alteration_test_starter_player.lua alongside Alteration. Existing spells/items/Magicka/points unchanged. Syntax checked; gameplay UNTESTED. No save migration.


## 2026-09-27 — Qualitative empowered teleportation

IMPLEMENTED / gameplay UNTESTED. Same native Mark/Recall/ALMSIVI/Divine IDs, .35s preparation, existing empowerment perk and ×1.5 cost. Global serializable3slots/active state, post-release selection, native marker/door ordering with separate networks, restriction recheck, one noise and success XP. Shared destination operation reused by Random/Aimed.63starter spells; RU/EN MWE and transient dialogs. No new spell variants, migration, scroll/potion modifications. Mock global save/load/menu/cost/resolver tests and63spell regressions pass;330Lua parse/diff checks pass. See CHAT_HANDOFF_MYSTICISM_TELEPORT.md.


## 2026-09-27 — Mysticism base perks

IMPLEMENTED / gameplay UNTESTED: six-node Mysticism tree with five explicit graph edges; mastery cost integration, funding/state restoration and RU/EN. Centralized thresholds0/25/50/75/100, empowerment25 after Apprentice, multiplier.45. Automated registration/graph/cost and59spell regressions pass. Deferred unfinished teleport profiles and grants; no migration. See CHAT_HANDOFF_MYSTICISM_PERKS.md.


## 2026-09-27 — Flight Animated 0.71 compatibility

- `IMPLEMENTED / runtime UNTESTED`. Inspected user-supplied Flight Animated for OpenMW 0.71 (taitechnic), `scripts/Flight/player.lua`, SHA256 `04ea1b78291fa6cd5a30fd83b7409141b003a1ebb691464ae58d2bccfb5957e5`. [Mod page](https://www.nexusmods.com/morrowind/mods/54500). Source/assets remain external and unmodified.
- Two confirmed code interactions: Flight recognizes native Levitate magnitude (already supplied by Requiem), but the Requiem held upper-body pose conflicts with its flight presentation; Flight's `switchVFX` calls `removeAllVfx`, clearing other effects including casting hands.
- New small GLOBAL probe checks `actor:hasScript('scripts/Flight/player.lua')`, then replies to the existing channel animation script. Installed assets/stale settings alone do not activate integration. Profile `levitation` delegates pose ownership only with attached Flight, enabled `animations`, supported non-beast race, available `idleflight`, and non-first-person camera.
- Shared animation controller keeps logical channel active in `external-flight` phase without imposing/reasserting its hold pose. First-person/disabled-mod/beast/no-assets fallback resumes Requiem windup/hold. Release from delegated phase skips our release overlay; never cancels Flight-owned groups. Load resets and reprobes presence.
- Shared `casting_vfx.maintainHands` idempotently restores only the two owned hand VFX during active catalog concentration, recovering from Flight's broad cleanup without replaying castStatic or removing its rings. Existing Mage Armor recovery already handles its own VFX.
- No gameplay/balance/save-schema/localization changes; native magnitude carrier stays 1 and is not inflated to force Flight's >=100 animation variant. Flight's optional LuaHelper Jump/Sneak lift controls and ring settings remain owned by Flight; they are not replaced, retuned or newly implemented by Requiem. Native concentration release/payment/cleanup remains unchanged.
- Read-only check of local openmw.cfg/settings.cfg confirmed Flight.omwscripts enabled, bundle data path present, additional animations / player movement ignores animation / smooth animation transitions enabled. No configuration edits or third-party installation performed.
- Mocked tests: `test_flight_animated_compat.lua` checks actual animation ownership/camera/settings/race/assets/load/release, attached-script global probe, hand VFX recovery/deduplication and ring preservation. Levitation, Knock and Mage Armor duration/VFX suites pass. Game transition/appearance remains UNTESTED.

## 2026-09-27 — Levitation concentration spell

- `DECIDED / IMPLEMENTED`, runtime `UNTESTED`: one `requiem_alt_levitation`, Alteration Adept, concentration only, empowerment disabled. No upfront payment, no fixed lifetime; hold Quick Cast or Ready-Magic Use, release stops immediately through the existing channel owner.
- Extended the existing Detect maintained-effect provider (`RequiemDetectChannel`) with declarative catalog channel profiles. The casting controller routes `channelInterface` generically, intercepts Use without native/OSSC fallback, mutually excludes Quick/Ready owners, and receives a provider-stop callback on depletion/interruption. Uses existing `RequiemChannelAnimation` and shared casting VFX, not a new flight/casting subsystem.
- Native `Actor.activeEffects:modify(..., 'levitate')` contribution exists only while active. Subtract only the owned contribution on release, depleted Magicka, selection change, inability to move (death/paralysis/knockdown), animation interruption, disabled casting, inactive/reset/load. Save data records the owned contribution so loading clears it rather than resuming an unheld channel; unrelated Levitate is preserved. Cleanup retries if effects are temporarily unavailable.
- TEST / NOT FINAL: base upkeep 2/s out of combat, 10/s in combat; OOC→combat grace 3 s. `RequiemThreat.isInCombat() or isEngineCombat()` is authoritative (SEARCHING/COMBAT and engine combat, not a new nearby-enemy heuristic). Starting already in combat receives no fresh grace; exit returns to OOC immediately. Frames crossing the grace boundary split at that boundary.
- Actual gross drain: `(2 * oocSeconds + 10 * combatSeconds) * mastery * Intelligence * armor * BattleMage * otherExplicitModifiers`, via existing `magic_cost_rules.getCostBreakdown(...).finalCostRaw` exposed as `getChannelCost`. No one-shot minimum/rounding per frame. Adept mastery is the existing ×0.45, not a new acquisition gate. Existing natural regeneration remains independent; UI rates are upkeep before regeneration.
- TEST / NOT FINAL speed: `0.60 + 0.40 * clamp((baseAlteration - 25) / 75, 0, 1)`, preserving fractional skill. At 25/50/75/100: 60/73.33/86.67/100% of ordinary Requiem land RUN without Sprint/Dodge. This explicit spell rule is not global Alteration scaling.
- Existing movement Speed adapter inverts native Levitate speed for that target; no position/velocity flight implementation and no new directional controls. Sprint/Dodge do not increase this channel's speed. Native flight/camera/collision/overencumbrance behavior remains engine-owned. Native formula reference: [OpenMW NPC getMaxSpeed](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwclass/npc.cpp). The non-negative Speed floor can constrain the target under unusual external Levitate/GMST combinations; default single-source flight needs game verification.
- LOAD creates only an inert selector effect/spell with no magnitude/duration display. RU/EN/MWE show Adept, concentration/hold, no empowerment, dynamic gross upkeep, grace and speed. Spell list uses concentration rather than a misleading zero one-shot price. Bootstrap catalog enumeration now grants seven Alteration spells, preserving skill 100, +1000 maximum Magicka/refill and 8 perk points; old Conjuration/NPC fixtures remain disabled.
- XP: inspected Detect/Reflect/Telekinesis maintained paths; they do not award channel XP. Preserved this model: no per-frame/per-second/start reward added. Noise emits once at concentration start through the existing pulse; no repeated cast events.
- Scope: no potion/ingredient/scroll records, Rising Force, vanilla Levitate spell records or global effect settings changed. Alchemical Levitation remains an open design question; scrolls remain for their separate system pass.
- Checks: `tools/test_levitation.lua` mocked skill/FPS/grace, actual provider cleanup/save/ownership, actual Quick/Ready routing + Use interception + controller reset, actual movement adapter formula and LOAD/MWE modifier. Existing `test_knock.lua` covers seven-spell bootstrap and real cost API (2/10 → 0.9/4.5 with only mastery). Knock and Mage Armor duration/VFX suites passed; 292 Lua files parsed, RU/EN keys unique, diff whitespace clean. No game test performed; do not label TESTED.

## 2026-09-26 — Knock presentation follow-up

- User requested visible magic and the bound-weapon casting animation. `DECIDED / IMPLEMENTED`: all three Knock profiles now use existing `boundWeapon` / `eqcastr` instead of `default` / `quickbuff`; Quick/Ready availability and release/payment remain unchanged.
- Explicit profile `vfxEffectId = 'open'` supplies native Open hand particles/cast visual to shared `casting_vfx`, independent of custom marker presentation inheritance. No native Open effect is executed.
- Shared targeted release transmits rendering-ray hit position. Global executor spawns a non-looping Open hitStatic (castStatic fallback) at that point, including TOO_STRONG/KEY_ONLY impacts. No surface hit produces no world flash. Presentation failures cannot interrupt the gameplay reply or XP flow.
- No balance numbers, spell IDs, save schema or localization strings changed. Existing OpenMW assets only; no animation assets copied.
- Mocked Knock tests extended for profile selection, all three hand/cast visuals and surface impacts on successful/failed casts. Knock + Mage Armor duration/VFX suites passed. Actual in-game visibility and eqcastr appearance remain `UNTESTED`; next step: compare Ready/Quick in first/third person and verify visible lock impact.

## 2026-09-26 — Knock I–III / Стук I–III

- `DECIDED / IMPLEMENTED`: I = Novice, normal Tier I / empowered Tier II; II = Adept, normal Tier III / empowered Tier IV; III = Master, Tier V, empowerment disabled. Only three spell records, no empowered copies. Reuses `requiem.alteration.empowered_casting`; mastery cost remains ×0.45 through existing cost rules, no new casting gate.
- Latest user clarification supersedes the initial broad protected-target wording: **Key Only is the only security protection flag**. Script presence, quest involvement, an ordinary assigned key and numeric levels >100 do not independently prohibit opening. Future exceptions must use existing `specialLocks.keyOnlyRecordIds` / `keyOnlyKeyRecordIds`, shared with ordinary picking. No new exceptions were added.
- `security_rules.resolveLock` adapts Door/Container state to the existing `isKeyOnlyLock` / `lockTier` resolver. `knock.lua` only compares canonical tiers and calls `Lockable.unlock`; it never activates, inspects/disarms traps, modifies ownership/crime or invokes Security/tool/minigame code.
- Generic `targeted-direct` release in the existing controller pays/commits the normal transaction, emits existing spell noise and captures aim at actual release with an async rendering ray. Global effect execution returns one result; only OPEN routes through standard `SkillProgression.skillUsed(... Spellcast_Success)` for Alteration. TOO_STRONG/KEY_ONLY/invalid/unlocked produce no XP and no refund. There is no second native/OSSC cast.
- `TEST / NOT FINAL`: base costs 40/120/300; shared targeted range 1000 world units; preparation 0.30/0.35/0.45 seconds. Empowered cost uses the shared ×1.5 config constant also used by existing Conjuration and Mage Armor (their values unchanged). Quick Cast normal; Ready Magic uses the existing perk gate; III cannot charge an empowerment surcharge.
- LOAD custom inert effects borrow native Open artwork but have no magnitude/duration or native Open backend. Catalog/MWE/RU/EN show rank, normal/empowered tier ceilings and special-key restriction. Empowered Alteration description now includes Knock. Existing Alteration bootstrap grants all six spells, skill 100, +1000 Max Magicka/refill and 8 test perk points; no Conjuration/NPC fixtures restored.
- Checks passed with bundled LuaJIT: all five tiers × both modes × doors/containers; both explicit Key Only lists; ordinary scripted/keyed locks; >100 saturation; unchanged trap/owner/faction/stolen/crime sentinels; unlocked/invalid targets; actual LOAD registration/controller release/cost rules/API/transactions; async player→global→result, duplicate XP reply/load safety; existing noise pulse and no input double pulse; six-spell bootstrap; Mage Armor duration/VFX regression suites; 290 Lua files parse; RU/EN key uniqueness; `git diff --check`.
- Status: `IMPLEMENTED`, automated mocked checks passed; actual OpenMW aiming/animation/MWE, trapped activation, crime consequences, ordinary lockpicking and save/load remain `UNTESTED`. Do not mark this feature TESTED until an in-game check.
- Legacy numeric lock levels remain in existing Security transport/session validation/debug and native UI compatibility code, and in resolver thresholds. They were not reworked in this scoped task. Knock gameplay/UI only receive Tier I–V; no new numeric difficulty logic.
- Saves: existing IDs/schema unchanged; three new spells/effects and two scripts registered. No manual migration. Reload the game/data to register LOAD content and run the existing test bootstrap. Existing saves need in-game verification.

## 2026-09-26 — Perk prerequisite graph metadata

- По сообщению пользователя исправлена отсутствующая линия «Усиленное изменение» → «Ученик Изменения»: общий `ownedPerkRequirement` передаёт Framework graph metadata. Framework строит связи по requirement.graph; одного tree.parent недостаточно. Existing check/funding и требования получения не изменены.
- Правило всегда отображать perk dependencies линиями записано в AGENTS.md и DESIGN/UI. Обновлён CURRENT_WORK. Balance/config, RU/EN и save schema без изменений.
- `IMPLEMENTED`; синтаксис LuaJIT и структура graph проверены; игровая отрисовка — `UNTESTED`.

## 2026-09-26 — Intermittent Mage Armor particles recovery

- `KNOWN ISSUE`: пользователь сообщил, что частицы обычно видны, но иногда не появляются. Точный игровой trigger не установлен; лог не содержит подтверждённой ошибки Mage Armor VFX (ошибки DelayedAction относятся к settings UI).
- `IMPLEMENTED`: устранён stale-cache path в `casting_vfx.lua`: прежний ранний return по неизменному MagicEffect ID мешал восстановить удалённый движком визуал. Теперь используется private VFX ID, отдельный от MagicEffect, и idempotent addVfx на update; OpenMW deduplicates существующий ID без перезапуска, исчезнувший VFX создаётся снова.
- Expiry/rank switch/load/inactive снимают private VFX; cleanup удаляет также legacy IDs. Preparation stop не снимает броню. Модель, баланс, длительности, перки, локализация и save schema не менялись.
- `tools/test_mage_armor_vfx.lua`: LuaJIT mocked checks прошли для engine reset при том же ранге, deduplication, rank switch, временной недоступности animation, preparation stop, load/inactive и expiry. Фактическое устранение intermittent issue в OpenMW — `UNTESTED`, ожидает подтверждения пользователя.

## 2026-09-26 — Shorter Mage Armor and Empowered Alteration

- `DECIDED` / `IMPLEMENTED`: пользователь выбрал базовые длительности 60/60/10 с и усиление ×2 длительности за ×1.5 магии, как в нашем Колдовстве. Сохранён существующий рост через mastery; AR 40/80/120, DR III 50% и базовая стоимость не изменены.
- Новый перк `requiem.alteration.empowered_casting`: Изменение 25 + ученик + обычное очко; существующие funding/save/reset/onAdd/onRemove/isActive и constellation интегрированы. Полноценный Ready Magic усиленный при наличии перка, Quick Cast обычный.
- LOAD регистрирует обычные и усиленные варианты (606); caster выбирает правильный ID, заменяет прежние обычные/усиленные эффекты и оплачивает исходный spell. Mastery и empowerment независимы: без matching mastery усиление удваивает базовую длительность. Оба компонента III имеют одинаковое время, их magnitude не меняется.
- MWE показывает усиленную длительность при наличии перка; новые RU/EN строки. Старые record IDs сохранены; новая миграция не нужна. Активные casts не перерассчитываются вручную; сохранение/загрузка в игре не проверены.
- LuaJIT: syntax, все LOAD records, gates, no-mastery empowerment, rounding/clamp, AR/DR lifetime и фактический изолированный release прошли. Проверены замена legacy/boosted IDs, сохранение сторонних эффектов, стоимость ×1/×1.5 и отсутствие повторного списания reservation. Воспроизводимый harness: `tools/test_mage_armor_duration.lua`. В игре perk acquisition/Ready/Quick/UI/save остаются `UNTESTED`.

## 2026-09-26 — Mage Armor duration scaling through mastery

- `DECIDED` / `IMPLEMENTED`: запрос на аналог duration scaling Колдовства применён к существующим перкам мастерства Изменения (без отдельного perk gate; рабочая трактовка выделенного примера). Matching rank only; +1/2/3/4/5% за пункт базового навыка, без сложения ступеней. Новый config `perks.alteration.durationPercentPerSkillByRank`; базовые длительности, AR, DR и стоимость не менялись.
- Общая арифметика вынесена в `ranked_duration.lua`; прежние расчёты Колдовства сохранены. `mage_armor_duration.lua` связывает catalog rank, matching perk, UI preview и hidden LOAD records. Зарегистрированы 303 варианта длительности; III сохраняет одинаковую длительность AR и 50% DR.
- Player direct executor выбирает вариант при выпуске и распознаёт старые/новые IDs для exclusive replacement. Стоимость оплачивается по исходному заклинанию. MWE показывает актуальное время, базовый AR и DR; обновлены RU/EN описания mastery perks. NPC/native сторонние paths не расширялись.
- Сохранения: ID существующих заклинаний/эффектов не менялись, миграция не нужна; текущие casts сохраняют остаток времени, новые получают расчёт на момент выпуска.
- Проверки LuaJIT: syntax изменённых Lua, gates/no-perk/wrong-rank, clamp/rounding, все 303 LOAD records, равенство длительности AR/DR III, сравнение Conjuration до/после на пяти рангах и навыках −1…110 прошли. В игре casting/UI/save lifecycle — `UNTESTED`.

## 2026-09-26 — Mage Armor visual accepted

- Пользователь подтвердил работу магической брони после удаления овальной оболочки. Новый визуал отмечен `TESTED`; числовые механики и полный lifecycle этим подтверждением отдельно не проверены. Обновлены CURRENT_WORK и MAGIC; код и баланс не менялись.

## 2026-09-26 — Mage Armor particles without the oval shell

- `DECIDED`: по запросу пользователя убрать фиолетовый овал вокруг игрока и сохранить небольшие светлые частицы. Референс: OpenMW `screenshot000.png`, 2026-09-26 14:01; снимок подтверждает появление прежнего Shield VFX, но не полный lifecycle.
- `IMPLEMENTED`: отдельная модель `meshes/requiem/mage_armor_particles.nif`, полученная из vanilla `e/magic_hit_s.nif`: у единственного `NiTriShape` `Tri GeoSphere01` установлен hidden flag. Все particle blocks сохранены побайтово. Воспроизводимый генератор `tools/build_mage_armor_vfx.py` проверяет SHA-256 исходника; текстуры берутся из базовой игры.
- Existing player VFX path использует `pureBonuses.mageArmorVisual.model`; обычный Shield и другие заклинания не заменены. Числовой баланс, локализации и save schema не менялись.
- Проверки: OpenMW `niftest` прочитал модель без ошибок; binary diff — только один байт flags; LuaJIT lifecycle harness прошёл с новым model path. Вид новой модели в игре и интеграционный lifecycle — `UNTESTED`.

## 2026-09-26 — Mage Armor actor VFX

- `IMPLEMENTED`: исправлен отсутствующий VFX Mage Armor I–III на игроке. Прямой `activeSpells:add` не запускает VFX; существующий `casting_vfx.lua` теперь отображает зацикленный `hitStatic` активного armor MagicEffect, унаследованный от Shield, с его particle texture. STAT разрешается в путь модели.
- Визуал следует фактической magnitude: переключение ранга, окончание и dispel снимают прежний VFX; load/inactive сбрасывают локальное состояние для восстановления. Preparation/release cleanup не снимает действующую броню. Используется ID MagicEffect для дополнительного engine cleanup.
- Баланс, стоимость, длительность, AR, отдельный physical DR III, RU/EN и формат сохранений не изменены. Исправление ограничено player path.
- Проверки: LuaJIT из установленного OpenMW — syntax и изолированный mocked lifecycle (нет брони, появление, отсутствие дублей, preparation stop, смена ранга, восстановление, expiry/dispel) прошли. Реальный рендеринг, загрузка сохранения и обычный/quick cast в игре — `UNTESTED`.

## 2026-09-26 — Earlier legacy/debug profile opening

- По запросу пользователя исправлена задержка legacy/debug Character Profile: вместо 90 idle-проверок (~45 секунд) обработчик отсчитывает секунды обычного игрового режима каждый update. Новое developer-facing значение `chargen.profileOpenDelaySeconds = 1.0`; idle polling состояния остаётся `0.50` секунды, поэтому открытие ожидается примерно через 1–1.5 секунды безопасного gameplay.
- Другое открытое окно сбрасывает ожидание даже между idle-проверками; пауза не продвигает таймер. Сохранены gates завершения chargen и подтверждения профиля, отсутствие повторного открытия и существующий native/post-chargen UI flow. Клавиша перков не менялась; сохранения и схема данных не изменены.
- Проверки: синтаксис обоих изменённых Lua-файлов проверен встроенным LuaJIT OpenMW; изолированный фактический `onUpdate` открыл профиль через 1.014–1.100 секунды при 20/30/60/144 FPS. Прошли проверки паузы, краткого открытия другого окна между polls, confirmed/unfinished gates, отсутствия повторного открытия и configurable delay; тяжёлый state polling не стал покадровым.
- `IMPLEMENTED`; интеграционная проверка UI в игре, debug-start, миграции сохранений и клавиши перков после подтверждения остаётся `UNTESTED`. Обновлены CURRENT_WORK, UI design и KNOWN_ISSUES; известная проблема до runtime-подтверждения не закрыта.

## 2026-09-26 — Debug profile delay / perk hotkey diagnosis

- Только диагностика и документация: игровой код не изменён. Пользователь подтвердил, что `luaperks menu` открывает окно, тогда как `I.RequiemLeveling.getState().classProfileConfirmed` возвращает `false`; этот flag блокирует dedicated hotkey.
- Статически выявлено несоответствие в legacy/debug profile: `SAFE_GAMEPLAY_FRAMES = 90` отсчитывается после idle throttle `IDLE_PROFILE_POLL_SECONDS = 0.50`, что даёт около 45 секунд активной игры вместо 90 последовательных кадров. Пользователь наблюдал задержку около минуты. Точная длительность не подтверждена логом: запись открытия профиля отсутствует.
- Обновлены CURRENT_WORK и KNOWN_ISSUES. Изменений дизайна нет; исправление и его runtime-проверка ещё не выполнены, статус `TESTED` исправлению не присваивается.

## 2026-09-26 — I5 accepted and remaining audit work recorded

- По явному решению пользователя текущая общая Medium/Heavy crafting branch и отдельная Light branch приняты как правильные. Прежнее требование разделения Medium/Heavy заменено; I5 — `RESOLVED`, `DECIDED` + `IMPLEMENTED`, без нового `TESTED`.
- I8–I11 отмечены как `TODO / NEEDS COMPLETION`: начисление XP, continuous / quick casting, alchemy mutations / apparatus и bound charges / Mystic Disruption ещё нужно доделать и проверить.
- Область будущей проверки I8 расширена на всю систему начисления опыта, все навыки и источники XP. Запрет Smithing XP от smelting остаётся `FINAL`; найденный путь начисления остаётся `POSSIBLE REGRESSION`, без утверждения об ошибках во всех остальных путях.
- Согласованы DESIGN-файлы, audit summaries, CURRENT_WORK и KNOWN_ISSUES. Только документация: игровой код не изменялся, исправления и runtime-тесты не выполнялись.

## 2026-09-26 — I6 Adamantium agreement aligned with implementation

- По явному решению пользователя текущая реализация Adamantium принята как правильная: crafting/tempering требуют Complex Metals (`requiem.smithing.dwemer`), отдельного Adamantium perk нет. Прежнее соглашение Fundamentals + high skill заменено.
- Документированы различия gates: crafting требует knowledge `adamantium_smithing` и Armorer 75/80/85; tempering использует общие ступени качества без отдельного Adamantium gate 75. Сохранены исключения для платных NPC services.
- I6 закрыт как `RESOLVED` после статической проверки путей в `a448627` и согласования дизайна: `DECIDED` + `IMPLEMENTED`, runtime `UNTESTED`. Обновлены Crafting, audit summaries, CURRENT_WORK и KNOWN_ISSUES.
- Только документация: игровой код, I5, I8 и остальные audit items не изменены; новый статус `TESTED` не присваивался.

## 2026-09-26 — Documentation reconciliation after manual review

- Согласованы канонические документы с актуальными решениями пользователя: OOC Magicka/Stamina ×2, armor skill только как scaling input явно полученного perk/effect, configurable class baseline 3 Major + 1 Minor и отдельные gates perk acquisition / recipe knowledge.
- Willpower → обычный Resist Magicka зафиксирован как `FINAL` + `IMPLEMENTED`; Intelligence может участвовать в стартовой Max Magicka, но после создания персонажа не увеличивает её и в обычном gameplay scaling влияет только на Spell Cost Reduction.
- D1, I1, I2, I3, I4 и I7 закрыты на уровне документации / design status. I6 сужен до `NEEDS IMPLEMENTATION-PATH VERIFICATION` для намеренного Adamantium gate Fundamentals + required high Smithing skill.
- Запрет Smithing XP от smelting подтверждён как `FINAL`; I8 сохранён как `POSSIBLE REGRESSION / needs runtime or code-path fix`. I5 и остальные unresolved audit items не изменены.
- Обновлены audit summaries, CURRENT_WORK и KNOWN_ISSUES. Только documentation reconciliation: игровой код не изменялся, runtime-тесты не выполнялись, новый статус `TESTED` не присваивался.

## 2026-09-27 — Levitation sound and intermittent Flight report

- `IMPLEMENTED / game UNTESTED`: the user reports intermittent presentation and missing audio. Inspected latest `openmw.log` (13:56:54–13:57:49): Flight and Requiem scripts loaded, no Lua exception, but no Levitation/channel diagnostic events. Requiem master debug gate suppresses those events; log does not establish the intermittent failure's cause. Missing Flight localization / animation bone warnings are not proof of that cause.
- Confirmed code defect: catalog concentration had VFX/noise but no audible sound call. Declarative `channel.audio` now plays `alteration cast` once as a loop, volume 0.55, pitch 1.0, and owns it through the existing maintained provider. All normal stop paths (release/depletion/interruption/replace/load/inactive) stop it. No per-frame replay, native cast or additional spell-noise pulse. Sound API errors are isolated and debug logged.
- Flight presence is refreshed on every compatible cast; retain cached presence while awaiting the reply, reset on load/init. An initial negative probe no longer determines compatibility for the entire session. This is defensive hardening, not a confirmed explanation of the reported intermittency. Presence replies and audio start results use existing debug logging.
- Tests: Levitation provider audio ownership/each exit/replacement/no frame replay/audio failure; Flight initial negative → later positive and repeated casts/cached delegation passed with mocked OpenMW APIs. Runtime rendering/audio/intermittency still UNTESTED. Next reproduction should enable Settings → Requiem → Отладочные логи Requiem, and distinguish failed flight from absent flight animation/particles.
- No gameplay balance, localization, save schema, potion/ingredient/scroll or third-party bundle changes.

## 2026-09-27 — Levitation preparation and moving-cast animation

- Latest user instruction supersedes the preceding sustained-audio decision: **preparation sound only; silent concentration**. Removed channel.audio and provider-owned looping audio. Existing controller preparedWindupAudio supplies the preparation cue and stops it on activation/cancellation.
- `IMPLEMENTED / runtime UNTESTED`: channel profiles can now use existing `prepareTime`, with optional `preparationAnimationProfile`. Levitation TEST value = 0.5 s, preparation profile = default (timed quickbuff); active profile remains levitation. Shared Quick/Ready controller holds one pending preparation, blocks a second owner, then starts the maintained provider only after elapsed preparation time. Native Levitate, upkeep and start-noise begin at activation, not at button-down. Empowerment remains disabled.
- Early release, selection change, inability to move, preparation animation interruption, reset/load/inactive and disabling casting cancel pending preparation/audio/VFX without applying Levitate. Once active, existing release/depletion/interrupt cleanup remains in charge. No native/OSSC second cast. Legacy unprofiled channels retain their existing immediate behavior.
- Moving-cast diagnosis from Flight 0.71 source: its native-effect poll runs every 0.1 s; a land locomotion animation already started before that poll need not receive a fresh animation event. Compatibility now re-dispatches a still-active walk/run group once through AnimationController after 0.15 s of delegated pose. Flight's registered handler selects the replacement; Requiem does not copy its maps or implement flight animation/physics. Idle/already-flying groups are not replayed. Camera transitions re-arm the one-shot refresh. `channelAnimation.flightAnimatedRefreshSeconds=0.15` is a compatibility timing constant, not balance.
- Mocked tests pass for Quick/Ready 0.5 s preparation, no premature effect, early release/selection/death/animation cancellation, no sustain audio, existing owner/depletion cleanup, and moving walk/run re-dispatch once after modeled Flight poll. Actual animation while moving is still UNTESTED; this addresses a code-level missed-event path, not a visually confirmed fix.
- No changes to upkeep 2/10, grace 3 s, speed scaling, potions/ingredients/scrolls, RU/EN text, save format, or third-party mod files. Restart OpenMW for Lua changes; test stationary and moving Quick/Ready casts, release before/after preparation, and first↔third person.

- Follow-up verification: prepared channel passes its completed-preparation state to the existing animation controller; first-person/mod fallback enters hold directly, including camera transitions, without a second windup. Levitation/Flight, Knock and Mage Armor mocked regressions passed; all 294 Lua files parse and `git diff --check` passes. Runtime remains UNTESTED.

## 2026-09-27 — Levitation log review, LowerBody correction, compact tooltip

- Inspected latest `openmw.log`: session 14:18:02–14:18:30 has attached Flight probe but **no Levitation START/COMBAT_ENTER/COMBAT_DRAIN/STOP events**. Old `_openmw.log` dates to August 27. Therefore the user's prior combat-use episode cannot be verified from retained logs; do not mark combat upkeep TESTED. Existing mocked provider tests again verify base 2/s → 10/s after 3s grace, shared modifiers and FPS independence. No drain/balance changes.
- User confirms moving-cast animation is still wrong (`KNOWN ISSUE`). Found a concrete defect in our one-shot re-dispatch: getActiveGroup(self, 0) was copied from Flight's source, but installed OpenMW API documents BONE_GROUP.LowerBody=1. Changed our query to the named enum, added skipped-query diagnostics. Test now uses real enum values and rejects zero; it previously ignored the argument and missed this defect. External Flight script remains unmodified; its own zero-index queries may still be a compatibility limitation. Actual resolution remains UNTESTED.
- Latest screenshot `screenshot001.png` (Sep 27 14:18) confirms tooltip horizontal overflow: custom long text rows have no wrap. RU/EN Levitation description and mechanics now each have three explicit short lines (at most 65 characters), avoiding a new UI subsystem or reliance on unsupported wrapping properties. Retain hold, concentration/no empowerment, higher combat upkeep, skill scaling, current speed and grace. Existing school/rank/upkeep rows unchanged. Game sizing after fix UNTESTED.
- Files: channel_animation_player.lua, test_flight_animated_compat.lua, l10n/Requiem/{ru,en}.yaml, current/changelog/design/handoff docs. Levitation and Flight mocked suites passed; localized line lengths/key uniqueness checked. No potions/scrolls, save schema, gameplay balance or third-party file changes.
- Next: restart OpenMW; cast while walking/running and inspect lower-body animation; check tooltip. Reproduce OOC→combat while holding >3s with debug enabled and inspect the log before starting another game session (which replaces openmw.log).

## 2026-09-27 — Combat runtime evidence / Flight movement priority

- Latest user log now contains real casts. 14:28:03.410 COMBAT_ENTER, 14:28:06.406 COMBAT_DRAIN=10.000/s, 14:28:06.709 COMBAT_EXIT=2.000/s. 14:28:09.930 and later casts start combat=true, drain=10.000/s. Runtime log confirms rate selection, approximately 3s grace and return to OOC; it did not previously record accumulated deductions. Threat flickered around initial contact, explaining short expensive windows; no combat detector/grace changes made.
- Added STOP spent=... grossUpkeep=true, accumulating the provider's actual deductions, including partial final depletion. This excludes regeneration and other consumers; no per-frame logging and existing debug gate retained. Mocked checks verify 20.000 total across OOC/grace/combat and 0.100 on depletion, resetting each cast.
- User still sees walking legs. Logs show repeated REFRESH group=walkforward ok=true: the dispatch succeeds. Found omitted animation priority (API defaults to Default=0 vs Movement=5), and replay had only one extra loop. Replay now uses named Movement priority and preserves the source loop count. Only when a handler marks options.skip=true after replacement does our adapter cancel the old ground loop. Log now includes source/intercepted/active instead of presenting pcall success as animation success. No copied animation map, scripted priority or foreign flight-group cancellation.
- Tests: mocked engine priority arbitration plus actual switchAnimation and maps loaded read-only from supplied Flight 0.71 via optional REQUIEM_FLIGHT_SOURCE; reproduces old successful-but-hidden Default-priority dispatch, new dispatch selects flywalkforward. Levitation/provider accounting tests passed; 294 Lua files parse and diff check clean. In-game animation fix remains UNTESTED; log-observed combat rate transition is verified, not a blanket TESTED claim for Levitation.
- No balance/config/records/save format/third-party/potion/scroll changes. Next: restart and repeat moving cast, inspect intercepted=true and active=fly... (or mod-selected replacement), then STOP spent for a held combat cast. No need to enable extra logging: supplied session already has debug traces.

## 2026-09-27 — User acceptance: Levitation follow-up

- User explicitly confirmed “все ок” after the movement-priority correction and combat-log verification. Status: TESTED / user-confirmed for the reported flight-animation issue; current follow-up accepted, no remaining blocker reported.
- Combat rate transitions were independently observed in the preceding runtime log (2/s OOC, 10/s combat, approximately 3s grace). User acceptance does not imply every original manual test case was executed; full save/load, all race/mod configurations and resource edge cases retain their prior verification status.
- No code, balance, configuration or save changes in this acceptance update.

## 2026-09-27 — Water Breathing / Водное дыхание

- DECIDED / IMPLEMENTED, game UNTESTED: one Apprentice Alteration catalog spell `requiem_alt_water_breathing`. Native `waterbreathing` modifier is owned only during concentration; no custom oxygen/breath/drowning logic, no fixed duration, no separate perk. Reuses existing school/rank/mastery and cost metadata; no new rank gate replaces existing project rules.
- TEST / NOT FINAL profile: prepareTime=2.0 s, upkeepPerSecond=3, requireSpellStance=true, quickCast.enabled=false, empowered.enabled=false. Existing casting controller preparation → RequiemDetectChannel provider → RequiemChannelAnimation; timed default pose, preparation-only sound, held pose without second windup/native/OSSC cast. No reservation/startup/refund or Magicka drain during preparation.
- Shared provider supports flat upkeep as an alternative to combat upkeep; this branch does not query combat state. Gross deduction = getChannelCost(spell,3)*dt = 3*mastery*Intelligence*armor*BattleMage*other explicit cost modifiers*dt, without per-frame rounding/minimum. Matching Apprentice mastery alone yields 1.35/s (×0.45). Regeneration remains independent.
- Quick opt-out checked before channel routing in Requiem; native OSSC action gets a selective action filter for opted-out profiles. Ready casting and provider require Spell stance; switching to weapon cancels pending/active channel. Existing single-owner and stop callbacks preserve exclusivity. Early release, selection/death/animation interruption/reset/inactive/load/depletion clean up. Remove only owned +1 waterbreathing, preserving racial/item/other sources.
- Noise emits once on successful activation. Existing maintained channels award no XP; preserve that policy rather than add per-frame/start XP. PREPARE_START and cancellation diagnostics plus START/STOP/spent use existing debug gate; no per-tick log spam.
- LOAD concentration registration reused unchanged: inert no-duration selector, not native timed buff. MWE flat-upkeep preview shows Apprentice, preparation, no Quick/Empowered, free preparation and hands occupied. Short RU/EN multiline description. Existing catalog bootstrap now grants eight Alteration spells, skill100, +1000 Max Magicka/refill, current8 test perk points; no Conjuration/NPC fixtures restored.
- Tests passed: actual provider/controller mocked preparation/release/stance/death/selection/animation/zero/load/inactive; external native effect preservation; FPS-independent 3/s without combat API calls; Requiem/OSSC Quick rejection; real cost API Apprentice1.35/s; LOAD/MWE and eight-spell bootstrap. Levitation/Flight (including actual external handler), Knock and Mage Armor regressions pass; 294 Lua files parse; diff check passes. Underwater air/drowning and real UI/input remain UNTESTED.
- Scope: no potions, ingredients, scrolls, enchanted items, vanilla effects or oxygen UI altered. No save schema migration; restart for new LOAD spell. Native provider save cleanup already records effectId/applied contribution.

## 2026-09-27 — Continuous preparation-to-channel presentation

- User reported a second cast-like stage and two sounds. Runtime log confirms timed quickbuff reaches ready at 15:24:49.453, then old handoff stops VFX/animation and restarts quickbuff HOLD at 15:24:49.454. This is a presentation restart, not a second native spell.
- IMPLEMENTED / runtime UNTESTED: successful preparation now stops only preparation audio and transfers existing pose/particles to the provider. Same-profile animation start adopts current timed windup/hold; no cancel/replay. Provider adopts/reasserts only hand VFX without another castStatic. Failed activation and early cancellation still clear all presentation; different-profile Levitation keeps its Flight delegation.
- Concentration preparation explicitly uses one-shot school audio (no repeated loop during 2s). Other prepared spells retain prior audio behavior. No new sustain or activation sound. Exact cause of both perceived sounds was not separately acoustically measured; the confirmed presentation restart and looping preparation cue are both removed.
- Tests: actual controller keeps preparation presentation on activation; actual animation same-profile adoption makes no play/cancel calls; VFX adoption does not replay castStatic; actual audio options loop=false for concentration, unchanged default for other spells. Water Breathing/Levitation/Flight/Knock suites pass, 294 Lua files parse, diff clean. In-game sound/continuity still UNTESTED.
- No timing/upkeep/balance/save/record changes. Restart and compare one uninterrupted2s preparation → silent sustain; early release/failed activation still cancel safely.

## 2026-09-27 — Water Breathing presentation accepted

- User confirmed “ок давай считать что все хорошо” after the preparation-to-channel continuity and one-shot preparation sound fix. Current follow-up accepted; presentation transition/audio marked TESTED / user-confirmed.
- This confirmation does not establish completion of every underwater, save/load, race/source or resource edge-case test in the original manual matrix. Those retain their prior verification status.
- Documentation-only update; no code, balance, configuration or save changes. No remaining blocker reported for this follow-up.

## 2026-09-27 — Water Walking / Хождение по воде

- DECIDED / IMPLEMENTED, runtime UNTESTED: one `requiem_alt_water_walking`, Apprentice Alteration concentration. Native owned +1 `waterwalking`, only while held. No duration, special preparation, custom surface/physics, teleport or separate perk. Reuses existing school/rank/mastery metadata and existing framework rules.
- Profile: default channel animation, Spell stance required, Quick and Empowered disabled. No prepareTime override: existing immediate channel start applies effect, ordinary0.34s channel windup continues into hold. Immediate profiled channel plays existing school start audio once (no sustain loop); owner-stop callback clears preparation/start audio. No native/OSSC second cast. Existing Water Breathing/Levitation preparation unchanged.
- TEST / NOT FINAL: outOfCombatDrainPerSecond=1, combatDrainPerSecond=5, combatGraceSeconds=0. Existing RequiemThreat.isInCombat() or isEngineCombat() determines combat, identical to Levitation; no independent detector. Switching is immediate on current update. Shared upkeepWindow reports COMBAT_DRAIN for zero-grace entry (numerical allocation already immediate); no new grace behavior for Levitation.
- Gross cost = (1*oocSeconds + 5*combatSeconds) * matching mastery * Intelligence * armor * BattleMage * other explicit modifiers, via getChannelCost/raw cost. No per-frame rounding/minimum; Apprentice mastery alone gives0.45/2.25 per second. Regen remains independent. START/transition/STOP spent logging reused, no per-tick spam.
- Shared controller/provider guards reject both Quick paths and non-Spell stance, stop on weapon/selection/death/animation interruption/release/depletion/reset/inactive/load and enforce one owner. Only owned native contribution removed; item/racial/other sources preserved. Movement and camera input remain unchanged; engine handles sinking/swimming after release. No per-frame or new channel XP; one noise event at activation.
- RU/EN short multiline tooltip shows Apprentice, concentration, no Quick/Empowered, hands occupied and dynamic OOC/combat rates. Profile mechanicsKey avoids Levitation speed/grace wording; native fixed duration hidden. Existing LOAD concentration registration and bootstrap reused: now nine Alteration spells,100skill,+1000maxMagicka/refill,current8testperkpoints; no legacy fixtures.
- Tests passed: real controller/provider under mocked APIs, immediate start, FPS-independent1/5 and zero grace, active-combat start, all cleanup paths, other-source preservation, Quick/OSSC opt-out and ownership, LOAD/MWE, actual cost API0.45/2.25, nine-spell bootstrap; Levitation/Water Breathing/Flight/Knock/Mage Armor regressions,294Lua syntax,diff. Real movement/surface/swimming and UI/audio remain UNTESTED.
- No potions/ingredients/scrolls/enchantments/vanilla NPC spells or third-party changes. No save format migration; restart OpenMW for new LOAD record. Manual next: walking/back/strafe/camera, cast while swimming, release above water, combat transition, depleted Magicka and weapon switch.

## 2026-09-27 — Water Walking preparation / swimming restriction

- Latest user instruction supersedes immediate activation: effect must wait until preparation animation finishes; spell must not work underwater. IMPLEMENTED / runtime UNTESTED.
- Profile prepareWithChannelWindup=true resolves duration from shared channelAnimation.windupSeconds (currently0.34s), not a separate2s delay. waitForPreparedAnimation=true additionally gates activation on existing animation.isPrepared/hold; elapsed time alone is insufficient. Missing/interrupted animation cannot activate it. Preparation is free, early release cancels; existing pose/VFX handoff preserved.
- Native Actor.isSwimming provides environment restriction via channel.forbidSwimming=true. This intentionally rejects both submerged swimming and surface swimming, while surface walking remains allowed. Shared provider canStart is checked before preparation and during it, again before native effect application, and throughout upkeep. Entering swimming cancels the owned effect; unrelated native sources remain untouched. No water-height/oxygen/physics heuristics added.
- RU/EN rejection message and tooltip explicitly explain swimming/underwater restriction. No upkeep/grace/rank/empowerment/Quick changes.
- Mocked tests cover delayed animation-ready after timer, no effect/cost before ready, early release, underwater/direct-route rejection, immersion during preparation/active, preservation of other sources. Full channel/Knock suites pass,294Lua syntax/diff pass. Engine shoreline/submersion behavior still requires real game verification.

## 2026-09-27 — Surface swimming allowed; submersion approximation

- Latest user clarification supersedes the broad swimming ban. Surface swimming is allowed; deeper submersion is denied at preparation/start/upkeep. User asked to use breath-holding state. Inspected installed0.51 Lua docs: no breath timer/isSubmerged binding; isSwimming alone cannot distinguish these states.
- Engine source research: drowning uses World::isSubmerged independent of Water Breathing, then separately checks the breathing effect. isSubmerged tests feetZ +2*physicsRenderingHalfExtents.z/fSwimHeightScale < waterLevel. Lua also lacks those exact physics rendering extents. Camera tracking varies by view; pathfinding bounds can be a default exterior size, so neither is an exact substitute.
- IMPLEMENTED / runtime UNTESTED fallback: channel.forbidSubmerged replaces forbidSwimming. In wet cells with native swimming state, use actor:getBoundingBox().halfSize.z*2 as approximate height and existing fSwimHeightScale in the engine-style threshold. This is NOT the native breath flag and NOT guaranteed to match the oxygen bar boundary: render bounds can depend on model/pose/equipment. No camera or breathing-effect dependency, no breath timer/physics changes. Invalid bounds deny with localized retry message rather than label unknown state as submerged.
- RU/EN tooltip and rejection now permit surface swimming and prohibit underwater use. Preparation, upkeep and cleanup unchanged. Tests verify surface allowance, deeper immersion stop, another Water Breathing source not bypassing restriction, dry cell, boundary/scaled geometry; existing channel suites,294Lua parse,diff pass. Exact engine boundary and swimming-to-surface behavior need in-game validation.
- Sources: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/actors.cpp (updateDrowning); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/worldimp.cpp (isSubmerged/isSwimming/getPathfindingAgentBounds); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp (getBoundingBox). Upstream implementation inspected as reference, not claimed to be an exact revision match for installed build.

## 2026-09-27 — Permissive Water Walking depth limit

- DECIDED / IMPLEMENTED, runtime UNTESTED: user reports surface swimming still rejected and explicitly allows shallow underwater casting. This supersedes strict submersion/breath-boundary rules above.
- Replace pose-dependent bounding-height approximation with max(0, cell.waterLevel - actor.position.z). Allow depth <= channel.maxWaterDepth=256 world units (feet/origin depth, TEST / NOT FINAL); block deeper water. No swimming, camera, bounding-box, oxygen or Water Breathing dependency. This intentionally tolerates a small native rise near the surface, while denying activation from deep water.
- Existing canStart guards cover preparation, activation and upkeep. Missing water data in a wet cell rejects safely; dry cells remain allowed. Initial preparation rejection logs depth/limit under the debug gate; no per-frame logging. Active depth exit removes only the owned effect with reason=water-depth.
- Preparation still waits for shared windup and animation readiness. Upkeep1/5, combat grace0, ranks, ownership and Quick/Empowered restrictions unchanged. RU/EN messages and mechanics text now explain shallow allowance.
- Checks passed: real controller/provider with mocked OpenMW APIs, surface120/shallow200/exact256 allowance, deeper-than-limit rejection, deep entry during preparation/upkeep, invalid water data, source preservation; channel/Knock/Flight regressions,294Lua syntax and diff check. No real game test performed. No potion/scroll/item/physics or save-format changes.
- Next: restart OpenMW; try surface swimming and a shallow dive, then a deep dive. Confirm preparation completes before support, deep cast rejects, release sinks normally. If surface still rejects, inspect PREPARE_REJECT depth/limit and calibrate the single developer-config threshold.

## 2026-09-27 — Water Walking depth fix accepted

- User replied “отлично” after the permissive depth fix. TESTED / user-confirmed for the reported surface-swimming casting issue; current fix accepted.
- This confirmation does not establish that every deep-water boundary, character scale, interruption or save/load case was tested. Those retain their previous verification status.
- Documentation-only status update. No code, design, balance or save changes; maxWaterDepth=256 remains TEST / NOT FINAL. No remaining blocker reported for this follow-up.

## 2026-09-27 — Slowfall and one-charge Jump

- DECIDED / IMPLEMENTED, runtime UNTESTED: Slowfall Novice concentration (Quick yes, Empowered no); Jump Apprentice one-shot charge (Quick/Empowered yes, existing Alteration perk). Shared catalog/ranks/costs/casting/animations/MWE/noise/XP; no parallel channel system or flight physics.
- TEST config: Slowfall native magnitude10, flat2Magicka/s; Jump cost30, preparation.30s, lifetime15s, height multiplier1.5..2.5 linearly across baseAlteration25..100, clamped. Empowered increases bonus above1 by1.5: max3.25 height; shared Magicka1.5x. Native jump magnitude calculated by inverting the existing engine impulse formula; no movement input/position/velocity writes or hidden protection.
- Jump has one replaceable charge, consumed by native Acrobatics_Jump notification, not a button edge/fall event. Paused menus do not expire it; death/load/inactive clear it. Native owned Jump modifier is excluded from Requiem fall-safe distance, and removed without touching foreign effects. Noise/XP once on cast; no extra XP on jump. Slowfall follows existing channels' no-XP policy and source-safe cleanup.
- Fall resolver keeps ordinary height-based damage. Only observed airborne Slowfall descent over.10s caps stored effective drop to v²/(2g), with native gravity conversion in config. No ground-contact sample/no automatic effect immunity; fast descent can still hurt and early release accumulates new drop. This is average Z/time telemetry, not an exposed physics velocity; late activation remains conservative.
- Existing starter now grants11Alteration spells;100skill,+1000maxMagicka/refill,8perkpoints unchanged; no old fixtures. RU/EN tooltips explain Quick/Empowered, charge timeout/height and concentration upkeep without false vanilla duration.
- Automated checks passed: new charge/fall/pair mock suite, actual Quick channel/cost/LOAD/MWE/noise/bootstrap coverage and previous channel/Knock/Flight/Mage Armor regressions;297Lua parse, RU/EN YAML parse and diff check. Native flight/jump/landing and presentation still require game tests. No potions/scrolls/items/ingredients/NPC spell lists changed. Restart for new records/script; pending charge clears on load, no save migration command.
- Full formulas, changed files, engine references, known limits and manual matrix: [CHAT_HANDOFF_JUMP_SLOWFALL.md](../CHAT_HANDOFF_JUMP_SLOWFALL.md).

## 2026-09-27 — Jump / Slowfall accepted

- User confirmed “все ок” after implementation and the requested game check. Current Jump / Slowfall implementation accepted: TESTED / user-confirmed for the reported gameplay check.
- This is not confirmation that every case in the manual matrix was exercised. Detailed boundary, movement-lock, late-activation and save/load cases retain their prior verification status unless separately confirmed.
- Documentation-only status update; no code, design, save or balance changes. All provisional values remain TEST / NOT FINAL. No new blocker reported.

## 2026-09-27 — Unified Armor / Block charge mass and Stability

- DECIDED / IMPLEMENTED; runtime UNTESTED. Existing impact_model now owns chargeMass/calculateChargeKnockdown/formatChargeBreakdown for both natisk abilities. Physical mass = existing body-bounds mass + raw equipped non-shield armor; never EAW, AR, capacity or inventory load. Shields excluded from body rush and target mass; Shield Charge adds actual CarriedLeft shield raw weight once and multiplies attacker mass by1.25 (TEST / NOT FINAL).
- Shared preserved curve: massChance=clamp(45*(attackerEffectiveMass/targetMass)^1.5,0,95)%; final=massChance*(1-existing Impact Resistance), clamped0..100. No minimum. Shield's old hard body-size KD gate retained; its old special100%-resistance probability and extra special-melee modifiers are superseded for charge only. Ordinary Impact Resistance/stagger/special-melee implementations unchanged.
- Separate activation/momentum/contact/cooldowns/resource/animation systems retained. Both victim paths reuse existing BullRushImpact/hit reaction, real masses and source/chance breakdown; failed roll remains stagger with Fatigue floor. Armor backfire logic remains tied to failed final roll. No coordinate impulse.
- RU/EN perk and Stability descriptions updated without numeric UI changes. No Feather/Burden, EAW mechanics or ordinary melee changes. No save migration; restart Lua.
- Mock tests pass: shared resolver, actual armor EAW/movement, actual controller/victim paths, missing shield, hard gate, cap/no-min and raw mass. Same attacker/target:156.4body vs214.25shield effective mass =>25.8294% vs41.4134%. EAW96.4→48.2 changes land penalty20→14.46%, not mass/chance/IR. Prior/current IR, ordinary normal/power stagger and special melee results identical.298Lua parse, YAML and diff checks pass. No game test performed.
- Full changed files, formulas, migration, limitations and manual matrix: [charge handoff](../CHAT_HANDOFF_CHARGE_MASS.md).

## 2026-09-27 — Charge testing equipment and skills

- User requested a full iron armor set with shield and Armor/Block100. IMPLEMENTED in existing Alteration test bootstrap; runtime UNTESTED.
- chargeTest developer config enables9iron items (cuirass, boots, greaves, helmet, two pauldrons, two gauntlets, shield) and armor/block100. Global starter adds only missing items; no duplicates on reload, no automatic equipment replacement. Player starter uses RequiemLeveling.debugSetSkillBase for canonical skills and waits for the API.
- Existing Alteration spells/skill/Magicka/perk-point setup retained. No automatic perk purchase or new combat fixture. Restart/load a game to receive items and skill setup; no save migration.

## 2026-09-27 — Equal short charge windup

- DECIDED / IMPLEMENTED by explicit user request: both Armor Bull Rush and Block Shield Charge require0.35s momentum. Armor minimumMomentumSeconds changes2.00→0.35; Shield remains0.35. Supersedes previous preservation of distinct windup times.
- Remove exact windup time from RU/EN Armor perk description and its unused localization parameter. Shield description already contains no exact time. Requirements/graph links and all contact/mass/resource rules unchanged. Armor controller reads developer config directly, including diagnostics.
- Files: balance_config.lua, armor_bull_rush.lua, perk_framework_integration.lua, ru.yaml, en.yaml and current/changelog/combat/handoff docs. No new commit, no save migration; restart OpenMW. Static Lua/YAML and diff checks passed; in-game timing UNTESTED. No known new issue or open design question; next step is test both charges with the short windup.

## 2026-09-27 — Short charge windup accepted

- User confirmed “все ок” after the0.35s windup change for both charges and removal of exact timing from perk descriptions. TESTED / user-confirmed for this follow-up; current change accepted.
- This does not establish exhaustive testing of the full mass/resistance, equipment bootstrap or reaction edge-case matrices. Those retain their prior verification status.
- Documentation-only status update; no code/config/design/save changes, no new commit. No new issue or open question reported for windup; no further action required for this follow-up.

## 2026-09-27 — Feather / Burden mobility magic

- DECIDED / IMPLEMENTED; runtime UNTESTED. Two Apprentice Alteration one-shot spells, Quick/Empowered through existing prepared targeted-direct pipeline. Feather self-targets; Burden aims at actors. No second native/OSSC cast, no channel/upkeep, no extra perk or empowered spell record.
- Separate Mobility Load resolver: max(0,EAW*(1-FeatherReduction)+BurdenAmount). Original EAW, raw physical mass, charge/Impact Resistance, magic armor cost, AR and carry systems unchanged. Existing movement/swim/Fatigue caps consume Load; sheet reports EAW and Load separately.
- TEST config: Feather60s, EAW−40/60%, jump HEIGHT×1.20/1.35, residual fall×.70/.50, base cost25; Burden20s, load+40/60, jump HEIGHT×.75/.55, no extra fall damage, base cost30. Both preparation.30s, shared empowered Magicka×1.5. Native timed custom payloads index0/1 in one record each; strongest/equal-refresh/weaker-preserve policy, native expiry/dispel/save.
- Existing Jump owner combines charge and mobility height multipliers once, including signed suppression; existing Slowfall landing calculation precedes Feather residual reduction. NPC adapter reused; creatures retain native baseline and receive only mobility-induced changes. Starter now13Alteration spells; all current skills/Magicka/iron/perk fixtures retained.
- Automated actual runtime/mock tests cover formula/stacking/native payload confirmation, NPC/creature movement, Jump/fall/Slowfall, mass/IR/charge invariants, actual magic-cost EAW60 invariant,13spell LOAD/bootstrap, noise/XP/MWE. No game test performed. No potions/scrolls/items/ingredients/NPC lists changed.
- KNOWN LIMIT: custom effect IDs lack vanilla ResistMagicka mapping in inspected OpenMW source. Native absorption/reflection remain enabled; do not claim full vanilla Burden resistance semantics. Engine presentation/hostility/negative Jump/save/dispel need game tests.
- Full changed files, formulas, tests, save notes and manual matrix: [Feather/Burden CHAT HANDOFF](../CHAT_HANDOFF_FEATHER_BURDEN.md). No new commit; base3c597cd, preserve pre-existing dirty work.

## 2026-09-27 — Burden aimed animation and travelling projectile

- User follow-up supersedes instant targeted-ray application for Burden. IMPLEMENTED / new delivery runtime UNTESTED. Old logs verify normal40/~20s applications and explain INVALID_TARGET on scenery; that incorrectly shared Knock's door/container hint.
- Burden now uses Knock's boundWeapon animation profile, same.30s preparation. Shared targeted-direct executor supports delivery='projectile'. Installed SFP owns real flight/collision and native-speed visuals; aim ray only selects crosshair convergence, origin is caster torso. No required target at release; wall/miss/expiry silently completes. No second native/OSSC animation/cast.
- SFP launches one hidden inert visual carrier, never the public normal+empowered payload record. Tracked impact invokes existing mobility executor exactly once with correct empowerment, followed by native-confirmed XP. Existing payment/noise once; duplicate SFP cast sound/VFX disabled, SFP owns impact. Feather/Knock unchanged; starter remains13public spells.
- Config TEST transport: aim10000units,lifetime8s,spawnOffset0,torsoHeightRatio.70,fallback96units,completionGrace1s; speed comes from SFP native/effect defaults. No balance/cost/duration/magnitude change, external SFP files untouched.
- Tests: actual client/global delivery with mocked SFP covers flight-before-effect, normal/empowered, moving victim, aim convergence, camera obstruction, walls/misses, duplicate/foreign events, pause/expiry/load, one cost/noise/XP/presentation; LOAD carrier/bootstrap/Knock/Feather and mobility/Jump/channel regressions pass. Game visuals still UNTESTED. Restart for LOAD carrier, no save migration; in-flight associations clear on load.
- Known limits: SFP required and its swimming gate retained; external launch failure reports a clear error but existing prepaid cost is not refunded. Prior custom Burden resistance limitation unchanged. Full files/test evidence/manual matrix: [CHAT HANDOFF](../CHAT_HANDOFF_BURDEN_PROJECTILE.md).

## 2026-09-27 — Burden projectile speed ×1.5

- DECIDED / IMPLEMENTED by user request; runtime UNTESTED. Burden profile now has `projectileSpeedMultiplier=1.5` (TEST / NOT FINAL), shared by normal/empowered casts. LOAD carrier registration multiplies the visual template's speed by this per-spell value; omitted multiplier defaults to1. SFP retains native GMST and race-normalisation handling, so result is1.5×previous automatic speed. No global effect or external SFP changes.
- Changed code: balance_config.lua, content.lua. Cost/magnitude/duration/preparation/lifetime unchanged. Fixed8s lifetime therefore permits a longer maximum travel distance. Restart OpenMW for LOAD record refresh; no save migration.
- Existing LOAD/Knock/bootstrap regression and303Lua syntax checks passed; diff check passed. No new game test. No new known issue; next step is compare normal/empowered bolt speed in game.

## 2026-09-27 — Burden actor-oriented projectile launch

- DECIDED / IMPLEMENTED; game UNTESTED. Latest user instruction supersedes crosshair convergence: projectile direction is actor rotation × local forward (0,1,0), including pitch/yaw, sampled at release. Free third-person camera orbit no longer changes firing direction. No aim ray or asynchronous aim delay for projectile delivery; Knock's direct targeting remains unchanged.
- Native OpenMW launchMagicBolt uses actor pitch/yaw and torso height, not a hand bone. Shared projectile originHeightRatio changes .70→.75 (native TorsoHeight); Lua render bounding height approximates engine physics rendering extents, so exact native origin parity is not claimed. Fallback96 and offset0 retained; obsolete aimRange10000 removed. Burden speed multiplier1.5, preparation, payment, collision ownership and single animation remain unchanged.
- Code: targeted_spells_player.lua, balance_config.lua; tests: test_projectile_delivery.lua. Mock client/global delivery tests cover actor direction with vertical component, opposite camera direction, no projectile aim ray, origin height, normal/empowered impact and existing ownership/resource guards. Knock/LOAD/bootstrap regression and303Lua parse checks pass. No in-game test or new TESTED status.
- No new commit (base3c597cd), no save migration. Restart OpenMW; test first/third person, camera facing character, and upward/downward shots. Existing SFP/custom resistance limits remain. No potion/scroll/external-mod changes.
- Sources: [native projectile manager](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/projectilemanager.cpp), [actor Lua rotation binding](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp), [TorsoHeight](https://raw.githubusercontent.com/OpenMW/openmw/master/components/misc/constants.hpp).

## 2026-09-27 — Cumulative startup spell library

DECIDED / IMPLEMENTED, gameplay UNTESTED. Explicit user request supersedes earlier school-only startup restrictions: keep all implemented/developed spells in the canonical startup grant permanently across changes of test focus. The current Alteration starter now grants all45 implemented spell_catalog entries plus11 earlier utility spells (four Detect, Mirror/Ward, random/aimed teleport, Telekinesis, Muffle, invisibility). Future implemented catalog entries join automatically; noncatalog spells belong in additionalSpellIds. Do not prune this library when switching schools. Internal carriers/markers, unfinished spells and ability selectors are excluded. Invisibility's existing record is registered when requested by this starter without enabling the old stealth fixture.

Existing stats, perk points, Magicka pool/refill and item setup are unchanged; no NPC/summon fixtures enabled. Grants skip known or unavailable records. No save migration; restart OpenMW and load/start game to run the existing player-added setup. No new commit, base3c597cd. Automated bootstrap/Knock regression verifies56 requested public entries, excludes carrier/unimplemented entry, preserves stats/refill;303Lua parse and diff checks pass. Real-game spellbook verification remains UNTESTED.

CHAT HANDOFF: Goal—retain all developed spells at startup. Files—alteration_test_starter_player.lua, balance_config.lua, content.lua, tools/test_knock.lua, CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, DECISIONS. Config—11 additionalSpellIds, existing grantAllImplementedSpells now covers all schools; no balance changes. Save—no migration. Known issues—unavailable records skipped; mastery requirements unchanged. Open questions—none. Next—restart/load and verify the expanded spellbook, especially older utility spells.

## 2026-09-27 — Prepared animation routing and continuous READY hold

DECIDED / IMPLEMENTED; gameplay UNTESTED. Prepared Normal retains explicit OSSC visual profiles, Prepared Empowered now uses native `spellcast` target start/release/stop independently of mechanical range. One start→stop timeline freezes at READY with speed0, resumes on input release and gates one direct gameplay effect at the release key. Shared timeline is reused by existing player animation interface and NPC controller; Quick/channel paths stay unchanged. All26 currently implemented empowered-enabled spells migrate; Bound Weapon/Armor/Shield have no empowered permission and remain normal.

No preparation/cost/potency/perk/rank changes. Central visual settings: native READY lead0.10s, normal OSSC lead0.02s. Missing animation fails closed with refund. Cumulative56spell starter preserved. Source text keys read from original first-/third-person KF; assets untouched. Automated timeline/controller tests cover0.45/1.60s preparation,5s freeze, continuous release, one application, player/NPC cancel/refund; existing magic regression suites pass. Native visual pose/continuity and camera modes require actual gameplay testing.

Permanent architecture, exact source timing, limitations and manual matrix: [Casting animations](../DESIGN/CASTING_ANIMATIONS.md). Per-spell audit: [Casting audit](../DESIGN/CAST_ANIMATION_AUDIT.md). Recovery context: [CHAT HANDOFF](../CHAT_HANDOFF_CASTING_ANIMATIONS.md). No new commit; base3c597cd. No save migration; restart OpenMW.

## 2026-09-27 — Bound equip confirmation and consistent summon modes

DECIDED / IMPLEMENTED, gameplay UNTESTED. All18 implemented creature summons now permit Quick and empowered prepared casting like Scamp. Removed Quick prohibition for Ogrim/Bonelord/Lich/Golden Saint/Dark Seducer; future Dremora Lord profile aligned but still unimplemented. Preparation/cost/duration/multiplier values unchanged.

Permanent rule: prepared-only release spells cannot be empowered and use native two-handed animation with normal gameplay. Shared permission gate, visual resolver and summon/Knock previews honor this. Full profile reaches player animation router; NPC already uses it. Bound Weapons therefore use native normal preparation; channels unchanged.

Bound Weapon creation formerly queued equipment and drew immediately. Now waits for exact bound-instance confirmation before Weapon stance; bounded retries preserve other equipment/ammo and correct old-slot restoration during handoff. Central technical config magic.conjuration.boundWeaponEquip: confirmationTimeoutSeconds1.0, stanceGuardSeconds0.35 (existing duration), retrySeconds0.05. Timeout/expiry cleans temporary gear/marker; intentional sheath after handoff retains cleanup behavior. No indefinite equipment lock. Identified ordering hazard fixed; actual reported visual case needs gameplay confirmation.

Actual lifecycle mocked with deferred equipment passes old sheathed weapon, restoration race, ammo/shield preservation, timeout/expiry/sheath cleanup. Prepared/player/NPC and all18summon tests, Knock/LOAD/bootstrap, channel/Flight regressions pass.306Lua syntax/diff checks pass. No save migration; restart. No new commit (base3c597cd);56spell starter retained. Recovery context: docs/CHAT_HANDOFF_SUMMON_MODES.md.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.


## 2026-09-27 — Lock visuals and unconditional lock-tier HUD

IMPLEMENTED / gameplay UNTESTED. Fresh reproduction at 20:00:36 confirms OpenMW COLLADA DOM failures loading lock_plate.dae and lock_cylinder_safe.dae; session/input/tools themselves start normally. Ship baked .osgb versions and use them in config and runtime defaults. Original DAE geometry, material data, embedded texture pixels and remote Collision node survive exact OSG serialization round-trip. No camera/tool transforms or balance changes. tools/build_lock_visuals.py rebuilds and verifies assets with the installed OpenMW OSG libraries.

Locked door/container contextual HUD always shows the localized lock tier (or canonical Key Only label), independent of trap action settings, probe and perk. Passive lock-info has no action key and does not capture combat controls. Trap inspection/disarm action still requires applicable setting + Security root perk + usable probe; existing trap/settlement rules remain. Unlocked targets do not gain a lock-tier label.

Automated context setting/perk/probe matrix, passive layout/control tests, Knock security regressions, Lua parse and diff checks pass. Real first-/third-person rendering and HUD need game verification after restart. No save migration or new commit. Recovery: docs/CHAT_HANDOFF_LOCK_VISUALS.md.


## 2026-09-27 — Lock diffuse texture export correction

User confirms restored lock geometry; screenshot006 and 20:11 log show missing diffuse textures plus ShaderVisitor unknown texture errors. Root cause: default COLLADA filename importer exports diffuse texture/UV on unit1 with empty unit0. OpenMW recognizes unnamed diffuse on unit0; previous full-scene round-trip did not check shader semantics. Builder now moves TextureModeList, TextureAttributeList and TexCoordArrayList together to unit0, with assertions rejecting unexpected source layout. Both OSGB assets rebuilt; embedded pixels, geometry, materials and collision unchanged. Exact adjusted scene serialization round-trip passes. Fix IMPLEMENTED / gameplay UNTESTED; restart and verify textured lock in both views. No balance/save changes.


## 2026-09-27 — Lock texture fix confirmed

TESTED (user confirmation): user reports success after the diffuse texture-slot correction. Restored lock geometry and textures are confirmed in gameplay. This confirmation does not establish coverage of every camera mode or the full contextual HUD eligibility matrix. No implementation, balance or save changes in this follow-up.


## 2026-09-27 — Stability and Spell Armor

DECIDED / IMPLEMENTED; gameplay UNTESTED. Stability (Alteration50) applies ×1.50 timed Alteration duration and ×.75 channel upkeep only. Explicit catalog lifetime policy excludes Jump charge, Knock and unrelated timers. Mage Armor mastery/empowered stacking preserved; final native duration rounded to whole seconds; Feather/Burden keep potency.

Spell Armor (Alteration75, Improved Mage Armor dependency with graph link) contributes one live5% armored/15% unarmored elemental special-protection source only while Mage Armor is active. Shared mage_armor_state resolver now serves both specializations; EAW irrelevant. Existing multiplicative protection, Character Sheet and post-cap engine adapter reused. No AR/physical DR/resistance perk or Empowered Alterations change.

Automated tests pass: records, cost API, dynamic5/15/0, independent layers, ordinary resistance composition, graph requirements and casting/channel/mobility regressions;310Lua parse/RU-EN keys/diff check. Real gameplay/UI/damage tests remain pending. Bootstrap56spells/100Alteration/+1000Magicka/8points preserved; named perks selected manually. No save migration, restart required. Architecture and manual matrix: DESIGN/ALTERATION_PERKS.md. Handoff: CHAT_HANDOFF_ALTERATION_PERKS.md.


## 2026-09-27 — Stability prerequisite and startup LOAD repair

DECIDED / IMPLEMENTED, gameplay UNTESTED. Latest user instruction adds Adept Alteration as Stability prerequisite, with requirement.graph edge; skill50 and bonuses unchanged.

Fresh21:02:11 log identifies missing starter spells: content.lua:564 pairs(table expected, got userdata) aborts onContentFilesLoaded during Feather/Burden Stability payload generation. Previous implementation reread registered engine effects and tried to copy/mutate them as Lua tables. Build all four alternatives locally before the single record assignment instead. No starter grants removed or filtered; existing56spell cumulative bootstrap remains. Full restart required to rerun LOAD; no new game/migration command needed.

Regression now mocks immutable userdata record getters, verifies all four payloads submitted at registration and subsequent spell registration continues. Actual dependency check rejects without Adept and accepts with it, graph edge asserted. Existing56spell bootstrap, Stability/protection/cost,1212MageArmor record tests and310Lua syntax/diff checks pass. In-game confirmation pending.


## 2026-09-27 — Transmute Muscles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Apprentice timed self-buff, one public record, Quick + Prepared Normal + existing native empowered route. Normal +25MaxHealth/+30Carry/+10H2H; empowered+40/+50/+15;60s both,90s with shared Stability. Explicit independent pure sources; no Strength, mass, EAW or Mobility Load modification. Existing safe max-resource lifecycle/carry/H2H/UI resolvers reused. Equal refresh/stronger replacement, weaker ignored. One release noise and cast XP, no periodic effects.

TEST config cost40 before shared modifiers, prepare0.30s, all magnitudes/duration centralized. Native ActiveSpells owns save/expiry; alternate payload indices in same record, no empowered record. Bootstrap57spells,100Alteration,+1000Magicka/refill/8points retained.

Automated lifecycle/low-highSTR/health/carry/H2H/controller/noise/MWE/LOAD and existing related regressions pass;312Lua syntax/RU-EN/diff checks pass. Real gameplay damage/UI/mass checks pending. Restart required; no migration. Architecture: DESIGN/TRANSMUTE_MUSCLES.md; recovery: CHAT_HANDOFF_TRANSMUTE_MUSCLES.md.


## 2026-09-27 — Transmute native school correction

IMPLEMENTED / gameplay UNTESTED. The catalog already classified Transmute as Apprentice Alteration, but shared pure-effect records belonged to Restoration. Transmute now uses three spell-owned effect aliases cloned from the existing pure effects with native school=alteration. Shared generic Restoration records remain unchanged. pure_bonuses sums aliases into the same canonical Health/Carry/H2H keys. No new stat resolver or magnitude change. Stronger-recast detection recognizes both new aliases and legacy shared IDs for active saves.

Actual LOAD regression asserts Alteration school on every selected effect. Existing Transmute resource/carry/H2H/recast/MWE and Alteration tests pass;312Lua syntax/diff pass. Restart and recast to verify native UI school. Old active effects expire normally; no migration command.


## 2026-09-27 — Restore Daedra utility starter spells

IMPLEMENTED / gameplay UNTESTED. Banish Daedra and Command Daedra are registered by content.registerDaedraControlSpells outside spell_catalog. Only the disabled historical Conjuration fixture explicitly granted them; cumulative starter additionalSpellIds omitted them. Added requiem_conj_banish_daedra and requiem_conj_command_daedra to that permanent supplemental list. Current total59spells. No spell gameplay/rank changes or old fixtures enabled. Existing startup regression explicitly requires both IDs and confirms59grants; diff check passes. Restart/load to apply; no save migration or new commit.

Separately: user confirms Transmute native Alteration school correction works in game (TESTED for that correction only). This does not mark all Transmute lifecycle/combat scenarios tested.


## 2026-09-27 — Telekinesis without Lua Physics Engine

DECIDED / IMPLEMENTED; gameplay UNTESTED. Existing item bridge remains authoritative for LuaPhysics availability. After existing HOLD preparation and upkeep start, missing physics now triggers one global relocation of the original portable item in front of actor facing (not third-person orbit camera), then stops concentration. No auto-pickup, clone, custom flight physics or new cast system. LuaPhysics impulse branch unchanged.

Config telekinesis.fallbackPlacement TEST distance100,height60,wallClearance20,minimumDistance35. Player ray shortens placement before a wall or rejects insufficient clearance. Global handler validates portable target, world/cell, player type, range and destination reach; preserves original instance/rotation/ownership/count. Position is a reachable point at chest level, not ground-snapped: without physics the item can remain floating for normal pickup. Very large objects require manual placement testing.

Missing-interface replies carry cast sequence; stale/duplicate replies ignored. Item notification flag resets on release so subsequent casts work. Existing Magicka spent through detection is retained; no new upfront cost or continued drain after relocation. RU/EN description updated. Automated actual handler/bridge tests pass for one-shot/stale/wall/range/world/identity/repeat/physics behavior; syntax/diff checks pass. Real game placement pending. Restart required to register global script; no save migration. Recovery: CHAT_HANDOFF_TELEKINESIS_FALLBACK.md.

## 2026-09-27 — Standard-cast routing audit (59 startup spells)

IMPLEMENTED / gameplay UNTESTED. Standard Use previously intercepted only catalog profiles: the seven older channels fell through to a native one-shot two-hand cast. The common channelSpellProvider now gates Use and Ready entry as well as Quick. Legacy channels reuse their existing provider-owned preparation/hold/release; a transient channel descriptor only supplies controller ownership and spell-stance validation, without a new catalog payload or preparation timer. Detect preflight receives its internal provider name. Rejected preflight diagnostics tolerate absent catalog profiles.

Audit: 42 catalog release spells (18 summons, 12 bound weapons, 2 bound armor/shield, 3 Mage Armor, 3 Knock, Jump, Feather, Burden, Transmute Muscles); 4 catalog channels (Levitation, Water Walking, Water Breathing, Slowfall); 7 legacy channels (Telekinesis, Detect Life/Keys/Enchantment/Container, Mirror, Ward); 6 legacy one-shot utilities (Random/Aimed Teleport, Muffle, Invisibility, Banish Daedra, Command Daedra). The latter intentionally retain native standard casting and their existing quick route, without empowerment. Transmute follows the shared release normal/empowered resolver. No animation assets, permissions, costs, preparation durations or balance values changed.

Seven legacy channels now suppress native Use, start the existing channel animation, and stop on release/selection/death/provider termination. Quick/Ready ownership remains exclusive; empowerment is unavailable. Automated controller tests cover every legacy channel and normal native fallback, plus current channel, prepared-animation, Telekinesis fallback and 59-spell starter regressions. 314 Lua files parse; diff whitespace check passes. This is code/automated verification, not visual gameplay TESTED. Restart OpenMW; manually check all eleven concentration spells in first/third person, moving and stationary, hold/release/recast and zero Magicka. Recovery: docs/CHAT_HANDOFF_CHANNEL_ROUTING.md.

## 2026-09-27 — Unified spell descriptions and Magic Window Extender

DECIDED / IMPLEMENTED; visual gameplay UNTESTED. All59 current public/startup spells now have concise RU/EN descriptions in the Alteration style: concrete effect first, relevant limitation second, quantitative values in mechanics. Catalog entries default descriptionKey from nameKey. A presentation-only registry covers the13 legacy utilities without enrolling them in ranked cost/mastery gameplay.

MWE uses the same school/rank, cost/upkeep, description, cast-mode and mechanics layout. Existing profile permissions drive Quick/Empowered labels; all11 channels show hold behavior and upkeep rather than a zero upfront cost or fixed duration. Seven legacy channels show their actual unmodified provider config rates; modern channels retain live shared-cost previews. Legacy unranked spells explicitly say rank unassigned and show native record base cost, never a fabricated discounted final cost. Missing modern channel preview shows unavailable upkeep, not zero. Internal native marker rows are hidden; meaningful legacy detection radius, barrier pool/protection, Muffle duration/noise and Daedra power/duration are shown from existing config. Invisibility description reflects Requiem visual concealment with hearing still active, without claiming unimplemented break-on-action behavior.

One UTF-8-aware text-line wrapper preserves authored breaks and caps ordinary lines at58characters for both locales. Shared duration labels and description placement eliminate family-specific duplicates. No gameplay, balance, permissions, save schema, potion or scroll changes. Existing MWE templates and modifier API retained.

Automated actual-layout audit covers59spells ×2locales,11channels, description coverage, localization parameters, duplicate rows, hidden markers, legacy cost/rank fallback,58character wrapping and untouched unknown spells. Transmute/Knock/starter/channel regressions pass; Lua syntax and diff checks pass. Real MWE sizing with installed UI mods remains UNTESTED; restart and visually inspect representative long RU/EN tooltips. Recovery: docs/CHAT_HANDOFF_SPELL_DESCRIPTIONS.md.

## 2026-09-27 — Daedra utilities assigned Adept

DECIDED / IMPLEMENTED; gameplay UNTESTED. User assigns Banish Daedra and Command Daedra to Adept Conjuration. Both now have canonical spell_catalog entries, joining existing rank-based cost/mastery/armor modifiers. Matching Conjuration Adept mastery applies existing×0.45 cost; no new hard perk acquisition/cast gate is introduced. Native records remain owned by registerDaedraControlSpells; no summon tag, new animation profile or empowerment added. Base costs80/120, powers and duration unchanged.

MWE preserves utility descriptions/mechanics while taking school/rank from catalog and using live shared cost breakdown. Cumulative starter now contains48catalog +11supplemental spells (still59); the two spells remain permanently granted through catalog. Automated actual cost/API checks verify Adept and matching mastery, full59spell RU/EN MWE and startup regressions pass;321Lua syntax/diff checks pass. Restart; saves need no migration. Recovery: CHAT_HANDOFF_DAEDRA_RANK.md.

## 2026-09-27 — Preparation/release policy for all59 public spells

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request supersedes the previous legacy-native exceptions. Every current public spell has explicit nonzero preparation. All48 release spells wait at READY for button-up; early release cancels/refunds. All11 concentration spells wait for preparation/animation readiness, then act while held and stop on release. Existing Quick-disabled permissions and empowerment gates remain.

Six previously unprofiled release utilities now use shared direct executors: Banish/Command Daedra use targeted-direct with inert SFP carriers and their original native payload applied on collision; Random/Aimed Teleport, Muffle and test Invisibility use self-buff-direct. Four unranked self utilities opt into native base-record cost through the existing reservation/commit/refund API, not a separate payment system. Daedra remain Adept with shared costs. Native payload preserves caster and defenses; XP is emitted once only after observing a new native active-spell instance. Projectile failure never falls back to a second native/OSSC cast.

Seven legacy channels now declare channelProvider and controller-owned preparation. Detect already supports prepared animation adoption; Telekinesis and Reflect/Ward now adopt prepared HOLD without replaying windup. Reflect prepared activation is synchronous to avoid a one-frame inactive-owner race. Slowfall now has an explicit0.30s preparation; Levitation/Water Breathing additionally require animation readiness. Failed preparation animation blocks casting. Quick release interruption checks selection/death/lost-animation, refunds and cancels; button-up revalidates state.

TEST config: six new release profiles +seven legacy channels prepareTime0.35s; Slowfall0.30s. Existing other durations/costs/powers unchanged. Technical native-application observation timeout0.5s in magicCasting.targeted. RU/EN MWE explains hold-through-preparation/release and channel automatic start after preparation. No new ranks, perks, potions, scrolls or startup grants.

Automated tests: all59profiles nonzero preparation; all release profiles standard early cancel/refund, long READY, one effect after release; every Quick-enabled release profile cancellation/hold/one release/selection interruption; legacy channels Quick/Ready early cancel and automatic start/stop; modern channel regressions; Daedra projectile impact/payload/caster/defenses/one confirmed XP; utility cost reserve/refund/insufficient Magicka;59spell RU/EN MWE; Telekinesis fallback;321Lua parse and diff checks. Visual/gameplay remains UNTESTED. Full restart required for new projectile carriers. Recovery: CHAT_HANDOFF_PREPARATION_POLICY.md.

## 2026-09-27 — Multi-Mark/Recall/Intervention investigation (IN PROGRESS)

User requests four public teleport spells with qualitative Empowered choices: three persistent Mark slots, active Recall, up to three nearest destinations per separate intervention network; no extra ranked/empowered records or perk tree. Existing code has only same-cell Random/Aimed teleport, not a canonical Mark-state or Intervention adapter.

Installed OpenMW0.51.0 f4bec414 API exposes Player.isTeleportingEnabled but no native marked-position getter. Required lossless legacy single-Mark migration therefore remains unresolved. Asked user whether native Recall may preserve/use the old point first and capture its coordinates after arrival; no approval/answer yet (user asked for explanation). Do not assume acceptance or overwrite native state. This question is a design constraint, not a filesystem permission request.

Independent work: mark_slots.lua implements pure three-slot rules, normal/empowered choice lists, active selection, point validation and detached serializable copies. test_mark_slots.lua passes0/1/2/3slots, normal no-growth, replacements, active selection, cancellation/no mutation, pure roundtrip and supplied-coordinate legacy import. NOT wired into omwscripts, casting or game saves; no gameplay change and no claim of completed migration or real save/load testing.

OpenMW source getClosestMarker uses interior door BFS and exterior cell-grid spiral ordering, not Euclidean distance. Any intervention adapter must preserve canonical marker pools and normal/empowered ordering. Source: https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwworld/worldimp.cpp (getClosestMarker/getClosestMarkerFromExteriorPosition). Version-matched verification still needed before integration.

Status: IN PROGRESS; pure helper IMPLEMENTED/automated checks pass; runtime integration UNIMPLEMENTED/UNTESTED. Next: settle legacy migration, implement shared teleport adapter/state/UI and spell profiles, retain standard preparation/release authority, then full automated and manual matrices. Recovery: CHAT_HANDOFF_MYSTICISM_TELEPORT_WIP.md.

## 2026-09-27 — No backward save compatibility during development

DECIDED: user explicitly excludes old-save compatibility until further instruction. Added canonical policy near the top of DECISIONS.md and persistent agent rule in AGENTS.md. Current-version persistence/save-load remains required. Existing unrelated compatibility code is not removed. Mark/Recall migration question is resolved: no native Mark import, empty initial slots. Removed the unconnected importLegacy helper and its migration-only assertions; normal current-state restore tests remain. Teleport integration is still IN PROGRESS, not TESTED.

## 2026-10-04 — Three Master Destruction spells

DECIDED / IMPLEMENTED; OpenMW gameplay UNTESTED. Added Fire Storm, Frost Storm and Lightning Storm to the Master Destruction catalog and cumulative starter. Shared `masterRitual` profile uses the native two-hand Self animation segment, TEST 2.0s preparation, held input and automatic release-key activation, with early-cancel refund and movement-switch ownership. Fire/Frost unlock on activation; Lightning remains rooted for the channel. Quick and Empowered are unavailable. Fire reuses owned Nova/Burning and hostile observer policy; Frost reuses piercing Icewind transport; Lightning reuses first-hit Lightning Ray beam. Existing victim-local Ward/Mirror, absorption, resistance, resource damage, XP/noise and target HUD remain authoritative. TEST values: Fire 150 damage/30ft/200 base Magicka; Frost 100 Health+100 Fatigue DPS/14ft/50 upkeep; Lightning 100 Health+50 Magicka DPS/120ft/50 upkeep; channels 0.10s tick. MWE and RU/EN descriptions updated. No new assets or external dependency edits.

Focused LuaJIT tests pass for Master profile/cost/visual reuse/startup, real extracted player prepared branches (early release, marker, channel lock transition), actual lock-switch restoration, elemental transport and prior Expert/Adept/Novice/tooltip regressions. Live timing/pose/target defenses and all interruption paths still require game verification. No old-save migration.


## Former current-work journal (retired 2026-10-05)

# Current Work

## 2026-10-05 — Temporary interior PROPERTY DEBUG

DECIDED / IMPLEMENTED / OpenMW **UNTESTED**. A Requiem-only global observer logs a read-only property survey once after entry into each interior (including load into an interior), with `lua rqproperty` requesting a repeat. It reports cell identity; NPC IDs, names, classes, services, roles and FULL/PARTIAL/NONE name matches; separate ownership for doors, containers, heuristic beds/furniture and loose items; explicit unreadable/scan errors; and a preliminary PRIVATE/PUBLIC_BUSINESS/FACTION/MIXED/UNKNOWN hypothesis with evidence and confidence. Temporary timing, name/furniture/business/faction tokens and sample limits live in `balance_config.propertyDebug`. No ownership, crime, SHOP AI or stealth behavior was changed. **63/63 LuaJIT tests pass, 426/426 Lua files parse, and all 167 active omwscripts paths resolve without duplicates.** Flat-root test archive `dist/Requiem_v0.96z81hp6d_PROPERTY_DEBUG_OPENMW051_RU_EN_DEBUG.zip` passed ZIP integrity and critical-file checks. See `docs/DESIGN/PROPERTY_DEBUG.md` and `docs/CHAT_HANDOFF_PROPERTY_DEBUG.md`.

## 2026-10-05 — Spell shop opens without an automatic selection

IMPLEMENTED / OpenMW **UNTESTED**. `screenshot037.png` shows the first shop render collapsing the spell description's explicit line breaks; selecting even the same offer rebuilds the live layout and displays proper wrapping (`screenshot038.png`). The shop now opens with no selected offer, shows the existing “Select a spell” prompt, and waits for a row click before loading MWE detail text or allowing Buy. The focused LuaJIT model verifies the initial empty selection, disabled Buy action and wrapped description after selection; **62/62 LuaJIT scripts pass and 422/422 Lua files parse**. Merchant stock, price and purchase handling are unchanged. Verify by opening Arrille's spell list and choosing a row once. See `docs/DESIGN/UI.md` and `docs/CHAT_HANDOFF_SPELL_BUYING.md`.

## 2026-10-05 — Spell-shop description fitted into the main window

IMPLEMENTED / new OpenMW appearance **UNTESTED**. The user's `screenshot036.png` shows the embedded MWE tooltip card extending beyond the shop's detail column. The shop now extracts only the Requiem information strings from MWE's public spell-tooltip result and draws them in its own right-hand text area, with UTF-8-aware line wrapping and a dedicated detail scrollbar. The foreign frame is gone; school, rank, current cost/mechanics and RU/EN description still come from the same MWE/Requiem source. Merchant stock, prices, purchase transaction and the all-spells starter are unchanged. **62/62 LuaJIT scripts pass; 421/421 Lua files parse**, including focused layout/paging coverage; check actual fit and scrolling in OpenMW. See `docs/DESIGN/UI.md` and `docs/CHAT_HANDOFF_SPELL_BUYING.md`.

## 2026-10-05 — Requiem spell-purchase window and Arrille test stock

DECIDED / IMPLEMENTED / live OpenMW **UNTESTED**. The SpellBuying dialogue service now uses a Requiem window listing only implemented public `requiem_` spells actually known by that merchant actor. It embeds MWE's public spell tooltip builder for the same RU/EN description and mechanics shown in the Magic Window; known spells stay visible as non-purchasable previews. A global handler validates stock and payment before learning a spell, while the existing Requiem barter formula quotes the price. Arrille temporarily gets Healing Aura I, Fire Sparks, Knock I and Detect Keys as explicit Novice test stock; other merchants receive no automatic inventory. TEST rank price floors are 100/300/600/1200/2400 gold. The cumulative start still grants all 111 spells, so Arrille's stock appears “Known” for that debug character; no spells were removed from the bootstrap. **62/62 LuaJIT scripts pass; 420/420 Lua files parse.** The focused test covers merchant filtering, payment, UI Buy action and public MWE builder use; check actual dialogue opening, layout fit, RU/EN and purchase with an unlearned spell in OpenMW. See `docs/DESIGN/UI.md`, `docs/DESIGN/ECONOMY.md`, `docs/CHAT_HANDOFF_SPELL_BUYING.md`.

## 2026-10-05 — Empowered Restoration and Healing Aura II

DECIDED / IMPLEMENTED; OpenMW gameplay and UI **UNTESTED**. The existing Empowered Restoration perk now unlocks Prepared Empowered casts for ten current non-cure Restoration spells: the seven healing spells (Heal Self I/II, Healing Touch I, Aura I/II on Self/Touch), Protection from Poison I and Sunfire/Sunburst. Common/Blight Disease Cures and Cure Poison (Self/Touch) remain unavailable for Empowered. Shared TEST profile: healing/Sun damage/Poison Resistance magnitude ×2 for Magicka cost or channel upkeep ×1.5; Aura/protection duration unchanged. Concentration healing still starts after preparation and runs only while held. Healing Aura II Self/Touch base is now **2 Health/s**; Improved Healing at base Restoration 100 gives **2.5 normal / 5 Empowered Health/s**. Existing family replacement, rank/mastery, Intelligence/equipment cost, Sun defenses, noise and XP routes remain. RU/EN and MWE updated. **61/61 LuaJIT model/regression scripts pass**; live animation, values, defenses, VFX/audio and tooltip fit await OpenMW testing. This supersedes the earlier Aura II rate and Empowered restrictions in historical entries below. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_EMPOWERED.md`.

## 2026-10-04 — Restoration perk requirements and Healing Aura II balance

DECIDED / IMPLEMENTED; OpenMW perk UI and gameplay **UNTESTED**. Improved Healing now requires base Restoration 25 + Apprentice instead of 50 + Adept. Respite requires only Improved Healing, without a separate skill threshold or Expert. Exorcism keeps its base Restoration 75 threshold but now requires Apprentice instead of Expert + Improved Healing. Every remaining perk prerequisite has matching graph metadata and a visible parent edge. Healing Aura II Self and Touch now use TEST base 4 Health/s; with Improved Healing and base Restoration 100, both deliver 5 Health/s. Duration, cost, family strength and Aura I are unchanged. 61/61 LuaJIT model/regression scripts pass. Current formulas and requirements are recorded in `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_PERKS.md`; older entries below record their state at the time.

## 2026-10-04 — Restoration special perks

DECIDED / IMPLEMENTED; OpenMW gameplay **UNTESTED**. Added Focused Mind (25 + Apprentice), Improved Healing (50 + Adept), Respite and Exorcism (each 75 + Expert + Improved Healing) to the existing Restoration tree with graph-linked requirements. Focused Mind multiplies the canonical final percentage Magicka regeneration by 1.50. Improved Healing scales the seven tagged healing spells by `1 + 0.0025 × caster base Restoration`; Respite adds equal full-magnitude Stamina restoration even at full Health, with an application-time snapshot on Healing Aura. Exorcism scales Sunfire/Sunburst before the existing undead/daedra and magic-defense route. RU/EN and MWE previews are updated; the existing Stats Window final regen value reflects Focused Mind. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_PERKS.md`. No new Empowered Restoration implementation or external dependency edits.

## 2026-10-04 — Cure Poison Self and Touch

**Gameplay test setup — IMPLEMENTED / UNTESTED:** the current fresh-start bootstrap grants the temporary `Test: Poison Self` spell and spawns a poisoned, grounded copy of Arrille 100 units in front of the player. The initial flying bull netch was unreachable by the 192-unit Touch ray and was replaced after user feedback. An actor-local fixture gives Arrille 300 Health, suppresses combat aggression and applies the developer-gated native Poison record (1 point for 120 seconds); the player casts the test spell when ready. The target reference is saved to avoid duplicate spawn on current-version reload. Disable `restorationPoisonCure.testFixture.enabled` after the focused test. No console commands, potion, scroll or external-mod changes. Actual OpenMW application and cure remain unverified.

DECIDED / IMPLEMENTED; OpenMW gameplay **UNTESTED**. Added `requiem_rest_cure_poison` (Apprentice Self, TEST base 25 Magicka, 0.30s preparation) and `requiem_rest_cure_poison_touch` (Adept Touch, TEST base 75 Magicka, 0.45s preparation, shared 192-unit reach). Both use one native zero-duration `curepoison` effect through the existing living-only beneficial release routes; Quick/Prepared Normal are allowed, Empowered is disabled, and ranked Restoration/common modifiers resolve final cost. Touch invalid/nonliving/out-of-range outcomes refund its reservation; no active poison is required to cast. Cure Poison ends current native Poison effects, does not restore lost Health or grant Poison Resistance, and remains separate from Protection from Poison I and native Common/Blight/Corprus cures. No projectile, hostile hit/defense, per-poison XP or repeat noise was added. RU/EN, MWE and cumulative startup now cover **111** public spells. **60/60 LuaJIT model/regression scripts pass**; native poison removal with mixed sources, real cost, VFX/audio and UI still need a live game test. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_POISON_CURE.md`.

## 2026-10-04 — Healing Aura I/II on Touch

DECIDED / IMPLEMENTED; OpenMW gameplay **UNTESTED**. Added Apprentice `requiem_rest_healing_aura_1_touch` and Expert `requiem_rest_healing_aura_2_touch` as living-only timed beneficial Touch releases. They apply the corresponding Self Aura's TEST 0.2/0.4 Health/s for 1200s, with TEST base costs 50/125 Magicka, shared 192-unit Touch reach, rank preparation 0.30/0.60s, Quick/Prepared Normal and no Empowered. Self and Touch now use one recipient-owned Aura family resolver for equal refresh, stronger replacement, weaker rejection and nonstacking across casters. The existing player and NPC/creature local scripts save the recipient's remaining Aura time; the native marker and Restore Health VFX remain shared. Combat does not gate healing, distance matters only at release, and ordinary living-category/Health-cap/XP/noise rules remain. RU/EN, MWE and cumulative starter now cover **109** public spells. **60/60 LuaJIT tests pass**, including cross-form/multi-caster matrix, categories, 30/60/144 FPS, pause/load and Touch refund/XP. Live actor-local event delivery, target visuals, cross-cell timing, cast/audio, costs, tooltip and save/load still need OpenMW checks. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_AURA_TOUCH.md`.

## 2026-10-04 — Floating Health-number grouping 1.0s

IMPLEMENTED / OpenMW appearance **UNTESTED**. Per the latest user request, red damage and green healing numbers now aggregate actual Health changes for **1.0s** instead of 0.60s. The common `damageNumbers.aggregateSeconds` applies to the player, NPCs and creatures. Timing-model and full LuaJIT regressions pass; other presentation and gameplay formulas are unchanged. See `docs/DESIGN/UI.md` and `docs/CHAT_HANDOFF_HEALTH_NUMBERS.md`.

## 2026-10-04 — Floating Health-number grouping 0.60s

IMPLEMENTED / OpenMW appearance **UNTESTED**. At the user's request, the existing red damage and green healing numbers now aggregate measured Health changes for **0.60s** instead of 0.18s. Only the common developer-facing `damageNumbers.aggregateSeconds` value changed; both signs and all actors share it. Focused timing and full LuaJIT regressions pass. See `docs/DESIGN/UI.md` and `docs/CHAT_HANDOFF_HEALTH_NUMBERS.md`.

## 2026-10-04 — Green healing numbers and player damage numbers

IMPLEMENTED / OpenMW HUD appearance **UNTESTED**. The existing temporary floating-number HUD now shows measured Health gains in green with a `+` sign for NPCs, creatures and the player, while measured Health losses remain red with `-` and now also appear for the player. One shared sampler aggregates signed deltas independently after actual Health changes, including fractional healing, and ignores changes to Max Health. NPC/creature reports still use the nearby global relay; the player samples directly into the same HUD. Third-person player numbers follow the actor, while first-person numbers use configured visible anchors beside the screen center. UI timing, thresholds, colors and anchors are TEST / NOT FINAL in `balance_config.damageNumbers`. Focused model tests pass; verify both camera modes, slow Aura healing, instant Heal Self II, incoming player damage, native healing and UI placement in OpenMW. See `docs/DESIGN/UI.md` and `docs/CHAT_HANDOFF_HEALTH_NUMBERS.md`.

## 2026-10-04 — Adept Restoration Heal Self II and Healing Aura II

DECIDED / IMPLEMENTED; OpenMW gameplay **UNTESTED**. Added living-only Adept Self release spells `requiem_rest_heal_self_2` (instant 40 Health, TEST base cost 40 Magicka) and `requiem_rest_healing_aura_2` (0.4 Health/s for 1200s, TEST base cost 100). Both have 0.45s preparation, Quick/Prepared Normal with equal effect and no Empowered. They reuse `self-buff-direct`, canonical healing/category and common ranked cost/noise/XP. Aura I and II now form one strength-ranked family: equal recast refreshes, stronger replaces weaker, weaker fails before payment, with no stacking; the separate Poison Protection family coexists. The Lua Aura state saves current-version remaining time/rank and clears on source loss, expiry or loss of living eligibility. RU/EN, MWE and cumulative starter catalog now cover **107** public spells. **59/59 LuaJIT model/regression scripts pass**; live cast, cost, visual, UI and save/load behavior still need an OpenMW test. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_ADEPT.md`.

## 2026-10-04 — Apprentice Restoration Healing Touch and Poison Protection

DECIDED / IMPLEMENTED; OpenMW gameplay **UNTESTED**. Added Healing Touch I (`requiem_rest_healing_touch_1`): shared 0.30s channel preparation, retained other living actor at the shared 192-unit Touch reach, 5 Health/s, TEST base upkeep 2 Magicka/s through the common ranked channel-cost path, victim-local Health/VFX and one XP on first actual healing. Range, category, target validity, selection change, common interruption and Magicka depletion stop the channel; full-Health upkeep continues. Added Protection from Poison I (`requiem_rest_protection_poison_1`): 0.30s Self release, TEST base cost 200, one native +15 pp `resistpoison` source for 3600s. A same-family recast refreshes without stacking, stronger family sources supersede weaker ones, and a weaker cast is rejected before charge; Healing Aura coexists. Both spells are living-only with Empowered disabled. Native active-spell lifetime/save/load and the existing Poison Resistance aggregation/cap are reused; the spell does not cure existing poison. RU/EN, MWE and the cumulative 105-spell starter are updated. 58/58 LuaJIT regressions pass; live targeting, VFX/audio, resistance totals, recast, menu pause and save/load still need an OpenMW check. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_APPRENTICE.md`.

## 2026-10-04 — Sunburst collision flash size

IMPLEMENTED / OpenMW appearance UNTESTED. Sunburst's `VFX_RestorationArea` collision flash now uses Fireball's existing impact scale (2.5) and shared area multiplier (3.0), yielding the same effective VFX scale 7.5. This changes presentation only; the 15ft gameplay radius, damage, projectile and actor hit effects are unchanged. The shared transport/visual regression checks cover the emitted scale and rendered VFX option. Compare apparent radii in OpenMW, since the two vanilla area models may have different intrinsic sizes.

## 2026-10-04 — Offensive Restoration Sunfire and Sunburst

DECIDED / IMPLEMENTED; live OpenMW casting, visuals and combat UNTESTED. Added Apprentice Sunfire (TEST 50 non-elemental Sun Health, base cost 30) and Adept Sunburst (TEST 100 Sun Health per visible eligible actor, 15ft radius, base cost 70). Both use the shared prepared/Quick release and Requiem-owned bolt/Ward/Mirror/absorption/damage route; Empowered is off. The canonical Detection category gate accepts undead, including vampires, and daedra before any defense/resource effects; living/construct targets are unaffected. Ordinary effective Magic Resistance and Weakness to Magicka apply, but elemental defenses and control do not. Existing Restoration bolt/hit/area VFX, RU/EN, MWE and 103-spell cumulative starter are connected. Focused LuaJIT model/regression scripts pass, including category/LOS/AoE and Ward/Mirror checks. Verify actual OpenMW launch, scale/colour, sound, cost, defenses, target HUD and kill attribution; no gameplay TESTED claim. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_SUN.md`.

## 2026-10-04 — Disease Cure Touch casting pose

IMPLEMENTED / live OpenMW animation UNTESTED. Both Common and Blight Disease cures on Touch now explicitly select the existing on-target OSSC `eqcastr` pose for Quick and Prepared Normal, as Knock does. Their Self versions keep `quickbuff`. Preparation, payment, native effects, Touch validation, XP and noise are unchanged. Focused profile/route and shared prepared-casting tests pass; verify the pose in first and third person in OpenMW.

## 2026-10-04 — Common and Blight disease cures for Restoration

DECIDED / IMPLEMENTED; OpenMW gameplay, quest interaction and visuals **UNTESTED**. Four Requiem-owned public spells now cure native Common or Blight disease on Self or a living Touch target: Apprentice `requiem_rest_cure_common`/`requiem_rest_cure_common_touch` (TEST base cost 15), Adept `requiem_rest_cure_blight`/`requiem_rest_cure_blight_touch` (TEST base cost 100). All prepare for 0.30s, use standard Quick/Prepared release, matching Restoration mastery and common cost modifiers, and disable Empowered. Touch uses the existing targeted-direct owner, shared 192-unit Touch range and a pending payment reservation refunded for rejected targets; no projectile or hostile defense route is used. Only canonical living actors qualify, including a living summon; vampiric actors and other nonliving categories fail. Native effect separation preserves Corprus and the other disease class; existing quest scripts and vanilla spells are unchanged. RU/EN and MWE cover all four, and the cumulative starter grants 101 public spells. All 54 LuaJIT model/regression scripts pass; test live disease removal, quest recognition, cast/audio/VFX, Magicka refund and categories in OpenMW. See `docs/DESIGN/RESTORATION.md` and `docs/CHAT_HANDOFF_RESTORATION_CURES.md`.

## 2026-10-04 — Elemental Cloaks in the MWE school filter

IMPLEMENTED / live Magic Window Extender UI UNTESTED. The previous native-school correction did not remove Fire/Frost/Lightning Cloaks from MWE's Restoration filter because MWE independently matches any effect school and each Cloak correctly retains one native Restoration-family Resist effect. Requiem now uses MWE's public Spells.registerSpell presentation override for exactly these three spell IDs, exposing only their Destruction selector to the MWE filter. It also removes MWE's duplicate native school line from their tooltip and retains the explicit Requiem Destruction line. The underlying spell record, +10 Resistance, cost and damage are unchanged; no MWE files were edited. Focused LuaJIT filter-override, tooltip/catalog and Cloak regressions pass. Restart OpenMW and verify each Cloak appears under Destruction only.

## 2026-10-04 — Cloak school and Restoration healing follow-up

IMPLEMENTED; OpenMW gameplay/visuals UNTESTED. Fire, Frost and Lightning Cloaks now give their inert Destruction selector enough native school-selection weight to outrank their Restoration-family Resist effect; actual configured cost, defense and damage stay unchanged. Healing Aura I's TEST balance is now 0.2 Health/s for 1200s (20 min), with its 40-Magicka upfront cost unchanged. Heal Self I and Healing Aura I share one actor-centred native Restore Health particle loop while active; it is removed on channel stop or Aura source loss/expiry and reattached after current-version load. RU/EN and MWE show the revised Aura rate/duration. Focused LuaJIT tests pass; inspect cloak school and both healing visuals in a live OpenMW run. See docs/DESIGN/DESTRUCTION.md and docs/DESIGN/RESTORATION.md.

## 2026-10-04 — Novice Restoration healing and base perk branch

DECIDED / IMPLEMENTED; OpenMW gameplay and perk UI **UNTESTED**. Added Heal Self I (10 Health/s concentration, base 5 Magicka/s upkeep) and Healing Aura I (1 Health/s for 120s, base 40 Magicka upfront). Both prepare for 0.30s, support existing Quick/Prepared paths, use common ranked cost modifiers and cannot be empowered. Ordinary Restoration healing is restricted to the canonical living category; the shared helper also rejects vampire players and nonliving NPCs/creatures. Aura is a nonstacking timed self-buff that refreshes on recast, persists its remaining duration in current-version saves, works in combat and clears when the source or eligibility ends. Added five graph-connected mastery ranks and the Apprentice-linked Empowered Restoration perk for future opt-in spells. All balance numbers are TEST / NOT FINAL. RU/EN and MWE updated; cumulative starter grants the spells. Focused LuaJIT model tests pass, but actual OpenMW cast timing, rates, visuals, save/load and UI graph need manual confirmation. See docs/DESIGN/RESTORATION.md and docs/CHAT_HANDOFF_RESTORATION.md.

## 2026-10-04 — Light duration doubled and recast toggles off

DECIDED / IMPLEMENTED; OpenMW gameplay UNTESTED. Apprentice Alteration Light's TEST base duration is now 240s, with Empowered 480s and Stability 360/720s. When any of its four private native-Light variants is active, a completed repeat cast removes that variant instead of refreshing it; a later cast can turn it on again. The common cast still reserves/commits its normal Magicka cost and emits one cast-noise event, but turning the light off applies no new effect and awards no Alteration XP. Other native Light sources are not removed. Quick and Prepared casts retain preparation and the single authoritative release. RU/EN descriptions and MWE durations are updated. Focused model tests cover on/off/on, normal/Empowered/Stability variants, cost, noise, XP and vanilla-Light isolation. Actual lighting removal, UI and sound remain to be tested in OpenMW. See `docs/DESIGN/MAGIC.md` and `docs/CHAT_HANDOFF_ALTERATION_LIGHT.md`.

## 2026-10-04 — Light as Apprentice Alteration

Historical initial implementation, superseded for duration and recast behavior by the entry above. Added one public `requiem_alt_light` spell to the Apprentice Alteration catalog and cumulative starter grant. Its Alteration selector uses the existing Quick/Prepared release, rank/mastery cost, Empowered Alteration, Stability, noise, XP and Magic Window Extender paths. At release, the existing direct self-buff owner applies a private native `light` effect record; the engine handles illumination, duration, dispel and current-version save/load. Vanilla Light and existing Illusion potions/scrolls/spells were not changed. Initial TEST values were cost 25, strength 30, duration 120s and preparation 0.30s. Gameplay and visuals remain UNTESTED.

## 2026-10-04 — Elemental Destruction branch-only progression

DECIDED / IMPLEMENTED; OpenMW perk UI UNTESTED. Cremation, Deep Freeze and Electrostatic Discharge now require only Destruction 50 and their own first-tier elemental perk; Fire/Frost/Lightning Mastery require only Destruction 100 and their own second-tier perk. Adept/Master Destruction rank perks are no longer extra prerequisites. The first elemental perks still require Destruction 25 + Apprentice. All remaining dependencies retain graph lines. The complete requirement lists and owned-parent checks pass focused model tests. This supersedes the prior two-parent second/third-tier design; elemental spell effects and balance values are unchanged.

## 2026-10-04 — First elemental Destruction perk gate correction

IMPLEMENTED; OpenMW UI UNTESTED. The first Fire/Frost/Shock perk in each branch now actually requires Destruction 25 + Apprentice Destruction only. A Lua conditional previously added Master Destruction as an unintended extra requirement even though the visible graph parent was Apprentice. The perk-tree model test checks the complete requirement list for all three first-tier perks. No balance or higher-tier requirements changed.

## 2026-10-04 — Destruction elemental branches

DECIDED / IMPLEMENTED; live OpenMW gameplay **UNTESTED**. Added Pyromancy/Cremation/Fire Mastery, Cryomancy/Deep Freeze/Frost Mastery, and Electromancy/Electrostatic Discharge/Lightning Mastery to the existing Destruction constellation. Skill thresholds 25/50/100 and graph edges are registered; the newer branch-only prerequisite decision above supersedes the original two-parent gates. Caster-owned base-skill scaling (+0.25% per point) and additive Mastery +5% pass through the common owned elemental hit route; the three Mastery perks also give matching ×0.90 spell cost and +25 pp ordinary resistance. Fire Burning is now rank/perk-gated. Successful Frost/Shock hits can trigger distinct 2.0s Freeze/0.45s Shock reaction if raw ordinary resistance is below 25/25/50/75/100 by spell rank, each with a 5s target-wide cooldown. Timed controls clean up on load/death/inactivity and retain cooldowns in current-version saves. RU/EN spell/perk descriptions and MWE status were updated. Model tests pass for power, gating, graph, Ward/absorption, control timers and previous streams/bolts/cloaks. **Next:** test player/NPC/creature action lock and animation/VFX in OpenMW, plus actual 100% raw Resist vs 90% damage cap, MWE fit and channel/one-shot cost. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_ELEMENTAL_PERKS.md`.


## 2026-10-04 — Fire casting sounds aligned with Fireball

DECIDED / IMPLEMENTED; OpenMW audio UNTESTED. Incinerate, Firenova and Fire Storm now use the same `destruction cast` preparation and `destruction hit` release SOUND IDs that Fireball resolves through the existing Destruction school defaults. Only these three overrides changed; Fireball itself, projectile impact sounds, other Fire spells, animation and gameplay remain as before. Fire Storm retains its one-shot preparation playback across the longer ritual to avoid looping the short cue. Focused audio-profile and casting tests pass; compare the four spells by ear in OpenMW. This supersedes the prior `requiem_fire_cast`/`requiem_fire_hit` choice for these three spells.

## 2026-10-04 — Frost Storm movement and Fire Storm friendly fire/audio

DECIDED / IMPLEMENTED; OpenMW gameplay/audio UNTESTED. Frost Storm now permits movement throughout its 2s preparation as well as its channel; Lightning Storm remains rooted during both and Fire Storm remains rooted until its explosion. The common ritual controller uses an explicit per-profile preparation-lock flag. The user's follow-up clarified that Fire Storm is a release spell: it holds at READY after preparation and explodes only after button-up and the animation's release marker. Early button-up still cancels/refunds. Frost/Lightning remain automatic concentration activation after preparation while held. Fire Storm now targets every visible nearby actor except its caster, including neutral and friendly actors, like Firenova; walls still block victims and each hit retains its own defenses/Burning outcome. Fire Storm already selected the same `requiem_fire_cast`/`requiem_fire_hit` IDs as Firenova. Its short Fire preparation WAV had been looped across the longer ritual, so the per-spell audio policy now plays that same cue once; release keeps the Firenova cue. RU/EN descriptions and MWE mechanics reflect the movement, release and target policy. Focused LuaJIT tests pass; check timing, movement, friendly fire and actual sound in OpenMW.

## 2026-10-04 — Chain Lightning cast sound and larger Firenova burst

IMPLEMENTED / gameplay audio and appearance UNTESTED. Chain Lightning now selects the same native `shock cast` preparation and `shock bolt` release SOUND IDs as the other Shock projectiles through the existing per-spell audio maps. Firenova's Fire area VFX scale rises from 6.0 to 9.0 (×1.5), visual only. The requested Firenova cast sound was already configured identically to Incinerate (`requiem_fire_cast`/`requiem_fire_hit`); the latest 04:39 OpenMW log shows successful preparation and release sound calls for Firenova. No additional sound was added, so there is no duplicate cue. Model assertions now lock the audio parity. In-game listening remains necessary to explain the user's perceived difference. Damage, radius, cost, timing and animation remain unchanged.

## 2026-10-04 — Larger Destruction area visuals

DECIDED / IMPLEMENTED / gameplay appearance UNTESTED. Per user request, Firenova's caster-centred Fire area VFX scale doubles from 3.0 to 6.0. The six Adept/Expert projectile spells introduced in the preceding collision-visual pass now render only their vanilla elemental area/collision burst at ×3 its prior size, through shared `destructionProjectiles.areaCollisionVisualScaleMultiplier=3.0`; their actor hit statics and flying bolts are unchanged. Effective area scales are Fireball 7.5, Icesphere/Chain Lightning 3.0, and Incinerate/Icy Lance/Lightning Strike 4.5. This is presentation only: radius and damage do not change. Focused mock tests were updated but could not run because `luajit` is unavailable here; actual OpenMW visuals are UNTESTED.

## 2026-10-04 — Destruction collision visuals, Lightning Ray alignment, Firenova friendly fire

DECIDED / IMPLEMENTED / corrected appearance and gameplay UNTESTED. The latest screenshot shows Lightning Ray's sampled `VFX_LightningHit` particles high above the aimed beam. Its visual samples now use the existing centred Requiem Destruction bolt mesh with Shock particles, including the ray origin; hit/damage geometry is unchanged. Firenova now damages every visible nearby actor regardless of hostility, excluding the caster, and presents the vanilla Fire area collision burst at the caster. The six Adept/Expert projectile spells Fireball, Icesphere, Chain Lightning, Incinerate, Icy Lance and Lightning Strike emit their corresponding vanilla elemental area/collision VFX on contact, while successful victim hits retain the separate native hit VFX. Icesphere limits actor collision bursts to first contact per projectile; Chain Lightning presents each target contact without transition arcs. Native Morrowind.esm magic-effect Area VFX references and STATIC models were inspected read-only. Focused mock tests were updated, but the local `luajit` executable is unavailable, so they have not been executed in this environment. OpenMW visual and damage behavior require a live test.

## 2026-10-04 — Remaining Expert Destruction archetypes (no walls)

DECIDED / IMPLEMENTED / gameplay UNTESTED. Added Firenova (40 Fire, 28ft visible self AoE, cost 100, canonical Burning; its former hostile-only rule is superseded above) and three 100ft hitscan concentration spells: Fireshock (40 Fire Health/s + Burning), Iceshock (40 Frost Health+40 Fatigue/s), Lightning Ray (40 Shock Health+20 Magicka/s, actor piercing). All four use TEST 0.60s Quick/Prepared Normal/Prepared Empowered preparation; earlier Expert bolts keep 0.90s. Channels use 0.10s ticks, 20 base Magicka/s or 40 Empowered before the common cost modifiers. Firenova uses ordinary ×1.5 final Empowered cast cost; damage magnitudes use canonical ×2. Added native Fire burst and sampled Shock beam presentation, RU/EN/MWE, shared Ward/Mirror/absorption/resistance routing, and canonical startup catalog entries (91 unique spells). Focused transport, victim, Ward, timing/FPS, casting and UI LuaJIT checks pass. In-game visuals, cost, aim, hostility, aggression and kill credit remain UNTESTED. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_EXPERT_ARCHETYPES.md`.

## 2026-10-04 — Three Expert Destruction bolts with longer preparation

DECIDED / IMPLEMENTED / gameplay UNTESTED. Added Incinerate (65 Fire + canonical Burning; base cost 90), Icy Lance (35 Frost + 35 physical + 35 Fatigue; cost 100), and Lightning Strike (65 Shock + 32.5 Magicka; cost 90) as direct Expert upgrades of Firebolt/Icy Shard/Lightning Bolt. Shared owned projectile, defender, Ward/Mirror/absorption, armor, Burning, XP/noise and HUD paths are reused. TEST preparation is 0.90s versus Apprentice 0.45s; visual projectile and hit scale 1.5 versus 1.0, while shared collision radius stays 12 world units and speeds stay 3200/3200/6400. Empowered doubles magnitudes for the existing ×1.5 final cast cost. RU/EN, MWE and canonical startup now cover 87 unique spells. Focused LuaJIT projectile, defense, visual, casting, catalog and tooltip checks pass; in-game timing, size, damage, aggression and kill credit remain UNTESTED. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_EXPERT.md`.

## 2026-10-04 — Lightning Cloak visual record correction

IMPLEMENTED / corrected visual gameplay UNTESTED. The latest OpenMW log shows Lightning Cloak starting but repeatedly reporting `VFX_UNAVAILABLE | effect=shockshield | static=nil`; the config used a nonexistent magic-effect ID. Its presentation effect now uses the canonical OpenMW `lightningshield` record, which supplies the intended `VFX_LightningShield` static. The Cloak model test now recognizes only that valid ID and asserts the Lightning VFX is spawned. Damage, resistance, duration, sound and the other two Cloaks are unchanged. LuaJIT Cloak/casting/presentation tests pass; verify the visual in OpenMW before marking it TESTED.

## 2026-10-04 — Elemental casting sounds for Cloaks

IMPLEMENTED / gameplay audio UNTESTED. Fire, Frost and Lightning Cloak now override the common Destruction preparation/release sounds in the existing per-spell casting maps. Fire uses Requiem-owned SOUND aliases pointing to installed vanilla `fireC.wav`/`fireH.wav`; Frost uses native `frost_cast`/`frost_hit`, Lightning native `shock cast`/`shock hit`. No per-tick or persistent aura sound was added. The fire files and Frost/Shock SOUND IDs were verified read-only in the installed game data. Casting mechanics, duration, VFX and damage are unchanged. Focused LuaJIT casting/catalog regressions pass; listen in OpenMW before marking TESTED.

## 2026-10-04 — Adept elemental Cloaks

DECIDED / IMPLEMENTED / gameplay UNTESTED. Added Fire, Frost and Lightning Cloak as three Adept Destruction timed Self spells. The common Quick/Prepared/Empowered release owner pays once (base 60 Magicka before modifiers; empowered ×1.5 final cost), grants one cast XP/noise event and applies a single ordinary +10 Frost/Fire/Shock Resist source respectively. One mutually exclusive player aura lasts 60s, scans hostile `RequiemThreat` actors within 12ft every 0.25s and sends independent 8 Fire, 8 Frost+8 Fatigue or 8 Shock+4 Magicka DPS ticks through the existing Ward/Mirror/absorption/resistance/owned no-stagger hit owner. Empowered doubles only offensive magnitudes. Fire refreshes canonical Burning. Native Shield effects are not applied; only their verified vanilla Shield hit statics supply looping visuals. Current-version save/load, replacement, source-loss/Dispel detection, death and expiry cleanup are implemented. Startup catalog now has 84 unique spells including the existing three supplemental IDs; RU/EN and MWE mechanics were updated. All values remain TEST / NOT FINAL. LuaJIT models and related regressions pass; in-game visuals, actual hostility, cost, Ward/Mirror, Dispel and kill attribution remain to be tested. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_CLOAKS.md`.

## 2026-10-04 — Adept Destruction presentation adjustments

IMPLEMENTED / gameplay UNTESTED. By user request, Icesphere now uses the same native `frost_cast` preparation and `frost_bolt` release cues as Icy Shard in the shared Quick/Prepared audio owner. Chain Lightning no longer emits or registers the sampled VFX between targets; its initial projectile, impact VFX, target selection and damage remain. Fireball's flying-bolt TEST visual scale increases from 1.25 to 3.0; explosion impact scale, 15ft damage radius and hit resolution remain unchanged. Focused LuaJIT Adept transport/VFX checks pass; actual sound and visual size need OpenMW confirmation. No external mod or asset changed.

## 2026-10-04 — Adept Destruction group spells

DECIDED / IMPLEMENTED / gameplay UNTESTED. Added Fireball, Icesphere and Chain Lightning as Adept release spells through the existing Destruction profiles, owned elemental transport/receiver, Ward/Mirror, absorption, cost, XP, noise and MWE paths. Fireball is a 40 Fire impact AoE at 15ft and shares canonical Burning; Icesphere is a slow 8ft piercing moving Frost Health/Fatigue zone at 40+40/s with 0.10s frame-independent ticks; Chain Lightning deals 40 Shock Health+20 Magicka to up to four distinct visible actors within 18ft per jump and can start from geometry. The initial TEST costs are 60/70/75; Empowered doubles magnitudes for ×1.5 final cost. RU/EN tooltip and startup catalog now contain 81 unique spells including three supplemental IDs. Focused LuaJIT transport, defender, Ward/Mirror, visual, casting and presentation regressions pass. Manual OpenMW combat, VFX/arc, timing, costs, aggression/kill credit and HUD still need testing. No runes/Cloaks, new external assets or third-party edits. See `docs/DESIGN/DESTRUCTION.md` and `docs/CHAT_HANDOFF_DESTRUCTION_ADEPT.md`.

## 2026-10-04 — Native elemental cues for Icy Shard and both Shock bolts

IMPLEMENTED / audio gameplay UNTESTED. The user confirms the previous first-person bolt aim fix now flies correctly in game; mark only that alignment observation TESTED, not all four projectile combat/visual behaviors. The three Apprentice spells previously shared `destruction cast` on preparation and the long `destruction hit` one-shot on release. Morrowind.esm contains `frost_cast`/`frost_bolt` and `shock cast`/`shock bolt` SOUND records backed by the installed native WAVs. The existing casting controller now accepts per-spell IDs ahead of school defaults: Icy Shard uses the Frost pair; Lightning Bolt and Lightning Jolt both use the Shock pair. The latter was added after the user pointed out its omission. Quick, Prepared Normal and Empowered all pass through this owner. Impact and looping flight sounds, other spells, damage and speeds are unchanged. IDs were verified against local Morrowind.esm; focused casting/profile checks pass. Listen in OpenMW before marking the new sound choice TESTED; no external files changed.

## 2026-10-04 — Prepared Normal Apprentice bolts aim away from the reticle

IMPLEMENTED correction / gameplay UNTESTED. The user confirmed Quick and Empowered bolts fly correctly, but the standard Prepared Normal release still misses after the Frost mesh correction. The 01:38–01:39 log provides the distinction: at 3456×2168, viewport centre is (1728,1084); a Quick Icy Shard `AIM` projects near (1733,1083), while Prepared Normal examples project around (1770,1129) and once (1986,1340). Early `FLIGHT` samples stay near those same displaced screen coordinates, so the owned straight-flight transport is following a wrong launch ray rather than veering later. OpenMW 0.51's `viewportToWorldVector` obtains a point through the inverse view matrix but subtracts `camera.getPosition()`; those origins can diverge while prepared casting animation moves the camera. `elemental_projectile_aim.resolveBolt` now obtains both eye and forward direction from the inverse of `camera.getViewTransform()`, the matrix used by rendering. This applies to first-person owned Apprentice bolts in all cast modes; Quick/Empowered should remain equivalent when the two origins coincide. Third-person aim, accepted 3200/6400 speeds, collision, damage and VFX are unchanged. Focused mismatch/aim, animation-controller, VFX and catalog suites pass; real-game alignment still needs a new test. Prior Frost recentering did not fix this cast-mode issue; no external files changed.

## 2026-10-04 — Icy Shard still appears to miss the reticle

KNOWN ISSUE in the preceding build; new correction IMPLEMENTED / gameplay UNTESTED. User accepts the updated flight speeds but reports continued apparent miss. The 01:05 OpenMW log shows `requiem_icy_shard` casts. Last task centred the Fire/Shock particle model, not Frost; the Frost model's `GeoSphere01` core is offset from its root. `elemental_bolt_frost_centered.nif` is now a Requiem-owned copy with that core at the world VFX origin, selected only for the Apprentice Icy Shard. Speed remains 3200. A bounded `AIM` projection and three `FLIGHT` projections per bolt now log the physical ray's screen coordinates without per-frame spam. The next OpenMW run should establish whether a remaining offset belongs to the model or the physical aim/camera mode. No current-run screenshot was provided, so visual success is not claimed. `niftest` and focused LuaJIT suites pass; external mods stay read-only.

## 2026-10-04 — Apprentice bolt VFX drift after screenshots 024–027

IMPLEMENTED / gameplay UNTESTED. The user observed a visually veering projectile after the new camera-centred launch. The owned transport keeps an invariant direction; the visible Fire/Shock source NIF instead has displaced emitter/particle nodes and lateral particle motion. The Requiem-only `meshes/requiem/elemental_bolt_straight.nif` pins those nodes and initial/emitted particles to the centre without changing the original texture override or scale. Only the four Apprentice bolt visual profiles can select the copy; Firebolt and both Shock bolts do, while the Frost mesh and all Novice streams remain unchanged. TEST speeds are Fire/Frost 3200 and Shock Bolt/Jolt 6400 world units/s. Model tests and OpenMW `niftest` pass. The screenshots prove the preceding visual defect, not that the new asset looks correct in game. Next: test visible alignment, visual continuity and impact location in OpenMW, at rest and while turning the camera.

## 2026-10-04 — Apprentice bolt reticle correction after screenshots 019–023

IMPLEMENTED / gameplay UNTESTED. The user observed that the full-size, original-speed Firebolt still flew visibly below the first-person crosshair. Screenshots 020–023 show a near-vertical offset with little horizontal drift, matching the previous actor-torso origin and actor-forward path. Only the four owned Apprentice Destruction bolts now use `resolveBolt`: in first person, a projectile starts 35 units forward on the camera-centre ray and continues exactly along it, with a short obstruction check. In third person it uses the existing actor-centred origin and rotation. There is no 25/75ft aim-convergence or combat range cap. TEST speeds are Fire 1600, Frost 1100, Lightning Bolt/Jolt 3200 world units/s; damage/cost/visual scale and per-frame updates are unchanged. Focused LuaJIT first/third-person geometry, pitched reticle, blocked muzzle, release, catalog, owned-hit and stream regressions pass. Next: check impacts and visible travel in OpenMW in both camera modes, especially from first person near a wall. The screenshots confirm the previous bug, not the corrected build.

## 2026-10-03 — Apprentice projectile centre, range and visual speed

PARTIALLY TESTED / SUPERSEDED first-person aim and speed by the newer correction above. The user replaced the earlier hand-origin aim adjustment: Apprentice bolts launched centrally from the torso along actor orientation, with no 75ft gameplay cap and only OpenMW-parity 72000-unit offscreen cleanup. Fire/Frost/Shock speeds followed the original effect records at 1250/800/1000 units/s; visual scale 1.0 restored the original-size model and VFX position updated each frame. Screenshots 019–023 then exposed a persistent first-person below-reticle path, and the user requested faster flight. Those aim/speed values are historical. Fire still uses the vanilla Fireball bolt mesh and particles. The world VFX API exposes spawn/remove, not a position setter; the visual is re-created at each updated point.

## 2026-10-03 — Apprentice projectile aim after screenshot018

HISTORICAL / SUPERSEDED by the newer user direction above. The user showed Firebolt offset right/down from the first-person reticle. The interim 25ft convergence adjustment was implemented but not game-tested before the user chose native-style central launch without a 75ft cap. Streams retain their original hand aim; bolts no longer use the interim convergence rule.

## 2026-10-03 — Apprentice Destruction bolts

DECIDED / IMPLEMENTED / gameplay UNTESTED. Firebolt, Icy Shard, Lightning Bolt and Lightning Jolt are now Apprentice catalog spells and startup grants (78 unique spells in the cumulative test library, including three additional non-catalog entries). Existing release controller pays once and handles Quick/Prepared/Empowered; the owned stream ray/visual transport now supports non-piercing one-shot bolts. The existing victim-local elemental resolver, Ward/Mirror, Spell Absorption and tagged damage route apply one protection outcome to all components. Firebolt shares the Firesparks Burning state; Icy Shard adds canonical armor-mitigated physical damage after magical acceptance; Shock secondary Magicka shares the elemental multiplier; Jolt stores one 30s state per caster with snapshot resistance, current-version save/load and no tick defense rerolls. TEST values, RU/EN and MWE mechanics are in config/localization; no runes or external-mod edits. LuaJIT hit, Ward and stream regressions pass. Manual OpenMW testing remains: VFX/aim/impact, 22/28/22/24 base cost before modifiers, 3200/16000 speed difference, Quick/Prepared/Empowered, Ward/Mirror/absorption, first-actor/wall stop, armor mitigation, Jolt refresh/save-load/death, aggression/kill credit and HUD. Explicit Dispel cancellation of owned Jolt is not supported by the current timed-state interface.

## 2026-10-03 — Corrected Lightning Sparks flying model after screenshot test

The user supplied screenshots 015–017 from OpenMW: a pale Shock visual sits far above the reticle and the casting hand, whereas Fire/Frost fly acceptably. The 22:32 log confirms the preceding `VFX_LightningHit` model resolved (`meshes/e/lightningbolts.nif`); there is no missing-VFX or damage error. That record is a *hit* effect, not a bolt, and its embedded presentation is unsuitable for moving along the ray. The Shock profile now uses the same `VFX_DestructBolt` weapon record and `w/magic_target_dst.NIF` mesh as working Fire, with Shock Damage's own particle texture. `VFX_LightningHit` remains the impact effect and retains its native textures. Shared ray, 16000-unit/s hit speed, 0.12s visual flight, damage, upkeep and the target resource HUD are unchanged; bolt scale returns to the shared 0.25. LuaJIT visual and transport checks pass. This is an IMPLEMENTED correction; alignment in a new OpenMW run remains UNTESTED. The preceding entry describes the unsuccessful first visual choice.

## 2026-10-03 — Shock bolt visibility and temporary three-resource target HUD

IMPLEMENTED / new visuals and HUD gameplay UNTESTED. The user's OpenMW log confirmed Lightning Sparks reached Dremora and applied 2 Health + 2 Magicka per normal segment, but the global visual owner emitted `BOLT_VFX_UNAVAILABLE | effect=shockdamage`. Vanilla Shock Damage has no Bolt Static in Morrowind.esm; its `VFX_LightningHit` static points to `e/Lightningbolts.NIF` in Morrowind.bsa. The Shock profile now selects that record explicitly, keeps its own textures, uses TEST scale 0.65, and animates the visual from muzzle to resolved endpoint for TEST 0.12s while physical delivery retains speed 16000. The model was extracted to `/private/tmp` for read-only inspection and parsed by OpenMW `niftest`. LuaJIT tests verify the missing-bolt-record case and that a fast Shock hit leaves a moving visual before it is retired. Real on-screen appearance remains UNTESTED.

At the user's renewed request, restored a Requiem-only temporary target HUD for owned stream hits. It shows the target's name and live Health, Magicka and Fatigue bars/values, refreshes on direct or Fire Burning damage from the player, and expires 2s after the last hit. Absorbed and Ward-blocked hits do not trigger it. It clears on load/inactive. This supersedes the former user preference to remove the substitute Health-only bar; it still does not activate OpenMW's native enemy bar. UI dimensions, colors and lifetime are in `balance_config.targetResourcesHud`; model tests cover all three live stats, refresh/expiry/load and successful-versus-absorbed hit gating. Appearance in OpenMW is UNTESTED. No external mod changed. Next: manually verify the Shock bolt in first/third person and the three bars against the automatic Dremora lineup, then audit `openmw.log`.

## 2026-10-03 — Fire and Shock migrated to the shared owned target-stream route

FINAL design / IMPLEMENTED / gameplay UNTESTED. The user clarified that the request is a full Fire/Shock migration, not an extra absorption particle overlay. All three Destruction streams now use the former Icewind ray and victim-side outcome as one shared Requiem-owned implementation. The paid concentration owner still handles preparation, Quick/Empowered mode, Magicka, sound, XP and release. The SFP stream backend was unregistered and removed; no segment applies a second native spell. Fire's existing 5/s for 3s Burning becomes one refreshable actor-local state, saved/loaded in the current implementation and governed by the successful Fire hit's elemental multiplier. Frost Health/Fatigue and Shock Health/Magicka use one resistance/absorption outcome per hit. The existing Ward owner now charges the combined base magnitude of a hit. RU/EN descriptions and MWE mechanics expose the secondary resource damage. Generic Fire/Frost/Shock bolt/impact VFX and Fire's continuous Burning VFX use the existing effect records; their real appearance is UNTESTED. A new permanent project rule requires future targeted streams to extend this template. Focused LuaJIT tests cover shared transport, 30/60/144 FPS emission, Fire burn/refresh/save-load/VFX cleanup, Shock Magicka loss, absorption, Ward, VFX selection and interruption. Real OpenMW combat, burning visuals, native enemy-bar loss on the newly owned Fire/Shock routes, kill attribution and moving-target animation remain to be tested. Next: use the automatic Dremora lineup on a new debug start; cast Fire/Shock at normal and `absorb80`, then exit for an `openmw.log` audit of applied Health/Magicka and absorbed hits. Older SFP-only and Icewind-prototype notes below are historical.

## 2026-10-03 — Particles on successful Spell Absorption

IMPLEMENTED / visual gameplay UNTESTED. OpenMW's native spell pipeline already plays the `VFX_Absorb` visual on the actor whose incoming spell was absorbed. The Requiem-owned Icewind hit resolver bypasses that native spell application, so its successful `absorb` outcome now plays the same one-shot static VFX through the victim's local animation API. The existing victim script covers PLAYER, NPC and CREATURE. Ward veto, ordinary damage and failed absorption do not trigger the pulse. A developer-configured 0.30s per-target presentation throttle prevents 10 Hz Icewind segments from piling up effects; it does not affect absorption rolls, damage or Magicka. LuaJIT model tests pass for all three actor types, but particle appearance and attachment still need an OpenMW visual test. No third-party mod was changed.

## 2026-10-03 — Icewind absorption confirmed in live log

PARTIALLY TESTED. The 21:16–21:17 OpenMW run confirmed the current `absorb80` CREATURE fixture: `READY | confirmed=true | absorbSource=80.0 | absorb=80.0`. For its first five logged Icewind collisions, segments 1, 3, 4 and 5 emitted `ABSORB | chance=80.0`; segment 2 passed and its delayed `APPLIED` sample showed 2.00/2.00 Health damage. Thus the Requiem-owned Icewind absorption resolver now works on this test creature and is probabilistic, not invulnerability. Bounded ABSORB logging is not a measured long-run rate; native/SFP spell absorption on other incoming spells remains separately UNTESTED. No code or balance value changed in this log audit. The movement-animation fix still needs visual user confirmation; the log alone does not prove the running pose.

## 2026-10-03 — Icewind sliding and missing absorption source

IMPLEMENTED / gameplay UNTESTED. The latest run still had `absorb80` at `confirmed=false | absorb=0.0`, so it did **not** demonstrate working absorption; ordinary Icewind damage to that Dremora was expected from the effective 0% chance. The automatic fixture now uses the canonical custom `requiem_spell_absorption` source. `attribute_effects.lua` applies the same pooled/capped native 80% Spell Absorption to CREATURE as PLAYER/NPC. The next run should report `absorbSource=80.0 | absorb=80.0` and bounded `[Requiem:IcewindPrototype] ABSORB` events for some hits; 80% is a chance, so individual hits can pass. This needs an OpenMW test.

The user's sliding report invalidates the previous animation-only fix below. OpenMW 0.51 sets internal HitRecovery for each damaging attributed `onHit`, even if its `hit*` animation is skipped. The owned Icewind adapter now sends a zero-damage attributed contact for aggression and a separate nonlethal damage `onHit` without an attacker; this avoids the engine HitRecovery branch. The lethal segment retains the attacker, using a victim-local queued-damage ledger because OpenMW applies `HitAction` later. The old animation skip was removed. LuaJIT models cover nonlethal no-recovery, two deferred hits with lethal attribution, creature absorption pool/cap, fixture and stream regressions; actual moving/running animation, NPC hostility, kill credit and audio remain UNTESTED. No external mod changed. Next: run Icewind against moving Dremora, check `READY` for absorb80, observe repeated absorption/no-loss outcomes, kill fragile, exit and audit log.

## 2026-10-03 — Historical animation-only Icewind response (superseded above)

DECIDED / IMPLEMENTED / gameplay UNTESTED: the owned Icewind prototype currently sends each 0.1s Frost segment through attributed `Combat.onHit`. Unlike SFP-delivered Lightning Sparks, this also requests OpenMW's native hit-recovery animation, causing repeated stagger-lock. Only explicitly tagged Requiem-resolved elemental hits now queue a `STREAM_NO_STAGGER` response in the existing Requiem Combat/Impact owner. Its AnimationController hook sets `options.skip=true` for the matching `hit*`/`swimhit*` recovery animation. OpenMW still receives the same hit for Health/Fatigue damage, hostility and kill attribution; physical Impact, native spells, knockout/death, projectile/VFX and cost are unchanged. The engine may retain a brief internal HitRecovery state until its next update, so live movement/attack continuity still needs checking. Focused LuaJIT callback model and existing owned-hit/transport models pass; no third-party file changed.

## 2026-10-03 — Damage numbers absent; native hit sound remained

PARTIALLY TESTED from the 20:31–20:32 game log: all three damage-number scripts loaded, and owned Icewind still applied observed Health loss (2 normal, 1 at Frost Resist 50, 3 at Frost Weakness 50). No Requiem Lua error appears. The user did not see red numbers and still heard hits. Removing Requiem's `frost hit` was insufficient: installed OpenMW 0.51's bundled Combat handler independently plays `Health Damage` on each successful `Combat.onHit` with Health loss.

IMPLEMENTED / gameplay UNTESTED follow-up: after the tagged owned elemental hit completes, Requiem stops only `Health Damage` on that victim through OpenMW's public sound API. Two bounded `NATIVE_HIT_SOUND` logs sample playback before/after the stop. The native hit tail still handles damage, hostility and kill credit; engine grunt/pain audio may remain. The debug HUD now calibrates projected coordinates from the camera-centre ray as the existing Detect HUD does, and no longer discards events based on UI mode/HUD visibility, which can be unreliable with UI overhauls. The HUD layer owns ordinary visibility. Bounded sampler/relay/HUD logs will identify the first broken stage on the next run. LuaJIT model tests pass through the installed OpenMW dylib; audio and HUD display require a new game test. No third-party files changed.

## 2026-10-03 — Latest Icewind log; silent impacts and floating damage diagnostics

Log audit `openmw.log` 20:16–20:17: six Dremora spawned and five defense setups reported `confirmed=true`; `absorb80` again remained `confirmed=false | absorb=0.0`, so that scenario cannot test absorption. Actual delayed Icewind Health deltas match 2.00 normal, 0.20 at Frost Resist 90 and 3.00 at Frost Weakness 50 in the sampled hits. Fragile 8-Health Dremora died after four 2.00 hits. `IMPACT_SOUND_READY | sound=frost hit` shows the extra impact sound was Requiem's explicit Icewind `playSound3d`, unlike the SFP stream path, which passes empty cast/bolt/impact sounds. Later negative Fatigue deltas are diagnostic noise from resource changes between samples; Health samples remain the stronger evidence. No Requiem Lua error was logged; Lua Physics Engine had an unrelated `onInit` error and remains read-only. These observations are PARTIALLY TESTED for the existing build; they do not test the new changes below or prove that a 100% CREATURE source is clamped, since the current fixture itself requests 90%.

IMPLEMENTED / gameplay UNTESTED: removed Icewind's manually played `frost hit`, retaining throttled impact VFX. Added developer-configured floating red Health-loss numbers over nearby NPCs/creatures. A victim-local sampler observes actual current Health after engine processing, groups losses over 0.18s, and sends the result through a global relay to a player HUD. It does not use the spell's requested damage, create a health bar, alter combat damage or attribute damage to the player. Heals and changes in maximum Health are ignored. Numbers follow the actor via camera projection, fade/rise, and clear on load/inactive. All displayed values are TEST / NOT FINAL in `balance_config.lua`; model tests pass, but appearance and event delivery require an OpenMW run. See the newer correction above for projection and sound handling.

## 2026-10-03 — Requiem-only reflection; cap applied to creatures

DECIDED / IMPLEMENTED / gameplay UNTESTED. Native Reflect is no longer registered as Mirror's hidden guard and is not used for Icewind actor resolution or the automatic Dremora test. The global native-reflection probe/hook has been removed; existing player guard removal on init/load/start/stop is retained for cleanup. Existing vanilla/third-party native Reflect sources on PLAYER/NPC/CREATURE are neutralized by a tracked local correction at the next 0.1s update, without editing their records; the immediate post-application window needs gameplay verification. The starter now produces six Dremora: normal, resist50, resist90, weak50, absorb80, fragile. SFP Ward/Mirror and the owned Icewind player Ward check remain. `KNOWN ISSUE`: vanilla/engine magic projectiles cannot currently be reflected by Mirror without the removed native fallback in OpenMW 0.51; NPC Requiem Mirror provider is also pending. Do not reintroduce native Reflect to hide either gap.

The same existing resistance cap logic is registered for CREATURE and only clamps Magic/Fire/Frost/Shock on that actor type, with 90% elemental maximum from developer config. That is why the earlier 100%-resistant Dremora took no damage: its CREATURE type never ran the PLAYER/NPC cap script. The `resist90` fixture should still take 0.2 Health and Fatigue per normal 2+2 Icewind segment if live delivery agrees. LuaJIT focused model/regression tests pass; a fresh OpenMW run is required before calling this gameplay TESTED. The older seven-target reports below describe previous builds.

## 2026-10-03 — Icewind no-damage Dremora identified; Frost fixture corrected

DECIDED / IMPLEMENTED / correction gameplay UNTESTED. The 16:33–16:34 OpenMW run had two distinct no-damage test targets: slot 3 (`resist100`) showed effective Frost Resist 100 and `APPLIED health=0.00/0.00`; slot 6 (`reflect100`) emitted Reflect events and avoided damage. The reflected return was still sampled as 0 player Health lost against 2 requested, so its outgoing effect remains a KNOWN ISSUE. Requiem's ordinary elemental-resistance cap is 90% for PLAYER/NPC; the Dremora CREATURE fixture used a direct native 100% Ability outside that cap. Changed the fixture to `resist90`, 90% native resistance and RU/EN label. A normal 2-Health Icewind segment should now resolve to 0.2 Health on that target, subject to live verification. The fixture checks the owned hit resolver at 90%; it does not itself prove the PLAYER/NPC cap runtime. Slot 5 `absorb80` again logged `confirmed=false | absorb=0` and took normal damage. No casting, resolver or other target balance changed.

## 2026-10-03 — Icewind absorption fixture aligned with the 80% cap

DECIDED / IMPLEMENTED / live UNTESTED after correction. The user correctly pointed out that Requiem caps pooled Spell Absorption at 80% (`characterSheet.caps.spellAbsorptionPercent`). The temporary Icewind Dremora fixture had incorrectly requested a direct native `spellabsorption` ability of 100% and called the slot `absorb100`; that did not test the canonical capped pool. It is now named `absorb80`, with an 80% requested native ability and RU/EN label. The fourth/fifth target order and all other test values are unchanged. The fixture remains a CREATURE; the current pooled-cap runtime in `attribute_effects.lua` runs on PLAYER/NPC, so this fixture tests the owned hit resolver against an effective 80% native effect, **not** the pooling/cap implementation itself. The previous live log showed its 100% version never became effective (`absorb=0`), so the new 80% fixture must reach `READY | confirmed=true | absorb=80` before any absorption outcomes can be interpreted. Do not claim the rename fixes that readiness failure. LuaJIT fixture and resolver models pass; OpenMW retest pending.

## 2026-10-03 — Native target-bar explanation and latest Icewind log audit

DECIDED / IMPLEMENTED: at the user's request, the experimental Requiem target-Health HUD was removed completely (script, manifest entry, event, config and tests). OpenMW's normal enemy bar is selected inside native spellcasting; the current owned Icewind ray uses `Combat.onHit` and cannot call the native `setEnemy` through the installed public Lua API. The user prefers no substitute bar. Damage, sound, VFX, test fixtures and other casting behavior are unchanged.

The 14:46–14:48 OpenMW log confirms all seven Dremora spawned and six defense setups became effective. On normal, Resist 50 and Weakness 50 targets, sampled Health loss matches the intended 2/1/3 per single hit; Resist 100 samples lose 0 Health. The fragile 8-Health target died after four 2-Health hits. Four Reflect events were emitted, but each sampled player Health delta was 0 against 2 expected; reflected damage is **not** yet proven to affect the player. The Absorb 100 fixture remained `confirmed=false | absorb=0`, and its target took normal damage; absorption cannot be evaluated from this run. One batched two-hit sample reported only 2 Health lost against 4 expected; distinguish dropped delivery from delayed sampling before claiming parity. Later Fatigue diagnostics are confounded by regeneration and/or depletion, including positive deltas with 0 expected at Resist 100; they do not establish secondary-resource parity. Frost bolt VFX and impact sound initialized. An unrelated Lua Physics Engine `onInit` error occurred in that external mod; leave it read-only. Current owned prototype remains a temporary test build, not production-validated.

## 2026-10-03 — Icewind lineup registration and temporary visual/audio pass

IMPLEMENTED / gameplay UNTESTED for this correction. The user's 14:09–14:11 OpenMW log confirms only slot 1 appeared because `actor:addScript('scripts/Requiem/icewind_test_actor.lua')` failed with `Unknown script`. OpenMW requires dynamically attached local scripts to be declared `CUSTOM` in `.omwscripts`; the registration is now present and the starter regression asserts it. The user's single Dremora was the partially created first target, not evidence that the seven-target placement was hidden. Restart the usual debug test to verify seven `READY | confirmed=true` logs; no console commands are needed.

The owned Icewind ray now emits Requiem-only visual events for a moving vanilla Frost bolt model, cleans each visual on geometry stop/channel reset/load, and adds a throttled Frost impact VFX/sound to resolved damaging hits. No SFP spell or native active effect is used for visuals, so no second absorption roll is introduced. TEST config: visual position update every 0.05s at scale 0.25; impact sound at most once per target per 0.35s, volume 0.25. Model tests pass, but visual appearance, performance and sound quality need live review. OpenMW's native `Combat.onHit` can still play victim pain dialogue for each damaging hit; its source contains no per-hit mute field. Do not remove the attributed hit path merely to suppress this without proving aggression and kill-credit parity. Reflected return still has no traveling bolt. External mods remain read-only.

## 2026-10-03 — Automatic Icewind defense test lineup

DECIDED / IMPLEMENTED / gameplay UNTESTED. The user rejected command-driven test setup after OpenMW rejected both `lua rqice ...` and standalone `rqice ...`. The earlier `lua` form also exposed a missing console-color argument and an illegal global-context AI stat write; those command scripts and the runtime gate have now been removed. The existing enabled Alteration starter automatically creates seven neutralized Dremora in one row 350 units ahead, spaced 120 units apart. From left to right: normal, Frost Resist 50, Frost Resist 90, Frost Weakness 50, Spell Absorption 80, Reflect 100, and fragile (8 Health). The native defense abilities are Requiem-owned; actor-local setup sets resources and AI. The start script logs slot/scenario/position, then sends actor-local configuration after a 0.25s delay so the newly attached script can initialize; each actor logs effective `READY` magnitudes. It saves actor references and any pending configuration, and does not duplicate a complete lineup after current-version load. Actor-local scenario state is saved and re-logged on load. No console commands or automatic incoming attack remain.

For this temporary focused build `icewindPrototype.enabled=true`, so Icewind uses the Requiem-owned ray and Health+Fatigue resolver without user setup; Fire/Shock still use SFP. Restore this flag and `testHarness.autoSpawn` to false after the live defense audit. Existing channel input, upkeep, animation and XP are unchanged. LuaJIT model/regression tests pass, but automatic spawning and defense outcomes require a new OpenMW run. The prototype still has no moving/reflected bolt and is not promoted to production. No third-party mod changed.

## 2026-10-03 — Icewind follow-up live test complete; prototype disabled

PARTIALLY TESTED. The 12:37–12:38 OpenMW run confirmed native application through the owned Icewind prototype. Four consecutive hits on a scrib each removed 2.00 Health; early Fatigue loss was 1.97–1.98 of the intended 2.00 after intervening regeneration. The scrib was `dead=true` on the fourth 2.00-Health hit. Two further NPC hits on Farusea Salas removed 2.00 Health and about 1.97 Fatigue each. The earlier run separately confirmed NPC hostility/COMBAT from this hit path. No Requiem Lua failure occurred in either run. These observations validate basic creature/NPC hit delivery and victim death, **not** player kill credit, resistance/absorption/reflection/Ward behavior, multi-target parity, visuals or save/load.

Later Farusea Fatigue samples of 1.39 and 0.10 were logged as mismatches against a flat 2.00 expectation after Fatigue became scarce. OpenMW's hit passes Fatigue damage, while Requiem's natural-regeneration correction clamps depleted Fatigue to zero; the remaining observed delta cannot equal 2.00. The dormant diagnostic now labels such samples `fatigueLimited=true` and excludes them from mismatch alarms while keeping the raw values visible. Model regression covers this case. The focused game test is complete: `destructionStreams.icewindPrototype.enabled=false` again, so Icewind returns to its SFP/native Health-only production path. Owned Icewind Fatigue secondary remains developer-only; Lightning Sparks secondary remains disabled. The owned prototype still lacks moving/reflected projectile VFX and live defense parity.

## 2026-10-03 — Icewind first live log audit and corrected damage diagnostics

PARTIALLY TESTED / follow-up pending. The 12:27–12:28 OpenMW run contains four owned Icewind starts, logged actor collisions and normal channel stops. Native hit handling provoked two NPCs and both entered COMBAT, so the Requiem ray reached actors and the attributed hit caused hostility. The eight `RESULT` samples all reported expected 2 Health/2 Fatigue versus observed 0/0 **inside the hit event**. That comparison was invalid: OpenMW 0.51's `Actor._onHit` queues a native `HitAction`, so dynamic stats cannot be read synchronously to verify damage. OpenMW's NPC `onHit` source applies Health/Fatigue and records the attacker/kill, but exact live stat deltas and kill attribution remain unverified by this log. No Requiem Lua failure appears during Icewind; an unrelated Lua Physics Engine `onInit` error is present at startup.

The prototype now accumulates queued hit damage and logs `APPLIED` after two actor updates, including expected and observed Health/Fatigue deltas. A mocked delayed `HitAction` regression passes. `icewindPrototype.enabled=true` stays on **only for this immediate follow-up test**; Fire/Shock remain on SFP. Retest one living target for several Icewind hits, then exit and inspect `APPLIED`; restore the flag to false after this audit because moving bolt/reflected return and defense parity are still incomplete. Do not mark exact damage, creature hits, kill credit, Ward, absorption, reflection or save/load TESTED from the first run.

## 2026-10-03 — Icewind temporary manual-test mode

IMPLEMENTED / gameplay UNTESTED. `destructionStreams.icewindPrototype.enabled=true` temporarily routes only Icewind through the Requiem-owned ray for a controlled game test; Fire and Shock still use the established SFP path. The owned ray now approximates SFP's five-ray volume (centre plus ±right/±up at 12 units), chooses the centre when it hits, chooses the nearest side when the centre is clear, and ignores equally near opposite doorway edges. Target-local logs show base damage, Frost resistance/weakness, expected and observed Health/Fatigue deltas, mismatch and death for the first four hits per target, plus a few mismatch samples. The existing channel/animation/cost/XP owner is unchanged. LuaJIT model/regression tests PASS for geometry, resource deltas, Ward and the established SFP path; actual gameplay is UNTESTED. Manual check: restart OpenMW, channel Icewind at a living NPC or creature long enough for several hits, check Health/Fatigue and aggression, kill a target, then exit so `openmw.log` is ready for audit. A visible moving Icewind bolt is absent in this temporary mode. Return the flag to false after this focused test unless later work completes visual/reflection parity.

## 2026-10-03 — Icewind owned-hit application and Ward integration

IMPLEMENTED in the disabled developer prototype / gameplay UNTESTED. The Requiem-owned Icewind ray now routes resolved Health/Fatigue hits through victim-local `Combat.onHit` with attacker and Magic source. Its explicit tag makes the existing Requiem Combat interface skip physical armor and difficulty for that hit only; OpenMW's on-hit tail is expected to own aggression, hit response and kill attribution, but those consequences need an in-game check. NPC and creature targets are supported. A player-target event first consults the current global Ward owner: sufficient WardPower blocks both damage components, Mirror returns an immediate unreflectable actor hit, and Ward break passes the hit through. A transient native Reflect guard still awaiting removal after break is subtracted from this specific hit's Reflect chance. No SFP spell or second native absorption roll is added. Model tests `test_elemental_hit_delivery`, `test_icewind_prototype`, `test_wards` and `test_destruction_streams` PASS under the installed OpenMW LuaJIT. The prototype still has a center-only ray, no moving VFX, no reflected projectile and no game proof, so `icewindPrototype.enabled=false` and production Icewind remains SFP/native. External dependencies unchanged.

## 2026-10-03 — Isolated Requiem-owned Icewind hit prototype

IMPLEMENTED as developer-only prototype / gameplay UNTESTED, not a production migration. User approved a one-spell proof of concept after the SFP hook audit. `destructionStreams.icewindPrototype.enabled=false` preserves the existing SFP/native Icewind by default. When explicitly enabled, the existing paid channel emits Requiem player-local ray segments instead of SFP spells; a victim-local receiver applies a common Frost multiplier to Health and Fatigue from one reflect/absorb decision. The path does not call `activeSpells:add` or `Combat.onHit`, so it cannot create a second native absorption roll or unintended armor adjustment. Model tests cover two NPC pierces, wall stop, resistance, absorption, reflected return, 30/60/144 FPS, empowered damage, cancellation and disabled default.

This is deliberately **not ready for promotion**: no flying VFX, only a center ray rather than current SFP projectile volume, no Ward integration, reflected projectile/impact presentation, kill/AI attribution or gameplay proof. A reflected NPC hit returns one actor event to the player and suppresses a second Reflect roll, but has no return projectile. The installed OpenMW 0.51 default `Combat.onHit` handler unconditionally applies armor and difficulty to successful Health damage, including Magic source, so it cannot be used to apply already resolved elemental damage unchanged. The prototype currently writes dynamic Health/Fatigue directly and must remain opt-in until those semantics are solved. See DESIGN/DESTRUCTION.md.

## 2026-10-01 — SFP `onEffectApplied` audit for Frost/Shock secondary damage

KNOWN ISSUE / hybrid route rejected by source-level audit; gameplay unchanged. Installed SFP sends `I.MagExp.onEffectApplied(actor, effect)` synchronously and queues `MagExp_OnEffectApplied {actor,effect}` after `Actor.activeSpells:add` returns. The effect payload identifies the stream spell, effect, caster and nominal/scaled magnitude, but lacks projectile/active-spell ID, hit token, native defense outcome and final reflected target. OpenMW 0.51's `activeSpells:add` queues the spell; absorption/reflection/resistance happen later. Thus a fully absorbed spell still causes SFP's signal, so it cannot safely trigger Requiem Fatigue/Magicka damage. SFP target-filter veto returns before this signal, but current Requiem Ward/Mirror handlers do not intercept `MagExp_OnProjectilePierce`; their veto token is only armed from collision/magic-hit events, not the actor-pierce path. The installed piercing loop deduplicates each actor per projectile (model test PASS), yielding one SFP effect-added signal per Icewind/Lightning Sparks actor/segment, but this does not imply native success. Existing openmw.log has no hook instrumentation or absorption/Ward live test; source conclusions are not labelled gameplay TESTED. See DESIGN/DESTRUCTION.md and DESIGN/WARDS.md.

## 2026-10-01 — Stream damage migration blocked at SFP application boundary

KNOWN ISSUE / BLOCKED, no gameplay change. Source audit of installed SFP and OpenMW 0.51 disproves the proposed inert-carrier shortcut: SFP's piercing handler calls `applySpellToActor` and `Actor.activeSpells(target):add` before the public `onProjectilePierce` hook. OpenMW marks Lua-added active spells temporary and runs Spell Absorption on temporary incoming effects without checking whether their magnitude is zero or the effect is harmful. SFP's public `addTargetFilter` receives only the target, not spell/projectile/userData; using it to veto the carrier would also risk vetoing unrelated spells. `unreflectable` does not disable absorption. A second Requiem roll would therefore double-handle the same hit. See DESIGN/DESTRUCTION.md for checked alternatives and the next architectural choice. Native stream damage remains enabled, Fire Burning remains native, Frost/Shock resource secondaries remain disabled. No external dependency edited; no gameplay TESTED claim.

## 2026-10-01 — Requiem-owned spell damage direction

DECIDED / UNIMPLEMENTED. User requires Requiem to calculate the final damage formula for its spells. Existing Requiem derives resistance/caps/special protection and pooled Spell Absorption, but SFP currently applies stream records through OpenMW `activeSpells:add`, leaving per-hit damage/absorption/reflection to native mechanics. A harmless SFP stream carrier was investigated and ruled out by the source audit above. The intended shared Requiem resolver and victim-local Health/Fatigue/Magicka application still require a transport boundary without native application. Include Ward ordering, one absorption/reflection result per hit, hostility/kill attribution, channel XP, Burning refresh, save/load and regression tests. Current Fire Burning remains native and Frost/Shock resource effects remain inactive. No external mod edits. See DECISIONS.md and DESIGN/DESTRUCTION.md.

## 2026-10-01 — Firesparks Burning enabled; Frost/Shock resource effects blocked

IMPLEMENTED / gameplay UNTESTED: Firesparks normal and empowered SFP segment records now include native Fire Damage over time: 5/s for 3s after impact. Recasts of the same nonstackable native spell refresh the duration. The Requiem pierce observer removes a previous same-caster Firesparks burn from the opposite mode only when the current mode's active native spell is visible; unrelated casters' burns are preserved. Direct damage stays 20/40 Health DPS, upkeep 10/20/s before common modifiers. Fire/Frost speed 1600, Shock 16000 units/s; all values TEST / NOT FINAL.

KNOWN ISSUE / BLOCKED: Icewind Stamina 20/s and Lightning Sparks Magicka 20/s are not active. The installed public SFP callbacks expose hit and queued effect metadata, not confirmed post-resistance/absorption/reflection damage. OpenMW's native Damage Fatigue/Magicka effects do not inherit Frost/Shock resistance. Requiem must not enable independent full resource damage against elementally immune targets or edit SFP. `resourceSecondaryEnabled=false` and the backend fails closed if turned on. No external dependency files changed. Model tests pass; real burn refresh/resistance and resource behavior are UNTESTED. See DESIGN/DESTRUCTION.md and CHAT_HANDOFF_ELEMENTAL_STREAMS_WIP.md.

## 2026-10-01 — External dependencies permanently READ-ONLY

FINAL policy recorded in AGENTS.md and DECISIONS.md. Explicit task-specific approval is required for any external mod/library code/data/assets edit. Supported public API/hooks and Requiem-owned adapters remain allowed. Current SFP patch proposal is cancelled, not awaiting approval.

Audit: installed SFP magexp_global.lua SHA256 e9630fdc3fdd3f59fa61a1e1c80cefd6fab26da3536d9315fb6850650924c547 exactly matches the pre-experiment copy. No external mod file was successfully changed; nothing external to revert. Only /tmp review copy was patched. Removed own new patch installer, patch-dependent stream_payload prototype/test, and invented API integration from backend. Resource secondaries remain disabled and fail closed pending a supported Requiem-side resolver. Current streams/empowerment/speed changes preserved. See CHAT_HANDOFF_EXTERNAL_READ_ONLY.md.


## 2026-10-01 — Elemental secondary payloads WIP (historical state)

This earlier attempt assumed an SFP application-transform hook. That proposal was cancelled under the permanent read-only dependency rule. Current state is recorded above: Fire Burning enabled in Requiem, Frost/Shock resource effects blocked. No external patch approval is pending.


## 2026-10-01 — Fire VFX experiment rejected; original appearance restored

User screenshot013.png and feedback: still discrete round projectiles, smaller size judged worse. KNOWN ISSUE: experiment did not produce convincing continuous stream. experimentalFireVfx=false restores automatic SFP visuals; custom asset/builder retained for development only. No damage/cost/audio/animation changes. Restored appearance UNTESTED in this run; stream regression PASS. See CHAT_HANDOFF_FIRE_VFX_REVERT.md.


## 2026-10-01 — Experimental fire stream VFX

IMPLEMENTED / gameplay UNTESTED. Isolated meshes/requiem/fire_stream.nif derived from vanilla magic_target_dst.nif: smaller/dimmer body and tail, tail lifetime.22s, body.28s with.04/.22grow/fade. Native textures retained. SFP boltModel override only Firesparks normal/empowered; destructionStreams.experimentalFireVfx=true enables it (false restores automatic vanilla/mod VFX). niftest PASS, stream model regression PASS. See CHAT_HANDOFF_FIRE_VFX.md.


## 2026-10-01 — Destruction mastery and empowered streams

DECIDED / IMPLEMENTED; gameplay UNTESTED. User selected empowered40DPS/20base Magicka/s. Six-node Destruction tree: mastery0/25/50/75/100, matching-rank cost×.45; empowerment25 + Apprentice, with graph edges. Quick remains normal20/10; Ready+perk adopts existing prepared native two-hand hold and starts after preparation. Internal empowered segment4damage/.1s; common cost/noise/XP/cleanup retained. RU/EN/MWE shows empowered damage and modified upkeep. Prior TP/audio accepted by user «нормально сойдет» (limited visual/audio confirmation, not full stream gameplay validation). Details: CHAT_HANDOFF_DESTRUCTION_EMPOWERED.md.


## 2026-10-01 — Third-person stream hand origin and sustain audio

IMPLEMENTED / gameplay UNTESTED. TP/Preview/Vanity muzzle смещён от прежней точки actor-space forward30/right12/down8 (TEST); направление персонажа сохранено, ray до muzzle запрещает появление за стеной. Вместо наложения bolt/impact sounds десяти сегментов в секунду — один loop на персонаже: Fire/wind_lt/mystT для fire/frost/shock, volume.2. Preparation audio сохранено; SFP segment boltSound и impactSound пустые. Stop/reset очищают loop. Stream model tests PASS; см. CHAT_HANDOFF_STREAM_AUDIO_TP.md.


## 2026-09-30 — Stream muzzle near first-person hand

IMPLEMENTED / gameplay UNTESTED. По запросу пользователя FP origin вынесен из камеры к приблизительной позиции руки: camera-space forward35/right8/down12 units (TEST config). Направление сходится с crosshair ray hit либо точкой на предельной дальности. Physics ray от камеры до muzzle запрещает emission через препятствие. TP не изменён. Model stream tests PASS; см. CHAT_HANDOFF_STREAM_HAND.md.


## 2026-09-30 — First-person stream aim

IMPLEMENTED / gameplay UNTESTED. По screenshot012.png исправлено смещение потоков ниже прицела: FirstPerson использует camera.getPosition + центральный viewportToWorldVector; остальные режимы сохраняют actor origin/direction. Баланс не менялся. Проверка FP pitch/origin и TP/Preview, stream regression PASS. См. CHAT_HANDOFF_STREAM_AIM.md.


## 2026-09-30 — Destruction Novice streams

DECIDED / IMPLEMENTED, gameplay UNTESTED. Firesparks/Icewind/Lightning Sparks: common maintained provider+SFP piercing,20DPS/10base upkeep/25ft/.10s TEST. Только native fire/frost/shock Health damage, без secondary effects и empowerment. SFP finite straight motionPath adapter ограничивает дальность без новой collision/hit-set системы. Common cost/noise/XP, cleanup и starter74, RU/EN/MWE. Model/regression tests PASS; подробный отчёт и ручная матрица: DESIGN/DESTRUCTION.md, CHAT_HANDOFF_DESTRUCTION_STREAMS.md. Предыдущий этап channel costs/mastery принят пользователем «отлично»; это не подтверждение новых streams.


## 2026-09-30 — Общая стоимость всех channel spells и связи mastery

IMPLEMENTED / gameplay UNTESTED: прежние flat Ward/Telekinesis/legacy Detect теперь используют magic_cost_rules.getChannelCost для расхода и MWE preview. Все общие источники удешевления применяются, dt без округления; ward-specific perks/mode snapshot, общие модификаторы live. Дремора отключён enemyTest.enabled=false. MR I требует Apprentice, Thesis требуетExpert, graph edges и проверки обновлены; прочие цепочки сохранены. Channel/UI/perk/model regressions PASS. См. CHAT_HANDOFF_CHANNEL_COSTS.md.


## 2026-09-30 — Mysticism defense/metamagic завершено в уточнённом scope

IMPLEMENTED / gameplay UNTESTED. Пользователь отменил перестройку порядка absorption/Ward: Magical Absorption добавляет30pp к canonical effect, существующая обработка сохранена. Все5перков зарегистрированы, MR+10each, Thesis10globalcost, graph/RUEN/config. Improved Wards refund10–25%WP остаётся отдельным. Прежний архитектурный вопрос закрыт без внешних изменений. См. DESIGN/MYSTICISM_METAMAGIC.md и CHAT_HANDOFF_MYSTICISM_METAMAGIC.md.


## 2026-09-30 — Mysticism defense/metamagic WIP

Добавлены5перков и owned sources общего MR/cost/absorption; graph requirements/RU/EN/config, model tests PASS. Весь запрос НЕ завершён: required absorption-before-ward не реализован. Current SFP collision blocks before native absorption; native engine priority зависит от active-effect order. Не добавлен второй Lua resolver/roll. Ожидается ответ на вопрос о допустимости расширения интеграции SFP/движка. См. DESIGN/MYSTICISM_METAMAGIC.md и CHAT_HANDOFF_MYSTICISM_METAMAGIC_WIP.md. Gameplay UNTESTED. Пользователь принял предыдущий ward проход «все ок»; старый native health rollback issue автоматически не закрыт.


## 2026-09-28 — Ward log audit, local refund, Novice dependency

Лог подтверждает блок15WP и Mirror return launched=true, но содержит ошибки global stat writes: refund с Improved Wards и настройка test enemy. Refund перенесён в local player event, enemy stats в attached local script. Improved Wards теперь требует Novice с graph edge, skill50 сохранён. Model tests/syntax PASS; исправления gameplay UNTESTED. KNOWN ISSUE: прежний native health rollback restored=false, небольшая утечка урона на original caster требует отдельной проверки. См. CHAT_HANDOFF_WARD_LOG_AUDIT.md.


## 2026-09-28 — Исправлено создание тестового дреморы

IMPLEMENTED / gameplay UNTESTED. openmw.log22:27:40: SPAWN FAILED из-за отсутствующего setSaveState. Удалён вызов; обычные onSave/onLoad сохраняют actor reference и pending Combat, предотвращая дубликат. Spawn850units перед персонажем после chargen, обновление ждёт выхода из paused меню. Mock без setSaveState проверяет spawn, combat, pause/load. См. CHAT_HANDOFF_WARD_ENEMY_FIX.md.


## 2026-09-28 — Возврат зарядки WP и враг для теста

DECIDED / IMPLEMENTED; gameplay UNTESTED. Новое указание отменяет полный START/no-regen: старт0, charge/regen20/60/200WP/s, задержка после блока0.75s, FPS-independent. Improved/empowered/refund/reflection сохранены. В актуальном starter временный враждебный dremora с единственным test bolt15WP, без оружия; native Combat после задержки, старые fixtures выключены. Настройки reflectChannel.enemyTest. test_wards и test_ward_enemy PASS. См. DESIGN/WARDS.md и CHAT_HANDOFF_WARD_REGEN.md.


## 2026-09-28 — Ветка оберегов Mysticism

DECIDED / IMPLEMENTED; gameplay UNTESTED. Ward I20/50%, Ward II60/65%, Mirror200/75%; full WP на START, без regen. Improved Wards50: skill-scaled WP/refund/upkeep; empowered WP/upkeep×1.5, DR65/80/80, snapshot на START. Сохранена бинарная полная reflection Mirror. Lua model/regression checks PASS; нужен игровой проход. См. DESIGN/WARDS.md и CHAT_HANDOFF_WARDS.md.


## 2026-09-28 — Обнаружение завершено и принято

IMPLEMENTED / TESTED (пользовательское игровое подтверждение): «отлично думаю обнаружение мы сделали все работает». Текущий объём обеих веток обнаружения и последних исправлений принят; задача закрыта. Это подтверждение работы в проверенном пользователем сценарии, не сертификация всех комбинаций модов/сохранений или замер производительности. Предыдущие UNTESTED записи отражают состояние на момент реализации. Тестовые значения баланса остаются TEST / NOT FINAL. Код не менялся. См. CHAT_HANDOFF_DETECTION_COMPLETE.md.


## 2026-09-28 — Organic никогда не является обычным Container

DECIDED / IMPLEMENTED / gameplay UNTESTED: по новому указанию пользователя любой ContainerRecord.isOrganic исключён из категории container независимо от содержимого и состояния resolve. Применяется к Detect Container и общей категории Detect Objects. После сбора растение/жила не получает золотой маркер. Ingredient/Ore и вторичные Key/Enchantment tags сохраняют прежние правила; неорганические сундуки/бочки остаются Container даже пустыми. Обновлены существующие регрессии на пустые/обычный loot organic и реальный scan после depletion. Без изменения добычи, resolve, баланса или сохранений.


## 2026-09-28 — Неоткрытые растения и жилы

DECIDED / IMPLEMENTED / gameplay UNTESTED. Пользователь подтвердил: read-only getAll до активации не показывает ресурсы; жилы ошибочно попадали в Container. Добавлен generated detection_content_index из фактического активного load order:1610organic CONT и555достижимых LEVI. harvestable_preview проходит ссылки содержимого через тот же canonical ingredient/resource resolver, без списков vein IDs по названию. Используется ТОЛЬКО для isOrganic + isResolved()==false. После resolve читаются исключительно текущие предметы, без fallback к исходной записи; добытые пустые источники не оживают. Никаких inventory:resolve/мутаций/изменений Simply Mining. До генерации определяется потенциальная категория источника (не обещание конкретного случайного drop);100% chance-none исключён. Индекс пересобирать при изменении content set. Регрессии теперь моделируют реальный пустой getAll до активации: ebony/SM coal/plant видны правильным detector и исключены из Container; после depletion нет ресурса; mining eligibility не меняется. Model tests/syntax PASS, игровой тест нужен. См. CHAT_HANDOFF_HARVESTABLE_PREVIEW.md.


## 2026-09-28 — Исправлен конфликт обнаружения с Simply Mining

KNOWN ISSUE identified / IMPLEMENTED fix / gameplay UNTESTED. В логе последнего запуска есть удары miner’s pick, ошибок Simply Mining нет. Найдена конкретная несовместимость: новый detection inventory:resolve() выставлял постоянный resolved flag, а SM_mineOre_swing.handleHitWithRay требует not Container.content(vein):isResolved(). Удалены вызов/global event handler и регистрация; detector читает getAll без resolve, как исходные Key/Enchantment. Модельная проверка повторных сканов сохраняет mining eligibility; depleted contents остаются пустыми. Файлы Simply Mining и добыча не менялись; ранее разрешённое содержимое не сбрасывается (без refill/migration). Для живой проверки использовать свежую жилу в состоянии до обнаружения предыдущей версией. См. CHAT_HANDOFF_DETECTION_MINING_FIX.md.


## 2026-09-28 — Расширение обнаружений Мистицизма

DECIDED / IMPLEMENTED / gameplay UNTESTED: добавлены Ingredients/Ore(Novice3/s), Objects(Adept8/s), Undead/Daedra/Constructs(Adept4/s), Presence(Expert10/s),150ft,0.35s preparation, no empowerment. Новые каналы используют общий modified upkeep; старые четыре сохраняют flat upkeep. Все значения TEST / NOT FINAL.70стартовых заклинаний. Общие object/harvestable и actor resolvers; цвета central theme; существующие два HUD расширены без LOS. Organic current contents, Simple Mining190organic CONT audit, canonical ingredient matrix excludes food/gems/resources. Native Undead/Daedra + vampire state/abilities + audited construct compatibility, fabricants included; ash/corprus living. Один scan с категориями, сохранены secondary key/enchantment inventory markers. Новые проверки PASS, игровой тест не выполнялся. Детали/точные ore IDs/цвета/формулы/ограничения/список файлов: DESIGN/DETECTION.md. Контекст: CHAT_HANDOFF_DETECTION.md.


## 2026-09-28 — Ранги телепортации и обнаружений

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя в spell_catalog добавлены десять существующих записей Мистицизма. Novice: Random Teleport, Detect Key, Detect Container. Apprentice: Directed Teleport, Detect Enchantment. Adept: Almsivi/Divine Intervention, Detect Life. Expert: Mark/Recall. MWE берёт ранги из того же каталога. Новых записей заклинаний/локализаций не создаётся; существующие RU/EN названия рангов используются. Стартовая библиотека остаётся63 уникальных заклинания: десять записей теперь выдаются из каталога, удалены только их дубликаты из additionalSpellIds.

Телепортации теперь проходят общий ranked magic_cost_rules вместо unranked native-cost fallback: существующие Intelligence/armor/mastery модификаторы и округление, matching Mysticism mastery×0.45; empowered multiplier остаётся1.5. Hard mastery gate не добавлен (в текущем дизайне мастерство снижает стоимость). У legacy Detect остаётся прежний фиксированный upkeep; ранги не меняют его формулу. MWE не выводит неиспользуемые cost modifiers для legacy channel. Это уточнение заменяет прежние записи о rankless телепортации; прочие механики не менялись.

Проверки: точные десять рангов в catalog/presentation; все63RU/EN tooltips, starter library, preparation, Mysticism perks, teleport regressions PASS;345Lua parse PASS. Реального игрового теста новых рангов нет.


## 2026-09-28 — Телепортация завершена и принята

Пользователь подтвердил: «ок давай считать что телепортацию доделали». Текущий объём Mark/Recall/Interventions, Random/Directed Teleport, Mystic Dodge, связанных перков и меню выбора закрыт: IMPLEMENTED / принят пользователем. Дополнительные изменения не требуются до нового задания. Это подтверждение завершения, а не отчёт о прохождении каждого ручного сценария: прежние результаты проверок и ограничения сохраняются, общий статус TESTED для всех сценариев не присваивается. Тестовые балансные значения остаются TEST / NOT FINAL; закрытие задачи не делает их окончательным балансом. Код не изменён. См. CHAT_HANDOFF_TELEPORT_COMPLETE.md.


## 2026-09-28 — Вертикальное выравнивание списка телепортации

IMPLEMENTED / visual UNTESTED: по screenshot011 текст строк общего меню Mark/Recall/Intervention выровнен вертикально по центру через textAlignV=Center. Сохранены размеры строки, перенос текста, выделение и подтверждение. Проверка существующего teleport regression проходит; в игре после изменения не проверено.


## 2026-09-28 — Spatial Mastery и общая перезарядка телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED. Directed Teleport: базовый предел 5600units (~80м), округлённый из 5587.586units в сохранённой диагностике попыток 02:28:29/02:28:33 рядом со screenshot010 (02:28:36). Новый «Мастер пространства» / Spatial Mastery (`requiem.mysticism.spatial_mastery`) требует Мистицизм90 + «Усиленная телепортация», с graph-линией. Возвращает Directed предел40000units (~572м), умножает дистанцию Mystic Dodge на2 и сокращает общий cooldown с3 до0.6с. TEST / NOT FINAL, всё в balance_config; raw skill сам бонусов не даёт.

Один PLAYER interface RequiemSpatialTeleport обслуживает Directed/Random/Mystic Dodge: общий pending lock исключает одновременные запросы; cooldown начинается при успешном global result, отказ освобождает lock без cooldown. Значение фиксируется при запросе; смена режима/заклинания/перка не сбрасывает текущий таймер. Отсчёт dt при неприостановленном мире, сохранение остатка; сохранённый pending восстанавливается как cooldown без повторного перемещения. Prepared release preflight проверяет доступность до оплаты/возвращает reservation. Обычный физический dodge, Mark/Recall/Interventions не входят в этот cooldown. Mystic Dodge расход25Magicka сохранён. Посадка всё ещё ограничена safety/collision: Directed без route, Random normal/Mystic с route; удвоенная дистанция может быть обрезана препятствием. RU/EN perk и динамические MWE строки дальности/cooldown добавлены.

Проверки: spatial cooldown/rules, spatial safety/continuation, Mystic Dodge, Mysticism perks, Mark/Recall/Interventions, 63 spell tooltips RU/EN проходят; 345Lua parse и git diff --check проходят. Реального игрового теста нет. Старые сохранения не мигрируются. См. CHAT_HANDOFF_SPATIAL_MASTERY.md.


## 2026-09-28 — Directed Teleport без проверки маршрута

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя только Directed отключает WALK/SWIM route requirement через safety.directed(...,{requirePath=false}). Сохраняются дальность, видимая поверхность, navmesh посадки, safe floor/footprint/clearance, exterior enclosure и прямой collision segment. Усиленный phase не изменён; обычный fallback тоже без route. Mystic Dodge и обычный Random сохраняют reachability. Автотест с запрещённым вызовом findPath проходит для обоих Directed режимов; shell/no-floor/low-ceiling отклоняются. Абсолютная защита от любых сложных/открытых mesh-полостей не заявляется: прежний enclosure heuristic сохранён. См. CHAT_HANDOFF_DIRECTED_NO_PATH.md.


## 2026-09-28 — Маршрут телепортации с плаванием

DECIDED / IMPLEMENTED / gameplay UNTESTED: пользователь разрешил учитывать плавание в достижимости после screenshot010 (противоположный берег) и PartialPath в логе. Общий teleport_safety.reachable использует Walk+Swim вместо Walk. Посадка остаётся WALK-only, сухая, с прежними проверками пола/свободного места/препятствий. OpenDoor/UsePathgrid не включались; PartialPath по-прежнему отклоняется. Изменение применяется к общей проверке Random/Directed/Mystic Dodge; запрет активации Dodge во время плавания сохранён. Spatial regression проходит. Ошибки path-segment-obstructed могут оставаться — эта проверка не менялась. См. CHAT_HANDOFF_TELEPORT_SWIM_ROUTE.md.


## 2026-09-28 — Диагностика отказов Directed Teleport

Лог02:22:29–02:22:43:12обычных попыток,11unreachable и1успех. На отказавших попытках уже пройдены дальность, landing safety и прямой collision segment; причина внутри WALK path gate. Старый лог не различает status/empty/end-gap/blocked-segment. IMPLEMENTED / gameplay UNTESTED: добавлены эти подпричины и distance/pathStatus/pathPoints/pathEndGap/blockedSegment в существующий RESOLVE лог. Правила допуска и баланс не менялись. Для точного диагноза повторить отказ после перезапуска.


## 2026-09-28 — Дальность направленного телепорта ×2

DECIDED / IMPLEMENTED / gameplay UNTESTED: по запросу пользователя aimedTeleport.maxDistance увеличена20000→40000units. Общий предел направленного поиска удвоен; отдельные параметры прохода усиленного варианта сквозь преграду не менялись. Проверки достижимости/безопасности сохранены. Изменение только в balance_config; миграций нет.


## 2026-09-28 — Отдельное усиление телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED: «Усиленная телепортация» / Empowered Teleportation (`requiem.mysticism.empowered_teleportation`) требует Мистицизм75 и Эксперта Мистицизма, с graph-линией. Шесть профилей Mark/Recall/Almsivi/Divine/Random/Directed переведены на новый requiredPerk. Общий «Усиленный мистицизм» сохранён для остальных поддерживающих усиление заклинаний; описания RU/EN уточнены. Стоимость/эффекты усилений и Mystic Dodge не менялись. Perk/teleport regressions проходят; визуальная игровая проверка ещё UNTESTED. См. CHAT_HANDOFF_TELEPORT_EMPOWERMENT.md.


## 2026-09-28 — Mystic Dodge: достижимая телепортация и общие частицы

DECIDED / IMPLEMENTED / gameplay UNTESTED: новое указание пользователя заменяет burst-концепцию Mystic Dodge на короткий телепорт. Перк требует Адепта Мистицизма (graph-линия добавлена). Дальность TEST:1.30× расчётная дистанция обычного уклонения без брони; input-direction, общий safety.directed (safe floor/clearance + clear segment + WALK reachability), без phasing. При препятствии ближе целевой точки дистанция сокращается.25Magicka/2s сохранены, нет второго burst после перемещения; прежний physical iframe выдаётся при подтверждении. Shared teleport_destination отправляет arrival event; один Mystic hit VFX после фактического прибытия для скачка/Random/Directed/Recall/Interventions. Mark не перемещает и не запускает VFX. Модельные проверки проходят; реальные виды/коллизии/дальность UNTESTED. См. CHAT_HANDOFF_MYSTIC_DODGE_TELEPORT.md.


## 2026-09-28 — Mystic Dodge / Мистический скачок

DECIDED / IMPLEMENTED / gameplay UNTESTED: новый независимый перк Мистицизма50 открывает бесплатный toggle в существующей системе active abilities. Режим сохраняется; используется прежний Dodge input, без нового bind. Mystic:25Magicka,2s cooldown TEST, без штрафа веса брони для burst и без запрета medium/heavy. Physical:15Fatigue/.35s/.18s burst/.16s iframe/×1.85 без ребаланса. Общий movement/collision/contact-iframe backend, no fallback. Оба cooldown сохраняются и не сбрасываются при pause/inactive/toggle. Модельные тесты режимов/ресурсов/ограничений/save-load и регрессия Levitation проходят; реальные коллизии/бой ещё UNTESTED. См. CHAT_HANDOFF_MYSTIC_DODGE.md.


## 2026-09-28 — Подтверждение общего окна профиля

TESTED (подтверждение пользователя «все ок»): общее окно профиля после объединения обычного и debug путей принято пользователем. Конкретный охват обоих путей, RU/EN и save/load не уточнён; подтверждение не распространяется автоматически на эти отдельные сценарии.


## 2026-09-28 — Единый редактор профиля для обычного/debug старта

DECIDED / IMPLEMENTED / gameplay UNTESTED: пользователь выявил истинную причину прошлых неудачных правок — debug открывал class_profile_ui, обычный старт chargen_post_editor. Debug dispatcher теперь отправляет Requiem_OpenCharacterProfile общему редактору; второй buildLayout при этом больше не вызывается. Один layout/выбор навыков/страницы/host. Режим profileOnly сохраняет исходные выборы, подтверждает без пересчёта стартовых статов и без повторного Birthsign; обычный путь не изменён. Режим сохраняется в текущем onSave/onLoad. test_profile_entry проходит;337Lua syntax проходит. См. CHAT_HANDOFF_SHARED_PROFILE.md.


## 2026-09-28 — Повторное исправление заголовков навыков

IMPLEMENTED / gameplay UNTESTED: screenshot008 подтвердил, что предыдущее Flex-выравнивание не устранило смещение «Магии». Блок выбора навыков теперь единый Container с явными координатами: все заголовки y=0, первые навыки y=30, шаг28. Высота общей сетки определяется максимальным числом навыков. Сохранены callbacks выбора, маркеры Основной/Дополнительный и RU/EN. Синтаксис336Lua проходит; визуально после перезапуска ещё не проверено. См. CHAT_HANDOFF_CHARGEN_ALIGNMENT.md.


## 2026-09-28 — Специализации и ряды деревьев перков

DECIDED / IMPLEMENTED / gameplay UNTESTED: Алхимия и Уклонение → stealth, Меткость → combat. Общий skill_model используется для списка навыков, обучения и стартового бонуса специализации (leveling больше не читает vanilla specialization при старте напрямую). Заголовки колонок chargen выровнены сверху после проверки screenshot007. Деревья передают category.layoutRow: combat1/magic2/stealth3 и стабильный layoutOrder=tree.id. Установленный ErnPerkFramework поддерживает эти необязательные поля; без них прежняя упаковка. Повторяемый патч tools/patch_perk_specialization_rows.py. Синтаксис336Lua+framework и проверки специализаций/metadata проходят. См. CHAT_HANDOFF_SKILL_SPECIALIZATIONS.md.


## 2026-09-28 — Все навыки100 и стартовые очки перков

IMPLEMENTED / gameplay UNTESTED: текущий cumulative starter выставляет все активные native/virtual навыки Requiem минимум100 через RequiemLeveling.debugSetSkillBase после готовности chargen; исторический максимум фиксируется без level XP. Config magic.alteration.testBootstrap.setAllSkills=100; grantPerkPoints увеличен8→100 (минимум свободных очков, без автоматической покупки перков). Набор63заклинаний, Magicka и предметы сохранены. Миграций нет. test_knock проходит; игровой старт проверить. См. CHAT_HANDOFF_TEST_SKILLS.md.


## 2026-09-28 — Random Teleport: без минимальной дистанции в помещениях

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя в интерьерах обычный и усиленный Random Teleport не имеют нижнего предела дистанции (`interiorMinDistance=0`). Верхний радиус3200 сохранён. Усиленный поиск дополнен5 проходами по уменьшающимся дискам (масштаб0.5) и существующим reachable fallback; проверки пола/места для персонажа сохраняются. На улице прежние1500–3200 и fallback минимум300 не изменены. Диагностика SEARCH сообщает число проб и причины отказа. Автотесты: близкая недоступная пешком точка<220 для empowered, обычная точка100 в помещении, отказ100/допуск400 снаружи; весь spatial suite и336Lua syntax проходят. Пользователь подтвердил работоспособность направленного телепорта до этой правки; новый Random требует игрового подтверждения. См. CHAT_HANDOFF_RANDOM_INTERIOR.md.


## 2026-09-28 — Наружные границы и посадка на склонах

DECIDED / IMPLEMENTED / gameplay UNTESTED: по новому указанию пользователя Random/Directed могут пересекать exterior grid boundaries в том же worldspace. Global resolver выбирает целевую exterior cell; интерьеры/loading doors по-прежнему не пересекаются. В последнем логе5no-local-fit,3unsupported-footprint,2different-cell: допуск высоты navmesh отделён (96units) от горизонтального12; опора следует плоскости склона, clearance получает slope lift. Автотесты проходят. См. CHAT_HANDOFF_SPATIAL_LANDING_FIX.md.


## 2026-09-28 — Смягчение exterior-фильтра телепорта

IMPLEMENTED / gameplay UNTESTED: пользователь сообщил о массовых отказах; лог подтвердил covered-exterior. Запрет любого перекрытия заменён проверкой крыши + минимум7из8 закрытых горизонтальных направлений (радиус1200). Верхний луч начинается над головой в центре, не у земли по краям footprint. Навесы/мосты/открытая местность допускаются. Прочие причины отказа (no-local-fit, obstructed, too-close) в логе также встречаются; их проверки не менялись. См. CHAT_HANDOFF_EXTERIOR_TELEPORT.md.


## 2026-09-28 — Полости внешних моделей домов

IMPLEMENTED / gameplay UNTESTED: оба локальных телепорта отсекают покрытые сверху места в exterior. Проверяются физическая и видимая геометрия в обоих направлениях над пятью точками footprint. Консервативно запрещены также навесы/мосты; interiors не затронуты. Новый регрессионный тест проходит. См. CHAT_HANDOFF_EXTERIOR_TELEPORT.md.


## 2026-09-28 — Усиленные Random / Directed Teleport

IMPLEMENTED / gameplay UNTESTED: общий ability-direct; Random допускает безопасную недостижимую точку, Directed — одну близкую тонкую преграду. Shared physical safety отдельно от path, same-cell/quest guards; пороги1м/3.5м TEST в config. Автотесты проходят, реальные меши/посадку проверить. См. CHAT_HANDOFF_SPATIAL_TELEPORT.md. Другие телепорты не менялись.


## 2026-09-27 — Подтверждение выбора телепорта

Пользователь подтвердил работу вмешательств после исправления маркеров (TESTED в рамках его проверки). Новый UI IMPLEMENTED / gameplay UNTESTED: строка только выделяется через shared selectionSlot, затем отдельное «Подтвердить». Без выбора кнопка неактивна. Автопереход при единственном назначении сохранён.


## 2026-09-27 — Исправление вмешательств

IMPLEMENTED / gameplay UNTESTED: лог показал count=0, поскольку OpenMW скрывает маркеры из getAll. Теперь используется сгенерированный из установленных ESM индекс14 RefNum и разрешение живых объектов через FormId после загрузки ячейки. Порядок назначения/баланс не менялись. Тест скрытых маркеров проходит; повторить оба вмешательства в игре. См. CHAT_HANDOFF_INTERVENTION_FIX.md.


## 2026-09-27 — Стартовый Мистицизм

IMPLEMENTED / gameplay UNTESTED: текущий стартовый скрипт дополнительно выставляет Мистицизм100; `magic.alteration.testBootstrap.setMysticismSkill=100`. Остальные стартовые выдачи сохранены.


## 2026-09-27 — Mark / Recall / Intervention

IMPLEMENTED / gameplay UNTESTED: возобновлены четыре телепортационных заклинания через общий ability-direct и новый перк усиления. До3 persistent-меток, active Recall, раздельные сети вмешательств с выбором до3 точек; общая подготовка/стоимость/noise/XP. Стартовый набор63. Автотесты проходят; игровые меню, сохранение и назначения проверить после перезапуска. Старые сохранения не мигрируем. См. CHAT_HANDOFF_MYSTICISM_TELEPORT.md и DESIGN/MYSTICISM.md.


## 2026-09-27 — Базовая ветка Мистицизма

IMPLEMENTED / gameplay UNTESTED: пять мастерств 0/25/50/75/100, усиление после Ученика (25), все зависимости с линиями. Matching-rank cost ×0.45. RU/EN и общая система очков/save-load. Телепорты отложены по просьбе пользователя; незавершённые live profiles отключены, стартовый набор59. Подробности: DESIGN/MYSTICISM.md и CHAT_HANDOFF_MYSTICISM_PERKS.md.


## Актуальная политика сохранений — 2026-09-27

DECIDED: совместимость со старыми сохранениями и миграции не делаем до отдельного указания пользователя. Save/load актуального состояния сохраняем. Решение в docs/DECISIONS.md; правило также в AGENTS.md.

Для незавершённой задачи Mark/Recall/Intervention вопрос старой ванильной Метки закрыт: импорт не требуется, новые слоты изначально пусты. Продолжать текущую реализацию без ожидания ответа о миграции. Ниже запись об исследовании отражает историю до этого решения.

Этот файл должен оставаться коротким и отражать именно текущее состояние разработки.

## Stable / important checkpoints

v0.35:
- Willpower / magicka regen base system;
- custom level-up menu;
- class/race starts adjustments;
- initial Stats Window Extender.

v0.36:
- rename to Requiem;
- race start consolidation;
- class selection UI improvements.

v0.37:
- race baseline used for subsequent derived attribute work.

v0.38:
- derived attributes pass:
  STR / END / AGI / Speed;
- carry/feather;
- H2H flat bonus;
- disease/poison resist;
- fatigue rework;
- ranged and Short Blade via Agility.

v0.39:
- sprint and movement-speed pass;
- armor-weight effects;
- inventory displays;
- swimming/stamina adjustments.

v0.47j:
- stable NPC movement adapter / activation cache.

v0.47l:
- accepted land mobility balance.

v0.95b:
- confirmed working economy/trade checkpoint.

v0.96z77a:
- working pickpocket checkpoint; current pass closed.

## Current development branch

Current development is in the v0.96... series.

Do not assume every experimental v0.96 build is a stable baseline.

## Active / recent areas

Current or recently active development includes:

- Conjuration / bound weapons — IN PROGRESS;
- magic school redesign — IN PROGRESS;
- Flight Animated 0.71 compatibility — `IMPLEMENTED / runtime UNTESTED`: attached-script detection, third-person pose delegation while concentration stays active, first-person/settings/beast fallback; restore own hand particles after Flight VFX cleanup. External mod/assets/settings untouched. Mocked compatibility + Levitation/Knock/armor regressions pass; next: in-game camera/release/rings checks.
- Levitation — `IMPLEMENTED / runtime UNTESTED`: single Adept concentration spell on existing controller/Detect maintained-effect provider, native Levitate, no empowerment/upfront duration. TEST upkeep 2/10 per second before existing modifiers, OOC→combat grace 3 s through RequiemThreat; explicit base Alteration 25→100 maps flight to 60→100% normal land run (no Sprint). Cleanup/save and seven-spell bootstrap mocked checks passed. Potions/ingredients/scrolls untouched. See CHAT_HANDOFF_LEVITATION.md for formula, files and manual matrix.
- Knock presentation follow-up — `IMPLEMENTED / runtime UNTESTED`: bound-weapon `eqcastr` animation for all ranks, explicit Open hand/cast VFX and one-shot surface impact. Mocked Knock/armor regressions pass; awaiting game comparison of Ready/Quick and first/third person.
- Knock I–III — `IMPLEMENTED / runtime UNTESTED`: normal ceilings I/III/V, empowered II/IV/disabled; shared targeted direct-release, canonical Security tiers and Key Only only. Base costs 40/120/300 TEST, empowerment ×1.5. Alteration bootstrap now grants six spells. LuaJIT mocked matrix/payment/noise/XP/bootstrap and armor regressions passed; next: game aiming/Ready/Quick/UI/trapped lock/ordinary picking/save checks. See DESIGN/MAGIC and CHANGELOG_DEV 2026-09-26.
- Perk dependency lines — `IMPLEMENTED`: shared ownedPerkRequirement now exposes Framework graph metadata, including Empowered Alteration → Apprentice. All perk prerequisites must have visual links (AGENTS/UI rule); in-game rendering `UNTESTED`.
- Mage Armor duration — `IMPLEMENTED`: matching Alteration mastery grants +1/3/5% per base skill for ranks I/II/III (novice/adept/master), same integer 0–100 scaling approach as Conjuration. Base reduced to 60/60/10 seconds by user choice; at 100: 120/240/60. New Empowered Alteration perk (skill 25 + Apprentice) enables Ready Magic duration ×2 / cost ×1.5; Quick Cast stays normal. LOAD/runtime/MWE and RU/EN updated; isolated checks passed, in-game casting/UI/save verification `UNTESTED`.
- Mage Armor I–III player VFX — particle-only appearance previously confirmed `TESTED`, but intermittent disappearance reported (`KNOWN ISSUE`). Recovery fix `IMPLEMENTED`: private VFX ID + idempotent update reattachment after engine removal/model rebuild. LuaJIT mocked lifecycle checks passed; actual intermittent fix remains `UNTESTED` pending user confirmation.
- spell casting systems;
- continuous / quick spell casting compatibility, including NPC usage — partially implemented; TODO / NEEDS COMPLETION (I9);
- perk UI — separate configurable perk menu hotkey is a current UI requirement; legacy/debug profile timing fix `IMPLEMENTED`: 1.0 s of continuous safe gameplay, plus up to one idle state-poll interval (~0.5 s), replaces the accidental ~45 s wait. LuaJIT handler checks passed; in-game debug-start / save migration / perk hotkey verification remains `UNTESTED` (see KNOWN_ISSUES.md);
- stealth awareness / search — IN PROGRESS;
- lockpicking / traps;
- canonical alchemy / potion systems exist; further design questions remain, with some changes UNTESTED;
- food and alcohol — main current pass closed;
- magic effects and UI presentation;
- equipment balancing;
- equipment physical material audit — incomplete;
- macOS / Interface Reimagined UI compatibility — verification required; see KNOWN_ISSUES.md.

Exact immediate task should come from the user's current instruction,
not from this list.

## Documentation audit

Static audit of `762b63c` completed on 2026-09-26: see [Documentation Status](../DOCUMENTATION_STATUS.md).
Manual user review reconciled D1, I1, I2, I3, I4 and I7 at documentation/design-status level.
I6 is resolved after static path verification of `a448627` and explicit user acceptance:
Adamantium crafting/tempering requires Complex Metals (`requiem.smithing.dwemer`), not Fundamentals alone.
I6 is `DECIDED` + `IMPLEMENTED`; runtime remains `UNTESTED` in this review.
I5 is resolved by explicit user acceptance of the current shared Medium/Heavy crafting branch;
Light remains separate. Design is `DECIDED`, implementation is `IMPLEMENTED`; no new runtime test result.

Remaining audit work — `TODO / NEEDS COMPLETION`, confirmed by the user:

- I8: verify all XP awarding across skills and sources, not only smelting; address findings. Smelting must award no Smithing XP (`FINAL`); the observed path remains a `POSSIBLE REGRESSION`.
- I9: finish and verify continuous / quick casting, including NPC support and compatibility.
- I10: finish and verify alchemy mutations, progression / ingredient gates and apparatus roles.
- I11: finish and verify bound weapon charges / Mystic Disruption; resolve existing description, school, base-stat and duration questions.

These work items remain open; runtime is `UNTESTED` in this review. Other unresolved questions are unchanged.
Only documentation was updated; no gameplay fixes or new runtime tests were performed.

## Testing rule

A feature is not TESTED just because it was implemented.

Only mark TESTED after explicit user confirmation or an actual documented test result.

## 2026-09-27 — Levitation sound and intermittent Flight report

- `IMPLEMENTED / game UNTESTED`: the user reports intermittent presentation and missing audio. Inspected latest `openmw.log` (13:56:54–13:57:49): Flight and Requiem scripts loaded, no Lua exception, but no Levitation/channel diagnostic events. Requiem master debug gate suppresses those events; log does not establish the intermittent failure's cause. Missing Flight localization / animation bone warnings are not proof of that cause.
- Confirmed code defect: catalog concentration had VFX/noise but no audible sound call. Declarative `channel.audio` now plays `alteration cast` once as a loop, volume 0.55, pitch 1.0, and owns it through the existing maintained provider. All normal stop paths (release/depletion/interruption/replace/load/inactive) stop it. No per-frame replay, native cast or additional spell-noise pulse. Sound API errors are isolated and debug logged.
- Flight presence is refreshed on every compatible cast; retain cached presence while awaiting the reply, reset on load/init. An initial negative probe no longer determines compatibility for the entire session. This is defensive hardening, not a confirmed explanation of the reported intermittency. Presence replies and audio start results use existing debug logging.
- Tests: Levitation provider audio ownership/each exit/replacement/no frame replay/audio failure; Flight initial negative → later positive and repeated casts/cached delegation passed with mocked OpenMW APIs. Runtime rendering/audio/intermittency still UNTESTED. Next reproduction should enable Settings → Requiem → Отладочные логи Requiem, and distinguish failed flight from absent flight animation/particles.
- No gameplay balance, localization, save schema, potion/ingredient/scroll or third-party bundle changes.

## 2026-09-27 — Levitation preparation and moving-cast animation

- Latest user instruction supersedes the preceding sustained-audio decision: **preparation sound only; silent concentration**. Removed channel.audio and provider-owned looping audio. Existing controller preparedWindupAudio supplies the preparation cue and stops it on activation/cancellation.
- `IMPLEMENTED / runtime UNTESTED`: channel profiles can now use existing `prepareTime`, with optional `preparationAnimationProfile`. Levitation TEST value = 0.5 s, preparation profile = default (timed quickbuff); active profile remains levitation. Shared Quick/Ready controller holds one pending preparation, blocks a second owner, then starts the maintained provider only after elapsed preparation time. Native Levitate, upkeep and start-noise begin at activation, not at button-down. Empowerment remains disabled.
- Early release, selection change, inability to move, preparation animation interruption, reset/load/inactive and disabling casting cancel pending preparation/audio/VFX without applying Levitate. Once active, existing release/depletion/interrupt cleanup remains in charge. No native/OSSC second cast. Legacy unprofiled channels retain their existing immediate behavior.
- Moving-cast diagnosis from Flight 0.71 source: its native-effect poll runs every 0.1 s; a land locomotion animation already started before that poll need not receive a fresh animation event. Compatibility now re-dispatches a still-active walk/run group once through AnimationController after 0.15 s of delegated pose. Flight's registered handler selects the replacement; Requiem does not copy its maps or implement flight animation/physics. Idle/already-flying groups are not replayed. Camera transitions re-arm the one-shot refresh. `channelAnimation.flightAnimatedRefreshSeconds=0.15` is a compatibility timing constant, not balance.
- Mocked tests pass for Quick/Ready 0.5 s preparation, no premature effect, early release/selection/death/animation cancellation, no sustain audio, existing owner/depletion cleanup, and moving walk/run re-dispatch once after modeled Flight poll. Actual animation while moving is still UNTESTED; this addresses a code-level missed-event path, not a visually confirmed fix.
- No changes to upkeep 2/10, grace 3 s, speed scaling, potions/ingredients/scrolls, RU/EN text, save format, or third-party mod files. Restart OpenMW for Lua changes; test stationary and moving Quick/Ready casts, release before/after preparation, and first↔third person.

- Follow-up verification: prepared channel passes its completed-preparation state to the existing animation controller; first-person/mod fallback enters hold directly, including camera transitions, without a second windup. Levitation/Flight, Knock and Mage Armor mocked regressions passed; all 294 Lua files parse and `git diff --check` passes. Runtime remains UNTESTED.

## 2026-09-27 — Levitation log review, LowerBody correction, compact tooltip

- Inspected latest `openmw.log`: session 14:18:02–14:18:30 has attached Flight probe but **no Levitation START/COMBAT_ENTER/COMBAT_DRAIN/STOP events**. Old `_openmw.log` dates to August 27. Therefore the user's prior combat-use episode cannot be verified from retained logs; do not mark combat upkeep TESTED. Existing mocked provider tests again verify base 2/s → 10/s after 3s grace, shared modifiers and FPS independence. No drain/balance changes.
- User confirms moving-cast animation is still wrong (`KNOWN ISSUE`). Found a concrete defect in our one-shot re-dispatch: getActiveGroup(self, 0) was copied from Flight's source, but installed OpenMW API documents BONE_GROUP.LowerBody=1. Changed our query to the named enum, added skipped-query diagnostics. Test now uses real enum values and rejects zero; it previously ignored the argument and missed this defect. External Flight script remains unmodified; its own zero-index queries may still be a compatibility limitation. Actual resolution remains UNTESTED.
- Latest screenshot `screenshot001.png` (Sep 27 14:18) confirms tooltip horizontal overflow: custom long text rows have no wrap. RU/EN Levitation description and mechanics now each have three explicit short lines (at most 65 characters), avoiding a new UI subsystem or reliance on unsupported wrapping properties. Retain hold, concentration/no empowerment, higher combat upkeep, skill scaling, current speed and grace. Existing school/rank/upkeep rows unchanged. Game sizing after fix UNTESTED.
- Files: channel_animation_player.lua, test_flight_animated_compat.lua, l10n/Requiem/{ru,en}.yaml, current/changelog/design/handoff docs. Levitation and Flight mocked suites passed; localized line lengths/key uniqueness checked. No potions/scrolls, save schema, gameplay balance or third-party file changes.
- Next: restart OpenMW; cast while walking/running and inspect lower-body animation; check tooltip. Reproduce OOC→combat while holding >3s with debug enabled and inspect the log before starting another game session (which replaces openmw.log).

## 2026-09-27 — Combat runtime evidence / Flight movement priority

- Latest user log now contains real casts. 14:28:03.410 COMBAT_ENTER, 14:28:06.406 COMBAT_DRAIN=10.000/s, 14:28:06.709 COMBAT_EXIT=2.000/s. 14:28:09.930 and later casts start combat=true, drain=10.000/s. Runtime log confirms rate selection, approximately 3s grace and return to OOC; it did not previously record accumulated deductions. Threat flickered around initial contact, explaining short expensive windows; no combat detector/grace changes made.
- Added STOP spent=... grossUpkeep=true, accumulating the provider's actual deductions, including partial final depletion. This excludes regeneration and other consumers; no per-frame logging and existing debug gate retained. Mocked checks verify 20.000 total across OOC/grace/combat and 0.100 on depletion, resetting each cast.
- User still sees walking legs. Logs show repeated REFRESH group=walkforward ok=true: the dispatch succeeds. Found omitted animation priority (API defaults to Default=0 vs Movement=5), and replay had only one extra loop. Replay now uses named Movement priority and preserves the source loop count. Only when a handler marks options.skip=true after replacement does our adapter cancel the old ground loop. Log now includes source/intercepted/active instead of presenting pcall success as animation success. No copied animation map, scripted priority or foreign flight-group cancellation.
- Tests: mocked engine priority arbitration plus actual switchAnimation and maps loaded read-only from supplied Flight 0.71 via optional REQUIEM_FLIGHT_SOURCE; reproduces old successful-but-hidden Default-priority dispatch, new dispatch selects flywalkforward. Levitation/provider accounting tests passed; 294 Lua files parse and diff check clean. In-game animation fix remains UNTESTED; log-observed combat rate transition is verified, not a blanket TESTED claim for Levitation.
- No balance/config/records/save format/third-party/potion/scroll changes. Next: restart and repeat moving cast, inspect intercepted=true and active=fly... (or mod-selected replacement), then STOP spent for a held combat cast. No need to enable extra logging: supplied session already has debug traces.

## 2026-09-27 — User acceptance: Levitation follow-up

- User explicitly confirmed “все ок” after the movement-priority correction and combat-log verification. Status: TESTED / user-confirmed for the reported flight-animation issue; current follow-up accepted, no remaining blocker reported.
- Combat rate transitions were independently observed in the preceding runtime log (2/s OOC, 10/s combat, approximately 3s grace). User acceptance does not imply every original manual test case was executed; full save/load, all race/mod configurations and resource edge cases retain their prior verification status.
- No code, balance, configuration or save changes in this acceptance update.

## 2026-09-27 — Water Breathing / Водное дыхание

- DECIDED / IMPLEMENTED, game UNTESTED: one Apprentice Alteration catalog spell `requiem_alt_water_breathing`. Native `waterbreathing` modifier is owned only during concentration; no custom oxygen/breath/drowning logic, no fixed duration, no separate perk. Reuses existing school/rank/mastery and cost metadata; no new rank gate replaces existing project rules.
- TEST / NOT FINAL profile: prepareTime=2.0 s, upkeepPerSecond=3, requireSpellStance=true, quickCast.enabled=false, empowered.enabled=false. Existing casting controller preparation → RequiemDetectChannel provider → RequiemChannelAnimation; timed default pose, preparation-only sound, held pose without second windup/native/OSSC cast. No reservation/startup/refund or Magicka drain during preparation.
- Shared provider supports flat upkeep as an alternative to combat upkeep; this branch does not query combat state. Gross deduction = getChannelCost(spell,3)*dt = 3*mastery*Intelligence*armor*BattleMage*other explicit cost modifiers*dt, without per-frame rounding/minimum. Matching Apprentice mastery alone yields 1.35/s (×0.45). Regeneration remains independent.
- Quick opt-out checked before channel routing in Requiem; native OSSC action gets a selective action filter for opted-out profiles. Ready casting and provider require Spell stance; switching to weapon cancels pending/active channel. Existing single-owner and stop callbacks preserve exclusivity. Early release, selection/death/animation interruption/reset/inactive/load/depletion clean up. Remove only owned +1 waterbreathing, preserving racial/item/other sources.
- Noise emits once on successful activation. Existing maintained channels award no XP; preserve that policy rather than add per-frame/start XP. PREPARE_START and cancellation diagnostics plus START/STOP/spent use existing debug gate; no per-tick log spam.
- LOAD concentration registration reused unchanged: inert no-duration selector, not native timed buff. MWE flat-upkeep preview shows Apprentice, preparation, no Quick/Empowered, free preparation and hands occupied. Short RU/EN multiline description. Existing catalog bootstrap now grants eight Alteration spells, skill100, +1000 Max Magicka/refill, current8 test perk points; no Conjuration/NPC fixtures restored.
- Tests passed: actual provider/controller mocked preparation/release/stance/death/selection/animation/zero/load/inactive; external native effect preservation; FPS-independent 3/s without combat API calls; Requiem/OSSC Quick rejection; real cost API Apprentice1.35/s; LOAD/MWE and eight-spell bootstrap. Levitation/Flight (including actual external handler), Knock and Mage Armor regressions pass; 294 Lua files parse; diff check passes. Underwater air/drowning and real UI/input remain UNTESTED.
- Scope: no potions, ingredients, scrolls, enchanted items, vanilla effects or oxygen UI altered. No save schema migration; restart for new LOAD spell. Native provider save cleanup already records effectId/applied contribution.

## 2026-09-27 — Continuous preparation-to-channel presentation

- User reported a second cast-like stage and two sounds. Runtime log confirms timed quickbuff reaches ready at 15:24:49.453, then old handoff stops VFX/animation and restarts quickbuff HOLD at 15:24:49.454. This is a presentation restart, not a second native spell.
- IMPLEMENTED / runtime UNTESTED: successful preparation now stops only preparation audio and transfers existing pose/particles to the provider. Same-profile animation start adopts current timed windup/hold; no cancel/replay. Provider adopts/reasserts only hand VFX without another castStatic. Failed activation and early cancellation still clear all presentation; different-profile Levitation keeps its Flight delegation.
- Concentration preparation explicitly uses one-shot school audio (no repeated loop during 2s). Other prepared spells retain prior audio behavior. No new sustain or activation sound. Exact cause of both perceived sounds was not separately acoustically measured; the confirmed presentation restart and looping preparation cue are both removed.
- Tests: actual controller keeps preparation presentation on activation; actual animation same-profile adoption makes no play/cancel calls; VFX adoption does not replay castStatic; actual audio options loop=false for concentration, unchanged default for other spells. Water Breathing/Levitation/Flight/Knock suites pass, 294 Lua files parse, diff clean. In-game sound/continuity still UNTESTED.
- No timing/upkeep/balance/save/record changes. Restart and compare one uninterrupted2s preparation → silent sustain; early release/failed activation still cancel safely.

## 2026-09-27 — Water Breathing presentation accepted

- User confirmed “ок давай считать что все хорошо” after the preparation-to-channel continuity and one-shot preparation sound fix. Current follow-up accepted; presentation transition/audio marked TESTED / user-confirmed.
- This confirmation does not establish completion of every underwater, save/load, race/source or resource edge-case test in the original manual matrix. Those retain their prior verification status.
- Documentation-only update; no code, balance, configuration or save changes. No remaining blocker reported for this follow-up.

## 2026-09-27 — Water Walking / Хождение по воде

- DECIDED / IMPLEMENTED, runtime UNTESTED: one `requiem_alt_water_walking`, Apprentice Alteration concentration. Native owned +1 `waterwalking`, only while held. No duration, special preparation, custom surface/physics, teleport or separate perk. Reuses existing school/rank/mastery metadata and existing framework rules.
- Profile: default channel animation, Spell stance required, Quick and Empowered disabled. No prepareTime override: existing immediate channel start applies effect, ordinary0.34s channel windup continues into hold. Immediate profiled channel plays existing school start audio once (no sustain loop); owner-stop callback clears preparation/start audio. No native/OSSC second cast. Existing Water Breathing/Levitation preparation unchanged.
- TEST / NOT FINAL: outOfCombatDrainPerSecond=1, combatDrainPerSecond=5, combatGraceSeconds=0. Existing RequiemThreat.isInCombat() or isEngineCombat() determines combat, identical to Levitation; no independent detector. Switching is immediate on current update. Shared upkeepWindow reports COMBAT_DRAIN for zero-grace entry (numerical allocation already immediate); no new grace behavior for Levitation.
- Gross cost = (1*oocSeconds + 5*combatSeconds) * matching mastery * Intelligence * armor * BattleMage * other explicit modifiers, via getChannelCost/raw cost. No per-frame rounding/minimum; Apprentice mastery alone gives0.45/2.25 per second. Regen remains independent. START/transition/STOP spent logging reused, no per-tick spam.
- Shared controller/provider guards reject both Quick paths and non-Spell stance, stop on weapon/selection/death/animation interruption/release/depletion/reset/inactive/load and enforce one owner. Only owned native contribution removed; item/racial/other sources preserved. Movement and camera input remain unchanged; engine handles sinking/swimming after release. No per-frame or new channel XP; one noise event at activation.
- RU/EN short multiline tooltip shows Apprentice, concentration, no Quick/Empowered, hands occupied and dynamic OOC/combat rates. Profile mechanicsKey avoids Levitation speed/grace wording; native fixed duration hidden. Existing LOAD concentration registration and bootstrap reused: now nine Alteration spells,100skill,+1000maxMagicka/refill,current8testperkpoints; no legacy fixtures.
- Tests passed: real controller/provider under mocked APIs, immediate start, FPS-independent1/5 and zero grace, active-combat start, all cleanup paths, other-source preservation, Quick/OSSC opt-out and ownership, LOAD/MWE, actual cost API0.45/2.25, nine-spell bootstrap; Levitation/Water Breathing/Flight/Knock/Mage Armor regressions,294Lua syntax,diff. Real movement/surface/swimming and UI/audio remain UNTESTED.
- No potions/ingredients/scrolls/enchantments/vanilla NPC spells or third-party changes. No save format migration; restart OpenMW for new LOAD record. Manual next: walking/back/strafe/camera, cast while swimming, release above water, combat transition, depleted Magicka and weapon switch.

## 2026-09-27 — Water Walking preparation / swimming restriction

- Latest user instruction supersedes immediate activation: effect must wait until preparation animation finishes; spell must not work underwater. IMPLEMENTED / runtime UNTESTED.
- Profile prepareWithChannelWindup=true resolves duration from shared channelAnimation.windupSeconds (currently0.34s), not a separate2s delay. waitForPreparedAnimation=true additionally gates activation on existing animation.isPrepared/hold; elapsed time alone is insufficient. Missing/interrupted animation cannot activate it. Preparation is free, early release cancels; existing pose/VFX handoff preserved.
- Native Actor.isSwimming provides environment restriction via channel.forbidSwimming=true. This intentionally rejects both submerged swimming and surface swimming, while surface walking remains allowed. Shared provider canStart is checked before preparation and during it, again before native effect application, and throughout upkeep. Entering swimming cancels the owned effect; unrelated native sources remain untouched. No water-height/oxygen/physics heuristics added.
- RU/EN rejection message and tooltip explicitly explain swimming/underwater restriction. No upkeep/grace/rank/empowerment/Quick changes.
- Mocked tests cover delayed animation-ready after timer, no effect/cost before ready, early release, underwater/direct-route rejection, immersion during preparation/active, preservation of other sources. Full channel/Knock suites pass,294Lua syntax/diff pass. Engine shoreline/submersion behavior still requires real game verification.

## 2026-09-27 — Surface swimming allowed; submersion approximation

- Latest user clarification supersedes the broad swimming ban. Surface swimming is allowed; deeper submersion is denied at preparation/start/upkeep. User asked to use breath-holding state. Inspected installed0.51 Lua docs: no breath timer/isSubmerged binding; isSwimming alone cannot distinguish these states.
- Engine source research: drowning uses World::isSubmerged independent of Water Breathing, then separately checks the breathing effect. isSubmerged tests feetZ +2*physicsRenderingHalfExtents.z/fSwimHeightScale < waterLevel. Lua also lacks those exact physics rendering extents. Camera tracking varies by view; pathfinding bounds can be a default exterior size, so neither is an exact substitute.
- IMPLEMENTED / runtime UNTESTED fallback: channel.forbidSubmerged replaces forbidSwimming. In wet cells with native swimming state, use actor:getBoundingBox().halfSize.z*2 as approximate height and existing fSwimHeightScale in the engine-style threshold. This is NOT the native breath flag and NOT guaranteed to match the oxygen bar boundary: render bounds can depend on model/pose/equipment. No camera or breathing-effect dependency, no breath timer/physics changes. Invalid bounds deny with localized retry message rather than label unknown state as submerged.
- RU/EN tooltip and rejection now permit surface swimming and prohibit underwater use. Preparation, upkeep and cleanup unchanged. Tests verify surface allowance, deeper immersion stop, another Water Breathing source not bypassing restriction, dry cell, boundary/scaled geometry; existing channel suites,294Lua parse,diff pass. Exact engine boundary and swimming-to-surface behavior need in-game validation.
- Sources: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/actors.cpp (updateDrowning); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/worldimp.cpp (isSubmerged/isSwimming/getPathfindingAgentBounds); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp (getBoundingBox). Upstream implementation inspected as reference, not claimed to be an exact revision match for installed build.

## 2026-09-27 — Permissive Water Walking depth limit

- DECIDED / IMPLEMENTED, runtime UNTESTED: user reports surface swimming still rejected and explicitly allows shallow underwater casting. This supersedes strict submersion/breath-boundary rules above.
- Replace pose-dependent bounding-height approximation with max(0, cell.waterLevel - actor.position.z). Allow depth <= channel.maxWaterDepth=256 world units (feet/origin depth, TEST / NOT FINAL); block deeper water. No swimming, camera, bounding-box, oxygen or Water Breathing dependency. This intentionally tolerates a small native rise near the surface, while denying activation from deep water.
- Existing canStart guards cover preparation, activation and upkeep. Missing water data in a wet cell rejects safely; dry cells remain allowed. Initial preparation rejection logs depth/limit under the debug gate; no per-frame logging. Active depth exit removes only the owned effect with reason=water-depth.
- Preparation still waits for shared windup and animation readiness. Upkeep1/5, combat grace0, ranks, ownership and Quick/Empowered restrictions unchanged. RU/EN messages and mechanics text now explain shallow allowance.
- Checks passed: real controller/provider with mocked OpenMW APIs, surface120/shallow200/exact256 allowance, deeper-than-limit rejection, deep entry during preparation/upkeep, invalid water data, source preservation; channel/Knock/Flight regressions,294Lua syntax and diff check. No real game test performed. No potion/scroll/item/physics or save-format changes.
- Next: restart OpenMW; try surface swimming and a shallow dive, then a deep dive. Confirm preparation completes before support, deep cast rejects, release sinks normally. If surface still rejects, inspect PREPARE_REJECT depth/limit and calibrate the single developer-config threshold.

## 2026-09-27 — Water Walking depth fix accepted

- User replied “отлично” after the permissive depth fix. TESTED / user-confirmed for the reported surface-swimming casting issue; current fix accepted.
- This confirmation does not establish that every deep-water boundary, character scale, interruption or save/load case was tested. Those retain their previous verification status.
- Documentation-only status update. No code, design, balance or save changes; maxWaterDepth=256 remains TEST / NOT FINAL. No remaining blocker reported for this follow-up.

## 2026-09-27 — Slowfall and one-charge Jump

- DECIDED / IMPLEMENTED, runtime UNTESTED: Slowfall Novice concentration (Quick yes, Empowered no); Jump Apprentice one-shot charge (Quick/Empowered yes, existing Alteration perk). Shared catalog/ranks/costs/casting/animations/MWE/noise/XP; no parallel channel system or flight physics.
- TEST config: Slowfall native magnitude10, flat2Magicka/s; Jump cost30, preparation.30s, lifetime15s, height multiplier1.5..2.5 linearly across baseAlteration25..100, clamped. Empowered increases bonus above1 by1.5: max3.25 height; shared Magicka1.5x. Native jump magnitude calculated by inverting the existing engine impulse formula; no movement input/position/velocity writes or hidden protection.
- Jump has one replaceable charge, consumed by native Acrobatics_Jump notification, not a button edge/fall event. Paused menus do not expire it; death/load/inactive clear it. Native owned Jump modifier is excluded from Requiem fall-safe distance, and removed without touching foreign effects. Noise/XP once on cast; no extra XP on jump. Slowfall follows existing channels' no-XP policy and source-safe cleanup.
- Fall resolver keeps ordinary height-based damage. Only observed airborne Slowfall descent over.10s caps stored effective drop to v²/(2g), with native gravity conversion in config. No ground-contact sample/no automatic effect immunity; fast descent can still hurt and early release accumulates new drop. This is average Z/time telemetry, not an exposed physics velocity; late activation remains conservative.
- Existing starter now grants11Alteration spells;100skill,+1000maxMagicka/refill,8perkpoints unchanged; no old fixtures. RU/EN tooltips explain Quick/Empowered, charge timeout/height and concentration upkeep without false vanilla duration.
- Automated checks passed: new charge/fall/pair mock suite, actual Quick channel/cost/LOAD/MWE/noise/bootstrap coverage and previous channel/Knock/Flight/Mage Armor regressions;297Lua parse, RU/EN YAML parse and diff check. Native flight/jump/landing and presentation still require game tests. No potions/scrolls/items/ingredients/NPC spell lists changed. Restart for new records/script; pending charge clears on load, no save migration command.
- Full formulas, changed files, engine references, known limits and manual matrix: [CHAT_HANDOFF_JUMP_SLOWFALL.md](../CHAT_HANDOFF_JUMP_SLOWFALL.md).

## 2026-09-27 — Jump / Slowfall accepted

- User confirmed “все ок” after implementation and the requested game check. Current Jump / Slowfall implementation accepted: TESTED / user-confirmed for the reported gameplay check.
- This is not confirmation that every case in the manual matrix was exercised. Detailed boundary, movement-lock, late-activation and save/load cases retain their prior verification status unless separately confirmed.
- Documentation-only status update; no code, design, save or balance changes. All provisional values remain TEST / NOT FINAL. No new blocker reported.

## 2026-09-27 — Unified Armor / Block charge mass and Stability

- DECIDED / IMPLEMENTED; runtime UNTESTED. Existing impact_model now owns chargeMass/calculateChargeKnockdown/formatChargeBreakdown for both natisk abilities. Physical mass = existing body-bounds mass + raw equipped non-shield armor; never EAW, AR, capacity or inventory load. Shields excluded from body rush and target mass; Shield Charge adds actual CarriedLeft shield raw weight once and multiplies attacker mass by1.25 (TEST / NOT FINAL).
- Shared preserved curve: massChance=clamp(45*(attackerEffectiveMass/targetMass)^1.5,0,95)%; final=massChance*(1-existing Impact Resistance), clamped0..100. No minimum. Shield's old hard body-size KD gate retained; its old special100%-resistance probability and extra special-melee modifiers are superseded for charge only. Ordinary Impact Resistance/stagger/special-melee implementations unchanged.
- Separate activation/momentum/contact/cooldowns/resource/animation systems retained. Both victim paths reuse existing BullRushImpact/hit reaction, real masses and source/chance breakdown; failed roll remains stagger with Fatigue floor. Armor backfire logic remains tied to failed final roll. No coordinate impulse.
- RU/EN perk and Stability descriptions updated without numeric UI changes. No Feather/Burden, EAW mechanics or ordinary melee changes. No save migration; restart Lua.
- Mock tests pass: shared resolver, actual armor EAW/movement, actual controller/victim paths, missing shield, hard gate, cap/no-min and raw mass. Same attacker/target:156.4body vs214.25shield effective mass =>25.8294% vs41.4134%. EAW96.4→48.2 changes land penalty20→14.46%, not mass/chance/IR. Prior/current IR, ordinary normal/power stagger and special melee results identical.298Lua parse, YAML and diff checks pass. No game test performed.
- Full changed files, formulas, migration, limitations and manual matrix: [charge handoff](../CHAT_HANDOFF_CHARGE_MASS.md).

## 2026-09-27 — Charge testing equipment and skills

- User requested a full iron armor set with shield and Armor/Block100. IMPLEMENTED in existing Alteration test bootstrap; runtime UNTESTED.
- chargeTest developer config enables9iron items (cuirass, boots, greaves, helmet, two pauldrons, two gauntlets, shield) and armor/block100. Global starter adds only missing items; no duplicates on reload, no automatic equipment replacement. Player starter uses RequiemLeveling.debugSetSkillBase for canonical skills and waits for the API.
- Existing Alteration spells/skill/Magicka/perk-point setup retained. No automatic perk purchase or new combat fixture. Restart/load a game to receive items and skill setup; no save migration.

## 2026-09-27 — Equal short charge windup

- DECIDED / IMPLEMENTED by explicit user request: both Armor Bull Rush and Block Shield Charge require0.35s momentum. Armor minimumMomentumSeconds changes2.00→0.35; Shield remains0.35. Supersedes previous preservation of distinct windup times.
- Remove exact windup time from RU/EN Armor perk description and its unused localization parameter. Shield description already contains no exact time. Requirements/graph links and all contact/mass/resource rules unchanged. Armor controller reads developer config directly, including diagnostics.
- Files: balance_config.lua, armor_bull_rush.lua, perk_framework_integration.lua, ru.yaml, en.yaml and current/changelog/combat/handoff docs. No new commit, no save migration; restart OpenMW. Static Lua/YAML and diff checks passed; in-game timing UNTESTED. No known new issue or open design question; next step is test both charges with the short windup.

## 2026-09-27 — Short charge windup accepted

- User confirmed “все ок” after the0.35s windup change for both charges and removal of exact timing from perk descriptions. TESTED / user-confirmed for this follow-up; current change accepted.
- This does not establish exhaustive testing of the full mass/resistance, equipment bootstrap or reaction edge-case matrices. Those retain their prior verification status.
- Documentation-only status update; no code/config/design/save changes, no new commit. No new issue or open question reported for windup; no further action required for this follow-up.

## 2026-09-27 — Feather / Burden mobility magic

- DECIDED / IMPLEMENTED; runtime UNTESTED. Two Apprentice Alteration one-shot spells, Quick/Empowered through existing prepared targeted-direct pipeline. Feather self-targets; Burden aims at actors. No second native/OSSC cast, no channel/upkeep, no extra perk or empowered spell record.
- Separate Mobility Load resolver: max(0,EAW*(1-FeatherReduction)+BurdenAmount). Original EAW, raw physical mass, charge/Impact Resistance, magic armor cost, AR and carry systems unchanged. Existing movement/swim/Fatigue caps consume Load; sheet reports EAW and Load separately.
- TEST config: Feather60s, EAW−40/60%, jump HEIGHT×1.20/1.35, residual fall×.70/.50, base cost25; Burden20s, load+40/60, jump HEIGHT×.75/.55, no extra fall damage, base cost30. Both preparation.30s, shared empowered Magicka×1.5. Native timed custom payloads index0/1 in one record each; strongest/equal-refresh/weaker-preserve policy, native expiry/dispel/save.
- Existing Jump owner combines charge and mobility height multipliers once, including signed suppression; existing Slowfall landing calculation precedes Feather residual reduction. NPC adapter reused; creatures retain native baseline and receive only mobility-induced changes. Starter now13Alteration spells; all current skills/Magicka/iron/perk fixtures retained.
- Automated actual runtime/mock tests cover formula/stacking/native payload confirmation, NPC/creature movement, Jump/fall/Slowfall, mass/IR/charge invariants, actual magic-cost EAW60 invariant,13spell LOAD/bootstrap, noise/XP/MWE. No game test performed. No potions/scrolls/items/ingredients/NPC lists changed.
- KNOWN LIMIT: custom effect IDs lack vanilla ResistMagicka mapping in inspected OpenMW source. Native absorption/reflection remain enabled; do not claim full vanilla Burden resistance semantics. Engine presentation/hostility/negative Jump/save/dispel need game tests.
- Full changed files, formulas, tests, save notes and manual matrix: [Feather/Burden CHAT HANDOFF](../CHAT_HANDOFF_FEATHER_BURDEN.md). No new commit; base3c597cd, preserve pre-existing dirty work.

## 2026-09-27 — Burden aimed animation and travelling projectile

- User follow-up supersedes instant targeted-ray application for Burden. IMPLEMENTED / new delivery runtime UNTESTED. Old logs verify normal40/~20s applications and explain INVALID_TARGET on scenery; that incorrectly shared Knock's door/container hint.
- Burden now uses Knock's boundWeapon animation profile, same.30s preparation. Shared targeted-direct executor supports delivery='projectile'. Installed SFP owns real flight/collision and native-speed visuals; aim ray only selects crosshair convergence, origin is caster torso. No required target at release; wall/miss/expiry silently completes. No second native/OSSC animation/cast.
- SFP launches one hidden inert visual carrier, never the public normal+empowered payload record. Tracked impact invokes existing mobility executor exactly once with correct empowerment, followed by native-confirmed XP. Existing payment/noise once; duplicate SFP cast sound/VFX disabled, SFP owns impact. Feather/Knock unchanged; starter remains13public spells.
- Config TEST transport: aim10000units,lifetime8s,spawnOffset0,torsoHeightRatio.70,fallback96units,completionGrace1s; speed comes from SFP native/effect defaults. No balance/cost/duration/magnitude change, external SFP files untouched.
- Tests: actual client/global delivery with mocked SFP covers flight-before-effect, normal/empowered, moving victim, aim convergence, camera obstruction, walls/misses, duplicate/foreign events, pause/expiry/load, one cost/noise/XP/presentation; LOAD carrier/bootstrap/Knock/Feather and mobility/Jump/channel regressions pass. Game visuals still UNTESTED. Restart for LOAD carrier, no save migration; in-flight associations clear on load.
- Known limits: SFP required and its swimming gate retained; external launch failure reports a clear error but existing prepaid cost is not refunded. Prior custom Burden resistance limitation unchanged. Full files/test evidence/manual matrix: [CHAT HANDOFF](../CHAT_HANDOFF_BURDEN_PROJECTILE.md).

## 2026-09-27 — Burden projectile speed ×1.5

- DECIDED / IMPLEMENTED by user request; runtime UNTESTED. Burden profile now has `projectileSpeedMultiplier=1.5` (TEST / NOT FINAL), shared by normal/empowered casts. LOAD carrier registration multiplies the visual template's speed by this per-spell value; omitted multiplier defaults to1. SFP retains native GMST and race-normalisation handling, so result is1.5×previous automatic speed. No global effect or external SFP changes.
- Changed code: balance_config.lua, content.lua. Cost/magnitude/duration/preparation/lifetime unchanged. Fixed8s lifetime therefore permits a longer maximum travel distance. Restart OpenMW for LOAD record refresh; no save migration.
- Existing LOAD/Knock/bootstrap regression and303Lua syntax checks passed; diff check passed. No new game test. No new known issue; next step is compare normal/empowered bolt speed in game.

## 2026-09-27 — Burden actor-oriented projectile launch

- DECIDED / IMPLEMENTED; game UNTESTED. Latest user instruction supersedes crosshair convergence: projectile direction is actor rotation × local forward (0,1,0), including pitch/yaw, sampled at release. Free third-person camera orbit no longer changes firing direction. No aim ray or asynchronous aim delay for projectile delivery; Knock's direct targeting remains unchanged.
- Native OpenMW launchMagicBolt uses actor pitch/yaw and torso height, not a hand bone. Shared projectile originHeightRatio changes .70→.75 (native TorsoHeight); Lua render bounding height approximates engine physics rendering extents, so exact native origin parity is not claimed. Fallback96 and offset0 retained; obsolete aimRange10000 removed. Burden speed multiplier1.5, preparation, payment, collision ownership and single animation remain unchanged.
- Code: targeted_spells_player.lua, balance_config.lua; tests: test_projectile_delivery.lua. Mock client/global delivery tests cover actor direction with vertical component, opposite camera direction, no projectile aim ray, origin height, normal/empowered impact and existing ownership/resource guards. Knock/LOAD/bootstrap regression and303Lua parse checks pass. No in-game test or new TESTED status.
- No new commit (base3c597cd), no save migration. Restart OpenMW; test first/third person, camera facing character, and upward/downward shots. Existing SFP/custom resistance limits remain. No potion/scroll/external-mod changes.
- Sources: [native projectile manager](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/projectilemanager.cpp), [actor Lua rotation binding](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp), [TorsoHeight](https://raw.githubusercontent.com/OpenMW/openmw/master/components/misc/constants.hpp).

## 2026-09-27 — Cumulative startup spell library

DECIDED / IMPLEMENTED, gameplay UNTESTED. Explicit user request supersedes earlier school-only startup restrictions: keep all implemented/developed spells in the canonical startup grant permanently across changes of test focus. The current Alteration starter now grants all45 implemented spell_catalog entries plus11 earlier utility spells (four Detect, Mirror/Ward, random/aimed teleport, Telekinesis, Muffle, invisibility). Future implemented catalog entries join automatically; noncatalog spells belong in additionalSpellIds. Do not prune this library when switching schools. Internal carriers/markers, unfinished spells and ability selectors are excluded. Invisibility's existing record is registered when requested by this starter without enabling the old stealth fixture.

Existing stats, perk points, Magicka pool/refill and item setup are unchanged; no NPC/summon fixtures enabled. Grants skip known or unavailable records. No save migration; restart OpenMW and load/start game to run the existing player-added setup. No new commit, base3c597cd. Automated bootstrap/Knock regression verifies56 requested public entries, excludes carrier/unimplemented entry, preserves stats/refill;303Lua parse and diff checks pass. Real-game spellbook verification remains UNTESTED.

CHAT HANDOFF: Goal—retain all developed spells at startup. Files—alteration_test_starter_player.lua, balance_config.lua, content.lua, tools/test_knock.lua, CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, DECISIONS. Config—11 additionalSpellIds, existing grantAllImplementedSpells now covers all schools; no balance changes. Save—no migration. Known issues—unavailable records skipped; mastery requirements unchanged. Open questions—none. Next—restart/load and verify the expanded spellbook, especially older utility spells.

## 2026-09-27 — Prepared animation routing and continuous READY hold

DECIDED / IMPLEMENTED; gameplay UNTESTED. Prepared Normal retains explicit OSSC visual profiles, Prepared Empowered now uses native `spellcast` target start/release/stop independently of mechanical range. One start→stop timeline freezes at READY with speed0, resumes on input release and gates one direct gameplay effect at the release key. Shared timeline is reused by existing player animation interface and NPC controller; Quick/channel paths stay unchanged. All26 currently implemented empowered-enabled spells migrate; Bound Weapon/Armor/Shield have no empowered permission and remain normal.

No preparation/cost/potency/perk/rank changes. Central visual settings: native READY lead0.10s, normal OSSC lead0.02s. Missing animation fails closed with refund. Cumulative56spell starter preserved. Source text keys read from original first-/third-person KF; assets untouched. Automated timeline/controller tests cover0.45/1.60s preparation,5s freeze, continuous release, one application, player/NPC cancel/refund; existing magic regression suites pass. Native visual pose/continuity and camera modes require actual gameplay testing.

Permanent architecture, exact source timing, limitations and manual matrix: [Casting animations](../DESIGN/CASTING_ANIMATIONS.md). Per-spell audit: [Casting audit](../DESIGN/CAST_ANIMATION_AUDIT.md). Recovery context: [CHAT HANDOFF](../CHAT_HANDOFF_CASTING_ANIMATIONS.md). No new commit; base3c597cd. No save migration; restart OpenMW.

## 2026-09-27 — Bound equip confirmation and consistent summon modes

DECIDED / IMPLEMENTED, gameplay UNTESTED. All18 implemented creature summons now permit Quick and empowered prepared casting like Scamp. Removed Quick prohibition for Ogrim/Bonelord/Lich/Golden Saint/Dark Seducer; future Dremora Lord profile aligned but still unimplemented. Preparation/cost/duration/multiplier values unchanged.

Permanent rule: prepared-only release spells cannot be empowered and use native two-handed animation with normal gameplay. Shared permission gate, visual resolver and summon/Knock previews honor this. Full profile reaches player animation router; NPC already uses it. Bound Weapons therefore use native normal preparation; channels unchanged.

Bound Weapon creation formerly queued equipment and drew immediately. Now waits for exact bound-instance confirmation before Weapon stance; bounded retries preserve other equipment/ammo and correct old-slot restoration during handoff. Central technical config magic.conjuration.boundWeaponEquip: confirmationTimeoutSeconds1.0, stanceGuardSeconds0.35 (existing duration), retrySeconds0.05. Timeout/expiry cleans temporary gear/marker; intentional sheath after handoff retains cleanup behavior. No indefinite equipment lock. Identified ordering hazard fixed; actual reported visual case needs gameplay confirmation.

Actual lifecycle mocked with deferred equipment passes old sheathed weapon, restoration race, ammo/shield preservation, timeout/expiry/sheath cleanup. Prepared/player/NPC and all18summon tests, Knock/LOAD/bootstrap, channel/Flight regressions pass.306Lua syntax/diff checks pass. No save migration; restart. No new commit (base3c597cd);56spell starter retained. Recovery context: docs/CHAT_HANDOFF_SUMMON_MODES.md.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.


## 2026-09-27 — Lock visuals and unconditional lock-tier HUD

IMPLEMENTED / gameplay UNTESTED. Fresh reproduction at 20:00:36 confirms OpenMW COLLADA DOM failures loading lock_plate.dae and lock_cylinder_safe.dae; session/input/tools themselves start normally. Ship baked .osgb versions and use them in config and runtime defaults. Original DAE geometry, material data, embedded texture pixels and remote Collision node survive exact OSG serialization round-trip. No camera/tool transforms or balance changes. tools/build_lock_visuals.py rebuilds and verifies assets with the installed OpenMW OSG libraries.

Locked door/container contextual HUD always shows the localized lock tier (or canonical Key Only label), independent of trap action settings, probe and perk. Passive lock-info has no action key and does not capture combat controls. Trap inspection/disarm action still requires applicable setting + Security root perk + usable probe; existing trap/settlement rules remain. Unlocked targets do not gain a lock-tier label.

Automated context setting/perk/probe matrix, passive layout/control tests, Knock security regressions, Lua parse and diff checks pass. Real first-/third-person rendering and HUD need game verification after restart. No save migration or new commit. Recovery: docs/CHAT_HANDOFF_LOCK_VISUALS.md.


## 2026-09-27 — Lock diffuse texture export correction

User confirms restored lock geometry; screenshot006 and 20:11 log show missing diffuse textures plus ShaderVisitor unknown texture errors. Root cause: default COLLADA filename importer exports diffuse texture/UV on unit1 with empty unit0. OpenMW recognizes unnamed diffuse on unit0; previous full-scene round-trip did not check shader semantics. Builder now moves TextureModeList, TextureAttributeList and TexCoordArrayList together to unit0, with assertions rejecting unexpected source layout. Both OSGB assets rebuilt; embedded pixels, geometry, materials and collision unchanged. Exact adjusted scene serialization round-trip passes. Fix IMPLEMENTED / gameplay UNTESTED; restart and verify textured lock in both views. No balance/save changes.


## 2026-09-27 — Lock texture fix confirmed

TESTED (user confirmation): user reports success after the diffuse texture-slot correction. Restored lock geometry and textures are confirmed in gameplay. This confirmation does not establish coverage of every camera mode or the full contextual HUD eligibility matrix. No implementation, balance or save changes in this follow-up.


## 2026-09-27 — Stability and Spell Armor

DECIDED / IMPLEMENTED; gameplay UNTESTED. Stability (Alteration50) applies ×1.50 timed Alteration duration and ×.75 channel upkeep only. Explicit catalog lifetime policy excludes Jump charge, Knock and unrelated timers. Mage Armor mastery/empowered stacking preserved; final native duration rounded to whole seconds; Feather/Burden keep potency.

Spell Armor (Alteration75, Improved Mage Armor dependency with graph link) contributes one live5% armored/15% unarmored elemental special-protection source only while Mage Armor is active. Shared mage_armor_state resolver now serves both specializations; EAW irrelevant. Existing multiplicative protection, Character Sheet and post-cap engine adapter reused. No AR/physical DR/resistance perk or Empowered Alterations change.

Automated tests pass: records, cost API, dynamic5/15/0, independent layers, ordinary resistance composition, graph requirements and casting/channel/mobility regressions;310Lua parse/RU-EN keys/diff check. Real gameplay/UI/damage tests remain pending. Bootstrap56spells/100Alteration/+1000Magicka/8points preserved; named perks selected manually. No save migration, restart required. Architecture and manual matrix: DESIGN/ALTERATION_PERKS.md. Handoff: CHAT_HANDOFF_ALTERATION_PERKS.md.


## 2026-09-27 — Stability prerequisite and startup LOAD repair

DECIDED / IMPLEMENTED, gameplay UNTESTED. Latest user instruction adds Adept Alteration as Stability prerequisite, with requirement.graph edge; skill50 and bonuses unchanged.

Fresh21:02:11 log identifies missing starter spells: content.lua:564 pairs(table expected, got userdata) aborts onContentFilesLoaded during Feather/Burden Stability payload generation. Previous implementation reread registered engine effects and tried to copy/mutate them as Lua tables. Build all four alternatives locally before the single record assignment instead. No starter grants removed or filtered; existing56spell cumulative bootstrap remains. Full restart required to rerun LOAD; no new game/migration command needed.

Regression now mocks immutable userdata record getters, verifies all four payloads submitted at registration and subsequent spell registration continues. Actual dependency check rejects without Adept and accepts with it, graph edge asserted. Existing56spell bootstrap, Stability/protection/cost,1212MageArmor record tests and310Lua syntax/diff checks pass. In-game confirmation pending.


## 2026-09-27 — Transmute Muscles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Apprentice timed self-buff, one public record, Quick + Prepared Normal + existing native empowered route. Normal +25MaxHealth/+30Carry/+10H2H; empowered+40/+50/+15;60s both,90s with shared Stability. Explicit independent pure sources; no Strength, mass, EAW or Mobility Load modification. Existing safe max-resource lifecycle/carry/H2H/UI resolvers reused. Equal refresh/stronger replacement, weaker ignored. One release noise and cast XP, no periodic effects.

TEST config cost40 before shared modifiers, prepare0.30s, all magnitudes/duration centralized. Native ActiveSpells owns save/expiry; alternate payload indices in same record, no empowered record. Bootstrap57spells,100Alteration,+1000Magicka/refill/8points retained.

Automated lifecycle/low-highSTR/health/carry/H2H/controller/noise/MWE/LOAD and existing related regressions pass;312Lua syntax/RU-EN/diff checks pass. Real gameplay damage/UI/mass checks pending. Restart required; no migration. Architecture: DESIGN/TRANSMUTE_MUSCLES.md; recovery: CHAT_HANDOFF_TRANSMUTE_MUSCLES.md.


## 2026-09-27 — Transmute native school correction

IMPLEMENTED / gameplay UNTESTED. The catalog already classified Transmute as Apprentice Alteration, but shared pure-effect records belonged to Restoration. Transmute now uses three spell-owned effect aliases cloned from the existing pure effects with native school=alteration. Shared generic Restoration records remain unchanged. pure_bonuses sums aliases into the same canonical Health/Carry/H2H keys. No new stat resolver or magnitude change. Stronger-recast detection recognizes both new aliases and legacy shared IDs for active saves.

Actual LOAD regression asserts Alteration school on every selected effect. Existing Transmute resource/carry/H2H/recast/MWE and Alteration tests pass;312Lua syntax/diff pass. Restart and recast to verify native UI school. Old active effects expire normally; no migration command.


## 2026-09-27 — Restore Daedra utility starter spells

IMPLEMENTED / gameplay UNTESTED. Banish Daedra and Command Daedra are registered by content.registerDaedraControlSpells outside spell_catalog. Only the disabled historical Conjuration fixture explicitly granted them; cumulative starter additionalSpellIds omitted them. Added requiem_conj_banish_daedra and requiem_conj_command_daedra to that permanent supplemental list. Current total59spells. No spell gameplay/rank changes or old fixtures enabled. Existing startup regression explicitly requires both IDs and confirms59grants; diff check passes. Restart/load to apply; no save migration or new commit.

Separately: user confirms Transmute native Alteration school correction works in game (TESTED for that correction only). This does not mark all Transmute lifecycle/combat scenarios tested.


## 2026-09-27 — Telekinesis without Lua Physics Engine

DECIDED / IMPLEMENTED; gameplay UNTESTED. Existing item bridge remains authoritative for LuaPhysics availability. After existing HOLD preparation and upkeep start, missing physics now triggers one global relocation of the original portable item in front of actor facing (not third-person orbit camera), then stops concentration. No auto-pickup, clone, custom flight physics or new cast system. LuaPhysics impulse branch unchanged.

Config telekinesis.fallbackPlacement TEST distance100,height60,wallClearance20,minimumDistance35. Player ray shortens placement before a wall or rejects insufficient clearance. Global handler validates portable target, world/cell, player type, range and destination reach; preserves original instance/rotation/ownership/count. Position is a reachable point at chest level, not ground-snapped: without physics the item can remain floating for normal pickup. Very large objects require manual placement testing.

Missing-interface replies carry cast sequence; stale/duplicate replies ignored. Item notification flag resets on release so subsequent casts work. Existing Magicka spent through detection is retained; no new upfront cost or continued drain after relocation. RU/EN description updated. Automated actual handler/bridge tests pass for one-shot/stale/wall/range/world/identity/repeat/physics behavior; syntax/diff checks pass. Real game placement pending. Restart required to register global script; no save migration. Recovery: CHAT_HANDOFF_TELEKINESIS_FALLBACK.md.

## 2026-09-27 — Standard-cast routing audit (59 startup spells)

IMPLEMENTED / gameplay UNTESTED. Standard Use previously intercepted only catalog profiles: the seven older channels fell through to a native one-shot two-hand cast. The common channelSpellProvider now gates Use and Ready entry as well as Quick. Legacy channels reuse their existing provider-owned preparation/hold/release; a transient channel descriptor only supplies controller ownership and spell-stance validation, without a new catalog payload or preparation timer. Detect preflight receives its internal provider name. Rejected preflight diagnostics tolerate absent catalog profiles.

Audit: 42 catalog release spells (18 summons, 12 bound weapons, 2 bound armor/shield, 3 Mage Armor, 3 Knock, Jump, Feather, Burden, Transmute Muscles); 4 catalog channels (Levitation, Water Walking, Water Breathing, Slowfall); 7 legacy channels (Telekinesis, Detect Life/Keys/Enchantment/Container, Mirror, Ward); 6 legacy one-shot utilities (Random/Aimed Teleport, Muffle, Invisibility, Banish Daedra, Command Daedra). The latter intentionally retain native standard casting and their existing quick route, without empowerment. Transmute follows the shared release normal/empowered resolver. No animation assets, permissions, costs, preparation durations or balance values changed.

Seven legacy channels now suppress native Use, start the existing channel animation, and stop on release/selection/death/provider termination. Quick/Ready ownership remains exclusive; empowerment is unavailable. Automated controller tests cover every legacy channel and normal native fallback, plus current channel, prepared-animation, Telekinesis fallback and 59-spell starter regressions. 314 Lua files parse; diff whitespace check passes. This is code/automated verification, not visual gameplay TESTED. Restart OpenMW; manually check all eleven concentration spells in first/third person, moving and stationary, hold/release/recast and zero Magicka. Recovery: docs/CHAT_HANDOFF_CHANNEL_ROUTING.md.

## 2026-09-27 — Unified spell descriptions and Magic Window Extender

DECIDED / IMPLEMENTED; visual gameplay UNTESTED. All59 current public/startup spells now have concise RU/EN descriptions in the Alteration style: concrete effect first, relevant limitation second, quantitative values in mechanics. Catalog entries default descriptionKey from nameKey. A presentation-only registry covers the13 legacy utilities without enrolling them in ranked cost/mastery gameplay.

MWE uses the same school/rank, cost/upkeep, description, cast-mode and mechanics layout. Existing profile permissions drive Quick/Empowered labels; all11 channels show hold behavior and upkeep rather than a zero upfront cost or fixed duration. Seven legacy channels show their actual unmodified provider config rates; modern channels retain live shared-cost previews. Legacy unranked spells explicitly say rank unassigned and show native record base cost, never a fabricated discounted final cost. Missing modern channel preview shows unavailable upkeep, not zero. Internal native marker rows are hidden; meaningful legacy detection radius, barrier pool/protection, Muffle duration/noise and Daedra power/duration are shown from existing config. Invisibility description reflects Requiem visual concealment with hearing still active, without claiming unimplemented break-on-action behavior.

One UTF-8-aware text-line wrapper preserves authored breaks and caps ordinary lines at58characters for both locales. Shared duration labels and description placement eliminate family-specific duplicates. No gameplay, balance, permissions, save schema, potion or scroll changes. Existing MWE templates and modifier API retained.

Automated actual-layout audit covers59spells ×2locales,11channels, description coverage, localization parameters, duplicate rows, hidden markers, legacy cost/rank fallback,58character wrapping and untouched unknown spells. Transmute/Knock/starter/channel regressions pass; Lua syntax and diff checks pass. Real MWE sizing with installed UI mods remains UNTESTED; restart and visually inspect representative long RU/EN tooltips. Recovery: docs/CHAT_HANDOFF_SPELL_DESCRIPTIONS.md.

## 2026-09-27 — Daedra utilities assigned Adept

DECIDED / IMPLEMENTED; gameplay UNTESTED. User assigns Banish Daedra and Command Daedra to Adept Conjuration. Both now have canonical spell_catalog entries, joining existing rank-based cost/mastery/armor modifiers. Matching Conjuration Adept mastery applies existing×0.45 cost; no new hard perk acquisition/cast gate is introduced. Native records remain owned by registerDaedraControlSpells; no summon tag, new animation profile or empowerment added. Base costs80/120, powers and duration unchanged.

MWE preserves utility descriptions/mechanics while taking school/rank from catalog and using live shared cost breakdown. Cumulative starter now contains48catalog +11supplemental spells (still59); the two spells remain permanently granted through catalog. Automated actual cost/API checks verify Adept and matching mastery, full59spell RU/EN MWE and startup regressions pass;321Lua syntax/diff checks pass. Restart; saves need no migration. Recovery: CHAT_HANDOFF_DAEDRA_RANK.md.

## 2026-09-27 — Preparation/release policy for all59 public spells

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request supersedes the previous legacy-native exceptions. Every current public spell has explicit nonzero preparation. All48 release spells wait at READY for button-up; early release cancels/refunds. All11 concentration spells wait for preparation/animation readiness, then act while held and stop on release. Existing Quick-disabled permissions and empowerment gates remain.

Six previously unprofiled release utilities now use shared direct executors: Banish/Command Daedra use targeted-direct with inert SFP carriers and their original native payload applied on collision; Random/Aimed Teleport, Muffle and test Invisibility use self-buff-direct. Four unranked self utilities opt into native base-record cost through the existing reservation/commit/refund API, not a separate payment system. Daedra remain Adept with shared costs. Native payload preserves caster and defenses; XP is emitted once only after observing a new native active-spell instance. Projectile failure never falls back to a second native/OSSC cast.

Seven legacy channels now declare channelProvider and controller-owned preparation. Detect already supports prepared animation adoption; Telekinesis and Reflect/Ward now adopt prepared HOLD without replaying windup. Reflect prepared activation is synchronous to avoid a one-frame inactive-owner race. Slowfall now has an explicit0.30s preparation; Levitation/Water Breathing additionally require animation readiness. Failed preparation animation blocks casting. Quick release interruption checks selection/death/lost-animation, refunds and cancels; button-up revalidates state.

TEST config: six new release profiles +seven legacy channels prepareTime0.35s; Slowfall0.30s. Existing other durations/costs/powers unchanged. Technical native-application observation timeout0.5s in magicCasting.targeted. RU/EN MWE explains hold-through-preparation/release and channel automatic start after preparation. No new ranks, perks, potions, scrolls or startup grants.

Automated tests: all59profiles nonzero preparation; all release profiles standard early cancel/refund, long READY, one effect after release; every Quick-enabled release profile cancellation/hold/one release/selection interruption; legacy channels Quick/Ready early cancel and automatic start/stop; modern channel regressions; Daedra projectile impact/payload/caster/defenses/one confirmed XP; utility cost reserve/refund/insufficient Magicka;59spell RU/EN MWE; Telekinesis fallback;321Lua parse and diff checks. Visual/gameplay remains UNTESTED. Full restart required for new projectile carriers. Recovery: CHAT_HANDOFF_PREPARATION_POLICY.md.

## 2026-09-27 — Multi-Mark/Recall/Intervention investigation (IN PROGRESS)

User requests four public teleport spells with qualitative Empowered choices: three persistent Mark slots, active Recall, up to three nearest destinations per separate intervention network; no extra ranked/empowered records or perk tree. Existing code has only same-cell Random/Aimed teleport, not a canonical Mark-state or Intervention adapter.

Installed OpenMW0.51.0 f4bec414 API exposes Player.isTeleportingEnabled but no native marked-position getter. Required lossless legacy single-Mark migration therefore remains unresolved. Asked user whether native Recall may preserve/use the old point first and capture its coordinates after arrival; no approval/answer yet (user asked for explanation). Do not assume acceptance or overwrite native state. This question is a design constraint, not a filesystem permission request.

Independent work: mark_slots.lua implements pure three-slot rules, normal/empowered choice lists, active selection, point validation and detached serializable copies. test_mark_slots.lua passes0/1/2/3slots, normal no-growth, replacements, active selection, cancellation/no mutation, pure roundtrip and supplied-coordinate legacy import. NOT wired into omwscripts, casting or game saves; no gameplay change and no claim of completed migration or real save/load testing.

OpenMW source getClosestMarker uses interior door BFS and exterior cell-grid spiral ordering, not Euclidean distance. Any intervention adapter must preserve canonical marker pools and normal/empowered ordering. Source: https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwworld/worldimp.cpp (getClosestMarker/getClosestMarkerFromExteriorPosition). Version-matched verification still needed before integration.

Status: IN PROGRESS; pure helper IMPLEMENTED/automated checks pass; runtime integration UNIMPLEMENTED/UNTESTED. Next: settle legacy migration, implement shared teleport adapter/state/UI and spell profiles, retain standard preparation/release authority, then full automated and manual matrices. Recovery: CHAT_HANDOFF_MYSTICISM_TELEPORT_WIP.md.

## 2026-10-04 — Master Destruction: Fire/Frost/Lightning Storm

Historical implementation snapshot below is superseded by the current Master Storm movement/release/targeting section at the top of this file.

DECIDED / IMPLEMENTED; gameplay/visuals UNTESTED. Three Master-ranked spells added through the existing catalog, content registration, cumulative startup grant (94 current spells), common cost/MWE and owned elemental resolver. Fire Storm: 150 Fire Health, 30ft hostile-only self AoE, Burning, base cost 200. Frost Storm: 14ft piercing Icewind-like 100 Health + 100 Fatigue DPS. Lightning Storm: 120ft first-target-only beam, 100 Health + 50 Magicka DPS. Both channels use 0.10s ticks and 50 base Magicka/s before canonical modifiers. All values TEST / NOT FINAL. No potions, scrolls, perks, new VFX/assets or third-party edits.

Shared `masterRitual` uses the existing native spellcast Self text-key timeline at a TEST 2.0s windup. Quick/Empowered disabled. Input must remain held through the release marker; early release cancels/refunds Fire, channels have no preparation cost. Movement locks for all preparations; Fire and Frost release it on activation, Lightning retains it until channel cleanup. LuaJIT syntax, shared animation/controller/transport/UI/catalog checks pass, including Master early cancellation, marker gate, hostile/obstruction, 10+10 Frost and 10+5 Shock ticks, and lock-state restoration. Live OpenMW pose, control input, damage/defense, sound and VFX remain UNTESTED. Full restart then focused manual acceptance and log review. Recovery: CHAT_HANDOFF_DESTRUCTION_MASTER.md.
