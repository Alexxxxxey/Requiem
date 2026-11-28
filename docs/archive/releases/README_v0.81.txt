Morrowind Requiem v0.81 — POWER ATTACK AUTO RELEASE

TEST:
- Startup Lua bootstrap automatically equips Steel Longsword.
- Tap attack before 0.35 s: Normal Attack.
- Hold attack to 0.35 s: the fully wound Power Attack must fire automatically.
- Keep the physical attack binding held after auto-fire: no second attack should begin.
- Release the physical attack binding: latch clears; next press can attack again.
- Power Attack still forces walk from the threshold through strike+recovery.

Expected log markers:
[Requiem:PowerAttackAuto] FIRE
[Requiem:PowerAttackAuto] LATCH RELEASE
[Requiem:PowerAttackMove] LOCK
[Requiem:AttackTempo:RELEASE] POWER
[Requiem:PowerAttackMove] RELEASE
