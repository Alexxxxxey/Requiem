# Quest combat challenges

## Fork casting restored; airborne Netch access pending — 2026-11-01

DECIDED / IMPLEMENTED: the user removes Silence from the Fork. Its reviewed
profile now has no effects/passive; the existing private ConstantEffect link
is inert, retaining source/quest identity. Both native LOAD Silence and the
owned equipped offset are absent for Player/NPC/Creature. Ordinary independent
Silence (including Slave bracers) retains its existing behavior. Current save/
load of this implementation is supported; no old-save conversion.

USER REPORT / KNOWN ISSUE: the flying Netch cannot be reached with the Fork from
the ground. No live geometry diagnosis or flight/reach rebalance was performed
in this pass. Lower attack passes, a lower hover, jumping/terrain access and
checking visible tentacles against collision are proposals, not implemented
behavior. Ordinary held Levitation occupies casting and is not an established
simultaneous melee solution. The strict Fork-only damage rule still permits
harmless self magic and forbids damaging magic/poisons/companions.

TESTED:8 changed Lua syntax checks,8 focused/shared models and the native Fork
quest source/record proof PASS. Real LOAD produces an empty private Fork ENCH;
actual attribute/casting models permit spells while holding it and preserve
foreign Silence/Slave bracers, current saves and quest results. The broad
reviewed-weapon fixture's Trueflame identity assertion and Silence-provider
fixture's missing `actorCanMaintain` both fail identically with pre-removal
Fork settings; no full-suite PASS claim. Native casting/reach gameplay UNTESTED.
No own addon rebuild was needed: its private links are unchanged. Ready
explicit-order Reqtificator check PASS; addon/generated Lua byte-identical,
only policy source fingerprint refreshed. Active config remains untouched.

## Giant Netch: damage only from the Fork — 2026-11-01

DECIDED / IMPLEMENTED. For `DA_Sheogorath`, every damaging contact against the
original `netch_giant_unique` must be the player's physical melee hit with
`fork_horripilation_unique`. The user explicitly includes magic, poison and
companions in disallowed damage. A later Fork finish cannot erase a violation.
Misses, fully blocked/zero-damage contacts and fully resisted zero effects do
not count. Harmless self buffs/healing are not forbidden. No Netch/Fork stat,
AI, placement or original shrine reward changes. The later user instruction
above removes the Fork's equipped Silence.

The existing final victim-local Combat boundary supplies successful resolved
damage after armor/difficulty, using the actual packet weapon/source/attacker.
The new LOCAL quest owner observes this result; it neither selects targets nor
replays hits/writes Health. Pending damage is reconciled with committed Health,
and unexplained losses invalidate the attempt. Positive applied native harmful
effect magnitudes separately catch poison/DoT even when healing masks net loss.
Projected lethal contacts exclude later queued overkill. Ordinary NPCs/creatures
return an empty script immediately, with no quest Health/effect polling.

On actual death the actor reports once, with acknowledged retry. GLOBAL validates
the configured dead target and active quest, and owns only journal55 (failure)
or60 (clean Fork kill with at least one positive Fork hit). Duplicate reports
cannot upgrade failure. Native `da_forkScript` and `da_bullnetchScript` become
inert owned source overrides, retaining identities/local declarations. This
supersedes their original equipped-at-death/final-hit result checks. The original
`DaedraSheogorath` shrine still enables the target, removes the returned Fork,
gives `spear_mercy_unique` and advances70. It now explains the strict rule on
quest acceptance; journal10/55/60 have consistent RU/EN text and original IDs.

Developer config is `balance.questWeaponChallenges`: target/weapon/quest/stages
per profile; `hitCommitUpdates=3`, `reportRetrySeconds=0.5`,
`journalConfirmationSeconds=2`, `healthTolerance=0.001`, and explicit native
damage-effect IDs. LOCAL violation/contact/Health reservations and GLOBAL pending
journal confirmation save/load in the current implementation. No legacy import.

