# Morrowind Requiem v0.95a — Speechcraft Perks + Magic

This build continues from confirmed v0.94e. Merchant Investment, delayed restock, buyback and Requiem barter gold are retained.

## Speechcraft tree

```
          Silver Tongue (25)
         /
Haggling (5)
         \
          Merchant (50) -> Fencing (100)
```

Leadership and Masquerade are deliberately deferred.

## Silver Tongue

Silver Tongue adds **+15 effective Speechcraft** to Requiem-authored/generated dialogue checks. It does not change base Speechcraft. Its existing opposite-sex barter bonus remains.

## Magic effects

- **Fortify Barter**: magnitude is a direct percentage improvement to prices. It does not affect dialogue checks.
- **Fortify Speech**: magnitude is added to effective Speechcraft in Requiem dialogue checks. It does not affect prices.

Native Fortify Mercantile and Fortify Speechcraft sources are migrated to these effects respectively.

## Moon-and-Star

The ring retains its non-Speech effects and now grants **Fortify Speech +30** instead of the old minor Speechcraft bonus.

At the focused test start:
- base Speechcraft 25
- Silver Tongue: +15 => effective 40
- Moon-and-Star: +30 => effective 70
- +20 Fortify Speech test spell while wearing Moon-and-Star => effective 90

## Native Persuasion limitation

OpenMW 0.51 keeps the Admire/Intimidate/Taunt/Bribe modal inside the engine-owned C++ DialogueWindow and does not expose an event when that modal opens. v0.95a therefore disables its gameplay outcome rather than attempting an unsafe UI overlay/layout hack. The row/modal can still be visible.

Any native persuasion response is rolled back for disposition and grants no Requiem Speechcraft XP. Real social progression is through Requiem dialogue checks.

## Focused runtime test

1. Start a new game / test character. The startup harness should give 5000 gold, Moon-and-Star, Speechcraft 25 and at least 2 perk points.
2. Buy Haggling, then Silver Tongue.
3. Trigger one of the rewritten dialogue barriers. Check log: `Speech base=25 silver=+15 magic=+0 effective=40`.
4. Equip Moon-and-Star and repeat a barrier: expected `magic=+30`, effective 70.
5. Cast `Test: Fortify Speech (+20)` while wearing the ring: expected `magic=+50`, effective 90.
6. At an ordinary NPC merchant, compare a price before/after `Test: Fortify Barter (+20%)`. `PRICE` log should show `barterMagic=20.0%`.
7. If you deliberately use the still-visible native Persuasion modal, its result should log `VANILLA PERSUASION BLOCK` and lasting disposition should not change.

Useful log lines:
- `[Requiem:PureBonusMigration] ... FortifySkill[Mercantile->Barter,Speechcraft->SpeechChecks] ... MoonAndStar=true:...`
- `[Requiem:SpeechcraftTest] READY|v0.95a...`
- `[Requiem:Speechcraft] GATE ... Speech base=... silver=... magic=... effective=...`
- `[Requiem:EconomyTrade] PRICE ... barterMagic=...`
- `[Requiem:Speechcraft] VANILLA PERSUASION BLOCK ...`
