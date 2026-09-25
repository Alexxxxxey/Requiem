Morrowind Requiem v0.96z75a — PERK-GATED SKILL SCALING (TEST)

Цель этой сборки: привести физические/воровские навыки к общему правилу — уровень навыка сам по себе не даёт скрытый gameplay-бонус; конкретный перк открывает конкретное применение навыка.

ИЗМЕНЕНИЯ
1. One-Handed — Weapon Mastery:
   - существующие +20% физического урона и -50% влияния веса оружия сохранены;
   - перк теперь включает снижение расхода Fatigue обычных атак от уровня One-Handed;
   - -0.75% за пункт навыка, максимум -75% при навыке 100;
   - Power Attack этим skill-scaling не удешевляется.

2. Two-Handed — Great Weapon Mastery:
   - аналогично One-Handed: -0.75% Fatigue обычной атаки за пункт Two-Handed, максимум -75% при 100;
   - Power Attack не получает этот skill-scaling.

3. Block — Improved Blocking:
   - существующие +25% эффективности блока сохранены;
   - после перка каждый пункт Block дополнительно повышает эффективность Guard на 0.3%;
   - максимум +30% от skill при Block 100.

4. Evasion — Agility:
   - скрытый skill-компонент Impact Resistance больше не работает без Agility;
   - Agility включает вклад Evasion в устойчивость к stagger/knockdown;
   - при Evasion 100 и полном Light-комплекте skill-компонент достигает 6.6 п.п.
   - физический вклад самой брони (coverage/mass) остаётся независимо от навыка и перка.

5. Armor — Conditioning:
   - скрытый skill-компонент Impact Resistance больше не работает без Conditioning;
   - Conditioning включает вклад Armor в устойчивость к stagger/knockdown;
   - при Armor 100: до 13.4 п.п. для полного Medium-комплекта и 20.0 п.п. для полного Heavy-комплекта;
   - физический вклад самой брони (coverage/mass) остаётся независимо от навыка и перка.

6. Speechcraft — Silver Tongue:
   - без Silver Tongue базовый Speechcraft больше не усиливает Persuade / Intimidate и не уменьшает стоимость Bribe;
   - Silver Tongue включает использование базового Speechcraft в этих проверках;
   - существующий бонус Silver Tongue +15 effective Speechcraft сохранён;
   - магический Fortify Speech остаётся отдельным явным источником;
   - Haggling и торговые цены не менялись: Haggling по-прежнему отдельно включает влияние Speechcraft на торговлю.

7. Описания перков RU/EN обновлены: все новые skill-scaling эффекты и конкретные числа теперь видны игроку в дереве перков.

ТЕСТОВЫЙ BOOTSTRAP
- выставляет One-Handed / Two-Handed / Block / Armor / Evasion / Speechcraft = 100;
- обеспечивает 12 очков перков;
- выдаёт набор оружия/щитов/брони и золото для проверки;
- после подтверждения этот bootstrap нужно удалить в clean-сборке.

Security остаётся на зафиксированной механике z74ad/z74ac и этой сборкой не изменяется.
