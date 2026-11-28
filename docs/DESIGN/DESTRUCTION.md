# Destruction — elemental spells and perk architecture

## Independent resistance layers — 2026-11-08

DECIDED / IMPLEMENTED; scoped owner/resolver/receiver models TESTED / PASS;
native gameplay UNTESTED. MR no longer adds to the ordinary Fire/Frost/Shock
source pool before its cap. The existing owner independently caps MR and ER,
then represents their remaining-damage product plus existing special elemental
reduction in the final native elemental total. The common victim resolver uses
that total once, with the existing single Ward/absorption outcome; it must not
add a second MR factor. The ordinary matching-element getter excludes the MR
correction, so MR cannot confer ordinary Frost/Shock control protection.
No transport, payment, control threshold, spell profile, native Reflect, base
spell-damage number or external dependency change.
[Exact contract](ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).

## Point-blank target channels — 2026-11-07

DECIDED / IMPLEMENTED. The user reports Lightning Storm and empowered target
channels missing Kagouti at melee distance. The common aim owner previously
rejected actors on the caster-to-palm safety ray, rejected reticle hits behind
the forward palm plane, and missed colliders containing both the eye and palm.

The existing aim -> stream_channel -> elemental_stream_player path now carries
an optional initial actor contact. Transport consumes it only on already-paid
intervals, then continues from the real palm while ignoring that actor for the
same tick/segment. Non-piercing channels stop there; piercing streams preserve
their forward continuation and one-hit set. Beam-only frames never deal damage.
A wall between caster and palm still blocks launch; if an actor precedes that
wall, process the actor and terminate that segment before continuing past cover.
The same contact is available to the existing NPC target adapter; its third
return remains the target point, with contact as a fourth return.

For native convex start-inside misses, nearby actor bounds only shortlist an
actor enclosing the eye/palm and ahead of the casting direction. Opposed native
Actor-only rays must confirm real containment. Their external probe positions
never become damage/beam origins. No bounds-only auto-hit, expanded range,
backward projectile or alternate payload/resolver. The normal selected-hand/
midpoint, costs, upkeep, empowerment permissions, defenses, staff-specific aim
and release-bolt behavior remain with their owners. Transient contacts clear
with existing current-load/reset cleanup; no migration.

