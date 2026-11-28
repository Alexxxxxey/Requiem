# Pickpocket, Lockpicking and Traps

## Owned pocket window — 2026-10-31

DECIDED / IMPLEMENTED. The rear context action opens two independently filterable inventory tables with the personal inventory's category icons and columns. The
left side shows the player's belongings with the personal inventory's item
descriptions. The right side shows eligible pocket categories under the NPC's
shared introduction caption: localized race before actual dialogue, name
afterwards, or a reviewed generic role label. Opening pockets and stealing do
not introduce the NPC (2026-11-05 IMPLEMENTED; [checks](UI.md#shared-introductions-in-corpse-and-pocket-headings--2026-11-05)).
Inspect either list freely. Confirming an NPC item runs the existing
distance, orientation, combat, perk, skill and life checks. GLOBAL must find the
exact selected instance still in that target's inventory. A successful theft
refreshes both lists, updates merchant provenance and awards the existing XP.
Requiem opens its tables in a blank Interface for the authorized NPC. The
right pane marks every row as theft. Gold and other eligible stacks use the
shared quantity picker. The transfer checks the displayed stack count and
records the actual quantity taken. One successful attempt earns the usual
tier/level XP. Ordinary chests open their own tables. Corpse disposal
and follower profit are native.
[Exchange UI and checks](UI.md#side-by-side-inventories--2026-11-01).

The older 2026-10-28 description below still defines the entry and access rules.
Its reference to Inventory Extender as window/ledger owner is superseded here.
[Acceptance](../KNOWN_ISSUES.md#owned-inventory-magic-and-trade--2026-10-31).

## Pickpocket

2026-11-08 IMPLEMENTED: world cards and actual contextual actions share native
iMaxActivateDist and the same camera/surface metric. Separate per-action reach,
distance-gray rows and Move closer are superseded. Other permissions remain.
[Shared range contract](OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

### Rear context entry — 2026-10-28

DECIDED / IMPLEMENTED; focused models PASS; native OpenMW gameplay UNTESTED.
The user's new instruction supersedes the former FINAL Sneak+Activate entry
and victim-detection/crime rule.

- With **Nimble Fingers / «Ловкие пальцы»**, or Thief's virtual access tier,
  aim at a living NPC from behind to show **F / «Обокрасть»** through the shared
  context-action HUD/Ready Weapon trigger used by trap inspection. Sneak stance
  is optional; no new Stealth perk dependency or tree edge is added.
- Ordinary activation retains native dialogue. Sneak+Activate no longer opens
  pockets; its existing hook gives a context-action hint. Native/foreign live-NPC
  Container entry cannot bypass the approved contextual session.
- Recast the crosshair on F and revalidate before opening. Body-yaw rear sector
  remains shared by prompt, window lifetime and GLOBAL transfer. Reach now uses
  the common native activation surface metric, including the GLOBAL-admitted
  origin separation; no separate pocket radius. `balance.perks.pickpocket.access`
  retains rear half angle60° (rear120° sector, boundary excluded), TEST / NOT FINAL.
- Turning out of this rear sector, moving out of reach, invalid/dead/disabled
  target, leaving its world space, loss of effective access tier or the existing combat
  block closes the window quietly. FRAME checks also work in paused menus.
  A queued transfer rechecks current rear/reach before moving an item.
- Neither target nor bystander detection is queried. Within a valid session,
  passing the existing category perk and base-skill/target-level requirement
  guarantees theft. No random take/close failure, caught response or crime call.
  Existing item ownership and Inventory Extender stolen ledger remain intact.
- The inventory still displays every allowed item category, including items
  blocked by missing higher perks or insufficient skill. These fail on click
  with the existing message. Weapons/armor/ordinary clothing, restocking stock
  and other excluded classes remain hidden. Equipped rings/amulets retain tier3.
- Closing/reopening cannot let an old reply unlock a newer pending request.
  Already completed transfers retain their XP even if the UI closed meanwhile.
  Session state is transient and cleared on current load/inactive; no migration.

The same existing IE window is used. The separate Requiem gameplay-menu policy
keeps it live alongside inventory/trade/journal; main menu and console retain
pause. See [UI](UI.md#gameplay-menus-without-pause--2026-10-28).

2026-10-28 greeting follow-up — user-observed blocker, correction IMPLEMENTED /
native UNTESTED: ordinary native Hello can turn a non-sneaking rear-approaching
player's target before entry. The existing NPC observer now allows new nearby
greetings only from the front hemisphere, independent of pickpocket eligibility.
No NPC facing lock; genuine routine/hearing/combat turns still close pockets.
Already-started greetings can finish, and rear-gated Hello also pauses nearby
idle voice. [Scope, save ownership and API limits](STEALTH.md#native-greetings-require-a-front-approach--2026-10-28).

### XP — CURRENT ACCEPTED SYSTEM

Используются базовые значения XP:

- 1
- 3.5
- 8

с дополнительным бонусом:

+5% за requirement step,
до cap +50%.

Точные условия выбора базовой ступени брать из текущей реализации.

## Traps

### When to offer trap inspection — CURRENT DECISION

Предлагать проверить объект на trap следует тогда,
когда:

- у игрока есть первый необходимый trap-related perk;
- в инвентаре есть хотя бы один probe любого качества.

Исключения могут существовать для специальных settlement doors.

### Already handled objects — CURRENT DECISION

Не предлагать trap inspection повторно,
если игрок:

- уже обезвредил trap;
или
- хотя бы один раз успешно открыл этот container/door.

Эту информацию желательно сохранять достаточно долго,
чтобы не раздражать повторными предложениями.

### Independent tool slots — 2026-11-08

DECIDED / IMPLEMENTED; scoped Lua models TESTED, native gameplay UNTESTED.
The existing RequiemEquipmentCompatibility owner stores independent PLAYER
lockpick and probe selections. Inventory and optional Favorites toggle them
with their normal Equip/Unequip action and gold equipped mark. Public ItemUsage
for carried Lockpick/Probe also toggles these slots, without changing native
hand slots, stance, weapon or shield. NPC equipment remains native.

Each slot selects a record/grade, not a disposable stack reference. All usable
carried copies of that grade show the selected status; actions resolve the most
worn usable copy first. Losing/spending the last usable copy clears the slot.
Current saves retain both slots in the existing equipment owner. No legacy
native-hand import or old-save migration is provided.

The context trap-check action uses the selected probe directly, without opening
the chooser. With no selected probe, the existing convenience setting permits
a one-off chooser; that choice neither changes the persistent selection nor
equips a hand item. Disabling the chooser requires an explicit selection.
GLOBAL validates the exact carried probe passed by PLAYER and applies
fractional wear to one copy, splitting the untouched remainder before a
condition write. Selection itself never swaps hands. The later explicit
2026-11-08 request restores a visible probe only during actual use, with native
weapon sheathing and scoped restoration, as specified below. The chooser still
shows icon/name/condition/count without hover popups.

The selected lockpick has the former explicitly equipped pick's priority when
opening a lock/trap minigame, including manual-only mode and existing quality/
perk/Skeleton Key gates. With no selection, existing auto-selection applies.
Actual in-session hand animation/equip/restore and authenticated W/S tool
changes retain the lock scene contract below; selecting an inventory tool does
not start that presentation. Lock difficulty, wear and trap logic are unchanged.
[Native acceptance](../KNOWN_ISSUES.md#independent-security-tools--2026-11-08).

### Tool use presentation — 2026-11-08

DECIDED / IMPLEMENTED; six syntax targets and14 scoped Lua models TESTED / PASS;
native FP/TP appearance and timing UNTESTED. User reported a missing probe model
after independent selection and explicitly requires a drawn weapon to be put
away before either tool is used. Inventory selection still changes no hand.

security_tool_holster is a shared helper of the existing probe/lock owners.
With a drawn native weapon it requests Nothing stance while retaining the real
hand item, waits for that weapon family's unequip text-key interval to finish,
then permits the tool hand/scene. An already sheathed weapon or empty hand
skips this phase. Missing keys use a centralized short fallback; an unsuccessful
stance transition times out and cancels entry instead of snapping to the tool.

The existing hidden-trap PLAYER owner hosts probe_inspection_view. It snapshots
the selected record model before GLOBAL wear can destroy the last copy. After
sheathing it temporarily frees CarriedRight, attaches that model to Weapon Bone
(or Bip01 R Hand), and plays the existing one-shot upper-body pickprobe gesture.
No inventory clone, extra wear or permanent native tool equipment is created.
The fresh equipment map preserves other slots. After the use gesture, play the
installed pickprobe unequip start → unequip stop segment and keep the model
until that movement ends. Then remove it and restore the exact carried opening
item and stance; a newer hand choice wins. If that opening item was removed/dismissed, restore Nothing stance
instead of raising fists. Menu/pause/cell/death/inactive interruptions, failed presentation
and current load clean up the view. Current saves retain the opening item/stance
in hidden-trap state; loading does not replay the gesture or pending callback.

A sufficient probe still detects/reveals and pays wear through the existing
owners. Automatic lockpick disarm starts after the visible probe gesture and put-away,
without a second press. It rechecks the original admitted hit offset against
common world reach. The existing lock owner takes the original hand snapshot
from the probe presenter and cancels its pending restoration. This avoids a
weapon redraw/sheath between tools or a stale restoration overwriting the pick.
A refused/missing session restores the opening equipment. No lock difficulty,
quality/perk gates, XP, wear rate, camera or keyway transforms change.

Lockpick entry captures the original hand/view first, uses the same sheath gate
before equipping the pick, and holds scene publication/input until that gate
finishes. The ordinary draw, in-session swaps, break and exit restoration stay
with the existing lock owner. Original weapon stance is restored on exit.

Presentation tuning lives in balance.security.toolPresentation
(holsterFallbackSeconds0.40, holsterEndGraceSeconds0.03,
holsterTimeoutSeconds3.0) and balance.security.hiddenTraps.inspectionView
(settleTimeoutSeconds1.0, durationFallbackSeconds0.72, endGraceSeconds0.20).
No gameplay balance or third-party/engine changes.
[Native checklist](../KNOWN_ISSUES.md#tool-use-model-and-weapon-sheathing--2026-11-08).

### Complete tool put-away before restoration — 2026-11-08

DECIDED / IMPLEMENTED; seven syntax targets and14 focused Lua models TESTED /
PASS; native FP/TP appearance UNTESTED. The user reported the old tool being
replaced before its hand animation finished. Nothing stance is only a request,
not completion. Extend the existing shared security_tool_holster helper with
beginToolStow/waiting/release. Native lockpicks and visual probes play the
installed pickprobe unequip interval on RightArm, hold the terminal pose and
retain their model/equipment until unequip stop; release that owned clip before
restoring the weapon. Missing keys use toolStowFallbackSeconds0.30. Advancing
native tool animations may outlast the existing restore watchdog; restart the
equipment-submission budget only after stow. A stalled clip still has bounded
cleanup which cancels it before any replacement.

probe_inspection_view owns its stowing phase and keeps the VFX attached. Existing
lock restoration waits on the same gate. Probe → lockpick handoff now returns a
pending snapshot: the lock owner retains original weapon/stance but waits for
the probe owner's stow before pick equip, scene publication or enabled input.
The old presenter does not redraw the weapon or restore over the new pick.
Known-trap automatic continuation also waits for put-away and rechecks the
admitted surface. Repeated probe inspections during active presentation are
ignored before wear. Load/inactive cleanup can cancel owned clips immediately;
current saves retain only the existing opening-hand snapshot, not clip/callback
replay. A newer foreign/manual hand choice cancels our presentation rather than
being overwritten. No gameplay balance, engine or dependency changes.
[Native checklist](../KNOWN_ISSUES.md#tool-put-away-before-weapon-restoration--2026-11-08).

### Trap convenience settings

Convenience options для trap interaction должны быть вынесены в settings.

Default direction:
удобные автоматизации включены по умолчанию,
если конкретная setting не была позже изменена.

## Lockpicking

### Shared control hints — 2026-11-08

DECIDED / IMPLEMENTED. Every active lock/trap session shows the existing shared
bottom action-hint strip: Mouse — Set pick angle; Left mouse — Turn lock (hold);
W/S — Change lockpick; Esc — Leave. RU/EN labels use the same framed keys, shadowed
text, compact wrapping and logical viewport layout as other Requiem menus.
This is passive presentation: no clickable commands, keyboard hooks or new
angle/tension/selection/exit owner. The existing mouse overlay, W/S/arrow selector
and native Interface exit/animated cancellation retain their behavior.

The shared renderer's opt-in passive option propagates pointer events and creates
no row handlers or compact TextEdit widgets. Mouse release over a hint must still
reach the existing tension owner. Other menu renderers keep their previous
interactive behavior by default. Session readiness, held tension, rotor return,
insert/swap, pending selection, available spare tools and success govern the
hint states through existing permissions. Foreign UI/owner, help, closing and
ordinary overlay destruction clear the strip, including load/reset/replacement.
Stable state does not rebuild the HUD each frame. Do not revive the removed
first-time help modal or alter the frozen lock/knife/camera transforms.

TESTED: two Lua syntax targets and five scoped shared-hint/lock-selector/view/
reader models PASS; RU/EN key uniqueness; four logical viewport sizes down to
320×240, state transitions, caching, passive input declarations and actual overlay
cleanup. Native visibility/mouse-release/escape replay UNTESTED.
[Acceptance](../KNOWN_ISSUES.md#lockpicking-control-hints--2026-11-08).

Birthsign follow-up2026-10-28: IMPLEMENTED / models TESTED / native UNTESTED.
Tower adds one virtual perk rank to ordinary-lock admission:0→I–II,1→I–IV,
2→I–V. Actual tool tier, minigame/XP/wear, traps and Key Only remain unchanged.
Thief adds one virtual pickpocket rank, including no-perk category1; base skill
5/45/90 remains. PLAYER sends real rank; GLOBAL adds the live source once.
Its lock sweet zone doubles, excluding trap sessions; Precision50 reduces only
continuous strain. Neither sign grants owned perks or modifies tree graph edges.
[Full rules](BIRTHSIGNS.md#вор-и-башня).

Lockpicking имеет собственный Requiem interaction / minigame work.

Не менять зафиксированное визуальное положение lockpick/knife
из рабочего checkpoint:

Requiem_v0.96z74j_LIVE_WRENCH_TUNER_UI_FIX_RU_DEBUG.zip

без явной причины.

Пользователь подтвердил,
что положение knife/lockpick в этой версии правильное.

### Lock scene camera, hands and materials — 2026-11-03

DECIDED / IMPLEMENTED (entry revised 2026-11-04). On session acceptance,
capture the eye and direction from the last rendered view before equipping the
tool or opening Interface. After Interface settles, place the plate on that ray.
It stays at the same world position for the attempt.
In first person the right hand holds the selected lockpick in its native
ready pose while the keyway tools perform the picking motion. A manual change
or a spare after a break plays the native unequip and equip clips on the right
arm. The actual item changes once the old hand motion finishes, then the new
pick rises into view. The torso stays in its ready pose throughout the swap.
The session holds the opening yaw, pitch and sneak stance. A Requiem first-person
animation keeps the torso and lower body in the opening pose while OpenMW
applies look pitch and crouch height to the neck. With additional animation
sources disabled, the plate waits for the native opening draw to finish.
First-person camera offsets compensate for displacement already reported by
OpenMW. Physical movement later in the frame can still move the view briefly.

In third person and standing preview the character draws the selected pick
and plays the slow upper-body `pickprobe` loop. A manual tool change sheathes
the old pick and draws the new one. The original viewpoint is held with the
shared tagged camera controls and Static mode.

The hand and the durability calculation use the same inventory reference.
Equipping a native pick separates one from its stack in place. A broken pick
reaches zero condition immediately. The fallen visual disappears at the end
of its drop. The spent inventory instance is consumed once the replacement
is ready for insertion or the session closes. The keyway uses
a disposable copy. The iron plate and turned bronze cylinder use embedded
diffuse maps. The z74j tool transforms, lock difficulty and wear rates apply.

A teleport, death, loss of the supported camera mode or displacement beyond
the `iMaxActivateDist` distance from the starting position interrupts the attempt. Loading an in-progress
attempt restores the prior hand and view and disposes of the scene objects.
[Native results and remaining checks](../KNOWN_ISSUES.md#lockpicking-camera-and-hands--2026-11-03).

### Lock appearance by target model — 2026-11-04

DECIDED / IMPLEMENTED. The activated door or container supplies the model used
to choose its lock. An ordinary chest in a Dwemer or Daedric ruin keeps the
forged iron plate and bronze cylinder. The exact model paths in
`balance.security.overhaul.minigame.visuals.styles` cover original game hardware
and selected OAAB Data and Tamriel Data models. Other paths use ordinary iron.

The Dwemer plate is octagonal brass with a graduated bezel and bolted rim.
Its turned drum has three radial notches. The Daedric plate has swept black
metal spines and an oxblood cylinder. A red inlay crosses the bearing at rest
and separates when the cylinder turns. Each of the four parts has its own
diffuse texture. Both assemblies use the existing keyway aperture, tool depth,
rotation axis and remote collision proxy. Door and container records stay in
their original data files. [Native checks](../KNOWN_ISSUES.md#themed-locks--2026-11-04).

## Key Only and magical opening — DECIDED / IMPLEMENTED (2026-09-26)

User clarification: existing **Key Only** is the sole exclusion for ordinary
picking and Knock. Author future protected locks through
`balance.security.overhaul.specialLocks.keyOnlyRecordIds` or
`keyOnlyKeyRecordIds`. Do not infer protection from an attached script, quest,
ordinary key assignment, or lock level above 100. Key Only is not a sixth tier.

Knock uses the same `security_rules.isKeyOnlyLock` and `lockTier` via the new
`resolveLock` object adapter. It only calls `Lockable.unlock` on success:
no activation, trap inspection/disarm, tool wear, Security XP or changes to
ownership/crime. Ordinary picking retains its existing session/minigame rules.
Knock I normal/empowered ceilings I/II; II III/IV; III V with no empowerment.
Mocked regression checks passed; ordinary picking + trap activation + ownership
consequences after magical unlocking still require an in-game regression test
(`UNTESTED`). Existing internal numeric session/debug values remain unchanged;
Knock's gameplay and UI use only the canonical tiers.


## 2026-09-27 — Lock information is independent of trap actions

DECIDED / IMPLEMENTED, gameplay UNTESTED: any locked door/container in contextual interaction range displays its localized lock tier, even with trap actions disabled or no probe/Security root perk. Canonical Key Only uses the existing key-required label. This passive HUD neither displays an action key nor captures controls. Inspection and detected-trap disarm offers require their setting, Security root perk and a usable probe, retaining existing target restrictions. Reuses existing RU/EN strings.

Runtime lock plate/cylinder use baked OSG binaries; editable DAE sources remain. Reason: reproduced COLLADA DOM stream-load failures in OpenMW, despite successful file-path loading. Export preserves the tuned z74j scene transforms, geometry and remote collision proxy, with embedded textures and no absolute user paths. Rebuild/round-trip verification: `python3 tools/build_lock_visuals.py` (macOS OpenMW + clang++). No lock difficulty or tool placement changes.


## 2026-09-27 — Lock diffuse texture export correction

User confirms restored lock geometry; screenshot006 and 20:11 log show missing diffuse textures plus ShaderVisitor unknown texture errors. Root cause: default COLLADA filename importer exports diffuse texture/UV on unit1 with empty unit0. OpenMW recognizes unnamed diffuse on unit0; previous full-scene round-trip did not check shader semantics. Builder now moves TextureModeList, TextureAttributeList and TexCoordArrayList together to unit0, with assertions rejecting unexpected source layout. Both OSGB assets rebuilt; embedded pixels, geometry, materials and collision unchanged. Exact adjusted scene serialization round-trip passes. The user subsequently confirmed the textured lock in gameplay. The 2026-11-03 material pass above uses this exporter.