TESTED: five Lua syntax checks, six focused/shared models, native record/source/
localization/idempotence proofs, Python syntax and222 registrations PASS. Models
run the actual LOCAL/GLOBAL owners, production final Combat wrapper and installed
read-only native Combat tail; they cover wrong-weapon-then-Fork, magic/poison/
companion damage, healing overlap, zero hits, late overkill, delayed journal and
current save/load. OpenMW compiler/quest/reward gameplay remains UNTESTED. This
is damage auditing through existing Combat, native effects and observed Health;
it is not provenance tracking for arbitrary external stat writers whose changes
are simultaneously hidden by another external healing write.

Ready Reqtificator was refreshed with its existing explicit source order: all1302
equipment payloads/generated Lua remain byte-identical. Only master sizes/source
fingerprints changed; explicit `--source` check PASS. The active config now has a
different RU/base order and Sun's Dusk; its check is not claimed. That config was
not edited, and its unrelated two-item English-name drift was not promoted.
Two broader pre-existing fixture failures are recorded in KNOWN_ISSUES.

## Bounded result protection and in-world address — 2026-11-01

USER CONFIRMED the retaliation correction is broadly OK; new report: Garding
remains invulnerable after the bout. The old ceasefire vetoed every later pair
hit until a new bout or manor departure. This was pair protection, not general
actor invulnerability, but lasted indefinitely while both stayed in the manor.

DECIDED / IMPLEMENTED: keep the ending-session safety gate, then retain pair
protection for only `balance.questDuels.postDuelGraceSeconds=2.0` simulation
seconds after the active session clears. GLOBAL retires the published ceasefire
without a cell transition; ordinary damage and observer retaliation then resume
for fresh attacks. Pending NPC Health-reset receipts still gate retries. Save
the remaining grace so current save/load cannot renew a full interval. Existing
early cleanup on departure/death and a new validated bout remains. No legacy
state conversion. Two seconds is TEST / NOT FINAL; no combat stat rebalance.

