Morrowind Requiem v0.96z74ad — Security test cleanup

Security gameplay is unchanged from v0.96z74ac.
Removed/disabled development-only Security test infrastructure:
- no Security startup arena
- no automatic Security skill/perk setup
- no automatic lockpick/probe/key test grants
- no Security test bootstrap scripts in Requiem.omwscripts
- no Security test checklist/arena-note files
- Security debug logging disabled for normal play

Retained final Security balance/mechanics:
- pressure grace: 0.35 s
- continuous strain by tier: 9 / 12.5 / 16 / 21 / 28
- widened partial-turn feedback
- explicit Key Only policy
- Lock >100 saturates to Master
- hidden trap detection/disarm and lock-first trap behavior
- success/cancel exit animations
