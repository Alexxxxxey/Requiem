# CHAT HANDOFF — Target resource panel, 2026-10-08

- Commit: none.
- Goal: restore HP/MP/Fatigue debug display when attacking targets with ordinary weapons.
- Diagnosis: last game log confirms sword hits against scrib; panel enabled/registered, but only elemental_stream_actor sent the display event. No target HUD exception found in the inspected log.
- Decision/implementation: add read-only physical-contact observer to existing Combat chain, registered last to execute before avoidance. Publish same RequiemTargetResourcesShow event to player; actual resource sampling and stream post-defense triggers remain existing owners.
- Files: scripts/Requiem/combat.lua, target_resources_hit.lua, target_resources_hud.lua; tools/test_target_resources_hit.lua; UI design, changelog and known issues.
- Balance/config: none. No third-party edits or registration changes.
- Saves: no state/migration added; existing HUD cleanup retained.
- Tests: observer and actual HUD Lua models PASS; changed modules parse. Live OpenMW visual test UNTESTED.
- Known limits: native/third-party magic outside existing stream route does not acquire a new HUD trigger. Physical air swings with no victim contact do not acquire targets.
- Open questions: none blocking.
- Next step: restart OpenMW and hit an NPC/creature with sword/bow; confirm all three resources and expiry.
