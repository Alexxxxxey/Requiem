Requiem v0.96h test

Automatic startup test:
1. A duplicate Kunthar NPC appears ~1800 units ahead.
2. Approach until WARNING. He should stop, take a weapon stance, face you and show: "Я тебя предупреждаю. Уходи."
3. Stay outside 450 units and do not retreat. Near the middle of the grace timer he should show: "Последнее предупреждение!"
4. Keep ignoring him: after the grace period he should enter real engine Combat.
5. Alternative: retreat after the first warning. WARNING should release and no Combat should start.
6. Alternative: enter <=450 units or hit him: Combat should start immediately.

The original v0.96g territorial code remains in stealth_observer.lua; only the dedicated test profile changed to aggressive.
