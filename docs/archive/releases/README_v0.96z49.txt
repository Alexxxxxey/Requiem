# v0.96z49 — Hidden Traps safe inspection animation

Regression fix based on the stable v0.96z47 hidden-trap build.

- Removes z48 `playQueued("pickprobe")`; queued animations are exclusive and could interfere with movement and the next native probe action.
- Inspection now uses one-shot `playBlended` for the **upper body only**, at normal Weapon priority. Lower-body movement remains under the native character controller.
- Adds an explicit **release gate**: after the first inspection, Requiem keeps `NoAttack` until the physical Use button is released. A newly revealed trap therefore cannot fall through to native disarm in the same held press.
- On the next fresh press for a detected trap, any leftover visual inspection blend is cancelled once, then OpenMW receives the native probe action unchanged.
- Probe durability and verified native-trap virtualization are unchanged from v0.96z47.
- z48 recovery: init/load cancels only an active `pickprobe` group, never the whole animation queue.

Expected test flow:
1. Safe object: first use -> animation + “no trap”; movement remains available.
2. Hidden trap: first use -> animation + detection; release Use.
3. Second press -> native OpenMW disarm attempt and its normal animation/result.
