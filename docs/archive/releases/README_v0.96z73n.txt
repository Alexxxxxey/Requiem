Morrowind Requiem v0.96z73n

Lockpick catalogue audit / deterministic auto-selection pass.
Traps and probes are not changed.

Actual loaded Lockpick records seen in the current Morrowind + Tribunal +
Bloodmoon + Tamriel Data + OAAB load order:

Tier 1
- pick_apprentice_01       quality 1.00, condition 25

Tier 2
- pick_journeyman_01       quality 1.10, condition 25
- t_com_thief_fork01       quality 1.15, condition 25

Tier 3
- pick_master              quality 1.30, condition 25

Tier 4
- pick_grandmaster         quality 1.40, condition 25

Tier 5
- pick_secretmaster        quality 1.50, condition 25

Artifact
- skeleton_key             quality 5.00, condition 50
  Treated as tier 5 for access, with its existing special priority and
  quality-based durability advantage.

Conclusion:
The existing thresholds {1.00, 1.10, 1.30, 1.40, 1.50} already match the
actual five-grade ordinary lockpick progression exactly. No rebalance of
thresholds is needed.

z73n change:
Automatic normal-pick fallback is now deterministic inside a tier:
1) lowest sufficient tier,
2) lowest quality inside that tier,
3) higher remaining condition if quality is equal.

This means a fresh Journeyman pick (1.10) is preferred over the slightly
stronger Tamriel Data Thief's Lockpick Fork (1.15) for tier-2 locks, preserving
the better variant. Explicitly equipping the fork still makes it authoritative.

The debug bootstrap now prints LOCKPICK AUDIT SUMMARY with counts per tier and
flags any future loaded ordinary lockpick that falls below tier 1.

No lock visuals, UI, XP, pressure balance, Skeleton Key behavior, trap logic,
or probe logic changed.
