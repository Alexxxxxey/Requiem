# Current casting animation audit — 2026-11-04

IMPLEMENTED. All132 implemented catalog entries (plus the existing test spell)
resolve through the own visual profiles. Gameplay permission/preparation audit
is exercised by `tools/test_prepared_animation.lua`; source and hand rules by
`tools/test_cast_hands.lua` and the staff/scroll/controller regressions.

| Explicit profile | Own family | Ordinary casting | Empowered casting |
|---|---|---|---|
| default, detect, levitation | Self | equipment-selected arm | both, when permitted |
| boundWeapon, telekinesis | aimed | equipment-selected arm | both, when permitted |
| summon | summon | equipment-selected arm | both, when permitted |
| prepared-only Bound Weapon override | Bound | explicit right arm; Quick disabled | unavailable |
| reflect | Ward | open free palm or weapon-compatible right | two open free palms |
| masterRitual | ritual | one arm; own ritual timing | unavailable |

Equipment chooses left/right/rightweapon; Bound materialization explicitly chooses right; actual empowerment chooses both.
Ordinary prepared-only spells no longer imply a two-hand animation. Physical
Guard, strike/thrust staff gestures and the existing Flight Animated adapter
retain their separate presentation owners. No gameplay permissions are inferred
from a family or native Self/Touch/Target. See [policy](CASTING_ANIMATIONS.md).

The old audit below is a historical snapshot. Its `eqcastr`, `quickbuff` and
native `spellcast` columns are superseded by the current mapping above; they
must not be used to reintroduce OSSC or two-handed ordinary casting.

## Historical casting animation audit — 2026-09-27

IMPLEMENTED / visual gameplay UNTESTED. Permissions and preparation times are unchanged. Calm Touch aimed Normal/Quick profile added to this audit on2026-10-10; its native Empowered target route is retained.

| Spell ID | Quick | Empowered | Channel | Normal visual | Previous empowered | Current empowered |
|---|---|---|---|---|---|---|
| requiem_alt_light_target | true | true | false | boundWeapon / eqcastr | new | native spellcast / target |
| requiem_illusion_calm_touch | true | true | false | boundWeapon / eqcastr | native spellcast / target | native spellcast / target |
| requiem_illusion_fear_touch | true | true | false | boundWeapon / eqcastr | new | native spellcast / target |
| requiem_alt_slowfall | true | false | true | default | unavailable | unavailable |
| requiem_alt_transmute_muscles | true | true | false | default | default | native spellcast / target |
| requiem_alt_feather | true | true | false | default | default | native spellcast / target |
| requiem_alt_burden | true | true | false | boundWeapon | boundWeapon | native spellcast / target |
| requiem_alt_jump | true | true | false | default | default | native spellcast / target |
| requiem_alt_water_walking | false | false | true | default | unavailable | unavailable |
| requiem_alt_water_breathing | false | false | true | default | unavailable | unavailable |
| requiem_alt_levitation | true | false | true | levitation | unavailable | unavailable |
| requiem_alt_knock_1 | true | true | false | boundWeapon | boundWeapon | native spellcast / target |
| requiem_alt_knock_2 | true | true | false | boundWeapon | boundWeapon | native spellcast / target |
| requiem_alt_knock_3 | true | false | false | boundWeapon | unavailable | unavailable |
| requiem_alt_mage_armor_1 | true | true | false | default | default | native spellcast / target |
| requiem_alt_mage_armor_2 | true | true | false | default | default | native spellcast / target |
| requiem_alt_mage_armor_3 | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_ancestral_ghost | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_skeletal_minion | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_scamp | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_bonewalker | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_clannfear | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_flame_atronach | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_greater_bonewalker | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_dremora | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_frost_atronach | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_hunger | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_daedroth | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_winged_twilight | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_storm_atronach | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_ogrim | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_bonelord | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_lich | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_golden_saint | true | true | false | default | default | native spellcast / target |
| requiem_conj_summon_dark_seducer | true | true | false | default | default | native spellcast / target |
| requiem_conj_bound_dagger | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_shortsword | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_longsword | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_greatsword | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_waraxe | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_battleaxe | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_mace | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_warhammer | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_staff | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_spear | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_heavy_bow | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_heavy_crossbow | false | false | false | boundWeapon / eqcastr (explicit exception) | unavailable | unavailable |
| requiem_conj_bound_armor | true | false | false | default | unavailable | unavailable |
| requiem_conj_bound_shield | true | false | false | default | unavailable | unavailable |

Visual mapping: `default` → OSSC `quickbuff`; `boundWeapon` → OSSC `eqcastr`. Normal prepared keeps these groups when Quick is allowed; prepared-only release spells use native without empowerment; empowered uses native `spellcast` regardless of delivery. Channel preparation/provider handoffs are unchanged.

The unfinished Dremora Lord remains unimplemented and is not granted. Its future profile inherits the same native empowered policy.

Earlier noncatalog spells retain their existing routes (no empowered definition):

