Morrowind Requiem v0.94a - MERCHANT INVESTMENT + BARTER GOLD

Recommended test setup:
- Keep standalone Delayed Restock disabled. Requiem remains the stock authority.
- New game is the cleanest test, but v0.93c save state migrates lazily.
- Startup bootstrap ensures Speechcraft 100, at least 4 Requiem perk points, and enough gold.

Test Merchant investment:
1) Buy Haggling -> Silver Tongue -> Merchant.
2) Open trade with an ordinary NPC merchant such as Uulernil.
3) A bottom-center button should appear:
   "Invest 500 drakes -> +500 merchant gold" (localized in RU).
4) Click it once.
5) Player loses exactly 500 gold.
6) Merchant current barter gold immediately rises by 500.
7) The button disappears for this merchant and does not return after reopening or save/load.
8) Other ordinary NPC merchants can still be invested in separately.
9) Creature merchants never show the button.

Gold reset test:
1) Note the merchant's post-investment target = native baseGold + 500.
2) Complete a barter that changes the merchant's current gold.
3) Reopen before 24 game-hours: the changed current value must remain.
4) Reopen after 24+ game-hours: gold must reset exactly to baseGold + 500.
5) Save/load after investing: the +500 target must remain permanent.

Expected log family:
[Requiem:Restock] GOLD_CAPTURE|...
[Requiem:EconomyTrade] GOLD_TOUCH|...
[Requiem:EconomyTrade] INVEST_UI_SHOW|...
[Requiem:EconomyTrade] INVEST_REQUEST|...
[Requiem:Restock] INVEST|...|cost=500|bonus=500|...
[Requiem:EconomyTrade] INVEST_RESULT|...|result=success|...
[Requiem:Restock] GOLD_TRANSACTION|...|resetInHours=24.00
[Requiem:Restock] GOLD_RESET|...|target=<base+500>|...
