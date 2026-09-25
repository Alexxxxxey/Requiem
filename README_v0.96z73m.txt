Morrowind Requiem v0.96z73m

Security / lockpicking completion pass (traps and probes intentionally deferred).

1. Deterministic Security XP on successful unlock
   Raw gameplay-use XP by lock tier:
   Novice      1.0
   Apprentice  2.0
   Adept       3.5
   Expert      5.5
   Master      8.0

   XP is awarded only after the object is actually unlocked.
   Failed attempts, cancelled attempts and broken picks give no Security XP.
   Requiem Major/Minor/specialization learning multipliers still apply.
   Native OpenMW Security_PickLock XP is suppressed to prevent double awards.

2. Security perk text corrected
   Cheap Tricks no longer claims that Security reduces lockpick wear.
   It now explains the real mechanic: higher Security widens the correct
   lockpick-position window. Probe/trap design is left untouched for later.

3. Audio cleanup
   s4.wav was removed from the pick-movement rotation because its long duration
   could suppress subsequent movement sounds. s1/s2/s3 remain.

4. Test bootstrap
   Security starts at 90 instead of 100 in the debug test setup. This still
   satisfies all three perk requirements, but now successful Master locks can
   visibly advance Security for XP testing.

5. Existing z73l pressure balance retained
   0.60s free reaction window, then x4 post-grace strain damage.
   Lock visuals, UI, one-time help and Skeleton Key quality behavior unchanged.
