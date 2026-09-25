Morrowind Requiem v0.96z73l

Lockpick mistake-pressure rebalance.

Goal:
Make the first moment of a wrong lock angle forgiving, but make continued
pressure after the warning much more dangerous.

Changes:
- strain grace: 0.20s -> 0.60s
- raw post-grace damage x4:
  Novice      2.5 -> 10.0 condition/s
  Apprentice  3.5 -> 14.0 condition/s
  Adept       4.5 -> 18.0 condition/s
  Expert      6.0 -> 24.0 condition/s
  Master      8.0 -> 32.0 condition/s
- native lockpick quality still divides damage exactly as before
- Skeleton Key still benefits from quality 5.0
- Security still changes sweet-spot width only, not durability
- no damage is retroactively charged for the 0.60s grace window
- UI, help dialog, controls, lock visuals and success wear are unchanged

Expected feel:
A quick blocked click is safe. The player has enough time to hear/see the
rattle and release. If the player keeps forcing the wrong angle beyond the
warning window, durability drops rapidly.
