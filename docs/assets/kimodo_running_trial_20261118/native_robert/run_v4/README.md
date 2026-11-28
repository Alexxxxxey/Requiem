# Run v4: narrower ankle lanes

Historical v4; [Mixamo Slow Run](../../../mixamo_slow_run_20261119/README.md)
is now installed for the user's explicit native trial. Exact v4 is archived
there as `comparison_reference_v4.kf`.

2026-11-19 DECIDED / IMPLEMENTED, TEST / NOT FINAL. Native v4 UNTESTED.

The user approved narrowing after the preceding width audit. This version
reuses the existing builder and fixed-length leg solve, preserving the native
hip spacing and original Robert body. Art config adds
`lateralAnkleMeanOutwardUnits=0.8` and `lateralAnkleExcursionScale=0.75`.
Each ankle lane is recentered relative to its own hip and retains75% of its
lateral variation. The larger left outward bias is therefore reduced more.
The knee follows through the same solve used for stride length; forward and
vertical ankle targets and foot world orientation are retained.

Current installed own KF SHA256:
`efdfd1a17fae075b9e44cc43d830cd5050fbcc8eb820935d82b64ea508e5b76a`.
`previous_run.kf` is exact v3, SHA256
`dc7ee1b3f866392768a99ab31fce428c5a24e5b9341d998bec6fcdb730de2a3d`.
`previous_art.json` retains its settings; [retarget receipt](retarget.json)
contains all current settings and hashes. No upstream/body resource changed.

The same original Robert bind and241 loop samples give:

| Native joint-center measure | v3 | v4 |
| --- | ---: | ---: |
| Mean ankle separation | 18.663 | 14.817 |
| Ankle separation range | 16.876–19.862 | 13.480–15.723 |
| Left mean ankle outward offset from own hip | 4.119 | 0.803 |
| Right mean ankle outward offset from own hip | 1.326 | 0.796 |

Mean separation decreases20.61%. These are simultaneous ankle-center
distances, not contact-based human step width or prescribed human norms.
[Width audit](width_audit.json) includes all sampled positions and source hashes.
To reproduce v3, pass this folder's `previous_run.kf` with `--asset ... --label v3`
to the same `tools/audit_kimodo_run_width.py` used for v4.

[Independent written-KF checks](kf-check.txt):

- Deterministic installed bytes, finite normalized tracks, local loop closure
  and fixed native leg lengths PASS.
- Root and all non-leg tracks are identical to archived v3; loop duration
  remains0.785669s, root velocity222.856898 units/s, entrance/exit0.199997s.
- Hip positions and foot world orientation match v3. Maximum inter-key ankle
  forward/vertical difference0.016814 units; no lateral sample was reach-limited.
- Knee flex maxima L/R116.08°/116.51°, thigh drive57.95°/56.43°, ankle height
 43.84/43.05 units. Net trunk lean2.99°, foot projected yaw4.35°/6.04°.
- All actual Robert leg meshes, with original vertices and weights, were
  skinned over241 full-clip samples including entrance/exit. Left and right
  surfaces are separable by a plane along X in every sample; minimum gap
  0.172741 units. This checks sampled skin separation, not just bone centers.
- [OpenMW0.51 niftest](niftest.txt) PASS on byte-identical staged KF.

Offline visual evidence: [paired loop GIF](preview.gif),
[six-phase contact sheet](contact.png), [poster](poster.png) and
[preview provenance](preview_receipt.json). Left is v3, right v4. The shared
renderer reads the written KF and skins the raw unmodified Robert reference
`source_body.json`, SHA256
`2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56`.
No Fit morph, surrogate mannequin, source-mesh reshaping or fake game capture.
The crop focuses on the legs.48 loop frames rendered; six phases inspected
as a sheet. GIF timing is approximately the nominal loop duration, not a
measurement of native gameplay playback speed.

The default sandbox Blender process crashed at startup; the same background
render completed with Mac graphics access. Window-control tools were not
available for a fresh OpenMW run. **Native v4 is UNTESTED:** no new game
screenshots, running/idle check, terrain/equipment/other-body or contact
acceptance is claimed. Earlier v3 native evidence remains historical. The
offline separation check does not prove all possible continuous/game poses.

No gameplay Lua/balance, movement-ramp values, content/registration, save
format, migration, RU/EN strings or ZIP changes. Restart OpenMW for review.
Next: observe the whole forward-run loop from front/back on ordinary Robert,
then verify contacts, start/stop and normal equipped gameplay.
