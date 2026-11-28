Morrowind Requiem v0.94c - NATIVE MERCHANT INVESTMENT TOPIC

Merchant investment no longer uses any custom Lua button/overlay.

Flow:
1. Buy Haggling -> Silver Tongue -> Merchant.
2. Talk to an eligible goods merchant (for example Uulernil / a Smith).
3. Native topic "Инвестиция" / "Investment" appears in the normal Dialogue topic list.
4. Open it and choose the native dialogue choice to invest 500 drakes.
5. Merchant permanently gains +500 barter gold and the topic disappears for that merchant.
6. Trade opened afterwards must show the increased gold immediately.

Eligibility:
- YES: Smiths, Traders, Pawnbrokers, Booksellers, Clothiers, Alchemists, Apothecaries, goods-selling Enchanters, and comparable real goods shops.
- NO: Publicans/innkeepers, Healers, Priests, Savants, Wise Women, thieves/assassins, travel-only/service NPCs.
- Unknown custom classes may qualify when they expose strong goods categories.
- forcedEligible / forcedExcluded overrides are in balance_config.lua.

Backend is unchanged from v0.94a: once per NPC, cost 500, permanent +500, Requiem 24h gold reset, creature merchants native.

Expected debug:
[Requiem:EconomyTrade] INVEST_TOPIC_KNOWN|...
[Requiem:EconomyTrade] INVEST_PERK_BRIDGE|owned=true
[Requiem:Restock] INVEST_TOPIC|SET|merchant=...|visible=1|...
[Requiem:EconomyTrade] INVEST_REQUEST|...|source=native-dialogue-topic
[Requiem:Restock] INVEST|...
[Requiem:EconomyTrade] INVEST_RESULT|...|result=success|...
