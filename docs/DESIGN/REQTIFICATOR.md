# Requiem Reqtificator

## Potion and scroll preservation — 2026-11-08

DECIDED / IMPLEMENTED. Extend the same generator to known ALCH/BOOK identities
from the existing potion catalogue/approved aliases, Bug Musk, Skooma,
Sinyaramen/Quarra's exact special overrides, owned scroll
profiles and four retained native movement scrolls. Keep new unmapped IDs native;
`--include-mod` continues to import equipment only. No new numerical balance.

Read independent winning native records, ignore stale Requiem copies as visual
authority, and emit their opaque bytes into the same overlay. Preserve scripts,
flags/unknown data and explicitly changed native model/icon/scroll text.
Compare official-origin art with its original baseline so ordinary records still
receive authored Requiem art. New nonofficial origins keep their supplied art.
The user's follow-up supersedes rename preservation: managed items always use
Requiem names matching their replacement effects. LOAD owns catalogue/alias
names; the native overlay also restores the active RU/EN addon FNAM (or source
baseline when absent) before original-name scroll templates are read. An
external rename alone does not retain a potion alias ID. Unmapped items, skipped
conversions and the four retained native movement scrolls keep their independent
names; unchanged native defaults may still use the active locale's addon name.
Keep deletion records and skip their LOAD writes; respect a BOOK changed into
an ordinary non-scroll. No input plugin is edited. Equipment naming is unchanged.

Effects, prices/weights and selector payloads remain in existing LOAD owners;
Go introduces no second effect serializer/balance table. A separate `consumables`
map in the existing schema1 metadata tells shared `consumable_compat` which
fields to retain from the patched native record. Both LOAD owners honor it.
No metadata retains previous behavior. The native patch must be loaded last
with its generated data root, and the game fully restarted after regeneration.

Customized potion aliases keep their source inventory ID so normalization
cannot erase the preserved art. Existing approved mapping and alias
effect-priority recognition retain their Requiem rules. Scripted aliases and
aliases targeting a scripted/deleted bottle skip conversion. Canonical script
fields survive managed mechanics and appear as review cases; generic quest
semantic compatibility is not asserted. Private poison payloads clear their
script to avoid duplicating a real bottle's quest callbacks. Newly generated
mixtures also clear a visual template's script, without changing that template.
All original cast selection/skill25/payment, brewing and theft owners remain single.

Reports add RU/EN consumable tables, preserved fields, source, keep-ID and
script/deletion/type conflicts. ALCH's repeated binary ENAM effect subrecords
are not ENCH references; dependency analysis handles them accordingly. Missing
optional identities are never invented. Deleted scroll templates may use another
existing scroll as an appearance template for distinct owned profiles; an
unexplained missing template still fails atomic preflight.

TESTED / PASS: Go generator/consumer/report suite,14 focused Lua models,
12 changed Lua syntax targets,242 registrations and all six executable
distributions with source/checksum validation. Current profile regenerated:
1957 native records, including526 potions and129 scrolls; repeat `--check` PASS.
The16 unmapped equipment enchantments are pre-existing review items. Native
appearance/casting/quest acceptance remains UNTESTED.
Naming follow-up in0.2.1: Go full suite, three focused LOAD/normalization Lua
models and two changed test-script syntax checks PASS; six releases rebuilt/
validated and current profile regenerated with repeat `--check` PASS. None of
the651 managed consumables exports a name-preservation flag; the four native
movement scrolls retain their separate naming policy.
[Consumer policy](../../scripts/Requiem/reqtificator_consumable_policy.lua).

## Status and purpose — 2026-10-26

DECIDED / IMPLEMENTED. Lua policy, runtime metadata and generator models are
TESTED; native OpenMW gameplay and visual acceptance are UNTESTED. Material
and effect-strength tuning retain their separate TEST / NOT FINAL status.

The user requests a compatibility generator that combines the installed item
replacers with Requiem balance, imports selected mods' new equipment using
conservative rules, and reports unresolved materials. This supersedes the
proposal to bake all managed item data into the main addon or to rely on a
Lua table alone while native engine consumers still read different values.

