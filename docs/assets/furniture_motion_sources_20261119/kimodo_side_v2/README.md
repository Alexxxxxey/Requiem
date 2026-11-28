# Side seating V2 — more decisive approach

SOURCE IMPLEMENTED / GENERATED / TESTED OFFLINE. The user later approves an
[in-game human tier35 trial](runtime/README.md), now installed through the
existing chair bank. The material below describes the uninstalled raw source.
User rejects the
rear bench overstep as unnatural and the first side entry as too cautious.
Bench work is shelved. This proposal revises only the side entry on ordinary,
unmodified Robert; it is not a game capture or a runtime furniture replacement.

## Review

- [Before/after, shared4-second clock](comparison/preview.gif): V1 on the left,
  V2 on the right. Each completes at its original speed; V2 then holds its end.
- [New clip, front](preview/preview.gif), [side](side_preview/preview.gif).
- [Comparison contact sheet](comparison/contact.png).

The approach stays taller, with a leading step and a following step. The
pelvis moves slightly forward while upright, then back/down onto the seat.
This avoids attempting a straight-legged planted pose with the pelvis behind
the seat, which exceeds the fixed leg reach. Arms remain freer during approach
and settle near the end. This changes the motion, rather than speeding up V1.

| Native KF measurement | V1 | V2 |
| --- | ---: | ---: |
| Clip duration |3.966667s |2.366667s |
| Time at half lateral travel |1.6825s |0.5759s |
| Pelvis height lost at that point |24.49cm |7.64cm |
| Total pelvis height lost |39.08cm |39.62cm |

## Recipe and provenance

Central art recipe:
`tools/animation_assets/furniture_study/side_confident_v2.json`.
Eight full-body keys at frames0/10/18/28/36/43/52/71;72 frames at30fps.
Illustrative seat height35 native units. This is one right-side/one-height
proposal; the fixture is not a loaded Morrowind chair or a table-fit proof.

Preparation uses the existing native right35 standing pose and recipe pose
overrides, fixed-length SOMA77 FK and the public Kimodo constraints API.
Official Kimodo-SOMA-RP-v1.2 runs locally on MPS, seed42/100steps, constraints
only. The recipe's descriptive prompt is intent documentation; no text
conditioning is applied. Source keys, generated motion and model receipt are
in `targets.json`, `constraints.json` and `generated/`. Optional upstream
contact post-processing is disabled and SDK sources are unmodified. Shared
[environment/provenance](../README.md) identifies the pinned SDK/model.

Original Robert bind/skin SHA256:
`2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56`.
The reference has a cropped head. No body morph, replacement mesh or Erika
Archer asset is used. The native collision root stays zero; motion is in Pelvis.

## Checks and limits

[Validation](validation.json): deterministic KF rebuild, finite/normalized
tracks, start/stop markers, root-zero, unchanged original side constraints,
four installed chair/cushion hashes and OpenMW `niftest` parser PASS.
[Geometry check](generated/validation.json):121 actual Robert leg-skin poses
have zero sampled cross-leg triangle intersections. Front/side and shared-clock
previews were inspected; the comparison keeps models beneath the correct
screen-side labels and frames the complete approach/furniture.

Raw SOMA key error over hips/hands/feet is mean3.04/max6.90cm, with the largest
errors at the right hand. Diffusion approximates support/contact; feet have
small residual vertical drift. No contact bake is applied to V2. Leg-skin
PASS does not certify all body/furniture contacts. Actual game playback,
table/seat fit, mirrored entry, other heights, beast rigs and subjective user
acceptance are UNTESTED. Do not install this one study as the complete chair set.

No runtime owner, input, movement balance, animation registration, reservation,
RU/EN string or current-save behavior changes. No legacy migration, commit
or archive. `installed_resource_hashes.json` records the unchanged chair/cushion
resources; unrelated locomotion work in another task is outside this check.

## Reproduction

1. Run `prepare_furniture_motion_study.py` with the central V2 profile,
   the read-only Kimodo checkout and vanilla `xbase_anim.kf`.
2. Run `kimodo_motion_study.py --constraints-only --device mps --duration 2.4
   --steps 100 --seed 42`, using this directory's `constraints.json`.
3. Run `review_furniture_motion_study.py` for this study and the same vanilla KF.
4. Render `generated/robert.kf` with `render_kimodo_study.py --full-clip
   --scene generated/scene.json`; use `--native-view side` for the second view.
5. Compare against V1 with `--comparison-seconds 4 --comparison-spacing 1.7`
   and `comparison_scene.json`. These spacing values affect preview layout only.
