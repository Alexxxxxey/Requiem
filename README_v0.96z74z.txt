Morrowind Requiem v0.96z74z — LOCK-FIRST TRAPS + 0.55s GRACE

Security interaction order finalized for testing:
- Probe attack that successfully detects a trap immediately starts the existing lockpick-based disarm minigame.
- Merely detecting a trap never makes normal activation safe.
- If an object is both locked and trapped, normal activation goes to the lock first. The lock can be picked safely; the trap stays armed.
- Successful lockpicking only unlocks the object. It does not open/activate it.
- A later activation of the now-unlocked trapped object opens it normally and the native trap fires, whether or not the trap was detected.
- Disarming is initiated only through Probe use.
- Wrong-angle fully safe pressure grace reduced from 0.65s to 0.55s. Brief taps inside the grace remain zero-wear.
- z74x wider partial-turn feedback retained unchanged.