Skyrim Requiem's current Mutagen Reqtificator is C#/.NET; its
[project definition](https://github.com/ProbablyManuel/requiem/blob/main/components/mutagen-reqtificator/Reqtificator/Reqtificator.csproj)
declares a Windows/WPF executable. Our generator is an independent Go program
with the pure-Go gopher-lua interpreter embedded. The executable reads the
installed Requiem Lua policy and existing owners instead of implementing a
second numerical balance system in Go. End users do not install Go, Python,
Lua or .NET; Go is needed only to build the distributed executable.

## Intrinsic equipment summaries — 2026-10-26

IMPLEMENTED; policy/output models TESTED; native world acceptance UNTESTED.
`itemWorldSummary.intrinsicItems` declares Volendrung's display-only CE carrier.
The policy adds only its ENAM, preserving winning appearance/scripts/flags and
existing balance. The final equipment-summary LOAD owner creates the inert
zero-cost ENCH. It applies no physical Impact or gameplay magic; those remain
with existing owners. Native source ENCH is not required for this declaration.
Enable the regenerated patch for the link. No base-addon rewrite or binary
rebuild is required. [Display contract](ITEMS.md#complete-equipment-world-summaries--2026-10-26).

## Sources and winning records

The selected OpenMW configuration and its `config=` chain determine active
plugin order and resource directories. Configuration handling includes
relative paths, OpenMW quoted-path escaping, `replace`, `data-local`, supported
user path tokens, include precedence and filename case handling. A plugin is
read from the highest-priority declared directory. Dependencies must already
be loaded. An earlier generated `Requiem_Reqtificator.omwaddon` is excluded
from both input and output dependencies.

### Output dependencies — 2026-10-28

DECIDED / IMPLEMENTED; focused generator models and current-load output checks
are recorded in the changelog; native OpenMW acceptance remains UNTESTED.
The complete input order/hashes remain in the report and mutation checks, but
are no longer copied wholesale into `MAST`. Output roots are the true first and
current native providers of emitted IDs, actual independent/cursed-source/
visual-template/name contributors, and the first/current providers of referenced
ENCH, SCPT and BODY records. SCPT IDs come from SCHD; every repeated ARMO/CLOT
BNAM/CNAM is checked. LOAD-created ENCH declarations retain any required native
source's providers. Recursively include these plugins' declared masters and
serialize the result in original load order with installed filename casing.
The 255-master check applies to this selected set, not to all scanned plugins.

An unrelated plugin, including a script-only `.omwscripts.esp`, is not a master
unless it supplies one of these dependencies. Retained providers' own declared
dependencies are preserved; this does not rewrite or clean source mods' headers.
Ordinary `.omwscripts` are still outside the native master list. A prior dangling
foreign reference stays unchanged; assigned Requiem ENCH links still require the
existing native/verified LOAD-owner validation. Empty native output has no
masters. JSON and RU/EN HTML distinguish output `masters` from full `loadOrder`.

This is not a running-engine configuration API. The generator cannot discover
extra OpenMW command-line overrides or installation-level configuration that
is absent from the selected chain. Supply a complete configuration or explicit
ordered `--source` arguments for such setups. `?local?` and `?global?` are
installation-dependent and require explicit paths; unresolved paths fail with
an explanation rather than silently reading a different setup. These limits
also apply to unusual portable/container installations.

For each W/A/C ID, the last independent record wins. Requiem's existing main,
RU and EN addon alternatives are retained. Their older copies of original
equipment are not used as authoritative appearance; the generator instead
uses the final independent record and writes a patch loaded after Requiem and
the replacers. Requiem-only authored IDs remain available. A winning deleted
record is reported and is not resurrected from an older Requiem copy.

Plain resource replacers continue to work through OpenMW's own resource-path
priority; files are not copied into the generated output. When one independent
plugin already overwrote a previous replacer's appearance, the resulting last
record is the evidence available to the generator. It does not guess an earlier
visual combination the user might have preferred.

## Field ownership

| Data | Owner and generated behavior |
| --- | --- |
| Item model, icon and ARMO/CLOT body-part sequence | Preserve the winning independent record, including subrecord order. |
| Scripts, record header flags and unknown subrecords | Preserve the winning record. No wholesale copy of old Requiem bytes over a replacer. |
| Managed melee speed and reach | Existing exact handling profiles and shared `melee_handling_rules`; serialize only the native fields that still have engine consumers. |
| Armor and clothing objective prices | Existing Lua economy owners and exact approved prices; native transport keeps engine commerce consistent. |
| Logical damage, Armor Rating and ordinary logical mass | Existing gameplay owners; this generator does not blanket-bake them into native fields. |
| Exact native mass exceptions | Skull Crusher's reviewed profile and two Ten Pace Boots identities; preserve their existing native transport values. Logical mass remains with its existing owner. |
| Enchantment assignment/removal | Exact reviewed Lua profiles assign Requiem-owned ENCH IDs or explicitly remove ENAM. |
| Enchantment capacity | Lua only, through the existing common capacity accessor; never change native capacity bytes. |
| Display names | Retain reviewed RU/EN labels from the active Requiem addon where the external name still equals its source baseline; preserve independently renamed winning items. Raw native name bytes and their installed encoding are retained. |

Native item data is transport for consumers that still read records, not a
second balance source. The generator must not normalize unrelated durability,
directional damage, physical flags or other fields merely because they share
a native numeric subrecord with a managed value.

Ten cursed-Daedra authored IDs use the existing exact source mapping. They
retain their own identity and curse logic, but obtain current ordinary source
appearance rather than frozen visuals from the old cursed clone. This does
not grant enchanting, learning, crafting or improvement permission. Sanguine's
bow retains the explicitly approved steel-longbow substitution, using that
template's winning model and icon, including its installed replacer.

## Enchantment scope and incomplete conversions

The exporter reads the current staff, bow, melee, projectile, Sanguine, worn
apparel/armor and channel-item families. Existing ENCH identities that LOAD
already rewrites to Requiem effects remain explicitly owned; ownership does
not require a new private ID or duplicate effect definition.

The present generator does **not** claim that every original enchantment was
removed. An item without an exact reviewed assignment/removal retains its
winning ENAM and appears in `unmappedEnchantments`. The observed full current
load produces 16 such records: eleven museum weapon/ring copies and five older
items (`akatosh's ring`, `slippers_of_doom`, `artifact_blood_ring`,
`artifact_soul_ring`, `artifact_heart_ring`). Their conversion requires a
separate explicit profile review. Clearing them without replacements would
silently remove existing effects and is not the implemented policy.

An assigned ENCH target must exist natively or be declared by an active,
verified Requiem LOAD owner using its existing shared profiles. Private ENCHs
are commonly created during LOAD and need not be present in the addon itself.
The exact contract includes the owner path, whether it creates a record and
any required original native ENCH. Conditional existing-record rewrites cannot
promise to create a missing source. The installed `Requiem.omwscripts` and LOAD
source hashes are verified; ordinary config mode requires its active script
manifest. Explicit ordered-source mode uses the installed manifest contract.
A broken private link is an error. A changed authored native subtype is reported/skipped rather than
receiving another slot's former policy. Technical Bound templates and the
werewolf body remain outside ordinary world-equipment normalization.

## New equipment from other mods

Official reviewed items, exact approved craft-gap imports and existing
Requiem-authored identities always use their authored rules. Other equipment
is imported only for explicitly selected first-defining plugins through
`--include-mod`; merely having TD/OAAB installed does not import their entire
equipment libraries. A selected mod overriding a library item does not change
that item's first-defining plugin or implicitly enlarge this scope.

Material/construction priorities are:

1. An exact reviewed item or exact-ID compatibility rule, optionally constrained
   to the first-defining plugin.
2. An exact model match after case/slash normalization, with the same record
   kind and native subtype. All matching reviewed references must agree on
   material, class and construction/handling metadata.
3. Conservative Basic behavior with `materialState='unknown'` and an explicit
   unresolved-material report.

Names, ID substrings, high damage or price do not identify a material. A shared
model with conflicting reference metadata is ambiguous and remains unresolved.
Classification evidence is retained in the generated metadata/report.

For unresolved weapons, the existing Basic combat tier and generic existing
native-type handling profile apply. Unknown armor retains winning native
Armor Rating, weight and value. Unknown capacity also remains native. A newly
classified material can use the existing central material-capacity values;
ammunition/throwing/forbidden-recipient rules remain separate. No new numerical
balance ladder is introduced by this generator.

Generated rows do not automatically grant support, crafting, improvement or
disenchantment/source-learning permissions. They carry exact IDs and native
subtypes, and runtime validates those identities before applying the optional
metadata. Existing authored metadata takes precedence over generated rows.

## Outputs and operation

Default output is `Requiem/generated/Reqtificator/`:

| Output | Status | Purpose |
| --- | --- | --- |
| `Requiem_Reqtificator.omwaddon` | IMPLEMENTED | Final native item transport, loaded last. |
| `scripts/Requiem/reqtificator_generated.lua` | IMPLEMENTED | Optional exact runtime metadata for imported items. |
| `report.json` | IMPLEMENTED | Input hashes/order, actual output masters, changed/skipped items, unresolved materials and unreviewed enchantments. |
| `report.html` | IMPLEMENTED | Localized readable report of the same observations; not a separate balance source. |

Add the generated directory to OpenMW's `data` paths and load its addon after
all plugins that change managed equipment. Successful generation prints the
required configuration lines. Re-run after changing mods, load order or
Requiem's managed policy. A full restart reloads the generated runtime table.
The generator does not edit source mods or OpenMW's configuration.

Display-name generation is narrower than numerical balance: existing localized
native labels remain the presentation source. Changing Lua `nativeDisplayNames`
alone requires the existing developer native-name builder; the generator does
not re-encode labels or claim that all native presentation data is Lua-owned.

`--dry-run` validates without writing outputs; `--check` compares an existing
output with the freshly calculated result. Plugin, Lua/LOAD and configuration
hashes are checked again before output. Stable IDs, sorted serialization and exclusion of the old patch
make repeated generation deterministic. Native field bounds, record shapes,
supported TES3 1.0/1.2/1.3 headers and master ordering are validated. Failure must not be
reported as successful generation.

Output uses a dedicated ownership-marked directory, a writer lock and a staged
directory replacement. A failed stage leaves the complete previous result in
place. Arbitrary nonempty directories, extra user files and output symlinks
are rejected rather than overwritten. Source plugins remain outside this
managed output set; a successful `--check` does not write either source or
output files.

The current full-load baseline generates 1302 native patch records with no
new-mod import selected and preserves/reports 16 unreviewed enchantments.
These are observations for that load order, not fixed expected counts for every
installation. Capacities are absent from native writes.

## Distribution, saves and verification

Distribution targets are Windows, Linux and macOS, each for amd64 and arm64,
with CGO disabled and launchers/dependency licenses/checksums included. Host
macOS arm64 execution/model checks are TESTED. Cross-builds validate compilation
for the other targets; native launches on those systems and OpenMW gameplay
remain UNTESTED. Distribution is not a guarantee about untested platform GUI,
security prompts or mod-manager launch arrangements.

The patch/runtime table are rebuilt for the current installed load order.
Current implementation save/load ownership remains required; no old-save
migration, historical profile import or compatibility fallback is introduced.
Existing crafted/tempered/coated origins retain their current-save owners.

Focused models exercise actual installed Lua policy, winning replacers loaded
after stale Requiem records, scripts/body parts/opaque bytes/flags, private and
removed enchantments, unchanged native capacity, changed-slot protection,
deleted winning records, unknown and exact-model classified imports, library
scope, source mutation, deterministic reruns, actual command generation and
`--check`. Native gameplay acceptance must separately cover original/imported
equipment, player/NPC attacks, commerce, worn/strike/channel effects, charge,
current save/load and representative mesh/icon/body-part replacers.

Implementation references: [standalone source](../../tools/reqtificator/),
[Lua policy](../../scripts/Requiem/reqtificator_policy.lua),
[runtime metadata validator](../../scripts/Requiem/reqtificator_metadata.lua),
[user/build instructions](../../tools/reqtificator/README.md).