TESTED:21 focused models, including the new ten-profile FP/TP Normal/Empowered
contact fixture, independent box raycasts, inside-eye-and-hand containment,
false render bounds/rear actors, paid/batched ticks, one hit, pierce/first-target,
wall-before/after-contact, release and NPC adapter. Isolated native OpenMW0.51
reproduces the Kagouti start-inside miss and confirms8/8 real aim/transport/
victim/Combat cases: Lightning Storm and empowered Lightning Ray/Firesparks/
Icewind in FP/TP, one hit and exact10/8/4/4 Health per paid0.10s interval.
Native fixture directly starts the maintained owner; full-load-order input,
payment, live movement/other creatures and near-cover defense matrix UNTESTED.
Three existing model-fixture failures are recorded in
[known issues](../KNOWN_ISSUES.md#point-blank-channel-contacts--2026-11-07).

## Lightning Storm casting gesture — 2026-11-07

DECIDED / IMPLEMENTED: normal Lightning Storm uses both free hands as an
explicit Master animation exception: empowered-aimed-style gather, a small
post-gather backswing, then the same working palms. Central
`masterDestruction.lightningStorm.prepareTime` is2.4s instead of shared2.0s.
Existing marker-gated activation, stationary preparation/channel, no Quick/
empowerment and100 Shock Health +50 Magicka/s at50 base upkeep retain their
owners. Player/NPC keep the prepared pose through the common timeline.
Models and isolated native poses/timing/hold TESTED; full-profile gameplay and
user acceptance UNTESTED. [Animation/status](CASTING_ANIMATIONS.md#lightning-storm-gather-and-backswing--2026-11-07).

## Grounded Fire Storm gesture — 2026-11-07

DECIDED / IMPLEMENTED. The user requests Skyrim-like slow two-hand gathering
and a sharp downward release, without levitation, and explicitly approves
requiring both hands free. Fire Storm opts into the shared two-hand ritual
clip and an empty-CarriedLeft/Right gate for PLAYER/NPC through commit. Its
existing2.0s preparation, READY/button-up release, costs/damage, single owned
explosion and movement lock/unlock retain their owners; it stays Quick-disabled
and unempowerable. The later pose refinement starts TP with nearly straight
lowered arms freely a little out from the hips and stops at chest level. TP
raises widely before gathering at the chest, with a gradual inward palm turn,
then releases down/out to hip level. FP leaves more room between the hands
around the central glow. READY/held palms face the caster in both views.
The latest TP instructions keep wrists in native neutral rotation throughout
the main clip/hold and bound elbow width. Forearm bending raises
the hands; forearm rotation turns the palms.
TP READY/hold draws the hands closer against the chest, with the elbows farther
forward and moderately away from the torso. The endpoint rises slightly within chest
level to fit this compact pose with neutral wrists.
Intermediate TP raise/downstroke poses also retain elbow space beside the
torso through the common IK's optional clearance constraint; the wrist path,
READY/held pose and gameplay timing retain their owners.
The FP composition keeps palms/energy in view. Five owned
rig clips, hold/socket and emitter metadata are rebuilt through the existing
builder. [Animation/status](CASTING_ANIMATIONS.md#grounded-fire-storm-ritual--2026-11-07).

## Channel activation without a body burst — 2026-11-07

DECIDED / IMPLEMENTED: all eight Destruction channel profiles disable the
one-shot school cast-static via `castBurst=false`. The common VFX owner skips
that burst at both committed activation and direct start; continuous palm/
empowered-center particles and stream presentation retain their owners. No
change to release-spell bursts, preparation, hand rules, payment or damage.
Three Lua syntax checks and four focused models TESTED; corrected native
appearance UNTESTED. [Casting contract](CASTING_ANIMATIONS.md#destruction-channels-omit-the-start-burst--2026-11-07).

## Frost casting palette — 2026-11-07

DECIDED / IMPLEMENTED: every implemented Frost spell uses Frost Cloak's
`frostshield` casting particles through the common casting profile/VFX owner.
The stream, bolt and Adept profile generators reference the Cloak visual source;
their delivery definitions retain `frostdamage`. This covers Icewind, Icy Shard,
Icesphere, Frost Cloak, Icy Lance, Ice Shock and Frost Storm, including supported
Quick/prepared/empowered and active channel presentation. Focused models and
the complete seven-profile audit TESTED; native appearance UNTESTED.
[Common palette contract](CASTING_ANIMATIONS.md#light-and-frost-casting-palettes--2026-11-07).

## Hand-matched emission — 2026-11-05

DECIDED / IMPLEMENTED; scoped models and isolated native presentation TESTED;
full-profile combat acceptance UNTESTED. Bolts/spheres, Novice streams, Expert
hitscan and Master target channels share the existing aim helper's actual
casting-hand frame: ordinary left/right, empowered midpoint. Keep reticle
convergence in FP, actor direction in TP and safety before dispatch. See the
[common casting contract](CASTING_ANIMATIONS.md#hand-matched-projectile-emission--2026-11-05).
This replaces fixed stream offsets and camera/torso-centred bolt launch. It
does not add a delivery system or change upkeep, cadence, damage, flight speed,
range, victim-local Ward/Mirror/absorption, staff-tip streams or reflected paths.

## Multiple equipped auras: Ebony Mail and Vampiric Ring — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. [Artifact contract](ITEMS.md#four-artifact-cuirasses-and-independent-equipment-auras--2026-10-25).
The existing shared Cloak owner now supports multiple deterministic explicit
providers instead of one first-found ring. Ebony Armor1/Cuirass and Vampiric
Clothing8/ring slots validate exact IDs/private constant selector markers.
Each has a separate epoch/visual/cleanup; one spatial/hostility scan serves
both per shared equipment tick. A unique family still emits once even with
multiple copies. Ordinary timed Cloak source/exclusivity/payment/scaling and
current-save remaining duration are unchanged. Player/NPC/biped own the same
mechanics; animals remain inert. No new AI, LOS rule or transport.

Ebony5HP/s uses poison resistance/weakness and pooled absorption through the
existing victim definition table. It is not elemental/destruction-perk scaled,
does not double-apply MR and cannot heal its wearer. Projectileless Ward/Mirror
rules match other Cloaks. Only the Vampiric transfer route creates receipts,
now bound to its exact provider identity/slot/epoch/cell. Removing one provider
cannot stop the other or timed spell. Current-load/death/inactive cleanup and
bounded equipment catch-up remain common. Both authored wearer visuals are off.

## Shared Cloak owner: equipped Vampiric aura — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. The existing timed Cloak owner
now also handles one exact equipped Vampiric Ring provider, mechanically on
Player/NPC/native biped Creatures. Its independent worn source coexists with a
timed elemental Cloak and does not change the three spells' native source,
exclusive replacement, scaling, cost or saved timer. Early animal owners are
inert. Radius/tick cadence and spatial/hostile target selection are shared; NPC
owners use their own public AI Combat targets, not player Threat. No AI choice
or new LOS check is added. Equipment idle discovery is4Hz; offensive scans run
only while equipped. Equipment catch-up is bounded separately from spell ticks.
The Vampiric provider opts out of wearer particles via `wearerVisual=false` after
the user's visual test; existing elemental Cloak visuals are unchanged.

The Health aura extends the common victim-local damage/resource transfer route.
It uses MR/pooled absorption and ordinary native Combat attribution, with no
Destruction perks, elemental payload or projectile Ward/Mirror. Transfer is
bounded final resolved damage/projected living Health, not a per-HitAction
post-native acknowledgment; public0.51 APIs cannot provide that exact receipt.
Source-bound receipts, max-Health cap and current-load cleanup are shared local
mechanics, not native Absorb or another delivery system. Native gameplay and
queued-damage overlap/visuals remain UNTESTED.
[Full item contract](ITEMS.md#vampiric-ring-cloak-aura--2026-10-25).

## Worn Fire spell damage bonus — 2026-10-20

IMPLEMENTED / focused owner models and syntax TESTED; native gameplay UNTESTED.
Ember Hand grants+10% Fire spell Health damage, including Burning, through the
existing caster profile and a shared Health-only multiplier. Secondary resources,
physical fragments, other elements, weapon enchantments and poisons are unchanged.
Projectiles capture the item bonus at launch; channel/cloak ticks read live
bonuses. Existing live perk/virtual-scroll-skill policy remains. Burning and Ward
expected payload use the same multiplier within the existing one-outcome
Ward/Mirror/absorption/resistance pipeline; no new delivery/controller.
[Item contract](ITEMS.md#worn-gloves--2026-10-20).

## Shared stream extension: Magicka transfer — 2026-10-13

IMPLEMENTED / focused models and isolated native resource transfer TESTED;
full gameplay/visuals UNTESTED. The existing stream registry/maintained provider,
transport, Ward and victim-local receiver now also carry the non-elemental
Expert Mysticism Absorb Magicka and the Staff of Magnus profile. Their fixed
resource-only power uses Resist Magicka, no Destruction skill/perks or Health
payload. Only transfer profiles request a beam endpoint at the first target;
existing elemental beam behavior is preserved. Successful transfer supplies
Mysticism XP once per ordinary channel; staff sources still award none.
Three elements' damage, secondary resources, empowerment and costs are unchanged.
Details: [Mysticism](MYSTICISM.md#absorb-magicka-stream--2026-10-13) and
[Items](ITEMS.md#staff-of-magnus--2026-10-13).

## Firesparks staff source — 2026-10-12

IMPLEMENTED / focused models TESTED / full gameplay UNTESTED. The isolated
Firesparks staff extends the existing maintained channel provider with an
authenticated item source. GLOBAL-paid emission time feeds the same stream
owner; real frame time still advances flight. Damage, Burning, collision,
Ward/Mirror/absorption/resistance and ordinary skill/perk scaling are unchanged.
Staff emission uses a calibrated origin in the shared aim module: rendered-view
offsets in first person and actor-relative offsets in third person. It retains
launch obstruction checks and first-person reticle convergence; near targets
behind the muzzle cannot send the stream backwards. This approximates the frozen
silver-staff tip, with visual fit still UNTESTED; it does not track a weapon bone.
Ordinary spell/scroll and Fireball-staff aim remain unchanged.
The staff owns input/weapon animation and pays native item charge, with no
Magicka, school XP or Empowered route. Ordinary spells/scrolls retain their
existing ownership and payment. See [Items](ITEMS.md#firesparks-stream-test-staff--2026-10-12)
for TEST charge values, lifecycle and pending gameplay checks.

## Apprentice/Adept scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 13 changed Lua syntax checks and 20 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Ten owned release BOOKs cover all implemented Apprentice/Adept Destruction spells. Apprentice: `requiem_scroll_firebolt`, `_icy_shard`, `_lightning_bolt`, `_lightning_jolt`. Adept: `requiem_scroll_fireball`, `_icesphere`, `_chain_lightning`, `_fire_cloak`, `_frost_cloak`, `_lightning_cloak`. Existing Normal/Quick preparation and release-marker timing are retained. Shared receipts commit one copy immediately before dispatch; early cancel/preflight failures refund, while a launched miss or later native error stays spent. No Magicka, learned spell, school XP or empowerment.

The seven attacks reuse existing aim, projectile/zone/AoE/chain and victim-local Ward/Mirror/absorption/resistance, armor-mitigated Icy Shard, Burning/Jolt and secondary-resource effects. `elemental_caster_profile` accepts scroll identity for shared `channel_scroll_rules.skillValue`: skill-dependent elemental perks always use 25 without reading actual Destruction; ordinary spells retain real skill and existing flat perks remain live. Transport retains identity after the casting receipt ends. Transient projectiles clear on current load without refund or replay.

Cloaks retain their ordinary native two-effect source (inert Destruction selector plus +10 defensive resistance), fixed 60-second lifetime, exclusive replacement and hostile-only offense. The controller validates the exact source/API before consumption and adds it through the existing self-buff path; a native add failure is already spent. Saved `elemental_cloak_player` state keeps scroll identity for virtual 25 on later ticks/load without re-adding a source or replaying payment. Expiry, Dispel, death and VFX use existing lifecycle.

Nine directly verified base BOOK templates supply immutable appearance/economics only. Common LOAD and bounded public IE/MWE paragraphs show compact RU/EN descriptions; Cloak descriptions use central duration. Starter grants three each once (30 new; 177 total across 59 types), retaining saved per-ID retry/no-refill behavior and the +50,000 carry bonus until the user ends testing. Original world scrolls and external files stay unchanged; no old-save migration. [Decision](../DECISIONS.md), [shared scroll design](MAGIC.md), [pending checks](../KNOWN_ISSUES.md).

## Elemental perk branches — DECIDED / IMPLEMENTED / gameplay UNTESTED (2026-10-04)

The main mastery trunk remains Novice 0 → Apprentice 25 → Adept 50 → Expert 75 → Master 100, with the existing Empowered perk branching from Apprentice. Three new branches, all with drawn graph requirements, are:

| Element | Destruction 25 + Apprentice | Destruction 50 + first elemental perk | Destruction 100 + second elemental perk |
| --- | --- | --- | --- |
| Fire | `requiem.destruction.pyromancy` | `requiem.destruction.cremation` | `requiem.destruction.fire_mastery` |
| Frost | `requiem.destruction.cryomancy` | `requiem.destruction.deep_freeze` | `requiem.destruction.frost_mastery` |
| Shock | `requiem.destruction.electromancy` | `requiem.destruction.electrostatic_discharge` | `requiem.destruction.lightning_mastery` |

Only the first perk of each elemental branch requires a rank perk: Apprentice Destruction. The second and third perks require only the previous perk in their elemental branch plus base Destruction skill 50 or 100, respectively. The newer user direction removed the earlier Adept/Master rank prerequisites. The preceding Lua conditional bug that accidentally added Master to the first tier was also corrected.

One matching specialization perk converts **base** Destruction skill into an explicit offensive bonus: `powerMultiplier = 1 + (0.25 × clamp(baseSkill,0,100) + (mastery ? 5 : 0)) / 100`. At base skill 100 with both perks this is ×1.30, not ×1.25 ×1.05. The caster-side profile is carried with each owned hit; the victim resolver does not inspect player perks. Fire Health/DPS and permitted Burning DPS, Frost Health and linked Fatigue, Shock Health and linked Magicka (including Jolt's accepted timed ticks) scale; Icy Shard/Lance physical fragments, radii, speed, duration, cast preparation, and Cloak defense do not. Outgoing elemental Health/resource magnitudes are scaled **before** Ward and the victim's shared absorption/reflect/resistance outcome. The existing victim resolver then applies the same target elemental multiplier to both direct resource components. Burning/Jolt duration and single-state ownership remain unchanged. These new values are TEST / NOT FINAL.

Burning eligibility is now perk-gated: Pyromancy unlocks it only for Novice/Apprentice Fire spells, Cremation only for Adept/Expert/Master. Without the matching perk, Fire hits deal their ordinary Health damage but never start/refresh the canonical Burning state; Ward charge also excludes locked Burning. Existing active Burning states complete normally.

Freeze and Shock eligibility is evaluated once per *successful initial owned hit* after Ward/Mirror/Spell Absorption, independently for every struck actor. Jolt's later passive ticks cannot trigger a new reaction. The victim's canonical `RequiemDerivedAttributes.getOrdinaryElementalResistance(element)` exposes `rawNet = max(0, active Resist magnitude − Requiem cap correction − Requiem post-cap correction) − max(0, ordinary Weakness magnitude)`. The positive Magic→Element bridge and matching Mastery +25 ordinary Resist source remain included. The ordinary capped value is `min(rawNet, elemental cap)` (currently 90%), and Special Protection is applied later for damage; **control compares rawNet**, not that capped/post-cap value. Rank thresholds are Novice 25, Apprentice 25, Adept 50, Expert 75, Master 100, with strict `<`: equality protects. A 100% raw Frost/Shock target can still take capped elemental damage but cannot suffer Master control. Impact Resistance and physical stagger probability do not participate.

Frost's Requiem-owned Freeze is 2.0s, with a 5.0s target-wide cooldown counted from application. Since 2026-11-06, Shock's separate stagger-like response is 0.45s, followed by its own 5.0s target-wide protection after that reaction ends (admission timer = reaction duration + cooldown). This supersedes the former 5s-from-application timer; physical stagger/knockdown has no additional protection after native recovery. Freeze uses exclusive `animation.playQueued('idle', speed=0)` plus a Frost hit-static particle on the victim; Shock uses exclusive queued `hit1`, with its playback speed matched to animation text keys when available, without calling the physical Impact resolver. PLAYER additionally has Controls/Jumping/Fighting/Magic control switches disabled during the action; Dodge checks the same actor-local frozen state. Existing player/NPC Requiem casts are interrupted at control start and their controllers reject new casts while control remains active. NPC/CREATURE movement and vanilla actions rely on OpenMW's exclusive queued animation lane. Stop/death/inactive/load cancel the owned group and release switches/VFX. Current saves retain the remaining target cooldown, while active short control locks are safely cleared on load. OpenMW 0.51's queued animation API is the [documented exclusive animation route](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_animation.html); actual creature action lock, animation groups, other scripted-queue interactions, and presentation are **UNTESTED** in game. A target without a usable queued group does not receive a control cooldown, and logs `UNAVAILABLE`.

Mastery cost applies an extra matching-element ×0.90 factor in `magic_cost_rules.otherExplicitMultiplier`: one-shot final cost is the existing base × matching-rank mastery × Intelligence × armor × Battle Mage × explicit spell-cost/intoxication/summon factors × elemental Mastery, then the existing minimum/rounding; channel upkeep uses the same raw formula without per-frame rounding/minimum, multiplied by elapsed seconds. Mastery +25 Resist uses the same owned `activeEffects:modify` source aggregation and ordinary 90% cap as equipment/potions; Character Sheet reads that aggregate. MWE shows the current perk power and locked/unlocked Burning/Freeze/Shock by spell rank, while RU/EN descriptions describe conditional effects. Do not mark gameplay TESTED until an OpenMW run verifies controls, VFX, graph layout, cost and defense behavior.


## Remaining Expert archetypes, excluding walls — DECIDED / IMPLEMENTED / gameplay UNTESTED

The Expert tier now has three groups: **heavy single-target bolts** (Incinerate, Icy Lance, Lightning Strike), **long-range concentration** (Fireshock, Iceshock, Lightning Ray), and **special AoE** (Firenova). No elemental walls or Master ritual restrictions were added. The four new spells are Requiem-owned and reuse the existing casting controller, elemental victim resolver, Ward/Mirror owner, resistance/weakness/capped absorption, tagged no-stagger `Combat.onHit`, canonical Burning, noise and XP rules. They register ordinary inert Self selector records, not native elemental damage effects. The cumulative debug starter catalog has **91 unique spells** including the existing three supplemental Alteration entries. No external mod, dependency or asset was edited.

For these **four** new Expert profiles, TEST preparation is **0.60s** for Quick Normal, Prepared Normal and Prepared Empowered. Casting mode does not add preparation time; Empowered changes magnitude, cost and presentation. The three previously accepted Expert bolts retain their separate **0.90s** profile from the preceding pass. This is a per-profile exception to any broad rank-timing shorthand, pending a future explicit timing rebalance. Quick remains Normal power. All new values below are **TEST / NOT FINAL** in `balance_config.destructionExpert`.

Firenova is one release after preparation: **40 Fire Health** to every visible actor within **28ft**, regardless of allegiance, base cost **100 Magicka** before the shared Expert/Intelligence/armor/equipment modifiers. It excludes the caster and checks world/door/height-map visibility to each candidate; allies and neutral actors can be struck. Each actor receives a distinct owned-hit ID and independent Ward/Mirror, absorption and Fire resistance outcome. A successful hit starts/refreshes the canonical Burning state. Empowered doubles direct Fire to **80** and Burning magnitude through the existing Fire release policy, keeps the radius and preparation, and charges **×1.5 final cast cost** through the ordinary one-payment release transaction. A large, Requiem-side spawn of the installed vanilla Fire **area/collision** VFX presents the burst at the caster; visuals do not own damage. One release noise event and one successful-cast XP result are emitted, never one per victim.

Fireshock, Iceshock and Lightning Ray extend `RequiemDetectChannel` → `stream_channel` with data-driven Expert `hitscan` definitions. The existing channel controller owns preparation, activation while held, one activation noise event, upkeep, Empowered selection, exclusivity, interruption/release/death/load/zero-Magicka cleanup and once-per-channel successful-use XP. The shared stream transport samples a ray every **0.10s** with an elapsed-time accumulator and **100ft** maximum range. First-person aim uses the rendered view transform to avoid Prepared camera-offset drift; third person uses the existing actor/hand stream route. A world/door/height-map ray truncates the line before target casting, so actor piercing never crosses walls. There is no flying projectile or second native/SFP cast. Fire and Frost stop at the first living actor; Shock ignores each struck actor and continues to the next, with at most one event per actor per tick. Dead actors can be skipped. Accepted hits use the existing victim-local resolver and hit presentation. Lightning Ray draws sampled Shock particles along the resolved line with the Requiem-owned centred Destruction bolt mesh instead of the vanilla `VFX_LightningHit` mesh, whose internal offset made the beam appear above the aim point; the first sample starts at the actual ray origin. It refreshes toward aim and removes on channel stop/load. The corrected appearance needs in-game confirmation.

For Fireball, Icesphere, Chain Lightning, Incinerate, Icy Lance and Lightning Strike, a projectile/zone collision now emits the installed vanilla element's **area** static (`VFX_DestructArea`, `VFX_FrostArea`, `VFX_LightningArea`) separately from the victim-local `hitStatic` shown after accepted damage. Fireball emits one burst at its explosion centre; Icesphere emits once per first actor contact and once on final world contact; Chain Lightning emits at each struck actor or its initial world contact; the three Expert bolts emit on actor or world contact. The area burst uses a shared TEST ×3 visual-only multiplier in `destructionProjectiles.areaCollisionVisualScaleMultiplier`: effective scales are Fireball 7.5, Icesphere/Chain Lightning 3.0, Expert bolts 4.5. Actor hit statics and flying projectile scales remain unchanged. Firenova's separate caster-centred Fire area burst now has TEST scale 9.0 (6.0 × 1.5). These sizes do not alter radius, damage application or defense rolls. The static IDs and models were checked read-only against Morrowind.esm. Appearance remains gameplay UNTESTED.

Chain Lightning selects native `shock cast` for preparation and `shock bolt` for the one-time release cue through the shared per-spell Quick/Prepared audio map, matching the other Shock projectiles. By the newer user decision, Incinerate and Firenova use Fireball's `destruction cast` preparation and `destruction hit` release cues through the same audio map. Fireball itself continues to inherit those IDs from the Destruction school defaults. The earlier `requiem_fire_cast`/`requiem_fire_hit` pair for Incinerate and Firenova is superseded; it remains available to other Fire spells. No duplicate audio or casting-animation change was added. Listen in OpenMW before marking the new cues TESTED.

| Channel | Normal DPS before defenses | Empowered DPS (canonical ×2) | Target policy |
| --- | --- | --- | --- |
| Fireshock | 40 Fire Health + canonical Burning on successful ticks | 80 Fire Health; Burning follows the current stream policy | first actor |
| Iceshock | 40 Frost Health + 40 Fatigue | 80 Health + 80 Fatigue | first actor |
| Lightning Ray | 40 Shock Health + 20 Magicka | 80 Health + 40 Magicka | pierces actors, once each per tick |

Normal base upkeep is **20 Magicka/s** and Empowered base upkeep is **40 Magicka/s** under the existing ×2 channel policy. Actual paid upkeep is `magic_cost_rules.getChannelCost(spellId, baseUpkeep × empowerment) × dt`; this applies matching Expert mastery and all other common cost modifiers without integer rounding per frame. At 0.10s each normal tick is respectively 4 Fire Health, 4 Frost Health+4 Fatigue, or 4 Shock Health+2 Magicka. A single elemental outcome scales both Health and secondary resource; absorption or a full Ward block cancels both and Fire Burning. Mirror returns one hit, not a copied channel. The defender's existing no-stagger adapter avoids repeated native HitRecovery and preserves caster attribution on lethal contact/Burning. Fire/Ice present native elemental hit VFX on successful impact; the Shock beam is presentation only. RU/EN MWE tooltips show rank, channel/release instructions, current discounted upkeep or cast cost, normal/Empowered payload, range/radius and preparation. Actual OpenMW sound, visual continuity, first/third-person aim, combat, AI aggression and kill attribution are **UNTESTED**; automated LuaJIT tests are not gameplay confirmation.

## Expert single-target elemental bolts — DECIDED / IMPLEMENTED / gameplay UNTESTED

Firebolt → **Incinerate / Испепеление**, Icy Shard → **Icy Lance / Ледяное копьё**, and Lightning Bolt → **Lightning Strike / Удар молнии** are Expert Destruction upgrades, not new delivery mechanics. They use the same public catalog, Expert mastery and cost calculation, Quick/Prepared Normal/Prepared Empowered release controller, owned single-target non-piercing projectile, one Ward/Mirror/Spell Absorption decision, elemental resistance/weakness, physical armor mitigation where applicable, shared Burning, XP/noise, aggression/kill attribution as their Apprentice parents. Prepared Normal retains the existing explicit OSSC visual profile and Empowered uses the native two-hand READY path. No extra spell, AoE, piercing, debuff or external asset is introduced.

All new values are **TEST / NOT FINAL** in `balance_config.destructionExpertBolts`. Expert preparation is **0.90s**, twice the Apprentice **0.45s**, in Quick and both Prepared routes. The expert projectile and impact presentation scale is **1.5×** the corresponding Apprentice visual (current **1.0 → 1.5**). The shared gameplay collision sampling remains `destructionStreams.ownedDelivery.collisionRadius = 12` world units; neither projectile speed nor hitbox changes from the Apprentice counterpart. Fire/Ice use **3200**, Shock **6400** world units/s. Every bolt stops on the first actor or solid obstacle and has no combat range cap.

| Expert spell | Normal payload | Empowered payload (existing ×2) | Base Magicka |
| --- | --- | --- | ---: |
| Incinerate | 65 Fire Health + shared Burning 5/s for 3s | 130 Fire Health + Burning 10/s for 3s | 90 |
| Icy Lance | 35 Frost Health + 35 armor-mitigated physical Health + 35 Fatigue | 70 + 70 + 70 respectively | 100 |
| Lightning Strike | 65 Shock Health + 32.5 Magicka | 130 Shock Health + 65 Magicka | 90 |

Frost Health/Fatigue and Shock Health/Magicka each share one elemental multiplier; Icy Lance's physical component separately passes the canonical physical mitigation only after the whole spell passes magic defenses. Absorption or a full Ward block prevents every component and Burning. Mirror returns only that struck actor's payload. Empowered uses the existing Destruction perk and ×1.5 final-cost multiplier; Expert rank adds no new hard cast gate. The canonical starter catalog grants all three on a fresh test start, bringing its unique spell count to **87**. RU/EN and Magic Window Extender show rank, cast modes, current cost and exact normal/empowered magnitudes; the common cast profile applies the longer preparation. LuaJIT model/casting/UI tests pass, but OpenMW gameplay and visual size remain **UNTESTED**.

## Adept elemental Cloaks — DECIDED / IMPLEMENTED / gameplay UNTESTED

Fire Cloak, Frost Cloak and Lightning Cloak are ordinary 60-second timed Self buffs, not concentration spells. Quick and Prepared Normal cast the normal profile; perk-gated Prepared Empowered uses the existing native two-hand READY route. The common release controller pays once through the usual Destruction/Adept cost calculation and ×1.5 empowered final-cost multiplier, then grants one successful-cast XP/noise event. There is no upkeep, tick XP or tick noise. Casting another Cloak, or recasting the same one, removes the old family source and replaces it even if the new cast is weaker. Duration, radius and defensive Resistance never scale with empowerment.

The native defensive Resist effect belongs to Restoration. OpenMW chooses a multi-effect spell's displayed/effective school from its effect skill calculations, so the original zero-magnitude Destruction selector did not reliably make these Cloaks Destruction spells. Their inert selector now has magnitude 1 and a technical base effect cost greater than the native Resist candidate; the public spell remains non-autocalculated at its configured 60-Magicka base cost. This changes school selection without changing the actual defensive +10 resistance or damage route. Verify all three school labels and Destruction progression in OpenMW; this correction is IMPLEMENTED but gameplay UNTESTED.

Magic Window Extender 1.3.3 has a separate school-filter rule: it includes a spell if **any** listed effect belongs to the selected school. Thus the native Resist effect still placed the Cloaks under Restoration even when Destruction won OpenMW's effective-school calculation. Requiem now registers presentation-only spell overrides through MWE's public Spells.registerSpell API for precisely these three IDs. Each override exposes only the actual Destruction selector in MWE's filter/effect list; the underlying two-effect spell record, active resistance and casting remain intact. The Requiem tooltip keeps its explicit Destruction school line and removes MWE's duplicate native school line for these Cloaks. The school-filter correction is IMPLEMENTED / live MWE UI UNTESTED.

All values are **TEST / NOT FINAL** in `balance_config.destructionCloaks`: base cost 60 Magicka, duration 60s, radius 12ft, fixed 0.25s scan/tick. Each nearby actor is checked against the player-specific canonical `RequiemThreat.getObserverState` and only SEARCHING/COMBAT or engine Combat targets are eligible; nearby neutral/warning actors and the caster are excluded. One player-owned `elemental_cloak_player.lua` state stores element, empowerment, remaining time and tick identity; current-version save/load restores it. Native `activeSpells` holds only a Destruction selector plus an ordinary +10 percentage-point Resist effect, saving the actual defensive source and allowing Dispel to end it. A missing source, death, expiry or replacement removes the aura VFX; active source disappearance also stops offense. There is no native Fire/Frost/Lightning Shield gameplay effect.

| Cloak | Normal offensive payload per second | Empowered payload per second | Ordinary defensive source |
| --- | --- | --- | --- |
| Fire / Огненный | 8 Fire Health; successful ticks refresh canonical Burning | 16 Fire Health; current Fire empowerment also doubles Burning magnitude | +10 Frost Resistance |
| Frost / Ледяной | 8 Frost Health + 8 Fatigue | 16 Frost Health + 16 Fatigue | +10 Fire Resistance |
| Lightning / Грозовой | 8 Shock Health + 4 Magicka | 16 Shock Health + 8 Magicka | +10 Shock Resistance |

2026-11-08 presentation: Magic's selected active Cloak now shows live outgoing
Health/secondary-resource DPS, conditional Fire Burning DPS/duration and its
exact native-source resistance contribution. The read-only owner API validates
spell/source identity; the tick and UI use the same caster payload calculation,
including current perks, Fire equipment bonuses, empowerment and saved scroll
virtual skill25. The table above remains the base profile before those bonuses.
UI damage is before victim defenses; resistance does not gain offensive scaling.
No damage/payment/lifetime or save-schema change. Six focused models and five
Lua syntax checks TESTED; native appearance UNTESTED. The existing common
equipment-aura fixture mismatch remains separately tracked.
[Verification](../KNOWN_ISSUES.md#live-cloak-numbers-in-active-effects--2026-11-08).

2026-11-08 incoming status presentation: the existing victim-local snapshot
exports stored Burning Health DPS and Jolt Health/Magicka DPS to Active Effects.
These values already include the accepted target-defense multiplier, including
independently composed MR/elemental protection. Display the stored rate; do not
apply resistance again in UI. Protection changes after application do not
retroactively recalculate this existing DoT; subsequent accepted refreshes use
the current defenses. This adds snapshot fields only, with no tick/damage,
transport, timer or save-schema change. The outgoing Cloak display above still
describes damage before the target's defenses.
[Verification](../KNOWN_ISSUES.md#numeric-active-effect-consequences--2026-11-08).

Every eligible target receives its own unique `RequiemElementalStreamHit` token each tick. The existing player Ward/Mirror owner, victim-local Spell Absorption, one elemental resistance/weakness multiplier and tagged no-stagger `Combat.onHit` route handle each token. Ward or absorption cancels all associated resource damage and Fire Burning. Mirror returns only that tick's damage payload, never a copied Cloak state. Accepted Fire ticks refresh the one existing nonstacking Burning state, preserving caster kill attribution; Frost and Shock share one multiplier across Health and their secondary resource. Radius scanning runs only at the fixed cadence, with `dps × 0.25s` damage, not once per frame. Movement and other spells remain available while the timed aura is active.

For presentation, the player script reads the installed vanilla `fireshield`, `frostshield` and `lightningshield` magic-effect records and loops their `VFX_FireShield`, `VFX_FrostShield` and `VFX_LightningShield` hit statics on the actor through `animation.addVfx`. The vanilla Morrowind.esm records were inspected read-only: effect indices 4/6/5 respectively reference those statics. Recast/replace/expiry/death/load clean and recreate the visual as needed. No external assets or mod files were changed. The native Resist source is removed at owned timer expiry; if generic Dispel removes it earlier, the next aura update stops offense and visuals. Live Dispel behavior remains UNTESTED. NPC-owned Cloak casting and live VFX/hostility/kill-credit behavior are not implemented or gameplay tested in this player-spell slice. LuaJIT models cover config/catalog, hostile/radius filtering, 30/60/144 FPS tick counts, replacement, VFX selection, source loss, expiry and save/load, plus existing elemental/Ward/Mirror/casting/MWE regressions.

Cloak audio uses the existing per-spell casting sound maps. Preparation plays Fire `requiem_fire_cast`, Frost `frost_cast` or Lightning `shock cast`; release plays Fire `requiem_fire_hit`, Frost `frost_hit` or Lightning `shock hit`. The controller stops preparation audio at READY and never loops it during the active aura. Frost and Shock are vanilla SOUND IDs. Morrowind.esm has no SOUND records for its installed `fireC.wav` and `fireH.wav`, so Requiem registers two SOUND aliases referencing those existing vanilla files through OpenMW content; no sound asset or external mod is edited. Their in-game suitability remains UNTESTED.

## Adept group spells — DECIDED / IMPLEMENTED / gameplay UNTESTED

Fireball, Icesphere and Chain Lightning are one rank of three different group-damage archetypes. Their public records are inert Self markers; the existing release controller supplies Quick, Prepared Normal, perk-gated Prepared Empowered, one Magicka transaction, one release noise event and one successful-cast XP event at the first actor hit. An empty hit returns `MISS` to retire the pending cast without XP. Prepared cast still waits for button-up. There is no SFP/native gameplay payload or second cast. All victim hits enter the existing `RequiemElementalStreamHit` receiver: player Ward/Mirror first, then one victim-local absorption and elemental resistance/weakness result for Health plus secondary resource. The existing tagged Magic `Combat.onHit` route owns aggression and kill attribution, and the shared target Health/Magicka/Fatigue panel reads successful hits. Spell Absorption or Ward veto prevents Fireball Burning; Chain continues after an individual protected target. Mirror returns only that target's individual payload, never another full explosion or chain.

All figures here are **TEST / NOT FINAL** in `balance_config.destructionAdept`; base costs enter the existing mastery/Intelligence/armor/equipment/Battle Mage resolver. Empowered uses the existing Destruction perk, ×2 offensive magnitudes and ×1.5 final cast cost, rounded up; it does not expand radius, travel, jump count or Burning duration.

| Spell | Normal payload | Transport | Base cost |
| --- | --- | --- | ---: |
| Fireball / Огненный шар | 40 Fire Health, then shared Burning 5 Fire/s for 3s | 4000 units/s bolt; 15ft impact explosion | 60 |
| Icesphere / Ледяная сфера | 40 Frost Health/s + 40 Fatigue/s | 600 units/s moving 8ft radius, 50ft travel, 0.10s ticks | 70 |
| Chain Lightning / Цепная молния | 40 Shock Health + 20 Magicka per actor | 9600 units/s initial bolt; up to 4 actors, 18ft jumps, 0.07s delay | 75 |

Fireball explodes on the first actor or solid world/door/height-map collision. One nearby actor scan tests radius and several visible body points against solid geometry; the caster is excluded, other actors are not automatically excluded. The explosion origin is nudged toward the caster side of the impact surface so the wall itself does not hide a same-side target. Each actor receives at most one hit ID from that explosion. Each successful Fire hit uses the existing refreshable/saved Burning state and the same empowered Fire magnitude policy; no separate Fireball DoT exists.

Icesphere ignores actors for physical flight, stops at solid geometry or its 50ft travel limit, and checks a nearby actor list at a fixed 0.10s cadence. Its per-sphere tick number plus actor ID makes each actor receive one combined Health/Fatigue hit per tick, while allowing later ticks or re-entry. Tick centers are interpolated along the traveled segment, so 30/60/144 FPS yield the same modeled damage cadence. Each tick independently asks for absorption and Ward, then uses one Frost multiplier for both components. No slow, stagger or separate Frost state was added. Its large Frost model reuses a Requiem-owned copy of a vanilla asset at TEST scale 3. Preparation/release use the existing native `frost_cast`/`frost_bolt` cues in the common casting audio maps; there is no new sound loop.

Chain Lightning's initial actor hit starts at that actor; a solid-geometry hit instead creates a ground/surface chain origin and may acquire the first actor. Every jump scans only nearby living actors, excludes caster and visited IDs, checks solid-geometry visibility, then selects the nearest actual world-distance candidate with actor-ID tie-break. It marks the target visited before dispatch, up to four total, with no damage falloff. Ward/absorption on one target does not stop later jumps. By the user's newer direction, there is no visual arc or sampled Shock VFX between targets. The initial projectile and ordinary hit visuals remain. Its transient projectile presentation clears on load; the current saved Burning state remains unchanged.

Fireball's flying-bolt visual uses TEST scale 3.0 instead of the initial 1.25, without increasing its 15ft gameplay explosion radius or changing impact scale 2.5. The in-game size still needs confirmation.

Focused LuaJIT models cover actor/wall Fireball explosions, obstruction and caster exclusion, sphere piercing and fixed 30/60/144 FPS tick counts, four-target/ground/occluded Chain ordering and deterministic ties, existing recipient resistance/absorption/Burning, combined WardPower and individual Mirror return, VFX selection, RU/EN tooltip layout and the 81-spell starter library. These are code/model checks, **not gameplay TESTED**. In OpenMW still check Fireball/sphere visual size, first- and third-person aim, Frost sound, actual cost, moving target contacts, live Ward/Mirror/absorption, aggression/kill credit, frame timing. No runes, Cloaks, external assets or third-party modifications were made.

## Apprentice elemental projectiles — DECIDED / IMPLEMENTED / gameplay UNTESTED

Four player spells use the existing release controller and one Requiem-owned elemental hit owner. Quick is normal; Prepared Normal uses the aimed OSSC visual profile and releases only on button-up; perk-gated Prepared Empowered uses the current native two-handed READY timeline. One controller transaction pays the spell cost; `targeted_spells_player.lua` launches the owned ray without an SFP/native gameplay spell. The shared `elemental_stream_player.lua` volume/collision/visual transport stops these bolts at the first actor or solid geometry, while Novice stream segments continue to pierce actors. On a successful actor collision, `elemental_stream_actor.lua` reuses the existing Ward/Mirror → Spell Absorption → elemental resistance/weakness → tagged `Combat.onHit` path. One victim-local outcome controls every component; no separate absorption rolls occur for physical, resource or DoT damage. Ownership, aggression and kill credit follow the current tagged owned-hit adapter; gameplay results still need OpenMW testing.

All figures below are **TEST / NOT FINAL**, configured in `balance_config.destructionProjectiles`. The current speed/cost table uses world units per second and base Magicka before mastery, Intelligence, armor and other canonical modifiers:

| Spell | Normal payload | Speed | Base cost |
| --- | --- | ---: | ---: |
| Firebolt / Огненная стрела | 25 Fire Health, then shared Burning 5 Fire/s for 3s | 3200 | 22 |
| Icy Shard / Ледяной осколок | 15 Frost Health + 15 physical Health + 15 Fatigue | 3200 | 28 |
| Lightning Bolt / Молния | 25 Shock Health + 12.5 Magicka | 6400 | 22 |
| Lightning Jolt / Электрический разряд | 30s state: 1 Shock Health/s + 2 Magicka/s | 6400 | 24 |

Preparation is 0.45s and there is no spell gameplay range cap. A bolt stops at the first actor or solid geometry; OpenMW-parity offscreen cleanup retires it only 72000 world units away from the player. Shock has no vanilla bolt static, so its flying visual uses Requiem's centred copy of `VFX_DestructBolt` with Shock particles; Icy Shard uses a Requiem-owned copy of its vanilla Frost mesh with the crystal core centred on the VFX origin. Elemental impacts use their own hit records. Firebolt and Firesparks refresh one target-local Burning state. A stronger burn replaces a weaker one; a weaker hit refreshes its duration without reducing its magnitude or changing its kill-credit owner. Firebolt has no bonus against already burning targets. Icy Shard's physical component is calculated only after successful magic defense and uses the canonical Requiem Armor Rating, capped physical DR, and special physical reduction layers, with no weapon penetration; Frost resistance does not alter that component. Frost Health/Fatigue and Shock Health/Magicka share the corresponding element multiplier.

Icy Shard uses native Morrowind `frost_cast` during preparation and one `frost_bolt` on release; Lightning Bolt and Lightning Jolt both use `shock cast` and `shock bolt`. These three profile-specific cues override the school-wide `destruction cast`/`destruction hit` in the existing casting controller for Quick, Prepared Normal and Empowered releases. No sound repeats in flight and impact audio handling is unchanged. Other spells retain their school cues. The native SOUND IDs were checked against local Morrowind.esm; in-game suitability is UNTESTED.

The hand muzzle/25ft convergence experiment was superseded by central launch. Screenshots 019–023 then showed that actor torso origin plus actor-forward direction travelled well below the crosshair in first person. The four bolts begin 35 world units ahead on the first-person view-centre ray and follow that direction for their entire unbounded flight; a short eye-to-origin ray prevents emission through a nearby wall. The 01:38–01:39 log then isolated a Prepared Normal error: at 3456×2168, Quick Icy Shard launch was near screen centre (1733,1083), but Prepared Normal was displaced (e.g. 1770,1129). OpenMW 0.51's `viewportToWorldVector` uses the inverse view matrix for the forward point yet subtracts `camera.getPosition()`; prepared animation can make these origins differ. `elemental_projectile_aim.resolveBolt` now gets both eye and world forward from `camera.getViewTransform():inverse()`, matching the rendered reticle for Quick, Prepared Normal and Empowered. Third person remains actor-centred via `resolveCentered`, using the same torso-height ratio and actor pitch/yaw as other Requiem release projectiles. Novice streams retain their separate hand/camera calculation. Screenshots 024–027 showed visible drift, but the 01:05 follow-up log revealed repeated Icy Shard casts; identifying that star as Shock had been incorrect. Firebolt and both Shock bolts use the hash-checked Requiem copy of `VFX_DestructBolt` with centred emitters and zero particle velocities; the original particle texture override and scale 1.0 remain. Icy Shard uses a separate hash-checked copy of `magic_target_frost.nif`, with the `GeoSphere01` core moved to the VFX spawn origin. This Frost presentation correction alone did not solve the Prepared Normal aim defect. Since the OpenMW world VFX API exposes spawn/remove but no position setter, Requiem still re-spawns the effect each frame. Bounded `AIM` and `FLIGHT` diagnostics project the physical path in raw viewport pixels. Speeds remain the user-accepted 3200 Fire/Frost and 6400 Shock; no damage or collision rule changed. The new visible result is gameplay UNTESTED. Sources: [OpenMW 0.51 world VFX API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_world.html), [OpenMW camera projection API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_camera.html), [OpenMW camera binding implementation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwlua/camerabindings.cpp), local vanilla Destruction and Frost NIFs.

Lightning Jolt snapshots the Shock multiplier at successful impact. One state per caster/target refreshes on recast, with current-version save/load, 0.25s frame-independent ticks, expiry and death cleanup. Ticks are secondary damage from the original accepted spell; they do not reroll Ward, Mirror or Spell Absorption. Dispel has no current hook for these owned states, so explicit Dispel cancellation remains a limitation rather than a new subsystem. Empowered Destruction doubles every damage magnitude, including Firebolt Burning and Jolt tick damage, without extending Jolt duration. Its direct-release cost uses the existing ×1.5 multiplier after the normal cost rules, rounded up by the common transaction API. Matching Apprentice mastery uses the existing ×0.45 cost modifier; no rank-specific cast gate was added. The ordinary startup library grants all four catalog entries automatically. No runes or third-party files were changed.

Automated LuaJIT models cover non-piercing first-actor collision, shared elemental/resource multiplier, Icy Shard armor and absorption, common Burning refresh, Jolt save/load and refresh, tick immunity to repeated absorption, WardPower and Mirror return, plus Novice stream regressions. Real first/third-person VFX, cost, gameplay aggression/kill credit, actor motion, and Ward/Mirror remain **UNTESTED**. NPC casting of these Requiem-owned player release spells has not been implemented; their inert marker records must not be used as an NPC damage route.

## Shock presentation and target diagnostics — IMPLEMENTED / gameplay UNTESTED

The 22:09 OpenMW log proved the new Shock damage route (2 Health and 2 Magicka per normal hit) but reported `BOLT_VFX_UNAVAILABLE`: vanilla `Shock Damage` has no Bolt Static. The first visual fix used its `VFX_LightningHit` static (`e/Lightningbolts.NIF`) as a moving projectile. Screenshots 015–017 show that *hit* model far above the casting path, even though the 22:32 log confirms it loads correctly. The current profile instead uses `VFX_DestructBolt` (`w/magic_target_dst.NIF`), the same flying mesh as working Fire, with Shock's particle texture. Its separate `VFX_LightningHit` impact keeps native textures. Since the 16000-unit/s hit ray may finish in a frame, the shared player transport keeps only its visual moving from hand to resolved endpoint for 0.12s (TEST), at the shared 0.25 scale. This visual tail cannot hit or roll defenses again; release/load cleanup retires it. The corrected on-screen alignment is still UNTESTED. Future stream profiles whose effect lacks a bolt static must specify a genuine projectile visual record, not a hit record or fabricated `VFX_<Element>Bolt` name.

The temporary test HUD now returns at the user's request. Successful player-owned stream hits, including Fire Burning, expose one fixed panel with the target's live Health, Magicka and Fatigue bars/values; absorbed or Ward-blocked hits do not. The panel lasts 2s after the last hit and never creates a native spell or changes damage. See `docs/DESIGN/UI.md`. Its actual on-screen layout is UNTESTED.

## Shared target-stream template — FINAL design / IMPLEMENTED / gameplay UNTESTED

All three current target streams now use the same Requiem-owned route, replacing the temporary SFP Fire/Shock route and Icewind-only probe. `stream_channel.lua` remains the authoritative paid maintained-cast owner: preparation, Quick/Empowered choice, upkeep, movement and release/interrupt cleanup stay there. `elemental_stream_player.lua` advances each paid segment with OpenMW rays, supports actor piercing once per segment and stops at geometry. Each PLAYER/NPC/CREATURE victim receives one hit ID. The existing global Ward owner handles a player hit before the victim's `elemental_stream_actor.lua` resolves pooled Spell Absorption and effective elemental resistance/weakness. One result controls Health and the secondary resource; `elemental_hit_delivery.lua` applies the resolved values with the existing tagged Magic `Combat.onHit` path. The visual owner chooses engine models from the spell profile or effect record; Shock needs the explicit fallback described above. A successful owned absorption shows `VFX_Absorb` on the target. The obsolete SFP stream backend is no longer registered or used. The old internal native Target segment records are no longer registered; their ID strings are only Requiem event tokens. Ward Power receives the combined base magnitude directly through its existing rules module.

Profiles in `balance_config.lua` carry per-element speed, resistance, weakness, secondary resource and visual/cost values. Fire deals Health damage and starts or refreshes one victim-local Burning state: 5 Fire Health damage/s for 3s after the last successful hit, scaled by the Fire multiplier of that hit, applied at 0.25s intervals without another absorption roll. Successful later Fire hits replace its caster/multiplier and refresh duration without stacking; absorption or Ward veto does not create a new burn. A continuous Fire Damage VFX is attached once when the effect record supports it, and removed on expiry/death/load; saved Burning state restores its VFX on the next update. The state is saved/loaded for the current implementation. Frost Health/Fatigue and Shock Health/Magicka each use their own elemental resistance and weakness with one defense outcome. Normal direct damage remains 20 Health/s and Frost Fatigue or Shock Magicka is 20/s; empowered values are doubled. The shared cost channel remains 10/20 Magicka/s before the canonical modifiers. Fire/Frost speed is 1600 and Shock 16000 units/s; range 25ft. All these numbers remain TEST / NOT FINAL. No native/SFP second spell or third-party edit is involved.

The existing Ward owner receives an explicit combined base magnitude for these owned hits: Fire direct Health segment + Burning magnitude (normal 2+5=7 WP), Frost Health + Fatigue (2+2=4 WP), Shock Health + Magicka (2+2=4 WP); empowered direct/resource components double while Fire Burning remains 5/s. This uses the same `ward_power.sourcePower` and normal block/break/refund order. It does not add a second spell or a second protection roll. These WardPower totals are implementation values pending gameplay balance review.

Future **targeted channel streams** extend this same profile + shared transport/receiver/visual pattern; do not create a parallel SFP/native damage path. A non-elemental stream may extend the shared outcome resolver through a documented profile, preserving one protection decision and victim-local application. Existing actor-race gates, aggression/kill attribution, ordinary target Health bar limitation and Ward/Mirror limitations still need OpenMW gameplay confirmation. Model checks are not `TESTED` gameplay.

## Successful absorption feedback — IMPLEMENTED / visual UNTESTED

The normal OpenMW spell pipeline already attaches `VFX_Absorb` to the actor that absorbs an incoming spell. Requiem-owned Icewind does not add an active spell for its resolved hit, so its victim-local PLAYER/NPC/CREATURE handler plays that same static through `animation.addVfx` only after the resolver returns `absorb`. Ward veto, a failed absorption roll and a damaging hit leave this VFX untouched. A configurable per-actor 0.30s visual throttle protects the 10 Hz stream from particle stacking; it changes neither the absorption chance nor the damage decision. No secondary spell, extra absorption roll or external-mod patch is used. The OpenMW visual result still needs manual confirmation.

## 2026-10-03 — Owned Icewind damage without repeated HitRecovery — IMPLEMENTED / gameplay UNTESTED

The animation-only `STREAM_NO_STAGGER` experiment below was insufficient: OpenMW 0.51's [NPC onHit](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwclass/npc.cpp) and [Creature onHit](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwclass/creature.cpp) set internal HitRecovery whenever damage is nonzero **and** an attacker is supplied. At 10 Hz, omitting the visual `hit*` animation still left the actor in repeated reaction state and it slid instead of playing locomotion. The current Requiem-only adapter uses the public [Combat.onHit](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_combat.html) twice for a nonlethal hit: successful zero-damage Magic contact with attacker for native AI hostility/`OnPCHitMe`, followed by successful Magic Health/Fatigue damage with no attacker. The native implementation's HitRecovery condition is false for both. For a lethal segment, use a single attributed damaging call so `actorKilled` receives the attacker. Victim-local queued-Health accounting predicts the lethal segment while OpenMW's HitAction is pending. All calls retain the explicit Requiem-resolved tag that bypasses physical armor/difficulty, with no `hitPos`/blood and no secondary spell or absorption roll. Real movement, AI and kill attribution remain UNTESTED; this is still a temporary Icewind prototype, not a production stream migration.

The earlier `absorb80` Dremora had effective `spellabsorption=0`, so no absorption of Icewind occurred in that old test. The fixture now grants `requiem_spell_absorption`, and the existing derived-effects owner applies the same pooled/capped native `spellabsorption` magnitude to CREATURE that it already applies to PLAYER/NPC. Both OpenMW's canonical incoming-spell system and the owned Icewind resolver read that effective magnitude. Cap remains 80% in developer config; an individual Icewind hit can still pass. The 21:16–21:17 live run confirmed `absorbSource=80.0 | absorb=80.0` and four ABSORB results in the first five logged Icewind collisions, while one segment passed and removed 2.00 Health. This is a PARTIALLY TESTED result for the owned Icewind resolver on a creature; it does not establish a long-run 80% rate or validate native/SFP absorption for other spells.

## 2026-10-03 — Historical animation-only Icewind hit response (superseded above)

Each 0.1s Icewind segment in the temporary Requiem-owned transport calls the victim's tagged `Combat.onHit` to preserve damage, hostility and kill attribution. That path also sets native HitRecovery, unlike SFP-delivered Lightning Sparks, making the stream an unintended stagger-lock. The existing Requiem Combat Impact handler now recognizes only the explicit `requiemResolvedElemental` Magic tag and queues `STREAM_NO_STAGGER`. Its already registered AnimationController callback sets `options.skip=true` for the resulting `hit*` or `swimhit*` animation; unrelated animations do not consume the pending response. Other magic, physical stagger/knockdown and deaths retain their current rules. OpenMW can clear the internal HitRecovery state on the next update once no recovery animation is playing; actual no-lock behavior needs an in-game check. No separate stream animation controller or external-mod change.

## 2026-10-03 — Stream impact sound and damage readout — IMPLEMENTED / gameplay UNTESTED

SFP streams, including Lightning Sparks, launch with empty `castSound`, `boltSound` and `userData.impactSound`. The owned Icewind prototype additionally called `core.sound.playSound3d('frost hit')` on damaging impacts; the earlier live log confirmed this sound. That call is removed. The Frost impact visual remains on its independently named 0.35s throttle. A follow-up game run still had hit audio. Installed OpenMW 0.51's bundled `omw/combat/local.lua` plays `Health Damage` for each successful tagged `Combat.onHit`, independently of projectile sound config. Requiem now stops that specific sound on the victim after the native hit handler using `core.sound.stopSound3d`; the same native hit path retains damage, hostility and kill handling. Engine grunt/pain audio may still play, and sound suppression requires in-game confirmation.

For the current test build, `damageNumbers.enabled=true` shows floating red *actual Health loss* over nearby NPC/CREATURE actors. An actor-local sampler observes Health after OpenMW processes damage, groups deltas over 0.18s, and sends them via a global player relay to HUD text projected from the actor's head. This works for SFP/native damage as well as the owned Icewind route because it observes stats rather than projectile callbacks. It does not infer attacker, alter damage, count Fatigue/Magicka loss, or replace the native enemy Health bar. Numbers are TEST diagnostics, clear on load, and need in-game visual verification. Values live in `balance_config.lua`.

## 2026-10-03 — Creature elemental cap and reflection policy — IMPLEMENTED / gameplay UNTESTED

The existing `attribute_effects.lua` local resistance-cap logic now also runs on CREATURE, using a creature-only branch that clamps ordinary Magic/Fire/Frost/Shock resistance to the same developer config maximum (currently 90%) and leaves humanoid derived stats/perks untouched. The same local script neutralizes native Reflect on PLAYER/NPC/CREATURE at its next update. This corrects the previous Dremora bypass; the `resist90` fixture remains a 90% source and its expected normal Icewind damage is 0.2+0.2. The old 100% CREATURE result was not evidence that the cap formula itself failed: the cap script was simply not registered for that actor type.

The native `reflect100` Dremora has been removed from the automatic lineup. Six targets remain: `normal`, `resist50`, `resist90`, `weak50`, `absorb80`, `fragile`. The owned Icewind victim adapter never reads native Reflect as a chance; player Mirror still resolves through the existing Requiem Ward owner before damage. NPC-owned Mirror reflection is not implemented yet and must not be approximated with a native ability. Earlier seven-target Reflect logs below are historical observations from the previous build, not instructions to restore that fixture. No potions, scrolls or third-party mods were changed.

## 2026-10-03 — Frost resistance fixture maximum — DECIDED / IMPLEMENTED / live UNTESTED

The third temporary Icewind Dremora previously had a direct native 100% Frost Resist Ability, so its observed 0/0 Health/Fatigue damage in the 16:33 run was expected from `multiplier=0`. The original correction changed the fixture to `resist90`; the later 2026-10-03 correction above extended the actual cap runtime to CREATURE. Slot 5 `absorb80` still failed effective readiness in the latest run. The old `reflect100` fixture was removed by the later reflection decision above.

## 2026-10-03 — Absorption test maximum — DECIDED / IMPLEMENTED / live UNTESTED

Canonical Requiem Spell Absorption sources pool additively and cap at 80% in the PLAYER/NPC attribute-effects runtime. The earlier `absorb100` Icewind Dremora was a direct native 100% Ability outside that pool and contradicted the maximum intended for this test; its effective value was actually 0 in the 14:46–14:48 log. The temporary slot is now `absorb80` with an 80% direct native Ability. Because Dremora is a CREATURE, this still does not validate the pooled cap itself. Only count absorption outcomes after a fresh `READY | confirmed=true | absorb=80` from OpenMW; otherwise the fixture remains invalid. No separate absorption or incoming-magic interceptor was added.

## 2026-10-03 — Historical Target Health bar policy and defense-test status — superseded / PARTIALLY TESTED

The Requiem-owned Icewind ray resolves damage through victim-local `Combat.onHit`, bypassing OpenMW's native spellcasting call that selects the enemy Health bar. The installed OpenMW 0.51 Lua API does not expose that selection. At this earlier point the user rejected a substitute Requiem bar and the Health-only experiment was removed; the newer request above explicitly restores an expanded test panel. The 14:46–14:48 run verifies single-hit Health values of 2 normal, 1 at Frost Resist 50, 3 at Frost Weakness 50 and 0 at Frost Resist 100; fragile 8-Health target died on the fourth normal hit. All seven then-current test Dremora spawned, but Absorb 100 had effective magnitude 0, and reflected hits reported 0 sampled player Health loss despite 2 expected. One two-hit diagnostic batch reported 2 observed vs 4 expected, and secondary Fatigue samples drifted with regeneration/depletion. These are historical observations, not validation of the newer shared three-stream route.

## 2026-10-03 — Automatic Icewind defense fixture — IMPLEMENTED / gameplay UNTESTED

The current developer test build enables `icewindPrototype.enabled=true` and `icewindPrototype.testHarness.autoSpawn=true` in `balance_config.lua`. The existing Alteration test starter spawns seven fixture-owned Dremora after character generation; no console command or separate spawn system is required. All seven stand about 350 units ahead of the player's spawn position at 120-unit side intervals. Left to right: `normal`, `resist50`, `resist90`, `weak50`, `absorb80`, `reflect100`, `fragile`. Each target has offensive spells removed, Fight/Flee set to 0 in its actor-local script, and Health/Fatigue/Magicka set to 200; `fragile` instead has 8 Health. After attachment, the starter waits 0.25 unpaused seconds before sending configuration to the actor-local script. Requiem-owned native abilities provide the requested defenses. Spawn and `READY` logs identify slot, scenario, position and **effective** native defense magnitudes; a requested ability is only ready when `confirmed=true`. The ability names have RU/EN localization. Targets are not granted to the player or added to existing world actors. OpenMW requires `icewind_test_actor.lua` to be registered as `CUSTOM` before `actor:addScript`; the first live attempt failed at that step and produced only one Dremora. Registration was corrected; the complete lineup remains live UNTESTED.

The developer-only owned ray emits visual positions to a Requiem global adapter. That adapter resolves the vanilla Frost bolt/hit models from native magic-effect records and uses `world.vfx` to move a looping bolt VFX and spawn throttled hit VFX. It does not create an SFP projectile or native spell effect; damage and defenses remain owned by the ray/actor resolver, with no extra absorption roll. Visual updates are throttled to 0.05s. A successful damaging hit plays `frost hit` on the victim at most once per 0.35s at volume 0.25 (TEST / NOT FINAL). This is a presentation pass, not proof of production-ready visuals. [OpenMW 0.51 NPC onHit](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwclass/npc.cpp) independently rolls voiced pain dialogue when Health is lost; its public Combat attack payload has no selective mute flag, so the new sound cannot guarantee that the disliked native groan disappears. Preserve attributed `Combat.onHit` until an alternative proves hostility and kill-credit parity. Reflected damage still returns through an actor event without a traveling bolt VFX.

One normal paid Icewind segment is 2 Health plus 2 Fatigue before defense; empowered is 4+4. If effective native values match the requested scenarios, expected results are 2+2 normal, 1+1 at Resist 50, 0+0 at Resist 100, 3+3 at Weakness 50, and no target loss at Absorb/Reflect 100. Reflect returns one immediate actor event to the caster, without a flying return bolt. The rightmost fragile target provides a death/attribution check. Cast briefly at one target at a time and inspect `COLLISION`, `APPLIED`, `ABSORB` and `REFLECT` in `openmw.log`; reload a saved pre-combat state if the actors move after taking hits. The starter's current-version save data contains the fixture references and suppresses duplicate spawning when a complete lineup survives load.

This temporary automatic lineup replaces the unsuccessful console fixture. It does not yet provide an NPC-owned incoming Icewind projectile for Ward/Mirror tests or an aligned two-target piercing fixture; those remain open checks. The prototype has no moving Icewind bolt or travelling reflected return and is not a production migration. The same paid channel/preparation/cost/XP owner is retained. All fixture numbers are TEST / NOT FINAL in `balance_config.lua`. After the focused live test, disable the prototype and auto-spawn. Third-party dependencies are read-only.

## 2026-10-03 — Icewind live proof and prototype rollback

The second live run confirms the owned `Combat.onHit` path applies 2.00 Health per normal segment to both a scrib (CREATURE) and Farusea Salas (NPC), with approximately 2.00 Fatigue per hit while enough Fatigue remains. The scrib reached `dead=true` on the fourth hit. Prior live logs confirmed NPC hostility/COMBAT from the same path. This is partial gameplay validation of actor hit delivery and victim death; player kill attribution, armor/difficulty at nonzero settings, elemental resistance/weakness, Ward, absorption, reflection, piercing parity and reload remain unverified. The prototype is **not promoted**: `icewindPrototype.enabled=false` restores SFP/native Icewind, which currently has Health damage only.

Late Fatigue samples below 2.00 reflect resource depletion, not Health damage failure. OpenMW's NPC `onHit` requests a Fatigue decrease that can go below zero, but Requiem's natural Fatigue regeneration correction clamps the updated resource to zero. The developer diagnostic now retains the raw observed delta and marks `fatigueLimited=true` when pre-hit Fatigue cannot cover the requested loss; that case does not count as a mismatch. This does not change gameplay damage. SFP and all other external dependencies remain read-only.

## 2026-10-03 — Icewind log audit and asynchronous hit sampling

The first in-game probe confirmed owned-ray collisions and NPC hostility: Icewind starts and stops normally, `stealth_observer` receives player-hit notifications, and both sampled NPCs enter combat. The earlier `RESULT` log's 0/0 observed Health/Fatigue is **not** evidence of zero damage. Installed OpenMW 0.51 `Actor._onHit` queues a `HitAction`, while that log read stats immediately in the same Lua event. The native NPC/creature `onHit` source applies Health/Fatigue from the passed damage map, and NPC kill handling uses the attacker; runtime values still need a delayed sample and gameplay verification.

The Requiem-only diagnostic now aggregates queued hit amounts per target and reads stats after two actor updates, logging `APPLIED | hits=... | health=expected/observed | fatigue=expected/observed`. This is a test instrument, not a new damage path. It accommodates several segment hits in one frame and avoids a false mismatch from synchronous reads. The diagnostic mismatch tolerance is 0.25 stat points in developer config to allow tiny intervening regeneration; raw observed values remain logged. `icewindPrototype.enabled=true` remains temporary solely to obtain this follow-up log. Fire/Shock delivery and gameplay balance values are unchanged. Do not promote the prototype while moving/reflected projectile presentation and live defense parity are absent.

## 2026-10-03 — Controlled Icewind game test — IMPLEMENTED / gameplay UNTESTED

For the next manual test only, `destructionStreams.icewindPrototype.enabled=true` routes Icewind through the owned ray/Combat adapter. This is a test switch, not acceptance of the prototype as production delivery. Fire and Lightning Sparks keep their SFP/native payloads; channel input, preparation, cost, noise, XP, empowerment and sustain sound are unchanged. The moving Icewind bolt and a traveling reflected return are still missing, so the current test evaluates mechanical hit/damage/attribution first.

The ray now checks a five-point cross at the configured `collisionRadius=12` units, following the installed SFP stream's center-priority rule. If the center misses, the nearest side contact wins; equally near opposite sides cancel rather than arbitrarily hitting one doorway edge. Live targets already pierced by a segment and dead actors are ignored on subsequent raycasts. Two/4 base Health and Fatigue per paid 0.1-second segment are unchanged. `diagnosticSamplesPerTarget=4` logs intended versus observed Health/Fatigue loss, elemental multiplier and death state for initial hits; mismatches get a few additional samples. The logs measure whether the tagged `Combat.onHit` adapter really avoids armor/difficulty scaling, but they do not by themselves prove hostility or kill credit.

Model tests cover off-axis actor contact, center priority, symmetric gap, two-target piercing, wall stop, 30/60/144 FPS travel, resistance, Ward and existing SFP stream behavior. Gameplay remains UNTESTED. Manual sequence: restart OpenMW; cast Icewind at one living NPC/creature for several segments, including a resistant or armored target if available; inspect Health/Fatigue, aggro and a kill; exit the game; audit `openmw.log` for `[Requiem:IcewindPrototype] RESULT` and any errors. Restore `enabled=false` after the focused test unless further implementation closes the visual and reflection gaps. No external dependency is modified.

## 2026-10-03 — Icewind prototype application boundary — IMPLEMENTED / gameplay UNTESTED

The developer-only Icewind path remains opt-in (`destructionStreams.icewindPrototype.enabled=false`); production SFP/native Icewind is unchanged. Victim-local `icewind_prototype_actor.lua` now applies its one Requiem-resolved Frost Health/Fatigue result through `I.Combat.onHit` with the actual attacker and Magic source. A Requiem-only tag is recognized by the existing `scripts/Requiem/combat.lua` interface: its `applyArmor` and `adjustDamageForDifficulty` delegates return early for this hit, then OpenMW's normal on-hit tail receives the same numeric damage. Physical attacks and untagged Magic onHit calls still use the prior delegates. The hit omits `hitPos` so the default physical handler does not spawn blood. OpenMW 0.51's NPC on-hit source applies damage and contains hostility/hit-recovery/kill bookkeeping, but the complete behavior of this adapter in game is UNTESTED; model tests do not establish live attribution. This public-API adapter changes no OpenMW or other dependency file.

The prototype receiver is registered on PLAYER/NPC/CREATURE. Player-target hits pass through `RequiemIcewindPrototypeWardCheck` in the existing global Ward owner before reflect/absorb resolution. That handler uses `consumeWardPowerForSpell` and the appropriate normal/empowered internal spell record for canonical source power. A successful Ward block consumes WP once and applies neither Health nor Fatigue damage; Mirror sends one immediate unreflectable actor event to the attacker; break forwards the hit. The forwarded break flag removes any still-active Ward guard ability's Reflect magnitude from this hit if the local guard-removal event has not run yet. Other Reflect sources are left in the effective magnitude. The event is deduplicated by hit ID and reset on load. There is still no NPC-owned Icewind emitter for a live incoming Ward test; only model coverage exists.

This completes two former prototype blockers at the Requiem code level, not a production migration. The ray is still center-only, has no flying/impact VFX, and immediate reflected actor events do not travel as projectiles. The current SFP Ward actor-pierce issue remains separate. Game tests must prove exact Health/Fatigue loss against armored targets at nonzero difficulty, NPC aggression and kill credit, creature hits, Ward/Mirror/break behavior, reload cleanup, and no duplicate absorption/reflect rolls before promotion. `test_elemental_hit_delivery.lua`, `test_icewind_prototype.lua`, `test_wards.lua` and `test_destruction_streams.lua` pass as model/regression checks; no gameplay TESTED status is claimed.

## 2026-10-03 — Icewind Requiem-owned hit prototype — IMPLEMENTED / gameplay UNTESTED

After the `onEffectApplied` audit, the user authorized an isolated proof of concept for one Icewind hit, **not** a production replacement for all stream delivery. It is gated by developer config `destructionStreams.icewindPrototype.enabled=false`. Default gameplay continues to use the existing SFP/native elemental Icewind payload. The flag only affects Icewind; Fire and Shock are untouched.

When explicitly enabled, the existing channel/preparation/Magicka owner calls `icewind_prototype_player.lua` at each paid emission instead of sending `RequiemStreamStart`/`Emit` to SFP. Player-local `nearby.castRay` advances straight ray segments at the configured Frost speed and range, remembers actors already hit by each segment, and stops at geometry. NPC/Player-local `icewind_prototype_actor.lua` receives an actor event, deduplicates by segment ID, and reads current native effective `resistfrost`, `weaknesstofrost`, `reflect`, and `spellabsorption` magnitudes. `elemental_hit_resolver.lua` chooses reflect first, then absorption, then applies `max(0, 1 - (resistFrost - weaknessFrost)/100)` to **both** base Health and Fatigue damage. The prototype uses the same 2 or 4 base damage per 0.1s segment as current Icewind, with no new balance value. It never calls SFP, `activeSpells:add`, or `Combat.onHit`, so it has no second native absorption roll. On absorption/reflect it does not damage the original target. NPC Reflect sends one immediate unreflectable actor event to the original player caster, where absorption and resistance can still apply; it does not produce a return projectile. The current internal SFP spell cost is zero, so the prototype has no absorbed-Magicka restore.

This is a mechanical probe, **not gameplay-ready**. It has a center ray only, no moving bolt/impact VFX, no Ward Power integration or reflected return projectile, and direct dynamic-stat writes have no proven native kill credit, hostility, hit reactions, or combat feedback. These gaps must be solved before enabling the flag in normal gameplay. The prototype handles ordinary player→NPC hits and reflected NPC→Player hits; creature targets and other player incoming paths are not supported. Channel stop/load resets its in-flight ray state. Save/load and gameplay behavior still need live confirmation. No existing NPC spell, potion, scroll, SFP, OSSC or other dependency is modified.

`Combat.onHit` was not assumed safe as a damage application shortcut. The installed OpenMW 0.51 `resources/vfs-mw/scripts/omw/combat/local.lua` default `onHit` handler applies `I.Combat.applyArmor(data)` and `I.Combat.adjustDamageForDifficulty(data)` for every successful attack before `_onHit`, without a Magic-source exception. Feeding it already-resolved elemental Health damage would introduce unintended armor/difficulty scaling. Native AI/kill attribution may require another supported path; no claim of parity is made.

Model status: `tools/test_icewind_prototype.lua` PASS for one shared Frost multiplier, reflect-before-absorb short circuit, no target damage after absorb/reflect, one immediate reflected return to player, two NPCs once each before a wall, 30/60/144 FPS/range and disabled default. Existing `tools/test_destruction_streams.lua` PASS confirms production stream regression. Neither is an in-game test. Next: prove a supported victim-side application path with proper attribution and Ward ordering, then add visual/collision parity and only then enable Icewind for gameplay testing.

## SFP effect-applied lifecycle audit — 2026-10-01 — KNOWN ISSUE / hybrid route unsuitable

The user requested a report before any projectile/damage redesign: retain SFP projectile/piercing and native Frost/Shock Health effect, then add Requiem-owned Fatigue/Magicka damage **only if** `I.MagExp.onEffectApplied` or `MagExp_OnEffectApplied` confirms primary success. This exact trigger is unsuitable in the installed SFP/OpenMW 0.51 stack. No secondary damage or new delivery was enabled.

Actual payload from installed SFP:

| Surface | Payload | Missing for a confirmed hit |
|---|---|---|
| `I.MagExp.onEffectApplied(actor, effect)` | `actor` = SFP target; `effect` = `{id, spellId, index, magnitude, duration, caster, unreflectable, casterLinked}` | projectile ID, userData/cast token, active-spell instance ID, post-resistance magnitude, absorption/reflect result, final reflected target |
| `MagExp_OnEffectApplied` | `{actor=actor, effect=effect}` with the same `effect` table | Same omissions; delivery of the global event does not change the meaning of the payload. |

`effect.spellId` distinguishes `requiem_icewind_segment` / `_empowered_segment` and `requiem_lightning_sparks_segment` / `_empowered_segment`; `effect.id` distinguishes `frostdamage` / `shockdamage`. Current streams have one effect per internal Icewind/Lightning Sparks spell, fixed magnitude 2 or 4 per 0.1s segment. `effect.magnitude` is selected from the record (or SFP's quick-cast penalty display), **not** OpenMW's final damage. Neither surface identifies which of several in-flight segment projectiles caused the event.

Lifecycle: SFP's `applySpellToActor` calls its `checkTarget`/public target filters first, then `Actor.activeSpells(target):add(params)`, then emits `onEffectApplied` once per selected effect. The public interface callback is called synchronously; the global event is queued with `core.sendGlobalEvent`. OpenMW's Lua `activeSpells:add` calls `ActiveSpells::addSpell`, which places the spell in `mQueue`; OpenMW later applies protections. Therefore **a spell that OpenMW subsequently absorbs or reflects still produces the SFP effect-applied signal**. A Ward/Mirror target-filter veto returns before `activeSpells:add`, so it emits no signal when that veto actually occurs. This distinction is from source order; the existing game log has no effect-applied instrumentation, and no live absorption test is claimed. Even a later active-spell query cannot reliably match a callback to one 10Hz segment: the event lacks an instance token, and same spell/caster recasts can overlap.

For piercing, installed `magexp_projectile_local.lua` tracks actors per projectile and `pierceRepeatHits=false` is set by Requiem. The actual local loop run with mocked rays yielded A/B/C once each and no repeat for the same projectile; SFP's global pierce handler applies the spell once per such actor and emits one effect-added callback per selected effect. This validates per-actor notification at the SFP layer, not post-native success. `MagExp_OnProjectilePierce` does **not** emit `MagExp_ProjectileCollision` for each actor. Current Requiem Ward/Mirror listens to `MagExp_ProjectileCollision` and `MagExp_OnMagicHit`, but not `MagExp_OnProjectilePierce`; its selective target-filter veto token is consequently not armed by this path. Ward blocking of these piercing streams is a separate KNOWN ISSUE, requiring in-game confirmation and a Requiem-side fix, regardless of the secondary-damage decision.

Conclusion: **do not** drive secondary Fatigue/Magicka damage from either SFP effect-applied surface. On absorption it would damage a protected target; on native reflection it would target the original actor rather than necessarily the final recipient. No second `activeSpells:add` or `Combat.onHit` secondary is enabled. The requested hybrid would need a genuine post-native outcome signal or another reliable Requiem-side proof of the primary result. A full Requiem-owned projectile/damage delivery remains only a possible fallback for a later decision, not the work of this audit. SFP remains READ-ONLY.

Evidence: installed `/Users/aleksey/Downloads/Spell Framework Plus/scripts/OMW_MagExp/magexp_global.lua` (`fireEffectEvent`, `applySpellToActor`, `MagExp_OnProjectilePierce`), installed `magexp_projectile_local.lua` (`sendPierceEvent`, `piercedActorObjects`), OpenMW 0.51 [`magicbindings.cpp`](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwlua/magicbindings.cpp), [`activespells.cpp`](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwmechanics/activespells.cpp), and [`spelleffects.cpp`](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp). Installed SFP README calls this event "spell added to active spells," which is a queue/addition statement rather than a final damage outcome.

## Planned Requiem-owned damage resolution — DECIDED / UNIMPLEMENTED

User direction 2026-10-01: Requiem must calculate the final damage formula for its spells. Begin by migrating these three streams into a shared resolver usable by later Requiem spells. Current native elemental segments and Burning remain active until the replacement is verified; this section is design, not an IMPLEMENTED claim.

1. The original SFP-only transport proposal was checked and is blocked: replacing damaging internal stream spells with inert Target carriers still makes SFP call OpenMW `activeSpells:add`, which can roll Spell Absorption. A safe transport boundary must be selected before migrating gameplay; see the audit below.
2. One shared Requiem rules module accepts base damage, element, secondary resource, caster, target and hit token. It uses the current Requiem defense model (Magic→element bridge, weakness, ordinary cap, special post-cap reductions) rather than a stream-specific resistance formula. A single protection decision for each projectile/actor determines Ward, absorption and reflection according to the accepted order. The same effective elemental multiplier applies to that hit's Health and Fatigue/Magicka components. Spell noise/XP stay once per concentration according to existing policy.
3. Apply resolved resource changes in a PLAYER/NPC/CREATURE victim-local script, clamped to engine minima; global collision code cannot safely write every actor's dynamic stats. Keep caster/target identity for reflection and test hostility, combat state, kill attribution and hit feedback, which direct stat writes may not reproduce automatically. Model repeated hits, simultaneous targets, frame stalls, release/zero Magicka and save/load. Move Fire Burning to one nonstacking Requiem-owned timed state so its duration and elemental damage use the same resolver; no per-frame XP.

No installed SFP, OSSC or other dependency file may be changed for this. If the inert-carrier/actor-attribution probe fails and public APIs cannot close the gap, report the exact remaining limitation before changing transport. This design supersedes the earlier assumption that resource secondary damage must be derived from a native post-defense callback: Requiem can avoid needing that callback by owning the full hit result, subject to the stated proof-of-concept.

### 2026-10-01 transport audit — KNOWN ISSUE / BLOCKED

The proposed inert SFP carrier is **not** a safe pure transport. Installed SFP's `MagExp_OnProjectilePierce` handler applies the Target spell via `applySpellToActor` → `Actor.activeSpells(target):add` before calling its public `onProjectilePierce(data)` hook. OpenMW 0.51's Lua binding always marks `activeSpells:add` entries temporary; `applyProtections` rolls Spell Absorption for incoming temporary effects when absorption is present, regardless of zero magnitude or `harmful=false`. Its `unreflectable` flag only prevents reflection. The spell record cost is zero, so native absorption would normally restore zero Magicka, but the extra roll/VFX and suppression of the carrier still occur. A later Requiem roll cannot safely replace or infer that result.

Checked Requiem-side options: a zero-magnitude/NoMagnitude/non-harmful Target effect still reaches native absorption; `unreflectable` does not disable it; SFP's supported `addTargetFilter` receives only `target`, with no spell/projectile/userData identity, so selective veto cannot be implemented safely; the public pierce callback occurs after application; `ignoreActorRecordIds` also removes actors from SFP's ray collision and therefore removes the pierce event; native Fatigue/Magicka effects have independent resistance behavior; post-hit active-spell inspection does not expose a confirmed final damage result. A target-only filter that blocks all SFP hits, or a simultaneous native/Requiem absorption roll, is unacceptable.

Two architectural routes remain: (1) a Requiem-owned stream projectile/actor-collision transport, using OpenMW APIs while preserving current casting, cost, visuals and geometry behavior; this is a larger Requiem change. The public victim-local [`Combat.onHit`](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_combat.html) accepts attacker, Magic source and Health/Fatigue/Magicka damage, so it is a promising application path, but AI hostility, kill attribution, Ward, final damage and saves still need game verification; or (2) a **task-specifically authorized** minimal SFP public API extension that passes source context to a pre-application veto hook/filter (e.g. `target, sourceData`) so Requiem can suppress only its carrier's `activeSpells:add` while still receiving the pierce event. Route (2) is described for a user decision, not authorized or implemented. The current SFP API remains read-only. Preserving native Health damage and Fire Burning while leaving Frost/Shock resource secondaries off is the safe interim gameplay state.

Source evidence: installed `magexp_global.lua` at `applySpellToActor`, `MagExp_OnProjectilePierce`, `addTargetFilter`; OpenMW 0.51 [`magicbindings.cpp`](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwlua/magicbindings.cpp) (`activeSpells:add` flags/options) and [`spelleffects.cpp`](https://gitlab.com/OpenMW/openmw/-/raw/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp) (`applyProtections`). This is a source-level result; no in-game probe has been claimed.

2026-10-01: DECIDED / PARTIALLY IMPLEMENTED, gameplay UNTESTED. Все три потока наносят elemental Health damage. Firesparks также накладывает native Fire Burning; Frost/Shock resource secondaries остаются KNOWN ISSUE. Параметры TEST / NOT FINAL.

| Public spell record | RU / EN | Native segment effect | School / rank |
|---|---|---|---|
| requiem_firesparks | Огненные искры / Firesparks | firedamage | Destruction / Novice |
| requiem_icewind | Ледяной ветер / Icewind | frostdamage | Destruction / Novice |
| requiem_lightning_sparks | Искры молний / Lightning Sparks | shockdamage | Destruction / Novice |

Каждый public record — inert zero-cost selector с custom `_selector` effect. Внутренний `_segment` spell имеет основной native Target effect, duration0, area0, magnitude2 (усиленный magnitude4). Firesparks дополнительно имеет Fire Damage duration3, magnitude5/s в том же native payload. Icewind/Lightning Sparks пока имеют только основной Frost/Shock effect: Fatigue/Magicka Damage отключён, пока не найден корректный Requiem-side resolver. Slow, fear, paralysis, stagger/impulse не добавлены. Elemental resistance и остальные defenses для активных elemental effects обрабатываются существующим SFP→native activeSpells pipeline; прямых присваиваний Health нет.

## Общая архитектура

Существующий casting_controller_player владеет Quick/Ready input, подготовкой. Профили используют RequiemDetectChannel (уже общий maintained-effect provider), channel.stream=true и общий модуль stream_channel. Это расширение provider, не отдельный input/controller. Подготовка .35s, профиль eqcastr/boundWeapon — уже применяемая прицельная анимация. После READY provider принимает тот же animation state; второго OSSC/native cast нет. Quick обычный. Ready с requiem.destruction.empowered_casting использует native preparedEmpowered и принимает тот же READY hold через channelEmpowered; без перка Ready обычный. Обычное движение сохранено.

Единственный Magicka owner — detect_channel_player; каждый dt получает magic_cost_rules.getChannelCost(publicId,10 × modeMultiplier), где modeMultiplier=2 для усиленного, иначе1, включая все действующие INT/perk/gear/potion modifiers. Нет upfront/native/SFP дополнительного списания. Только после оплаты времени stream_channel накапливает dt; за каждые.10s отправляет сегмент. При низком FPS пропущенные интервалы исполняются количеством сегментов, а не умножением DPS за кадр. При исчерпании следующий неоплаченный tick не выпускается.

stream_channel блокирует Fighting, сбрасывает use, восстанавливает прежний control switch на stop/inactive/load. WP, absorption и другие системы не менялись. Common provider останавливается при release, смене заклинания, невозможности двигаться, смерти, пропаже анимации, reset/inactive. Global backend отменяет живые сегменты через SFP.cancelSpell. Control state и IDs сохраняются только для cleanup, channel не продолжается после load. Завершение событий подчиняется очереди OpenMW, не обещается физически синхронная отмена внутри уже исполняющегося callback.

Noise — существующий RequiemSpellNoise.emitCast один раз при START, не на каждый сегмент. SFP isFree отключает его cost/skill award. XP — существующий SkillProgression.skillUsed destruction/Spellcast_Success, максимум один раз на channel при первом попадании в живого actor, не в воздух/стену и не каждый frame/segment. Новой XP формулы нет.

## SFP integration

Используется установленный `/Users/aleksey/Downloads/Spell Framework Plus`, API I.MagExp.launchSpell, cancelSpell, событие MagExp_OnProjectilePierce, motionPathVersion1. Внешний мод не изменялся.

Разделение ответственности: Requiem рассчитывает и поддерживает значения Resist Magicka, Resist Fire/Frost/Shock, специальные снижения урона и общий шанс Spell Absorption (см. `attribute_effects.lua`). Он записывает их как native active effects. SFP доставляет сегмент и вызывает OpenMW `Actor.activeSpells(target):add(...)` без флагов `ignoreResistances`, `ignoreSpellAbsorption` или `ignoreReflect`; движок применяет защиту и итоговый урон конкретного попадания. Requiem не получает от этого вызова численный post-defense результат через публичное событие SFP. Описание «наши сопротивления/поглощение» относится к формулам статов и источникам, а не к отдельному Lua-resolver итогового урона.

- piercing=true; pierceLimit отсутствует (nil = unlimited total actors); pierceRepeatHits=false.
- SFP piercedActors/piercedActorObjects хранит попадания одного projectile. Следующий projectile имеет своё штатное состояние. Собственного hit-set/collision engine нет.
- SFP default collision mode: пять лучей, текущий внутренний radius12units, одинаковый у всех стихий. Радиус не доступен публичному API установленной версии; projectileScale влияет на визуал, не объявляется настройкой collision width.
- SFP пропускает мёртвых actors в ray checks; для friendly actors не добавлен immunity filter.
- bounceEnabled=false, area0: solid geometry детонирует/завершает соответствующий сегмент без AoE. Unlimited pierce означает отсутствие общего лимита целей; внутри SFP остаётся собственный защитный лимит проверок за simulation step (nil-limit path:9), не переписанный Requiem.
- Обычный путь SFP проверяет двойное упреждение `moveDist*2`, что превышало бы25ft. Использован штатный motionPath extension со stream_path: только конечная прямая кинематика, без raycasts/targets/damage. SFP проверяет фактическую хорду, а позиция ограничивается range. Это необходимое небольшое расширение для точной дальности, не новая projectile physics/collision система.

## TEST balance/config

`balance_config.destructionStreams`: DPS20; upkeep10/s до общего resolver; range25ft; interval.10s; speed1600units/s; visual scale.25; preparation.35s; originHeightRatio.85; spawnOffset0; lifetimeGrace.05; completionGrace1; debugHits=false. Конверсия через существующий detectLife.unitsPerFoot22.1: range552.5units. Lifetime range/speed+.05 ≈.3953s. .05s позволяет завершить последнюю SFP chord; finite path не продолжает движение за range. Completion grace — только учёт отменяемых IDs, не продление полёта.

В FirstPerson origin смещён от камеры к приблизительной позиции руки: firstPersonOrigin={forward=35,right=8,down=12} units, TEST. Базис получен из camera viewport rays и следует наклону взгляда. Это настраиваемый muzzle offset, не bone attachment. Направление идёт к physics ray hit под прицелом (ignore self), иначе к точке на25ft по центральному лучу. Если physics ray от камеры до muzzle пересекает препятствие, сегмент не выпускается; оплаченное время концентрации продолжает идти. Проверки наведения не заменяют SFP collision/damage. В остальных режимах origin = позиция персонажа + высота bbox × originHeightRatio + actor-rotated thirdPersonOrigin (forward30/right12/down8 units, TEST). Это приближение правой кастующей руки; shoulder-to-muzzle physics ray блокирует emission через препятствие. Направление rotation персонажа сохраняется. Нет стрельбы назад по свободной third-person camera. Визуалы projectile берутся из native elemental effects; новых assets нет. Preparation audio существующее. Сегменты имеют пустые castSound/boltSound и userData.impactSound, чтобы10сегментов/с не накладывали полёт/попадания. Один sustain loop на self: Sound/Fx/envrn/fire.wav, Sound/Fx/envrn/wind_lt.wav, Sound/Fx/magic/mystT.wav соответственно, sustainVolume=.2 TEST. Он начинается с активным каналом, останавливается на stop/reset/load; не повторяет preparation sound. Выбор тембра требует игрового подтверждения.

MWE показывает Novice/Destruction/concentration,20DPS/25ft и реальный upkeep, без ложной fixed duration. RU/EN готовы. Catalog автоматически добавляет все3 в существующую cumulative стартовую библиотеку:74spells. Дремора и прежние NPC fixtures остаются отключены. С 2026-10-01 добавлены mastery tree и empowered variants по явному новому запросу. Остальные заклинания вне scope.

## Проверки

PASS model/actual-function tests (не игровой TESTED):

- test_destruction_streams:3actual maintained providers,50сегментов/5s при30/60/144FPS, nominal100direct damage, modifiers upkeep, no upfront charge, one noise/XP, release cancellation, death/zero cleanup; LOAD3selector+3elemental records,2instant damage plus native Firesparks5/s3s; finite path552.5. Frost/Shock resource payloads absent.
- Установленный SFP piercing loop выполнен с mock rays: A/B/C по одному hit, повторный update не дублирует; A/wall/B останавливается доB. Это проверка реального алгоритма с моделируемой геометрией, не игровой scene test.
- test_levitation: реальные Quick/Ready controller routes для новых3 и старых7, preparation/hold/release/interruption/one owner.
- test_prepared_animation:74публичных spells,22channel, ненулевая подготовка, empowerment policy.
- test_spell_presentation:74RU/EN, параметры/layout без unresolved placeholders.
- test_detection_channel и test_knock: прежние providers, common cost, cumulative starter74.
- Lua syntax и git diff --check PASS.

Ручной проход остаётся UNTESTED:3живых actors в линии, actor за стеной/дверью/скалой; target чуть за25ft;5s damage с health до/после с учётом defenses; Fire/Frost/Shock resistance по отдельности; FP/TP visual/pose/aim; hold/release/0Magicka и сохранение/загрузка с летящими сегментами. Mock resistance test не заменяет движок — подтверждено использование правильных native effects, не численный gameplay damage. При очень длинном frame stall штатный SFP motionPath ограничивает substeps и может уменьшить пройденную дистанцию;30–144FPS находятся в штатном диапазоне.

## 2026-10-01 — Mastery and empowered streams

Новое указание отменяет прежнее ограничение empowerment=false для этих3 spells. Базовые20DPS/10Magicka/s; усиленные40DPS/20Magicka/s до canonical modifiers (выбор пользователя). В config empoweredDamageMultiplier=2, empoweredUpkeepMultiplier=2. При masteryNovice×.45 это4.5/9Magicka/s до остальных modifiers. Магическое мастерство действует только на соответствующий ранг, не складывается. Нет отдельного upfront charge.

Шесть перков: novice0 → apprentice25 → adept50 → expert75 → master100; empoweredCasting25 требует apprentice. Все требования имеют graph metadata и constellation positions; masteryCostMultiplier=.45 как в других школах. Funding/onAdd/onRemove/load/isActive/hasMagicMastery интегрированы. Ветка автоматически входит в ряд Magic через skill model.

Empowerment выбирает общий контроллер: Quick никогда не усиливается, Ready с перком готовит native two-handed spellcast, затем provider принимает тот же hold через channelEmpowered без второго запуска анимации/OSSC. Provider дополнительно проверяет перк на start, фиксирует mode на канал. Общий stream backend выбирает отдельный internal _empowered_segment с4instant elemental damage вместо2; частота/дальность/скорость/звук/XP/exclusivity прежние. Публичных spells по-прежнему3, starter74. Release/zero/interruption отменяют сегменты обоих режимов. MWE показывает нормальный и усиленный DPS/upkeep (с общими скидками).

Model tests:6nodes+edges/thresholds/callbacks/mastery; actual controller Quick/Ready perk routing; provider mode/upkeep/native two-hand adoption; LOAD4damage payload; prior timing/piercing/cleanup and RUEN layout regressions PASS. Реальные двуручная поза, урон40/s и расход20/s остаются UNTESTED. TP/audio предыдущего шага приняты пользователем в ограниченном объёме.

## Experimental fire visuals — 2026-10-01

User authorized a small first visual experiment. Dedicated fire_stream.nif (vanilla magic_target_dst.nif derivative, source hash verified by tools/build_fire_stream_vfx.py), no vanilla replacement. Native texture reused, no new painted texture. Tail/body initial sizes18/16 vs22.5/25; initial alpha.35/.25; material alpha×.7; tail lifetime.22 vs.1333, body.28 vs.6667, body grow/fade.04/.22. These are asset authoring parameters, not gameplay balance. Particle counts/emission rates unchanged. Lower bright body and relatively longer tail are intended to soften the stream; no claim of Skyrim-quality or visually verified continuity.

balance_config.destructionStreams.experimentalFireVfx=true and fireBoltModel select the dedicated asset through supported SFP boltModel override; false returns SFP automatic visuals. Fire normal/empowered only. No mechanics changes, no external-mod writes. OpenMW niftest parses asset; stream regression checks fire override and absent frost/shock override. Live FP/TP silhouette, brightness and visible gaps remain UNTESTED.

### Experiment evaluation / rollback

2026-10-01 screenshot013.png: user reports no fundamental improvement, smaller bolts worse. Experimental variant disabled (experimentalFireVfx=false); auto-detected prior visuals restored. NIF and builder retained but inactive. Do not describe this experiment as successful continuous-stream VFX. Next visual iteration requires a different effect shape/emitter design, not further shrinking. No authorization inferred for a large replacement rendering subsystem.

## Elemental secondary payloads — WIP, external dependencies READ-ONLY

2026-10-01 user permanently forbids external mod changes without task-specific approval and explicitly forbids changing SFP in this task. Earlier application-transform proposal is CANCELLED. Its installer and dependent resolver prototype were removed. Use existing public APIs only; see DECISIONS.md “External dependencies are read-only”.

Existing public SFP launchSpell/cancelSpell/piercing remain sufficient for delivery. onProjectilePierce signals collision, not a confirmed post-resistance hit; onEffectApplied emits record/penalty magnitudes after queuing native application, not confirmed post-resistance damage. Native DamageFatigue/Magicka do not automatically use Frost/Shock resistance. Pre-scaling a generated payload against the initial target is insufficient for correct native reflection. Do not revive the rejected external hook or claim the secondaries are implemented.

Current Requiem-only implementation: `burningEnabled=true` adds native Fire Damage 5/s over 3s to the normal and empowered Firesparks segment record. The direct hit remains instantaneous 2/4 Fire damage per 0.1s segment. Native nonstackable replacement refreshes repeated hits with the same record/caster; the Requiem `MagExp_OnProjectilePierce` observer removes the opposite mode's same-caster active spell if the current mode's spell is visible after SFP processing. It never removes unrelated casters' fire. The native 3s effect persists after channel stop and uses Fire Resistance. The observer assumes SFP's handler runs first (installed load order); in-game confirmation of event order, cross-mode refresh and resistance is still required. This callback does not expose a new active-spell instance ID, so an old same-mode instance left from an earlier cast can make the visibility check ambiguous after an absorbed recast. Mark this cross-mode edge as UNTESTED rather than claiming absolute stacking protection.

`resourceSecondaryEnabled=false`: Icewind has no Fatigue Damage and Lightning Sparks has no Magicka Damage in the active payload. Global stream start refuses the flag until there is a correct resolver; there is no native resource payload branch. The test intent is 20 resource DPS (40 if empowered), but the live value is **0**. Their RU/EN descriptions and MWE tooltips describe Health damage only.

Requiem-side alternatives checked: (1) a second native Damage Fatigue/Magicka effect applies its own resistance, not Frost/Shock resistance, so fully elementally immune actors could still lose resources; (2) scaling that effect from an initial target's resistance before SFP applies the spell is wrong if native reflection sends the spell to the caster, and cannot reproduce absorption; (3) separate resource application from `MagExp_OnProjectilePierce`, `onEffectApplied` or `onEffectTick` still receives a collision/queued metadata, not a confirmed final elemental amount or destination; (4) reading `Actor.activeSpells` exposes record/effect magnitudes, but OpenMW documents `magnitudeThisFrame` as an effect's random magnitude, not the post-defense resource delta. A correct Requiem-owned postprocessing point is not present in the installed public interface. The possible compromise is independent native resource damage with its own resistances, which changes the requested immunity behavior and therefore was **not** enabled. No minimal SFP-only patch is claimed to solve this: native final-damage data availability would need to be proven first. No dependency edit is authorized or made.

Active speed change remains Fire/Frost1600, Shock16000units/s; range25ft, direct DPS20/40, upkeep10/20 before modifiers, empowerment unchanged. These remain TEST. No legacy migration or unrelated fixtures. Current task incomplete; no gameplay TESTED.

## 2026-10-04 — Three Master archetypes (current implementation)

DECIDED / IMPLEMENTED; OpenMW gameplay and visuals UNTESTED. Historical SFP-prototype/WIP paragraphs above describe an earlier stage. The current stream, projectile and victim-local elemental path is Requiem-owned. No external mod was changed.

`masterDestruction` defines all TEST / NOT FINAL numbers. Fire Storm: one self-centred burst, base cost 200, radius 30ft, 150 Fire Health per visible actor, caster excluded, canonical Burning 5/s for 3s. Like Firenova it hits neutral and friendly actors as well as enemies; walls still shield actors. It reuses Firenova's single-result release, geometry sampling and existing Fire area VFX, with a larger presentation scale (12). One victim-local Ward/Mirror/absorption/resistance outcome is resolved per actor. Its preparation and release SOUND IDs match Fireball's `destruction cast` and `destruction hit`; the short preparation sample plays once rather than looping for the full 2s ritual.

Frost Storm: Icewind's piercing owned projectile stream, 14ft range, 100 Frost Health + 100 Fatigue per second, 0.10s ticks (10+10 base per tick), 50 base Magicka/s, visual scale 1.5× Icewind without changing collision size. Lightning Storm: Lightning Ray's hitscan/beam route, 120ft range, 100 Shock Health + 50 Magicka per second, 0.10s ticks (10+5 base), first actor only, 50 base Magicka/s, existing beam model at 1.5× scale. World geometry stops both; shared actor resolver applies one defensive outcome to both resources, no stream hit-recovery spam. Frost/Lightning use one activation noise and once-per-channel successful-use XP.

All three are Master Destruction in the catalog. The normal cost path applies matching Master mastery (configured ×0.45 where owned), Intelligence, armor, Battle Mage and other common modifiers. Fire reserves at ritual start and commits at successful marker release; cancellation refunds. Channel preparation is free; upkeep is `magic_cost_rules.getChannelCost(spellId, 50) × dt` after activation, with no integer rounding per frame. Quick and Empowered are disabled. Cumulative test starter grants all three through the catalog; 94 current public/supplemental spells. No scroll, potion, ingredient, perk, asset, SFP or OSSC changes.

Shared Master Ritual profile: native two-hand `spellcast` **Self** text-key segment, separate from Prepared Empowered's Target segment; TEST 2.0s windup target and release-key activation. Fire Storm is an ordinary release spell after that preparation: it freezes at READY until the cast button is released, then continues to the animation release marker and explodes once. Releasing before READY cancels/refunds. Frost/Lightning are concentration spells and automatically activate at their release marker while the cast button remains held. A per-profile preparation-lock flag roots Fire until explosion and Lightning through its full channel. Frost permits movement during preparation and channeling. Full pose and perceived duration need live first/third-person evaluation; the runtime queries actual installed text-key times and fails closed when keys/animation are unavailable. Current OpenMW API exposes separate Controls, Jumping and Looking switches; camera look remains enabled. Save/load resets the current channel/ritual rather than restoring one in progress. The controller saves only pre-lock switch values and pending Fire reservation credit; a fresh load restores both, while a live-instance reset uses the existing transaction refund. No old-save migration.