| Family | Mode / visual | Empowered |
|---|---|---|
| Detect Life / Key / Enchantment / Container | existing Detect channel / detect → quickbuff | unavailable |
| Shalidor’s Mirror / Arcane Ward | existing Reflect channel / reflect → quickbuff | unavailable |
| Telekinesis | existing channel / telekinesis → quickbuff | unavailable |
| Random / Aimed Teleport | legacy OSSC release, no prepared profile | unavailable |
| Banish / Command Daedra | legacy native/OSSC flow, no prepared profile | unavailable |
| Muffle / test Invisibility | legacy native/OSSC flow, no prepared profile | unavailable |

These legacy routes are not silently migrated or granted new preparation/empowerment gameplay. Future migration must explicitly assign a visual profile. Bound weapons/armor/shield currently have no empowered definition: they remain normal, despite being mentioned as empowered test examples in the request. No new perk, permission or magnitude was added.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.

## 2026-09-27 — Standard-cast routing audit (59 startup spells)

IMPLEMENTED / gameplay UNTESTED. Standard Use previously intercepted only catalog profiles: the seven older channels fell through to a native one-shot two-hand cast. The common channelSpellProvider now gates Use and Ready entry as well as Quick. Legacy channels reuse their existing provider-owned preparation/hold/release; a transient channel descriptor only supplies controller ownership and spell-stance validation, without a new catalog payload or preparation timer. Detect preflight receives its internal provider name. Rejected preflight diagnostics tolerate absent catalog profiles.

Audit: 42 catalog release spells (18 summons, 12 bound weapons, 2 bound armor/shield, 3 Mage Armor, 3 Knock, Jump, Feather, Burden, Transmute Muscles); 4 catalog channels (Levitation, Water Walking, Water Breathing, Slowfall); 7 legacy channels (Telekinesis, Detect Life/Keys/Enchantment/Container, Mirror, Ward); 6 legacy one-shot utilities (Random/Aimed Teleport, Muffle, Invisibility, Banish Daedra, Command Daedra). The latter intentionally retain native standard casting and their existing quick route, without empowerment. Transmute follows the shared release normal/empowered resolver. No animation assets, permissions, costs, preparation durations or balance values changed.

Seven legacy channels now suppress native Use, start the existing channel animation, and stop on release/selection/death/provider termination. Quick/Ready ownership remains exclusive; empowerment is unavailable. Automated controller tests cover every legacy channel and normal native fallback, plus current channel, prepared-animation, Telekinesis fallback and 59-spell starter regressions. 314 Lua files parse; diff whitespace check passes. This is code/automated verification, not visual gameplay TESTED. Restart OpenMW; manually check all eleven concentration spells in first/third person, moving and stationary, hold/release/recast and zero Magicka. Recovery: docs/CHAT_HANDOFF_CHANNEL_ROUTING.md.

## 2026-09-27 — Preparation/release policy for all59 public spells

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request supersedes the previous legacy-native exceptions. Every current public spell has explicit nonzero preparation. All48 release spells wait at READY for button-up; early release cancels/refunds. All11 concentration spells wait for preparation/animation readiness, then act while held and stop on release. Existing Quick-disabled permissions and empowerment gates remain.

Six previously unprofiled release utilities now use shared direct executors: Banish/Command Daedra use targeted-direct with inert SFP carriers and their original native payload applied on collision; Random/Aimed Teleport, Muffle and test Invisibility use self-buff-direct. Four unranked self utilities opt into native base-record cost through the existing reservation/commit/refund API, not a separate payment system. Daedra remain Adept with shared costs. Native payload preserves caster and defenses; XP is emitted once only after observing a new native active-spell instance. Projectile failure never falls back to a second native/OSSC cast.

Seven legacy channels now declare channelProvider and controller-owned preparation. Detect already supports prepared animation adoption; Telekinesis and Reflect/Ward now adopt prepared HOLD without replaying windup. Reflect prepared activation is synchronous to avoid a one-frame inactive-owner race. Slowfall now has an explicit0.30s preparation; Levitation/Water Breathing additionally require animation readiness. Failed preparation animation blocks casting. Quick release interruption checks selection/death/lost-animation, refunds and cancels; button-up revalidates state.

TEST config: six new release profiles +seven legacy channels prepareTime0.35s; Slowfall0.30s. Existing other durations/costs/powers unchanged. Technical native-application observation timeout0.5s in magicCasting.targeted. RU/EN MWE explains hold-through-preparation/release and channel automatic start after preparation. No new ranks, perks, potions, scrolls or startup grants.

Automated tests: all59profiles nonzero preparation; all release profiles standard early cancel/refund, long READY, one effect after release; every Quick-enabled release profile cancellation/hold/one release/selection interruption; legacy channels Quick/Ready early cancel and automatic start/stop; modern channel regressions; Daedra projectile impact/payload/caster/defenses/one confirmed XP; utility cost reserve/refund/insufficient Magicka;59spell RU/EN MWE; Telekinesis fallback;321Lua parse and diff checks. Visual/gameplay remains UNTESTED. Full restart required for new projectile carriers. Recovery: CHAT_HANDOFF_PREPARATION_POLICY.md.
