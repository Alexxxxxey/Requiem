# CHAT HANDOFF — Mystic Dodge teleport revision

- Commit: base3c597cd, uncommitted alongside prior work.
- Goal: require Adept, turn Mystic Dodge into a slightly longer reachable teleport, add common arrival particles.
- Decisions: user's new instruction overrides prior non-teleport rule. Requires Mysticism50 + Adept with graph line; no Evasion. Same explicit mode/input; no automatic fallback. Fixed25Magicka/2s unchanged.
- Implementation: movement.lua queues Mystic intent; player-only onFrame resolves movement-axis destination then sends shared teleport_local_global request. Shared teleport_safety.directed is now used by ordinary Directed and Mystic. Global reject refunds once; accepted result grants existing physical .16s iframe, no movement burst. Physical route unchanged.
- Distance/config: mysticDodgeDistanceMultiplier1.30 × unarmored walk target × playerRunSpeedMultiplier × dodge speedMultiplier × durationSeconds; mysticDodgeMinDistance40. TEST values. Shared arrivalVfx effectId recall, timeout2s, tolerance16units.
- VFX: teleport_destination.move emits arrival; teleport_arrival_player waits for observed destination before one-shot native Mysticism hit. Covers both Random/Directed forms, Recall, Almsivi/Divine, Mystic. Mark and unrelated vanilla transport unchanged. No new assets.
- Files: scripts/Requiem/perk_framework_integration.lua; balance_config.lua; movement.lua; mystic_dodge_destination.lua (new); mystic_dodge_global.lua (new); teleport_safety.lua; aimed_teleport_player.lua; teleport_destination.lua; teleport_arrival_player.lua (new); Requiem.omwscripts; l10n/Requiem/ru.yaml and en.yaml; tools/test_mystic_dodge.lua; test_mysticism_perks.lua; test_spatial_teleport.lua; test_teleport_arrival.lua (new); docs/CURRENT_WORK.md; CHANGELOG_DEV.md; DESIGN/MYSTICISM.md; DESIGN/MOVEMENT.md; this handoff.
- Migration: none. Mode and cooldown persistence unchanged; transient pending requests cleared on load. Payment/global execution is not a save-replayed transaction during its brief in-flight interval.
- Tests: actual destination geometry fixtures, shared spatial suite, mode/payment/global rejection/refund/duplicate result and saved cooldown fixtures, Adept graph, arrival one-shot/wait/timeout/load checks pass. Gameplay UNTESTED.
- Known limits: sampled navmesh may miss a valid nearby point; failed destination is free. Engine acceptance precedes measured arrival. Native geometry/VFX and practical distance need live testing.
- Open questions: final distance multiplier after player feedback.
- Next: restart, buy Adept then Mystic Dodge, test heavy armor directions/near walls/closed doors/disconnected platforms; compare distance and check particles after all teleport types in both views.
