Morrowind Requiem v0.96z71k

- DAE lock retained unchanged (lock_plate.dae + lock_rotor.dae).
- Pick visual reworked to match Skyrim-Inspired Lockpicking 58747 architecture.
- The actual selected Lockpick item is split from a stack if needed, scaled, and teleported in front of the camera.
- No pick Activator and no converted pick DAE are created.
- Native models, textures, Skeleton Key, all ordinary pick grades, and user model replacers therefore work automatically.
- A surviving pick is moved back into inventory on success/cancel/close.
- If the selected pick was explicitly equipped before the minigame, it is re-equipped after return.
- Broken picks are removed normally and the replacement real item becomes the next visual.
- z71i safe DAE-lock collision, settled anchor, durability and success hold are retained.
