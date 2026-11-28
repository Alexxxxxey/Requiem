# CHAT HANDOFF — Bound weapon equip / summon modes

2026-09-27. IMPLEMENTED / gameplay UNTESTED.

- Commit: no new commit; base3c597cd. Existing dirty work retained.
- Goal: fix old equipped-but-sheathed weapon being drawn after Bound Weapon cast; make creature summon modes consistent with Scamp; formalize prepared-only policy.
- Decisions: all18 implemented creature summons allow Quick normal and prepared empowered (existing perk). Preserve per-spell preparation/cost/duration. A release spell that forbids Quick also forbids empowered gameplay and uses native two-handed animation for normal prepared casting. Channels are exempt and retain their routes.
- Implementation: bound_weapons.lua queues equipment but waits for observed exact bound object in CarriedRight before drawing. Retries displaced equipment during bounded confirmation/stance guard, preserving unrelated slots/ammo; timeout or expiry cleans temporary gear/marker. Removes same-callback equipment→stance race. Does not indefinitely lock equipment. Added EQUIP REQUEST/CONFIRMED/RETRY logs. Actual game cause not proven from logs (no usable matching lines in current log); code-level ordering hazard reproduced in deferred-equipment mock.
- Policy: spell_cast_profiles.empoweredDefinition centrally rejects prepared-only release empowerment. cast_animation.resolve selects native for preparedNormal+Quick-disabled, separately from effect/cost mode. Player now passes full profile to existing animation interface; NPC already does. Summon preview and Knock tooltip use the shared permission gate.
- Files: scripts/Requiem/bound_weapons.lua, balance_config.lua, spell_cast_profiles.lua, cast_animation.lua, channel_animation_player.lua, casting_controller_player.lua, conjuration.lua, magic_window_extender_integration.lua; tools/test_bound_weapon_equip.lua (new), test_prepared_animation.lua. Docs: AGENTS.md, CURRENT_WORK, CHANGELOG_DEV, DECISIONS, DESIGN/CONJURATION, DESIGN/CASTING_ANIMATIONS, DESIGN/CAST_ANIMATION_AUDIT, previous casting handoff and this handoff.
- Config: Quick enabled for Ogrim, Bonelord, Lich, Golden Saint, Dark Seducer; also aligned unimplemented Dremora Lord profile, without implementing or granting it. New technical magic.conjuration.boundWeaponEquip values: confirmationTimeoutSeconds1.0, stanceGuardSeconds0.35 (previous guard duration), retrySeconds0.05. No numerical spell balance changes.
- Resulting Bound Weapon route: Quick remains unavailable, empowerment remains unavailable, normal prepared animation now native spellcast target segment with READY freeze/resume. Bound Armor/Shield retain Quick-enabled normal OSSC behavior. All creature summons have matching mode permissions, not identical preparation durations.
- Migration/save: none; restart OpenMW. Existing generated bound records/cleanup preserved,56spell cumulative starter retained, no external mods/assets changed.
- Tests: actual bound lifecycle mocked with deferred slot update: old weapon not drawn, exact new instance confirmed, competing restoration corrected, ammo/shield preserved, normal sheath/timeout/expiry cleanup. Actual prepared player/NPC tests pass including new native normal Bound route; all18summon permissions and future contradictory profile gate tested. Knock/LOAD/bootstrap, concentration and Flight compatibility regressions pass;306Lua parse and diff checks pass. No real game test; do not label TESTED.
- Known issues: still needs gameplay confirmation with actual equipment/animation timing; bounded repair deliberately does not fight subsequent intentional equipment changes forever. Other pre-existing engine/animation limitations unchanged.
- Open questions: none for design; awaiting visual/equipment acceptance.
- Next: equip ordinary weapon, sheath, ready magic, cast Bound Weapon; check new weapon is drawn in first/third person. Repeat ranged summon with ammo and replacement bound spell. Then Quick-cast Golden Saint/Lich and compare normal/empowered prepared variants; check normal costs and mastery gating remain correct.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.

### CHAT HANDOFF — Bound Weapon animation follow-up

- Commit: none; base3c597cd.
- Goal: restore original weapon-materialization animation while forbidding Quick for weapons only.
- Decision/implementation: explicit preparedOnlyAnimationProfile override on all12Bound Weapon profiles; shared resolver uses eqcastr for normal prepared casting. No gameplay empowerment, no Quick. Armor/Shield unchanged.
- Files: cast_animation.lua, balance_config.lua, test_prepared_animation.lua; AGENTS, CURRENT_WORK, CHANGELOG_DEV, DECISIONS, DESIGN/CONJURATION, CASTING_ANIMATIONS, CAST_ANIMATION_AUDIT and this handoff.
- Config: preparedOnlyAnimationProfile='boundWeapon'; numeric balance unchanged.
- Save: no migration; restart. Equipment-confirmation fix retained.
- Tests: prepared timeline/controller and12weapon profile checks, armor/shield permissions, bound equip regression,306Lua parse/diff passed. Game UNTESTED.
- Known issues: actual visual appearance/hand materialization timing still needs game confirmation.
- Open questions: none.
- Next: cast Bound Weapon after ordinary weapon was equipped but sheathed; verify original directed animation, new weapon appears, Quick refused. Confirm Bound Armor/Shield still allow Quick.
