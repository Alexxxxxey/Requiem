Morrowind Requiem v0.84g — Single-Phase Long Run-Step

Goal:
Keep the longer Power Attack lunge, but remove the v0.84f feeling that one
Power Attack visually contains two attacks.

Implementation:
- Step duration returns to v0.84e.
- During that same committed Run step only, locomotion speed is x1.35.
- After the step window, movement becomes zero for the rest of Recovery.
- No extra movement window is appended to Recovery.

Base moving step windows:
H2H 0.25 | Dagger 0.25 | Sword 0.30 | War Axe 0.32 | Mace 0.33
Greatsword 0.34 | Battleaxe 0.36 | Warhammer 0.38 | Staff 0.34 | Spear 0.34

Standing Power and Charge Power are unchanged.

Full build, not a patch.