The source master names the default test PLAYER `игрок`. Existing `%PCName`
replies therefore displayed it as an address. Keep actual character naming
unchanged; use `чужеземец` / `outlander` in this quest's authored start and five
additional native yield/post-win/topic/decline/support replies. The catalog now
owns13 RU/EN responses; INFO IDs, filters, result scripts, original Goodbye and
reward/journal behavior remain. Other quests are outside this narrow wording
change. Persistent authoring rule is in AGENTS22 and
[the canonical decision](../DECISIONS.md#2026-11-01--in-world-address-in-npc-dialogue--final).

TESTED:3 Lua syntax checks/3 focused shared models, Python syntax, all3 native
addon record/idempotence/localization proofs and ready Reqtificator checks PASS.
New owner regression fails before and passes after: both outcomes reject late
hits during grace, saved remaining time expires in place, then fresh hits keep
full ordinary damage.13 RU/EN responses reject meta addresses/test-name tokens.
Native post-fix timing/late-punch/wording acceptance UNTESTED. Reqtificator
retains all1302 equipment payloads and generated Lua byte-for-byte; refresh only
native master sizes and provenance. No external edits, game save, commit or ZIP.

## Ordinary retaliation yields to the duel pair — 2026-11-01

LIVE FAILURE after the prior input correction: the user still sees Garding
twitching while walking after the bout; before it he stands normally. The fresh
15:24 native run loaded that correction. Its log records632 observer
`START COMBAT AI ... reason=player-attack` entries between15:27:14.374 and
15:29:23.592. The perception observer retained `provokedByPlayer` from sanctioned
punches and restarted Combat every perception poll (~0.2s), while ceasefire
immediately removed it. Input-write isolation alone could not stop this conflict.

FIX IMPLEMENTED in the existing shared rules/observer, without a Garding ID
exception. `quest_duel_rules.managesPair(actor, other)` recognizes only the exact
published active or ceasefire pair. Ordinary Combat entry yields for that pair;
pair hits do not set ordinary provocation. A managed perception poll retires
prior player provocation/Calm persistence, hearing Combat memory and pending
group escalation. Actual native duel Combat remains visible to perception;
neutral awareness/dialogue continue. No automatic new hostility while preparing,
suspended, ending or under ceasefire. Fresh ordinary retaliation resumes when
pair authority is released; another reference with the same record ID is not
protected. Shared owner still controls starts/resumes/retries and late-hit veto.

TESTED: the real observer regression failed before the fix and passes after it;
4 changed Lua syntax checks,10 distinct focused/shared models and220
registrations PASS. Coverage includes all active phases, stale pre-enrollment
provocation, legal hits/native Combat,30 settled polls, current load and ordinary
assault/reference isolation. Existing animals/Cliff Racers, unpaused duels,
action gates, Hello/dialogue, poison fixtures and Calm consumers pass. An
extracted poison-fixture closure now binds the real shared rule dependency.
Native post-fix visual replay UNTESTED: automatic console text entry did not
execute `reloadlua`; no game save, quest/stat edits or new fight were performed.
The live game still needs normal-console `reloadlua` or restart. No native
addon/Reqtificator build, balance changes, external edits or save migration.

## Quiet native idle after the bout — 2026-11-01

USER CONFIRMED: the manor quest test is broadly OK; Garding visibly twitches
outside combat. This does not establish every earlier native acceptance case.
FIX IMPLEMENTED; user replay FAILED to remove walking twitching. The retaliation
loop above is a second, directly logged cause. Keep input isolation as well.

The saved ceasefire called `holdCombat` every LOCAL update, repeatedly writing
`self.controls.use=NoAttack` even while Garding was only wandering/turning.
OpenMW's setter marks the entire ActorControls snapshot changed, including
unchanged assignments; native `updateLuaControls` then overwrites this frame's
AI movement/rotation with that snapshot. This is an engine-supported input
side effect, not evidence that an unchanged AI filter restarts Wander. See
[native setters](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/localscripts.cpp)
and [native input application](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/actors.cpp).

Separate exact partner-package removal from Guard/input cancellation. Stop
inputs once on session exit. Thereafter keep the late-hit veto and remove any
partner Combat packages, but cancel inputs/Guard again only when the removed
package was the active partner fight. Native Wander/Travel/turning and a fight
against another actor receive no persistent control writes or Guard resets.
Preparing/menu suspension/ending retain their active-session action stops.
No change to ceasefire lifetime, retries, damage, dialogue or native addon data.

TESTED: the actual-owner regression failed before the fix and passes after it;
2 Lua syntax checks,4 focused/shared models and220 registrations PASS. Tests
count unchanged control assignments, cover both outcomes, native idle/turning,
reintroduced partner Combat, dormant partner versus another active fight,
late-hit rejection and current-load quiet idle. Native visual verification
after restart remains pending. No balance changes, external edits or migration.

## Manor location and retained retries — 2026-11-01

DECIDED / IMPLEMENTED: the user moves Garding's bout to Dram Bero's manor and
explicitly retains nonlethal retries. Both actors must be in
`Vivec, St. Olms Haunted Manor`. Garding already has a resident reference there
near Bero in the source master; retain that placement, without copies or NPC/CELL
overrides. Remove only Garding's branch from `vivecArenaScript`, including its
teleport. His local bridge no longer returns him home or owns Arena `DuelActive`.
Other arena bouts and their native state remain independent.

Dram/Garding's thirteen authored RU/EN replies and existing speech clones use the
manor. The starting greeting's native cell filter and both request results also
use the manor; journal stages/reward ownership and retry admission stay intact.
Do not carry the old Arena cell filter into the new location.

Before the first admitted hit, the NPC local owner confirms an actual native
Combat package targeting this exact player through the supported AI interface.
The authority keeps `preparing` and vetoes damage until that acknowledgment,
including GUI resume and current-load readiness. This closes the queued-start
window before the engine's ordinary assault handling in a populated manor.
There is no crime reset, witness manipulation or external engine/mod patch.

TESTED:4 changed Lua syntax checks,5 scoped/shared models,220 registrations and
native source/record/idempotence checks PASS. The models cover a delayed native
Combat package, invalid acknowledgments, old-arena rejection, unchanged arena
global, menu resume and existing nonlethal/retry/save behavior. Native engine
compilation, furniture/navigation, bystander/crime response and RU/EN gameplay
remain UNTESTED. Testing an earlier Arena save requires manual placement or a
pre-bout save; there is no old-save migration.

## Unpaused dialogue and safe completion — 2026-11-01

IMPLEMENTED;6 Lua syntax checks and5 scoped/shared models TESTED / PASS;
native replay after these fixes UNTESTED. The user reports attacks during the
unpaused starting dialogue and death after the loss notification. Original
models incorrectly treated a pause check/native StopCombat acknowledgment as
sufficient player readiness and safe completion.

PLAYER now reports actual UI availability, not world pause alone. No native UI
mode may be open before readiness starts combat. Confirmed menu time does not
expire the preparation timeout; a missing actor acknowledgment still times out.
Opening Dialogue/Interface during an active bout suspends this pair, removes
partner Combat and cancels already pending local hits. PLAYER's immediate hit
gate closes the first frame before GLOBAL receives the availability event.
Closing the menu resumes one partner Combat package, without duplicating it.
The world's unpaused-menu policy and other actors' fights are unchanged.

On a terminal result the authority retains a pair-specific ceasefire after the
active session/native bridge is cleared. Both actors reject late partner hits
at initial and final damage boundaries, and the champion cannot resume Combat
against the player. Current saves preserve this ceasefire. It ends on a new
validated bout, departure from the configured duel location, or expiry of the
two-second post-session grace. GLOBAL saves its remaining time; this bounded
policy supersedes the earlier protection lasting until departure.
Outside this pair, ordinary combat and PLAYER attack controls remain available. This
prevents delayed native attack animations from turning a reported loss into
death; no broad invulnerability or external actor/engine patch.

Original `gardingScript` has no PLAYER-loss/retry branch: its knockout/absolute
70HP/death cases award victory against Garding, while a killed player loads a
save. Retry is the authored extension for the new nonlethal player defeat.
The user asks whether to retain it and whether to move the bout near Bero;
no change to retry rules, native dialogue or arena location in this correction.
The later manor-location decision above supersedes this location discussion.

The actual-owner model now covers unpaused multi-second dialogue, immediate UI
hit veto, suspension/resume, late hits after both outcomes/native acknowledgment,
current-load ceasefire, spectator isolation and duel-location-exit cleanup. Native
acceptance, including dialogue and AI animation timing, remains pending.

## Garding / Bero Support — 2026-10-29

DECIDED / IMPLEMENTED. Scoped automated verification PASS; native engine
compilation, presentation, AI and gameplay UNTESTED. Numeric values are TEST /
NOT FINAL. This is an opt-in reusable rule set, not a replacement for ordinary
combat or the arena's other quests.

### Rules and quest adapter

Dram Bero explains the rules; Garding reminds the player and requests a bout
through dialogue. Both participants use fists, ordinary unenchanted clothes
and the normal unarmed Guard. No equipped weapons/armor/shield, enchanted
clothes/jewelry, magical casts/scrolls/item powers, throws, consumables or outside
help. An ammunition slot alone is not a wielded weapon. Temporary active magic
must expire before admission; ordinary food/alcohol effects and permanent
race/birthsign/trait abilities are retained. Active Mystic Dodge must be off.

An invalid preflight does not start combat. A rule violation, interference,
departure or failed handshake stops the bout without quest progress; a fresh
conversation can request a retry. The champion's Health is restored to his
pre-bout value after a failed attempt, capped by current maximum, so repeated
losses/escapes cannot accumulate damage. Only the champion's own local script
writes that restoration. A saved pending reset blocks another bout until its
exact actor/token acknowledgment and actual restored Health are confirmed.

Admit only quest `hh_berosupport` stage50, a living unambiguous `garding`
reference, both in `Vivec, St. Olms Haunted Manor` and both above
the surrender threshold. Keep Garding's original resident placement; automatic
arena combat and the old absolute70HP/OnKnockout/death win triggers are removed.
Other arena branches are byte-preserved. Death before completed stage100 fails
at200, including legacy dead-champion reward responses; alive-win rewards and
existing surrender greetings remain native.

### Ownership and damage

`quest_duel_global` owns one exact session and publishes only serializable IDs,
token and preparing/active/ending status. Both local actors acknowledge readiness
before the NPC receives a targeted Combat package, whose actual native presence
is confirmed before damage admission. Reuse existing AI and only
remove Combat packages targeting the duel partner; unrelated packages survive.
Current load reauthenticates readiness and replaces an existing partner Combat
package rather than appending duplicates.

`quest_duel_actor` exposes the same local interface to Combat. Register the
veto last so the reverse handler chain runs it before poison/contact enchantment,
normalization, Guard and physical-control observers. Only successful pair-owned
unarmed Melee is admitted during active combat. Foreign magic/projectiles,
companion hits and participant hits on spectators are rejected. Invalid early
contacts return false, not merely a changed success flag.

At the existing final difficulty boundary, after armor/difficulty, bound the
same attack's Health damage to leave at least1HP. Zero its direct Fatigue/
Magicka damage. No second hit or direct local damage write. A short projected
Health ledger reserves queued native HitActions; a terminal victim rejects
further hits synchronously. Surrender occurs at20% max Health. GLOBAL confirms
the native Health drop before writing the native result; a1% max-Health margin
accommodates regeneration between native commit and observation. Missing native
confirmation cancels after2s instead of locking the actors indefinitely.

Native globals are the adapter boundary: `req_garding_duel_request=1` requests
admission; result1 stops combat, writes journal70 and forces the existing win
greeting only in the manor at stage50; results2/3 stop without journal progress.
Non-winning cleanup executes before the native manor-cell guard. No Lua reward
grant or duplicate journal owner. The generic owner reads profile request/result
IDs, `cellName` and an optional arena DuelActive global from central config.
The Garding profile does not use the arena global.
If the native bridge fails to acknowledge within5s, unlock/cancel without quest
progress and retain a saved champion reset, rather than locking controls forever.

### Action restrictions and cost

Extend existing cast/status/payment/throw/aura permission owners, including
already prepared/channel actions and direct toggle activation. Native player
Magic control is held with its previous value remembered. Own offensive auras
pause emission, scans, VFX and transfer healing; their lifetime still expires,
without accumulated damage or stale receipts after the bout. Permanent passive
abilities are not removed.

Native NPC AI can select ordinary autocalculated spells outside our casting
controllers. Its actor-local owner therefore temporarily seals only castable
Spell/Power entries, remembering exact IDs and confirming their removal before
readiness. Restore them idempotently on ending/inactivity/current load; native
Ability/disease/passive entries stay intact. The player's spellbook is unchanged.

GLOBAL checks only the current pair every0.1s; active actor checks and immediate
hit gates close the interval. The active-actor list is searched only on an
explicit dialogue request. Unrelated NPC/Creature frame handlers return before
reading duel storage. Their hit interface exists to reject a duelist attacking
a spectator. No inventory/world search each frame and no new attack controller.

Balance/config is `balance.questDuels`: check0.10s, handshake5s, ending5s,
post-session grace2s,
outcome2s, damage ledger2 updates, surrender0.20, minimumHealth1 and observation
tolerance0.01. Adding another NPC quest duel means authoring a profile and its
dialogue/native request/result adapter; the mechanics remain shared.

### Persistence and verification

Save current session/serial/readiness outcome, deferred resets, actor terminal
and prior Magic switch and exact sealed NPC spell IDs. Load clears ephemeral receipts and reauthenticates the
current session. No old-save migration, legacy import or external dependency
modification. Native SCPT overrides replace SCTX in owned addons; OpenMW compiles
that source. Native compiled legacy fields and unrelated records are retained.

Actual-owner models exercise native delayed Health/stat boundaries, both roles,
same-frame hits, real Combat armor/difficulty/stock tail, early veto, false/stale
claims, bounded confirmation, departures, retry and all current save phases.
Action consumers cover casts/items/throws/auras; native builder checks exact
record preservation, localized text/results and idempotence. These are not a
live native compiler, collision/AI/dialogue or save-game acceptance test.
[Pending checks](../KNOWN_ISSUES.md#garding-quest-fist-duel--2026-10-29).
