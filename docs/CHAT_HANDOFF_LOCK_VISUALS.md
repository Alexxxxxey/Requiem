# CHAT HANDOFF — Lock visuals and contextual HUD

- Commit: no new commit; base `3c597cd`. Preserve pre-existing dirty work.
- Goal: restore invisible minigame lock; always show locked target tier while retaining gated trap actions.
- Design decisions: lock information is unconditional within existing interaction range; action requires setting + root perk + usable probe. Key Only remains solely existing canonical rule.
- Implementation: fresh log 2026-09-27 20:00:36 shows both DAE models fail COLLADA DOM conversion. Config and runtime fallback now use baked OSGB assets. Original source DAEs, camera/tool transforms and remote Collision proxy retained. Textures embedded without machine paths. Passive lock-info reuses context HUD and releases controls; no fake action key.
- Important files changed: scripts/Requiem/{balance_config.lua,security_lockpicking_global.lua,context_actions_player.lua,context_ui.lua}; meshes/Requiem/security/{lock_plate.osgb,lock_cylinder_safe.osgb}; tools/{build_lock_visuals.py,test_lock_context.lua}; docs/{CURRENT_WORK.md,CHANGELOG_DEV.md,DESIGN/PICKPOCKET_AND_LOCKPICKING.md,CHAT_HANDOFF_LOCK_VISUALS.md}.
- Balance/config values changed: only plateModel/cylinderModel asset paths; no numerical balance changes.
- Migration/save compatibility: no migration; restart OpenMW to reload scripts/models; temporary scene remains nonpersistent.
- Test status: IMPLEMENTED / gameplay UNTESTED. Both exported assets load through installed OSG and round-trip to identical full scene serialization. Context matrix covers settings/perk/probe, detected/unknown trap, locked/unlocked, known-safe, disabled context actions, passive controls/layout. Knock regression and Lua syntax checks pass.
- Known issues: game rendering of replacement assets is not yet confirmed; old removal-deferred diagnostics retry successfully and were not changed.
- Open questions: none on design; needs actual visual confirmation.
- Recommended next step: restart game, enter lockpicking in both camera modes; verify circular plate/cylinder, tool alignment and exit/re-entry. Hover locked/unlocked door/container with trap setting on/off, with/without probe/perk; confirm tier always visible for locked targets, action only when eligible. Check fresh log for absence of model load failures.


## CHAT HANDOFF — texture follow-up

- Commit: no new commit; base 3c597cd.
- Goal: restore missing textures on now-visible lock.
- Design decisions: none; preserve original appearance.
- Implementation: COLLADA export placed diffuse/UV on unit1; OpenMW logged unknown texture. Remap sole texture stage and UVs together to unit0 in builder; rebuilt both assets.
- Important files changed: tools/build_lock_visuals.py; meshes/Requiem/security/lock_plate.osgb and lock_cylinder_safe.osgb; CURRENT_WORK, CHANGELOG_DEV, PICKPOCKET_AND_LOCKPICKING design and this handoff.
- Balance/config values changed: none.
- Migration/save compatibility: none; restart required for model cache.
- Test status: user confirms geometry restored; texture fix IMPLEMENTED / UNTESTED in game. Source layout assertions and exact exported scene round-trip pass for both assets; diff check passes.
- Known issues: rendering needs confirmation; prior round-trip verified data preservation but missed texture-slot shader semantics, now checked.
- Open questions: none.
- Recommended next step: restart, verify textured plate/cylinder in both views and no ShaderVisitor unknown texture errors.

Engine reference: https://raw.githubusercontent.com/OpenMW/openmw/master/components/shader/shadervisitor.cpp (applyStateSet unnamed texture fallback to diffuseMap only on unit0).


## 2026-09-27 — Lock texture fix confirmed

TESTED (user confirmation): user reports success after the diffuse texture-slot correction. Restored lock geometry and textures are confirmed in gameplay. This confirmation does not establish coverage of every camera mode or the full contextual HUD eligibility matrix. No implementation, balance or save changes in this follow-up.
