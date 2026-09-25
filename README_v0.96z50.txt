# v0.96z50 — Deterministic Security vertical slice

Built on the confirmed-working v0.96z49 hidden-trap implementation.

## Lockpicking overhaul (testable now)

- Numeric OpenMW/Morrowind `lockLevel` stays untouched for content compatibility.
- Requiem maps it to five gameplay tiers:
  - 1–20: Novice
  - 21–40: Apprentice
  - 41–60: Adept
  - 61–80: Expert
  - 81–100: Master
- Locks above 100 are temporarily treated as special/key-only until the runtime audit shows how the load order uses them.
- Native random lockpicking is fully suppressed when a lockpick is equipped and a locked object is targeted.
- No RNG, Agility, Luck, or Fatigue modifier is used.

### Three Security perks

1. **Cheap Tricks** — Security 5 — Novice + Apprentice.
2. **Locksmithing Lore** — Security 45 — Adept + Expert.
3. **Masterly Lockpicking** — Security 90 — Master.

Without Cheap Tricks, lockpicks and probes are unavailable.

### Tool gates

- Novice -> Apprentice tool
- Apprentice -> Journeyman tool
- Adept -> Master tool
- Expert -> Grandmaster tool
- Master -> Secret Master tool

A better tool may open an easier lock, but never bypasses a missing perk.

### Deterministic wear

Every Security point reduces lockpick/probe wear by **0.5%**, with a 50% minimum wear multiplier at Security 100.

Base lock wear for this first balance pass:

- Novice 2
- Apprentice 3
- Adept 5
- Expert 7
- Master 10

Formula: `wear = baseWear × max(0.50, 1 - Security × 0.005)`.

A successful deterministic lockpick use awards the normal OpenMW `Security_PickLock` skill-use event so Requiem's skill progression remains the authority.

## Hidden traps

The stable v0.96z49 trap virtualization / two-press inspection flow remains intact.

Changes in z50:
- probe use requires **Cheap Tricks**;
- first inspection wear now follows the same `-0.5% per Security point` rule;
- trap spell `cost` is logged whenever a hidden trap is virtualized.

The second press still delegates actual trap disarming to native OpenMW in this build. This is deliberate: the log audit will tell us the real trap-spell-cost distribution in Morrowind + expansions + TD/OAAB before we assign the five trap difficulty tiers.

## Test bootstrap

Enabled for this test build:
- Security is set to 100 after startup so all three perks are purchasable (they are **not** auto-purchased);
- at least 8 Requiem perk points are available;
- representative lockpicks and probes for all five quality thresholds are granted automatically;
- every loaded Lockpick/Probe record is logged as `TOOL AUDIT` with quality/maxCondition/tier.

Recommended test order:
1. Before buying Cheap Tricks, try any lock/probe: it must be blocked.
2. Buy Cheap Tricks. Test Novice/Apprentice with low/high tools.
3. Buy Locksmithing Lore. Test Adept/Expert.
4. Buy Masterly Lockpicking. Test Master.
5. Verify one click opens an allowed lock and subtracts fractional condition exactly once.
6. Use probes on safe/trapped containers and verify the z49 animation/release behavior still works.
7. Send the resulting `openmw.log`; `TOOL AUDIT`, `ATTEMPT/OPENED`, and `trapSpellCost` lines are the important parts.

### UI note

This build implements the five gameplay tiers and displays their names in Requiem result/block messages. Replacing the native OpenMW tooltip's raw numeric "Lock Level" row everywhere is a separate UI pass and is not claimed complete in z50.
