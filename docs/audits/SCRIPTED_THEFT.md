# Scripted pickup audit — 2026-11-08

Status: static audit and audit-tool fixtures TESTED / PASS. Follow-up:
the six reviewed passive-script item pairs now use owned pickup, IMPLEMENTED /
focused models TESTED; native quest compatibility UNTESTED. The existing owned
reader Take and chest withdrawals retain their behavior. The subsequent33-profile
museum pickup adapter is also IMPLEMENTED / model TESTED, engine acceptance
UNTESTED. No arbitrary script bypass or dependency edit.
[Runtime contract](../DESIGN/STEALTH.md#six-reviewed-passive-script-pickups--2026-11-08).

## Snapshot and reproducibility

Read the winning records from the current flattened OpenMW profile: Morrowind,
Tribunal, Bloodmoon, Tamriel Data, OAAB Data, Requiem RU/core/Reqtificator,
Sun's Dusk and Robert's Bodies. The ten source filenames and SHA-256 values are
in [manifest.json](scripted_theft/manifest.json). Source files are read-only.

```sh
python3 tools/audit_scripted_theft.py --config '/Users/aleksey/Library/Preferences/openmw/openmw.cfg' --output docs/audits/scripted_theft
python3 tools/test_audit_scripted_theft.py
```

| Static scope | Count |
| --- | ---: |
| Winning item-type records | 15,988 |
| Item records with an attached MWScript | 755 |
| Different attached scripts | 340 |
| Scripted item records with directly placed ownership | 45 |
| Those directly placed references | 146 |
| Magical scroll records | 339 |

Item-type records include unplaced resource and decorative definitions. Direct
placements can be disabled by quest state. The tables also count winning native
inventory holders; leveled resolution, Lua LOAD-created records, runtime spawns,
dynamic ownership and a current save are outside this snapshot. Absence of a
direct placement does not establish that an item is unused.

- [All 755 scripted item records](scripted_theft/items.csv): IDs, current native
  names, item/script winners, script source hashes, features, reference/holder counts.
- [All 340 scripts](scripted_theft/scripts.csv): feature flags and review groups.
- [All 146 protected placements](scripted_theft/protected_references.csv): cell,
  reference and ownership for every directly placed scripted item above.
- [All 35 quest-permission references](scripted_theft/quest_permissions.csv).
- [All 226 scripted container records](scripted_theft/containers.csv) and
  [their 15 protected placements](scripted_theft/container_references.csv).

Classification scans source with strings/comments masked. A candidate is a
review result, never runtime permission or proof of native quest compatibility.
454 item records have no detected activation command/condition; 266 need
activation-owner review, 33 use museum replacements and two mask records are
interactions without pickup. The five protected quest books below are inside
the activation-review group: their eventual reader Take is already owned.

## The 45 protected item records

| Group | Records / placed refs | Current behavior and feasible next step |
| --- | --- | --- |
| Inventory/visibility scripts | 6 / 21 | IMPLEMENTED through the existing owned pickup pipeline with exact item/type/script/source matching; retain native scripts/locals. Native quest acceptance remains UNTESTED. |
| Quest books | 5 / 79 | Preserve scripted initial activation, then use the existing owned reader Take. Their theft transfer is already covered; changing E/F activation would require preserving the quest-specific actions. |
| Museum exhibits | 31 / 31 | IMPLEMENTED: reviewed Lua adapter retains canonical replacement and Torasa's local through the owned receipt/detection owner. Native acceptance UNTESTED; later dialogue punishment remains native. |
| Ash statue | 1 / 13 | DECIDED: retain native theft detection per the user's follow-up; keep its topic/activation script. No adapter planned. |
| Gnisis masks | 2 / 2 | Keep their interaction/refusal semantics; these are not ordinary loot. |

The six reviewed passive items use four scripts:

| Script | Protected record IDs | Observed source behavior |
| --- | --- | --- |
| `legionuniform` | `imperial cuirass_armor`, `imperial_chain_cuirass`, `silver_dukesguard_cuirass` | Maintains Legion-uniform state from native equip/unequip variables. |
| `ordinatoruniform` | `indoril helmet` | Maintains Ordinator-uniform state from equip/unequip. |
| `enablenotice` | `bk_nerevarinenotice` | Shows/hides the official notice according to journal stages. |
| `expelledmg` | `common_ring_01_mge` | Updates the Mages Guild expulsion timer. |

The protected books are `bk_pilgrimspath`, `bk_brownbook426`, `bk_redbook426`,
`bk_yellowbook426` and `bk_alen_note`. Their scripts add journal/map/topic or
political-information actions before opening the reader. Reader page turns and
Take must not rerun those activation actions.

Museum example: the Auriel's Bow display changes `Torasa Aram.aurielbow`, performs
native activation, removes `ebony_bow_auriel_x` and gives `ebony_bow_auriel`.
Treating the display as an ordinary delayed transfer loses that ordering.
The CSV contains the full 31 protected-exhibit IDs and cells.

### Museum script and dialogue source review — 2026-11-08

AUDITED current winning source / native gameplay UNTESTED. Tribunal's original
scripts below remain intact; the approved Lua pickup adapter now vetoes their
default activation and reproduces confirmed replacement through owned receipts.
Its [current contract](../DESIGN/STEALTH.md#museum-exhibit-pickup-replacements--2026-11-08)
supersedes native pickup detection for matching profiles. Tribunal's original
`MuseumScript` is attached to Torasa Aram. It first discovers a carried artifact,
adds its topic and changes its per-artifact local from0 to1. Sale/donation INFO
results set the local to2, remove the real artifact and enable its distinct
museum display; donation also increments MuseumDonations and disposition.

The reviewed display scripts disable their reference below2 and enable it at2.
OnActivate first sets the corresponding Torasa local to3, calls native Activate,
then removes one display ID from the player's bag and adds the ordinary artifact
ID. For example, MuseumAurielBow replaces `ebony_bow_auriel_x` with
`ebony_bow_auriel`. This state records removal independently of witnesses; native
Activate still owns the initial theft check. No source script was changed.

There is also independent scripted recognition in Torasa's artifact dialogue:
local3 plus possession of the ordinary artifact triggers SetPCCrimeLevel with a
fixed per-artifact value, sets Torasa's local PCThief to1 and Goodbye. The current
33 crime branches remain Tribunal-provided; Auriel's Bow uses30000. This sets
the total bounty, rather than adding that amount. Her Greeting1 checks local
PCThief1, refuses the stolen-artifact exchange and closes the conversation.
Changing pickup detection alone would not replace this dialogue punishment.
Museum-owned pickup was subsequently authorized and implemented. Its ordinary
detection changes; the independent dialogue punishment described above does not.

`misc_6th_ash_statue_01` runs `ashstatuetopic`. The two masks are
`misc_vivec_ashmask_01_fake` (`nopickup`, refuses pickup) and
`misc_vivec_ashmask_01` (`shrinegnisisrealmask`, shrine spell/ability interaction).
Current source confirms neither mask calls Activate: noPickUp returns on
activation; shrineGnisisRealMask casts shrine_gnisis_sp on the player and grants
HealingTouch_SP_uniq if unknown. Both intentionally stay non-pickup/native.

## Quest permission variables

There are 35 placed references with an ownership-release global: 19 beds,
14 doors and two chests. None is a directly placed loose item in this snapshot.
The chests are:

| Chest | Cell | Permission global |
| --- | --- | --- |
| `com_chest_01_elmussa` | Caldera, Elmussa Damori's House | `ownershiphhcs` |
| `com_chest_02_jeanne_u` | Vivec, Jeanne: Trader | `bone` |

Their withdrawals already use shared `chest_rules` plus GLOBAL quest permission
through the owned chest UI. Keep that owner. Bed/door access is a separate
interaction contract and is not an item-theft migration target.

## Scripted containers and independent quest detection

Separately, 226 container definitions use 36 scripts. Eleven have directly
placed ownership (15 references): colony barrels/crates, floating containers,
the land-deed chest, Jeanne's chest, Sirilonwe's chest and Nuncius's closet/desk.
Their scripts are preserved during opening. After genuine Container admission,
withdrawals through the owned chest UI retain the existing theft owner.

Examples from the winning source:

- `landdeedchest` observes whether the fake deed is in the box and maintains
  Odral Helvi's replacement flag. `sirilonwechest` similarly tracks a book.
- `nunciusclosetscript` requires the specific key; `nunciusstashscript` sets the
  journal/found-booze state before native opening. Bypassing those activations
  would skip existing quest behavior.
- `jeannechestscript` independently calls Jeanne's native `GetDetected Player`
  within128 units during part of `EB_Bone`. Recognition sets journal stage50
  and forces a greeting. This is a quest proximity check, not the owned theft
  report: changing the withdrawal detector does not replace it. DECIDED by the
  user's follow-up: retain this native quest check; no adapter is planned.
  Russian NPC name: Джинн (Jeanne).

Thus preserving a quest's script and using owned withdrawal detection are
already compatible for many containers, while scripted quest recognition can
remain native. No source script or quest condition is rewritten by this audit.

## What stock OpenMW permits

The supported Lua Activation callback can replace ordinary world pickup.
However, MWScript `Activate` executes synchronously through native activation,
explicitly bypassing Lua to preserve script command order. Returning to the
native script and adding an owned theft afterward cannot suppress the native
crime roll and can cause two consequences.
[OpenMW 0.51 interpreter](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwscript/interpretercontext.cpp#L402-L419).

For the passive candidates, native container insertion retains the item's
script and sets its declared `OnPCAdd` variable. This supports a Requiem-side
bridge using the existing verified `moveInto`/receipt owner, without rewriting
those scripts. This is now implemented for the six reviewed pairs, with native
tests pending. The source-token gate also preserves native activation if a
mod changes/unpublishes one of these scripts; comments/formatting are tolerated.
[Native item-script insertion](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwworld/containerstore.cpp#L379-L428).

Recommended order: validate the implemented four passive script families;
keep ash-statue theft native per the user's decision and quest-book reading on
its covered reader route. The implemented museum replacement still needs native
donation/theft/dialogue tests. Leave unreviewed third-party activators with their current owner.
No blanket whitelist, native-roll rollback or concealment workaround is enabled.

## Magical scroll reading

DECIDED / IMPLEMENTED separately: magical means native Book with `isScroll`
and a nonempty enchantment. Hide world F Read, veto public Book Use reading,
reject forced native Book/Scroll reader admission and exclude it from read marks.
Pickup, transfer, selection and casting keep their current owners. Plain notes
and unenchanted paper scrolls remain readable. All 339 static magical-scroll
records in this snapshot have no attached script and no skill-book reward;
Lua-created matching records use the same runtime policy.
[UI contract](../DESIGN/UI.md#familiar-book-reader-and-owned-take--2026-11-08).
